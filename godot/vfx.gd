extends RefCounted

# The simulation records contact in tenths of a second. All geometry,
# poses, particles and captions are sampled from that clock, including when
# the player jumps to a frame. There are no particle nodes or live timers.
const PALETTES = {
	"sword":["802032","ed4021","ff9233","ffe479"],
	"axe":["8b1822","dc2323","ff681d","ffd34d"],
	"spear":["105573","139ea0","44f6df","b8ffea"],
	"dagger":["661658","cb2461","ff6691","ffd6ba"],
	"hammer":["7f372b","db5e19","ffa122","ffef80"],
	"shield":["213d91","336be3","53c9ff","c4f4ff"],
	"bow":["235337","51983e","b6ef62","f8ffc1"],
	"staff":["214565","218cc3","56efe5","e4ffa8"],
	"fire":["901831","ee2715","ff731a","ffdb4e"],
	"ice":["2c4592","327ceb","63dfff","bcffff"],
	"storm":["42189c","7252fc","ac94ff","fffaa6"],
	"earth":["5e2b32","ac532f","e29649","ffe09b"],
	"wind":["0a617c","00aca7","53ffba","ceffe7"],
	"light":["a64a20","fba327","ffe958","fff6ac"],
	"shadow":["371568","7222b3","df47ef","f9b8ff"],
	"nature":["17624c","2dba6a","89fa7d","e6ffad"],
	"enemy":["642839","b84043","fa7560","ffdaad"],
}
const FLYING = ["fireball","ember","flare","icicle","shard","plasma","boulder","vacuum","razor","cast","vine","fangs"]
const FALLING = ["meteor","hail","thunder","maul","judgment","pyre","rain","squall","sand","swarm","tempest"]
const BURST = ["nova","glacier","winter","permafrost","crystal","iceberg","quake","fault","strata","spike","tremor","quakeRing","upheaval","anvil","splitRock","crusher"]
const DOT = ["burn","poison","bleed","regen","cloud","scorch"]
const WHITE := Color("fffef3")
const DARK := Color("15112b")
const UP := Vector2.UP

var entries: Array = []
var _canvas: Node2D
var _ink: Color
var _edge: Color
var _color: Color
var _light: Color


static func _element(skill: Dictionary, unit: Dictionary, kind: String) -> String:
	var id = skill.get("id","")
	if kind == "heal":
		return "nature"
	if id in ["frostTip","moon","moonStaff"]:
		return "ice"
	if id in ["venom","viper","toxic","corrode","briar","serpent"]:
		return "nature"
	if id in ["burst","resin","redArc","verdict","blaze","blacksmith","wildFury"]:
		return "fire"
	if id in ["knifeRush","fade","nightfall","vamp","smoke"]:
		return "shadow"
	if id in ["gale","harrier","windshot","twirl","vortex","tide"]:
		return "wind"
	if id in ["blitz","rattle","resonance","stiletto"]:
		return "storm"
	if id in ["oath","banner","lastStand","beacon","refuge","bulwark"]:
		return "light"
	if unit.side == 1:
		return {"shaman":"shadow","bat":"storm","golem":"earth","slime":"nature"}.get(unit.species,"enemy")
	return skill.get("element",unit.weapon)


static func _motion(skill: Dictionary, unit: Dictionary) -> String:
	if unit.side == 1:
		return {"bat":"shoot","shaman":"cast","golem":"smash","slime":"dash"}.get(unit.species,"slash")
	if skill.get("group","") == "magic":
		return "cast"
	if unit.weapon == "bow":
		return "shoot"
	match skill.get("fx",""):
		"rush": return "dash"
		"cleave","sweep": return "spin"
		"execute": return "smash"
		"pierce","thrust","skewer": return "thrust"
		"aegis","riposte","banner": return "guard"
	return {"spear":"thrust","shield":"thrust","hammer":"smash","axe":"smash"}.get(unit.weapon,"slash")


