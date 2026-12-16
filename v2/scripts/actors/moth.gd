extends Node3D
## 불티나비. 불꽃풀 주변을 팔랑이며 날고, 다가오는 발소리에 놀라 달아난다.

var patch: Node3D
var golden := false
var seed_value := 0
var t := 0.0
var noise := FastNoiseLite.new()
var wings: Array[MeshInstance3D] = []
var spook := 0.0
var life := 0.0


func _ready() -> void:
	add_to_group("moth")
	noise.seed = seed_value
	noise.frequency = 0.35
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.0, 0.85, 0.3) if golden else Color(1.0, 0.55, 0.2)
	var body := MeshInstance3D.new()
	var bm := SphereMesh.new()
	bm.radius = 0.035
	bm.height = 0.12
	body.mesh = bm
	body.material_override = glow
	body.rotation.x = PI * 0.5
	add_child(body)
	var wing_mat := StandardMaterial3D.new()
	wing_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wing_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wing_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	wing_mat.albedo_color = Color(1.0, 0.8, 0.35, 0.85) if golden else Color(1.0, 0.45, 0.15, 0.75)
	for side in [-1.0, 1.0]:
		var pivot := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.14, 0.11)
		q.center_offset = Vector3(side * 0.07, 0, 0)
		pivot.mesh = q
		pivot.material_override = wing_mat
		pivot.rotation.x = -PI * 0.5
		add_child(pivot)
		wings.append(pivot)
	var halo := MeshInstance3D.new()
	var hm := QuadMesh.new()
	hm.size = Vector2(0.5, 0.5) * (1.4 if golden else 1.0)
	halo.mesh = hm
	var hmat := Fx.flame_material().duplicate() as ShaderMaterial
	hmat.set_shader_parameter("intensity", 1.1 if golden else 0.7)
	hmat.set_shader_parameter("tint", Color(1.0, 0.8, 0.35) if golden else Color(1.0, 0.45, 0.15))
	halo.material_override = hmat
	add_child(halo)


func _process(delta: float) -> void:
	t += delta
	life += delta
	if not is_instance_valid(patch):
		queue_free()
		return
	var world: Node = patch.world
	var center := patch.global_position + Vector3(0, 1.0, 0)
	var wander := Vector3(noise.get_noise_2d(t, 0.0), noise.get_noise_2d(0.0, t) * 0.4, noise.get_noise_2d(t, 50.0)) * 3.2
	var target := center + wander
	var player: Vector3 = world.player_position()
	var dist := global_position.distance_to(player + Vector3(0, 1.0, 0))
	if world.state.running and dist < 5.0:
		spook = 2.5
	spook = maxf(0.0, spook - delta)
	if spook > 0.0:
		var away := (global_position - player).normalized()
		target = global_position + away * 3.0 + Vector3(0, 1.0, 0)
	global_position = global_position.lerp(target, minf(1.0, delta * (2.5 if spook > 0.0 else 0.9)))
	var flap := sin(t * 28.0) * 0.9
	if wings.size() == 2:
		wings[0].rotation.z = flap
		wings[1].rotation.z = -flap
	if world.state.daylight() > 0.65 and life > 5.0:
		queue_free()


func describe() -> String:
	return "황금 불티나비" if golden else "불티나비"


func actions() -> Array[String]:
	return [Controls.hint("attack", "잠자리채 휘두르기 (달리면 달아나요)")]
