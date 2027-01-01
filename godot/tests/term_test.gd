extends SceneTree

const School = preload("res://school.gd")
var failures = 0
var checks = 0

class Editor:
	extends "res://term.gd"

	func commit():
		return true

	func _draw():
		buttons.clear()
		if mode=="pattern": pattern()
		if mode=="journal": journal()

func check(ok,message):
	checks+=1
	if not ok:
		push_error(message)
		failures+=1

func school():
	var s=School.new()
	s.new_game(930641)
	s.g.selected=[0,9,18]
	check(s.enroll(),"enroll")
	return s

func copying():
	var s=school()
	var g=s.g
	var a=g.group[0]
	var b=g.group[1]
	a.weapon="sword"
	b.weapon="bow"
	g.week=11
	a.plan[10]="sword"
	a.plan[11]="spirit"
	a.plan[13]="axe"
	a.plan[14]="rest"
	var cycle=s.copy_cycle(a,11)
	check(cycle==["sword","spirit","axe","rest"],"omit exam from source")
	var before=g.duplicate(true)
	var once=s.preview_cycle(0,[1],cycle,11,"once")
	check(once.map(func(x):return x.week)==[11,12,14,15],"four teaching weeks")
	check(once[0].rows[0].course=="bow" and once[2].rows[0].course=="axe","only replace primary weapon")
	check(s.preview_cycle(0,[1],cycle,11,"term").size()==2,"spring limit")
	check(s.preview_cycle(0,[1],cycle,13,"term").size()==12,"starting from exam rolls to next term")
	check(s.preview_cycle(0,[1],cycle,51,"year").size()==1,"last lesson")
	check(s.preview_cycle(0,[1],cycle,52,"year")==[],"final exam is fixed")
	check(s.preview_cycle(0,[1],["invalid","body","drill","rest"],11,"once")==[],"reject unknown course")
	var preview=s.preview_cycle(0,[1,2],cycle,1,"year")
	check(g==before and preview.size()==38,"preview never writes; no past lessons")
	b.plan[10]="faith" if b.plan[10]!="faith" else "body"
	var edited=g.duplicate(true)
	check(not s.apply_cycle(0,[1,2],cycle,1,"year",preview) and g==edited,"reject obsolete preview atomically")
	preview=s.preview_cycle(0,[1,2],cycle,11,"year")
	check(s.apply_cycle(0,[1,2],cycle,11,"year",preview),"confirm")
	check(b.plan[10]=="bow" and b.plan[15]=="bow" and b.plan[14]=="rest","repeat without shifting after exams")
	check(a.plan==before.group[0].plan,"unchosen student preserved")
	for week in [1,10,13,26,39,52]:
		check(b.plan[week-1]==before.group[1].plan[week-1],"past and exam preserved "+str(week))

func studies():
	var s=school()
	var g=s.g
	var a=g.group[0]
	var b=g.group[1]
	var c=g.group[2]
	a.injury=1
	a.fatigue=73
	b.plan[0]="trial"
	c.plan[0]="rest"
	s.advance([c.id],false)
	check(a.studies.size()==1 and a.studies[0].recovering and a.studies[0].course=="rest","injury overrides lesson")
	check(b.studies[0].course in School.WEAPONS and b.studies[0].planned=="trial","actual cross-training weapon")
	check(c.studies[0].field and not c.studies[0].win and c.studies[0].course==c.weapon,"failed expedition still teaches")
	var recorded=b.studies.duplicate(true)
	b.plan[0]="body"
	b.levels[b.weapon]+=1
	check(b.studies==recorded,"immutable history")
	var file="user://term_test_%d.save"%OS.get_process_id()
	a.erase("studies")
	var resumed=School.new()
	check(s.save_game(file) and resumed.resume(file),"resume")
	DirAccess.remove_absolute(file)
	g=resumed.g
	a=g.group[0]
	b=g.group[1]
	check(b.studies==recorded and not a.get("studies",[]),"preserve real history; no backfill")
	a.plan[1]=a.weapon
	for skill in resumed.skills.values():
		if skill.group==a.weapon and skill.id not in a.known:
			a.levels[a.weapon]=90
			a.xp[skill.id]=skill.need-1
	var start=a.known.size()
	resumed.advance()
	check(a.studies.size()==1 and a.studies[0].week==2,"migrated history starts on next completed week")
	check(a.known.size()>start and a.studies[0].learned==a.known.slice(start),"exact new skills")
	g.week=13
	g.event={}
	resumed.advance()
	check(a.studies.size()==1,"pending exam does not log")
	resumed.advance(g.group.map(func(p):return p.id))
	check(a.studies.size()==2 and a.studies.back().exam and a.studies.back().field,"resolved exam logged once")

func _initialize():
	run.call_deferred()

func run():
	copying()
	studies()
	var editor=Editor.new()
	editor.s=school()
	editor.g=editor.s.g
	root.add_child(editor)
	editor.go("pattern")
	await process_frame
	await process_frame
	check(editor.buttons.size()>20,"editor buttons")
	editor.term_targets=[0,2]
	editor.term_first=1
	editor._read_cycle(1)
	editor.term_courses=["faith","spirit","body","rest"]
	editor.term_preview=editor.s.preview_cycle(0,[0,2],editor.term_courses,1,"once")
	editor.queue_redraw()
	await process_frame
	await process_frame
	check(editor.buttons.size()>=4,"confirmation screen")
	editor._apply_schedule()
	check(editor.mode=="student" and editor.g.group[2].plan[0]=="faith","editor confirms without touching real save")
	editor.s.advance()
	editor.go("journal")
	await process_frame
	await process_frame
	check(editor.buttons.size()>=7,"education record screen")
	editor.free()
	print("Term checks ",checks,", failures ",failures)
	quit(int(failures>0))