func configure(events: Array, units: Array, frames: Array, catalog: Dictionary) -> void:
	entries.clear()
	var actors := {}
	var seen := {}
	var recent := {}
	var active_skills := {}
	for unit in units:
		actors[unit.id] = unit
		var own := {}
		for skill in unit.get("skills",[]):
			if skill is Dictionary:
				own[skill.id] = skill
		var ultimate = unit.get("ultimate",{})
		if ultimate:
			own[ultimate.id] = ultimate
		active_skills[unit.id] = own
	for e in events:
		if not actors.has(e.from) or not actors.has(e.to):
			continue
		var unit = actors[e.from]
		var skill: Dictionary = active_skills[e.from].get(e.skill,catalog.get(e.skill,{}))
		var id: String = e.skill
		var ultimate: bool = e.get("ultimate",false) or skill.get("ultimate",false) or id.begins_with("ult_")
		var composed: bool = ultimate and skill.get("composed",false)
		var passive: bool = e.kind=="passive" or id=="trait"
		var basic: bool = id.is_empty() and not passive
		var reaction: bool = id in ["riposte","thorn"] and not e.get("cast_id",0) and e.kind=="attack"
		var key := "%s/%s/%d" % [e.from,e.get("passive",id),e.get("cast_id",0) if e.get("cast_id",0) else -e.tick]
		var lead := not seen.has(key)
		var hit_frame = frames[clampi(e.tick,0,frames.size()-1)].units
		var origin: Vector2 = e.get("origin",hit_frame[e.from].pos)
		var target: Vector2 = hit_frame[e.to].pos
		var modules = skill.get("modules",{})
		var motion: String = e.get("motion",modules.get("timing",{}).get("motion",""))
		if motion.is_empty() or (basic and unit.side==0):
			motion = _motion(skill,unit)
		# Match the alternate baked sword poses to the actual blade path.
		if id in ["jab","stiletto","kidney","drill","trident","staffJab","pommel"]:
			motion = "thrust"
		elif id in ["execute","overhead","moon","verdict"]:
			motion = "smash"
		elif id in ["cleave","crescent","scissor"]:
			motion = "slash"
		var fx: String = "" if composed else skill.get("fx","")
		var area: String = modules.get("area","single")
		var radius: float = modules.get("radius",0)
		var buff: bool = e.kind in ["heal","shield"] or (e.kind=="cast" and (motion in ["guard","heal"] or area in ["self","party"]))
		var bolt: bool = not buff and (motion=="shoot" or id in FLYING or unit.species=="shaman")
		var rain: bool = not composed and (id in FALLING or (fx=="rain" and id!="fireball"))
		var repeated: bool = not lead and e.tick > seen[key].event.tick
		var tags := _tags(modules) if composed else []
		var aftershock := false
		if repeated and "aftershock" in tags:
			for effect in modules.get("effects",[]):
				if effect[0]=="aftershock" and e.tick==seen[key].event.tick+effect[2]:
					aftershock = true
		var tick_damage := reaction
		if repeated:
			tick_damage = id in ["venom","rend"]
			for action in modules.get("effects",skill.get("effects",[])):
				if action[0] in DOT and e.tick-seen[key].event.tick>modules.get("timing",{}).get("interval",0)*(modules.get("hits",1)-1):
					tick_damage = true
			if composed and e.tick-seen[key].event.tick>modules.get("timing",{}).get("interval",0)*(modules.get("hits",1)-1):
				tick_damage = tags.any(func(tag): return tag in DOT)
		var windup: float = e.get("windup",modules.get("timing",{}).get("windup",0))
		if windup <= 0:
			windup = 3.5 if bolt else 2.4
		if repeated:
			windup = 0.0 if tick_damage else 1.65
		if reaction or passive:
			windup = 0
		var flight := minf(windup*.66,clampf(origin.distance_to(target)*.012,1.05,2.8)) if bolt else 0.0
		var release: Vector2 = origin
		if bolt:
			var launch_time := maxf(0,e.tick-flight)
			var first := clampi(floori(launch_time),0,frames.size()-1)
			var p: Vector2 = frames[first].units[e.from].pos
			var q: Vector2 = frames[mini(first+1,frames.size()-1)].units[e.from].pos
			release = p.lerp(q,launch_time-first)
		var lane := 0
		if recent.has(e.to) and e.tick-recent[e.to].x<5:
			lane = (recent[e.to].y+1)%4
		recent[e.to] = Vector2i(e.tick,lane)
		var element: String = modules.get("element","light") if ultimate else _element(skill,unit,e.kind)
		var palette: Array = PALETTES.get(element,PALETTES.sword)
		var tint := Color(skill.get("hue","#ffffff"))
		var accent := Color(palette[2]).lerp(tint,.35 if ultimate else .08)
		var signature: int = int(id.hash()%997)
		var cue = {
			"composed":composed,"aftershock":aftershock,"condition":modules.get("condition","ready"),"tags":tags,"attack":modules.get("attack","strike"),
			"move":modules.get("move","stand"),"hits":maxi(1,modules.get("hits",1)),
			"landing":hit_frame[e.from].pos,
			"event":e,"id":id,"recipe":skill.get("archetype",""),"reach":modules.get("reach",0),"name":skill.get("name",""),"fx":fx,"motion":motion,"element":element,
			"lead":lead,"secondary":not lead and not repeated,"repeat":repeated,"dot":tick_damage,
			"ultimate":ultimate,"basic":basic,"passive":passive,"buff":buff,"rain":rain,"bolt":bolt,
			"area":area,"radius":radius,"origin":origin,"release":release,"target":target,
			"start":e.tick-windup,"windup":windup,"flight":flight,"lane":lane,"seed":signature,
			"palette":[Color(palette[0]),Color(palette[1]),accent,Color(palette[3])],
			"chain_from":seen[key].last if not lead else release,
			"last":target,"player":unit.side==0,
		}
		if lead:
			seen[key] = cue
		else:
			seen[key].last = target
		entries.append(cue)


# One pass per displayed frame, independent of the cursor used for sounds.
# Return only nearby effects and the current attack pose for each actor.
func sample(time: float, view: Rect2) -> Dictionary:
	var visible := []
	var poses := {}
	var flashes := {}
	var kick := 0.0
	for cue in entries:
		var e = cue.event
		var age: float = time-e.tick
		if time<cue.start or age>(8 if cue.ultimate else 5.8):
			continue
		if not view.grow(120).intersects(Rect2(cue.origin,Vector2.ZERO).expand(cue.target).grow(2)):
			continue
		visible.append(cue)
		if age>=0 and age<1.45 and e.kind=="attack" and e.amount>0:
			flashes[e.to] = 1.0-age/1.45
			if e.amount>=18 or cue.ultimate:
				kick = maxf(kick,(5 if cue.ultimate else 2.9)*flashes[e.to])
		if cue.passive or cue.secondary or cue.dot or cue.aftershock:
			continue
		var clock: float = time-(e.tick-cue.flight)
		if clock>2.25:
			continue
		var weight := absf(clock) - (.3 if cue.ultimate else .0)
		if poses.has(e.from) and poses[e.from].weight<weight:
			continue
		var warm := maxf(.3,cue.windup-cue.flight)
		var phase := clampi(floori(3+clock*3/warm),0,2) if clock<0 else (3 if clock<.55 else (4 if clock<1.32 else 5))
		var variant := -1
		match cue.motion:
			"thrust","dash": variant=0
			"smash": variant=1
			"slash": variant=2
		var leap := 0.0
		var opacity := 1.0
		var teleport = null
		if cue.composed and cue.lead and cue.move=="leap":
			var progress := clampf(age+1,0,1)
			leap = 42*4*progress*(1-progress)
		elif cue.composed and cue.lead and cue.move=="blink":
			opacity = absf(clampf(age+1,0,1)*2-1)
			if age>=-1 and age<0:
				teleport = cue.origin if age<-.5 else cue.landing
		elif cue.id in ["vault","overhead","chop","slam","splitRock","timber"] or (cue.ultimate and not cue.composed and cue.motion=="smash"):
			leap = sin(PI*clampf(-clock/warm,0,1))*(26 if cue.ultimate else 12)
		poses[e.from] = {"phase":phase,"variant":variant,"weight":weight,"lift":leap,"opacity":opacity,"teleport":teleport,
			"direction":cue.target.x-cue.release.x}
	return {"visible":visible,"poses":poses,"flashes":flashes,"kick":kick}


func _set_palette(cue: Dictionary) -> void:
	_ink = cue.palette[0]
	_edge = cue.palette[1]
	_color = cue.palette[2]
	_light = cue.palette[3]


func _rect(p: Vector2, w: float, h: float, c: Color) -> void:
	if w>0 and h>0:
		_canvas.draw_rect(Rect2(p.round(), Vector2(maxf(1,roundf(w)),maxf(1,roundf(h)))), c)


