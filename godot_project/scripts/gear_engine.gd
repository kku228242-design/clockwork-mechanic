class_name GearEngine
extends RefCounted
## 심리 회로 엔진. 기어가 맞물리는지, 동력이 감정 코어까지 어떤 속도·방향으로 전달되는지 계산한다.
## (HTML 프로토타입의 evaluate/collides를 그대로 옮긴 것: 퍼즐 해법 전수 검증 결과와 동일하게 동작)

const TOL := 3.0
const PITCH := TAU * 30.0 / 10.0
const RADII := {"S": [30.0], "M": [45.0], "L": [60.0], "C": [60.0, 30.0]}
const R := {"S": 30.0, "M": 45.0, "L": 60.0, "C": 60.0}
const GNAME := {"S": "작은 기어", "M": "중간 기어", "L": "큰 기어", "C": "이중 기어", "slow": "슬로우 기어", "rev": "역방향 기어", "ins": "절연 기어"}
const GDESC := {"S": "작음 · 빨리 돎", "M": "중간 · 기본", "L": "큼 · 천천히 돎", "C": "큰 바퀴 + 작은 바퀴", "slow": "자기 속도 ½", "rev": "방향 뒤집기", "ins": "⚡ 자리에도 OK"}

static func max_r(g: Dictionary) -> float:
	var m := 0.0
	for r in RADII[g.size]: m = max(m, r)
	return m

static func teeth(r: float) -> int:
	return int(round(TAU * r / PITCH))

static func gname(g: Dictionary) -> String:
	return GNAME[g.get("kind", g.size)] if g.has("kind") else GNAME[g.size]

static func mesh_pair(a: Dictionary, b: Dictionary, d: float) -> Array:
	for ra in RADII[a.size]:
		for rb in RADII[b.size]:
			if abs(d - (ra + rb)) <= TOL: return [ra, rb]
	return []

static func peg(pz: Dictionary, id: String) -> Dictionary:
	for p in pz.pegs:
		if p.id == id: return p
	return {}

static func gear_at(pz: Dictionary, place: Dictionary, id: String):
	if pz.fixed.has(id): return pz.fixed[id]
	if place.has(id): return place[id]
	return null

static func collides(pz: Dictionary, place: Dictionary, peg_id: String, g: Dictionary) -> bool:
	var p := peg(pz, peg_id)
	for o in pz.pegs:
		if o.id == peg_id: continue
		var h = gear_at(pz, place, o.id)
		if h == null: continue
		var d := Vector2(o.x - p.x, o.y - p.y).length()
		if mesh_pair(g, h, d).is_empty() and d < max_r(g) + max_r(h) - TOL: return true
	return false

static func evaluate(pz: Dictionary, place: Dictionary) -> Dictionary:
	var by := {}
	for p in pz.pegs:
		var g = gear_at(pz, place, p.id)
		if g != null: by[p.id] = {"id": p.id, "x": float(p.x), "y": float(p.y), "g": g}
	var ids := by.keys()
	var adj := {}
	for id in ids: adj[id] = []
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			var a = by[ids[i]]; var b = by[ids[j]]
			var d := Vector2(a.x - b.x, a.y - b.y).length()
			var m := mesh_pair(a.g, b.g, d)
			if not m.is_empty():
				adj[a.id].append([b.id, m[0], m[1]])
				adj[b.id].append([a.id, m[1], m[0]])
	var short_at := []
	var shock: Array = pz.get("shock", [])
	for k in place.keys():
		if shock.has(k) and place[k].get("kind", "") != "ins": short_at.append(k)
	var rot := {"src": {"w": 1.0, "ph": 0.0, "par": ""}}
	var q := ["src"]
	var jam := ""
	while not q.is_empty():
		var c: String = q.pop_front()
		for e in adj[c]:
			var nb: String = e[0]; var rp: float = e[1]; var rc: float = e[2]
			var nn = by[nb]
			var w: float = -rot[c].w * rp / rc
			if nn.g.get("kind", "") == "rev": w = -w
			if nn.g.get("kind", "") == "slow": w *= 0.5
			if not rot.has(nb):
				var phi := atan2(nn.y - by[c].y, nn.x - by[c].x)
				var np := teeth(rp)
				var per := TAU / np
				var off := fposmod(phi - rot[c].ph, per)
				var sP := rp * off
				var sC := fposmod(-sP + PITCH / 2.0, PITCH)
				rot[nb] = {"w": w, "ph": phi + PI - sC / rc, "par": c}
				q.append(nb)
			elif rot[c].par != nb and rot[nb].par != c and abs(rot[nb].w - w) > 1e-6:
				if jam == "": jam = "loop"
	var core = rot.get("core")
	var rpm: float = abs(core.w) * 60.0 if core else 0.0
	var dir: int = int(sign(core.w)) if core else 0
	var uses := {}
	for k in rot.keys():
		var kd = by[k].g.get("kind", "")
		if kd != "": uses[kd] = true
	var state := "ok"
	if not short_at.is_empty(): state = "short"
	elif jam != "": state = jam
	elif core == null: state = "none"
	elif dir != int(pz.coreDir): state = "dir"
	elif rpm > float(pz.win[1]) + 1e-6: state = "fast"
	elif rpm < float(pz.win[0]) - 1e-6: state = "slow"
	return {"rot": rot, "state": state, "ok": state == "ok", "rpm": rpm, "dir": dir, "uses": uses, "short_at": short_at}
