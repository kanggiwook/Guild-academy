extends "res://workshop.gd"

var floors = {}

func floor_image(area):
	if not floors.has(area): floors[area]=load("res://art/terrain/"+area+".png")
	return floors[area]

const LINKS=[
	["office","원장실"],["student","학생 관리"],["schedule","주간 수업"],["guild","길드 의뢰"],["building","시설 관리"],
	["stats","성장 분석"],["research","고유기 연구"],["alumni","세계와 졸업생"],["log","활동 기록"],["counsel","학생 상담"],["weekly","주간 보고"],["settings","환경 설정"]]
const GRAPH=[MINT,BLUE,Color("c49cff")]
const RADAR=["근력","민첩","지구력","정밀","방어","집중"]
const SHORTCUTS=["weapon","body","drill","control","spirit","rest"]
const BADGES=["sword","arm","map","wand","gem","moon"]
var drawer=false

func navigate(key):
	drawer=false
	match key:
		"stats": go("analysis")
		"alumni","log":
			archive_tab=int(key=="log")
			go("archive")
		"schedule":
			var selected_week=lesson
			go("student")
			lesson=selected_week
		"building": go("buildings")
		"settings":
			settings_return="office"
			go("settings")
		"guild":
			if g.week%13==0: info("이번 주는 분기 실습입니다. 세 학생의 출전 준비를 확인하세요.")
			else: go("guild")
		_: go(key)

func new_skills():
	var count=0
	for p in g.group:
		if p.get("studies",[]) and p.studies.back().week==g.week-1:
			count+=p.studies.back().learned.size()
	return count

func waiting_list():
	return g.group.filter(func(p): return S.Advising.pending(p)).size()

func next_week():
	if g.week%13==0:
		go("prepare")
		return
	s.advance()
	home()
	commit()
	if s.notes: info("   /   ".join(s.notes).left(64))

func season():
	return ["봄","여름","가을","겨울"][int((g.week-1)/13.0)]

func office():
	draw_rect(Rect2(0,0,1440,900),BG)
	if touch_ui:
		mobile_office()
		return
	draw_rect(Rect2(0,0,223,900),Color("131d29"))
	draw_line(Vector2(222,0),Vector2(222,900),EDGE)
	glyph("crest",53,43,40,MINT)
	label(81,28,"길드 아카데미",20,WHITE,-1,0,true)
	line_at(16,86,190)
	label(32,118,"학원 운영",15,FAINT)
	label(32,442,"분석 · 기록",15,FAINT)
	for i in LINKS.size():
		var y=818 if i==11 else (154+i*52 if i<5 else 480+(i-5)*52)
		var key=LINKS[i][0]
		var hot=hotspot(14,y,194,52,func(): navigate(key))
		var active=i==0
		var tint=MINT if active else (WHITE if hot else Color("c0d0e1"))
		if hot or active: box(14,y,194,52,Color("183b3a") if active else TILE,Color.TRANSPARENT)
		glyph("mail" if key=="weekly" else ("student" if key=="counsel" else key),41,y+26,19,tint)
		label(67,y+13,LINKS[i][1],17,tint,-1,0,active)
		if key=="counsel" and waiting_list(): center(157,y+12,45,waiting_list(),18,GOLD,true)
		if key=="guild" and g.get("rematch",{}) and g.week%13: draw_circle(Vector2(190,y+26),5,GOLD)
		if key=="weekly" and new_skills(): center(157,y+12,45,new_skills(),18,GOLD,true)
		if key=="research" and spark_ids():
			draw_circle(Vector2(190,y+26),4,GOLD)
	line_at(15,804,192)
	draw_rect(Rect2(223,0,1217,87),Color("17202b"))
	line_at(223,86,1217)
	label(254,25,"원장실",25,WHITE,-1,0,true)
	glyph("calendar",378,43,20)
	label(401,31,"제%d기    %s 학기"%[g.year,season()],17,FAINT)
	label(532,31,"%02d / 52주"%g.week,17,WHITE,-1,0,true)
	glyph("crown",1008,43,20,GOLD)
	label(1027,31,"명성  %d"%g.renown,17)
	glyph("coin",1124,43,19,GOLD)
	label(1141,31,"%d G"%g.gold,17,WHITE,87)
	advance_action(1240,18,169,51)
	label(254,109,"학생 현황",25,WHITE,-1,0,true)
	var exam_week=ceili(g.week/13.0)*13
	glyph("flag",1082,127,18)
	label(1100,114,"%d주 분기 실습    ·    %s"%[exam_week,S.AREAS.values()[int(exam_week/13.0)-1]],17,FAINT)
	label(1310,114,"이번 주" if g.week==exam_week else "%d주 남음"%(exam_week-g.week),17,MINT,98,2,true)
	roster_table()
	contract_card()
	student_card(g.group[who])
	course_panel(g.group[who])
	var hot=hotspot(254,830,1154,56,func(): navigate("weekly" if g.week>1 else "log"))
	box(254,830,1154,56,TILE if hot else PANEL)
	glyph("mail",285,858,20)
	label(305,846,"최근 소식",16,MINT,-1,0,true)
	label(392,846,g.log.front(),16,FAINT,859)
	label(1256,846,"주간 보고" if g.week>1 else "전체 기록",16,MINT)
	glyph("arrow",1380,858,17,MINT)

