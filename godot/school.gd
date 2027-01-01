extends RefCounted

const Career = preload("res://career.gd")
const Affinity = preload("res://affinity.gd")
const Modules = preload("res://modules.gd")
const Milestones = preload("res://milestones.gd")
const Advising = preload("res://advising.gd")
const Research = preload("res://research.gd")
const Loadout = preload("res://loadout.gd")
const WEAPONS = {"sword":"검", "spear":"창", "bow":"활", "dagger":"단검", "axe":"도끼", "hammer":"망치", "shield":"방패", "staff":"지팡이"}
const MAGIC = {"fire":"화염", "storm":"번개", "ice":"냉기", "wind":"바람", "nature":"자연", "shadow":"암흑", "earth":"대지", "light":"빛"}
const AREAS = {"canal":"물안개 수로", "ruins":"별빛 유적", "pass":"서리 고개", "citadel":"황혼 성채"}
const COURSES = {"body":"체력 단련", "drill":"전술 훈련", "control":"마력 제어", "spirit":"정령 교감", "faith":"신앙 수련", "trial":"교차 실습", "rest":"휴식"}
const STATS = ["근력","민첩","지구력","회복력","정밀","균형","방어","기동","판단","집중","협동","의지","마력량","제어","감응","신앙"]
const FAMILIES = ["신체","기술","정신","마력"]
const LESSONS = {"sword":[5,4], "spear":[4,7], "bow":[9,4], "axe":[0,5], "dagger":[1,7], "hammer":[0,2], "shield":[6,11], "staff":[13,14], "body":[0,1,2,3], "drill":[8,10,6,7], "control":[12,13,9], "spirit":[14,12,4], "faith":[15,11,3]}
const TACTICS = {"adaptive":"균형", "flank":"측면 돌파", "kite":"거리 유지", "hold":"전열 수비"}
const PATHS = {"royal":"왕립 길드", "north":"북부 길드", "east":"동부 탐사단", "teacher":"아카데미 교관", "hero":"소속 모험가"}
const JOBS = [["밀수단의 숨은 부두","수문 아래의 울음","무너진 둑길"],["빛바랜 석판","묻힌 제단","발굴대의 실종"],["봉화대 탈환","눈보라 속 발자국","빙벽의 동굴"],["방벽 재건","황혼의 초소","고성의 지하실"]]
const VETS = [["에르만","shield",139,"hold"],["리엔","bow",140,"kite"],["이리스","staff",141,"adaptive"],["표르","axe",142,"flank"]]
const SAVE_PATH = "user://guild_17.save"
const SAVES = [SAVE_PATH,"user://guild_16.save","user://guild_15.save","user://guild_13.save","user://guild_12.save","user://guild_11.save","user://guild_10.save","user://guild_09.save"]

static func has_save_file():
	return SAVES.any(func(path):return FileAccess.file_exists(path))

var g = {}
var skills = {}
var names = {}
var incidents = {}
var rng = RandomNumberGenerator.new()
var notes = []

func _init():
	incidents = JSON.parse_string(FileAccess.get_file_as_string("res://events.json"))
	names = JSON.parse_string(FileAccess.get_file_as_string("res://names.json"))
	for skill in JSON.parse_string(FileAccess.get_file_as_string("res://skills.json")):
		skills[skill.id] = Modules.compile(skill)

func save_game(path=SAVE_PATH):
	var file = FileAccess.open(path+".tmp", FileAccess.WRITE)
	if not file: return false
	file.store_var(g)
	file.close()
	return DirAccess.rename_absolute(path+".tmp",path) == OK

func resume(path=SAVE_PATH):
	if path==SAVE_PATH:
		for candidate in SAVES:
			if FileAccess.file_exists(candidate):
				path=candidate
				break
	var file = FileAccess.open(path, FileAccess.READ)
	if not file: return false
	var data = file.get_var()
	if not data is Dictionary or data.get("version") not in [9,10,11,12,13,15,16,17]: return false
	var people=data.roster+data.group
	for item in data.alumni: people.append(item.p)
	for offer in data.offers+[data.trip]:
		if offer.get("mentor",{}): people.append(offer.mentor)
	for p in people:
		Loadout.migrate(p,skills,WEAPONS)
		if not p.has("trend"): p.trend=[p.levels.duplicate()]
	if not data.has("guides"): data.guides={}
	for p in people+data.guides.values():
		Research.initialise(p,data.seed)
		Affinity.initialise(p,data.seed)
		Research.upgrade(p)
		if p not in data.group: auto_evolve(p)
	for p in people: Advising.initialise(p)
	data.version=17
	g = data
	for a in g.alumni:
		Career.initialise(a,g)
	return true

