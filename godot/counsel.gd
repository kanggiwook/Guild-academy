extends "res://weekly.gd"

func counseling():
	header("학생 상담","%s 학기    /    %02d주 · 52주"%[season(),g.week])
	for i in g.group.size():
		var student=g.group[i]
		var x=36+462*i
		var hot=hotspot(x,135,444,96,func(): who=i; page=0)
		var active=who==i
		box(x,135,444,96,Color("183b3a") if active else (TILE if hot else PANEL),MINT if active else EDGE)
		hero(student,x+50,218,1.7)
		label(x+106,151,student.name,22,WHITE,-1,0,true)
		label(x+106,187,"신뢰 %d    ·    사기 %d"%[student.advice.trust,student.mood],17,FAINT)
		var invited=S.Advising.pending(student)
		if invited: glyph("mail",x+296,182,21,GOLD)
		label(x+275,168,S.Advising.status(student),18,GOLD if invited else MINT,145,2,invited)
	var p=g.group[who]
	var a=p.advice
	box(36,250,421,328)
	hero(p,126,433,3.15)
	label(227,279,p.name,26,WHITE,200,0,true)
	label(227,324,p.origin,17,FAINT,207)
	label(227,360,"원장 신뢰     %d / 100"%a.trust,17,MINT)
	bar(227,399,196,7,a.trust/100.0)
	line_at(62,447,369)
	glyph("flag",73,482,20,BLUE)
	label(92,468,"희망 진로",18,FAINT)
	label(176,466,S.PATHS[S.Advising.career(p)],20,BLUE,251,2,true)
	paragraph(62,508,S.Advising.DREAMS[S.Advising.career(p)],364,18,WHITE,26)
	box(36,596,421,277)
	glyph("student",74,632,22,MINT)
	label(97,616,"동료 관계",20,WHITE,-1,0,true)
	label(225,620,"공동 출전 주당 +10",16,FAINT,206,2)
	var y=662
	for q in g.group:
		if p.id==q.id: continue
		var b=a.bonds.get(q.id,{})
		var score=b.get("score",0)
		hero(q,96,y+74,1.58)
		label(147,y,q.name,19,WHITE,147,0,true)
		label(287,y+1,"%s    %d"%[S.Advising.bond_name(score),score],17,MINT,143,2)
		bar(147,y+34,283,5,score/100.0)
		label(147,y+49,"함께 %d주   ·   보호 %d   ·   도움 받음 %d"%[b.get("outings",0),b.get("protected",0),b.get("saved",0)],16,FAINT)
		y+=94
	box(476,250,928,402)
	if a.request:
		_counsel_request(p)
	else:
		_counsel_followup(p)
	box(476,670,928,203)
	glyph("log",514,705,22,MINT)
	label(537,689,"최근 기억",20,WHITE,-1,0,true)
	var count=ceili(a.memories.size()/3.0)
	if count>1:
		pages(1150,684,224,count)
	else:
		label(934,693,"수업과 원정에서 학생이 기억한 순간",16,FAINT,441,2)
	if not a.memories: label(505,770,"첫 수업이나 원정을 마치면 이곳에 기억이 쌓입니다.",19,FAINT)
	for i in mini(3,a.memories.size()-page*3):
		var item=a.memories[i+page*3]
		var row=735+42*i
		line_at(503,row-6,872)
		label(504,row,"%02d주"%item.week,17,FAINT)
		label(575,row,item.text,18,WHITE,750)
		var field=item.kind in ["battle","help"]
		label(1276,row,"보호" if item.kind=="help" else ("전장" if field else "수업"),17,GOLD if field else BLUE,98,2)

func _counsel_request(p):
	var r=p.advice.request
	glyph("mail",514,285,22,GOLD)
	label(538,268,"상담 신청",21,WHITE,-1,0,true)
	label(660,272,"%02d주  ·  %s"%[r.observed,r.reason],17,FAINT,492)
	label(1130,272,"%d주까지 답변 가능"%r.expires,17,GOLD,244,2)
	paragraph(505,313,"“%s”"%r.quote,858,22,WHITE,32)
	for i in r.options.size():
		var option=r.options[i]
		var y=397+i*73
		var hot=hotspot(503,y,874,64,func(): _answer_counsel(p,i))
		box(503,y,874,64,Color("214743") if hot else (Color("183b3a") if i==0 else INK),MINT if i==0 or hot else EDGE)
		var tint=MINT if i==0 or hot else WHITE
		glyph(["research","stats","mail"][i],535,y+32,20,tint)
		label(559,y+17,option.title,18,tint,259,0,true)
		label(831,y+19,option.hint,16,WHITE,493)
		glyph("arrow",1342,y+32,21,tint)
	label(504,614,"목표 선택 시 신뢰 +2 · 사기 +1    /    %d주까지 달성 시 신뢰 +8 · 사기 +4    /    시간표는 직접 조정"%r.due,16,FAINT)

func _counsel_followup(p):
	var a=p.advice
	var goal=a.goal
	glyph("flag",514,285,22,MINT)
	label(538,268,"개인 목표",21,WHITE,-1,0,true)
	label(1110,270,S.Advising.status(p),18,MINT,264,2,true)
	var in_progress=goal.get("state")=="active"
	if not goal:
		var term=ceili(g.week/13.0)
		var start=13*term-11+(who+term-1)%3
		var text="%d주에 이번 학기 상담 신청을 받습니다."%start if g.week<start else "이번 학기 상담 기간이 끝났습니다."
		label(504,325,text,23,WHITE)
		label(504,371,"학기마다 한 번, 학생이 최근 경험을 바탕으로 목표를 제안합니다.",18,FAINT)
	elif in_progress:
		label(504,324,goal.title,24,WHITE,-1,0,true)
		label(900,327,"%d주까지    ·    %s / %d"%[goal.due,str(goal.done),goal.need],19,MINT,473,2)
		bar(504,375,870,8,float(goal.done)/goal.need)
		label(504,401,goal.hint,18,WHITE)
		label(975,403,"달성 시 신뢰 +8 · 사기 +4",17,FAINT,399,2)
	else:
		var review=a.reviews.front()
		label(504,323,review.title,22,WHITE,-1,0,true)
		label(951,325,review.reward,18,MINT,423,2)
		paragraph(504,373,"“%s”"%review.reply,865,20,WHITE,29)
	line_at(504,457,870)
	label(504,482,"상담 기록",18,BLUE,-1,0,true)
	if not a.reviews:
		label(504,526,"목표를 달성하거나 학기가 끝나면 학생의 소감을 확인할 수 있어요.",17,FAINT)
	for i in mini(2,a.reviews.size()):
		var item=a.reviews[i]
		var y=524+42*i
		label(504,y,"%02d주"%item.week,17,FAINT)
		label(568,y,item.title,17,WHITE,247)
		label(826,y,{"met":"달성","miss":"미달성","listen":"격려"}[item.state],17,MINT if item.state=="met" else FAINT)
		label(922,y,item.reward,17,FAINT,234)
	label(504,612,"수업과 출전 일정은 직접 조정해 주세요. 상담과 목표를 건너뛰어도 불이익은 없습니다.",16,FAINT)
	btn(1180,540,194,77,"학생 관리",func(): go("student"),2,19)

func _answer_counsel(p,choice):
	var text=S.Advising.respond(p,g.week,choice)
	if text.is_empty(): return
	s.log_entry(text)
	var saved=commit()
	home()
	info(text if saved else "저장 실패  ·  저장 공간과 권한을 확인해 주세요")
