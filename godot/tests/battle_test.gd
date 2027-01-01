extends SceneTree

const Battle = preload("res://battle.gd")
const AREAS = ["canal","ruins","pass","citadel"]
const WEAPONS = ["sword","spear","bow","dagger","axe","hammer","shield","staff"]
const BASICS = ["cleave","sweep","rain","knifeRush","chop","slam","bash","staffJab"]
const ATTRS = ["근력","민첩","지구력","회복력","정밀","균형","방어","기동","판단","집중","협동","의지","마력량","제어","감응","신앙"]

var skills := {}
var errors := 0

func _check(condition: bool, message: String) -> void:
	if not condition:
		errors += 1
		if errors < 10:
			push_error(message)

func _fighter(id: String, weapon: String, mastery: int, power: int, moves: Array, veteran: bool=false) -> Dictionary:
	var stats := {}
	for key in ATTRS:
		stats[key] = power
	var learned := []
	for move in moves:
		learned.append(skills[move])
	return {"id":id,"name":"대원"+id,"weapon":weapon,"stats":stats,"mastery":mastery,
		"skills":learned,"veteran":veteran,"tactic":"kite" if weapon=="bow" else "hold" if weapon=="shield" else "adaptive"}

func _party(level: int=16, power: int=10, with_vet: bool=true) -> Array:
	return [_fighter("s1","sword",level,power,["cleave","chain"]),
		_fighter("s2","bow",level,power,["rain","mend"]),
		_fighter("s3","shield",level,power,["bash","aegis"],with_vet)]

func _run(sim: RefCounted) -> void:
	for i in sim.limit:
		if sim.finished:
			return
		sim.step()


func _balance(iterations: int) -> void:
	var school_script = load("res://school.gd")
	var exams := [0,0,0,0]
	var retried := [0,0,0,0]
	var voyage := [0,0,0]
	var intro := [0,0,0]
	var end_time := [0,0,0,0]
	var timeout := 0
	var longest := 0
	for i in iterations:
		var school = school_script.new()
		school.new_game(905+i*529)
		school.g.selected = [0,9,18]
		_check(school.enroll(),"enroll")
		for quarter in 4:
			while school.g.week%13:
				if not school.g.event.is_empty():
					school.resolve_event(2)
				school.advance()
			if not school.g.event.is_empty():
				school.resolve_event(2)
			var sim = Battle.new()
			for attempt in 6:
				var params = school.encounter()
				sim.setup.callv(params)
				_run(sim)
				if attempt==0:
					end_time[quarter] += sim.tick
				longest = maxi(longest,sim.tick)
				if sim.tick>=sim.limit:
					timeout += 1
					print("Timeout ",i," ",quarter," ",sim.metrics)
				if sim.success:
					if attempt==0:
						exams[quarter] += 1
					else:
						retried[quarter] += 1
					break
				school.resolve_battle(false,sim.units)
			_check(sim.success,"failed all six attempts")
			if not sim.success:
				break
			school.resolve_battle(true,sim.units)
		var expedition = school_script.new()
		expedition.new_game(905+i*529)
		expedition.g.selected = [0,9,18]
		_check(expedition.enroll(),"intro enroll")
		_check(expedition.depart(0,range(1+i%3)),"intro departure")
		while expedition.g.trip:
			var trip = expedition.g.trip
			if "야영" in trip.rooms[trip.room]:
				expedition.room_action("야영")
			elif "보물" in trip.rooms[trip.room]:
				expedition.room_action("보물")
			else:
				var intro_sim = Battle.new()
				intro_sim.setup.callv(expedition.encounter())
				_run(intro_sim)
				if intro_sim.tick>=intro_sim.limit:
					timeout += 1
				expedition.resolve_battle(intro_sim.success,intro_sim.units)
				if intro_sim.success and not expedition.g.trip:
					intro[i%3] += 1
		for rank in 3:
			var party = _party(11+rank*10,9+rank)
			if i%2:
				party.remove_at(1)
			var sim = Battle.new()
			sim.setup(905+i*91,party,AREAS[i%4],rank+1,true,false)
			_run(sim)
			if sim.success:
				voyage[rank] += 1
			if sim.tick>=sim.limit:
				timeout += 1
	_check(timeout==0,"unresolved encounter")
	print("N=",iterations," first=",exams," after retries=",retried," voyage=",voyage," intro by students=",intro," tick sums=",end_time," longest=",longest," timeout=",timeout)


