extends "res://field.gd"

func _ready():
	Engine.max_fps=60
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
		"affinity":
			office()
			affinity_panel(g.group[who])
		"skills": catalogue()
		"module":
			catalogue()
			module_detail()
		"research","records","naming","blueprint","evolution": workshop()
		"guild": guild()
		"buildings": admin()
		"archive","alumnus": archive()
		"event": incident()
		"graduate": graduation()
		"route": route()
		"battle": hud()
		"result": report()
		"start_battle": center(0,399,1440,"전장 정찰 중",24,GOLD)
	if notice_time>0:
		box(195,98,1050,56,INK,GOLD)
		center(195,111,1050,notice,18,GOLD)

func _input(event):
	if mode=="naming" and event is InputEventKey:
		if event.keycode==KEY_ESCAPE and event.pressed:
			cancel_name()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if mode=="battle":
			if event.keycode==KEY_SPACE: paused=not paused
			if event.keycode==KEY_F: follow=-1
		if event.keycode==KEY_ESCAPE:
			match mode:
				"confirm","settings": go("title")
				"guild","buildings","archive","skills": home()
				"alumnus": mode="archive"
				"module": mode="skills"
				"blueprint","evolution": go("research")
				"affinity": mode="office"
				"research","records": finish_view()
				"battle": paused=not paused
		return
	if not event is InputEventMouse: return
	pointer=event.position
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
	for i in range(buttons.size()-1,-1,-1):
		if buttons[i][0].has_point(pointer):
			var callback=buttons[i][1]
			buttons.clear()
			chime()
			callback.call()
			queue_redraw()
			return
