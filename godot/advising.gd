extends RefCounted
## One optional conversation per student per term. All observations are made
## at settlement, never by opening the panel or playing back a battle.

const START = {"동료애":"teacher", "용기":"hero", "공격성":"royal", "희생정신":"north"}
const DREAMS = {
	"teacher":"후배가 처음 기술을 익히는 순간을 함께하고 싶어요.",
	"hero":"졸업해도 이곳 동료들과 현장에 나가고 싶어요.",
	"royal":"가장 큰 길드에서 제 실력을 시험해 보고 싶어요.",
	"north":"북부 길목에서 돌아오는 사람들을 지키고 싶어요.",
	"east":"동쪽 유적에서 잠든 마법의 흔적을 찾고 싶어요."
}
const WEAPON = {"sword":"검","spear":"창","bow":"활","dagger":"단검","axe":"도끼","hammer":"망치","shield":"방패","staff":"지팡이"}
const SUBJECT = {"body":"체력 단련","drill":"전술 훈련","control":"마력 제어","spirit":"정령 교감","faith":"신앙 수련","rest":"휴식","trial":"교차 실습"}
const REPLIES = {
	"weapon":"이제 손이 먼저 움직여요. 다음 실습이 기다려져요.",
	"magic":"마력이 흐르는 길을 찾았어요. 이 감각을 잊지 않을게요.",
	"pair":"눈이 마주치면 어느 쪽으로 가야 할지 알겠어요.",
	"rest":"충분히 쉬고 나니 훈련에 다시 집중할 수 있었어요.",
	"explore":"직접 들어 보니 무기마다 다른 매력이 있네요.",
	"listen":"조금 더 제 속도로 해 볼게요. 들어 주셔서 고맙습니다."
}

static func initialise(p:Dictionary) -> Array[String]:
	if p.has("advice"): return []
	var personality=p.get("chronicle",{}).get("personality",{})
	var voice="동료애"
	for k in START:
		if personality.get(k,0)>personality.get(voice,0): voice=k
	var wish="east" if p.get("talent")=="마력" else START[voice]
	p.advice={"voice":voice,"wish":wish,"trust":45,"bonds":{},"memories":[],"request":{},
		"goal":{},"reviews":[],"term":0,"field":0,"last_week":0,"known":p.get("known",[]).size(),
		"injured":p.get("injury",0)>0,"fatigue":p.get("fatigue",0),"rests":0}
	return []

static func career(p:Dictionary) -> String:
	return p.get("advice",{}).get("wish","hero")

static func pending(p:Dictionary) -> bool:
	return not p.get("advice",{}).get("request",{}).is_empty()

static func status(p:Dictionary) -> String:
	if pending(p): return "상담 신청"
	var goal=p.get("advice",{}).get("goal",{})
	if not goal: return "상담 대기"
	match goal.state:
		"active": return "목표 %s/%d"%[str(goal.done),goal.need]
		"met": return "목표 달성"
		"miss": return "평가 완료"
	return "상담 완료"

static func _remember(a,week,kind,text,quote):
	a.memories.push_front({"week":week,"kind":kind,"text":text,"quote":quote})
	if a.memories.size()>16: a.memories.pop_back()

static func _bond(p,q):
	if not p.advice.bonds.has(q.id):
		p.advice.bonds[q.id]={"score":0,"week":0,"outings":0,"protected":0,"saved":0,"aid_week":0}
	return p.advice.bonds[q.id]

static func bond_name(score:int) -> String:
	if score>=65: return "단짝"
	if score>=30: return "전우"
	return "동기"

static func _bond_gain(p,q,amount,log):
	var b=_bond(p,q)
	var old=bond_name(b.score)
	b.score=mini(100,b.score+amount)
	if bond_name(b.score)!=old:
		p.mood=mini(100,p.mood+2)
		q.mood=mini(100,q.mood+2)
		log.append("%s · %s   관계 발전  /  %s  ·  두 사람 사기 +2"%[p.name,q.name,bond_name(b.score)])
	_bond(q,p).score=b.score