func _test_field() -> void:
	var sim = Battle.new()
	for seed_value in 16:
		var rank := 1+seed_value%4
		var area: String = AREAS[seed_value%4]
		sim.setup(seed_value,_party(),area,rank,true,true)
		_check(sim.packs.size() in [3,4,5],"pack count")
		_check(sim.events.is_empty() and sim.tick==0 and not sim.finished,"setup should reset a reused simulation")
		_check(sim.blocks.size()>=18 and sim.cover.size()>=10 and sim.mud.size()>=8,"terrain density")
		if area=="canal":
			for patch in sim.blocks+sim.mud+sim.cover:
				_check(not sim._crosses_stream(patch),"terrain covers a waterway")
		for wall in sim.blocks:
			for x in 4:
				for y in 3:
					_check(not wall.grow(80).has_point(Vector2(300+x*600,270+y*530)),"landmark obstructed")
		var chiefs := 0
		var identities := {}
		for u in sim.units:
			_check(sim._open(u.pos),"blocked spawn")
			_check(not identities.has(u.id),"duplicate unit")
			identities[u.id] = true
			if u.boss:
				chiefs += 1
				_check(u.pack==sim.packs.size()-1,"boss must start in final pack")
		_check(chiefs==1,"boss count")
		var first = sim.packs[0].center
		for i in 8:
			sim.step()
		_check(first.distance_to(sim.packs[0].center)>9,"stationary patrol")

func _test_navigation() -> void:
	var sim = Battle.new()
	for seed_value in 8:
		sim.setup(701+seed_value,_party(),"ruins",3,true)
		var wall: Rect2 = sim.blocks[0]
		var walker = sim.units[0]
		for unit in sim.units:
			if unit.id!=walker.id:
				unit.hp = 0
		walker.pos = Vector2(wall.position.x-44,wall.get_center().y)
		var goal := Vector2(wall.end.x+44,wall.get_center().y)
		_check(not sim.clear_line(walker.pos,goal),"unobstructed navigation fixture")
		for i in 100:
			sim.tick += 1
			var previous: Vector2 = walker.pos
			sim._move(walker,goal,10)
			_check(sim._open(walker.pos) and sim.clear_line(previous,walker.pos,12),"crossed a wall")
			if walker.pos.distance_to(goal)<2:
				break
		_check(walker.pos.distance_to(goal)<2,"unable to route around a wall")
		sim._push(walker,goal+Vector2.RIGHT,190)
		_check(walker.pos.x>=wall.end.x+12,"forced displacement bypassed wall")

func _test_awareness() -> void:
	var sim = Battle.new()
	sim.setup(905,_party(),"canal",1,false)
	sim.blocks.clear()
	sim.cover.clear()
	sim.blocks.append(Rect2(470,200,80,260))
	var a = sim.packs[0]
	var b = sim.packs[1]
	var c = sim.packs[2]
	for member in sim._allies:
		member.pos = Vector2(350,300)
	for monster in a.members:
		monster.pos = Vector2(630,300)
	for monster in b.members:
		monster.pos = Vector2(980,300)
	for monster in c.members:
		monster.pos = Vector2(1700,300)
	_check(not sim.clear_line(Vector2(350,300),Vector2(630,300)),"sight through wall")
	sim._update_packs()
	_check(a.state=="patrol" and b.state=="patrol","groups triggered before sight")
	sim.blocks.clear()
	sim.cover.append(Rect2(320,270,70,70))
	sim._update_packs()
	_check(a.state=="patrol","cover did not conceal the party")
	sim.cover.clear()
	sim._update_packs()
	_check(a.state=="engage" and b.state=="support" and c.state=="patrol","alert must not wake the entire field")
	for member in sim._allies:
		member.pos = Vector2(150,1240)
	sim.tick += 10
	sim._update_packs()
	_check(a.state=="engage" and not a.visible and a.destination==Vector2(350,300),"lost contact must only track the last visible position")
	sim.tick += 60
	sim._update_packs()
	_check(a.state=="return" and b.state=="return","lost contact did not expire")
	for group in [a,b]:
		for monster in group.members:
			monster.pos = group.home+monster.slot
	sim._update_packs()
	_check(a.state=="patrol" and b.state=="patrol","patrol did not resume")

