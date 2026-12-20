extends Node3D
## LAN 동료의 모습: 동료가 고른 캐릭터(Characters), 허리에 등불, 머리 위 이름. 받은 위치로 부드럽게 따라간다.

var mate_name := "동료"
var character := "dodam"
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
var lamp_pos := Vector3(-0.3, 0.72, -0.05)
## 2.17 맞았을 때 잠깐 움찔(내 화면에서 맞힌 것을 보여 준다)
var flinch_t := 0.0
## 2.17 이 사람의 색(이름표·지도 표시가 같은 색)
var color := Color(1.0, 0.86, 0.62)
## 2.17 말하는 중(음성 대화)
var talking := false
## 2.18 손에 든 것(내 1인칭과 같은 모양 ToolMeshes). 횃불은 왼손, 나머지는 오른손.
var held_node: Node3D
var shown_held := "-"
var torch_light: OmniLight3D
## 2.18 물에 떠서 헤엄치는 중(받은 위치가 물 아래면)
var swimming := false


func _ready() -> void:
	add_to_group("mate")
	_build_body()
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
	lamp_core.position = lamp_pos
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
	tag.pixel_size = 0.0042  # 2.13: 이름·캐릭터가 함께 나와 길어져서 조금 작게
	tag.outline_size = 10
	tag.modulate = _tag_color()
	tag.no_depth_test = true
	add_child(tag)


func _build_body() -> void:
	var made := Characters.build_body(character)
	body = made["root"]
	add_child(body)
	legs = made["legs"]
	arms = made["arms"]
	lamp_pos = made["lamp"]


## 동료가 다른 캐릭터를 골랐으면 몸을 새로 만든다 (등불은 옮겨 단다).
func set_character(id: String) -> void:
	id = Characters.valid(id)
	if id == character:
		return
	character = id
	if body == null:
		return
	var old := body
	_build_body()
	shown_held = "-"
	if lamp_core != null:
		lamp_core.reparent(body, false)
		lamp_core.position = lamp_pos
	if lamp != null:
		lamp.reparent(body, false)
		lamp.position = lamp_pos
	body.rotation = old.rotation
	old.queue_free()


func describe() -> String:
	return mate_name


## 2.18: 손에 든 것을 새로 단다
func _refresh_held() -> void:
	shown_held = held
	if held_node != null:
		held_node.queue_free()
		held_node = null
	if torch_light != null:
		torch_light.queue_free()
	torch_light = null
	if not ToolMeshes.HELD.has(held) or arms.size() < 2:
		return
	var torch := held == "torch"
	var arm: Node3D = arms[0] if torch else arms[1]
	var side := -1.0 if torch else 1.0
	held_node = Node3D.new()
	held_node.position = Vector3(0.03 * side, -0.62, 0)
	# 손잡이에서 앞위로 뻗게(팔이 내려 있으면 도구 끝이 앞을 본다)
	held_node.rotation = Vector3(-PI * 0.12 if torch else -PI * 0.22, 0, 0) if held != "gun" else Vector3(0.0, 0, 0)
	arm.add_child(held_node)
	var m := MeshInstance3D.new()
	m.mesh = ToolMeshes.mesh(held)
	m.material_override = Shapes.material(0.85)
	m.scale = Vector3.ONE * 1.15
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	held_node.add_child(m)
	if torch:
		var top := Vector3(0, ToolMeshes.tip("torch") * 1.15, 0)
		var flame := Fx.flame(0.2)
		flame.position = top
		flame.amount = 14
		flame.local_coords = true
		held_node.add_child(flame)
		# 빛은 몸에서 조금 떨어진 앞위에 둔다(제 옷을 하얗게 태우지 않게)
		torch_light = OmniLight3D.new()
		torch_light.light_color = Color(1.0, 0.6, 0.3)
		torch_light.omni_range = 8.0
		torch_light.light_energy = 1.0
		torch_light.shadow_enabled = false
		torch_light.position = Vector3(-0.3, 1.9, -0.8)
		add_child(torch_light)


func _tag_color() -> Color:
	return color.lerp(Color.WHITE, 0.25)


## 2.17: 내가 맞혔을 때
func flinch() -> void:
	flinch_t = 0.3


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
	# 2.18: 물 아래로 받은 자리면 헤엄친다(몸을 눕혀 물 위로, 팔로 젓고 발을 찬다)
	swimming = not dead and not riding and target.y < TerrainField.WATER_Y - 0.9
	if held != shown_held:
		_refresh_held()
	if held_node != null:
		held_node.visible = not swimming
		if torch_light != null:
			torch_light.light_energy = (1.0 + 0.15 * sin(t * 13.0)) if not swimming else 0.0
	if legs.size() == 2:
		legs[0].rotation.x = swing
		legs[1].rotation.x = -swing
		arms[0].rotation.x = -swing * 0.7
		arms[1].rotation.x = swing * 0.7
		# 든 팔은 앞으로 조금 들고 덜 흔든다
		if held_node != null and not swimming:
			var i := 0 if held == "torch" else 1
			arms[i].rotation.x = 0.55 + arms[i].rotation.x * 0.3
		if swimming:
			var stroke := sin(t * 3.2)
			arms[0].rotation.x = 2.2 + stroke * 0.9
			arms[1].rotation.x = 2.2 + stroke * 0.9
			arms[0].rotation.z = -0.4 - stroke * 0.5
			arms[1].rotation.z = 0.4 + stroke * 0.5
			legs[0].rotation.x = sin(t * 6.4) * 0.35
			legs[1].rotation.x = -sin(t * 6.4) * 0.35
		else:
			arms[0].rotation.z = 0.0
			arms[1].rotation.z = 0.0
	if dead:
		body.rotation.x = lerpf(body.rotation.x, -PI * 0.5, minf(1.0, delta * 3.0))
		body.position.y = lerpf(body.position.y, 0.0, minf(1.0, delta * 5.0))
	elif swimming:
		body.rotation.x = lerpf(body.rotation.x, -1.3, minf(1.0, delta * 4.0))
		body.position.y = lerpf(body.position.y, 1.0, minf(1.0, delta * 4.0))
	else:
		body.rotation.x = lerpf(body.rotation.x, 0.0, minf(1.0, delta * 5.0))
		body.position.y = lerpf(body.position.y, 0.0, minf(1.0, delta * 5.0))
	if flinch_t > 0.0:
		flinch_t = maxf(0.0, flinch_t - delta)
		body.rotation.x += sin(flinch_t * 30.0) * 0.12
		tag.modulate = _tag_color().lerp(Color(1.0, 0.3, 0.25), flinch_t / 0.3)
	elif tag.modulate != _tag_color():
		tag.modulate = _tag_color()
	var e := clampf(ember / 100.0, 0.0, 1.0)
	lamp.light_energy = (0.3 + 1.4 * e) * (1.0 + 0.05 * sin(t * 11.0))
	lamp.omni_range = 3.0 + 6.0 * e
	lamp_core.scale = Vector3.ONE * (0.5 + 0.7 * e)
	tag.text = "%s · %s" % [mate_name, Characters.info(character)["name"]] + ("  (쓰러짐)" if dead else "") + ("\n(말하는 중)" if talking else "")
