extends "res://counsel.gd"

func school_header(text):
	header(text,"%s 학기    /    %02d주 · 52주"%[["봄","여름","가을","겨울"][mini(3,int((g.week-1)/13.0))],mini(g.week,52)])

func student_tabs():
	for i in 3:
		var p=g.group[i]
		var x=36+i*264
		var hot=hotspot(x,136,249,96,func():
			who=i
			if mode=="skills": element="learned"; page=0; edit_slot=-1; pending_skill="")
		box(x,136,249,96,TILE if who==i or hot else PANEL,GOLD if who==i else EDGE)
		hero(p,x+46,220,1.7)
		label(x+97,149,p.name,20,WHITE,-1,0,true)
		label(x+97,183,"회복 중" if p.injury else S.WEAPONS[p.weapon]+"  ·  피로 %d"%p.fatigue,16,RED if p.injury or p.fatigue>=78 else FAINT)
		bar(x+97,215,126,4,p.fatigue/100.0,GOLD)

func manage_student():
	var exam=g.week%13==0
	var p=g.group[who]
	school_header("학생 관리")
	student_tabs()
	btn(838,136,178,96,"4주 시간표",func(): go("pattern"))
	btn(1028,136,178,96,"학생 상담",func(): go("counsel"))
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
	btn(352,552,153,38,"속성별 재능",func(): go("affinity"),3,16)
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
	var ids=p.decks[p.weapon]
	label(574,682,"액티브    %d / 3"%ids.size(),15,FAINT)
	for j in 3:
		var x=574+j*154
		if j<ids.size():
			var skill=s.skills[ids[j]]
			icon(skill,x,721,34)
			label(x+43,727,skill.name,15,WHITE,110)
		else:
			box(x,721,34,34,INK,EDGE)
			center(x,727,34,j+1,15,FAINT)
			label(x+42,727,"빈 슬롯",15,FAINT)
	var entry=Loadout.TRAITS[p.passive]
	label(1041,682,"패시브",15,MINT)
	icon(s.skills[entry.icon],1041,721,34)
	label(1085,727,entry.name,15,MINT,116)
	btn(1213,701,163,58,"기술과 특성",func(): go("skills"),3)
	label(37,818,"최근 소식",16,GOLD)
	label(37,848,g.log.front(),17,FAINT,492)
	btn(548,818,255,60,research_banner(p),func(): go("research"),3,16)
	btn(815,818,223,60,"기록 보기",func(): archive_tab=1; go("archive"))
	btn(1055,818,349,60,"분기 실습 출전" if exam else "이번 주 진행    >",func():
		if exam: go("prepare")
		else:
			s.advance()
			home()
			commit()
			if s.notes: info("   /   ".join(s.notes).left(64)),1,21)

func deck_choice(p,id):
	var deck=p.decks[p.weapon]
	var index=edit_slot if edit_slot>=0 else deck.size()
	if id in deck and edit_slot<0: index=0
	if index>=3:
		pending_skill="" if id==pending_skill else id
		return
	pending_skill=""
	if Loadout.equip(p,s.skills,id,index):
		edit_slot=-1
		commit()
	else: info("해당 무기를 원장실에서 먼저 선택하세요.")

func deck_panel(p):
	var deck=p.decks[p.weapon]
	box(36,251,412,625)
	label(58,268,"액티브   %d / 3"%deck.size(),21,GOLD,-1,0,true)
	label(276,274,S.WEAPONS[p.weapon]+" 장착 중",16,BLUE,149,2)
	label(58,312,"발동할 수 있는 기술 중 위쪽을 먼저 사용합니다.",15,FAINT)
	for i in 3:
		var y=354+i*79
		var filled=i<deck.size()
		var hot=hotspot(56,y,371,70,func():
			if pending_skill:
				edit_slot=i
				deck_choice(p,pending_skill)
				return
			edit_slot=-1 if edit_slot==i else mini(i,deck.size())
			element="learned"
			page=0)
		box(56,y,371,70,TILE if hot else INK,GOLD if i==edit_slot else EDGE)
		center(57,y+21,42,"%02d"%(i+1),16,GOLD)
		if filled:
			var skill=S.Affinity.adapt(p,s.skills[deck[i]])
			icon(skill,103,y+13,44)
			label(162,y+7,skill.name,17,WHITE,194,0,true)
			label(162,y+36,S.WEAPONS.get(skill.element,S.MAGIC.get(skill.element,""))+"   ·   재사용 %s초"%skill.cd,14,FAINT)
			btn(357,y+15,59,40,"해제",func(): deck.remove_at(i); edit_slot=-1; pending_skill=""; commit(),0,14)
		else: label(103,y+21,"빈 슬롯   ·   기술 선택",16,FAINT)
	if pending_skill:
		label(58,591,s.skills[pending_skill].name+" 배치   ·   왼쪽에서 교체할 자리를 고르세요.",14,GOLD)
	else: label(58,591,"교체할 자리를 고르고 오른쪽에서 기술을 선택하세요." if edit_slot<0 else "%d번 교체 중   ·   같은 자리를 누르면 취소"%(edit_slot+1),14,GOLD if edit_slot>=0 else FAINT)
	line_at(59,631,364)
	var entry=Loadout.TRAITS[p.passive]
	var enabled=Loadout.compatible(deck,s.skills,p.passive)
	label(59,650,"패시브   1 / 1",19,MINT,-1,0,true)
	var suggested=Loadout.suggested(p,s.skills)
	if suggested and suggested!=deck:
		btn(199,644,106,40,"연계 장착",func():
			p.decks[p.weapon]=suggested
			edit_slot=-1
			pending_skill=""
			commit(),3,15)
	btn(315,644,110,40,"특성 변경",func(): element="traits"; page=0; edit_slot=-1; pending_skill="",2,15)
	icon(s.skills[entry.icon],60,705,43)
	label(120,702,entry.name,19,WHITE,-1,0,true)
	label(120,731,"발동 조건 충족 가능" if enabled else "연계 기술 장착 권장",14,MINT if enabled else GOLD)
	paragraph(59,774,entry.effect,357,16,FAINT,23)

