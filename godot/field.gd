extends "res://yearbook.gd"

const Battle = preload("res://battle.gd")
const Terrain = preload("res://terrain.gd")
const VIEW = Rect2(24,106,1032,684)
const MINI = Rect2(1091,109,312,208)
const PACK_STATES = {"patrol":"순찰","engage":"교전","support":"지원","return":"복귀","cleared":"제압"}
const SPECIES = ["wolf","orc","slime","bat","shaman","golem"]
const ZOOMS = [0.82,1.15,1.6,2.0,2.6]
var cam = Vector2.ZERO
var zoom_index = 2
var follow = -1
var dragging = false
var clipper:Control
var arena:Node2D
var actors:Node2D
var battle
var frames = []
var frame
var playtime = 0.0
var paused = false
var positions = {}
var mission = ""
var allies = []
var vfx = preload("res://vfx.gd").new()
var visuals = {}
var last_follow = -1
var exam_honors=false
var is_exam = false
var next_event = 0
var first_down={}
const Orders=preload("res://orders.gd")
var official_setup=[]
var drill_setup=[]
var official_result={}
var rehearsing=false

func guild():
	school_header("길드 의뢰")
	label(36,140,"참가 학생은 이번 주 수업 대신 실전 경험을 얻습니다. 남은 학생은 예정된 수업을 받습니다.",18,FAINT)
	if g.get("rematch",{}):
		btn(974,124,429,55,"철수 지점 재도전   ·   %d주까지"%g.rematch.expires,func(): go("rematch"),2,18)
	for i in 3:
		var t=g.offers[i]
		var x=36+462*i
		var hot=hotspot(x,191,444,275,func(): offer=i)
		box(x,191,444,275,TILE if hot or i==offer else PANEL,GOLD if i==offer else EDGE)
		var tex=floor_image(t.area)
		draw_texture_rect_region(tex,Rect2(x+2,193,440,106),Rect2(536,679,780,188))
		box(x+16,206,135,36,BG,EDGE)
		center(x+16,211,135,S.AREAS[t.area],16,WHITE)
		label(x+18,315,t.name,23,WHITE,-1,0,true)
		label(x+316,318,"%d G"%t.pay,20,GOLD,104,2,true)
		label(x+18,359,"위험 등급 %d    /    %d개 방    /    지역 위험도 %d"%[i+1,t.rooms.size(),g.world[S.AREAS.keys().find(t.area)]],17,FAINT)
		label(x+18,404,"기본 %d    위험 +%d    교역·신뢰 %+d G"%s.reward_parts(t),16,MINT if i==offer else FAINT)
		if offer==i: marker(x+413,420,MINT,8)
	var contract=g.offers[offer]
	label(36,494,"출전 학생    %d / 3"%party_ids.size(),21,GOLD,-1,0,true)
	if g.alumni:
		var aid=s.graduate_by_id(g.get("escort_id",""))
		if aid and not s.can_escort(aid):
			label(307,495,"%s 선배 부상 회복 중  ·  대체 동행자 배정"%aid.p.name,17,GOLD)
		elif contract.mentor:
			label(307,495,"선배와 실전 훈련   ·   같은 무기 효율 +10%   /   그 외 +5%",17,MINT)
		btn(1074,477,330,56,"졸업생 동행 선택   >",func():
			go("archive")
			archive_tab=0
			alumni_filter=1,3,18)
	else: label(1074,495,"길드 동행자",19,BLUE)
	var counter_skills=[]
	for i in 4:
		var x=36+i*346
		var p=g.group[i] if i<3 else (contract.mentor if contract.mentor else s.veteran(contract.v))
		var active=i==3 or i in party_ids
		var unavailable=i<3 and p.injury>0
		var hot=false
		if i<3 and not unavailable:
			hot=hotspot(x,543,330,225,func():
				if i in party_ids: party_ids.erase(i)
				else: party_ids.append(i))
		box(x,543,330,225,TILE if hot else PANEL,BLUE if i==3 else (MINT if active else EDGE))
		hero(p,x+76,689,2.5)
		label(x+152,558,p.name,22,WHITE,-1,0,true)
		label(x+152,597,S.WEAPONS[p.weapon]+"  ·  "+S.TACTICS[p.tactic],16,FAINT)
		var role="길드 베테랑"
		if i==3 and contract.mentor:
			var alum=s.graduate_by_id(p.id)
			role="선배  ·  "+("베테랑" if alum and S.Career.is_veteran(alum) else "소속 모험가")
		label(x+152,627,role if i==3 else "피로  %d"%p.fatigue,16,BLUE if i==3 else FAINT)
		var chosen=s.active_ids(p) if p.has("decks") else p.skills.map(func(a): return a.id)
		if active:
			for id in chosen:
				var skill=s.skills[id]
				if skill.modules.effects.any(func(effect):return effect[0] in ["stun","delay","silence"]):
					counter_skills.append(p.name+" · "+skill.name)
		for j in 3:
			if chosen.size()>j: icon(s.skills[chosen[j]],x+151+j*32,661,26)
			else: box(x+151+j*32,661,26,26,INK,EDGE)
		icon(s.skills[Loadout.TRAITS[p.passive].icon],x+272,661,26)
		marker(x+260,674,MINT,4)
		line_at(x+20,702,290)
		center(x,719,330,("동행 확정" if i==3 else ("부상 회복 중" if unavailable else ("출전   ·   선택 해제" if active else "수업   ·   출전 선택"))),17,MINT if active else FAINT)
	btn(36,813,238,62,"원장실",func(): home())
	label(312,811,"발견한 무리와 자동 교전합니다. 학생이 모두 쓰러지면 철수합니다.",16,FAINT)
	if contract.rank>=2:
		label(312,845,"강타·저주 차단    /    "+("장착 기술 없음  ·  측면 돌파나 거리 유지로 회피하세요." if not counter_skills else "    /    ".join(counter_skills.slice(0,2))),16,GOLD,695)
	else:
		label(312,845,"근처 무리가 합류할 수 있습니다. 위험한 동료에게는 엄호를 붙여 보세요.",16,GOLD)
	btn(1025,813,379,62,"%d인 파티 출발    >"%(party_ids.size()+1),func():
		if s.depart(offer,party_ids): home(); commit(),1 if party_ids else -1,21)

