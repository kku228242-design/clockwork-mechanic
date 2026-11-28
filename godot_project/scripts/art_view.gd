class_name ArtView
extends Control
## 1200×675 장면 그림. 확대 구도(cx, cy, z)와 천천히 다가가는 카메라, 불빛, 기억 필터, 비네트를 그린다.

var tex: Texture2D
var cx := 600.0
var cy := 337.5
var zoom := 1.0
var drift := true
var glows: Array = []      # [[x, y, r, alpha, mode]]  mode: "", "pulse", "flick", "slow"
var vig := 0.6
var mem := ""              # "", "A", "B"
var memk := 0
var tint := Color.WHITE
var dim := 0.0
var _t := 0.0

static var GLOW: GradientTexture2D
static var VIG: GradientTexture2D

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	if GLOW == null:
		GLOW = UI.radial(Color(1.0, 0.86, 0.58, 0.85), Color(1.0, 0.7, 0.35, 0.0), 128)
		VIG = UI.radial(Color(0, 0, 0, 0), Color(0.01, 0.015, 0.03, 0.95), 256, 0.45)

func show_art(path: String, x := 600.0, y := 337.5, z := 1.0, g: Array = [], v := 0.6) -> void:
	tex = D.tex(path)
	cx = x; cy = y; zoom = z; glows = g; vig = v
	_t = 0.0
	queue_redraw()

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	_t += delta
	queue_redraw()

func to_screen(p: Vector2) -> Vector2:
	var z := _z()
	var c := _center(z)
	var s := size.x / 1200.0
	return ((p - c) * z + Vector2(600, 337.5)) * s

func _z() -> float:
	return zoom * (1.0 + (0.035 * min(_t, 14.0) / 14.0 if drift else 0.0))

func _center(z: float) -> Vector2:
	var hw := 600.0 / z
	var hh := 337.5 / z
	return Vector2(clamp(cx, hw, 1200.0 - hw), clamp(cy, hh, 675.0 - hh))

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("070a12"))
	if tex == null: return
	var z := _z()
	var s := size.x / 1200.0
	# 그림을 1209.2×675 상자에 꽉 차게(cover) 놓는다
	var box := Rect2(-4.6, 0, 1209.2, 675)
	var ts := tex.get_size()
	var k: float = max(box.size.x / ts.x, box.size.y / ts.y)
	var dsz := ts * k
	var tl := box.get_center() - dsz / 2.0
	var p0 := to_screen(tl)
	var col := tint
	if mem == "B": col = Color(0.86, 0.82, 1.0)
	draw_texture_rect(tex, Rect2(p0, dsz * z * s), false, col)
	for g in glows:
		var a: float = g[3]
		match g[4]:
			"pulse": a *= 0.75 + 0.25 * sin(_t * 2.2)
			"slow": a *= 0.8 + 0.2 * sin(_t * 0.9)
			"flick": a *= 0.82 + 0.18 * sin(_t * 13.0) * sin(_t * 3.1)
		var c := to_screen(Vector2(g[0], g[1]))
		var r: float = g[2] * z * s
		draw_texture_rect(GLOW, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(1, 1, 1, a))
	if mem != "":
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.35, 0.23, 0.09, 0.12))
		if mem == "B":
			var j := sin(_t * 7.0) * 3.0
			draw_rect(Rect2(0, (200 + memk * 90 + j) * s, size.x, (18 + memk * 10) * s), Color(0.85, 0.8, 0.7, 0.16))
			draw_rect(Rect2(0, (470 - memk * 60 - j) * s, size.x, 6 * s), Color(1, 1, 1, 0.18))
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.25, 0.18, 0.4, 0.18))
	if dim > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, dim))
	if vig > 0.0:
		draw_texture_rect(VIG, Rect2(Vector2(-size.x * 0.1, -size.y * 0.25), Vector2(size.x * 1.2, size.y * 1.5)), false, Color(1, 1, 1, vig))
