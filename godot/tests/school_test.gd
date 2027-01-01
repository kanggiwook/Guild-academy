extends SceneTree

const School = preload("res://school.gd")
const SEED = 930641

var checks = 0
var failures = 0
var save_path = "user://school_test_%d.save" % OS.get_process_id()

func _initialize():
	call_deferred("_run")

func _check(condition: bool, description: String) -> bool:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: ", description)
	return condition

func _enroll(school) -> bool:
	var g = school.g
	if not _check(g.week == 1 and g.group.is_empty() and g.roster.size() == 72, "a fresh cohort starts with 72 candidates"):
		return false
	g.selected = [0, 0, 0]
	_check(not school.enroll(), "duplicate candidates cannot enroll")
	g.selected = [0, 9]
	_check(not school.enroll() and g.group.is_empty(), "two candidates cannot enroll")
	g.selected = [0, 9, 18]
	var expected_ids = g.selected.map(func(i): return g.roster[i].id)
	var cost = 0
	for i in g.selected:
		cost += g.roster[i].cost
	var before = g.gold
	_check(school.budget() == mini(300, before) - cost, "selection applies the intake budget")
	if not _check(school.enroll(), "three affordable students enroll"):
		return false
	_check(g.group.map(func(p): return p.id) == expected_ids and g.selected.is_empty() and g.roster.is_empty(), "enrollment retains the selected identities")
	_check(g.gold == before - cost + 100 and g.offers.size() == 3, "enrollment settles tuition aid and opens the guild board")
	for p in g.group:
		_check(p.plan.size() == 52 and p.seen.values().all(func(n): return n == 0), "new student's schedule and observation counters are initialized")
		_check(p.known.size() == 1 and school.skills[p.known[0]].basic and school.skills[p.known[0]].group == p.weapon, "new student knows their primary weapon's basic skill")
	return true

func _mock_units(school) -> Array:
	return school.party().map(func(member): return {"id": member.id, "side": 0, "hp": 100})

func _expedition(school) -> bool:
	var g = school.g
	var assigned = [g.group[0].id, g.group[1].id]
	var start_levels = g.group.map(func(p): return p.levels[p.weapon])
	g.group[2].plan[0] = "control"
	_check(not school.depart(0, [0, 0]) and g.trip.is_empty(), "the same student cannot fill two party positions")
	if not _check(school.depart(0, [0, 1]), "two students can depart together"):
		return false
	var party = school.party()
	_check(g.trip.ids == assigned and party.size() == 3, "the expedition has two students and one veteran")
	_check(party.filter(func(p): return not p.veteran).map(func(p): return p.id) == assigned, "the third student remains at school")
	var encounter = school.encounter()
	_check(encounter[1].size() == 3 and not encounter[4] and not encounter[5], "first room is a normal expedition fight")
	school.resolve_battle(true, _mock_units(school))
	_check(g.week == 1 and g.trip.room == 1 and g.trip.loot > 0, "clearing a room advances the route without advancing the calendar")
	if not _check(school.save_game(save_path), "save an active expedition to the isolated test slot"):
		return false
	var resumed = School.new()
	if not _check(resumed.resume(save_path) and resumed.g == g, "resume restores the active expedition and calendar"):
		return false
	_check(resumed.encounter() == school.encounter(), "resumed route builds the same encounter")
	school.g = resumed.g
	g = school.g
	var room_count = g.trip.rooms.size()
	for _room in range(1, room_count - 1):
		var old_room = g.trip.room
		var choices = g.trip.rooms[old_room]
		if "야영" in choices:
			school.room_action("야영")
		elif "보물" in choices:
			school.room_action("보물")
		else:
			school.resolve_battle(true, _mock_units(school))
		if not _check(g.trip.room == old_room + 1 and g.week == 1, "each non-final room advances exactly one room"):
			return false
	_check(school.encounter()[4], "the final dungeon room has a boss")
	var gold_after = g.gold + g.trip.pay + g.trip.loot
	school.resolve_battle(true, _mock_units(school))
	_check(g.week == 2 and g.trip.is_empty() and g.gold == gold_after, "the boss settles the contract and consumes one school week")
	for i in [0, 1]:
		var p = g.group[i]
		_check(p.levels[p.weapon] > start_levels[i] and p.seen[p.weapon] == 1 and p.mana > 0.0, "each expedition student receives field study once")
	var third = g.group[2]
	_check(third.levels[third.weapon] == start_levels[2] and third.seen[third.weapon] == 0 and third.mana > 0.0, "the remaining student completes their scheduled mana class")
	return true

