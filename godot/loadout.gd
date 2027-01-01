extends RefCounted
# One ordered set of three active skills per weapon. A trait is personal and
# stays selected across weapon changes, even if a new set lacks a trigger.
const LIMIT = 3
const TRAITS = {
	"pursuit":{"name":"사냥 본능", "icon":"hunter", "need":"기본 특성", "effect":"처치하면 재사용 시간이 가장 많이 남은 기술 하나를 즉시 준비합니다."},
	"medic":{"name":"응급 처치", "icon":"mend", "need":"기본 특성", "effect":"기본 공격 3회마다 체력 비율이 가장 낮은 아군을 12 회복합니다."},
	"guard":{"name":"호위 본능", "icon":"intercept", "need":"기본 특성", "effect":"거리 155 이내 동료가 피격되면 피해를 최대 12 막고 적을 2초간 도발합니다. 재사용 5초."},
	"tempo":{"name":"연속기", "icon":"flurry", "need":"같은 무기 기술 2개", "effect":"3초 안에 다른 무기 기술을 이어 쓰면 앞 기술의 대기가 2초 줄고 즉시 기본 공격을 준비합니다."},
	"enchant":{"name":"마검 각인", "icon":"forge", "need":"무기 기술과 마법 습득", "effect":"마법 후 4초 안에 무기 기술을 쓰면 명중 지점 반경 100에 추가 피해 14를 줍니다."},
	"resonance":{"name":"원소 공명", "icon":"chain", "need":"서로 다른 속성 마법 2개", "effect":"4초 안에 다른 속성 마법을 이어 쓰면 주변 적에게 피해 10을 주고 1.2초간 속박합니다."},
	"vengeance":{"name":"가시 방벽", "icon":"bulwark", "need":"보호막 기술 습득", "effect":"보호막을 부여할 때 대상에게 3초간 기본 공격 피해를 6 되돌려 주는 가시를 부여합니다."},
	"overflow":{"name":"치유의 여운", "icon":"aegis", "need":"치유 기술 습득", "effect":"회복 기술로 실제 회복한 양의 60%만큼 같은 대상에게 보호막을 더합니다. 최대 24."},
	"predator":{"name":"상처 추적", "icon":"rend", "need":"출혈·화상·중독 기술 습득", "effect":"출혈·화상·중독 상태인 적을 기본 공격하면 추가 피해 10을 주고 자신의 체력을 6 회복합니다."},
	"ambush":{"name":"약점 포착", "icon":"snare", "need":"기절·속박·둔화 기술 습득", "effect":"행동을 방해받는 적을 기본 공격하면 3초간 표식을 남겨 아군의 모든 피해가 5 증가합니다."},
	"volley":{"name":"원거리 제압", "icon":"snipe", "need":"원거리 공격 기술 습득", "effect":"150 이상 거리에서 피해를 주면 대상을 1.5초간 속박하고 다음 기본 공격을 준비합니다. 재사용 5초."},
	"rally":{"name":"전장의 함성", "icon":"banner", "need":"광역 기술 습득", "effect":"기술 한 번으로 적 둘 이상에게 즉시 피해를 주면 아군 전원이 3초 동안 기본 공격 피해 +4를 얻습니다."}
}

const OPS = {
	"vengeance":["escort","protect","brace","party"],
	"overflow":["recover","nurse","restore","herbHeal","regen"],
	"predator":["burn","bleed","poison","cloud","scorch"],
	"ambush":["stun","slow","root","bind","chill","arc"],
	"rally":["splash","blast","rebound","arc","split","line"]
}
const SPECIALS = {
	"vengeance":["aegis","banner"],
	"overflow":["drain","mend"],
	"predator":["rend","venom"],
	"ambush":["nova","sweep","snare","pin"],
	"rally":["sweep","cleave","pierce","rain","chain","nova"]
}
const VETERANS = {
	"shield":["vengeance","bash","bulwark","aegis"],
	"staff":["overflow","staffJab","mend","aegis"],
	"bow":["volley","rain","mark","snare"],
	"axe":["rally","chop","crescent","chain"]
}

