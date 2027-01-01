extends SceneTree

# Pass -- <first index> <count> to run additional deterministic encounters.
const Battle = preload("res://battle.gd")
const Water = preload("res://water.gd")
const WEAPONS = ["sword","spear","bow","dagger","axe","hammer","shield","staff"]
const TACTICS = ["adaptive","flank","kite","hold"]
const MOVES = ["rush","sweep","rain","knifeRush","chop","slam","intercept","staffJab"]
var catalog := {}
var failures := 0
var spans := 0
var wins := 0
var longest := 0
var stalled := 0

func _check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		if failures<=8:
			push_error(msg)

func _member(i: int, level: int, vet: bool=false) -> Dictionary:
	var k := i%8
	return {"id":"ally%d"%i, "name":"대원", "weapon":WEAPONS[k], "mastery":level,
		"skills":[catalog[MOVES[k]],catalog["chain" if i%2 else "mend"]],
		"veteran":vet, "tactic":TACTICS[(i+int(i/3.0))%4]}

func _battles(first: int, count: int) -> void:
	var sim = Battle.new()
	for i in range(first,first+count):
		var exam := i%2==0
		var rank := 1+int(i/2.0)%(4 if exam else 3)
		var party := []
		var students := 3 if exam else 1+int(i/6.0)%3
		for j in students:
			party.append(_member(i+j,9+rank*9))
		if not exam:
			party.append(_member(i+3,30,true))
		var key := 905+i*137
		sim.setup(key,party,"canal",rank,true,exam)
		for rect in sim.blocks+sim.cover+sim.mud:
			_check(not Water.overlaps(rect),"terrain on a bank or bridge")
		var last := PackedVector2Array()
		var positions := PackedVector2Array()
		var since := PackedInt32Array()
		for unit in sim.units:
			_check(sim._open(unit.pos),"bad spawn %d %s"%[key,unit.id])
			last.append(unit.pos)
			positions.append(unit.pos)
			since.append(0)
		for step in sim.limit:
			sim.step()
			for pack in sim.packs:
				_check(not Water.wet(pack.home) and not Water.wet(pack.destination),"wet destination")
			for j in sim.units.size():
				var u = sim.units[j]
				var p: Vector2 = last[j]
				if u.hp<=0 or u.intent not in ["우회","합류","압박","탐색","진로 차단","지원 이동","복귀"] or positions[j].distance_to(u.pos)>14:
					positions[j] = u.pos
					since[j] = sim.tick
				elif sim.tick-since[j]==40:
					stalled += 1
					if stalled<=4:
						print("Long delay ",key," ",sim.tick," ",u.id," ",u.pos," ",u.intent," ",u.target)
				if p==u.pos:
					continue
				spans += 1
				if Water.crosses(p,u.pos) or Water.wet(u.pos):
					_check(false,"wet movement %d tick %d %s %s -> %s"%[key,sim.tick,u.id,p,u.pos])
				last[j] = u.pos
			if sim.finished:
				break
		wins += int(sim.success)
		longest = maxi(longest,sim.tick)
		if sim.tick>=sim.limit:
			_check(false,"timeout seed=%d"%key)
			for u in sim.units:
				if u.hp>0:
					print(u.id," ",u.pos," ",u.intent," ",u.target," ",u.hp," pack=",u.pack," route ",u.waypoint,"/",u.route.size())
			for pack in sim.packs:
				print(pack.id," ",pack.state," ",pack.home," ",pack.destination)

func _traverse(sim: RefCounted, start: Vector2, end: Vector2) -> void:
	var u = sim.units[0]
	u.pos = start
	u.route = PackedVector2Array()
	u.waypoint = 0
	for i in 130:
		sim.tick += 1
		var previous: Vector2 = u.pos
		sim._move(u,end,9.0)
		_check(not Water.crosses(previous,u.pos),"navigation touched water")
		if u.pos.distance_to(end)<1:
			return
	_check(false,"no path %s -> %s at %s"%[start,end,u.pos])

