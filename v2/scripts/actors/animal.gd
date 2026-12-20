extends CharacterBody3D
## 들짐승: 토끼, 사슴, 멧돼지, 그리고 2.16의 벌꿀오소리·거북이·말·코끼리·아르마딜로.
## 토끼와 사슴은 다가가도 달아나지 않고 풀을 뜯으며 돌아다닌다. 한 대 맞으면 몇 초 동안
## 겁에 질려 방향을 자꾸 바꾸며 이리저리 달아난다(2.11, 마인크래프트의 겁먹은 짐승처럼).
## 2.16의 거북이·말·코끼리·아르마딜로도 사람을 공격하지 않는 온순한 짐승이다(토끼처럼).
## 거북이는 맞으면 등딱지에 숨고, 아르마딜로는 공처럼 몸을 만 뒤에 달아난다.
## 멧돼지는 낮에 가까이 가면 땅을 긁다가 들이받는다.
## 벌꿀오소리(2.16)는 밤낮없이 가까이 가면 으르렁거리다 달려들어 몇 번 물고 물러난다.
## 쓰러뜨리면 고기·가죽·기름이 땅에 떨어지고, 그것을 주워 쓴다.
## 모양은 animal_bodies.gd(2.16 짐승)와 이 파일(토끼·사슴·멧돼지)에 있다.

const KINDS := {
	# 토끼는 맨손 한 대(1)에는 버티고 달아난다. 도끼·창(2)이면 한 번에 잡힌다.
	"rabbit": {"name": "토끼", "health": 2, "walk": 1.4, "run": 7.2, "box": Vector3(0.35, 0.4, 0.55),
		"loot": {"meat": 1}},
	"deer": {"name": "사슴", "health": 4, "walk": 1.3, "run": 8.6, "box": Vector3(0.6, 1.5, 1.4),
		"loot": {"meat": 3, "hide": 2, "tallow": 1}},
	# sense: 낮에 이 거리 안으로 오면 땅을 긁고 들이받는다.
	"boar": {"name": "멧돼지", "health": 6, "walk": 1.2, "run": 7.4, "sense": 11.0, "box": Vector3(0.7, 0.95, 1.4),
		"loot": {"meat": 3, "hide": 2, "tallow": 2}},
	# 2.16 사나운 짐승. sense 안으로 오면(밤낮 없이) 으르렁거리다 달려들어 문다.
	"badger": {"name": "벌꿀오소리", "health": 5, "walk": 1.5, "run": 6.6, "sense": 9.0, "box": Vector3(0.45, 0.45, 0.85),
		"loot": {"meat": 2, "hide": 2}, "stride": 2.4},
	# 2.16 온순한 짐승. stride는 걸음 빠르기, amp는 다리를 크게 내딛는 속도, draw는 그리는 거리 배수.
	"turtle": {"name": "거북이", "health": 3, "walk": 0.35, "run": 1.1, "box": Vector3(0.62, 0.36, 0.8),
		"loot": {"meat": 2, "tallow": 1}, "stride": 5.0, "amp": 0.6, "curl": true},
	"horse": {"name": "말", "health": 5, "walk": 1.6, "run": 11.0, "box": Vector3(0.7, 1.7, 1.9),
		"loot": {"meat": 4, "hide": 3, "tallow": 1}, "stride": 1.15},
	"elephant": {"name": "코끼리", "health": 14, "walk": 1.25, "run": 5.4, "box": Vector3(1.8, 3.0, 3.3),
		"loot": {"meat": 8, "hide": 5, "tallow": 4}, "stride": 0.8, "draw": 1.6},
	"armadillo": {"name": "아르마딜로", "health": 3, "walk": 1.0, "run": 5.6, "box": Vector3(0.36, 0.34, 0.62),
		"loot": {"meat": 1, "hide": 1}, "stride": 3.2, "curl": true},
}
## 벌꿀오소리 한 번 무는 힘과, 한 번 덤빌 때 무는 횟수
const BITE_DAMAGE := 7.0
const BITES := 3
## 겁먹고 달아날 때 한 번에 곧게 달리는 시간(초). 이 시간이 지나면 크게 꺾는다.
const PANIC_LEG := Vector2(0.35, 1.0)
## 꺾는 각도(라디안). 늘 45도 넘게, 때로는 거의 되돌아설 만큼 꺾는다.
const PANIC_TURN := Vector2(0.8, 2.6)
const CHARGE_DAMAGE := 14.0
## 이보다 멀리 있는(화면에서 점처럼 작은) 짐승은 물리 없이 땅을 따라 걷기만 한다. 돌아다니는 건 같다.
const FAR_SIMPLE := 120.0
## 이보다 멀면 그리지 않는다(안개 속에서 몇 픽셀).
const DRAW_RANGE := 260.0

