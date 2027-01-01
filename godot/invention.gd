extends RefCounted

# Each observation votes for individual modules. No skill or role supplies
# a complete build. The ballot is saved at inspiration, before the player edits it.
const M=preload("res://modules.gd")
const AXES=["condition","target","move","attack","area","effect","element","link"]
const LABELS=["발동 조건","대상","이동","공격","범위","부가 효과","속성","연계"]
const EFFECT={"stun":"기절","root":"속박","slow":"둔화","push":"밀쳐내기","pull":"끌어당기기","sunder":"방어 감소",
	"bleed":"출혈","burn":"화상","poison":"중독","delay":"시전 차단","mark":"표식","weaken":"약화","aftershock":"지연 폭발",
	"heal":"회복","barrier":"보호막","quicken":"가속","inspire":"공격 강화","thorns":"피해 반사"}
const SUPPORT=["ally_low","patient","danger"]
const BUFF=["heal","barrier","quicken","inspire","thorns"]
const PREFIX={"stand":"고요한","retreat":"물러서는","dash":"몰아치는","leap":"비상하는","blink":"찰나의"}
const NOUN={"single":"송곳니","cone":"파도","circle":"소용돌이","line":"섬광","chain":"사슬","party":"성역"}
const MOTIF={"stun":"뇌명","root":"가시","slow":"서리","push":"폭풍","pull":"인력","sunder":"파쇄","bleed":"핏빛",
	"burn":"화염","poison":"맹독","delay":"침묵","mark":"낙인","weaken":"황혼","aftershock":"잔향",
	"heal":"새벽","barrier":"수호","quicken":"순풍","inspire":"용기","thorns":"거울"}
const ATTRIBUTE={"strike":["근력","신체"],"burst":["민첩","신체"],"riposte":["판단","정신"],
	"shot":["정밀","기술"],"spell":["제어","마력"],"guard":["협동","정신"],"heal":["신앙","마력"]}

var pool={}
var stats={}
var traits={}
var totals={}

func vote(axis,key,points,why):
	if points<=0: return
	var row=pool[axis].get(key,{"score":0.0,"weight":0.0,"reason":""})
	row.score+=points
	if points>row.weight:
		row.weight=points
		row.reason=why
	pool[axis][key]=row

# A saturating curve prevents a common event like a basic hit from always
# outvoting rarer rescues, interrupts or returns to the back line.
func evidence(feat,label,scale,axis,key,strength):
	var n=totals.get(feat,0)
	if n>0: vote(axis,key,strength*n/(float(n)+scale),"%s %d"%[label,n])

