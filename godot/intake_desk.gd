extends "res://tactical_desk.gd"

const INTAKE_PAGE_SIZE = 8
const INTAKE_LIMIT = 3

var intake_weapon = ""
var intake_budget_only = false
var intake_selected_only = false
var intake_compare_open = false
var intake_comparison: Array[int] = []

func go(where):
	if where=="recruit" and mode!="recruit":
		intake_weapon=""
		intake_budget_only=false
		intake_selected_only=false
		intake_compare_open=false
		intake_comparison.clear()
	super.go(where)

func intake_indices() -> Array[int]:
	var indices: Array[int] = []
	var remaining: int = s.budget()
	for i in g.roster.size():
		var selected: bool = i in g.selected
		if intake_selected_only:
			if selected: indices.append(i)
			continue
		var candidate = g.roster[i]
		if intake_weapon!="" and candidate.weapon!=intake_weapon: continue
		if intake_budget_only and not selected and candidate.cost>remaining: continue
		indices.append(i)
	return indices

func intake_page_count(indices: Array[int]) -> int:
	return maxi(1,ceili(indices.size()/float(INTAKE_PAGE_SIZE)))

func _intake_refresh_filter():
	var indices = intake_indices()
	page=0
	pick=indices[0] if not indices.is_empty() else -1
	queue_redraw()

func intake_filter(weapon: String):
	intake_weapon=weapon
	intake_selected_only=false
	_intake_refresh_filter()

func intake_toggle_budget():
	intake_budget_only=not intake_budget_only
	intake_selected_only=false
	_intake_refresh_filter()

func intake_toggle_selected():
	intake_selected_only=not intake_selected_only
	_intake_refresh_filter()

func intake_jump(index: int):
	if index<0 or index>=g.roster.size(): return
	var indices = intake_indices()
	if index not in indices:
		intake_weapon=""
		intake_budget_only=false
		intake_selected_only=false
		indices=intake_indices()
	page=floori(indices.find(index)/float(INTAKE_PAGE_SIZE))
	pick=index
	intake_compare_open=false
	queue_redraw()

func _intake_can_select(index: int) -> bool:
	return index in g.selected or (g.selected.size()<INTAKE_LIMIT and g.roster[index].cost<=s.budget())

func intake_toggle_candidate(index: int) -> bool:
	if index<0 or index>=g.roster.size() or not _intake_can_select(index): return false
	if index in g.selected: g.selected.erase(index)
	else: g.selected.append(index)
	var indices = intake_indices()
	page=clampi(page,0,intake_page_count(indices)-1)
	if index in indices:
		pick=index
		page=floori(indices.find(index)/float(INTAKE_PAGE_SIZE))
	else:
		pick=indices[page*INTAKE_PAGE_SIZE] if not indices.is_empty() else -1
	commit()
	queue_redraw()
	return true

func intake_comparison_ids() -> Array:
	return g.selected.duplicate() if intake_comparison.is_empty() else intake_comparison.duplicate()

func intake_toggle_comparison(index: int) -> bool:
	if index<0 or index>=g.roster.size(): return false
	if index in intake_comparison: intake_comparison.erase(index)
	elif intake_comparison.size()<INTAKE_LIMIT: intake_comparison.append(index)
	else: return false
	queue_redraw()
	return true

func recruitment():
	var indices = intake_indices()
	var page_count = intake_page_count(indices)
	page=clampi(page,0,page_count-1)
	header("신입생 선발","지원자 %d명   ·   표시 %d명"%[g.roster.size(),indices.size()])
	_intake_filters()
	var offset = page*INTAKE_PAGE_SIZE
	for j in mini(INTAKE_PAGE_SIZE,indices.size()-offset):
		_intake_candidate(indices[offset+j],j)
	if indices.is_empty():
		box(36,192,858,535)
		var message = "선발한 학생이 없습니다" if intake_selected_only else "현재 조건에 맞는 지원자가 없습니다"
		center(36,410,858,message,24,FAINT)
	pages(36,753,858,page_count)
	box(917,192,487,601)
	if intake_compare_open: _intake_compare_panel()
	elif pick>=0 and pick<g.roster.size(): _intake_detail(pick)
	_intake_footer()