func advance_action(x,y,w,h):
	var hot=hotspot(x,y,w,h,next_week)
	box(x,y,w,h,MINT.lightened(.12) if hot else MINT,Color.TRANSPARENT)
	var sz=25 if touch_ui else 17
	center(x,y+(h-sz)*.5-4,w-29,"실습 출전" if g.week%13==0 else "이번 주 진행",sz,INK,true)
	glyph("arrow",x+w-31,y+h*.5,sz+2,INK)

func current_class(p,k):
	if (k+1)%13==0: return "분기 실습"
	return "부상 휴식" if k==g.week-1 and p.injury else course_name(p.plan[k])

func roster_table():
	box(254,168,821,238,TILE)
	var cols=[269,415,517,593,663,792,926]
	for i in cols.size():
		label(cols[i],179,["학생","무기","숙련도","사기","피로","이번 주 수업","최근 성장"][i],15,FAINT)
	for j in 3:
		var y=208+j*65
		var pupil=g.group[j]
		var hot=hotspot(255,y,817,65,func(): who=j)
		draw_rect(Rect2(255,y,818,65),Color("1c3839") if j==who else (TILE if hot else PANEL))
		line_at(255,y,818)
		if j==who: draw_rect(Rect2(255,y,3,65),MINT)
		hero(pupil,298,y+55,1.16)
		if pupil.research.get("stage")=="spark": draw_circle(Vector2(330,y+18),5,GOLD)
		label(341,y+19,pupil.name,17,WHITE,73,0,true)
		glyph(weapon_icon(pupil.weapon),424,y+32,18,WHITE)
		label(442,y+19,S.WEAPONS[pupil.weapon],16,WHITE)
		label(517,y+19,"%.1f"%pupil.levels[pupil.weapon],17,WHITE,-1,0,true)
		label(594,y+19,pupil.mood,17,MINT if pupil.mood>=60 else GOLD)
		bar(663,y+30,49,5,pupil.fatigue*.01,BLUE if pupil.fatigue<40 else (GOLD if pupil.fatigue<75 else RED))
		label(720,y+19,pupil.fatigue,16,WHITE)
		label(792,y+19,current_class(pupil,g.week-1),16,RED if pupil.injury else WHITE)
		plot(pupil,926,y+20,78,23,GRAPH[j],9)
		var inspect=hotspot(1024,y,49,65,func(): who=j; go("student"))
		glyph("chevron",1047,y+32,16,MINT if inspect else WHITE)

func plot(p,x,y,w,h,tint,limit=53,bounds=[]):
	var samples=p.trend.slice(maxi(0,p.trend.size()-limit)).map(func(t): return t[p.weapon])
	if samples.size()<2:
		draw_dashed_line(Vector2(x,y+h*.5),Vector2(x+w,y+h*.5),EDGE,1.5,5)
		draw_circle(Vector2(x,y+h*.5),3,tint)
		return
	var low=samples.min() if not bounds else bounds[0]
	var span=maxf(0.1,(samples.max() if not bounds else bounds[1])-low)
	var points=PackedVector2Array()
	var flat=not bounds and samples.max()==low
	for i in samples.size():
		var fraction=.5 if flat else (samples[i]-low)/span
		points.append(Vector2(x+w*float(i)/(samples.size()-1),y+h*(1-fraction)))
	var area=points.duplicate()
	area.append(Vector2(x+w,y+h+5))
	area.append(Vector2(x,y+h+5))
	draw_colored_polygon(area,Color(tint,.09))
	draw_polyline(points,tint,2.2,true)
	for point in points: draw_circle(point,2.6,tint,true,-1,true)