var kind := "rabbit"
var health := 1
var world: Node
var rng := RandomNumberGenerator.new()
var uid := 0
var heading := Vector3.FORWARD
var wander_timer := 0.0
var flee_timer := 0.0
## 겁먹은 동안: 지금 방향으로 더 달릴 시간과 빠르기(달리기 속도에 곱함, 0이면 멈칫)
var leg_timer := 0.0
var leg_pace := 1.0
var flinch := 0.0
var t := 0.0
var dying := 0.0
var rig: Node3D
var body_node: Node3D
var head_node: Node3D
var ears: Array[Node3D] = []
var legs: Array[Node3D] = []
var tail: Node3D
## 코끼리 코
var trunk: Node3D
var flash_mats: Array[StandardMaterial3D] = []
var flash := 0.0
var grazing := 0.0
var gait := 0.0
# 멧돼지
var mode := ""
var mode_t := 0.0
var charge_dir := Vector3.ZERO
var charges := 0
var bites := 0
var hit_player := false
var angry := false
var far := false
# 거북이·아르마딜로: 맞으면 이 시간(초) 동안 몸을 숨긴다.
var curl := 0.0
var curl_pose := 0.0
## 벌꿀오소리: 물러난 뒤 다시 덤비기까지 남은 시간
var calm := 0.0
## 새끼 코끼리처럼 몸 크기가 다른 짐승(1이 보통)
var size := 1.0
var max_health := 1
var draw_range := DRAW_RANGE
## 먼 짐승은 FAR_STEP 프레임에 한 번씩 몰아서 움직인다(서로 다른 프레임에 나눠서).
const FAR_STEP := 6
var far_skip := 0
## 2.17 아주 멀면(모든 사람에게서 VERY_FAR 밖) 더 드물게 움직인다(339마리 성능)
const VERY_FAR := 360.0
const VERY_FAR_STEP := 18
## 2.17 함께하기: 방장이 짐승을 움직이고, 참가자 화면의 짐승(puppet)은 방장이 보낸 자리를 따라간다.
var puppet := false
var net_target := Vector3.INF
var net_yaw := 0.0
var net_speed := 0.0
## 방장 쪽: 지금 노리는 사람(1 = 방장 자신)과, 방장에게서 멀어 물리 없이 움직이는지
var target_peer := 1
var loose := false
## 2.17 토끼가 노리는 밭(울타리 없는 작물). INF면 없음. lure_until(t)까지만 간다.
var lure := Vector3.INF
var lure_until := 0.0


func setup(kind_name: String, world_node: Node, seed_value: int) -> void:
	kind = kind_name
	world = world_node
	rng.seed = seed_value
	health = KINDS[kind]["health"]
	draw_range = DRAW_RANGE * float(KINDS[kind].get("draw", 1.0))
	if kind == "elephant" and rng.randf() < 0.3:
		size = 0.6
		health = 8
	max_health = health


func _ready() -> void:
	add_to_group("animal")
	rig = Node3D.new()
	add_child(rig)
	match kind:
		"rabbit":
			_build_rabbit()
		"deer":
			_build_deer()
		"boar":
			_build_boar()
		_:
			AnimalBodies.build(self, kind)
	rig.scale = Vector3.ONE * size
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = KINDS[kind]["box"] * size
	col.shape = shape
	col.position.y = shape.size.y * 0.5
	add_child(col)
	var a := rng.randf() * TAU
	heading = Vector3(cos(a), 0, sin(a))
	far_skip = uid % FAR_STEP


# ── 모양 ─────────────────────────────────────────────

