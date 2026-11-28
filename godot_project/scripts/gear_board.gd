class_name GearBoard
extends Control
## 심리 회로 퍼즐판. 핀 위에 기어를 끼우고, 맞물린 기어가 실제 속도와 방향으로 돈다.

signal peg_pressed(peg_id: String)
signal placed_pressed(peg_id: String)
signal dropped(peg_id: String, k: int)

const GIMG := {"s": .937, "m": .952, "l": .957, "c": .958, "slow": .953, "rev": .953, "ins": .953, "src": .953, "core": .952}
const G0 := -PI * 1.25
const G1 := PI * 0.25
const GMAX := 120.0

var pz: Dictionary = {}
var place: Dictionary = {}
var ev: Dictionary = {}
var hint_lv := 0
var _t := 0.0
var _vb := Rect2()

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP

func setup(p: Dictionary, pl: Dictionary, e: Dictionary, h: int) -> void:
	pz = p; place = pl; ev = e; hint_lv = h
	_vb = _box()
	queue_redraw()

func _process(delta: float) -> void:
	if is_visible_in_tree():
		_t += delta
		queue_redraw()

func _box() -> Rect2:
	var ex := 0.0
	var ey := 0.0
	for p in pz.pegs:
		var f = pz.fixed.get(p.id)
		var m: float = GearEngine.R[f.size] + 40.0 if f != null and f.role == "core" else 72.0
		ex = max(ex, abs(float(p.x)) + m)
		ey = max(ey, abs(float(p.y)) + m)
	ex = max(ex, ey * 1.15)
	ey = max(ey, ex * 0.72)
	var fs := ex / 20.0
	return Rect2(-ex, -ey, 2 * ex, 2 * ey + fs * 3.6)

func _scale() -> float:
	return min(size.x / _vb.size.x, size.y / _vb.size.y)

func to_local_pt(bp: Vector2) -> Vector2:
	var s := _scale()
	var off := (size - _vb.size * s) / 2.0
	return off + (bp - _vb.position) * s

func to_board(lp: Vector2) -> Vector2:
	var s := _scale()
	var off := (size - _vb.size * s) / 2.0
	return (lp - off) / s + _vb.position

func g_ang(rpm: float) -> float:
	return G0 + (G1 - G0) * min(rpm, GMAX) / GMAX

func _gear_tex(size_k: String, kind: String) -> Array:
	var nm := ""
	if kind in ["src", "core", "slow", "rev", "ins"]: nm = kind
	else: nm = size_k.to_lower()
	var rt: float = GearEngine.R[size_k] + 3.0
	var w: float = 2.0 * rt / GIMG[nm]
	return [D.tex("assets/gear_%s.webp" % nm), w]

func _angle(id: String) -> float:
	if ev.is_empty() or not ev.rot.has(id): return 0.0
	var r = ev.rot[id]
	if ev.state in ["short", "loop"]: return r.ph
	return r.ph + r.w * _t * TAU / 6.0

func _draw_gear(c: Vector2, size_k: String, kind: String, ang: float, s: float, jitter := false) -> void:
	var gt := _gear_tex(size_k, kind)
	var w: float = gt[1] * s
	var cc := c
	if jitter: cc += Vector2(sin(_t * 47.0), cos(_t * 53.0)) * 1.6
	draw_circle(cc + Vector2(0, 4 * s), (GearEngine.R[size_k] + 6) * s, Color(0, 0, 0, 0.35))
	draw_set_transform(cc, ang, Vector2.ONE)
	draw_texture_rect(gt[0], Rect2(-w / 2, -w / 2, w, w), false)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func _bolt(c: Vector2, s: float) -> void:
	var pts := PackedVector2Array([Vector2(3, -22), Vector2(-8, -4), Vector2(0, -4), Vector2(-3, 10), Vector2(8, -8), Vector2(0, -8)])
	for i in pts.size(): pts[i] = c + pts[i] * 0.85 * s
	draw_colored_polygon(pts, Color("e8c33a"))
	var closed := pts.duplicate(); closed.append(pts[0])
	draw_polyline(closed, Color("1a1426"), 1.2, true)

