extends Control

# The glyphs share a height and chamfer size. The broken diagonal on the K
# is the single break in an otherwise precise, machined wordmark.
const LETTERS = "RULEBREAKER"
const WIDTHS = {"R": 53, "U": 51, "L": 43, "E": 46, "B": 53, "A": 58, "K": 58}
const PATHS = {
	"R": [[[4,70],[4,3],[36,3],[48,14],[48,29],[37,39],[4,39]], [[29,39],[51,70]]],
	"U": [[[4,3],[4,55],[17,70],[36,70],[48,55],[48,3]]],
	"L": [[[4,3],[4,70],[40,70]]],
	"E": [[[43,3],[4,3],[4,70],[43,70]], [[4,35],[33,35]]],
	"B": [[[4,70],[4,3],[35,3],[47,13],[47,24],[36,35],[4,35]], [[36,35],[49,45],[49,58],[37,70],[4,70]]],
	"A": [[[3,70],[25,3],[33,3],[56,70]], [[13,46],[45,46]]],
	"K": [[[4,3],[4,70]], [[52,3],[4,46]], [[23,33],[36,50]], [[41,56],[53,70]]],
}
var motion_time := 0.0

func _draw() -> void:
	var cursor := 6.0
	var shimmer := fposmod(motion_time * 43, 1050.0) - 180.0
	for glyph in LETTERS:
		for path in PATHS[glyph]:
			var points := PackedVector2Array()
			var edge := PackedVector2Array()
			for coordinate in path:
				var at := Vector2(cursor + coordinate[0], coordinate[1] + 6)
				points.append(at)
				edge.append(at + Vector2(-2.0, -2.6))
			draw_polyline(points, Color("#0b151ccc"), 12.3, true)
			draw_polyline(points, Color("#b48b59"), 9.5, true)
			draw_polyline(edge, Color("#e9c79b"), 1.6, true)
			for index in points.size() - 1:
				var start := points[index]
				var end := points[index + 1]
				var glow := maxf(0.0, 1.0 - absf((start.x + end.x) * 0.5 - shimmer) / 78.0)
				if glow > 0.0:
					draw_line(start.lerp(end, 0.18), start.lerp(end, 0.82), Color("#ffebc9").lerp(Color(1, 1, 1, 0), 1.0 - glow * 0.48), 2, true)
		cursor += WIDTHS[glyph] + 11
	draw_line(Vector2(534, 57), Vector2(537, 61), Color("#80d4cc"), 1.45, true)