func rematch_board():
	var r=g.rematch
	header("철수 지점 재도전","길드 의뢰   /   %02d주"%g.week)
	box(36,145,1368,245)
	draw_texture_rect_region(floor_image(r.area),Rect2(38,147,1364,241),Rect2(230,550,1800,318),Color(.34,.4,.5))
	label(68,168,"%s   /   위험 %d   /   %d주까지"%[S.AREAS[r.area],r.rank,r.expires],19,GOLD)
	label(66,216,"%s   ·   %d번 방"%[r.name,r.room+1],32,WHITE,-1,0,true)
	label(68,288,"%d주 차 철수   ·   남은 적 %d명   /   전투 불능   %s"%[r.retreat,r.enemy_left,", ".join(r.fallen)],19,WHITE,1190)
	label(68,334,"적은 처음 상태로 돌아갑니다. 정찰 보고서에서 무리 배치를 확인하세요.",18,BLUE)
	label(39,416,"당시 출전한 대원",22,WHITE,-1,0,true)
	label(688,418,"완수 보수   %d G   +   복귀 후 얻은 전리품"%r.pay,19,GOLD,708,2)
	var team=g.group.filter(func(p): return p.id in r.ids)
	team.append(r.mentor if r.mentor else s.veteran(r.v))
	for i in team.size():
		var p=team[i]
		var x=36+i*346
		var escort=i==team.size()-1
		box(x,473,330,159)
		hero(p,x+73,606,2.55)
		label(x+145,496,p.name,21,BLUE if escort else WHITE,-1,0,true)
		label(x+145,536,S.WEAPONS[p.weapon]+"   /   "+S.TACTICS[p.tactic],17,FAINT)
		label(x+145,575,"동행자" if escort else ("부상 회복 중" if p.injury else "현재 피로 %d"%p.fatigue),17,RED if not escort and p.injury else MINT)
	label(37,663,"훈련한 실력과 현재 장비로 한 번만 재도전합니다. 원정에 한 주가 들며 이전 전리품은 복구되지 않습니다.",19,WHITE)
	label(37,711,"이번에 다시 철수하면 의뢰가 끝납니다. 다른 의뢰에서 철수하면 더 최근의 철수 지점만 남습니다.",17,FAINT)
	btn(36,801,310,67,"길드 의뢰로",func(): go("guild"),0,20)
	btn(986,801,418,67,"원정 재개" if s.can_revisit() else "부상 회복 후 재개",func():
		if s.revisit(): home(); commit(),1 if s.can_revisit() else -1,21)

