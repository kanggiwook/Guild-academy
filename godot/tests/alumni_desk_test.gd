extends SceneTree

class Desk extends "res://main.gd":
	var commits=0
	func commit():
		commits+=1
		return true

var checks=0
var failures=0

func check(ok,message):
	checks+=1
	if not ok:
		failures+=1
		push_error(message)

func paint(d):
	d.queue_redraw()
	await process_frame
	await process_frame

func tap(d,x,y,mouse=false):
	for pressed in [true,false]:
		var e=InputEventMouseButton.new() if mouse else InputEventScreenTouch.new()
		if mouse: e.button_index=MOUSE_BUTTON_LEFT
		e.position=Vector2(x,y)
		e.pressed=pressed
		d._input(e)
	await paint(d)

func populate(d):
	d.s.new_game(9005)
	d.g=d.s.g
	var g=d.g
	g.quota=4
	for i in 5:
		g.selected=[0,9,18]
		check(d.s.enroll(),"enroll cohort")
		g.week=53
		for path in ["royal","east","hero"]: d.s.assign(path)
	g.selected=[0,9,18]
	check(d.s.enroll(),"current students")
	for i in g.alumni.size():
		var a=g.alumni[i]
		var c=a.career
		c.weeks=52*(g.year-a.yearbook.year-1)
		if not c.weeks: continue
		if a.path!="hero":
			a.path="free"
			a.until=0
		c.veteran=true
		c.missions=13
		c.wins=10
		for j in 10:
			d.S.Career.grow(a)
			a.history.push_front("4기 %02d주   황혼 성채  ·  근위대 합동 작전 성공  ·  숙련 +1  ·  협동 +1"%(4*(j+1)))
		for j in 13: c.pupils["s%d_0"%(j+1)]="테오도르"
		c.achievements=["첫 임무 완수","왕립 근위 훈장","임무 20회 완수","위험 지역 돌파","후배와 첫 승리","후배 원정 5회 인솔","베테랑 인정"]
		c.region=i%4
		c.activity="근위대 합동 작전"
	# Same name on different pages. The archive must key selection by ID.
	g.alumni[9].p.name=g.alumni[6].p.name
	g.alumni[4].p.injury=2

func _initialize(): run.call_deferred()

func run():
	var d=Desk.new()
	root.add_child(d)
	d.volume=0
	d.touch_ui=true
	populate(d)
	var g=d.g
	var target=g.alumni[9]
	var diploma=target.yearbook.duplicate(true)
	var before=g.duplicate(true)
	d.go("archive")
	await paint(d)
	await tap(d,305,840)
	await tap(d,1286,605)
	check(d.mode=="alumnus" and d.pick==9 and d.book_section==2,"open second page graduate")
	await tap(d,1030,831)
	check(d.book_section==0,"read diploma")
	await tap(d,576,831)
	await tap(d,1346,175)
	check(d.book_section==1 and d.book_page==1,"read older history")
	await tap(d,800,831)
	await tap(d,1338,522)
	check(d.book_section==3 and d.book_page==1,"read second page of pupils")
	await tap(d,1270,831)
	check(d.mode=="records" and d.past_member.id==target.p.id,"combat record uses same graduate")
	d.back_screen()
	await paint(d)
	check(d.mode=="archive" and d.page==1 and g==before and not d.commits,"browsing preserves the page without touching the save")
	d.go("guild")
	d.party_ids=[1]
	d.offer=2
	await paint(d)
	await tap(d,1190,499,true)
	check(d.alumni_from_guild and d.alumni_filter==1 and 4 not in d._alumni_indices(),"guild defaults to eligible escorts")
	await tap(d,305,840,true)
	await tap(d,180,395,true)
	check(d.pick==9,"filtered row maps to correct ID")
	await tap(d,1233,567,true)
	check(d.mode=="guild" and d.offer==2 and d.party_ids==[1],"return to same party and contract")
	check(d.commits==1 and g.get("escort_id","")==target.p.id and g.offers.all(func(t): return t.mentor.id==target.p.id),"chosen mentor joins all contracts")
	d.home()
	d.go("archive")
	await paint(d)
	await tap(d,577,841)
	check(d.mode=="alumnus" and d.pick==9,"jump directly to chosen mentor")
	await tap(d,1233,567)
	check(not g.get("escort_id","") and d.commits==2,"clear assignment")
	await tap(d,1233,567)
	var wealth=g.gold
	g.gold=0
	await paint(d)
	await tap(d,1233,688)
	check(not d.hire_pending and d.commits==3,"funds checked before invitation")
	g.gold=wealth
	await paint(d)
	await tap(d,1233,688)
	check(d.hire_pending and g.gold==wealth and d.buttons.size()==2,"preview captures all input")
	d.back_screen()
	await paint(d)
	check(not d.hire_pending and d.mode=="alumnus","Android back cancels preview only")
	await tap(d,1233,688)
	await tap(d,541,579)
	check(not d.hire_pending and g.gold==wealth and d.commits==3,"cancel leaves assignment intact")
	await tap(d,1233,688)
	await tap(d,897,579)
	await tap(d,897,579)
	check(target.path=="teacher" and g.gold==wealth-d.S.Career.HIRE_COST and d.commits==4,"confirmed once")
	check(target.yearbook==diploma and not g.get("escort_id","") and g.offers.all(func(t): return t.mentor.get("id","")!=target.p.id),"teaching preserves the diploma and ends all escorts")
	await tap(d,137,831)
	await tap(d,913,309)
	check(9 not in d._alumni_indices() and 4 not in d._alumni_indices(),"teaching and injured alumni excluded from candidates")
	d.free()
	print("Alumni desk checks ",checks,", failures ",failures)
	quit(int(failures>0))
