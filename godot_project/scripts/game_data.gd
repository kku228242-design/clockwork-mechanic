extends Node
## 게임 데이터(퍼즐 · 인형 · 단서 · 추리 보드)를 JSON에서 읽어 오는 전역 저장소.

var J: Dictionary = {}
var tex_cache: Dictionary = {}

const SERIF := preload("res://fonts/serif_regular.ttf")
const SERIF_B := preload("res://fonts/serif_bold.ttf")
const SANS := preload("res://fonts/sans_regular.ttf")

# 색 토큰 (HTML 버전의 :root 변수와 동일)
const NIGHT := Color("0b0f1a")
const PANEL := Color("1b2233")
const LINE := Color("2e3850")
const BRASS := Color("c99a4b")
const BRASS_HI := Color("f1c983")
const PAPER := Color("efe4cf")
const INK := Color("e9e1d1")
const MUTED := Color("9aa3b5")
const DANGER := Color("e07a5f")
const OK := Color("8fd19e")
const MEM := Color("cdb9ff")

func _ready() -> void:
	var f := FileAccess.open("res://data/game.json", FileAccess.READ)
	J = JSON.parse_string(f.get_as_text())
	var sym: Font = load("res://fonts/symbols.ttf")
	for fo in [SERIF, SERIF_B, SANS]:
		fo.fallbacks = [sym]

func tex(path: String) -> Texture2D:
	var p := path if path.begins_with("res://") else "res://" + path
	if not tex_cache.has(p):
		tex_cache[p] = load(p)
	return tex_cache[p]

func puzzle(i: int) -> Dictionary: return J.PUZZLES[i]
func doll(i: int) -> Dictionary: return J.DOLLS[i]

func josa(w: String, a: String, b: String) -> String:
	var c := w.unicode_at(w.length() - 1) - 0xAC00
	return w + (a if (c >= 0 and c < 11172 and c % 28 != 0) else b)
