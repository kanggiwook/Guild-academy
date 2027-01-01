extends SceneTree

const School=preload("res://school.gd")
const Battle=preload("res://battle.gd")
var checks=0
var failures=0

func check(value,label):
	checks+=1
	if not value:
		failures+=1
		printerr("FAIL ",label)

func make_school(week=1):
	var s=School.new()
	s.new_game(1009)
	s.g.selected=[0,1,9]
	s.enroll()
	s.g.week=week
	s.offers()
	check(s.depart(1,[0,1,2]),"depart")
	return s

func play(s):
	var b=Battle.new()
	b.setup.callv(s.encounter())
	while not b.finished: b.step()
	s.resolve_battle(b.success,b.units)
	return b

func _initialize():
	var s=make_school()
	var start=s.g.gold
	var payment=s.g.trip.pay
	var before=s.encounter()
	var b=play(s)
	check(not b.success and s.g.week==2 and s.g.gold==start,"retreat did not pay")
	check(s.can_revisit() and s.g.rematch.expires==4 and s.g.rematch.enemy_left==2,"extant contract")
	var path="user://test-retreat-%d.save"%OS.get_process_id()
	var restored=School.new()
	check(s.save_game(path) and restored.resume(path),"resume")
	DirAccess.remove_absolute(path)
	s=restored
	var g=s.g
	g.group[0].injury=1
	check(not s.revisit() and g.rematch and not g.trip,"injury blocks without consuming")
	g.group[0].injury=0
	g.group[0].order="finish"
	g.group[1].tactic="flank"
	check(s.revisit() and not s.revisit() and not g.has("rematch"),"one use")
	var after=s.encounter()
	check(after[0]==before[0] and after.slice(2)==before.slice(2),"identical encounter")
	check(after[1][0].order=="finish" and after[1][1].tactic=="flank" and after[1][0].mastery>before[1][0].mastery,"updated party")
	check(g.trip.scouted and g.trip.pay==payment,"contract preserved")
	s.resolve_battle(false,[])
	check(not s.can_revisit() and not g.has("rematch") and g.gold==start,"repeat retreats cannot renew")
	s=make_school(12)
	g=s.g
	var t=g.trip
	t.room=t.rooms.size()-1
	t.loot=65
	t.wounds[g.group[0].id]=2
	var seed_before=s.encounter()[0]
	s.resolve_battle(false,[])
	check(g.week==13 and g.rematch.expires==16 and not s.revisit(),"excuse exam weeks")
	if g.event: s.resolve_event(0)
	s.resolve_battle(true,[])
	if g.event: s.resolve_event(0)
	check(s.revisit() and s.encounter()[0]==seed_before,"same boss room after exam")
	check(g.trip.wounds.is_empty() and not g.trip.loot and s.encounter()[4],"drop old wounds and treasure")
	var wallet=g.gold
	s.resolve_battle(true,[])
	check(g.gold==wallet+t.pay and not g.has("rematch"),"pay only new loot and original fee")
	s=make_school()
	s.resolve_battle(false,[])
	while s.g.week<5:
		if s.g.event: s.resolve_event(0)
		s.advance()
	check(not s.g.has("rematch") and not s.revisit(),"expires after three available weeks")
	s=make_school(51)
	s.resolve_battle(false,[])
	check(not s.g.has("rematch"),"no unreachable contracts")
	print("Return expedition checks ",checks," failures ",failures)
	quit(int(failures>0))
