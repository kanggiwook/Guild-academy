extends RefCounted

# Catalog, generated techniques and the editor all use this serializable shape.
# Distance: world pixels. Animation and status durations: ticks (10 per second).
# DoT periods and skill.cd are expressed in seconds, as in skills.json.
const REACH = {"sword":52,"spear":89,"bow":226,"dagger":43,"axe":61,"hammer":57,"shield":48,"staff":77,"magic":195}
const ELEMENT = {"sword":"검","spear":"창","bow":"활","dagger":"단검","axe":"도끼","hammer":"망치","shield":"방패","staff":"지팡이",
	"ice":"냉기","fire":"화염","storm":"번개","earth":"대지","wind":"바람","light":"빛","shadow":"암흑","nature":"자연"}
const RESOURCE = {"energy":"기력","mana":"마나","hp":"체력"}
const CONDITION = {"ready":"교전 중","execute":"적 체력 45% 이하","wounded":"아군 부상","patient":"아군 체력 80% 이하",
	"desperate":"자신 체력 35% 이하","close":"거리 100 이내 적","flanked":"거리 145 이내 적 2명 이상",
	"marked":"표식·행동 제한·지속 피해 중인 적","ally_low":"아군 체력 35% 이하",
	"crisis":"동료 체력 35% 이하","blocked":"최근 4초 내 방어 성공","crowd":"적 2인 이상 또는 우두머리","danger":"아군 체력 65% 이하",
	"finish":"적 체력 50% 이하","casting":"적이 공격 준비 중","hurt":"자신 체력 80% 이하",
	"support":"부상한 아군 존재","interrupt":"시전 중 또는 체력 50% 이하인 적","protect":"동료가 공격받거나 체력 65% 이하"}
const TARGET = {"focus":"공격 대상","near":"가장 가까운 적","far":"가장 먼 적","weak":"체력 비율 최저 적","strong":"체력 최다 적",
	"threat":"위급한 아군과 가까운 적","flank":"늑대·박쥐 우선","archer":"원거리 적 우선","crowd":"적이 밀집한 지점",
	"ally":"가장 위급한 아군","attacker":"위기 동료를 노리는 적","source":"막아낸 공격의 주인"}
const MOVE = {"stand":"제자리","dash":"돌진","retreat":"후퇴","intercept":"호위 돌진","break":"돌파",
	"leap":"도약","blink":"측면 이동"}
const AREA = {"single":"단일","cone":"부채꼴","circle":"원형","line":"직선","party":"아군 전체","chain":"연쇄","self":"자신"}
const ATTACK = {"strike":"타격","burst":"연격","shot":"사격","spell":"마법","heal":"회복","guard":"방어","riposte":"반격","drain":"흡수"}
const LINK = {"none":"독립 사용","mark":"표식 대상 추가 피해","wound":"지속 피해 중인 적 추가 타격",
	"bound":"행동이 제한된 적 추가 타격","spell":"마법 후 무기 강화","weapon":"무기 후 주문 강화","guard":"보호막을 두른 동안 강화",
	"element":"다른 속성 주문에 이어 강화"}
const EXTRA = {"sword":["bleed",2,2],"spear":["delay",6],"bow":["mark",25],"dagger":["poison",3,3],
	"axe":["expose",30,4],"hammer":["stun",7],"shield":["brace",12],"staff":["nurse",11],
	"fire":["burn",4,3],"ice":["slow",26],"storm":["arc",12,6],"earth":["brace",15],
	"wind":["refresh",5],"light":["restore",8],"shadow":["weaken",28],"nature":["regen",5,3]}
const EXTRA_DESC = {"sword":"2초 출혈","spear":"공격 0.6초 지연","bow":"표식 2.5초","dagger":"3초 중독",
	"axe":"약점 3초","hammer":"기절 0.7초","shield":"자신 보호막 12","staff":"아군 회복 11",
	"fire":"3초 화상","ice":"둔화 2.6초","storm":"주변 적 추가 번개","earth":"자신 보호막 15",
	"wind":"아군 공격 대기 0.5초 단축","light":"전원 회복 8","shadow":"약화 2.8초","nature":"3초간 아군 회복"}
