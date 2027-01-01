extends RefCounted

# Research rolls have their own stream. Browsing a dossier, replaying a room
# and reloading a save cannot reroll a proposal or the world calendar.
const PATHS = {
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
	"practice":"같은 수를 되풀이하다 보니 제게 맞는 동작이 보였습니다."
}
const FEATS = {
	"battles":"참전","wins":"승리","clutch":"빈사 생존 승리","blocks":"공격 방어",
	"blocked":"막은 피해","guards":"동료 보호","rescues":"위기 동료 구조","dashes":"돌진 공격",
	"interrupts":"시전 차단","pushes":"밀쳐내기","returns":"후방 복귀","counters":"반격",
	"ranged":"원거리 공격","healing":"회복량","controls":"행동 방해","combos":"연계",
	"multi":"다중 적중","magic":"마법 시전","kills":"처치","ultimate":"궁극기 사용",
	"assists":"대신 받은 공격","damage":"가한 피해","hits":"공격 적중"
}

static func initialise(p:Dictionary, seed_value:int):
	if not p.has("chronicle"):
		var rng=RandomNumberGenerator.new()
		rng.seed=seed_value ^ p.id.hash() ^ (p.face*4523)
		var disposition={}
		for key in ["동료애","용기","공격성","희생정신"]:
			disposition[key]=rng.randi_range(22,97)
		p.chronicle={"personality":disposition,"totals":{},"mastery":{},"casts":{},"history":[],"salt":rng.randi()}
	if not p.has("research"): p.research={}
	if not p.has("ultimate"): p.ultimate={}

static func preferences(p:Dictionary, skills:Dictionary) -> Dictionary:
	var h=p.chronicle
	var f=h.totals
	var d=h.personality
	var care=(d["동료애"]+d["희생정신"])*0.19
	var force=(d["용기"]+d["공격성"])*0.19
	var cautious=(120-d["공격성"])*0.27
	var team=p.tactic=="hold"
	var offense=p.tactic=="flank"
	var magic=false
	var heals=false
	for id in p.known:
		if id not in skills: continue
		if skills[id].group=="magic": magic=true
		if id in ["mend","drain"] or skills[id].element in ["light","nature"]: heals=true
	var ranks={
		"guardian":care+minf(55,15*f.get("rescues",0)+7*f.get("guards",0)+5*f.get("assists",0)+3*f.get("returns",0))+10*int(team),
		"bastion":care+minf(42,f.get("guards",0)*4+f.get("blocked",0)*0.12)+8*int(team),
		"mirror":cautious+minf(58,4*f.get("blocks",0)+8*f.get("counters",0))+6*int(team),
		"breaker":force+minf(52,f.get("pushes",0)*8+f.get("dashes",0)*5)+9*int(offense),
		"duel":force+minf(42,f.get("combos",0)*6+f.get("hits",0)*0.7)+7*int(offense),
		"hunt":d["공격성"]*0.32+minf(46,f.get("kills",0)*5+f.get("clutch",0)*15)
	}
	if p.weapon=="bow":
		ranks.erase("duel")
		ranks.erase("breaker")
		ranks.erase("guardian")
		ranks.volley=force+minf(50,f.get("ranged",0)*3)+12
	if magic or p.weapon in ["bow","staff"]:
		ranks.bind=cautious+minf(45,6*f.get("controls",0)+10*f.get("interrupts",0))
	if magic or p.weapon=="staff":
		ranks.storm=force+minf(50,f.get("multi",0)*8+f.get("magic",0)*3)
	if heals or p.weapon=="staff":
		ranks.rescue=care+minf(52,f.get("healing",0)*0.27+f.get("rescues",0)*7)
	for key in ranks:
		var data=PATHS[key]
		ranks[key]+=p.stats[data[2]]*1.7+int(p.talent==data[3])*7
		if p.weapon=="shield" and key in ["guardian","mirror","breaker"]: ranks[key]+=8
		if p.weapon=="dagger" and key in ["duel","hunt"]: ranks[key]+=14
		if key=="breaker" and p.weapon in ["hammer","axe","spear"]: ranks[key]+=12
		if p.weapon=="staff" and key in ["rescue","storm","bind"]: ranks[key]+=11
	return ranks