func shuffle_copy(list):
	var values = list.duplicate()
	for i in range(values.size()-1,0,-1):
		var j = rng.randi_range(0,i)
		var swap = values[j]
		values[j] = values[i]
		values[i] = swap
	return values

func new_game(seed_value):
	g = {"version":17,"guides":{},"seed":seed_value,"year":1,"week":1,"gold":300,"renown":0,"quota":0,"group":[],"roster":[],"alumni":[],"world":[1,2,2,3],"trade":[50,50,50,50],"trust":[50,50,50,50],"pending":{},"used":[],"log":[],"build":[0,0,0],"event":{},"trip":{},"selected":[],"attempt":0,"offers":[],"paths":[]}
	intake()

func intake():
	rng.seed = g.seed + g.year * 91
	g.erase("rematch")
	g.group = []
	g.selected = []
	g.roster = []
	g.week = 1
	g.paths = []
	var faces = shuffle_copy(range(138))
	var origins = shuffle_copy(names.origins)
	var pool = [shuffle_copy(names.maleNames),shuffle_copy(names.femaleNames)]
	for i in 72:
		var weapons = shuffle_copy(WEAPONS.keys())
		var rates = shuffle_copy(["S","A","B","C","S","A","B","C"])
		var top = 9 if i%9 == 0 else rng.randi_range(9,14)
		var p = {"id":"s%d_%d"%[g.year,i],"name":pool[faces[i]%2].pop_back(),"face":faces[i],"origin":origins[i].replace("딸","견습생"),"cost":70+10*(top-9),"talent":FAMILIES[rng.randi_range(0,3)],"stats":{},"weapon":weapons[0],"levels":{},"seen":{},"apt":{},"known":[],"decks":{},"xp":{},"focus":"","mana":0.0,"merit":0,"mood":70,"fatigue":5,"injury":0,"plan":[],"tactic":"adaptive","record":[],"veteran":false}
		p.passive=Loadout.starter(p)
		for w in WEAPONS: p.decks[w]=[]
		for a in STATS: p.stats[a] = rng.randi_range(5,14)
		for j in 8:
			var w = weapons[j]
			p.levels[w] = float(top if j==0 else rng.randi_range(2,8))
			p.apt[w] = rates[j]
			p.seen[w] = 0
		for s in skills.values():
			if s.basic and s.group == p.weapon: learn(p,s)
		Research.initialise(p,g.seed)
		Advising.initialise(p)
		Affinity.initialise(p,g.seed)
		schedule(p,"balanced")
		p.trend=[p.levels.duplicate()]
		g.roster.append(p)

func budget():
	var left = mini(300,g.gold)
	for i in g.selected: left -= g.roster[i].cost
	return left

func enroll():
	if g.selected.size()!=3 or g.group: return false
	for i in g.selected:
		if i<0 or i>=g.roster.size() or g.selected.count(i)!=1: return false
	if budget()<0: return false
	for i in g.selected:
		g.roster[i].entry=Milestones.entry(g.roster[i])
		g.group.append(g.roster[i])
		g.gold -= g.roster[i].cost
	g.roster = []
	g.selected = []
	g.gold += 100
	log_entry("제%d기 입학식  ·  길드 운영 지원금 100 G"%g.year)
	offers()
	return true

func log_entry(msg):
	g.log.push_front("%d기 %02d주   %s"%[g.year,mini(g.week,52),msg])
	if g.log.size()>120: g.log.pop_back()

func schedule(p,kind):
	var w = p.weapon
	var pattern = {"balanced":[w,"body",w,"rest",w,"drill","control","rest",w,w,"drill","rest"],"focus":[w,w,w,"rest"],"magic":["control","spirit","faith","rest"],"scout":["trial",w,"trial","rest"]}[kind]
	p.plan.resize(52)
	for i in range(g.week-1,52):
		p.plan[i] = pattern[(i-g.week+1)%pattern.size()]

func learn(p,s):
	if s.id in p.known: return
	p.known.append(s.id)
	p.xp.erase(s.id)
	if p.focus==s.id: p.focus=""
	for w in p.decks:
		if s.group in [w,"magic"] and p.decks[w].size()<Loadout.LIMIT:
			p.decks[w].append(s.id)

func active_ids(p):
	return Loadout.sanitise(p,skills,p.weapon,p.decks.get(p.weapon,[]))

func veteran(v):
	var spec=Loadout.VETERANS[v[1]]
	var stats={}
	for a in STATS: stats[a]=15
	var id="vet_%s"%v[2]
	if not g.guides.has(id):
		var mentor={"id":id,"face":v[2],"name":v[0],"weapon":v[1],"tactic":v[3],"stats":stats,
			"known":spec.slice(1),"talent":FAMILIES[int(v[2])%4]}
		Research.initialise(mentor,g.seed)
		Affinity.initialise(mentor,g.seed)
		g.guides[id]=mentor
	return {"id":id,"ultimate":g.guides[id].ultimate,"name":v[0],"weapon":v[1],"stats":stats,"mastery":30,"veteran":true,
		"skills":spec.slice(1).map(func(k): return Affinity.adapt(g.guides[id],skills[k])),"passive":spec[0],"tactic":v[3],"face":v[2]}

