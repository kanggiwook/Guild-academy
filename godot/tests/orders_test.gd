extends SceneTree

const Battle = preload("res://battle.gd")
const Orders = preload("res://orders.gd")
const Water = preload("res://water.gd")
const ROLES = ["fallback","rescue","disrupt","finish"]
var skills := {}
var failures := 0
var crossings := 0

func check(ok:bool, detail:String) -> void:
	if ok: return
	failures += 1
	if failures<=8: push_error(detail)

func party() -> Array:
	return [{"id":"a","name":"선봉","weapon":"shield","skills":[skills.bulwark,skills.bash]},
		{"id":"b","name":"후위","weapon":"bow","skills":[skills.rain]},
		{"id":"c","name":"중위","weapon":"sword","skills":[skills.cleave]}]

func fixture(order:String):
	var sim = Battle.new()
	var team = party()
	team[0].order = order
	sim.setup(81,team,"ruins",2,true)
	sim.blocks.clear()
	sim.cover.clear()
	sim.mud.clear()
	sim.tick = 11
	sim._active = sim._enemies.slice(0,2)
	for i in sim.units.size():
		var u = sim.units[i]
		u.hp = 100
		u.max_hp = 100
		u.pos = Vector2(500,500+130*i)
		u.target = ""
		u.ready = 0
		u.next_skill = 1000
	sim._active[0].pos = Vector2(542,500)
	sim._active[1].pos = Vector2(660,500)
	return sim

func decisions():
	var sim = fixture("finish")
	var u = sim.units[0]
	var foe = sim._active[1]
	foe.hp = 36
	sim._combat(u,sim._active)
	check(u.target==sim._active[0].id and u.order_tick==-1,"no early activation")
	foe.hp = 35
	for i in 4:
		sim.tick += 1
		sim._combat(u,sim._active)
	check(u.target==foe.id and u.order_count==1 and u.order_tick==12,"focus and count transitions")
	foe.hp = 51
	sim._combat(u,sim._active)
	check(not u.order_active,"finish ended")
	foe.hp = 25
	sim._combat(u,sim._active)
	check(u.order_count==2 and u.order_tick==12,"keep first order tick")
	sim._apply(u,"taunt",8,0,sim._active[0].id)
	sim._combat(u,sim._active)
	check(not u.order_active and u.target==sim._active[0].id,"taunt overrides order")

	sim = fixture("fallback")
	u = sim.units[0]
	u.hp = 35
	var origin:Vector2 = u.pos
	for i in 20:
		sim._combat(u,sim._active)
		sim.tick += 1
	check(u.pos.x<origin.x-30 and u.pos.distance_to(origin)>70 and u.feats.fallbacks==1,"withdrawal distance")
	sim._combat(u,sim._active)
	check(not u.order_active and u.order_count==1,"limited retreat")
	u.hp = 46
	sim._combat(u,sim._active)
	u.hp = 30
	sim._combat(u,sim._active)
	check(u.order_count==2,"rearm after recovery")

	sim = fixture("rescue")
	u = sim.units[0]
	var ally = sim.units[1]
	ally.hp = 35
	ally.pos = Vector2(453,500)
	foe = sim._active[1]
	foe.species = "bat"
	foe.range = 226
	foe.preparing = {"to":ally.id,"until":sim.tick,"windup":2}
	sim._combat(u,sim._active)
	check(u.target==foe.id and u.order_active,"focus ally attacker")
	sim._release(foe)
	check(ally.hp==35 and u.feats.guards==1 and u.feats.taken==100-u.hp and u.hp<100,"actual interception")
	var harm:int = u.feats.taken
	sim._shield(u,u,12,"test")
	sim._damage(foe,u,10,"test")
	check(u.feats.taken==harm,"shield absorbed damage")
	sim._damage(foe,u,500,"test")
	check(u.feats.taken==100 and not u.order_active,"lethal damage excludes overkill")

	sim = fixture("disrupt")
	u = sim.units[0]
	u.next_skill = 0
	foe = sim._active[1]
	foe.pos = Vector2(500,555)
	foe.preparing = {"to":"b","point":sim.units[1].pos,"until":sim.tick+8}
	sim._combat(u,sim._active)
	check(u.order_active and u.target==foe.id,"casting target")
	sim.tick += 5
	if u.preparing: sim._release(u)
	check(u.cast_counts.bash==1 and foe.preparing.is_empty() and u.feats.interrupts==1,"prefer interrupt over first equipped skill")

func formations():
	var base = Battle.new()
	var sim = Battle.new()
	var variants := {}
	for i in 16:
		var team = party()
		var mission:String = ["canal","ruins","citadel","pass"][i%4]
		base.setup(905+i*97,team,mission,2,true)
		team[0].slot = 0
		team[1].slot = 8
		team[2].slot = 0
		sim.setup(905+i*97,team,mission,2,true)
		check(sim.blocks==base.blocks and sim.mud==base.mud and sim.cover==base.cover,"terrain changed")
		check(sim._enemies==base._enemies and sim.packs==base.packs,"monster seed changed")
		var front = sim.units[1]
		var rear = sim.units[0]
		var east:bool = rear.pos.x<1200
		variants[east]=true
		check(front.pos.y>rear.pos.y and (front.pos.x>rear.pos.x)==east,"mirrored front")
		check(sim.units[2].slot not in [0,8] and sim.units[2].slot>=0,"duplicate reassigned")
		for ally in sim._allies:
			check(sim._open(ally.pos),"invalid spawn")
	check(variants.size()==2,"both directions exercised")
	var legacy = party()
	for a in legacy:
		a.order="auto"
		a.slot=-1
	base.setup(11,party(),"canal",1,false)
	sim.setup(11,legacy,"canal",1,false)
	for n in 200:
		base.step()
		sim.step()
	check(base.events==sim.events and base.units==sim.units,"legacy replay changed")

func water_runs():
	for i in 12:
		var sim = Battle.new()
		var team = party()
		for j in team.size():
			team[j].order = ROLES[(i+j)%4]
			team[j].slot = (i+j*4)%9
		sim.setup(614+i*139,team,"canal",i%3+1,true)
		for n in sim.limit:
			var from := PackedVector2Array()
			for u in sim.units: from.append(u.pos)
			sim.step()
			for j in sim.units.size():
				var p:Vector2 = sim.units[j].pos
				if from[j]==p: continue
				crossings+=1
				check(not Water.crosses(from[j],p) and sim._open(p),"water or wall contact")
			if sim.finished: break
		check(sim.tick<sim.limit,"order timeout "+str(i))

func _init():
	for skill in JSON.parse_string(FileAccess.get_file_as_string("res://skills.json")):
		skills[skill.id] = skill
	decisions()
	formations()
	water_runs()
	print("Orders: ",crossings," movement segments, ",failures," failures")
	quit(1 if failures else 0)
