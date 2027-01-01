extends RefCounted

# Research rolls have their own stream. Browsing a dossier, replaying a room
# and reloading a save cannot reroll a proposal or the world calendar.
const Evolution=preload("res://evolution.gd")
const MIN_BATTLES=20
const MIN_WEEKS=10
const MASTERY=[80,50]
const STANDARDS={"counters":3,"interrupts":2,"pushes":4,"guards":4,"kills":5}
const MOMENTS={"counters":"counter","interrupts":"interrupt","pushes":"push","guards":"stand","kills":"tide"}
const Invention=preload("res://invention.gd")
# Used only to finish a v0.11 project that the director already committed to.
const OLD_PROJECTS = {
	"guardian":["수호 돌진","동료에게 빠르게 접근해 위협을 끊는다","협동","정신","rescue"],
	"bastion":["불굴의 성역","여러 동료를 한꺼번에 감싸는 방벽을 연구한다","방어","기술","aegis"],
	"mirror":["거울 방패","받아낸 충격을 적에게 돌려준다","판단","정신","riposte"],
	"breaker":["성벽 분쇄","전방의 적을 밀쳐내고 방어를 허문다","근력","신체","slam"],
	"duel":["섬광 연격","공격 사이의 빈틈을 줄여 연속으로 베어낸다","민첩","신체","flurry"],
	"volley":["유성 사격","먼 곳에서 적을 연이어 사격한다","정밀","기술","rain"],
	"rescue":["새벽의 기도","빈사 상태의 동료를 회복시킨다","신앙","마력","mend"],
	"storm":["별의 폭풍","뭉친 적을 향해 마력을 터뜨린다","제어","마력","nova"],
	"hunt":["황혼의 추격","약해진 적의 숨통을 끊는다","집중","정신","execute"],
	"bind":["고리 사슬","멀리 있는 적의 발을 묶는다","감응","마력","snare"]
}
const CUES = {
	"rescue":"다음엔 한 걸음 더 빨리 닿고 싶습니다.",
	"guard":"한 사람을 더 지킬 수 있도록 자세를 바꿔 보겠습니다.",
	"counter":"막아낸 힘을 그대로 되돌릴 수 있다면 어떨까요?",
	"interrupt":"적이 숨을 고르는 순간이 보였습니다.",
	"dash":"달려가면서도 다음 수를 준비할 수 있을 것 같습니다.",
	"push":"전열에 틈이 벌어진 그 순간을 다시 만들고 싶습니다.",
	"return":"돌아갈 자리를 정해 두면 동료들도 안심하겠죠.",
	"combo":"한 동작이 끝나기 전에 다음 동작을 시작해 봤습니다.",
	"clutch":"마지막 한 번을 버텼을 때, 두려움이 사라졌습니다.",
	"boss":"마지막 일격을 가한 순간, 흩어져 있던 동작들이 하나로 이어졌습니다.",
	"stand":"한 번 더 버티면 전열을 지킬 수 있겠다는 확신이 들었습니다.",
	"tide":"전장의 흐름을 바꾸는 방법을 이제야 알 것 같습니다.",
	"practice":"같은 수를 되풀이하다 보니 제게 맞는 동작이 보였습니다."
}
const FEATS = {
	"battles":"참전","wins":"승리","clutch":"빈사 생존 승리","blocks":"공격 방어",
	"blocked":"막은 피해","guards":"동료 보호","rescues":"위기 동료 구조","dashes":"돌진 공격",
	"interrupts":"시전 차단","pushes":"밀쳐내기","returns":"후방 복귀","counters":"반격",
	"ranged":"원거리 공격","healing":"회복량","controls":"행동 방해","combos":"연계",
	"multi":"다중 적중","magic":"마법 시전","kills":"처치","ultimate":"궁극기 사용",
	"assists":"대신 받은 공격","damage":"가한 피해","hits":"공격 적중","closing":"근접 적중",
	"crowded":"포위 경험","desperate":"빈사 경험","afflicted":"상태이상 추격","fallbacks":"후퇴 기동"
}

static func initialise(p:Dictionary, seed_value:int):
	if not p.has("chronicle"):
		var rng=RandomNumberGenerator.new()
		rng.seed=seed_value ^ p.id.hash() ^ (p.face*4523)
		var disposition={}
		for key in ["동료애","용기","공격성","희생정신"]:
			disposition[key]=rng.randi_range(22,97)
		p.chronicle={"personality":disposition,"totals":{},"mastery":{},"casts":{},"history":[],"salt":rng.randi()}
	if not p.chronicle.has("weeks"):
		p.chronicle.weeks={}
		for item in p.chronicle.history:
			p.chronicle.weeks[item.date.get_slice("   ",0)]=true
	if not p.has("research"): p.research={}
	if not p.has("ultimate"): p.ultimate={}

