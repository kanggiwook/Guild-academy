extends RefCounted

const LABELS = {
	"auto":"자율 판단", "fallback":"후열 이탈", "rescue":"동료 엄호",
	"disrupt":"시전 견제", "finish":"약적 집중",
}
const DESCRIPTIONS = {
	"auto":"기존 전술에 따라 이동하고 공격합니다.",
	"fallback":"체력 35% 이하에서 최대 2초간 후퇴한 뒤 재참전합니다. 40% 초과 회복 시 다시 발동합니다.",
	"rescue":"체력 35% 이하인 동료를 노리는 적을 집중 공격하고, 경로를 막아 대신 맞습니다.",
	"disrupt":"강타·저주를 준비하거나 주술을 시전하는 적을 우선 노리고 차단기를 먼저 씁니다.",
	"finish":"교전 중 체력이 35% 이하로 떨어진 적 중 남은 체력이 가장 적은 적을 우선 공격합니다.",
}

# Reserve manual slots first. Auto/duplicate entries fill vacancies in party
# order, independently of the encounter RNG. Empty means legacy formation.
static func formation(party:Array) -> Array:
	var occupied := {}
	var slots := []
	for member in party:
		var slot := int(member.get("slot",-1))
		if slot<0 or slot>8 or occupied.has(slot):
			slot = -1
		else:
			occupied[slot] = true
		slots.append(slot)
	if occupied.is_empty():
		return []
	for i in slots.size():
		if slots[i]>=0: continue
		for option in [5,3,8,2,4,1,7,0,6]:
			if not occupied.has(option):
				slots[i] = option
				occupied[option] = true
				break
	return slots

static func offset(slot:int) -> Vector2:
	return Vector2((slot%3-1)*65,(floori(slot/3.0)-1)*55)

static func activate(u:Dictionary, tick:int) -> void:
	if not u.order_active:
		u.order_count += 1
		if u.order_tick<0:
			u.order_tick = tick
		u.order_active = true
		u.until = 0

static func focus(sim, u:Dictionary, opponents:Array) -> Dictionary:
	var best := INF
	var selected := {}
	u.ward_id = ""
	for foe in opponents:
		if foe.hp<=0: continue
		var score:float = u.pos.distance_to(foe.pos)
		match u.order:
			"rescue":
				var victim:Dictionary = sim._by_id.get(foe.preparing.get("to",foe.target),{})
				if not victim or victim.id==u.id or victim.side!=0 or victim.hp<=0 or victim.hp>victim.max_hp*0.35:
					continue
				score += 400.0*victim.hp/victim.max_hp
				if not foe.preparing.is_empty(): score -= 80
			"disrupt":
				if foe.preparing.is_empty(): continue
				if foe.preparing.has("point"):
					score -= 500
				elif foe.species!="shaman":
					continue
			"finish":
				if foe.hp>foe.max_hp*0.35: continue
				score += foe.hp*3000
			_:
				continue
		if score<best:
			best = score
			selected = foe
	if not selected:
		u.order_active = false
		return {}
	activate(u,sim.tick)
	if u.order=="rescue":
		u.ward_id = selected.preparing.get("to",selected.target)
	return selected

# Cross the line of fire only if the position is reachable. Actual protection
# is credited by the ordinary interception test at the instant of impact.
static func screen_ally(sim, u:Dictionary, foe:Dictionary) -> bool:
	if not u.ward_id or sim._has(u,"root"): return false
	var ally:Dictionary = sim._by_id[u.ward_id]
	var gap:float = ally.pos.distance_to(foe.pos)
	if gap<55: return false
	var goal:Vector2 = ally.pos.move_toward(foe.pos,minf(52,gap*0.5))
	if u.pos.distance_to(goal)<16 or not sim._open(goal) or not sim.clear_line(ally.pos,goal,12):
		return false
	u.intent = "동료 엄호"
	sim._move(u,goal,u.speed*1.35)
	return true

# A bounded withdrawal, not endless kiting. Prefer the far side of a living
# teammate; if that lane is blocked, try a clear diagonal along the bank.
static func withdraw(sim, u:Dictionary, opponents:Array) -> bool:
	if u.hp>u.max_hp*0.4:
		u.fell_back = false
	if u.order_active and (sim.tick>=u.fall_until or u.hp>u.max_hp*0.4 or u.pos.distance_to(u.fall_goal)<12):
		u.order_active = false
	if not u.order_active and (u.fell_back or u.hp>u.max_hp*0.35):
		return false
	if sim._has(u,"root"):
		return false
	if not u.order_active:
		var threat:Dictionary = sim._nearest(u.pos,opponents)
		if not threat: return false
		var away:Vector2 = threat.pos.direction_to(u.pos)
		var best := -INF
		for angle in [0.0,0.55,-0.55,1.1,-1.1,1.55,-1.55]:
			for length in [155,90,50]:
				var p:Vector2 = u.pos+away.rotated(angle)*length
				if not sim._open(p) or not sim.clear_line(u.pos,p,12): continue
				var score:float = p.distance_to(threat.pos)
				for ally in sim._allies:
					if ally!=u and ally.hp>0 and p.distance_to(ally.pos)<115 and p.distance_to(threat.pos)>ally.pos.distance_to(threat.pos):
						score += 45
				if score>best:
					best = score
					u.fall_goal = p
		if best==-INF: return false
		activate(u,sim.tick)
		u.fell_back = true
		u.fall_until = sim.tick+20
		u.fallback_start = u.pos
		sim.metrics.retreats += 1
	u.intent = "거리 확보"
	sim._move(u,u.fall_goal,u.speed*1.4)
	u.intent = "후열 이탈"
	return true
