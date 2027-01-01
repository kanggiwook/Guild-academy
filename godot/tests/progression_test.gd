extends SceneTree

const School=preload("res://school.gd")
const Battle=preload("res://battle.gd")
const Research=School.Research
const Growth=Research.Evolution
const Affinity=School.Affinity
var s=School.new()
var failures=0
var checks=0

func check(value,message):
	checks+=1
	if not value:
		failures+=1
		printerr("FAIL ",message)
	return value

func gates():
	var student=s.g.group[0].duplicate(true)
	s.learn(student,s.skills.bulwark)
	for i in 20:
		var u={"hp":7,"max_hp":100,"cast_counts":{"bash":5,"bulwark":4}}
		Research.record(student,u,true,"원정 %d"%i,s.skills,"한 주")
	check(not student.research and student.chronicle.weeks.size()==1,"cannot farm weeks in one expedition")
	for i in 9:
		Research.record(student,{"hp":8,"max_hp":100},true,"다른 원정",s.skills,str(i))
	check(not student.research and Research.progress(student).ready,"cannot use qualifying battle as the event")
	for key in ["battles","first","second","untried","defeat","down","ordinary"]:
		var p=student.duplicate(true)
		var h=p.chronicle
		var u={"hp":10,"max_hp":80,"cast_counts":{"bash":1,"bulwark":1}}
		match key:
			"battles": h.totals.battles=19
			"first":
				h.mastery.bash=79
				h.mastery.bulwark=79
			"second": h.mastery.bulwark=49
			"untried": h.casts.erase("bulwark")
			"down":
				u.hp=0
				u.feats={"boss_finish":1}
			"ordinary": u.hp=80
		Research.record(p,u,key!="defeat","마지막 방",s.skills)
		check(not p.research,"gate "+key)
	Research.record(student,{"hp":42,"feats":{"boss_finish":1}},true,"결정타",s.skills)
	check(student.research.event.highlight.kind=="boss","only a fresh event qualifies")

func make_ultimate(p,support):
	var d={"condition":"patient" if support else "ready","target":"ally" if support else "focus",
		"attack":"heal" if support else "spell","area":"single","effect":"inspire" if support else "slow",
		"element":"shield","link":"none","move":"stand"}
	p.research={"stage":"ready","seen":true,"weapon":"shield","icons":{"shield":"bash"}}
	p.ultimate=Research.Invention.build(p,p.research,d,1,s.skills)
	Growth.initialise(p)

func mastery(support):
	var p=s.g.group[0].duplicate(true)
	make_ultimate(p,support)
	var original=p.ultimate.modules.duplicate(true)
	var u={"hp":70,"ultimate_casts":4,"ultimate":{"id":"other"},"feats":{"guards":5,"controls":6}}
	Research.record(p,u,true,"다른 기술",s.skills)
	check(p.growth.uses==0,"only count owner's exact technique")
	u.ultimate=p.ultimate.duplicate(true)
	Research.record(p,u,false,"첫 전투",s.skills)
	check(p.growth.level==1 and p.growth.uses==4 and not p.growth.pending,"first milestone on actual casts")
	check(p.ultimate.modules.power>original.power,"primary grows")
	u.ultimate_casts=6
	Research.record(p,u,true,"두 번째 전투",s.skills)
	var key="barrier" if support else "root"
	check(p.growth.pending.front()==key and not p.research.seen,"suggest a branch using battle habits")
	check(not Growth.choose(p,"invalid") and Growth.choose(p,key) and not Growth.choose(p,key),"only one real selection")
	check(p.ultimate.modules.effects.back()==Growth.effect(key,1),"operation added")
	var sim=Battle.new()
	sim.setup(93,[s.party_member(p),s.party_member(s.g.group[1])],"ruins",1,false)
	var caster=sim.units[0]
	var foe=sim._enemies[0]
	var patient=sim.units[1]
	patient.hp=1
	foe.hp=500
	foe.max_hp=500
	sim._activate(caster,patient if support else foe,foe,caster.ultimate,0)
	check(patient.shield>0 if support else sim._has(foe,"root"),"evolution changes battle")
	u.ultimate_casts=44
	Research.record(p,u,true,"여러 번 사용",s.skills)
	check(p.growth.level==6 and p.growth.uses==54 and p.growth.pending.size()==3,"cross several thresholds")
	var second=p.growth.pending[1]
	check(Growth.choose(p,second) and p.growth.pending.size()==2,"third choice must strengthen existing effects")
	check(Growth.choose(p,key) and p.growth.ranks[key]==2 and not p.growth.pending,"upgrade an existing effect")
	check(p.ultimate.modules.effects.size()==original.effects.size()+2 and p.ultimate.modules.effects[2]==Growth.effect(key,2),"rebuild without duplicate riders")
	check(p.ultimate.modules.power==original.power+ceili(original.power*.3),"no exponential stacking")