func _learning(school):
	var g = school.g
	var first = g.group[0]
	var third = g.group[2]
	var weapon = first.weapon
	var starting_level = first.levels[weapon]
	third.focus = "chain"
	for week in range(2, 6):
		first.plan[week - 1] = weapon
		third.plan[week - 1] = "control"
		school.advance()
		if not g.event.is_empty():
			school.resolve_event(2)
	_check(first.levels[weapon] > starting_level and first.seen[weapon] == 5, "five observations accumulate from field study and weapon classes")
	_check(school.notes.any(func(note): return note.contains(first.name) and note.contains("적성 %s 확인" % first.apt[weapon])), "the fifth observation produces an aptitude confirmation")
	_check("chain" in third.known and not third.xp.has("chain") and third.focus.is_empty(), "mana classes unlock the focused spell and clear progress")
	_check(school.active_ids(third).any(func(id): return school.skills[id].group=="magic" and id in third.known), "a learned spell fills the active magic slot")

func _school_year(school) -> bool:
	var g = school.g
	var exams = []
	for week in range(g.week, 53):
		if not _check(g.week == week, "the shared calendar advances one week at a time"):
			return false
		if not g.event.is_empty():
			school.resolve_event(2)
		if week % 13 != 0:
			school.advance()
			continue
		exams.append(week)
		_check(not school.depart(0, [0, 1]), "an expedition cannot replace a quarterly assessment")
		var exam = school.encounter()
		var area = School.AREAS.keys()[exams.size() - 1]
		_check(exam[5] and exam[1].size() == 3 and exam[2] == area and exam[4] == (week == 52), "the seasonal assessment deploys all students to the correct region")
		var gold = g.gold
		school.resolve_battle(false, _mock_units(school))
		_check(g.week == week and g.attempt == 1 and g.gold == gold, "a failed assessment permits a retry without time or payout")
		school.resolve_battle(true, _mock_units(school))
		_check(g.week == week + 1 and g.attempt == 0 and g.gold == gold + 50, "passing an assessment advances and pays once")
	return _check(exams == [13, 26, 39, 52] and g.week == 53, "all four assessments lead to graduation")

func _graduation(school, quota_before: int) -> bool:
	var g = school.g
	var cohort = g.year
	var old_count = g.alumni.size()
	var graduates = g.group.map(func(p): return p.id)
	_check(g.quota == quota_before and school.choices() == ["royal"], "the guild has first choice while its quota remains")
	school.assign("teacher")
	_check(g.paths.is_empty(), "an unavailable path cannot bypass the guild priority")
	school.assign("royal")
	_check(school.choices() == ["royal"], "the second prioritized student is still reserved")
	school.assign("royal")
	_check(g.quota == quota_before + 2 and ("teacher" in school.choices()) == (cohort==2) and "east" in school.choices(), "the third student may choose a different path")
	school.assign("teacher" if cohort == 2 else "east")
	if not _check(g.year == cohort + 1 and g.week == 1 and g.alumni.size() == old_count + 3, "three assignments create the next intake"):
		return false
	_check(g.alumni.slice(0, 3).map(func(a): return a.p.id) == [graduates[2], graduates[1], graduates[0]], "graduates remain in the alumni ledger")
	return true

func _run():
	var school = School.new()
	school.new_game(SEED)
	_check(not school.resume(save_path), "the isolated test save starts empty")
	if _enroll(school) and _expedition(school):
		_learning(school)
		if _school_year(school) and _graduation(school, 0) and _enroll(school):
			if _school_year(school) and _graduation(school, 2):
				_check(school.g.quota == 4 and school.g.alumni.size() == 6 and school.choices() == School.PATHS.keys(), "the second cohort completes the quota and unlocks all career paths")
				_check(school.g.alumni.any(func(a): return a.path == "teacher"), "the second cohort can retain a graduate as an instructor")
				if _check(school.save_game(save_path), "the next intake replaces the isolated active expedition save"):
					var final_save = School.new()
					_check(final_save.resume(save_path) and final_save.g == school.g, "year, quota, intake and alumni persist after graduation")
	for path in [save_path + ".tmp", save_path]:
		if FileAccess.file_exists(path):
			_check(DirAccess.remove_absolute(path) == OK, "remove the isolated test save")
	print("School regression: %d checks, %d failures." % [checks, failures])
	quit(int(failures > 0))
