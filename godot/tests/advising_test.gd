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
	test_distinct()
	test_field_goal()
	test_final_term()
	print("Advising checks ",checks,", failures ",failed)
	quit(int(failed>0 or checks<100))

const FONT=preload("res://art/kr.otf")
func width(text,size):
	return FONT.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x

func check_fit(request):
	var lines=1
	var text=""
	for word in ("“%s”"%request.quote).split(" "):
		if width(text+" "+word,22)>858:
			lines+=1
			text=""
		text+=(" " if text else "")+word
	check(lines<=2,"counsel quote fits")
	check(request.options.size()==3 and request.options.back().key=="listen","always two goals and a listening option")
	for choice in request.options:
		check(width(choice.title,18)<=245,"weekly and counsel titles fit "+choice.title)
		check(width(choice.hint,16)<=490,"goal hint fits "+choice.hint)

func test_distinct():
	var s=intake()
	var g=s.g
	var quotes=[]
	for i in 3:
		var p=g.group[i]
		p.advice.voice="동료애"
		p.weapon="sword"
		p.plan[i]="sword"
		g.week=i+2
		s.learn(p,s.skills.overhead)
		A.weekly(g,s.skills)
		var r=p.advice.request
		check_fit(r)
		check("내려찍기" in r.quote and r.quote not in quotes,"same skill and temperament, distinct voices")
		quotes.append(r.quote)
		A.respond(p,g.week,2)
	for p in g.group:
		p.advice.goal={"title":"마력 키우기","state":"met","key":"magic"}
		p.advice.reviews=[{"title":"마력 키우기","state":"met"}]
		p.advice.last_options=["마력 키우기","검 집중 훈련"]
		p.talent="마력"
		p.fatigue=12
		p.plan.fill("control")
		p.chronicle.casts.clear()
		p.stats["협동"]=1
	for week in [15,16,17]:
		g.week=week
		A.weekly(g,s.skills)
	for p in g.group:
		var r=p.advice.request
		check_fit(r)
		check(r.options[0].key=="cast" and r.options[0].id=="overhead","recent usable skill first")
		check(r.options[1].key=="class" and r.options[1].id=="drill","addresses a real weakness")
		check("마력 키우기" in r.quote and "내려찍기" in r.quote,"previous achievement and technique recalled")
		check("마력 키우기" not in p.advice.last_options and "검 집중 훈련" not in p.advice.last_options,"exclude both prior suggestions")

func test_field_goal():
	var s=intake()
	var g=s.g
	var p=g.group[0]
	p.weapon="sword"
	p.fatigue=0
	s.learn(p,s.skills.overhead)
	s.learn(p,s.skills.rain)
	s.learn(p,s.skills.mend)
	g.week=16
	A.weekly(g,s.skills)
	check(p.advice.request.options[0].id=="overhead","ignores conditional heal and incompatible bow")
	A.respond(p,16,0)
	A.combat(g,[{"id":p.id,"cast_counts":{"overhead":0}},{"id":g.group[1].id,"cast_counts":{"overhead":1}}],true)
	g.week=17
	A.weekly(g,s.skills)
	check(not p.advice.goal.done,"another student's cast gives no credit")
	var units=[{"id":p.id,"cast_counts":{"overhead":3}}]
	g.week=26
	A.combat(g,units,false)
	A.combat(g,units,true)
	check(p.advice.reviews.is_empty(),"exam retries cannot settle twice")
	g.week=27
	A.weekly(g,s.skills)
	A.weekly(g,s.skills)
	check(p.advice.reviews.size()==1 and p.advice.trust==55 and p.advice.goal.done==1,"first cast credited once")
	p.chronicle.casts.overhead=4
	p.chronicle.mastery.overhead=72
	p.advice.erase("last_options")
	g.week=30
	A.weekly(g,s.skills)
	var r=p.advice.request
	check_fit(r)
	check(r.options[0].key=="mastery" and "4회" in r.quote,"prior use recalled after legacy load")
	A.respond(p,30,0)
	p.plan[29]="sword"
	s.advance()
	check(p.advice.goal.state=="met","weapon class advances technique mastery")
	p.chronicle.mastery.overhead=100
	check(A._technique(p,s.skills,false).get("id")!="overhead","no capped mastery goal")

func test_final_term():
	var s=intake()
	var g=s.g
	var p=g.group[0]
	g.week=50
	p.stats["제어"]=0
	p.plan[49]="control"
	p.plan[50]="control"
	p.advice.last_options=["회복에 집중","검 집중 훈련"]
	A.weekly(g,s.skills)
	var r=p.advice.request
	check_fit(r)
	check(r.expires==50 and r.due==52,"late enrolment uses actual remaining weeks")
	check(r.options[0].key=="class" and r.options[0].id=="control","late two-week course")
	check(r.options.all(func(o):return o.need<=2 and o.key!="magic"),"no three-week goals at deadline")
	A.respond(p,g.week,0)
	s.advance()
	check(p.advice.goal.done==1,"first actual lesson")
	s.advance()
	check(p.advice.goal.state=="met","completed before final exam")
	s.advance(g.group.map(func(person):return person.id))
	check(g.week==53 and not A.pending(p) and p.advice.reviews.size()==1,"no graduate invitation")
