extends RefCounted

const Orders = preload("res://orders.gd")
const Traits = preload("res://traits.gd")
const Modules = preload("res://modules.gd")
const UltimateReport = preload("res://ultimate_report.gd")

# All positions are world-space feet. The renderer may run at any frame rate.
const SIZE := Vector2(2400, 1600)
const FIELD := Rect2(40, 80, 2320, 1480)
const CELL := 40
const Water = preload("res://water.gd")
const WEAPONS := {
	# reach, base damage, recovery ticks, HP adjustment, combat movement
	"sword": [52, 7, 13, 0, 6.1], "spear": [89, 9, 15, 4, 5.8],
	"bow": [226, 8, 16, -8, 5.8], "dagger": [43, 4, 9, -6, 7.0],
	"axe": [61, 12, 17, 12, 5.3], "hammer": [57, 15, 20, 18, 5.0],
	"shield": [48, 6, 14, 32, 5.2], "staff": [77, 6, 12, 2, 6.0],
}
const MONSTERS := {
	# display name, HP, damage, reach, recovery ticks, speed
	"wolf": ["잿털 늑대", 71, 10, 43, 12, 7.7],
	"orc": ["오크 돌격병", 99, 15, 58, 17, 5.9],
	"slime": ["끈액 덩어리", 84, 9, 47, 14, 5.1],
	"bat": ["울음 박쥐", 59, 7, 154, 12, 7.0],
	"shaman": ["재무늬 주술사", 76, 11, 189, 17, 5.0],
	"golem": ["이음새 골렘", 126, 19, 63, 21, 4.8],
}
const HONORS_HEALTH = [9,19,50]
const HONORS_DAMAGE = [1,2,4]
const BIOMES := {
	"canal": ["slime","wolf","bat","orc"],
	"ruins": ["bat","golem","shaman","slime"],
	"pass": ["wolf","orc","bat","shaman"],
	"citadel": ["orc","shaman","golem","wolf"],
}

var units: Array = []
var packs: Array = []
var blocks: Array[Rect2] = []
var mud: Array[Rect2] = []
var cover: Array[Rect2] = []
var events: Array = []
var metrics: Dictionary = {}
var tick := 0
var limit := 1200
var finished := false
var success := false
var honors := false
var summary := ""

var _rng := RandomNumberGenerator.new()
var _grid := AStarGrid2D.new()
var _tile := CELL
var _allies: Array = []
var _enemies: Array = []
var _active: Array = []
var _by_id: Dictionary = {}
var _pending: Dictionary = {}
var _context := {}
var _next_search := -1
var _rest_until := 0
var _rank := 1
var _exam := false
var _mission := ""
var _strength := 1.0

func setup(seed_value: int, party: Array, mission: String, rank: int, boss: bool, exam: bool = false, honors_mode: bool = false) -> void:
	_rng.seed = seed_value
	tick = 0
	finished = false
	success = false
	summary = ""
	_next_search = -1
	_rest_until = 0
	_exam = exam
	honors = honors_mode and exam and rank in [2,3,4]
	_mission = mission if BIOMES.has(mission) else "canal"
	_rank = clampi(rank, 1, 4 if exam else 3)
	_strength = 0.65 + 0.175 * clampi(party.size(), 1, 4)
	units = []
	packs = []
	blocks = []
	mud = []
	cover = []
	events = []
	_allies = []
	_enemies = []
	_active = []
	_by_id = {}
	_pending = {}
	_context = {}
	metrics = {"kills":0, "cleared":0, "contacts":0, "supports":0, "returns":0,
		"flanks":0, "retreats":0, "cover_moves":0, "blocked":0, "mud_ticks":0,
		"distance":0.0, "damage":0, "healing":0, "casts":0,
		"telegraphs":0,"interrupts":0,"dodges":0,"heavy_hits":0}
	if honors:
		metrics.honors_supports = 0
		metrics.honors_barriers = 0
	var flip_x := _rng.randf() < 0.5
	var flip_y := _rng.randf() < 0.5
	var start := Vector2(218, 770 + _rng.randf_range(-165, 165))
	if flip_x:
		start.x = SIZE.x - start.x
	start = _dry_home(start,76)
	var count := clampi(2 + _rank, 3, 5)
	# Encounter lanes include a close pair that can reinforce one another.
	var homes: Array = [Vector2(760,510),Vector2(1260,1090),Vector2(2100,770)]
	if count >= 4:
		homes.insert(2, Vector2(1630,820))
	if count == 5:
		homes.insert(1, Vector2(1030,260))
	var safe := [start]
	for i in count:
		var p: Vector2 = homes[i] + Vector2(_rng.randf_range(-43,43),_rng.randf_range(-50,50))
		if flip_x:
			p.x = SIZE.x - p.x
		if flip_y:
			p.y = SIZE.y - p.y
		p = _dry_home(p,52)
		safe.append(p)
		packs.append({"id":i,"home":p,"center":p,"destination":p,"state":"patrol",
			"boss":(boss or honors) and i == count-1,"members":[],"last_seen":-100,"last_pos":p,
			"alerted":false,"patrol_at":0,"visible":false})
	_build_field(safe)
	var assigned := Orders.formation(party)
	var slots := [Vector2(0,-47),Vector2(-71,13),Vector2(0,57),Vector2(65,0)]
	for i in party.size():
		var slot: Vector2 = slots[i % slots.size()]
		if assigned:
			slot = Orders.offset(assigned[i])
		if flip_x:
			slot.x = -slot.x
		_add_human(party[i], start + slot)
		if assigned:
			_allies[i].slot = assigned[i]
	for pack in packs:
		_spawn(pack, party.size())
	if _allies.is_empty():
		_end(false, "출전 가능한 대원이 없습니다.")

# Shift the whole formation before reserving its space in the terrain.
# Avoid spawning on bridge decks or blocking their approaches.
func _dry_home(point: Vector2, radius: float) -> Vector2:
	if _mission!="canal":
		return point
	var extent := Vector2.ONE*radius
	for offset in range(0,int(FIELD.size.y),8):
		for direction in [-1,1]:
			var p := point+Vector2(0,offset*direction)
			var bounds := Rect2(p-extent,extent*2)
			if FIELD.encloses(bounds) and not Water.overlaps(bounds):
				return p
	return point

func _build_field(safe: Array) -> void:
	_grid = AStarGrid2D.new()
	_tile = 20 if _mission=="canal" else CELL
	_grid.region = Rect2i(Vector2i(FIELD.position/_tile),Vector2i(FIELD.size/_tile))
	_grid.cell_size = Vector2.ONE * _tile
	_grid.offset = Vector2.ONE * _tile * 0.5
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.update()
	if _mission=="canal":
		for y in range(_grid.region.position.y,_grid.region.end.y):
			for x in range(_grid.region.position.x,_grid.region.end.x):
				var cell := Vector2i(x,y)
				var p := _grid.get_point_position(cell)
				if Water.wet(p) or Water.wet(p+Vector2(0,9)) or Water.wet(p-Vector2(0,9)):
					_grid.set_point_solid(cell,true)
	var plazas := []
	for x in 4:
		for y in 3:
			plazas.append(Vector2(300+x*600,270+y*530))
	var counts := [32 if _mission == "ruins" else 25, 16 if _mission == "canal" else 10, 16]
	for kind in 3:
		var placed := 0
		for attempt in (1400 if _mission=="canal" else 600):
			if placed >= counts[kind]:
				break
			var cells := Rect2i(_rng.randi_range(3,53),_rng.randi_range(4,33),
				_rng.randi_range(2,4),_rng.randi_range(2,3))
			if _mission=="canal" and attempt>180:
				cells.size = Vector2i(2,2)
			var r := Rect2(Vector2(cells.position * CELL),Vector2(cells.size * CELL))
			if _mission=="canal" and _crosses_stream(r.grow(36 if kind==0 else 4)):
				continue
			var ok := true
			for plaza in plazas:
				if r.grow(80 if kind==0 else 55).has_point(plaza):
					ok = false
					break
			if kind == 0:
				for p in safe:
					if r.grow(130 if _mission=="canal" else 170).has_point(p):
						ok = false
						break
			if not ok or _overlap(r.grow(66 if kind == 0 else 8), blocks):
				continue
			if _overlap(r,cover) or _overlap(r,mud):
				continue
			var footprint := Rect2i(Vector2i(r.position/_tile),Vector2i(r.size/_tile))
			match kind:
				0:
					blocks.append(r)
					# Canal nodes are 10px from the cell edge, inside the
					# 12px wall margin. Reserve the adjoining ring as well.
					if _mission=="canal":
						footprint = footprint.grow(1)
					_grid.fill_solid_region(footprint,true)
				1:
					mud.append(r)
					_grid.fill_weight_scale_region(footprint,1.6)
				2:
					cover.append(r)
			placed += 1

func _crosses_stream(r: Rect2) -> bool:
	return Water.overlaps(r)

func _overlap(rect: Rect2, areas: Array) -> bool:
	for area: Rect2 in areas:
		if area.intersects(rect):
			return true
	return false

func _inside(p: Vector2, areas: Array) -> bool:
	for area: Rect2 in areas:
		if area.has_point(p):
			return true
	return false

