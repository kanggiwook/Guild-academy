extends Node2D

# Retain a single floor and its transparent atlas. Exact-sized 40 px collision
# cells are baked by tools/export-terrain.cjs, including the attachment points
# for flame, waterfall, flower and ripple animation.
const REGIONS := ["canal", "ruins", "pass", "citadel"]
const WORLD := Vector2(2400, 1600)
const FRAME := 1.0 / 14.0
const LITTER := {
	"canal": [Color("40664899"), Color("74904f89"), Color("b4b46583")],
	"ruins": [Color("5f426688"), Color("95678b7b"), Color("d893be83")],
	"pass": [Color("8b422bbb"), Color("ce642fb9"), Color("edaa52b0")],
	"citadel": [Color("7394ad77"), Color("a6c6db94"), Color("e4fcff88")],
}

var _region: String
var _ground: Texture2D
var _atlas: Texture2D
var _parts: Array[Rect2] = []
var _destinations: Array[Rect2] = []
var _flames := PackedVector2Array()
var _falls := PackedVector2Array()
var _flowers := PackedVector2Array()
var _ripples := PackedVector2Array()
var _bubbles := PackedVector2Array()
var _debris := PackedVector2Array()
var _weather := PackedVector2Array()
var _clock := 0.0
var _accum := 0.0


func configure(seed_value: int, mission: String, blocks: Array, mud: Array, cover: Array) -> void:
	_region = mission if mission in REGIONS else "canal"
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var data := load("res://art/terrain/%s.tres" % _region) as Resource
	_ground = data.get_meta("floor") as Texture2D
	_atlas = data.get_meta("atlas") as Texture2D
	var base: Dictionary = data.get_meta("ground")
	_parts.clear()
	_destinations.clear()
	_flames = base["flames"].duplicate()
	_falls.clear()
	_flowers.clear()
	_bubbles.clear()
	_ripples.clear()
	_debris.clear()
	_weather.clear()

	# This random stream belongs only to the landscape, never the encounter.
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value ^ 0x75a732d
	_clock = rng.randf_range(0.0, 32.0)
	_accum = 0.0
	var occupied := blocks + mud + cover
	for p: Vector2 in base.get("ripples", PackedVector2Array()):
		if not _covered(p, occupied):
			_ripples.append(p)
	_place(data.get_meta("mud"), mud, rng)
	_place(data.get_meta("cover"), cover, rng)
	_place(data.get_meta("blocks"), blocks, rng)
	for area: Rect2 in mud:
		for i in 6:
			var offset := Vector2(rng.randf_range(.24, .76), rng.randf_range(.22, .78))
			_bubbles.append((area.position + area.size * offset).round())
	for i in 420:
		var point := Vector2(rng.randi_range(28, 2372), rng.randi_range(67, 1560))
		if not _covered(point, occupied):
			_debris.append(point)
	for i in 612:
		_weather.append(Vector2(rng.randf() * WORLD.x, rng.randf() * WORLD.y))
	queue_redraw()


func _covered(point: Vector2, patches: Array) -> bool:
	for patch: Rect2 in patches:
		if patch.grow(6.0).has_point(point):
			return true
	return false


func _place(options: Array, patches: Array, rng: RandomNumberGenerator) -> void:
	# Source rects have transparent margins trimmed. The local bounds preserve
	# each wall's collision footprint independently of its canopy and shadow.
	for patch: Rect2 in patches:
		var matches: Array[Dictionary] = []
		var nearest := INF
		for option: Dictionary in options:
			var bounds: Rect2 = option["bounds"]
			var distance := bounds.size.distance_squared_to(patch.size)
			if distance < nearest:
				nearest = distance
				matches.clear()
			if distance == nearest:
				matches.append(option)
		var chosen := matches[rng.randi_range(0, matches.size() - 1)]
		var source: Rect2 = chosen["source"]
		var local: Rect2 = chosen["bounds"]
		var ratio := patch.size / local.size
		var top_left := (patch.position - local.position * ratio).round()
		_parts.append(source)
		_destinations.append(Rect2(top_left, (source.size * ratio).round()))
		for flame: Vector2 in chosen.get("flames", []):
			_flames.append((patch.position + flame * ratio).round())
		for fall: Vector2 in chosen.get("falls", []):
			_falls.append((patch.position + fall * ratio).round())
		for flower: Vector2 in chosen.get("flowers", []):
			_flowers.append((patch.position + flower * ratio).round())


func _process(delta: float) -> void:
	if not _ground or not is_visible_in_tree():
		return
	_clock += delta
	_accum += delta
	if _accum >= FRAME:
		_accum = fmod(_accum, FRAME)
		queue_redraw()


