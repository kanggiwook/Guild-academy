extends "res://office.gd"

const Battle = preload("res://battle.gd")
const Terrain = preload("res://terrain.gd")
const VIEW = Rect2(24,106,1032,684)
const MINI = Rect2(1091,109,312,208)
const PACK_STATES = {"patrol":"순찰","engage":"교전","support":"지원","return":"복귀","cleared":"제압"}
const SPECIES = ["wolf","orc","slime","bat","shaman","golem"]
const ZOOMS = [0.82,1.15,1.6,2.0,2.6]
var floors = {}

func floor_image(area):
	if not floors.has(area): floors[area]=load("res://art/terrain/"+area+".png")
	return floors[area]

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
var casting = {}
var is_exam = false
var impact = 0.0
var next_event = 0

func guild():
	school_header("길드 의뢰")
	label(36,140,"원정에 참가하는 학생들은 이번 주 수업 대신 실전 경험을 얻습니다. 아카데미에 남는 학생은 예정된 수업을 받습니다.",18,FAINT)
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
		label(x+18,404,("선택한 의뢰" if i==offer else "의뢰 선택"),17,MINT if i==offer else FAINT)
		if offer==i: marker(x+413,420,MINT,8)
	var contract=g.offers[offer]
	label(36,494,"출전 학생    %d / 3"%party_ids.size(),21,GOLD,-1,0,true)
	label(1074,495,"길드 동행자",19,BLUE)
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
		label(x+152,627,"베테랑" if i==3 else "피로  %d"%p.fatigue,16,BLUE if i==3 else FAINT)
		var chosen=s.active_ids(p) if p.has("decks") else p.skills.map(func(a): return a.id)
		for j in 3:
			if chosen.size()>j: icon(s.skills[chosen[j]],x+151+j*32,661,26)
			else: box(x+151+j*32,661,26,26,INK,EDGE)
		icon(s.skills[Loadout.TRAITS[p.passive].icon],x+272,661,26)
		marker(x+260,674,MINT,4)
		line_at(x+20,702,290)
		center(x,719,330,("동행 확정" if i==3 else ("부상 회복 중" if unavailable else ("출전   ·   선택 해제" if active else "수업   ·   출전 선택"))),17,MINT if active else FAINT)
	btn(36,813,238,62,"원장실",func(): home())
	label(315,831,"발견한 무리와 자동 교전합니다. 학생이 모두 쓰러지면 철수합니다.",17,FAINT)
	btn(1025,813,379,62,"%d인 파티 출발    >"%(party_ids.size()+1),func():
		if s.depart(offer,party_ids): home(); commit(),1 if party_ids else -1,21)

func route():
	var t=g.trip
	school_header(t.name+"   /   "+S.AREAS[t.area])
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
	label(36,788,"야영은 쓰러졌던 대원의 부상을 회복합니다. 보물과 전리품은 완수 후 지급됩니다.",16,FAINT,684)
	for i in t.rooms[t.room].size():
		var action=t.rooms[t.room][i]
		btn(767+i*325,768,308 if t.rooms[t.room].size()>1 else 636,76,action+(" 진입" if action in ["전투","우두머리"] else " 선택"),func():
			if action in ["야영","보물"]: s.room_action(action); commit()
			else: go("start_battle"),1 if i==0 else 3,22)

# Keep simulation results separate from presentation. A replay never rolls
# the dungeon again or applies weekly rewards a second time.
func take_frame():
	var units={}
	for u in battle.units:
		units[u.id]={"pos":u.pos,"hp":u.hp,"dir":u.facing.x,"intent":u.intent,"status":u.status,"shield":u.shield,"target":u.target}
	var packs=[]
	for pack in battle.packs:
		packs.append({"state":pack.state,"pos":pack.center,"dest":pack.destination})
	frames.append({"units":units,"packs":packs})

func start_battle():
	var setup=s.encounter()
	mission=setup[2]
	is_exam=setup[5]
	battle=Battle.new()
	battle.setup.callv(setup)
	frames=[]
	allies=[]
	casting={}
	for u in battle.units:
		casting[u.id]=[]
		if u.side==0: allies.append(u)
	take_frame()
	while not battle.finished:
		battle.step()
		take_frame()
	for e in battle.events:
		if e.from in casting and e.kind!="passive" and e.skill!="trait": casting[e.from].append(e)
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

func leave_battle():
	s.resolve_battle(battle.success,battle.units)
	clipper.queue_free()
	frames=[]
	battle=null
	commit()
	home()