func _unit(id: String, label: String, pos: Vector2, side: int, hp: int) -> Dictionary:
	var u := {"id":id,"name":label,"pos":pos,"side":side,"hp":hp,"max_hp":hp,
		"ultimate":{},"ultimate_ready":0,"ultimate_casts":0,"highlight":{},
		"slot":-1,"order":"auto","order_count":0,"order_tick":-1,"order_active":false,
		"ward_id":"","fell_back":false,"fall_until":0,"fall_goal":pos,
		"feats":{"taken":0,"damage":0,"hits":0,"kills":0,"ranged":0,"blocked":0,"blocks":0,"guards":0,
			"assists":0,"rescues":0,"healing":0,"controls":0,"dashes":0,"interrupts":0,"pushes":0,
			"returns":0,"counters":0,"combos":0,"multi":0,"magic":0,"ultimate":0,"clutch":0,
			"crowded":0,"desperate":0,"closing":0,"afflicted":0,"fallbacks":0},
		"surrounded":false,"fallback_start":Vector2.ZERO,
		"energy":100,"max_energy":100,"mana":100,"max_mana":100,"preparing":{},"recover_until":0,
		"shield_source":{},"expiry":{},"last_block":0,"block_tick":-100,"block_from":"",
		"rescued":false,"front_at":-100,"retreat_from":Vector2.ZERO,
		"species":"","weapon":"","face":-1,"pack":-1,"boss":false,"veteran":false,
		"skills":[],"stats":{},"mastery":0.0,"tactic":"adaptive","target":"","intent":"경계",
		"facing":Vector2.RIGHT if pos.x < 1200 else Vector2.LEFT,"status":"","shield":0,
		"ready":0,"casts":{},"effects":{},"shields":{},"swings":0,"next_skill":0,
		"route":PackedVector2Array(),"waypoint":0,"end":pos,"goal":pos,"until":0,
		"side_step":1.0 if units.size()%2==0 else -1.0,"trace":pos,"trace_at":0,
		"armor":0,"regen":0,"range":0.0,"speed":0.0,"damage":0,"interval":0,
		"damage_done":0,"healing_done":0,"kills":0,"travel":0.0}
	units.append(u)
	_by_id[id] = u
	if side == 0:
		_allies.append(u)
	else:
		_enemies.append(u)
	return u

func _stat(stats: Dictionary, key: String) -> float:
	return clampf(float(stats.get(key,10)),1,20)

func _add_human(s: Dictionary, pos: Vector2) -> void:
	var w := str(s.get("weapon","sword"))
	var data: Array = WEAPONS.get(w,WEAPONS.sword)
	var stats: Dictionary = s.get("stats",{})
	var veteran := bool(s.get("veteran",false))
	var mastery := maxf(0.0,float(s.get("mastery",10.0)))
	var health := roundi(55 + _stat(stats,"지구력")*3.4 + _stat(stats,"균형")*1.3 +
		_stat(stats,"의지") + data[3] + mastery*0.42 + (22 if veteran else 0))
	var u := _unit(str(s.id),str(s.name),pos,0,health)
	u.weapon = w
	u.face = s.get("face",-1)
	u.stats = stats.duplicate()
	u.mastery = mastery
	u.tactic = str(s.get("tactic","adaptive"))
	u.veteran = veteran
	var order := str(s.get("order","auto"))
	if Orders.LABELS.has(order): u.order = order
	Traits.setup(u,s)
	u.max_mana = roundi(70+3*_stat(stats,"마력량"))
	u.mana = u.max_mana
	var ultimate: Dictionary = s.get("ultimate",{})
	if ultimate.has("modules") and str(ultimate.get("owner",u.id))==u.id:
		u.ultimate = ultimate.duplicate(true)
		u.ultimate_misses = {}
	u.magic = {}
	for index in u.skills.size():
		var skill := Modules.compile(u.skills[index])
		u.skills[index] = skill
		if skill is Dictionary and skill.get("group")=="magic":
			u.magic[skill.id] = true
	u.range = float(data[0])
	u.damage = roundi(data[1] + _stat(stats,"정밀")*0.27 + mastery*0.47 +
		_stat(stats,"민첩" if w in ["bow","dagger"] else "근력")*0.33)
	u.interval = maxi(6,roundi(data[2] + 2 - mastery*0.07 - _stat(stats,"집중")*0.14))
	u.speed = data[4] + (_stat(stats,"민첩") + _stat(stats,"기동") - 20)*0.085
	u.armor = floori(_stat(stats,"방어")/6.5) + (2 if w=="shield" else 0)
	u.regen = roundi(_stat(stats,"회복력")*0.28)
	u.intent = "대열 정비"

func _spawn(pack: Dictionary, size: int) -> void:
	var kinds: Array = BIOMES[_mission]
	# A fourth combatant used to add just 15% HP to a three-monster group.
	# Larger expeditions now meet a screen protecting the back row. The
	# tutorial contract still opens with an isolated pair.
	var count := 2 + int(size>=3 and (_rank>1 or pack.boss or pack.id>0))
	if size==4 and (pack.boss or (_rank==2 and pack.id==1) or (_rank>=3 and pack.id>=2)):
		count += 1
	var rate: float = [1.30,1.31,1.32,1.45][_rank-1] if _exam else [1.39,1.62,1.95][_rank-1]
	if not _exam and size<4:
		rate *= 0.85 if _rank==3 else 0.92
	var hp_scale := _strength * rate
	if honors:
		hp_scale *= 1.0+HONORS_HEALTH[_rank-2]/100.0
		if pack.boss: count += 1
	for i in count:
		var species: String = kinds[_rng.randi_range(0,kinds.size()-1)]
		var chief: bool = pack.boss and i==0
		if chief:
			species = "golem" if _mission in ["ruins","citadel"] else "orc"
		var escort:bool = honors and pack.boss and i==count-1
		if escort: species = "shaman"
		var data: Array = MONSTERS[species]
		var hp := roundi(data[1]*hp_scale*((1.82 if _rank==1 else 2.08) if chief else 1.0))
		var pos: Vector2 = pack.home + Vector2.from_angle(i*TAU/count)*46
		var u := _unit("mob_%d_%d"%[pack.id,i],("우두머리 " if chief else "") + data[0],pos,1,hp)
		if escort:
			u.name = "호위 주술사"
			u.escort = true
		u.pack = pack.id
		u.species = species
		u.boss = chief
		u.enraged = false
		u.special_at = 0
		u.range = float(data[3])
		u.speed = float(data[5])*(1.0+0.03*_rank)
		u.interval = int(data[4])
		var bonus: int = [3,5,6,7][_rank-1] if _exam else [3,5,9][_rank-1]
		u.damage = int(data[2])+bonus+(3 if chief else 0)
		if honors:
			u.damage += HONORS_DAMAGE[_rank-2]
		u.armor = 2 if species=="golem" else 0
		u.tactic = "kite" if u.range>110 else "flank" if species=="wolf" else "adaptive"
		u.intent = "순찰"
		u.slot = pos-pack.home
		pack.members.append(u)

# Sight and projectiles ignore water. Padded rays are for movement only.
func clear_line(a: Vector2, b: Vector2, pad: float = 0.0) -> bool:
	if pad>0 and _mission=="canal" and Water.crosses(a,b):
		return false
	var delta := b-a
	var lo := a.min(b)-Vector2.ONE*pad
	var hi := a.max(b)+Vector2.ONE*pad
	for wall: Rect2 in blocks:
		if wall.position.x>hi.x or wall.end.x<lo.x or wall.position.y>hi.y or wall.end.y<lo.y:
			continue
		var entry := 0.0
		var exit := 1.0
		for k in 2:
			if absf(delta[k])<0.0001:
				continue
			var p := (wall.position[k]-pad-a[k])/delta[k]
			var q := (wall.end[k]+pad-a[k])/delta[k]
			entry = maxf(entry,minf(p,q))
			exit = minf(exit,maxf(p,q))
		if entry <= exit:
			return false
	return true

func _open(p: Vector2) -> bool:
	if not FIELD.has_point(p) or (_mission=="canal" and Water.wet(p)):
		return false
	for r: Rect2 in blocks:
		if r.grow(12).has_point(p):
			return false
	return true

# An actor can stand on the dry fringe of a cell whose centre lies in
# water. Snap each endpoint to a visible graph node on the same bank.
func _nav_cell(p: Vector2) -> Vector2i:
	var cell := Vector2i(p/_tile)
	if _mission!="canal":
		return cell
	for radius in 4:
		for y in range(-radius,radius+1):
			for x in range(-radius,radius+1):
				if maxi(absi(x),absi(y))!=radius:
					continue
				var v := cell+Vector2i(x,y)
				if _grid.region.has_point(v) and not _grid.is_point_solid(v) and clear_line(p,_grid.get_point_position(v),12):
					return v
	return cell

func _waypoint(u: Dictionary, end: Vector2) -> Vector2:
	var p: Vector2 = u.pos
	if clear_line(p,end,12):
		return end
	var route: PackedVector2Array = u.route
	var i: int = u.waypoint
	var stale := end.distance_to(u.end)>(38 if _mission=="canal" else 77)
	if i>=route.size() or stale or not clear_line(p,route[i],12) or (i==route.size()-1 and p.distance_to(route[i])<5):
		var start_cell := _nav_cell(p)
		var end_cell := _nav_cell(end)
		route = _grid.get_point_path(start_cell,end_cell)
		u.route = route
		u.end = end
		i = 0
	if route.is_empty():
		return end
	while i+1<route.size() and clear_line(p,route[i+1],12):
		i += 1
	u.waypoint = i
	return route[i]

