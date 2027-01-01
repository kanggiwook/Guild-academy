extends RefCounted

const Modules = preload("res://modules.gd")

# A decision can examine many targets. Keep the furthest stage reached by
# any one living target and count it once, never once per enemy or ally.
enum { NO_TARGET, CONDITION, RANGE, BLOCKED, ROOTED, COST, OK, INTERRUPTED, DOWN, ORDER, PENDING }
const ADVICE = {
	"ally_low":"위기에 대비한 예비 기술로 두세요",
	"danger":"작은 부상은 일반기로 보완하세요",
	"patient":"가벼운 부상은 일반기에 맡기세요",
	"crisis":"동료 엄호로 위협하는 적을 노리세요",
	"blocked":"보호막 기술을 함께 장착하세요",
	"marked":"동료에게 표식이나 둔화 기술을 주세요",
	"interrupt":"시전 견제로 준비 중인 적을 노리세요",
	"casting":"시전 견제로 준비 중인 적을 노리세요",
	"finish":"약적 집중으로 다친 적을 노리세요",
	"execute":"약적 집중으로 다친 적을 노리세요",
	"desperate":"위기에 대비한 예비 기술로 두세요",
	"hurt":"안정적인 공격은 일반기에 맡기세요",
	"flanked":"전열 수비로 적을 붙잡아 보세요",
	"crowd":"적이 모이는 전열에 배치해 보세요",
	"close":"전열에 배치해 거리를 좁혀 보세요"
}

static func miss(u:Dictionary, reason:int, cancelled:bool=false) -> void:
	var counts:Dictionary = u.ultimate_misses
	counts[reason] = counts.get(reason,0)+1
	if cancelled: counts.cancelled = reason

# Only a windup belonging to this ultimate may count as a cancelled cast.
static func cancel(u:Dictionary, reason:int) -> void:
	if u.ultimate and u.ultimate_casts==0 and u.preparing.get("skill",{}).get("id")==u.ultimate.id:
		miss(u,reason,true)

static func explain(u:Dictionary) -> Array:
	if not u.ultimate or u.ultimate_casts: return []
	var m:Dictionary = u.ultimate.modules
	var counts:Dictionary = u.ultimate_misses
	var reason = NO_TARGET
	# A lost windup is more informative than all the ticks before contact.
	# Otherwise show the most frequent obstacle once the trigger was met.
	if u.preparing.get("skill",{}).get("id")==u.ultimate.id:
		reason = PENDING
	elif counts.has("cancelled"):
		reason = counts.cancelled
	elif counts.has(COST):
		reason = COST
	else:
		for key in [ROOTED,BLOCKED,RANGE]:
			if counts.has(key) and (reason==NO_TARGET or counts[key]>counts[reason]): reason = key
		if reason==NO_TARGET:
			if counts.has(CONDITION): reason = CONDITION
			elif counts.has(ORDER): reason = ORDER
			elif u.hp<=0: reason = DOWN
	var during = "준비 중 " if counts.has("cancelled") else ""
	match reason:
		CONDITION:
			var trigger = Modules.CONDITION[m.condition]
			if m.condition=="crisis": trigger = "위기 동료를 노리는 적"
			if m.condition=="blocked": trigger = "4초 내 막은 공격의 주인"
			if during: return ["준비 중 발동 조건 해제",trigger+" 조건을 확인하세요"]
			var advice = ADVICE.get(m.condition,"발동 조건에 맞는 대상을 확인하세요")
			if m.condition in ["ally_low","patient","danger"]:
				return ["%s 미충족 · 판정 %d회"%[trigger,counts[reason]],advice]
			return [trigger+" 조건 미충족",advice]
		COST:
			var resource = Modules.RESOURCE[m.resource]
			var cost = during+resource+" 부족 · %d 필요"%m.cost
			if not during: cost+=" · 판정 %d회"%counts[reason]
			return [cost,resource+" 소모가 적은 일반기를 써 보세요"]
		RANGE:
			return [during+"사거리 밖 · %d 이내 필요"%m.reach,
				"아군 가까이 배치하세요" if m.target=="ally" else "전열에 배치해 거리를 좁혀 보세요"]
		BLOCKED: return [during+"시야 또는 이동 경로 차단","장애물을 피하도록 배치를 바꿔 보세요"]
		ROOTED: return [during+"속박으로 이동 불가","전열의 엄호를 받도록 배치하세요"]
		INTERRUPTED: return ["준비 중 시전 차단","동료의 시전 견제로 적을 막아 보세요"]
		ORDER: return ["전술 지시 우선","자율 판단으로 바꿔 복기해 보세요"]
		PENDING: return ["준비 중 전투 종료","대상 가까이 배치해 준비를 앞당겨 보세요"]
		DOWN: return [during+"전투 불능","동료 엄호로 보호해 보세요"]
		_:
			if during: return ["준비 중 대상 사라짐","다른 적을 노리도록 지시를 바꿔 보세요"]
			return ["발동 기회 없음","다시 보기로 교전 시점을 확인하세요"]
