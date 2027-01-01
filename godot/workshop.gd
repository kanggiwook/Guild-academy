extends "res://ui.gd"

const Research = preload("res://research.gd")
const Modules = preload("res://modules.gd")
const Invention=preload("res://invention.gd")
var draft_key=""
var draft={}
const STAT_TITLES = {
	"condition":"발동 조건","target":"대상 선정","move":"이동","attack":"공격","area":"범위",
	"element":"속성","link":"연계","cost":"자원 소모","timing":"동작"
}
var name_box:LineEdit
var history_page=0
var module_id=""
var past_member={}

func init_editor():
	name_box=LineEdit.new()
	name_box.position=Vector2(415,384)
	name_box.size=Vector2(610,70)
	name_box.max_length=18
	name_box.alignment=HORIZONTAL_ALIGNMENT_CENTER
	name_box.add_theme_font_override("font",FONT)
	name_box.add_theme_font_size_override("font_size",24)
	name_box.add_theme_color_override("font_color",GOLD)
	name_box.placeholder_text="궁극기 이름"
	name_box.text_submitted.connect(func(_text): save_name())
	name_box.hide()
	add_child(name_box)

func edit_name(p):
	mode="naming"
	name_box.text=p.ultimate.name
	name_box.show()
	name_box.grab_focus()
	name_box.select_all()

func save_name():
	var p=g.group[who]
	if not Research.rename(p,name_box.text):
		info("공백을 제외한 이름을 입력하세요.")
		return
	commit()
	cancel_name()

func cancel_name():
	name_box.hide()
	name_box.release_focus()
	mode="research"

func finish_view():
	if past_member:
		past_member={}
		menu_return()
		return
	var p=g.group[who]
	if p.research and not p.research.seen:
		p.research.seen=true
		commit()
	home()

func menu_return():
	go("archive")
	archive_tab=0

func research_banner(p):
	if p.has("growth") and p.growth.pending: return "궁극기 진화 가능"
	if p.chronicle.has("clue"): return "고유기 단서 확보"
	match p.research.get("stage",""):
		"spark": return "새로운 깨달음"
		"seeking": return "다음 영감을 기다리는 중"
		"work": return "고유기 연구  ·  %d일 남음"%p.research.left
		"ready": return "궁극기  ·  "+(p.ultimate.name if p.ultimate.name.length()<=11 else p.ultimate.name.left(10)+"…")
	return "전투 기록과 고유기"

func hero_summary(p):
	var h=p.chronicle
	box(36,246,388,625)
	var tint=Color("365770")
	draw_circle(Vector2(230,360),84,INK)
	draw_arc(Vector2(230,360),84,0,TAU,56,tint,2)
	for i in 8:
		var point=Vector2(230,360)+Vector2.from_angle(TAU*i/8)*84
		marker(point.x,point.y,GOLD if i%2==0 else tint,4)
	hero(p,221,427,3.1)
	center(36,456,388,p.name,27,GOLD,true)
	center(36,503,388,"%s   ·   %s   ·   %d전 %d승"%[S.WEAPONS[p.weapon],S.TACTICS[p.tactic],h.totals.get("battles",0),h.totals.get("wins",0)],16,FAINT)
	line_at(62,544,336)
	label(62,560,"행동 성향",17,WHITE,-1,0,true)
	for i in 4:
		var k=h.personality.keys()[i]
		var y=600+i*36
		var value=h.personality[k]
		label(62,y,k,16,FAINT)
		bar(161,y+10,177,6,value/100.0,MINT if i in [0,3] else GOLD)
		label(340,y,value,16,WHITE,52,2)
	line_at(62,754,336)
	var lead=Research.main_skill(p,s.skills)
	if lead:
		var skill=s.skills[lead]
		icon(skill,66,785,54)
		label(140,779,skill.name,19,WHITE,-1,0,true)
		label(140,813,"숙련도 %d / 100    ·    %d회"%[h.mastery.get(lead,0),h.casts.get(lead,0)],15,BLUE)
	else: label(64,792,"실전 기록을 기다리는 중",16,FAINT)

