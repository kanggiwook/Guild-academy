extends SceneTree
const School=preload("res://school.gd")
const Research=preload("res://research.gd")
const Battle=preload("res://battle.gd")
var checks=0
var failures=0
var save="user://research_test_%d.save"%OS.get_process_id()

func check(passed,message):
	checks+=1
	if not passed:
		failures+=1
		printerr("FAIL ",message)
	return passed

func school():
	var s=School.new()
	s.new_game(1007)
	s.g.selected=[0,1,9]
	s.enroll()
	return s

func fight(s):
	var sim=Battle.new()
	sim.setup.callv(s.encounter())
	while not sim.finished: sim.step()
	return sim

func experienced(p):
	p.chronicle.totals.battles=20
	for i in 10: p.chronicle.weeks[str(i)]=true
	for id in ["bash","bulwark"]:
		if id not in p.known: p.known.append(id)
		p.chronicle.casts[id]=6
		p.chronicle.mastery[id]=80 if id=="bash" else 50

func personal_goals():
	var s=school()
	var group=s.g.group
	for i in group.size():
		var p=group[i]
		experienced(p)
		p.chronicle.totals.battles=19
		# Three students, the same gates, three different personal records.
		for j in 10:
			p.chronicle.history.append({"won":true,"feats":{"guards":4+i}})
		p.chronicle.history.append({"won":true,"feats":{"guards":20}})
		Research.record(p,{"hp":50,"feats":{"guards":4}},true,"20전",s.skills)
		check(not p.research and not p.chronicle.has("clue"),"no clue or proposal in the qualifying fight")
		check(Research.targets(p).guards==5+i,"personal goal ignores records outside ten fights")
		var down=p.duplicate(true)
		Research.record(down,{"hp":0,"feats":{"guards":4}},true,"쓰러짐",s.skills)
		Research.record(down,{"hp":50,"feats":{"guards":4}},false,"패배",s.skills)
		check(not down.chronicle.has("clue"),"only surviving winners earn clues")
		for rare in ["clutch","boss","rescue"]:
			var copy=p.duplicate(true)
			var u={"hp":10 if rare=="clutch" else 50,"max_hp":100,"feats":{"boss_finish":int(rare=="boss")}}
			if rare=="rescue": u.highlight={"kind":"rescue","ally":"동료","hp":8}
			Research.record(copy,u,true,"특별한 승리",s.skills)
			check(copy.research.event.highlight.kind==rare,"rare moment stays immediate "+rare)
		Research.record(p,{"hp":50,"feats":{"guards":5}},true,"21전",s.skills)
	check(group[0].research.event.date=="21전","personal record immediately inspires")
	for p in group.slice(1):
		check(not p.research and p.chronicle.clue=="21전" and Research.targets(p)==Research.STANDARDS,"repeat earns a clue")
	var copy=School.new()
	if not check(s.save_game(save) and copy.resume(save) and copy.g==s.g,"clue survives save"): return
	var next=copy.g.group[1]
	Research.record(next,{"hp":50},true,"22전",copy.skills)
	check(not next.research and next.chronicle.has("clue"),"routine victory does not spend a clue")
	Research.record(next,{"hp":50,"feats":{"guards":4}},true,"23전",copy.skills)
	check(next.research.event.date=="23전" and next.research.event.feats.guards==4 and not next.chronicle.has("clue"),"new event supplies the proposal")
	check(Research.skip(next) and Research.targets(next)==Research.STANDARDS,"declining a proposal retains readiness")

