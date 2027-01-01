extends SceneTree

const Battle = preload("res://battle.gd")
const Modules = preload("res://modules.gd")
var catalog := {}
var checks := 0
var failures := 0

func check(value, context:String):
	checks += 1
	if value: return
	failures += 1
	if failures<15: push_error(context)

func technique(style:String, tier:int=1, element:String="shield") -> Dictionary:
	return Modules.ultimate({"id":"ult_leon","owner":"leon","name":"레온의 기술","group":"shield",
		"element":element,"hue":"#ffcc55","fx":"bash"},style,tier)

func fixture(style:String="", element:String="shield", tier:int=1, ordinary:Array=[]) -> RefCounted:
	var sim = Battle.new()
	var skills = ordinary.map(func(id): return catalog[id])
	sim.setup(905,[{"id":"leon","name":"레온","weapon":"shield","ultimate":technique(style,tier,element),"skills":skills},
		{"id":"friend","name":"로웬","weapon":"bow"}],"ruins",2,false)
	sim.blocks.clear()
	sim.mud.clear()
	sim.cover.clear()
	sim.tick=10
	sim._active=sim._enemies.slice(0,3)
	sim.units[0].pos=Vector2(500,500)
	sim.units[1].pos=Vector2(625,555)
	for i in 3:
		var foe = sim._active[i]
		foe.pos=Vector2(630+i*35,500)
		foe.hp=800
		foe.max_hp=800
		foe.target="friend"
	return sim

func test_catalog():
	for s in JSON.parse_string(FileAccess.get_file_as_string("res://skills.json")):
		var old=s.duplicate(true)
		var skill=Modules.compile(s)
		catalog[s.id]=skill
		check(old==s and Modules.compile(skill)==skill,"idempotent module compilation "+s.id)
		var m=skill.modules
		var desc=Modules.describe(skill)
		for k in ["condition","target","move","attack","area","element","effects","link","cost","timing"]:
			check(desc.has(k) and not str(desc[k]).is_empty() and m.has(k),"missing "+k+" on "+s.id)
		check(m.reach>0 and m.timing.recovery>0 and m.timing.windup>0 and m.cost>0,"invalid timing or payment")
	check(catalog.size()==230,"catalog count")
	for style in Modules.RECIPES:
		var old = technique(style)
		var next = technique(style,3,"fire")
		check(old.tier==1 and next.tier==3 and next.cd<old.cd,"tier upgrade "+style)
		check(old.modules.rider!=next.modules.rider,"elemental rider "+style)
		check(not Modules.describe(old).effects.is_empty(),"description "+style)

func test_guardian():
	var sim=fixture("guardian")
	var u=sim.units[0]
	var ally=sim.units[1]
	var t=sim._active[0]
	check(not sim._cast(u,t),"do not protect healthy ally")
	ally.hp=roundi(ally.max_hp*0.3)
	for mob in sim._active: mob.target=u.id
	check(not sim._cast(u,t),"do not intercept an attack against self")
	t.target=ally.id
	t.preparing={"to":ally.id,"until":15,"windup":5}
	var origin=u.pos
	check(sim._cast(u,t,true) and u.energy==100 and u.ultimate_casts==0,"no payment or credit at preparation")
	sim.tick+=1
	sim._release(u)
	check(u.energy==42 and u.ultimate_ready==151 and u.recover_until==19,"guardian timing and cost")
	check(u.pos.distance_to(origin)<=95 and u.pos.distance_to(origin)>80,"95px interception")
	check(t.hp==800-roundi(u.damage*1.35) and t.effects.stun.until==25,"135% and 1.4s stun")
	check(t.preparing.is_empty() and u.feats.interrupts==1,"interrupted a single enemy action")
	check(u.feats.rescues==1 and u.feats.dashes==1 and ally.shield==32,"rescue, dash and shield")
	check(u.highlight.kind=="rescue" and u.highlight.ally==ally.name and u.highlight.hp<=35,"inspiration context")
	check(u.ultimate_casts==1 and u.cast_counts.is_empty(),"ultimate separate from loadout")
	check(sim.events[0].ultimate and sim.events[0].windup==1 and sim.events[0].origin==origin,"animation provenance")
	sim._damage(t,ally,9,"test")
	check(u.feats.blocked==9 and u.feats.guards==1 and u.feats.rescues==1,"shield credit and rescue deduplication")
	sim.tick=41
	sim._upkeep(ally)
	check(ally.shield==0,"three second ward expires")

func test_reflect():
	var sim=fixture("mirror")
	var u=sim.units[0]
	var foe=sim._active[0]
	check(not sim._cast(u,foe),"cannot reflect thin air")
	sim._shield(u,u,28,"shield")
	sim._damage(foe,u,12,"test")
	check(u.last_block==12 and u.feats.blocks==1,"track actual blocked amount")
	sim._damage(foe,u,8,"test")
	check(u.last_block==8 and u.feats.blocked==20,"track only the last hit")
	u.shield=0
	u.shields.clear()
	check(sim._cast(u,foe),"mirror counter")
	check(foe.hp==800-roundi(u.damage*1.05)-roundi(8*1.8),"reflection scaled by actual block")
	check(u.feats.counters==1 and u.last_block==0,"consume stored block once")
	sim.tick+=200
	check(not sim._cast(u,foe),"no repeat reflection")