func viewport_cam():
	var half=VIEW.size/(2.0*ZOOMS[zoom_index])
	cam=cam.clamp(half,Vector2(2400,1600)-half)
	arena.scale=Vector2.ONE*ZOOMS[zoom_index]
	arena.position=(VIEW.size/2.0-cam*arena.scale).round()
	if impact>0 and shake: arena.position+=Vector2(sin(clock*98),cos(clock*76))*impact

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
	if follow!=-2 and n:
		cam=cam.lerp(focal,1.0 if dt==0 else 1-exp(-dt*6*sqrt(speed)))
	impact=maxf(0.0,impact-dt*28)
	while next_event<battle.events.size() and battle.events[next_event].tick<=playtime:
		var e=battle.events[next_event]
		if e.amount>=18 and positions.has(e.to) and positions[e.to].distance_to(cam)<380:
			impact=3.5
			if e.skill: chime(192+e.amount)
		next_event+=1
	viewport_cam()
	actors.queue_redraw()

func world_text(pos,txt,c,size):
	var start=pos-Vector2(90,0)
	actors.draw_string_outline(FONT,start,txt,HORIZONTAL_ALIGNMENT_CENTER,180,size,4,Color(BG,c.a))
	actors.draw_string(FONT,start,txt,HORIZONTAL_ALIGNMENT_CENTER,180,size,c)

func paint_units():
	var units=battle.units.duplicate()
	units.sort_custom(func(a,b): return positions[a.id].y<positions[b.id].y)
	for u in units:
		var v=frame.units[u.id]
		var pos=positions[u.id]
		if v.hp<=0:
			actors.draw_line(pos-Vector2(5,5),pos+Vector2(5,5),Color("938677"),2)
			actors.draw_line(pos+Vector2(-5,5),pos+Vector2(5,-5),Color("938677"),2)
			continue
		if not Rect2(cam-VIEW.size/(2*arena.scale),VIEW.size/arena.scale).grow(100).has_point(pos): continue
		var prev=frames[maxi(0,mini(int(playtime)-1,battle.tick))].units[u.id]
		var moving=prev.pos.distance_to(pos)>0.2
		var col=2+int(playtime*1.15)%4 if moving else int(playtime/4)%2
		var variant=-1
		for e in casting[u.id]:
			if e.tick>playtime+3: break
			if e.tick<playtime-2.9 or e.kind=="heal": continue
			var phase=clampi(int(playtime-e.tick+3),0,5)
			if u.side==0:
				col=6+phase
				if u.weapon=="sword":
					var fx=s.skills[e.skill].fx if s.skills.has(e.skill) else ""
					variant=0 if fx in ["thrust","rush"] else (1 if fx=="execute" else (2 if fx=="cleave" or not fx else -1))
			else: col=6+int(phase>=3)
			break
		var tint=Color(1.6,1.25,1.15) if v.hp<prev.hp else Color.WHITE
		var c=(BLUE if u.veteran else MINT) if u.side==0 else (GOLD if u.boss else RED)
		var flip=v.dir<0
		actors.draw_set_transform(pos,0,Vector2(1,0.32))
		actors.draw_circle(Vector2.ZERO,19,Color(0,0,0,0.36))
		actors.draw_arc(Vector2.ZERO,19,0,TAU,24,Color(c,0.85),2.2)
		actors.draw_set_transform(Vector2.ZERO)
		if u.side==0:
			hero(u,pos.x,pos.y,1.2,col,flip,actors,variant,tint)
		else:
			var row=SPECIES.find(u.species)+6*int(u.boss)
			actors.draw_set_transform(pos,0,Vector2(-1 if flip else 1,1))
			actors.draw_texture_rect_region(sheet("monsters"),Rect2(-45,-72,104,80),Rect2(col*104,row*80,104,80),tint)
			actors.draw_set_transform(Vector2.ZERO)
		var offset=pos-Vector2(22,67 if u.boss or u.side==0 else 51)
		actors.draw_rect(Rect2(offset-Vector2.ONE,Vector2(46,7)),BG)
		actors.draw_rect(Rect2(offset,Vector2(44*v.hp/float(u.max_hp),5)),c)
		if v.shield>0: actors.draw_rect(Rect2(offset,Vector2(mini(44,v.shield),2)),BLUE)
		if u.side==0 or u.boss: world_text(offset+Vector2(22,-4),u.name,WHITE,12)
		if v.status: world_text(pos+Vector2(0,17),v.status,GOLD,11)
	for i in range(maxi(0,next_event-30),mini(battle.events.size(),next_event+12)):
		var e=battle.events[i]
		var age=playtime-e.tick
		if age< -2 or age>6 or not positions.has(e.from) or not positions.has(e.to): continue
		var origin=positions[e.from]-Vector2(0,28)
		var dest=positions[e.to]-Vector2(0,26)
		if e.kind=="passive":
			if age>=0 and (i==0 or battle.events[i-1].tick!=e.tick or battle.events[i-1].get("passive")!=e.passive):
				world_text(origin+Vector2(0,-82-age*2),"◆ "+Loadout.TRAITS[e.passive].name,MINT,13)
				actors.draw_arc(dest,17+age*3,-PI,PI,28,Color(MINT,1-age/6.0),1.6)
			continue
		var tint=Color(s.skills[e.skill].hue) if e.skill in s.skills else (MINT if e.kind=="heal" else GOLD)
		if age<0 and origin.distance_to(dest)>90:
			var point=origin.lerp(dest,1+age/2)
			actors.draw_line(point,point+point.direction_to(origin)*27,tint,3)
			actors.draw_circle(point,3,WHITE)
		if age<0: continue
		if age<3:
			var a=origin.angle_to_point(dest)
			var radius=13+age*6
			actors.draw_arc(dest,radius,a+1.4,a+4.6,12,Color(tint,1-age/3),3)
			for j in 6:
				var ray=Vector2.from_angle(j*TAU/6+e.tick)
				actors.draw_line(dest+ray*radius*0.45,dest+ray*radius,tint,1.7)
		if e.amount:
			var txt=("%+d"%(-e.amount)) if e.kind!="shield" else "+%d"%e.amount
			world_text(dest+Vector2(16,-9-age*5),txt,Color(tint,clampf(1.5-age/4.0,0,1)),15)
		if e.skill in s.skills and age<5 and (i==0 or battle.events[i-1].tick!=e.tick or battle.events[i-1].from!=e.from):
			world_text(origin+Vector2(0,-62-age*2),s.skills[e.skill].name,tint,13)

