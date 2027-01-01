extends "res://ui.gd"

func school_header(text):
	header(text,"%s 학기    /    %02d주 · 52주"%[["봄","여름","가을","겨울"][mini(3,int((g.week-1)/13.0))],mini(g.week,52)])

func student_tabs():
	for i in 3:
		var p=g.group[i]
		var x=36+i*264
		var hot=hotspot(x,136,249,96,func():
			who=i
			if mode=="skills": element=p.weapon; page=0)
		box(x,136,249,96,TILE if who==i or hot else PANEL,GOLD if who==i else EDGE)
		hero(p,x+46,220,1.7)
		label(x+97,149,p.name,20,WHITE,-1,0,true)
		label(x+97,183,"회복 중" if p.injury else S.WEAPONS[p.weapon]+"  ·  피로 %d"%p.fatigue,16,RED if p.injury or p.fatigue>=78 else FAINT)
		bar(x+97,215,126,4,p.fatigue/100.0,GOLD)

func office():
	var exam=g.week%13==0
	var p=g.group[who]
	school_header("원장실")
	student_tabs()
	btn(838,136,178,96,"시설 관리",func(): go("buildings"))
	btn(1028,136,178,96,"세계 · 졸업생",func(): go("archive"))
	btn(1218,136,186,96,"길드 의뢰",func(): go("guild"),-1 if exam else 2,21)
	box(36,255,493,538)
	label(59,273,p.name,25,GOLD,-1,0,true)
	label(212,279,p.origin,16,FAINT,292,2)
	label(59,327,"재능  "+(p.talent if g.week>8 else "관찰 중"),16,FAINT)
	label(193,327,"사기 %d"%p.mood,16,FAINT)
	label(290,327,"마력   %.1f"%p.mana,17,BLUE)
	label(391,327,"기술   %d"%p.known.size(),17,MINT)
	attributes(p,59,372,115)
	line_at(60,545,445)
	label(59,561,"출전 무기   /   숙련도 · 적성",17,GOLD)
	for i in 8:
		var w=S.WEAPONS.keys()[i]
		var hint="?" if p.seen[w]<2 else (("유망" if p.apt[w] in ["A","S"] else "보통") if p.seen[w]<5 else p.apt[w])
		btn(58+i%2*230,600+int(i/2.0)*45,217,39,"%s   %.1f   ·   %s"%[S.WEAPONS[w],p.levels[w],hint],func(): p.weapon=w; commit(),2 if p.weapon==w else 0,16)
	box(548,255,856,538)
	label(574,273,"주간 수업",22,WHITE,-1,0,true)
	for i in 4:
		btn(848+i*132,274,121,39,["균형 과정","무기 집중","마법 집중","적성 탐색"][i],func(): s.schedule(p,["balanced","focus","magic","scout"][i]); commit(); info("남은 학년의 시간표를 변경했습니다"),0,16)
	var start=int((g.week-1)/13.0)*13
	for j in 13:
		var k=start+j
		var x=572+(j%7)*116
		var y=334+int(j/7.0)*70
		var disabled=k<g.week-1 or j==12
		var hot=not disabled and hotspot(x,y,108,61,func(): lesson=k)
		box(x,y,108,61,BG if disabled else (TILE if hot or lesson==k else INK),GOLD if lesson==k else EDGE)
		center(x,y+4,108,"%02d주"%(k+1),14,GOLD if lesson==k else FAINT)
		center(x,y+26,108,course_name(p.plan[k]) if j<12 else "분기 실습",16,FAINT if k<g.week-1 else (RED if j==12 else WHITE))
	if not exam:
		label(574,480,"%d주 수업 변경"%(lesson+1),17,GOLD)
		label(800,480,"선택한 주의 수업만 바뀝니다. 무기 변경은 왼쪽에서 선택하세요.",15,FAINT)
		var keys=S.WEAPONS.keys()+S.COURSES.keys()
		for i in keys.size():
			var k=keys[i]
			btn(572+(i%8)*102,517+int(i/8.0)*46,96,40,S.WEAPONS.get(k,S.COURSES.get(k)),func(): p.plan[lesson]=k; commit(),2 if p.plan[lesson]==k else 0,15)
	else:
		label(575,494,S.AREAS.values()[int(g.week/13.0)-1]+"   /   분기 실습",24,GOLD)
		label(575,539,"세 명이 함께 모든 무리를 토벌하세요. 실패 시 보충 훈련 후 재도전합니다.",18)
		if g.attempt: label(575,575,"보충 훈련 %d회 적용"%g.attempt,16,MINT)
	line_at(572,617,804)
	label(574,633,"출전 전술",17,GOLD)
	for j in 4:
		var t=S.TACTICS.keys()[j]
		btn(690+j*173,629,163,41,S.TACTICS[t],func(): p.tactic=t; commit(),2 if p.tactic==t else 0,17)
	for j in 3:
		var ids=p.slots.get(p.weapon,[]) if j<2 else p.slots.get("magic",[])
		var idx=j if j<2 else 0
		var x=574+j*183
		if idx<ids.size():
			var skill=s.skills[ids[idx]]
			icon(skill,x,713,40)
			label(x+50,717,skill.name,16,WHITE,123)
		else: label(x,716,"빈 "+("마법" if j==2 else "무기")+" 슬롯",16,FAINT)
	btn(1133,705,243,54,"기술 도감 · 장착",func(): go("skills"),3)
	label(37,818,"최근 소식",16,GOLD)
	label(37,848,g.log.front(),17,FAINT,740)
	btn(815,818,223,60,"기록 보기",func(): archive_tab=1; go("archive"))
	btn(1055,818,349,60,"분기 실습 출전" if exam else "이번 주 진행    >",func():
		if exam: go("start_battle")
		else:
			s.advance()
			home()
			commit()
			if s.notes: info("   /   ".join(s.notes).left(64)),1,21)

