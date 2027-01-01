extends SceneTree

const School = preload("res://school.gd")
const Loadout = preload("res://loadout.gd")
const Battle = preload("res://battle.gd")
var school = School.new()
var checks=0
var failures=0

func check(condition, message):
	checks+=1
	if condition: return
	failures+=1
	printerr(message)

func test_equipping():
	school.new_game(1007)
	school.g.selected=[0,1,9]
	check(school.enroll(),"admission")
	var p=school.g.group.front()
	check(school.active_ids(p).size()==1 and p.passive in Loadout.TRAITS,"one starting skill and one trait")
	check(not Loadout.equip_passive(p,school.skills,"resonance"),"locked trait")
	check(not Loadout.equip(p,school.skills,"jab",0),"unlearned skill")
	for id in ["cleave","jab","overhead","mend","chain","ember","rain"]:
		school.learn(p,school.skills[id])
	p.weapon="sword"
	check(school.active_ids(p)==["cleave","jab","overhead"],"three weapon slots")
	check(not Loadout.equip(p,school.skills,"rain",0),"bow move without bow")
	check(not Loadout.equip(p,school.skills,"chain",3),"fourth slot")
	check(Loadout.equip(p,school.skills,"overhead",0) and school.active_ids(p)==["overhead","jab","cleave"],"swap priority")
	for i in 3:
		check(Loadout.equip(p,school.skills,["chain","mend","ember"][i],i),"assign spell")
	check(Loadout.equip_passive(p,school.skills,"resonance"),"learned two elements")
	var data=school.party_member(p)
	check(data.skills.map(func(a):return a.id)==["chain","mend","ember"] and data.passive=="resonance","three spells carried into combat")
	p.weapon="shield"
	check(school.active_ids(p)[0]=="bash","separate shield set")
	p.weapon="sword"
	check(Loadout.equip(p,school.skills,"jab",1) and Loadout.equip_passive(p,school.skills,"enchant"),"hybrid set")
	check(school.active_ids(p)==["chain","jab","ember"] and p.passive=="enchant","only one trait")
	for v in School.VETS:
		var member=school.veteran(v)
		check(member.skills.size()==3 and member.passive in Loadout.TRAITS,"veteran slots")
		check(Loadout.compatible(member.skills.map(func(a):return a.id),school.skills,member.passive),"veteran synergy")
	var recommended=Loadout.suggested(p,school.skills)
	check(school.skills[recommended[0]].group=="magic" and school.skills[recommended[1]].group=="sword","spellblade order")
	for key in ["resonance","tempo","overflow"]:
		Loadout.equip_passive(p,school.skills,key)
		check(Loadout.compatible(Loadout.suggested(p,school.skills),school.skills,key),"recommended set "+key)
	var path="user://loadout_test_%d.save"%OS.get_process_id()
	var copy=School.new()
	check(school.save_game(path) and copy.resume(path) and copy.g==school.g,"current save round trip")
	var legacy=school.g.duplicate(true)
	legacy.version=9
	legacy.alumni=[{"p":legacy.group[0].duplicate(true)}]
	legacy.trip={"mentor":legacy.group[0].duplicate(true)}
	legacy.offers[0].mentor=legacy.group[0].duplicate(true)
	for old in legacy.group+[legacy.alumni[0].p,legacy.trip.mentor,legacy.offers[0].mentor]:
		old.slots={"sword":["jab","cleave"],"magic":["chain"]}
		old.erase("decks")
		old.erase("passive")
	var file=FileAccess.open(path,FileAccess.WRITE)
	file.store_var(legacy)
	file.close()
	check(copy.resume(path) and copy.g.version==16,"migrate previous save")
	for old in [copy.g.group[0],copy.g.alumni[0].p,copy.g.trip.mentor,copy.g.offers[0].mentor]:
		check(copy.active_ids(old)==["jab","cleave","chain"] and old.passive in Loadout.TRAITS,"legacy priority retained")
	DirAccess.remove_absolute(path)

func duel(passive,ids,weapon="sword"):
	var sim=Battle.new()
	var player={"id":"student","name":"학생","weapon":weapon,"passive":passive,"skills":ids.map(func(id):return school.skills[id])}
	sim.setup(9123,[player,{"id":"friend","name":"동료","weapon":"shield"}],"ruins",1,false)
	sim.blocks.clear()
	sim.cover.clear()
	sim._active=sim._enemies.slice(0,2)
	sim.tick=10
	for i in 2:
		sim._allies[i].pos=Vector2(400,480+i*42)
		sim._active[i].pos=Vector2(433,480+i*42)
		sim._active[i].max_hp=500
		sim._active[i].hp=500
	return sim

