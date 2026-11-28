extends Control
## 태엽 정비사 — 메인 흐름. 타이틀 → 직업 선택 → (정비사 | 신문 배달부) 루트, 자동 저장.

const W := 1200.0
const H := 675.0
const SAVE := "user://save.json"
const RECORD := "user://record.json"

var J: Dictionary
var job := ""
var S: Dictionary = {}
var P: Dictionary = {}
var record := {"endings": []}

# 공통 노드
var stage: Control
var art: ArtView
var warm: ColorRect
var dolls: Control
var hots: Control
var hud: Control
var hud_loc: Label
var hud_sub: Label
var hud_prog: HBoxContainer
var btn_clues: Button
var btn_sound: Button
var nav_l: Button
var nav_r: Button
var nav_l_cb := Callable()
var nav_r_cb := Callable()
var dlg: PanelContainer
var d_face: TextureRect
var d_who: Label
var d_txt: Label
var d_acts: HBoxContainer
var toast: Label
var _last_toast := -100.0

var title: Control
var title_view: TitleView
var title_btns: VBoxContainer
var title_meta: Label
var jobsel: Control
var confirm: Control

var story_root: Control
var story_art: ArtView
var story_tag: Label
var story_count: Label
var story_box: VBoxContainer
var story_next: Button
var story_dots: HBoxContainer
var pages: Array = []
var pi := 0
var story_done := Callable()
var story_opts: Dictionary = {}

var puz: Control
var gboard: GearBoard
var pz_title: Label
var pz_sub: Label
var pz_face: TextureRect
var pz_status: RichTextLabel
var pz_tray: GridContainer
var pz_hint: Label
var pz_wake: Button
var cur := -1
var sel := -1
var last_eval: Dictionary = {}

var brd: Control
var b_title: Label
var b_sub: Label
var b_left: VBoxContainer
var b_paper_slot: Control
var b_clue_list: VBoxContainer
var b_rumor_card: Control
var b_rumor_txt: Label
var b_rumor_btn: Button
var b_tray_card: Control
var b_tray_h: Label
var b_tray: HFlowContainer
var b_tray_note: Label
var b_status: RichTextLabel
var b_hint: Label
var b_ok: Button
var b_clear: Button
var PZB: Dictionary = {}
var dial_view: DialView
var dial_read: Label

var clue_ov: Control
var clue_body: VBoxContainer
var clue_lead: Label

const CIRCLE_SHADER := "shader_type canvas_item; void fragment(){ vec2 d = UV - vec2(0.5); float r = length(d); COLOR = texture(TEXTURE, UV); COLOR.a *= smoothstep(0.5, 0.48, r); }"
var circle_mat: ShaderMaterial

# ================================================================ 시작
func _ready() -> void:
	J = D.J
	theme = UI.theme()
	circle_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = CIRCLE_SHADER
	circle_mat.shader = sh
	_load_record()
	_build_stage()
	_build_hud()
	_build_dialog()
	_build_puzzle()
	_build_board()
	_build_clues()
	_build_story()
	_build_job()
	_build_title()
	_build_confirm()
	toast = UI.label("", 13, D.BRASS_HI, D.SANS)
	toast.position = Vector2(W - 220, H - 30)
	toast.size = Vector2(200, 20)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	toast.modulate.a = 0
	add_child(toast)
	reset_state()
	show_title()
	_maybe_autotest()

func reset_state() -> void:
	S = {"station": 0, "got": [[], [], []], "fixed": [null, null, null], "seen": {}, "place": [{}, {}, {}], "hint": [0, 0, 0], "room": -1, "dived": [false, false, false]}
	P = {"scene": "map", "clues": [], "v": [null, null, null], "step": 0, "seen": {}, "hint": {}, "open": ["print", "post"], "solved": {}}

# ================================================================ 저장
func save_game() -> void:
	if job == "": return
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	if f == null: return
	f.store_string(JSON.stringify({"v": 1, "job": job, "S": S, "P": P, "time": Time.get_datetime_string_from_system()}))
	f.close()
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_toast > 6.0:
		_last_toast = now
		toast.text = "● 자동 저장됨"
		var tw := create_tween()
		tw.tween_property(toast, "modulate:a", 1.0, 0.25)
		tw.tween_interval(1.4)
		tw.tween_property(toast, "modulate:a", 0.0, 0.6)

func has_save() -> bool:
	if not FileAccess.file_exists(SAVE): return false
	var d = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	return d is Dictionary and d.get("job", "") != ""

func clear_save() -> void:
	if FileAccess.file_exists(SAVE): DirAccess.remove_absolute(SAVE)

func load_game() -> bool:
	var d = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	if not (d is Dictionary): return false
	reset_state()
	job = d.job
	for k in d.S.keys(): S[k] = d.S[k]
	for k in d.P.keys(): P[k] = d.P[k]
	# JSON 숫자는 실수로 돌아오므로 정수로 되돌린다
	S.station = int(S.station)
	S.room = -1
	for i in 3:
		S.hint[i] = int(S.hint[i])
		var g := []
		for x in S.got[i]: g.append(int(x))
		S.got[i] = g
		for peg in S.place[i].keys(): S.place[i][peg].k = int(S.place[i][peg].k)
	P.step = int(P.step)
	for k in P.hint.keys(): P.hint[k] = int(P.hint[k])
	return true

func _load_record() -> void:
	if FileAccess.file_exists(RECORD):
		var d = JSON.parse_string(FileAccess.get_file_as_string(RECORD))
		if d is Dictionary: record = d

func add_ending(id: String) -> void:
	if not record.endings.has(id): record.endings.append(id)
	var f := FileAccess.open(RECORD, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(record))
		f.close()
	clear_save()

# ================================================================ 무대(거리 · 방 · 배달부 장면)
func _build_stage() -> void:
	stage = UI.full(Control.new())
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage)
	art = ArtView.new()
	art.size = Vector2(W, H)
	art.drift = false
	stage.add_child(art)
	dolls = Control.new()
	dolls.size = Vector2(W, H)
	dolls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(dolls)
	warm = UI.rect(Color(0.95, 0.64, 0.35, 0.0))
	stage.add_child(warm)
	hots = Control.new()
	hots.size = Vector2(W, H)
	hots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(hots)
	nav_l = UI.button("", func(): if nav_l_cb.is_valid(): nav_l_cb.call(), "Ghost")
	nav_l.position = Vector2(18, 62)
	stage.add_child(nav_l)
	nav_r = UI.button("", func(): if nav_r_cb.is_valid(): nav_r_cb.call(), "Ghost")
	stage.add_child(nav_r)
	stage.visible = false

func set_nav(l_text: String, l_cb: Callable, r_text: String, r_cb: Callable) -> void:
	nav_l.visible = l_text != ""
	nav_l.text = l_text
	nav_l_cb = l_cb
	nav_r.visible = r_text != ""
	nav_r.text = r_text
	nav_r_cb = r_cb
	nav_r.reset_size()
	await get_tree().process_frame
	nav_r.position = Vector2(W - 18 - nav_r.size.x, 62)

func clear_scene() -> void:
	for c in dolls.get_children(): c.queue_free()
	for c in hots.get_children(): c.queue_free()

func add_hot(h: Hotspot, cb: Callable) -> Hotspot:
	h.hit.connect(cb)
	hots.add_child(h)
	return h

func doll_rect(i: int, fx: float, fy: float, Hh := -1.0) -> Rect2:
	var hh: float = Hh if Hh > 0 else (255.0 if i == 2 else 262.0)
	var spr = J.SPR[i]
	var w: float = hh * spr.ar
	return Rect2(fx - spr.ax * w, fy - hh, w, hh)

func add_doll(i: int, fx: float, fy: float, alive: bool, Hh := -1.0, alpha := 1.0) -> Control:
	var r := doll_rect(i, fx, fy, Hh)
	var holder := Control.new()
	holder.position = Vector2(fx, fy)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dolls.add_child(holder)
	var sh := TextureRect.new()
	sh.texture = ArtView.GLOW
	sh.modulate = Color(0, 0, 0, 0.55 * alpha)
	sh.position = Vector2(-60, -12)
	sh.size = Vector2(120, 22)
	sh.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(sh)
	var t := TextureRect.new()
	t.texture = D.tex(J.SPR[i].src)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.position = r.position - Vector2(fx, fy)
	t.size = r.size
	t.pivot_offset = Vector2(fx, fy) - r.position
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if alive:
		var tw := t.create_tween().set_loops()
		tw.tween_property(t, "position:y", t.position.y - 3, 1.6).set_trans(Tween.TRANS_SINE)
		tw.tween_property(t, "position:y", t.position.y, 1.6).set_trans(Tween.TRANS_SINE)
		t.modulate = Color(1, 1, 1, alpha)
	else:
		t.rotation = deg_to_rad(4)
		t.modulate = Color(0.62, 0.62, 0.7, alpha)
	holder.add_child(t)
	return holder

func doll_hot(i: int, fx: float, fy: float, tip: String, cb: Callable) -> Hotspot:
	var r := doll_rect(i, fx, fy)
	var area := Rect2(r.position.x, r.position.y - 34, r.size.x, r.size.y + 34)
	var mark := Vector2(r.position.x + r.size.x * 0.5, r.position.y - 16)
	return add_hot(Hotspot.area("doll%d" % i, area, mark, tip), cb)

# ================================================================ HUD
func _build_hud() -> void:
	hud = Control.new()
	hud.size = Vector2(W, 56)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud)
	var bg := TextureRect.new()
	bg.texture = UI.vgrad(Color(0.02, 0.03, 0.06, 0.92), Color(0.02, 0.03, 0.06, 0.0))
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.size = Vector2(W, 76)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(bg)
	hud_loc = UI.label("", 19, D.BRASS_HI, D.SERIF_B)
	hud_loc.position = Vector2(20, 6)
	hud.add_child(hud_loc)
	hud_sub = UI.label("", 12, D.MUTED, D.SANS)
	hud_sub.position = Vector2(21, 32)
	hud.add_child(hud_sub)
	var right := HBoxContainer.new()
	right.add_theme_constant_override("separation", 8)
	right.position = Vector2(W - 520, 10)
	right.size = Vector2(504, 36)
	right.alignment = BoxContainer.ALIGNMENT_END
	hud.add_child(right)
	hud_prog = HBoxContainer.new()
	hud_prog.add_theme_constant_override("separation", 6)
	right.add_child(hud_prog)
	btn_clues = UI.button("단서 수첩", open_clues, "Ghost")
	right.add_child(btn_clues)
	btn_sound = UI.button("소리 켬", func(): btn_sound.text = "소리 켬" if Sfx.toggle() else "소리 끔", "Ghost")
	right.add_child(btn_sound)
	right.add_child(UI.button("타이틀", func(): save_game(); show_title(), "Ghost"))
	hud.visible = false

func set_loc(n: String, s: String) -> void:
	hud_loc.text = n
	hud_sub.text = s

func prog_dot(text: String, fill: Color, tip: String, img := "") -> Control:
	var c := Panel.new()
	c.custom_minimum_size = Vector2(30, 30)
	c.tooltip_text = tip
	var sb := UI.flat(fill, D.BRASS if fill.a > 0.2 else D.LINE, 15, 1, 0)
	c.add_theme_stylebox_override("panel", sb)
	if img != "":
		var t := TextureRect.new()
		t.texture = D.tex(img)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.size = Vector2(30, 30)
		c.add_child(t)
	else:
		var l := UI.label(text, 13, D.INK if fill.a < 0.2 else Color("1d1406"), D.SANS)
		l.size = Vector2(30, 30)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		c.add_child(l)
	return c

# ================================================================ 대화창
func _build_dialog() -> void:
	dlg = PanelContainer.new()
	dlg.position = Vector2(36, 0)
	dlg.custom_minimum_size = Vector2(W - 72, 0)
	dlg.size = Vector2(W - 72, 10)
	add_child(dlg)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	dlg.add_child(hb)
	d_face = TextureRect.new()
	d_face.custom_minimum_size = Vector2(84, 84)
	d_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	d_face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	d_face.material = circle_mat
	d_face.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	hb.add_child(d_face)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 6)
	hb.add_child(vb)
	d_who = UI.label("", 15, D.BRASS_HI, D.SERIF_B)
	vb.add_child(d_who)
	d_txt = UI.label("", 17, D.INK, D.SERIF, true)
	d_txt.custom_minimum_size = Vector2(800, 0)
	vb.add_child(d_txt)
	d_acts = HBoxContainer.new()
	d_acts.alignment = BoxContainer.ALIGNMENT_END
	d_acts.add_theme_constant_override("separation", 8)
	vb.add_child(d_acts)
	dlg.visible = false

func say(who: String, text: String, acts: Array = [], face := -1) -> void:
	dlg.visible = true
	d_who.text = who
	d_who.visible = who != ""
	d_txt.text = text
	if face >= 0:
		d_face.texture = D.tex(J.FACE[face])
		d_face.visible = true
	else:
		d_face.visible = false
	for c in d_acts.get_children(): c.queue_free()
	if acts.is_empty(): acts = [{"label": "확인", "fn": hide_dialog}]
	var first: Button = null
	for a in acts:
		var b := UI.button(a.label, a.fn, "Ghost" if a.get("ghost", false) else "")
		d_acts.add_child(b)
		if first == null: first = b
	dlg.size = Vector2(W - 72, 10)
	await get_tree().process_frame
	dlg.size = Vector2(W - 72, 10)
	dlg.reset_size()
	dlg.position = Vector2(36, H - 24 - dlg.size.y)
	if first: first.grab_focus()

func hide_dialog() -> void:
	dlg.visible = false