func _draw() -> void:
	if not _ground:
		return
	# Godot retains the static world between animation ticks, including when
	# the camera moves. Cull the small accents with an extra field of margin.
	var bounds: Rect2 = get_global_transform_with_canvas().affine_inverse() * get_viewport_rect()
	var view := bounds.grow(96.0)
	draw_texture(_ground, Vector2.ZERO)
	for i in _parts.size():
		draw_texture_rect_region(_atlas, _destinations[i], _parts[i])
	var palette: Array = LITTER[_region]
	for i in _debris.size():
		var p := _debris[i]
		if view.has_point(p):
			draw_rect(Rect2(p, Vector2(4, 2)), palette[0])
			draw_rect(Rect2(p + Vector2(-2, -1), Vector2(3, 1)), palette[1])
			draw_rect(Rect2(p + Vector2(1, -2), Vector2(2, 1)), palette[2])
	for p in _flames:
		if view.has_point(p):
			_torch(p)
	for p in _falls:
		if view.has_point(p):
			for i in 8:
				var drop := p + Vector2(i * 7 % 19 - 9, (i * 9 + int(_clock * 39)) % 16)
				draw_rect(Rect2(drop, Vector2(1, 4)), Color("a4fffac9"))
				var foam := p + Vector2(i * 7 % 19 - 11, 20 + roundf(sin(i + _clock * 8)))
				draw_rect(Rect2(foam, Vector2(4, 1)), Color("e9feff"))
	for p in _ripples:
		if view.has_point(p):
			var shift := Vector2(roundf(sin(_clock * 3 + p.x) * 3), 0)
			draw_rect(Rect2(p + shift, Vector2(5, 1)), Color("99f9e999"))
			draw_rect(Rect2(p - shift + Vector2(1, 2), Vector2(7, 1)), Color("4bbaba90"))
	for p in _flowers:
		if view.has_point(p):
			var lean := Vector2(roundf(sin(_clock * 3 + p.x * .04)), 0)
			draw_rect(Rect2(p + lean, Vector2(2, 1)), palette[2])
	for i in _bubbles.size():
		var p := _bubbles[i]
		if view.has_point(p):
			var rise := (int(_clock * 6) + i * 7) % 13
			if rise < 4:
				var bubble := p - Vector2(0, rise)
				draw_rect(Rect2(bubble, Vector2(5, rise + 1)), Color("543337c2"))
				draw_rect(Rect2(bubble + Vector2.RIGHT, Vector2(2, 1)), Color("e6ba7dc9"))
	_particles(view)


func _torch(p: Vector2) -> void:
	var ice := _region == "citadel"
	var rim := Color("29bfff" if ice else "ff511b")
	var heart := Color("85f8ff" if ice else "ffcd46")
	var reach := 13 + roundi(3 * sin(_clock * 14 + p.x))
	var lean := sin(_clock * 9 + p.y)
	for i in reach:
		var r := int((reach - i) * .35)
		var base := p + Vector2(roundf(lean * i * .25), -i)
		draw_rect(Rect2(base - Vector2(r, 0), Vector2(r * 2 + 1, 1)), rim)
		if r >= 2:
			draw_rect(Rect2(base - Vector2(r - 1, 0), Vector2(r * 2 - 1, 1)), heart)
	draw_rect(Rect2(p - Vector2(1, 4), Vector2(3, 4)), Color("fffdd7"))
	draw_rect(Rect2(p - Vector2(roundf(lean * 3), reach + 3), Vector2(1, 2)), heart)


func _particles(view: Rect2) -> void:
	var fall := _region == "pass" or _region == "citadel"
	var drift := Vector2(11 if fall else 3, 20 if fall else -7)
	for i in _weather.size():
		var p := _weather[i] + drift * _clock
		p.y = fposmod(p.y, WORLD.y)
		if p.y < view.position.y or p.y > view.end.y:
			continue
		p.x = fposmod(p.x + sin(2.0 * _clock + i) * 9.0, WORLD.x)
		if not view.has_point(p):
			continue
		var bright := sin(2.0 * _clock - i) > .3
		p = p.round()
		if _region == "pass":
			var leaf := Color("f6ad42b8" if bright else "cc472a90")
			draw_rect(Rect2(p, Vector2(3, 2 if sin(_clock * 8 + i) > 0 else 1)), leaf)
		elif _region == "citadel":
			draw_rect(Rect2(p, Vector2(2 if bright else 1, 2)), Color("f3fcffb0"))
		elif bright:
			var tint := Color("faafffb5" if _region == "ruins" else "d4fc6488")
			draw_rect(Rect2(p, Vector2(2, 1)), tint)