func test_passives():
	for key in Loadout.TRAITS:
		var ids={
			"tempo":["jab","cleave"], "resonance":["chain","ember"],"enchant":["chain","jab"],
			"overflow":["mend"],"vengeance":["aegis"],"predator":["rend"],"ambush":["pommel"],
			"volley":["snipe"],"guard":["cleave"],"medic":["cleave"],"pursuit":["cleave"],"rally":["cleave"]
		}[key]
		check(Loadout.compatible(ids,school.skills,key),"unlock "+key)
		var sim=duel(key,ids,"bow" if key=="volley" else "sword")
		var u=sim._allies[0]
		var friend=sim._allies[1]
		var t=sim._active[0]
		var other=sim._active[1]
		match key:
			"tempo","resonance","enchant":
				check(sim._cast(u,t) and u.cast_counts[ids[0]]==1,"cast first "+key)
				sim.tick+=6
				var old=u.casts[ids[0]]
				var hp=other.hp
				check(sim._cast(u,t) and u.cast_counts[ids[1]]==1,"cast second "+key)
				if key=="tempo": check(u.casts.jab==old-20 and u.ready==sim.tick,"cooldown combo")
				if key=="resonance": check(sim._has(other,"root") and other.hp<hp,"elemental combo")
				if key=="enchant": check(other.hp<=hp-14,"spellblade splash")
			"guard":
				var start=friend.hp
				sim._damage(t,friend,25,"test")
				check(friend.hp==start-13 and sim._has(t,"taunt"),"interception")
				sim._damage(t,friend,25,"test")
				check(friend.hp==start-38,"interception cooldown")
			"pursuit":
				t.hp=1
				sim._cast(u,t)
				check(u.casts.cleave==sim.tick,"kill reset")
			"medic":
				friend.hp=1
				for i in 3: sim._basic(u,t)
				check(friend.hp==13,"third strike heals ally")
			"vengeance":
				sim._cast(u,t)
				sim._damage(t,friend,8)
				check(t.hp==494 and friend.shield>0,"shield reflection")
			"overflow":
				friend.hp=1
				sim._cast(u,t)
				check(friend.shield==17 and friend.hp==29,"heal converts to barrier")
			"predator":
				u.hp=50
				sim._cast(u,t)
				sim._basic(u,t)
				check(u.hp==56,"wound drain")
			"ambush":
				sim._cast(u,t)
				sim._basic(u,t)
				check(sim._has(t,"mark"),"control applies mark")
			"rally":
				sim._cast(u,t)
				check(sim._has(friend,"attack"),"multi target rally")
			"volley":
				t.pos=Vector2(602,480)
				sim._cast(u,t)
				check(sim._has(t,"root") and u.ready==10,"ranged pin")
		check(u.triggers>0 and sim.events.any(func(e):return e.get("passive")==key),"missing trait report "+key)
	var sim=duel("tempo",["jab","jab","rain","cleave","chain","ember"])
	check(sim.units[0].skills.map(func(a):return a.id)==["jab","cleave","chain"],"reject duplicates, wrong weapons and overfilled input")
	var timing=duel("enchant",["chain","jab"])
	timing._cast(timing.units[0],timing._active[0])
	timing.tick+=41
	timing._cast(timing.units[0],timing._active[0])
	check(timing.units[0].triggers==0,"expired combo")

func test_prepared_combo():
	var sim=duel("tempo",["jab","cleave"])
	var u=sim.units[0]
	var t=sim._active[0]
	var paid=0
	for id in ["jab","cleave"]:
		var skill=school.skills[id]
		var start=sim.tick
		sim._combat(u,sim._active)
		check(u.preparing.get("skill",{}).get("id")==id,"prepare "+id)
		check(u.cast_counts[id]==0 and u.energy==u.max_energy-paid,"no premature credit")
		for elapsed in skill.modules.timing.windup:
			sim.tick+=1
			sim._release(u)
		paid+=skill.modules.cost
		check(u.energy==u.max_energy-paid and u.cast_counts[id]==1,"pay once "+id)
		check(u.preparing.is_empty() and u.recover_until==sim.tick+skill.modules.timing.recovery,"recovery "+id)
		check(sim.events.any(func(e):return e.skill==id and e.tick==start+skill.modules.timing.windup),"impact "+id)
		sim.tick=u.next_skill
	check(u.triggers==1 and u.feats.multi==2 and u.feats.hits==2,"prepared attacks credit once per activation")
	check(t.hp<500 and u.feats.damage==u.damage_done,"actual harm")

func _initialize():
	test_equipping()
	test_passives()
	test_prepared_combo()
	print("Loadout checks ",checks,", failures ",failures)
	quit(1 if failures else 0)
