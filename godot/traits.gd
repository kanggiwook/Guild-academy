extends RefCounted

const Loadout = preload("res://loadout.gd")

static func setup(u:Dictionary, source:Dictionary):
	var key = source.get("passive","")
	u.passive=key if key in Loadout.TRAITS else ""
	u.triggers=0
	u.trait_ready=0
	u.last_cast=""
	u.last_element=""
	u.last_magic=false
	u.last_tick=-100
	u.cast_counts={}
	for skill in source.get("skills",[]):
		if u.skills.size()>=Loadout.LIMIT: break
		if not skill is Dictionary or not skill.has("id") or u.cast_counts.has(skill.id): continue
		if skill.get("group",u.weapon) not in [u.weapon,"magic"]: continue
		u.skills.append(skill)
		u.cast_counts[skill.id]=0

static func proc(sim, u:Dictionary, t:Dictionary, detail:String):
	u.triggers+=1
	var name=Loadout.TRAITS[u.passive].name
	sim.events.append({"tick":sim.tick,"from":u.id,"to":t.id,"skill":"","kind":"passive","amount":0,
		"passive":u.passive,"text":u.name+" · "+name+"   "+detail})

static func intercept(sim, attacker:Dictionary, target:Dictionary, amount:int, absorbed:Dictionary={}) -> int:
	for ally in sim._allies:
		if ally.passive!="guard" or ally==target or ally.hp<=0 or sim.tick<ally.trait_ready: continue
		if ally.pos.distance_to(target.pos)>155 or not sim.clear_line(ally.pos,target.pos): continue
		ally.trait_ready=sim.tick+50
		var blocked=mini(12,amount)
		absorbed[ally.id]=absorbed.get(ally.id,0)+blocked
		sim._apply(attacker,"taunt",20,0,ally.id)
		proc(sim,ally,target,"%s 피해 %d 차단"%[target.name,blocked])
		return amount-blocked
	return amount

static func hit(sim,u:Dictionary,t:Dictionary):
	match u.passive:
		"pursuit":
			if t.hp>0: return
			var chosen=""
			var latest=sim.tick
			for id in u.casts:
				if u.casts[id]>latest:
					chosen=id
					latest=u.casts[id]
			if chosen:
				u.casts[chosen]=sim.tick
				proc(sim,u,t,"재사용 대기 초기화")
		"volley":
			if t.hp>0 and sim.tick>=u.trait_ready and u.pos.distance_to(t.pos)>=150:
				u.trait_ready=sim.tick+50
				sim._apply(t,"root",15,0,u.id)
				u.ready=sim.tick
				proc(sim,u,t,t.name+" 속박")

static func basic(sim,u:Dictionary,t:Dictionary) -> int:
	match u.passive:
		"medic":
			if u.swings%3==0:
				var patient=sim._weakest(sim._allies)
				if patient and patient.hp<patient.max_hp:
					sim._heal(u,patient,12,"trait")
					proc(sim,u,patient,patient.name+" 회복")
		"predator":
			if sim._has(t,"bleed") or sim._has(t,"burn") or sim._has(t,"poison"):
				sim._heal(u,u,6,"trait")
				proc(sim,u,t,"상처 추가 피해")
				return 10
		"ambush":
			if sim._has(t,"stun") or sim._has(t,"slow") or sim._has(t,"root"):
				sim._apply(t,"mark",30,0,u.id)
				proc(sim,u,t,t.name+" 표식")
	return 0

static func after_cast(sim,u:Dictionary,t:Dictionary,focus:Dictionary,skill:Dictionary,before:int):
	var magic=skill.get("group","")=="magic"
	var element=skill.get("element",skill.get("group",""))
	var elapsed=sim.tick-u.last_tick
	var center=t.pos if t.side==1 else focus.pos
	u.cast_counts[skill.id]=u.cast_counts.get(skill.id,0)+1
	match u.passive:
		"tempo":
			if elapsed<=30 and not u.last_magic and not magic and skill.id!=u.last_cast:
				u.casts[u.last_cast]=maxi(sim.tick,u.casts[u.last_cast]-20)
				u.ready=sim.tick
				proc(sim,u,t,"앞 기술 대기 -2초")
		"enchant":
			if elapsed<=40 and u.last_magic and not magic:
				var victims=sim._nearby(center,100)
				if victims:
					for v in victims: sim._damage(u,v,14,"trait")
					proc(sim,u,t,"각인 폭발")
		"resonance":
			if elapsed<=40 and u.last_magic and magic and element!=u.last_element:
				var victims=sim._nearby(center,105)
				if victims:
					for v in victims:
						sim._damage(u,v,10,"trait")
						sim._apply(v,"root",12,0,u.id)
					proc(sim,u,focus,"광역 속박")
		"rally":
			var victims={}
			for i in range(before,sim.events.size()):
				var e=sim.events[i]
				if e.from==u.id and e.skill==skill.id and e.kind=="attack" and e.amount>0: victims[e.to]=true
			if victims.size()>=2:
				for ally in sim._allies: sim._apply(ally,"attack",30,4,u.id)
				proc(sim,u,t,"전원 공격 강화")
	u.last_cast=skill.id
	u.last_tick=sim.tick
	u.last_magic=magic
	u.last_element=element
