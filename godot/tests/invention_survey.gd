extends SceneTree

# Same starting weapon, a full campaign up to the first proposals. Count only
# the first suggestion. Ignore names, stats, damage values and editor changes.
const School=preload("res://school.gd")
const Battle=preload("res://battle.gd")
const Invention=preload("res://invention.gd")
var school=School.new()
var signatures={}
var sampled=0
var standard_counts=[0,0,0]
var personal_counts=[0,0,0]

func count_cohort(totals,dates):
	var turns=dates.values()
	totals[0]+=turns.size()
	if turns and turns.count(turns[0])==3: totals[2]+=1
	elif turns.any(func(t):return turns.count(t)==2): totals[1]+=1

func survey(seed_value):
	school.new_game(seed_value)
	var g=school.g
	var ids=range(g.roster.size()).filter(func(i):return g.roster[i].weapon=="shield")
	ids.sort_custom(func(a,b):return g.roster[a].cost<g.roster[b].cost)
	g.selected=ids.slice(0,3)
	if not school.enroll(): return
	var standard={}
	var personal={}
	for turn in 300:
		if g.group.all(func(p):return p.research.get("stage")=="spark") or g.week==53: break
		if g.event: school.resolve_event(2)
		if g.trip:
			var rooms=g.trip.rooms[g.trip.room]
			if "전투" not in rooms and "우두머리" not in rooms:
				school.room_action(rooms.front())
				continue
		elif g.week%13:
			if g.week%2==0 or not school.depart(0,[0,1,2]): school.advance()
			continue
		var sim=Battle.new()
		sim.setup.callv(school.encounter())
		while not sim.finished: sim.step()
		school.resolve_battle(sim.success,sim.units)
		# Compare the same battles without starting research. A clue or an
		# immediate spark marks the first time the old standard was reached.
		for p in g.group:
			if p.research.get("stage")=="spark" and not personal.has(p.id): personal[p.id]=turn
			if (personal.has(p.id) or p.chronicle.has("clue")) and not standard.has(p.id): standard[p.id]=turn
	count_cohort(standard_counts,standard)
	count_cohort(personal_counts,personal)
	for p in g.group:
		if p.research.get("stage")!="spark": continue
		var plan=p.research.drafts.first
		signatures[Invention.signature(plan)]=true
		sampled+=1
		if seed_value==1010: print(p.name,"  ",Invention.summary(plan))

func _initialize():
	for offset in 16:
		survey(1007+offset)
		print(offset+1," cohorts, ",sampled," sparks, ",signatures.size()," signatures")
	print("Shield students: ",sampled,", distinct trigger/movement/area/effect combinations: ",signatures.size())
	print("First sparks / cohorts with two together / cohorts with three together: standard ",standard_counts,", personal ",personal_counts)
	quit(0 if sampled>=40 and signatures.size()>=20 else 1)