func magic():
	s.new_game(1010)
	var first={}
	var combos={}
	for p in s.g.roster:
		var best=p.affinities.find_key("S")
		check(p.affinities.size()==8 and Affinity.hint(p,best)=="?","hidden talent")
		check(Affinity.subjects(p,p.weapon,true,s.skills)==[best],"independent practice")
		for week in range(1,13):
			s.g.week=week
			s.rng.seed=1010+1327+week*511
			var n=p.known.size()
			s.study(p,["control","spirit","faith","rest"][(week-1)%4])
			check(p.known.size()<=n+1,"one new spell per week")
			if week==1: check(Affinity.hint(p,"fire") in ["유망","관찰"],"early hint")
		check(Affinity.hint(p,best)=="S","revealed grade")
		var ids=p.known.filter(func(id):return s.skills[id].group=="magic")
		if ids:
			first[ids.front()]=first.get(ids.front(),0)+1
			combos[",".join(ids.slice(0,3))]=true
	print("72 recruits, first spells ",first,", sequences ",combos.size())
	check(first.size()>=7 and first.values().max()<30 and combos.size()>=40,"diverse results from identical lessons")
	var original=s.skills.ember.duplicate(true)
	var pupil=s.g.roster[0]
	pupil.affinities.fire="S"
	var fast=Affinity.adapt(pupil,s.skills.ember)
	pupil.affinities.fire="D"
	var slow=Affinity.adapt(pupil,s.skills.ember)
	check(fast.modules.cost<slow.modules.cost and fast.cd<slow.cd and s.skills.ember==original,"personalised cost and cooldown keep catalog immutable")
	pupil.focus="ember"
	check(Affinity.subjects(pupil,pupil.weapon,true,s.skills)==["fire"],"focus overrides innate practice")

func migration():
	var path="user://migration_%d.save"%OS.get_process_id()
	var p=s.g.group[0]
	make_ultimate(p,false)
	p.ultimate.name="고요한 별"
	p.erase("growth")
	p.chronicle.totals.ultimate=28
	p.chronicle.erase("weeks")
	p.chronicle.history=[{"date":"1기 03주   1번 방"},{"date":"1기 03주   2번 방"},{"date":"2기 03주   1번 방"}]
	p.erase("affinities")
	p.erase("observations")
	s.g.version=12
	var copy=School.new()
	if not check(s.save_game(path) and copy.resume(path),"load prior version"): return
	p=copy.g.group[0]
	check(p.chronicle.weeks.size()==2 and p.growth.uses==28 and p.growth.level==4 and p.ultimate.name=="고요한 별","recover uses, weeks and name")
	check(copy.evolve(p,p.growth.pending.front()) and p.growth.pending,"banked choices")
	var saved=copy.g.duplicate(true)
	check(copy.save_game(path) and copy.resume(path) and copy.g==saved,"reload cannot award prior levels twice")
	DirAccess.remove_absolute(path)

func _initialize():
	s.new_game(1007)
	s.g.selected=[0,1,9]
	s.enroll()
	gates()
	mastery(false)
	mastery(true)
	migration()
	magic()
	print("Progression checks ",checks,", failures ",failures)
	quit(1 if failures else 0)
