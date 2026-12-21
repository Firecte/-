extends Node3D
## 밤의 그림자 두 종류.
## 서리귀(frost): 어둠 속에서 다가와 체온을 빼앗는다. 등불 빛 안쪽과 모닥불 둘레에는 못 들어온다.
##   불씨가 약해지면(25 아래) 빛을 뚫고 달려들어 생명을 깎는다.
## 재귀(ash): 모닥불을 노린다. 불가에 붙어 재를 덮어 불을 꺼뜨리고, 불이 없으면 등불의 불씨를 빨아 간다.
## 둘 다 횃불을 휘두르거나 창·총에 맞으면 흩어져 사라진다. 맨손은 통과한다.
## 2.18: 너무 약했다(사용자 의견) → 더 빠르고, 더 가까이 오고, 여러 번 맞아야 흩어진다(HP).
##   맞으면 뒤로 튕겨 나갔다가 다시 온다. 불씨가 45 아래면 달려들어 할퀸다.

const SPEED := 3.5
const TOUCH := 1.8
const LIGHT_RESPECT := 0.45
const CHILL_RADIUS := 5.0
const CHILL_MAX := 12.0
const LUNGE_EMBER := 45.0
const LUNGE_DAMAGE := 9.0
## 흩어지기까지 맞아야 하는 힘(횃불 1, 찌르기 1.5, 던진 창 2, 총 3)
const HP := {"frost": 3.0, "ash": 2.0}
const SMOTHER_RATE := 5.0
const LEECH_RATE := 2.0

var world: Node
var kind := "frost"
var mat: ShaderMaterial
var core_mat: StandardMaterial3D
var fade := 0.0
var t := 0.0
var eyes: Array[MeshInstance3D] = []
var arms: Array[Node3D] = []
var parts: Array[ShaderMaterial] = []
var whisper: AudioStreamPlayer3D
var banished := false
var banish_dir := Vector3.ZERO
var lunge_cd := 3.0
var lunge_t := 0.0
var lunge_dir := Vector3.ZERO
var target_fire: Node = null
var smothering := false
var leeching := false
var hp := 3.0
## 맞고 뒤로 튕겨 나가는 중(초)
var recoil_t := 0.0
var recoil_dir := Vector3.ZERO
var flash := 0.0


