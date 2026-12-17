class_name Characters
extends RefCounted
## 고를 수 있는 캐릭터 셋 (2.13). 생김새와 작은 장점 하나씩이 다르다.
## LAN에서는 각자 고른 캐릭터로 동료 화면에 보인다. 1인칭에서는 소매·손 색이 바뀐다.

const ORDER := ["dodam", "hangyeol", "saemi"]

const DATA := {
	"dodam": {
		"name": "도담", "role": "불지기",
		"desc": "등불을 오래 돌본 불지기. 불씨를 아끼는 손길이 몸에 배어 있어요.",
		"perk": "불씨가 10% 천천히 줄어요",
		"skin": Color(0.84, 0.64, 0.5), "coat": Color(0.36, 0.3, 0.22), "trim": Color(0.52, 0.36, 0.22),
		"pants": Color(0.2, 0.17, 0.14), "hat": Color(0.2, 0.17, 0.14),
	},
	"hangyeol": {
		"name": "한결", "role": "나무꾼",
		"desc": "숲 가장자리에서 자란 나무꾼. 도끼질과 곡괭이질이 빠르고 힘이 좋아요.",
		"perk": "도끼·곡괭이를 1.5배 빨리 휘둘러요",
		"skin": Color(0.78, 0.56, 0.42), "coat": Color(0.3, 0.4, 0.24), "trim": Color(0.62, 0.18, 0.13),
		"pants": Color(0.24, 0.2, 0.16), "hat": Color(0.86, 0.62, 0.2),
	},
	"saemi": {
		"name": "새미", "role": "길잡이",
		"desc": "모래 언덕과 호숫가를 누비던 길잡이. 발이 빠르고 멀리까지 살펴요.",
		"perk": "15% 빨리 달리고, 지도를 더 넓게 밝혀요",
		"skin": Color(0.88, 0.7, 0.56), "coat": Color(0.15, 0.42, 0.45), "trim": Color(0.92, 0.86, 0.7),
		"pants": Color(0.36, 0.3, 0.24), "hat": Color(0.12, 0.34, 0.37),
	},
}


static func valid(id: String) -> String:
	return id if DATA.has(id) else "dodam"


static func info(id: String) -> Dictionary:
	return DATA[valid(id)]


static func title(id: String) -> String:
	var d := info(id)
	return "%s · %s" % [d["name"], d["role"]]


# ── 장점 ─────────────────────────────────────────────

## 불씨 소모 배율 (도담)
static func ember_factor(id: String) -> float:
	return 0.9 if valid(id) == "dodam" else 1.0


## 도끼·곡괭이 휘두른 뒤 쉬는 시간 배율 (한결)
static func tool_cooldown(id: String) -> float:
	return 1.0 / 1.5 if valid(id) == "hangyeol" else 1.0


## 달리기 속도 배율 (새미)
static func run_factor(id: String) -> float:
	return 1.15 if valid(id) == "saemi" else 1.0


## 지도 밝히는 반경 배율 (새미)
static func reveal_factor(id: String) -> float:
	return 1.4 if valid(id) == "saemi" else 1.0


# ── 생김새 ───────────────────────────────────────────