func route():
	var t=g.trip
	school_header(("재도전   /   " if t.get("returning",false) else "")+t.name+"   /   "+S.AREAS[t.area])
	var floor_tex=floor_image(t.area)
	draw_texture_rect_region(floor_tex,Rect2(35,154,1369,332),Rect2(264,536,1790,434),Color(0.58,0.61,0.64))
	draw_rect(Rect2(35,154,1369,332),Color(0.03,0.055,0.1,0.35))
	var delta=1060.0/(t.rooms.size()-1)
	draw_line(Vector2(190,302),Vector2(1250,302),FAINT,3)
	for i in t.rooms.size():
		var x=190+i*delta
		var tint=GOLD if i==t.room else (MINT if i<t.room else FAINT)
		draw_circle(Vector2(x,302),28,INK)
		draw_arc(Vector2(x,302),28,0,TAU,48,tint,3)
		center(x-27,286,54,i+1,20,tint,true)
		box(x-95,353,190,47,BG,tint)
		center(x-95,362,190,"돌파" if i<t.room else "  /  ".join(t.rooms[i]),17,tint)
	label(37,511,"파티 상태",22,GOLD,-1,0,true)
	for i in s.party().size():
		var p=s.party()[i]
		var x=36+i*346
		box(x,561,330,132)
		hero(p,x+62,672,2.1)
		label(x+123,583,p.name,20,WHITE,-1,0,true)
		label(x+123,619,S.WEAPONS[p.weapon]+"   /   "+S.TACTICS[p.tactic],16,FAINT)
		var hurt=maxi(0,t.wounds.get(p.id,0)-t.rest)
		label(x+123,650,"부상  ·  능력 -%d"%hurt if hurt else "전투 가능",15,RED if hurt else MINT)
	label(36,735,"완수 보상   %d G    /    확보한 전리품   %d G"%[t.pay,t.loot],20,GOLD)
	label(36,786,"야영   /   부상 2 회복 · 다음 전투의 무리 위치와 구성을 정찰합니다.",17,FAINT)
	label(36,823,"정찰 완료  ·  출전 준비에서 정찰 보고서를 확인하세요." if t.get("scouted",false) else "보물과 전리품은 의뢰를 완수해야 지급됩니다.",17,MINT if t.get("scouted",false) else FAINT)
	for i in t.rooms[t.room].size():
		var action=t.rooms[t.room][i]
		btn(767+i*325,768,308 if t.rooms[t.room].size()>1 else 636,76,action+(" 준비" if action in ["전투","우두머리"] else ("   +%d G"%s.treasure() if action=="보물" else "   회복 · 정찰")),func():
			if action in ["야영","보물"]: s.room_action(action); commit()
			else: go("prepare"),1 if i==0 else 3,22)

# Keep simulation results separate from presentation. A replay never rolls
# the dungeon again or applies weekly rewards a second time.
func take_frame():
	var units={}
	for u in battle.units:
		units[u.id]={"pos":u.pos,"hp":u.hp,"dir":u.facing.x,"intent":u.intent,"status":u.status,"shield":u.shield,"target":u.target}
		if u.side==1 and u.preparing.has("point"):
			units[u.id].warning=u.preparing.duplicate()
		if u.side==0:
			for key in ["energy","max_energy","mana","max_mana","ultimate_casts","order_active"]:
				units[u.id][key]=u.get(key,0)
	var packs=[]
	for pack in battle.packs:
		packs.append({"state":pack.state,"pos":pack.center,"dest":pack.destination})
	frames.append({"units":units,"packs":packs})

func start_battle():
	official_setup=s.encounter(exam_honors).duplicate(true)
	exam_honors=false
	rehearsing=false
	_simulate(official_setup)
	official_result={"battle":battle,"frames":frames,"allies":allies,"first_down":first_down}

func start_drill():
	if not official_result or not drill_setup: return
	rehearsing=true
	_simulate(drill_setup)

func restore_official():
	if not official_result: return
	rehearsing=false
	battle=official_result.battle
	frames=official_result.frames
	allies=official_result.allies
	first_down=official_result.first_down
	vfx.configure(battle.events,battle.units,frames,s.skills)
	clipper.hide()
	go("result")

