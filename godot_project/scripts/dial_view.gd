class_name DialView
extends Control
## 시곗바늘 자물쇠의 시계판.

var h := 12
var m := 0
const ROMAN := ["XII", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI"]

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func set_time(hh: int, mm: int) -> void:
	h = hh; m = mm
	queue_redraw()

func _draw() -> void:
	var c := size / 2.0
	var R: float = min(size.x, size.y) / 2.0 - 4.0
	var k := R / 166.0
	draw_circle(c, R, Color("6b4a1c"))
	draw_circle(c, R - 6 * k, Color("b8863a"))
	draw_circle(c, 150 * k, Color("5a3f18"))
	draw_circle(c, 147 * k, Color("efe4cf"))
	for i in 60:
		var a := i * TAU / 60.0 - PI / 2
		var r1 := (132.0 if i % 5 else 124.0) * k
		draw_line(c + Vector2(cos(a), sin(a)) * r1, c + Vector2(cos(a), sin(a)) * 140 * k, Color("3a2c1c"), (1.5 if i % 5 else 3.5) * k, true)
	for i in 12:
		var a := i * TAU / 12.0 - PI / 2
		var p := c + Vector2(cos(a), sin(a)) * 104 * k
		var fs := int(24 * k)
		draw_string(D.SERIF_B, p + Vector2(-40, fs * 0.36), ROMAN[i], HORIZONTAL_ALIGNMENT_CENTER, 80, fs, Color("2a2016"))
	var ha := ((h % 12) + m / 60.0) * TAU / 12.0 - PI / 2
	var ma := m * TAU / 60.0 - PI / 2
	_hand(c, ha, 82 * k, 7 * k)
	_hand(c, ma, 130 * k, 4 * k)
	draw_circle(c, 10 * k, Color("c99a4b"))
	draw_arc(c, 10 * k, 0, TAU, 24, Color("5a3a08"), 1.5, true)

func _hand(c: Vector2, a: float, length: float, w: float) -> void:
	var d := Vector2(cos(a), sin(a))
	var n := Vector2(-d.y, d.x)
	var pts := PackedVector2Array([c - d * 20 + n * w, c + d * (length - 12) + n * w * 0.7, c + d * length, c + d * (length - 12) - n * w * 0.7, c - d * 20 - n * w])
	draw_colored_polygon(pts, Color("1d1813"))