# ================================================================ 타이틀 · 직업 선택
func _build_title() -> void:
	title = UI.full(Control.new())
	add_child(title)
	title_view = TitleView.new()
	title_view.size = Vector2(W, H)
	title.add_child(title_view)
	var shade := TextureRect.new()
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.02, 0.03, 0.06, 0.88), Color(0.02, 0.03, 0.06, 0.0)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0); gt.fill_to = Vector2(1, 0)
	shade.texture = gt
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.size = Vector2(760, H)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_child(shade)
	var vb := VBoxContainer.new()
	vb.position = Vector2(70, 130)
	vb.add_theme_constant_override("separation", 10)
	title.add_child(vb)
	vb.add_child(UI.label("STORY  PUZZLE  ADVENTURE", 12, D.BRASS, D.SANS))
	vb.add_child(UI.label("태엽 정비사", 64, Color("f5ecda"), D.SERIF_B))
	vb.add_child(UI.label("The Clockwork Mechanic", 22, D.BRASS_HI, D.SERIF))
	var sub := UI.label("시계탑이 11시 59분에 멈춘 밤, 도시의 모든 인형이 멈췄다.\n정비사로, 혹은 신문 배달부로 그 밤의 진실을 따라가세요.", 16, D.INK, D.SERIF)
	vb.add_child(sub)
	var sp := Control.new(); sp.custom_minimum_size = Vector2(0, 14); vb.add_child(sp)
	title_btns = VBoxContainer.new()
	title_btns.add_theme_constant_override("separation", 10)
	vb.add_child(title_btns)
	title_meta = UI.label("", 12, D.MUTED, D.SANS)
	vb.add_child(title_meta)
	var made := UI.label("Godot 4.7.2 · 6팀 일단모임", 11, Color(D.MUTED, 0.7), D.SANS)
	made.position = Vector2(W - 230, H - 28)
	made.size = Vector2(210, 20)
	made.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	title.add_child(made)

func show_title() -> void:
	for n in [stage, hud, dlg, puz, brd, clue_ov, story_root, jobsel, confirm]: n.visible = false
	title.visible = true
	title_view.dimmed = 0.0
	for c in title_btns.get_children(): c.queue_free()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	title_btns.add_child(row)
	if has_save():
		var d = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
		var who := "정비사" if d.job == "mech" else "신문 배달부"
		row.add_child(UI.button("이어하기 · %s" % who, _continue))
		row.add_child(UI.button("새로 시작", func(): _ask("저장된 진행이 지워집니다. 새로 시작할까요?", _new_game), "Ghost"))
	else:
		row.add_child(UI.button("이야기 시작", _new_game))
	row.add_child(UI.button("소리 켬" if Sfx.on else "소리 끔", func(): Sfx.toggle(); show_title(), "Ghost"))
	title_meta.text = "직업 2 · 엔딩 4 · 루트당 약 5~10분 · 발견한 엔딩 %d / 4 · 진행은 자동 저장돼요" % record.endings.size()
	await get_tree().process_frame
	if row.get_child_count() > 0: (row.get_child(0) as Button).grab_focus()

func _continue() -> void:
	Sfx.bgm_start()
	if not load_game(): return
	title.visible = false
	if job == "mech": enter_mech_stage()
	else: enter_pb_stage()
	say("", "저장된 곳에서 이어서 시작합니다.")

func _new_game() -> void:
	Sfx.bgm_start()
	clear_save()
	reset_state()
	job = ""
	confirm.visible = false
	title.visible = false
	jobsel.visible = true

func _build_confirm() -> void:
	confirm = UI.full(Control.new())
	confirm.add_child(UI.rect(Color(0, 0, 0, 0.6)))
	add_child(confirm)
	confirm.visible = false

func _ask(q: String, yes: Callable) -> void:
	for c in confirm.get_children():
		if c is PanelContainer: c.queue_free()
	var p := PanelContainer.new()
	p.position = Vector2(370, 250)
	p.custom_minimum_size = Vector2(460, 0)
	confirm.add_child(p)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	p.add_child(vb)
	vb.add_child(UI.label(q, 17, D.INK, D.SERIF, true))
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_END
	hb.add_theme_constant_override("separation", 8)
	vb.add_child(hb)
	hb.add_child(UI.button("새로 시작", yes))
	hb.add_child(UI.button("취소", func(): confirm.visible = false, "Ghost"))
	confirm.visible = true

func _build_job() -> void:
	jobsel = UI.full(Control.new())
	add_child(jobsel)
	var tv := TitleView.new()
	tv.size = Vector2(W, H)
	tv.dimmed = 0.82
	jobsel.add_child(tv)
	var eb := UI.label("CHOOSE YOUR ROLE", 12, D.BRASS, D.SANS)
	eb.position = Vector2(0, 54); eb.size = Vector2(W, 20)
	eb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	jobsel.add_child(eb)
	var h := UI.label("누구의 눈으로 그 밤을 따라갈까요", 32, Color("f5ecda"), D.SERIF_B)
	h.position = Vector2(0, 76); h.size = Vector2(W, 44)
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	jobsel.add_child(h)
	var cards := [["mech", 3, "정비사", "오랜 잠에서 깨어나, 멈춘 인형들의 기억에 접속해 엉킨 감정 회로를 고친다.", "기어 회로 퍼즐"],
		["paper", 4, "신문 배달부", "멈춘 도시에서 혼자 아침을 맞아, 단서를 모아 그날 밤의 진실을 1면에 싣는다.", "단서 추리 퍼즐"]]
	for i in 2:
		var cd = cards[i]
		var p := PanelContainer.new()
		p.position = Vector2(170 + i * 450, 140)
		p.custom_minimum_size = Vector2(410, 440)
		jobsel.add_child(p)
		var vb := VBoxContainer.new()
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.add_theme_constant_override("separation", 8)
		p.add_child(vb)
		var t := TextureRect.new()
		t.texture = D.tex(J.SPR[cd[1]].src)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.custom_minimum_size = Vector2(0, 230)
		vb.add_child(t)
		var n := UI.label(cd[2], 24, D.BRASS_HI, D.SERIF_B)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(n)
		var ds := UI.label(cd[3], 15, D.INK, D.SERIF, true)
		ds.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ds.custom_minimum_size = Vector2(340, 0)
		vb.add_child(ds)
		var tg := UI.label(cd[4], 12, Color("2a1a06"), D.SANS)
		tg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var tp := PanelContainer.new()
		tp.add_theme_stylebox_override("panel", UI.flat(D.BRASS_HI, Color(0, 0, 0, 0), 12, 0, 4))
		tp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		tp.add_child(tg)
		vb.add_child(tp)
		var b := Button.new()
		b.flat = true
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		b.add_theme_stylebox_override("hover", UI.flat(Color(1, 0.85, 0.55, 0.06), Color(0, 0, 0, 0), 12, 0, 0))
		b.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
		b.add_theme_stylebox_override("focus", UI.flat(Color(0, 0, 0, 0), D.BRASS_HI, 12, 2, 0))
		b.position = p.position
		b.size = p.custom_minimum_size
		var jid: String = cd[0]
		b.pressed.connect(func(): Sfx.tick(); _choose_job(jid))
		jobsel.add_child(b)
	var back := UI.button("돌아가기", show_title, "Ghost")
	back.position = Vector2(550, 610)
	jobsel.add_child(back)
	jobsel.visible = false

func _choose_job(j: String) -> void:
	job = j
	jobsel.visible = false
	if j == "mech": start_mech()
	else: start_paper()

# ================================================================ 이야기 화면
func _build_story() -> void:
	story_root = UI.full(Control.new())
	story_root.mouse_filter = Control.MOUSE_FILTER_STOP
	story_root.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: story_advance())
	add_child(story_root)
	story_art = ArtView.new()
	story_art.size = Vector2(W, H)
	story_root.add_child(story_art)
	var grad := TextureRect.new()
	grad.texture = UI.vgrad(Color(0, 0, 0, 0), Color(0.01, 0.01, 0.02, 0.92))
	grad.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	grad.position = Vector2(0, H - 330)
	grad.size = Vector2(W, 330)
	grad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	story_root.add_child(grad)
	story_tag = UI.label("", 12, D.BRASS, D.SANS)
	story_tag.position = Vector2(48, 26)
	story_root.add_child(story_tag)
	story_count = UI.label("", 12, D.MUTED, D.SANS)
	story_count.position = Vector2(W - 130, 26)
	story_count.size = Vector2(90, 20)
	story_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	story_root.add_child(story_count)
	story_box = VBoxContainer.new()
	story_box.add_theme_constant_override("separation", 6)
	story_box.position = Vector2(110, 0)
	story_box.size = Vector2(860, 10)
	story_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	story_root.add_child(story_box)
	story_dots = HBoxContainer.new()
	story_dots.add_theme_constant_override("separation", 6)
	story_dots.position = Vector2(110, H - 40)
	story_root.add_child(story_dots)
	story_next = UI.button("다음", story_advance)
	story_next.position = Vector2(W - 200, H - 66)
	story_root.add_child(story_next)
	story_root.visible = false

func art_frame(key: String, p: Dictionary) -> Dictionary:
	var k: int = int(p.get("k", 0))
	var v: String = p.get("v", "")
	var F := {
		"city": ["assets/story_city.webp", [[600, 337.5, 1], [820, 260, 1.18]], [], 0.7],
		"workshop": ["assets/story_workshop.webp", [[720, 330, 1.35], [600, 337.5, 1]], [], 0.6],
		"mem0": ["assets/mem_brio.webp", [[400, 400, 1.45], [420, 380, 1.25], [600, 337.5, 1]], [], 0.8],
		"mem1": ["assets/mem_lumen.webp", [[600, 337.5, 1], [640, 400, 1.3], [980, 300, 1.6]], [], 0.8],
		"mem2": ["assets/mem_chrono.webp", [[760, 220, 2.2], [780, 250, 1.8], [770, 210, 2.6]], [], 0.8],
		"tower": ["assets/story_tower.webp", [[600, 337.5, 1], [600, 290, 1.3]], [[470, 315, 70, 0.55, "pulse"], [630, 250, 70, 0.55, "pulse"], [775, 190, 70, 0.55, "pulse"]], 0.5],
		"reveal": ["assets/story_reveal.webp", [[640, 260, 1.12]], [[660, 222, 120, 0.9, "pulse"]], 0.5],
		"endA": ["assets/end_1.webp", [[600, 337.5, 1], [600, 300, 1.12], [600, 170, 1.6]], [[708, 282, 260, 0.5, "slow"]], 0.3],
		"endB": ["assets/end_2.webp", [[600, 337.5, 1], [600, 250, 1.2], [604, 150, 1.9]], [[604, 82, 46, 0.7, "flick"]], 0.5],
		"pbprint": ["assets/pb_print.webp", [[600, 337.5, 1], [860, 380, 1.4], [1040, 520, 1.7]], [], 0.55],
		"pbshop": ["assets/pb_shop.webp", [[600, 337.5, 1], [320, 340, 1.3]], [[100, 190, 70, 0.55, "flick"], [1093, 245, 70, 0.5, "flick"]], 0.55],
		"pbspring": ["assets/pb_spring.webp", [[800, 300, 1.35], [480, 400, 1.45], [600, 337.5, 1]], [[820, 250, 90, 1.0, "pulse"]], 0.5],
		"pbend1": ["assets/pb_end1.webp", [[600, 337.5, 1], [300, 450, 1.4], [860, 500, 1.5]], [[460, 200, 220, 0.45, "slow"]], 0.3],
		"pbend2": ["assets/pb_end2.webp", [[600, 337.5, 1], [590, 250, 1.4], [860, 470, 1.6]], [[975, 430, 60, 0.6, "flick"]], 0.5],
	}
	var f: Array = F[key]
	var frames: Array = f[1]
	var fr: Array = frames[min(k, frames.size() - 1)]
	if key == "mem2" and v == "A" and k == 2: fr = [640, 368, 1.1]
	return {"path": f[0], "fr": fr, "glows": f[2], "vig": f[3], "mem": key.begins_with("mem"), "dim": 0.38 if key == "mem1" and v == "B" else 0.0}

func story(list: Array, done: Callable, opts := {}) -> void:
	pages = list
	pi = 0
	story_done = done
	story_opts = opts
	hide_dialog()
	story_root.visible = true
	_show_page()

