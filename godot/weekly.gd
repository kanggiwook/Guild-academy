extends "res://term.gd"

# The upper summary is tied to one completed week. Equipment, goals and
# focus requirements always use the student's live state.
const WEEKLY_PAGE_SIZE = 3
var weekly_filter = 0
var weekly_switch = {}

func _week_entry(p,n):
	var entries=p.get("studies",[])
	for i in range(entries.size()-1,-1,-1):
		var row=entries[i]
		if row.week==n and row.get("year",g.year)==g.year: return row
	return {}

func _weekly_rows(n,scope):
	var items=[]
	for i in g.group.size():
		var p=g.group[i]
		var dates={}
		for row in p.get("studies",[]):
			if row.get("year",g.year)!=g.year: continue
			if scope!=2 and (row.week>n or row.week<n-(3 if scope==1 else 0)): continue
			for id in row.learned: dates[id]=row.week
		# A legacy save may have learned skills but no dated lessons. Only
		# include undated skills in storage, never claim they are new.
		var ids=p.known if scope==2 else dates.keys()
		var active=s.active_ids(p)
		for id in ids:
			if id not in s.skills or id not in p.known: continue
			var skill=s.skills[id]
			var available=Loadout.valid(p,s.skills,id,p.weapon)
			var slot=active.find(id)
			if scope==2 and (not available or slot>=0): continue
			var status="장착 %d번"%(slot+1) if slot>=0 else "보관 중"
			if not available:
				var other=p.decks.get(skill.group,[]).find(id)
				status=S.WEAPONS[skill.group]+(" 장착 %d번"%(other+1) if other>=0 else " 전용 · 보관")
			items.append({"student":i,"skill":skill,"week":dates.get(id,0),"available":available,"slot":slot,"status":status})
	items.sort_custom(func(a,b):
		if a.week!=b.week: return a.week>b.week
		if a.student!=b.student: return a.student<b.student
		return a.skill.idx<b.skill.idx)
	return items

func _week_select(n,scope):
	pick=n
	weekly_filter=scope
	page=0
	weekly_switch={}

func _week_student(index,destination):
	who=index
	go(destination)

# Match the catalogue's two orderings (five learned skills per page, four
# per element). Navigation alone never changes equipment or slot priority.
func _week_focus(index):
	var p=g.group[index]
	var target=s.skills.get(p.get("focus",""),{})
	_week_student(index,"skills")
	element=target.element if target else p.weapon
	if target:
		var items=s.skills.values().filter(func(a):return a.element==element)
		items.sort_custom(func(a,b):return a.need<b.need)
		page=floori(items.find(target)/4.0)

func _week_equip(index,id,confirmed=false):
	var p=g.group[index]
	if id not in p.known or id not in s.skills: return
	var group=s.skills[id].group
	if group not in [p.weapon,"magic"]:
		if not confirmed:
			weekly_switch={"index":index,"id":id}
			return
		var previous=p.weapon
		p.weapon=group
		if not commit():
			p.weapon=previous
			return
	weekly_switch={}
	_week_student(index,"skills")
	var learned=p.known.filter(func(k):return Loadout.valid(p,s.skills,k,p.weapon))
	page=floori(learned.find(id)/5.0)
	var deck=p.decks[p.weapon]
	if id not in deck:
		if deck.size()>=Loadout.LIMIT: pending_skill=id
		else: edit_slot=deck.size()

func _week_growth(row):
	var parts=[]
	for key in row.gains:
		parts.append("%s +%s"%[key,str(row.gains[key])])
	return "   ·   ".join(parts) if parts else "능력치 변화 없음"

func _week_focus_result(row):
	var id=row.get("focus","")
	if id not in s.skills: return ""
	var result="습득 완료" if id in row.learned else "학습 +%d"%row.get("focus_gain",0)
	return "%s  ·  %s"%[s.skills[id].name,result]

