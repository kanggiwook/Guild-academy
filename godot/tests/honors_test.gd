extends SceneTree

const School=preload("res://school.gd")
const Battle=preload("res://battle.gd")
const Milestones=preload("res://milestones.gd")

class Desk:
	extends "res://main.gd"
	func commit(): return true

var checks=0
var failures=0

func check(test,message):
	checks+=1
	if not test:
		failures+=1
		push_error(message)

func academy():
	var s=School.new()
	s.new_game(905)
	s.g.selected=[0,9,18]
	check(s.enroll(),"enroll")
	return s

func simulate(params):
	var sim=Battle.new()
	sim.setup.callv(params.duplicate(true))
	while not sim.finished: sim.step()
	return sim

func baseline():
	var s=academy()
	check(s.depart(2,[0,1,2]),"regular expedition")
	var plain=s.encounter()
	check(plain==s.encounter(true) and plain.size()==6,"expedition parameters untouched")
	var a=simulate(plain)
	var b=simulate(plain+[true])
	check(not b.honors and a.events==b.events and a.metrics==b.metrics,"dungeon cannot be upgraded")
	s=academy()
	s.g.week=13
	check(not s.can_honors() and s.encounter(true)==s.encounter(),"first exam protected")
	plain=s.encounter()
	a=simulate(plain)
	b=simulate(plain+[true])
	check(not b.honors and a.events==b.events,"first exam unmodified")
	for week in [26,39,52]:
		s.g.week=week
		plain=s.encounter()
		check(s.can_honors() and plain.size()==6 and s.encounter(true)==plain+[true],"only optional flag changes")
		a=simulate(plain)
		b=simulate(plain+[false])
		check(a.events==b.events and a.metrics==b.metrics,"regular seed and results")
		var sim=Battle.new()
		sim.setup.callv(s.encounter(true))
		check(a.blocks==sim.blocks and a.mud==sim.mud and a.cover==sim.cover,"same terrain")
		check(sim.honors and sim.packs.back().members[0].boss and sim.packs.back().members.back().escort,"honors chief and escort")
		check(sim._enemies.size()==a._enemies.size()+1,"extra guard")
		sim._engage(sim.packs.front(),sim.units[0])
		sim._engage(sim.packs.front(),sim.units[0])
		check(sim.metrics.honors_supports==1 and sim.packs.any(func(p):return p.state=="support"),"one reinforcement alarm")
		for condition in ["guard","dead","stunned","wall"]:
			sim.setup.callv(s.encounter(true))
			var chief=sim.packs.back().members.front()
			var escort=sim.packs.back().members.back()
			if condition=="dead": escort.hp=0
			if condition=="stunned": sim._apply(escort,"stun",20,0,sim.units[0].id)
			if condition=="wall":
				var center=chief.pos.lerp(escort.pos,0.5)
				sim.blocks.append(Rect2(center-Vector2(6,6),Vector2(12,12)))
			sim._damage(sim.units[0],chief,ceili(chief.hp*0.51),"probe")
			check(chief.enraged and chief.shield==(roundi(chief.max_hp*0.35) if condition=="guard" else 0),"phase shield "+condition)
			sim._damage(sim.units[0],chief,1,"probe")
			check(sim.metrics.honors_barriers==int(condition=="guard"),"no repeated shield")

func certificates():
	var s=academy()
	var g=s.g
	for i in g.group.size():
		var p=g.group[i]
		p.weapon=["bow","shield","staff"][i]
		p.levels[p.weapon]=64
		for key in p.stats: p.stats[key]=17
		p.order=["disrupt","rescue","fallback"][i]
		p.tactic=["kite","hold","kite"][i]
		p.slot=[3,5,7][i]
		var ids=[["chain","vine","snare"],["bash","bulwark","intercept"],["aegis","mend","ember"]][i]
		for id in ids: s.learn(p,s.skills[id])
		p.decks[p.weapon]=ids
	var prior=g.renown
	for w in [26,39,52]:
		g.week=w
		g.event={}
		var sim=simulate(s.encounter(true))
		check(sim.success and sim.tick<sim.limit,"well-trained team can complete "+str(w))
		s.resolve_battle(sim.success,sim.units,sim.honors)
		check(g.renown==prior+6 and g.week==w+1,"regular award plus two renown")
		var after=g.duplicate(true)
		s.resolve_battle(true,[],true)
		check(g==after,"no replay payout")
		prior=g.renown
	for p in g.group:
		check(p.honors==[26,39,52],"everyone in class credited")
	s.assign("royal")
	var r=g.alumni.front().yearbook
	check(r.honors==[26,39,52],"graduation certificate")
	g.alumni.front().p.honors.clear()
	check(r.honors==[26,39,52],"diploma is a snapshot")
	var file="user://honors_%d.save"%OS.get_process_id()
	var copy=School.new()
	check(s.save_game(file) and copy.resume(file) and copy.g.alumni[0].yearbook.honors==[26,39,52],"honors retained")
	DirAccess.remove_absolute(file)

func tap(game,x,y):
	for state in [true,false]:
		var e=InputEventScreenTouch.new()
		e.position=Vector2(x,y)
		e.pressed=state
		game._input(e)

func paint(game):
	game.queue_redraw()
	await process_frame
	await process_frame

func lesson():
	var game=Desk.new()
	root.add_child(game)
	game.volume=0
	game.touch_ui=true
	game.set_process(false)
	game.s=academy()
	var s=game.s
	game.g=s.g
	var g=s.g
	g.week=26
	game.begin_plan(false)
	var snapshot=g.duplicate(true)
	await paint(game)
	check(not game.exam_honors and game.plan_setup.size()==6,"regular default")
	game.place_member(6)
	await paint(game)
	tap(game,1327,170)
	await paint(game)
	check(game.exam_honors and game.plan_setup[1][0].slot==6 and game.plan_setup[6],"toggle preserves edits")
	game.plan_view=2
	await paint(game)
	tap(game,1183,164)
	await paint(game)
	check(not game.exam_honors and game.plan_setup.size()==6,"regular toggle on map tab")
	game.cancel_plan()
	check(g==snapshot,"no progress from planning")
	game.begin_plan(false)
	game.choose_honors(true)
	game.confirm_plan()
	game.start_battle()
	check(game.battle.honors and not game.battle.success,"undertrained party fails honors")
	game.playtime=game.battle.tick+7
	game.update_field(0)
	var start=g.duplicate(true)
	game.begin_plan(true)
	game.choose_honors(false)
	check(game.plan_setup[6] and game.scout.honors,"drill locks difficulty")
	game.confirm_plan()
	game.start_drill()
	game.playtime=game.battle.tick+7
	game.update_field(0)
	game.leave_battle()
	check(g==start,"mock battle cannot settle")
	game.restore_official()
	game.leave_battle()
	check(g.week==26 and g.attempt==1 and g.renown==start.renown and not s.can_honors(),"failed attempt unlocks regular retry only")
	var after=g.duplicate(true)
	game.leave_battle()
	check(g==after,"only one settlement")
	s.resolve_battle(true,[],true)
	check(g==after,"cannot settle a second honors battle in the same week")
	game.begin_plan(false)
	game.choose_honors(true)
	check(not game.exam_honors and game.plan_setup.size()==6,"retry cannot farm honors")
	await paint(game)
	s.resolve_battle(true,[])
	check(g.week==27 and g.renown==start.renown+4 and not g.group[0].get("honors",[]),"regular retry completes term")
	game.free()

func _initialize(): run.call_deferred()

func run():
	baseline()
	certificates()
	await lesson()
	print("Honors checks ",checks,", failures ",failures)
	quit(int(failures>0))