func _test_skills() -> void:
	var sim = Battle.new()
	sim.setup(964,_party(),"ruins",2,false)
	sim.blocks.clear()
	sim.mud.clear()
	sim.cover.clear()
	var caster = sim.units[0]
	var primary = sim._enemies[0]
	sim._active = sim._enemies.slice(0,3)
	_check(skills.size()==230,"catalog count")
	var actions := {}
	for skill in skills.values():
		var id: String = skill.id
		for effect in skill.get("effects",[]):
			actions[effect[0]] = true
		sim.tick += 150
		sim.events.clear()
		sim._pending.clear()
		for unit in sim.units:
			unit.hp = 350
			unit.max_hp = 1000
			unit.shields.clear()
			unit.shield = 0
			unit.effects.clear()
			unit.ready = sim.tick+7
		caster.pos = Vector2(770,520)
		sim.units[1].pos = Vector2(766,569)
		sim.units[2].pos = Vector2(704,499)
		primary.pos = Vector2(804,520)
		sim._active[1].pos = Vector2(842,520)
		sim._active[2].pos = Vector2(823,560)
		caster.skills = [skill]
		caster.energy = caster.max_energy
		caster.mana = caster.max_mana
		caster.last_tick = -1000
		caster.next_skill = 0
		var previous_casts: int = caster.cast_counts.get(id,0)
		_check(sim._cast(caster,primary),"did not cast "+id)
		_check(not sim._cast(caster,primary),"duplicate cast "+id)
		_check(not sim.events.is_empty() and sim.events[0].skill==id,"missing event "+id)
		for i in 60:
			sim.tick += 1
			sim._resolve_pending()
		_check(caster.cast_counts[id]==previous_casts+1,"multi-hit inflated mastery "+id)
		var changed := false
		for event in sim.events:
			if event.amount!=0:
				changed = true
			_check(event.cast_id==sim.metrics.casts,"event detached from cast "+id)
		_check(changed or not caster.effects.is_empty(),"activation without an effect "+id)
		match id:
			"chain":
				_check(sim.events.size()==3 and primary.hp==335,"chain damage")
			"mend":
				_check(sim.events[0].amount==-28,"heal amount")
			"flurry":
				_check(sim.events.size()==3 and sim.events[2].tick-sim.events[0].tick==6,"delayed strikes")
			"rend":
				_check(sim.events.size()==4 and primary.hp==325,"rend bleeds once per second")
			"venom":
				_check(sim.events.size()==6 and primary.hp==319,"poison lifetime")
			"aegis":
				_check(caster.shield==16 and sim.units[2].shield==16,"party protection")
				sim._damage(primary,caster,10)
				_check(caster.shield<16 and caster.hp==350,"shield absorption")
			"haste":
				_check(caster.ready<sim.tick-53,"haste did not shorten recovery")
	_check(sim.metrics.casts==230 and actions.size()>=45,"missing skill actions")

func _test_replay() -> void:
	var party := _party(23,11)
	var original := party.duplicate(true)
	var sim = Battle.new()
	var replay = Battle.new()
	for battle in [sim,replay]:
		battle.setup(905,party,"ruins",2,true)
	_check(sim.blocks==replay.blocks and sim.mud==replay.mud,"generated layout diverged")
	for i in sim.limit:
		if sim.finished:
			break
		sim.step()
		replay.step()
		for j in sim.units.size():
			var u = sim.units[j]
			var v = replay.units[j]
			_check(u.pos==v.pos and u.hp==v.hp and u.target==v.target,"non-deterministic action")
			_check(u.hp>=0 and u.hp<=u.max_hp and u.shield>=0,"invalid HP")
			if u.hp<=0:
				continue
			_check(sim._open(u.pos),"unit entered a wall")
			for k in j:
				var other = sim.units[k]
				if other.hp>0:
					_check(u.pos.distance_to(other.pos)>=25.9,"overlapping units")
	_check(sim.finished and sim.tick<sim.limit and sim.events==replay.events,"replay diverged")
	_check(party==original,"input party mutated")
	_check(sim.metrics.contacts>0 and sim.metrics.distance>1000 and sim.metrics.casts>0,"no exploration or combat")
	_check(sim.metrics.retreats+sim.metrics.flanks+sim.metrics.cover_moves>0,"no tactical movement")
	var last := 0
	for event in sim.events:
		_check(event.tick>=last and event.tick<=sim.tick,"out-of-order events")
		_check(sim._by_id.has(event.from) and sim._by_id.has(event.to),"invalid event endpoints")
		last = event.tick
	var snapshot: int = sim.tick
	sim.step()
	_check(sim.tick==snapshot,"finished simulation advanced")

func _test_party() -> void:
	var sim = Battle.new()
	sim.setup(0,[],"canal",1,false)
	_check(sim.finished and not sim.success,"empty roster should not advance")
	for count in range(1,4):
		var guard: int = [6,1,7][count-1]
		var party := [_fighter("vet",WEAPONS[guard],35,15,[BASICS[guard],"chain"],true)]
		for i in count:
			var k := (count-1)*2+i
			var student := _fighter("student_"+str(i),WEAPONS[k],55,15,[BASICS[k],"mend"])
			student.tactic = "flank"
			party.append(student)
		sim.setup(9+count,party,"canal",1,true)
		_run(sim)
		_check(sim.success and sim.metrics.cleared==3,"not all packs cleared with "+str(count)+" students")
		_check(sim.metrics.kills==sim._enemies.size(),"inaccurate kills")
		_check(sim._allies.size()==count+1,"missing party member")
		sim.setup(9+count,party,"citadel",3,true)
		for student in sim._allies:
			if not student.veteran:
				student.hp = 0
		sim.step()
		_check(sim.finished and not sim.success and sim.units[0].hp>0,"veteran alone cannot continue")
	sim.setup(635,_party(45,14,false),"citadel",4,true,true)
	_run(sim)
	if not sim.success:
		print("Final exam: ",sim.metrics," survivors ",sim.units.filter(func(u): return u.hp>0).map(func(u): return [u.name,u.hp,u.max_hp]))
	_check(sim.success and sim.metrics.cleared==5,"trained party failed final exam")
	sim.setup(635,_party(2,1,false),"citadel",4,true,true)
	_run(sim)
	_check(not sim.success and sim.tick<sim.limit,"untrained party should be defeated in final exam")

