extends SceneTree

const School=preload("res://school.gd")
const Battle=preload("res://battle.gd")
const Book=preload("res://milestones.gd")

class Desk:
	extends "res://main.gd"
	var commits=0
	func commit():
		commits+=1
		return true

var checks=0
var failures=0
var file="user://yearbook_%d.save"%OS.get_process_id()

func check(ok,text):
	checks+=1
	if not ok:
		failures+=1
		push_error(text)

func new_school():
	var school=School.new()
	school.new_game(905)
	school.g.selected=[0,9,18]
	check(school.enroll(),"enroll")
	return school

func restore(s):
	var copy=School.new()
	check(s.save_game(file) and copy.resume(file),"save and reload")
	DirAccess.remove_absolute(file)
	return copy

func complete(s,through):
	var g=s.g
	while g.week<=through:
		if g.event: s.resolve_event(2)
		for p in g.group:
			if School.Advising.pending(p): School.Advising.respond(p,g.week,0)
		if g.week%13:
			s.advance()
			continue
		var sim=Battle.new()
		sim.setup.callv(s.encounter())
		while not sim.finished: sim.step()
		s.resolve_battle(sim.success,sim.units)
		if g.attempt>8:
			check(false,"unable to pass exam")
			return

func tap(desk,x,y):
	for pressed in [true,false]:
		var event=InputEventScreenTouch.new()
		event.index=0
		event.pressed=pressed
		event.position=Vector2(x,y)
		desk._input(event)

func paint(desk):
	desk.queue_redraw()
	await process_frame
	await process_frame

func _initialize(): run.call_deferred()

func run():
	var s=new_school()
	var original={}
	for p in s.g.group:
		original[p.id]=Book.entry(p)
		check(p.entry==original[p.id] and not is_same(p.entry.stats,p.stats),"independent admission snapshot")
	complete(s,52)
	var g=s.g
	check(g.week==53 and g.paths==[],"final exam before assignment")
	var student=g.group[0]
	student.advice.wish="teacher"
	var before=g.duplicate(true)
	var r=Book.snapshot(student,g.year,"royal",1,true)
	check(g==before,"read-only snapshot")
	check(r.entry==original[student.id] and r.levels==student.levels and r.levels!=r.entry.levels,"real growth")
	check(r.trend.size()==53 and r.terms.all(func(x):return x.begins_with("13주")),"full year")
	check(r.skills_delta==student.known.size()-1,"skills since enrollment")
	check(r.battles>=4 and r.wins==4 and r.battle.text,"real exams")
	check(r.reviews.size()==4 and r.trust==student.advice.trust,"four consultations")
	check(r.wish=="teacher" and not r.matched and r.quote.contains("후배") and r.quote.contains("우선 계약"),"priority message")
	s.assign("teacher")
	check(g==before,"royal right enforced")
	var desk=Desk.new()
	root.add_child(desk)
	desk.volume=0
	desk.s=s
	desk.g=g
	desk.touch_ui=true
	desk.home()
	await paint(desk)
	check(desk.mode=="graduate" and not g.paths,"recap first")
	tap(desk,1175,830)
	await paint(desk)
	check(desk.book_draft==r and not g.paths,"preview only")
	tap(desk,1190,826)
	check(desk.commits==1 and g.paths==["royal"] and g.alumni[0].yearbook==r,"confirmed once")
	check(g.gold==before.gold+40 and student.advice.trust==r.trust,"no penalty for mismatch")
	desk._confirm_contract(student,"royal")
	check(g.paths.size()==1,"ignore stale double tap")
	s=restore(s)
	g=s.g
	check(g.alumni[0].yearbook==r and g.paths.size()==1,"resume during graduation")
	s.assign("royal")
	check(s.choices()==["north","east"],"only transfers before independence")
	var last=g.group[2]
	last.advice.wish="east"
	desk.s=s
	desk.g=g
	desk.home()
	await paint(desk)
	tap(desk,1220,829)
	await paint(desk)
	check(desk.book_draft.path=="east" and desk.book_draft.matched,"wish preselected")
	tap(desk,1122,326)
	await paint(desk)
	check(desk.book_draft.path=="north" and not desk.book_draft.matched,"different contract can be previewed")
	tap(desk,1122,388)
	await paint(desk)
	tap(desk,1215,840)
	check(g.year==2 and g.alumni.size()==3 and desk.mode=="recruit","all graduates filed before intake")
	check(g.alumni[0].yearbook.matched and g.alumni[0].yearbook.rank==3,"voluntary match")
	var graduate=g.alumni.back()
	graduate.path="free"
	graduate.p.weapon="staff"
	graduate.p.levels.staff+=10
	graduate.p.chronicle.totals.battles+=1
	graduate.p.advice.trust=0
	graduate.p.advice.reviews.clear()
	check(graduate.yearbook==r and graduate.yearbook.path=="royal","future activity does not rewrite diploma")
	desk.go("archive")
	desk.archive_tab=0
	await paint(desk)
	tap(desk,1286,535)
	await paint(desk)
	check(desk.mode=="alumnus" and desk.pick==2,"open original diploma from list")
	tap(desk,518,830)
	await paint(desk)
	check(desk.book_section==1,"view contract and activity")
	graduate.erase("yearbook")
	await paint(desk)
	check(not graduate.has("yearbook"),"old records show activity only")
	tap(desk,142,835)
	check(desk.mode=="archive","back to list")
	desk.free()
	var old=new_school()
	complete(old,22)
	for p in old.g.group: p.erase("entry")
	old.g.version=15
	var migrated=restore(old)
	check(migrated.g.week==23,"v0.15 mid-year save")
	complete(migrated,52)
	migrated.g.quota=4
	var pupil=migrated.g.group[0]
	pupil.advice.wish="teacher"
	migrated.assign("teacher")
	var record=migrated.g.alumni[0].yearbook
	check(record.matched and record.entry.has("levels") and not record.entry.has("stats"),"old trend used without invented baseline")
	check(record.entry.levels==pupil.trend.front(),"preserved pre-update chart")
	print("Yearbook checks ",checks,", failures ",failures)
	quit(int(failures>0))