func _week_summary(index,n):
	var p=g.group[index]
	var row=_week_entry(p,n)
	var x=36+462*index
	var width=444
	box(x,208,width,356)
	hero(p,x+52,300,1.6)
	label(x+124,222,p.name,22,WHITE,166,0,true)
	btn(x+293,225,134,64,"기술 편성",func(): _week_student(index,"skills"),3,18)
	var course="교육 기록 없음"
	if row:
		course=course_name(row.course)
		if row.recovering: course="부상 회복"
		elif row.field or row.planned=="trial": course=_study_kind(row)+" · "+S.WEAPONS.get(row.course,course)
	if row.get("coaching",""):
		label(x+124,250,course,16,MINT,166)
		label(x+124,275,row.coaching,15,BLUE,166)
	else:
		label(x+124,260,course,17,MINT if row else FAINT,166)
	line_at(x+18,308,408)
	if row:
		label(x+18,319,_week_growth(row),17,WHITE,298)
		var delta=row.fatigue
		var suffix="%+d"%delta if delta else "유지"
		label(x+291,319,"부상  ·  피로 "+suffix if row.injured else "피로 "+suffix,17,RED if delta>0 or row.injured else MINT if delta<0 else FAINT,134,2)
		var prior=_week_focus_result(row)
		label(x+18,351,"집중   "+prior if prior else ("부상으로 다음 주 휴식" if row.injured else "집중 훈련 기록 없음"),16,BLUE if prior else RED if row.injured else FAINT,316)
		label(x+315,348,"새 기술 %d"%row.learned.size(),17,GOLD if row.learned else FAINT,110,2)
	else:
		label(x+18,330,"첫 수업을 마치면 성장이 기록됩니다." if g.week==1 else "이 주의 수업 기록이 없습니다.",18,FAINT,407)
	var focus=s.skills.get(p.get("focus",""),{})
	var hot=hotspot(x+12,388,420,91,func(): _week_focus(index))
	box(x+12,388,420,91,TILE if hot else INK,BLUE if hot else EDGE)
	glyph("chevron",x+410,431,19,BLUE)
	label(x+27,398,"현재 집중",16,BLUE)
	if focus:
		var amount=p.xp.get(focus.id,0)
		var power=p.mana if focus.group=="magic" else p.levels[focus.group]
		var gate="마력" if focus.group=="magic" else S.WEAPONS[focus.group]+" 숙련"
		label(x+109,395,focus.name,18,WHITE,177,0,true)
		label(x+277,398,"%d / %d"%[amount,focus.need],16,BLUE,114,2)
		bar(x+28,430,362,5,float(amount)/maxf(1,focus.need),BLUE)
		label(x+27,441,course_name(focus.get("school",focus.group)),16,FAINT,148)
		label(x+157,441,"%s %.1f / %.1f"%[gate,power,focus.level],16,MINT if power>=focus.level else GOLD,234,2)
	else:
		label(x+109,395,"미지정",18,FAINT)
		label(x+27,436,"기술 도감에서 집중 훈련 선택",18,WHITE)
	var a=p.get("advice",{})
	var goal=a.get("goal",{})
	hot=hotspot(x+12,481,420,73,func(): _week_student(index,"counsel"))
	if hot: box(x+12,481,420,73,TILE)
	var waiting=S.Advising.pending(p)
	var title="상담 신청 확인" if waiting else goal.get("title","상담 대기")
	label(x+26,489,"현재 목표",16,GOLD if waiting else FAINT)
	label(x+111,486,title,18,WHITE,275,0,true)
	var progress="사기 %d"%p.mood
	if waiting: progress="%d주까지 답변 가능"%a.request.expires
	elif goal and goal.state=="active":
		progress="%s / %d    ·    %d주까지"%[str(goal.done),goal.need,goal.due]
	elif goal: progress=S.Advising.status(p)
	label(x+27,519,progress,17,GOLD if waiting else MINT if goal else FAINT,222)
	label(x+244,519,"현재 피로 %d"%p.fatigue,16,RED if p.fatigue>=80 else FAINT,147,2)
	glyph("chevron",x+410,517,19,MINT)