func _line(a: Vector2, b: Vector2, c: Color, w: float = 1.0) -> void:
	_canvas.draw_line(a.round(),b.round(),c,maxf(1,roundf(w)),false)


func _kite(a: Vector2, b: Vector2, width: float, color: Color, at: float = .5) -> void:
	if width<=.1 or a.distance_squared_to(b)<2:
		return
	var tip := a.lerp(b,at)
	var side := a.direction_to(b).orthogonal()*width
	_canvas.draw_primitive(PackedVector2Array([a.round(),(tip+side).round(),b.round(),(tip-side).round()]),PackedColorArray([color]),PackedVector2Array())


func _star(p: Vector2, r: float, tint: Color, alpha: float = 1.0) -> void:
	_rect(p-Vector2(1,r),3,2*r+1,Color(tint,alpha))
	_rect(p-Vector2(r*.72,1),r*1.44+1,3,Color(tint,alpha))
	_rect(p-Vector2(1,1),3,3,Color(WHITE,alpha))


func _ring(p: Vector2, radius: float, ratio: float, col: Color, width: float, start: float = 0.0, span: float = TAU) -> void:
	if radius<1:
		return
	var points := PackedVector2Array()
	var count := clampi(int(radius*absf(span)*.2),8,72)
	for j in count+1:
		var dir := Vector2.from_angle(start+span*j/count)
		points.append((p+dir*Vector2(radius,radius*ratio)).round())
	_canvas.draw_polyline(points,col,maxf(1,roundf(width)),false)


# Sword trails use three offset, tapered arcs with a broken fringe.
func _crescent(center: Vector2, radius: float, angle: float, span: float, width: float, fade: float, flat: float = 1.0) -> void:
	if fade<=0 or width<.3:
		return
	var last := center
	var count := clampi(int(radius*absf(span)*.27),12,66)
	for i in count+1:
		var t := float(i)/count
		var d := Vector2.from_angle(angle+span*(t-.5))*Vector2(1,flat)
		var p := center+d*(radius+sin(t*PI)*2.5)
		var w := width*pow(maxf(0,sin(PI*t)),.7)
		if i:
			_line(last,p,Color(_edge,fade),w*1.75)
			_line(last-d*w*.16,p-d*w*.16,Color(_color,fade),w*1.16)
			_line(last-d*w*.33,p-d*w*.33,Color(_light,fade),w*.58)
			if i%4==1 and w>5:
				_kite(p+d*w*.25,p+d*w*1.45-d.orthogonal()*5,2,Color(_edge,fade))
		last=p


func _sigil(pos: Vector2, r: float, a: float, phase: float, ornate: bool) -> void:
	_ring(pos,r,.48,Color(_ink,a*.75),4)
	_ring(pos,r,.48,Color(_color,a),2)
	for i in (8 if ornate else 4):
		var angle := phase+TAU*i/(8 if ornate else 4)
		var dir := Vector2.from_angle(angle)*Vector2(1,.48)
		_ring(pos,r*.84,.48,Color(_light,a),1,angle+.07,.44 if ornate else .91)
		_kite(pos+dir*(r-6),pos+dir*(r+7),3,Color(_light,a))
	if ornate:
		for i in 3:
			_ring(pos,r*.65,.48,Color(_color,a*.8),3,-phase+TAU*i/3,1.45)


func floor_pass(canvas: Node2D, cues: Array, time: float, positions: Dictionary) -> void:
	_canvas=canvas
	for c in cues:
		if c.dot or c.passive or c.secondary or c.basic:
			continue
		_set_palette(c)
		var age: float = time-c.event.tick
		var p: Vector2 = positions[c.event.from]
		var target: Vector2 = c.target
		var a := clampf(1-age*.38,.0,1)
		var t := clampf(1+age/maxf(c.windup,.1),0,1)
		if age<0 and (c.motion=="cast" or c.ultimate):
			_sigil(p,23+t*11,.35+t*.65,time*.19,c.ultimate)
			for i in 5:
				var d := Vector2.from_angle(i*TAU/5+time*.35)
				_star(p+d*Vector2(29,13)-Vector2(0,10+fmod(t*45+i*9,45)),2+t*2,_light,t)
		if age>=2.6:
			continue
		if c.composed:
			if c.lead:
				if age<0:
					_trigger(c,c.origin,t)
				_aim(c,t,a)
				_travel(c,age)
			continue
		if c.area=="circle" or c.rain or c.id in BURST or c.ultimate:
			var r := clampf(c.radius,38,130)
			if c.ultimate:
				r=maxf(r,61)
			var center: Vector2 = p if c.id in ["sweep","cleave","wheel","cyclone","quakeRing"] else target
			_sigil(center,r*(.84+.16*t),a*(.4+t*.46),time*.056,c.ultimate)
		elif c.area=="cone" and age<0:
			var angle := p.angle_to_point(target)
			var radius := clampf(maxf(c.radius,p.distance_to(target)),40,166)
			for signum in [-1,1]:
				_line(p,p+Vector2.from_angle(angle+signum*PI/3)*radius,Color(_edge,t*.64),2)
			_ring(p,radius,1.0,Color(_color,t*.58),2,angle-PI/3,TAU/3)
		elif c.area=="line" and age<0:
			var n := p.direction_to(target).orthogonal()*clampf(c.radius,10,48)
			var end := p+p.direction_to(target)*maxf(p.distance_to(target),c.reach)
			for side in [-1,1]:
				_line(p+n*side,end+n*side,Color(_color,.42*t),1)
		if c.motion=="dash" and age<1:
			_kite(c.origin,target,9,Color(_edge,.39*a*t))


func _impact(p: Vector2, dir: Vector2, t: float, size: float, seed_value: int) -> void:
	var a := clampf(1.0-t/3.8,0,1)
	if a<=0:
		return
	if t<1.1:
		var r := (1-t/1.1)*size
		_kite(p-dir*r*1.45,p+dir*r*1.9,r*.29,_light)
		_kite(p-dir.orthogonal()*r,p+dir.orthogonal()*r,r*.24,WHITE)
	for i in (11 if size>17 else 6):
		var vector := Vector2.from_angle(i*2.4+seed_value*.13)
		var d := size*(.5+((i*31+seed_value)%9)*.11)
		var q := p+vector*d*(.35+1.9*(1-a*a))+Vector2(0,t*t*.61)
		_kite(q-vector*d*.66*a,q+vector*3*a,2.3*a,Color(_color if i%2 else _light,a))
		if i%3==1:
			_rect(q+vector*4,2,2,Color(WHITE,a))


