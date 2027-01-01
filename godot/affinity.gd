extends RefCounted

# Separate from general magical power, weapon aptitude and family talent.
# A private stream keeps recruitment, the calendar and old saves reproducible.
const COURSES={"control":["fire","storm","ice"],"spirit":["wind","nature","shadow"],"faith":["earth","light"]}
const RATE={"S":1.85,"A":1.34,"B":0.88,"C":0.58,"D":0.38}
const MANA={"S":0.78,"A":0.90,"B":1.0,"C":1.10,"D":1.22}
const COOLDOWN={"S":0.88,"A":0.94,"B":1.0,"C":1.06,"D":1.12}

static func initialise(p,seed_value):
	if p.has("affinities"): return
	var stream=RandomNumberGenerator.new()
	stream.seed=hash([seed_value,p.id,p.face,"elements"])
	var grades=["S","A","A","B","B","B","C","D"]
	p.affinities={}
	p.observations={}
	for group in COURSES.values():
		for element in group:
			p.affinities[element]=grades.pop_at(stream.randi_range(0,grades.size()-1))
			p.observations[element]=0

static func hint(p,element):
	var n=p.observations[element]
	if n==0: return "?"
	var grade=p.affinities[element]
	if n<3: return "유망" if grade in ["S","A"] else "관찰"
	return grade

static func observe(p,element):
	p.observations[element]+=1
	return p.observations[element]==3

static func adapt(p,skill):
	if skill.group!="magic": return skill
	var tuned=skill.duplicate(true)
	var grade=p.affinities[skill.element]
	if tuned.modules.resource=="mana":
		tuned.modules.cost=maxi(1,roundi(tuned.modules.cost*MANA[grade]))
	tuned.cd=snappedf(tuned.cd*COOLDOWN[grade],0.1)
	return tuned

# Allocate practice by school. On an expedition students discover their own
# strongest element instead of every class earning the same field spells.
static func subjects(p,course,field,skills):
	if not field: return COURSES.get(course,[])
	if p.focus and skills[p.focus].group=="magic": return [skills[p.focus].element]
	return [p.affinities.find_key("S")]

static func train(p,skill,base):
	var rate=RATE[p.affinities[skill.element]]
	if p.focus==skill.id: rate=maxf(rate,0.88)*1.8
	return maxf(1.0,base*rate)

# One breakthrough per week. Other spells keep their progress, including
# overflow up to the required amount. Focus has priority when eligible.
static func breakthrough(p,candidates):
	var best=""
	var score=-INF
	for candidate in candidates:
		if candidate.id==p.focus: return candidate.id
		var affinity=RATE[p.affinities[candidate.element]]
		var weight=affinity+0.12*p.stats[candidate.attr]-candidate.need*0.021
		weight+=float(hash([p.chronicle.salt,candidate.id])%1000)/1600.0
		if weight>score:
			score=weight
			best=candidate.id
	return best
