extends "res://field.gd"

# The planner only edits a copy. A drill can never write a student's deck,
# advance a room, or replace the simulation used for settlement.
var plan_setup=[]
var plan_index=0
var plan_view=0
var plan_slot=0
var plan_retry=false
var scout=null

func begin_plan(retry):
	exam_honors=false
	plan_retry=retry
	plan_index=0
	plan_slot=0
	if retry:
		plan_setup=(drill_setup if rehearsing else official_setup).duplicate(true)
	else:
		plan_setup=s.encounter().duplicate(true)
	scout=null
	if retry or g.trip.get("scouted",false):
		scout=Battle.new()
		scout.setup.callv(plan_setup.duplicate(true))
	plan_view=2 if scout and not retry else 0
	go("planning")

func cancel_plan():
	exam_honors=false
	plan_setup=[]
	scout=null
	if plan_retry: go("result")
	else: home()

func _student(member):
	for p in g.group:
		if p.id==member.id: return p
	return {}

func choose_honors(enabled):
	if not plan_setup or plan_retry or not plan_setup[5] or not s.can_honors(): return
	exam_honors=enabled
	# Keep staged equipment and formation intact while switching modes.
	plan_setup.resize(6)
	if enabled: plan_setup.append(true)

func _exam_options():
	var available=s.can_honors()
	label(729,134,S.AREAS[plan_setup[2]]+"   ·   분기 실습",18,WHITE)
	label(729,168,"심화 성공   ·   명성 +2와 졸업 기록" if available else "첫 도전 종료   ·   정규 재실습",17,GOLD)
	btn(1092,138,146,62,"정규",func(): choose_honors(false),0 if exam_honors else 2,20)
	btn(1251,138,152,62,"심화",func(): choose_honors(true),-1 if not available else 2 if exam_honors else 0,20)

func confirm_plan():
	if not plan_setup: return
	if plan_retry:
		drill_setup=plan_setup
		go("start_drill")
	else:
		for member in plan_setup[1]:
			if member.veteran:
				g.trip.escort_slot=member.slot
				g.trip.escort_order=member.order
				g.trip.escort_tactic=member.tactic
			else:
				var p=_student(member)
				p.slot=member.slot
				p.order=member.order
				p.tactic=member.tactic
				p.decks[p.weapon]=Loadout.sanitise(p,s.skills,p.weapon,member.skills.map(func(a):return a.id))
		commit()
		go("start_battle")
	scout=null
	plan_setup=[]

func _positions():
	var slots=Orders.formation(plan_setup[1])
	return slots if slots else [1,3,7,5].slice(0,plan_setup[1].size())

func place_member(number):
	var slots=_positions()
	var other=slots.find(number)
	if other>=0: slots[other]=slots[plan_index]
	slots[plan_index]=number
	for i in slots.size(): plan_setup[1][i].slot=slots[i]

func planning():
	var team=plan_setup[1]
	var current=team[plan_index]
	var where="분기 실습" if plan_setup[5] else "%s   /   %d번 방"%[g.trip.name,g.trip.room+1]
	header("모의전 준비" if plan_retry else "출전 준비",where+"   /   위험 %d"%plan_setup[3])
	for i in 3:
		btn(36+226*i,139,212,61,["배치 · 지시","액티브 편성","정찰 보고서" if scout else "지역 정보"][i],func(): plan_view=i; page=0,2 if plan_view==i else 0,19)
	var optional=plan_setup[5] and plan_setup[3]>=2 and not plan_retry
	if optional:
		_exam_options()
	elif plan_retry:
		var replay="심화 실습" if plan_setup.size()>6 and plan_setup[6] else "동일 전장"
		label(729,152,replay+"   /   보상과 성장 기록 없음",20,GOLD,668,2,true)
	else:
		var caption=S.AREAS[plan_setup[2]]+("   ·   우두머리" if plan_setup[4] else "")+("   ·   정찰 완료" if scout else "")
		label(729,152,caption,20,GOLD,668,2,true)
	if plan_view==2:
		_recon()
	else:
		for i in team.size():
			var member=team[i]
			var y=224+i*141
			var hot=hotspot(36,y,342,129,func(): plan_index=i; plan_slot=0; page=0)
			box(36,y,342,129,TILE if hot or plan_index==i else PANEL,MINT if plan_index==i else EDGE)
			hero(member,93,y+112,2.25)
			label(152,y+12,member.name,21,BLUE if member.veteran else WHITE,138,0,true)
			label(278,y+15,S.WEAPONS[member.weapon],17,FAINT,77,2)
			label(152,y+52,S.TACTICS[member.tactic]+"   /   "+Orders.LABELS[member.order],16,MINT if member.order!="auto" else FAINT)
			for k in member.skills.size(): icon(member.skills[k],152+35*k,y+85,26)
			if member.veteran: label(275,y+85,"동행자",16,BLUE,80,2)
		if plan_view==0: _formation_panel(current)
		else: _skill_panel(current)
	btn(36,804,254,69,"결과로 돌아가기" if plan_retry else "취소",cancel_plan,0,20)
	if optional and s.can_honors():
		var k=plan_setup[3]-2
		label(313,801,"심화    ·    적 체력 +%d%%   /   공격 +%d   /   증원 부대와 우두머리 호위 주술사"%[Battle.HONORS_HEALTH[k],Battle.HONORS_DAMAGE[k]],17,GOLD,726)
		label(313,837,"우두머리 체력 50%에 호위가 보호막 시전   /   첫 도전만 가능, 실패 후 정규 재도전",16,FAINT,726)
	else:
		label(315,823,"모의전 변경 사항은 학생에게 저장되지 않습니다." if plan_retry else "출전하면 학생별 배치와 지시, 액티브 편성을 기억합니다.",18,FAINT)
	var start="모의전 시작" if plan_retry else "심화 실습 시작" if exam_honors else "정규 실습 시작" if optional else "전투 시작"
	btn(1045,804,359,69,start,confirm_plan,1,22)

