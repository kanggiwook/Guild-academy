extends SceneTree
const School=preload("res://school.gd")
var checks=0
var failures=0

class Report extends "res://weekly.gd":
	var can_save=true
	var saves=0
	func commit():
		saves+=1
		return can_save
	func _draw():
		buttons.clear()
		if mode=="weekly": week_review()

func check(ok,message):
	checks+=1
	if not ok:
		failures+=1
		push_error(message)

func refresh(view):
	view.queue_redraw()
	await process_frame
	await process_frame
	for hit in view.buttons:
		check(Rect2(0,0,1440,900).encloses(hit[0]),"control inside viewport")

func tap(view,point):
	for i in range(view.buttons.size()-1,-1,-1):
		if view.buttons[i][0].has_point(point):
			var action=view.buttons[i][1]
			view.buttons.clear()
			action.call()
			return true
	return false

func _initialize(): run.call_deferred()

func run():
	var v=Report.new()
	var s=v.s
	s.new_game(1009)
	var g=s.g
	v.g=g
	g.selected=[0,1,9]
	check(s.enroll(),"admission")
	root.add_child(v)
	v.touch_ui=true
	v.go("weekly")
	await refresh(v)
	check(v._weekly_rows(1,0).is_empty(),"no fictional results before teaching")
	var p=g.group[0]
	var q=g.group[1]
	p.weapon="sword"
	p.plan[0]="sword"
	p.levels.sword=35.0
	for id in ["cleave","rush","jab","rend","flurry","mend"]: s.learn(p,s.skills[id])
	p.decks.sword=["cleave","rush","jab"]
	p.focus="overhead"
	p.xp.overhead=s.skills.overhead.need-1
	q.focus="shieldWall"
	q.plan[0]="shield"
	s.advance()
	var row=v._week_entry(p,1)
	check(row.focus=="overhead" and row.focus_gain==1 and not p.focus,"focus before completion survives learning")
	check("습득 완료" in v._week_focus_result(row),"focus completion")
	check(v._week_entry(q,1).focus_gain>0 and q.focus=="shieldWall","focus still training")
	check("학습 +" in v._week_focus_result(q.studies[0]),"ongoing progress")
	check(School.Advising.pending(p),"learner has a pending conversation")
	var snapshot=g.duplicate(true)
	v.go("weekly")
	await refresh(v)
	check(snapshot==g,"report does not move time, skills or relationships")
	var new_items=v._weekly_rows(1,0)
	var last=new_items.filter(func(item): return item.student==0 and item.skill.id=="overhead")
	check(last.size()==1 and last.front().status=="보관 중","newly learned but not in active deck")
	check(v._weekly_rows(4,1).size()==new_items.size() and v._weekly_rows(5,1).is_empty(),"four-week boundary")
	check(tap(v,Vector2(580,418)) and v.who==1 and v.mode=="skills" and v.element=="shield","focus opens correct element")
	var sorted=s.skills.values().filter(func(a):return a.element=="shield")
	sorted.sort_custom(func(a,b):return a.need<b.need)
	check(v.page==floori(sorted.find(s.skills.shieldWall)/4.0),"catalogue focus page")
	v.go("weekly")
	await refresh(v)
	check(tap(v,Vector2(290,519)) and v.who==0 and v.mode=="counsel","open correct counselling record")
	v._week_equip(0,"overhead")
	check(v.who==0 and v.mode=="skills" and v.pending_skill=="overhead" and v.page==1,"full deck waits for replacement on correct learned page")
	check(g==snapshot and v.saves==0,"no automatic replacement")
	p.decks.sword=["cleave"]
	v._week_equip(0,"mend")
	check(v.edit_slot==1 and not v.pending_skill and p.decks.sword==["cleave"],"empty slot selected without replacing")
	s.learn(p,s.skills.pierce)
	p.studies[0].learned.append("pierce")
	check(v._weekly_rows(1,0).any(func(item):return item.skill.id=="pierce" and not item.available),"incompatible weapon distinguished")
	v.go("weekly")
	v._week_select(1,0)
	v._week_equip(0,"pierce")
	await refresh(v)
	check(v.weekly_switch and v.buttons.size()==2,"only confirmation buttons active")
	check(tap(v,Vector2(420,545)) and p.weapon=="sword" and not v.weekly_switch,"cancel keeps weapon")
	v._week_equip(0,"pierce")
	v.can_save=false
	v._week_equip(0,"pierce",true)
	check(p.weapon=="sword" and v.mode=="weekly","failed save rolls back weapon")
	v.can_save=true
	v._week_equip(0,"pierce",true)
	check(p.weapon=="spear" and v.mode=="skills" and p.decks.sword==["cleave"],"confirmed switch preserves other deck")
	check(v._weekly_rows(1,0).any(func(item):return item.skill.id=="pierce" and item.slot==p.decks.spear.find("pierce") and item.slot>=0),"live deck status")
	v.touch_ui=false
	p.weapon="sword"
	p.erase("studies")
	q.studies[0].erase("focus")
	q.studies[0].erase("focus_gain")
	check(v._week_focus_result(q.studies[0]).is_empty(),"older lessons lack focus snapshots")
	v.go("weekly")
	await refresh(v)
	check(v._week_entry(p,1).is_empty(),"missing history stays empty")
	check(tap(v,Vector2(812,618)) and v.weekly_filter==2,"storage filter")
	await refresh(v)
	check(v._weekly_rows(1,2).any(func(item):return item.skill.id=="overhead" and item.week==0),"legacy storage without invented dates")
	check(tap(v,Vector2(1340,620)) and v.page==1,"storage pagination")
	await refresh(v)
	for skill in s.skills.values():
		var lines=v._week_preview(skill.desc)
		check(lines.size()<=2,"two-line preview for "+skill.id)
		for text in lines: check(v.FONT.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x<=451,"wrapped preview width for "+skill.id)
	v.queue_free()
	print("Weekly report checks ",checks," failures ",failures)
	quit(int(failures>0 or checks<450))