func _show_page() -> void:
	var p: Dictionary = pages[pi]
	var a := art_frame(p.art, p)
	Sfx.muffle(a.mem)
	story_art.show_art(a.path, a.fr[0], a.fr[1], a.fr[2], a.glows, a.vig)
	story_art.drift = true
	story_art.mem = p.get("v", "") if a.mem else ""
	story_art.memk = int(p.get("k", 0))
	story_art.dim = a.dim
	story_tag.text = "——  " + str(p.get("tag", story_opts.get("tag", "")))
	story_count.text = "%02d / %02d" % [pi + 1, pages.size()]
	for c in story_box.get_children(): c.queue_free()
	if p.has("medals"):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		for m in p.medals:
			var mb := VBoxContainer.new()
			var t := TextureRect.new()
			t.texture = D.tex("assets/medal_%d.webp" % (int(m[0]) * 2 + (0 if m[1] == "Y" else 1)))
			t.custom_minimum_size = Vector2(64, 64)
			t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			mb.add_child(t)
			var dd = J.DOLLS[int(m[0])]
			var cap := "%s · %s%s" % [dd.name, dd.traits[m[1]].name, "\n특수 기어" if m[1] == "Y" else ""]
			var l := UI.label(cap, 12, D.BRASS_HI if m[1] == "N" else D.MEM, D.SANS)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			mb.add_child(l)
			row.add_child(mb)
		story_box.add_child(row)
	if p.has("vchips"):
		var row2 := HBoxContainer.new()
		row2.add_theme_constant_override("separation", 10)
		for vc in p.vchips:
			var pc := PanelContainer.new()
			var tr: bool = vc[1] == "T"
			pc.add_theme_stylebox_override("panel", UI.flat(Color(0.04, 0.05, 0.07, 0.6), D.BRASS_HI if tr else D.MUTED, 14, 1, 6))
			pc.add_child(UI.label("%s · %s" % [vc[0], "진실" if tr else "소문"], 13, D.BRASS_HI if tr else Color("c3c9d6"), D.SANS))
			row2.add_child(pc)
		story_box.add_child(row2)
	var d := 0
	for line in str(p.t).split("\n"):
		if line.strip_edges() == "":
			var sp := Control.new(); sp.custom_minimum_size = Vector2(0, 8); story_box.add_child(sp)
			continue
		var rt := RichTextLabel.new()
		rt.bbcode_enabled = true
		rt.fit_content = true
		rt.scroll_active = false
		rt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rt.custom_minimum_size = Vector2(860, 0)
		rt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rt.add_theme_font_size_override("normal_font_size", 22)
		var q := line.begins_with("“")
		rt.add_theme_color_override("default_color", Color("f6dca8") if q else Color("f3ecdd"))
		rt.add_theme_constant_override("line_separation", 8)
		rt.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
		rt.add_theme_constant_override("shadow_offset_y", 2)
		var bb := line.replace("[[", "[bgcolor=#e9e1d130][color=#00000000]").replace("]]", "[/color][/bgcolor]")
		rt.text = bb
		rt.modulate.a = 0
		story_box.add_child(rt)
		var tw := rt.create_tween()
		tw.tween_interval(0.15 + d * 0.42)
		tw.tween_property(rt, "modulate:a", 1.0, 0.7)
		d += 1
	for c in story_dots.get_children(): c.queue_free()
	for k in pages.size():
		var dot := ColorRect.new()
		dot.custom_minimum_size = Vector2(18 if k == pi else 6, 4)
		dot.color = D.BRASS_HI if k == pi else (D.BRASS if k < pi else Color(1, 1, 1, 0.25))
		story_dots.add_child(dot)
	story_next.text = (p.get("last", "계속") if pi == pages.size() - 1 else "다음") + "  ›"
	story_next.reset_size()
	story_next.position = Vector2(W - 48 - story_next.size.x, H - 66)
	await get_tree().process_frame
	story_box.reset_size()
	story_box.position = Vector2(110, H - 82 - story_box.size.y)
	story_next.grab_focus()

func story_advance() -> void:
	if not story_root.visible: return
	Sfx.tick(true)
	if pi < pages.size() - 1:
		pi += 1
		_show_page()
	else:
		story_root.visible = false
		Sfx.muffle(false)
		var d := story_done
		story_done = Callable()
		if d.is_valid(): d.call()

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if story_root.visible and e.keycode in [KEY_RIGHT, KEY_SPACE, KEY_ENTER]:
			story_advance()
			get_viewport().set_input_as_handled()
		elif e.keycode == KEY_ESCAPE:
			if clue_ov.visible: clue_ov.visible = false
			elif brd.visible: brd.visible = false
			elif puz.visible: close_puzzle()
			elif dlg.visible: hide_dialog()

# ================================================================ ================= 정비사 루트
const STIMG := ["assets/street_0.webp", "assets/street_1.webp", "assets/street_2.webp"]
const LOCN := [["정비소 앞 골목", "첫 번째 인형 · 우체부 브리오"], ["가로등 거리", "두 번째 인형 · 점등원 루멘"], ["시계탑 광장", "세 번째 인형 · 관리인 크로노"]]
const DOLLPOS := [[640, 625], [330, 625], [842, 600]]

func start_mech() -> void:
	story(J.PROLOGUE.duplicate(true), func(): enter_mech_stage(); save_game(), {"tag": "프롤로그 · 정비사"})

func enter_mech_stage() -> void:
	stage.visible = true
	hud.visible = true
	btn_clues.visible = false
	S.room = -1
	build_street()

func unlocked() -> int:
	var n := 0
	for f in S.fixed: if f != null: n += 1
	return min(3, n + 1)

func progress() -> int:
	var n := 0
	for f in S.fixed: if f != null: n += 1
	return n

func build_street() -> void:
	clear_scene()
	var st: int = S.station
	var p := progress()
	var g := []
	var lamps: Array = J.LAMPS[st]
	var lit := false
	if st == 0: lit = p >= 2
	else: lit = S.fixed[1] != null
	if lit:
		for i in lamps.size():
			var L = lamps[i]
			var kk := 1.0
			if st == 0: kk = 1.0 if i == 0 else 0.55
			elif st == 1: kk = 1.0 if i < 2 else 0.6
			else: kk = 0.9
			g.append([L[0], L[1], 70 * kk * 1.4, 0.95, "flick"])
			g.append([L[0], L[2], 120 * kk, 0.35, ""])
	if st == 0 and S.fixed[0] != null:
		g.append([1045, 420, 150, 0.5, "slow"])
	if st == 2 and S.fixed[2] != null:
		g.append([601, 432, 110, 0.7, "pulse"])
		g.append([601, 530, 130, 0.35, ""])
	art.show_art(STIMG[st], 600, 337.5, 1.0, g, 0.75)
	art.mem = ""
	art.dim = 0.0
	warm.color.a = p * 0.05
	var dp = DOLLPOS[st]
	add_doll(st, dp[0], dp[1], S.fixed[st] != null)
	var spots := [
		[["letters", 330, 560, 44, "흩어진 편지"], ["shop", 262, 393, 50, "정비소 문"], ["gate", 1040, 410, 80, "철문"]],
		[["log", 82, 342, 40, "벽보"], ["lantern", 730, 565, 40, "바닥의 랜턴"]],
		[["spring", 334, 502, 60, "태엽 조각"], ["door", 601, 420, 60, "시계탑 문"]]]
	for s in spots[st]:
		var h := add_hot(Hotspot.circle(s[0], s[1], s[2], s[3], s[4]), on_hot)
		h.seen = S.seen.has(s[0])
	var dh := doll_hot(st, dp[0], dp[1], J.DOLLS[st].role, on_hot)
	dh.seen = S.fixed[st] != null
	set_loc(LOCN[st][0], LOCN[st][1])
	var lt: String = ("← " + LOCN[st - 1][0]) if st > 0 else ""
	var rt: String = (LOCN[st + 1][0] + " →") if st < 2 and unlocked() > st + 1 else ""
	set_nav(lt, func(): go(S.station - 1), rt, func(): go(S.station + 1))
	_mech_prog()

func _mech_prog() -> void:
	for c in hud_prog.get_children(): c.queue_free()
	for i in 3:
		var t = S.fixed[i]
		if t != null:
			hud_prog.add_child(prog_dot("", Color(0, 0, 0, 0.4), "%s: %s" % [J.DOLLS[i].name, J.DOLLS[i].traits[t].name], "assets/medal_%d.webp" % (i * 2 + (0 if t == "Y" else 1))))
		else:
			hud_prog.add_child(prog_dot(str(i + 1), Color(0, 0, 0, 0.0), "%s: 아직 멈춤" % J.DOLLS[i].name))

func go(st: int) -> void:
	if st < 0 or st > 2 or st >= unlocked(): return
	S.station = st
	hide_dialog()
	Sfx.tick(true)
	build_street()
	save_game()
	if st > 0 and not S.seen.has("arrive%d" % st):
		S.seen["arrive%d" % st] = 1
		var msg: String = ["골목 끝 철문 너머, 꺼진 가로등이 줄지어 선 거리가 나타났다.", "가로등 불빛을 따라 걷자, 멈춘 시계탑이 눈앞을 가로막았다."][st - 1]
		get_tree().create_timer(0.8).timeout.connect(func(): if not dlg.visible: say("", msg))

func on_hot(id: String) -> void:
	Sfx.tick(true)
	S.seen[id] = 1
	for h in hots.get_children():
		if h is Hotspot and h.id == id and not id.begins_with("doll"): h.seen = true
	match id:
		"shop": say("정비소", "당신이 눈을 뜬 곳이다. 작업대 위에는 아직 온기가 남아 있다.\n문틈에 누렇게 바랜 신문 한 장이 끼어 있다. 1면: ‘이 도시는 정비사를 찾습니다.’ 누가 밀어 넣고 간 걸까.\n벽에는 수백 개의 공구가 가지런히 걸려 있다. 누군가 오래 비워 둔 자리를, 누군가 오래 지켜 온 것 같다.")
		"letters": say("흩어진 편지", "바닥에 편지 여러 통이 흩어져 있다. 봉투마다 ‘자정 배달’이라고 적혀 있다.\n하지만 자정은 오지 않았다.")
		"gate":
			if S.fixed[0] != null: go(1)
			else: say("철문", "굳게 닫힌 철문. 자물쇠 구멍이 편지 봉투 모양이다.\n우체부라면 열 수 있을지도 모른다.")
		"log": say("벽보 · 점등 일지", "마지막 장에 이렇게 적혀 있다.\n‘점등 순서: 언제나 시계탑에서 바깥으로. 소등은 그 반대.’\n그 아래 서툰 글씨로: ‘그런데 오늘은 탑에서부터 꺼진다. 왜?’")
		"lantern": say("바닥의 랜턴", "유리가 깨지지 않게 조심스럽게 내려놓은 듯하다. 떨어뜨린 게 아니라, 누군가 내려놓았다.")
		"spring": say("태엽 조각", "대태엽과 같은 강철로 만든 조각이다. 끝에 줄로 깎다 만 자국이 남아 있다.\n누군가 새 태엽을 깎아 보려다 끝내 포기한 것 같다.")
		"door":
			if S.fixed[2] != null: finale()
			else: say("시계탑 문", "굳게 잠겨 있다. 커다란 열쇠 구멍. 문 앞의 관리인이 품에 안은 열쇠가 꼭 맞을 것 같다.")
		_:
			var i := int(id.replace("doll", ""))
			var dd = J.DOLLS[i]
			if S.fixed[i] != null:
				say("%s · %s · %s" % [dd.name, dd.role, dd.traits[S.fixed[i]].name], dd.traits[S.fixed[i]].line, [], i)
			else:
				say("멈춘 인형 · " + dd.role, dd.intro, [{"label": "기억에 접속하기", "fn": func(): hide_dialog(); dive(i)}, {"label": "그만두기", "ghost": true, "fn": hide_dialog}], i)
	save_game()

func dive(i: int) -> void:
	if not S.dived[i]:
		S.dived[i] = true
		var ps := []
		var mb: Array = J.DOLLS[i].memB
		for k in mb.size(): ps.append({"art": "mem%d" % i, "v": "B", "k": k, "t": mb[k]})
		story(ps, func(): enter_room(i), {"tag": "%s의 기억 · 왜곡됨" % J.DOLLS[i].name})
	else:
		enter_room(i)

const ROOMIMG := ["assets/room_post.webp", "assets/room_lamp.webp", "assets/room_tower.webp"]

func enter_room(i: int) -> void:
	S.room = i
	hide_dialog()
	clear_scene()
	art.show_art(ROOMIMG[i], 600, 337.5, 1.0, [[1040, 455, 130, 0.6, "pulse"]], 0.7)
	art.mem = "A"
	add_doll(i, 1040, 640, true, 400, 0.4)
	var core := TextureRect.new()
	core.texture = D.tex("assets/gear_core.webp")
	core.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var cs := 150.0 if i == 2 else (80.0 if i == 0 else 110.0)
	core.size = Vector2(cs, cs)
	core.position = Vector2(1040 - cs / 2, 455 - cs / 2)
	core.pivot_offset = Vector2(cs, cs) / 2
	core.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dolls.add_child(core)
	var tw := core.create_tween().set_loops()
	tw.tween_property(core, "rotation", TAU, 14.0).from(0.0)
	var cl := UI.label("감정 코어 · 회로 열기", 15, Color("ffd7c8"), D.SANS)
	cl.position = Vector2(940, 455 + cs / 2 + 18)
	cl.size = Vector2(200, 20)
	cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dolls.add_child(cl)
	var rh: Dictionary = J.ROOMHOT[i]
	for id in rh.keys():
		var h = rh[id]
		var hs := add_hot(Hotspot.circle(id, h.x, h.y, h.r, h.t, D.MEM), func(x): on_room_hot(i, x))
		hs.seen = S.seen.has("r%d%s" % [i, id])
	set_loc("%s의 기억" % J.DOLLS[i].name, "%s · 흩어진 기어를 찾아 감정 코어의 회로를 이어라" % J.DOLLS[i].room)
	set_nav("← 거리로 돌아가기", leave_room, "", Callable())
	if not S.seen.has("roomintro%d" % i):
		S.seen["roomintro%d" % i] = 1
		say("기억의 방", "%s의 기억 속, %s. 공간이 조금씩 일그러져 있다.\n방 안 곳곳에 회로에 쓸 기어가 흩어져 있다. 반짝이는 곳을 조사하고, 감정 코어를 눌러 회로를 열자." % [J.DOLLS[i].name, J.DOLLS[i].room])

func leave_room() -> void:
	S.room = -1
	hide_dialog()
	build_street()

func on_room_hot(i: int, id: String) -> void:
	Sfx.tick(true)
	S.seen["r%d%s" % [i, id]] = 1
	for h in hots.get_children():
		if h is Hotspot and h.id == id: h.seen = true
	if id == "core":
		hide_dialog()
		open_puzzle(i)
		return
	var tx: Array = J.ROOMTXT[i][id]
	var pz: Dictionary = J.PUZZLES[i]
	var k := -1
	for j in pz.inv.size():
		if pz.inv[j].from == id: k = j
	if k >= 0:
		if S.got[i].has(k):
			say(J.ROOMHOT[i][id].t, "이미 챙긴 기어가 있던 자리다.")
			return
		S.got[i].append(k)
		Sfx.chime()
		var g: Dictionary = pz.inv[k]
		var extra := ""
		if g.has("kind"): extra = "\n\n" + J.RULES_EXTRA[g.kind]
		elif g.size == "C": extra = "\n\n" + J.RULES_EXTRA.C
		say("%s를 얻었다" % tx[1], tx[0] + extra)
	else:
		say(J.ROOMHOT[i][id].t, tx[0])
	save_game()