func _ready() -> void:
	add_to_group("frost")
	add_to_group("wraith")
	hp = float(HP.get(kind, 3.0))
	var ash := kind == "ash"
	var tint := Color(1.0, 0.36, 0.12) if ash else Color(0.55, 0.82, 1.0)
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/wraith.gdshader")
	mat.set_shader_parameter("height", 2.3)
	mat.set_shader_parameter("tint", tint)
	core_mat = StandardMaterial3D.new()
	core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.albedo_color = Color(0.03, 0.03, 0.04, 0.0) if ash else Color(0.02, 0.05, 0.1, 0.0)
	core_mat.cull_mode = BaseMaterial3D.CULL_BACK
	# 길고 마른 몸: 바깥 빛 테두리(가산)와 안쪽 어두운 속
	var robe := CylinderMesh.new()
	robe.top_radius = 0.14
	robe.bottom_radius = 0.5
	robe.height = 2.3
	robe.radial_segments = 18
	robe.rings = 10
	robe.cap_top = false
	robe.cap_bottom = false
	_add(robe, mat, Vector3(0, 1.25, 0))
	var inner := CylinderMesh.new()
	inner.top_radius = 0.11
	inner.bottom_radius = 0.36
	inner.height = 2.0
	inner.radial_segments = 12
	_add(inner, core_mat, Vector3(0, 1.3, 0))
	# 앞으로 숙인 길쭉한 두건과 깊은 얼굴 구멍
	var hood := SphereMesh.new()
	hood.radius = 0.24
	hood.height = 0.78
	hood.radial_segments = 14
	hood.rings = 8
	var hood_mat := mat.duplicate() as ShaderMaterial
	hood_mat.set_shader_parameter("tatter", 0.0)
	parts.append(hood_mat)
	var h := _add(hood, hood_mat, Vector3(0, 2.5, -0.06))
	h.rotation.x = -0.4
	var face := SphereMesh.new()
	face.radius = 0.17
	face.height = 0.5
	_add(face, core_mat, Vector3(0, 2.45, -0.16)).rotation.x = -0.4
	# 머리 위 얼음 가시(서리귀) / 갈라진 숯 뿔(재귀)
	var crown_mat := StandardMaterial3D.new()
	crown_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	crown_mat.albedo_color = Color(0.7, 0.92, 1.0) if not ash else Color(0.25, 0.08, 0.04)
	crown_mat.emission_enabled = true
	crown_mat.emission = tint * (0.8 if not ash else 0.6)
	for k in 5:
		var a := (float(k) - 2.0) * 0.38
		var spike := CylinderMesh.new()
		spike.top_radius = 0.0
		spike.bottom_radius = 0.035
		spike.height = 0.32 + (0.16 if k == 2 else 0.0) - absf(k - 2.0) * 0.04
		spike.radial_segments = 4
		var s := _add(spike, crown_mat, Vector3(sin(a) * 0.19, 2.86 - absf(a) * 0.08, -0.02 + cos(a) * 0.04))
		s.rotation = Vector3(-0.25, 0, -a * 0.9)
	# 가늘게 찢어진 두 눈
	var eye_mat := StandardMaterial3D.new()
	eye_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	eye_mat.albedo_color = Color(0.85, 0.98, 1.0) if not ash else Color(1.0, 0.55, 0.2)
	for side in [-1.0, 1.0]:
		var em := BoxMesh.new()
		em.size = Vector3(0.11, 0.018, 0.02)
		var eye := _add(em, eye_mat, Vector3(side * 0.075, 2.47, -0.33))
		eye.rotation.z = -0.35 * side
		eyes.append(eye)
	# 길고 마른 팔과 세 갈래 발톱
	for side in [-1.0, 1.0]:
		var shoulder := Node3D.new()
		shoulder.position = Vector3(side * 0.24, 2.05, -0.1)
		add_child(shoulder)
		var am := CylinderMesh.new()
		am.top_radius = 0.07
		am.bottom_radius = 0.025
		am.height = 1.0
		am.radial_segments = 8
		am.cap_top = false
		am.cap_bottom = false
		var arm := MeshInstance3D.new()
		arm.mesh = am
		arm.material_override = mat
		arm.position = Vector3(0, -0.5, 0)
		arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shoulder.add_child(arm)
		for c in 3:
			var claw := CylinderMesh.new()
			claw.top_radius = 0.0
			claw.bottom_radius = 0.012
			claw.height = 0.3
			claw.radial_segments = 4
			var cm := MeshInstance3D.new()
			cm.mesh = claw
			cm.material_override = crown_mat
			cm.position = Vector3((c - 1) * 0.035, -1.12, 0.02)
			cm.rotation = Vector3(0.2, 0, (c - 1) * 0.25)
			cm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			shoulder.add_child(cm)
		shoulder.rotation = Vector3(1.0, 0.0, side * 0.25)
		arms.append(shoulder)
	var trail := Fx.sparks(0.6)
	var fm := trail.process_material.duplicate() as ParticleProcessMaterial
	if ash:
		fm.color_ramp = Fx.gradient([[0.0, Color(1.0, 0.45, 0.15, 0.9)], [1.0, Color(0.2, 0.2, 0.2, 0.0)]])
		fm.gravity = Vector3(0, 0.8, 0)
	else:
		fm.color_ramp = Fx.gradient([[0.0, Color(0.7, 0.9, 1.0, 0.9)], [1.0, Color(0.4, 0.6, 1.0, 0.0)]])
		fm.gravity = Vector3(0, -0.3, 0)
	trail.process_material = fm
	trail.position.y = 1.2
	add_child(trail)
	if world != null and world.sound != null:
		whisper = world.sound.loop_3d(self, "whisper" if not ash else "ash_hiss", -10.0, 16.0)