func trait_row(p,key,y):
	var data=Loadout.TRAITS[key]
	var owned=Loadout.compatible(p.known,s.skills,key)
	var equipped=key==p.passive
	var ready=Loadout.compatible(p.decks[p.weapon],s.skills,key)
	box(469,y,935,87,PANEL,MINT if equipped else EDGE)
	icon(s.skills[data.icon],486,y+18,49)
	label(553,y+8,data.name,18,GOLD,-1,0,true)
	label(749,y+10,("현재 조합과 연계 가능" if ready else "습득 완료  ·  "+data.need) if owned else "해금 조건   /   "+data.need,15,MINT if ready else FAINT)
	paragraph(554,y+36,data.effect,662,15,WHITE,20)
	btn(1234,y+18,151,50,"장착 중" if equipped else ("특성 선택" if owned else "미습득"),func():
		if Loadout.equip_passive(p,s.skills,key): commit(),2 if equipped else (0 if owned else -1),16)

func skill_row(p,a,y):
	var known=a.id in p.known
	var deck=p.decks[p.weapon]
	var equipped=a.id in deck
	var valid=a.group in [p.weapon,"magic"]
	var hot=hotspot(469,y,750,87,func(): module_id=a.id; mode="module")
	box(469,y,935,87,TILE if hot else PANEL,GOLD if hot else (MINT if equipped else EDGE))
	icon(a,486,y+18,49)
	label(552,y+8,a.name,18,GOLD,174,0,true)
	var progress=p.xp.get(a.id,0)
	var need=("마력" if a.group=="magic" else "숙련")+" %.1f"%a.level
	var right=course_name(a.get("school",a.group))+"   ·   "+need+"   ·   "+a.attr+" %d 이상 가속   ·   "%a.bonusAt+("%d / %d"%[progress,a.need])
	if known:
		var tag=S.WEAPONS.get(a.element,S.MAGIC.get(a.element,""))
		if a.group=="magic": tag+=" "+S.Affinity.hint(p,a.element)
		right=tag+"   /   재사용 %s초   /   기술 숙련 %d"%[S.Affinity.adapt(p,a).cd,p.chronicle.mastery.get(a.id,0)]
		if Loadout.supports(a,p.passive): right+="    /    "+Loadout.TRAITS[p.passive].name+" 연계"
	label(727,y+10,right,14,MINT if known else BLUE,487)
	paragraph(552,y+37,a.desc,662,15,FAINT,20)
	if not known:
		btn(1234,y+18,151,50,"집중 해제" if p.focus==a.id else "집중 훈련",func(): p.focus="" if p.focus==a.id else a.id; commit(),2 if p.focus==a.id else 0,16)
		return
	if not valid:
		btn(1234,y+18,151,50,S.WEAPONS[a.group]+" 필요",func(): pass,-1,16)
		return
	var text="장착"
	if edit_slot>=0: text="%d번에 배치"%(edit_slot+1)
	elif equipped: text="1순위" if deck[0]==a.id else "맨 위로"
	elif deck.size()==3: text="취소" if pending_skill==a.id else "교체"
	btn(1234,y+18,151,50,text,func(): deck_choice(p,a.id),2 if equipped else 0,16)

