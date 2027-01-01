extends Control

const FONT = preload("res://art/kr.otf")
const BACK = preload("res://art/academy.png")
const BOOK = preload("res://art/skillbook.png")
const EXTRA = preload("res://art/extra-icons.png")
const BG = Color("11161d")
const INK = Color("121c28")
const PANEL = Color("192330")
const TILE = Color("222e3d")
const EDGE = Color("304154")
const WHITE = Color("e8eff8")
const FAINT = Color("a9bdd1")
const GOLD = Color("ffca74")
const MINT = Color("66e5b4")
const BLUE = Color("73bdff")
const RED = Color("ff997c")
const Loadout = preload("res://loadout.gd")
const S = preload("res://school.gd")

const Icons=preload("res://dash_icons.gd")
var touch_ui=OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios") or "--touch-ui" in OS.get_cmdline_user_args()
var styles={}
var settings_return="title"
var buttons = []
var cache = {}
var clock = 0.0
var pointer = Vector2(-1,-1)
var sound:AudioStreamPlayer
var volume = 2
var s = S.new()
var g = {}
var mode = "title"
var page = 0
var pick = 0
var who = 0
var party_ids = []
var offer = 0
var element = "learned"
var pending_skill = ""
var edit_slot = -1
var lesson = 0
var archive_tab = 0
var notice = ""
var notice_time = 0.0
var has_save = false
var speed = 2
var shake = true

func init_ui():
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sound = AudioStreamPlayer.new()
	add_child(sound)
	has_save = S.has_save_file()
	var prefs = ConfigFile.new()
	if prefs.load("user://settings.cfg")==OK:
		speed=prefs.get_value("play","speed",2)
		volume=prefs.get_value("play","volume",2)
		shake=prefs.get_value("play","shake",true)

func prefs_save():
	var prefs = ConfigFile.new()
	prefs.set_value("play","speed",speed)
	prefs.set_value("play","volume",volume)
	prefs.set_value("play","shake",shake)
	prefs.save("user://settings.cfg")

func chime(pitch=560.0):
	if not volume: return
	var stream = AudioStreamWAV.new()
	stream.format=AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate=22050
	var data = PackedByteArray()
	data.resize(5200)
	for i in 2600:
		var t = i/22050.0
		data.encode_s16(i*2,int((sin(TAU*t*pitch)+sin(TAU*t*pitch*1.5)*0.5)*exp(-t*31)*volume*1550))
	stream.data=data
	sound.stream=stream
	sound.play()

func box(x,y,w,h,c=PANEL,line=EDGE):
	var radius=mini(9,int(minf(h,w)*0.12))
	var id=[c,line,radius]
	if not styles.has(id):
		var panel=StyleBoxFlat.new()
		panel.bg_color=c
		panel.set_corner_radius_all(radius)
		panel.set_border_width_all(int(line.a>0))
		panel.border_color=line
		panel.anti_aliasing=true
		styles[id]=panel
	draw_style_box(styles[id],Rect2(x,y,w,h))

func glyph(key,x,y,span=20,tint=FAINT):
	Icons.draw(self,key,Vector2(x,y),span,tint)


func label(x,y,value,size=18,c=WHITE,w=-1,align=0,bold=false):
	var txt = str(value)
	var opts = HORIZONTAL_ALIGNMENT_LEFT if align==0 else (HORIZONTAL_ALIGNMENT_CENTER if align==1 else HORIZONTAL_ALIGNMENT_RIGHT)
	var pos = Vector2(x,y+size)
	if bold: draw_string_outline(FONT,pos,txt,opts,w,size,1,c)
	draw_string(FONT,pos,txt,opts,w,size,c)

