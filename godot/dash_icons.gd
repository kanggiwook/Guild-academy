extends RefCounted
## Monoline artwork in a 24-unit square, except for the 66-unit academy seal.
## Draws in the caller's coordinates without changing the CanvasItem transform.

const PATHS := {
	"office": [
		[2,11, 12,3, 22,11],
		[5,10, 5,21, 19,21, 19,10],
		[10,21, 10,13, 14,13, 14,21]
	],
	"student": [
		[2,21, 2,18, 2.5,16.5, 4,15, 6,14.3, 9,14, 12,14.3, 14,15, 15.5,16.5, 16,18, 16,21],
		[16,4, 18.5,4.4, 20,5.5, 20.8,7, 20.8,9, 20,10.6, 18.6,11.6, 17,12],
		[18.5,15, 20.5,16, 21.6,17.5, 22,19, 22,21]
	],
	"calendar": [
		[3,6, 21,6, 21,21, 3,21, 3,6],
		[3,10, 21,10], [8,3, 8,7.5], [16,3, 16,7.5],
		[6.3,14, 8.3,14], [11,14, 13,14], [15.7,14, 17.7,14],
		[6.3,17.5, 8.3,17.5], [11,17.5, 13,17.5]
	],
	"guild": [
		[5,22, 5,3, 7,2.4, 9,2.4, 11.5,3, 15,4.2, 18,4.5, 21,4, 21,15,
		 18.5,15.6, 16,15.4, 12,14, 9,13.4, 7,13.4, 5,14]
	],
	"building": [
		[2,9, 12,2, 22,9], [1.5,9, 22.5,9],
		[5,12, 5,18.5], [9.5,12, 9.5,18.5],
		[14.5,12, 14.5,18.5], [19,12, 19,18.5], [2,22, 22,22]
	],
	"stats": [
		[3,2, 3,21, 22,21],
		[7,17, 7,12], [13,17, 13,9], [19,17, 19,6],
		[6,9, 11,5, 14,6, 20,2]
	],
	"research": [
		[4,20, 13,11],
		[16,2.8, 17.7,6, 21.2,7.8, 17.7,9.6, 16,13.2, 14.2,9.6, 10.8,7.8, 14.2,6, 16,2.8],
		[5.5,4, 5.5,8], [3.5,6, 7.5,6],
		[17,16.5, 17,21.5], [14.5,19, 19.5,19]
	],
	"alumni": [
		[3,5, 9,3, 15,5, 21,3, 21,19, 15,21, 9,19, 3,21, 3,5],
		[9,3, 9,19], [15,5, 15,21]
	],
	"log": [
		[12,6, 9.6,4.5, 7.6,3.8, 4.6,3.6, 2,4, 2,19,
		 4.6,18.6, 7.6,18.8, 9.6,19.5, 12,21, 14.4,19.5, 16.4,18.8, 19.4,18.6,
		 22,19, 22,4, 19.4,3.6, 16.4,3.8, 14.4,4.5, 12,6, 12,21],
		[5,8, 8.8,9], [5,12, 8.8,13], [15.2,9, 19,8], [15.2,13, 19,12]
	],
	"settings": [
		[10.5,2, 13.5,2, 14.6,4, 16.2,4.7, 18.5,4, 20,5.5,
		 19.3,7.8, 20,9.4, 22,10.5, 22,13.5, 20,14.6, 19.3,16.2, 20,18.5,
		 18.5,20, 16.2,19.3, 14.6,20, 13.5,22, 10.5,22, 9.4,20, 7.8,19.3,
		 5.5,20, 4,18.5, 4.7,16.2, 4,14.6, 2,13.5, 2,10.5,
		 4,9.4, 4.7,7.8, 4,5.5, 5.5,4, 7.8,4.7, 9.4,4, 10.5,2]
	],
	"coin": [[12,9, 12,15]],
	"crown": [[2,6, 7,10, 12,3, 17,10, 22,6, 19,17, 5,17, 2,6], [6,21, 18,21]],
	"arrow": [[4,12, 20,12], [13,5, 20,12, 13,19]],
	"back": [[4,12, 20,12], [11,5, 4,12, 11,19]],
	"menu": [[3,5, 21,5], [3,12, 21,12], [3,19, 21,19]],
	"close": [[5,5, 19,19], [5,19, 19,5]],
	"chevron": [[9,6, 15,12, 9,18]],
	"down": [[6,9, 12,15, 18,9]],
	"check": [[4,12, 9,17, 20,6]],
	"mail": [[2,5, 22,5, 22,19, 2,19, 2,5], [2,5, 12,13, 22,5]],
	"sword": [[3,21, 9,15], [4,12, 12,20], [6,14, 17,3, 22,2, 21,7, 10,18], [10,14, 17,7]],
	"bow": [[4,20, 20,4], [4,6, 8,5.8, 11,6.6, 14,8.5, 16.5,12, 17.5,15, 18,20, 4,6],
		[15,4, 20,4, 20,9], [3,17, 7,21]],
	"arm": [[2,10, 6,5, 10,9, 8,12, 10.5,12.2, 12.5,11.5, 14,10, 13,6, 16,3,
		21,5, 20,15, 19,18, 16,20, 11,21, 7,20.6, 4,19, 2,17, 2,10]],
	"gem": [[3,9, 7,4, 17,4, 21,9, 12,21, 3,9, 21,9], [9,9, 12,21, 15,9, 12,4, 9,9]],
	"moon": [[12,2, 8,2.8, 4.8,5, 2.7,8.4, 2,12, 2.7,15.6, 4.8,19,
		8,21.2, 12,22, 15.7,21.3, 19,19, 21.2,16, 22,13,
		17.8,12.8, 14.7,11.6, 12.7,9.7, 11.8,6.7, 12,2], [18,3, 18,9], [15,6, 21,6]]
}
const ALIASES := {"schedule":"calendar", "flag":"guild", "wand":"research", "map":"alumni"}