func _move(u: Dictionary, goal: Vector2, speed: float, forced: bool = false) -> void:
	if not forced and _has(u,"root"):
		u.intent = "속박"
		return
	if not forced and not _open(goal):
		return
	var waypoint := goal if forced else _waypoint(u,goal)
	var p: Vector2 = u.pos
	# Several hits and a walk can all move the same actor during one tick.
	# The renderer interpolates the chord, not those individual substeps.
	if u.get("move_tick",-1)!=tick:
		u.move_tick = tick
		u.frame_start = p
	var step := minf(speed,p.distance_to(waypoint))
	if step < 0.1:
		return
	if not forced:
		if _inside(p,mud):
			step *= 0.48 + _stat(u.stats,"기동")*0.015
			if u.side == 0:
				metrics.mud_ticks += 1
		if _has(u,"slow"):
			step *= 0.5
	var ahead := p.direction_to(waypoint)
	var best := -INF
	var chosen := p
	var turn := 0.0
	for angle: float in [0.0,0.56,-0.56,1.02,-1.02,1.47,-1.47,1.93,-1.93]:
		if forced and angle != 0:
			break
		var axis := ahead.rotated(angle*u.side_step)
		var candidate := p+axis*step
		if not FIELD.has_point(candidate) or not clear_line(p,candidate,12):
			continue
		if u.frame_start!=p and not clear_line(u.frame_start,candidate,12):
			continue
		var score := cos(angle)
		for v in units:
			if v.id==u.id or v.hp<=0:
				continue
			if candidate.distance_squared_to(v.pos)<26*26:
				score = -INF
				break
			if (candidate+axis*18).distance_squared_to(v.pos)<26*26:
				score -= 0.8
		if score > best:
			best = score
			chosen = candidate
			turn = angle
			if score >= 1.0:
				break
	if turn < 0:
		u.side_step *= -1.0
	var moved := p.distance_to(chosen)
	if moved>0:
		u.pos = chosen
		u.travel += moved
		if u.side==0:
			metrics.distance += moved
			if u.fallback_start!=Vector2.ZERO and not forced and u.intent=="거리 확보" and u.target in _by_id:
				var foe = _by_id[u.target]
				if chosen.distance_to(foe.pos)>u.fallback_start.distance_to(foe.pos)+5:
					u.feats.fallbacks += 1
					u.fallback_start = Vector2.ZERO
		if not forced:
			u.facing = p.direction_to(chosen)
	if not forced and tick-u.trace_at>=12:
		if chosen.distance_to(u.trace)<14 and chosen.distance_to(goal)>45:
			u.waypoint = u.route.size()
			for a: float in [1.3,-1.3,2.1,-2.1]:
				var exit := p+ahead.rotated(a)*67
				if _open(exit) and clear_line(p,exit,13):
					u.goal = exit
					u.until = tick+9
					u.intent = "우회"
					break
		u.trace = chosen
		u.trace_at = tick

func _push(u: Dictionary, origin: Vector2, length: float) -> void:
	var direction := origin.direction_to(u.pos)*signf(length)
	var remaining := absf(length)
	while remaining>0.01:
		var part := minf(7.0,remaining)
		_move(u,u.pos+direction*part,part,true)
		remaining -= part

func _nearest(point: Vector2, candidates: Array, radius: float = INF, sight: bool = false) -> Dictionary:
	var found := {}
	var best := radius*radius
	for v in candidates:
		if v.hp<=0:
			continue
		var d := point.distance_squared_to(v.pos)
		if d<=best and (not sight or clear_line(point,v.pos)):
			best = d
			found = v
	return found

func _weakest(candidates: Array) -> Dictionary:
	var least := INF
	var found := {}
	for v in candidates:
		if v.hp>0 and float(v.hp)/v.max_hp<least:
			least = float(v.hp)/v.max_hp
			found = v
	return found

func _seen_by(pack: Dictionary) -> Dictionary:
	var hunting: bool = pack.state=="engage"
	for monster in pack.members:
		if monster.hp<=0:
			continue
		for a in _allies:
			if a.hp<=0:
				continue
			var d: float = monster.pos.distance_squared_to(a.pos)
			var sight := 520.0 if hunting else 245.0 if pack.state=="return" else 352.0
			if d>sight*sight:
				continue
			if not hunting and d>220*220 and _inside(a.pos,cover):
				continue
			if clear_line(monster.pos,a.pos):
				return a
	return {}

func _engage(pack: Dictionary, contact: Dictionary) -> void:
	if pack.state!="engage":
		metrics.contacts += 1
	pack.state = "engage"
	pack.visible = true
	pack.last_seen = tick
	pack.last_pos = contact.pos
	pack.destination = contact.pos
	# A single call per encounter, not a relay that wakes the whole map.
	if pack.alerted:
		return
	pack.alerted = true
	if honors and metrics.honors_supports==0:
		# The first contact raises a single alarm. The nearest patrol has to
		# physically march to the sighting, and cannot summon another wave.
		var backup := {}
		var nearest := INF
		for other in packs:
			if other.state!="patrol" or other.boss: continue
			var d:float = other.center.distance_to(contact.pos)
			if d<nearest:
				backup=other
				nearest=d
		if backup:
			backup.state="support"
			backup.alerted=true
			backup.last_seen=tick
			backup.destination=contact.pos
			metrics.supports+=1
			metrics.honors_supports+=1
			return
	for other in packs:
		if other.state=="patrol" and other.center.distance_to(pack.center)<510:
			other.state = "support"
			other.last_seen = tick
			other.destination = pack.center if _open(pack.center) else pack.last_pos
			metrics.supports += 1
			break

func _update_packs() -> void:
	_active.clear()
	for pack in packs:
		if pack.state=="cleared":
			continue
		var total := Vector2.ZERO
		var count := 0
		for u in pack.members:
			if u.hp>0:
				total += u.pos
				count += 1
		pack.visible = false
		if count==0:
			pack.state = "cleared"
			metrics.cleared += 1
			_rest_until = tick+10
			continue
		pack.center = total / count
		var contact := _seen_by(pack)
		if not contact.is_empty():
			_engage(pack,contact)
		elif pack.state in ["engage","support"]:
			var patience := 37 if pack.state=="engage" else 64
			if honors and pack.state=="support" and pack.alerted:
				patience=155
			if tick-pack.last_seen>patience:
				pack.state = "return"
				pack.destination = pack.home
				metrics.returns += 1
		elif pack.state=="return" and pack.center.distance_to(pack.home)<55:
			pack.state = "patrol"
			pack.patrol_at = tick
			pack.alerted = false
		if pack.state=="patrol" and (tick>=pack.patrol_at or pack.center.distance_to(pack.destination)<23):
			pack.destination = pack.home
			for attempt in 10:
				var dest: Vector2 = pack.home + Vector2.from_angle(_rng.randf_range(0,TAU))*_rng.randf_range(74,109)
				if _open(dest) and clear_line(pack.home,dest,12):
					pack.destination = dest
					break
			pack.patrol_at = tick+65
		if pack.state=="engage":
			for u in pack.members:
				if u.hp>0:
					_active.append(u)

func _patrol(u: Dictionary, pack: Dictionary) -> void:
	u.target = ""
	u.intent = {"support":"지원 이동","patrol":"순찰","return":"복귀","engage":"추적"}[pack.state]
	var speed := 3.1 if pack.state=="patrol" else 9.4
	var goal: Vector2 = pack.destination + u.slot
	if not _open(goal) or (_mission=="canal" and Water.crosses(pack.destination,goal)):
		goal = pack.destination
	if u.pos.distance_to(goal)>4:
		_move(u,goal,speed)

func _search() -> void:
	var lead := {}
	var score := -INF
	for a in _allies:
		if a.hp<=0:
			continue
		var value: float = a.hp + (55 if a.range<100 else 0) + (35 if a.veteran else 0)
		if a.slot>=0:
			value += 10000*(a.slot%3)
		if value>score:
			score = value
			lead = a
	if lead.is_empty():
		return
	if _next_search<0 or packs[_next_search].state=="cleared":
		var best := INF
		for pack in packs:
			if pack.state=="cleared":
				continue
			var d: float = pack.home.distance_to(lead.pos)+(3000.0 if pack.boss else 0.0)
			if d<best:
				best = d
				_next_search = pack.id
	if _next_search<0:
		return
	var point: Vector2 = packs[_next_search].home
	var forward: Vector2 = lead.pos.direction_to(point)
	var slot := 0
	for a in _allies:
		if a.hp<=0 or _has(a,"stun") or a.recover_until>tick or not a.preparing.is_empty():
			continue
		a.target = ""
		if tick<_rest_until:
			if tick==_rest_until-5:
				_heal(a,a,roundi(_stat(a.stats,"회복력")*0.55))
			a.intent = "재정비"
			continue
		var goal := point
		var speed := 12.0
		if a.id==lead.id:
			a.intent = "탐색"
		else:
			slot += 1
			var side := 0 if slot==3 else 1 if slot==1 else -1
			goal = lead.pos-forward*(142 if slot==3 else 73)+forward.orthogonal()*side*58
			if a.slot>=0:
				var delta := Orders.offset(a.slot)-Orders.offset(lead.slot)
				var across := forward.orthogonal()*(1 if forward.x<0 else -1)
				goal = lead.pos+forward*delta.x+across*delta.y
			if not _open(goal) or (_mission=="canal" and Water.crosses(lead.pos,goal)):
				goal = lead.pos
			speed = 14.1
			a.intent = "대열 합류" if a.pos.distance_to(lead.pos)>200 else "대열 유지"
		if a.pos.distance_to(goal)>10:
			_move(a,goal,speed)

func _has(u: Dictionary, effect: String) -> bool:
	return u.effects.has(effect) and u.effects[effect].until>tick

# Credit the actor who changed the outcome. A group attack can generate many
# log entries, but the same rescue, interruption or cast is credited once.
const MOMENTS = ["return","combo","push","dash","counter","guard","interrupt","clutch","rescue"]
func _remember(u:Dictionary, kind:String, ally:Dictionary={}, skill:String="", before:int=-1) -> void:
	if u.side!=0 or MOMENTS.find(u.highlight.get("kind",""))>=MOMENTS.find(kind):
		return
	var p = u if ally.is_empty() else ally
	u.highlight = {"kind":kind,"ally":p.name,"hp":roundi(100.0*(p.hp if before<0 else before)/p.max_hp),
		"skill":skill if skill else _context.get("skill",""),"tick":tick}

func _rescue(u:Dictionary, ally:Dictionary, before:int, skill:String) -> void:
	if u.id==ally.id or ally.rescued or before<=0 or before>ally.max_hp*0.35 or ally.hp<=0:
		return
	ally.rescued = true
	u.feats.rescues += 1
	_remember(u,"rescue",ally,skill,before)