func catalogue():
	school_header("기술과 특성")
	student_tabs()
	var p=g.group[who]
	label(839,146,"습득한 기술   %d / 230"%p.known.size(),19,MINT)
	label(839,183,"집중 훈련   "+(s.skills[p.focus].name if p.focus else "미지정"),16,FAINT)
	btn(1204,153,200,54,"원장실",func(): home(),3)
	deck_panel(p)
	var groups=S.WEAPONS.merged(S.MAGIC)
	var learned=element=="learned"
	var traits=element=="traits"
	var browsing=not (learned or traits)
	for i in 3:
		btn(469+315*i,251,305,48,["장착 가능","기술 도감","패시브 특성"][i],func():
			element=["learned",p.weapon,"traits"][i]
			edit_slot=-1
			pending_skill=""
			page=0,2 if [learned,browsing,traits][i] else 0,17)
	var count=5
	var start_y=355
	var items=[]
	if browsing:
		for i in 16:
			var key=groups.keys()[i]
			btn(469+(i%8)*118,316+int(i/8.0)*44,108,37,groups[key]+(" "+S.Affinity.hint(p,key) if key in S.MAGIC else ""),func(): element=key; page=0,3 if key==element else 0,16)
		items=s.skills.values().filter(func(a): return a.element==element)
		items.sort_custom(func(a,b): return a.need<b.need)
		count=4
		start_y=417
	elif traits:
		items=Loadout.TRAITS.keys()
		label(471,312,"관련 기술을 배우면 새 특성이 열립니다. 특성은 무기를 바꿔도 유지됩니다.",16,FAINT)
	else:
		items=p.known.filter(func(id): return s.skills[id].group in [p.weapon,"magic"]).map(func(id): return s.skills[id])
		label(471,312,"기술을 누르면 발동 조건과 효과를 볼 수 있습니다. 조합은 무기별로 저장됩니다.",16,FAINT)
		if not items: label(471,400,"아직 배운 기술이 없습니다. 도감에서 집중할 기술을 고르세요.",18,GOLD)
	for i in count:
		if page*count+i>=items.size(): break
		var item=items[page*count+i]
		if traits: trait_row(p,item,start_y+i*94)
		else: skill_row(p,item,start_y+i*94)
	pages(789,835,296,maxi(1,ceili(items.size()/float(count))))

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
			label(621,y+16,row.history[0],17,WHITE,420)
			label(1050,y+16,"희망  "+S.PATHS[S.Advising.career(row.p)]+"   ·   신뢰 %d"%row.p.advice.trust,16,MINT,330,2)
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
		btn(429,702,289,51,"개인 전투 기록",func(): past_member=a.p; history_page=0; go("records"),3)
		btn(732,702,276,51,"명부로",func(): mode="archive")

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
	center(36,680,530,"희망  "+S.PATHS[S.Advising.career(p)]+"   ·   신뢰 %d"%p.advice.trust,19,BLUE)
	center(36,745,530,"%d번째 졸업생   /   3"%(g.paths.size()+1),17,FAINT)
	label(617,177,"독립 아카데미" if g.quota>=4 else "왕립 길드 우선권    %d / 4"%g.quota,27,GOLD)
	label(617,241,"독립 전에는 성적 상위 두 명과 왕립 길드가 우선 계약합니다.",18,FAINT)
	for i in 5:
		var path=S.PATHS.keys()[i]
		var rule=["1년 계약   +40 G","1년 이적   +%d G"%(90+p.known.size()),"1년 이적   +%d G"%(75+p.known.size()),"후배의 훈련 효율 +4%","원정 동행 및 정기 수익"][i]
		btn(615,314+i*88,787,68,S.PATHS[path]+"        /        "+rule,func(): s.assign(path); home(); commit(),0 if path in s.choices() else -1,20)

func affinity_panel(p):
	buttons.clear()
	draw_rect(Rect2(0,0,1440,900),Color(0.01,0.02,0.06,0.83))
	box(187,87,1066,724,PANEL,EDGE)
	label(231,122,p.name+"   /   속성별 재능",26,GOLD,-1,0,true)
	label(232,175,"관련 수업이나 실전으로 한 번 관찰하면 단서가 생기고, 세 번 관찰하면 등급이 드러납니다.",17,FAINT)
	var columns=[250,398,547,674,801,934,1094]
	for i in columns.size():
		label(columns[i],230,["속성","수업","관찰","재능","습득","마나 소모","재사용"][i],16,BLUE)
	for i in 8:
		var key=S.MAGIC.keys()[i]
		var y=276+i*49
		var spells=s.skills.values().filter(func(a):return a.element==key)
		var n=spells.filter(func(a):return a.id in p.known).size()
		var course=S.Affinity.COURSES.keys().filter(func(k):return key in S.Affinity.COURSES[k]).front()
		var grade=S.Affinity.hint(p,key)
		var known=grade in S.Affinity.MANA
		if i%2==0: draw_rect(Rect2(226,y-8,988,45),INK)
		icon(spells.front(),245,y-3,34)
		label(293,y,S.MAGIC[key],17,WHITE)
		label(398,y,S.COURSES[course],16,WHITE)
		label(547,y,"%d / 3"%mini(3,p.observations[key]),16,FAINT)
		label(674,y,grade,17,GOLD if grade in ["유망","S","A"] else WHITE,-1,0,true)
		label(801,y,"%d / %d"%[n,spells.size()],16,WHITE)
		label(934,y,"%d%%"%roundi(100*S.Affinity.MANA[grade]) if known else "—",16,MINT)
		label(1094,y,"%d%%"%roundi(100*S.Affinity.COOLDOWN[grade]) if known else "—",16,MINT)
	line_at(229,674,982)
	label(231,700,"재능이 높을수록 학습과 숙련이 빨라집니다. 수치는 기본값 대비 비율입니다.",16,FAINT)
	label(231,741,"도감에서 마법을 집중 훈련으로 지정하면 원정에서도 그 속성을 연습합니다.",16,BLUE)
	btn(1018,701,189,61,"학생 관리",func(): go("student"),3)
