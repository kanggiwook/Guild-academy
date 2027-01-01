extends RefCounted

const VETERAN_WEEKS=20
const VETERAN_WINS=5
const TEACH_WEEKS=52
const HIRE_COST=120
const LEVEL_CAP=20
const STAT_CAP=12
const SUPPORT_LIMIT=70

const REGIONS=["물안개 수로","별빛 유적","서리 고개","황혼 성채"]
# Each contract has a home region, two useful attributes and a commendation.
const POSTS={
	"royal":[3,"방어","협동","왕립 근위 훈장"],
	"north":[2,"지구력","기동","설산의 파수꾼"],
	"east":[1,"제어","감응","별빛 탐사 휘장"],
	"hero":[0,"판단","협동","아카데미의 방패"],
	"free":[-1,"민첩","정밀","길잡이 휘장"],
	"teacher":[-1,"집중","판단","모범 교관"]
}
const TASKS={
	"royal":["왕실 사절 호위","국경 초소 수비","보급로 확보","근위대 합동 작전"],
	"north":["조난자 수색","눈사태 현장 구조","봉화대 탈환","설원 순찰"],
	"east":["석판 해독","봉인 조사","유물 발굴","탐사대 구출"],
	"hero":["실습로 정찰","야영지 확보","교재 수송","견습대 호위"],
	"free":["상단 호위","의약품 수송","실종자 수색","마물 소탕"],
	"teacher":["기초 동작 시범","실습 평가","훈련 교본 집필","개인 전술 지도"]
}

# Legacy records report tasks, not their outcomes. Preserve time served but
# never infer wins, award retroactive growth or replay world changes.
static func initialise(a,g):
	if a.has("career"): return
	a.merge({"path":"free","until":0,"history":[]})
	var report=a.get("yearbook",{})
	var year=report.get("year",int(a.p.id.get_slice("_",0).trim_prefix("s")))
	var last=(g.year-1)*52+g.week-1
	var weeks=maxi(0,last-year*52) if year>0 else 0
	a.career={"original_path":report.get("path",a.path),"specialty":a.p.weapon,
		"weeks":weeks,"last_week":last,"missions":0,"wins":0,"injuries":0,
		"escorts":0,"escort_wins":0,"escort_week":0,"pupils":{},"lessons":0,
		"level_gain":0.0,"stat_gain":0,"veteran":false,"achievements":[],
		"region":POSTS[a.path][0],"activity":"수업 준비" if a.path=="teacher" else "임무 대기"}

static func is_veteran(a):
	return a.career.veteran

static func can_teach(a):
	return a.path in ["free","hero"] and not a.until and not a.p.injury \
		and is_veteran(a) and a.career.weeks>=TEACH_WEEKS

static func _write(a,g,text):
	a.history.push_front("%d기 %02d주   %s"%[g.year,mini(52,g.week),text])

static func _award(a,g,title):
	if title in a.career.achievements: return
	a.career.achievements.push_front(title)
	_write(a,g,"공적  ·  "+title)

static func hire(a,g):
	if g.quota<4 or g.gold<HIRE_COST or g.trip or g.event: return false
	if not g.alumni.any(func(entry):return is_same(entry,a)) or not can_teach(a): return false
	g.gold-=HIRE_COST
	a.path="teacher"
	a.career.region=-1
	a.career.activity="수업 준비"
	_award(a,g,"모교 교관 부임")
	return true

static func bonus(a):
	if not a or a.path!="teacher" or a.p.injury: return 0.0
	return 0.08 if is_veteran(a) else 0.04

static func specialist(g,course):
	var teacher={}
	for a in g.alumni:
		if a.path=="teacher" and a.career.specialty==course and bonus(a)>bonus(teacher):
			teacher=a
	return teacher

# The school settles one actual expedition at its end. Its rooms never
# produce extra world assignments or multiple weeks of service.
static func escort(a,g,success):
	var c=a.career
	var now=(g.year-1)*52+g.week
	if c.escort_week==now: return false
	c.escort_week=now
	c.escorts+=1
	c.escort_wins+=int(success)
	if c.escort_wins==1: _award(a,g,"후배와 첫 승리")
	if c.escorts==5: _award(a,g,"후배 원정 5회 인솔")
	return true

# Field work, practical instruction and expeditions share one lifetime cap.
static func grow(a):
	var c=a.career
	var p=a.p
	var gains=[]
	if c.level_gain<LEVEL_CAP:
		c.level_gain+=1.0
		p.levels[c.specialty]=snappedf(p.levels[c.specialty]+1.0,0.1)
		gains.append("숙련 +1")
	if c.stat_gain<STAT_CAP and (c.wins+c.escort_wins+c.lessons)%2==0:
		var post=POSTS[a.path]
		var stats=[post[1],post[2]]
		if c.stat_gain%2: stats.reverse()
		stats.append_array(["협동","판단","회복력"])
		for key in stats:
			if p.stats[key]>=20: continue
			p.stats[key]+=1
			c.stat_gain+=1
			gains.append(key+" +1")
			break
	return "  ·  ".join(gains)