# The first catalog generation did not store structured effect data.
const FIRST = {
	"cleave":[["radial",22,95]],"rush":[["dash",18]],"riposte":[["counter",30,8]],
	"execute":[["hit",36]],"flurry":[["combo",7,3,3]],"rend":[["hit",10],["bleed",5,3,10]],
	"pierce":[["hit",14],["pierce",14,150]],"sweep":[["radial",10,110,10]],
	"pin":[["hit",14],["root",20]],"skewer":[["ratio",20,12]],"thrust":[["combo",11,2,5]],"banner":[["party",10],["rally",40,4]],
	"rain":[["splash",12,140]],"snipe":[["hit",29]],"snare":[["hit",12],["stun",20]],
	"venom":[["hit",6],["poison",5,5]],"mark":[["hit",8],["mark",40]],"double":[["combo",9,2,3]],
	"nova":[["splash",8,105,15]],"chain":[["chain",15,10,5]],"haste":[["haste",30]],
	"mend":[["heal",28]],"aegis":[["party",16]],"drain":[["drain",16]]
}
const FIRST_REACH = {"rush":110,"pierce":100,"sweep":110,"pin":150,"skewer":90,"thrust":90,
	"rain":220,"snipe":300,"snare":240,"mend":240}
const FIRST_AIM = {"snare":"flank","pin":"flank","snipe":"far","nova":"threat","mend":"ally"}
const FIRST_IF = {"execute":"execute","mend":"patient","drain":"wounded"}
const BASIC_MOTION = {"sword":"slash","dagger":"slash","bow":"shoot","spear":"thrust","staff":"thrust",
	"axe":"smash","hammer":"smash","shield":"guard","magic":"cast"}

static func compile(source: Dictionary) -> Dictionary:
	if source.is_empty() or source.has("modules"):
		return source
	var skill = source.duplicate(true)
	var group = skill.get("group","sword")
	var id = skill.id
	var magic = group=="magic"
	var reach = int(skill.get("reach",FIRST_REACH.get(id,REACH.get(group,65))))
	var target = skill.get("aim",FIRST_AIM.get(id,"focus"))
	var condition = FIRST_IF.get(id,"ready")
	var actions: Array = skill.get("effects",FIRST.get(id,[])).duplicate(true)
	if id=="bash":
		skill.name = "방패 강타"
		skill.desc = "공격 대상에게 공격력 115% 피해와 1초 기절"
		skill.cd = 5
		actions = [["scale",115],["stun",10]]
	if actions.is_empty():
		actions = [["hit",10]]
	var attack = "spell" if magic else "shot" if group=="bow" else "strike"
	var motion = BASIC_MOTION.get(group,"slash")
	var area = "single"
	var radius = 0
	var distance = 0
	var move = "stand"
	var hits = 1
	var interval = 0
	var scale = 0
	var link = "none" if skill.get("basic",false) else "weapon" if magic else "spell"
	var primary = actions[0][0]
	var resource = "mana" if magic else "energy"
	var cost = 10+int(skill.get("cd",5))*2+(3 if magic else 0)
	for action in actions:
		var op = action[0]
		match op:
			"scale":
				scale = int(action[1])
				cost = 32
			"dash":
				move = "dash"
				motion = "dash"
				distance = reach
				link = "bound"
			"retreat":
				move = "retreat"
				distance = int(action[1])
			"radial","splash","blast":
				area = "circle"
				radius = int(action[2])
				if op=="radial": motion = "spin"
			"line","pierce":
				area = "line"
				radius = 46
				motion = "thrust" if group!="bow" else "shoot"
			"chain","arc","rebound","split":
				area = "chain"
				radius = 235 if op=="chain" else 325 if op=="split" else 250
			"combo":
				attack = "burst"
				hits = int(action[2])
				interval = int(action[3])
				link = "wound"
			"delay","stun","root":
				if not skill.get("basic",false): link = "mark"
			"finish","ratio":
				link = "wound"
			"wound":
				resource = "hp"
				cost = 7
				link = "guard"
			"scorch","cloud","bind","silence","blind","chill":
				area = "circle"
				radius = maxi(radius,int(action[1]))
			"pulse","erupt":
				area = "circle"
				radius = int(action[2])
				interval = int(action[3])
			"drain","heal":
				attack = op
				motion = "heal" if op=="heal" else "cast"
				link = "none"
			"party","counter","haste":
				if primary==op:
					attack = "guard"
					area = "party"
					motion = "guard"
					link = "none"
	if magic and link=="weapon" and (area=="circle" or primary=="chain"):
		link = "element"
	if not skill.get("basic",false) and condition=="ready":
		var ops = actions.map(func(action): return action[0])
		if primary=="finish": condition = "finish"
		elif primary=="wound" or "recover" in ops: condition = "hurt"
		elif "nurse" in ops or "herbHeal" in ops or "regen" in ops: condition = "support"
		elif "escort" in ops: condition = "protect"
		elif "silence" in ops or "delay" in ops and target!="focus": condition = "interrupt"
		elif "scorch" in ops or "cloud" in ops or "erupt" in ops: condition = "crowd"
	if motion=="slash":
		if skill.get("fx") in ["thrust","pierce","skewer"]: motion = "thrust"
		elif skill.get("fx")=="cleave": motion = "spin"
		elif skill.get("fx")=="execute": motion = "smash"
	var windup = 3 if motion in ["smash","shoot","cast"] else 1 if motion in ["dash","guard","heal"] else 2
	var recovery = 3 if motion in ["smash","spin"] else 2
	skill.modules = {"condition":condition,"target":target,"move":move,"distance":distance,
		"attack":attack,"area":area,"radius":radius,"reach":reach,"hits":hits,"scale":scale,
		"motion_melee":not magic and group!="bow","power":int(actions[0][1]),"element":skill.get("element",group),"effects":actions,
		"link":link,"resource":resource,"cost":cost,
		"timing":{"windup":windup,"interval":interval,"recovery":recovery,"motion":motion}}
	skill.effects = actions
	return skill

