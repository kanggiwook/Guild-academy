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
		if not check(p.research.get("stage")=="spark","post-combat insight "+p.name): return
		check(p.research.choices.size()==3 and not p.research.seen,"three research directions")
		check(not s.start_research(p,"missing"),"reject invalid choice")
		var direction="breaker" if i==0 else "self"
		check(s.start_research(p,direction) and not s.start_research(p,"self"),"a single project")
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
	for key in Research.PATHS:
		check(Research.PATHS[key][4] in s.skills and key in School.Modules.RECIPES,"complete blueprint "+key)
	for key in ["guardian","breaker","mirror"]:
		var p=s.g.group[0].duplicate(true)
		var feat={"guardian":"guards","breaker":"pushes","mirror":"blocks"}[key]
		var u={"hp":70,"max_hp":80,"cast_counts":{"bash":5},"feats":{feat:12},"highlight":{}}
		u.highlight={"kind":{"guardian":"rescue","breaker":"push","mirror":"counter"}[key],"ally":"에르만","hp":7,"tick":50}
		Research.record(p,u,false,"패배",s.skills)
		check(p.research.is_empty() and p.chronicle.totals.battles==1,"defeat retained without victory bonus")
		Research.record(p,u,true,"물안개 수로",s.skills)
		check(p.research.choices.front()==key,"history shapes shield recommendations "+key)
		if key=="guardian": check(Research.event_text(p.research.event).contains("7%"),"rescue scene preserves health")
		check(Research.start(p,key),"select "+key)
		var trained=p.duplicate(true)
		for i in 5:
			Research.advance(trained,[3,0,3],3,"shield")
			Research.advance(p,[0,0,0],0,"rest")
		check(trained.research.tier>p.research.tier and trained.research.lessons>0,"training quality matters")
		var a=s.craft(trained)
		check(a.archetype==key and a.tier==3,"produce expected modules")
		for i in 10: Research.record(p,u,true,"기록",s.skills)
		check(p.chronicle.mastery.bash==100,"mastery cap")
	var new_p=s.g.group[0].duplicate(true)
	Research.record(new_p,{"hp":7,"max_hp":100,"feats":{}} ,true,"첫 실습",s.skills)
	check(new_p.research.event.highlight.kind=="clutch","early inspiration")

	check(Research.skip(new_p),"decline before committing")
	new_p.weapon="bow"
	Research.record(new_p,{"hp":0},false,"실패",s.skills)
	check(new_p.research.stage=="seeking","wait for a victory")
	Research.record(new_p,{"hp":90,"max_hp":100},true,"다음 승리",s.skills)
	check(new_p.research.stage=="spark" and new_p.research.weapon=="bow" and new_p.research.event.date=="다음 승리","new situation and weapon")
	check(Research.start(new_p,"self") and not Research.skip(new_p),"cannot abandon ongoing research")

func legacy():
	var s=school()
	s.g.version=10
	s.g.erase("guides")
	for p in s.g.group:
		for key in ["chronicle","research","ultimate"]: p.erase(key)
	var other=School.new()
	check(s.save_game(save) and other.resume(save),"legacy v10")
	check(other.g.version==11 and other.g.guides.is_empty() and other.g.group[0].chronicle.totals.is_empty(),"upgrade")
	check(other.g.group[0].decks==s.g.group[0].decks,"preserve original skills")

func _initialize():
	campaign()
	variations()
	legacy()
	DirAccess.remove_absolute(save)
	print("Research checks ",checks,", failures ",failures)
	quit(1 if failures else 0)
