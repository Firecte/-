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
	if legs.size() == 2:
		legs[0].rotation.x = swing
		legs[1].rotation.x = -swing
		arms[0].rotation.x = -swing * 0.7
		arms[1].rotation.x = swing * 0.7
	if dead:
		body.rotation.x = lerpf(body.rotation.x, -PI * 0.5, minf(1.0, delta * 3.0))
	else:
		body.rotation.x = lerpf(body.rotation.x, 0.0, minf(1.0, delta * 5.0))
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
