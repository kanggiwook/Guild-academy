extends SceneTree

const Battle = preload("res://battle.gd")
const Modules = preload("res://modules.gd")
const Water = preload("res://water.gd")

var checks := 0
var failures := 0

func check(value, message:String):
	checks += 1
	if not value:
		failures += 1
		if failures<=10: push_error(message)

# Construct the engine contract directly. No legacy recipe, random generator
# or school state should be needed to execute a composition.
func skill(condition:String="ready", movement:String="stand", area:String="single", support:bool=false) -> Dictionary:
	return {"id":"ult_caster","owner":"caster","name":"개인기","group":"spear","element":"wind",
		"cd":9,"ultimate":true,"composed":true,"desc":"시험 기술",
		"modules":{"condition":condition,"target":"ally" if support else "focus","move":movement,
			"attack":"heal" if support else "strike","area":area,"reach":220,"radius":85,
			"scale":140,"distance":130,"power":18,"hits":1,"element":"wind","resource":"energy",
			"cost":33,"effects":[["heal",18]] if support else [["hit",18]],"link":"none",
			"timing":{"motion":"heal" if support else "slash","windup":2,"interval":0,"recovery":5}}}

func fixture(spell:Dictionary, area:String="ruins") -> RefCounted:
	var sim=Battle.new()
	sim.setup(271,[{"id":"caster","name":"시전자","weapon":"spear","ultimate":spell},
		{"id":"patient","name":"환자","weapon":"shield"},{"id":"near","name":"동료","weapon":"axe"},
		{"id":"far","name":"후열","weapon":"bow"}],area,2,false)
	sim.blocks.clear()
	sim.cover.clear()
	sim.mud.clear()
	sim.tick=31
	sim._active=sim._enemies.slice(0,4)
	for i in 4:
		var ally=sim.units[i]
		ally.pos=[Vector2(500,500),Vector2(640,620),Vector2(695,650),Vector2(810,652)][i]
		ally.hp=100
		ally.max_hp=100
		ally.ready=sim.tick+10
		var foe=sim._active[i]
		foe.pos=Vector2(630+i*71,500)
		foe.hp=500
		foe.max_hp=500
		foe.target="patient"
	return sim

func conditions():
	for cond in ["desperate","close","flanked","marked","ally_low"]:
		var s=skill(cond,"stand","single",cond=="ally_low")
		var sim=fixture(s)
		var u=sim.units[0]
		var t=sim._active[0]
		check(not sim._cast(u,t,true),"premature "+cond)
		match cond:
			"desperate": u.hp=35
			"close": t.pos=Vector2(600,500)
			"flanked": sim._active[1].pos=Vector2(610,555)
			"marked": sim._apply(t,"burn",10)
			"ally_low": sim.units[1].hp=35
		check(sim._cast(u,t,true),"activation "+cond)
		check(u.ultimate_casts==0 and u.energy==100,"pay only at impact")
		sim.tick+=2
		sim._release(u)
		check(u.ultimate_casts==1 and u.energy==67 and u.ultimate_ready==123,"commit "+cond)
		check(u.recover_until==38 and sim.events[0].windup==2,"timing "+cond)
		check(not Modules.describe(s).condition.is_empty(),"description "+cond)
	var sim=fixture(skill("marked"))
	var t=sim._active[0]
	var u=sim.units[0]
	sim._apply(t,"root",1)
	check(sim._cast(u,t,true),"start using a temporary condition")
	sim.tick+=2
	sim._release(u)
	check(u.energy==100 and not sim.events and not u.preparing,"expired condition did not cancel")

