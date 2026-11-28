class_name Hotspot
extends Control
## 조사 지점. 금색 고리 표시(기억의 방에서는 보라색), 누르면 hit 신호.

signal hit(id: String)

var id := ""
var radius := 40.0
var mark := Vector2.ZERO      # 표시 위치(로컬)
var ring_col := Color("f1c983")
var seen := false
var is_rect := false
var _t := 0.0
var _hover := false

static func circle(hid: String, x: float, y: float, r: float, tip: String, col := Color("f1c983")) -> Hotspot:
	var h := Hotspot.new()
	h.id = hid
	h.radius = r
	h.position = Vector2(x - r, y - r)
	h.size = Vector2(r * 2, r * 2)
	h.mark = Vector2(r, r)
	h.tooltip_text = tip
	h.ring_col = col
	return h

static func area(hid: String, rect: Rect2, mark_pos: Vector2, tip: String) -> Hotspot:
	var h := Hotspot.new()
	h.id = hid
	h.is_rect = true
	h.position = rect.position
	h.size = rect.size
	h.mark = mark_pos - rect.position
	h.tooltip_text = tip
	return h

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_t = randf() * 3.0
	mouse_entered.connect(func(): _hover = true)
	mouse_exited.connect(func(): _hover = false)

func _has_point(p: Vector2) -> bool:
	if is_rect: return Rect2(Vector2.ZERO, size).has_point(p)
	return p.distance_to(mark) <= radius

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		hit.emit(id)

func _process(delta: float) -> void:
	_t += delta
	queue_redraw()

func _draw() -> void:
	var a := 0.4 if seen and not _hover else 1.0
	var c := Color(ring_col, a)
	if not seen:
		var ph := fmod(_t, 2.2) / 2.2
		draw_arc(mark, 15.0 + ph * 14.0, 0, TAU, 40, Color(ring_col, (1.0 - ph) * 0.55), 2.0, true)
	draw_arc(mark, 15.0, 0, TAU, 40, Color(0, 0, 0, 0.55 * a), 5.0, true)
	draw_arc(mark, 15.0 if not _hover else 17.0, 0, TAU, 40, c, 2.0, true)
	draw_circle(mark, 6.0, Color(0, 0, 0, 0.5 * a))
	draw_circle(mark, 4.0, c)