static func combat(g:Dictionary,units:Array,success:bool) -> Array[String]:
	var log:Array[String]=[]
	var party={}
	for u in units:
		if u.get("side",0)==0: party[u.id]=u
	var students=g.group.filter(func(p):return party.has(p.id))
	for i in students.size():
		var p=students[i]
		var u=party[p.id]
		var a=p.advice
		var h=u.get("highlight",{})
		var kind=h.get("kind","")
		var f=u.get("feats",{})
		var action="승리" if success else "패배"
		var note="피해 %d · 회복 %d"%[u.get("damage_done",0),u.get("healing_done",0)]
		var quote="동료들 위치를 살피면서 싸우는 법을 더 배우고 싶어요."
		if kind in ["guard","rescue"] and h.get("ally",""):
			note=h.ally+(" 구조" if kind=="rescue" else " 보호")
			quote="%s에게 달려간 순간엔 망설일 겨를도 없었어요."%h.ally
		elif u.get("hp",1)<=0:
			note="전투 중 쓰러짐"
			quote="다시 쓰러질까 봐 겁나요. 다음엔 조금 더 여유를 두고 싶어요."
		elif f.get("kills",0)>0:
			note="적 %d명 처치"%f.kills
			quote="제가 쓰러뜨린 적만 %d명이에요. 이 기세를 이어 가고 싶어요."%f.kills
		elif u.get("healing_done",0)>0:
			quote="상처가 아물고 다들 일어설 때가 제일 기뻐요."
		# Keep the strongest social moment visible across a multi-room trip.
		if not a.memories or a.memories[0].week!=g.week or kind in ["guard","rescue"] or a.memories[0].kind!="help":
			_remember(a,g.week,"help" if kind in ["guard","rescue"] else "battle",
				("길드 원정" if g.trip else "분기 실습")+" "+action+"  ·  "+note,quote)
			if kind in ["guard","rescue"]: a.memories.front().ally=h.get("ally","")
		a.field=g.week
		for j in range(i+1,students.size()):
			var q=students[j]
			var b=_bond(p,q)
			var other=_bond(q,p)
			# Extra rooms and exam retries cannot farm friendship or morale.
			if b.week!=g.week:
				b.week=g.week
				other.week=g.week
				b.outings+=1
				other.outings+=1
				_bond_gain(p,q,10,log)
			for pair in [[p,q,b,other],[q,p,other,b]]:
				var highlight=party[pair[0].id].get("highlight",{})
				if highlight.get("kind") not in ["guard","rescue"] or highlight.get("ally")!=pair[1].name: continue
				if pair[2].aid_week==g.week: continue
				pair[2].aid_week=g.week
				pair[2].protected+=1
				pair[3].saved+=1
				_bond_gain(pair[0],pair[1],12,log)
				_remember(pair[1].advice,g.week,"help",pair[0].name+"의 도움을 받음",
					"%s 덕분에 위기를 넘겼어요. 이번엔 제가 옆을 지켜 주고 싶어요."%pair[0].name)
				pair[1].advice.memories.front().ally=pair[0].name
	return log

