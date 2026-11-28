class_name TitleView
extends Control
## 타이틀 배경. 거대한 시계의 초침이 52초부터 째깍째깍 가다가 59초에서 걸려 튕긴다.

const SRC := Vector2(2752, 1536)     # 원본 좌표계
const TC := Vector2(2172, 673)
const TWIN := [[1218, 980], [1191, 982], [1203, 982], [594, 1111], [73, 1342], [625, 1342], [863, 1422], [1040, 1431], [1040, 1454], [2680, 1404], [2316, 1204], [2325, 1275], [2114, 1343], [2114, 1379], [2151, 1392]]
var bg: Texture2D
var hour: Texture2D
var minute: Texture2D
var hub: Texture2D
var _t := 0.0
var dimmed := 0.0
var phases := []

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg = D.tex("assets/title_bg.webp")
	hour = D.tex("assets/t_hour.webp")
	minute = D.tex("assets/t_min.webp")
	hub = D.tex("assets/t_hub.webp")
	for i in TWIN.size(): phases.append([randf() * 6.0, 2.2 + randf() * 4.0])

func _process(delta: float) -> void:
	if is_visible_in_tree():
		_t += delta
		queue_redraw()

func sec_angle() -> float:
	var e := _t
	if e < 8.0:
		var k: float = floor(e)
		var f := e - k
		var ez := 1.0 - pow(1.0 - f / 0.12, 3.0) if f < 0.12 else 1.0
		return deg_to_rad((51 + k + ez) * 6.0)
	var c := fmod(e - 8.0, 1.7)
	var s := 59.0
	if c < 0.10: s = 59.0 + 0.55 * (c / 0.10)
	elif c < 0.32:
		var q := (c - 0.10) / 0.22
		s = 59.0 + 0.55 * (1.0 - q) + sin(q * PI * 3.0) * 0.12 * (1.0 - q)
	return deg_to_rad(s * 6.0)

func _draw() -> void:
	# 1200×675을 꽉 채우도록(cover) 원본 2752×1536 좌표를 변환
	var k: float = max(size.x / SRC.x, size.y / SRC.y)
	var off := (size - SRC * k) / 2.0
	var tf := func(p: Vector2) -> Vector2: return off + p * k
	draw_texture_rect(bg, Rect2(off, SRC * k), false)
	for i in TWIN.size():
		var ph = phases[i]
		var a: float = 0.55 + 0.45 * sin((_t + ph[0]) * TAU / ph[1])
		var p: Vector2 = tf.call(Vector2(TWIN[i][0], TWIN[i][1]))
		var r := 26.0 * k * 1.6
		draw_texture_rect(ArtView.GLOW, Rect2(p - Vector2(r, r), Vector2(r, r) * 2), false, Color(1, 1, 1, a * 0.8))
	var gp: Vector2 = tf.call(Vector2(2188, 908))
	var gr := 120.0 * k
	draw_texture_rect(ArtView.GLOW, Rect2(gp - Vector2(gr, gr), Vector2(gr, gr) * 2), false, Color(1, 1, 1, 0.6 + 0.2 * sin(_t * 1.3)))
	var tc: Vector2 = tf.call(TC)
	var sh := Vector2(7, 10) * k
	# 시침
	draw_texture_rect(hour, Rect2(tf.call(Vector2(2117, 360)) + sh, Vector2(111, 348) * k), false, Color(0.16, 0.11, 0.05, 0.38))
	draw_texture_rect(hour, Rect2(tf.call(Vector2(2117, 360)), Vector2(111, 348) * k), false)
	# 분침 (20.1° 기울어짐)
	draw_set_transform(tc, deg_to_rad(20.1), Vector2.ONE)
	draw_texture_rect(minute, Rect2((Vector2(1979, 293) - TC) * k, Vector2(185, 356) * k), false)
	# 초침
	draw_set_transform(tc, sec_angle(), Vector2.ONE)
	var sc := Color("1d1813")
	draw_line(Vector2(0, 80) * k, Vector2(0, -392) * k, sc, 5.0 * k * 1.4, true)
	draw_arc(Vector2(0, 58) * k, 15 * k, 0, TAU, 24, sc, 6 * k, true)
	draw_colored_polygon(PackedVector2Array([Vector2(0, -392) * k, Vector2(-7, -366) * k, Vector2(7, -366) * k]), sc)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	draw_texture_rect(hub, Rect2(tf.call(Vector2(2136, 637)), Vector2(73, 73) * k), false)
	if dimmed > 0: draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.03, 0.05, dimmed))