func _intake_filters():
	var weapons = [""]+S.WEAPONS.keys()
	for i in weapons.size():
		var weapon: String = weapons[i]
		var active = not intake_selected_only and intake_weapon==weapon
		btn(36+i*96,126,90,52,"모든 무기" if weapon=="" else S.WEAPONS[weapon],func(): intake_filter(weapon),2 if active else 0,18 if touch_ui else 16)
	btn(917,126,146,52,"예산 안",intake_toggle_budget,2 if intake_budget_only and not intake_selected_only else 0,18)
	btn(1072,126,141,52,"선발만 %d"%g.selected.size(),intake_toggle_selected,2 if intake_selected_only else 0,18)
	btn(1222,126,182,52,"후보 비교 %d"%intake_comparison_ids().size(),func():
		intake_compare_open=not intake_compare_open
		queue_redraw(),2 if intake_compare_open else 0,18)

func _intake_candidate(index: int, slot: int):
	var p = g.roster[index]
	var x = 36+slot%4*218
	var y = 192+int(slot/4.0)*275
	var active = index in g.selected
	var hot = hotspot(x,y,204,260,func(): pick=index; intake_compare_open=false; queue_redraw())
	box(x,y,204,260,TILE if active or hot else PANEL,GOLD if index==pick else (MINT if active else EDGE))
	label(x+15,y+12,p.name,21,WHITE,95,0,true)
	label(x+114,y+14,"%d G"%p.cost,16,GOLD,74,2)
	draw_circle(Vector2(x+102,y+104),56,INK)
	hero(p,x+98,y+147,2.3)
	center(x,y+160,204,"%s   ·   숙련 %d"%[S.WEAPONS[p.weapon],p.levels[p.weapon]],17,FAINT)
	btn(x+13,y+195,178,58,"선발 취소" if active else "선발",func(): intake_toggle_candidate(index),2 if active else (0 if _intake_can_select(index) else -1),17)

func _intake_detail(index: int):
	var p = g.roster[index]
	label(944,215,p.name,28,GOLD,286,0,true)
	label(944,264,p.origin,18,FAINT,430)
	var pinned = index in intake_comparison
	btn(1244,207,138,49,"비교 해제" if pinned else "비교 추가",func(): intake_toggle_comparison(index),2 if pinned else (0 if intake_comparison.size()<INTAKE_LIMIT else -1),17)
	line_at(945,309,430)
	label(945,327,"기초 능력   /   20",18,WHITE)
	attributes(p,945,372,111)
	label(945,555,"무기 숙련도",18,WHITE)
	for i in S.WEAPONS.size():
		var x = 945+i%4*111
		var y = 598+int(i/4.0)*43
		var weapon = S.WEAPONS.keys()[i]
		label(x,y,S.WEAPONS[weapon],16,FAINT)
		label(x+61,y,p.levels[weapon],16,MINT if weapon==p.weapon else WHITE,30,2)
	label(945,694,"시작 특성   ·   "+Loadout.TRAITS[p.passive].name,17,MINT)
	label(945,740,"적성은 훈련 2회부터, 재능은 8주 후 공개됩니다.",17,FAINT)

func _intake_compare_panel():
	var ids = intake_comparison_ids()
	label(944,210,"후보 비교",22,GOLD)
	if ids.is_empty():
		paragraph(944,282,"지원자의 상세 화면에서 비교 후보를 추가하거나 학생을 선발하세요.",425,20,FAINT,33)
		return
	for column in ids.size():
		var index = ids[column]
		var p = g.roster[index]
		var x = 1018+column*123
		btn(x,252,112,49,p.name,func(): intake_jump(index),0,17)
		center(x,316,112,"%d G"%p.cost,17,GOLD)
		center(x,346,112,S.WEAPONS[p.weapon],16,MINT)
		if index in intake_comparison:
			btn(x,691,112,46,"비교 해제",func(): intake_toggle_comparison(index),0,16)
	label(940,346,"주무기",15,FAINT)
	line_at(939,383,438)
	for row in S.WEAPONS.size():
		var weapon = S.WEAPONS.keys()[row]
		var y = 397+row*35
		label(940,y,S.WEAPONS[weapon],16,FAINT)
		var best = 0
		for index in ids: best=maxi(best,int(g.roster[index].levels[weapon]))
		for column in ids.size():
			var level = int(g.roster[ids[column]].levels[weapon])
			center(1018+column*123,y,112,level,17,MINT if ids.size()>1 and level==best else WHITE)

func _intake_footer():
	label(37,833,"선발 %d / %d     ·     남은 예산  %d G"%[g.selected.size(),INTAKE_LIMIT,s.budget()],21,GOLD)
	for i in g.selected.size():
		var index = g.selected[i]
		btn(440+i*174,821,164,51,g.roster[index].name,func(): intake_jump(index),3,18)
	btn(1007,816,398,62,"입학식 진행",func():
		if s.enroll():
			who=0
			home()
			commit(),1 if g.selected.size()==INTAKE_LIMIT else -1,21)