func _simulate(setup):
	mission=setup[2]
	is_exam=setup[5]
	battle=Battle.new()
	battle.setup.callv(setup.duplicate(true))
	frames=[]
	allies=[]
	for u in battle.units:
		if u.side==0: allies.append(u)
	first_down={}
	take_frame()
	while not battle.finished:
		battle.step()
		take_frame()
		if not first_down:
			for ally in allies:
				if ally.hp<=0:
					first_down={"id":ally.id,"name":ally.name,"tick":battle.tick,"pos":ally.pos}
					break
	vfx.configure(battle.events,battle.units,frames,s.skills)
	if is_instance_valid(clipper): clipper.queue_free()
	clipper=Control.new()
	clipper.show_behind_parent=true
	clipper.clip_contents=true
	clipper.position=VIEW.position
	clipper.size=VIEW.size
	clipper.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(clipper)
	arena=Terrain.new()
	clipper.add_child(arena)
	arena.configure(setup[0],mission,battle.blocks,battle.mud,battle.cover)
	actors=Node2D.new()
	arena.add_child(actors)
	actors.draw.connect(paint_units)
	replay()

func replay():
	dragging=false
	go("battle")
	paused=false
	playtime=0.0
	follow=-1
	next_event=0
	cam=frames.front().units[allies.front().id].pos
	clipper.show()
	update_field(0.0)

func review_fall():
	if not first_down: return
	replay()
	playtime=maxi(0,first_down.tick-40)
	# Seeking should not play all the sounds from earlier in the fight.
	while next_event<battle.events.size() and battle.events[next_event].tick<playtime:
		next_event+=1
	follow=-2
	cam=first_down.pos
	paused=true
	update_field(0)

func leave_battle():
	if rehearsing or not official_result: return
	s.resolve_battle(official_result.battle.success,official_result.battle.units,official_result.battle.honors)
	official_result={}
	official_setup=[]
	drill_setup=[]
	clipper.queue_free()
	clipper=null
	frames=[]
	battle=null
	commit()
	home()

func viewport_cam():
	var half=VIEW.size/(2.0*ZOOMS[zoom_index])
	cam=cam.clamp(half,Vector2(2400,1600)-half)
	arena.scale=Vector2.ONE*ZOOMS[zoom_index]
	arena.position=(VIEW.size/2.0-cam*arena.scale).round()
	if shake and visuals.kick>0:
		arena.position+=(Vector2(sin(playtime*9.8),cos(playtime*7.6))*visuals.kick).round()

func update_field(dt):
	if not paused: playtime+=dt*10*speed
	if playtime>=battle.tick+6:
		clipper.hide()
		go("result")
		chime(940 if battle.success else 180)
		return
	var index=mini(int(playtime),battle.tick)
	frame=frames[index]
	var ahead=frames[mini(index+1,battle.tick)]
	positions={}
	var focal=Vector2.ZERO
	var n=0
	for u in battle.units:
		var v=frame.units[u.id]
		var point=v.pos.lerp(ahead.units[u.id].pos,clampf(playtime-index,0,1))
		positions[u.id]=point
		if u.side==0 and v.hp>0:
			focal+=point
			n+=1
			if v.target in frame.units and point.distance_to(frame.units[v.target].pos)<290:
				focal+=frame.units[v.target].pos
				n+=1
	if follow>=0: focal=frame.packs[follow].pos
	elif follow==-1 and n: focal/=n
	if follow!=-2 and n and (not paused or dt==0 or last_follow!=follow):
		cam=cam.lerp(focal,1.0 if dt==0 or paused else 1-exp(-dt*6*sqrt(speed)))
	last_follow=follow
	visuals=vfx.sample(playtime,Rect2(cam-VIEW.size/(2*ZOOMS[zoom_index]),VIEW.size/ZOOMS[zoom_index]))
	while next_event<battle.events.size() and battle.events[next_event].tick<=playtime:
		var e=battle.events[next_event]
		if e.amount>=18 and positions.has(e.to) and positions[e.to].distance_to(cam)<380:
			if e.skill: chime(192+e.amount)
		next_event+=1
	viewport_cam()
	actors.queue_redraw()

func world_text(pos,txt,c,size,width=180):
	var start=pos-Vector2(width*.5,0)
	actors.draw_string_outline(FONT,start,txt,HORIZONTAL_ALIGNMENT_CENTER,width,size,4,Color(BG,c.a))
	actors.draw_string(FONT,start,txt,HORIZONTAL_ALIGNMENT_CENTER,width,size,c)