func _test_pressure() -> void:
	var sim = Battle.new()
	sim.setup(334,_party(28,12,false),"ruins",2,true)
	sim.blocks.clear()
	sim.cover.clear()
	sim.mud.clear()
	var boss = sim.packs.back().members[0]
	var front = sim.units[0]
	var archer = sim.units[1]
	var tank = sim.units[2]
	boss.pos=Vector2(800,640)
	front.pos=Vector2(680,640)
	archer.pos=Vector2(650,640)
	tank.pos=Vector2(680,700)
	sim._active=[boss]
	sim._combat(boss,[front])
	_check(boss.preparing.has("point") and boss.preparing.windup==8,"boss must warn before impact")
	_check(sim._evade(archer,[boss]) and archer.pos.x<650,"mobile archer avoided danger")
	_check(not sim._evade(tank,[boss]),"holding defenders must not abandon the line")
	sim._apply(boss,"stun",6,0,front.id)
	_check(boss.preparing.is_empty() and sim.metrics.interrupts==1 and front.feats.interrupts==1,"interrupted windup")
	sim.tick+=75
	sim._combat(boss,[front])
	for ally in sim._allies:
		ally.pos.x-=160
	sim.tick+=8
	sim._release(boss)
	_check(sim.metrics.dodges==1 and sim.metrics.heavy_hits==0,"ground attack followed a moving target")
	sim.tick+=75
	front.pos=Vector2(680,640)
	tank.pos=Vector2(680,700)
	front.armor=0
	tank.armor=0
	sim._combat(boss,[front])
	sim.tick+=8
	sim._release(boss)
	_check(sim.metrics.heavy_hits==2 and front.max_hp-front.hp>tank.max_hp-tank.hp,"hold should reduce area damage")
	_check(tank.feats.blocks==1 and tank.feats.blocked>0,"credit absorbed area damage to the front line")
	_check(archer.hp==archer.max_hp,"area attack hit an ally outside its radius")
	var initial_damage: int = boss.damage
	sim._damage(front,boss,ceili(boss.max_hp*0.51),"test")
	_check(boss.enraged and boss.damage>initial_damage,"missing half-health phase")
	sim._damage(front,boss,boss.hp,"test")
	sim._damage(archer,boss,10,"test")
	_check(front.feats.boss_finish==1 and not archer.feats.get("boss_finish",0),"finisher must belong to the lethal hit")
	var hunter=sim._enemies[0]
	hunter.species="bat"
	hunter.range=189
	hunter.pos=Vector2(800,640)
	archer.pos=Vector2(650,640)
	archer.hp=22
	archer.healing_done=5
	tank.pos=Vector2(690,640)
	_check(sim._target(hunter,[archer,tank]).id==archer.id,"hunter ignored exposed back line")
	sim._apply(hunter,"taunt",12,0,tank.id)
	_check(sim._target(hunter,[archer,tank]).id==tank.id,"taunt must override focus")
	hunter.species="shaman"
	sim._combat(hunter,[archer,tank])
	_check(hunter.preparing.get("point")==tank.pos,"taunt redirected curse")
	sim.tick+=7
	sim._release(hunter)
	_check(sim._has(tank,"mark"),"shaman did not mark exposed target")
	sim.setup(99,_party(),"canal",1,true)
	var first_boss=sim.packs.back().members[0]
	_check(not sim._telegraph(first_boss,sim.units[0],45),"tutorial mission should not have ground hazards")

func _init() -> void:
	for s in JSON.parse_string(FileAccess.get_file_as_string("res://skills.json")):
		skills[s.id] = s
	_test_field()
	_test_navigation()
	_test_awareness()
	_test_skills()
	_test_replay()
	_test_party()
	_test_pressure()
	if "--balance" in OS.get_cmdline_user_args():
		_balance(12)
	print("Godot battle checks: ",errors," failures")
	quit(1 if errors else 0)