static func main_skill(p:Dictionary, skills:Dictionary, magic_only=false) -> String:
	var best=""
	var value=-1
	for id in p.known:
		if id not in skills: continue
		var skill=skills[id]
		if skill.group!="magic" and (magic_only or skill.group!=p.weapon): continue
		var mastery=p.chronicle.mastery.get(id,0)
		if mastery>value:
			best=id
			value=mastery
	return best

static func event_text(item:Dictionary) -> String:
	var h=item.highlight
	var ally=str(h.get("ally",""))
	var hp=int(h.get("hp",0))
	match h.get("kind",""):
		"boss": return "우두머리에게 결정타를 날렸다."
		"stand": return "한 전투에서 동료를 %d번 보호하며 전열을 지켰다."%item.feats.guards
		"tide": return "한 전투에서 적 %d명을 쓰러뜨렸다."%item.feats.kills
		"rescue": return "체력 %d%%까지 몰린 %s에게 손을 내밀었다."%[hp,ally]
		"guard": return "%s에게 향한 공격을 대신 막아냈다."%ally
		"interrupt": return "적의 준비 동작을 읽고 기술을 끊었다."
		"counter": return "공격을 막아내고 즉시 반격했다."
		"dash": return "간격을 단숨에 좁혀 돌진 공격을 적중시켰다."
		"push": return "적을 밀쳐 아군이 움직일 틈을 만들었다."
		"combo": return "기술을 잇달아 구사해 적을 몰아붙였다."
		"clutch": return "쓰러지기 직전까지 버텨 승리를 거두었다."
		"return": return "전열에서 빠져나와 후방으로 복귀했다."
	if item.casts>0: return "기술을 %d회 사용했다. 이번 전투에서 가한 피해는 %d였다."%[item.casts,item.damage]
	return "가한 피해 %d   ·   아군 회복 %d"%[item.damage,item.healing]

static func progress(p):
	var h=p.chronicle
	var ids=h.casts.keys().filter(func(id):return id in p.known and h.casts[id]>0)
	ids.sort_custom(func(a,b):return h.mastery.get(a,0)>h.mastery.get(b,0))
	var battles=h.totals.get("battles",0)
	var weeks=h.weeks.size()
	var ready=battles>=MIN_BATTLES and weeks>=MIN_WEEKS
	for i in MASTERY.size():
		if ids.size()<=i or h.mastery.get(ids[i],0)<MASTERY[i]: ready=false
	return {"ready":ready,"ids":ids,"battles":battles,"weeks":weeks}

# Familiar feats need either a stronger showing or a second demonstration.
# A saved clue, or an already earned proposal that was declined, never expires.
static func targets(p):
	var goal=STANDARDS.duplicate()
	if p.chronicle.has("clue") or p.research.get("stage")=="seeking": return goal
	var recent=p.chronicle.history.slice(0,10)
	for key in goal:
		var repeats=0
		var best=0
		for entry in recent:
			var n=entry.get("feats",{}).get(key,0)
			if entry.get("won",false) and n>=STANDARDS[key]:
				repeats+=1
				best=maxi(best,n)
		if repeats>=3: goal[key]=best+1
	return goal

# Only this victory may supply the decisive moment. Never borrow an
# earlier highlight, or count the qualifying fight towards its own gate.
static func decisive(h,f,goal=STANDARDS):
	if h.get("kind")=="rescue": return h
	if f.clutch: return {"kind":"clutch"}
	if f.get("boss_finish",0): return {"kind":"boss"}
	for key in goal:
		if f.get(key,0)>=goal[key]:
			return h if h.get("kind")==MOMENTS[key] else {"kind":MOMENTS[key]}
	return {}

static func record(p:Dictionary, u:Dictionary, won:bool, date:String, skills:Dictionary, week_id:String=""):
	var h=p.chronicle
	var eligible=not p.ultimate and p.research.get("stage","seeking")=="seeking" and progress(p).ready
	var goals=targets(p) if eligible else {}
	h.weeks[week_id if week_id else date.get_slice("   ",0)]=true
	var feats=u.get("feats",{}).duplicate()
	feats.battles=1
	feats.wins=int(won)
	feats.ultimate=u.get("ultimate_casts",0)
	feats.clutch=int(won and u.hp>0 and u.hp<=0.2*u.get("max_hp",1))
	for key in feats:
		h.totals[key]=h.totals.get(key,0)+feats[key]
	var used=0
	for id in u.get("cast_counts",{}):
		var count=u.cast_counts[id]
		if count<=0 or not skills.has(id): continue
		used+=count
		h.casts[id]=h.casts.get(id,0)+count
		h.mastery[id]=mini(100,h.mastery.get(id,0)+mini(16,3+count*3))
	var highlight=u.get("highlight",{}).duplicate()
	if feats.clutch and not highlight: highlight.kind="clutch"
	var entry={"date":date,"won":won,"highlight":highlight,"casts":used,
		"damage":u.get("damage_done",0),"healing":u.get("healing_done",0),"feats":feats}
	h.history.push_front(entry)
	if h.history.size()>100: h.history.pop_back()
	if p.ultimate:
		Evolution.record(p,u,feats,date)
		return
	if not eligible or u.hp<=0 or not won: return
	var scene=decisive(highlight,feats,goals)
	if scene.is_empty():
		if decisive(highlight,feats): h.clue=date
		return
	h.erase("clue")
	var event=scene.kind
	var moment=entry.duplicate(true)
	moment.highlight=scene
	p.research={"stage":"spark","qualified":true,"seen":false,"event":moment,"weapon":p.weapon,
		"quote":CUES.get(event,CUES.practice),"basis":main_skill(p,skills),
		"seed":int(h.salt)^int(h.totals.battles*397)^int(h.totals.get("damage",0))}
	propose(p,skills)

