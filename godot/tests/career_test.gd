extends SceneTree

const School=preload("res://school.gd")
const Career=preload("res://career.gd")
var file="user://career_%d.save"%OS.get_process_id()
var checks=0
var failures=0

func check(ok,message):
	checks+=1
	if not ok:
		failures+=1
		push_error(message)

func restore(s):
	var copy=School.new()
	check(s.save_game(file) and copy.resume(file),"save and reload")
	DirAccess.remove_absolute(file)
	return copy

func enrolled(s):
	s.g.selected=[0,9,18]
	check(s.enroll(),"enroll")

func graduate():
	var s=School.new()
	s.new_game(1007)
	enrolled(s)
	s.g.week=53
	s.assign("royal")
	s.assign("royal")
	s.assign("north")
	enrolled(s)
	return s

# The school owns week settlement. Skip combat playback here and submit all
# three students for each quarterly practical.
func through(s,week):
	var g=s.g
	while g.week<=week:
		if g.event: s.resolve_event(2)
		s.advance(g.group.map(func(p):return p.id) if g.week%13==0 else [])

func test_career():
	var s=graduate()
	var g=s.g
	var a=g.alumni.back()
	var c=a.career
	var diploma=a.yearbook.duplicate(true)
	check(c.weeks==0 and not Career.is_veteran(a) and not s.can_escort(a),"no experience on graduation")
	through(s,19)
	check(g.alumni.all(func(x):return not Career.is_veteran(x)),"no early veteran")
	var copy=restore(s)
	through(s,36)
	through(copy,36)
	check(g==copy.g,"replay preserves personal outcomes and world changes")
	check(Career.is_veteran(a) and c.wins>=Career.VETERAN_WINS and s.can_escort(a),"experienced graduate can escort")
	check(not Career.can_teach(a) and a.until>0,"guild contract in force")
	if g.event: s.resolve_event(2)
	check(s.select_escort(a) and g.offers.all(func(o):return o.mentor.id==a.p.id),"chosen mentor")
	through(s,52)
	check(a.path=="free" and not a.until and c.weeks==52 and Career.can_teach(a),"contract expires at 52 weeks")
	check(c.injuries and not a.p.injury and a.history.any(func(x):return x.contains("재활 완료")),"injury and recovery")
	check(c.level_gain>0 and is_equal_approx(a.p.levels[c.specialty],diploma.levels[c.specialty]+c.level_gain),"weapon growth")
	check(c.stat_gain>0 and a.p.stats!=diploma.stats,"attribute growth")
	check(a.yearbook==diploma and c.original_path=="royal","immutable diploma")
	check(c.achievements.count("베테랑 인정")==1 and a.history.any(func(x):return x.contains("길드 계약 만료")),"achievements and transition")
	check(not s.can_hire(a) and not Career.hire(a,g),"independence required")
	s.assign("royal")
	s.assign("royal")
	s.assign("teacher")
	enrolled(s)
	check(g.year==3 and s.can_hire(a),"eligible on third intake")
	var gold=g.gold
	g.gold=Career.HIRE_COST-1
	check(not s.hire_teacher(a) and a.path=="free","no unaffordable hire")
	g.gold=gold
	check(s.hire_teacher(a) and not s.hire_teacher(a) and g.gold==gold-Career.HIRE_COST,"hire once")
	check(a.path=="teacher" and not s.can_escort(a) and not g.has("escort_id"),"teacher released from escort")
	var direct=g.alumni.front()
	check(Career.bonus(direct)==0.04 and Career.bonus(a)==0.08,"experienced specialist")
	check(is_same(Career.specialist(g,c.specialty),a) and not Career.specialist(g,"rest"),"best matching teacher only")
	var student=g.group.front()
	var without=restore(s)
	without.g.alumni.back().career.specialty="other"
	s.rng.seed=27
	without.rng.seed=27
	var note=s.study(student,c.specialty)
	without.study(without.g.group.front(),c.specialty)
	check(note.contains(a.p.name) and c.pupils[student.id]==student.name,"named teacher and pupil")
	check(student.levels[c.specialty]>without.g.group.front().levels[c.specialty],"teaching raises actual skill gain")
	check(restore(s).g==g,"employment, student and diploma survive save")