func unused_ultimates():
	const Report=Battle.UltimateReport
	var sim=fixture(skill("ally_low","stand","single",true))
	var u=sim.units[0]
	var patient=sim.units[1]
	var foe=sim._active[0]
	check(Report.explain(patient).is_empty(),"no diagnostic for a unit with no ultimate")
	u.energy=20
	for i in 3:
		sim.tick+=1
		sim._cast(u,foe,true)
	check(u.ultimate_misses=={Report.CONDITION:3} and Report.explain(u)[0].contains("35%"),"count decisions not targets, trigger before resource")
	patient.hp=30
	patient.pos=Vector2(850,500)
	sim._cast(u,foe,true)
	check(Report.explain(u)[0].contains("사거리"),"an injured ally was outside reach")
	patient.pos=Vector2(650,500)
	sim._cast(u,foe,true)
	var why=Report.explain(u)
	check(why[0].contains("기력") and why[0].contains("33") and why[1].length()>0,"valid target but insufficient energy")
	u.energy=100
	sim._cast(u,foe,true)
	check(Report.explain(u)[0].contains("전투 종료"),"fight could end before release")
	patient.hp=60
	sim.tick+=2
	sim._release(u)
	check(Report.explain(u)[0].contains("조건 해제") and u.energy==100,"lost condition at release overrides earlier misses")
	patient.hp=30
	sim._cast(u,foe,true)
	sim.tick+=2
	sim._release(u)
	check(u.ultimate_casts==1 and Report.explain(u).is_empty(),"successful cast suppresses earlier failures")
	for reason in ["시전 차단","대상 사라짐","사거리","속박","경로","마나","전투 불능"]:
		sim=fixture(skill("ready","dash"))
		u=sim.units[0]
		foe=sim._active[0]
		sim._active=[foe]
		u.ultimate.modules.resource="mana"
		sim._cast(u,foe,true)
		match reason:
			"시전 차단": sim._interrupt(foe,u)
			"대상 사라짐": foe.hp=0
			"사거리": foe.pos.x+=300
			"속박": sim._apply(u,"root",12)
			"경로": sim.blocks.append(Rect2(550,450,10,100))
			"마나": u.mana=12
			"전투 불능": sim._damage(foe,u,1000)
		sim.tick+=2
		if u.preparing: sim._release(u)
		why=Report.explain(u)
		check(why and why[0].contains(reason) and why[1].length()>0,"release failure "+reason)

func support_effects():
	for area in ["single","circle","party"]:
		var s=skill("ally_low","stand",area,true)
		s.modules.effects=[["heal",18],["barrier",23,26],["inspire",32,7],["quicken",15],["thorns",30,8]]
		var sim=fixture(s)
		var u=sim.units[0]
		for i in 4:
			sim.units[i].hp=60 if i!=1 else 25
		check(sim._cast(u,sim._active[0]),"support activation "+area)
		for i in 4:
			var v=sim.units[i]
			var affected=area=="party" or i==1 or (area=="circle" and i==2)
			check(v.hp==(25 if i==1 else 60)+(18 if affected else 0),"healing recipient "+area)
			check(v.shield==(23 if affected else 0),"barrier recipient "+area)
			check(sim._has(v,"attack")==affected and sim._has(v,"thorn")==affected,"targeted buffs "+area)
			check(v.ready==sim.tick+(5 if affected else 10),"haste "+area)
		var target=sim.units[1]
		var foe=sim._active[0]
		sim._damage(foe,target,12)
		check(foe.hp==492 and target.hp==43,"reflect after shielding")
		sim.tick+=26
		sim._upkeep(target)
		check(target.shield==0 and not sim._has(target,"haste"),"effect expiry")
		check(u.feats.rescues==1 and u.ultimate_casts==1,"no duplicate rescue credits")

func chaining():
	var spell=skill("marked","stand","chain")
	spell.modules.link="bound"
	spell.modules.effects.append(["slow",15])
	var sim=fixture(spell)
	var u=sim.units[0]
	var t=sim._active[0]
	t.pos.x=600
	sim._active[1].pos.x=670
	sim._active[2].pos.x=741
	sim._active[3].pos.x=812
	sim._apply(t,"root",10)
	check(sim._cast(u,t),"chain")
	for i in 4:
		var v=sim._active[i]
		check(v.hp==[477,482,482,500][i],"one hit per link plus one combo")
		check(sim._has(v,"slow")== (i<3),"status on each chained target")
	check(u.feats.hits==1 and u.feats.multi==1 and u.feats.combos==1,"activation counts")
	check(u.feats.closing==1 and u.feats.afflicted==1,"close and afflicted credit")
	t.hp=500
	sim._active[1].pos=Vector2(628,545)
	u.hp=35
	sim._upkeep(u)
	sim._upkeep(u)
	check(u.feats.crowded==1 and u.feats.desperate==1,"one observation per encounter")