func contract_card():
	var exam=g.week%13==0
	var t=g.offers[0]
	var area=S.AREAS.keys()[int(g.week/13.0)-1] if exam else g.get("rematch",t).area
	var hot=hotspot(1093,168,315,238,func():
		if exam: go("student")
		else: navigate("guild"))
	box(1093,168,315,238,PANEL,MINT if hot else EDGE)
	draw_texture_rect_region(floor_image(area),Rect2(1095,170,311,233),Rect2(800,0,700,524),Color(1.15,1.15,1.15))
	for j in 48:
		draw_rect(Rect2(1095,170+5*j,311,5),Color(.035,.073,.12,clampf((j-5)*.031,0,.94)))
	var extra=g.get("rematch",{})
	var caption="재도전 가능   ·   %d주까지"%extra.expires if extra else "길드 의뢰    /    위험 등급 %d"%t.rank
	label(1115,268,"분기 실습   /   전원 출전" if exam else caption,15,GOLD if extra and not exam else WHITE)
	label(1115,302,"실습 준비" if exam else (extra.name if extra else t.name),22,WHITE,268,0,true)
	label(1115,352,S.AREAS[area],17,WHITE,-1,0,true)
	box(1273,343,115,41,Color("ffffff22"),Color("ffffff6b"))
	label(1284,352,"학생 관리" if exam else "의뢰 보기",15,WHITE)
	glyph("arrow",1368,364,16,WHITE)

func weapon_icon(weapon):
	return {"bow":"bow","staff":"wand","shield":"research"}.get(weapon,"sword")

func radar(p,origin,radius):
	var values=PackedVector2Array()
	var vertices=PackedVector2Array()
	for i in 6:
		var direction=Vector2.from_angle(-PI/2+i*TAU/6)
		vertices.append(direction*radius)
		var key=RADAR[i]
		values.append(origin+direction*radius*p.stats[key]/20.0)
		draw_line(origin,origin+direction*radius,EDGE,1,true)
		var at=origin+direction*Vector2(radius+48,radius+21)
		center(at.x-50,at.y-11,100,"%s %d"%[key,p.stats[key]],15,FAINT)
	for ring in 4:
		var corners=PackedVector2Array()
		for pt in vertices: corners.append(origin+pt*(ring+1)*.25)
		corners.append(corners[0])
		draw_polyline(corners,EDGE,1,true)
	draw_colored_polygon(values,Color(MINT,.16))
	values.append(values[0])
	draw_polyline(values,MINT,1.5,true)
	for point in values: draw_circle(point,3.7,MINT,true,-1,true)

func student_card(p):
	box(254,426,518,384)
	var hot=hotspot(255,427,516,260,func(): go("student"))
	label(277,448,p.name,21,WHITE,108,0,true)
	label(383,454,p.origin,15,FAINT,245)
	label(665,452,"상세 정보",15,MINT if hot else FAINT)
	glyph("arrow",739,463,16)
	hero(p,370,644,3.23)
	glyph(weapon_icon(p.weapon),317,663,18,WHITE)
	label(335,651,"%s    %.1f"%[S.WEAPONS[p.weapon],p.levels[p.weapon]],17)
	label(434,651,p.apt[p.weapon] if p.seen[p.weapon]>=5 else ("유망" if p.seen[p.weapon]>=2 and p.apt[p.weapon] in ["S","A"] else "?"),16,MINT)
	radar(p,Vector2(604,586),78)
	hotspot(258,688,510,58,func(): go("skills"))
	for i in 4:
		var x=276+121*i
		var deck=p.decks[p.weapon]
		var passive=Loadout.TRAITS[p.passive]
		if i==3 or i<deck.size():
			var a=s.skills[passive.icon if i==3 else deck[i]]
			icon(a,x,703,29)
			label(x+35,707,passive.name if i==3 else a.name,14,MINT if i==3 else WHITE,85)
		else:
			box(x,703,29,29,INK,EDGE)
			center(x,704,29,"+",16,FAINT)
			label(x+35,707,"빈 슬롯",14,FAINT)
	line_at(277,749,472)
	hotspot(258,750,248,58,func(): go("student"))
	label(277,764,"출전 전술",15,FAINT)
	label(362,764,S.TACTICS[p.tactic],15,MINT,-1,0,true)
	hotspot(512,750,259,58,func(): go("skills"))
	label(626,764,"기술과 특성",15,FAINT)
	glyph("arrow",739,776,16)