static func propose(p,skills):
	var r=p.research
	r.pool=Invention.new().collect(p,r,skills)
	# Select the most practised icon within each unlocked element.
	r.icons={}
	for id in skills:
		var key=skills[id].element
		if not key in r.pool.element: continue
		if not r.icons.has(key) or p.chronicle.mastery.get(id,0)>p.chronicle.mastery.get(r.icons[key],0):
			r.icons[key]=id
	r.choices=["first","second","third"]
	r.drafts={}
	for key in r.choices:
		r.drafts[key]=Invention.complete(r,{},r.drafts.values())

static func subject(r):
	if r.has("design"):
		var study=Invention.ATTRIBUTE[r.design.attack]
		return [Invention.title(r.design),Invention.summary(r.design),study[0],study[1],r.icons[r.design.element]]
	return OLD_PROJECTS[r.path]

static func upgrade(p):
	var r=p.research
	if p.ultimate and not p.has("growth"):
		Evolution.initialise(p)
		var prior=p.chronicle.totals.get("ultimate",0)
		Evolution.record(p,{"ultimate":p.ultimate,"ultimate_casts":prior},p.chronicle.totals,"이전 기록")
	elif r.get("stage")=="spark" and not r.has("qualified"):
		p.research={}

static func skip(p:Dictionary) -> bool:
	if p.ultimate or p.research.get("stage")!="spark": return false
	p.research={"stage":"seeking","seen":true}
	return true

static func start(p:Dictionary, direction:String, edited:Dictionary={}) -> bool:
	var r=p.research
	if p.ultimate or not r.get("qualified",false) or r.get("stage")!="spark" or (direction!="self" and direction not in r.choices): return false
	var rng=RandomNumberGenerator.new()
	rng.seed=r.seed
	var index=0 if rng.randf()<0.77 else rng.randi_range(1,2)
	var choice=r.choices[index] if direction=="self" else direction
	if direction=="self" and not edited.is_empty(): return false
	var design=edited if edited else r.drafts[choice]
	if not Invention.valid(r,design): return false
	r.autonomous=direction=="self"
	r.path=choice
	r.design=design.duplicate(true)
	r.basis=r.icons[r.design.element]
	r.evidence={}
	for axis in Invention.AXES: r.evidence[axis]=Invention.reason(r,r.design,axis)
	r.erase("drafts")
	r.erase("pool")
	var path=subject(r)
	r.days=rng.randi_range(21,30)
	r.left=r.days
	r.elapsed=0
	r.effort=0
	r.affinity=int(p.talent==path[3])
	r.roll=rng.randi_range(0,18)
	r.stage="work"
	r.seen=true
	r.lessons=0
	return true

static func advance(p:Dictionary, buildings:Array, teachers:int, course:String) -> bool:
	var r=p.research
	if r.get("stage")!="work": return false
	var magic=r.design.attack in ["heal","spell"] if r.has("design") else r.path in ["storm","rescue","bind"]
	var matching=course==r.weapon or (magic and course in ["control","faith","spirit"]) or course=="field"
	if matching: r.lessons+=1
	r.elapsed+=mini(7,r.left)
	r.effort+=mini(4,teachers)*2+buildings[0]+buildings[2]+(3 if matching else 0)
	r.left=maxi(0,r.left-7)
	if r.left: return false
	var score=p.stats[subject(r)[2]]*2+r.roll+r.effort+r.affinity*9+int(p.chronicle.mastery.get(r.basis,0)*0.25)
	r.tier=3 if score>=64 else (2 if score>=42 else 1)
	r.stage="ready"
	r.seen=false
	return true

static func rename(p:Dictionary, proposed:String) -> bool:
	var cleaned=proposed.strip_edges().replace("\n"," ").replace("\r"," ").replace("\t"," ")
	if not p.ultimate or cleaned.is_empty() or cleaned.length()>18: return false
	p.ultimate.name=cleaned
	return true