# Frozen v0.11 recipes for games saved while a project was already underway.
# condition, target, move, attack, area, reach, travel, radius, scale %, cost, cd, preparation, recovery, motion
const RECIPES = {
	"guardian":["crisis","attacker","intercept","strike","single",155,95,0,135,58,14,1,8,"dash"],
	"breaker":["ready","crowd","break","strike","cone",155,100,137,155,54,13,4,7,"smash"],
	"mirror":["blocked","source","stand","riposte","single",215,0,0,105,46,11,1,5,"guard"],
	"volley":["ready","far","retreat","shot","line",325,48,42,62,52,13,3,6,"shoot"],
	"duel":["ready","strong","dash","burst","single",153,110,0,55,56,12,2,5,"dash"],
	"rescue":["danger","ally","stand","heal","party",265,0,220,0,37,12,2,5,"heal"],
	"storm":["crowd","crowd","stand","spell","circle",280,0,122,124,45,14,5,7,"cast"],
	"hunt":["finish","weak","dash","strike","single",194,152,0,225,48,11,2,5,"dash"],
	"bastion":["ready","threat","stand","guard","party",190,0,186,0,55,16,2,6,"guard"],
	"bind":["ready","archer","stand","spell","circle",248,0,110,104,42,13,3,5,"cast"]
}
# Derive the UI text from the executable operands themselves, including upgrades.
static func _details(key:String, actions:Array) -> String:
	var first = actions[0]
	var second = actions[1] if actions.size()>1 else []
	match key:
		"guardian": return "기절 %.1f초 · 동료 보호막 %d (%.1f초)"%[second[1]*0.1,actions[2][1],actions[2][2]*0.1]
		"breaker": return "전방 120도 · %d 밀침 · 방어 %d 감소 (%.1f초)"%[second[1],actions[2][2],actions[2][1]*0.1]
		"mirror": return "직전에 막은 피해의 %d%%를 더해 반격"%first[2]
		"volley": return "관통 사격 %d회 후 후퇴"%first[2]
		"duel": return "돌진 후 %d연격 · %d초간 0.5초마다 출혈 %d"%[first[2],second[2],second[1]]
		"rescue": return "동료 회복 %d · 전원 보호막 %d"%[first[1],second[1]]
		"storm": return "광역 폭발 후 %.1f초 뒤 추가 피해 %d"%[second[2]*0.1,second[1]]
		"hunt": return "대상 처치 시 기력 %d 회복"%second[1]
		"bastion": return "전원 보호막 %d · %.1f초간 피격 시 %d 반사"%[first[1],second[1]*0.1,second[2]]
		"bind": return "%.1f초 속박 · 다음 공격 %.1f초 지연"%[second[1]*0.1,actions[2][1]*0.1]
	return ""