func course_panel(p):
	box(790,426,618,384)
	label(814,448,"주간 수업",21,WHITE,-1,0,true)
	var hot=hotspot(1160,428,244,60,func(): navigate("schedule"))
	label(1240,454,"전체 시간표",15,MINT if hot else FAINT,119,2)
	glyph("chevron",1374,465,16)
	var start=mini(g.week-1,47)
	for i in 5:
		var k=start+i
		var x=814+116*i
		var selected=k==lesson
		var exam=(k+1)%13==0
		var enabled=not exam and k>=g.week-1 and int(k/13.0)==int((g.week-1)/13.0)
		var over=enabled and hotspot(x,494,106,76,func(): lesson=k)
		var tint=GOLD if exam else (MINT if selected or over else FAINT)
		box(x,494,106,76,Color("193c39") if selected else INK,Color.TRANSPARENT)
		draw_rect(Rect2(x+2,494,102,3),tint if exam or selected or over else Color("40546a"))
		label(x+10,507,"%02d주"%(k+1),15,tint)
		label(x+10,535,current_class(p,k),15,tint if selected or exam else WHITE,91,0,true)
	if g.week%13==0:
		label(814,606,"분기 실습   ·   전 무리 토벌",21,GOLD)
		label(814,657,"학생 세 명이 함께 출전합니다. 무기와 기술을 점검하세요.",17,FAINT)
		btn(814,709,277,62,"출전 전술",func(): go("student"))
		btn(1101,709,279,62,"기술과 특성",func(): go("skills"),2)
		return
	label(814,588,"%d주 수업 변경"%(lesson+1),17,WHITE,-1,0,true)
	label(1116,590,"%s    ·    %s 숙련도  %.1f"%[p.name,S.WEAPONS[p.weapon],p.levels[p.weapon]],15,FAINT,267,2)
	lesson_options(p,814,626,184,39,3)
	line_at(814,731,568)
	var course=p.plan[lesson]
	label(814,748,course_name(course),15,FAINT)
	label(814,770,lesson_effect(course),15,WHITE)
	plot(p,1036,756,187,27,MINT,12)
	label(1229,757,S.WEAPONS[p.weapon]+" 숙련도",15,MINT,152,2,true)

func lesson_effect(course):
	if course=="rest": return "피로 회복 · 사기 상승"
	if course=="trial": return "미확인 무기 적성 탐색"
	var attrs=S.LESSONS[course]
	return "%s · %s 성장"%[S.STATS[attrs.front()],S.STATS[attrs.back()]]

func lesson_options(p,x,y,w,h,columns):
	for i in SHORTCUTS.size():
		var k=p.weapon if i==0 else SHORTCUTS[i]
		var xx=x+(w+9)*(i%columns)
		var yy=y+(h+9)*int(i/float(columns))
		var selected=p.plan[lesson]==k
		var hot=hotspot(xx,yy,w,h,func(): p.plan[lesson]=k; commit())
		box(xx,yy,w,h,Color("21443e") if selected else (TILE if hot else PANEL),MINT if selected else Color("41576e"))
		var tint=MINT if selected else WHITE
		glyph(weapon_icon(k) if i==0 else BADGES[i],xx+w*.21,yy+h*.5,22 if touch_ui else 16,tint)
		center(xx+25,yy+h*.5-(17 if touch_ui else 11),w-25,course_name(k),23 if touch_ui else 15,tint)

