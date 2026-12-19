extends Node3D
## 베고 있는 나무 한 그루. 도끼질마다 줄기에 쐐기 홈이 깊어지고, 다 베면 쓰러진다.
## 쓰러지는 방향, 망설이는 시간, 속도, 비틀림, 튕김, 구르기, 미끄러짐은 나무마다 다르다.
## 쓰러진 줄기는 도끼로 몇 번 더 쳐서 통나무로 자른다.

enum Phase { STANDING, LEANING, FALLING, SETTLING, FALLEN, SPLIT }

## 줄기 모양(물체 좌표): 밑동 반지름, 꼭대기 반지름, 높이. forest의 나무 메시와 같다.
const TRUNKS := [Vector3(0.26, 0.12, 6.0), Vector3(0.24, 0.13, 4.4), Vector3(0.3, 0.1, 5.2)]
const CUT_Y := 0.55
const NOTCH_H := 0.34

var forest: Node
var index := 0
var kind := 0
var tree_scale := 1.0
var yaw := 0.0
var leaf_color := Color.WHITE
var hp_max := 4
var hp := 4
var phase := Phase.STANDING
var fall_dir := Vector3.FORWARD
var notch_dir := Vector3.FORWARD
var hinge: Node3D
var visual: MeshInstance3D
var notch_face: MeshInstance3D
var cut_cap: MeshInstance3D
var params := {}
var theta := 0.0
var omega := 0.0
var t := 0.0
var land_theta := PI * 0.5
var twist := 0.0
var roll := 0.0
var slide := 0.0
var shake := 0.0
var split_hits := 0
var split_need := 2
var log_body: StaticBody3D
var fade := 1.0

static var _face_mat: ShaderMaterial


func setup(forest_node: Node, i: int, tree_kind: int, s: float, y_rot: float, leaf: Color, mesh: Mesh, hits: int) -> void:
	forest = forest_node
	index = i
	kind = tree_kind
	tree_scale = s
	yaw = y_rot
	leaf_color = leaf
	hp_max = hits
	hp = hits
	if _face_mat == null:
		_face_mat = ShaderMaterial.new()
		_face_mat.shader = load("res://shaders/notch_face.gdshader")
	hinge = Node3D.new()
	add_child(hinge)
	visual = MeshInstance3D.new()
	visual.mesh = mesh
	hinge.add_child(visual)
	visual.set_instance_shader_parameter("solo_leaf", Color(leaf.r, leaf.g, leaf.b, 1.0))
	var tr: Vector3 = TRUNKS[kind]
	visual.set_instance_shader_parameter("notch_geo", Vector4(CUT_Y, NOTCH_H, _radius_at(CUT_Y), 0.0))
	notch_face = MeshInstance3D.new()
	notch_face.material_override = _face_mat
	notch_face.set_instance_shader_parameter("trunk", Vector4(tr.x, tr.y, tr.z, 0.0))
	visual.add_child(notch_face)
	cut_cap = MeshInstance3D.new()
	cut_cap.mesh = _cap_mesh(CUT_Y, _radius_at(CUT_Y) * 1.02)
	cut_cap.material_override = _face_mat
	cut_cap.set_instance_shader_parameter("trunk", Vector4(tr.x * 1.05, tr.y * 1.05, tr.z, 0.0))
	cut_cap.visible = false
	visual.add_child(cut_cap)
	_place_visual()
	# 나무마다 다른 쓰러짐: 같은 나무는 같은 시드로 늘 같은 모습
	var r := RandomNumberGenerator.new()
	r.seed = hash(Vector3i(i, forest.world.world_seed if forest.world != null else 0, 7))
	var a := r.randf() * TAU
	fall_dir = Vector3(sin(a), 0, cos(a))
	params = {
		"hesitate": r.randf_range(0.35, 1.4),
		"lean": r.randf_range(0.04, 0.11),
		"speed": r.randf_range(0.8, 1.3),
		"twist": r.randf_range(-0.55, 0.55),
		"bounce": r.randf_range(0.12, 0.38),
		"roll": r.randf_range(-0.5, 0.5),
		"slide": r.randf_range(0.0, 0.7),
		"shudder": r.randf_range(0.0, 1.0),
		"curve": r.randf_range(-0.25, 0.25),
	}


func _radius_at(y: float) -> float:
	var tr: Vector3 = TRUNKS[kind]
	return lerpf(tr.x, tr.y, clampf(y / tr.z, 0.0, 1.0))