func paragraph(x,y,value,w,size,c,spacing):
	var line=""
	for word in value.split(" "):
		if FONT.get_string_size(line+" "+word,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>w:
			label(x,y,line,size,c)
			y+=spacing
			line=""
		line+=(" " if line else "")+word
	label(x,y,line,size,c)

func center(x,y,w,value,size=18,c=WHITE,bold=false):
	label(x,y,value,size,c,w,1,bold)

func marker(x,y,tint=GOLD,sz=5):
	draw_colored_polygon(PackedVector2Array([Vector2(x-sz,y),Vector2(x,y-sz),Vector2(x+sz,y),Vector2(x,y+sz)]),tint)

func bar(x,y,w,h,ratio,c=MINT):
	draw_rect(Rect2(x,y,w,h),BG)
	draw_rect(Rect2(x,y,w*clampf(ratio,0,1),h),c)

func line_at(x,y,w):
	draw_line(Vector2(x,y),Vector2(x+w,y),EDGE)

func hotspot(x,y,w,h,action):
	var rect = Rect2(x,y,w,h)
	buttons.append([rect,action])
	return rect.has_point(pointer)

func btn(x,y,w,h,title,action,style=0,size=18):
	var hot = false
	if style!=-1: hot=hotspot(x,y,w,h,action)
	var fill = [PANEL,MINT,Color("193d3b"),Color("202e3e"),INK][style]
	var outline = [Color("40546a"),MINT,MINT,Color("45627a"),TILE][style]
	var color = [WHITE,Color("082b26"),MINT,BLUE,Color("718399")][style]
	box(x,y,w,h,fill.lightened(0.125) if hot else fill,WHITE if hot else outline)
	center(x,y+(h-size)*0.5-3,w,title,size,color,style==1)

func icon(skill,x,y,size=32):
	var i = int(skill.idx)
	var cols = 12 if i<168 else 8
	if cols==8: i-=168
	draw_texture_rect_region(BOOK if cols==12 else EXTRA,Rect2(x,y,size,size),Rect2(i%cols*32,int(i/float(cols))*32,32,32))
	draw_rect(Rect2(x,y,size,size),Color(skill.hue),false,1)

func sheet(path):
	if not cache.has(path):
		if cache.size()>18: cache.erase(cache.keys()[0])
		cache[path]=load("res://art/actors/"+path+".png")
	return cache[path]

func hero(p,x,y,k=2.0,col=-1,flip=false,canvas=self,variant=-1,modulate_color=Color.WHITE):
	var file="hero_%s_%d"%[p.weapon+("_alt" if variant>=0 else ""),int(p.face/24.0)]
	var img = sheet(file)
	if col<0: col=int(clock*2+p.face)%2
	if variant>=0: col=variant*6+col-6
	canvas.draw_set_transform(Vector2(x,y),0,Vector2(-k if flip else k,k))
	canvas.draw_texture_rect_region(img,Rect2(-35,-58,96,64),Rect2(col*96,p.face%24*64,96,64),modulate_color)
	canvas.draw_set_transform(Vector2.ZERO)

func info(text):
	notice=text
	notice_time=3.0

func commit():
	if s.save_game():
		has_save=true
		return true
	info("저장 실패  ·  저장 공간과 권한을 확인해 주세요")
	return false

func reset_magnification():
	position=Vector2.ZERO
	scale=Vector2.ONE

func go(where):
	mode=where
	page=0
	pick=0
	reset_magnification()
	if where in ["office","student"]: lesson=maxi(0,g.week-1)
	if where=="guild":
		offer=0
		party_ids=[]
		for i in 3:
			if not g.group[i].injury: party_ids.append(i)
	if where=="skills": element="learned"; edit_slot=-1; pending_skill=""
	notice_time=0
	queue_redraw()

func home():
	for i in g.group.size():
		var r=g.group[i].research
		if r and not r.seen:
			who=i
			go("research")
			return
	who=clampi(who,0,2)
	if g.group.is_empty(): go("recruit")
	elif g.trip: go("route")
	elif g.week==53: go("graduate")
	elif g.event: go("event")
	else: go("office")

func title():
	draw_texture_rect(BACK,Rect2(-82,0,1604,900),false)
	for i in 144:
		draw_rect(Rect2(i*10,0,10,900),Color(0.025,0.045,0.115,0.92*clampf(1-i/93.0,0.0,1.0)))
	for i in 44:
		var p = Vector2(fmod(i*257+sin(clock+i)*15,1440),900-fmod(i*31+clock*(13+i%8),900))
		marker(p.x,p.y,Color(1,0.86,0.52,0.63+sin(i+clock)*0.22),1+i%3)
	line_at(87,200,370)
	glyph("crest",109,164,42,MINT)
	label(147,151,"G U I L D    /    A C A D E M Y",19,MINT)
	label(80,217,"모험가 아카데미",71,WHITE,-1,0,true)
	label(86,321,"졸업생 명부",37,MINT,-1,0,true)
	label(88,411,"세 명의 신입생과 함께 쓰는 첫 1년",21,WHITE)
	btn(88,502,353,64,"새 게임",func(): go("confirm" if has_save else "start"),1,23)
	btn(88,580,353,60,"이어하기",func():
		if s.resume():
			g=s.g
			who=0
			home()
		else: info("불러올 수 있는 저장 기록이 없습니다"),0 if has_save else -1,21)
	btn(88,653,353,60,"환경 설정",func(): settings_return="title"; go("settings"),0,21)
	if touch_ui: label(88,753,"두 손가락으로 화면 확대   ·   한 손가락으로 이동",21,MINT)
	label(88,818,"GODOT EDITION     /     v0.15.0",15,FAINT)
	if mode in ["settings","confirm"]:
		buttons.clear()
		draw_rect(Rect2(0,0,1440,900),Color(0.02,0.04,0.09,0.79))
		box(405,202,630,496,INK,EDGE)
		if mode=="confirm":
			center(410,285,620,"새 아카데미 설립",30,GOLD,true)
			center(410,392,620,"현재 자동 저장 기록을 새 기수로 덮어씁니다.",20)
			btn(466,541,235,60,"취소",func(): go("title"))
			btn(736,541,235,60,"새로 시작",func(): go("start"),1)
		else:
			label(454,239,"환경 설정",29,GOLD,-1,0,true)
			for i in 3:
				label(456,329+78*i,["효과음","전투 재생 속도","피격 흔들림"][i],20)
				var opt=[["끔","작게","보통","크게"],["1배","2배","4배","8배"],["끔","켬"]][i]
				var current=[volume,[1,2,4,8].find(speed),int(shake)][i]
				for j in opt.size():
					btn(664+j*80,320+i*78,74,48,opt[j],func():
						if i==0: volume=j
						if i==1: speed=[1,2,4,8][j]
						if i==2: shake=j==1
						prefs_save(),2 if j==current else 0,16)
			btn(456,583,249,62,"시작 화면" if settings_return=="office" else "닫기",func():
				if settings_return=="title" or commit(): go("title"))
			btn(717,583,265,62,"완료",func(): go(settings_return),1,20)

func back_screen():
	home()

func header(title_text,caption):
	draw_rect(Rect2(0,0,1440,900),BG)
	draw_rect(Rect2(0,0,1440,113),Color("17202b"))
	var returnable=mode in ["counsel","pattern","journal","planning","debrief","student","guild","archive","skills","buildings","analysis","research","records","evolution","blueprint"]
	if returnable:
		if hotspot(20,18,75,78,back_screen): box(24,21,66,68,TILE,EDGE)
		glyph("back",56,57,31,MINT)
	else: glyph("crest",52,56,45,MINT)
	label(104,17,"제%d기   /   %s"%[g.year,caption],16,FAINT)
	label(102,45,title_text,31,WHITE,-1,0,true)
	glyph("crown",820,53,20,GOLD)
	glyph("coin",982,53,20,GOLD)
	label(790,39,"명성   %d"%g.renown,18,WHITE,133,2)
	label(945,39,"자금   %d G"%g.gold,18,GOLD,150,2)
	if mode in ["planning","debrief","result"]:
		line_at(0,112,1440)
		return
	btn(1270,23,134,65,"저장",func():
		if commit(): info("현재 진행을 저장했습니다"),0,16)
	btn(1114,23,145,65,"시작 화면",func():
		if commit(): go("title"),0,16)
	line_at(0,112,1440)

func pages(x,y,width,n):
	btn(x,y,54,40,"<",func(): page-=1,0 if page>0 else -1)
	center(x+54,y+6,width-108,"%d   /   %d"%[page+1,n],17,FAINT)
	btn(x+width-54,y,54,40,">",func(): page+=1,0 if page<n-1 else -1)

func course_name(key):
	return S.WEAPONS.get(key,S.COURSES.get(key,""))+(" 훈련" if key in S.WEAPONS else "")

func attributes(p,x,y,w):
	for i in 16:
		var k=S.STATS[i]
		var xx=x+(i%4)*w
		var yy=y+int(i/4.0)*41
		label(xx,yy,k,16,FAINT)
		label(xx+w-50,yy,p.stats[k],16,MINT if p.stats[k]>=13 else WHITE,33,2,true)
		bar(xx,yy+28,w-17,3,p.stats[k]/20.0,BLUE if i<12 else GOLD)

func recruitment():
	header("신입생 선발","지원자 72명")
	label(36,135,"길드 설립 지원금으로 학생 세 명을 선발하세요. 첫해에는 왕립 길드가 졸업생 두 명의 우선 계약권을 갖습니다.",18,FAINT)
	for j in 8:
		var i=page*8+j
		var p=g.roster[i]
		var x=36+j%4*218
		var y=192+int(j/4.0)*275
		var active=i in g.selected
		var hot=hotspot(x,y,204,260,func(): pick=i)
		box(x,y,204,260,TILE if active or hot else PANEL,GOLD if i==pick else (MINT if active else EDGE))
		label(x+15,y+12,p.name,21,WHITE,-1,0,true)
		label(x+114,y+14,"%d G"%p.cost,16,GOLD,74,2)
		draw_circle(Vector2(x+102,y+104),56,INK)
		hero(p,x+98,y+147,2.3)
		center(x,y+160,204,"%s   ·   숙련 %d"%[S.WEAPONS[p.weapon],p.levels[p.weapon]],17,FAINT)
		btn(x+13,y+195,178,58,"선발 취소" if active else "선발",func():
			pick=i
			if i in g.selected: g.selected.erase(i)
			else: g.selected.append(i)
			commit(),2 if active else (0 if g.selected.size()<3 and s.budget()>=p.cost else -1),17)
	pages(36,753,858,9)
	box(917,192,487,601)
	var p=g.roster[pick]
	label(944,215,p.name,28,GOLD,-1,0,true)
	label(944,264,p.origin,18,FAINT)
	line_at(945,309,430)
	label(945,327,"기초 능력   /   20",18,WHITE)
	attributes(p,945,372,111)
	label(945,555,"무기 숙련도",18,WHITE)
	for i in 8:
		var x=945+i%4*111
		var y=598+int(i/4.0)*43
		var key=S.WEAPONS.keys()[i]
		label(x,y,S.WEAPONS[key],16,FAINT)
		label(x+61,y,p.levels[key],17,MINT if key==p.weapon else WHITE,30,2)
	label(945,694,"시작 특성   ·   "+Loadout.TRAITS[p.passive].name,17,MINT)
	label(945,740,"적성은 훈련 2회부터, 재능은 8주 후 공개됩니다.",17,FAINT)
	label(37,833,"선발 %d / 3     ·     남은 예산  %d G"%[g.selected.size(),s.budget()],21,GOLD)
	label(440,834,"   /   ".join(g.selected.map(func(i): return g.roster[i].name)),20,MINT)
	btn(1007,816,398,62,"입학식 진행",func():
		if s.enroll():
			who=0
			home()
			commit(),1 if g.selected.size()==3 else -1,21)
