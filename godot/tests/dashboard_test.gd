extends SceneTree

var game
var failed=0
var checks=0

func check(ok,message):
	checks+=1
	if not ok:
		printerr("Failed ",message)
		failed+=1

func finger(i,at,down):
	var e=InputEventScreenTouch.new()
	e.index=i
	e.pressed=down
	e.position=at
	game._input(e)

func drag(i,at):
	var e=InputEventScreenDrag.new()
	e.index=i
	e.position=at
	game._input(e)

func _initialize(): run.call_deferred()

func run():
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.volume=0
	game.touch_ui=true
	var s=game.s
	s.new_game(1007)
	game.g=s.g
	s.g.selected=[0,1,9]
	s.enroll()
	game.home()
	var p=s.g.group[0]
	var before=p.levels.duplicate()
	s.advance()
	check(p.trend.size()==2 and p.trend.front()==before and p.trend.back()==p.levels,"actual weekly values")
	check(p.trend.front()!=p.trend.back(),"past points do not mutate")
	var file="user://trend_%d.save"%OS.get_process_id()
	p.erase("trend")
	var copy=game.S.new()
	check(s.save_game(file) and copy.resume(file) and copy.g.group[0].trend==[p.levels],"legacy baseline at resume")
	DirAccess.remove_absolute(file)
	game.s=copy
	game.g=copy.g
	game.home()
	game.hotspot(10,10,300,160,func(): game.navigate("stats"))
	finger(0,Vector2(80,60),true)
	check(game.mode=="office","touch down is reversible")
	finger(1,Vector2(300,60),true)
	drag(1,Vector2(500,60))
	finger(1,Vector2(500,60),false)
	finger(0,Vector2(80,60),false)
	check(game.scale.x>1 and game.mode=="office","pinch does not activate button")
	game.back_screen()
	check(game.scale==Vector2.ONE and game.mode=="office","back resets zoom first")
	game.buttons.clear()
	game.hotspot(10,10,300,160,func(): game.navigate("stats"))
	finger(0,Vector2(80,60),true)
	finger(0,Vector2(80,60),false)
	check(game.mode=="analysis","tap opens analysis once")
	game.back_screen()
	check(game.mode=="office","back goes home")
	game.drawer=true
	game.back_screen()
	check(game.mode=="office" and not game.drawer,"back dismisses menu")
	check(copy.depart(2,[0]),"enter challenging mission")
	game.g.trip.room=game.g.trip.rooms.size()-1
	game.start_battle()
	check(not game.first_down.is_empty(),"first fall recorded")
	if game.first_down:
		var snapshot=copy.g.duplicate(true)
		game.review_fall()
		check(game.paused and game.playtime==maxi(0,game.first_down.tick-40),"seek four seconds before casualty")
		check(copy.g==snapshot,"replay awards no experience")
	var prior=game.zoom_index
	finger(0,Vector2(250,250),true)
	finger(1,Vector2(400,250),true)
	drag(1,Vector2(600,250))
	finger(0,Vector2(250,250),false)
	finger(1,Vector2(600,250),false)
	check(game.zoom_index>prior and game.scale==Vector2.ONE,"battle pinch changes only the camera")
	game.paused=false
	game._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(game.paused,"Android back pauses combat")
	print("Dashboard checks ",checks,", failures ",failed)
	quit(int(failed>0))