func _formation_panel(current):
	box(396,224,510,552)
	label(421,243,"탐색 대형",22,WHITE,-1,0,true)
	btn(722,240,163,49,"자동 배치",func():
		for m in plan_setup[1]: m.slot=-1,0,17)
	var slots=_positions()
	for i in 3:
		center(418+i*157,303,149,["후열","중열","전열   >"][i],16,FAINT)
	for i in 9:
		var x=418+(i%3)*157
		var y=339+int(i/3.0)*121
		var j=slots.find(i)
		var hot=hotspot(x,y,149,113,func(): place_member(i))
		var selected=j==plan_index
		box(x,y,149,113,Color("193e41") if selected else (TILE if hot else INK),MINT if selected else EDGE)
		if j<0:
			center(x,y+37,149,"+",24,FAINT)
		else:
			var m=plan_setup[1][j]
			hero(m,x+74,y+81,1.58)
			center(x,y+82,149,m.name,16,MINT if selected else WHITE)
	center(408,712,486,"왼쪽에서 대원을 고른 뒤 이동할 칸을 누르세요.",16,FAINT)
	center(408,740,486,"빈칸으로 이동하거나 두 대원의 자리를 바꿉니다.",15,FAINT)
	box(924,224,480,552)
	label(949,244,current.name+"   /   기본 전술",20,WHITE,-1,0,true)
	for i in 4:
		var key=S.TACTICS.keys()[i]
		btn(949+i%2*220,292+int(i/2.0)*63,210,55,S.TACTICS[key],func(): current.tactic=key,2 if key==current.tactic else 0,18)
	label(949,429,"조건부 지시",20,GOLD,-1,0,true)
	for i in Orders.LABELS.size():
		var key=Orders.LABELS.keys()[i]
		btn(949+i%2*220,475+int(i/2.0)*62,210,54,Orders.LABELS[key],func(): current.order=key,2 if key==current.order else 0,18)
	paragraph(950,677,Orders.DESCRIPTIONS[current.order],427,18,WHITE,28)

func change_skill(member,id):
	var p=_student(member)
	if not p or not Loadout.valid(p,s.skills,id,p.weapon): return
	var ids=member.skills.map(func(a):return a.id)
	var old=ids.find(id)
	var index=mini(plan_slot,ids.size())
	if old>=0 and index==ids.size(): return
	if old>=0: ids[old]=ids[index]
	if index==ids.size(): ids.append(id)
	else: ids[index]=id
	member.skills=Loadout.sanitise(p,s.skills,p.weapon,ids).map(func(k): return S.Affinity.adapt(p,s.skills[k]))