func _thunder(origin: Vector2, dest: Vector2, time: float, alpha: float, strength: float) -> void:
	var n := origin.direction_to(dest).orthogonal()
	var segments := clampi(roundi(origin.distance_to(dest)/10),5,28)
	var points := PackedVector2Array([origin.round()])
	for j in range(1,segments):
		var noise := sin(j*234.2+floorf(time*2.6)*271.4)
		var p := origin.lerp(dest,float(j)/segments)+n*noise*(7+strength)
		points.append(p.round())
		if j%4==2:
			var branch := p+n*noise*15-Vector2(1,9)
			_line(p,branch,Color(_color,alpha),2)
			_line(branch,branch+n*noise*20+Vector2(3,4),Color(_light,alpha))
	points.append(dest.round())
	_canvas.draw_polyline(points,Color(_edge,alpha*.45),strength*4)
	_canvas.draw_polyline(points,Color(_color,alpha),strength*1.85)
	_canvas.draw_polyline(points,Color(WHITE,alpha),strength*.8)


func _missile(c: Dictionary, start: Vector2, finish: Vector2, age: float) -> void:
	if age>=.48 or c.flight<=0:
		return
	var t := clampf(1+age/c.flight,0,1)
	var aim := start.direction_to(finish)
	if t<=0:
		_star(start,3+sin(age*9)*1.5,_light)
		return
	var arc := 23.0 if c.id in ["signal","barrage","hunter","burst","boulder","ricochet"] else 4.0
	var p := start.lerp(finish,t)+UP*4*t*(1-t)*arc
	var normal := aim.orthogonal()
	var prior := start.lerp(finish,maxf(t-.26,0))
	var q := prior+UP*4*maxf(t-.26,0)*(1.26-t)*arc
	var d := q.direction_to(p)
	if d==Vector2.ZERO:
		d=aim
	var r := 5 if c.basic else 8
	var a := clampf(1-age*2.4,0,1)
	_kite(q-d*12,p+d*4,r*.75,Color(_edge,a*.68),.85)
	_kite(q,p,r*.33,Color(_light,a),.88)
	if (c.motion=="shoot" and c.player) or c.id=="cast":
		_line(p-d*26,p,Color(_ink,a),4)
		_line(p-d*25,p,Color(_light,a),2)
		_kite(p-d*6,p+d*8,4,Color(WHITE,a),.24)
		for k in [-1,1]:
			_line(p-d*20,p-d*27+normal*4*k,Color(_color,a),3)
		if c.id in ["snipe","longbow","hawk"]:
			_line(start,p,Color(_light,a*.44),2)
			_star(p,6,_light)
	else:
		_kite(p-d*r,p+d*r,r,Color(_edge,a))
		_kite(p-d*r*.8,p+d*r*.8,r*.72,Color(_light,a))
		_star(p,r*.8,WHITE,a)
		for i in 7:
			var tip := p-d*(i*4)-normal*sin(i*.74+age*5)*r
			_rect(tip,4-i*.4,3,Color(_color,a))


func _pillar(p: Vector2, t: float, width: float, height: float) -> void:
	if t<-.7 or t>=3.3:
		return
	var s := clampf(1+minf(t,0)*1.4,0,1)*pow(1-maxf(t,0)/3.3,1.6)
	if s<.01:
		return
	for i in 4:
		var w: float = width*s*[1.0,.79,.47,.17][i]
		var tone: Color = [_ink,_edge,_color,_light][i]
		_rect(p-Vector2(w*.5,height),w,height,tone)
		_kite(p+UP*(50-i*6),p+Vector2(0,9),w*.95,tone,.83)
	for k in [-1,1]:
		for i in 6:
			var dx: int = k*(i*6+5)
			var q := p+Vector2(dx,2+sin(i)*4)
			var peak := q+Vector2(dx*.63,-1)*(1.2*s)+UP*(8+((i*71)%29))*s
			_kite(q+Vector2(0,6),peak,(8-i*.75)*s,_edge,.26)
			_kite(q,peak.lerp(q,.27),4*s,_light,.25)
			_rect(p+Vector2(dx*1.6,-fposmod(i*29+t*42,109)),3,7,Color(_color,s))


func _shards(p: Vector2, t: float, stone: bool, seed_value: int) -> void:
	for i in 7:
		var j := i-3
		var delay := absf(j)*.19
		var a := clampf(1-(t-delay)*.29,0,1)
		var height := clampf((t+.5-delay)*2,0,1)*a
		if height<=0:
			continue
		var base := p+Vector2(j*10,sin(i*4)*5)
		var tip := base+Vector2(j*6,-(34+(i*29+seed_value)%32))*height
		var w := (12 if stone else 9)*height
		_kite(base+Vector2(0,7),tip,w+2,_ink,.28)
		_kite(base+Vector2(0,4),tip,w,_edge,.26)
		_kite(base+Vector2(-w*.4,0),tip,w*.52,_color,.22)
		_line(base-Vector2(w*.7,4),tip,_light,2)
		if stone:
			_line(base-Vector2(w,4),base+Vector2(w,-8),_ink,2)
			_rect(tip-Vector2(3,2),7,4,_light)


func _ward(p: Vector2, age: float, heal: bool, seed_value: int) -> void:
	var fade := clampf(1-maxf(age,0)/5,0,1)
	var rise := clampf(1+age,0,1)
	var r := (22+rise*6)*fade
	if r<1:
		return
	if heal:
		for j in 7:
			var v := p+Vector2(sin(j*3.7+age*.42)*24,25-fposmod(7*j+age*13,58))
			var alpha := fade*.95
			_rect(v-Vector2(1,5),3,10,Color(_color,alpha))
			_rect(v-Vector2(5,1),10,3,Color(_color,alpha))
			_rect(v-Vector2(1,1),3,3,Color(WHITE,alpha))
		_ring(p+Vector2(0,21-age*4),25,.33,Color(_light,fade),2)
	else:
		var offset := age*.1+seed_value*.047
		for i in 6:
			var vector := Vector2.from_angle(i*PI/3+offset)
			var adjacent := Vector2.from_angle((i+1)*PI/3+offset)
			var u := p+vector*r
			var v := p+adjacent*r
			_line(u,v,Color(_edge,fade),4)
			_line(u,v,Color(_light,fade),2)
			if i%2==0:
				_star(u,3,_color,fade)
		_ring(p,r+4,1,Color(_color,fade*.47),1)
		if age>=0 and age<2:
			_kite(p+UP*12,p-UP*16,10,_color,.35)
			_kite(p+UP*8,p-UP*12,7,_ink,.28)
			_star(p,6,_light)


