extends "res://dashboard.gd"

const SPANS = ["once","term","year"]
var term_courses = []
var term_targets = []
var term_first = 0
var term_origin = 0
var term_span = 0
var term_edit = 0
var term_preview = []

func reset_term():
	pick=0
	page=0
	term_preview=[]

func _toggle_pupil(i):
	if i in term_targets: term_targets.erase(i)
	else: term_targets.append(i)
	term_targets.sort()

func _read_cycle(first):
	term_origin=first
	term_courses=s.copy_cycle(g.group[who],first)
	term_edit=0

func _week_picker(x,y,weeks,n,action):
	var index=weeks.find(n)
	btn(x,y,65,58,"‹",func(): action.call(weeks[index-1]),0 if index>0 else -1,25)
	center(x+65,y+12,145,"%02d주"%n,21,WHITE,true)
	btn(x+210,y,65,58,"›",func(): action.call(weeks[index+1]),0 if index+1<weeks.size() else -1,25)

func pattern():
	var pupil=g.group[who]
	var weeks=s.teaching_weeks(g.week)
	header("4주 시간표","%s   /   %02d주 수업 계획"%[pupil.name,g.week])
	if not weeks:
		center(30,400,1380,"남은 수업이 없습니다. 이번 주는 마지막 분기 실습입니다.",23,FAINT)
		btn(520,490,400,72,"학생 관리",func(): go("student"))
		return
	if pick==0:
		reset_term()
		pick=1
		term_targets=[who]
		term_first=weeks.front()
		if lesson+1 in weeks: term_first=lesson+1
		term_span=0
		_read_cycle(term_first)
	if term_preview:
		_confirm_schedule()
		return
	box(36,142,780,623,PANEL)
	label(61,171,pupil.name+"의 수업 가져오기",22,WHITE,-1,0,true)
	_week_picker(517,155,weeks,term_origin,_read_cycle)
	label(61,224,"가져올 주를 바꾸면 아래 네 수업을 원래 시간표에서 다시 불러옵니다.",17,FAINT)
	for i in 4:
		var x=61+i*184
		var selected=term_edit==i
		var hot=hotspot(x,273,175,96,func(): term_edit=i)
		box(x,273,175,96,Color("1e403e") if selected else (TILE if hot else INK),MINT if selected else EDGE)
		center(x,285,175,"%d번째 수업"%(i+1),16,MINT if selected else FAINT)
		center(x,320,175,course_name(term_courses[i]),21,WHITE,true)
	label(61,399,"%d번째 수업 편집"%(term_edit+1),20,MINT,-1,0,true)
	label(267,403,lesson_effect(term_courses[term_edit]),17,FAINT)
	var keys=S.WEAPONS.keys()+S.COURSES.keys()
	for i in keys.size():
		var key=keys[i]
		var title=S.WEAPONS.get(key,S.COURSES.get(key))
		btn(61+(i%5)*148,452+floori(i/5.0)*76,139,65,title,func(): term_courses[term_edit]=key,2 if term_courses[term_edit]==key else 0,18)
	label(62,705,"분기 실습은 건너뜁니다. 학년 말에 빈칸이 생기면 휴식으로 채웁니다.",17,FAINT)
	box(837,142,567,623,PANEL)
	label(862,171,"적용 대상",22,WHITE,-1,0,true)
	btn(1242,158,136,54,"전체 선택",func(): term_targets=range(g.group.size()),3,17)
	for i in g.group.size():
		var p=g.group[i]
		var x=862+i*174
		var active=i in term_targets
		var hot=hotspot(x,234,165,96,func(): _toggle_pupil(i))
		box(x,234,165,96,Color("1e403e") if active else (TILE if hot else INK),MINT if active else EDGE)
		center(x,247,165,p.name,20,MINT if active else WHITE,true)
		center(x,286,165,"주무기  "+S.WEAPONS[p.weapon],17,FAINT)
	label(862,353,"%s의 %s 훈련은 각 학생의 주무기 훈련으로 바뀝니다."%[pupil.name,S.WEAPONS[pupil.weapon]],17,FAINT,525)
	line_at(862,404,517)
	label(862,443,"시작 주",20,WHITE,-1,0,true)
	_week_picker(1104,428,weeks,term_first,func(n): term_first=n)
	label(862,515,"적용 기간",20,WHITE,-1,0,true)
	for i in 3:
		btn(862+i*174,560,165,66,["한 번 복사","학기 말까지","연말까지"][i],func(): term_span=i,2 if i==term_span else 0,18)
	var preview=s.preview_cycle(who,term_targets,term_courses,term_first,SPANS[term_span])
	if preview:
		label(862,675,"%02d ~ %02d주    ·    수업 %d회    ·    학생 %d명"%[term_first,preview.back().week,preview.size(),term_targets.size()],20,MINT)
	else: label(862,675,"학생을 한 명 이상 선택하세요.",19,GOLD)
	btn(36,794,272,75,"학생 관리",func(): go("student"),0,20)
	btn(1069,794,335,75,"시간표 미리보기",func(): term_preview=preview; page=0,1 if preview else -1,21)

