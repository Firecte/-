class_name StandingTorch
extends StaticBody3D
## 2.18 바닥에 꽂은 횃불. 손에 든 횃불처럼 타고(비가 오면 빨리), 둘레를 밝히며 밤 짐승이 다가오지 못한다.
## 바라보고 E로 다시 뽑는다. 몸은 지나다닐 수 있고(충돌 층 8, 밭과 같다), 조준 광선만 닿는다.
## 함께하기: 꽂기·뽑기는 사건(torch_plant / torch_take)으로 모두에게 알린다. 자리로 찾는다.

const LAYER := 8
## 밤 짐승이 피하는 반경(m). 손에 든 횃불(2.5)보다 조금 넓다.
const RADIUS := 3.2
const SCALE := 1.7

var world: Node
var time_left := SurvivalState.TORCH_SECONDS
var flame: GPUParticles3D
var light: OmniLight3D
var t := 0.0


func _ready() -> void:
	add_to_group("standing_torch")
	collision_layer = LAYER
	collision_mask = 0
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.3, 1.0, 0.3)
	col.shape = box
	col.position = Vector3(0, 0.5, 0)
	add_child(col)
	var m := MeshInstance3D.new()
	m.mesh = ToolMeshes.mesh("torch")
	m.material_override = Shapes.material(0.85)
	m.scale = Vector3.ONE * SCALE
	m.position = Vector3(0, 0.12, 0)
	add_child(m)
	# 땅에 박힌 자리에 흙을 조금 돋운다
	var st := Shapes.begin()
	Shapes.ball(st, 0.12, Shapes.xf(Vector3(0, 0.0, 0), Vector3.ZERO, Vector3(1.4, 0.35, 1.4)), Color(0.32, 0.24, 0.16), 6, 3)
	var mound := MeshInstance3D.new()
	mound.mesh = Shapes.finish(st)
	mound.material_override = Shapes.material(0.95)
	add_child(mound)
	var top := Vector3(0, 0.12 + ToolMeshes.tip("torch") * SCALE + 0.04, 0)
	flame = Fx.flame(0.26)
	flame.position = top
	flame.amount = 16
	flame.local_coords = true
	add_child(flame)
	light = OmniLight3D.new()
	light.light_color = Color(1.0, 0.62, 0.3)
	light.omni_range = 8.0
	light.shadow_enabled = false
	light.position = top + Vector3(0, 0.15, 0)
	add_child(light)


func describe() -> String:
	return "꽂아 둔 횃불 · %d초 남음" % int(time_left)


func actions() -> Array[String]:
	return [Controls.hint("use", "뽑아 들기")]


func lit() -> bool:
	return time_left > 0.0


func _process(delta: float) -> void:
	t += delta
	var rain := 0.0
	if world != null and world.weather != null:
		rain = clampf(world.weather.rain, 0.0, 1.0)
		# 2.19: 지붕 아래(집·오두막 안)에 꽂은 횃불은 비를 맞지 않는다
		if rain > 0.0 and _roofed():
			rain = 0.0
	time_left = maxf(0.0, time_left - delta * (1.0 + rain))
	if time_left <= 0.0:
		flame.emitting = false
		light.visible = false
		# 다 탄 횃불은 잠깐 뒤 사라진다
		if time_left <= 0.0 and t > 0.0:
			set_process(false)
			get_tree().create_timer(3.0, false).timeout.connect(queue_free)
		return
	light.light_energy = (1.6 + 0.25 * sin(t * 13.0) + 0.15 * sin(t * 31.0)) * clampf(time_left / 20.0, 0.3, 1.0)


var _roof_t := 0.0
var _roof := false


## 지붕 아래인가(집을 짓거나 부술 수 있으니 2초마다 다시 본다)
func _roofed() -> bool:
	if _roof_t <= 0.0:
		_roof_t = 2.0
		_roof = world.cabin_at(global_position + Vector3(0, 0.5, 0)) != null
	_roof_t -= get_process_delta_time()
	return _roof