func test_breaker():
	var sim=fixture("breaker","fire")
	var u=sim.units[0]
	var t=sim._active[0]
	var near=sim._active[1]
	near.pos=Vector2(648,536)
	var behind=sim._active[2]
	behind.pos=Vector2(400,500)
	check(sim._cast(u,t),"breaker activation")
	check(near.hp<800 and t.hp<800 and behind.hp==800,"frontal sector only")
	check(u.feats.pushes==2 and u.feats.multi==1 and u.feats.dashes==1,"push each target, count one dash and multi-hit")
	check(sim._has(near,"sunder") and sim._has(t,"burn"),"defense loss and elemental rider")
	var before=t.hp
	sim._damage(u,t,15,"test")
	check(t.hp==before-19,"sunder has real impact")
	var id=sim.events[0].cast_id
	sim.tick+=10
	sim._resolve_pending()
	check(sim.events.back().cast_id==id and sim.events.back().ultimate,"delayed event retains its cast")

func test_resources():
	var sim=fixture("","shield",1,["bash","chain"])
	var u=sim.units[0]
	var t=sim._active[0]
	t.pos=u.pos+Vector2(40,0)
	u.energy=31
	u.mana=0
	check(not sim._cast(u,t) and u.cast_counts.bash==0,"insufficient resources")
	u.energy=32
	check(sim._cast(u,t) and u.energy==0,"exact energy cost")
	check(t.hp==800-roundi(u.damage*1.15) and u.casts.bash==60 and t.effects.stun.until==20,"shield bash tuning")
	sim.tick+=6
	u.mana=u.max_mana
	check(sim._cast(u,t) and u.mana==u.max_mana-catalog.chain.modules.cost,"mana payment")
	var sacrifice=catalog.vendetta
	u.hp=1
	check(not sim._affordable(u,sacrifice.modules),"cannot self-sacrifice at critical health")
	u.hp=u.max_hp
	var before=u.energy
	sim.tick=20
	sim._upkeep(u)
	check(u.energy>before and u.mana<u.max_mana,"gradual recovery")

func test_presets():
	for key in Modules.RECIPES:
		var sim=fixture(key,"storm",2,["bash"])
		var u=sim.units[0]
		var ally=sim.units[1]
		ally.hp=10
		var t=sim._active[0]
		t.hp=300
		sim._shield(u,u,10,"test")
		sim._damage(t,u,10,"test")
		check(sim._cast(u,t) and u.ultimate_casts==1 and u.cast_counts.bash==0,"ultimate priority "+key)
		var stamp=sim.tick
		for i in 40:
			sim.tick+=1
			sim._resolve_pending()
		check(sim.metrics.casts==1 and u.feats.ultimate==1,"single ultimate "+key)
		if key=="rescue":
			check(ally.hp>10 and u.feats.healing==ally.hp-10,"targeted recovery")
		elif key=="bastion":
			check(ally.shield>0 and sim._has(ally,"thorn"),"party ward")
		elif key=="volley" or key=="duel":
			check(sim.events.any(func(e):return e.tick>stamp and e.cast_id==1),"delayed series "+key)
		else:
			check(u.damage_done>0,"actual damage "+key)

func test_defense_and_cancel():
	var sim=fixture("","shield",1,["bash"])
	var u=sim.units[0]
	var other=sim.units[1]
	var attacker=sim._active[0]
	attacker.species="bat"
	attacker.range=190
	attacker.pos=Vector2(555,500)
	other.pos=Vector2(460,500)
	u.tactic="hold"
	attacker.preparing={"to":other.id,"until":sim.tick,"windup":2}
	sim._release(attacker)
	check(other.hp==other.max_hp and u.hp<u.max_hp,"defender took actual damage instead")
	check(u.feats.assists==1 and u.feats.guards==1 and u.feats.blocks==1,"defense credit")
	check(sim.events.back().to==u.id and sim.events.back().windup==2,"enemy preparation and redirected impact")
	check(sim._cast(u,attacker,true),"begin casting")
	sim._apply(u,"stun",4,0,attacker.id)
	check(u.preparing.is_empty() and u.energy==100 and u.cast_counts.bash==0,"interruption cancels without credit")
	var stolen=technique("guardian")
	sim.setup(0,[{"id":"outsider","name":"타인","ultimate":stolen}],"canal",1,false)
	check(sim.units[0].ultimate.is_empty(),"reject another student's technique")

func test_field():
	var sim=Battle.new()
	for i in Modules.RECIPES.size():
		var style=Modules.RECIPES.keys()[i]
		var weapon=Modules.REACH.keys()[i%8]
		var base={"id":"leon","name":"레온","weapon":weapon,"mastery":40,
			"skills":[catalog.chain],"ultimate":technique(style,2,"wind")}
		var ally={"id":"other","name":"로웬","mastery":35,"weapon":"shield","tactic":"hold"}
		sim.setup(i+7,[base,ally],"canal",1,true)
		var last=sim.units[0].pos
		while not sim.finished:
			sim.step()
			check(not Battle.Water.crosses(last,sim.units[0].pos),"ultimate water path "+style)
			last=sim.units[0].pos
		var u=sim.units[0]
		var activations={}
		for event in sim.events:
			if event.get("ultimate",false):
				activations[event.cast_id]=true
		check(u.ultimate_casts==activations.size() and u.cast_counts.size()==1,"activation ledger "+style)
		check(sim.tick<sim.limit and u.energy>=0 and u.mana>=0,"resolved field "+style)
		check(u.feats.damage==u.damage_done and u.feats.healing==u.healing_done,"field accounting "+style)

func _init():
	test_catalog()
	test_guardian()
	test_reflect()
	test_breaker()
	test_resources()
	test_presets()
	test_defense_and_cancel()
	test_field()
	print("Module checks ",checks," failures ",failures)
	quit(1 if failures else 0)