func collect(p,r,skills):
	for axis in AXES: pool[axis]={}
	stats=p.stats
	traits=p.chronicle.personality
	totals=p.chronicle.totals
	var w=r.weapon
	var weapon=M.ELEMENT[w]+" 훈련"
	var ranged=w in ["bow","staff"]
	vote("condition","ready",9+stats["판단"]*.6,"판단 %d"%stats["판단"])
	vote("condition","close",5 if ranged else 12,"근접 대응")
	vote("condition","hurt",6+traits["용기"]*.13,"용기 %d"%traits["용기"])
	vote("target","focus",12,"집중 %d"%stats["집중"])
	vote("target","near",8,"판단 %d"%stats["판단"])
	vote("target","weak",traits["공격성"]*.14,"공격성 %d"%traits["공격성"])
	vote("target","strong",traits["용기"]*.15,"용기 %d"%traits["용기"])
	vote("move","stand",9+stats["균형"]*.35,"균형 %d"%stats["균형"])
	vote("move","retreat",18 if ranged else 6,weapon)
	vote("move","dash",6+stats["기동"]*.6,"기동 %d"%stats["기동"])
	vote("move","leap",stats["민첩"]*.85,"민첩 %d"%stats["민첩"])
	vote("attack",{"bow":"shot","staff":"spell"}.get(w,"strike"),18,weapon)
	vote("attack","burst",stats["민첩"]*1.3,"민첩 %d"%stats["민첩"])
	vote("area","single",5+stats["정밀"],"정밀 %d"%stats["정밀"])
	vote("area","line",16 if w in ["spear","bow"] else 6,weapon)
	vote("area","circle",stats["제어"]*.75,"제어 %d"%stats["제어"])
	vote("area","cone",15 if w in ["hammer","axe","shield"] else 6,weapon)
	vote("effect","slow",6,"기본 견제")
	vote("effect","sunder",stats["근력"]*.9,"근력 %d"%stats["근력"])
	vote("effect","mark",stats["정밀"]*.75,"정밀 %d"%stats["정밀"])
	vote("element",w,12,weapon)
	vote("link","none",10,"독립 발동")
	vote("link","spell",5,"마법 연계")
	vote("link","weapon",5,"무기 연계")
	if w=="staff":
		vote("move","blink",stats["감응"]*1.6,"감응 %d"%stats["감응"])
		vote("area","chain",stats["제어"]*1.7,"제어 %d"%stats["제어"])
	if w=="shield" or totals.get("healing",0)>0 or totals.get("guards",0)>0 or totals.get("rescues",0)>0:
		vote("condition","danger",traits["동료애"]*.21,"동료애 %d"%traits["동료애"])
		vote("condition","patient",traits["희생정신"]*.20,"희생정신 %d"%traits["희생정신"])
		vote("attack","guard",stats["방어"],"방어 %d"%stats["방어"])
		vote("attack","heal",stats["신앙"],"신앙 %d"%stats["신앙"])
		vote("area","party",stats["협동"]*.9,"협동 %d"%stats["협동"])
		for key in BUFF: vote("effect",key,7,"동료 지원")
	evidence("guards","동료 보호",2,"condition","crisis",32)
	evidence("guards","동료 보호",3,"attack","guard",33)
	evidence("guards","동료 보호",3,"effect","barrier",32)
	evidence("guards","동료 보호",2,"area","party",20)
	evidence("assists","대신 받은 공격",1,"move","dash",28)
	evidence("assists","대신 받은 공격",1,"target","threat",45)
	evidence("rescues","동료 구조",1,"condition","ally_low",57)
	evidence("rescues","동료 구조",1,"move","leap",32)
	evidence("rescues","동료 구조",2,"effect","heal",34)
	evidence("healing","회복량",45,"condition","patient",54)
	evidence("healing","회복량",30,"attack","heal",42)
	evidence("healing","회복량",50,"effect","quicken",33)
	evidence("blocks","공격 방어",5,"condition","blocked",44)
	evidence("blocks","공격 방어",4,"move","stand",17)
	evidence("blocks","공격 방어",5,"link","guard",32)
	evidence("blocked","막은 피해",60,"effect","thorns",28)
	evidence("counters","반격",1,"condition","blocked",44)
	evidence("counters","반격",1,"effect","weaken",40)
	evidence("dashes","돌진 공격",3,"move","dash",38)
	evidence("dashes","돌진 공격",3,"area","line",31)
	evidence("dashes","돌진 공격",3,"target","far",28)
	evidence("dashes","돌진 공격",3,"effect","bleed",27)
	evidence("interrupts","시전 차단",1,"condition","interrupt",53)
	evidence("interrupts","시전 차단",1,"target","archer",38)
	evidence("interrupts","시전 차단",1,"effect","delay",53)
	evidence("pushes","밀쳐내기",2,"effect","push",55)
	evidence("pushes","밀쳐내기",2,"area","cone",35)
	evidence("pushes","밀쳐내기",2,"move","leap",25)
	evidence("returns","후방 복귀",2,"move","retreat",39)
	evidence("fallbacks","후퇴 기동",3,"move","retreat",37)
	evidence("fallbacks","후퇴 기동",3,"effect","slow",31)
	evidence("ranged","원거리 공격",6,"attack","shot",34)
	evidence("ranged","원거리 공격",6,"target","far",29)
	evidence("ranged","원거리 공격",5,"area","line",25)
	evidence("controls","행동 방해",3,"effect","root",37)
	evidence("controls","행동 방해",4,"link","bound",27)
	evidence("combos","연계",3,"attack","burst",38)
	evidence("combos","연계",3,"effect","aftershock",30)
	evidence("combos","연계",3,"effect","inspire",34)
	evidence("multi","다중 적중",3,"area","circle",33)
	evidence("multi","다중 적중",3,"condition","crowd",38)
	evidence("multi","다중 적중",3,"target","crowd",40)
	evidence("magic","마법 시전",4,"attack","spell",44)
	evidence("magic","마법 시전",5,"move","blink",35)
	evidence("magic","마법 시전",4,"area","chain",29)
	evidence("magic","마법 시전",4,"link","element",23)
	evidence("kills","처치",4,"condition","finish",35)
	evidence("kills","처치",4,"target","weak",20)
	evidence("clutch","빈사 생존 승리",1,"condition","desperate",59)
	evidence("desperate","빈사 경험",1,"condition","desperate",38)
	evidence("closing","근접 적중",7,"condition","close",9)
	evidence("crowded","포위 경험",2,"condition","flanked",24)
	evidence("crowded","포위 경험",3,"area","circle",10)
	evidence("crowded","포위 경험",3,"effect","push",15)
	evidence("afflicted","상태이상 추격",4,"condition","marked",40)
	evidence("afflicted","상태이상 추격",5,"link","wound",22)
	match p.tactic:
		"hold": vote("target","threat",19,"전열 수비")
		"flank": vote("target","archer",21,"측면 돌파")
		"kite": vote("move","retreat",18,"거리 유지")
	for id in p.chronicle.casts:
		if not skills.has(id): continue
		var source=skills[id]
		var m=source.modules
		var mastery=p.chronicle.mastery[id]
		var why="%s 숙련 %d"%[source.name,mastery]
		var weight=4+sqrt(mastery)*1.65
		if source.group=="magic" and p.get("affinities",{}).get(m.element) in ["S","A"]:
			weight*=1.25
		for axis in ["element","area","move","attack","link","target"]:
			if m[axis] in ["ally","none","focus","stand","single","strike","drain"]: continue
			vote(axis,m[axis],weight,why)
		for op in m.effects:
			if op[0] in EFFECT: vote("effect",op[0],weight,why)
			if op[0] in ["burn","poison","bleed"]: vote("link","wound",weight,why)
			if op[0]=="mark": vote("link","mark",weight,why)
	var event=r.event.highlight.get("kind","practice")
	var cue={"boss":["target","strong"],"stand":["target","threat"],"tide":["area","circle"],
		"rescue":["condition","crisis"],"counter":["condition","blocked"],"guard":["target","threat"],
		"dash":["move","dash"],"push":["effect","push"],"clutch":["condition","desperate"],
		"combo":["attack","burst"],"return":["move","retreat"],"interrupt":["condition","interrupt"]}
	if event in cue: vote(cue[event][0],cue[event][1],36,"깨달음의 순간")
	if event=="guard" and "danger" in pool.condition:
		vote("condition","danger",10,"동료 보호 경험")
	if "blocked" in pool.condition:
		vote("attack","riposte",47,"방어 후 반격")
		vote("effect","stun",12,"방어 훈련")
	if "crisis" in pool.condition: vote("effect","stun",15,"위기 개입")
	# Small, stable tie breaker, independent from combat, calendar and UI.
	for axis in pool:
		for key in pool[axis]:
			pool[axis][key].score+=float(hash(str(r.seed)+axis+key)%1000)/330.0
	return pool