# ---------------------------------------------------------------- 기어 퍼즐 화면
class GearChip extends Button:
	var k := -1
	var gear: Dictionary = {}
	var usable := false
	func _get_drag_data(_at: Vector2) -> Variant:
		if not usable: return null
		var pv := TextureRect.new()
		pv.texture = icon
		pv.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pv.size = Vector2(64, 64)
		pv.position = -pv.size / 2
		var c := Control.new()
		c.add_child(pv)
		set_drag_preview(c)
		return {"gear_k": k}

func _build_puzzle() -> void:
	puz = UI.full(Control.new())
	puz.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(puz)
	var bg := TextureRect.new()
	bg.texture = UI.radial(Color("221a33"), Color("08060c"), 256, 0.0)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.size = Vector2(W * 1.4, H * 1.6)
	bg.position = Vector2(-W * 0.3, -H * 0.4)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	puz.add_child(bg)
	var bp := PanelContainer.new()
	bp.add_theme_stylebox_override("panel", UI.sbtex("res://ui/board.png", Vector4(70, 70, 70, 70), Vector4(44, 44, 44, 44)))
	bp.position = Vector2(20, 20)
	bp.size = Vector2(700, 635)
	puz.add_child(bp)
	gboard = GearBoard.new()
	gboard.custom_minimum_size = Vector2(600, 540)
	gboard.peg_pressed.connect(func(pid):
		if sel >= 0: place_at(pid, sel)
		else: pz_set_status("bad", "먼저 오른쪽에서 기어를 고르세요. 끌어다 놓아도 돼요."))
	gboard.placed_pressed.connect(func(pid):
		S.place[cur].erase(pid); Sfx.tick(true); _pz_refresh())
	gboard.dropped.connect(func(pid, k):
		if pid == "": pz_set_status("bad", "빈 자리(금색 핀) 위에 놓아 주세요.")
		else: place_at(pid, k))
	bp.add_child(gboard)
	var side := VBoxContainer.new()
	side.position = Vector2(740, 24)
	side.size = Vector2(440, 630)
	side.add_theme_constant_override("separation", 10)
	puz.add_child(side)
	var hd := HBoxContainer.new()
	hd.add_theme_constant_override("separation", 12)
	side.add_child(hd)
	pz_face = TextureRect.new()
	pz_face.custom_minimum_size = Vector2(56, 56)
	pz_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pz_face.material = circle_mat
	hd.add_child(pz_face)
	var tv := VBoxContainer.new()
	hd.add_child(tv)
	pz_title = UI.label("", 22, D.BRASS_HI, D.SERIF_B)
	tv.add_child(pz_title)
	pz_sub = UI.label("", 12, D.MUTED, D.SANS)
	tv.add_child(pz_sub)
	var sc := PanelContainer.new()
	sc.theme_type_variation = "Card"
	sc.custom_minimum_size = Vector2(440, 96)
	side.add_child(sc)
	pz_status = RichTextLabel.new()
	pz_status.bbcode_enabled = true
	pz_status.fit_content = true
	pz_status.add_theme_font_size_override("normal_font_size", 14)
	pz_status.add_theme_font_size_override("bold_font_size", 14)
	sc.add_child(pz_status)
	side.add_child(UI.label("기어 상자 · 누르고 핀을 누르거나, 끌어다 놓으세요", 12, D.BRASS, D.SANS))
	pz_tray = GridContainer.new()
	pz_tray.columns = 2
	pz_tray.add_theme_constant_override("h_separation", 8)
	pz_tray.add_theme_constant_override("v_separation", 8)
	side.add_child(pz_tray)
	pz_hint = UI.label("", 13, Color("f6dca8"), D.SERIF, true)
	pz_hint.custom_minimum_size = Vector2(440, 0)
	side.add_child(pz_hint)
	var acts := HBoxContainer.new()
	acts.add_theme_constant_override("separation", 8)
	side.add_child(acts)
	pz_wake = UI.button("회로 가동 · 인형 깨우기", wake)
	acts.add_child(pz_wake)
	acts.add_child(UI.button("힌트", func(): S.hint[cur] = min(3, S.hint[cur] + 1); _pz_hint(); _pz_refresh(), "Ghost"))
	acts.add_child(UI.button("초기화", func(): S.place[cur] = {}; sel = -1; Sfx.clunk(); _pz_refresh(), "Ghost"))
	acts.add_child(UI.button("닫기", close_puzzle, "Ghost"))
	puz.visible = false

func open_puzzle(i: int) -> void:
	cur = i
	sel = -1
	var pz: Dictionary = J.PUZZLES[i]
	pz_title.text = pz.name
	pz_face.texture = D.tex(J.FACE[i])
	pz_sub.text = "%s · %s · 회로 %d / 3" % [J.DOLLS[i].role, J.DOLLS[i].room, i + 1]
	_pz_hint()
	puz.visible = true
	_pz_refresh()

func close_puzzle() -> void:
	puz.visible = false
	cur = -1
	save_game()

func _pz_hint() -> void:
	var lv: int = S.hint[cur]
	pz_hint.visible = lv > 0
	if lv > 0:
		var pz: Dictionary = J.PUZZLES[cur]
		pz_hint.text = "힌트 %d/3 · %s" % [lv, pz.hints[lv - 1] if lv < 3 else "두 가지 해법을 판 위에 점선으로 표시했어요. 보라색은 특수 기어 해법, 회색은 다른 해법이에요."]

func avail(i: int, k: int) -> bool:
	return J.PUZZLES[i].inv[k].from == "box" or S.got[i].has(k)

func placed_k(i: int) -> Array:
	var a := []
	for pid in S.place[i].keys(): a.append(int(S.place[i][pid].k))
	return a

func place_at(peg_id: String, k: int) -> void:
	var pz: Dictionary = J.PUZZLES[cur]
	var g: Dictionary = pz.inv[k]
	if not avail(cur, k): pz_set_status("bad", "아직 찾지 못한 기어예요."); return
	if S.place[cur].has(peg_id): pz_set_status("bad", "이미 기어가 있는 자리예요."); return
	if placed_k(cur).has(k): pz_set_status("bad", "이미 끼운 기어예요."); return
	var gg := {"size": g.size}
	if g.has("kind"): gg.kind = g.kind
	if GearEngine.collides(pz, S.place[cur], peg_id, gg):
		Sfx.clunk()
		pz_set_status("bad", "%s가 옆 기어와 부딪혀서 들어가지 않아요. 다른 크기를 써 보세요." % GearEngine.gname(gg))
		return
	gg.k = k
	S.place[cur][peg_id] = gg
	sel = -1
	Sfx.ratchet()
	_pz_refresh()
	save_game()

func pz_set_status(kind: String, msg: String) -> void:
	var col := "#e9e1d1"
	if kind == "bad": col = "#ffb39a"
	elif kind == "ok": col = "#8fd19e"
	pz_status.text = "[color=%s]●[/color]  %s" % [col, msg]

func _pz_refresh() -> void:
	var i := cur
	var pz: Dictionary = J.PUZZLES[i]
	var r := GearEngine.evaluate(pz, S.place[i])
	last_eval = r
	gboard.setup(pz, S.place[i], r, S.hint[i])
	# 기어 상자
	for c in pz_tray.get_children(): c.queue_free()
	var used := placed_k(i)
	for k in pz.inv.size():
		var g: Dictionary = pz.inv[k]
		var ok := avail(i, k)
		var b := GearChip.new()
		b.k = k
		b.gear = g
		b.usable = ok and not used.has(k)
		b.theme_type_variation = "Tile"
		b.custom_minimum_size = Vector2(216, 58)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 44)
		var nm: String = g.kind if g.has("kind") else str(g.size).to_lower()
		b.icon = D.tex("assets/gear_%s.webp" % nm)
		var gn := GearEngine.gname(g)
		b.text = ("%s\n%s" % [gn, GearEngine.GDESC[g.kind] if g.has("kind") else GearEngine.GDESC[g.size]]) if ok else "???\n방에서 찾아야 해요"
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		if used.has(k):
			b.disabled = true
		elif not ok:
			b.modulate = Color(0.6, 0.6, 0.65, 0.7)
		if sel == k:
			b.add_theme_stylebox_override("normal", UI.flat(Color(0.95, 0.79, 0.51, 0.25), D.BRASS_HI, 8, 2, 8))
		var kk: int = k
		b.pressed.connect(func():
			Sfx.tick(true)
			if not avail(cur, kk): pz_set_status("bad", "아직 찾지 못한 기어예요. 회로를 닫고 %s을 더 조사해 보세요." % J.DOLLS[cur].room); return
			sel = -1 if sel == kk else kk
			_pz_refresh()
			if sel >= 0: pz_set_status("", "놓을 자리(금색 핀)를 누르세요."))
		pz_tray.add_child(b)
	# 상태
	var rpm := int(round(r.rpm))
	var win := "적정 %d–%drpm" % [int(pz.win[0]), int(pz.win[1])]
	pz_wake.disabled = true
	match r.state:
		"short": Sfx.clunk(); pz_set_status("bad", "⚡ 합선! 전류가 흐르는 자리에 일반 기어를 끼웠어요. 회로 전체가 멈췄어요.")
		"loop": Sfx.clunk(); pz_set_status("bad", "기어들이 고리처럼 서로를 붙잡아 꼼짝도 하지 않아요.")
		"none": pz_set_status("", "아직 감정 코어까지 동력이 닿지 않아요. 주동력 기어에서부터 이어 보세요.")
		"dir": pz_set_status("bad", "감정 코어가 반대 방향으로 돌고 있어요 (%drpm). 방향을 뒤집을 방법을 찾아보세요." % rpm)
		"fast": pz_set_status("bad", "과부하! 감정 코어가 너무 빨라요: [b]%drpm[/b] (%s). 속도를 줄여야 해요." % [rpm, win])
		"slow": pz_set_status("bad", "동력 부족. 감정 코어가 너무 느려요: [b]%drpm[/b] (%s)." % [rpm, win])
		_:
			var t := "Y" if r.uses.has(pz.special) else "N"
			var tr = J.DOLLS[i].traits[t]
			var missing := false
			for kx in pz.inv.size():
				var gx = pz.inv[kx]
				if gx.from != "box" and not gx.has("kind") and not S.got[i].has(kx): missing = true
			var msg := "회로 완성! 감정 코어 [b]%drpm[/b]. 이 회로로 고치면 %s [color=#f1c983][b]%s[/b][/color] 성향이 돼요.\n" % [rpm, D.josa(J.DOLLS[i].name, "은", "는"), tr.name]
			if t == "Y":
				msg += "[color=#ffb39a]%s가 감정을 억지로 붙잡고 있어요. 돌아가긴 하지만 온전한 회로는 아니에요.[/color]" % GearEngine.GNAME[pz.special]
				if missing: msg += " (방에 아직 찾지 못한 기어가 있어요.)"
			else:
				msg += "[color=#8fd19e]특수 기어 없이 이어진 온전한 회로예요.[/color]"
			pz_set_status("ok", msg)
			pz_wake.disabled = false

func wake() -> void:
	if last_eval.is_empty() or not last_eval.ok: return
	var i := cur
	var pz: Dictionary = J.PUZZLES[i]
	var t := "Y" if last_eval.uses.has(pz.special) else "N"
	Sfx.chime()
	S.fixed[i] = t
	puz.visible = false
	cur = -1
	S.room = -1
	save_game()
	play_memory(i, t)

func play_memory(i: int, t: String) -> void:
	var dd = J.DOLLS[i]
	var tr = dd.traits[t]
	var ps := []
	for k in dd.memA.size(): ps.append({"art": "mem%d" % i, "v": "A", "k": k, "t": dd.memA[k]})
	ps.append({"art": "mem%d" % i, "v": "A", "k": 2, "t": tr.mem})
	story(ps, func():
		build_street()
		Sfx.bell()
		var nxt := ("\n\n(%s)" % ["골목 끝 철문이 열렸다.", "거리의 가로등이 켜졌다. 시계탑 광장으로 가는 길이 밝아졌다."][i]) if i < 2 else "\n\n(시계탑 문이 열렸다.)"
		say("%s · %s · %s" % [dd.name, dd.role, tr.name], tr.line + nxt, [{"label": "확인", "fn": func():
			hide_dialog()
			if i < 2: go(i + 1)}], i)
		save_game(), {"tag": "%s의 기억 · 복원됨 · %s" % [dd.name, tr.name]})