func graduate_by_id(id):
	for a in g.alumni:
		if a.p.id==id: return a
	return {}

func can_escort(a):
	return not a.is_empty() and a.path!="teacher" and a.p.injury==0 and (a.path=="hero" or Career.is_veteran(a))

func can_hire(a):
	return g.quota>=4 and g.gold>=Career.HIRE_COST and Career.can_teach(a)

func _office_action(a):
	return g.group and not g.trip and not g.event and g.week<=52 and is_same(a,graduate_by_id(a.p.id))

func select_escort(a):
	if not _office_action(a): return false
	if g.get("escort_id","")==a.p.id:
		g.erase("escort_id")
		log_entry(a.p.name+"  ·  후배 동행 지명 해제")
	elif can_escort(a):
		g.escort_id=a.p.id
		log_entry(a.p.name+"  ·  길드 의뢰 동행자로 지명")
	else: return false
	_refresh_escorts()
	return true

func escort_on_rematch(a):
	return g.get("rematch",{}).get("mentor",{}).get("id","")==a.p.id

func hire_teacher(a):
	if not _office_action(a) or not can_hire(a) or not Career.hire(a,g): return false
	if g.get("escort_id","")==a.p.id: g.erase("escort_id")
	if escort_on_rematch(a):
		log_entry(g.rematch.name+"  ·  동행자 교관 부임으로 재도전 종료")
		g.erase("rematch")
	_refresh_escorts()
	log_entry("%s  ·  %s 전담 교관 부임  /  -%d G"%[a.p.name,WEAPONS[a.career.specialty],Career.HIRE_COST])
	return true

# Swapping a mentor never rerolls dungeons or changes a committed expedition.
func _refresh_escorts():
	var choice=graduate_by_id(g.get("escort_id",""))
	var fallback={}
	if not can_escort(choice):
		choice={}
		for a in g.alumni:
			if a.path=="hero" and can_escort(a):
				fallback=a.p
				break
	for offer in g.offers:
		offer.mentor=choice.p if choice else (fallback if offer.rank==1 else {})

