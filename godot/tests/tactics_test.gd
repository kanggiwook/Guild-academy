extends SceneTree

class Session:
	extends "res://main.gd"
	func commit(): return true

var checks=0
var failures=0
var game=Session.new()

func check(ok,title):
	checks+=1
	if not ok:
		failures+=1
		printerr("Failed: ",title)

func _initialize(): run.call_deferred()

func finish_replay():
	await process_frame
	game.playtime=game.battle.tick+6
	game.update_field(0)
	await process_frame
	check(game.mode=="result" and not game.clipper.visible,"result hides the field before settling")

func run():
	root.add_child(game)
	game.volume=0
	game.set_process(false)
	var s=game.s
	s.new_game(1009)
	var g=s.g
	game.g=g
	g.selected=[0,1,9]
	check(s.enroll() and s.depart(1,[0,1,2]),"first waterway")
	var fees=s.reward_parts(g.trip)
	check(fees[0]+fees[1]+fees[2]==g.trip.pay,"contract amount")
	game.begin_plan(false)
	check(game.scout==null,"no automatic scouting")
	var saved=g.duplicate(true)
	game.place_member(3)
	check(game._positions()==[3,1,7,5],"swap two occupied cells")
	game.cancel_plan()
	check(g==saved,"cancel leaves no changes")
	game.begin_plan(false)
	game.confirm_plan()
	game.start_battle()
	await finish_replay()
	var original=game.battle
	check(not original.success and original.metrics.kills==11,"real loss with two survivors")
	var window=game.fall_window()
	check(window.healed==14 and window.damage==101 and window.hits==8,"positive actual healing in four second window")
	var before=g.duplicate(true)
	game.begin_plan(true)
	check(game.scout.blocks==original.blocks and game.scout.packs.size()==4,"same terrain")
	var team=game.plan_setup[1]
	for i in 3:
		team[i].tactic=["flank","flank","kite"][i]
	var previous=team[0].skills.duplicate(true)
	game.change_skill(team[0],"mend")
	check(team[0].skills==previous,"cannot equip unknown ability")
	game.confirm_plan()
	game.start_drill()
	await finish_replay()
	check(game.battle.success and game.battle.metrics.kills==13,"different tactics can win")
	game.leave_battle()
	check(g==before and game.rehearsing,"no practice rewards or changes")
	game.begin_plan(true)
	game.place_member(8)
	game.plan_setup[1][0].order="fallback"
	game.confirm_plan()
	game.start_drill()
	await finish_replay()
	check(game.allies[0].order=="fallback" and game.allies[0].slot==8,"manual plan applied")
	game.restore_official()
	check(game.battle==original and not game.rehearsing and g==before,"immutable original result")
	game.leave_battle()
	check(g.week==2 and not g.trip and g.gold==before.gold and g.group[0].chronicle.totals.battles==1,"only real loss settles")
	var after=g.duplicate(true)
	game.leave_battle()
	check(g==after,"no duplicate payout")
	check(s.depart(0,[0,1]),"second trip")
	var p=g.group.front()
	g.trip.rooms=[["야영"],["보물"],["전투"],["우두머리"]]
	g.trip.wounds[p.id]=2
	s.room_action("야영")
	check(g.trip.wounds[p.id]==0 and g.trip.scouted,"camp treatment and scouting")
	var gold=s.treasure()
	s.room_action("보물")
	check(g.trip.scouted and g.trip.loot==gold,"intel survives intervening treasure")
	s.learn(p,s.skills.mend)
	game.begin_plan(false)
	check(game.plan_view==2 and game.scout!=null,"show report first")
	game.change_skill(game.plan_setup[1][0],"mend")
	game.place_member(8)
	game.plan_setup[1].back().order="rescue"
	game.confirm_plan()
	check(s.party().back().order=="rescue" and s.party()[0].slot==8 and s.active_ids(p)[0]=="mend","planned party")
	s.resolve_battle(true,[{"id":p.id,"side":0,"hp":0}])
	check(not g.trip.scouted and g.trip.wounds[p.id]==2,"camp expires and cannot prevent future injuries")
	var path="user://planner-%d.save"%OS.get_process_id()
	var copy=game.S.new()
	check(s.save_game(path) and copy.resume(path) and copy.party()==s.party(),"save returns correct party")
	DirAccess.remove_absolute(path)
	print("Tactical desk checks ",checks," failures ",failures)
	game.queue_free()
	quit(int(failures>0))