func workshop():
	var p=past_member if past_member else g.group[who]
	var r=p.research
	var stage=r.get("stage","")
	var pending=p.has("growth") and not p.growth.pending.is_empty()
	var evolving=mode=="evolution" or (pending and not r.seen and mode=="research")
	var heading="고유기 연구"
	if evolving: heading="궁극기 진화" if pending else "궁극기 성장"
	elif mode=="blueprint": heading="고유기 설계"
	elif mode=="records": heading="개인 전투 기록"
	elif stage=="spark": heading="새로운 깨달음"
	elif stage=="ready": heading="고유 궁극기" if r.seen else "고유 기술 창안 성공"
	header(heading,"전투 연구실   /   "+p.name)
	label(37,152,"창안자   /   "+p.name,22,WHITE,-1,0,true)
	label(37,194,"학생마다 한 가지 고유기를 창안합니다. 액티브와 별도로 조건이 맞을 때 발동합니다.",16,FAINT)
	btn(856,155,168,57,"전투 기록",func(): history_page=0; go("records"),2 if mode=="records" else 0)
	btn(1035,155,168,57,"고유기",func():
		if pending: r.seen=true
		go("research"),2 if mode!="records" and not evolving else 0)
	var back="명부로" if past_member else ("다음에 결정" if stage=="spark" or pending else "계속")
	btn(1215,155,188,57,back,finish_view,3)
	hero_summary(p)
	box(444,246,960,625)
	if mode=="blueprint":
		blueprint(p)
	elif mode=="records":
		records(p)
	elif stage=="spark":
		insight(p)
	elif evolving:
		growth_panel(p)
	elif stage=="work":
		progress(p)
	elif stage=="ready":
		creation(p)
	else:
		requirements(p)
	if mode=="naming":
		buttons.clear()
		draw_rect(Rect2(0,0,1440,900),Color(0.01,0.02,0.06,0.83))
		box(359,236,722,416,PANEL,GOLD)
		center(360,280,720,"나만의 기술명",27,GOLD,true)
		center(360,330,720,"18자 이내로 입력하세요. 효과와 발동 조건은 유지됩니다.",17,FAINT)
		btn(416,497,195,59,"기본 이름",func(): name_box.text=p.ultimate.auto_name; name_box.grab_focus())
		btn(622,497,180,59,"취소",cancel_name)
		btn(813,497,211,59,"이름 저장",save_name,1)

func records(p):
	var h=p.chronicle
	for i in Research.FEATS.size():
		var key=Research.FEATS.keys()[i]
		var x=469+(i%4)*231
		var y=256+int(i/4.0)*32
		label(x,y,Research.FEATS[key],16,FAINT)
		label(x+119,y,h.totals.get(key,0),17,WHITE,83,2,true)
	line_at(472,488,897)
	label(470,503,"개인 기술 숙련도",18,GOLD,-1,0,true)
	var ordered=p.known.duplicate()
	ordered.sort_custom(func(a,b):return h.mastery.get(a,0)>h.mastery.get(b,0))
	for i in 6:
		if page*6+i>=ordered.size(): break
		var id=ordered[page*6+i]
		var x=470+i%3*304
		var y=548+int(i/3.0)*66
		icon(s.skills[id],x,y,45)
		label(x+58,y-3,s.skills[id].name,16,WHITE,151)
		label(x+189,y-3,"%d회"%h.casts.get(id,0),15,FAINT,79,2)
		bar(x+58,y+32,159,6,h.mastery.get(id,0)/100.0)
		label(x+218,y+18,h.mastery.get(id,0),15,MINT,46,2)
	pages(1091,496,277,maxi(1,ceili(ordered.size()/6.0)))
	line_at(472,684,897)
	label(470,704,"최근 전투",18,GOLD,-1,0,true)
	if h.history.size()>3:
		var count=ceili(h.history.size()/3.0)
		btn(1091,696,54,40,"<",func(): history_page-=1,0 if history_page>0 else -1)
		center(1145,702,169,"%d   /   %d"%[history_page+1,count],17,FAINT)
		btn(1314,696,54,40,">",func(): history_page+=1,0 if history_page<count-1 else -1)
	if not h.history: label(470,759,"실전 경험이 쌓이면 이곳에 기록됩니다.",17,FAINT)
	for i in mini(3,h.history.size()-history_page*3):
		var item=h.history[history_page*3+i]
		var y=745+i*36
		label(470,y,item.date,15,BLUE,281)
		label(758,y,"승리" if item.won else "패배",15,MINT if item.won else RED)
		label(825,y,Research.event_text(item),15,WHITE,547)

