extends Node3D
## LAN 동료의 모습: 외투를 입은 사람, 허리에 등불, 머리 위 이름. 받은 위치로 부드럽게 따라간다.

var mate_name := "동료"
var target := Vector3.ZERO
var target_yaw := 0.0
var held := "hand"
var ember := 50.0
var dead := false
var riding := false
var placed := false
var t := 0.0
var body: Node3D
var legs: Array[Node3D] = []
var arms: Array[Node3D] = []
var lamp: OmniLight3D
var lamp_core: MeshInstance3D
var tag: Label3D
var last_pos := Vector3.ZERO


func _ready() -> void:
	add_to_group("mate")
	body = Node3D.new()
	add_child(body)
	var coat := Color(0.36, 0.3, 0.22)
	var dark := Color(0.2, 0.17, 0.14)
	var skin := Color(0.84, 0.64, 0.5)
	var st := Shapes.begin()
	Shapes.cyl(st, 0.2, 0.27, 0.75, Shapes.xf(Vector3(0, 1.12, 0)), coat, 8)
	Shapes.cyl(st, 0.17, 0.2, 0.12, Shapes.xf(Vector3(0, 1.53, 0)), coat.darkened(0.15), 8)
	Shapes.ball(st, 0.15, Shapes.xf(Vector3(0, 1.7, 0)), skin, 8, 6)
	Shapes.cyl(st, 0.04, 0.18, 0.16, Shapes.xf(Vector3(0, 1.86, 0)), dark, 8)
	Shapes.cyl(st, 0.22, 0.22, 0.03, Shapes.xf(Vector3(0, 1.79, 0)), dark, 10)
	Shapes.box(st, Vector3(0.3, 0.06, 0.24), Shapes.xf(Vector3(0, 0.78, 0)), dark)
	var mi := MeshInstance3D.new()
	mi.mesh = Shapes.finish(st)
	mi.material_override = Shapes.material(0.9)
	body.add_child(mi)
	for side in [-1, 1]:
		var leg := Node3D.new()
		leg.position = Vector3(0.1 * side, 0.78, 0)
		body.add_child(leg)
		var ls := Shapes.begin()
		Shapes.stick(ls, Vector3.ZERO, Vector3(0, -0.72, 0), 0.075, 0.06, dark)
		Shapes.box(ls, Vector3(0.11, 0.07, 0.2), Shapes.xf(Vector3(0, -0.75, -0.04)), Color(0.25, 0.18, 0.12))
		var lm := MeshInstance3D.new()
		lm.mesh = Shapes.finish(ls)
		lm.material_override = Shapes.material(0.9)
		leg.add_child(lm)
		legs.append(leg)
		var arm := Node3D.new()
		arm.position = Vector3(0.27 * side, 1.45, 0)
		body.add_child(arm)
		var asr := Shapes.begin()
		Shapes.stick(asr, Vector3.ZERO, Vector3(0.03 * side, -0.58, 0), 0.06, 0.05, coat)
		Shapes.ball(asr, 0.055, Shapes.xf(Vector3(0.03 * side, -0.63, 0)), skin, 6, 4)
		var am := MeshInstance3D.new()
		am.mesh = Shapes.finish(asr)
		am.material_override = Shapes.material(0.9)
		arm.add_child(am)
		arms.append(arm)
	# 허리 등불
	lamp_core = MeshInstance3D.new()
	var core := SphereMesh.new()
	core.radius = 0.07
	core.height = 0.14
	lamp_core.mesh = core
	var cm := StandardMaterial3D.new()
	cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cm.albedo_color = Color(1.0, 0.65, 0.3)
	lamp_core.material_override = cm
	lamp_core.position = Vector3(-0.3, 0.72, -0.05)
	body.add_child(lamp_core)
	lamp = OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.62, 0.3)
	lamp.omni_range = 7.0
	lamp.position = lamp_core.position
	body.add_child(lamp)
	tag = Label3D.new()
	tag.text = mate_name
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position = Vector3(0, 2.25, 0)
	tag.font_size = 40
	tag.pixel_size = 0.006
	tag.outline_size = 10
	tag.modulate = Color(1.0, 0.86, 0.62)
	tag.no_depth_test = true
	add_child(tag)


func describe() -> String:
	return mate_name


func _process(delta: float) -> void:
	t += delta
	if not placed and target != Vector3.ZERO:
		global_position = target
		placed = true
	var before := global_position
	global_position = global_position.lerp(target, minf(1.0, delta * 10.0))
	rotation.y = lerp_angle(rotation.y, target_yaw, minf(1.0, delta * 10.0))
	var speed := (global_position - before).length() / maxf(delta, 0.001)
	body.visible = not riding
	var swing := sin(t * 9.0) * clampf(speed / 4.0, 0.0, 1.0) * 0.6
	if legs.size() == 2:
		legs[0].rotation.x = swing
		legs[1].rotation.x = -swing
		arms[0].rotation.x = -swing * 0.7
		arms[1].rotation.x = swing * 0.7
	if dead:
		body.rotation.x = lerpf(body.rotation.x, -PI * 0.5, minf(1.0, delta * 3.0))
	else:
		body.rotation.x = lerpf(body.rotation.x, 0.0, minf(1.0, delta * 5.0))
	var e := clampf(ember / 100.0, 0.0, 1.0)
	lamp.light_energy = (0.3 + 1.4 * e) * (1.0 + 0.05 * sin(t * 11.0))
	lamp.omni_range = 3.0 + 6.0 * e
	lamp_core.scale = Vector3.ONE * (0.5 + 0.7 * e)
	tag.text = mate_name + ("  (쓰러짐)" if dead else "")