func _motif(c: Dictionary, p: Vector2, t: float) -> void:
	var a := clampf(1-t/4,0,1)
	var offset: float = c.seed*.21+t*.45
	if t<0 or a<=0:
		return
	match c.element:
		"fire":
			for j in 10:
				var root := p+Vector2((j-5)*5,11+sin(j)*5)
				var top := root+Vector2(sin(j+t*3)*8,-(15+(j*47)%29)*a)
				_kite(root,top,6*a,_edge,.3)
				_kite(root,top.lerp(root,.22),3*a,_light,.2)
		"ice":
			for j in 6:
				var d := Vector2.from_angle(offset+j*TAU/6)
				_kite(p+d*11,p+d*(28+t*4),4*a,_color,.74)
				_line(p+d*15,p+d*(28+t*4),Color(WHITE,a),1)
		"wind":
			for j in 3:
				_crescent(p+Vector2(0,15-j*13),17+j*6,offset+j*2,3.8,3,a,.34)
		"earth":
			for i in 9:
				var q := p+Vector2((i-4)*(4+t*1.9),i*7%17-21*t+t*t*6)
				_rect(q,7*a,7*a,_ink)
				_rect(q,6*a,5*a,_color)
		"nature":
			for i in 8:
				var d := Vector2.from_angle(i*TAU/8+offset)
				var q := p+d*(12+t*7)
				_kite(q-d.orthogonal()*6,q+d.orthogonal()*7,4*a,_color)
				_line(q,q+d.orthogonal()*6,Color(_light,a))
		"light":
			for i in 6:
				var d := Vector2.from_angle(i*TAU/6+offset*.3)
				_kite(p+d*8,p+d*(34+t*4),4*a,Color(_light,a),.18)
		"shadow":
			_canvas.draw_circle(p,15*a,Color(_ink,a*.76),true)
			_ring(p,19*a,.84,Color(_color,a),3)
			for j in 2:
				_crescent(p,29-t*4,-offset+j*PI,2.45,6,a)
		"storm":
			if t<2.1:
				_thunder(p+Vector2(-15,-72),p,t,a,1.45)


func _rain(c: Dictionary, p: Vector2, age: float) -> void:
	for j in 7:
		var t := age+absf(j-3)*.16
		if t>0 or t< -2.25:
			continue
		var foot := p+Vector2((j-3)*10,sin(j*2.4)*11)
		var d := Vector2(.31,1).normalized()
		var q := foot+d*t*57
		_kite(q-d*46,q,4,Color(_edge,.7),.91)
		_line(q-d*22,q,_light,2)
		if c.element=="ice":
			_kite(q-d*14,q+d*6,5,_color,.4)
		elif c.element=="bow":
			_kite(q-d*6,q+d*6,3,WHITE,.4)
		else:
			_star(q,4,_light)


func _swing(c: Dictionary, origin: Vector2, dest: Vector2, age: float) -> void:
	var dir := origin.direction_to(dest)
	if dir==Vector2.ZERO:
		dir=Vector2.RIGHT
	var a := clampf(1.0-absf(age-.12)/1.95,0,1)
	if a<=0:
		return
	var scale := .53 if c.basic else (1.25 if c.ultimate else 1.0)
	var signum := 1.0 if c.seed%2 else -1.0
	var angle := dir.angle()
	var radius := clampf(origin.distance_to(dest),25,86)
	var mode: String = c.motion
	if c.id in ["cleave","crescent","needleFan","scissor","hew","splitRock"]:
		mode="fan"
	if c.id in ["wheel","vortex","windmill","cyclone","moonStaff","sweep"]:
		mode="spin"
	match mode:
		"fan":
			_crescent(origin,radius,angle+age*.48,2.7,13*scale,a)
			var cuts := 5 if c.id=="needleFan" else 3
			for i in cuts:
				var d := dir.rotated((i-float(cuts-1)*.5)*.45)
				_kite(origin+d*12,origin+d*radius,3*scale,Color(_light,a*.85))
		"spin":
			var r := maxf(39,radius)*(.85+.15*a)
			for j in 2:
				_crescent(origin,r,angle+j*PI+age*1.65,2.93,10*scale,a,.83)
		"thrust","dash":
			var n := dir.orthogonal()
			var tip := dest+dir*clampf(age*18,-38,19)
			_kite(origin-dir*11,tip+dir*6,9*scale*a,Color(_edge,a),.74)
			_kite(origin,tip+dir*6,5*scale*a,Color(_color,a),.72)
			_kite(origin,tip+dir*7,2.3*scale,Color(WHITE,a),.74)
			if not c.basic:
				for k in [-1,1]:
					_kite(origin+n*10*k,tip+n*6*k,2,Color(_light,a),.83)
		"smash":
			_crescent(dest-dir*26,29,angle+age*1.35,2.55,12*scale,a)
			_kite(dest+UP*59,dest+Vector2(0,13),7*scale*a,Color(_light,a),.83)
		_:
			var tilt := signum*age*1.37
			var center := dest-dir*28
			_crescent(center,29,angle+tilt,2.6,9*scale,a)
			if c.fx in ["rend","flurry"] or c.id in ["scissor","fang"]:
				_crescent(dest+dir*19,22,angle+PI-tilt,2.65,6*scale,a)


