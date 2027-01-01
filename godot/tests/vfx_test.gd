extends SceneTree

# Sample the same replay frames forwards, backwards and at a different rate.
# The renderer cannot advance simulation state or depend on a particle clock.
const Vfx := preload("res://vfx.gd")
const Modules := preload("res://modules.gd")
const FIELD := Rect2(0, 0, 1024, 768)
var issues := 0
var canvas := Node2D.new()
var techniques := []
var rendered := 0

func _check(ok: bool, reason: String) -> void:
	if ok:
		return
	issues += 1
	if issues<10:
		push_error(reason)


func _initialize():
	_boot.call_deferred()


func _boot():
	var catalog = JSON.parse_string(FileAccess.get_file_as_string("res://skills.json"))
	for skill in catalog:
		techniques.append(Modules.compile(skill))
	for archetype in Modules.RECIPES:
		var skill = {"id":"ult_"+archetype,"name":"시험","group":"sword","hue":"#ff8842","element":"fire"}
		techniques.append(Modules.ultimate(skill,archetype))
	for i in 42:
		techniques.append(_composed_case(i))
	_check(techniques.size()>=282,"missing skill records")
	canvas.draw.connect(_draw_all)
	root.add_child(canvas)
	await process_frame
	await process_frame
	_check(rendered==techniques.size(),"incomplete effect sampling")
	print("VFX checks: ",rendered," techniques, ",issues," failures")
	quit(1 if issues else 0)


func _draw_all():
	if rendered>0: return
	var positions = {"ally":Vector2(295,315),"enemy":Vector2(389,316)}
	var frames = []
	for t in 16:
		frames.append({"units":{"ally":{"pos":positions.ally},"enemy":{"pos":positions.enemy}}})
	for skill in techniques:
		var ult = skill.get("ultimate",false)
		var source = {"id":"ally","side":0,"species":"","weapon":skill.group,"skills":[],"ultimate":skill if ult else {}}
		var target = {"id":"enemy","side":1,"species":"wolf","weapon":""}
		var ctx = skill.modules
		var kind = {"heal":"heal","guard":"shield"}.get(ctx.attack,"attack")
		var event = {"tick":7,"from":"ally","to":"enemy","kind":kind,"skill":skill.id,"cast_id":1,"ultimate":ult,
			"amount":18,"origin":positions.ally,"windup":ctx.timing.windup,"motion":ctx.timing.motion}
		var other = event.duplicate()
		other.to = "ally"
		if skill.get("composed",false) and ctx.move!="stand":
			event.origin-=Vector2(55,21)
			other.origin=event.origin
		var events = [event,other]
		var untouched = events.duplicate(true)
		var fx = Vfx.new()
		fx.configure(events,[source,target],frames,{skill.id:skill})
		var hit = fx.sample(7,FIELD)
		_check(hit.visible.size()==2 and hit.visible[0].lead and hit.visible[1].secondary,skill.id+" multi-target")
		_check(hit.visible[0].ultimate==ult,skill.id+" ultimate")
		var primary = hit.visible[0]
		if skill.get("composed",false):
			_check(primary.composed and primary.recipe.is_empty(),skill.id+" fell back to old recipe")
			_check(primary.area==ctx.area and primary.move==ctx.move and primary.attack==ctx.attack,skill.id+" axes")
			_check(ctx.effects[1][0] in primary.tags,skill.id+" effect lost")
			_check(not ctx.rider or ctx.rider[0] in primary.tags,skill.id+" rider lost")
			var mid = fx.sample(6.5,FIELD).poses.ally
			if ctx.move=="leap":
				_check(mid.lift>35 and hit.poses.ally.lift==0,skill.id+" leap trajectory")
			if ctx.move=="blink":
				_check(mid.teleport==positions.ally and hit.poses.ally.teleport==null,skill.id+" instant relocation")
				_check(mid.opacity<.1 and hit.poses.ally.opacity==1,skill.id+" blink")
		var release_at = 7.0-primary.flight
		var release = fx.sample(release_at,FIELD)
		_check(release.poses.ally.phase==3,skill.id+" contact / release frame")
		var early = fx.sample(7.0-primary.windup-.01,FIELD)
		_check(early.visible.is_empty(),skill.id+" appeared before windup")
		if primary.bolt:
			_check(primary.flight>0 and primary.flight<primary.windup,skill.id+" projectile timing")
		if skill.id=="jab":
			_check(release.poses.ally.variant==0,"jab uses thrust pose")
		elif skill.id=="overhead":
			_check(release.poses.ally.variant==1,"overhead uses smash pose")
		elif skill.id=="cleave":
			_check(release.poses.ally.variant==2,"cleave uses slash pose")
		_check(fx.sample(15.5,FIELD).visible.is_empty(),skill.id+" expired")
		_check(fx.sample(7,Rect2(1600,1600,10,10)).visible.is_empty(),skill.id+" culled")
		for at in [6.3,7.0,7.85,8.95,11.4]:
			var cue = fx.sample(at,FIELD)
			fx.floor_pass(canvas,cue.visible,at,positions)
			fx.front_pass(canvas,cue.visible,at,positions)
		_check(fx.sample(7,FIELD)==hit and events==untouched,skill.id+" replay drift")
		rendered+=1

# Deliberately cross the independent axes. Changing only the element, control
# sign or movement must not require a matching historical archetype.
static func _composed_case(i: int) -> Dictionary:
	var areas = ["single","cone","chain","circle","line","party"]
	var moves = ["leap","blink","stand","dash","intercept","break","retreat"]
	var tags = ["stun","root","slow","poison","sunder","push","bleed","burn","ward","barrier","quicken","empower","thorns","pull","mark","delay","weaken","aftershock","inspire"]
	var attacks = ["strike","burst","spell","shot","riposte","heal","guard","drain"]
	var elements = ["fire","ice","shadow","wind","storm","nature","light","earth"]
	var index := i%attacks.size()
	var timing := {"windup":3,"interval":2,"motion":["smash","slash","cast","shoot","guard","heal","guard","cast"][index]}
	var m = {"condition":["close","blocked","crisis","finish","ready"][i%5], "target":"ally" if index in [5,6] else "focus", "effects":[["scale",130],[tags[i%tags.size()],15,8]],
		"rider":["burn",3,2] if i%2 else [],"attack":attacks[index],"move":moves[i%moves.size()],
		"area":areas[i%areas.size()],"element":elements[index],"timing":timing,"reach":165,"hits":3,
		"distance":70,"radius":26 if i%6==4 else 86}
	return {"id":"ult_student_"+str(i),"name":"고유기","group":"sword","hue":"#fab446",
		"ultimate":true,"composed":true,"modules":m}