func catalogue():
	school_header("기술 도감   /   230")
	student_tabs()
	var p=g.group[who]
	label(846,148,"획득   %d   /   230"%p.known.size(),19,MINT)
	label(846,185,"집중 훈련   "+(s.skills[p.focus].name if p.focus else "미지정"),16,FAINT)
	btn(1203,153,200,54,"원장실",func(): home(),3)
	var groups=S.WEAPONS.merged(S.MAGIC)
	for i in 16:
		var key=groups.keys()[i]
		btn(36+(i%8)*172,252+int(i/8.0)*46,161,40,groups[key],func(): element=key; page=0,2 if key==element else 0,17)
	var skills=s.skills.values().filter(func(a): return a.element==element)
	skills.sort_custom(func(a,b): return a.need<b.need)
	for i in 5:
		if page*5+i>=skills.size(): break
		var a=skills[page*5+i]
		var known=a.id in p.known
		var equipped=a.id in p.slots.get(a.group,[])
		var y=365+i*89
		box(36,y,1368,80,PANEL,MINT if equipped else EDGE)
		icon(a,51,y+14,52)
		label(121,y+8,a.name,19,GOLD,-1,0,true)
		label(121,y+42,"재사용 %d초"%a.cd,15,FAINT)
		var progress=p.xp.get(a.id,0)
		var need=("마력" if a.group=="magic" else "숙련")+" %.1f"%a.level
		label(306,y+8,course_name(a.get("school",a.group))+"    /    "+need+"    /    "+a.attr+" %d 이상 가속    /    "%a.bonusAt+("습득 완료" if known else "%d / %d"%( [progress,a.need] )),16,MINT if known else BLUE)
		label(306,y+41,a.desc,15,FAINT,886)
		btn(1215,y+15,172,50,("해제" if equipped else "장착") if known else ("집중 해제" if p.focus==a.id else "집중 훈련"),func():
			if known:
				var slots=p.slots[a.group]
				if equipped: slots.erase(a.id)
				else:
					if slots.size()>=(1 if a.group=="magic" else 2): slots.pop_front()
					slots.append(a.id)
					if a.group!="magic": p.weapon=a.group
			else: p.focus="" if p.focus==a.id else a.id
			commit(),2 if equipped or p.focus==a.id else 0,17)
	pages(36,832,290,ceili(skills.size()/5.0))
	label(372,840,"무기 2개와 마법 1개를 장착합니다. 집중 훈련을 지정하면 해당 수업에서 습득이 빨라집니다.",17,FAINT)

func admin():
	school_header("시설 관리")
	for i in 3:
		var x=36+i*462
		box(x,172,444,467)
		draw_texture_rect_region(BACK,Rect2(x+1,173,442,166),Rect2(732+i*280,100+i*149,510,192))
		label(x+29,371,["연무장","의무실","도서관"][i],26,GOLD,-1,0,true)
		label(x+273,373,"Lv. %d  /  3"%g.build[i],19,FAINT)
		label(x+29,436,["훈련 능력치 성장 확률 +10%","주간 피로 -1  ·  휴식 회복 +6","기술 훈련 진도 +2"][i],18)
		var cost=(g.build[i]+1)*60
		btn(x+29,535,385,61,"최고 단계" if g.build[i]==3 else "증축    %d G"%cost,func(): g.build[i]+=1; g.gold-=cost; commit(),1 if g.build[i]<3 and g.gold>=cost else -1)
	btn(1102,798,302,63,"원장실",func(): home(),3)

