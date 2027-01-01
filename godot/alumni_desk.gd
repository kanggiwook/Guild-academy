extends "res://office.gd"

# Keep the list page, filter and selected graduate separate from the pages
# inside a diploma. Alumni remain in the school's newest-first order.
var alumni_filter=0
var book_section=2
var book_page=0
var hire_pending=false
var alumni_return_page=0
var alumni_from_guild=false

func go(where):
	if where=="archive":
		alumni_from_guild=mode=="guild"
		alumni_filter=0
		hire_pending=false
	super.go(where)

func menu_return():
	var last_filter=alumni_filter
	var from_guild=alumni_from_guild
	super.menu_return()
	alumni_from_guild=from_guild
	alumni_filter=last_filter
	page=alumni_return_page

func _alumni_guild():
	if alumni_from_guild:
		# A fresh go("guild") would reset the party and contract selection.
		mode="guild"
		page=0
		reset_magnification()
	else: go("guild")

func _alumni_indices():
	var indices=[]
	for i in g.alumni.size():
		var a=g.alumni[i]
		if alumni_filter==1 and not s.can_escort(a): continue
		if alumni_filter==2 and not S.Career.can_teach(a): continue
		indices.append(i)
	return indices

func _alumni_open(index):
	pick=index
	book_section=2
	book_page=0
	hire_pending=false
	mode="alumnus"

func _cohort(a):
	var year=a.get("yearbook",{}).get("year",0)
	if not year and a.p.id.begins_with("s"): year=a.p.id.substr(1).get_slice("_",0).to_int()
	return "%d기"%year if year else "이전 기수"

func _alumni_area(c):
	return "아카데미" if c.region<0 else S.AREAS.values()[c.region]

func _alumni_row(index,y):
	var a=g.alumni[index]
	var p=a.p
	var c=a.career
	var selected=g.get("escort_id","")==p.id
	var hot=hotspot(36,y,1368,64,func(): _alumni_open(index))
	box(36,y,1368,64,TILE if hot else PANEL,MINT if selected else GOLD if hot else EDGE)
	hero(p,80,y+56,1.15)
	label(135,y+19,_cohort(a),17,FAINT,77)
	label(213,y+17,p.name,20,GOLD,146,0,true)
	label(365,y+18,S.PATHS.get(a.path,"자유 모험가"),18,WHITE)
	label(518,y+18,"%s  %.1f"%[S.WEAPONS[p.weapon],p.levels[p.weapon]],18,BLUE,135)
	label(655,y+18,"%s  ·  %s"%[_alumni_area(c),c.activity],17,WHITE,383)
	var status="베테랑" if c.veteran else "경력 %d주"%c.weeks
	if a.path=="hero" and not c.veteran: status="동행 가능"
	if a.path=="teacher": status=S.WEAPONS[c.specialty]+" 교관"
	if selected: status="동행 지정"
	if p.injury: status="회복 %d주"%p.injury
	label(1044,y+18,status,18,RED if p.injury else MINT if s.can_escort(a) else FAINT,165,1)
	label(1235,y+18,"상세 기록",18,BLUE)
	glyph("chevron",1364,y+32,23,BLUE)

func _alumni_regions():
	for i in 4:
		var x=36+i*346
		var area=S.AREAS.keys()[i]
		box(x,132,330,130)
		draw_texture_rect_region(floor_image(area),Rect2(x+2,134,326,75),Rect2(536,679,780,180),Color(.54,.61,.68))
		label(x+17,156,S.AREAS[area],22,WHITE,151,0,true)
		box(x+178,152,135,41,INK,EDGE)
		for j in 5: marker(x+198+j*24,173,RED if g.world[i]>j else EDGE,7)
		label(x+17,222,"위험도 %d"%g.world[i],17,RED if g.world[i]>3 else FAINT)
		label(x+123,222,"교역 %d"%g.trade[i],17,WHITE)
		label(x+232,222,"신뢰 %d"%g.trust[i],17,BLUE)