func campaign():
	var s=school()
	var g=s.g
	check(s.depart(0,[0,1,2]),"depart with the whole class")
	var first=fight(s)
	check(g.group[0].chronicle.history.is_empty(),"simulation itself never awards experience")
	s.resolve_battle(first.success,first.units)
	check(g.group[0].chronicle.totals.battles==1 and g.guides.values()[0].chronicle.totals.battles==1,"record student and NPC")
	check(g.group[0].chronicle.casts.bash>0 and g.group[0].chronicle.mastery.bash>0,"skill experience")
	check(g.group[0].chronicle.history[0].date.contains("1번 방"),"record pre-advance location")
	var second=fight(s)
	s.resolve_battle(second.success,second.units)
	for i in 3:
		var p=g.group[i]
		check(not p.research and p.chronicle.weeks.size()==1,"two rooms in one week cannot inspire")
		experienced(p)
		Research.record(p,{"hp":40,"max_hp":80,"feats":{"boss_finish":1}},true,"결정타",s.skills)
		if not check(p.research.get("stage")=="spark","post-combat insight "+p.name): return
		check(p.research.choices.size()==3 and not p.research.seen,"three research directions")
		check(not s.start_research(p,"missing"),"reject invalid choice")
		var direction="second" if i==0 else "self"
		var edited={}
		if i==0:
			edited=p.research.drafts.second.duplicate()
			edited.condition="ready"
			edited.move="leap"
			Research.Invention.complete(p.research,edited)
		check(s.start_research(p,direction,edited) and not s.start_research(p,"self"),"a single project")
		check(p.research.autonomous==(i!=0),"direction delegated")
		check(p.research.left>=21 and p.research.left<=30,"research length")
	s.advance()
	check(g.group[0].research.elapsed==0,"rooms do not tick the calendar")
	while g.trip:
		var rooms=g.trip.rooms[g.trip.room]
		if "보물" in rooms: s.room_action("보물")
		elif "야영" in rooms: s.room_action("야영")
		else:
			var sim=fight(s)
			s.resolve_battle(sim.success,sim.units)
	var copy=School.new()
	check(s.save_game(save) and copy.resume(save) and copy.g==g,"resume during research")
	for current in [s,copy]:
		while current.g.week<9:
			if current.g.event: current.resolve_event(2)
			current.advance()
		if current.g.event: current.resolve_event(2)
	check(copy.g==g,"resume preserves rolls, advancement and incidents")
	var p=g.group[0]
	for member in g.group:
		check(member.research.stage=="ready" and member.research.elapsed==member.research.days,"research completed")
		check(member.ultimate.owner==member.id and member.ultimate.creator==member.name,"creation bound to its owner")
		check(not s.start_research(member,"self"),"one ultimate per owner")
	var old=p.ultimate.duplicate(true)
	check(not Research.rename(p,"   ") and not Research.rename(p,"호".repeat(19)),"name limits")
	check(Research.rename(p,"  이른별  ") and p.ultimate.name=="이른별","rename")
	check(p.ultimate.modules==old.modules and p.ultimate.auto_name==old.name,"rename preserves effect")
	check(s.save_game(save) and copy.resume(save) and copy.g==g,"resume after naming")
	check(s.depart(0,[0,1,2]),"deploy inventor")
	var live=fight(s)
	var hero=live.units[0]
	check(hero.ultimate.name=="이른별" and hero.ultimate_casts>0,"ultimate used by AI")
	check(live.events.any(func(e):return e.get("ultimate",false) and e.text.contains("이른별")),"custom name in replay")
	s.resolve_battle(live.success,live.units)
	check(p.chronicle.totals.ultimate==hero.ultimate_casts,"ultimate history")
	check(p.ultimate.name=="이른별","a later battle cannot replace an invention")