func paint_units():
	var units=battle.units.duplicate()
	units.sort_custom(func(a,b): return positions[a.id].y<positions[b.id].y)
	var view=Rect2(cam-VIEW.size/(2*arena.scale),VIEW.size/arena.scale)
	var bars=[]
	vfx.floor_pass(actors,visuals.visible,playtime,positions)
	for state in frame.units.values():
		if not state.has("warning"): continue
		var w=state.warning
		var progress=clampf(1.0-(w.until-playtime)/float(w.windup),0,1)
		actors.draw_circle(w.point,w.radius,Color(0.94,0.12,0.04,0.12+progress*.13))
		actors.draw_arc(w.point,w.radius,0,TAU,48,Color("d94b33"),2)
		actors.draw_arc(w.point,w.radius,-PI/2,TAU*progress-PI/2,48,Color("ffe097"),4)
		for i in 4:
			var dir=Vector2.from_angle(PI*i/2)
			actors.draw_line(w.point+dir*5,w.point+dir*13,Color("ffdfbd"),2)
	for u in units:
		var v=frame.units[u.id]
		var pos=positions[u.id]
		if not view.grow(100).has_point(pos): continue
		if v.hp<=0 and not visuals.flashes.has(u.id):
			actors.draw_line(pos-Vector2(5,5),pos+Vector2(5,5),Color("938677"),2)
			actors.draw_line(pos+Vector2(-5,5),pos+Vector2(5,-5),Color("938677"),2)
			continue
		var prev=frames[maxi(0,mini(int(playtime)-1,battle.tick))].units[u.id]
		var moving=prev.pos.distance_to(pos)>0.2
		var col=2+int(playtime*1.15)%4 if moving else int(playtime/4)%2
		var variant=-1
		var flip=v.dir<0
		var lift=0.0
		var opacity=1.0
		if visuals.poses.has(u.id):
			var pose=visuals.poses[u.id]
			col=6+(pose.phase if u.side==0 else int(pose.phase>=3))
			if u.weapon=="sword": variant=pose.variant
			if absf(pose.direction)>4: flip=pose.direction<0
			lift=pose.lift
			opacity=pose.opacity
			if pose.teleport!=null: pos=pose.teleport
		var flash=visuals.flashes.get(u.id,0.0)
		var tint=Color.WHITE.lerp(Color(2.5,1.9,1.6),flash)
		tint.a=opacity
		if v.hp<=0:
			tint.a=flash
			lift=5*(1-flash)
		var c=(BLUE if u.veteran else MINT) if u.side==0 else (GOLD if u.boss else RED)
		actors.draw_set_transform(pos,0,Vector2(1,0.32))
		actors.draw_circle(Vector2.ZERO,19,Color(0,0,0,0.36))
		actors.draw_arc(Vector2.ZERO,19,0,TAU,24,Color(c,0.85),2.2)
		actors.draw_set_transform(Vector2.ZERO)
		if u.side==0:
			hero(u,pos.x,pos.y-lift,1.2,col,flip,actors,variant,tint)
		else:
			var row=SPECIES.find(u.species)+6*int(u.boss)
			actors.draw_set_transform(pos-Vector2(0,lift),0,Vector2(-1 if flip else 1,1))
			actors.draw_texture_rect_region(sheet("monsters"),Rect2(-45,-72,104,80),Rect2(col*104,row*80,104,80),tint)
			actors.draw_set_transform(Vector2.ZERO)
		if v.hp>0: bars.append([u,v,c,pos-Vector2(0,lift)])
	vfx.front_pass(actors,visuals.visible,playtime,positions)
	var occupied=[]
	for bar in bars:
		occupied.append(Rect2(bar[3]-Vector2(14,38),Vector2(28,36)))
	for bar in bars:
		var u=bar[0]
		var v=bar[1]
		var c=bar[2]
		var pos=bar[3]
		var named=u.side==0 or u.boss or u.get("escort",false)
		var offset=pos-Vector2(22,64 if named else 49)
		var original=offset
		var height=25 if named else 9
		for shift in [0,-25,25,-40,40]:
			var left=original+Vector2(shift,0)
			var rect=Rect2(left-Vector2(2,height-7),Vector2(48,height))
			if not occupied.any(func(used): return used.intersects(rect)):
				offset=left
				break
		occupied.append(Rect2(offset-Vector2(2,height-7),Vector2(48,height)))
		if original!=offset:
			actors.draw_line(offset+Vector2(22,7),original+Vector2(22,14),Color(c,.65),1)
		actors.draw_rect(Rect2(offset-Vector2.ONE,Vector2(46,7)),BG)
		actors.draw_rect(Rect2(offset,Vector2(44*v.hp/float(u.max_hp),5)),c)
		if v.shield>0: actors.draw_rect(Rect2(offset,Vector2(mini(44,v.shield),2)),BLUE)
		if named: world_text(offset+Vector2(22,-4),u.name,WHITE,12)
		if v.status:
			var tag=Rect2(pos-Vector2(20,-6),Vector2(40,15))
			if not occupied.any(func(used): return used.intersects(tag)):
				world_text(pos+Vector2(0,17),v.status,GOLD,11)
				occupied.append(tag)
	paint_combat_text(occupied,view)