func _add(mesh: Mesh, m: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func describe() -> String:
	return "재귀 · 모닥불을 노려요" if kind == "ash" else "서리귀"


func actions() -> Array[String]:
	return ["횃불을 휘두르거나 창·총으로 쫓아내요"]


## 빛과 불을 피해 플레이어에게 다가갈 다음 위치를 계산한다. 테스트에서도 쓴다.
## fires의 각 원소는 Vector4(x, y, z, 반경)이다.
static func step_toward(pos: Vector3, target: Vector3, light_radius: float, fires: Array, dt: float) -> Vector3:
	var to := target - pos
	to.y = 0
	var dist := to.length()
	var hold := light_radius * LIGHT_RESPECT
	var move := Vector3.ZERO
	if dist > 0.01:
		var dir := to / dist
		if dist > hold:
			move = dir * minf(SPEED * dt, dist - hold)
		else:
			move = -dir * SPEED * 0.8 * dt
		# 정면으로만 오지 않고 둘레를 맴돈다.
		move += Vector3(-dir.z, 0, dir.x) * SPEED * 0.25 * dt
	for f in fires:
		var away := pos - Vector3(f.x, f.y, f.z)
		away.y = 0
		var d := away.length()
		var keep: float = f.w * 1.6
		if d < keep and d > 0.01:
			move += away / d * SPEED * 2.0 * dt * (1.0 - d / keep + 0.3)
	return pos + move


## 서리귀가 이 거리에 있을 때 초당 빼앗는 체온.
static func chill_at(dist: float) -> float:
	if dist >= CHILL_RADIUS:
		return 0.0
	return CHILL_MAX * (1.0 - dist / CHILL_RADIUS)


## 2.18: power만큼 맞는다. 다 맞으면 흩어지고, 아니면 뒤로 튕겨 나간다.
func hurt(from: Vector3, power: float) -> void:
	if banished:
		return
	hp -= power
	if hp <= 0.0:
		banish(from)
		return
	var away := global_position - from
	away.y = 0
	recoil_dir = away.normalized() if away.length() > 0.01 else Vector3.FORWARD
	recoil_t = 0.4
	lunge_t = 0.0
	lunge_cd = maxf(lunge_cd, 2.0)
	flash = 1.0
	world.sound.play_at(world, global_position + Vector3(0, 1.5, 0), "wraith_lunge", -4.0, 30.0)
	Fx.burst(world, global_position + Vector3(0, 1.4, 0), "frost" if kind == "frost" else "ash")


## 쫓겨나 흩어진다.
func banish(from: Vector3) -> void:
	if banished:
		return
	banished = true
	var away := global_position - from
	away.y = 0
	banish_dir = away.normalized() if away.length() > 0.01 else Vector3.FORWARD
	world.state.stats["banished"] = int(world.state.stats.get("banished", 0)) + 1
	world.tutorial_event("banish")
	world.sound.play_at(world, global_position + Vector3(0, 1.5, 0), "wraith_banish", 2.0, 40.0)
	Fx.burst(world, global_position + Vector3(0, 1.4, 0), "frost" if kind == "frost" else "ash")


func _process(delta: float) -> void:
	t += delta
	var night: bool = world.state.is_night()
	var want_fade := 1.0 if night and not banished else 0.0
	fade = move_toward(fade, want_fade, delta * (1.5 if banished else 0.5))
	flash = maxf(0.0, flash - delta * 3.0)
	mat.set_shader_parameter("fade", minf(1.0, fade * (1.0 - flash * 0.6)))
	for pm in parts:
		pm.set_shader_parameter("fade", fade)
	core_mat.albedo_color.a = 0.75 * fade if kind == "ash" else 0.35 * fade
	for i in arms.size():
		var reach := 1.0 + (0.5 if lunge_t > 0.0 else 0.0)
		arms[i].rotation.x = reach + sin(t * 1.3 + i * 1.7) * 0.12
	if whisper != null:
		whisper.volume_db = lerpf(-40.0, -8.0, fade)
	for e in eyes:
		e.visible = fade > 0.3
	if fade <= 0.0 and (not night or banished):
		queue_free()
		return
	if banished:
		global_position += banish_dir * 7.0 * delta + Vector3(0, delta * 1.5, 0)
		return
	if recoil_t > 0.0:
		recoil_t -= delta
		var rp: Vector3 = world.keep_out_of_cabins(global_position + recoil_dir * 7.0 * delta)
		rp.y = world.terrain.height_at(rp.x, rp.z) + 0.3
		global_position = rp
		return
	smothering = false
	leeching = false
	var player: Vector3 = world.player_position()
	var p := global_position
	if kind == "ash":
		p = _ash_step(delta, player)
	else:
		p = step_toward(global_position, player, world.state.light_radius(), world.fire_sources(), delta)
		lunge_cd = maxf(0.0, lunge_cd - delta)
		var dist := Vector2(player.x - p.x, player.z - p.z).length()
		if lunge_t > 0.0:
			lunge_t -= delta
			p += lunge_dir * 11.0 * delta
			if dist < 1.3 and lunge_t > 0.0 and not world.indoors():
				lunge_t = 0.0
				world.player_struck(global_position, LUNGE_DAMAGE, "서리귀의 손톱에 할퀴였습니다")
		elif lunge_cd <= 0.0 and world.state.ember < LUNGE_EMBER and dist < 7.0 and fade > 0.8 and not world.indoors():
			lunge_t = 0.6
			lunge_cd = 5.5
			lunge_dir = Vector3(player.x - p.x, 0, player.z - p.z).normalized()
			world.sound.play_at(world, p + Vector3(0, 1.6, 0), "wraith_lunge", 4.0, 30.0)
	# 2.19: 벽을 세운 집 안으로는 들어오지 못한다
	p = world.keep_out_of_cabins(p)
	p.y = world.terrain.height_at(p.x, p.z) + sin(t * 1.7) * 0.12
	global_position = p
	var look := player
	if kind == "ash" and target_fire != null and is_instance_valid(target_fire):
		look = target_fire.global_position
	look.y = global_position.y
	if global_position.distance_to(look) > 0.1:
		look_at(look, Vector3.UP)


## 재귀: 가장 가까운 타는 모닥불로 가서 덮는다. 불이 없으면 플레이어의 불씨를 빨아 간다.
func _ash_step(delta: float, player: Vector3) -> Vector3:
	if target_fire == null or not is_instance_valid(target_fire) or not target_fire.lit():
		target_fire = null
		var best := 80.0
		for f in world.fires.get_children():
			if f.lit():
				var d := (f.global_position as Vector3).distance_to(player)
				if d < best:
					best = d
					target_fire = f
	var goal := player
	if target_fire != null:
		goal = target_fire.global_position
	var to := goal - global_position
	to.y = 0
	var dist := to.length()
	var p := global_position
	var stop := 1.2 if target_fire != null else maxf(2.0, world.state.light_radius() * 0.3)
	if dist > stop:
		p += to / dist * minf(SPEED * 0.9 * delta, dist - stop)
	if target_fire != null and dist < 1.8:
		smothering = true
		target_fire.smother(SMOTHER_RATE * delta)
	elif target_fire == null and Vector2(player.x - p.x, player.z - p.z).length() < 3.2 and not world.indoors():
		leeching = true
		world.state.ember = maxf(0.0, world.state.ember - LEECH_RATE * delta)
	return p


func chill() -> float:
	if kind != "frost" or fade < 0.4 or banished or world.indoors():
		return 0.0
	return chill_at(global_position.distance_to(world.player_position())) * fade