## 서 있는 사람 모양을 만든다. 동료 모습과 고르는 화면이 함께 쓴다.
## {"root": Node3D, "legs": [Node3D, Node3D], "arms": [Node3D, Node3D], "lamp": Vector3}
static func build_body(id: String) -> Dictionary:
	var d := info(id)
	var kind := valid(id)
	var skin: Color = d["skin"]
	var coat: Color = d["coat"]
	var trim: Color = d["trim"]
	var pants: Color = d["pants"]
	var hat: Color = d["hat"]
	var root := Node3D.new()
	var wide := 1.12 if kind == "hangyeol" else (0.9 if kind == "saemi" else 1.0)
	var st := Shapes.begin()
	# 몸통과 허리띠
	Shapes.cyl(st, 0.2 * wide, 0.27 * wide, 0.75, Shapes.xf(Vector3(0, 1.12, 0)), coat, 8)
	Shapes.cyl(st, 0.17 * wide, 0.2 * wide, 0.12, Shapes.xf(Vector3(0, 1.53, 0)), coat.darkened(0.15), 8)
	Shapes.box(st, Vector3(0.3 * wide, 0.06, 0.24 * wide), Shapes.xf(Vector3(0, 0.78, 0)), pants)
	Shapes.ball(st, 0.15, Shapes.xf(Vector3(0, 1.7, 0)), skin, 8, 6)
	match kind:
		"dodam":
			# 챙 넓은 모자와 목도리
			Shapes.cyl(st, 0.04, 0.18, 0.16, Shapes.xf(Vector3(0, 1.86, 0)), hat, 8)
			Shapes.cyl(st, 0.22, 0.22, 0.03, Shapes.xf(Vector3(0, 1.79, 0)), hat, 10)
			Shapes.cyl(st, 0.19, 0.2, 0.08, Shapes.xf(Vector3(0, 1.58, 0)), trim, 8)
		"hangyeol":
			# 붉은 조끼, 털모자와 방울, 수염
			Shapes.cyl(st, 0.215 * wide, 0.28 * wide, 0.5, Shapes.xf(Vector3(0, 1.2, 0)), trim, 8)
			Shapes.cyl(st, 0.15, 0.155, 0.14, Shapes.xf(Vector3(0, 1.8, 0)), hat, 8)
			Shapes.ball(st, 0.05, Shapes.xf(Vector3(0, 1.9, 0)), hat.lightened(0.3), 6, 4)
			Shapes.box(st, Vector3(0.2, 0.1, 0.1), Shapes.xf(Vector3(0, 1.6, -0.1)), Color(0.28, 0.18, 0.1))
		"saemi":
			# 두건 달린 망토와 밝은 목도리
			Shapes.ball(st, 0.175, Shapes.xf(Vector3(0, 1.72, 0.03)), hat, 8, 6)
			Shapes.cyl(st, 0.24, 0.36, 0.7, Shapes.xf(Vector3(0, 1.12, 0.05)), coat.darkened(0.1), 8)
			Shapes.cyl(st, 0.17, 0.19, 0.09, Shapes.xf(Vector3(0, 1.56, 0)), trim, 8)
	# 얼굴이 보이도록 두건 앞은 피부색 공으로 다시 덮는다
	if kind == "saemi":
		Shapes.ball(st, 0.13, Shapes.xf(Vector3(0, 1.7, -0.04)), skin, 8, 6)
	var mi := MeshInstance3D.new()
	mi.mesh = Shapes.finish(st)
	mi.material_override = Shapes.material(0.9)
	root.add_child(mi)
	var legs: Array[Node3D] = []
	var arms: Array[Node3D] = []
	for side in [-1, 1]:
		var leg := Node3D.new()
		leg.position = Vector3(0.1 * side * wide, 0.78, 0)
		root.add_child(leg)
		var ls := Shapes.begin()
		Shapes.stick(ls, Vector3.ZERO, Vector3(0, -0.72, 0), 0.075, 0.06, pants)
		Shapes.box(ls, Vector3(0.11, 0.07, 0.2), Shapes.xf(Vector3(0, -0.75, -0.04)), Color(0.25, 0.18, 0.12))
		var lm := MeshInstance3D.new()
		lm.mesh = Shapes.finish(ls)
		lm.material_override = Shapes.material(0.9)
		leg.add_child(lm)
		legs.append(leg)
		var arm := Node3D.new()
		arm.position = Vector3(0.27 * side * wide, 1.45, 0)
		root.add_child(arm)
		var asr := Shapes.begin()
		Shapes.stick(asr, Vector3.ZERO, Vector3(0.03 * side, -0.5, 0), 0.06, 0.05, coat)
		Shapes.stick(asr, Vector3(0.03 * side, -0.5, 0), Vector3(0.03 * side, -0.58, 0), 0.052, 0.05, trim)
		Shapes.ball(asr, 0.055, Shapes.xf(Vector3(0.03 * side, -0.63, 0)), skin, 6, 4)
		var am := MeshInstance3D.new()
		am.mesh = Shapes.finish(asr)
		am.material_override = Shapes.material(0.9)
		arm.add_child(am)
		arms.append(arm)
	return {"root": root, "legs": legs, "arms": arms, "lamp": Vector3(-0.3 * wide, 0.72, -0.05)}