func study(p,course,field=false,mentor={}):
	var coaching=""
	if p.injury>0:
		p.injury-=1
		course="rest"
	if course=="rest":
		p.mood = mini(100,p.mood+2)
		p.fatigue = maxi(0,p.fatigue-42-g.build[1]*6)
		return coaching
	var factor = 0.55 if p.fatigue>=80 else 1.0
	var teachers = g.alumni.filter(func(a): return a.path=="teacher").size()
	factor *= clampf(0.85+p.mood/400.0,0.85,1.1)
	factor *= 1.0+minf(0.2,teachers*0.04)
	if course=="trial":
		var candidates = shuffle_copy(WEAPONS.keys())
		candidates.sort_custom(func(a,b): return p.seen[a]<p.seen[b])
		course = candidates.front()
	var coach=mentor if field else Career.specialist(g,course)
	if coach:
		var c=coach.career
		var same=c.specialty==course
		var boost=(0.10 if same else 0.05) if field else Career.bonus(coach)
		factor*=1.0+boost
		coaching="%s %s  ·  효율 +%d%%"%[coach.p.name,"선배" if field else "교관",roundi(boost*100)]
		if p.id not in c.pupils:
			c.pupils[p.id]=p.name
			if not field:
				coach.history.push_front("%d기 %02d주   %s에게 %s 지도 시작"%[g.year,g.week,p.name,WEAPONS[course]])
			notes.append("%s  ·  %s 지도 시작"%[p.name,coaching])
	p.fatigue = mini(100,p.fatigue+(18 if field else 12)-g.build[1])
	if course in WEAPONS:
		p.seen[course] += 1
		var speed = {"S":1.5,"A":1.25,"B":1.0,"C":0.8}[p.apt[course]]
		p.levels[course] = snappedf(p.levels[course]+speed*factor*(1.6 if field else 1.15),0.1)
		if p.seen[course]==5: notes.append("%s  ·  %s 적성 %s 확인"%[p.name,WEAPONS[course],p.apt[course]])
	if course in ["control","spirit","faith"] or field:
		p.mana = snappedf(p.mana+(0.3 if field else 0.8)*factor,0.1)
	var attrs = LESSONS[course]
	var key = STATS[attrs[rng.randi_range(0,attrs.size()-1)]]
	if rng.randf()<factor*(0.7+g.build[0]*0.1):
		p.stats[key]=mini(20,p.stats[key]+1)
	var learned = []
	var elements=Affinity.subjects(p,course,field,skills)
	for e in elements:
		if Affinity.observe(p,e): notes.append("%s  ·  %s 재능 %s 확인"%[p.name,MAGIC[e],p.affinities[e]])
	var candidates=[]
	for s in skills.values():
		if s.group=="magic":
			if s.element not in elements: continue
			var grade=p.affinities[s.element]
			if s.id in p.known:
				var mastery=p.chronicle.mastery
				var points=roundi((3 if p.talent==s.family else 2)*Affinity.RATE[grade])
				mastery[s.id]=mini(100,mastery.get(s.id,0)+maxi(1,points))
				continue
			var base=8+int(p.stats[s.attr]>=s.bonusAt)*3+int(p.talent==s.family)*2+g.build[2]*2+rng.randi_range(0,3)
			var earned=Affinity.train(p,s,base*factor*(0.55 if field else 1.0))
			p.xp[s.id]=mini(int(s.need),p.xp.get(s.id,0)+roundi(earned))
			if p.xp[s.id]>=s.need and p.mana>=s.level: candidates.append(s)
			continue
		if s.id in p.known:
			if s.get("school",s.group)==course:
				var m=p.chronicle.mastery
				m[s.id]=mini(100,m.get(s.id,0)+(3 if p.talent==s.family else 2))
			continue
		var match_course = s.get("school",s.group)==course
		if not match_course and not (field and s.field): continue
		var power = p.levels[s.group]
		var gain = 8 + int(p.stats[s.attr]>=s.bonusAt)*3 + int(p.talent==s.family)*2 + g.build[2]*2 + rng.randi_range(0,3)
		var xp = p.xp.get(s.id,0)+roundi(gain*factor*(1.35 if field else 1.0)*(1.8 if p.focus==s.id else 1.0))
		if xp>=s.need and power>=s.level:
			learn(p,s)
			learned.append(s.name)
		else: p.xp[s.id]=mini(xp,int(s.need)-1)
	if candidates:
		var chosen=skills[Affinity.breakthrough(p,candidates)]
		learn(p,chosen)
		learned.append(chosen.name)
	if learned:
		var entry = "%d주  ·  %s 습득"%[g.week,", ".join(learned)]
		p.record.push_front(entry)
		notes.append(p.name+"   "+entry)
	if p.fatigue>=90 and rng.randf()<0.25:
		p.injury=1
		notes.append(p.name+"  ·  과로로 다음 주 휴식")
	return coaching

func offers():
	rng.seed = g.seed+g.year*277+g.week*717
	g.offers=[]
	var regions = shuffle_copy(range(4))
	for i in 3:
		var r = regions[i]
		var v = VETS[rng.randi_range(0,3)]
		var rooms = [["전투"]]
		for j in rng.randi_range(1,3):
			rooms.append(shuffle_copy(["야영","보물","전투"]).slice(0,2))
		rooms.append(["우두머리"])
		g.offers.append({"area":AREAS.keys()[r],"name":JOBS[r][rng.randi_range(0,2)],"rank":i+1,"pay":(i+1)*40+g.world[r]*4+roundi((g.trade[r]+g.trust[r]-100)*0.22)+rng.randi_range(1,20),"v":v,"mentor":{},"rooms":rooms,"seed":rng.randi()})
	_refresh_escorts()

func advance(field_ids=[],win=true,mentor={}):
	if g.trip or g.event or not g.group or g.week>52: return
	if g.week%13==0 and field_ids.size()!=3: return
	notes=[]
	rng.seed = g.seed+g.year*1327+g.week*511
	for p in g.group:
		var previous = {"focus":p.focus,"xp":p.xp.get(p.focus,0),"known":p.known.size(),"levels":p.levels.duplicate(),"stats":p.stats.duplicate(),
			"fatigue":p.fatigue,"mana":p.mana,"injury":p.injury}
		var coaching=""
		if p.id in field_ids:
			coaching=study(p,p.weapon,true,mentor)
			if not win: p.fatigue=mini(100,p.fatigue+10)
		else: coaching=study(p,p.plan[g.week-1])
		_record_lesson(p,previous,p.id in field_ids,win)
		if coaching: p.studies.back().coaching=coaching
		p.trend.append(p.levels.duplicate())
	progress_research(field_ids)
	for i in 4:
		g.world[i] = clampi(g.world[i]+rng.randi_range(-1,1),1,5)
	for msg in Career.weekly(g):
		notes.push_front(msg)
	if g.week%13==0: g.gold+=50
	if g.week%13==5:
		var season = int(g.week/13.0)
		g.event=incidents.campus[season*3+rng.randi_range(0,2)].duplicate(true)
	elif g.pending and g.week<51:
		g.event=g.pending
		g.pending={}
	elif g.week%3==0 and g.week<51:
		var deck = incidents.realm.filter(func(e): return e.id not in g.used)
		if not deck:
			g.used=[]
			deck=incidents.realm
		var weighted=[]
		for e in deck:
			var i=AREAS.keys().find(e.region)
			weighted.append(e)
			if (e.trigger=="danger" and g.world[i]>=4) or (e.trigger=="trade" and g.trade[i]<45) or (e.trigger=="trust" and g.trust[i]<45):
				weighted.append(e)
		g.event=weighted[rng.randi_range(0,weighted.size()-1)].duplicate(true)
		g.used.append(g.event.id)
	for msg in notes: log_entry(msg)
	g.week+=1
	if g.get("rematch",{}).get("expires",53)<g.week: g.erase("rematch")
	for msg in Advising.weekly(g,skills): log_entry(msg)
	if g.week==53:
		for p in g.group:
			p.merit+=roundi(p.levels.values().max()*3+p.mana)
		g.group.sort_custom(func(a,b): return a.merit>b.merit)
	g.attempt=0
	offers()