func variations():
	var s=school()
	for key in Research.OLD_PROJECTS:
		check(Research.OLD_PROJECTS[key][4] in s.skills and key in School.Modules.RECIPES,"legacy blueprint "+key)
	for key in ["guardian","breaker","mirror"]:
		var p=s.g.group[0].duplicate(true)
		var feat={"guardian":"guards","breaker":"pushes","mirror":"blocks"}[key]
		var u={"hp":70,"max_hp":80,"cast_counts":{"bash":5},"feats":{feat:12},"highlight":{}}
		u.highlight={"kind":{"guardian":"rescue","breaker":"push","mirror":"counter"}[key],"ally":"에르만","hp":7,"tick":50}
		Research.record(p,u,false,"패배",s.skills)
		check(p.research.is_empty() and p.chronicle.totals.battles==1,"defeat retained without victory bonus")
		experienced(p)
		if key=="mirror": u.feats.counters=3
		Research.record(p,u,true,"물안개 수로",s.skills)
		var plan=p.research.drafts.first
		if key=="guardian": check(plan.condition=="crisis" and plan.target=="attacker","intercept a threat")
		if key=="breaker": check(plan.effect=="push" and plan.area=="cone","push with a frontal sweep")
		if key=="mirror": check(plan.condition=="blocked" and plan.attack=="riposte","counter the attacker")
		if key=="guardian": check(Research.event_text(p.research.event).contains("7%"),"rescue scene preserves health")
		check(Research.start(p,"first"),"select "+key)
		var trained=p.duplicate(true)
		for i in 5:
			Research.advance(trained,[3,0,3],3,"shield")
			Research.advance(p,[0,0,0],0,"rest")
		check(trained.research.tier>p.research.tier and trained.research.lessons>0,"training quality matters")
		var a=s.craft(trained)
		check(a.composed and not a.has("archetype") and a.tier==3,"produce independent modules")
		for axis in ["condition","target","move","attack","area","element","link"]:
			check(a.modules[axis]==plan[axis],"respect "+axis)
		for i in 10: Research.record(p,u,true,"기록",s.skills)
		check(p.chronicle.mastery.bash==100,"mastery cap")
	var new_p=s.g.group[0].duplicate(true)
	Research.record(new_p,{"hp":7,"max_hp":100,"feats":{}} ,true,"첫 실습",s.skills)
	check(not new_p.research,"no early inspiration")
	experienced(new_p)
	Research.record(new_p,{"hp":7,"max_hp":100},true,"빈사 승리",s.skills)
	check(new_p.research.event.highlight.kind=="clutch","decisive moment after qualification")

	check(Research.skip(new_p),"decline before committing")
	new_p.weapon="bow"
	Research.record(new_p,{"hp":0},false,"실패",s.skills)
	check(new_p.research.stage=="seeking","wait for a victory")
	Research.record(new_p,{"hp":90,"max_hp":100},true,"다음 승리",s.skills)
	check(new_p.research.stage=="seeking","a routine victory cannot renew a proposal")
	Research.record(new_p,{"hp":7,"max_hp":100},true,"새로운 위기",s.skills)
	check(new_p.research.stage=="spark" and new_p.research.weapon=="bow" and new_p.research.event.date=="새로운 위기","new situation and weapon")
	check(Research.start(new_p,"self") and not Research.skip(new_p),"cannot abandon ongoing research")

func legacy():
	var s=school()
	s.g.version=10
	s.g.erase("guides")
	for p in s.g.group:
		for key in ["chronicle","research","ultimate"]: p.erase(key)
	var other=School.new()
	check(s.save_game(save) and other.resume(save),"legacy v10")
	check(other.g.version==17 and other.g.guides.is_empty() and other.g.group[0].chronicle.totals.is_empty(),"upgrade")
	check(other.g.group[0].decks==s.g.group[0].decks,"preserve original skills")

