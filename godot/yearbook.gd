extends "res://office.gd"

const Book = preload("res://milestones.gd")

# The draft stays local. Losing focus or leaving the contract page never
# assigns a student. The school's choices are checked again at confirmation.
var book_person={}
var book_draft={}
var book_section=0
var book_page=0

func _draft(p,path):
	if not is_same(p,book_person) or book_draft.get("path")!=path:
		book_person=p
		book_draft=Book.snapshot(p,g.year,path,g.paths.size()+1,s.choices().size()==1)
	return book_draft

func _open_contract(p):
	var choices=s.choices()
	var wish=S.Advising.career(p)
	_draft(p,wish if wish in choices else choices[0])
	pick=1

func _confirm_contract(p,path):
	if g.week!=53 or g.paths.size()>=g.group.size() or not is_same(g.group[g.paths.size()],p) or path not in s.choices():
		return
	s.assign(path)
	book_person={}
	book_draft={}
	home()
	commit()

func graduation():
	var p=g.group[g.paths.size()]
	if pick==1 and book_draft.get("path","") not in s.choices(): _open_contract(p)
	var report=_draft(p,book_draft.path if pick==1 else "")
	header("졸업식", "성적 %d위   ·   진로 계약"%report.rank if pick==1 else "겨울 실습 완료   ·   한 해 돌아보기")
	_diploma(p,report)
	if pick==1:
		_paths(p,report)
	else:
		_highlights(report)
		label(36,819,"성적순으로 진로를 정합니다.    %d명 중 %d명 계약 완료"%[g.group.size(),g.paths.size()],20,FAINT)
		btn(1014,794,390,76,p.name+" 진로 살펴보기",func(): _open_contract(p),1,22)

func _diploma(p,r):
	box(36,139,395,627,PANEL,Color("40566b"))
	glyph("crest",75,181,32,MINT)
	label(109,163,"제%d기 졸업   ·   성적 %d위"%[r.year,r.rank],20,WHITE,-1,0,true)
	var actor={"weapon":r.weapon,"face":p.face}
	hero(actor,210,328,2.9)
	center(45,342,378,p.name,30,GOLD,true)
	center(45,393,378,"%s  ·  종합 점수 %d"%[p.talent,r.merit],18,FAINT)
	line_at(60,442,346)
	var start=r.entry.get("levels",{}).get(r.weapon)
	label(61,461,S.WEAPONS[r.weapon]+" 숙련도",18,WHITE)
	label(176,458,"%.1f  →  %.1f"%[start,r.levels[r.weapon]] if start!=null else "%.1f"%r.levels[r.weapon],20,MINT,228,2,true)
	plot(r,68,512,330,54,MINT)
	label(61,584,"입학" if r.trend.size()==53 else "기록 시작",15,FAINT)
	label(265,584,"졸업",15,FAINT,139,2)
	line_at(60,620,346)
	var learned="기술 %d개"%r.skills
	if r.entry.has("skills"): learned+="  (+%d)"%r.skills_delta
	label(61,636,learned,18,WHITE)
	label(263,636,"마력 %.1f"%r.mana,18,BLUE,142,2)
	var best=""
	for stat in r.entry.get("stats",{}):
		var delta=r.stats[stat]-r.entry.stats[stat]
		if delta>0 and (not best or delta>r.stats[best]-r.entry.stats[best]): best=stat
	if best:
		label(61,674,"가장 큰 성장    %s  %d → %d"%[best,r.entry.stats[best],r.stats[best]],18,MINT)
	else: label(61,674,"입학 당시 능력치 기록 없음" if not r.entry.has("stats") else "기초 능력 유지",17,FAINT)
	label(61,714,"고유기   "+r.ultimate if r.ultimate else "희망   "+S.PATHS[r.wish],18,GOLD,342)

func _highlights(r):
	box(453,139,951,248,PANEL)
	label(480,159,"네 학기의 발자취",22,WHITE,-1,0,true)
	for i in 4:
		var y=210+i*42
		label(482,y,Book.TERMS[i]+" 학기",18,MINT)
		label(604,y,r.terms[i],18,WHITE,623)
		if (i+1)*13 in r.get("honors",[]):
			label(1228,y,"심화 수료",18,GOLD,136,2,true)
	box(453,403,951,163,PANEL)
	label(480,419,"기억에 남을 전투",21,WHITE,-1,0,true)
	label(991,420,"출전 %d회    ·    승리 %d회"%[r.battles,r.wins],18,MINT,380,2)
	if r.battle:
		label(481,467,r.battle.date+("    승리" if r.battle.won else "    패배"),17,FAINT,881)
		label(481,507,r.battle.text,20,WHITE,880)
	else: label(481,480,"개인 전투가 기록되지 않았습니다.",18,FAINT)
	box(453,582,951,184,PANEL)
	var met=r.reviews.filter(func(row): return row.state=="met").size()
	label(480,598,"상담 회고",21,WHITE,-1,0,true)
	label(742,601,"목표 달성 %d회    ·    신뢰 %d    ·    희망  %s"%[met,r.trust,S.PATHS[r.wish]],18,BLUE,630,2)
	if r.reviews:
		var review=r.reviews.front()
		label(481,647,"%02d주   ·   %s   /   %s"%[review.week,review.title,{"met":"달성","listen":"경청","miss":"미달성"}[review.state]],18,MINT,885)
		label(481,691,"“"+review.reply+"”",19,WHITE,880)
	else:
		label(481,647,"마친 상담이 없습니다.",17,FAINT)
		label(481,691,"“"+S.Advising.DREAMS[r.wish]+"”",19,WHITE,880)