func finale() -> void:
	hide_dialog()
	var open: bool = S.fixed[2] == "N"
	var b = S.fixed[0]
	var l = S.fixed[1]
	var good: bool = S.fixed[0] == "N" and S.fixed[1] == "N" and S.fixed[2] == "N"
	var pg := [{"art": "tower", "t": "시계탑 안. 거대한 대태엽이 벽 한가운데 감겨 있다.\n그 한복판을 가로지르는 깊은 금."}]
	if open: pg.append({"art": "tower", "k": 1, "t": "크로노가 떨리는 목소리로 말했다.\n“이 태엽이 끊어지면 도시의 모든 인형이 한꺼번에 부서지네. 그게 무서워서 멈췄어.\n나 혼자서는… 새 태엽을 깎을 수 없었네.”"})
	else: pg.append({"art": "tower", "k": 1, "t": "크로노가 담담하게 말했다.\n“이 태엽이 끊어지면 도시의 모든 인형이 부서지네. 그래서 멈췄지.\n자네가 할 일은 새 태엽을 깎는 것뿐일세.”"})
	pg.append({"art": "reveal", "t": "그때 당신의 가슴에서 째깍, 소리가 났다.\n“그 작은 태엽은 대태엽과 이어져 있지 않네. 도시가 멈춰도, 자네만은 깨어날 수 있도록.”\n\n이 멈춘 도시에서 당신 혼자 눈을 뜬 이유였다."})
	if good:
		pg.append({"art": "endA", "t": "당신은 크로노의 손을 잡았다.\n문 밖에는 브리오와 루멘이 기다리고 있었다. 이번에는 아무도 혼자가 아니었다."})
		pg.append({"art": "endA", "k": 1, "t": "새 태엽을 깎는 데 일곱 밤이 걸렸다.\n브리오는 부품 목록을 몇 번이고 다시 확인했고,\n루멘은 탑 꼭대기까지 등불을 이어 켜 밤새 작업대를 밝혔다."})
		pg.append({"art": "endA", "k": 2, "t": "여덟째 날 아침, 시계탑의 종이 열두 번을 끝까지 울렸다.\n태엽 도시 오르겔이 깨어났다.", "tag": "엔딩 1 · 다시 감기는 아침", "last": "마치기"})
	else:
		if open: pg.append({"art": "endB", "t": "크로노는 손을 내밀었다.\n하지만 그 손을 함께 잡아 줄 이들이 모두 오지는 않았다."})
		else: pg.append({"art": "endB", "t": "크로노는 도움을 받지 않았다.\n“이건 관리인의 일이네. 자네들은 돌아가게.”"})
		var t2 := "새 태엽은 완성되었다. 그것을 감는 일은 크로노 혼자의 몫이 되었다.\n"
		t2 += ("브리오는 편지를 전한 뒤로 다시 탑을 찾지 않았다." if b == "Y" else "브리오는 매일 같은 시각에 탑 문을 두드렸다.") + "\n"
		t2 += "루멘은 거리의 등을 켰지만, 탑 쪽은 끝내 올려다보지 않았다." if l == "Y" else "루멘은 탑을 올려다보며 거리의 등을 하나씩 켰다."
		pg.append({"art": "endB", "k": 1, "t": t2})
		pg.append({"art": "endB", "k": 2, "t": "도시는 다시 움직인다.\n시계탑 꼭대기에는 매일 밤, 등불 하나가 늦게까지 켜져 있다.", "tag": "엔딩 2 · 혼자 감는 태엽", "last": "마치기"})
	Sfx.bell()
	story(pg, func(): end_card_mech(good), {"tag": "시계탑 안"})

func end_card_mech(good: bool) -> void:
	add_ending("mech_" + ("1" if good else "2"))
	var medals := []
	for i in 3: medals.append([i, S.fixed[i]])
	var t := ("다시 감기는 아침\n\n세 회로를 모두 특수 기어 없이, 온전하게 고쳤어요.\n특수 기어로 지름길을 택하면 다른 결말을 볼 수 있어요." if good else "혼자 감는 태엽\n\n특수 기어로 고친 회로는 돌아가긴 해도 온전하지 않아요.\n세 회로를 모두 특수 기어 없이 고치면 다른 결말을 볼 수 있어요.") + "\n신문 배달부로 플레이하면, 같은 밤의 다른 이야기를 볼 수 있어요."
	story([{"art": "endA" if good else "endB", "tag": "정비사 · 엔딩 %s / 2" % ("1" if good else "2"), "medals": medals, "t": t, "last": "처음으로"}], restart)

func restart() -> void:
	reset_state()
	job = ""
	clear_save()
	show_title()

# ================================================================ ================= 신문 배달부 루트
const ME := 4
const LUMEN_HOT := {"chart": [536, 262, 66, "점등 순서도"], "log": [285, 392, 50, "점등 일지"], "memo": [529, 458, 40, "상자 위 메모"], "letter": [720, 548, 36, "바닥의 편지"], "notice": [842, 612, 44, "바닥의 신문"], "pole": [1000, 420, 40, "장대 거치대"], "window": [966, 128, 38, "둥근 창"]}

func has_clue(c: String) -> bool: return P.clues.has(c)

func add_clue(c: String) -> String:
	if has_clue(c): return ""
	P.clues.append(c)
	Sfx.chime()
	btn_clues.text = "단서 수첩 %d" % P.clues.size()
	var tw := btn_clues.create_tween()
	for n in 3:
		tw.tween_property(btn_clues, "modulate", Color(1.6, 1.4, 1.0), 0.35)
		tw.tween_property(btn_clues, "modulate", Color.WHITE, 0.35)
	return "\n\n〔단서 수첩에 적었다 · %s〕" % J.CLUES[c].t

func pb_words() -> Dictionary:
	var s := {}
	for c in P.clues:
		for w in J.CLUES[c].w: s[w] = true
	return s

func unlock(id: String) -> void:
	if not P.open.has(id): P.open.append(id)

func say_me(text: String, acts: Array = []) -> void:
	say("배달부", text, acts, ME)

func start_paper() -> void:
	story(J.PB_PROLOGUE.duplicate(true), func():
		enter_pb_stage()
		say_me("지도에서 갈 곳을 고르자. 반짝이는 곳을 조사하면 단서 수첩에 적힌다.\n단서가 모이면 추리 보드에서 그날 밤을 문장으로 맞춰 볼 수 있다.")
		save_game(), {"tag": "프롤로그 · 신문 배달부"})

func enter_pb_stage() -> void:
	stage.visible = true
	hud.visible = true
	btn_clues.visible = true
	btn_clues.text = "단서 수첩 %d" % P.clues.size() if P.clues.size() > 0 else "단서 수첩"
	pb_enter(P.scene, true)

func board_ready() -> String:
	if P.scene == "post" and has_clue("article") and P.v[0] == null: return "b1"
	if P.scene == "lumen" and has_clue("logfix") and P.v[1] == null: return "b2"
	if P.scene == "plaza" and has_clue("chrono") and P.v[2] == null: return "front"
	return ""

func pb_hud() -> void:
	set_loc(J.PBSCN[P.scene].n, J.STEPTXT[int(P.step)])
	var b := board_ready()
	set_nav("← 지도" if P.scene != "map" else "", func(): pb_enter("map"), ("1면 쓰기 →" if b == "front" else "추리 보드 열기 →") if b != "" else "", func():
		var bb := board_ready()
		if bb != "": open_board(bb))
	for c in hud_prog.get_children(): c.queue_free()
	var names := ["브리오", "루멘", "1면"]
	for i in 3:
		var v = P.v[i]
		if v == "T": hud_prog.add_child(prog_dot("진", D.BRASS_HI, "%s: 진실" % names[i]))
		elif v == "R": hud_prog.add_child(prog_dot("소", Color("8a93a5"), "%s: 소문" % names[i]))
		else: hud_prog.add_child(prog_dot(str(i + 1), Color(0, 0, 0, 0), "%s: 아직" % names[i]))

func pb_enter(sc: String, quiet := false) -> void:
	P.scene = sc
	if not quiet: hide_dialog()
	Sfx.tick(true)
	clear_scene()
	var img: String = J.PBSCN[sc].img
	if sc == "map":
		art.show_art(img, 600, 337.5, 1.0, [], 0.45)
		art.mem = ""
		for pin in J.PINS:
			if not P.open.has(pin[0]): continue
			var goal: bool = J.GOAL[int(P.step)] == pin[0]
			_add_pin(pin, goal)
	else:
		var g := []
		if sc == "lumen": g = [[686, 104, 70, 0.55, "flick"], [140, 240, 90, 0.35, "flick"]]
		art.show_art(img, 600, 337.5, 1.0, g, 0.7)
		art.mem = ""
		if sc == "alley": add_doll(0, 640, 625, false)
		if sc == "lamp": add_doll(1, 330, 625, false)
		if sc == "plaza": add_doll(2, 842, 600, false)
		_pb_hots(sc)
	pb_hud()
	save_game()

func _add_pin(pin: Array, goal: bool) -> void:
	var id: String = "pin_" + pin[0]
	var x: float = pin[1]
	var y: float = pin[2]
	var n: String = pin[3]
	var w := n.length() * 15.0 + 28.0
	var lab := PanelContainer.new()
	lab.add_theme_stylebox_override("panel", UI.flat(Color(0.16, 0.11, 0.06, 0.88), Color(0, 0, 0, 0), 14, 0, 4))
	lab.position = Vector2(x - w / 2, y + 22)
	lab.custom_minimum_size = Vector2(w, 28)
	var l := UI.label(n, 15, Color("f6e2b8"), D.SANS)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lab.add_child(l)
	lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dolls.add_child(lab)
	var h := add_hot(Hotspot.circle(id, x, y, 48, n, Color("ffe3a3") if goal else Color("f1c983")), on_pb_hot)
	h.seen = P.seen.has("pin" + pin[0]) and not goal

func _pb_hots(sc: String) -> void:
	var L := []
	match sc:
		"print": L = [["press", 300, 385, 70, "인쇄소 창문"], ["stack", 180, 470, 50, "조간 더미"], ["board", 418, 385, 34, "벽의 광고"], ["cart", 548, 465, 52, "배달 수레"], ["tower", 750, 150, 40, "멀리 보이는 시계탑"]]
		"post": L = [["memo", 190, 486, 44, "책상 위 메모"], ["ledger", 420, 352, 54, "발송 장부"], ["news", 728, 590, 54, "바닥의 신문"], ["route", 1080, 250, 70, "벽의 지도"], ["shelf", 876, 250, 44, "우편 분류함"], ["cap", 782, 205, 32, "빨간 모자"]]
		"alley": L = [["shop", 262, 393, 50, "정비소 창문"], ["letters", 330, 560, 44, "흩어진 편지"], ["gate", 1040, 410, 80, "철문"]]
		"lumen":
			for id in LUMEN_HOT.keys():
				var v = LUMEN_HOT[id]
				L.append([id, v[0], v[1], v[2], v[3]])
		"lamp": L = [["log", 82, 342, 40, "벽보"], ["lantern", 730, 565, 40, "바닥의 랜턴"]]
		"plaza": L = [["book", 334, 502, 52, "떨어진 수첩"], ["door", 601, 420, 60, "시계탑 문"]]
	for s in L:
		var h := add_hot(Hotspot.circle(s[0], s[1], s[2], s[3], s[4]), on_pb_hot)
		h.seen = P.seen.has(sc + ":" + s[0])
	if sc == "alley": doll_hot(0, 640, 625, "멈춘 우체부 브리오", on_pb_hot)
	if sc == "lamp": doll_hot(1, 330, 625, "멈춘 점등원 루멘", on_pb_hot)
	if sc == "plaza": doll_hot(2, 842, 600, "멈춘 관리인 크로노", on_pb_hot)

func _clue_say(c: String, who := "", acts: Array = []) -> void:
	var add := add_clue(c)
	say(who if who != "" else J.CLUES[c].t, J.CLUES[c].d + add, acts)
	pb_hud()

func on_pb_hot(id: String) -> void:
	Sfx.tick(true)
	if id.begins_with("pin_"):
		var sc := id.substr(4)
		P.seen["pin" + sc] = 1
		pb_enter(sc)
		_pb_arrive(sc)
		return
	var sc: String = P.scene
	P.seen[sc + ":" + id] = 1
	for h in hots.get_children():
		if h is Hotspot and h.id == id: h.seen = true
	match sc:
		"print":
			match id:
				"press": say("인쇄소 창문", "창 너머 인쇄기가 아직 따뜻하다. 시계탑과 따로 돌아가는, 이 도시의 몇 안 되는 기계다.\n새벽마다 신문을 찍고, 자동 태엽감개로 배달부의 태엽까지 감아 준다. 그래서 이 멈춘 도시에서, 당신만 깨어 있다.")
				"board": say("벽의 광고", "빛바랜 광고 사이에 몇 주째 같은 종이가 붙어 있다.\n‘시계탑 정비사 모집. 1명.’ 아무도 떼어 가지 않았다.")
				"cart": say("배달 수레", "어젯밤 그대로, 바퀴에 밤이슬이 맺혀 있다.\n오늘은 수레 대신 가방을 멘다. 골목골목 걸어서 들여다봐야 하니까.")
				"tower": say("멀리 보이는 시계탑", "바늘은 11시 59분에 멈춰 있다.\n가로등이 켜진 거리 너머, 탑 아래 광장만 유독 어둡다.")
				"stack": say("조간 더미", "오늘 아침 조간. 1면: ‘점등원 루멘, 마지막 야간 근무 교대 거부?’\n물음표 하나에 기대어 쓴 기사다. 확인한 사람은 아무도 없다.")
		"post":
			match id:
				"memo": _clue_say("memo")
				"ledger": _clue_say("ledger")
				"route": _clue_say("route")
				"shelf": say("우편 분류함", "‘루멘’ 칸과 ‘정비소’ 칸만 비어 있다.\n두 통 모두 브리오가 직접 들고 나갔다.")
				"cap": say("빨간 모자", "벽에 걸린 빨간 예비 모자. 늘 쓰는 남색 제모는 보이지 않는다.\n브리오는 제복을 갖춰 입고 배달을 나갔다.")
				"news":
					if P.solved.has("frag"): _clue_say("article", "복원한 석간 기사")
					else: _clue_say("news", "", [{"label": "번진 본문 복원하기", "fn": func(): hide_dialog(); open_board("frag")}, {"label": "나중에", "ghost": true, "fn": hide_dialog}])
		"alley":
			match id:
				"doll0":
					if not has_clue("parcel"):
						say("멈춘 우체부 · 브리오", "브리오가 편지를 내민 자세로 멈춰 있다. 봉투에는 ‘받는 사람: 정비소’.\n어깨에 멘 가방 안에는 작은 소포. ‘받는 사람: 루멘 · 의뢰인: 크로노’.\n편지는 브리오가 마저 전할 몫이다. 소포는… 대신 전해 주자.", [{"label": "소포 받아 들기", "fn": take_parcel}, {"label": "그만두기", "ghost": true, "fn": hide_dialog}], 0)
					else:
						say("멈춘 우체부 · 브리오", "브리오는 여전히 정비소를 향해 편지를 내밀고 있다. 소포는 당신 가방 안에 있다.", [], 0)
				"shop": say("정비소 창문", "창문 너머, 작업대 위에 인형 하나가 누워 있다. 이 도시의 정비사다.\n아주 오래전부터 멈춰 있다고 들었다. 그런데 가슴께에서 아주 작게, 째깍 소리가 나는 것 같다.")
				"letters": say("흩어진 편지", "봉투마다 ‘자정 배달’. 브리오는 자정 전에 모두 돌릴 생각이었다.\n자정은 오지 않았다.")
				"gate": say("철문", "가로등 거리로 이어지는 철문. 굳게 잠겨 있다.\n지도를 보고 다른 길로 돌아가야 한다.")
		"lumen":
			match id:
				"chart": _clue_say("chart")
				"memo": _clue_say("lmemo")
				"letter": _clue_say("letter")
				"notice": _clue_say("notice")
				"pole": say("장대 거치대", "늘 쓰는 긴 점등 장대는 보이지 않고, 예비 지팡이만 기대어 있다.\n스카프도 걸어 둔 채였다. 루멘은 장대 하나만 들고 급히 나갔다.")
				"window": say("둥근 창", "창밖으로 밤안개 골목이 내려다보인다. 골목의 등은 아직 켜져 있다.\n멀리, 시계탑 쪽만 깜깜하다.")
				"log":
					if P.solved.has("time"): _clue_say("logfix")
					else: _clue_say("log", "", [{"label": "번진 시각 맞추기", "fn": func(): hide_dialog(); open_board("time")}, {"label": "나중에", "ghost": true, "fn": hide_dialog}])
		"lamp":
			match id:
				"doll1":
					var first := not has_clue("lumen")
					var add := add_clue("lumen")
					if first:
						unlock("plaza")
						P.step = 4
					say("멈춘 점등원 · 루멘", "루멘이 장대를 든 채 꺼진 가로등 아래 멈춰 있다. 몸은 시계탑 쪽을 향해 있다.\n주머니에서 쪽지가 삐져나와 있다: ‘태엽이 오면 탑 문 앞에서. — 크로노’" + add + ("\n\n(지도에 시계탑 광장이 열렸다.)" if first else ""), [], 1)
					pb_hud()
				"log": say("벽보 · 점등 일지 사본", "마지막 줄에 급하게 쓴 글씨.\n‘11시 58분. 탑에서 가까운 등부터 꺼진다. 크로노 씨…?’")
				"lantern": say("바닥의 랜턴", "떨어뜨린 게 아니라, 누군가 조심스럽게 내려놓았다.\n불씨는 아직 따뜻하다.")
		"plaza":
			match id:
				"book": _clue_say("book")
				"doll2":
					var add := add_clue("watch")
					say("멈춘 관리인 · 크로노", "커다란 열쇠를 품은 크로노가 탑 문 앞에서 멈춰 있다. 누군가를 기다리던 자세다.\n손에 든 회중시계는 11시 59분에 멈춰 있다. 당신 가방 속 소포가 째깍, 하고 울렸다." + add, [], 2)
					pb_hud()
				"door":
					if P.solved.has("dial"):
						if has_clue("chrono"): open_board("front")
						else: tower_story()
						return
					var add := add_clue("note")
					P.step = 5
					if not has_clue("watch"):
						say(J.CLUES.note.t, J.CLUES.note.d + add + "\n\n바늘을 멈춘 그 시각… 정확히 몇 시 몇 분이었을까? 문 앞의 크로노를 살펴보자.")
					else:
						say(J.CLUES.note.t, J.CLUES.note.d + add, [{"label": "자물쇠 돌리기", "fn": func(): hide_dialog(); open_board("dial")}, {"label": "나중에", "ghost": true, "fn": hide_dialog}])
					pb_hud()
	save_game()