func archive():
	school_header("세계와 졸업생")
	_alumni_regions()
	for i in 2:
		btn(36+i*210,281,198,61,["졸업생 명부","운영 일지"][i],func(): archive_tab=i; page=0,2 if archive_tab==i else 0,20)
	var log_open=archive_tab==1
	var items=g.log if log_open else _alumni_indices()
	if not log_open:
		for i in 3:
			btn(493+i*173,281,161,61,["전체","동행 가능","교관 후보"][i],func(): alumni_filter=i; page=0,2 if alumni_filter==i else 0,19)
		label(1030,299,"%d명"%items.size(),19,FAINT)
	label(1120,299,"독립 아카데미" if g.quota>=4 else "왕립 우선 계약   %d / 4"%g.quota,19,GOLD,280,2)
	var count=maxi(1,ceili(items.size()/6.0))
	page=clampi(page,0,count-1)
	if items.is_empty():
		glyph("crest",720,487,81,BLUE)
		var message="아직 기록된 소식이 없습니다." if log_open else "첫 기수가 졸업하면 이곳에서 근황을 확인할 수 있습니다."
		if g.alumni and not log_open:
			message="현재 동행 가능한 졸업생이 없습니다." if alumni_filter==1 else "현재 교관으로 초빙할 수 있는 졸업생이 없습니다."
		center(36,557,1368,message,23,WHITE)
		if not log_open:
			var rule="소속 모험가는 바로 동행할 수 있습니다. 다른 길드 출신은 경력 %d주와 임무·동행 %d승이 필요합니다."%[S.Career.VETERAN_WEEKS,S.Career.VETERAN_WINS]
			if alumni_filter==2: rule="독립 후 경력 %d주 이상의 건강한 베테랑을 초빙하세요. 외부 길드 계약은 먼저 끝나야 합니다."%S.Career.TEACH_WEEKS
			center(36,606,1368,rule,19,FAINT)
	for i in mini(6,items.size()-page*6):
		var item=items[page*6+i]
		var y=363+i*70
		if log_open:
			box(36,y,1368,64)
			label(60,y+17,item,18,WHITE,1313)
		else: _alumni_row(item,y)
	btn(36,807,84,66,"‹",func(): page-=1,0 if page>0 else -1,26)
	center(120,823,151,"%d  /  %d"%[page+1,count],20,FAINT)
	btn(271,807,84,66,"›",func(): page+=1,0 if page<count-1 else -1,26)
	if not log_open and g.get("escort_id",""):
		var index=g.alumni.find_custom(func(a): return g.escort_id==a.p.id)
		if index>=0:
			var p=g.alumni[index].p
			btn(392,807,415,66,"동행 지정   ·   "+p.name+("  (회복 중)" if p.injury else ""),func(): _alumni_open(index),2,19)
	if g.group and g.week%13!=0 and g.week<53: btn(933,807,223,66,"길드 의뢰",_alumni_guild,3,20)
	btn(1169,807,235,66,"원장실",func(): home(),0,20)

func _alumni_navigation(a):
	btn(36,794,193,76,"명부로",func(): mode="archive",0,20)
	for i in 4:
		var section=[2,1,3,0][i]
		var enabled=section!=0 or a.get("yearbook",{}).size()>0
		btn(242+i*227,794,214,76,["현재 활동","계약과 활동 이력","업적과 후배","졸업 기록" if enabled else "졸업 기록 없음"][i],
			func(): book_section=section; book_page=0,2 if book_section==section else 0 if enabled else -1,19)
	btn(1150,794,254,76,"개인 전투 기록",func():
		alumni_return_page=page
		past_member=a.p
		history_page=0
		go("records"),3,20)

func _alumni_profile(a):
	var p=a.p
	var c=a.career
	box(36,139,395,627)
	var area=floor_image(S.AREAS.keys()[c.region]) if c.region>=0 else BACK
	draw_texture_rect_region(area,Rect2(38,141,391,203),Rect2(532,210,782,406),Color(.59,.67,.74))
	hero(p,213,323,3.15)
	box(52,155,113,40,INK,EDGE)
	center(52,162,113,_cohort(a)+" 졸업",17,WHITE)
	if c.veteran:
		box(299,155,115,40,INK,GOLD)
		center(299,162,115,"베테랑",18,GOLD,true)
	center(36,358,395,p.name,29,GOLD,true)
	center(36,405,395,S.PATHS.get(a.path,"자유 모험가")+"   ·   "+S.TACTICS[p.tactic],18,WHITE)
	line_at(60,455,347)
	label(61,472,"최근 활동",18,FAINT)
	label(172,472,_alumni_area(c),18,BLUE,234,2)
	label(61,510,c.activity,22,WHITE,345,0,true)
	label(61,557,"경력 %d주  ·  임무 %d회  ·  성공 %d회"%[c.weeks,c.missions,c.wins],18,WHITE,348)
	label(61,595,"부상 %d회"%c.injuries,18,FAINT)
	label(187,595,"회복까지 %d주"%p.injury if p.injury else "건강함",18,RED if p.injury else MINT,219,2)
	line_at(60,641,347)
	label(61,661,"후배와 원정   %d회    ·    성공 %d회"%[c.escorts,c.escort_wins],18,WHITE)
	label(61,708,"지도한 후배   %d명"%c.pupils.size(),18,MINT)
	label(262,708,"업적 %d개"%c.achievements.size(),18,GOLD,145,2)

