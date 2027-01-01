extends "res://intake_desk.gd"

func go(where):
	if where in ["pattern","journal"]: reset_term()
	super.go(where)

func _ready():
	Engine.max_fps=60
	get_tree().quit_on_go_back=false
	init_ui()
	init_editor()
	queue_redraw()

func _process(dt):
	clock+=dt
	notice_time=maxf(0,notice_time-dt)
	if mode=="start":
		s.new_game(randi())
		g=s.g
		home()
		commit()
	elif mode in ["prepare","retry_plan"]:
		begin_plan(mode=="retry_plan")
	elif mode=="start_drill":
		start_drill()
	elif mode=="start_battle":
		start_battle()
	elif mode=="battle":
		var axis=Vector2(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
		if axis!=Vector2.ZERO:
			follow=-2
			cam+=axis.normalized()*dt*630/ZOOMS[zoom_index]
		update_field(dt)
	queue_redraw()

func _draw():
	buttons.clear()
	if mode not in ["research","records","naming","blueprint","evolution"]: past_member={}
	match mode:
		"title","settings","confirm","start": title()
		"recruit": recruitment()
		"office": office()
		"student": manage_student()
		"analysis": analysis()
		"pattern": pattern()
		"journal": journal()
		"weekly": week_review()
		"proposals": proposals()
		"counsel": counseling()
		"planning": planning()
		"debrief": debrief()
		"affinity":
			manage_student()
			affinity_panel(g.group[who])
		"skills": catalogue()
		"module":
			catalogue()
			module_detail()
		"research","records","naming","blueprint","evolution": workshop()
		"guild": guild()
		"rematch": rematch_board()
		"buildings": admin()
		"archive","alumnus": archive()
		"event": incident()
		"graduate": graduation()
		"route": route()
		"battle": hud()
		"result": report()
		"start_battle","start_drill","prepare","retry_plan": center(0,399,1440,"전장 정찰 중",24,GOLD)
	if notice_time>0:
		box(195,98,1050,56,INK,GOLD)
		center(195,111,1050,notice,18,GOLD)

func back_screen():
	buttons.clear()
	if mode=="recruit" and intake_compare_open:
		intake_compare_open=false
		return
	if drawer:
		drawer=false
		return
	if scale.x>1.0:
		reset_magnification()
		return
	match mode:
		"proposals": review_sparks()
		"settings": go(settings_return)
		"confirm": go("title")
		"rematch": go("guild")
		"planning": cancel_plan()
		"debrief": go("result")
		"result":
			if rehearsing: restore_official()
		"weekly":
			if weekly_switch: weekly_switch={}
			else: home()
		"pattern": go("student")
		"journal": go("analysis")
		"counsel","guild","student","analysis","buildings","skills": home()
		"archive":
			if alumni_from_guild: _alumni_guild()
			else: home()
		"alumnus":
			if hire_pending: hire_pending=false
			else: mode="archive"
		"module": mode="skills"
		"blueprint","evolution": go("research")
		"affinity": go("student")
		"research","records": finish_view()
		"battle": paused=not paused
		"naming": cancel_name()
		"office","recruit","route","graduate","event":
			if commit(): go("title")
		"title":
			if OS.has_feature("android"): get_tree().quit()

var fingers={}
var origin=Vector2.ZERO
var moved=false
var pinch=0.0
var gesture_mode=""
var gesture_battle=false
var gesture_map=false

func _notification(what):
	if what==NOTIFICATION_WM_GO_BACK_REQUEST: back_screen()
	if what==NOTIFICATION_APPLICATION_PAUSED:
		fingers.clear()
		dragging=false
		if mode=="battle": paused=true
		if not g.is_empty() and mode not in ["title","settings","confirm","start"]: commit()

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_ESCAPE:
			back_screen()
			get_viewport().set_input_as_handled()
		elif mode=="battle":
			if event.keycode==KEY_SPACE: paused=not paused
			if event.keycode==KEY_F: follow=-1
		return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		touch(event)
		return
	if not event is InputEventMouse: return
	pointer=(event.position-position)/scale.x
	if event is InputEventMouseMotion:
		if mode=="battle" and MINI.has_point(pointer) and event.button_mask&MOUSE_BUTTON_MASK_LEFT and not dragging:
			mini_move()
		if dragging and mode=="battle":
			cam-=event.relative/ZOOMS[zoom_index]
			follow=-2
		return
	if not event is InputEventMouseButton: return
	if event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
		dragging=false
		return
	if not event.pressed: return
	if mode=="battle" and VIEW.has_point(pointer):
		if event.button_index==MOUSE_BUTTON_LEFT: dragging=true
		elif event.button_index==MOUSE_BUTTON_WHEEL_UP: zoom_index=mini(4,zoom_index+1)
		elif event.button_index==MOUSE_BUTTON_WHEEL_DOWN: zoom_index=maxi(0,zoom_index-1)
		return
	if event.button_index!=MOUSE_BUTTON_LEFT: return
	activate()

func activate():
	for i in range(buttons.size()-1,-1,-1):
		if buttons[i][0].has_point(pointer):
			var callback=buttons[i][1]
			buttons.clear()
			chime()
			callback.call()
			queue_redraw()
			return

# Game canvas coordinates are already converted by the viewport. Only
# the additional magnification applied to this control needs inverting.
func magnify(offset):
	position=offset.clamp(Vector2(1440,900)*(1.0-scale.x),Vector2.ZERO)

func touch(e):
	var at=e.position
	if e is InputEventScreenTouch:
		if e.pressed:
			if fingers.is_empty():
				moved=false
				origin=at
				gesture_mode=mode
				gesture_battle=mode=="battle" and VIEW.has_point(at)
				gesture_map=mode=="battle" and MINI.has_point(at)
				pointer=(at-position)/scale.x
			fingers[e.index]=at
			if fingers.size()==2:
				moved=true
				pinch=fingers.values()[0].distance_to(fingers.values()[1])
			return
		if not fingers.has(e.index): return
		fingers.erase(e.index)
		if not fingers:
			if not moved and not e.canceled and mode==gesture_mode and origin.distance_to(at)<24:
				pointer=(at-position)/scale.x
				activate()
			pointer=Vector2(-1,-1)
		return
	if not fingers.has(e.index) or mode!=gesture_mode: return
	var delta=at-fingers[e.index]
	fingers[e.index]=at
	if fingers.size()==2:
		var points=fingers.values()
		var distance=points[0].distance_to(points[1])
		var factor=distance/maxf(1,pinch)
		if mode=="battle":
			if factor>1.20 or factor<0.83:
				zoom_index=clampi(zoom_index+(1 if factor>1 else -1),0,ZOOMS.size()-1)
				pinch=distance
		else:
			var midpoint=(points[0]+points[1])*.5
			var local=(midpoint-position)/scale.x
			scale=Vector2.ONE*clampf(scale.x*factor,1,2.6)
			magnify(midpoint-local*scale.x)
			pinch=distance
	elif fingers.size()==1:
		if not moved and origin.distance_to(at)<14: return
		moved=true
		if gesture_battle:
			cam-=delta/ZOOMS[zoom_index]
			follow=-2
		elif gesture_map:
			pointer=at
			mini_move()
		elif scale.x>1: magnify(position+delta)