# Prefer the space just above the target, then try alternating sides.
# Every lane is chosen from this frame alone for repeatable playback.
func _caption_position(pos,width,height,occupied,view,jump):
	for delta in [0,-1,1,-2,2]:
		for level in 4:
			var trial=pos+Vector2(delta*jump,-level*height)
			var rect=Rect2(trial-Vector2(width*.5,height-4),Vector2(width,height))
			if view.encloses(rect) and not occupied.any(func(used): return used.intersects(rect)):
				occupied.append(rect)
				return trial
	return pos

func paint_combat_text(occupied,view):
	for cue in visuals.visible:
		var e=cue.event
		var age=playtime-e.tick
		if e.amount and age>=0 and age<5.6:
			var tint=MINT if e.kind=="heal" else (BLUE if e.kind=="shield" else (RED if cue.player else Color("ffbd86")))
			var sign_val=abs(e.amount) if e.kind in ["heal","shield"] else -abs(e.amount)
			var pop=5*maxf(0,1-age*2)
			var n=cue.lane
			var pos=cue.target+Vector2(22 if n%2==0 else -22,-33-age*4-15*floori(n*.5))
			var size=14+int(pop)+int(cue.ultimate)*3
			pos=_caption_position(pos,36,18,occupied,view,39)
			world_text(pos,"%+d"%sign_val,Color(tint,clampf((5.6-age)*.6,0,1)),size)
		if not cue.lead or cue.basic or age<(-cue.windup if cue.ultimate else -.7) or age>4.5:
			continue
		var name_text=cue.name
		var hue=cue.palette[3]
		if cue.passive:
			if not e.get("passive","") in Loadout.TRAITS: continue
			name_text="◆ "+Loadout.TRAITS[e.passive].name
			hue=MINT
		if not name_text: continue
		if cue.ultimate:
			name_text="◆ "+name_text+" ◆"
			hue=Color("ffdf77")
		var offset=positions[e.from]-Vector2(0,90+maxf(age,0)*2)
		var caption_size=16 if cue.ultimate else 12
		var width=maxf(58,ceilf(FONT.get_string_size(name_text,HORIZONTAL_ALIGNMENT_LEFT,-1,caption_size).x)+6)
		while width>view.size.x-20 and caption_size>10:
			caption_size-=1
			width=ceilf(FONT.get_string_size(name_text,HORIZONTAL_ALIGNMENT_LEFT,-1,caption_size).x)+6
		offset=_caption_position(offset,width,23 if cue.ultimate else 18,occupied,view,minf(width,62))
		var a=clampf((4.5-age)*.75,0,1)
		if cue.ultimate:
			actors.draw_rect(Rect2(offset-Vector2(width*.5+4,17),Vector2(width+8,22)),Color("150e29",.84*a))
			actors.draw_rect(Rect2(offset-Vector2(width*.5,18),Vector2(width,2)),Color(cue.palette[2],a))
		world_text(offset,name_text,Color(hue,a),caption_size,width)

func mini_move():
	follow=-2
	cam=(pointer-MINI.position)/MINI.size*Vector2(2400,1600)