func _alumni_growth(a):
	var p=a.p
	var c=a.career
	var old=a.get("yearbook",{}).get("stats",{})
	box(453,139,951,345)
	glyph("stats",492,179,26,MINT)
	label(519,159,"현재 능력치",22,WHITE,-1,0,true)
	var change="졸업 후" if old else "기록 시작 후"
	label(713,162,"%s    숙련도 +%.1f    ·    능력치 +%d"%[change,c.level_gain,c.stat_gain],18,MINT,663,2)
	for i in S.STATS.size():
		var key=S.STATS[i]
		var x=482+(i%4)*229
		var y=213+int(i/4.0)*47
		var n=p.stats[key]
		var delta=n-old.get(key,n)
		label(x,y,key,18,FAINT)
		label(x+75,y,n,18,WHITE,42,2,true)
		if delta>0: label(x+126,y,"+%d"%delta,18,MINT,60,2)
		bar(x,y+31,187,4,n/20.0,BLUE if delta<=0 else MINT)
	line_at(481,417,894)
	label(481,435,"%s 숙련도   %.1f"%[S.WEAPONS[p.weapon],p.levels[p.weapon]],19,GOLD)
	label(754,435,"마력   %.1f"%p.mana,19,BLUE)
	label(946,435,"습득 기술   %d개"%p.known.size(),19,WHITE)
	var active=s.active_ids(p)
	for i in 3:
		if i<active.size(): icon(s.skills[active[i]],1190+i*47,430,36)
		else: box(1190+i*47,430,36,36,INK,EDGE)
	marker(1329,448,MINT,4)
	icon(s.skills[Loadout.TRAITS[p.passive].icon],1340,430,36)
	_alumni_actions(a)

func _alumni_actions(a):
	var c=a.career
	var escort=g.get("escort_id","")==a.p.id
	var teacher=a.path=="teacher"
	var healthy=a.p.injury==0
	var eligible=s.can_escort(a)
	var weapon=S.WEAPONS[c.specialty]
	box(453,502,951,264)
	label(482,524,"후배 원정 동행",21,WHITE,-1,0,true)
	if teacher: label(687,527,"교내 활동 %d회"%c.lessons,18,BLUE)
	elif eligible: label(687,527,"모든 길드 의뢰에 적용",18,BLUE)
	var hint="실전 훈련 효율   ·   %s +10%%   /   다른 무기 +5%%"%weapon
	if teacher: hint="교관은 교내 수업을 맡아 원정에 동행하지 않습니다."
	elif not healthy: hint="부상 회복까지 %d주 남았습니다."%a.p.injury
	elif not eligible: hint="베테랑 조건   ·   경력 %d주 이상, 임무와 동행 합계 %d승 이상"%[S.Career.VETERAN_WEEKS,S.Career.VETERAN_WINS]
	label(483,572,hint,18,MINT if eligible else FAINT,596)
	var action="동행 해제" if escort else "동행 지정"
	btn(1092,531,283,71,action,func():
		if s.select_escort(a):
			if alumni_from_guild: _alumni_guild()
			if commit(): info("의뢰별 기본 동행자로 돌아갑니다." if escort else a.p.name+" 선배를 모든 길드 의뢰의 동행자로 지정했습니다."),2 if escort else 1 if eligible else -1,20)
	line_at(481,631,895)
	label(482,653,weapon+" 전담 교관",21,WHITE,-1,0,true)
	if a.until>0: label(687,656,"외부 계약 만료까지 %d주"%(a.until-(g.year-1)*52-g.week+1),18,BLUE)
	if teacher: hint="전공 수업 효율 +%d%%   ·   같은 무기는 가장 높은 효과만 적용"%roundi(S.Career.bonus(a)*100)
	elif g.quota<4: hint="왕립 길드 우선 계약 4명을 채워 독립하면 초빙할 수 있습니다."
	elif a.until>0: hint="외부 길드와의 계약이 끝난 뒤 초빙할 수 있습니다."
	elif not c.veteran or c.weeks<S.Career.TEACH_WEEKS: hint="경력 %d주 이상인 베테랑을 초빙할 수 있습니다."%S.Career.TEACH_WEEKS
	elif not healthy: hint="부상에서 회복한 뒤 초빙할 수 있습니다."
	elif g.gold<S.Career.HIRE_COST: hint="초빙 비용이 %d G 부족합니다."%(S.Career.HIRE_COST-g.gold)
	else: hint="후배들의 %s 훈련을 지도합니다. 부임하면 동행은 종료됩니다."%weapon
	label(483,701,hint,18,MINT if s.can_hire(a) or teacher else FAINT,597)
	btn(1092,660,283,71,"재직 중" if teacher else "교관 초빙   %d G"%S.Career.HIRE_COST,func(): hire_pending=true,3 if s.can_hire(a) else -1,20)

