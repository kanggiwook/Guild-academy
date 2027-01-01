extends SceneTree

# Two consecutive intakes with real combat, save boundaries and guild contracts.
const School = preload("res://school.gd")
const Battle = preload("res://battle.gd")
var school = School.new()
var path = "user://campaign_test_%d.save"%OS.get_process_id()
var battles = 0
var decisions = 0

func check(condition, message):
	if not condition:
		printerr(message)
		quit(1)
		return false
	return true

func checkpoint():
	var other = School.new()
	if not check(school.save_game(path) and other.resume(path) and other.g==school.g, "save round trip failed"): return false
	school=other
	return true

func fight():
	var sim=Battle.new()
	sim.setup.callv(school.encounter())
	for t in sim.limit:
		if sim.finished: break
		sim.step()
	battles+=1
	school.resolve_battle(sim.success,sim.units)
	for p in school.g.group:
		if p.research.get("stage")=="spark": school.start_research(p,"self")

func _initialize():
	school.new_game(1007)
	for year in range(1,3):
		school.g.selected=[0,1,9]
		if not check(school.enroll() and school.depart(0,[0,1,2]),"deployment failed"): return
		if not checkpoint(): return
		for turn in 300:
			var g=school.g
			if g.trip:
				var before=g.week
				school.advance()
				if not check(before==g.week,"advanced while deployed"): return
				var choices=g.trip.rooms[g.trip.room]
				if "전투" in choices: fight()
				elif "보물" in choices: school.room_action("보물")
				elif "야영" in choices: school.room_action("야영")
				else: fight()
			elif g.event:
				var chosen=0 if g.gold+g.event.choices[0].gold>=0 else 1
				school.resolve_event(chosen)
				decisions+=1
			elif g.week==53: break
			elif g.week%13==0: fight()
			elif g.week%2==0 or not school.depart(0,[0,1,2]): school.advance()
		if not check(school.g.week==53 and school.g.group[0].merit>=school.g.group[1].merit,"graduation failed"): return
		school.assign("royal")
		if not checkpoint(): return
		school.assign("royal")
		school.assign("east" if year==1 else "hero")
		if not check(school.g.year==year+1 and school.g.alumni.size()==year*3,"next intake failed"): return
	if not checkpoint(): return
	school.g.selected=[0,9,18]
	if not check(school.enroll() and school.depart(0,[0]) and school.party()[1].id==school.g.alumni[0].p.id,"graduate didn't return as a veteran"): return
	var mentor=school.g.alumni[0].p
	if not check(mentor.ultimate and school.party()[1].ultimate==mentor.ultimate,"returning mentor lost the ultimate"): return
	var count=mentor.chronicle.totals.battles
	fight()
	if not check(mentor.chronicle.totals.battles==count+1,"credit combat to returning graduate"): return
	if not checkpoint(): return
	DirAccess.remove_absolute(path)
	print("Campaign OK. Two cohorts, ",battles," battles, ",decisions," decisions. Graduate joined third intake.")
	quit()