func mini_move():
	follow=-2
	cam=(pointer-MINI.position)/MINI.size*Vector2(2400,1600)

func hud():
	draw_rect(Rect2(0,0,1440,105),BG)
	draw_rect(Rect2(0,105,23,686),BG)
	draw_rect(Rect2(1057,105,383,690),BG)
	draw_rect(Rect2(0,791,1440,109),BG)
	label(26,18,"분기 실습" if is_exam else g.trip.name+"   /   "+str(g.trip.room+1)+"번 방",16,GOLD)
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
	for i in allies.size():
		var u=allies[i]
		var v=frame.units[u.id]
		var y=462+i*80
		box(1091,y,312,74)
		hero(u,1125,y+63,1.25,0)
		label(1163,y+6,u.name,16,BLUE if u.veteran else WHITE)
		label(1275,y+6,"%d / %d"%[v.hp,u.max_hp],15,MINT if v.hp else RED,114,2)
		bar(1163,y+33,220,5,v.hp/float(u.max_hp))
		label(1163,y+43,v.intent+"  "+v.status,14,FAINT,220)
	btn(24,821,147,56,"재생" if paused else "일시 정지",func(): paused=not paused,2)
	btn(183,821,89,56,"%d배"%speed,func(): speed=1 if speed==8 else speed*2; prefs_save())
	btn(289,821,55,56,"-",func(): zoom_index-=1,0 if zoom_index>0 else -1)
	center(346,835,95,"%d%%"%int(ZOOMS[zoom_index]*100),17,WHITE)
	btn(444,821,55,56,"+",func(): zoom_index+=1,0 if zoom_index<4 else -1)
	label(536,819,"드래그 · WASD 이동    /    휠 확대    /    F 파티 추적    /    무리 번호로 추적",16,FAINT)
	label(536,848,battle.events[next_event-1].text if next_event else "주변을 정찰하고 있습니다.",17,GOLD,846)

func report():
	var won=battle.success
	school_header("작전 성공" if won else "작전 실패")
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
		for j in 5: label(columns[j+1],y+27,values[j],18)
		for j in u.skills.size():
			var skill=u.skills[j]
			icon(skill,834+j*106,y+23,38)
			label(881+j*106,y+29,"×%d"%u.cast_counts[skill.id],16,WHITE)
		var entry=Loadout.TRAITS[u.passive]
		icon(s.skills[entry.icon],1175,y+23,38)
		label(1225,y+14,entry.name,17,MINT)
		label(1225,y+44,"%d회 발동"%u.triggers,15,FAINT)
	var m=battle.metrics
	label(36,698,"최초 접촉 %d회     /     적 지원 %d회     /     측면 기동 %d회     /     엄폐 이동 %d회"%[m.contacts,m.supports,m.flanks,m.cover_moves],19,BLUE)
	var last=not is_exam and g.trip.room==g.trip.rooms.size()-1
	var action="실습 완료" if is_exam else ("원정 완료" if last else "다음 방")
	if not won: action="보충 훈련 후 복귀" if is_exam else "원정 철수"
	if last and won: label(36,805,"전리품 포함  +%d G"%(g.trip.loot+g.trip.pay),23,GOLD)
	btn(758,798,246,66,"다시 보기",replay)
	btn(1024,798,380,66,action,leave_battle,1,21)
