extends RefCounted

const Advising = preload("res://advising.gd")
const Research = preload("res://research.gd")
const TERMS = ["봄","여름","가을","겨울"]

static func entry(p):
	return {"weapon":p.weapon,"levels":p.levels.duplicate(),"stats":p.stats.duplicate(),
		"mana":p.mana,"skills":p.known.size()}

static func _term(p,quarter):
	var weeks=0
	var learned=0
	var field=0
	var gains={}
	for row in p.get("studies",[]):
		if ceili(row.week/13.0)!=quarter: continue
		weeks+=1
		learned+=row.learned.size()
		field+=int(row.field)
		for key in row.gains:
			gains[key]=gains.get(key,0.0)+row.gains[key]
	return {"weeks":weeks,"learned":learned,"field":field,"gains":gains}

static func summary(p,quarter):
	var term=_term(p,quarter)
	if not term.weeks: return "저장된 교육 기록 없음"
	var best=""
	for key in term.gains:
		if best=="" or term.gains[key]>term.gains[best]: best=key
	var text="%d주 기록   ·   현장 %d주   ·   새 기술 %d개"%[term.weeks,term.field,term.learned]
	if best: text+="   ·   %s +%.1f"%[best,term.gains[best]]
	return text

static func _highlight(history):
	var best=-1
	var result={}
	for row in history:
		var feats=row.get("feats",{})
		var h=row.get("highlight",{})
		var kind=h.get("kind","")
		if feats.get("boss_finish",0): kind="boss"
		var score={"rescue":10,"boss":9,"guard":8,"clutch":7,"interrupt":6}.get(kind,1 if kind else 0)
		if score<=best: continue
		best=score
		var event=row.duplicate(true)
		if kind=="boss": event.highlight={"kind":"boss"}
		event.merge({"highlight":{},"casts":0,"damage":0,"healing":0})
		result={"date":row.date,"kind":kind,"text":Research.event_text(event),
			"ally":event.highlight.get("ally",""),"won":row.get("won",false)}
	return result

static func _reaction(report):
	var line=""
	if report.path==report.wish:
		line={"royal":"꿈꾸던 왕립 길드에서 제 실력을 시험할 날이 왔어요.",
			"north":"북부 길목을 지키는 꿈이 드디어 이뤄졌어요.",
			"east":"이제 직접 동쪽 유적에 남은 마법의 흔적을 찾으러 가요.",
			"teacher":"이제 제가 후배들의 첫 훈련을 맡게 됐어요.",
			"hero":"졸업하고도 아카데미 동료들과 현장에 나가게 됐어요."}[report.path]
	else:
		line={"royal":"왕립 길드를 향한 꿈은 간직할게요.",
			"north":"언젠가 북부 길목을 꼭 지키고 싶어요.",
			"east":"동쪽 유적을 탐사하고 싶은 마음은 여전해요.",
			"teacher":"언젠가 후배들을 가르치고 싶어요.",
			"hero":"아카데미 동료들과 다시 출전할 날을 기대해요."}.get(report.wish,"")
		line+=" "+{"royal":"우선 계약 기간에는 왕립 길드의 전술을 배워 올게요." if report.priority else "왕립 길드에서 큰 부대를 경험해 볼게요.",
			"north":"북부에서 귀환하는 사람들부터 안전하게 지킬게요.",
			"east":"동부 탐사단에서 유적을 읽는 법을 배울게요.",
			"teacher":"우선 후배들이 첫 실습을 무사히 마치도록 도울게요.",
			"hero":"지금은 후배들의 원정을 이끌어 볼게요."}[report.path]
	var memory=report.battle
	if memory.get("ally","") and memory.kind in ["rescue","guard"]:
		return "%s 곁으로 달려간 순간이 떠올라요. "%memory.ally+line
	if report.skills_delta>0: return "제가 기술을 %d개나 새로 익혔어요. "%report.skills_delta+line
	return line

# Freeze only facts needed for the diploma. Alumni may continue to fight,
# learn techniques and leave their guild without changing this record.
static func snapshot(p,year,path,rank,priority):
	var start=p.get("entry",{})
	var advice=p.get("advice",{})
	var reviews=advice.get("reviews",[])
	var chronicle=p.get("chronicle",{})
	var totals=chronicle.get("totals",{})
	var report={"honors":p.get("honors",[]).duplicate(),"year":year,"rank":rank,"path":path,"priority":priority,"wish":Advising.career(p),
		"trust":advice.get("trust",0),"reviews":reviews.duplicate(true),"weapon":p.weapon,
		"entry":start.duplicate(true),"levels":p.levels.duplicate(),"stats":p.stats.duplicate(),
		"skills":p.known.size(),"skills_delta":p.known.size()-start.get("skills",p.known.size()),
		"mana":p.mana,"merit":p.merit,"ultimate":p.get("ultimate",{}).get("name",""),
		"battles":totals.get("battles",0),"wins":totals.get("wins",0),
		"battle":_highlight(chronicle.get("history",[])),"terms":[]}
	if not start and p.get("trend",[]).size()==53:
		report.entry={"levels":p.trend.front().duplicate()}
	report.trend=p.get("trend",[]).map(func(t): return {p.weapon:t[p.weapon]})
	for i in 4: report.terms.append(summary(p,i+1))
	report.matched=report.path==report.wish
	report.quote=_reaction(report) if path else ""
	return report