static func label_for(axis,key):
	var names={"condition":M.CONDITION,"target":M.TARGET,"move":M.MOVE,"attack":M.ATTACK,
		"area":M.AREA,"effect":EFFECT,"element":M.ELEMENT,"link":M.LINK}
	return names[axis].get(key,key)

static func reason(r,d,axis):
	return r.pool[axis].get(d[axis],{}).get("reason",label_for("condition",d.condition))

# Directed constraints only depend on earlier axes. Editing the trigger thus
# repairs incompatible fields without replacing independent player choices.
static func options(r,d,axis):
	var keys=r.pool[axis].keys()
	var support=d.get("condition","") in SUPPORT
	match axis:
		"target":
			if support: return ["ally"]
			if d.condition=="blocked": return ["source"]
			if d.condition=="crisis": return ["attacker"]
		"move":
			if support: keys.erase("retreat")
		"attack":
			if support: return ["guard","heal"]
			keys.erase("guard")
			keys.erase("heal")
			if d.condition!="blocked": keys.erase("riposte")
		"area":
			if d.attack=="riposte": return ["single"]
			if support: return ["single","circle","party"]
			keys.erase("party")
		"effect":
			if support:
				return BUFF.filter(func(k):return k!=("barrier" if d.attack=="guard" else "heal"))
			for k in BUFF: keys.erase(k)
			if d.attack=="burst": keys.erase("push")
		"link":
			if support:
				for key in ["bound","mark","wound"]: keys.erase(key)
	return keys