# Ultimate recipes keep their own silhouettes even when two students have
# the same element. Area, direction and stage are taken from the cast.
func _finisher(c: Dictionary, p: Vector2, age: float, a: float) -> void:
	var origin: Vector2 = c.origin+UP*24
	var direction := origin.direction_to(p)
	var normal := direction.orthogonal()
	match c.recipe:
		"guardian","mirror","bastion":
			var center := origin if c.recipe=="mirror" else p
			for side in [-1,1]:
				var outer := center+Vector2(38*side,-24)
				var tip := center+Vector2(0,38)
				var shoulder := center+Vector2(31*side,14)
				var peak := center+UP*37
				for segment in [[peak,outer],[outer,shoulder],[shoulder,tip]]:
					_line(segment[0],segment[1],Color(_edge,a),7)
					_line(segment[0],segment[1],Color(_light,a),3)
				_kite(center+Vector2(0,17),outer,4,Color(_color,a))
			if c.recipe=="mirror":
				_thunder(origin,p,age,a,2.3)
		"breaker":
			for j in range(-4,5):
				var d := direction.rotated(j*PI/12)
				var end: Vector2 = origin+d*minf(c.radius,46+age*47)
				_kite(origin+d*15,end,11*a,Color(_edge,a*.62),.67)
				_kite(origin+d*22,end,5*a,Color(_light,a),.72)
		"volley","hunt":
			for i in range(-2,3):
				var q := p+normal*i*8
				var tail := origin+normal*i*16
				_kite(tail,q+direction*(age*40+18),6*a,Color(_color,a),.87)
				_line(tail,q+direction*(age*40+18),Color(_light,a),2)
			_star(p,12*a,_light,a)
		"duel":
			for j in 4:
				var d := direction.rotated(j*PI/4+age*.33)
				_kite(p-d*56,p+d*56,6*a,Color(_edge,a))
				_kite(p-d*53,p+d*53,3*a,Color(_light,a))
		"rescue":
			for side in [-1,1]:
				for i in 6:
					var root := p+Vector2(side*13,17-i*3)
					var tip := root+Vector2(side*(30+i*6),-12-i*7-age*6)
					_kite(root,tip,7*a,Color(_color,a))
					_kite(root,tip,3*a,Color(WHITE,a))
			_star(p,15*a,_light,a)
		"bind":
			for i in 6:
				var d := Vector2.from_angle(i*TAU/6)
				for j in 4:
					var q := p+d*(21+j*11+age*3)
					_ring(q,7,.65,Color(_light,a),2)
		_:
			_pillar(p+Vector2(0,19),age,32,157)


# Collect visual tags once. The effect tuple order still belongs to the
# simulator, and a rider may have already been folded into the same list.
static func _tags(modules: Dictionary) -> Array:
	var result := []
	var actions: Array = modules.get("effects",[]).duplicate()
	var rider = modules.get("rider",[])
	if rider:
		actions.append(rider)
	for action in actions:
		if action is Array and not action.is_empty() and action[0] not in result:
			result.append(action[0])
	return result


# A small sign at the caster's feet identifies why the skill triggered.
func _trigger(c: Dictionary, p: Vector2, progress: float) -> void:
	var tone := Color(_light,progress*.74+.25)
	var core := p+UP*7
	match c.condition:
		"ally_low","danger","patient","crisis","hurt","desperate":
			_rect(core-Vector2(3,12),6,24,tone)
			_rect(core-Vector2(11,3),22,6,tone)
		"blocked","interrupt","marked":
			_ring(core,12,.96,tone,2)
			_kite(core+Vector2(-9,9),core+Vector2(9,-9),3,tone)
		"crowd","flanked","close":
			for i in 4:
				var d := Vector2.from_angle(i*TAU/4+progress)
				_kite(core+d*23,core+d*7,4,tone,.37)
		"execute","finish","casting":
			for k in [-1,1]:
				_kite(core-Vector2(k*10,10),core+Vector2(k*10,10),3,tone)
		_:
			_star(core,8,tone)


# The targeting marks use the same world-space radius as the encounter.
# In particular a cone starts at the landing point, not the first victim.
func _aim(c: Dictionary, t: float, fade: float) -> void:
	var p: Vector2 = c.landing
	var q: Vector2 = c.target
	var d := p.direction_to(q)
	if d == Vector2.ZERO:
		d = Vector2.RIGHT
	var n := d.orthogonal()
	var r := maxf(10,c.radius)
	var lead := minf(1,.18+t)
	var tone := Color(_color,lead*fade*.8)
	match c.area:
		"cone":
			for side in [-1,1]:
				var edge := d.rotated(side*PI/3)
				_line(p,p+edge*r,tone,2)
				_kite(p+edge*(r-12),p+edge*(r+2),4,tone)
			_ring(p,r,1,tone,2,d.angle()-PI/3,TAU/3)
			_ring(p,r*t,1,Color(_light,.35*fade),2,d.angle()-PI/3,TAU/3)
		"line":
			var reach := maxf(c.reach,p.distance_to(q))
			for side in [-1,1]:
				var start : Vector2 = p+n*r*side
				_line(start,start+d*reach,tone,2)
				for i in 4:
					var arrow : Vector2 = start+d*reach*fposmod(t*.65+i*.25,1)
					_kite(arrow-d*11,arrow+d*3,4,tone,.75)
		"chain":
			_ring(q,29,.5,tone,2)
			for i in 7:
				var node := p.lerp(q,fposmod(t*.75+i/7.0,1))
				_ring(node,4,.68,Color(_light,fade*.8),1)
		"circle":
			_sigil(q,r,.74*fade,t*.87,true)
			_ring(q,r,1.0,Color(_color,fade*.48),2)
		"party","self":
			_sigil(p,46,fade,t*.8,true)
			if p.distance_to(q)>32:
				_kite(p,q,3,Color(_light,.49*fade))
		_:
			for i in 4:
				var aim := t*.65+PI*i*.5
				var dist := 25+18*(1-t)
				_ring(q,dist,.72,tone,3,aim,.84)
				_kite(q+Vector2.from_angle(aim)*(dist+8),q+Vector2.from_angle(aim)*(dist-6),3,tone)


