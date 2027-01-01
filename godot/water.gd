extends RefCounted

# Canal only. The painter and this lookup share the actual two-pixel columns
# of the exported river banks. Each interval is [low, high), in world pixels.
const MAP := preload("res://art/terrain/water.tres")
const WIDTH := 2400
const COLUMNS := WIDTH / 2
const ROWS := 3

static var _limits: PackedInt32Array = MAP.get_meta("limits")
static var _north: PackedInt32Array = MAP.get_meta("north")
static var _south: PackedInt32Array = MAP.get_meta("south")
static var _decks: Array = MAP.get_meta("decks")


static func bridges() -> Array[Rect2]:
	var result: Array[Rect2] = []
	result.assign(_decks)
	return result


static func wet(point: Vector2) -> bool:
	if point.x < 0.0 or point.x >= WIDTH:
		return false
	var column := int(point.x) >> 1
	for row in ROWS:
		if point.y < _limits[row * 2]:
			return false
		if point.y < _limits[row * 2 + 1]:
			var index := column + row * COLUMNS
			return point.y >= _north[index] and point.y < _south[index]
	return false


# Intersect a segment with each relevant vertical interval, including both
# endpoints. Short steps need only a handful of lookups. Long dashes cannot
# tunnel through a corner of a bank, even when both endpoints are dry.
static func crosses(a: Vector2, b: Vector2) -> bool:
	var lo := minf(a.y, b.y)
	var hi := maxf(a.y, b.y)
	if hi < _limits[0] or lo >= _limits[-1]:
		return false
	if a.x > b.x:
		var tmp := a
		a = b
		b = tmp
	if b.x < 0.0 or a.x >= WIDTH:
		return false
	var start := maxi(0, int(a.x) >> 1)
	var end := mini(COLUMNS - 1, int(b.x) >> 1)
	var slope := (b.y - a.y) / (b.x - a.x) if b.x > a.x else 0.0
	for row in ROWS:
		if hi < _limits[row * 2]:
			break
		if lo >= _limits[row * 2 + 1]:
			continue
		var offset := row * COLUMNS
		var previous := a.y
		for col in range(start, end + 1):
			var next := b.y if col == end else a.y + ((col + 1) * 2 - a.x) * slope
			var i := col + offset
			if _north[i] < _south[i] and maxf(previous, next) >= _north[i] and minf(previous, next) < _south[i]:
				return true
			previous = next
	return false


# Terrain placement reserves the wet banks and each bridge's approach,
# including landings where the underlying water mask has a dry opening.
static func overlaps(rect: Rect2) -> bool:
	var bounds := rect.grow(8)
	for deck: Rect2 in _decks:
		if bounds.intersects(deck.grow_individual(8, 28, 8, 28)):
			return true
	var start := maxi(0, int(bounds.position.x) >> 1)
	var end := mini(COLUMNS - 1, int(bounds.end.x) >> 1)
	for row in ROWS:
		if bounds.end.y < _limits[row * 2]:
			break
		if bounds.position.y >= _limits[row * 2 + 1]:
			continue
		for col in range(start, end + 1):
			var i := col + row * COLUMNS
			if _north[i] < _south[i] and bounds.end.y >= _north[i] and bounds.position.y < _south[i]:
				return true
	return false