func archive():
	school_header("세계와 졸업생")
	for i in 4:
		var x=36+i*346
		box(x,139,330,136)
		label(x+19,151,S.AREAS.values()[i],20,WHITE,-1,0,true)
		label(x+19,192,"위험도    %d  /  5"%g.world[i],16,FAINT)
		for j in 5: marker(x+179+j*27,205,RED if g.world[i]>j else EDGE,7)
		label(x+19,231,"교역 %d    /    신뢰 %d"%[g.trade[i],g.trust[i]],16,BLUE)
	for i in 2:
		btn(36+i*240,293,226,48,["졸업생 명부","운영 일지"][i],func(): archive_tab=i; page=0,2 if archive_tab==i else 0)
	label(600,302,"독립 달성" if g.quota>=4 else "왕립 길드 우선 공급   %d / 4"%g.quota,19,GOLD)
	var items=g.alumni if archive_tab==0 else g.log
	if items.is_empty(): label(36,409,"첫 기수가 졸업하면 이곳에서 근황을 확인할 수 있습니다.",19,FAINT)
	for i in 6:
		if page*6+i>=items.size(): break
		var row=items[page*6+i]
		var y=365+i*70
		box(36,y,1368,64)
		if archive_tab==1: label(60,y+17,row,17,WHITE,1313)
		else:
			hero(row.p,84,y+57,1.1)
			label(145,y+16,row.p.name,19,GOLD)
			label(364,y+17,S.PATHS.get(row.path,"자유 모험가"),18,BLUE)
			label(621,y+16,row.history[0],17)
			btn(1216,y+10,161,43,"활동 이력",func(): pick=page*6+i; mode="alumnus")
	pages(36,831,260,maxi(1,ceili(items.size()/6.0)))
	btn(1133,818,270,57,"원장실",func(): home(),3)
	if mode=="alumnus":
		buttons.clear()
		draw_rect(Rect2(0,0,1440,900),Color(0,0,0,0.7))
		var a=g.alumni[pick]
		box(376,103,688,694)
		label(423,147,a.p.name+"  ·  "+S.PATHS.get(a.path,"자유 모험가"),24,GOLD)
		for i in mini(12,a.history.size()): label(425,210+i*38,a.history[i],17)
		btn(429,702,579,51,"명부로",func(): mode="archive")

func incident():
	var e=g.event
	school_header("길드 속보" if e.has("region") else "교내 안건")
	box(143,156,1154,672)
	label(199,198,e.title,31,GOLD,-1,0,true)
	var lines=PackedStringArray()
	var line=""
	for word in e.story.split(" "):
		if FONT.get_string_size(line+" "+word,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x>1035:
			lines.append(line)
			line=""
		line+=(" " if line else "")+word
	lines.append(line)
	for i in lines.size(): label(199,269+i*38,lines[i],21)
	for i in 2:
		var a=e.choices[i]
		var desc=[]
		var keys={"gold":"자금","danger":"위험도","trade":"교역","trust":"신뢰","renown":"명성","fatigue":"피로","mood":"사기","strength":"근력","mana":"마력"}
		for k in keys:
			if a.get(k,0): desc.append(keys[k]+" %+d"%(signi(int(a[k])) if k=="danger" else a[k]))
		var yy=425+i*118
		var hot=false
		var valid=g.gold+a.get("gold",0)>=0
		if valid:
			hot=hotspot(199,yy,1038,100,func(): s.resolve_event(i); home(); commit())
		box(199,yy,1038,100,TILE if hot else PANEL,GOLD if hot else EDGE)
		label(227,yy+12,a.name,21,WHITE if valid else FAINT)
		label(228,yy+55,"     /     ".join(desc),17,MINT if valid else RED)
	btn(199,690,1038,67,"상황을 지켜본다"+("     /     위험도 +1" if e.has("region") else ""),func(): s.resolve_event(2); home(); commit(),0,18)

func graduation():
	school_header("졸업식   /   진로 계약")
	var p=g.group[g.paths.size()]
	box(36,157,530,682)
	hero(p,274,447,5)
	center(36,492,530,p.name,34,GOLD,true)
	center(36,558,530,"%s 숙련 %.1f    ·    기술 %d개"%[S.WEAPONS[p.weapon],p.levels[p.weapon],p.known.size()],19)
	center(36,620,530,"종합 점수 %d    /    재능   "%p.merit+p.talent,19,MINT)
	center(36,745,530,"%d번째 졸업생   /   3"%(g.paths.size()+1),17,FAINT)
	label(617,177,"독립 아카데미" if g.quota>=4 else "왕립 길드 우선권    %d / 4"%g.quota,27,GOLD)
	label(617,241,"독립 전에는 성적 상위 두 명과 왕립 길드가 우선 계약합니다.",18,FAINT)
	for i in 5:
		var path=S.PATHS.keys()[i]
		var rule=["1년 계약   +40 G","1년 이적   +%d G"%(90+p.known.size()),"1년 이적   +%d G"%(75+p.known.size()),"후배의 훈련 효율 +4%","원정 동행 및 정기 수익"][i]
		btn(615,314+i*88,787,68,S.PATHS[path]+"        /        "+rule,func(): s.assign(path); home(); commit(),0 if path in s.choices() else -1,20)
