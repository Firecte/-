extends Node3D
## 1인칭 양손. 처음엔 맨손으로 줍고, 꺾고, 친다. 만든 도구는 오른손에, 횃불은 왼손에 든다.
## 1.6처럼 맨손 동작은 왼손과 오른손이 번갈아 나간다. 등불은 왼쪽 허리에 차고 다니고,
## 연료를 넣을 때는 왼손이 허리로 내려간다.

const SKIN := Color(0.84, 0.64, 0.5)
const SLEEVE := Color(0.4, 0.33, 0.24)
const CUFF := Color(0.52, 0.36, 0.22)
## 소매가 시작하는 곳. 카메라 앞쪽 아래(화면 밖)에 두어 소매가 굵은 관처럼 화면을 가리지 않게 한다.
const SHOULDER_R := Vector3(0.27, -0.47, -0.04)
const SHOULDER_L := Vector3(-0.27, -0.47, -0.04)

var right := {}
var left := {}
var items := {}
var torch_node: Node3D
var torch_flame: GPUParticles3D
var torch_light: OmniLight3D
var held := "hand"
var shown_tool := ""
var temp_tool := ""
var temp_timer := 0.0
var anim := ""
var anim_t := 1.0
var anim_len := 0.4
var anim_side := 1
var next_side := 1
var aim := 0.0
var aiming := false
var windup := 0.0
var winding := false
var reload_t := 0.0
var step := 0.0
var bob := 0.0
var t := 0.0
var torch_lit := false
var driving := false
var fishing := false
## 2.18 수영: 들고 있던 것을 넣고 두 팔로 물을 젓는다
var swimming := false
## 아래를 내려다보면 두 손을 비켜 허리 등불이 보이게 한다 (0~1).
var look_down := 0.0
var skin_mat: StandardMaterial3D
var sleeve_mat: StandardMaterial3D
var cuff_mat: StandardMaterial3D


func _ready() -> void:
	skin_mat = _mat(SKIN, 0.75)
	sleeve_mat = _mat(SLEEVE, 0.95)
	cuff_mat = _mat(CUFF, 0.9)
	right = _make_hand(1)
	left = _make_hand(-1)
	_build_items()
	_build_torch()
	_no_shadow(self)


## 고른 캐릭터(Characters)의 손·소매 색으로 바꾼다.
func set_look(id: String) -> void:
	var d := Characters.info(id)
	if skin_mat == null:
		return
	skin_mat.albedo_color = d["skin"]
	sleeve_mat.albedo_color = d["coat"]
	cuff_mat.albedo_color = d["trim"]


