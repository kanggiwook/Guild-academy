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
	_check(techniques.size()>=240,"missing skill records")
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
		var events = [event,other]
		var untouched = events.duplicate(true)
		var fx = Vfx.new()
		fx.configure(events,[source,target],frames,{skill.id:skill})
		var hit = fx.sample(7,FIELD)
		_check(hit.visible.size()==2 and hit.visible[0].lead and hit.visible[1].secondary,skill.id+" multi-target")
		_check(hit.visible[0].ultimate==ult,skill.id+" ultimate")
		var primary = hit.visible[0]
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