func _skill_panel(current):
	box(396,224,1008,552)
	label(424,246,"액티브  ·  발동 순서",21,WHITE,-1,0,true)
	label(830,248,"동행자는 기술을 직접 선택합니다." if current.veteran else "교체할 칸을 고른 뒤 배운 기술을 누르세요.",17,FAINT,542,2)
	for i in 3:
		var x=424+i*321
		if not current.veteran:
			hotspot(x,302,305,88,func(): plan_slot=i)
		box(x,302,305,88,TILE,MINT if i==plan_slot and not current.veteran else EDGE)
		label(x+15,329,i+1,19,FAINT)
		if i>=current.skills.size(): center(x,332,305,"빈칸",17,FAINT)
		else:
			var a=current.skills[i]
			icon(a,x+53,325,40)
			label(x+108,312,a.name,17,WHITE,190)
			var details=S.Modules.describe(a)
			label(x+108,342,details.condition,14,FAINT,190)
			label(x+108,362,details.target,14,BLUE,190)
	if current.veteran: return
	var p=_student(current)
	var learned=p.known.filter(func(id):return Loadout.valid(p,s.skills,id,current.weapon))
	label(424,415,"장착 가능한 기술   %d"%learned.size(),18,GOLD)
	for i in 6:
		if page*6+i>=learned.size(): break
		var id=learned[page*6+i]
		var a=s.skills[id]
		var x=424+i%2*480
		var y=458+int(i/2.0)*76
		var equipped=current.skills.any(func(item):return item.id==id)
		var hot=hotspot(x,y,465,67,func(): change_skill(current,id))
		box(x,y,465,67,TILE if hot else INK,EDGE)
		icon(a,x+18,y+13,40)
		label(x+77,y+5,a.name,17,WHITE,250)
		var details=S.Modules.describe(a)
		label(x+77,y+34,details.condition+"  /  "+details.target,14,FAINT,379)
		label(x+324,y+6,"장착 중" if equipped else "교체",16,MINT if equipped else BLUE,119,2)
	if learned.size()>6: pages(424,699,433,ceili(learned.size()/6.0))
	btn(1109,695,262,57,"선택한 칸 비우기",func(): current.skills.remove_at(plan_slot),0 if plan_slot<current.skills.size() else -1,17)

func _recon():
	var area=plan_setup[2]
	var rect=Rect2(58,276,672,448)
	box(36,224,716,552)
	label(58,237,S.AREAS[area]+"   /   "+("최초 배치" if scout else "지역 지도"),18,WHITE)
	draw_texture_rect(floor_image(area),rect,false,Color(.65,.71,.78))
	var k=rect.size/Battle.SIZE
	box(770,224,634,552)
	if not scout:
		label(799,253,"이 지역에 출몰하는 적",21,GOLD,-1,0,true)
		for i in 4:
			var id=Battle.BIOMES[area][i]
			label(801,331+65*i,Battle.MONSTERS[id][0],19,WHITE)
			label(1158,331+65*i,"원거리" if Battle.MONSTERS[id][3]>100 else "근거리",18,FAINT)
		if exam_honors:
			paragraph(798,607,"첫 교전부터 증원이 옵니다. 적의 호위를 먼저 쓰러뜨리거나 기절시키면 우두머리의 최대 체력 35%에 달하는 보호막을 막을 수 있습니다.",555,18,GOLD,30)
		else: paragraph(798,607,"야영하면 다음 전투의 적 구성과 각 무리의 출발 위치를 확인할 수 있습니다." if not plan_setup[5] else "분기 실습은 정찰 없이 시작합니다. 실습 후 모의전에서 적의 배치를 확인하세요.",555,18,BLUE,30)
		center(55,734,680,"미정찰   /   실제 적과 장애물은 전투에서 확인하세요.",16,FAINT)
		return
	for r in scout.blocks: draw_rect(Rect2(rect.position+r.position*k,r.size*k),Color("273540"))
	var origin=rect.position+scout.units[0].pos*k
	draw_circle(origin,16,MINT)
	center(origin.x-27,origin.y-12,54,"아",16,INK,true)
	label(798,246,"순찰 무리  %d   /   적  %d명"%[scout.packs.size(),scout.units.size()-plan_setup[1].size()],20,GOLD,-1,0,true)
	var casters=0
	for pack in scout.packs:
		var pt=rect.position+pack.home*k
		draw_circle(pt,18,INK)
		draw_arc(pt,17,0,TAU,36,RED if pack.boss else GOLD,2)
		center(pt.x-19,pt.y-13,38,pack.id+1,18,WHITE,true)
		var counts={}
		for mob in pack.members:
			if mob.species=="shaman": casters+=1
			var kind=Battle.MONSTERS[mob.species][0]
			counts[kind]=counts.get(kind,0)+1
		var names=[]
		for kind in counts: names.append(kind+(" ×%d"%counts[kind] if counts[kind]>1 else ""))
		var y=305+pack.id*70
		label(799,y,"%d"%[pack.id+1],19,RED if pack.boss else GOLD)
		label(839,y,"  ·  ".join(names),16,WHITE,547)
		line_at(798,y+44,570)
	center(56,734,675,"아군 출발 지점   /   숫자는 무리 번호   /   붉은 테두리는 우두머리",16,FAINT)
	paragraph(800,681,"주술사 %d명  ·  시전 견제 지시로 주문을 끊어 보세요."%casters if casters else "순찰 중 무리가 합류할 수 있습니다. 전열 수비와 동료 엄호로 후열을 지켜 보세요.",560,18,BLUE,28)