func hud():
	draw_rect(Rect2(0,0,1440,105),BG)
	draw_rect(Rect2(0,105,23,686),BG)
	draw_rect(Rect2(1057,105,383,690),BG)
	draw_rect(Rect2(0,791,1440,109),BG)
	label(26,18,"모의전   /   기록 · 보상 없음" if rehearsing else (("심화 실습" if battle.honors else "분기 실습") if is_exam else g.trip.name+"   /   "+str(g.trip.room+1)+"번 방"),16,GOLD)
	label(25,43,S.AREAS[mission],30,WHITE,-1,0,true)
	var cleared=frame.packs.filter(func(p): return p.state=="cleared").size()
	label(395,37,"무리 제압   %d / %d"%[cleared,frame.packs.size()],21,MINT)
	label(647,37,"경과   %05.1f 초"%(minf(playtime,battle.tick)/10.0),20,FAINT)
	btn(855,28,201,50,"파티 추적" if follow==-1 else "파티로 복귀",func(): follow=-1,2 if follow==-1 else 0)
	btn(1091,28,312,50,"결과 보기    >",func(): playtime=battle.tick+6,3)
	draw_rect(VIEW.grow(1),EDGE,false,2)
	draw_texture_rect(floor_image(mission),MINI,false,Color(0.6,0.66,0.74))
	hotspot(MINI.position.x,MINI.position.y,MINI.size.x,MINI.size.y,mini_move)
	var scale_map=MINI.size/Vector2(2400,1600)
	for p in frame.packs:
		if p.state=="cleared": continue
		var f=MINI.position+p.pos*scale_map
		draw_dashed_line(f,MINI.position+p.dest*scale_map,GOLD,1.4,3)
		draw_arc(f,13,0,TAU,24,RED if p.state=="engage" else GOLD,1.5)
	for u in battle.units:
		if frame.units[u.id].hp<=0: continue
		var f=MINI.position+positions[u.id]*scale_map
		draw_circle(f,4.2,INK)
		draw_circle(f,3.1,RED if u.side else MINT)
	draw_rect(Rect2(MINI.position+(cam-VIEW.size/(2*arena.scale))*scale_map,VIEW.size/arena.scale*scale_map),WHITE,false,1.6)
	draw_rect(MINI.grow(1),EDGE,false,1)
	for i in frame.packs.size():
		var pack=frame.packs[i]
		var x=1091+(i%3)*106
		var y=332+int(i/3.0)*43
		btn(x,y,99,37,"%d  %s"%[i+1,PACK_STATES[pack.state]],func(): follow=i,2 if i==follow else (-1 if pack.state=="cleared" else (3 if pack.state=="engage" else 0)),15)
	label(1091,423,"파티 현황",18,GOLD,-1,0,true)
	label(1231,426,"기력",14,GOLD)
	label(1286,426,"마나",14,BLUE)
	label(1340,426,"궁극기",14,MINT)
	for i in allies.size():
		var u=allies[i]
		var v=frame.units[u.id]
		var y=462+i*80
		box(1091,y,312,74)
		hero(u,1125,y+63,1.25,0)
		label(1163,y+6,u.name,16,BLUE if u.veteran else WHITE)
		label(1275,y+6,"%d / %d"%[v.hp,u.max_hp],15,MINT if v.hp else RED,114,2)
		bar(1163,y+33,220,5,v.hp/float(u.max_hp))
		bar(1163,y+41,107,3,v.energy/float(maxi(1,v.max_energy)),GOLD)
		bar(1276,y+41,107,3,v.mana/float(maxi(1,v.max_mana)),BLUE)
		label(1163,y+47,("지시 · "+Orders.LABELS[u.order] if v.order_active else v.intent+"  "+v.status),14,GOLD if v.order_active else FAINT,169)
		label(1335,y+47,("◆ %d"%v.ultimate_casts) if u.ultimate else "—",14,MINT if u.ultimate else EDGE,48,2)
	btn(24,821,147,56,"재생" if paused else "일시 정지",func(): paused=not paused,2)
	btn(183,821,89,56,"%d배"%speed,func(): speed=1 if speed==8 else speed*2; prefs_save())
	btn(289,821,55,56,"-",func(): zoom_index-=1,0 if zoom_index>0 else -1)
	center(346,835,95,"%d%%"%int(ZOOMS[zoom_index]*100),17,WHITE)
	btn(444,821,55,56,"+",func(): zoom_index+=1,0 if zoom_index<4 else -1)
	label(536,819,"한 손가락으로 이동    /    두 손가락으로 확대 · 축소    /    미니맵으로 이동" if touch_ui else "드래그 · WASD 이동    /    휠 확대    /    F 파티 추적    /    무리 번호로 추적",16,FAINT)
	label(536,848,battle.events[next_event-1].text if next_event else "주변을 정찰하고 있습니다.",17,GOLD,846)