func inspiration_line(r):
	var h=r.event.highlight
	var used=s.skills.get(h.get("skill",""),{}).get("name","")
	var date=r.event.date
	if h.has("tick"): date+="    /    %.1f초"%(h.tick*0.1)
	if used: date+="    ·    "+used
	label(475,271,date,17,BLUE)
	label(475,319,Research.event_text(r.event),21,WHITE,884,0,true)
	label(475,367,"“"+r.quote+"”",19,GOLD,888)
	line_at(475,420,892)

func insight(p):
	var r=p.research
	inspiration_line(r)
	label(475,437,"연구 방향을 하나 선택하세요",18,WHITE,-1,0,true)
	label(819,439,"약 3~5주   ·   수업 병행",15,FAINT,279,2)
	btn(1128,430,244,42,"제안 포기 · 다음 사건 대기",func():
		Research.skip(p)
		commit()
		home(),0,15)
	for i in 4:
		var key=r.choices[i] if i<3 else "self"
		var y=486+i*91
		var hot=hotspot(472,y,901,80,func():
			if key=="self":
				if s.start_research(p,key):
					commit()
					go("research")
			else:
				draft_key=key
				draft=r.drafts[key].duplicate()
				go("blueprint"))
		var tint=GOLD if i==0 else (BLUE if i==3 else EDGE)
		box(472,y,901,80,TILE if hot else INK,WHITE if hot else tint)
		if key=="self":
			marker(521,y+40,BLUE,10)
			label(569,y+11,p.name+"에게 맡긴다",18,BLUE,-1,0,true)
			label(569,y+43,"학생이 전투 경험과 성향에 따라 설계안을 선택하고 바로 연구를 시작합니다.",16,FAINT)
		else:
			var d=r.drafts[key]
			icon(s.skills[r.icons[d.element]],497,y+16,48)
			label(569,y+10,Invention.title(d),19,GOLD if i==0 else WHITE,-1,0,true)
			label(569,y+43,Invention.summary(d),16,FAINT,757)
			if i==0: label(1091,y+12,"추천",16,GOLD)
			label(1198,y+12,"설계 조정",16,BLUE)
		label(1333,y+22,">",20,WHITE)

func blueprint(p):
	var r=p.research
	var editing=r.stage=="spark"
	var d=draft if editing else r.design
	var a=Invention.build(p,r,d,1,s.skills) if editing or not p.ultimate else p.ultimate
	var data=Modules.describe(a)
	icon(a,476,268,54)
	label(550,264,a.name,23,GOLD,570,0,true)
	label(552,301,"실전에서 얻은 후보를 조합하세요. 조건에 맞지 않는 항목은 자동으로 바뀝니다." if editing else "각 항목에 영향을 준 전투 경험과 능력치를 표시합니다.",15,FAINT)
	if editing: btn(1210,264,159,42,"원안 복원",func(): draft=r.drafts[draft_key].duplicate(),0,16)
	line_at(474,338,892)
	for i in Invention.AXES.size():
		var axis=Invention.AXES[i]
		var y=349+i*44
		if i%2==0: draw_rect(Rect2(467,y,908,42),INK)
		label(484,y+9,Invention.LABELS[i],16,FAINT)
		var can_edit=editing and Invention.options(r,d,axis).size()>1
		if can_edit:
			btn(588,y+2,45,38,"<",func(): Invention.cycle(r,d,axis,-1),0,16)
			btn(959,y+2,45,38,">",func(): Invention.cycle(r,d,axis,1),0,16)
		center(637,y+8,317,data.link if axis=="link" else Invention.label_for(axis,d[axis]),16,WHITE if can_edit else MINT)
		var why=Invention.reason(r,d,axis) if editing else r.evidence[axis]
		label(1046,y+9,why,16,BLUE,313)
	line_at(474,710,892)
	label(480,720,("기본 예상   " if editing or not p.ultimate else "완성 효과   ")+data.cost+"   /   "+data.area+"   /   "+data.attack,16,MINT,888)
	label(480,750,data.effects,16,GOLD,888)
	if editing:
		label(479,808,"확정 후에는 설계를 변경할 수 없습니다.",15,FAINT)
		btn(890,793,178,54,"다른 제안",func(): go("research"),0,17)
		btn(1081,793,288,54,"이 설계로 연구 시작",func():
			if s.start_research(p,draft_key,draft):
				commit()
				go("research"),1,18)
	else: btn(1081,793,288,54,"고유기로 돌아가기",func(): go("research"),3,17)