# The phone layout reserves the whole first row for switching students.
# Less frequent destinations stay in a large two-column drawer.
func mobile_office():
	var pupil=g.group[who]
	var exam=g.week%13==0
	draw_rect(Rect2(0,0,1440,105),PANEL)
	var hot=hotspot(15,7,188,89,func(): drawer=true)
	box(21,14,174,76,TILE if hot else PANEL,EDGE)
	glyph("menu",60,52,30,MINT)
	label(92,32,"메뉴",27,WHITE,-1,0,true)
	label(228,31,"원장실",29,WHITE,-1,0,true)
	glyph("calendar",408,51,28)
	label(442,33,"%d기  %s   %02d / 52주"%[g.year,season(),g.week],25)
	glyph("crown",810,52,28,GOLD)
	label(844,33,str(g.renown),25)
	glyph("coin",966,52,28,GOLD)
	label(1002,33,"%d G"%g.gold,25)
	advance_action(1157,12,258,81)
	for i in 3:
		var p=g.group[i]
		var x=24+i*469
		var active=who==i
		hotspot(x,125,453,138,func(): who=i)
		box(x,125,453,138,Color("1a3c39") if active else PANEL,MINT if active else EDGE)
		hero(p,x+67,239,2.12)
		label(x+145,149,p.name,27,WHITE,174,0,true)
		label(x+294,151,"%s %.1f"%[S.WEAPONS[p.weapon],p.levels[p.weapon]],23,MINT)
		if p.research.get("stage")=="spark":
			label(x+145,204,"연구 제안",21,GOLD)
		else: label(x+145,204,"피로 %d"%p.fatigue,21,GOLD if p.fatigue>65 else FAINT)
		label(x+264,204,current_class(p,g.week-1),21,WHITE)
	box(24,284,533,471)
	label(51,310,pupil.name,29,WHITE,-1,0,true)
	label(230,317,pupil.origin,20,FAINT,300,2)
	hero(pupil,145,554,3.7)
	radar(pupil,Vector2(397,475),77)
	btn(46,606,236,116,"학생 관리",func(): go("student"),0,26)
	btn(298,606,236,116,"기술과 특성",func(): go("skills"),0,26)
	box(577,284,839,471)
	label(610,310,"이번 주 수업",28,WHITE,-1,0,true)
	btn(1152,303,238,75,"전체 시간표",func(): navigate("schedule"),3,23)
	if not exam:
		label(610,366,lesson_effect(pupil.plan[g.week-1]),21,FAINT)
		lesson_options(pupil,609,429,252,105,3)
		var left=13-g.week%13
		label(613,682,"분기 실습까지 %d주"%left,23,MINT)
		label(870,682,"사기 %d    ·    출전 전술   %s"%[pupil.mood,S.TACTICS[pupil.tactic]],22,FAINT,510,2)
	else:
		label(610,447,"분기 실습  ·  "+S.AREAS.values()[int(g.week/13.0)-1],30,GOLD)
		label(610,526,"학생 세 명만으로 모든 무리를 토벌하세요.",24)
		label(610,614,"보충 훈련  %d회"%g.attempt,23,MINT)
	btn(24,781,315,94,"연구 제안 확인" if pupil.research.get("stage")=="spark" else ("고유기 진화" if pupil.get("growth",{}).get("pending",[]) else "고유기 연구"),func(): go("research"),0,25)
	btn(355,781,315,94,"주간 보고"+("   ·   %d"%new_skills() if new_skills() else ""),func(): go("weekly"),2 if new_skills() else 0,25)
	btn(686,781,315,94,"학생 상담"+("   ·   %d"%waiting_list() if waiting_list() else ""),func(): navigate("counsel"),2 if waiting_list() else 0,25)
	btn(1017,781,399,94,"출전 전술" if exam else "길드 의뢰",func(): navigate("student" if exam else "guild"),2,26)
	if drawer:
		buttons.clear()
		draw_rect(Rect2(0,0,1440,900),Color("040910ce"))
		hotspot(0,0,1440,900,func(): drawer=false)
		box(37,35,975,830,INK)
		glyph("crest",105,104,59,MINT)
		label(156,80,"길드 아카데미",33,WHITE,-1,0,true)
		glyph("close",941,103,38,WHITE)
		for i in LINKS.size():
			var x=77+i%2*459
			var y=166+int(i/2.0)*113
			var key=LINKS[i][0]
			hotspot(x,y,430,102,func(): navigate(key))
			box(x,y,430,102,TILE if i==0 else PANEL,EDGE)
			glyph("mail" if key=="weekly" else ("student" if key=="counsel" else key),x+55,y+51,31,MINT)
			label(x+105,y+31,LINKS[i][1],27,WHITE)

