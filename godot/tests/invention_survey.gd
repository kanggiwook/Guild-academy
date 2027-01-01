extends SceneTree

# Same starting weapon, a full campaign up to the first proposals. Count only
# the first suggestion. Ignore names, stats, damage values and editor changes.
const School=preload("res://school.gd")
const Battle=preload("res://battle.gd")
const Invention=preload("res://invention.gd")
var school=School.new()
var signatures={}
var sampled=0

func survey(seed_value):
	school.new_game(seed_value)
	var g=school.g
	var ids=range(g.roster.size()).filter(func(i):return g.roster[i].weapon=="shield")
	ids.sort_custom(func(a,b):return g.roster[a].cost<g.roster[b].cost)
	g.selected=ids.slice(0,3)
	if not school.enroll(): return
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
	quit(0 if sampled>=40 and signatures.size()>=20 else 1)