func resolve_event(choice):
	if not g.event: return
	var e=g.event
	var r=AREAS.keys().find(e.get("region",""))
	var action={"result":"추가 조치 없이 경과를 살피기로 했다.","danger":5}
	if choice in [0,1]: action=e.choices[choice]
	if g.gold+action.get("gold",0)<0: return
	g.gold+=int(action.get("gold",0))
	g.renown=maxi(0,g.renown+int(action.get("renown",0)))
	if r>=0:
		g.world[r]=clampi(g.world[r]+signi(int(action.get("danger",0))),1,5)
		g.trade[r]=clampi(g.trade[r]+int(action.get("trade",0)),0,100)
		g.trust[r]=clampi(g.trust[r]+int(action.get("trust",0)),0,100)
	if action.has("follow"):
		g.pending=action.follow.duplicate(true)
		g.pending.region=e.region
	for p in g.group:
		p.mood=clampi(p.mood+int(action.get("mood",0)),0,100)
		p.fatigue=clampi(p.fatigue+int(action.get("fatigue",0)),0,100)
		p.mana=maxf(0,p.mana+action.get("mana",0))
		p.stats["근력"]=clampi(p.stats["근력"]+int(action.get("strength",0)),1,20)
	log_entry(e.title+"  ·  "+action.result)
	g.event={}
	offers()

# A retreat can be revisited once. The contract seed and room stay fixed,
# but the team uses today's stats, skills and fatigue. No previous loot.
func rematch_deadline():
	var last=g.week
	var left=3
	while left>0 and last<51:
		last+=1
		if last%13: left-=1
	return last

func can_revisit():
	var r=g.get("rematch",{})
	if not r or g.event or g.trip or g.week%13==0 or g.week>r.expires: return false
	if r.mentor:
		var a=graduate_by_id(r.mentor.id)
		if not can_escort(a): return false
	for id in r.ids:
		if not g.group.any(func(p):return p.id==id and not p.injury): return false
	return true

func revisit():
	if not can_revisit(): return false
	g.trip=g.rematch
	g.erase("rematch")
	log_entry("%s  ·  %d번 방 재도전  /  %d주 차 철수 지점"%[g.trip.name,g.trip.room+1,g.trip.retreat])
	return true

func _remember_retreat(t,units):
	if g.week>=51 or t.get("returning",false): return
	var r=t.duplicate(true)
	r.returning=true
	r.retreat=g.week
	r.expires=rematch_deadline()
	r.wounds={}
	r.rest=0
	r.loot=0
	r.scouted=true
	r.enemy_left=units.filter(func(u): return u.get("side",0)==1 and u.get("hp",0)>0).size()
	r.fallen=units.filter(func(u): return u.get("side",0)==0 and u.get("hp",1)<=0).map(func(u):return u.get("name",""))
	g.rematch=r
	log_entry("재도전 가능  ·  %s  /  %d주까지 같은 대원으로 복귀 가능"%[r.name,r.expires])

func depart(i,indices):
	if g.week%13==0 or g.week>52 or indices.is_empty() or g.trip or g.event: return false
	if i<0 or i>=g.offers.size(): return false
	var ids = []
	for j in indices:
		if j<0 or j>=g.group.size(): return false
		if g.group[j].injury or g.group[j].id in ids: return false
		ids.append(g.group[j].id)
	g.trip = g.offers[i].duplicate(true)
	g.trip.merge({"ids":ids,"room":0,"loot":0,"rest":0,"wounds":{}})
	return true