func _interrupt(u:Dictionary, target:Dictionary) -> void:
	if target.preparing.is_empty():
		return
	if target.preparing.has("point"):
		metrics.interrupts += 1
	UltimateReport.cancel(target,UltimateReport.INTERRUPTED)
	target.preparing = {}
	target.ready = maxi(target.ready,tick+5)
	target.intent = "시전 차단"
	if u.side==0 and target.side==1:
		u.feats.interrupts += 1
		_remember(u,"interrupt")

func _apply(u: Dictionary, key: String, duration: int, power: int = 0, source: String = "") -> void:
	if u.hp<=0:
		return
	var end := tick+duration
	if key in ["stun","slow","root","taunt"] and source in _by_id:
		var caster = _by_id[source]
		if caster.side==0 and u.side==1 and not _has(u,key):
			caster.feats.controls += 1
		if key=="stun":
			_interrupt(caster,u)
	if _has(u,key):
		end = maxi(end,u.effects[key].until)
	u.effects[key] = {"until":end,"power":power,"source":source}

func _status(u: Dictionary) -> String:
	if u.hp<=0:
		return "전투 불능"
	if u.preparing.has("point"):
		return u.intent
	const LABELS := {"stun":"기절","root":"속박","mark":"표식","taunt":"도발",
		"burn":"화상","bleed":"출혈","poison":"중독","slow":"둔화","weaken":"약화",
		"expose":"약점","haste":"가속","counter":"반격","attack":"고무","thorn":"가시","sunder":"방어 감소"}
	for key in LABELS:
		if _has(u,key):
			return LABELS[key]
	if u.boss and u.enraged: return "광폭화"
	if _inside(u.pos,cover):
		return "엄폐"
	if _inside(u.pos,mud):
		return "진흙"
	return ""

func _log_event(u: Dictionary, t: Dictionary, skill: String, amount: int, kind: String) -> void:
	var action: String = u.name
	if _context.get("from")==u.id and _context.has("special"):
		action += " · "+_context.special
	var ultimate: bool = skill!="" and u.ultimate.get("id")==skill
	if skill=="trait":
		action+=" · "+Traits.Loadout.TRAITS[u.passive].name
	elif ultimate:
		action+=" · "+str(u.ultimate.name)
	elif skill!="":
		for item in u.skills:
			if item is Dictionary and item.get("id")==skill:
				action += " · "+str(item.get("name",skill))
				break
	var label := "피해" if kind=="attack" else "회복" if kind=="heal" else "보호막" if kind=="shield" else "시전"
	var value := " %s %d"%[label,absi(amount)] if amount!=0 else " "+label
	var ctx: Dictionary = _context if _context.get("skill")==skill and _context.get("from")==u.id else {}
	events.append({"tick":tick,"from":u.id,"to":t.id,"skill":skill,"kind":kind,"amount":amount,
		"text":action+" → "+str(t.name)+value,"cast_id":ctx.get("id",0),"ultimate":ultimate,
		"motion":ctx.get("motion","shoot" if u.range>=110 else "slash"),
		"origin":ctx.get("origin",u.pos),"windup":ctx.get("windup",0) if ctx.get("tick")==tick else 0})

func _credit_block(defender:Dictionary, victim:Dictionary, attacker:Dictionary, amount:int, skill:String, before:int) -> void:
	if amount<=0 or defender.side!=0:
		return
	defender.feats.blocks += 1
	defender.feats.blocked += amount
	defender.last_block = amount
	defender.block_tick = tick
	defender.block_from = attacker.id
	if defender.id!=victim.id:
		defender.feats.guards += 1
		_remember(defender,"guard",victim,skill)
		_rescue(defender,victim,before,skill)

func _damage(u: Dictionary, t: Dictionary, amount: int, skill: String = "") -> void:
	if t.hp<=0:
		return
	var absorbed := {}
	var sources := {}
	if skill=="":
		var held := 0
		if u.side==1 and _context.has("special") and t.tactic=="hold" and not _has(t,"stun"):
			held = amount-ceili(amount*0.55)
			amount -= held
		if _has(u,"weaken"):
			amount -= 4
		if _has(u,"attack"):
			amount += u.effects.attack.power
		if _has(t,"expose"):
			amount += t.effects.expose.power
		if u.range>=110 and _inside(t.pos,cover):
			amount = roundi(amount*0.7)
		if u.side==0 and t.target!=u.id:
			amount += floori(_stat(u.stats,"협동")/5.0)
		absorbed[t.id] = held+mini(t.armor,maxi(0,amount-1))
		amount = maxi(1,amount-t.armor)
	elif u.side==0 and u.magic.has(skill):
		amount = roundi(amount*(0.8+_stat(u.stats,"감응")*0.02))
	if _has(t,"sunder"):
		amount += t.effects.sunder.power
	if _has(t,"counter"):
		var owner: String = t.effects.counter.source
		absorbed[owner] = absorbed.get(owner,0)+mini(amount,4)
		amount -= 4
	if _has(t,"mark"):
		amount += 5
	amount = maxi(0,amount)
	for key in t.shields:
		var blocked := mini(amount,t.shields[key])
		if not blocked:
			continue
		var owner: String = t.shield_source.get(key,t.id)
		absorbed[owner] = absorbed.get(owner,0)+blocked
		sources[owner] = key
		t.shields[key] -= blocked
		t.shield -= blocked
		amount -= blocked
	if t.side==0 and amount>0 and u.hp>0:
		amount=Traits.intercept(self,u,t,amount,absorbed)
	var harm := mini(t.hp,amount)
	if t.hp>t.max_hp*0.35:
		t.rescued = false
	t.hp -= harm
	t.feats.taken += harm
	if t.boss and _rank>=2 and not t.enraged and t.hp>0 and t.hp*2<=t.max_hp:
		t.enraged = true
		t.speed *= 1.16
		t.interval = maxi(7,t.interval-4)
		t.damage += 3
		t.special_at = mini(t.special_at,tick+12)
		# Only the designated escort can react. Eliminating or stunning the
		# shaman before the health threshold prevents this one-time shield.
		if honors:
			for ally in packs[t.pack].members:
				if ally.get("escort",false) and ally.hp>0 and not _has(ally,"stun") and clear_line(ally.pos,t.pos):
					_shield(ally,t,roundi(t.max_hp*0.35),"")
					metrics.honors_barriers+=1
					break
	if t.side==0 and t.hp>0 and t.hp<=t.max_hp*0.35:
		t.feats.desperate = 1
	for owner in absorbed:
		if owner in _by_id:
			_credit_block(_by_id[owner],t,u,absorbed[owner],sources.get(owner,""),t.hp+harm)
	u.damage_done += harm
	if u.side==0:
		metrics.damage += harm
		u.feats.damage += harm
		if harm>0:
			var from_cast: bool = _context.get("skill")==skill and _context.get("from")==u.id
			# One offensive action, even for an area volley followed by a DoT.
			if skill=="" or (from_cast and _context.targets.is_empty()):
				u.feats.hits += 1
				if u.pos.distance_to(t.pos)>=150:
					u.feats.ranged += 1
				elif u.pos.distance_to(t.pos)<=100:
					u.feats.closing += 1
				if _afflicted(t):
					u.feats.afflicted += 1
			if from_cast:
				var seen: Dictionary = _context.targets
				if seen.is_empty() and _context.dashed:
					u.feats.dashes += 1
					_remember(u,"dash")
				if not seen.has(t.id) and seen.size()==1:
					u.feats.multi += 1
				seen[t.id] = true
	_log_event(u,t,skill,harm,"attack")
	if t.hp<=0:
		t.target = ""
		t.intent = "전투 불능"
		t.order_active = false
		t.status = "전투 불능"
		UltimateReport.cancel(t,UltimateReport.DOWN)
		t.preparing = {}
		u.kills += 1
		if u.side==0:
			metrics.kills += 1
			u.feats.kills += 1
			if t.boss:
				u.feats.boss_finish = 1
	if u.side==0 and harm>0 and u.hp>0:
		Traits.hit(self,u,t)
	if skill=="" and u.hp>0:
		for key in ["counter","thorn"]:
			if _has(t,key) and u.hp>0:
				var effect: Dictionary = t.effects[key]
				var caster: Dictionary = _by_id[effect.source]
				caster.feats.counters += 1
				_remember(caster,"counter")
				_damage(caster,u,effect.power,"riposte" if key=="counter" else "thorn")

func _heal(u: Dictionary, t: Dictionary, amount: int, skill: String = "") -> void:
	if t.is_empty() or t.hp<=0 or t.hp>=t.max_hp:
		return
	var gain := mini(t.max_hp-t.hp,roundi(amount*(0.8+_stat(u.stats,"신앙")*0.02)))
	if gain<=0:
		return
	t.hp += gain
	u.healing_done += gain
	if u.side==0:
		metrics.healing += gain
		u.feats.healing += gain
		if t.hp>t.max_hp*0.35:
			_rescue(u,t,t.hp-gain,skill)
	_log_event(u,t,skill,-gain,"heal")
	if u.side==0 and u.passive=="overflow" and skill in u.cast_counts and gain>0:
		var old=int(t.shields.get("trait",0))
		var extra=mini(24-old,roundi(gain*0.6))
		if extra>0:
			t.shields.trait=old+extra
			t.shield_source.trait=u.id
			t.shield+=extra
			Traits.proc(self,u,t,"%s 보호막 +%d"%[t.name,extra])

func _shield(u: Dictionary, t: Dictionary, amount: int, skill: String, duration:int=0) -> void:
	if t.is_empty() or t.hp<=0:
		return
	var strength := roundi(amount*(0.8+_stat(u.stats,"제어")*0.02))
	var added := maxi(0,strength-int(t.shields.get(skill,0)))
	if duration>0:
		t.expiry[skill] = tick+duration
	if added<=0:
		return
	t.shield += added
	t.shields[skill] = strength
	t.shield_source[skill] = u.id
	_log_event(u,t,skill,added,"shield")
	if u.side==0 and u.passive=="vengeance":
		_apply(t,"thorn",30,6,u.id)
		Traits.proc(self,u,t,t.name+" 가시 부여")