func fall_window():
	var window={"shield":0,"hits":0,"damage":0,"healed":0,"sources":{},"last":""}
	if not first_down: return window
	var names={}
	for u in battle.units: names[u.id]=u.name
	for e in battle.events:
		if e.tick<=first_down.tick-40 or e.tick>first_down.tick or e.to!=first_down.id: continue
		if e.kind=="shield": window.shield+=e.amount
		if e.kind=="heal": window.healed+=absi(e.amount)
		if e.kind!="attack" or e.amount<=0: continue
		window.hits+=1
		window.damage+=e.amount
		window.sources[e.from]=window.sources.get(e.from,0)+e.amount
		window.last=names.get(e.from,"환경")
	return window

func debrief():
	header("전투 분석",("모의전" if rehearsing else "실전")+"   /   "+S.AREAS[mission])
	var columns=[57,270,480,646,749,851,966,1073,1172,1271]
	var titles=["출전 대원","지시","첫 발동","받은 피해","막은 피해","대신 방어","구조","차단","제어","회복"]
	for j in titles.size(): label(columns[j],144,titles[j],17,FAINT)
	for i in allies.size():
		var u=allies[i]
		var y=187+i*83
		box(36,y,1368,76)
		hero(u,86,y+66,1.35)
		label(136,y+23,u.name,18,BLUE if u.veteran else WHITE)
		label(270,y+23,Orders.LABELS[u.order]+("   ×%d"%u.order_count if u.order_count else ""),17,GOLD if u.order_count else FAINT)
		var f=u.feats
		var values=["%.1f초"%(u.order_tick*.1) if u.order_tick>=0 else "—",f.taken,f.blocked,f.guards,f.rescues,f.interrupts,f.controls,u.healing_done]
		for j in values.size(): label(columns[j+2],y+23,values[j],18,WHITE if j<2 else (MINT if values[j] else FAINT))
	var alive=battle.units.filter(func(u):return u.side==1 and u.hp>0)
	var hp=0
	for enemy in alive: hp+=enemy.hp
	box(36,540,764,226)
	box(818,540,586,226)
	label(846,562,"다음 전술 실험",20,GOLD,-1,0,true)
	var tip="같은 전장에서 대형과 지시를 하나씩 바꿔 생존 인원과 소요 시간을 비교하세요."
	if first_down:
		var window=fall_window()
		label(62,562,"첫 전투 불능   /   %s   ·   %.1f초"%[first_down.name,first_down.tick*.1],21,RED,-1,0,true)
		label(62,617,"직전 %.1f초   ·   피해 %d회  /  %d    ·    회복 %d    ·    보호막 +%d"%[minf(4,first_down.tick*.1),window.hits,window.damage,window.healed,window.shield],18,WHITE)
		label(62,661,"공격자 %d명    /    마지막 타격   %s"%[window.sources.size(),window.last if window.last else "지속 효과"],17,FAINT)
		if window.sources.size()>1: tip="여러 적이 %s에게 피해를 줬습니다. 후열에 배치하고 전열 동료에게 엄호를 맡겨 보세요."%first_down.name
		elif not window.healed: tip="쓰러지기 직전 회복이 없었습니다. %s에게 후열 이탈을 지시하거나 치유 기술을 편성해 보세요."%first_down.name
		else: tip="회복을 받았지만 쓰러졌습니다. %s의 위치를 바꾸고 다른 대원에게 동료 엄호를 지시해 보세요."%first_down.name
		btn(370,804,290,66,"쓰러지기 직전 보기",review_fall,3,18)
	else:
		label(62,562,"전원 생존   ·   %.1f초"%(battle.tick*.1),21,MINT,-1,0,true)
		label(62,621,"측면 기동 %d회   ·   엄폐 이동 %d회   ·   적 지원 %d회"%[battle.metrics.flanks,battle.metrics.cover_moves,battle.metrics.supports],18,WHITE)
	if alive.size() in [1,2] and not battle.success:
		tip="적 %d명에게 체력 %d이 남았습니다. 공격 담당에게 약적 집중을 지시해 적의 수를 먼저 줄여 보세요."%[alive.size(),hp]
	label(62,713,"적 잔여   %d명    /    남은 체력 합계   %d"%[alive.size(),hp],17,BLUE)
	paragraph(846,622,tip,511,19,WHITE,32)
	btn(36,804,273,66,"결과로 돌아가기",func(): go("result"),0,19)
	btn(1045,804,359,66,"전술 바꿔 복기",func(): go("retry_plan"),1,20)