func test_world():
	var s=graduate()
	var g=s.g
	var hero=g.alumni.front()
	hero.path="hero"
	hero.until=0
	var other=g.alumni.back()
	other.path="east"
	var teacher=g.alumni[1]
	teacher.path="teacher"
	teacher.until=0
	teacher.career.region=-1
	var gold=g.gold
	var reversed=g.duplicate(true)
	var reports=0
	reversed.alumni.reverse()
	for week in range(1,41):
		g.week=week
		reversed.week=week
		var before_trade=g.trade.duplicate()
		Career.weekly(g)
		Career.weekly(reversed)
		var affected=0
		for i in 4: affected+=absi(before_trade[i]-g.trade[i])
		if affected>1: check(false,"one regional report per week")
		reports+=affected
	reversed.alumni.reverse()
	check(g==reversed,"archive order cannot change mission rolls")
	check(reports>0 and g.alumni.any(func(x):return x.history.any(func(line):return line.contains("교역 "))),"regional effects documented in activity log")
	check(other.career.region==1 and other.career.activity in Career.TASKS.east,"east expedition")
	check(teacher.career.missions==0 and teacher.career.lessons==10 and teacher.career.activity in Career.TASKS.teacher,"campus duties")
	check(g.trade!=[50,50,50,50] and g.gold==gold+80,"world outcomes and fixed four-week hero pay")
	var before=g.duplicate(true)
	check(not Career.weekly(g) and before==g,"same week cannot pay or resolve twice")
	for year in range(3,9):
		g.year=year
		for week in range(1,53):
			g.week=week
			Career.weekly(g)
	check(g.alumni.all(func(x):return x.career.level_gain==Career.LEVEL_CAP and x.career.stat_gain<=Career.STAT_CAP and x.p.stats.values().max()<=20),"lifetime caps")
	check(g.trade.max()<=Career.SUPPORT_LIMIT and g.trust.max()<=Career.SUPPORT_LIMIT,"limited long-term regional bonuses")
	check(teacher.career.achievements.count("모범 교관")==1 and not Career.is_veteran(teacher),"classroom credit distinct from field wins")

func test_escort():
	var s=graduate()
	var g=s.g
	var a=g.alumni.front()
	a.path="hero"
	a.until=0
	var c=a.career
	for week in range(1,22):
		g.week=week
		var success=week<=4 or week==21
		var first=Career.escort(a,g,success)
		if success: Career.grow(a)
		if not first or Career.escort(a,g,true): check(false,"one escort per expedition")
		Career.weekly(g)
		if week==20: check(not Career.is_veteran(a),"time alone cannot grant veteran status")
	check(c.escorts==21 and c.escort_wins==5 and c.missions==0,"escort replaces that week's assignment")
	check(Career.is_veteran(a) and c.level_gain==5 and "후배 원정 5회 인솔" in c.achievements,"credit for successful escorts")
	a.p.injury=2
	g.week=22
	Career.weekly(g)
	check(not s.can_escort(a) and a.p.injury==1,"unavailable while injured")
	g.week=23
	Career.weekly(g)
	check(s.can_escort(a) and not a.p.injury,"available after full recovery")

func test_migration():
	var s=graduate()
	var g=s.g
	g.version=16
	g.week=53
	s.assign("royal")
	for a in g.alumni: a.erase("career")
	var old=g.alumni.back()
	old.erase("yearbook")
	old.path="free"
	old.until=0
	old.history.push_front("2기 52주   길드 계약 만료")
	var before=old.duplicate(true)
	var loaded=restore(s)
	var legacy=loaded.g.alumni.back()
	check(legacy.career.weeks==52 and legacy.career.missions==0 and not Career.is_veteran(legacy),"count prior service without fictitious victories")
	check(legacy.history==before.history and not legacy.has("yearbook") and legacy.p==before.p,"pre-yearbook records and stats preserved")
	check(loaded.g.alumni.front().career.weeks==0,"mid-graduation migration")
	var snapshot=loaded.g.duplicate(true)
	Career.weekly(loaded.g)
	check(loaded.g==snapshot and restore(loaded).g==snapshot,"no week 53 activity or repeated migration")

func _initialize():
	test_career()
	test_world()
	test_escort()
	test_migration()
	print("Career checks ",checks,", failures ",failures)
	quit(int(failures>0))