func _mat(c: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


## 2.18: 손·소매·든 도구는 따로 층(HAND_LAYER)에 두어 손에 든 횃불 빛이 바로 곁의 팔을 하얗게 태우지 않게 한다
## (전에는 팔이 너무 밝아 번짐이 화면 왼쪽을 덮었다). 해·달·등불은 그대로 손을 비춘다.
const HAND_LAYER := 1 << 19


func _no_shadow(n: Node) -> void:
	for c in n.get_children():
		if c is GeometryInstance3D:
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if c is MeshInstance3D:
				c.layers = HAND_LAYER
		_no_shadow(c)


func _piece(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	m.rotation = rot
	parent.add_child(m)
	return m


## 손 하나: 손목(root) 아래에 손바닥, 손가락 네 개(마디 둘), 엄지. 소매는 어깨에서 손목까지 늘어난다.
func _make_hand(side: int) -> Dictionary:
	var root := Node3D.new()
	add_child(root)
	_piece(root, _box(Vector3(0.088, 0.034, 0.1)), skin_mat, Vector3(0, 0, -0.045))
	_piece(root, _box(Vector3(0.08, 0.04, 0.05)), skin_mat, Vector3(0, -0.004, 0.005))
	var fingers: Array = []
	for k in 4:
		var base := Node3D.new()
		base.position = Vector3((k - 1.5) * 0.021, 0.003, -0.094)
		root.add_child(base)
		_piece(base, _box(Vector3(0.018, 0.021, 0.046)), skin_mat, Vector3(0, 0, -0.021))
		var tip := Node3D.new()
		tip.position = Vector3(0, 0, -0.044)
		base.add_child(tip)
		_piece(tip, _box(Vector3(0.017, 0.019, 0.036 - absf(k - 1.5) * 0.004)), skin_mat, Vector3(0, 0, -0.016))
		fingers.append([base, tip])
	var thumb := Node3D.new()
	thumb.position = Vector3(-0.046 * side, -0.004, -0.02)
	thumb.rotation = Vector3(0, 0.75 * side, 0)
	root.add_child(thumb)
	_piece(thumb, _box(Vector3(0.022, 0.022, 0.052)), skin_mat, Vector3(0, 0, -0.024))
	var cuff := CylinderMesh.new()
	cuff.top_radius = 0.052
	cuff.bottom_radius = 0.055
	cuff.height = 0.05
	cuff.radial_segments = 8
	_piece(root, cuff, cuff_mat, Vector3(0, 0, 0.045), Vector3(PI * 0.5, 0, 0))
	var sleeve := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.046
	sm.bottom_radius = 0.056
	sm.height = 1.0
	sm.radial_segments = 8
	sleeve.mesh = sm
	sleeve.material_override = sleeve_mat
	add_child(sleeve)
	var grip := Node3D.new()
	grip.position = Vector3(0, -0.005, -0.06)
	root.add_child(grip)
	return {"root": root, "fingers": fingers, "thumb": thumb, "sleeve": sleeve, "grip": grip, "side": side,
		"pos": Vector3(0.24 * side, -0.32, -0.46), "rot": Vector3.ZERO, "curl": 0.8}


# ── 손에 드는 물건 ───────────────────────────────────

func _build_items() -> void:
	# 2.18: 도구 모양은 ToolMeshes에서(동료 아바타와 같이 쓴다). 잠자리채·삽·괭이·바구니도 손에 든다.
	for id in ["axe", "pickaxe", "spear", "gun", "knife", "rod", "net", "shovel", "hoe", "basket"]:
		var mi := MeshInstance3D.new()
		mi.mesh = ToolMeshes.mesh(id)
		mi.material_override = Shapes.material(0.7, 0.1 if id == "gun" else 0.0)
		mi.visible = false
		right.grip.add_child(mi)
		if id == "gun":
			mi.position = Vector3(0, 0.0, 0.05)
			mi.rotation = Vector3(0, 0, 0)
			var muzzle := Node3D.new()
			muzzle.name = "Muzzle"
			muzzle.position = Vector3(0, 0.045, -0.66)
			mi.add_child(muzzle)
		else:
			mi.rotation = Vector3(0, 0, PI * 0.5)
		if id == "rod":
			var tip := Node3D.new()
			tip.name = "Tip"
			tip.position = Vector3(0, 1.5, 0)
			mi.add_child(tip)
		items[id] = mi


func _build_torch() -> void:
	torch_node = Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = ToolMeshes.mesh("torch")
	mi.material_override = Shapes.material(0.9)
	torch_node.add_child(mi)
	# 2.18: 불꽃을 작고 촘촘하게(눈앞을 덜 가리게)
	# 전역 좌표 입자는 노드 크기를 따르지 않아 불꽃 한 장이 0.5m 넘게 커져 화면을 덮었다 → 손 좌표로 작게
	torch_flame = Fx.flame(0.16)
	torch_flame.amount = 14
	torch_flame.position = Vector3(0, 0.38, 0)
	torch_flame.local_coords = true
	torch_node.add_child(torch_flame)
	# 빛은 손이 아니라 앞쪽 땅을 비춘다(손 층은 빼고)
	torch_light = OmniLight3D.new()
	torch_light.light_color = Color(1.0, 0.6, 0.3)
	torch_light.omni_range = 11.0
	torch_light.light_energy = 1.5
	torch_light.shadow_enabled = false
	torch_light.light_cull_mask = 0xFFFFF & ~HAND_LAYER
	torch_light.position = Vector3(-0.2, 0.25, -0.9)
	add_child(torch_light)
	torch_node.rotation = Vector3(0, 0, -PI * 0.5)
	torch_node.visible = false
	left.grip.add_child(torch_node)


func torch_tip() -> Vector3:
	return torch_flame.global_position


func muzzle() -> Vector3:
	return items["gun"].get_node("Muzzle").global_position


func rod_tip() -> Vector3:
	return items["rod"].get_node("Tip").global_position


func set_held(id: String) -> void:
	if held == id:
		return
	held = id
	anim = "raise"
	anim_t = 0.0
	anim_len = 0.28


## 맨손(자동) 상태에서 도구를 잠깐 꺼내 쓴다.
func use_tool_briefly(id: String, secs: float = 1.4) -> void:
	temp_tool = id
	temp_timer = maxf(secs, 1.4)


# ── 동작 ─────────────────────────────────────────────

func _start(name: String, length: float, side: int = 1) -> void:
	anim = name
	anim_t = 0.0
	anim_len = length
	anim_side = side


func busy() -> bool:
	return anim != "" and anim_t < 1.0


## 맨손 치기: 왼손과 오른손이 번갈아 나간다.
func punch() -> void:
	_start("punch", 0.32, next_side)
	next_side = -next_side


## 줍기: 손을 앞아래로 뻗어 쥔다. 맨손이면 번갈아.
func grab() -> void:
	var side := next_side
	if _right_busy():
		side = -1
	else:
		next_side = -next_side
	_start("grab", 0.38, side)


## 2.14: 곁가지를 두 손으로 잡아 아래로 꺾는다 (뻗기 → 쥐기 → 확 당기기 → 가져오기)
func snap_branch() -> void:
	_start("snap", 0.62, 1)


## long: 2.18 나무 베기처럼 크게 들어 올렸다 내려친다
func chop(long: bool = false) -> void:
	_start("chop_big" if long else "chop", 0.82 if long else 0.42, 1)


## 2.18 돌칼 찌르기
func stab() -> void:
	_start("stab", 0.3, 1)


func thrust() -> void:
	_start("thrust", 0.34, 1)


func throw_spear() -> void:
	winding = false
	_start("throw", 0.36, 1)


func fire() -> void:
	_start("fire", 0.3, 1)


func torch_swing() -> void:
	_start("torch", 0.4, -1)


func feed() -> void:
	_start("feed", 0.55, -1)


func eat() -> void:
	_start("eat", 0.6, 1 if not _right_busy() else -1)


func start_reload(seconds: float) -> void:
	reload_t = seconds


func _right_busy() -> bool:
	return _tool_now() != ""


func _tool_now() -> String:
	if swimming and not driving:
		return ""
	if fishing:
		return "rod"
	if temp_timer > 0.0 and temp_tool != "":
		return temp_tool
	if held in ["axe", "pickaxe", "spear", "gun", "knife", "rod", "net", "shovel", "hoe", "basket"]:
		return held
	return ""


# ── 매 프레임 자세 ───────────────────────────────────

func _process(delta: float) -> void:
	t += delta
	temp_timer = maxf(0.0, temp_timer - delta)
	reload_t = maxf(0.0, reload_t - delta)
	if anim != "":
		anim_t = minf(1.0, anim_t + delta / anim_len)
		if anim_t >= 1.0:
			anim = ""
	aim = move_toward(aim, 1.0 if aiming else 0.0, delta * 5.0)
	windup = move_toward(windup, 1.0 if winding else 0.0, delta * 3.0)
	var tool := _tool_now()
	for id in items:
		items[id].visible = id == tool
	var torch_out := held == "torch" and not (swimming and not driving)
	torch_node.visible = torch_out
	torch_flame.emitting = torch_out and torch_lit
	torch_light.visible = torch_out and torch_lit
	if torch_light.visible:
		torch_light.light_energy = 1.5 + 0.25 * sin(t * 13.0) + 0.15 * sin(t * 31.0)
	var r := _right_pose(tool)
	var l := _left_pose(tool)
	if swimming and not driving and anim == "":
		r = _swim_pose(1)
		l = _swim_pose(-1)
	if look_down > 0.0 and not driving and aim < 0.5 and anim == "":
		r[0] += Vector3(0.06, -0.14, 0.12) * look_down
		l[0] += Vector3(-0.1, -0.2, 0.14) * look_down
	_apply(right, r, delta)
	_apply(left, l, delta)


## 2.18 평영: 앞으로 뻗고 → 바깥으로 벌려 → 가슴으로 당긴다. 움직이지 않을 때는 작게 젓는다.
func _swim_pose(side: int) -> Array:
	var keys := [
		[Vector3(0.09, -0.34, -0.36), Vector3(0.25, 0.0, -0.35)],
		[Vector3(0.07, -0.27, -0.74), Vector3(-0.15, 0.0, -0.2)],
		[Vector3(0.44, -0.31, -0.52), Vector3(0.0, 0.6, -0.95)],
		[Vector3(0.21, -0.43, -0.3), Vector3(0.35, 0.3, -0.6)],
	]
	var strength := 0.35 + 0.65 * bob
	var ph := fmod(t * (0.75 + 0.35 * bob), 1.0) * keys.size()
	var i := int(ph)
	var f := _ease(ph - i)
	var a: Array = keys[i]
	var b: Array = keys[(i + 1) % keys.size()]
	var rest := Vector3(0.16, -0.36, -0.5)
	var p: Vector3 = rest.lerp((a[0] as Vector3).lerp(b[0], f), strength)
	var r: Vector3 = (a[1] as Vector3).lerp(b[1], f)
	if side < 0:
		p.x = -p.x
		r.y = -r.y
		r.z = -r.z
	return [p + Vector3(0, sin(t * 1.7) * 0.01, 0), r, 0.25]


func _sway() -> Vector3:
	return Vector3(cos(step * 0.5) * 0.012, -absf(sin(step)) * 0.016, 0) * bob + Vector3(0, sin(t * 1.3) * 0.004, 0)


## 오른손 목표 자세: [위치, 회전, 주먹 쥔 정도]
func _right_pose(tool: String) -> Array:
	var p := Vector3(0.24, -0.33, -0.47)
	var r := Vector3(0.15, 0.25, -PI * 0.5)
	var curl := 0.85
	if driving:
		return [Vector3(0.17, -0.36, -0.5), Vector3(0.6, 0.2, -PI * 0.5), 1.0]
	if tool == "":
		p = Vector3(0.23, -0.34, -0.46)
		r = Vector3(0.1, 0.12, -0.25)
	elif tool == "gun":
		p = Vector3(0.18, -0.24, -0.34).lerp(Vector3(0.05, -0.155, -0.32), aim)
		r = Vector3(0.0, 0.0, -0.1).lerp(Vector3(0.0, 0.07, 0.0), aim)
		if reload_t > 0.0:
			p += Vector3(0.05, -0.14, 0.04)
			r.x -= 0.5
	elif tool == "spear":
		p = Vector3(0.25, -0.3, -0.36)
		r = Vector3(-1.25, 0.08, -PI * 0.5)
		if windup > 0.0:
			p = p.lerp(Vector3(0.3, -0.05, 0.02), windup)
			r = r.lerp(Vector3(-1.45, 0.0, -PI * 0.5), windup)
	elif tool == "axe" or tool == "pickaxe":
		# 머리를 앞으로 기울여 든다. (x 회전이 +면 머리가 카메라 쪽으로 와서 화면을 가린다)
		p = Vector3(0.28, -0.37, -0.45)
		r = Vector3(-0.32, 0.22, -PI * 0.5)
	elif tool == "rod" or tool == "net":
		p = Vector3(0.2, -0.3, -0.42)
		r = Vector3(-0.85, 0.12, -PI * 0.5)
	elif tool == "knife":
		# 2.18 돌칼: 날을 앞으로, 낮게
		p = Vector3(0.25, -0.36, -0.46)
		r = Vector3(-0.55, 0.18, -PI * 0.5)
	elif tool == "shovel" or tool == "hoe":
		p = Vector3(0.27, -0.38, -0.44)
		r = Vector3(-0.5, 0.2, -PI * 0.5)
	elif tool == "basket":
		p = Vector3(0.24, -0.42, -0.46)
		r = Vector3(0.1, 0.2, -0.2)
	var k := _ease(anim_t)
	match anim:
		"raise":
			p += Vector3(0, -0.35, 0.05) * (1.0 - k)
		"punch":
			if anim_side == 1:
				var hit := sin(anim_t * PI)
				p = p.lerp(Vector3(0.06, -0.15, -0.76), hit)
				r = r.lerp(Vector3(0.0, 0.0, -0.15), hit)
				curl = 1.0
		"grab":
			if anim_side == 1:
				var reach := sin(anim_t * PI)
				p = p.lerp(Vector3(0.1, -0.62, -0.62), reach)
				r = r.lerp(Vector3(-0.9, 0.0, -0.2), reach)
				curl = 0.15 if anim_t < 0.55 else 1.0
		"snap":
			var reach := smoothstep(0.0, 0.22, anim_t) * (1.0 - smoothstep(0.72, 1.0, anim_t))
			var pull := smoothstep(0.3, 0.42, anim_t) * (1.0 - smoothstep(0.62, 0.95, anim_t))
			p = p.lerp(Vector3(0.1, -0.12, -0.64), reach) + Vector3(0.02, -0.2, 0.1) * pull
			r = r.lerp(Vector3(0.45, 0.1, -0.35), reach) + Vector3(-0.85, 0.0, 0.15) * pull
			curl = 0.2 if anim_t < 0.2 else 1.0
		"chop":
			# 뒤로 들었다가(0~0.35) 앞아래로 내려친다(0.35~0.6) 뒤 돌아온다.
			var up := smoothstep(0.0, 0.3, anim_t) * (1.0 - smoothstep(0.32, 0.55, anim_t))
			var down := smoothstep(0.32, 0.55, anim_t) * (1.0 - smoothstep(0.7, 1.0, anim_t))
			p += Vector3(0.04, 0.26, 0.12) * up + Vector3(-0.17, -0.1, -0.28) * down
			r += Vector3(1.0, 0.0, 0.0) * up + Vector3(-1.9, 0.0, 0.25) * down
		"chop_big":
			# 2.18: 어깨 위로 크게 들어 올렸다가(0~0.44) 힘껏 내려친다(0.44~0.6). 잠깐 멈췄다 돌아온다.
			var up2 := smoothstep(0.0, 0.42, anim_t) * (1.0 - smoothstep(0.44, 0.6, anim_t))
			var down2 := smoothstep(0.44, 0.6, anim_t) * (1.0 - smoothstep(0.8, 1.0, anim_t))
			p += Vector3(0.02, 0.34, 0.16) * up2 + Vector3(-0.2, -0.12, -0.3) * down2
			r += Vector3(1.25, 0.1, 0.1) * up2 + Vector3(-2.0, 0.0, 0.3) * down2
		"stab":
			var hit3 := sin(anim_t * PI)
			p += Vector3(-0.08, 0.06, -0.36) * hit3
			r += Vector3(-0.3, 0.0, 0.0) * hit3
		"thrust":
			var hit2 := sin(anim_t * PI)
			p += Vector3(-0.12, 0.08, -0.42) * hit2
		"throw":
			var fwd := smoothstep(0.0, 0.35, anim_t) * (1.0 - smoothstep(0.6, 1.0, anim_t))
			p = Vector3(0.3, -0.05, 0.02).lerp(Vector3(0.1, -0.2, -0.7), fwd)
			r = Vector3(-1.45, 0.0, -PI * 0.5).lerp(Vector3(-1.9, 0.0, -PI * 0.5), fwd)
			curl = lerpf(1.0, 0.1, fwd)
		"fire":
			var kick := (1.0 - anim_t) * (1.0 - anim_t)
			p += Vector3(0, 0.03, 0.09) * kick
			r += Vector3(0.28, 0, 0) * kick
		"eat":
			if anim_side == 1:
				var lift := sin(anim_t * PI)
				p = p.lerp(Vector3(0.03, -0.16, -0.2), lift)
				r = r.lerp(Vector3(0.9, 0.0, -0.6), lift)
				curl = 0.7
	p += _sway()
	return [p, r, curl]


func _left_pose(tool: String) -> Array:
	var p := Vector3(-0.23, -0.34, -0.46)
	var r := Vector3(0.1, -0.12, 0.25)
	var curl := 0.85
	if driving:
		return [Vector3(-0.17, -0.36, -0.5), Vector3(0.6, -0.2, PI * 0.5), 1.0]
	if held == "torch":
		# 2.18: 왼쪽 아래로 내리고 바깥으로 살짝 기울여 들어 눈앞을 가리지 않게
		p = Vector3(-0.38, -0.4, -0.52)
		r = Vector3(0.32, -0.1, PI * 0.5 + 0.38)
	elif tool == "gun":
		p = Vector3(0.12, -0.25, -0.62).lerp(Vector3(-0.02, -0.15, -0.6), aim)
		r = Vector3(0.0, 0.0, 0.5)
		if reload_t > 0.0:
			var ram := 0.5 + 0.5 * sin(t * 9.0)
			p = Vector3(0.0, -0.12 + ram * 0.06, -0.72)
			r = Vector3(-0.8, 0.0, 0.4)
	elif tool == "spear":
		p = Vector3(0.12, -0.27, -0.62)
		r = Vector3(-1.2, 0.0, PI * 0.5)
		if windup > 0.0:
			p = p.lerp(Vector3(-0.2, -0.22, -0.55), windup)
			r = r.lerp(Vector3(0.3, 0.0, 0.4), windup)
			curl = lerpf(1.0, 0.3, windup)
	elif tool == "axe" or tool == "pickaxe":
		p = Vector3(-0.2, -0.36, -0.5)
	var k := _ease(anim_t)
	match anim:
		"raise":
			if held == "torch":
				p += Vector3(0, -0.35, 0.05) * (1.0 - k)
		"punch":
			if anim_side == -1:
				var hit := sin(anim_t * PI)
				p = p.lerp(Vector3(-0.06, -0.15, -0.76), hit)
				r = r.lerp(Vector3(0.0, 0.0, 0.15), hit)
				curl = 1.0
		"grab":
			if anim_side == -1:
				var reach := sin(anim_t * PI)
				p = p.lerp(Vector3(-0.1, -0.62, -0.62), reach)
				r = r.lerp(Vector3(-0.9, 0.0, 0.2), reach)
				curl = 0.15 if anim_t < 0.55 else 1.0
		"snap":
			var reach2 := smoothstep(0.0, 0.22, anim_t) * (1.0 - smoothstep(0.72, 1.0, anim_t))
			var pull2 := smoothstep(0.3, 0.42, anim_t) * (1.0 - smoothstep(0.62, 0.95, anim_t))
			p = p.lerp(Vector3(-0.06, -0.08, -0.7), reach2) + Vector3(-0.02, -0.18, 0.1) * pull2
			r = r.lerp(Vector3(0.45, -0.1, 0.35), reach2) + Vector3(-0.85, 0.0, -0.15) * pull2
			curl = 0.2 if anim_t < 0.2 else 1.0
		"chop":
			var down := smoothstep(0.32, 0.55, anim_t) * (1.0 - smoothstep(0.7, 1.0, anim_t))
			p += Vector3(0.12, 0.02, -0.16) * down
		"chop_big":
			var up3 := smoothstep(0.0, 0.42, anim_t) * (1.0 - smoothstep(0.44, 0.6, anim_t))
			var down3 := smoothstep(0.44, 0.6, anim_t) * (1.0 - smoothstep(0.8, 1.0, anim_t))
			p += Vector3(0.08, 0.12, 0.08) * up3 + Vector3(0.14, 0.0, -0.2) * down3
		"thrust":
			p += Vector3(-0.05, 0.05, -0.36) * sin(anim_t * PI)
		"torch":
			var arc := sin(anim_t * PI)
			p += Vector3(0.3, 0.12, -0.2) * arc
			r += Vector3(-0.6, 0.0, -0.6) * arc
		"feed":
			# 왼쪽 허리의 등불로 손을 내려 연료를 넣는다.
			var down2 := sin(anim_t * PI)
			p = p.lerp(Vector3(-0.2, -0.78, -0.12), down2)
			r = r.lerp(Vector3(-1.2, 0.0, 0.3), down2)
			curl = 0.3 if anim_t < 0.6 else 0.9
		"eat":
			if anim_side == -1:
				var lift := sin(anim_t * PI)
				p = p.lerp(Vector3(-0.03, -0.16, -0.2), lift)
				r = r.lerp(Vector3(0.9, 0.0, 0.6), lift)
	if held == "torch" and torch_lit:
		p += Vector3(sin(t * 2.0) * 0.004, sin(t * 2.7) * 0.004, 0)
	p += _sway()
	return [p, r, curl]


func _ease(x: float) -> float:
	return x * x * (3.0 - 2.0 * x)


func _apply(hand: Dictionary, pose: Array, delta: float) -> void:
	var speed := 22.0 if anim != "" else 12.0
	var a := minf(1.0, delta * speed)
	hand.pos = (hand.pos as Vector3).lerp(pose[0], a)
	hand.rot = (hand.rot as Vector3).lerp(pose[1], a)
	hand.curl = lerpf(hand.curl, pose[2], a)
	var root: Node3D = hand.root
	root.position = hand.pos
	root.rotation = hand.rot
	for f in hand.fingers:
		f[0].rotation.x = -hand.curl * 1.35
		f[1].rotation.x = -hand.curl * 1.55
	(hand.thumb as Node3D).rotation.x = -hand.curl * 0.6
	var shoulder: Vector3 = SHOULDER_R if hand.side == 1 else SHOULDER_L
	var wrist: Vector3 = root.transform * Vector3(0, 0, 0.07)
	var d := wrist - shoulder
	var length := d.length()
	if length < 0.01:
		return
	var up := d / length
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	var fwd := side.cross(up).normalized()
	var sleeve: MeshInstance3D = hand.sleeve
	sleeve.transform = Transform3D(Basis(side, up * length, fwd), (shoulder + wrist) * 0.5)