func take_parcel() -> void:
	var add := add_clue("parcel")
	unlock("lumen")
	P.step = 2
	pb_enter("alley", true)
	say_me("소포를 가방에 넣었다. 받는 사람은 루멘.\n다음 배달지는 밤안개 골목 4번지, 루멘의 집이다." + add + "\n\n(지도에 밤안개 골목 4번지가 열렸다.)")

func _pb_arrive(sc: String) -> void:
	if P.seen.has("arr" + sc): return
	P.seen["arr" + sc] = 1
	var T := {"print": "인쇄소 앞. 가로등은 밤새 꺼지지 않고 켜져 있다.", "post": "우체국 2층, 브리오의 방. 문은 활짝 열려 있고 방은 비어 있다.\n브리오는 어디로 갔을까? 방 안을 조사해 보자.", "alley": "정비소 앞 골목. 꺼진 가로등 아래 누군가 서 있다.", "lumen": "밤안개 골목 4번지, 루멘의 다락방. 랜턴 몇 개가 아직 희미하게 타고 있다.", "lamp": "가로등 거리. 등은 모두 꺼져 있다.", "plaza": "시계탑 광장. 이곳만은 처음부터 어두웠다."}
	get_tree().create_timer(0.35).timeout.connect(func(): if P.scene == sc and not dlg.visible: say_me(T[sc]))

# ---------------------------------------------------------------- 추리 보드 · 복원 퍼즐 · 자물쇠
func _build_board() -> void:
	brd = UI.full(Control.new())
	brd.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(brd)
	var bg := TextureRect.new()
	bg.texture = UI.radial(Color("221c16"), Color("0b0a0c"), 256, 0.0)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.size = Vector2(W * 1.6, H * 1.8)
	bg.position = Vector2(-W * 0.5, -H * 0.6)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brd.add_child(bg)
	var hd := HBoxContainer.new()
	hd.position = Vector2(28, 16)
	hd.add_theme_constant_override("separation", 12)
	brd.add_child(hd)
	var face := TextureRect.new()
	face.texture = D.tex(J.FACE[ME])
	face.custom_minimum_size = Vector2(46, 46)
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.material = circle_mat
	hd.add_child(face)
	b_title = UI.label("", 22, D.BRASS_HI, D.SERIF_B)
	hd.add_child(b_title)
	b_sub = UI.label("", 13, D.MUTED, D.SANS)
	b_sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hd.add_child(b_sub)
	b_left = VBoxContainer.new()
	b_left.position = Vector2(28, 76)
	b_left.size = Vector2(760, 584)
	b_left.add_theme_constant_override("separation", 10)
	brd.add_child(b_left)
	b_paper_slot = VBoxContainer.new()
	b_left.add_child(b_paper_slot)
	var cc := PanelContainer.new()
	cc.theme_type_variation = "Card"
	cc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b_left.add_child(cc)
	var cv := VBoxContainer.new()
	cc.add_child(cv)
	cv.add_child(UI.label("단서 수첩 · 단어 태그를 누르면 빈칸에 들어가요", 12, D.BRASS, D.SANS))
	var scr := ScrollContainer.new()
	scr.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scr.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cv.add_child(scr)
	b_clue_list = VBoxContainer.new()
	b_clue_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_clue_list.add_theme_constant_override("separation", 8)
	scr.add_child(b_clue_list)
	var side := VBoxContainer.new()
	side.position = Vector2(808, 76)
	side.size = Vector2(364, 584)
	side.add_theme_constant_override("separation", 10)
	brd.add_child(side)
	b_rumor_card = PanelContainer.new()
	b_rumor_card.theme_type_variation = "Card"
	side.add_child(b_rumor_card)
	var rv := VBoxContainer.new()
	b_rumor_card.add_child(rv)
	rv.add_child(UI.label("헤드라인대로 쓰기", 12, D.BRASS, D.SANS))
	rv.add_child(UI.label("조사 없이, 지금 떠도는 이야기 그대로", 11, D.MUTED, D.SANS))
	b_rumor_txt = UI.label("", 15, Color("e9d9bf"), D.SERIF, true)
	b_rumor_txt.custom_minimum_size = Vector2(320, 0)
	rv.add_child(b_rumor_txt)
	b_rumor_btn = UI.button("소문대로 쓰기", _rumor, "Ghost")
	b_rumor_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	rv.add_child(b_rumor_btn)
	b_tray_card = PanelContainer.new()
	b_tray_card.theme_type_variation = "Card"
	side.add_child(b_tray_card)
	var tv := VBoxContainer.new()
	b_tray_card.add_child(tv)
	b_tray_h = UI.label("", 12, D.BRASS, D.SANS)
	tv.add_child(b_tray_h)
	b_tray = HFlowContainer.new()
	b_tray.add_theme_constant_override("h_separation", 6)
	b_tray.add_theme_constant_override("v_separation", 6)
	b_tray.custom_minimum_size = Vector2(320, 0)
	tv.add_child(b_tray)
	b_tray_note = UI.label("", 12, Color("e8b48a"), D.SANS, true)
	b_tray_note.custom_minimum_size = Vector2(320, 0)
	tv.add_child(b_tray_note)
	var sc := PanelContainer.new()
	sc.theme_type_variation = "Card"
	side.add_child(sc)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 8)
	sc.add_child(sv)
	b_status = RichTextLabel.new()
	b_status.bbcode_enabled = true
	b_status.fit_content = true
	b_status.custom_minimum_size = Vector2(320, 0)
	b_status.add_theme_font_size_override("normal_font_size", 14)
	sv.add_child(b_status)
	b_hint = UI.label("", 13, Color("f6dca8"), D.SERIF, true)
	b_hint.custom_minimum_size = Vector2(320, 0)
	sv.add_child(b_hint)
	var acts := HFlowContainer.new()
	acts.add_theme_constant_override("h_separation", 6)
	acts.add_theme_constant_override("v_separation", 6)
	sv.add_child(acts)
	b_ok = UI.button("확정", _board_check)
	acts.add_child(b_ok)
	acts.add_child(UI.button("힌트", _board_hint, "Ghost"))
	b_clear = UI.button("모두 빼기", func(): PZB.fill = PZB.fill.map(func(_x): return ""); PZB.sel = -1; _board_draw(), "Ghost")
	acts.add_child(b_clear)
	acts.add_child(UI.button("닫기", func(): brd.visible = false; PZB = {}, "Ghost"))
	brd.visible = false

func slots_of(B: Dictionary) -> Array:
	var a := []
	for x in B.tpl:
		if x is Dictionary and x.has("a"): a.append(x)
	return a

func avail_w(B: Dictionary) -> Array:
	var out := []
	if B.get("fixed", false):
		var need: Dictionary = B.get("need", {})
		for w in B.tray:
			if not need.has(w) or has_clue(need[w]): out.append(w)
	else:
		var have := pb_words()
		for w in B.tray:
			if have.has(w): out.append(w)
	return out

func open_board(id: String) -> void:
	var B: Dictionary = J.BOARDS[id]
	var fill := []
	if B.kind == "slot":
		for x in slots_of(B): fill.append("")
	PZB = {"id": id, "B": B, "fill": fill, "sel": -1, "rum": 0, "h": 12, "m": 0}
	b_title.text = B.title
	b_sub.text = B.sub
	b_rumor_card.visible = B.has("rumor")
	if B.has("rumor"):
		b_rumor_txt.text = "“%s”" % B.rumor
		b_rumor_btn.text = "소문대로 쓰기"
	b_tray_card.visible = B.kind == "slot"
	b_clear.visible = B.kind == "slot"
	_board_hint_show()
	brd.visible = true
	hide_dialog()
	_board_draw()
	var miss := 0
	if B.kind == "slot":
		var av := avail_w(B)
		for x in slots_of(B):
			if not av.has(x.a): miss += 1
	if miss > 0:
		if B.get("fixed", false):
			var what := "단서가" if id == "time" else "조각이"
			var hint := "점등 순서를 알려 줄 단서를" if id == "time" else "활자 조각을 가려낼 단서를"
			b_set_status("bad", "아직 찾지 못한 %s 있다. 이대로는 빈칸 %d개를 채울 수 없다.\n[color=#e8b48a]%s 방 안에서 더 찾아보자.[/color]" % [what, miss, hint])
		else:
			b_set_status("bad", "아직 모르는 사실이 있다. 빈칸 %d개에 맞는 단어가 수첩에 없다.\n[color=#e8b48a]더 조사하거나, 헤드라인대로 쓸 수도 있다.[/color]" % miss)
	elif B.kind == "dial":
		b_set_status("", "시침과 분침을 돌려 시각을 맞추세요.")
	else:
		b_set_status("", "단어를 누르면 빈칸에 들어갑니다. 빈칸을 누르면 뺄 수 있어요.")

func b_set_status(kind: String, msg: String) -> void:
	var col := "#e9e1d1"
	if kind == "bad": col = "#ffb39a"
	elif kind == "ok": col = "#8fd19e"
	b_status.text = "[color=%s]●[/color]  %s" % [col, msg]

func _board_hint_show() -> void:
	var lv: int = int(P.hint.get(PZB.id, 0))
	b_hint.visible = lv > 0
	var hs: Array = PZB.B.hints
	var t := ""
	for k in lv: t += "%d. %s\n" % [k + 1, hs[k]]
	b_hint.text = t.strip_edges()

func _board_hint() -> void:
	if PZB.is_empty(): return
	var lv: int = min(int(P.hint.get(PZB.id, 0)) + 1, PZB.B.hints.size())
	P.hint[PZB.id] = lv
	_board_hint_show()

func _paper_style(news: bool) -> StyleBoxFlat:
	var sb := UI.flat(Color("efe4cf") if news else Color("ece3cf"), Color(0, 0, 0, 0), 3, 0, 26)
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 14
	if not news:
		sb.border_width_left = 6
		sb.border_color = Color(0.64, 0.19, 0.16, 0.35)
	return sb