static func _observe(p,week,skills):
	var a=p.advice
	var course=p.plan[week-1]
	if a.injured: course="rest"
	# Trials and forced recovery can differ from the original timetable.
	var entries=p.get("studies",[])
	var lesson=entries.back() if entries and entries.back().week==week else {}
	course=lesson.get("course",course)
	var gains=lesson.get("gains",{})
	if course=="rest": a.rests+=1
	if a.field!=week:
		var name=SUBJECT.get(course,WEAPON.get(course,"")+" 훈련")
		if lesson.get("planned")=="trial" and course in WEAPON: name="교차 실습 · "+name
		if course=="rest":
			var rest="부상 회복" if lesson.get("recovering",a.injured) else "휴식"
			_remember(a,week,"rest",rest+"  ·  피로 %d → %d"%[p.fatigue-lesson.get("fatigue",p.fatigue-a.fatigue),p.fatigue],
				"하루 푹 쉬니 머리가 맑아졌어요. 앞으로도 쉬는 날을 챙겨 주실래요?")
		elif lesson.get("learned",p.known.slice(a.known)):
			var skill=skills[p.known.back()].name if p.known.back() in skills else "새 기술"
			_remember(a,week,"learn",name+"  ·  "+skill+" 습득",
				"이번에 ‘%s’ 기술을 익혔어요. 실전에서 쓰려니 아직 긴장돼요."%skill)
		elif course in ["control","spirit","faith"]:
			_remember(a,week,"magic",name+"  ·  마력 %.1f  (+%.1f)"%[p.mana,gains.get("마력",0.0)],
				"%s 수업이 끝나도 손끝이 따뜻해요. 마법을 더 배워 볼까요?"%name)
		elif course in WEAPON:
			_remember(a,week,"weapon",name+"  ·  숙련도 %.1f  (+%.1f)"%[p.levels[course],gains.get(WEAPON[course],0.0)],
				["%s 시간에 발을 맞추기가 어려웠어요. 같이 연습할 친구가 있으면 좋겠어요.",
				"오늘 %s 중에 한 걸음 더 깊이 들어가 봤어요. 다음에는 현장에 나가 보고 싶어요.",
				"%s 기록을 봤어요. 다음에는 제가 어디까지 갈 수 있을지 궁금해요.",
				"%s 중에 친구들이 눈에 들어왔어요. 다들 무리하고 있지는 않을까요?"][START.keys().find(a.voice)]%name)
		else:
			var result="  ·  %s +%d"%[gains.keys()[0],gains.values()[0]] if gains else " 수업 참여"
			_remember(a,week,"study",name+result,
				"%s 수업을 들어 보니 배워 보고 싶은 게 더 많아졌어요."%name)
		a.memories[0].course=course
	a.known=p.known.size()
	a.injured=p.injury>0
	a.fatigue=p.fatigue

static func _propose(g,p,end):
	var a=p.advice
	var m=a.memories.front()
	for item in a.memories:
		if item.week<g.week-3: break
		if item.kind=="help" or (item.kind in ["battle","learn"] and m.kind not in ["battle","learn"]):
			m=item
			if item.kind=="help": break
	var other=g.group.filter(func(q):return q.id!=p.id)
	other.sort_custom(func(x,y):return a.bonds.get(x.id,{}).get("score",0)>a.bonds.get(y.id,{}).get("score",0))
	var q=other[0]
	if m.kind=="help":
		for peer in other:
			if m.get("ally")==peer.name: q=peer
	var together="과" if (q.name.unicode_at(q.name.length()-1)-0xac00)%28 else "와"
	var partner={"key":"pair","id":q.id,"title":q.name+together+" 함께 출전","hint":"길드 원정이나 분기 실습에 함께 출전 2주","need":2}
	var weapon=m.get("course") if m.get("course") in WEAPON else p.weapon
	var train={"key":"weapon","id":weapon,"title":WEAPON[weapon]+" 집중 훈련","hint":WEAPON[weapon]+" 훈련 또는 해당 무기로 출전 3주","need":3}
	var magic={"key":"magic","title":"마력 키우기","hint":"마력 2.0 증가  ·  마력 제어, 정령 교감, 신앙 수련","need":2}
	var explore={"key":"explore","title":"다른 무기 익히기","hint":WEAPON[p.weapon]+" 이외 무기로 훈련 또는 출전 2주","id":p.weapon,"need":2}
	var rest={"key":"rest","title":"회복에 집중","hint":"휴식 수업 또는 부상으로 휴식 2주","need":2}
	var first=train
	var second=partner
	var quote=m.quote
	if p.fatigue>=70 or p.injury or m.kind=="rest":
		first=rest
		if p.fatigue>=70 or p.injury:
			quote="몸이 무거워서 훈련을 따라가기 벅차요. 조금 쉬어도 될까요?"
	elif m.kind in ["help","battle"] or (a.voice=="동료애" and m.kind=="weapon"):
		first=partner
		second=train
	elif m.get("course") in ["control","spirit","faith"] or p.talent=="마력":
		first=magic
	elif m.kind=="study" or a.term==2:
		first=explore
	if a.goal and first.key==a.goal.key and first.key!="pair":
		second=magic if first.key!="magic" else explore
	a.request={"week":g.week,"expires":end-2,"due":end,"quote":quote,"reason":m.text,"observed":m.week,
		"options":[first,second,{"key":"listen","title":"이야기만 듣기","hint":"목표를 정하지 않고 격려합니다. 신뢰 +3 · 사기 +2","need":0}]}
	a.goal={}