func _bridges() -> void:
	var sim = Battle.new()
	sim.setup(905,[_member(1,25)],"canal",1,false)
	for mob in sim._enemies:
		mob.hp = 0
	var decks := Water.bridges()
	_check(decks.size()==21,"missing bridge")
	for deck in decks:
		var north := Vector2(deck.get_center().x,deck.position.y-12)
		var south := Vector2(north.x,deck.end.y+12)
		_check(sim.clear_line(north,south,12),"blocked bridge")
		_traverse(sim,north,south)
		_traverse(sim,south,north)
	# Start away from the decks, right at both banks of all three rivers.
	# Several endpoints lie in cells whose centres are not walkable.
	for x in [52,347,665,1000,1365,1692,2040,2340]:
		for band in [Vector2i(350,580),Vector2i(860,1080),Vector2i(1370,1530)]:
			var y: int = band.x
			while y<band.y and not Water.wet(Vector2(x,y)):
				y += 1
			var start := Vector2(x,y-3)
			while y<band.y and Water.wet(Vector2(x,y)):
				y += 1
			var end := Vector2(x,y+3)
			_check(Water.crosses(start,end),"missing water between route endpoints")
			_traverse(sim,start,end)
			_traverse(sim,end,start)
	# Across the first stream, outside the deck and within spear range.
	var p := Vector2(240,460)
	var q := Vector2(180,460)
	var r := Vector2(180,544)
	var goal := Vector2(240,539)
	_check(sim.clear_line(p,goal) and not sim.clear_line(p,goal,12),"sight and walking must differ")
	_traverse(sim,p,goal)
	_traverse(sim,goal,p)
	var u = sim.units[0]
	sim.tick += 1
	u.pos = p
	sim._push(u,p-Vector2.DOWN,130)
	_check(not Water.crosses(p,u.pos) and u.pos.y<470,"knockback over water")
	sim.tick += 1
	u.pos = p
	sim._push(u,goal,-110)
	_check(not Water.crosses(p,u.pos) and u.pos.y<470,"pull over water")
	# Both legs are legal by themselves. The renderer only sees the chord.
	sim.tick += 1
	u.pos = p
	_check(not Water.crosses(p,q) and not Water.crosses(q,r) and Water.crosses(p,r),"chord fixture")
	sim._move(u,q,100,true)
	_check(u.pos==q,"clear horizontal push")
	sim._move(u,r,100,true)
	_check(not Water.crosses(p,u.pos),"two consecutive pushes crossed the bank between rendered frames")
	sim.tick += 1
	sim._move(u,r,100,true)
	_check(u.pos==r,"per-frame movement restriction did not expire")
	var foe = sim._enemies[0]
	foe.hp = foe.max_hp
	foe.pos = goal
	sim._active = [foe]
	u.pos = p
	_check(sim._skill_target(u,catalog.pierce,foe).is_empty(),"spear across water")
	_check(sim._skill_target(u,catalog.rush,foe).is_empty(),"dash across water")
	_check(not sim._skill_target(u,catalog.chain,foe).is_empty(),"spell blocked by water")
	u.skills = []
	sim.tick += 1
	sim._combat(u,[foe])
	_check(foe.hp==foe.max_hp and u.intent=="우회","melee must seek a bridge")
	u.range = 220
	_check(not sim._skill_target(u,catalog.rain,foe).is_empty(),"arrow blocked by water")
	sim._combat(u,[foe])
	_check(foe.hp<foe.max_hp,"ranged attack failed")
	sim.blocks.append(Rect2(220,475,40,40))
	_check(sim._skill_target(u,catalog.rain,foe).is_empty(),"arrow ignored wall")
	_check(sim._skill_target(u,catalog.chain,foe).is_empty(),"spell ignored wall")

func _init() -> void:
	for item in JSON.parse_string(FileAccess.get_file_as_string("res://skills.json")):
		catalog[item.id] = item
	var args := OS.get_cmdline_user_args()
	var first := int(args[0]) if args.size() else 0
	var count := int(args[1]) if args.size()>1 else 8
	_bridges()
	_battles(first,count)
	print("Water tests: ",first," - ",first+count-1,". Wins=",wins," longest=",longest," segments=",spans," delays=",stalled," failures=",failures)
	quit(1 if failures else 0)