func _slot_btn(i: int, x: Dictionary, big: bool) -> Button:
	var v: String = PZB.fill[i]
	var b := Button.new()
	b.text = v if v != "" else str(x.get("ph", "　　　　"))
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", D.SERIF_B if v != "" else D.SERIF)
	b.add_theme_font_size_override("font_size", 26 if big else 19)
	b.add_theme_constant_override("outline_size", 0)
	var selc: bool = PZB.sel == i
	var sb := UI.flat(Color(0.79, 0.6, 0.29, 0.18 if v != "" else (0.3 if selc else 0.08)), Color(0, 0, 0, 0), 3, 0, 6)
	sb.border_width_bottom = 2
	sb.border_color = Color("a3302a") if selc else (Color("3a2c1c") if v != "" else Color("7a5f3a"))
	sb.content_margin_top = 2; sb.content_margin_bottom = 2
	for st in ["normal", "hover", "pressed", "focus"]: b.add_theme_stylebox_override(st, sb)
	var fc := Color("1d1406") if v != "" else Color("8a7458")
	for st in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(st, fc)
	b.custom_minimum_size = Vector2(90, 0)
	b.pressed.connect(func():
		Sfx.tick(true)
		if PZB.fill[i] != "":
			PZB.fill[i] = ""
			PZB.sel = i
		else:
			PZB.sel = -1 if PZB.sel == i else i
		_board_draw())
	return b

func _words(text: String, size_px: int, big: bool, flow: HFlowContainer) -> void:
	# 띄어쓰기 단위로 쪼개서 자연스럽게 줄바꿈되게 한다
	var cur_w := ""
	for ch in text:
		cur_w += ch
		if ch == " ":
			flow.add_child(_ink(cur_w, size_px, big))
			cur_w = ""
	if cur_w != "": flow.add_child(_ink(cur_w, size_px, big))

func _ink(t: String, size_px: int, big: bool) -> Label:
	var l := UI.label(t, size_px, Color("2a2016"), D.SERIF_B if big else D.SERIF)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l

func _new_flow() -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 0)
	f.add_theme_constant_override("v_separation", 8)
	return f

func _board_draw() -> void:
	var B: Dictionary = PZB.B
	for c in b_paper_slot.get_children(): c.queue_free()
	if B.kind == "dial":
		_dial_draw()
	else:
		var paper := PanelContainer.new()
		paper.add_theme_stylebox_override("panel", _paper_style(B.paper == "news"))
		b_paper_slot.add_child(paper)
		var pv := VBoxContainer.new()
		pv.add_theme_constant_override("separation", 8)
		paper.add_child(pv)
		if B.paper == "news":
			var mast := HBoxContainer.new()
			var mt := UI.label("오르겔 신보", 30, Color("2a2016"), D.SERIF_B)
			mt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			mast.add_child(mt)
			mast.add_child(UI.label("내일 아침 · 조간" if PZB.id == "front" else "어젯밤 · 석간", 12, Color("6a5638"), D.SANS))
			pv.add_child(mast)
			pv.add_child(UI.rect(Color("3a2c1c"), Vector2.ZERO, Vector2(0, 2)))
			var r1 := ColorRect.new(); r1.color = Color("3a2c1c"); r1.custom_minimum_size = Vector2(0, 3); pv.add_child(r1)
		pv.add_child(UI.label(B.kick, 13, Color("7a5f3a"), D.SANS))
		var big: bool = B.get("head", false)
		var fs := 26 if big else 19
		var k := 0
		if B.get("rows", false):
			for x in B.tpl:
				var row := HBoxContainer.new()
				row.add_theme_constant_override("separation", 12)
				if x.has("a"):
					row.add_child(_slot_btn(k, x, false)); k += 1
					row.add_child(_ink(x.post, 18, false))
				else:
					row.add_child(UI.label(x.t, 18, Color("6c5a45"), D.SERIF))
				pv.add_child(row)
		else:
			var flow := _new_flow()
			pv.add_child(flow)
			for x in B.tpl:
				if x is String:
					var parts: PackedStringArray = x.split("\n")
					for pi2 in parts.size():
						if pi2 > 0:
							flow = _new_flow()
							pv.add_child(flow)
						_words(parts[pi2], fs, big, flow)
				else:
					flow.add_child(_slot_btn(k, x, big)); k += 1
		if B.get("map", false):
			var mp := TextureRect.new()
			mp.texture = D.tex("assets/pb_map.webp")
			mp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			mp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			mp.custom_minimum_size = Vector2(0, 150)
			b_paper_slot.add_child(mp)
		# 단어 카드
		var av := avail_w(B)
		var used := {}
		for f in PZB.fill: if f != "": used[f] = true
		for c in b_tray.get_children(): c.queue_free()
		b_tray_h.text = ("찢어진 활자 조각" if PZB.id == "frag" else "시각 카드") if B.get("fixed", false) else "수첩의 단어"
		for w in av:
			var b := Button.new()
			b.theme_type_variation = "Tile"
			b.text = w
			b.disabled = used.has(w)
			b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			var ww: String = w
			b.pressed.connect(func(): _put_word(ww))
			b_tray.add_child(b)
		if av.is_empty(): b_tray.add_child(UI.label("아직 쓸 단어가 없다.", 12, Color("e8b48a"), D.SANS))
		var miss: int = B.tray.size() - av.size()
		b_tray_note.visible = miss > 0
		b_tray_note.text = ("아직 찾지 못한 카드가 %d장 있다. 방을 더 조사하면 늘어난다." if B.get("fixed", false) else "수첩에 아직 없는 단어 카드가 %d장 있다. 더 조사하면 늘어난다.") % miss
		b_ok.disabled = PZB.fill.has("")
	_board_clues()

func _put_word(w: String) -> void:
	Sfx.tick(true)
	var i: int = PZB.sel
	if i < 0 or PZB.fill[i] != "": i = PZB.fill.find("")
	if i < 0: return
	PZB.fill[i] = w
	PZB.sel = -1
	_board_draw()

func _board_clues() -> void:
	for c in b_clue_list.get_children(): c.queue_free()
	var B: Dictionary = PZB.B
	var ch: int = int(J.BOARDCH[PZB.id])
	var order := [ch]
	for c in 3: if c != ch: order.append(c)
	var slot_b: bool = B.kind == "slot" and not B.get("fixed", false)
	var used := {}
	if B.kind == "slot":
		for f in PZB.fill: if f != "": used[f] = true
	var any := false
	for c in order:
		var cs := []
		for x in P.clues: if int(J.CLUES[x].ch) == c: cs.append(x)
		if cs.is_empty(): continue
		any = true
		b_clue_list.add_child(UI.label(J.CHN[c] + (" · 지금 장" if c == ch else ""), 11, D.MUTED, D.SANS))
		for x in cs:
			var C = J.CLUES[x]
			b_clue_list.add_child(UI.label(C.t, 14, D.BRASS_HI, D.SERIF_B))
			b_clue_list.add_child(UI.label(C.d, 13, D.INK, D.SERIF, true))
			if C.w.size() > 0:
				var row := HFlowContainer.new()
				row.add_theme_constant_override("h_separation", 4)
				for w in C.w:
					var can: bool = slot_b and B.tray.has(w)
					var b := Button.new()
					b.text = w
					b.add_theme_font_override("font", D.SANS)
					b.add_theme_font_size_override("font_size", 12)
					b.add_theme_constant_override("outline_size", 0)
					var sb := UI.flat(Color(0.95, 0.79, 0.51, 0.08), Color(0.95, 0.79, 0.51, 0.45), 12, 1, 3)
					sb.content_margin_left = 9; sb.content_margin_right = 9
					for st in ["normal", "hover", "pressed", "disabled", "focus"]: b.add_theme_stylebox_override(st, sb)
					b.add_theme_color_override("font_color", D.BRASS_HI)
					b.add_theme_color_override("font_disabled_color", Color(D.BRASS_HI, 0.35))
					if can:
						b.disabled = used.has(w) or not PZB.fill.has("")
						b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
						var ww: String = w
						b.pressed.connect(func(): _put_word(ww))
					else:
						b.mouse_filter = Control.MOUSE_FILTER_IGNORE
					row.add_child(b)
				b_clue_list.add_child(row)
	if not any: b_clue_list.add_child(UI.label("아직 적은 단서가 없다.", 12, Color("e8b48a"), D.SANS))

func _dial_draw() -> void:
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 8)
	b_paper_slot.add_child(box)
	dial_view = DialView.new()
	dial_view.custom_minimum_size = Vector2(250, 250)
	dial_view.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	dial_view.set_time(PZB.h, PZB.m)
	box.add_child(dial_view)
	dial_read = UI.label("%02d:%02d" % [PZB.h, PZB.m], 28, D.BRASS_HI, D.SERIF_B)
	dial_read.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(dial_read)
	var ctl := HBoxContainer.new()
	ctl.alignment = BoxContainer.ALIGNMENT_CENTER
	ctl.add_theme_constant_override("separation", 6)
	box.add_child(ctl)
	ctl.add_child(UI.label("시침", 13, D.MUTED, D.SANS))
	for d in [["◀", "h", -1], ["▶", "h", 1]]:
		ctl.add_child(_dial_btn(d))
	var sp := Control.new(); sp.custom_minimum_size = Vector2(16, 0); ctl.add_child(sp)
	ctl.add_child(UI.label("분침", 13, D.MUTED, D.SANS))
	for d in [["−10", "m", -10], ["−1", "m", -1], ["+1", "m", 1], ["+10", "m", 10]]:
		ctl.add_child(_dial_btn(d))
	b_ok.disabled = false

func _dial_btn(d: Array) -> Button:
	return UI.button(d[0], func():
		if d[1] == "h": PZB.h = ((PZB.h - 1 + d[2] + 12) % 12) + 1
		else: PZB.m = (PZB.m + d[2] + 60) % 60
		dial_view.set_time(PZB.h, PZB.m)
		dial_read.text = "%02d:%02d" % [PZB.h, PZB.m], "Ghost")

func _board_check() -> void:
	if PZB.is_empty(): return
	var B: Dictionary = PZB.B
	if B.kind == "dial":
		if PZB.h == 11 and PZB.m == 59:
			Sfx.ratchet()
			_board_solved(true)
		else:
			Sfx.clunk()
			b_set_status("bad", "%d시 %02d분. 톱니가 헛돌며 바늘이 12시로 되돌아갔다." % [PZB.h, PZB.m])
			PZB.h = 12; PZB.m = 0
			get_tree().create_timer(0.5).timeout.connect(func():
				if not PZB.is_empty() and PZB.id == "dial":
					dial_view.set_time(12, 0); dial_read.text = "12:00")
		return
	var ans := []
	for x in slots_of(B): ans.append(x.a)
	var wrong := 0
	for i in ans.size():
		if PZB.fill[i] != ans[i]: wrong += 1
	if wrong == 0:
		Sfx.ratchet()
		_board_solved(true)
		return
	Sfx.clunk()
	var av := avail_w(B)
	var miss := 0
	for a in ans: if not av.has(a): miss += 1
	b_set_status("bad", "빈칸 %d개 중 %d개가 맞지 않는다." % [ans.size(), wrong] + ("\n[color=#e8b48a]수첩에 없는 사실도 %d개 있다. 더 조사해 보자.[/color]" % miss if miss > 0 else ""))

func _rumor() -> void:
	if PZB.is_empty(): return
	if PZB.rum == 0:
		PZB.rum = 1
		b_rumor_btn.text = "정말 이대로 쓰기"
		b_set_status("bad", "확인하지 않은 이야기를 그대로 옮겨 적게 된다.")
		return
	_board_solved(false)

func _board_solved(truth: bool) -> void:
	var B: Dictionary = PZB.B
	var id: String = PZB.id
	if B.has("verdict"): P.v[int(B.verdict)] = "T" if truth else "R"
	else: P.solved[id] = true
	brd.visible = false
	PZB = {}
	Sfx.bell()
	match id:
		"frag":
			var add := add_clue("article")
			say(J.CLUES.article.t, J.CLUES.article.d + add + "\n\n(추리 보드를 열 수 있다.)")
		"time":
			var add := add_clue("logfix")
			say(J.CLUES.logfix.t, J.CLUES.logfix.d + add + "\n\n(추리 보드를 열 수 있다.)")
		"b1":
			unlock("alley"); P.step = 1
			pb_enter("post", true)
			say_me(("11시 50분에서 9분. 한 칸에 1분이면 아홉 번째 칸, 정비소 앞 골목이다.\n브리오는 그곳에서 멈췄을 것이다." if truth else "헤드라인대로라면 브리오는 루멘을 찾으러 갔다.\n밤안개 골목으로 가려면… 어쨌든 정비소 앞 골목을 지난다.") + "\n\n(지도에 정비소 앞 골목이 열렸다.)")
		"b2":
			unlock("lamp"); P.step = 3
			pb_enter("lumen", true)
			say_me(("브리오가 오지 않자, 루멘은 직접 탑으로 향했다.\n여기서 탑으로 가는 길은 가로등 거리다." if truth else "어디에 숨었든, 탑 쪽 큰길부터 찾아보자. 가로등 거리다.") + "\n\n(지도에 가로등 거리가 열렸다.)")
		"dial": tower_story()
		"front": pb_finale()
	pb_hud()
	save_game()

# ---------------------------------------------------------------- 단서 수첩
func _build_clues() -> void:
	clue_ov = UI.full(Control.new())
	clue_ov.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(clue_ov)
	clue_ov.add_child(UI.rect(Color(0.03, 0.04, 0.07, 0.96)))
	var top := HBoxContainer.new()
	top.position = Vector2(40, 24)
	top.size = Vector2(1120, 40)
	clue_ov.add_child(top)
	var t := UI.label("단서 수첩", 28, D.BRASS_HI, D.SERIF_B)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(t)
	top.add_child(UI.button("돌아가기", func(): clue_ov.visible = false, "Ghost"))
	clue_lead = UI.label("", 14, D.MUTED, D.SANS)
	clue_lead.position = Vector2(42, 70)
	clue_ov.add_child(clue_lead)
	var scr := ScrollContainer.new()
	scr.position = Vector2(40, 100)
	scr.size = Vector2(1120, 555)
	scr.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	clue_ov.add_child(scr)
	clue_body = VBoxContainer.new()
	clue_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clue_body.add_theme_constant_override("separation", 10)
	scr.add_child(clue_body)
	clue_ov.visible = false