func _schedule(u: Dictionary, t: Dictionary, skill: String, after: int, amount: int,
		kind: String = "hit", radius: int = 0) -> void:
	var deadline := tick+after
	if not _pending.has(deadline):
		_pending[deadline] = []
	_pending[deadline].append({"u":u.id,"t":t.id,"skill":skill,"n":amount,"kind":kind,"r":radius,"pos":t.pos,"context":_context})

func _resolve_pending() -> void:
	for effect in _pending.get(tick,[]):
		var u: Dictionary = _by_id[effect.u]
		var t: Dictionary = _by_id[effect.t]
		_context = effect.context
		match effect.kind:
			"series":
				var relay: bool = _context.get("relays",{}).has(t.id)
				var origin: Vector2 = _context.get("relays",{}).get(t.id,u.pos)
				if u.hp>0 and t.hp>0 and not _has(u,"stun") and clear_line(origin,t.pos):
					var m: Dictionary = _context.modules
					var reachable: bool = origin.distance_to(t.pos)<=m.radius if relay else _context.motion=="shoot" or (not _separated(u,t) and u.pos.distance_to(t.pos)<120)
					if _context.get("composed",false) and not relay:
						reachable = u.pos.distance_to(t.pos)<=maxi(m.reach,m.radius) and (_mission!="canal" or not Water.crosses(u.pos,t.pos))
					if reachable:
						_damage(u,t,effect.n,effect.skill)
			"regen":
				_heal(u,_weakest(_allies),effect.n,effect.skill)
			"pulse","erupt":
				var origin: Vector2 = t.pos if effect.kind=="pulse" else effect.pos
				for foe in _nearby(origin,effect.r):
					_damage(u,foe,effect.n,effect.skill)
			"bloom":
				var enemy := _weakest(_active)
				if not enemy.is_empty():
					_damage(u,enemy,effect.n,effect.skill)
			_:
				_damage(u,t,effect.n,effect.skill)
	_context = {}
	_pending.erase(tick)

func _nearby(center: Vector2, radius: float) -> Array:
	var found := []
	for v in _active:
		if v.hp>0 and center.distance_squared_to(v.pos)<=radius*radius and clear_line(center,v.pos):
			found.append(v)
	return found

func _dot(u: Dictionary,t: Dictionary,skill: String,key: String,n: int,seconds: int,period:int=0) -> void:
	var interval := period if period>0 else 5 if key=="bleed" else 10
	_apply(t,key,seconds*10)
	for after in range(interval,seconds*10+1,interval):
		_schedule(u,t,skill,after,n)

func _nearest_other(t: Dictionary) -> Dictionary:
	var candidates := []
	for v in _active:
		if v.id!=t.id:
			candidates.append(v)
	return _nearest(t.pos,candidates,250,true)

func _protector() -> Dictionary:
	for a in _allies:
		if a.veteran and a.hp>0:
			return a
	return _weakest(_allies)

func _displace(u:Dictionary, t:Dictionary, length:float) -> void:
	if t.hp<=0: return
	var start: Vector2 = t.pos
	_push(t,u.pos,length)
	if start.distance_to(t.pos)>1 and length>0:
		u.feats.pushes += 1
		_remember(u,"push")

# Compact catalog actions, with durations in tenths of a second except DoTs.
func _perform(u: Dictionary,t: Dictionary,id: String,actions: Array) -> void:
	var receiver: Dictionary = t if _context.get("support",false) else u
	for effect in actions:
		var op: String = effect[0]
		var n := int(effect[1])
		var a := int(effect[2]) if effect.size()>2 else 0
		var b := int(effect[3]) if effect.size()>3 else 0
		match op:
			"hit","dash":
				_damage(u,t,n,id)
			"scale","reflect","series":
				var amount := roundi(u.damage*_context.modules.scale*0.01)
				if op=="reflect":
					amount += roundi(u.last_block*a*0.01)
					u.last_block = 0
					u.feats.counters += 1
					_remember(u,"counter")
				_damage(u,t,amount,id)
				if op=="series":
					for i in range(1,_context.modules.hits):
						_schedule(u,t,id,i*_context.modules.timing.interval,amount,"series")
			"aftershock":
				_schedule(u,t,id,a,n)
			"refund":
				if t.hp<=0:
					u.energy = mini(u.max_energy,u.energy+n)
			"ward":
				var ally: Dictionary = _by_id.get(_context.ward,{})
				if not ally.is_empty() and ally.hp>0:
					_shield(u,ally,n,id,a)
					_apply(t,"taunt",a,0,u.id)
					_rescue(u,ally,ally.hp,id)
			"heal":
				_heal(u,t,n,id)
			"drain":
				var before: int = t.hp
				_damage(u,t,n,id)
				_heal(u,_weakest(_allies),before-t.hp,id)
			"chain":
				var remaining := _active.duplicate()
				var next := t
				for amount in [n,a,b]:
					if next.is_empty():
						break
					_damage(u,next,amount,id)
					remaining.erase(next)
					next = _nearest(next.pos,remaining,_context.modules.radius,true)
			"pierce":
				var forward: Vector2 = u.pos.direction_to(t.pos)
				for v in _nearby(t.pos,a):
					var delta: Vector2 = v.pos-t.pos
					if delta.dot(forward)>0 and absf(delta.cross(forward))<_context.modules.radius:
						_damage(u,v,n,id)
						break
			"counter","haste":
				for ally in _allies:
					if op=="counter":
						_apply(ally,"counter",n,a,u.id)
					elif not _has(ally,"haste"):
						_apply(ally,"haste",n)
						ally.ready = tick+ceili(maxi(0,ally.ready-tick)*0.5)
			"wound":
				_damage(u,t,n+floori((u.max_hp-u.hp)*0.25),id)
			"finish":
				_damage(u,t,n+floori((t.max_hp-t.hp)*0.2),id)
			"ratio":
				_damage(u,t,maxi(a if a else 10,roundi(t.hp*n*0.01)),id)
			"distance":
				_damage(u,t,n+floori(u.pos.distance_to(t.pos)/15.0),id)
			"splash","blast","radial":
				var center: Vector2 = u.pos if op=="radial" else t.pos
				for v in _nearby(center,a):
					if op!="blast" or v.id!=t.id:
						_damage(u,v,n,id)
						if b>0:
							_apply(v,"stun",b,0,u.id)
			"pulse","erupt":
				_schedule(u,t,id,b,n,op,a)
			"combo":
				_damage(u,t,n,id)
				for i in range(1,_context.modules.hits):
					_schedule(u,t,id,i*_context.modules.timing.interval,n,"series")
			"echo","bloom":
				_schedule(u,t,id,a,n,op)
			"rebound","arc":
				var other := _nearest_other(t)
				if not other.is_empty():
					_damage(u,other,n,id)
					if op=="arc":
						_apply(other,"stun",a,0,u.id)
			"split","line":
				for v in _nearby(t.pos,325):
					if v.id!=t.id and (op=="split" or v.pos.distance_to(Geometry2D.get_closest_point_to_segment(v.pos,u.pos,t.pos))<=46):
						_damage(u,v,n,id)
			"burn","bleed","poison":
				_dot(u,t,id,op,n,a,b)
			"cloud","scorch":
				for v in _nearby(t.pos,n):
					_dot(u,v,id,"burn" if op=="scorch" else "poison",a,b)
			"stun","root","slow","taunt","weaken","expose","mark","sunder":
				_apply(t,op,n,a,u.id)
			"delay":
				_interrupt(u,t)
				t.ready = maxi(t.ready,tick)+n
			"bind","chill","blind","silence":
				for v in _nearby(t.pos,n):
					if op=="silence":
						_interrupt(u,v)
						v.ready = maxi(v.ready,tick)+a
					else:
						_apply(v,{"bind":"root","chill":"slow","blind":"weaken"}[op],a,0,u.id)
			"push","pull":
				_displace(u,t,n if op=="push" else -n)
			"repel":
				for v in _nearby(t.pos,110):
					_displace(u,v,n)
			"gather":
				for v in _nearby(t.pos,300):
					if v.id!=t.id:
						_push(v,t.pos,-n)
			"escort":
				_shield(u,_weakest(_allies),n,id)
			"protect":
				_shield(u,_protector(),n,id)
			"brace":
				_shield(u,receiver,n,id)
			"barrier":
				_shield(u,receiver,n,id,a)
			"thorns":
				_apply(receiver,"thorn",n,a,u.id)
			"quicken":
				if not _has(receiver,"haste"):
					receiver.ready = tick+ceili(maxi(0,receiver.ready-tick)*0.5)
				_apply(receiver,"haste",n,0,u.id)
			"party","restore","rally","thorn","refresh":
				for ally in _allies:
					match op:
						"party":
							_shield(u,ally,n,id)
						"restore":
							_heal(u,ally,n,id)
						"refresh":
							ally.ready = maxi(tick,ally.ready-n)
						_:
							_apply(ally,"attack" if op=="rally" else "thorn",n,a,u.id)
			"nurse","herbHeal":
				_heal(u,_weakest(_allies),n,id)
			"recover":
				_heal(u,u,n,id)
			"regen":
				for i in range(1,a+1):
					_schedule(u,t,id,10*i,n,"regen")
			"inspire":
				_apply(receiver,"attack",n,a,u.id)
			"empower":
				_apply(u,"attack",n,a,u.id)
			"reset":
				var ally := _protector() if n else u
				ally.ready = tick

func _affordable(u:Dictionary, m:Dictionary) -> bool:
	return u[m.resource]>=m.cost and (m.resource!="hp" or u.hp>m.cost+u.max_hp*0.15)

func _afflicted(t:Dictionary) -> bool:
	for key in ["mark","stun","root","slow","burn","bleed","poison"]:
		if _has(t,key): return true
	return false