static func score(r,axis,key):
	return r.pool[axis].get(key,{}).get("score",0.0)

static func complete(r,d,previous=[]):
	for axis in AXES:
		var keys=options(r,d,axis)
		if d.get(axis) in keys: continue
		var best=-INF
		for key in keys:
			var value=score(r,axis,key)
			for other in previous:
				if other[axis]==key: value-=46 if axis in ["condition","area","effect","move"] else 14
			if value>best:
				best=value
				d[axis]=key
	return d

static func valid(r,d):
	for axis in AXES:
		if d.get(axis) not in options(r,d,axis): return false
	return true

static func cycle(r,d,axis,step):
	var keys=options(r,d,axis)
	d[axis]=keys[posmod(keys.find(d[axis])+step,keys.size())]
	complete(r,d)

# Prefer an equally grounded alternative when a classmate has already
# proposed the exact same trigger, movement, shape and status. The director
# remains free to choose the original design, or edit it into a shared tactic.
static func signature(d):
	return [d.condition,d.move,d.area,d.effect]

static func diversify(r,peers):
	var used=[]
	for member in peers:
		var other=member.research
		if other.has("design"): used.append(signature(other.design))
		elif other.has("drafts"): used.append(signature(other.drafts.first))
	if not signature(r.drafts.first) in used: return
	for key in ["second","third"]:
		if signature(r.drafts[key]) not in used:
			var original=r.drafts.first
			r.drafts.first=r.drafts[key]
			r.drafts[key]=original
			return

static func title(d):
	var suffix=NOUN[d.area]
	if d.attack=="burst": suffix="연격"
	elif d.attack=="riposte": suffix="반격"
	elif d.attack=="shot": suffix="화살"
	elif d.attack in ["guard","heal"]:
		suffix={"single":"기도" if d.attack=="heal" else "방패","party":"성역","circle":"결계"}[d.area]
	return PREFIX[d.move]+" "+MOTIF[d.effect]+" "+suffix

static func summary(d):
	return "   ·   ".join(["condition","move","attack","area","effect"].map(func(k):return label_for(k,d[k])))

static func status(id,level):
	# Values are the same operands consumed by Battle._perform.
	var effect={
		"stun":[14+level*2],"root":[19+level*3],"slow":[26+level*4],"push":[50+10*level],
		"pull":[48+level*10],"sunder":[40,4+2*level],"bleed":[3+level,3],"burn":[4+level,3],
		"poison":[3+level,4],"delay":[11+level*2],"mark":[32+level*4],"weaken":[30+level*4],
		"aftershock":[16+level*5,8],"heal":[18+6*level],"barrier":[23+6*level,32],
		"quicken":[20+level*4],"inspire":[35,4+level],"thorns":[40,8+level*2]}
	return [id]+effect[id]

static func effect_text(e):
	var name=EFFECT[e[0]]
	match e[0]:
		"aftershock": return "%.1f초 후 추가 피해 %d"%[e[2]*.1,e[1]]
		"burn","bleed","poison": return "%d초간 %s · %s초마다 %d"%[e[2],name,"0.5" if e[0]=="bleed" else "1",e[1]]
		"push","pull","heal": return "%s %d"%[name,e[1]]
		"barrier": return "보호막 %d (%.1f초)"%[e[1],e[2]*.1]
		"sunder","thorns","inspire": return "%s %d (%.1f초)"%[name,e[2],e[1]*.1]
		"delay": return "시전 차단 · %.1f초 지연"%(e[1]*.1)
	return "%s %.1f초"%[name,e[1]*.1]