func analysis():
	var points=[]
	for student in g.group:
		for row in student.trend: points.append(row[student.weapon])
	var bounds=[floorf(points.min()),ceilf(points.max())+1]
	header("성장 분석","주무기 숙련도   /   공통 눈금  %d ~ %d"%bounds)
	for i in 3:
		var p=g.group[i]
		var x=32+464*i
		hotspot(x,148,444,618,func(): who=i)
		box(x,148,444,618,PANEL,GRAPH[i] if i==who else EDGE)
		hero(p,x+74,277,2.3)
		label(x+149,183,p.name,26,WHITE,-1,0,true)
		label(x+149,232,"%s   ·   %s"%[S.WEAPONS[p.weapon],S.TACTICS[p.tactic]],18,FAINT)
		line_at(x+24,303,396)
		label(x+25,330,"%.1f"%p.levels[p.weapon],34,GRAPH[i],-1,0,true)
		var change=p.levels[p.weapon]-p.trend[0][p.weapon]
		label(x+160,343,"기록 후  %+.1f"%change,20,WHITE,252,2)
		plot(p,x+32,412,379,122,GRAPH[i],53,bounds)
		label(x+29,562,"%02d주"%(g.week+1-p.trend.size()),16,FAINT)
		var weeks=mini(4,p.trend.size()-1)
		var growth=p.levels[p.weapon]-p.trend[-1-weeks][p.weapon]
		label(x+95,562,"다음 주부터 추이를 표시합니다" if not weeks else "최근 %d주  %+.1f"%[weeks,growth],17,FAINT if not weeks else GRAPH[i],319,2)
		label(x+28,619,"참전 %d회    ·    기술 %d개    ·    마력 %.1f"%[p.chronicle.totals.get("battles",0),p.known.size(),p.mana],18,WHITE)
		btn(x+22,673,192,67,"속성별 재능",func(): who=i; go("affinity"),3,19)
		btn(x+228,673,192,67,"전투 기록",func(): who=i; history_page=0; go("records"),0,19)
	btn(32,794,267,75,"원장실",home,0,21)
	btn(759,794,303,75,"주별 교육 기록",func(): go("journal"),3,20)
	btn(1081,794,326,75,g.group[who].name+"  ·  학생 관리",func(): go("student"),1,20)

# Preserve simultaneous achievements. Offer a single decision point instead
# of interrupting a dungeon run once per student. Reading is not declining.
func review_sparks(index=-1,delegate=false):
	if mode!="proposals": return
	var ids=spark_ids()
	if index>=0 and index not in ids: return
	for i in ids:
		var p=g.group[i]
		p.research.seen=true
		if delegate: s.start_research(p,"self")
	commit()
	if index>=0:
		who=index
		go("research")
	else: home()

func proposals():
	var ids=spark_ids()
	header("고유기 연구 제안","%d기   /   %02d주"%[g.year,mini(g.week,52)])
	label(37,140,"각자의 전투에서 얻은 깨달음",26,WHITE,-1,0,true)
	label(37,192,"한 명의 설계를 먼저 열어도 나머지 제안은 남습니다. 원장실에서 해당 학생을 선택하고 고유기 연구를 여세요.",19,FAINT)
	for j in ids.size():
		var i=ids[j]
		var p=g.group[i]
		var r=p.research
		var y=251+j*161
		box(36,y,1368,146,PANEL,EDGE)
		hero(p,108,y+122,2.24)
		label(196,y+28,p.name,24,GOLD,162,0,true)
		label(196,y+80,S.WEAPONS[r.weapon],19,BLUE)
		label(375,y+21,r.event.date,17,FAINT,720)
		label(375,y+57,Research.event_text(r.event),20,WHITE,720,0,true)
		label(375,y+96,"“"+r.quote+"”",18,MINT,720)
		btn(1120,y+32,252,82,"설계 살펴보기",func(): review_sparks(i),3,21)
	label(37,746,"졸업까지 보류한 제안은 계약 후 졸업생이 직접 연구합니다.",18,FAINT)
	btn(36,797,358,75,"제안을 보관하고 계속",func(): review_sparks(),0,20)
	btn(1001,797,403,75,"모두 자율 연구 시작",func(): review_sparks(-1,true),1,21)