func edit_and_resume():
	var s=school()
	var p=s.g.group[0]
	var sample={"hp":40,"max_hp":80,"cast_counts":{"bash":4,"chain":3,"fireball":5},
		"feats":{"crowded":3,"magic":5,"blocks":5,"multi":4,"guards":2,"rescues":1,"ranged":12,"desperate":1},
		"highlight":{"kind":"rescue","ally":"라울","hp":7,"tick":50}}
	experienced(p)
	Research.record(p,sample,true,"첫 수로",s.skills)
	var copy=School.new()
	check(s.save_game(save) and copy.resume(save) and s.g==copy.g,"proposals and evidence survive save")
	var r=p.research
	var I=Research.Invention
	var d=r.drafts.first.duplicate()
	var seen={}
	for condition in r.pool.condition:
		d.condition=condition
		I.complete(r,d)
		for axis in I.AXES:
			var count=I.options(r,d,axis).size()
			check(count>0,"always at least one valid "+axis)
			for step in count:
				I.cycle(r,d,axis,1)
				check(I.valid(r,d),"automatic repair "+condition+" "+axis)
				var a=I.build(p,r,d,2,s.skills)
				var m=a.modules
				seen[I.signature(d)]=true
				check(a.composed and m.condition==d.condition and m.area==d.area and m.move==d.move,"respect edits")
				check(m.effects[1][0]==d.effect and m.effects==a.effects,"effect operands match")
				check(m.cost>0 and m.cost<=70 and m.timing.recovery>=3,"affordable and usable")
				check(School.Modules.describe(a).effects==a.desc,"displayable technique")
				if m.target=="ally":
					check(m.attack in ["heal","guard"] and d.effect in I.BUFF and m.area in ["party","circle","single"],"friendly effects only")
				else: check(not d.effect in I.BUFF and m.area!="party","offensive effects only")
	check(seen.size()>50,"one experienced combatant has over fifty distinct structural choices")
	var invalid=r.drafts.first.duplicate()
	invalid.condition="patient"
	invalid.target="ally"
	invalid.effect="poison"
	check(not Research.start(p,"first",invalid) and r.stage=="spark","illegal support damage rejected without commitment")
	d={"condition":"blocked","target":"source","attack":"spell","area":"chain","move":"blink","effect":"burn","element":"fire","link":"guard"}
	if not check(Research.start(p,"first",d),"defense + magic + blink + chain + burn"): return
	d.effect="poison"
	check(r.design.effect=="burn","research freezes an independent copy")
	for i in 5: Research.advance(p,[1,0,1],1,"shield")
	p.ultimate=s.craft(p)
	Research.Evolution.initialise(p)
	check(p.ultimate.modules.effects[1][0]=="burn" and p.ultimate.modules.area=="chain","edited combination reaches combat")
	check(s.save_game(save) and copy.resume(save) and copy.g==s.g,"resume crafted combination")

func independent_evidence():
	var s=school()
	var signatures={}
	var axes={}
	for i in 32:
		# Same face, stats, weapon, seed, total damage and room. Only behaviour varies.
		var p=s.g.group[0].duplicate(true)
		experienced(p)
		var stats={"boss_finish":1,"blocks":20 if i&1 else 0,"multi":14 if i&2 else 0,"dashes":14 if i&4 else 0,
			"pushes":12 if i&8 else 0,"returns":20 if i&16 else 0,"damage":100}
		for j in 2:
			Research.record(p,{"hp":60,"max_hp":70,"feats":stats,"cast_counts":{"bash":1}},true,"같은 방",s.skills)
		var d=p.research.drafts.first
		signatures[Research.Invention.signature(d)]=true
		for key in ["condition","move","area","effect"]:
			if not axes.has(key): axes[key]={}
			axes[key][d[key]]=true
	for key in axes: check(axes[key].size()>=2,"behaviour independently affects "+key)
	check(signatures.size()>10,"habit changes alone exceed the ten old recipes")
	print("Same owner, different observations: ",signatures.size()," signatures")

func legacy_eleven():
	var s=school()
	var g=s.g
	g.version=11
	var old={"weapon":"shield","stage":"work","path":"guardian","basis":"bash","magic":"","tier":1,"left":6,
		"days":27,"elapsed":21,"lessons":0,"roll":5,"affinity":0,"effort":3,"seen":true,"autonomous":false,
		"event":{"date":"3주","won":true,"highlight":{},"casts":2,"damage":17,"healing":0},"quote":"수호","seed":12}
	g.group[0].research=old.duplicate(true)
	g.group[1].research=old.duplicate(true)
	g.group[1].research.stage="ready"
	g.group[1].ultimate=s.craft(g.group[1])
	g.group[1].ultimate.name="바다의 별"
	g.group[2].research=old.duplicate(true)
	g.group[2].research.stage="spark"
	var copy=School.new()
	check(s.save_game(save) and copy.resume(save),"resume v11")
	copy.advance()
	check(copy.g.group[0].ultimate.archetype=="guardian","finish previously paid project")
	check(copy.g.group[1].ultimate==g.group[1].ultimate,"existing renamed skill unchanged")
	check(not copy.g.group[2].research,"uncommitted legacy proposal waits for a qualifying event")

func _initialize():
	personal_goals()
	edit_and_resume()
	independent_evidence()
	legacy_eleven()
	campaign()
	variations()
	legacy()
	DirAccess.remove_absolute(save)
	print("Research checks ",checks,", failures ",failures)
	quit(1 if failures else 0)