func movement():
	for move in ["dash","leap","blink","retreat"]:
		for support in [false,true]:
			if support and move=="retreat": continue
			var s=skill("ready",move,"single",support)
			var sim=fixture(s)
			var u=sim.units[0]
			sim.units[1].hp=30
			var start=u.pos
			check(sim._cast(u,sim._active[0]),"move "+move)
			check(u.pos.distance_to(start)>10 and u.pos.distance_to(start)<=130.01,"travel limit "+move)
			check(sim._open(u.pos) and sim.clear_line(start,u.pos,12),"safe endpoint "+move)
			if move=="blink": check(not is_equal_approx(u.pos.y,start.y),"flank")
			if move=="retreat": check(u.feats.fallbacks==1,"retreat counted")
	for move in ["dash","leap","blink"]:
		var sim=fixture(skill("ready",move),"canal")
		var u=sim.units[0]
		var t=sim._active[0]
		u.pos=Vector2(240,460)
		t.pos=Vector2(240,539)
		sim._active=[t]
		check(not sim._cast(u,t),"no water crossing "+move)
		t.pos=Vector2(180,537)
		u.pos=Vector2(180,410)
		var start=u.pos
		check(sim._cast(u,t),"bridge travel "+move)
		check(not Water.crosses(start,u.pos) and sim._open(u.pos),"bridge landing "+move)

func generated():
	const Maker=preload("res://invention.gd")
	var creator={"id":"caster","name":"학생"}
	var research={"weapon":"spear","icons":{"spear":"thrust"}}
	var catalog={"thrust":{"fx":"thrust","hue":"#ffffff","idx":0}}
	for kind in ["strike","burst","spell","shot","heal","guard","riposte"]:
		var ally=kind in ["heal","guard"]
		var draft={"condition":"danger" if ally else "blocked" if kind=="riposte" else "ready",
			"target":"ally" if ally else "source" if kind=="riposte" else "focus",
			"attack":kind,"area":"single" if kind!="burst" else "chain",
			"effect":"inspire" if ally else "slow","element":"spear","link":"guard" if ally else "none","move":"stand"}
		var s=Maker.build(creator,research,draft,2,catalog)
		var sim=fixture(s)
		var u=sim.units[0]
		var t=sim._active[0]
		sim._active=[t]
		var target=sim.units[1] if ally else t
		target.pos=u.pos+Vector2(s.modules.reach+1,0)
		sim.units[1].hp=22
		sim._shield(u,u,20,"test")
		sim._damage(t,u,8,"test")
		check(not sim._cast(u,t),"reject beyond range "+kind)
		target.pos.x-=1
		if kind=="burst":
			for j in [1,2]:
				var foe=sim._enemies[j]
				foe.pos=t.pos+Vector2(125*j,0)
				sim._active.append(foe)
		check(sim._cast(u,t,true),"prepare at max range "+kind)
		sim.tick+=s.modules.timing.windup
		sim._release(u)
		for i in 5:
			sim.tick+=1
			sim._resolve_pending()
		if ally:
			var expected=s.modules.power if kind=="guard" else 0
			check(target.shield==expected+5 and sim._has(target,"attack") and u.feats.combos==1,"linked support "+kind)
		else:
			var damage=roundi(u.damage*s.modules.scale*0.01)*s.modules.hits
			if kind=="riposte": damage+=roundi(8*s.modules.effects[0][2]*0.01)
			for foe in sim._active:
				check(foe.hp==500-damage,"generated power "+kind)
	var single=skill("crowd")
	single.modules.radius=0
	var pack=fixture(single)
	check(pack._cast(pack.units[0],pack._active[0]),"crowd independent of blast radius")

func _initialize():
	unused_ultimates()
	generated()
	conditions()
	support_effects()
	chaining()
	movement()
	print("Composite battle checks ",checks," failures ",failures)
	quit(1 if failures else 0)