# Draw the mirrored wreath on either side, keeping clear of the inner shield.
const SEAL_WEIGHTS := [2.5, 1.35, 2.2]
const SEAL := [
	[9,14, 17,14.4, 22,13.7, 26,12, 30,8, 34,12, 38,13.7, 43,14.4, 51,14,
	 48,37, 46,43, 42,48, 37,52, 30,57, 23,52, 18,48, 14,43, 12,37, 9,14],
	[14,18, 20,18.4, 25,17, 30,14, 35,17, 40,18.4, 46,18,
	 44,37, 42,42, 37,47, 30,52, 23,47, 18,42, 16,37, 14,18],
	[19,10, 17,3, 25,7, 30,1.5, 35,7, 43,3, 41,10],
	[1.5,15, 3,20, 6,24, 11,27], [2,26, 4,30, 7,33, 13,36],
	[4,36, 7,40, 11,43, 15,44], [8,45, 12,49, 16,51, 21,51],
	[15,54, 22,58, 29,60, 31,60, 38,58, 45,54],
	[39,51, 44,51, 48,49, 52,45], [45,44, 49,43, 53,40, 56,36],
	[47,36, 53,33, 56,30, 58,26], [49,27, 54,24, 57,20, 58.5,15],
	[30,17, 33,27, 42,30, 33,33, 30,46, 27,33, 18,30, 27,27],
	[30,57, 35,60, 30,65, 25,60]
]

static var _geometry := {}

static func _paths(key: String) -> Array:
	if not _geometry.has(key):
		var seal := key == "crest"
		var origin := Vector2(30,33) if seal else Vector2(12,12)
		var lines := []
		for coords in (SEAL if seal else PATHS.get(key, [])):
			var points := PackedVector2Array()
			for i in range(0, coords.size(), 2):
				points.append(Vector2(coords[i], coords[i+1]) - origin)
			lines.append(points)
		_geometry[key] = lines
	return _geometry[key]

static func draw(canvas: CanvasItem, key: String, center: Vector2, size: float, tint: Color) -> void:
	if size <= 0:
		return
	key = ALIASES.get(key, key)
	var seal := key == "crest"
	var unit := size / (66.0 if seal else 24.0)
	var transform := Transform2D(Vector2.RIGHT * unit, Vector2.DOWN * unit, center)
	var width := maxf(1.1, 1.8 * unit)
	var lines := _paths(key)
	for i in lines.size():
		var points: PackedVector2Array = transform * lines[i]
		if seal:
			if i >= SEAL.size() - 2:
				canvas.draw_colored_polygon(points, tint)
				points.append(points[0])
				canvas.draw_polyline(points, tint, 0.55 * unit, true)
				continue
			width = SEAL_WEIGHTS[i] * unit if i < SEAL_WEIGHTS.size() else 2.0 * unit
		canvas.draw_polyline(points, tint, width, true)
	match key:
		"coin":
			canvas.draw_circle(center, 10 * unit, tint, false, width, true)
			canvas.draw_circle(center, 6.5 * unit, tint, false, width, true)
		"settings":
			canvas.draw_circle(center, 4 * unit, tint, false, width, true)
		"student":
			canvas.draw_circle(center - Vector2(3,5) * unit, 4 * unit, tint, false, width, true)
