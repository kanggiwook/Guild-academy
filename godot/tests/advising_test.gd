extends SceneTree
const A=preload("res://advising.gd")
const School=preload("res://school.gd")
var checks=0
var failed=0

func check(ok,message):
	checks+=1
	if ok: return
	failed+=1
	printerr("Failed: ",message)

func intake():
	var school=School.new()
	school.new_game(1007)
	school.g.selected=[0,1,9]
	check(school.enroll(),"admission")
	for p in school.g.group:
		A.initialise(p)
	return school

func test_year():
	var s=intake()
	var g=s.g
	var invitations=[0,0,0]
	var before=g.group[2].mood
	for week in range(1,53):
		g.week=week+1
		A.weekly(g,s.skills)
		var snapshot=g.group.duplicate(true)
		check(not A.weekly(g,s.skills) and snapshot==g.group,"weekly settlement only once")
		for i in 3:
			var p=g.group[i]
			if not A.pending(p) or p.advice.request.week!=g.week: continue
			invitations[i]+=1
			check(not A.respond(p,g.week,3),"invalid response cannot spend invitation")
			if i==2: continue
			var choice=2 if i==1 else 0
			check(A.respond(p,g.week,choice)!="","answer accepted")
			check(A.respond(p,g.week,choice)=="","one response only")
	for i in 3:
		var p=g.group[i]
		check(invitations[i]==4 and not A.pending(p),"four conversations, none pending at graduation")
		check(A.career(p) in School.PATHS,"known graduation path")
		check(p.advice.memories.size()<=16,"memory bounded")
	check(g.group[0].advice.reviews.size()==4 and g.group[0].advice.reviews.any(func(item):return item.state=="miss"),"unmet deadlines evaluated")
	check(g.group[1].advice.trust==57 and g.group[1].advice.reviews.size()==4,"listening")
	check(g.group[2].advice.trust==45 and g.group[2].mood==before,"no penalty for ignoring invitations")

func test_observations():
	var s=intake()
	var g=s.g
	var p=g.group[0]
	var q=g.group[1]
	var absent=g.group[2]
	var units=[{"id":p.id,"side":0,"highlight":{"kind":"guard","ally":q.name}},{"id":q.id,"side":0},{"side":1,"id":"enemy"}]
	g.trip={"room":0}
	A.combat(g,units,true)
	A.combat(g,units,true)
	check(p.advice.bonds[q.id].outings==1 and q.advice.bonds[p.id].score==22,"one shared week even across multiple rooms")
	check(p.advice.bonds[q.id].protected==1 and q.advice.bonds[p.id].saved==1,"reciprocal memories")
	check(absent.advice.bonds.is_empty() and absent.advice.memories.is_empty(),"no credit for absentee")
	g.week=2
	A.weekly(g,s.skills)
	check(A.pending(p) and q.name in p.advice.request.quote,"recalled a real ally")
	check(p.advice.request.options[0].key=="pair" and p.advice.request.options[0].id==q.id,"same partner proposed")
	A.respond(p,g.week,0)
	var initial=p.mood
	for week in [2,3]:
		A.combat(g,units,false)
		g.week=week+1
		A.weekly(g,s.skills)
		check(p.advice.goal.done==week-1,"progress counts post-acceptance weeks")
	check(p.advice.goal.state=="met" and p.advice.trust==55,"goal reached")
	check(p.mood==initial+8,"two friendship thresholds and a successful goal")
	check(q.advice.memories.any(func(m):return p.name in m.text),"protected student remembers")

func test_save():
	var s=intake()
	var p=s.g.group[0]
	p.plan[0]="rest"
	s.g.week=2
	A.weekly(s.g,s.skills)
	check(p.advice.request.options[0].key=="rest","rest proposed after rest week")
	var copy=bytes_to_var(var_to_bytes(p))
	A.initialise(copy)
	check(copy==p and A.pending(copy),"pending choice survives save")
	A.respond(copy,2,0)
	s.g.group[0]=copy
	copy.plan[1]="rest"
	copy.plan[2]="rest"
	for week in [3,4]:
		s.g.week=week
		A.weekly(s.g,s.skills)
	check(copy.advice.goal.state=="met" and copy.advice.reviews[0].week==3,"rest goal verified")
	copy.erase("advice")
	A.initialise(copy)
	check(not A.pending(copy) and copy.advice.trust==45,"legacy students have a safe baseline")

func test_school_integration():
	var s=intake()
	var p=s.g.group[0]
	p.plan[0]="trial"
	s.advance()
	var actual=p.studies[0].course
	check(actual in School.WEAPONS and School.WEAPONS[actual] in p.advice.memories[0].text,"actual weapon, not planned lesson")
	check(A.pending(p) and p.advice.memories.front().week==1,"school settles weekly once")
	var path="user://counsel_%d.save"%OS.get_process_id()
	var copy=School.new()
	check(s.save_game(path) and copy.resume(path) and copy.g.group[0].advice==p.advice,"school save and load")
	DirAccess.remove_absolute(path)
	p.injury=1
	s.advance()
	check("부상 회복" in p.advice.memories.front().text and p.advice.rests==1,"recovery recorded accurately")
	s=intake()
	p=s.g.group[0]
	p.plan[0]="control"
	p.plan[1]="control"
	p.plan[2]="spirit"
	p.plan[3]="faith"
	s.advance()
	A.respond(p,2,0)
	for i in 3:
		if s.g.event: s.resolve_event(0)
		s.advance()
	check(p.advice.goal.key=="magic" and p.advice.goal.state=="met","mana goal follows actual growth")

func _initialize():
	test_year()
	test_observations()
	test_save()
	test_school_integration()
	print("Advising checks ",checks,", failures ",failed)
	quit(int(failed>0 or checks<100))