static func main_skill(p:Dictionary, skills:Dictionary, magic_only=false) -> String:
	var best=""
	var value=-1
	for id in p.known:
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

static func record(p:Dictionary, u:Dictionary, won:bool, date:String, skills:Dictionary):
	var h=p.chronicle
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
	if p.ultimate or u.hp<=0 or not won: return
	if p.research:
		# Keep a deferred proposal until the student asks to look for another.
		if p.research.get("stage")!="seeking" or h.totals.battles<=p.research.after: return
	var event=highlight.get("kind","practice")
	var activity=h.totals.get("damage",0)+h.totals.get("healing",0)+h.totals.get("blocked",0)
	if not (p.research.get("stage")=="seeking" or event in ["rescue","clutch","interrupt"] or (h.totals.battles>=2 and (used>0 or activity>=60)) or h.totals.battles>=4): return
	# A quiet second room can crystallise a decisive moment from the first.
	var moment=entry
	if event=="practice" and not p.research:
		for recent in h.history.slice(1,4):
			if recent.won and recent.highlight:
				moment=recent
				event=recent.highlight.kind
				break
	var ranks=preferences(p,skills)
	var bonus={"rescue":"guardian","guard":"guardian","dash":"breaker","push":"breaker","combo":"duel","counter":"mirror","interrupt":"bind","clutch":"hunt","return":"bastion"}.get(event,"")
	if event=="dash" and p.weapon=="dagger": bonus="duel"
	if bonus in ranks: ranks[bonus]+=18
	var ranked=ranks.keys()
	ranked.sort_custom(func(a,b):return ranks[a]>ranks[b] if ranks[a]!=ranks[b] else str(a)<str(b))
	var options=ranked.slice(0,3)
	if event=="rescue" and "guardian" in ranks:
		options=["guardian","bastion","mirror"]
	elif p.weapon=="shield" and event not in ["combo","interrupt"] and ranks[ranked.front()]<=maxf(ranks.guardian,maxf(ranks.breaker,ranks.mirror))+25:
		options=["guardian","breaker","mirror"]
		options.sort_custom(func(a,b):return ranks[a]>ranks[b])
	var subject=main_skill(p,skills)
	p.research={"stage":"spark","seen":false,"choices":options,"event":moment.duplicate(true),"weapon":p.weapon,
		"quote":CUES.get(event,CUES.practice),"basis":subject,"magic":main_skill(p,skills,true),
		"seed":int(h.salt)^int(h.totals.battles*397)^int(h.totals.get("damage",0))}

static func skip(p:Dictionary) -> bool:
	if p.ultimate or p.research.get("stage")!="spark": return false
	p.research={"stage":"seeking","after":p.chronicle.totals.battles,"seen":true}
	return true

static func start(p:Dictionary, direction:String) -> bool:
	var r=p.research
	if p.ultimate or r.get("stage")!="spark" or (direction!="self" and direction not in r.choices): return false
	var rng=RandomNumberGenerator.new()
	rng.seed=r.seed
	var index=0 if rng.randf()<0.77 else rng.randi_range(1,2)
	r.autonomous=direction=="self"
	r.path=r.choices[index] if r.autonomous else direction
	var path=PATHS[r.path]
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
	var matching=course==r.weapon or (r.path in ["storm","rescue","bind"] and course in ["control","faith","spirit"]) or course=="field"
	if matching: r.lessons+=1
	r.elapsed+=mini(7,r.left)
	r.effort+=mini(4,teachers)*2+buildings[0]+buildings[2]+(3 if matching else 0)
	r.left=maxi(0,r.left-7)
	if r.left: return false
	var score=p.stats[PATHS[r.path][2]]*2+r.roll+r.effort+r.affinity*9+int(p.chronicle.mastery.get(r.basis,0)*0.25)
	r.tier=3 if score>=64 else (2 if score>=42 else 1)
	r.stage="ready"
	r.seen=false
	return true

static func rename(p:Dictionary, proposed:String) -> bool:
	var cleaned=proposed.strip_edges().replace("\n"," ").replace("\r"," ").replace("\t"," ")
	if not p.ultimate or cleaned.is_empty() or cleaned.length()>18: return false
	p.ultimate.name=cleaned
	return true
