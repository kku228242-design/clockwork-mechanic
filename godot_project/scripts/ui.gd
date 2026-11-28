class_name UI
extends RefCounted
## 황동 UI 스킨과 자주 쓰는 위젯을 만드는 도우미.

static var _theme: Theme

static func sbtex(path: String, margin: Vector4, content := Vector4(-1, -1, -1, -1)) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = load(path)
	sb.texture_margin_left = margin.x
	sb.texture_margin_top = margin.y
	sb.texture_margin_right = margin.z
	sb.texture_margin_bottom = margin.w
	if content.x >= 0:
		sb.content_margin_left = content.x
		sb.content_margin_top = content.y
		sb.content_margin_right = content.z
		sb.content_margin_bottom = content.w
	return sb

static func flat(bg: Color, border := Color(0, 0, 0, 0), radius := 10, bw := 1, pad := 14) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw if border.a > 0 else 0)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(pad)
	return sb

static func theme() -> Theme:
	if _theme: return _theme
	var t := Theme.new()
	t.default_font = D.SERIF
	t.default_font_size = 17
	# 버튼: 황동 테두리
	var b := sbtex("res://ui/btn.png", Vector4(26, 10, 26, 10), Vector4(26, 8, 26, 9))
	var bh: StyleBoxTexture = b.duplicate()
	bh.modulate_color = Color(1.18, 1.12, 1.0)
	var bp: StyleBoxTexture = b.duplicate()
	bp.modulate_color = Color(0.85, 0.8, 0.72)
	var bd: StyleBoxTexture = b.duplicate()
	bd.modulate_color = Color(0.55, 0.55, 0.6, 0.7)
	t.set_stylebox("normal", "Button", b)
	t.set_stylebox("hover", "Button", bh)
	t.set_stylebox("pressed", "Button", bp)
	t.set_stylebox("disabled", "Button", bd)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	# 황동 명판 위 글씨: 밝은 글씨는 대비가 낮아 흐려 보여서, HTML 버전처럼 진한 갈색 굵은 글씨로
	t.set_color("font_color", "Button", Color("2a1a06"))
	t.set_color("font_hover_color", "Button", Color("1d1406"))
	t.set_color("font_pressed_color", "Button", Color("3a2810"))
	t.set_color("font_focus_color", "Button", Color("2a1a06"))
	t.set_color("font_disabled_color", "Button", Color(0.25, 0.2, 0.14, 0.6))
	t.set_color("font_outline_color", "Button", Color(1.0, 0.93, 0.75, 0.35))
	t.set_constant("outline_size", "Button", 2)
	var sb_bold := FontVariation.new()
	sb_bold.base_font = D.SANS
	sb_bold.variation_embolden = 0.6
	t.set_font("font", "Button", sb_bold)
	t.set_font_size("font_size", "Button", 15)
	# 보조 버튼(얇은 테두리)
	t.set_type_variation("Ghost", "Button")
	var g := sbtex("res://ui/btn2.png", Vector4(12, 12, 12, 12), Vector4(14, 6, 14, 7))
	var gh: StyleBoxTexture = g.duplicate()
	gh.modulate_color = Color(1.2, 1.15, 1.05)
	var gd: StyleBoxTexture = g.duplicate()
	gd.modulate_color = Color(0.6, 0.6, 0.65, 0.6)
	t.set_stylebox("normal", "Ghost", g)
	t.set_stylebox("hover", "Ghost", gh)
	t.set_stylebox("pressed", "Ghost", g)
	t.set_stylebox("disabled", "Ghost", gd)
	t.set_stylebox("focus", "Ghost", StyleBoxEmpty.new())
	t.set_font_size("font_size", "Ghost", 14)
	t.set_color("font_color", "Ghost", Color("f6e7c8"))
	t.set_color("font_hover_color", "Ghost", Color("fff3d8"))
	t.set_color("font_pressed_color", "Ghost", Color("e8d6b0"))
	t.set_color("font_focus_color", "Ghost", Color("f6e7c8"))
	t.set_color("font_disabled_color", "Ghost", Color(0.7, 0.68, 0.62, 0.6))
	t.set_constant("outline_size", "Ghost", 0)
	t.set_font("font", "Ghost", D.SANS)
	# 타일 버튼(기어 칩 · 단어 카드)
	t.set_type_variation("Tile", "Button")
	var tl := sbtex("res://ui/tile.png", Vector4(15, 15, 15, 15), Vector4(12, 6, 12, 7))
	var tlh: StyleBoxTexture = tl.duplicate()
	tlh.modulate_color = Color(1.2, 1.15, 1.05)
	var tld: StyleBoxTexture = tl.duplicate()
	tld.modulate_color = Color(0.5, 0.5, 0.55, 0.45)
	t.set_stylebox("normal", "Tile", tl)
	t.set_stylebox("hover", "Tile", tlh)
	t.set_stylebox("pressed", "Tile", tlh)
	t.set_stylebox("disabled", "Tile", tld)
	t.set_stylebox("focus", "Tile", StyleBoxEmpty.new())
	t.set_color("font_color", "Tile", D.INK)
	t.set_font("font", "Tile", D.SERIF)
	t.set_font_size("font_size", "Tile", 14)
	# 패널
	t.set_stylebox("panel", "PanelContainer", sbtex("res://ui/panel.png", Vector4(26, 26, 26, 26), Vector4(22, 18, 22, 18)))
	t.set_type_variation("Card", "PanelContainer")
	t.set_stylebox("panel", "Card", flat(Color(0.105, 0.133, 0.2, 0.94), D.LINE, 10, 1, 14))
	t.set_color("font_color", "Label", D.INK)
	t.set_color("default_color", "RichTextLabel", D.INK)
	t.set_font("normal_font", "RichTextLabel", D.SERIF)
	t.set_font("bold_font", "RichTextLabel", D.SERIF_B)
	t.set_font_size("normal_font_size", "RichTextLabel", 16)
	t.set_font_size("bold_font_size", "RichTextLabel", 16)
	# 스크롤바 얇게
	var sg := flat(Color(0.79, 0.6, 0.29, 0.5), Color(0, 0, 0, 0), 4, 0, 0)
	t.set_stylebox("grabber", "VScrollBar", sg)
	t.set_stylebox("grabber_highlight", "VScrollBar", sg)
	t.set_stylebox("scroll", "VScrollBar", flat(Color(1, 1, 1, 0.05), Color(0, 0, 0, 0), 4, 0, 3))
	_theme = t
	return t

static func label(text: String, size := 16, color := D.INK, font: Font = null, wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if font: l.add_theme_font_override("font", font)
	if wrap: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

static func button(text: String, cb: Callable, variation := "") -> Button:
	var b := Button.new()
	b.text = text
	if variation != "": b.theme_type_variation = variation
	b.pressed.connect(func(): Sfx.tick(true); cb.call())
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return b

static func rect(c: Color, pos := Vector2.ZERO, size := Vector2(1200, 675)) -> ColorRect:
	var r := ColorRect.new()
	r.color = c
	r.position = pos
	r.size = size
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

static func full(c: Control) -> Control:
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.offset_left = 0; c.offset_top = 0; c.offset_right = 0; c.offset_bottom = 0
	return c

static func radial(inner: Color, outer: Color, size := 256, from := 0.0) -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([from, 1.0])
	g.colors = PackedColorArray([inner, outer])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = size
	t.height = size
	return t

static func vgrad(top: Color, bottom: Color) -> GradientTexture2D:
	var g := Gradient.new()
	g.colors = PackedColorArray([top, bottom])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill_from = Vector2(0, 0)
	t.fill_to = Vector2(0, 1)
	t.width = 4
	t.height = 128
	return t