func party_member(p,vet=false):
	var active=[]
	for id in active_ids(p): active.append(Affinity.adapt(p,skills[id]))
	var stats = p.stats.duplicate()
	var penalty = int(p.fatigue/40.0)+maxi(0,g.trip.get("wounds",{}).get(p.id,0)-g.trip.get("rest",0))
	for k in stats: stats[k]=clampi(stats[k]+g.attempt*3-penalty,1,20)
	return {"id":p.id,"name":p.name,"slot":p.get("slot",-1),"order":p.get("order","auto"),"weapon":p.weapon,"ultimate":p.ultimate,"stats":stats,"mastery":p.levels[p.weapon]+g.attempt*8,"veteran":vet,"skills":active,"passive":p.passive,"tactic":p.tactic,"face":p.face}

func party():
	var party_list = []
	for p in g.group:
		if not g.trip or p.id in g.trip.ids: party_list.append(party_member(p))
	if g.trip:
		if g.trip.mentor:
			var mentor=g.trip.mentor
			for graduate in g.alumni:
				if graduate.p.id==mentor.id:
					mentor=graduate.p
					break
			party_list.append(party_member(mentor,true))
		else:
			party_list.append(veteran(g.trip.v))
		party_list.back().slot=g.trip.get("escort_slot",-1)
		party_list.back().order=g.trip.get("escort_order","auto")
		party_list.back().tactic=g.trip.get("escort_tactic",party_list.back().tactic)
	return party_list

func can_honors():
	return not g.trip and g.week in [26,39,52] and g.attempt==0

func encounter(honors=false):
	if g.trip:
		var t = g.trip
		return [t.seed+t.room*73,party(),t.area,t.rank,t.room==t.rooms.size()-1,false]
	var q = int(g.week/13.0)-1
	var setup=[g.seed+g.year*712+q,party(),AREAS.keys()[q],q+1,q==3,true]
	if honors and can_honors(): setup.append(true)
	return setup

func reward_parts(t):
	var r=AREAS.keys().find(t.area)
	var danger=g.world[r]*4
	var economy=roundi((g.trade[r]+g.trust[r]-100)*0.22)
	return [t.pay-danger-economy,danger,economy]

func treasure():
	return 10+(g.trip.seed+g.trip.room*29)%26

func room_action(action):
	var t = g.trip
	if action not in t.rooms[t.room]: return
	if action=="야영":
		for id in t.wounds:
			t.wounds[id]=maxi(0,t.wounds[id]-t.rest-2)
		t.rest=0
		t.scouted=true
	elif action=="보물": t.loot+=treasure()
	else: return
	t.room+=1

func resolve_battle(success,units,honors=false):
	if honors and not can_honors(): return
	if not g.group or g.week>52 or (not g.trip and g.week%13!=0): return
	record_encounter(success,units)
	if not g.trip:
		if not success:
			g.attempt+=1
			return
		for p in g.group:
			for u in units:
				if u.id==p.id: p.merit+=roundi((u.get("damage_done",0)+u.get("healing_done",0))/40.0)
		if honors and can_honors():
			for p in g.group:
				if not p.has("honors"): p.honors=[]
				if g.week not in p.honors: p.honors.append(g.week)
			g.renown+=2
			log_entry("심화 실습 우수 수료  ·  추가 명성 +2  ·  운영 지원금 50 G")
		else: log_entry("분기 실습 통과  ·  운영 지원금 50 G")
		g.renown+=4
		advance(g.group.map(func(p): return p.id))
		return
	var t=g.trip
	if success and t.room<t.rooms.size()-1:
		t.scouted=false
		for u in units:
			if u.side==0 and u.hp<=0: t.wounds[u.id]=t.wounds.get(u.id,0)+2
		t.room+=1
		t.loot+=8*t.rank
		return
	if success:
		var i=AREAS.keys().find(t.area)
		g.world[i]=maxi(1,g.world[i]-1)
		g.gold+=t.pay+t.loot
		g.renown+=t.rank
	if not success: _remember_retreat(t,units)
	log_entry(("재도전  ·  " if t.get("returning",false) else "")+t.name+(" 완수  ·  +%d G"%(t.pay+t.loot) if success else " 철수  ·  현장 경험 획득"))
	var mentor=graduate_by_id(t.mentor.id) if t.mentor else {}
	if mentor and Career.escort(mentor,g,success):
		var c=mentor.career
		var p=mentor.p
		c.region=AREAS.keys().find(t.area)
		c.activity="후배와 "+t.name+(" 완수" if success else " 철수")
		var growth=Career.grow(mentor) if success else ""
		var names_on_trip=g.group.filter(func(k):return k.id in t.ids).map(func(k):return k.name)
		mentor.history.push_front("%d기 %02d주   %s  ·  %s"%[g.year,g.week,c.activity,", ".join(names_on_trip)])
		log_entry("%s 선배  ·  %s  %s"%[p.name,c.activity,growth])
	g.trip={}
	advance(t.ids,success,mentor)