func _obstacle(u:Dictionary, t:Dictionary, m:Dictionary, ally:bool, composed:bool) -> int:
	if t.hp<=0: return UltimateReport.NO_TARGET
	if not _condition_met(u,t,m,ally,composed): return UltimateReport.CONDITION
	if u.pos.distance_to(t.pos)>m.reach: return UltimateReport.RANGE
	if not clear_line(u.pos,t.pos): return UltimateReport.BLOCKED
	if m.move in ["dash","intercept","break","blink","leap"]:
		if _has(u,"root"): return UltimateReport.ROOTED
		if not clear_line(u.pos,t.pos,12): return UltimateReport.BLOCKED
	if not ally and m.attack in ["strike","burst"] and m.get("motion_melee",true) and _mission=="canal" and Water.crosses(u.pos,t.pos):
		return UltimateReport.BLOCKED
	return UltimateReport.OK

func _condition_met(u:Dictionary, t:Dictionary, m:Dictionary, ally:bool, composed:bool) -> bool:
	if m.condition=="desperate" and u.hp>u.max_hp*0.35: return false
	if m.condition=="flanked" and _nearby(u.pos,145).size()<2: return false
	if ally:
		match m.condition:
			"ally_low": return t.hp<=t.max_hp*0.35
			"danger": return t.hp<=t.max_hp*0.65
			"patient": return t.hp<=t.max_hp*0.80
			"support","wounded": return t.hp<t.max_hp
		return true
	match m.condition:
		"close": return u.pos.distance_to(t.pos)<=100
		"marked": return _afflicted(t)
		"execute": return t.hp<=t.max_hp*0.45
		"finish": return t.hp<=t.max_hp*0.5
		"hurt": return u.hp<=u.max_hp*0.8
		"support","wounded":
			var patient := _weakest(_allies)
			return not patient.is_empty() and patient.hp<patient.max_hp
		"protect":
			var patient := _weakest(_allies)
			return t.target in _by_id or (not patient.is_empty() and patient.hp<=patient.max_hp*0.65)
		"interrupt": return not t.preparing.is_empty() or t.hp<=t.max_hp*0.5
		"crowd": return t.boss or _nearby(t.pos,145 if composed else m.radius).size()>=2
		"casting": return not t.preparing.is_empty()
		"blocked": return u.last_block>0 and tick-u.block_tick<=40 and t.id==u.block_from
		"crisis":
			var ally_at_risk = _by_id.get(t.target,{})
			return not ally_at_risk.is_empty() and ally_at_risk.side==0 and ally_at_risk!=u and ally_at_risk.hp>0 and ally_at_risk.hp<=ally_at_risk.max_hp*0.35 and t.pos.distance_to(ally_at_risk.pos)<=190
	return true

func _skill_target(u: Dictionary, skill: Dictionary, focus: Dictionary, observe:bool=false) -> Dictionary:
	var reason := UltimateReport.NO_TARGET
	var m: Dictionary = Modules.compile(skill).modules
	var composed: bool = skill.get("composed",false)
	var chosen := {}
	if m.target=="ally":
		var least := INF
		for ally in _allies:
			var obstacle := _obstacle(u,ally,m,true,composed)
			if obstacle!=UltimateReport.OK:
				reason = maxi(reason,obstacle)
				continue
			if composed and ally.hp>=ally.max_hp and m.effects.all(func(e): return e[0]=="heal"):
				reason = maxi(reason,UltimateReport.CONDITION)
				continue
			var ratio: float = float(ally.hp)/ally.max_hp
			if ratio<least or (ratio==least and composed and u.pos.distance_to(ally.pos)<u.pos.distance_to(chosen.pos)):
				least = ratio
				chosen = ally
		if observe and chosen.is_empty(): UltimateReport.miss(u,reason)
		return chosen
	var guard := _weakest(_allies) if m.target=="threat" or m.condition=="wounded" else {}
	if m.condition=="wounded" and (guard.is_empty() or guard.hp>=guard.max_hp):
		if observe: UltimateReport.miss(u,UltimateReport.CONDITION)
		return {}
	var best := -INF
	for v in _active:
		if u.order_active and u.order in ["finish","rescue","disrupt"] and v.id!=focus.id: continue
		var obstacle := _obstacle(u,v,m,false,composed)
		if obstacle!=UltimateReport.OK:
			reason = maxi(reason,obstacle)
			continue
		var d: float = u.pos.distance_to(v.pos)
		var score: float = -d
		match m.target:
			"attacker":
				if not _by_id.has(v.target): continue
				var ally = _by_id[v.target]
				score -= 500*float(ally.hp)/ally.max_hp
			"far": score = d
			"weak": score = -float(v.hp)/v.max_hp
			"strong": score = v.hp
			"focus":
				if v.id==focus.id: score += 500
			"threat":
				if not guard.is_empty(): score = -v.pos.distance_to(guard.pos)
			"flank":
				if v.species in ["wolf","bat"]: score += 400
			"archer":
				if v.range>110: score += 400
			"crowd": score += _nearby(v.pos,maxi(m.radius,100)).size()*500
		if v.preparing.has("point") and m.target in ["focus","near","threat"]:
			for effect in m.effects:
				if effect[0] in ["stun","delay","silence"]:
					score += 900
					break
		if score>best:
			best = score
			chosen = v
	if observe and chosen.is_empty(): UltimateReport.miss(u,reason)
	return chosen

func _linked(u:Dictionary, t:Dictionary, m:Dictionary) -> bool:
	var recent: bool = tick-u.last_tick<=35
	match m.link:
		"mark": return _has(t,"mark")
		"wound": return _has(t,"burn") or _has(t,"poison") or _has(t,"bleed")
		"bound": return _has(t,"root") or _has(t,"stun") or _has(t,"slow")
		"guard": return u.shield>0
		"spell": return recent and u.last_magic
		"weapon": return recent and not u.last_magic
		"element": return recent and u.last_magic and u.last_element!=m.element
	return false

func _pattern(u:Dictionary, t:Dictionary, m:Dictionary, composed:bool=false) -> Array:
	var victims := [t]
	if composed and m.target=="ally":
		for ally in _allies:
			if ally.hp<=0 or ally.id==t.id: continue
			if m.area=="party" or (m.area=="circle" and t.pos.distance_to(ally.pos)<=m.radius and clear_line(t.pos,ally.pos)):
				victims.append(ally)
		return victims
	if composed and m.area=="chain":
		var remaining := _active.duplicate()
		remaining.erase(t)
		while victims.size()<3:
			var next := _nearest(victims.back().pos,remaining,m.radius,true)
			if next.is_empty(): break
			victims.append(next)
			remaining.erase(next)
		return victims
	if m.area not in ["circle","cone","line"]:
		return victims
	var axis: Vector2 = u.pos.direction_to(t.pos)
	for v in _active:
		if v.id==t.id or v.hp<=0: continue
		var delta: Vector2 = v.pos-u.pos
		var inside := false
		match m.area:
			"circle":
				inside = v.pos.distance_to(t.pos)<=m.radius and clear_line(t.pos,v.pos)
			"cone":
				inside = delta.length()<=m.radius and axis.dot(delta.normalized())>=0.5 and clear_line(u.pos,v.pos)
			"line":
				inside = delta.dot(axis)>0 and delta.dot(axis)<=m.reach and absf(axis.cross(delta))<=m.radius and clear_line(u.pos,v.pos)
		if inside: victims.append(v)
	return victims

# Leap and blink may skip other actors, but never a wall, water or a landing
# collision. The forced-move path also checks the rendered whole-tick chord.
func _relocate(u:Dictionary, t:Dictionary, m:Dictionary) -> void:
	var origin: Vector2 = u.pos
	var axis := origin.direction_to(t.pos)
	if axis==Vector2.ZERO: axis = Vector2.RIGHT
	var lateral: Vector2 = axis.orthogonal()*u.side_step
	var sides := [lateral,-lateral,-axis,axis] if m.move=="blink" else [-axis,lateral,-lateral,axis]
	for normal in sides:
		var next := origin.move_toward(t.pos+normal*(55 if m.move=="blink" else 36),m.distance)
		if next.distance_to(origin)<5 or not _open(next) or not clear_line(origin,next,12):
			continue
		if not clear_line(next,t.pos,12): continue
		_move(u,next,origin.distance_to(next),true)
		if origin.distance_to(u.pos)>1:
			u.facing = u.pos.direction_to(t.pos)
			return

func _activate(u:Dictionary, t:Dictionary, focus:Dictionary, skill:Dictionary, windup:int) -> void:
	var m: Dictionary = skill.modules
	var id: String = skill.id
	var composed: bool = skill.get("composed",false)
	var ultimate: bool = composed or skill.get("ultimate",false)
	var magic: bool = skill.get("group")=="magic"
	var rate := 1.16-(_stat(u.stats,"마력량")+_stat(u.stats,"제어"))*0.009 if magic else 1.0
	var cooldown := maxi(1,roundi(skill.get("cd",5.0)*rate*10))
	u[m.resource] -= m.cost
	if ultimate:
		u.ultimate_ready = tick+cooldown
		u.ultimate_casts += 1
		u.feats.ultimate += 1
	else:
		u.casts[id] = tick+cooldown
	if magic or m.resource=="mana":
		u.feats.magic += 1
	u.recover_until = tick+m.timing.recovery
	u.next_skill = maxi(u.recover_until,tick+clampi(roundi(5-_stat(u.stats,"판단")*0.18),2,5))
	u.intent = str(skill.get("name",id))
	u.facing = u.pos.direction_to(t.pos)
	u.target = t.id
	u.until = 0
	metrics.casts += 1
	var before := events.size()
	var linked := _linked(u,t,m)
	_context = {"from":u.id,"skill":id,"id":metrics.casts,"tick":tick,"origin":u.pos,
		"support":composed and m.target=="ally" and m.attack in ["heal","guard"],"composed":composed,"relays":{},
		"windup":windup,"motion":m.timing.motion,"targets":{},"modules":m,"ward":t.target,"dashed":false}
	if m.move in ["dash","break","intercept"]:
		_push(u,t.pos,-clampf(u.pos.distance_to(t.pos)-36,0,m.distance))
		_context.dashed = u.pos.distance_to(_context.origin)>5
	elif composed and m.move in ["leap","blink"]:
		_relocate(u,t,m)
	var victims: Array = _pattern(u,t,m,composed) if ultimate else [t]
	if composed and m.area in ["chain","circle"]:
		for j in range(1,victims.size()):
			var previous = victims[j-1] if m.area=="chain" else t
			_context.relays[victims[j].id] = previous.pos
	for foe in victims:
		_perform(u,foe,id,m.effects)
	if m.get("rider",[]):
		_perform(u,u if m.rider[0]=="brace" and _context.support else t,id,[m.rider])
	if linked and _context.support and m.link in ["spell","weapon","guard","element"]:
		# Link payment is a flat rider on the primary recipient, even if the
		# same cast already supplied a barrier. Respect the barrier's expiry.
		t.shields[id] = t.shields.get(id,0)+5
		t.shield += 5
		t.shield_source[id] = u.id
		_log_event(u,t,id,5,"shield")
		u.feats.combos += 1
		_remember(u,"combo")
	elif linked and not _context.targets.is_empty():
		if t.hp>0:
			_damage(u,t,5,id)
		else:
			u.energy = mini(u.max_energy,u.energy+5)
		u.feats.combos += 1
		_remember(u,"combo")
	if m.move=="retreat":
		var old: Vector2 = u.pos
		_push(u,t.pos,m.distance)
		if old.distance_to(u.pos)>5: u.feats.fallbacks += 1
	if events.size()==before:
		_log_event(u,t,id,0,"cast")
	if not ultimate:
		Traits.after_cast(self,u,t,focus,skill,before)
	_context = {}