func progress(p):
	var r=p.research
	inspiration_line(r)
	var path=Research.subject(r)
	icon(s.skills[path[4]],478,458,69)
	label(572,454,path[0]+"   /   연구 중",24,GOLD,-1,0,true)
	label(572,496,"학생 자율 연구" if r.autonomous else "원장 지정 연구",16,FAINT)
	label(1065,465,"남은 연구   %d일"%r.left,22,WHITE,294,2)
	bar(480,563,886,12,r.elapsed/float(r.days),MINT)
	label(480,592,"경과 %d일    /    총 %d일"%( [r.elapsed,r.days] ),16,MINT)
	label(478,654,"연구에 영향을 주는 요소",18,GOLD)
	var teachers=g.alumni.filter(func(a):return a.path=="teacher").size()
	label(478,698,"%s %d    ·    연무장 %d단계    ·    도서관 %d단계    ·    교관 %d명    ·    관련 수업 %d회"%[path[2],p.stats[path[2]],g.build[0],g.build[2],teachers,r.lessons],17)
	label(478,762,"주간 일정이 끝날 때마다 최대 7일을 연구합니다. 실전이나 관련 수업은 완성도를 높입니다.",16,FAINT)
	if r.has("design"): btn(480,806,214,44,"설계 근거 보기",func(): go("blueprint"),3,16)
	if not past_member: btn(1080,806,283,44,"일정으로 돌아가기",finish_view,3,16)

func module_lines(skill,x,y,width):
	var data=Modules.describe(skill)
	var keys=STAT_TITLES.keys()
	for i in 8:
		var key=keys[i]
		var xx=x+(i%2)*(width/2)
		var yy=y+int(i/2.0)*43
		label(xx,yy,STAT_TITLES[key],16,FAINT)
		label(xx+109,yy,data[key],16,WHITE,width/2-115)
	label(x,y+173,"동작",16,FAINT)
	label(x+109,y+173,data.timing,16,WHITE,width-109)
	label(x,y+216,"효과",16,FAINT)
	paragraph(x+109,y+216,data.effects,width-111,16,GOLD,23)

func creation(p):
	var a=p.ultimate
	var r=p.research
	icon(a,480,281,78)
	label(583,273,a.name,22,GOLD,408,0,true)
	label(584,324,"창안자   "+a.creator+"    /    완성도  %d단계    /    연구  %d일"%[a.tier,r.days],16,BLUE)
	if r.has("design"): btn(997,286,160,53,"설계 근거",func(): go("blueprint"),0,17)
	if not past_member: btn(1169,286,195,53,"이름 변경",func(): edit_name(p),3)
	line_at(477,390,891)
	module_lines(a,479,416,900)
	line_at(477,690,891)
	label(478,706,"개인 특화",16,MINT)
	label(588,706,a.refinement,16,WHITE)
	label(478,751,r.event.date+"    /    "+Research.event_text(r.event),15,FAINT,892)
	var growth=p.growth
	var threshold=Research.Evolution.threshold(growth.level+1)
	label(478,797,"숙련 Lv.%d    ·    실전 발동 %d / %d회"%[growth.level,growth.uses,threshold],17,MINT)
	bar(478,836,580,7,growth.uses/float(threshold))
	btn(1114,792,250,58,"진화 선택" if growth.pending else "성장 · 진화",func(): go("evolution"),1 if growth.pending else 3)

func module_detail():
	var p=g.group[who]
	var skill=S.Affinity.adapt(p,s.skills[module_id])
	buttons.clear()
	draw_rect(Rect2(0,0,1440,900),Color(0.01,0.02,0.06,0.83))
	box(210,133,1020,641,PANEL,EDGE)
	icon(skill,270,183,72)
	label(368,180,skill.name,27,GOLD,-1,0,true)
	label(368,224,"숙련도 %d / 100    ·    실전 %d회 사용"%[p.chronicle.mastery.get(skill.id,0),p.chronicle.casts.get(skill.id,0)],17,BLUE)
	line_at(268,291,900)
	module_lines(skill,270,330,907)
	btn(264,665,907,59,"기술 목록으로",func(): mode="skills",3)

