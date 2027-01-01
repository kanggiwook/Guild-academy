extends SceneTree

# Run with godot --headless --path godot --script res://tests/water_art_test.gd
const Water = preload("res://water.gd")
const BANDS := [Vector2(350, 580), Vector2(860, 1080), Vector2(1370, 1530)]
const CORNERS := [Vector2(-20, -7), Vector2(-20, 7), Vector2(20, -7), Vector2(20, 7)]
const DEEP := 0x287481ff
const SHALLOW := 0x1a5261ff
var failures := 0


func _check(value: bool, message: String) -> void:
	if value:
		return
	failures += 1
	if failures <= 10:
		push_error(message)


func _floor_matches(image: Image) -> void:
	# Inspect the pixels of the shipped PNG, independent of painter metadata.
	# A wrong phase, stale floor or forgotten bridge will fail this comparison.
	var marked := 0
	var unblocked := 0
	var walkable := 0
	var first := Vector2i(-1, -1)
	for x in range(40, 2360):
		for y in range(80, 1560):
			var pixel := image.get_pixel(x, y).to_rgba32()
			if pixel != DEEP and pixel != SHALLOW:
				continue
			marked += 1
			if not Water.wet(Vector2(x, y)):
				unblocked += 1
				if first.x < 0:
					first = Vector2i(x, y)
			else:
				for corner in CORNERS:
					if not Water.wet(Vector2(x, y) + corner):
						walkable += 1
	_check(marked > 210000, "Water palette no longer found in canal.png")
	_check(unblocked == 0, "%d walkable water pixels, first %s" % [unblocked, first])
	_check(walkable == 0, "%d exposed foot corners" % walkable)
	print("Scanned canal floor: %d water pixels, %d exposed, %d unsafe corners" % [marked, unblocked, walkable])


func _crossings(image: Image) -> void:
	_check(Water.MAP.get_meta("foot") == Vector2(20, 7), "Ground ring size changed")
	var bridges := Water.bridges()
	_check(bridges.size() == 21, "Expected seven crossings per river")
	for deck in bridges:
		_check(deck.size.x == 112, "Bridge width changed")
		var center := deck.get_center()
		var a := Vector2(center.x, deck.position.y - 24)
		var b := Vector2(center.x, deck.end.y + 24)
		_check(Water.overlaps(deck), "Deck must be reserved against wall placement")
		_check(Water.overlaps(Rect2(a, Vector2(4,4))), "North landing unreserved")
		_check(Water.overlaps(Rect2(b, Vector2(4,4))), "South landing unreserved")
		for dx in range(-35, 36):
			var n := a + Vector2(dx, 0)
			var s := b + Vector2(dx, 0)
			_check(not Water.crosses(n, s) and not Water.crosses(s, n), "Closed deck near %s" % center)
		for dx in [-70, 70]:
			var n := a + Vector2(dx, 0)
			var s := b + Vector2(dx, 0)
			_check(Water.crosses(n, s) and Water.crosses(s, n), "Bypass near %s" % center)
		var timber := 0
		for y in range(int(deck.position.y), int(deck.end.y)):
			for x in range(int(deck.position.x), int(deck.end.x)):
				var p := image.get_pixel(x, y)
				if p.r > p.g and p.g > p.b:
					timber += 1
		_check(timber > deck.get_area() * 0.68, "Unpainted bridge at %s" % center)
	for band in BANDS:
		var openings := 0
		var was_open := false
		for x in range(40, 2360):
			var a := Vector2(x, band.x)
			var b := Vector2(x, band.y)
			var clear := not Water.crosses(a, b)
			if clear and not was_open:
				openings += 1
			was_open = clear
			if clear:
				var valid := false
				for deck in bridges:
					if deck.has_point(Vector2(x, deck.get_center().y)) and deck.position.y > band.x and deck.end.y < band.y:
						valid = true
						break
				_check(valid, "Unmarked ford at %d" % x)
		_check(openings == 7, "Unexpected dry path count %d" % openings)


func _segments() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31021
	for i in 600:
		var a := Vector2(rng.randf_range(50, 2350), rng.randf_range(100, 1540))
		var b := a + Vector2(rng.randf_range(-170, 170), rng.randf_range(-135, 135))
		b = b.clamp(Vector2(40, 80), Vector2(2359, 1559))
		var hit := Water.crosses(a, b)
		_check(hit == Water.crosses(b, a), "Asymmetric river intersection")
		_check(Water.crosses(a, a) == Water.wet(a), "Stationary water test")
		if not hit:
			for j in 401:
				if Water.wet(a.lerp(b, j / 400.0)):
					_check(false, "Missed water along %s to %s" % [a, b])
					break


func _initialize() -> void:
	var image := Image.new()
	var result := image.load_png_from_buffer(FileAccess.get_file_as_bytes("res://art/terrain/canal.png"))
	if result != OK or image.get_size() != Vector2i(2400,1600):
		push_error("Missing 2400 x 1600 canal floor")
		quit(1)
		return
	_floor_matches(image)
	_crossings(image)
	_segments()
	print("River and bridge checks: %d failures" % failures)
	quit(1 if failures else 0)
