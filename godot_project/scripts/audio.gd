extends Node
## 배경음악(미드나잇 재즈 루프)과 효과음. HTML 버전의 WebAudio 합성음을 그대로 녹음해 사용한다.

var on := true
var bgm: AudioStreamPlayer
var players: Array[AudioStreamPlayer] = []
var streams: Dictionary = {}
var lp: AudioEffectLowPassFilter
var last_tick := 0.0

func _ready() -> void:
	# 음악 버스 + 로우패스(기억 장면에서 소리를 먹먹하게)
	AudioServer.add_bus(1)
	AudioServer.set_bus_name(1, "Music")
	AudioServer.set_bus_send(1, "Master")
	lp = AudioEffectLowPassFilter.new()
	lp.cutoff_hz = 9000.0
	AudioServer.add_bus_effect(1, lp)
	bgm = AudioStreamPlayer.new()
	var s: AudioStreamOggVorbis = load("res://audio/bgm.ogg")
	s.loop = true
	bgm.stream = s
	bgm.bus = "Music"
	bgm.volume_db = -3.0
	add_child(bgm)
	for n in ["tick", "tickq", "ratchet", "clunk", "chime", "bell"]:
		streams[n] = load("res://audio/%s.wav" % n)
	for i in 6:
		var p := AudioStreamPlayer.new()
		add_child(p)
		players.append(p)

func play(snd: String, vol_db := 0.0) -> void:
	if not on: return
	if snd.begins_with("tick"):
		var now := Time.get_ticks_msec() / 1000.0
		if now - last_tick < 0.035: return
		last_tick = now
	for p in players:
		if not p.playing:
			p.stream = streams[snd]
			p.volume_db = vol_db
			p.pitch_scale = randf_range(0.95, 1.05) if snd.begins_with("tick") else 1.0
			p.play()
			return

func tick(soft := false) -> void: play("tickq" if soft else "tick")
func ratchet() -> void: play("ratchet")
func clunk() -> void: play("clunk")
func chime() -> void: play("chime")
func bell() -> void: play("bell")

func bgm_start() -> void:
	if not on or bgm.playing: return
	bgm.volume_db = -40.0
	bgm.play()
	create_tween().tween_property(bgm, "volume_db", -3.0, 3.0)

func muffle(m: bool) -> void:
	create_tween().tween_property(lp, "cutoff_hz", 1100.0 if m else 9000.0, 1.2)

func toggle() -> bool:
	on = not on
	if on:
		bgm_start()
	else:
		bgm.stop()
	return on