# Instant execution is used by direct simulation checks. Live AI commits only
# after its preparation has completed, with conditions checked a second time.
func _cast(u: Dictionary, focus: Dictionary, prepare:bool=false) -> bool:
	if tick<u.next_skill or u.hp<=0 or not u.preparing.is_empty() or _has(u,"stun"):
		return false
	var sequence := range(-1 if not u.ultimate.is_empty() else 0,u.skills.size())
	if u.order_active and u.order=="disrupt":
		var counters := []
		for i in sequence:
			var skill:Dictionary = u.ultimate if i==-1 else Modules.compile(u.skills[i])
			for effect in skill.modules.effects:
				if effect[0] in ["stun","delay","silence"]:
					counters.append(i)
					break
		for i in counters:
			sequence.erase(i)
		sequence = counters+sequence
	var observe:bool = not u.ultimate.is_empty() and u.ultimate_casts==0
	for i in sequence:
		var skill: Dictionary = u.ultimate if i==-1 else Modules.compile(u.skills[i])
		var ready: int = u.ultimate_ready if i==-1 else u.casts.get(skill.id,0)
		if tick<ready: continue
		var affordable := _affordable(u,skill.modules)
		# Resource shortage only explains a miss if a valid target existed.
		var tracking:bool = observe and i==-1
		if not affordable and not tracking: continue
		var t := _skill_target(u,skill,focus,tracking)
		if i==-1: observe = false
		if t.is_empty(): continue
		if not affordable:
			UltimateReport.miss(u,UltimateReport.COST)
			continue
		if observe: UltimateReport.miss(u,UltimateReport.ORDER)
		var delay: int = skill.modules.timing.windup if prepare else 0
		if delay:
			u.preparing = {"skill":skill,"focus":focus.id,"to":t.id,"until":tick+delay}
			u.intent = skill.name+" 준비"
			u.target = t.id
			u.facing = u.pos.direction_to(t.pos)
		else:
			_activate(u,t,focus,skill,0)
		return true
	return false

# Ground attacks commit to a point before the hit. Stuns and delays can
# cancel them. A moving target can escape without the marker tracking it.
func _telegraph(u:Dictionary, target:Dictionary, d:float) -> bool:
	if _rank<2 or not (u.boss or u.species=="shaman") or tick<u.special_at or tick<u.ready:
		return false
	if d>(155 if u.boss else 237) or not clear_line(u.pos,target.pos) or _separated(u,target):
		return false
	var delay := 8 if u.boss else 7
	u.preparing = {"to":target.id,"until":tick+delay,"windup":delay,
		"point":target.pos,"radius":92 if u.boss else 73}
	u.special_at = tick+(48 if u.enraged else 68)
	u.intent = "강타 준비" if u.boss else "저주 준비"
	u.facing = u.pos.direction_to(target.pos)
	metrics.telegraphs += 1
	return true

func _area_strike(u:Dictionary, plan:Dictionary) -> void:
	var count := 0
	u.intent = "지면 강타" if u.boss else "쇠약의 저주"
	u.ready = tick+maxi(7,u.interval-plan.windup)
	_context = {"skill":"","from":u.id,"windup":plan.windup,"tick":tick,
		"motion":"smash" if u.boss else "cast","special":u.intent}
	for ally in _allies:
		if ally.hp<=0 or u.hp<=0 or ally.pos.distance_to(plan.point)>plan.radius:
			continue
		if not clear_line(u.pos,ally.pos) or not clear_line(plan.point,ally.pos) or _separated(u,ally):
			continue
		count += 1
		metrics.heavy_hits += 1
		var harm := roundi(u.damage*(1.65 if u.boss else 0.72))
		_damage(u,ally,harm)
		if ally.hp>0:
			if u.boss:
				_push(ally,u.pos,32 if ally.tactic!="hold" else 9)
			else:
				_apply(ally,"mark",24,0,u.id)
	if count==0:
		metrics.dodges += 1
		u.intent = "공격 빗나감"
	_context = {}

func _release(u:Dictionary) -> void:
	var plan: Dictionary = u.preparing
	var t: Dictionary = _by_id[plan.to]
	if plan.has("point"):
		if tick>=plan.until:
			u.preparing = {}
			_area_strike(u,plan)
		return
	if t.hp<=0 or (u.side==0 and _active.is_empty()):
		UltimateReport.cancel(u,UltimateReport.NO_TARGET)
		u.preparing = {}
		return
	if tick<plan.until: return
	if u.side==1:
		u.preparing = {}
		if u.pos.distance_to(t.pos)<=u.range+15 and clear_line(u.pos,t.pos) and not _separated(u,t):
			var motion = {"shaman":"cast","bat":"shoot","slime":"dash","golem":"smash"}.get(u.species,"slash")
			_context = {"skill":"","from":u.id,"windup":plan.windup,"tick":tick,"motion":motion}
			_basic(u,_intercept_target(u,t))
			_context = {}
			u.ready = maxi(tick+3,u.ready-plan.windup)
		return
	var m: Dictionary = plan.skill.modules
	var reason := _obstacle(u,t,m,m.target=="ally",plan.skill.get("composed",false))
	if t.side==1 and not _active.has(t): reason = UltimateReport.NO_TARGET
	elif reason==UltimateReport.OK and not _affordable(u,m): reason = UltimateReport.COST
	if reason!=UltimateReport.OK: UltimateReport.cancel(u,reason)
	u.preparing = {}
	if reason!=UltimateReport.OK: return
	_activate(u,t,_by_id[plan.focus],plan.skill,m.timing.windup)

# A defender holding the firing line can physically take a blow. This is
# distinct from granting a barrier or the guard trait absorbing damage.
func _intercept_target(attacker:Dictionary, victim:Dictionary) -> Dictionary:
	if attacker.species=="shaman" and (attacker.swings+1)%3==0:
		return victim
	for defender in _allies:
		var covering:bool = defender.order_active and defender.order=="rescue" and defender.ward_id==victim.id
		if defender.id==victim.id or (defender.tactic!="hold" and not covering) or defender.hp<=0 or _has(defender,"stun"):
			continue
		if tick<defender.get("guard_ready",0) or victim.pos.distance_to(defender.pos)>100:
			continue
		var point := Geometry2D.get_closest_point_to_segment(defender.pos,attacker.pos,victim.pos)
		if point.distance_to(defender.pos)>24 or point.distance_to(victim.pos)<12:
			continue
		if not clear_line(attacker.pos,defender.pos) or _separated(attacker,defender):
			continue
		defender.guard_ready = tick+25
		defender.feats.assists += 1
		defender.feats.guards += 1
		_remember(defender,"guard",victim)
		_rescue(defender,victim,victim.hp,"")
		attacker.target = defender.id
		return defender
	return victim

func _separated(u: Dictionary, v: Dictionary) -> bool:
	return _mission=="canal" and u.range<110 and Water.crosses(u.pos,v.pos)

func _target(u: Dictionary, targets: Array) -> Dictionary:
	if _has(u,"taunt"):
		var provoker: Dictionary = _by_id[u.effects.taunt.source]
		if provoker.hp>0:
			u.order_active = false
			return provoker
	if u.order in ["rescue","disrupt","finish"]:
		var focus := Orders.focus(self,u,targets)
		if focus: return focus
	var chosen := {}
	var best := INF
	for v in targets:
		if v.hp<=0:
			continue
		var d: float = u.pos.distance_to(v.pos)
		var score: float = d
		if v.id==u.target:
			score -= 53
		if d<250 and _separated(u,v):
			score += 100
		elif d<=u.range and clear_line(u.pos,v.pos):
			score -= 125
		if v.hp<=u.damage:
			score -= _stat(u.stats,"판단")*6.0
		if u.tactic=="flank" and v.range>=110:
			score -= 78
		if u.side==0 and (u.veteran or u.tactic=="hold") and v.target not in ["",u.id]:
			score -= 64
		if u.side==1:
			if _rank==1:
				if v.weapon=="shield": score -= 44
			else:
				# Wolves pick off stragglers. Archers prioritise exposed
				# healers and casters. Taunt above still takes precedence.
				var hunter: bool = u.species in ["wolf","bat","shaman"]
				var wounded: float = 1.0-float(v.hp)/v.max_hp
				score -= wounded*(123 if hunter else 72)
				if _has(v,"mark"): score -= 112
				if hunter and (v.healing_done>0 or v.range>110): score -= 39
				if hunter and not v.preparing.is_empty(): score -= 22
				if u.range>110 and _inside(v.pos,cover): score += 52
				if not clear_line(u.pos,v.pos): score += 90
		if score<best:
			best = score
			chosen = v
	return chosen