static func ultimate(base:Dictionary, archetype:String, tier:int=1) -> Dictionary:
	if not RECIPES.has(archetype): return {}
	var s = base.duplicate(true)
	var v = RECIPES[archetype]
	var level = clampi(tier,1,3)-1
	var element = str(s.get("element",s.get("group","sword")))
	var scale = int(v[8]) + (0 if v[8]==0 else 8 if v[3] in ["shot","burst"] else 20)*level
	var radius = int(v[7]) + (8*level if v[7] else 0)
	var timing = {"windup":v[11],"recovery":v[12],"interval":2 if archetype in ["volley","duel"] else 0,"motion":v[13]}
	var effects: Array = []
	var hits = 1
	match archetype:
		"guardian": effects = [["scale",scale],["stun",14+2*level],["ward",32+level*9,30]]
		"breaker": effects = [["scale",scale],["push",48+12*level],["sunder",40,4+level*2]]
		"mirror": effects = [["reflect",scale,180+level*40]]
		"volley","duel":
			hits = 3 if archetype=="volley" else 4
			effects = [["series",scale,hits,2]]
			if archetype=="duel": effects.append(["bleed",3+level,3])
		"rescue": effects = [["heal",46+12*level],["party",14+level*6]]
		"storm": effects = [["scale",scale],["aftershock",13+level*4,8]]
		"hunt": effects = [["scale",scale],["refund",25+level*6]]
		"bastion": effects = [["party",26+level*9],["thorn",40+level*5,9+level*3]]
		"bind": effects = [["scale",scale],["root",22+level*4],["delay",10+level*2]]
	var rider = EXTRA.get(element,["brace",12]).duplicate()
	if archetype in ["rescue","bastion"] and rider[0] not in ["refresh","restore","brace","regen","nurse"]:
		rider = ["rally",35,5] if element in ["fire","sword","axe"] else ["haste",22] if element in ["storm","bow","dagger"] else ["counter",32,7]
	var rider_desc = {"rally":"전원 공격 강화","haste":"전원 가속","counter":"전원 반격"}.get(rider[0],EXTRA_DESC.get(element,"보호막 12"))
	s.ultimate = true
	s.tier = level+1
	s.archetype = archetype
	s.cd = v[10]-level
	s.element = element
	s.reach = v[5]
	s.desc = _details(archetype,effects)+" · "+rider_desc
	s.modules = {"condition":v[0],"target":v[1],"move":v[2],"attack":v[3],"area":v[4],"reach":v[5],
		"radius":radius,"motion_melee":v[3] in ["strike","burst"],"distance":v[6],"power":effects[0][1],"scale":scale,"hits":hits,"cost":v[9],
		"resource":"mana" if v[3] in ["spell","heal"] else "energy","timing":timing,"element":element,
		"effects":effects,"rider":rider,"link":"guard" if v[3]=="riposte" else "bound" if v[3] in ["burst","shot"] else "none"}
	return s

static func describe(source:Dictionary) -> Dictionary:
	var s = compile(source)
	if not s.has("modules"): return {}
	var m = s.modules
	var timing = m.timing
	var strength = " · 공격력 %d%%"%m.scale if m.scale else ""
	var count = " ×%d"%m.hits if m.hits>1 else ""
	var interval = " · 간격 %.1f초"%(timing.interval*0.1) if timing.interval else ""
	var link=LINK[m.link]
	if s.get("composed",false) and m.target=="ally" and m.link!="none":
		link={"spell":"마법 후","weapon":"무기 기술 후","guard":"보호막 유지 시","element":"이전 주문과 다른 속성 시"}[m.link]+" 보호막 +5"
	return {"condition":CONDITION.get(m.condition,m.condition),"target":TARGET.get(m.target,m.target),
		"move":MOVE[m.move]+(" %d"%m.distance if m.distance else ""),"attack":ATTACK[m.attack]+strength+count,
		"area":AREA[m.area]+(" %d"%m.radius if m.radius else "")+" · 사거리 %d"%m.reach,
		"element":ELEMENT.get(m.element,m.element),"effects":s.get("desc",""),"link":link,
		"cost":"%s %d · 재사용 %s초"%[RESOURCE[m.resource],m.cost,s.cd],
		"timing":"준비 %.1f초 · 후딜 %.1f초"%[timing.windup*0.1,timing.recovery*0.1]+interval}