func _travel(c: Dictionary, age: float) -> void:
	var a: Vector2 = c.origin
	var b: Vector2 = c.landing
	var d := a.direction_to(b)
	var n := d.orthogonal()
	var fade := clampf(1-age*.55,0,1)
	var t := clampf(1+age,0,1)
	if age < -1.35 or fade<=0 or a.distance_squared_to(b)<16:
		return
	match c.move:
		"leap":
			for i in 13:
				var x := t*i/12.0
				var p := a.lerp(b,x)+UP*(17+42*4*x*(1-x))
				_rect(p,3,3,Color(_light,fade*(.28+i*.06)))
				if i%4==3:
					_star(p,4,_color,fade)
			if age>=0:
				_ring(b,18+age*31,.38,Color(_light,fade),3)
		"blink":
			for point in [a,b]:
				_ring(point+UP*24,27,.57,Color(_color,fade),2,t*TAU,PI*1.75)
				for i in 8:
					var h := fposmod(11*i+t*47,54)
					var p : Vector2 = point+Vector2(sin(i*33)*14,-h)
					_rect(p,2+(i%3),9,Color(_light,fade))
					_star(p,2,_color,fade*.72)
		"dash","intercept","break","retreat":
			for j in [-1,0,1]:
				var start : Vector2 = a+UP*21+n*j*9
				var end : Vector2 = start.lerp(b+UP*21+n*j*6,t)
				_kite(start,end,5,Color(_edge,fade*.64),.84)
				_line(start,end,Color(_light,fade*.84),2)
			if c.move=="intercept":
				_ward(b+UP*20,age,false,c.seed)
			elif c.move=="break":
				_crescent(a.lerp(b,t)+UP*16,25,d.angle(),2.5,8,fade)
			elif c.move=="retreat":
				_ring(a,12+t*28,.42,Color(_color,fade),2)


# Each control or support sign occupies its own part of the target. These
# are short contact accents, not a second clock for status durations.
func _status_signs(c: Dictionary, p: Vector2, age: float) -> void:
	var fade := clampf((5.7-age)*.45,0,1)
	if age<.5 or fade<=0:
		return
	var feet := p+Vector2(0,21)
	var angle := age*1.9
	var gold := Color("ffe67b",fade)
	var shade := Color(_color,fade)
	for tag in c.tags:
		if tag in ["ward","brace","barrier","party"] and c.event.kind!="shield":
			continue
		if c.buff and tag in ["stun","root","push","pull","slow","sunder","delay","weaken","aftershock","mark","bleed","poison","burn"]:
			continue
		match tag:
			"stun":
				var top := p+UP*36
				_ring(top,18,.32,gold,1)
				for j in 3:
					var q := top+Vector2.from_angle(angle+j*TAU/3)*Vector2(18,6)
					_star(q,5,gold,fade)
			"root","bind":
				for j in 6:
					var root := feet+Vector2.from_angle(j*PI/3)*Vector2(22,8)
					_kite(root,root.lerp(p,.42)+UP*11,4,Color("6ddc74",fade))
				_ring(feet+UP*4,21,.39,Color("c3ff8e",fade),3)
			"push","pull":
				var d: Vector2 = c.origin.direction_to(c.target)*(-1 if tag=="pull" else 1)
				for i in 3:
					var q := p+d*(i*8+age*9)
					for side in [-1,1]:
						_line(q,q+d.orthogonal()*side*8-d*7,shade,3)
			"sunder":
				for side in [-1,1]:
					var q := p+Vector2(side*(13+age*2.8),-7+age*1.4)
					_kite(q+UP*12,q-UP*13,7,Color("ed7e42",fade),.3)
					_line(q+UP*10,q+Vector2(-side*4,6),gold,2)
			"mark":
				var top := p+UP*34
				_ring(top,9,1,Color("ff5c42",fade),2)
				for j in 4:
					var d := Vector2.from_angle(j*PI/2)
					_line(top+d*5,top+d*14,gold,2)
			"delay":
				var top := p+UP*37
				_ring(top,10,1,Color("ff8962",fade),3)
				_line(top+Vector2(7,-7),top+Vector2(-7,7),gold,3)
			"weaken":
				for i in 3:
					var q := p+Vector2(21,6-i*9+fposmod(age*8,11))
					for side in [-1,1]:
						_line(q,q+Vector2(side*7,-7),Color("e6a3ff",fade),3)
			"aftershock":
				_ring(feet,31-age*4,.56,shade,2)
				_ring(feet,26-age*3,.56,gold,2,-angle,3.3)
			"slow","chill":
				var q := p+Vector2(23,-18)
				_ring(q,11,1,Color("94e8ff",fade),2)
				_line(q,q+UP*7,Color(WHITE,fade),2)
				_line(q,q+Vector2.from_angle(age*.6)*9,Color("94e8ff",fade),2)
			"burn","bleed","poison":
				for i in 5:
					var rise := fposmod(i*7+age*10,36)
					var q := p+Vector2((i-2)*10,21-rise)
					if tag=="burn":
						_kite(q,q+Vector2(sin(angle+i)*6,-17),5,Color("ff5628",fade),.32)
						_kite(q,q+UP*9,3,gold,.28)
					elif tag=="bleed":
						var drop := q+Vector2(0,2*rise-30)
						_kite(drop,drop+Vector2(0,10),3,Color("ff3251",fade),.74)
					else:
						_ring(q,3+i%3,1,Color("9dff4e",fade),2)
						_rect(q-UP,2,2,Color(WHITE,fade))
			"barrier","ward","brace","party":
				for j in 4:
					var turn := j*TAU/4+age*.13
					_ring(p,32,1,shade,3,turn,1.17)
					_kite(p+Vector2.from_angle(turn)*28,p+Vector2.from_angle(turn)*37,3,gold)
			"quicken","refresh","haste","empower","inspire","rally":
				var strength: bool = tag in ["empower","inspire","rally"]
				for i in 3:
					var q := p+Vector2(-23,21-i*9-fposmod(age*7,11))
					for signum in [-1,1]:
						_line(q,q+Vector2(signum*7,6),gold if strength else shade,3 if strength else 2)
				if strength:
					_kite(p+Vector2(23,9),p+Vector2(23,-26),6,gold,.8)
			"thorns","thorn":
				for j in 12:
					var d := Vector2.from_angle(j*PI/6+age*.18)
					_kite(p+d*23,p+d*36,4,Color("c3ff8e",fade),.18)


