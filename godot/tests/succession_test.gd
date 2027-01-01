extends SceneTree

const School=preload("res://school.gd")
const Battle=preload("res://battle.gd")
class Desk extends "res://main.gd":
	func commit(): return true

var checks=0
var failed=0
func check(ok,message):
	checks+=1
	if not ok:
		failed+=1
		push_error(message)

func enrolled(s):
	s.g.selected=[0,1,9]
	check(s.enroll(),"enroll class")

func proposals():
	var d=Desk.new()
	d.s.new_game(1007)
	enrolled(d.s)
	d.g=d.s.g
	for p in d.g.group:
		p.chronicle.totals.battles=20
		for i in 10: p.chronicle.weeks[str(i)]=true
		for id in ["bash","bulwark"]:
			if id not in p.known: p.known.append(id)
			p.chronicle.casts[id]=6
			p.chronicle.mastery[id]=80
		School.Research.record(p,{"hp":50,"feats":{"boss_finish":1}},true,"21전",d.s.skills)
	d.home()
	check(d.mode=="proposals" and d.spark_ids().size()==3,"one screen for simultaneous sparks")
	d.review_sparks(1)
	check(d.mode=="research" and d.who==1,"pick one designer")
	d.finish_view()
	check(d.mode=="office" and d.spark_ids().size()==3,"leaving keeps all ideas without another modal")
	d.g.group.front().research.seen=false
	d.home()
	d.review_sparks(-1,true)
	check(d.mode=="office" and d.g.group.all(func(p):return p.research.stage=="work" and p.research.autonomous),"delegate independently")
	d.free()

func succession():
	var s=School.new()
	s.new_game(1007)
	enrolled(s)
	var g=s.g
	g.week=53
	for path in ["royal","royal","east"]: s.assign(path)
	enrolled(s)
	var a=g.alumni.back()
	var book=a.yearbook.duplicate(true)
	check(not s.select_escort(a),"new graduates in another guild lack seniority")
	a.career.weeks=21
	a.career.veteran=true
	var seeds=g.offers.map(func(t):return t.seed)
	check(s.select_escort(a) and g.offers.map(func(t):return t.seed)==seeds,"no mission reroll")
	check(not s.select_escort(a.duplicate(true)),"reject stale graduate")
	var path="user://succession-%d.save"%OS.get_process_id()
	check(s.save_game(path),"save selected graduate")
	s=School.new()
	check(s.resume(path),"restore graduate")
	DirAccess.remove_absolute(path)
	g=s.g
	a=g.alumni.back()
	var p=g.group[0]
	p.weapon=a.p.weapon
	check(s.depart(0,[0,1]) and not s.select_escort(a) and s.party().back().id==a.p.id,"lock real mentor during mission")
	while g.trip:
		var choices=g.trip.rooms[g.trip.room]
		if "보물" in choices: s.room_action("보물")
		elif "야영" in choices: s.room_action("야영")
		else:
			var battle=Battle.new()
			battle.setup.callv(s.encounter())
			while not battle.finished: battle.step()
			s.resolve_battle(battle.success,battle.units)
	check(a.career.escorts==1 and a.career.pupils.size()==2,"credit once for deployed pupils only")
	check(p.studies.back().coaching.contains("+10%") and not g.group[2].studies.back().has("coaching"),"mentor report")
	check(not s.hire_teacher(a),"external contract")
	g.quota=4
	g.gold=200
	a.until=0
	a.path="free"
	a.career.weeks=52
	g.rematch={"mentor":a.p,"name":"test"}
	check(s.hire_teacher(a) and not g.has("rematch") and not g.has("escort_id"),"end field commitments on appointment")
	check(g.gold==80 and not s.hire_teacher(a) and not s.select_escort(a),"charge only once and block field duty")
	p.plan[g.week-1]=a.p.weapon
	s.advance()
	check(p.studies.back().coaching.contains("+8%") and a.yearbook==book,"teaching and world growth preserve diploma")

func _initialize():
	proposals()
	succession()
	print("Succession checks ",checks,", failures ",failed)
	quit(1 if failed else 0)