func _confirm_hire(a):
	buttons.clear()
	draw_rect(Rect2(0,0,1440,900),Color(.01,.02,.06,.82))
	box(332,223,776,454,PANEL,GOLD)
	var cost=S.Career.HIRE_COST
	glyph("crest",399,293,53,GOLD)
	label(454,271,a.p.name+"   /   "+S.WEAPONS[a.career.specialty]+" 전담 교관 초빙",26,WHITE,-1,0,true)
	label(388,352,"후배 훈련 효율 +4% (합산 최대 20%)   ·   전공 수업 추가 +8%",19,MINT)
	label(388,395,"같은 무기는 전공 효과가 가장 높은 교관 한 명이 지도합니다.",18,FAINT)
	var loss="부임 후에는 원정에 동행할 수 없습니다."
	if s.escort_on_rematch(a): loss="부임 후 원정 동행 및 진행 중인 재도전 기회가 종료됩니다."
	if a.path=="hero": loss+="  4주당 8 G 수입도 종료됩니다."
	label(388,438,loss,18,RED)
	label(388,481,"초빙 비용   %d G     /     자금   %d G  →  %d G"%[cost,g.gold,g.gold-cost],20,GOLD)
	btn(388,552,321,72,"취소",func(): hire_pending=false,0,21)
	btn(731,552,321,72,"초빙 확정",func():
		if not hire_pending: return
		hire_pending=false
		if s.hire_teacher(a):
			if commit(): info(a.p.name+" 교관이 부임했습니다."),1 if s.can_hire(a) else -1,21)

func _alumni_deeds(c):
	box(453,139,951,320)
	glyph("crown",493,180,27,GOLD)
	label(522,160,"졸업 후 업적",22,WHITE,-1,0,true)
	if not c.achievements: label(484,238,"아직 기록된 업적이 없습니다.",19,FAINT)
	for i in c.achievements.size():
		var x=492+(i%3)*298
		var y=221+int(i/3.0)*56
		marker(x,y+15,GOLD,6)
		label(x+17,y,c.achievements[i],18,WHITE,263)
	box(453,477,951,289)
	glyph("student",492,522,25,MINT)
	label(521,503,"함께 훈련한 후배    %d명"%c.pupils.size(),21,WHITE,-1,0,true)
	var ids=c.pupils.keys()
	ids.reverse()
	if not ids: label(484,582,"원정에 동행하거나 전공 수업을 지도한 후배가 여기에 기록됩니다.",19,FAINT)
	var count=maxi(1,ceili(ids.size()/12.0))
	btn(1115,492,72,61,"‹",func(): book_page-=1,0 if book_page>0 else -1,24)
	center(1187,508,116,"%d / %d"%[book_page+1,count],18,FAINT)
	btn(1303,492,72,61,"›",func(): book_page+=1,0 if book_page+1<count else -1,24)
	for i in mini(12,ids.size()-book_page*12):
		var id=ids[i+book_page*12]
		var x=482+(i%4)*224
		var y=577+int(i/4.0)*58
		label(x,y,"%d기"%id.substr(1).get_slice("_",0).to_int(),18,BLUE,78)
		label(x+78,y,c.pupils[id],18,WHITE,135)