func open_clues() -> void:
	var n: int = P.clues.size()
	clue_lead.text = ("조사하며 적은 단서 %d개. 추리 보드의 단어는 여기서 나온다." % n) if n > 0 else "아직 적은 단서가 없다. 반짝이는 곳을 조사해 보자."
	for c in clue_body.get_children(): c.queue_free()
	for ch in 3:
		var cs := []
		for x in P.clues: if int(J.CLUES[x].ch) == ch: cs.append(x)
		if cs.is_empty(): continue
		clue_body.add_child(UI.label(J.CHN[ch], 16, D.BRASS_HI, D.SERIF_B))
		var grid := GridContainer.new()
		grid.columns = 3
		grid.add_theme_constant_override("h_separation", 12)
		grid.add_theme_constant_override("v_separation", 12)
		clue_body.add_child(grid)
		for x in cs:
			var C = J.CLUES[x]
			var card := PanelContainer.new()
			card.theme_type_variation = "Card"
			card.custom_minimum_size = Vector2(364, 0)
			var v := VBoxContainer.new()
			card.add_child(v)
			v.add_child(UI.label(C.t, 15, D.BRASS_HI, D.SERIF_B))
			var d := UI.label(C.d, 13, D.INK, D.SERIF, true)
			d.custom_minimum_size = Vector2(330, 0)
			v.add_child(d)
			if C.w.size() > 0:
				v.add_child(UI.label("단어: " + ", ".join(C.w), 12, D.BRASS, D.SANS))
			grid.add_child(card)
	clue_ov.visible = true

# ---------------------------------------------------------------- 탑 · 엔딩
func tower_story() -> void:
	hide_dialog()
	var pg := [
		{"art": "tower", "t": "찰칵. 자물쇠가 풀리고 탑 문이 열렸다.\n거대한 대태엽 한가운데를, 깊은 금이 가로지르고 있다."},
		{"art": "pbspring", "t": "브리오의 소포를 풀었다. 작은 예비 태엽이 따뜻하게 빛났다.\n금 사이에 태엽을 끼우자, 탑 전체가 한 번 크게 숨을 쉬었다."},
		{"art": "pbspring", "k": 1, "t": "등 뒤에서 발소리가 났다. 문 앞에 멈춰 있던 크로노였다.\n“…와 주었군. 그날 밤 이 태엽이 오지 않아서, 나는 대태엽을 멈출 수밖에 없었네.”"},
		{"art": "pbspring", "k": 2, "t": "“예비 태엽은 잠시 버틸 뿐일세. 새 대태엽은 정비사만 깎을 수 있어.\n정비사는 정비소에서 오래 멈춰 있네. 언젠가 깨어나겠지. 그때 누군가 그에게 이 일을 알려야 하네.”"},
		{"art": "pbspring", "k": 2, "t": "크로노가 당신의 신문 가방을 바라보았다.\n“배달부. 내일 아침 1면에는, 무엇을 싣겠나?”", "last": "1면 쓰기"}]
	story(pg, func():
		add_clue("chrono")
		pb_hud()
		save_game()
		open_board("front"), {"tag": "시계탑 안"})

func pb_finale() -> void:
	hide_dialog()
	var good: bool = P.v[0] == "T" and P.v[1] == "T" and P.v[2] == "T"
	var head := "‘크로노, 모두를 지키려 시계탑을 멈추다 — 이 도시는 정비사를 찾습니다.’" if P.v[2] == "T" else "‘루멘의 교대 거부로 꺼진 도시.’"
	var pg := []
	if good:
		pg = [{"art": "pbend1", "t": "아침. 예비 태엽이 버티는 동안, 도시는 잠시 눈을 떴다.\n사람들은 문 앞에 놓인 신문을 펼쳤다."},
			{"art": "pbend1", "k": 1, "t": "1면: " + head + "\n사람들은 하나둘 가로등 아래로 모여 루멘에게 사과했다.\n브리오는 정비소 앞에서 편지를 든 채, 정비사가 깨어나기를 기다리기로 했다."},
			{"art": "pbend1", "k": 2, "t": "마지막 한 부는 정비소 문틈에 밀어 넣었다.\n예비 태엽은 오래가지 못할 것이다. 도시는 다시 잠들 것이다.\n하지만 언젠가 정비사가 눈을 뜨면, 이 신문을 가장 먼저 읽게 될 것이다.", "tag": "엔딩 1 · 진실을 실은 아침", "last": "마치기"}]
	else:
		var rum := []
		if P.v[0] == "R": rum.append("2면에는 ‘우체부 브리오, 루멘을 찾아 나섰다’는 이야기가 실렸다.")
		if P.v[1] == "R": rum.append("‘루멘이 교대를 거부하고 숨었다’는 소문이 골목마다 퍼졌다.")
		var rs := "\n".join(rum)
		pg = [{"art": "pbend2", "t": "아침. 예비 태엽이 버티는 동안, 도시는 잠시 눈을 떴다.\n1면: " + head + ("\n" + rs if rs != "" else "")},
			{"art": "pbend2", "k": 1, "t": "사람들은 루멘을 피해 걸었다. 정비소 문을 두드리는 사람은 없었다.\n예비 태엽은 조금씩, 조용히 닳아 갔다."},
			{"art": "pbend2", "k": 2, "t": "비 오는 밤. 아무도 읽지 않는 신문이 골목마다 쌓여 간다.\n루멘은 혼자 가로등을 켠다. 시계탑 꼭대기 창에는 등불 하나가 늦게까지 켜져 있다.", "tag": "엔딩 2 · 아무도 읽지 않는 신문", "last": "마치기"}]
	Sfx.bell()
	story(pg, func(): pb_end_card(good), {"tag": "다음 날 아침"})

func pb_end_card(good: bool) -> void:
	add_ending("paper_" + ("1" if good else "2"))
	var names := ["브리오의 행방", "루멘의 이유", "내일의 1면"]
	var vc := []
	for i in 3: vc.append([names[i], P.v[i]])
	var t := ("진실을 실은 아침\n\n세 번의 추리를 모두 단서로 채웠어요.\n헤드라인대로 쓰면 다른 결말을 볼 수 있어요." if good else "아무도 읽지 않는 신문\n\n소문을 옮겨 적은 신문은 아무도 움직이지 못했어요.\n세 번 모두 단서로 진실을 쓰면 다른 결말을 볼 수 있어요.") + "\n정비사로 플레이하면, 이 신문이 닿은 그 뒤의 이야기를 볼 수 있어요."
	story([{"art": "pbend1" if good else "pbend2", "tag": "신문 배달부 · 엔딩 %s / 2" % ("1" if good else "2"), "vchips": vc, "t": t, "last": "처음으로"}], restart)

# ================================================================ 자동 테스트 (개발용: --autotest=mech|paper|save)
func _maybe_autotest() -> void:
	var mode := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--autotest="): mode = a.split("=")[1]
	if OS.has_feature("web"):
		var q = JavaScriptBridge.eval("location.search", true)
		if q is String and q.find("autotest=") >= 0: mode = q.split("autotest=")[1].split("&")[0]
	if mode == "": return
	await get_tree().create_timer(0.5).timeout
	if mode.begins_with("mech"): await _test_mech(mode)
	elif mode.begins_with("paper"): await _test_paper(mode)
	elif mode == "save": await _test_save()
	elif mode == "tour": await _tour()

func _adv() -> void:
	var n := 0
	while story_root.visible and n < 80:
		story_advance()
		await get_tree().process_frame
		n += 1

func _f() -> void:
	await get_tree().process_frame

func _test_mech(mode: String) -> void:
	var plan := ["N", "N", "N"] if mode == "mech" else ["Y", "N", "Y"]
	_new_game(); await _f()
	_choose_job("mech"); await _f(); await _adv()
	for i in 3:
		go(i); await _f()
		on_hot("doll%d" % i); await _f()
		hide_dialog(); dive(i); await _f(); await _adv()
		var pz: Dictionary = J.PUZZLES[i]
		for g in pz.inv:
			if g.from != "box": on_room_hot(i, g.from)
		await _f()
		on_room_hot(i, "core"); await _f()
		var used := {}
		for peg in pz.sol[plan[i]].keys():
			var v: String = pz.sol[plan[i]][peg]
			var k := -1
			for j in pz.inv.size():
				var x = pz.inv[j]
				if used.has(j): continue
				if (x.has("kind") and x.kind == v) or (not x.has("kind") and x.size == v): k = j; break
			used[k] = true
			place_at(peg, k)
		await _f()
		print("AUTOTEST mech doll ", i, " state=", last_eval.state, " wake_enabled=", not pz_wake.disabled)
		wake(); await _f(); await _adv()
		hide_dialog()
	on_hot("door"); await _f(); await _adv()
	print("AUTOTEST mech end fixed=", S.fixed, " endings=", record.endings, " title=", title.visible, " ERRORS_END")

func _test_paper(mode: String) -> void:
	var rumor := mode == "paper_rumor"
	_new_game(); await _f()
	_choose_job("paper"); await _f(); await _adv()
	on_pb_hot("pin_post"); await _f()
	for h in ["memo", "ledger", "route", "shelf", "cap"]: on_pb_hot(h)
	on_pb_hot("news"); await _f()
	open_board("frag"); await _f()
	for w in ["크로노 씨의 부탁으로", "시계탑 광장만", "불을 켜지 않았다"]: _put_word(w)
	_board_check(); await _f()
	print("AUTOTEST paper frag solved=", P.solved.has("frag"), " article=", has_clue("article"))
	open_board("b1"); await _f()
	if rumor: _rumor(); _rumor()
	else:
		for w in ["11시 50분", "태엽", "9", "정비소 앞 골목"]: _put_word(w)
		_board_check()
	await _f()
	on_pb_hot("pin_alley"); await _f(); on_pb_hot("doll0"); take_parcel(); await _f()
	on_pb_hot("pin_lumen"); await _f()
	for h in ["chart", "memo", "letter", "notice", "pole", "window", "log"]: on_pb_hot(h)
	open_board("time"); await _f()
	for w in ["오후 6:10", "오후 6:25", "오후 6:40"]: _put_word(w)
	_board_check(); await _f()
	open_board("b2"); await _f()
	for w in ["크로노의 부탁", "시계탑 광장", "브리오", "태엽"]: _put_word(w)
	_board_check(); await _f()
	on_pb_hot("pin_lamp"); await _f(); on_pb_hot("doll1"); await _f()
	on_pb_hot("pin_plaza"); await _f()
	for h in ["book", "doll2", "door"]: on_pb_hot(h)
	open_board("dial"); await _f()
	PZB.h = 11; PZB.m = 59
	_board_check(); await _f(); await _adv(); await _f()
	print("AUTOTEST paper front board open=", brd.visible, " id=", PZB.get("id", ""))
	for w in ["크로노", "시계탑", "정비사"]: _put_word(w)
	_board_check(); await _f(); await _adv()
	print("AUTOTEST paper end v=", P.v, " clues=", P.clues.size(), " endings=", record.endings, " ERRORS_END")

func _test_save() -> void:
	_new_game(); await _f()
	_choose_job("paper"); await _f(); await _adv()
	on_pb_hot("pin_post"); on_pb_hot("ledger"); on_pb_hot("memo"); await _f()
	save_game()
	var before := JSON.stringify(P)
	reset_state(); job = ""
	show_title(); await _f()
	_continue(); await _f()
	print("AUTOTEST save restored=", JSON.stringify(P) == before, " job=", job, " scene=", P.scene, " clues=", P.clues, " ERRORS_END")

func _shot(n: String) -> void:
	await get_tree().create_timer(1.6).timeout
	print("SHOT ", n)
	await get_tree().create_timer(0.6).timeout

func _tour() -> void:
	await _shot("title")
	_new_game(); await _shot("job")
	_choose_job("mech"); await _shot("prologue")
	await _adv()
	await _shot("street0")
	on_hot("doll0"); await _shot("dialog")
	hide_dialog(); dive(0); await _shot("memB")
	await _adv(); await _shot("room0")
	for g in J.PUZZLES[0].inv:
		if g.from != "box": on_room_hot(0, g.from)
	hide_dialog()
	on_room_hot(0, "core"); await _shot("puzzle_empty")
	place_at("b", 2); place_at("c", 4); await _shot("puzzle_partial")
	place_at("d", 0); await _shot("puzzle_ok")
	S.hint[0] = 3; _pz_hint(); _pz_refresh(); await _shot("puzzle_hint")
	wake(); await _shot("memA"); await _adv(); await _shot("street0_fixed")
	hide_dialog(); go(1); await _shot("street1")
	S.fixed = ["N", "N", "N"]; go(2); build_street(); await _shot("street2_open")
	open_puzzle(2); await _shot("puzzle2")
	close_puzzle()
	finale(); await _shot("finale"); await _adv(); await _shot("after_mech")
	_new_game(); _choose_job("paper"); await _adv()
	await _shot("pb_map")
	on_pb_hot("pin_post"); await _shot("pb_post")
	for h in ["memo", "ledger", "route"]: on_pb_hot(h)
	on_pb_hot("news"); hide_dialog(); open_board("frag"); _put_word("크로노 씨의 부탁으로"); await _shot("pb_frag")
	_put_word("시계탑 광장만"); _put_word("불을 켜지 않았다"); _board_check(); hide_dialog()
	open_board("b1"); _put_word("11시 50분"); await _shot("pb_b1")
	brd.visible = false
	P.open = ["print", "post", "alley", "lumen", "lamp", "plaza"]
	pb_enter("lumen"); await _shot("pb_lumen")
	on_pb_hot("chart"); hide_dialog(); open_board("time"); await _shot("pb_time")
	brd.visible = false
	pb_enter("plaza"); on_pb_hot("doll2"); hide_dialog(); on_pb_hot("door"); hide_dialog(); open_board("dial"); await _shot("pb_dial")
	brd.visible = false
	open_clues(); await _shot("pb_clues")
	clue_ov.visible = false
	add_clue("chrono"); add_clue("notice"); add_clue("book")
	open_board("front"); _put_word("크로노"); await _shot("pb_front")
	print("SHOT done")