func report():
	var won=battle.success
	school_header(("모의전   /   " if rehearsing else "실전   /   ")+("작전 성공" if won else "작전 실패"))
	btn(851,139,246,65,"기여도 · 전투 분석",func(): go("debrief"),3,19)
	btn(1112,139,292,65,"전술 바꿔 복기",func(): go("retry_plan"),2,19)
	if rehearsing:
		var real=official_result.battle
		var survived=func(team): return team.filter(func(u): return u.hp>0).size()
		label(37,201,"실전 %s  →  모의전 %s    /    생존 %d → %d명    /    처치 %d → %d    /    %.1f → %.1f초"%[
			"승" if real.success else "패","승" if won else "패",survived.call(official_result.allies),survived.call(allies),
			real.metrics.kills,battle.metrics.kills,real.tick*.1,battle.tick*.1],17,GOLD)
	label(37,156,battle.summary,26,MINT if won else RED,-1,0,true)
	var labels=["출전 대원","체력","피해","회복","처치","이동","액티브 사용 횟수","패시브 발동"]
	var columns=[58,261,401,503,606,696,834,1175]
	for i in labels.size(): label(columns[i],246,labels[i],17,FAINT)
	for i in allies.size():
		var u=allies[i]
		var y=284+i*94
		box(36,y,1368,85)
		hero(u,85,y+75,1.55)
		label(137,y+27,u.name,18,GOLD,117)
		var values=["%d / %d"%[u.hp,u.max_hp],u.damage_done,u.healing_done,u.kills,"%d m"%roundi(u.travel/10)]
		for j in 5: label(columns[j+1],y+(16 if u.ultimate else 27),values[j],18)
		for j in u.skills.size():
			var skill=u.skills[j]
			icon(skill,834+j*106,y+(9 if u.ultimate else 23),38)
			label(881+j*106,y+(15 if u.ultimate else 29),"×%d"%u.cast_counts[skill.id],16,WHITE)
		var entry=Loadout.TRAITS[u.passive]
		icon(s.skills[entry.icon],1175,y+(9 if u.ultimate else 23),38)
		label(1225,y+(4 if u.ultimate else 14),entry.name,17,MINT)
		label(1225,y+(27 if u.ultimate else 44),"%d회 발동"%u.triggers,15,FAINT)
		if u.ultimate:
			icon(u.ultimate,261,y+54,23)
			label(295,y+54,"궁극기   %s   ×%d"%[u.ultimate.name,u.ultimate_casts],16,GOLD,380)
			var why=Battle.UltimateReport.explain(u)
			if why:
				label(680,y+54,why[0],16,RED,342)
				label(1026,y+54,why[1],16,BLUE,365)
	var m=battle.metrics
	label(36,698,"최초 접촉 %d회     /     적 지원 %d회     /     측면 기동 %d회     /     엄폐 이동 %d회"%[m.contacts,m.supports,m.flanks,m.cover_moves],19,BLUE)
	if first_down:
		label(36,743,"첫 전투 불능   ·   %s    %.1f초"%[first_down.name,first_down.tick*.1],18,RED)
		btn(476,798,262,66,"쓰러지기 직전 보기",review_fall,3,18)
	var last=not is_exam and g.trip.room==g.trip.rooms.size()-1
	var action="실습 완료" if is_exam else ("원정 완료" if last else "다음 방")
	if not won: action="보충 훈련 후 복귀" if is_exam else "원정 철수"
	if battle.honors and not rehearsing: label(36,805,"심화 수료   ·   명성 +2 추가" if won else "다음 도전은 정규 실습입니다.",18,GOLD)
	elif rehearsing: label(36,805,"모의전은 기록과 보상에 반영되지 않습니다.",17,GOLD)
	elif not is_exam and not won and not g.trip.get("returning",false) and g.week<51:
		label(36,803,"%d주까지 길드에서 한 번 재도전 가능"%s.rematch_deadline(),17,GOLD)
	elif last and won: label(36,805,"전리품 포함  +%d G"%(g.trip.loot+g.trip.pay),23,GOLD)
	btn(758,798,246,66,"다시 보기",replay)
	btn(1024,798,380,66,"실전 결과로 돌아가기" if rehearsing else action,restore_official if rehearsing else leave_battle,1,21)
