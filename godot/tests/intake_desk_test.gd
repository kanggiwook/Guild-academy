extends SceneTree

const Intake = preload("res://intake_desk.gd")

class Desk extends Intake:
	var captions: Array[String] = []
	var commits = 0

	func commit():
		commits+=1
		return true

	func label(_x,_y,value,_size=18,_c=WHITE,_w=-1,_align=0,_bold=false):
		captions.append(str(value))

	func _draw():
		captions.clear()
		buttons.clear()
		if mode=="recruit": recruitment()

var checks = 0
var failures = 0

func check(condition, message):
	checks+=1
	if not condition:
		failures+=1
		printerr("FAIL: ",message)

func _initialize():
	run.call_deferred()

func paint(desk):
	desk.queue_redraw()
	await process_frame
	await process_frame

func click(desk,point:Vector2) -> bool:
	for i in range(desk.buttons.size()-1,-1,-1):
		if desk.buttons[i][0].has_point(point):
			desk.buttons[i][1].call()
			return true
	return false

func run():
	var desk = Desk.new()
	desk.s.new_game(1007)
	desk.g=desk.s.g
	desk.go("recruit")
	root.add_child(desk)
	await paint(desk)
	var roster_ids = desk.g.roster.map(func(p): return p.id)
	check(desk.intake_indices()==range(72) and desk.intake_page_count(desk.intake_indices())==9,"unfiltered roster keeps its original order and all nine pages")
	check(click(desk,Vector2(97,417)) and desk.g.selected==[0],"the original first-page select button chooses index zero")
	await paint(desk)
	check(click(desk,Vector2(867,773)) and desk.page==1,"the original next-page button is still active")
	await paint(desk)
	check(click(desk,Vector2(315,417)) and desk.g.selected==[0,9],"second-page card chooses original roster index nine")
	await paint(desk)
	check(click(desk,Vector2(520,844)) and desk.page==0 and desk.pick==0,"a selected name jumps directly back to its card")

	var count = 0
	for weapon in Intake.S.WEAPONS:
		desk.intake_filter(weapon)
		var indices = desk.intake_indices()
		count+=indices.size()
		check(desk.page==0 and indices.all(func(i): return desk.g.roster[i].weapon==weapon),"only candidates with this primary weapon are listed: "+weapon)
	check(count==72,"the eight weapon filters account for every candidate exactly once")
	desk.intake_filter(desk.g.roster[0].weapon)
	desk.g.roster[0].apt.sword="HIDDEN_RANK"
	desk.g.roster[0].talent="HIDDEN_TALENT"
	desk.intake_jump(0)
	await paint(desk)
	check(not desk.captions.any(func(line): return "HIDDEN_" in line),"candidate details do not disclose aptitude or talent")
	desk.intake_filter("")
	desk.intake_toggle_budget()
	var gold = desk.g.gold
	desk.g.gold=200
	var remaining = desk.s.budget()
	check(desk.intake_indices().all(func(i): return i in desk.g.selected or desk.g.roster[i].cost<=remaining),"budget filter shows affordable or already selected candidates")
	var expensive = -1
	for i in desk.g.roster.size():
		if desk.g.roster[i].cost>remaining and i not in desk.g.selected:
			expensive=i
			break
	check(expensive>=0 and expensive not in desk.intake_indices() and not desk.intake_toggle_candidate(expensive),"unaffordable hidden candidate cannot be selected")
	desk.g.gold=gold
	check(desk.intake_toggle_candidate(18) and desk.g.selected==[0,9,18],"filtered selection keeps the original ID")
	check(not desk.intake_toggle_candidate(27),"a fourth candidate cannot be selected")
	desk.intake_toggle_selected()
	check(desk.intake_indices()==[0,9,18],"selected-only view still shows all chosen candidates when remaining budget is low")
	check(desk.intake_comparison_ids()==[0,9,18],"with no pins the comparison uses the current selection")
	for i in [0,9,18]: check(desk.intake_toggle_comparison(i),"pin a candidate for comparison")
	check(not desk.intake_toggle_comparison(27),"comparison has its own three-person sizing limit")
	check(desk.intake_toggle_candidate(9) and desk.intake_indices()==[0,18],"deselecting works from the selected-only view")
	check(desk.intake_comparison_ids()==[0,9,18],"comparison pins survive selection changes")
	desk.intake_jump(9)
	check(not desk.intake_selected_only and not desk.intake_budget_only and desk.page==1 and desk.pick==9,"jump reveals a pinned candidate hidden by the current filters")
	check(desk.g.roster.map(func(p): return p.id)==roster_ids and desk.commits==4,"filtering and comparison preserve roster order and do not save; only selection saves")

	desk.touch_ui=true
	await paint(desk)
	check(click(desk,Vector2(1286,151)) and desk.intake_compare_open,"mobile uses the same large comparison control")
	await paint(desk)
	check(desk.captions.has(desk.g.roster[9].name) and not desk.captions.any(func(line): return "HIDDEN_" in line),"mobile comparison displays a candidate on another page without revealing private fields")
	check(click(desk,Vector2(1188,275)) and desk.pick==9 and not desk.intake_compare_open,"mobile candidate comparison jumps to the original card")

	desk.g.selected.clear()
	desk.g.gold=0
	desk.intake_toggle_budget()
	await paint(desk)
	check(desk.intake_indices().is_empty() and desk.page==0 and desk.pick==-1,"empty filter state has no invalid candidate or page")
	check(desk.captions.has("현재 조건에 맞는 지원자가 없습니다"),"empty results are visible")
	desk.go("title")
	desk.go("recruit")
	check(not desk.intake_budget_only and desk.intake_comparison.is_empty() and desk.pick==0 and desk.page==0,"returning to recruitment resets transient view options")
	desk.g.gold=gold
	desk.g.roster[0].apt.sword="A"
	desk.g.roster[0].talent="기술"
	for i in [0,9,18]: desk.intake_toggle_candidate(i)
	await paint(desk)
	check(click(desk,Vector2(1210,845)) and desk.mode=="office" and desk.g.group.size()==3,"the original enrollment button opens the academy with the selected group")
	desk.queue_free()
	await process_frame
	print("Intake desk checks %d, failures %d."%[checks,failures])
	quit(int(failures>0))