func choices():
	if g.quota>=4: return PATHS.keys()
	return ["royal"] if g.paths.size()<2 else ["north","east"]

func assign(path):
	if g.week!=53 or path not in choices(): return
	var p = g.group[g.paths.size()]
	var report=Milestones.snapshot(p,g.year,path,g.paths.size()+1,choices().size()==1)
	var fee = {"royal":40,"north":90,"east":75,"teacher":0,"hero":0}[path]+(p.known.size() if path in ["north","east"] else 0)
	g.gold+=fee
	if path=="royal": g.quota+=1
	if p.research.get("stage")=="spark": Research.start(p,"self")
	auto_evolve(p)
	p.fatigue=0
	p.injury=0
	g.paths.append(path)
	g.alumni.push_front({"yearbook":report,"p":p,"path":path,"until":g.year*52+52 if path in ["royal","north","east"] else 0,"history":["%d기 졸업  ·  %s"%[g.year,PATHS[path]]]})
	Career.initialise(g.alumni.front(),g)
	log_entry(p.name+"  ·  "+PATHS[path]+" 계약  +%d G"%fee)
	if g.paths.size()==3:
		g.year+=1
		g.gold+=300
		intake()


# The simulation can be replayed indefinitely. Only settling a room/exam
# commits an observation, including failed battles and non-final rooms.
func record_encounter(success,units):
	var area=g.trip.area if g.trip else AREAS.keys()[int(g.week/13.0)-1]
	var week_id="%d기 %02d주"%[g.year,g.week]
	var location="%s   %s · %s"%[week_id,AREAS[area],(("%d번 방"%(g.trip.room+1))+(" 재도전" if g.trip.get("returning",false) else "")) if g.trip else "분기 실습"]
	var roster={}
	for p in g.group: roster[p.id]=p
	for entry in g.alumni: roster[entry.p.id]=entry.p
	for id in g.guides: roster[id]=g.guides[id]
	for u in units:
		if u.side!=0 or not roster.has(u.id): continue
		var person=roster[u.id]
		var inspired=person.research.get("stage")=="spark"
		var previous=person.get("growth",{}).get("level",0)
		Research.record(person,u,success,location,skills,week_id)
		if u.get("veteran",false): auto_evolve(person)
		elif person.get("growth",{}).get("level",0)>previous:
			log_entry("%s  ·  %s 숙련 Lv.%d"%[person.name,person.ultimate.name,person.growth.level])
		if not inspired and person.research.get("stage")=="spark":
			if u.get("veteran",false): Research.start(person,"self")
			else:
				Research.Invention.diversify(person.research,g.group.filter(func(other):return other.id!=person.id))
				log_entry(person.name+"  ·  고유기 연구에 대한 영감을 얻었다.")
	for msg in Advising.combat(g,units,success): log_entry(msg)

func auto_evolve(p):
	while p.has("growth") and p.growth.pending:
		var choices=p.growth.pending
		var branch=choices.filter(func(key):return key not in p.growth.ranks)
		Research.Evolution.choose(p,branch.front() if branch else choices[p.growth.decisions%choices.size()])

func evolve(p,key):
	if p not in g.group or not Research.Evolution.choose(p,key): return false
	log_entry("%s  ·  %s 진화  ·  %s %d단계"%[p.name,p.ultimate.name,Research.Evolution.NAMES[key],p.growth.ranks[key]])
	return true

func start_research(person,choice,edited={}):
	if not Research.start(person,choice,edited): return false
	log_entry("%s  ·  %s 연구 시작 (%d일)"%[person.name,Research.subject(person.research)[0],person.research.days])
	return true

func progress_research(field_ids):
	var teachers=g.alumni.filter(func(a):return a.path=="teacher").size()
	var students=g.group.duplicate()
	for entry in g.alumni: students.append(entry.p)
	students.append_array(g.guides.values())
	for p in students:
		var course="field" if p.id in field_ids else (p.plan[g.week-1] if p in g.group else "")
		if not Research.advance(p,g.build,teachers,course): continue
		p.ultimate=craft(p)
		Research.Evolution.initialise(p)
		if p not in g.group: p.research.seen=true
		for entry in g.alumni:
			if entry.p.id==p.id:
				entry.history.push_front("%d기 %d주   %s 창안"%[g.year,g.week,p.ultimate.name])
		log_entry(p.name+"  ·  고유 궁극기 ‘"+p.ultimate.name+"’ 창안")

func _finish_old_project(p,r):
	var data=Research.OLD_PROJECTS[r.path]
	var source=skills.get(r.basis,skills[data[4]])
	if r.path in ["storm","rescue","bind"] and r.magic in skills: source=skills[r.magic]
	var tag=source.element if source.group=="magic" else r.weapon
	var pattern=skills[data[4]]
	var base={"id":"ult_"+p.id,"owner":p.id,"name":p.name+"의 "+data[0].replace("의 "," "),
		"group":r.weapon,"element":tag,"idx":pattern.idx,"fx":pattern.fx,"hue":source.hue}
	return Modules.ultimate(base,r.path,r.tier)