func _apply_schedule():
	if not s.apply_cycle(who,term_targets,term_courses,term_first,SPANS[term_span],term_preview):
		term_preview=[]
		info("시간표가 달라졌습니다. 변경할 수업을 다시 확인하세요.")
		return
	var message="학생 %d명에게 %d회 수업을 적용했습니다."%[term_targets.size(),term_preview.size()]
	go("student")
	if commit(): info(message)

func _term_pager(count):
	btn(536,798,68,65,"‹",func(): page-=1,0 if page>0 else -1,26)
	center(604,817,232,"%d   /   %d"%[page+1,count],20,WHITE)
	btn(836,798,68,65,"›",func(): page+=1,0 if page+1<count else -1,26)

func _confirm_schedule():
	label(38,142,"수업 변경 미리보기",24,WHITE,-1,0,true)
	label(356,147,"기존 수업    →    새 수업      ·      확정하기 전까지 원래 시간표가 유지됩니다.",18,FAINT)
	box(36,202,1368,562,PANEL)
	label(63,222,"주차",18,FAINT)
	var width=1250.0/term_targets.size()
	for i in term_targets.size():
		var p=g.group[term_targets[i]]
		center(142+i*width,220,width,"%s   ·   %s"%[p.name,S.WEAPONS[p.weapon]],20,MINT,true)
	var records=term_preview.slice(page*8,page*8+8)
	for i in records.size():
		var y=262+i*62
		var entry=records[i]
		line_at(55,y,1328)
		label(63,y+16,"%02d주"%entry.week,19,WHITE)
		for j in entry.rows.size():
			var row=entry.rows[j]
			var changed=row.before!=row.course
			var text=course_name(row.before)+("   →   "+course_name(row.course) if changed else "   ·   유지")
			center(142+j*width,y+16,width,text,18,WHITE if changed else FAINT)
	_term_pager(ceili(term_preview.size()/8.0))
	btn(36,794,272,75,"편집으로",func(): term_preview=[]; page=0,0,20)
	btn(1069,794,335,75,"변경 확정",_apply_schedule,1,21)

func _study_kind(row):
	if row.exam: return "분기 실습"
	if row.field: return "원정 완수" if row.win else "원정 철수"
	if row.recovering: return "부상 회복"
	if row.planned=="trial": return "교차 실습"
	return "자율 휴식" if row.course=="rest" else "교내 수업"

func journal():
	var pupil=g.group[who]
	var records=pupil.get("studies",[])
	header("주별 교육 기록","%s   /   %d주 기록"%[pupil.name,records.size()])
	for i in g.group.size():
		btn(36+i*228,136,215,65,g.group[i].name,func(): who=i; page=0,2 if i==who else 0,20)
	label(745,154,"완료한 주의 실제 수업과 습득 기술을 기록합니다.",18,FAINT,658,2)
	box(36,227,1368,539,PANEL)
	if not records:
		center(36,467,1368,"아직 기록이 없습니다. 이전 버전의 시간표는 주별 기록으로 환산하지 않습니다.",19,FAINT)
	else:
		var last=records.size()-1-page*5
		for i in mini(5,last+1):
			var row=records[last-i]
			var y=235+105*i
			if i: line_at(56,y,1328)
			center(51,y+35,105,"%02d주"%row.week,21,WHITE,true)
			label(173,y+17,_study_kind(row),19,BLUE if row.field else FAINT)
			label(173,y+55,"부상 휴식" if row.recovering else course_name(row.course),20,RED if row.recovering else WHITE,188,0,true)
			var gains=[]
			for k in row.gains: gains.append(k+" +"+str(row.gains[k]))
			gains.append("피로 %s%d"%["+" if row.fatigue>=0 else "",row.fatigue])
			if row.injured: gains.append("부상으로 다음 주 휴식")
			label(400,y+18,"    ·    ".join(gains),18,GOLD if row.injured else WHITE,967)
			var learned=[]
			for id in row.learned: learned.append(s.skills[id].name if id in s.skills else id)
			label(400,y+56,"습득   "+", ".join(learned) if learned else "새로 습득한 기술 없음",17,MINT if learned else FAINT,969)
		_term_pager(ceili(records.size()/5.0))
	btn(36,794,272,75,"성장 분석",func(): go("analysis"),0,20)
	btn(1069,794,335,75,"학생 관리",func(): go("student"),3,20)