static func _measure(p,goal):
	match goal.key:
		"weapon": return p.seen[goal.id]
		"magic": return p.mana
		"rest": return p.advice.rests
		"explore": return p.seen.values().reduce(func(total,n):return total+n,0)-p.seen[goal.id]
		"pair": return p.advice.bonds.get(goal.id,{}).get("outings",0)
	return 0

static func _review(p,week,state):
	var a=p.advice
	var goal=a.goal
	goal.state=state
	var reply=REPLIES[goal.key]
	if state=="miss":
		reply="계획을 다 채우진 못했어요. 다음에는 조금씩 나눠서 해 볼게요."
	var trust={"met":8,"miss":0,"listen":3}[state]
	var mood={"met":4,"miss":0,"listen":2}[state]
	a.trust=mini(100,a.trust+trust)
	p.mood=mini(100,p.mood+mood)
	a.reviews.push_front({"week":week,"title":goal.title,"state":state,"reply":reply,"quote":goal.quote,
		"reward":"신뢰 +%d · 사기 +%d"%[trust,mood] if trust else "추가 부담 없음"})
	return "%s  ·  %s  /  %s  ·  %s"%[p.name,goal.title,status(p),a.reviews.front().reward]

static func respond(p:Dictionary,week:int,choice:int) -> String:
	if not pending(p): return ""
	var a=p.advice
	var r=a.request
	if week<r.week or week>r.expires or choice<0 or choice>=r.options.size(): return ""
	var goal=r.options[choice].duplicate()
	goal.due=r.due
	goal.quote=r.quote
	goal.done=0
	goal.state="active"
	goal.start=_measure(p,goal)
	a.goal=goal
	a.request={}
	if goal.key=="listen": return _review(p,week,"listen")
	a.trust=mini(100,a.trust+2)
	p.mood=mini(100,p.mood+1)
	return "%s  ·  %d주까지 %s  /  신뢰 +2 · 사기 +1"%[p.name,goal.due,goal.title]

static func weekly(g:Dictionary,skills:Dictionary) -> Array[String]:
	var log:Array[String]=[]
	var week=g.week-1
	if week<1 or week>52: return log
	for i in g.group.size():
		var p=g.group[i]
		var a=p.advice
		if a.last_week>=week: continue
		a.last_week=week
		_observe(p,week,skills)
		if a.request and g.week>a.request.expires: a.request={}
		if a.goal and a.goal.state=="active":
			var goal=a.goal
			var progress=_measure(p,goal)-goal.start
			goal.done=clampf(snappedf(progress,0.1),0,goal.need) if goal.key=="magic" else clampi(progress,0,goal.need)
			if goal.done>=goal.need or week>=goal.due:
				log.append(_review(p,week,"met" if goal.done>=goal.need else "miss"))
		var term=ceili(g.week/13.0)
		var end=term*13
		if term<=4 and term>a.term and g.week>=end-11+(i+term-1)%3 and g.week<=end-2:
			_propose(g,p,end)
			a.term=term
			log.append("%s  ·  상담 신청  /  %d주까지 답변 가능"%[p.name,a.request.expires])
	return log