static func build(p,r,d,tier,catalog):
	var level=tier-1
	var support=d.target=="ally"
	var magic=d.attack in ["spell","heal"]
	var melee=d.attack in ["strike","burst"]
	var range_bonus={"dash":105,"leap":126,"blink":115}.get(d.move,0)
	var distance=range_bonus if d.move!="retreat" else 60
	var reach=(77+range_bonus if melee else 262 if support or magic else 308 if d.attack=="shot" else 216)
	var area_tax={"cone":17,"circle":26,"line":14,"chain":22,"party":28}.get(d.area,0)
	var radius={"cone":146,"circle":125,"line":43,"chain":154}.get(d.area,0)
	var rare=d.condition in ["desperate","crisis","ally_low","blocked","flanked"]
	var power=154+level*17-area_tax+(22 if rare else 0)
	var hits=3 if d.attack=="burst" else 1
	var motion={"strike":"smash","shot":"shoot","burst":"slash","spell":"cast","heal":"heal","guard":"guard","riposte":"guard"}[d.attack]
	if d.attack=="strike" and d.area=="line": motion="thrust"
	if d.attack=="strike" and d.area=="circle": motion="spin"
	if d.attack=="strike" and d.area=="single": motion="slash"
	var timing={"motion":motion,"windup":1 if rare or d.condition=="interrupt" else (4 if area_tax>18 else 2),
		"interval":2 if hits>1 else 0,"recovery":5+int(area_tax/9.0)+int(range_bonus>0)}
	var secondary=status(d.effect,level)
	var detail=effect_text(secondary)
	var primary=["scale",power]
	if support:
		power=0
		var value=44+level*10-roundi(area_tax*.65)+(8 if rare else 0)
		primary=["heal",value] if d.attack=="heal" else ["barrier",value,40]
		detail=effect_text(primary)+" · "+detail
	elif d.attack=="riposte":
		power=105+level*15
		primary=["reflect",power,180+30*level]
		detail="막은 피해의 %d%% 추가 · "%primary[2]+detail
	elif hits>1:
		power=roundi(power*.415)
		primary=["series",power,hits,2]
	var cost=42+int(area_tax*.44)+int(range_bonus>0)*6+(3 if hits>1 else 0)
	var m={"composed":true,"condition":d.condition,"target":d.target,"move":d.move,"distance":distance,
		"area":d.area,"attack":d.attack,"reach":reach,"radius":radius,"motion_melee":melee,
		"scale":power,"hits":hits,"element":d.element,"power":primary[1],"link":d.link,
		"resource":"mana" if magic else "energy","cost":cost,"timing":timing,"effects":[primary,secondary]}
	if d.condition=="crisis":
		m.rider=["ward",32+level*8,30]
		detail+=" · 위기 동료 보호막 %d (3초)"%m.rider[1]
	elif not support:
		var rider=M.EXTRA[d.element].duplicate()
		if rider[0]!=d.effect:
			m.rider=rider
			detail+=" · "+M.EXTRA_DESC[d.element]
	else:
		# For ally casts elements give exclusively beneficial contributions.
		if d.element in ["light","nature","staff"]:
			m.rider=["restore",6]
			detail+=" · 전원 회복 6"
		elif d.element in ["bow","dagger","wind","storm"]:
			m.rider=["refresh",4]
			detail+=" · 전원 공격 대기 0.4초 단축"
		else:
			m.rider=["brace",10]
			detail+=" · 자신 보호막 10"
	var icon_id=r.icons[d.element]
	var source=catalog[icon_id]
	var name=p.name+"의 "+title(d)
	return {"id":"ult_"+p.id,"name":name,"auto_name":name,"creator":p.name,"owner":p.id,
		"idx":source.idx,"hue":source.hue,"fx":source.fx,"group":r.weapon,"reach":reach,
		"element":d.element,"cd":11+int(area_tax/9.0)+int(range_bonus>0)-level,"desc":detail,
		"modules":m,"tier":tier,"ultimate":true,"composed":true,"effects":m.effects}