func height() -> float:
	return (TRUNKS[kind] as Vector3).z * tree_scale + (2.4 if kind != 2 else 0.6) * tree_scale


## 서 있는 동안은 경첩 없이 제자리에 둔다.
func _place_visual() -> void:
	hinge.position = Vector3.ZERO
	hinge.basis = Basis()
	visual.position = Vector3.ZERO
	visual.basis = Basis(Vector3.UP, yaw).scaled(Vector3.ONE * tree_scale)


## 도끼질 한 번. from은 도끼를 든 사람의 위치. 다 베면 true.
func chop(from: Vector3) -> bool:
	if phase != Phase.STANDING:
		return false
	hp -= 1
	shake = 1.0
	if hp == hp_max - 1:
		# 첫 도끼질 방향으로 홈을 판다 (물체 좌표로 바꿔 둔다)
		var to := from - global_position
		to.y = 0
		notch_dir = to.normalized() if to.length() > 0.01 else Vector3.FORWARD
	var local := notch_dir.rotated(Vector3.UP, -yaw)
	var depth := _radius_at(CUT_Y) * 1.7 * (1.0 - float(hp) / hp_max)
	visual.set_instance_shader_parameter("notch", Vector4(local.x, depth, local.z, 0.0))
	notch_face.mesh = _notch_mesh(local, depth)
	if hp <= 0:
		_start_lean()
		return true
	return false


func _start_lean() -> void:
	phase = Phase.LEANING
	t = 0.0
	var r := _radius_at(CUT_Y)
	var hinge_local := Vector3(0, CUT_Y, 0) * tree_scale + fall_dir * r * tree_scale
	hinge.position = hinge_local
	visual.position = -hinge_local
	visual.set_instance_shader_parameter("notch", Vector4(0.0, 0.0, 0.0, 1.0))
	notch_face.visible = false
	cut_cap.visible = true
	# 땅의 기울기에 따라 닿는 각도가 달라진다.
	var tip: Vector3 = global_position + fall_dir * height() * 0.7
	var dh: float = forest.terrain.height_at(tip.x, tip.z) - global_position.y
	land_theta = clampf(PI * 0.5 - atan2(dh, height() * 0.7) + 0.04, 1.15, 1.95)
	theta = 0.0
	omega = 0.0
	forest.on_cut_through(index, self)


func _process(delta: float) -> void:
	t += delta
	shake = maxf(0.0, shake - delta * 3.5)
	match phase:
		Phase.STANDING:
			if shake > 0.0:
				var wob := sin(t * 38.0) * 0.012 * shake
				hinge.basis = Basis(Vector3(notch_dir.z, 0, -notch_dir.x), wob)
		Phase.LEANING:
			# 삐걱대며 조금씩 기운다. 망설이는 동안 떨기도 한다.
			var k := clampf(t / params["hesitate"], 0.0, 1.0)
			theta = params["lean"] * smoothstep(0.0, 1.0, k)
			theta += sin(t * 23.0) * 0.006 * params["shudder"] * (1.0 - k)
			_apply()
			if k >= 1.0:
				phase = Phase.FALLING
				omega = 0.05
				forest.on_fall_start(index, self)
		Phase.FALLING:
			var g := 1.5 * 9.81 / maxf(2.0, height()) * pow(params["speed"], 2.0)
			omega += g * sin(maxf(theta, 0.02)) * delta
			theta += omega * delta
			var p := clampf(theta / land_theta, 0.0, 1.0)
			twist = params["twist"] * p * p
			if theta >= land_theta:
				theta = land_theta
				omega = -omega * params["bounce"]
				phase = Phase.SETTLING
				t = 0.0
				forest.on_landed(index, self, global_position + _dir_now() * height() * 0.75)
			_apply()
		Phase.SETTLING:
			# 한두 번 튕기고, 옆으로 구르며, 밑동이 그루터기에서 미끄러진다.
			# 땅 쪽(θ가 커지는 쪽)으로 다시 끌려 내려온다.
			omega += 9.0 * delta
			theta += omega * delta
			if theta >= land_theta:
				theta = land_theta
				omega = -omega * 0.3
			theta = maxf(theta, land_theta - 0.35)
			var s := clampf(t / 0.9, 0.0, 1.0)
			roll = params["roll"] * smoothstep(0.0, 1.0, s)
			slide = params["slide"] * smoothstep(0.0, 1.0, s)
			_apply()
			if (t > 1.1 and absf(omega) < 0.25 and theta >= land_theta - 0.01) or t > 2.5:
				theta = land_theta
				phase = Phase.FALLEN
				_apply()
				_make_log_body()
		Phase.FALLEN:
			if shake > 0.0:
				hinge.position.y += sin(t * 40.0) * 0.004 * shake
		Phase.SPLIT:
			fade = maxf(0.0, fade - delta * 2.5)
			visual.scale = Vector3.ONE * maxf(0.001, fade)
			if fade <= 0.0:
				queue_free()