func _paths(p,r):
	var choices=s.choices()
	var headline="독립 아카데미   ·   모든 진로를 선택할 수 있습니다."
	if choices.size()==1: headline="왕립 길드 우선 계약   ·   독립까지 %d명 남았습니다."%(4-g.quota)
	elif g.quota<4: headline="왕립 우선 계약 완료   ·   이번 기수의 세 번째 학생은 다른 길드로 이적합니다."
	label(462,141,headline,19,GOLD,936,0,true)
	label(462,183,"희망 진로    "+S.PATHS[r.wish]+"     /     다른 진로를 선택해도 불이익은 없습니다.",18,FAINT,940)
	for i in S.PATHS.size():
		var path=S.PATHS.keys()[i]
		var rule=["1년 계약    +40 G","1년 이적    +%d G"%(90+p.known.size()),"1년 이적    +%d G"%(75+p.known.size()),"후배 훈련 효율 +4%  (합산 최대 20%)","원정 동행   ·   4주마다 8 G"][i]
		var y=232+i*67
		var allowed=path in choices
		var selected=path==r.path
		var hot=allowed and hotspot(454,y,950,58,func(): _draft(p,path))
		var tint=MINT if selected else WHITE if allowed else FAINT
		box(454,y,950,58,Color("1b403d") if selected else TILE if hot else PANEL if allowed else INK,MINT if selected else EDGE)
		label(480,y+13,S.PATHS[path],19,tint,200,0,selected)
		label(706,y+14,rule,18,tint,470)
		if path==r.wish: label(1153,y+14,"희망",18,GOLD)
		label(1218,y+14,"선택" if selected else "가능" if allowed else "제한",17,tint,154,2)
	_remarks(r)
	btn(36,794,275,76,"한 해 돌아보기",func(): pick=0,0,21)
	btn(1014,794,390,76,S.PATHS[r.path]+" 계약 확정",func(): _confirm_contract(p,r.path),1,21)

func _remarks(r):
	box(453,586,951,180,PANEL)
	label(480,604,"졸업 소감",20,WHITE,-1,0,true)
	label(710,606,"희망  "+S.PATHS[r.wish]+"    /    계약  "+S.PATHS[r.path],18,MINT if r.matched else GOLD,656,2)
	paragraph(481,655,"“"+r.quote+"”",878,20,WHITE,36)

func archive():
	if mode!="alumnus":
		book_section=0
		book_page=0
		super.archive()
		return
	var a=g.alumni[pick]
	var r=a.get("yearbook",{})
	header("졸업생 명부",a.p.name+"   /   현재  "+S.PATHS.get(a.path,"자유 모험가"))
	if r:
		_diploma(a.p,r)
		if book_section==0:
			_highlights(r)
		else:
			_history(a,453,139,951,5)
			_remarks(r)
		btn(347,794,348,76,"계약과 활동 이력" if book_section==0 else "한 해 돌아보기",func(): book_section=1-book_section; book_page=0,2,20)
	else:
		box(36,139,395,627,PANEL)
		hero(a.p,199,365,4.0)
		center(43,409,381,a.p.name,26,GOLD,true)
		center(43,476,381,"이전 버전 졸업생",20,FAINT)
		paragraph(68,550,"졸업 당시의 성장과 소감은 저장되지 않았습니다. 기존 활동 이력과 개인 전투 기록을 볼 수 있습니다.",329,18,FAINT,33)
		_history(a,453,139,951,8)
	btn(36,794,278,76,"명부로",func(): mode="archive",0,21)
	btn(1052,794,352,76,"개인 전투 기록",func(): past_member=a.p; history_page=0; go("records"),3,20)

func _history(a,x,y,width,count):
	box(x,y,width,428 if count==5 else 627,PANEL)
	label(x+26,y+22,"졸업 이후 활동",22,WHITE,-1,0,true)
	var entries=a.history.slice(book_page*count,(book_page+1)*count)
	var pages_count=maxi(1,ceili(a.history.size()/float(count)))
	btn(x+width-239,y+13,59,55,"‹",func(): book_page-=1,0 if book_page>0 else -1,24)
	center(x+width-180,y+26,94,"%d / %d"%[book_page+1,pages_count],17,FAINT)
	btn(x+width-86,y+13,59,55,"›",func(): book_page+=1,0 if book_page+1<pages_count else -1,24)
	for i in entries.size():
		line_at(x+26,y+88+i*65,width-52)
		label(x+27,y+105+i*65,entries[i],19,WHITE,width-58)