func craft(p):
	var r=p.research
	var created=Research.Invention.build(p,r,r.design,r.tier,skills) if r.has("design") else _finish_old_project(p,r)
	# Derive a personal refinement from the student's own record. The
	# refinement changes executable modules, not only the generated name.
	var stats=p.stats
	var total=p.chronicle.totals
	var m=created.modules
	var focus={
		"호흡":stats["지구력"]+minf(8,total.get("blocks",0)),
		"간격":stats["정밀"]+minf(8,total.get("ranged",0)),
		"기민함":stats["민첩"]+minf(8,total.get("dashes",0)),
		"집중":stats["집중"]+minf(8,total.get("combos",0))}
	var style=focus.find_key(focus.values().max())
	var mastery=p.chronicle.mastery.get(r.basis,0)
	var bonus=1+int(mastery>=45)
	match style:
		"호흡":
			m.cost-=3*bonus
			created.refinement="호흡   ·   소모량 %d 감소"%(3*bonus)
		"간격":
			m.reach+=12*bonus
			created.reach=m.reach
			created.refinement="간격   ·   사거리 %d 증가"%(12*bonus)
		"기민함":
			m.timing.recovery-=bonus
			created.refinement="기민함   ·   후딜 %.1f초 단축"%(0.1*bonus)
		"집중":
			created.cd-=bonus
			created.refinement="집중   ·   재사용 대기 %d초 단축"%bonus
	created.creator=p.name
	created.auto_name=created.name
	return created

# Students from older saves start here. Their plans are editable and cannot
# reconstruct past expeditions, injuries or the weapon chosen by a trial.
func _record_lesson(p,previous,field,win):
	var course = p.weapon if field else p.plan[g.week-1]
	if previous.injury: course="rest"
	var gains = {}
	for w in WEAPONS:
		var delta = snappedf(p.levels[w]-previous.levels[w],0.1)
		if delta>0:
			gains[WEAPONS[w]]=delta
			if course=="trial": course=w
	for key in STATS:
		if p.stats[key]>previous.stats[key]: gains[key]=p.stats[key]-previous.stats[key]
	if p.mana>previous.mana: gains["마력"]=snappedf(p.mana-previous.mana,0.1)
	if not p.has("studies"): p.studies=[]
	var progress=0
	if previous.focus in skills:
		var total=int(skills[previous.focus].need) if previous.focus in p.known else p.xp.get(previous.focus,0)
		progress=maxi(0,total-previous.xp)
	p.studies.append({"focus":previous.focus,"focus_gain":progress,"week":g.week,"year":g.year,"planned":p.plan[g.week-1],"course":course,
		"field":field,"exam":g.week%13==0,"win":win if field else false,
		"recovering":previous.injury>0,"injured":p.injury>0,"gains":gains,
		"fatigue":p.fatigue-previous.fatigue,"learned":p.known.slice(previous.known)})

# All public week numbers here are one-based. Exams consume neither a
# template position nor an entry in the resulting schedule.
func teaching_weeks(first):
	var weeks=[]
	for n in range(maxi(first,g.week),53):
		if n%13: weeks.append(n)
	return weeks

func copy_cycle(person,first):
	var cycle=[]
	for n in teaching_weeks(first).slice(0,4):
		cycle.append(person.plan[n-1])
	while cycle.size()<4: cycle.append("rest")
	return cycle

func preview_cycle(source,targets,cycle,first,span):
	if g.trip or g.event or not g.group or source<0 or source>=g.group.size(): return []
	if not targets or cycle.size()!=4 or span not in ["once","term","year"]: return []
	for course in cycle:
		if course not in WEAPONS and course not in COURSES: return []
	for index in targets:
		if index<0 or index>=g.group.size() or targets.count(index)!=1: return []
	var weeks=teaching_weeks(first)
	var result=[]
	for i in weeks.size():
		var n=weeks[i]
		if span=="once" and i==4: break
		if span=="term" and n>ceili(weeks.front()/13.0)*13: break
		var course=cycle[i%4]
		var rows=[]
		for index in targets:
			var p=g.group[index]
			var copy=p.weapon if course==g.group[source].weapon else course
			rows.append({"id":p.id,"index":index,"before":p.plan[n-1],"course":copy})
		result.append({"week":n,"rows":rows})
	return result

func apply_cycle(source,targets,cycle,first,span,preview):
	if not preview or preview_cycle(source,targets,cycle,first,span)!=preview: return false
	for entry in preview:
		for row in entry.rows:
			g.group[row.index].plan[entry.week-1]=row.course
	return true