static func _region(a,g,rng):
	if a.path in ["north","east","royal"]: return POSTS[a.path][0]
	# Independent adventurers favour places under pressure.
	var best=0
	var score=-INF
	for i in 4:
		var need=g.world[i]*5+(100-g.trade[i]-g.trust[i])*0.1+rng.randi_range(0,18)
		if need>score:
			best=i
			score=need
	return best

static func _mission(a,g,now,changes):
	var c=a.career
	var p=a.p
	var post=POSTS[a.path]
	var rng=RandomNumberGenerator.new()
	rng.seed=hash([g.seed,p.id,now,"career"])
	c.activity=TASKS[a.path][rng.randi_range(0,3)]
	if a.path=="teacher":
		c.lessons+=1
		if c.lessons==5: _award(a,g,post[3])
		var gain=grow(a)
		_write(a,g,c.activity+" 완료"+("  ·  "+gain if gain else ""))
		return
	var r=_region(a,g,rng)
	c.region=r
	c.missions+=1
	var skill=minf(15,p.levels[c.specialty]/3.0)+(p.stats[post[1]]+p.stats[post[2]])*0.5
	var local=(g.trade[r]+g.trust[r]-100)*0.1-g.world[r]*4
	var won=rng.randf_range(0,100)<clampf(67+skill+local,50,94)
	var result=REGIONS[r]+"  ·  "+c.activity
	if won:
		c.wins+=1
		if c.wins==1: _award(a,g,"첫 임무 완수")
		if c.wins==5: _award(a,g,post[3])
		if c.wins==20: _award(a,g,"임무 20회 완수")
		if g.world[r]==5: _award(a,g,"위험 지역 돌파")
		var gain=grow(a)
		result+=" 성공"+("  ·  "+gain if gain else "")
	else:
		result+=" 철수"
		if rng.randi_range(1,100)<=55-p.stats["회복력"]+g.world[r]*3:
			p.injury=rng.randi_range(2,4)
			c.injuries+=1
			result+="  ·  부상 %d주"%p.injury
			c.activity="부상 재활"
	_write(a,g,result)
	changes.append({"entry":a,"region":r,"delta":1 if won else -1})

# One regional report each week. Use a separate draw so archive order cannot
# change the outcome, and leave exceptional prosperity to the director.
static func _regional_report(g,now,changes):
	if not changes: return
	changes.sort_custom(func(x,y):return x.entry.p.id<y.entry.p.id)
	var report=changes[hash([g.seed,now,"region"])%changes.size()]
	var r=report.region
	var delta=report.delta
	var shifts=[]
	var danger=clampi(g.world[r]-delta,1,5)
	if danger!=g.world[r]:
		g.world[r]=danger
		shifts.append("위험도 %+d"%-delta)
	for key in ["trade","trust"]:
		if delta>0 and g[key][r]>=SUPPORT_LIMIT: continue
		if delta<0 and g[key][r]==0: continue
		g[key][r]+=delta
		shifts.append(("교역" if key=="trade" else "신뢰")+" %+d"%delta)
	if shifts: _write(report.entry,g,REGIONS[r]+"  ·  "+", ".join(shifts))

static func _advance(a,g,now,changes,notes):
	var c=a.career
	if now<=c.last_week: return
	c.last_week=now
	c.weeks+=1
	var selected=g.get("escort_id","")==a.p.id
	if a.path=="hero" and g.week%4==0: g.gold+=8
	if a.p.injury:
		a.p.injury-=1
		if not a.p.injury:
			c.activity="임무 복귀"
			_write(a,g,"재활 완료  ·  임무 복귀")
			if selected: notes.append(a.p.name+"  ·  재활 완료  /  동행 복귀")
	elif c.escort_week!=now and now%4==hash([g.seed,a.p.id])%4:
		_mission(a,g,now,changes)
		if selected and a.p.injury: notes.append("%s  ·  부상으로 %d주간 동행 불가"%[a.p.name,a.p.injury])
	if a.until>0 and a.until<=now:
		a.path="free"
		a.until=0
		_write(a,g,"길드 계약 만료  ·  자유 모험가 전환")
		notes.append(a.p.name+"  ·  길드 계약 만료")
	if not c.veteran and c.weeks>=VETERAN_WEEKS and c.wins+c.escort_wins>=VETERAN_WINS:
		c.veteran=true
		_award(a,g,"베테랑 인정")
		notes.append(a.p.name+"  ·  베테랑 인정")
	if not c.get("notified",false) and can_teach(a):
		c.notified=true
		notes.append(a.p.name+"  ·  모교 교관 지원 가능")

static func weekly(g):
	var notes:Array[String]=[]
	if g.week<1 or g.week>52: return notes
	var now=(g.year-1)*52+g.week
	var changes=[]
	for a in g.alumni:
		initialise(a,g)
		_advance(a,g,now,changes,notes)
	_regional_report(g,now,changes)
	return notes