func _draw() -> void:
	if pz.is_empty(): return
	var s := _scale()
	var o := to_local_pt(Vector2.ZERO)
	var font: Font = D.SANS
	for k in 7:
		draw_arc(o, (50 + k * 46) * s, 0, TAU, 64, Color(0.35, 0.29, 0.54, 0.22 - k * 0.025), 1.0, true)
	for k in 12:
		var a := k * TAU / 12.0
		draw_line(o, o + Vector2(cos(a), sin(a)) * 400 * s, Color(0.35, 0.29, 0.54, 0.12), 0.6)
	# 힌트 3단계: 두 해법을 점선으로
	if hint_lv >= 3:
		for pair in [["Y", Color("cdb9ff")], ["N", Color("9aa3b5")]]:
			for id in pz.sol[pair[0]].keys():
				var kk: String = pz.sol[pair[0]][id]
				var p := GearEngine.peg(pz, id)
				var r: float = GearEngine.max_r({"size": "M"} if kk.length() > 1 else {"size": kk})
				var c := to_local_pt(Vector2(p.x, p.y))
				_dashed_circle(c, r * s, pair[1])
				draw_string(font, c + Vector2(-60, (r + 16) * s), GearEngine.GNAME[kk], HORIZONTAL_ALIGNMENT_CENTER, 120, 12, pair[1])
	var shock: Array = pz.get("shock", [])
	# 고정 기어(주동력 · 감정 코어)
	for p in pz.pegs:
		var f = pz.fixed.get(p.id)
		if f == null: continue
		var c := to_local_pt(Vector2(p.x, p.y))
		var shake: bool = ev.get("state", "") == "fast" and f.role == "core"
		if f.role == "core":
			var R: float = GearEngine.R[f.size]
			draw_texture_rect(ArtView.GLOW, Rect2(c - Vector2.ONE * (R + 40) * s, Vector2.ONE * (R + 40) * 2 * s), false, Color(1, 0.6, 0.45, 0.45))
		_draw_gear(c, f.size, f.role, _angle(p.id), s, shake)
		if f.role == "src":
			draw_arc(c, (45 + 16) * s, 0, TAU, 48, Color(0.94, 0.66, 0.47, 0.35), 2.0, true)
		if f.role == "core":
			var R: float = GearEngine.R[f.size]
			var r := (R + 20) * s
			draw_arc(c, r, G0, G1, 48, Color("2a2440"), 7.0 * s, true)
			draw_arc(c, r, g_ang(pz.win[0]), g_ang(pz.win[1]), 24, Color("8fd19e"), 7.0 * s, true)
			var rpm: float = ev.get("rpm", 0.0) if ev.get("state", "") not in ["short", "loop", "none"] else 0.0
			var na := g_ang(rpm)
			draw_line(c + Vector2(cos(na), sin(na)) * (r - 12 * s), c + Vector2(cos(na), sin(na)) * (r + 10 * s), Color.WHITE, 3.0, true)
			_dir_arrow(p, c, R, s)
	# 빈 핀과 끼운 기어
	for p in pz.pegs:
		if pz.fixed.has(p.id): continue
		var c := to_local_pt(Vector2(p.x, p.y))
		var is_shock := shock.has(p.id)
		if is_shock:
			_dashed_circle(c, (45 + 4) * s, Color(0.91, 0.76, 0.23, 0.8), 3.0, 7.0)
		if place.has(p.id):
			var g = place[p.id]
			var jit: bool = ev.get("short_at", []).has(p.id)
			_draw_gear(c, g.size, g.get("kind", ""), _angle(p.id), s, jit)
		else:
			if is_shock:
				_bolt(c + Vector2(0, -21 * s), s)
				draw_string(font, c + Vector2(-30, 40 * s), "전류", HORIZONTAL_ALIGNMENT_CENTER, 60, 12, Color("e8c33a"))
			draw_circle(c, 12 * s, Color(0.04, 0.03, 0.07, 0.8))
			draw_circle(c, 7 * s, Color("2a1d0c"))
			draw_circle(c, 5.5 * s, Color("d9a95a"))
	# 범례
	var fs := (_vb.size.x / 2.0) / 20.0
	var lp := to_local_pt(Vector2(_vb.position.x + fs * 1.4, _vb.end.y - fs * 2.1))
	var fz := int(max(12.0, fs * s))
	draw_circle(lp + Vector2(fs * 0.45 * s, -fz * 0.35), fs * 0.42 * s, Color("c2703a"))
	draw_string(font, lp + Vector2(fs * 1.2 * s, 0), "주동력 기어 · 시계 방향 60rpm", HORIZONTAL_ALIGNMENT_LEFT, -1, fz, Color("f0a878"))
	var rpm2: int = int(round(ev.get("rpm", 0.0))) if ev.get("state", "") not in ["short", "loop", "none"] else 0
	var cw: bool = int(pz.coreDir) == 1
	var line2 := "감정 코어 · %s · 적정 %d–%d · 지금 %drpm" % ["시계 방향" if cw else "반시계 방향", int(pz.win[0]), int(pz.win[1]), rpm2]
	draw_circle(lp + Vector2(fs * 0.45 * s, fz * 1.3 - fz * 0.35), fs * 0.42 * s, Color("c24a3a"))
	draw_string(font, lp + Vector2(fs * 1.2 * s, fz * 1.3), line2, HORIZONTAL_ALIGNMENT_LEFT, -1, fz, Color("ffd7c8"))