func _dir_now() -> Vector3:
	return fall_dir.rotated(Vector3.UP, params["curve"] * clampf(theta / land_theta, 0.0, 1.0))


func _apply() -> void:
	var d := _dir_now()
	var axis := Vector3.UP.cross(d).normalized()
	hinge.basis = Basis(axis, theta) * Basis(Vector3.UP, twist + roll)
	var base_hinge := Vector3(0, CUT_Y, 0) * tree_scale + fall_dir * _radius_at(CUT_Y) * tree_scale
	hinge.position = base_hinge + d * slide


func _make_log_body() -> void:
	log_body = StaticBody3D.new()
	log_body.set_script(load("res://scripts/world/fallen_log_body.gd"))
	log_body.tree = self
	var col := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = maxf(0.22, _radius_at(1.0) * tree_scale)
	shape.height = height() * 0.85
	col.shape = shape
	log_body.add_child(col)
	add_child(log_body)
	var d := _dir_now()
	var mid: Vector3 = hinge.position + d * shape.height * 0.5
	mid.y = maxf(mid.y, shape.radius)
	log_body.position = mid
	log_body.basis = Basis(Vector3.UP.cross(d).normalized(), PI * 0.5)


func describe() -> String:
	return "쓰러진 %s · 통나무로 자르기 %d/%d" % [forest.KIND_NAMES[kind], split_hits, split_need]


func actions() -> Array[String]:
	return [Controls.hint("attack", "도끼로 통나무 자르기") if forest.world.state.has_tool("axe") else "도끼가 있어야 자를 수 있어요"]


## 쓰러진 줄기를 도끼로 친다. 다 자르면 true.
## by_me가 거짓이면 LAN 동료가 자른 것: 통나무는 똑같이 떨어지지만 내 기록·임무에는 세지 않는다.
func split_hit(by_me: bool = true) -> bool:
	if phase != Phase.FALLEN:
		return false
	split_hits += 1
	shake = 1.0
	if split_hits >= split_need:
		phase = Phase.SPLIT
		if log_body != null:
			log_body.queue_free()
			log_body = null
		forest.on_split(index, self, by_me)
		return true
	return false


## 줄기를 따라 놓인 점들: 통나무가 떨어질 자리
func trunk_points(n: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var d := _dir_now()
	var start: Vector3 = global_position + hinge.position + d * slide
	for k in n:
		var p := start + d * height() * (0.15 + 0.6 * float(k) / maxf(1.0, n - 1))
		out.append(p)
	return out


# ── 메시 ─────────────────────────────────────────────

## 쐐기 홈의 두 면(아래는 평평, 위는 비스듬). 물체 좌표에서 만들고 셰이더가 줄기 밖을 지운다.
func _notch_mesh(dir: Vector3, depth: float) -> ArrayMesh:
	var r := _radius_at(CUT_Y)
	var side := Vector3(-dir.z, 0, dir.x) * (r * 1.3)
	var apex := Vector3(0, CUT_Y, 0) + dir * (r - depth)
	var outer := Vector3(0, CUT_Y, 0) + dir * (r * 1.25)
	var top_outer := outer + Vector3(0, NOTCH_H * (r * 1.25 - (r - depth)) / maxf(depth, 0.001), 0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var quads := [
		[apex - side, apex + side, outer + side, outer - side],
		[apex - side, apex + side, top_outer + side, top_outer - side],
	]
	for q in quads:
		st.add_vertex(q[0])
		st.add_vertex(q[1])
		st.add_vertex(q[2])
		st.add_vertex(q[0])
		st.add_vertex(q[2])
		st.add_vertex(q[3])
	st.generate_normals()
	return st.commit()


func _cap_mesh(y: float, r: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 6:
		var a0 := float(k) / 6.0 * TAU
		var a1 := float(k + 1) / 6.0 * TAU
		st.add_vertex(Vector3(0, y, 0))
		st.add_vertex(Vector3(sin(a1) * r, y, cos(a1) * r))
		st.add_vertex(Vector3(sin(a0) * r, y, cos(a0) * r))
	st.generate_normals()
	return st.commit()