func requirements(p):
	var progress_data=Research.progress(p)
	var clue=p.chronicle.get("clue","")
	var heading="결정적인 순간을 기다리는 중" if progress_data.ready else "고유기를 창안하려면"
	center(444,271,960,"고유기 단서 확보" if clue else heading,26,GOLD,true)
	center(444,318,960,"네 조건을 채운 다음 전투부터 아래 활약 중 하나를 달성하고 살아남아 승리하세요.",17,FAINT)
	for i in 4:
		var y=375+i*52
		var title="실전 참전" if i==0 else "출전한 주"
		var current=progress_data.battles if i==0 else progress_data.weeks
		var need=Research.MIN_BATTLES if i==0 else Research.MIN_WEEKS
		if i>=2:
			title="실전 기술 %d 숙련"%(i-1)
			current=0
			need=Research.MASTERY[i-2]
			if progress_data.ids.size()>i-2:
				var id=progress_data.ids[i-2]
				title=s.skills[id].name+" 숙련"
				current=p.chronicle.mastery[id]
		label(514,y,title,17,WHITE,245)
		bar(765,y+10,414,8,minf(1,current/float(need)),MINT if current>=need else GOLD)
		label(1182,y,"%d / %d"%[current,need],17,MINT if current>=need else WHITE,136,2)
	line_at(512,575,818)
	center(444,596,960,"위기 동료 구조    /    우두머리 결정타    /    체력 20% 이하 생존",18,MINT)
	var goals=Research.targets(p)
	var row=[]
	for key in goals:
		var value=str(goals[key])
		if goals[key]>Research.STANDARDS[key]: value="%d→%s"%[Research.STANDARDS[key],value]
		row.append(Research.FEATS[key]+" "+value+"회")
	center(444,637,960,"한 전투에서    "+"   /   ".join(row),17,WHITE)
	if clue:
		center(444,691,960,clue+"에서 단서를 얻어 다음 활약은 기본 횟수로 충분합니다.",17,GOLD)
	elif p.research.get("stage")!="seeking":
		center(444,690,960,"최근 10전 중 3승 이상에서 해낸 활약은 그 기간의 승리 기록을 경신하면 바로 영감을 얻습니다.",16,FAINT)
		center(444,725,960,"늘어난 목표에 못 미쳐도 기본 횟수를 채우면 단서를 얻고, 다음부터는 기본 횟수만 필요합니다.",16,BLUE)
	if not past_member: btn(775,789,300,54,"기술과 특성",func(): go("skills"),3)

func growth_panel(p):
	var growth=p.growth
	var next=Research.Evolution.threshold(growth.level+1)
	icon(p.ultimate,484,280,66)
	label(573,280,p.ultimate.name,22,GOLD,500,0,true)
	label(573,321,"숙련 Lv.%d   ·   실전 발동 %d회    /    다음 숙련 %d회"%[growth.level,growth.uses,next],17,MINT)
	label(1098,286,"주 효과 +%d%%"%(5*growth.level),19,WHITE,248,2)
	bar(482,371,878,8,growth.uses/float(next))
	label(484,406,"실전에서 발동할 때마다 성장합니다. 짝수 레벨에 효과를 추가하거나 강화할 수 있습니다.",17,WHITE)
	var learned=[]
	for key in growth.ranks:
		learned.append("%s %d단계"%[Research.Evolution.NAMES[key],growth.ranks[key]])
	label(484,451,"진화   ·   "+("아직 없음" if not learned else "    /    ".join(learned)),17,BLUE)
	if growth.pending and not past_member:
		label(484,508,"전투 습관을 반영한 제안   /   하나를 선택하면 영구 적용됩니다. 추가 효과는 최대 두 종류입니다.",16,GOLD)
		for i in growth.pending.size():
			var key=growth.pending[i]
			var rank=growth.ranks.get(key,0)+1
			var y=560+i*79
			var hot=hotspot(482,y,880,68,func():
				if s.evolve(p,key):
					commit()
					go("research"))
			box(482,y,880,68,TILE if hot else INK,GOLD if hot else EDGE)
			label(507,y+20,"%s   %d단계"%[Research.Evolution.NAMES[key],rank],18,GOLD)
			label(735,y+21,Research.Evolution.detail(key,rank),17,WHITE)
			label(1251,y+21,"강화  >" if rank>1 else "추가  >",16,MINT)
	else:
		label(484,510,"다음 진화   ·   누적 %d회 발동"%Research.Evolution.threshold((growth.decisions+1)*2),18,GOLD)
		for i in mini(5,growth.history.size()):
			label(484,563+i*42,growth.history[i],16,WHITE,856)
		btn(1102,784,255,55,"고유기로 돌아가기",func(): go("research"),3)