func _composed_strike(c: Dictionary, p: Vector2, age: float, a: float) -> void:
	var from: Vector2 = c.landing+UP*24
	var d := from.direction_to(p)
	if d==Vector2.ZERO:
		d=Vector2.RIGHT
	var n := d.orthogonal()
	var r := minf(c.radius,44+age*48)
	match c.area:
		"cone":
			for j in range(-4,5):
				var ray := d.rotated(j*PI/12)
				_kite(from+ray*9,from+ray*r,9*a,Color(_edge,a*.72),.77)
				_kite(from+ray*16,from+ray*r,4*a,Color(_light,a),.81)
		"line":
			for j in [-1,0,1]:
				var q : Vector2 = from+n*j*c.radius*.55
				var end: Vector2 = q+d*minf(c.reach,from.distance_to(p)+50*age)
				_kite(q,end,7*a,Color(_edge,a),.81)
				_line(q,end,Color(_light,a),2)
		"circle":
			for j in 3:
				_crescent(p,r,age+j*TAU/3,1.93,9*a,a,.7)
		"chain":
			_thunder(from,p,age,a,2.4)
		"party","self":
			for side in [-1,1]:
				for i in 4:
					var start := p+Vector2(side*14,i*4)
					var tip := p+Vector2(side*(59-i*4),-37+i*12-age*4)
					_kite(start,tip,6*a,Color(_color,a))
					_kite(start,tip,3*a,Color(WHITE,a))
	match c.attack:
		"spell":
			_pillar(p+Vector2(0,14),age,17,108)
		"burst":
			for i in range(mini(c.hits,6)):
				var edge := d.rotated(PI*i/c.hits+age*.53)
				_kite(p-edge*47,p+edge*47,5*a,Color(_light,a))
		"guard","riposte":
			_ward(p,age,false,c.seed)
			if c.attack=="riposte":
				_thunder(from,p,age,a,2.2)
		"heal","drain":
			_star(p,15*a,_light,a)
			if c.attack=="drain":
				_star(p.lerp(from,1-a),10*a,_color,a)
		"shot":
			_kite(c.release+UP*24,p+d*26,6*a,Color(_light,a*.74),.86)
		_:
			_crescent(p,37+age*5,age*1.7+d.angle(),3.4,10*a,a)


func _ultimate(c: Dictionary, p: Vector2, age: float) -> void:
	if age<0:
		var t := clampf(1+age/maxf(c.windup,.1),0,1)
		for j in 3:
			_crescent(p,69-t*15,age*.67+j*TAU/3,1.8,6+t*4,t)
		return
	var a := clampf(1-age*.21,0,1)
	if a<=0:
		return
	var base := p+Vector2(0,19)
	_ring(base,38+age*18,.51,Color(_light,a),4*a)
	_ring(base,29+age*18,.51,Color(_edge,a),2)
	if c.composed:
		_composed_strike(c,p,age,a)
	else:
		_finisher(c,p,age,a)
	if c.recipe in ["guardian","duel","hunt","storm","bind"]:
		for j in 3:
			_crescent(p,56+age*7,age*1.38+j*TAU/3,2.14,13*a,a,.8)
	for i in 13:
		var dir := Vector2.from_angle(i*TAU/13)
		var v := p+dir*(31+age*(8+i%4))
		_kite(v,v+dir*24*a,4*a,Color(_color,a))
		_star(v,3*a,_light,a)


func front_pass(canvas: Node2D, cues: Array, time: float, positions: Dictionary) -> void:
	_canvas=canvas
	for c in cues:
		_set_palette(c)
		var e = c.event
		var age: float = time-e.tick
		var origin: Vector2 = positions[e.from]+UP*25
		var target: Vector2 = c.target+UP*22
		var start: Vector2 = c.release+UP*24
		var direction := start.direction_to(target)
		if direction==Vector2.ZERO:
			direction=Vector2.RIGHT
		if c.passive:
			if age>=0 and age<4 and c.lead:
				_ring(target,13+age*5,1,Color(_color,1-age*.25),2)
			continue
		if c.dot and not c.aftershock:
			if age>=0:
				_impact(target,direction,age,8,c.seed)
			continue
		if c.ultimate and c.lead:
			_ultimate(c,target,age)
		if c.aftershock:
			if age>=0 and age<2:
				_ring(target,10+age*29,.89,Color(_light,1-age*.5),4)
				_impact(target,direction,age,21,c.seed)
			continue
		if c.composed and not c.repeat:
			_status_signs(c,positions[e.to]+UP*22,age)
		if c.buff:
			if age> -1 and age<5:
				_ward(positions[e.to]+UP*25,age,e.kind=="heal",c.seed)
			continue
		if c.rain and c.lead:
			_rain(c,target,age)
		elif c.bolt and not c.secondary:
			_missile(c,start+direction*18,target,age)
		elif c.element=="storm" or c.area=="chain" or c.fx=="chain":
			if age>=-.6 and age<1.9:
				var begin: Vector2 = c.chain_from+UP*24
				if c.id in ["thunder","maul"]:
					begin=target+UP*116
				_thunder(begin,target,age,clampf(1-age*.53,0,1),2.6 if c.lead else 1.7)
		elif c.motion=="guard" and not c.secondary and absf(age)<1.4:
			var a := 1.0-absf(age)*.71
			var q := target-direction*(9-age*9)
			_crescent(q-direction*23,24,direction.angle(),2.6,10,a)
			_kite(start,q,8,Color(_color,a*.56))
		elif not c.secondary and c.motion not in ["cast","heal","guard"]:
			_swing(c,start,target,age)
		elif c.fx in ["pierce","snipe","drain","rush"] and age>=-.75 and age<2.3:
			var a := clampf(1-age*.45,0,1)
			_kite(origin,target,8*a,Color(_edge,.8*a))
			_line(origin,target,Color(_light,a),2)
			if c.fx=="drain":
				_star(target.lerp(origin,clampf(age*.55,0,1)),6,_light)
		if age<0:
			if c.fx in ["mark","pin","snare","snipe","venom"]:
				var r := 16-age*4
				for i in 4:
					var dir := Vector2.from_angle(i*PI/2)
					_line(target+dir*r,target+dir*(r-8),_light,2)
					_ring(target,r-3,1,_color,1,dir.angle()-.51,1.02)
			continue
		if c.lead and not c.basic and not c.ultimate:
			if c.id in ["meteor","judgment","pyre","sunbeam","verdict","dawn","flare"]:
				_pillar(target+Vector2(0,19),age,21,122)
			elif c.id in BURST:
				_shards(target+Vector2(0,14),age,c.element!="ice",c.seed)
			elif c.fx in ["pin","snare","mark"]:
				_sigil(target+Vector2(0,19),24,clampf(1-age*.21,0,1),age*.29,false)
		if not c.basic and (c.lead or c.repeat):
			_motif(c,target,age)
		var strength := 9 if c.basic else (13 if c.secondary else (25 if c.ultimate else 18))
		_impact(target,direction,age,strength,c.seed+e.tick)