func _dir_arrow(p: Dictionary, c: Vector2, R: float, s: float) -> void:
	# 다른 핀이 없는 빈 방향을 골라 회전 방향 화살표를 그린다
	var near := []
	for q in pz.pegs:
		if q.id == "core": continue
		if Vector2(q.x - p.x, q.y - p.y).length() < R + 130: near.append(atan2(q.y - p.y, q.x - p.x))
	var best := -1.6
	var bs := -1.0
	var a := -PI
	while a < PI:
		var m := 9.0
		for b in near:
			var d: float = fmod(abs(a - b), TAU)
			if d > PI: d = TAU - d
			m = min(m, d)
		if m > bs: bs = m; best = a
		a += PI / 36.0
	var r := (R + 8) * s
	var col: Color = Color("8fd19e") if ev.get("ok", false) else Color("ffb39a")
	draw_arc(c, r, best - 0.6, best + 0.6, 24, col, 2.5, true)
	var cw: bool = int(pz.coreDir) == 1
	var tip_a := best + 0.6 if cw else best - 0.6
	var tip := c + Vector2(cos(tip_a), sin(tip_a)) * r
	var tang := Vector2(-sin(tip_a), cos(tip_a)) * (1.0 if cw else -1.0)
	var nrm := Vector2(cos(tip_a), sin(tip_a))
	draw_colored_polygon(PackedVector2Array([tip + tang * 9, tip - tang * 3 + nrm * 6, tip - tang * 3 - nrm * 6]), col)

func _dashed_circle(c: Vector2, r: float, col: Color, dash := 6.0, gap := 5.0) -> void:
	var circ := TAU * r
	var n := int(circ / (dash + gap))
	for i in n:
		var a0 := i * TAU / n
		var a1 := a0 + TAU / n * dash / (dash + gap)
		draw_arc(c, r, a0, a1, 6, col, 2.0, true)

func peg_at(lp: Vector2, empty_only := true) -> String:
	var bp := to_board(lp)
	var best := ""
	var bd := 40.0
	for q in pz.pegs:
		if pz.fixed.has(q.id): continue
		if empty_only and place.has(q.id): continue
		var d := Vector2(q.x, q.y).distance_to(bp)
		if d < bd: bd = d; best = q.id
	return best

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var bp := to_board(e.position)
		var hitp := ""
		var bd := 50.0
		for q in pz.pegs:
			if pz.fixed.has(q.id): continue
			var d := Vector2(q.x, q.y).distance_to(bp)
			var lim: float = GearEngine.max_r(place[q.id]) if place.has(q.id) else 30.0
			if d < lim and d < bd: bd = d; hitp = q.id
		if hitp != "":
			accept_event()
			if place.has(hitp): placed_pressed.emit(hitp)
			else: peg_pressed.emit(hitp)

func _can_drop_data(at: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.has("gear_k")

func _drop_data(at: Vector2, data: Variant) -> void:
	var p := peg_at(at)
	dropped.emit(p, int(data.gear_k))