func _part(parent: Node3D, mesh: Mesh, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95
	m.material_override = mat
	flash_mats.append(mat)
	m.position = pos
	m.rotation = rot
	m.visibility_range_end = draw_range
	parent.add_child(m)
	return m


func _pivot(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n


func _leg(parent: Node3D, hip: Vector3, length: float, r_top: float, r_low: float, col: Color, hoof: Color) -> Node3D:
	var p := _pivot(parent, hip)
	var st := Shapes.begin()
	Shapes.stick(st, Vector3.ZERO, Vector3(0, -length * 0.55, 0.02), r_top, r_top * 0.75, col, 6)
	Shapes.stick(st, Vector3(0, -length * 0.55, 0.02), Vector3(0, -length, -0.01), r_low, r_low * 0.8, col.darkened(0.08), 6)
	Shapes.box(st, Vector3(r_low * 2.3, 0.05, r_low * 2.6), Shapes.xf(Vector3(0, -length + 0.02, -0.01)), hoof)
	_part(p, Shapes.finish(st), Vector3.ZERO)
	legs.append(p)
	return p


func _build_rabbit() -> void:
	var fur := Color(0.66, 0.56, 0.45).lerp(Color(0.52, 0.46, 0.4), rng.randf())
	var belly := Color(0.88, 0.84, 0.78)
	body_node = _pivot(rig, Vector3(0, 0.2, 0))
	var st := Shapes.begin()
	Shapes.ball(st, 0.17, Shapes.xf(Vector3(0, 0, 0.05), Vector3(0.25, 0, 0), Vector3(1.0, 0.95, 1.35)), fur, 9, 6, true)
	Shapes.ball(st, 0.12, Shapes.xf(Vector3(0, -0.05, -0.08), Vector3.ZERO, Vector3(0.9, 0.8, 1.0)), belly, 8, 5, true)
	Shapes.ball(st, 0.06, Shapes.xf(Vector3(0, 0.05, 0.27)), belly, 6, 4, true)
	_part(body_node, Shapes.finish(st), Vector3.ZERO)
	head_node = _pivot(body_node, Vector3(0, 0.1, -0.2))
	var hs := Shapes.begin()
	Shapes.ball(hs, 0.1, Shapes.xf(Vector3(0, 0.02, -0.03), Vector3.ZERO, Vector3(0.95, 0.9, 1.15)), fur, 8, 5, true)
	Shapes.ball(hs, 0.022, Shapes.xf(Vector3(0.065, 0.04, -0.07)), Color(0.05, 0.04, 0.04), 5, 3, true)
	Shapes.ball(hs, 0.022, Shapes.xf(Vector3(-0.065, 0.04, -0.07)), Color(0.05, 0.04, 0.04), 5, 3, true)
	Shapes.ball(hs, 0.018, Shapes.xf(Vector3(0, -0.005, -0.135)), Color(0.85, 0.55, 0.55), 5, 3, true)
	_part(head_node, Shapes.finish(hs), Vector3.ZERO)
	for side in [-1.0, 1.0]:
		var ear := _pivot(head_node, Vector3(0.04 * side, 0.08, 0.02))
		var es := Shapes.begin()
		Shapes.ball(es, 0.04, Shapes.xf(Vector3(0, 0.12, 0), Vector3.ZERO, Vector3(0.7, 3.2, 0.35)), fur, 6, 4, true)
		Shapes.ball(es, 0.028, Shapes.xf(Vector3(0, 0.12, -0.008), Vector3.ZERO, Vector3(0.6, 3.0, 0.2)), Color(0.86, 0.66, 0.62), 6, 4, true)
		_part(ear, Shapes.finish(es), Vector3.ZERO)
		ear.rotation = Vector3(0.2, 0, -0.18 * side)
		ears.append(ear)
	for side in [-1.0, 1.0]:
		_leg(rig, Vector3(0.08 * side, 0.12, -0.14), 0.12, 0.025, 0.02, fur, fur.darkened(0.2))
	for side in [-1.0, 1.0]:
		var hind := _pivot(rig, Vector3(0.1 * side, 0.14, 0.12))
		var ls := Shapes.begin()
		Shapes.ball(ls, 0.07, Shapes.xf(Vector3(0, -0.04, 0.02), Vector3.ZERO, Vector3(0.7, 1.0, 1.5)), fur, 6, 4, true)
		Shapes.box(ls, Vector3(0.05, 0.03, 0.14), Shapes.xf(Vector3(0, -0.12, -0.03)), fur.darkened(0.1))
		_part(hind, Shapes.finish(ls), Vector3.ZERO)
		legs.append(hind)


func _build_deer() -> void:
	var coat := Color(0.6, 0.4, 0.24).lerp(Color(0.52, 0.36, 0.22), rng.randf())
	var pale := Color(0.9, 0.84, 0.74)
	var stag := rng.randf() < 0.5
	body_node = _pivot(rig, Vector3(0, 0.98, 0))
	var st := Shapes.begin()
	Shapes.ball(st, 0.3, Shapes.xf(Vector3(0, 0, 0.0), Vector3(0.0, 0, 0), Vector3(0.95, 0.95, 2.2)), coat, 10, 6, true)
	Shapes.ball(st, 0.24, Shapes.xf(Vector3(0, -0.1, 0.05), Vector3.ZERO, Vector3(0.85, 0.7, 1.9)), pale, 8, 5, true)
	for k in 5:
		Shapes.ball(st, 0.03, Shapes.xf(Vector3(0.18 * (1 if k % 2 == 0 else -1), 0.2, -0.3 + k * 0.15)), pale, 5, 3, true)
	_part(body_node, Shapes.finish(st), Vector3.ZERO)
	var neck := _pivot(body_node, Vector3(0, 0.12, -0.52))
	var ns := Shapes.begin()
	Shapes.stick(ns, Vector3.ZERO, Vector3(0, 0.48, -0.14), 0.13, 0.09, coat, 8)
	Shapes.ball(ns, 0.1, Shapes.xf(Vector3(0, 0.04, -0.06), Vector3.ZERO, Vector3(1, 1.2, 1)), pale, 6, 4, true)
	_part(neck, Shapes.finish(ns), Vector3.ZERO)
	neck.rotation.x = -0.35
	head_node = _pivot(neck, Vector3(0, 0.5, -0.15))
	var hs := Shapes.begin()
	Shapes.ball(hs, 0.12, Shapes.xf(Vector3(0, 0, -0.06), Vector3(0.3, 0, 0), Vector3(0.85, 0.85, 1.7)), coat, 8, 5, true)
	Shapes.ball(hs, 0.05, Shapes.xf(Vector3(0, -0.06, -0.25)), Color(0.15, 0.12, 0.1), 6, 3, true)
	Shapes.ball(hs, 0.022, Shapes.xf(Vector3(0.08, 0.03, -0.1)), Color(0.04, 0.03, 0.03), 5, 3, true)
	Shapes.ball(hs, 0.022, Shapes.xf(Vector3(-0.08, 0.03, -0.1)), Color(0.04, 0.03, 0.03), 5, 3, true)
	if stag:
		var horn := Color(0.82, 0.74, 0.6)
		for side in [-1.0, 1.0]:
			var b := Vector3(0.06 * side, 0.1, 0.02)
			var m1 := b + Vector3(0.12 * side, 0.22, 0.05)
			var m2 := m1 + Vector3(0.08 * side, 0.18, -0.06)
			Shapes.stick(hs, b, m1, 0.02, 0.016, horn, 5)
			Shapes.stick(hs, m1, m2, 0.016, 0.01, horn, 5)
			Shapes.stick(hs, m1, m1 + Vector3(0.0, 0.14, -0.12), 0.013, 0.008, horn, 5)
			Shapes.stick(hs, m2, m2 + Vector3(0.1 * side, 0.08, 0.04), 0.01, 0.006, horn, 5)
	_part(head_node, Shapes.finish(hs), Vector3.ZERO)
	for side in [-1.0, 1.0]:
		var ear := _pivot(head_node, Vector3(0.08 * side, 0.07, 0.04))
		var es := Shapes.begin()
		Shapes.ball(es, 0.05, Shapes.xf(Vector3(0.05 * side, 0.04, 0), Vector3.ZERO, Vector3(1.6, 0.7, 0.5)), coat, 6, 4, true)
		_part(ear, Shapes.finish(es), Vector3.ZERO)
		ear.rotation.z = 0.3 * side
		ears.append(ear)
	tail = _pivot(body_node, Vector3(0, 0.12, 0.62))
	var ts := Shapes.begin()
	Shapes.ball(ts, 0.06, Shapes.xf(Vector3(0, 0.0, 0.04), Vector3.ZERO, Vector3(0.8, 1.2, 0.8)), pale, 6, 4, true)
	_part(tail, Shapes.finish(ts), Vector3.ZERO)
	for z in [-0.42, 0.42]:
		for side in [-1.0, 1.0]:
			_leg(rig, Vector3(0.15 * side, 0.9, z), 0.88, 0.065 if z > 0 else 0.055, 0.03, coat, Color(0.15, 0.12, 0.1))


func _build_boar() -> void:
	var hide := Color(0.3, 0.24, 0.2).lerp(Color(0.36, 0.28, 0.22), rng.randf())
	var bristle := Color(0.18, 0.14, 0.12)
	body_node = _pivot(rig, Vector3(0, 0.6, 0))
	var st := Shapes.begin()
	Shapes.ball(st, 0.38, Shapes.xf(Vector3(0, 0.02, 0.05), Vector3.ZERO, Vector3(0.95, 1.0, 1.7)), hide, 10, 6)
	Shapes.ball(st, 0.36, Shapes.xf(Vector3(0, 0.08, -0.25), Vector3.ZERO, Vector3(1.0, 1.08, 1.1)), hide.darkened(0.05), 9, 6)
	for k in 7:
		var z := -0.45 + k * 0.14
		Shapes.box(st, Vector3(0.06, 0.16, 0.1), Shapes.xf(Vector3(0, 0.42 - absf(z + 0.1) * 0.25, z), Vector3(0.3, 0, 0)), bristle)
	_part(body_node, Shapes.finish(st), Vector3.ZERO)
	head_node = _pivot(body_node, Vector3(0, -0.02, -0.6))
	var hs := Shapes.begin()
	Shapes.ball(hs, 0.24, Shapes.xf(Vector3(0, 0, -0.08), Vector3(0.35, 0, 0), Vector3(0.9, 0.9, 1.3)), hide, 8, 5)
	Shapes.cyl(hs, 0.08, 0.11, 0.2, Shapes.xf(Vector3(0, -0.1, -0.33), Vector3(PI * 0.5 + 0.35, 0, 0)), hide.lightened(0.1), 8)
	Shapes.cyl(hs, 0.085, 0.085, 0.02, Shapes.xf(Vector3(0, -0.13, -0.43), Vector3(PI * 0.5 + 0.35, 0, 0)), Color(0.55, 0.4, 0.38), 8)
	for side in [-1.0, 1.0]:
		Shapes.stick(hs, Vector3(0.08 * side, -0.14, -0.3), Vector3(0.13 * side, -0.02, -0.4), 0.02, 0.006, Color(0.92, 0.88, 0.78), 5)
		Shapes.ball(hs, 0.024, Shapes.xf(Vector3(0.12 * side, 0.06, -0.2)), Color(0.08, 0.04, 0.03), 5, 3, true)
	_part(head_node, Shapes.finish(hs), Vector3.ZERO)
	for side in [-1.0, 1.0]:
		var ear := _pivot(head_node, Vector3(0.14 * side, 0.15, 0.0))
		var es := Shapes.begin()
		Shapes.ball(es, 0.06, Shapes.xf(Vector3(0.02 * side, 0.05, 0), Vector3.ZERO, Vector3(0.8, 1.4, 0.4)), hide, 6, 4)
		_part(ear, Shapes.finish(es), Vector3.ZERO)
		ear.rotation.z = -0.4 * side
		ears.append(ear)
	tail = _pivot(body_node, Vector3(0, 0.15, 0.68))
	var ts := Shapes.begin()
	Shapes.stick(ts, Vector3.ZERO, Vector3(0, -0.2, 0.06), 0.02, 0.01, bristle, 5)
	_part(tail, Shapes.finish(ts), Vector3.ZERO)
	for z in [-0.35, 0.4]:
		for side in [-1.0, 1.0]:
			_leg(rig, Vector3(0.18 * side, 0.42, z), 0.42, 0.08, 0.045, hide.darkened(0.1), Color(0.12, 0.1, 0.09))


# ── 상호작용 ─────────────────────────────────────────

func describe() -> String:
	var label: String = KINDS[kind]["name"]
	if kind == "elephant" and size < 1.0:
		label = "새끼 코끼리"
	if kind == "boar" and mode in ["paw", "charge"]:
		label += " · 들이받으려 해요!"
	elif kind == "badger" and mode in ["growl", "rush", "gnaw"]:
		label += " · 덤벼들어요!"
	elif curl > 0.0:
		label += " · 몸을 숨겼어요" if kind == "turtle" else " · 몸을 공처럼 말았어요"
	return "%s  %d / %d" % [label, health, max_health]


func actions() -> Array[String]:
	return [Controls.hint("attack", "사냥 (창을 던지거나 총을 쓰면 멀리서도)")]


func alive() -> bool:
	return dying <= 0.0


## 총소리나 횃불 같은 큰 소리·불빛. 멧돼지는 성나 들이받으려 하고, 벌꿀오소리는 달려든다.
## 토끼와 사슴(그리고 2.16의 온순한 짐승)은 맞기 전에는 달아나지 않는다(2.11, 사용자 요청).
func scare(_from: Vector3) -> void:
	if dying > 0.0:
		return
	if kind == "boar":
		angry = true
		if mode == "":
			_start_paw()
	elif kind == "badger":
		angry = true
		if mode in ["", "rest"]:
			_start_growl()


## 맞은 모습(번쩍, 움찔, 털, 소리). 참가자 화면에서는 이것만 하고 생명은 방장이 줄인다.
func hit_fx() -> void:
	flinch = 1.0
	flash = 1.0
	Fx.burst(world, global_position + Vector3(0, KINDS[kind]["box"].y * 0.6, 0), "fur")
	world.sound.play_at(world, global_position, "hurt_" + kind, 0.0, 30.0)


## 명중. 쓰러뜨리면 true. by_me: 내가 잡았나(2.17: 방장이 참가자의 사냥을 대신 처리할 때는 거짓)
func hit(damage: int, from: Vector3, by_me: bool = true) -> bool:
	if dying > 0.0:
		return false
	health -= damage
	hit_fx()
	if health <= 0:
		dying = 0.01
		remove_from_group("animal")
		if by_me:
			world.state.stats["hunted"] += 1
		world.on_animal_killed(self, (KINDS[kind]["loot"] as Dictionary).duplicate(), by_me)
		return true
	if kind == "boar":
		angry = true
		if health <= 2:
			mode = ""
			_panic(from, 8.0)
		elif mode == "":
			_start_paw()
	elif kind == "badger":
		# 겁이 없어 거의 다 쓰러질 때까지 덤빈다.
		angry = true
		if health <= 1:
			mode = ""
			_panic(from, 8.0)
		elif mode in ["", "rest"]:
			_start_growl()
	elif KINDS[kind].get("curl", false):
		# 거북이는 등딱지에, 아르마딜로는 공처럼 말아 숨었다가 달아난다.
		if curl <= 0.0:
			world.sound.play_at(world, global_position, "curl_" + kind, -2.0, 22.0)
		curl = rng.randf_range(2.2, 3.4)
		_panic(from, curl + rng.randf_range(4.0, 6.0))
	else:
		_panic(from, rng.randf_range(5.0, 7.5))
	return false


## 겁에 질려 seconds초 동안 이리저리 달아난다. 첫걸음만 맞은 쪽 반대로 튀고,
## 그다음부터는 짧게 달리다 크게 꺾기를 되풀이해 어디로 갈지 종잡을 수 없다.
## (예전처럼 사람과 거리를 재며 곧장 멀어지지 않는다.)
func _panic(from: Vector3, seconds: float) -> void:
	lure = Vector3.INF
	var away := global_position - from
	away.y = 0
	if away.length() > 0.01:
		heading = away.normalized().rotated(Vector3.UP, rng.randf_range(-0.5, 0.5))
	if flee_timer <= 0.0:
		world.sound.play_at(world, global_position, "flee_" + kind, -4.0, 25.0)
	flee_timer = seconds
	leg_timer = rng.randf_range(0.5, 0.9)
	leg_pace = 1.0
	grazing = 0.0


## 2.17 토끼를 밭으로 부른다(방장이나 혼자일 때)
func lure_to(p: Vector3, seconds: float = 45.0) -> void:
	lure = p
	lure_until = t + seconds


## 겁먹은 동안의 다음 한 걸음: 45~150도 꺾고, 빠르기도 조금씩 다르게. 가끔은 잠깐 멈칫한다.
func _next_leg() -> void:
	if leg_pace > 0.0 and rng.randf() < 0.22:
		leg_pace = 0.0
		leg_timer = rng.randf_range(0.18, 0.4)
		return
	var turn := rng.randf_range(PANIC_TURN.x, PANIC_TURN.y) * (1.0 if rng.randf() < 0.5 else -1.0)
	heading = heading.rotated(Vector3.UP, turn).normalized()
	leg_pace = rng.randf_range(0.75, 1.0)
	leg_timer = rng.randf_range(PANIC_LEG.x, PANIC_LEG.y)


# ── 움직임 ───────────────────────────────────────────

func _start_paw() -> void:
	mode = "paw"
	mode_t = 0.9
	charges += 1
	world.sound.play_at(world, global_position, "boar_snort", 2.0, 35.0)


## 2.17 참가자 화면: 방장이 쓰러뜨렸다
func die_remote() -> void:
	if dying > 0.0:
		return
	dying = 0.01
	remove_from_group("animal")
	hit_fx()


func _physics_process(delta: float) -> void:
	t += delta
	if dying > 0.0:
		dying += delta
		rig.rotation.z = minf(PI * 0.5, dying * 4.0)
		rig.position.y = -minf(0.2, dying * 0.2)
		if dying > 6.0:
			rig.scale = Vector3.ONE * maxf(0.01, 1.0 - (dying - 6.0))
		if dying > 7.0:
			queue_free()
		return
	if puppet:
		_follow(delta)
		return
	# 2.17: 함께할 때는 가장 가까운 사람을 본다(방장에게서 멀어도 참가자 곁이면 제대로 움직인다)
	var near: Dictionary = world.nearest_player(global_position)
	var player_pos: Vector3 = near.pos
	target_peer = int(near.peer)
	if far:
		far_skip += 1
		if far_skip < (VERY_FAR_STEP if float(near.dist) > VERY_FAR else FAR_STEP):
			return
		delta *= float(far_skip)
		far_skip = 0
	var info: Dictionary = KINDS[kind]
	var speed := 0.0
	var away := global_position - player_pos
	away.y = 0
	var dist := away.length()
	far = dist > FAR_SIMPLE
	# 방장 곁(지형·나무 충돌이 있는 곳)이 아니면 물리 없이 땅을 따라 움직인다
	loose = target_peer != 1 and world.player_position().distance_to(global_position) > FAR_SIMPLE
	if kind == "boar" and _boar(delta, dist, away):
		return
	if kind == "badger" and _badger(delta, dist, away):
		return
	if curl > 0.0:
		curl -= delta
		flee_timer -= delta
		_move(delta, 0.0)
		return
	if flee_timer > 0.0:
		flee_timer -= delta
		leg_timer -= delta
		if leg_timer <= 0.0:
			_next_leg()
		speed = info.run * leg_pace
	elif lure.is_finite() and t < lure_until:
		# 2.17: 작물 냄새를 맡은 토끼는 밭으로 깡충깡충 간다(닿으면 밭이 갉아먹힌다)
		var to := lure - global_position
		to.y = 0
		grazing = 0.0
		if to.length() > 0.7:
			heading = to.normalized()
			speed = info.walk * 1.3
	else:
		lure = Vector3.INF
		wander_timer -= delta
		if wander_timer <= 0.0:
			wander_timer = rng.randf_range(2.5, 6.0)
			var a := rng.randf() * TAU
			heading = Vector3(cos(a), 0, sin(a))
			grazing = rng.randf_range(1.5, 4.0) if rng.randf() < 0.5 else 0.0
		grazing = maxf(0.0, grazing - delta)
		speed = 0.0 if grazing > 0.0 or wander_timer < 1.2 else info.walk
	_move(delta, speed)


## 멧돼지: 낮에 가까이 오면(또는 맞으면) 땅을 긁고 돌진한다. 이미 처리했으면 true.
func _boar(delta: float, dist: float, away: Vector3) -> bool:
	var day: bool = not world.state.is_night()
	match mode:
		"paw":
			mode_t -= delta
			var to := -away.normalized() if dist > 0.01 else heading
			heading = heading.lerp(to, minf(1.0, delta * 6.0)).normalized()
			_move(delta, 0.0)
			head_node.rotation.x = 0.35 + sin(t * 18.0) * 0.12
			if mode_t <= 0.0:
				mode = "charge"
				mode_t = 2.2
				hit_player = false
				charge_dir = heading
				world.sound.play_at(world, global_position, "boar_charge", 3.0, 40.0)
			return true
		"charge":
			mode_t -= delta
			heading = charge_dir
			_move(delta, KINDS["boar"]["run"])
			if not hit_player and dist < 1.6:
				hit_player = true
				world.strike_player(target_peer, global_position, CHARGE_DAMAGE, "멧돼지에게 들이받혔습니다")
			if mode_t <= 0.0:
				mode = "rest"
				mode_t = 1.6
			return true
		"rest":
			mode_t -= delta
			_move(delta, 0.0)
			if mode_t <= 0.0:
				mode = ""
				if charges >= 3:
					angry = false
					charges = 0
					_panic(world.nearest_player(global_position).pos, 6.0)
			return true
	if flee_timer <= 0.0 and (angry or day) and dist < KINDS["boar"]["sense"] and world.can_reach_player(target_peer, false):
		_start_paw()
		return true
	return false


func _start_growl() -> void:
	mode = "growl"
	mode_t = 0.75
	bites = 0
	world.sound.play_at(world, global_position, "badger_growl", 2.0, 30.0)


## 벌꿀오소리: 가까이 오면(밤낮 없이) 으르렁거리고 달려들어 BITES번까지 문 뒤 물러난다.
## 물러난 뒤 몇 초는 다시 덤비지 않는다. 이미 처리했으면 true.
func _badger(delta: float, dist: float, away: Vector3) -> bool:
	calm = maxf(0.0, calm - delta)
	var to := -away.normalized() if dist > 0.01 else heading
	var can_reach: bool = world.can_reach_player(target_peer, true)
	match mode:
		"growl":
			mode_t -= delta
			heading = heading.lerp(to, minf(1.0, delta * 8.0)).normalized()
			_move(delta, 0.0)
			head_node.rotation.x = -0.25 + sin(t * 30.0) * 0.06
			if mode_t <= 0.0:
				mode = "rush"
				mode_t = 5.0
			return true
		"rush":
			mode_t -= delta
			heading = heading.lerp(to, minf(1.0, delta * 7.0)).normalized()
			_move(delta, KINDS["badger"]["run"])
			if dist < 1.15 and can_reach:
				world.strike_player(target_peer, global_position, BITE_DAMAGE, "벌꿀오소리에게 물렸습니다", 0.35)
				world.sound.play_at(world, global_position, "badger_bite", 2.0, 25.0)
				bites += 1
				mode = "gnaw"
				mode_t = 0.85
			elif mode_t <= 0.0 or dist > 24.0 or not can_reach:
				_badger_rest()
			return true
		"gnaw":
			# 물고 나서 잠깐 뒷걸음질
			mode_t -= delta
			heading = heading.lerp(to, minf(1.0, delta * 6.0)).normalized()
			_move(delta, -1.4 if mode_t > 0.45 else 0.0)
			if mode_t <= 0.0:
				if bites >= BITES:
					_badger_rest()
				else:
					mode = "rush"
					mode_t = 3.0
			return true
		"rest":
			mode_t -= delta
			heading = heading.lerp(-to, minf(1.0, delta * 3.0)).normalized()
			_move(delta, KINDS["badger"]["walk"] * 1.6)
			if mode_t <= 0.0:
				mode = ""
			return true
	if flee_timer <= 0.0 and calm <= 0.0 and dist < (KINDS["badger"]["sense"] * (1.6 if angry else 1.0)) and can_reach:
		_start_growl()
		return true
	return false


func _badger_rest() -> void:
	mode = "rest"
	mode_t = 3.0
	calm = rng.randf_range(7.0, 11.0)
	angry = false


func _move(delta: float, speed: float) -> void:
	var ahead := global_position + heading * 1.6
	var terrain: TerrainField = world.terrain
	if not terrain.inside(ahead.x, ahead.z, 30.0) or terrain.height_at(ahead.x, ahead.z) < TerrainField.WATER_Y + 0.2:
		heading = Vector3(-heading.z, 0, heading.x)
		if mode == "charge":
			mode_t = 0.0
	if far or loose:
		net_speed = absf(speed)
		# 2.18: 동료 곁(방장 화면 밖)에서 움직이는 짐승도 나무·집·바위를 뚫고 지나가지 않게 돌아간다
		if speed != 0.0 and loose and not far and _loose_blocked(global_position + heading * signf(speed) * maxf(0.6, absf(speed) * delta)):
			heading = heading.rotated(Vector3.UP, (PI * 0.5) * (1.0 if rng.randf() < 0.5 else -1.0))
			speed = 0.0
		if speed != 0.0:
			global_position += heading * speed * delta
			global_position.y = terrain.height_at(global_position.x, global_position.z)
			rotation.y = atan2(-heading.x, -heading.z)
		if loose and not far:
			_animate(delta, absf(speed))
		return
	net_speed = absf(speed)
	velocity.x = heading.x * speed
	velocity.z = heading.z * speed
	velocity.y = -9.0 if not is_on_floor() else -1.0
	move_and_slide()
	var ground: float = terrain.height_at(global_position.x, global_position.z)
	if global_position.y < ground - 0.6:
		global_position.y = ground + 0.1
	if absf(speed) > 0.1 or mode in ["paw", "growl"]:
		var cur := -global_transform.basis.z
		var want := Vector3(heading.x, 0, heading.z).normalized()
		var blended := cur.lerp(want, minf(1.0, delta * 8.0))
		if blended.length() > 0.01:
			look_at(global_position + blended, Vector3.UP)
	_animate(delta, absf(speed))


## 2.18: 몸으로 부딪치지 않고 움직일 때(loose) 막히는 곳인지. 서 있는 나무와 집·오두막.
func _loose_blocked(p: Vector3) -> bool:
	var box: Vector3 = KINDS[kind].get("box", Vector3(0.5, 0.5, 1.0))
	var r: float = clampf(maxf(box.x, box.z) * 0.5, 0.2, 1.6)
	for j in world.forest.trees_near(p, r + 0.4):
		if world.forest.standing(j):
			return true
	for c in get_tree().get_nodes_in_group("cabin"):
		var d: Vector3 = c.global_position - p
		if d.x * d.x + d.z * d.z > 64.0:
			continue
		var l: Vector3 = c.global_transform.affine_inverse() * p
		if absf(l.x) < Cabin.HALF + r and absf(l.z) < Cabin.HALF + r:
			return true
	return false


# ── 2.17 함께하기: 방장이 보낸 자리 따라가기 ─────────

## 방장이 보낸 상태. flags: 1 몸 말기, 2 땅 긁기·으르렁, 4 풀 뜯기
func net_state(at: Vector3, yaw: float, spd: float, flags: int, hp: int) -> void:
	if net_target == Vector3.INF or Vector2(at.x - global_position.x, at.z - global_position.z).length() > 25.0:
		global_position = Vector3(at.x, world.terrain.height_at(at.x, at.z), at.z)
		rotation.y = yaw
	net_target = at
	net_yaw = yaw
	net_speed = spd
	curl = 0.6 if flags & 1 else 0.0
	mode = ("paw" if kind == "boar" else "growl") if flags & 2 else ""
	grazing = 1.0 if flags & 4 else 0.0
	health = clampi(hp, 0, max_health)


func net_flags() -> int:
	return (1 if curl > 0.0 else 0) | (2 if mode in ["paw", "growl"] else 0) | (4 if grazing > 0.0 else 0)


func _follow(delta: float) -> void:
	if net_target != Vector3.INF:
		var p := global_position.lerp(Vector3(net_target.x, global_position.y, net_target.z), minf(1.0, delta * 8.0))
		p.y = world.terrain.height_at(p.x, p.z)
		global_position = p
		rotation.y = lerp_angle(rotation.y, net_yaw, minf(1.0, delta * 8.0))
	if mode == "paw" and head_node != null:
		head_node.rotation.x = 0.35 + sin(t * 18.0) * 0.12
	elif mode == "growl" and head_node != null:
		head_node.rotation.x = -0.25 + sin(t * 30.0) * 0.06
	_animate(delta, net_speed)


func _animate(delta: float, speed: float) -> void:
	flinch = maxf(0.0, flinch - delta * 4.0)
	flash = maxf(0.0, flash - delta * 5.0)
	var info: Dictionary = KINDS[kind]
	var rate := 0.0
	if speed > 0.1:
		rate = speed * (2.6 if kind == "rabbit" else float(info.get("stride", 1.6))) / size
	gait += delta * rate
	var amp := clampf(speed / (3.0 * float(info.get("amp", 1.0))), 0.0, 1.0)
	if kind == "rabbit":
		var hop := absf(sin(gait)) * amp
		rig.position.y = hop * (0.22 if speed > 3.0 else 0.08) + flinch * 0.15
		rig.rotation.x = -sin(gait) * 0.25 * amp
		for i in legs.size():
			legs[i].rotation.x = (sin(gait) * 0.9 if i >= 2 else -sin(gait) * 0.6) * amp
	else:
		for i in legs.size():
			var phase := 0.0 if i in [0, 3] else PI
			legs[i].rotation.x = sin(gait + phase) * 0.55 * amp
		rig.position.y = absf(sin(gait)) * 0.05 * amp + flinch * 0.12
	# 풀 뜯기, 귀 움직임, 숨쉬기
	if head_node != null and not (kind == "boar" and mode == "paw") and not (kind == "badger" and mode == "growl"):
		var graze := 0.0
		if grazing > 0.0 and speed < 0.1:
			graze = 1.0
		var want := graze * (0.9 if kind in ["deer", "horse"] else (0.15 if kind == "elephant" else 0.5)) + sin(t * 2.0) * 0.03
		head_node.rotation.x = lerpf(head_node.rotation.x, want, minf(1.0, delta * 3.0))
	for i in ears.size():
		var twitch := sin(t * 1.7 + i * 2.3) * 0.08 + (0.4 if fmod(t + i * 1.3, 4.0) < 0.12 else 0.0)
		if kind == "elephant":
			# 큰 귀를 천천히 부친다.
			ears[i].rotation.y = (sin(t * 1.3 + i * 0.7) * 0.25 + 0.1) * (1.0 if i == 0 else -1.0)
		else:
			ears[i].rotation.x = twitch
	if trunk != null:
		trunk.rotation.x = sin(t * 0.9) * 0.12 + (0.3 if grazing > 0.0 and speed < 0.1 else 0.0)
		trunk.rotation.z = sin(t * 0.6 + 1.0) * 0.08
	if tail != null:
		tail.rotation.x = sin(t * (8.0 if speed > 3.0 else 2.0)) * 0.25
	if body_node != null:
		body_node.scale = Vector3(1.0, 1.0 + sin(t * 2.4) * 0.015, 1.0)
	for m in flash_mats:
		m.emission_enabled = flash > 0.0
		m.emission = Color(1.0, 0.9, 0.8) * flash
	if info.get("curl", false):
		curl_pose = move_toward(curl_pose, 1.0 if curl > 0.0 else 0.0, delta * (6.0 if curl > 0.0 else 2.0))
		AnimalBodies.curl(self, curl_pose)
