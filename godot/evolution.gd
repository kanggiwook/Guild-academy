extends RefCounted

# Use counts come from committed activations. A volley, DoT or party heal
# has exactly one activation even if the encounter logs dozens of effects.
const Modules=preload("res://modules.gd")
const Invention=preload("res://invention.gd")
const NAMES={"aftershock":"잔향","sunder":"균열","root":"속박","weaken":"쇠약","bleed":"열상",
	"mark":"추적","inspire":"고무","thorns":"가시","quicken":"순풍","barrier":"수호",
	"heal":"치유","restore":"생명의 샘","rally":"전투 함성","refresh":"재정비"}

static func threshold(level:int) -> int:
	return level*(level+3)

static func initialise(p):
	if p.ultimate.is_empty() or p.has("growth"): return
	var m=p.ultimate.modules
	p.growth={"uses":0,"level":0,"ranks":{},"decisions":0,"pending":[],"history":[],
		"base":m.effects.duplicate(true),"description":p.ultimate.desc,"habits":{}}

static func effect(key,rank):
	# Increasing costs for further levels and diminishing returns per branch.
	var n=rank+roundi(4.0*sqrt(rank))
	var table={"aftershock":[6+n,7],"sunder":[30,2+rank],"root":[5+n],"weaken":[15+2*n],
		"bleed":[1+rank,2],"mark":[12+n*2],"inspire":[28,3+rank],
		"thorns":[32,4+n],"quicken":[10+n*2],"barrier":[9+n,32],"heal":[6+n],
		"restore":[4+n],"rally":[30,3+rank],"refresh":[n]}
	return [key]+table[key]

static func detail(key,rank):
	var op=effect(key,rank)
	match key:
		"restore": return "파티 전체 체력 %d 회복"%op[1]
		"rally": return "3초간 파티 공격력 +%d"%op[2]
		"refresh": return "파티 공격 대기 %.1f초 단축"%(op[1]*.1)
	return Invention.effect_text(op)

static func proposals(p):
	var g=p.growth
	# Two permanent additional effects at most. Later evolutions deepen
	# either of the learned effects, never replacing the original design.
	if g.ranks.size()>=2: return g.ranks.keys()
	var h=g.habits
	var a=p.ultimate
	var m=a.modules
	var weights={}
	if m.attack in ["guard","heal"]:
		if not a.get("composed",false):
			weights={"restore":h.get("healing",0)*.05,"rally":h.get("guards",0),"refresh":h.get("combos",0)}
		else:
			weights={"inspire":h.get("combos",0)+h.get("magic",0),"thorns":h.get("blocks",0),
				"quicken":h.get("healing",0)*.08,"barrier":h.get("guards",0)*3,"heal":h.get("rescues",0)*9}
	else:
		weights={"aftershock":h.get("multi",0)*3+h.get("magic",0),"sunder":h.get("pushes",0)*4+h.get("closing",0),
			"root":h.get("controls",0)*2+h.get("interrupts",0)*5,"weaken":h.get("blocks",0)+h.get("guards",0)*2,
			"bleed":h.get("dashes",0)*2+h.get("kills",0),"mark":h.get("ranged",0)}
	for e in g.base: weights.erase(e[0])
	if m.get("rider",[]): weights.erase(m.rider[0])
	for key in g.ranks: weights.erase(key)
	var keys=weights.keys()
	keys.sort_custom(func(x,y):return weights[x]>weights[y] if weights[x]!=weights[y] else x<y)
	return g.ranks.keys()+keys.slice(0,3-g.ranks.size())

static func refresh(p):
	var g=p.growth
	var a=p.ultimate
	var m=a.modules
	m.effects=g.base.duplicate(true)
	var primary=m.effects[0]
	primary[1]+=ceili(primary[1]*0.05*g.level)
	m.power=primary[1]
	if primary[0] in ["scale","series","reflect"]: m.scale=m.power
	a.desc=g.description
	if primary[0] in ["heal","barrier","party"]:
		if a.get("composed",false):
			a.desc=a.desc.replace(Invention.effect_text(g.base[0]),Invention.effect_text(primary))
		else:
			var original=Modules._details(a.archetype,g.base)
			a.desc=Modules._details(a.archetype,m.effects)+g.description.trim_prefix(original)
	for key in g.ranks:
		m.effects.append(effect(key,g.ranks[key]))
		a.desc+=" · "+detail(key,g.ranks[key])
	a.effects=m.effects

static func next_choice(p):
	var g=p.growth
	if g.pending.is_empty() and g.level>=(g.decisions+1)*2:
		g.pending=proposals(p)
		g.habits={}
		p.research.seen=false

static func record(p,u,feats,date):
	if not p.ultimate or u.get("ultimate",{}).get("id","")!=p.ultimate.id: return
	var count=int(u.get("ultimate_casts",0))
	if count<=0: return
	initialise(p)
	var g=p.growth
	for key in feats: g.habits[key]=g.habits.get(key,0)+feats[key]
	g.uses+=count
	while g.uses>=threshold(g.level+1):
		g.level+=1
		refresh(p)
		g.history.push_front("%s   ·   숙련 Lv.%d"%[date,g.level])
	next_choice(p)

static func choose(p,key):
	if not p.has("growth") or key not in p.growth.pending: return false
	var g=p.growth
	g.ranks[key]=g.ranks.get(key,0)+1
	g.decisions+=1
	g.history.push_front("사용 %d회   ·   %s %d단계"%[g.uses,NAMES[key],g.ranks[key]])
	g.pending=[]
	refresh(p)
	p.research.seen=true
	next_choice(p)
	return true