static func supports(skill: Dictionary, trait_id: String) -> bool:
	if trait_id=="volley":
		return skill.id in ["rain","snipe","snare","chain","nova","drain"] or skill.group=="bow" or skill.get("reach",0)>=150
	if skill.id in SPECIALS.get(trait_id,[]): return true
	for op in skill.get("effects",[]):
		if op[0] in OPS.get(trait_id,[]): return true
	return false

static func compatible(ids:Array, skills:Dictionary, key:String) -> bool:
	if key in ["pursuit","medic","guard"]: return true
	var weapons={}
	var elements={}
	for id in ids:
		var skill=skills[id]
		if key in OPS or key=="volley":
			if supports(skill,key): return true
		elif skill.group=="magic": elements[skill.element]=true
		else:
			weapons[skill.group]=weapons.get(skill.group,0)+1
			if key=="tempo" and weapons[skill.group]>=2: return true
	if key=="enchant": return not elements.is_empty() and not weapons.is_empty()
	if key=="resonance": return elements.size()>=2
	return false

static func starter(p:Dictionary) -> String:
	return ["pursuit","medic","guard"][int(p.face)%3]

static func valid(p:Dictionary, skills:Dictionary, id:String, weapon:String) -> bool:
	return id in p.known and id in skills and skills[id].group in [weapon,"magic"]

static func sanitise(p:Dictionary, skills:Dictionary, weapon:String, ids:Array) -> Array:
	var clean=[]
	for id in ids:
		if valid(p,skills,id,weapon) and id not in clean:
			clean.append(id)
			if clean.size()==LIMIT: break
	return clean

static func migrate(p:Dictionary, skills:Dictionary, weapons:Dictionary):
	if not p.has("decks"):
		# Preserve the v0.9 weapon-first cast order and explicit empty slots.
		p.decks={}
		var old=p.get("slots",{})
		for w in weapons:
			p.decks[w]=sanitise(p,skills,w,old.get(w,[])+old.get("magic",[]))
		p.erase("slots")
	else:
		for w in p.decks:
			p.decks[w]=sanitise(p,skills,w,p.decks[w])
	if p.get("passive","") not in TRAITS or not compatible(p.known,skills,p.passive):
		p.passive=starter(p)

static func equip_passive(p:Dictionary, skills:Dictionary, key:String) -> bool:
	if key not in TRAITS or not compatible(p.known,skills,key): return false
	p.passive=key
	return true

static func equip(p:Dictionary, skills:Dictionary, id:String, index:int) -> bool:
	if not valid(p,skills,id,p.weapon): return false
	var deck:Array=p.decks[p.weapon]
	if index<0 or index>=LIMIT or index>deck.size(): return false
	var old=deck.find(id)
	if old>=0:
		if index>=deck.size(): return false
		deck[old]=deck[index]
	if index==deck.size(): deck.append(id)
	else: deck[index]=id
	return true

# Put the enabler first, then the follow-up. Preserve the remaining choices.
static func suggested(p:Dictionary, skills:Dictionary) -> Array:
	var pool=sanitise(p,skills,p.weapon,p.decks[p.weapon])
	for id in p.known:
		if valid(p,skills,id,p.weapon) and id not in pool: pool.append(id)
	var key=p.passive
	var chosen=[]
	if not compatible(pool,skills,key): return []
	if key in ["enchant","resonance","tempo"]:
		for id in pool:
			var spell=skills[id].group=="magic"
			if (key=="tempo" and spell) or (key!="tempo" and not spell): continue
			for other in pool:
				if other!=id and compatible([id,other],skills,key):
					chosen=[id,other]
					break
			if chosen: break
	elif key in OPS or key=="volley":
		for id in pool:
			if supports(skills[id],key):
				chosen.append(id)
				break
	else: return []
	return sanitise(p,skills,p.weapon,chosen+pool)