func _maneuver(u: Dictionary, t: Dictionary) -> void:
	var d: float = u.pos.distance_to(t.pos)
	var direction: Vector2 = u.pos.direction_to(t.pos)
	var ranged: bool = u.range>=110
	var withdrawing: bool = u.tactic=="kite" or (ranged and d<u.range*0.62)
	var forward := -53.0 if withdrawing else minf(27,d*0.44)
	var side := 44.0 if d<100 else 68.0
	var best := -INF
	var goal: Vector2 = u.pos
	var intent := "거리 확보" if withdrawing else "측면 진입"
	for sign_value in [u.side_step,-u.side_step]:
		var p: Vector2 = u.pos+direction*forward+direction.orthogonal()*side*sign_value
		if not _open(p) or not clear_line(u.pos,p,13):
			continue
		var score := 3.0 if sign_value==u.side_step else 0.0
		if _inside(p,mud):
			score -= 20
		if clear_line(p,t.pos):
			score += 20
		if _inside(p,cover):
			score += 40
		if score>best:
			best = score
			goal = p
	if ranged and not _inside(u.pos,cover):
		for area: Rect2 in cover:
			var point: Vector2 = u.pos.clamp(area.position+Vector2.ONE*9,area.end-Vector2.ONE*9)
			if u.pos.distance_to(point)<85 and point.distance_to(t.pos)<u.range and clear_line(u.pos,point,13) and clear_line(point,t.pos):
				goal = point
				intent = "엄폐 이동"
				break
	if goal!=u.pos:
		u.fallback_start = u.pos if intent=="거리 확보" else Vector2.ZERO
		u.goal = goal
		u.until = tick+clampi(u.ready-tick-1,4,10)
		u.intent = intent
		if u.side==0:
			var category := "cover_moves" if intent=="엄폐 이동" else "retreats" if withdrawing else "flanks"
			metrics[category] += 1

func _basic(u: Dictionary, t: Dictionary) -> void:
	u.swings += 1
	u.ready = tick+ceili(u.interval*(0.5 if _has(u,"haste") else 1.0))
	u.intent = "조준 사격" if u.range>110 else "근접 타격"
	u.facing = u.pos.direction_to(t.pos)
	u.until = 0
	if u.species=="shaman" and u.swings%3==0:
		var friend := _weakest(packs[u.pack].members)
		if not friend.is_empty() and friend.hp<friend.max_hp*0.7:
			_heal(u,friend,17+4*_rank)
			u.intent = "동료 치유"
			return
	var extra := 5 if u.species=="wolf" and u.swings%3==1 else 0
	if u.side==0 and u.swings%4==0:
		extra += floori((_stat(u.stats,"집중")+_stat(u.stats,"정밀"))*0.25)
	if u.side==0: extra+=Traits.basic(self,u,t)
	_damage(u,t,u.damage+extra)
	if t.hp<=0:
		return
	if u.species=="slime":
		_apply(t,"slow",14)
	elif u.species=="golem" and u.swings%2==0:
		_apply(t,"stun",5,0,u.id)
	elif u.species=="orc":
		_push(t,u.pos,23-_stat(t.stats,"균형")*0.7)
	elif u.weapon=="shield" and u.swings%3==1:
		_apply(t,"taunt",22,0,u.id)

# Mobile formations leave telegraphed ground hazards instead of chasing the
# caster. Holding the line trades that footwork for impact reduction.
func _evade(u:Dictionary, opponents:Array) -> bool:
	if u.tactic=="hold" or _has(u,"root"):
		return false
	for caster in opponents:
		var plan: Dictionary = caster.preparing
		if not plan.has("point"): continue
		var distance: float = u.pos.distance_to(plan.point)
		if distance>plan.radius: continue
		var speed: float = u.speed*(1.65 if u.tactic=="kite" or u.tactic=="flank" else 1.25)
		if distance+speed*(plan.until-tick+1)<=plan.radius: continue
		var axis: Vector2 = plan.point.direction_to(u.pos)
		if axis==Vector2.ZERO: axis = caster.pos.direction_to(u.pos)
		for angle: float in [0.0,0.65,-0.65]:
			var destination: Vector2 = u.pos+axis.rotated(angle)*(plan.radius-distance+22)
			if _open(destination) and clear_line(u.pos,destination,12):
				u.intent = "위험 회피"
				u.until = 0
				_move(u,destination,speed)
				return true
	return false

func _combat(u: Dictionary, opponents: Array) -> void:
	var t := _target(u,opponents)
	if t.is_empty():
		return
	if u.target!=t.id:
		u.until = 0
	u.target = t.id
	if (u.order=="fallback" and not _has(u,"taunt") and Orders.withdraw(self,u,opponents)) or (
		u.order_active and u.order=="rescue" and Orders.screen_ally(self,u,t)):
		if u.ultimate and u.ultimate_casts==0: UltimateReport.miss(u,UltimateReport.ORDER)
		return
	if u.side==0 and _cast(u,t,true):
		return
	if u.side==0 and _evade(u,opponents):
		return
	var d: float = u.pos.distance_to(t.pos)
	var sight := clear_line(u.pos,t.pos) and not _separated(u,t)
	var close: bool = d<=u.range and sight
	if u.side==1 and sight and _telegraph(u,t,d):
		return
	if close and tick>=u.ready:
		if u.side==1:
			var delay := 5 if u.species=="golem" else 4 if u.species=="shaman" else 2
			u.preparing = {"to":t.id,"until":tick+delay,"windup":delay}
			u.intent = "공격 준비"
			u.facing = u.pos.direction_to(t.pos)
		else:
			_basic(u,t)
		return
	if u.until<=tick and u.ready-tick>3 and close and u.tactic!="hold":
		if u.tactic!="adaptive" or u.range>110 or u.swings%2:
			_maneuver(u,t)
	if tick<u.until and u.pos.distance_to(u.goal)>6:
		_move(u,u.goal,u.speed)
	elif not close:
		if not sight:
			u.intent = "우회"
			if u.side==0:
				metrics.blocked += 1
		elif u.tactic=="hold":
			u.intent = "진로 차단"
		else:
			u.intent = "압박" if d<245 else "합류"
		var speed: float = u.speed if d<245 else u.speed*1.7
		_move(u,t.pos,minf(speed,d-u.range+0.5) if sight else speed)
	else:
		u.intent = "진형 유지" if u.tactic=="hold" else "재장전" if u.range>110 else "공격 대기"

func _end(win: bool, text: String) -> void:
	if win:
		for ally in _allies:
			if ally.hp>0 and ally.hp<=ally.max_hp*0.2:
				ally.feats.clutch = 1
				_remember(ally,"clutch")
	finished = true
	success = win
	summary = text

func _upkeep(u:Dictionary) -> void:
	if u.hp<=u.max_hp*0.35:
		u.feats.desperate = 1
	if u.hp>u.max_hp*0.4:
		u.fell_back = false
	if _active.is_empty():
		u.order_active = false
		u.surrounded = false
	elif not u.surrounded and _nearby(u.pos,145).size()>=2:
		u.surrounded = true
		u.feats.crowded += 1
	for key in u.expiry.keys():
		if u.expiry[key]<=tick:
			u.shield -= u.shields.get(key,0)
			u.shields.erase(key)
			u.expiry.erase(key)
			u.shield_source.erase(key)
	if tick%5==0:
		u.energy = mini(u.max_energy,u.energy+3+floori(_stat(u.stats,"지구력")*0.2))
		u.mana = mini(u.max_mana,u.mana+2+floori(_stat(u.stats,"제어")*0.2))
	if tick%50==0:
		_heal(u,u,u.regen)
	# Count a withdrawal only after leaving contact and rejoining a safe
	# second line behind a living ally. Standing in the rear is not a return.
	var foe := _nearest(u.pos,_active,210)
	if foe.is_empty(): return
	var dist: float = u.pos.distance_to(foe.pos)
	if dist<72:
		u.front_at = tick
		u.retreat_from = u.pos
	elif tick-u.front_at<=30 and dist>116 and u.retreat_from.distance_to(u.pos)>38:
		for ally in _allies:
			if ally.hp>0 and ally.id!=u.id and ally.pos.distance_to(foe.pos)<dist-32 and ally.pos.distance_to(u.pos)<165:
				u.feats.returns += 1
				u.front_at = -100
				_remember(u,"return")
				break

func step() -> void:
	if finished:
		return
	tick += 1
	_resolve_pending()
	_update_packs()
	if _active.is_empty():
		_search()
	for u in units:
		if u.hp<=0:
			continue
		if u.side==0:
			_upkeep(u)
		if _has(u,"stun"):
			u.intent = "기절"
		elif not u.preparing.is_empty():
			_release(u)
		elif tick<u.recover_until:
			u.intent = "자세 회복"
		elif u.side==0:
			if not _active.is_empty():
				_combat(u,_active)
		else:
			var pack: Dictionary = packs[u.pack]
			# A pack that loses sight investigates only the last known location.
			if pack.state=="engage" and pack.visible:
				_combat(u,_allies)
			else:
				_patrol(u,pack)
		u.status = _status(u)
	var living := 0
	var students := 0
	for a in _allies:
		if a.hp>0:
			living += 1
			if not a.veteran:
				students += 1
	if living==0 or (not _exam and students==0):
		_end(false,"학생들이 쓰러져 작전을 중단했습니다.")
	elif metrics.kills==_enemies.size():
		_update_packs()
		_end(true,"몬스터 무리 %d곳을 모두 제압했습니다."%packs.size())
	elif tick>=limit:
		_end(false,"%d초 안에 남은 무리를 제압하지 못했습니다."%roundi(limit/10.0))