# A technical description can exceed three lines. Keep the preview bounded
# even for multi-part effects. The full text remains in the skill catalogue.
func _week_preview(text):
	var lines=[""]
	for word in text.split(" "):
		var next=lines.back()+" "+word if lines.back() else word
		if FONT.get_string_size(next,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x>438:
			if lines.size()==2:
				lines[1]+="…"
				break
			lines.append(word)
		else:
			lines[-1]=next
	return lines

func _weekly_skill(item,y):
	var p=g.group[item.student]
	var skill=item.skill
	var index=item.student
	line_at(55,y,1330)
	icon(skill,63,y+13,44)
	label(123,y+9,skill.name,19,WHITE,215,0,true)
	var type=S.MAGIC.get(skill.element,S.WEAPONS.get(skill.group,""))
	label(123,y+37,"%s   ·   %s"%[type,"%02d주 습득"%item.week if item.week else "습득일 미상"],16,FAINT,221)
	label(350,y+22,p.name,18,WHITE,148)
	label(504,y+22,item.status,17,MINT if item.slot>=0 else GOLD if item.available else FAINT,183)
	var lines=_week_preview(skill.desc)
	for i in lines.size(): label(698,y+(10 if lines.size()>1 else 22)+i*23,lines[i],16,FAINT,451)
	var title="편성 확인" if item.slot>=0 else ("교체할 자리 선택" if p.decks[p.weapon].size()>=Loadout.LIMIT else "장착 화면")
	if not item.available: title="무기 변경"
	btn(1170,y+6,210,58,title,func(): _week_equip(index,skill.id),2 if item.available and item.slot<0 else 0,18)

func _weekly_confirm():
	var index=weekly_switch.index
	var p=g.group[index]
	var id=weekly_switch.id
	var skill=s.skills[id]
	draw_rect(Rect2(0,0,1440,900),Color(0.02,0.05,0.09,0.78))
	buttons.clear()
	box(347,286,746,328,PANEL,EDGE)
	icon(skill,382,324,54)
	label(458,324,skill.name+" 편성",24,WHITE,576,0,true)
	label(458,362,"%s    ·    %s → %s"%[p.name,S.WEAPONS[p.weapon],S.WEAPONS[skill.group]],19,BLUE)
	paragraph(383,414,"이 학생의 출전 무기를 바꾸고 기술 편성 화면을 엽니다. 기존 무기의 기술 배치와 시간표는 유지됩니다.",664,19,WHITE,30)
	btn(382,503,268,75,"취소",func(): weekly_switch={},0,20)
	btn(668,503,387,75,S.WEAPONS[skill.group]+" 전환 후 편성",func(): _week_equip(index,id,true),1,20)

func week_review():
	var latest=maxi(1,mini(52,g.week-1))
	if not pick: _week_select(latest,0)
	var n=pick
	header("주간 보고","%02d주 수업 결과"%n if g.week>1 else "첫 수업 전")
	glyph("calendar",51,159,24,MINT)
	label(79,142,"%02d주 성장"%n if g.week>1 else "학생 현황",23,WHITE,-1,0,true)
	label(237,146,"집중 훈련과 상담은 카드를 눌러 확인하세요.",18,FAINT)
	btn(905,126,74,66,"‹",func(): _week_select(n-1,0),0 if n>1 else -1,25)
	center(979,143,160,"%02d / %02d주"%[n,latest] if g.week>1 else "수업 전",20,WHITE,true)
	btn(1139,126,74,66,"›",func(): _week_select(n+1,0),0 if n<latest else -1,25)
	btn(1226,126,178,66,"최근 주",func(): _week_select(latest,0),3 if n<latest else -1,18)
	for i in g.group.size(): _week_summary(i,n)
	var items=_weekly_rows(n,weekly_filter)
	box(36,580,1368,297)
	glyph("research",72,622,23,MINT)
	label(96,605,"습득 기술   %d"%items.size(),21,WHITE,209,0,true)
	for i in 3:
		var title=["선택한 주","최근 4주","현재 무기 보관함"][i]
		btn(307+i*211,592,197,58,title,func(): _week_select(n,i),2 if weekly_filter==i else 0,18)
	var count=maxi(1,ceili(items.size()/float(WEEKLY_PAGE_SIZE)))
	btn(1071,592,66,58,"‹",func(): page-=1,0 if page>0 else -1,22)
	center(1137,608,177,"%d  /  %d"%[page+1,count],18)
	btn(1314,592,66,58,"›",func(): page+=1,0 if page+1<count else -1,22)
	if items:
		var rows=items.slice(page*WEEKLY_PAGE_SIZE,(page+1)*WEEKLY_PAGE_SIZE)
		for i in rows.size(): _weekly_skill(rows[i],660+70*i)
	else:
		line_at(55,660,1330)
		var empty=["이 주에 기록된 새 기술이 없습니다.","선택한 주까지 4주간 기록된 새 기술이 없습니다.","현재 무기로 장착 가능한 보관 기술이 없습니다."][weekly_filter]
		center(36,722,1368,empty,21,WHITE)
		center(36,770,1368,"현재 무기 보관함에서 이전에 배운 미장착 기술도 확인할 수 있습니다." if weekly_filter!=2 else "무기가 바뀌면 그 무기에 맞는 기술이 표시됩니다.",17,FAINT)
	if weekly_switch: _weekly_confirm()
