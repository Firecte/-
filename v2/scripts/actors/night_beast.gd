extends Node3D
## 2.18 새 밤 짐승 두 종류(서리귀·재귀 말고). 둘 다 "wraith" 무리에 들어 횃불·창·총으로 쫓아낸다.
## 어스름이리(wolf): 두세 마리가 떼로 와서 빛 가장자리를 빙빙 돌다가, 한 마리씩 뛰어들어 문다.
##   모닥불 곁에서는 뛰어들지 못하고, 맞으면 물러났다가 다시 온다(두 번 맞으면 흩어진다).
## 홀림불(wisp): 푸른 도깨비불. 빛을 좋아해 등불 곁으로 둥실 떠와 불씨를 빨아 간다.
##   한 번만 맞아도 터지지만 이리저리 피해 다닌다. 모닥불 불길은 싫어한다.
## 노드 위치는 땅 높이(맞히기 판정이 서리귀와 같게), 몸은 그 위에 그린다.
## 2.19: 벽을 세운 집 안으로는 들어오지 못하고, 플레이어가 집 안에 있으면 물거나 불씨를 빨지 못한다.

const WOLF_SPEED := 4.6
const WOLF_DASH := 12.0
const WOLF_BITE := 8.0
## 빛 반경의 이만큼 떨어져 돈다
const WOLF_RESPECT := 0.8
const WISP_SPEED := 2.4
## 홀림불이 곁에 있을 때 초당 빼앗는 불씨
const WISP_DRAIN := 3.0
const WISP_REACH := 2.4
const HP := {"wolf": 2.0, "wisp": 1.0}
const NAMES := {"wolf": "어스름이리", "wisp": "홀림불"}

var world: Node
var kind := "wolf"
var t := 0.0
var fade := 0.0
var hp := 2.0
var banished := false
var banish_dir := Vector3.ZERO
var recoil_t := 0.0
var recoil_dir := Vector3.ZERO
var dash_t := 0.0
var dash_cd := 4.0
var dash_dir := Vector3.ZERO
## 빙빙 도는 방향(+1/-1)
var orbit := 1.0
var draining := false
var body: Node3D
var mats: Array[StandardMaterial3D] = []
var legs: Array[Node3D] = []
var tail: Node3D
var head: Node3D
var light: OmniLight3D
var loop: AudioStreamPlayer3D
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group("wraith")
	add_to_group("night_beast")
	hp = float(HP.get(kind, 1.0))
	rng.seed = hash([get_instance_id(), kind])
	orbit = 1.0 if rng.randf() < 0.5 else -1.0
	dash_cd = rng.randf_range(3.0, 7.0)
	body = Node3D.new()
	add_child(body)
	if kind == "wisp":
		_build_wisp()
	else:
		_build_wolf()


func _mat(c: Color, glow: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 1.0
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if glow > 0.0:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.emission_enabled = true
		m.emission = Color(c.r, c.g, c.b)
		m.emission_energy_multiplier = glow
	mats.append(m)
	return m


func _part(mesh: Mesh, m: Material, pos: Vector3, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent != null else body).add_child(mi)
	return mi


## 어스름이리: 그을음처럼 검은 늑대, 숯불처럼 붉은 눈, 등줄기에서 연기가 피어오른다.
func _build_wolf() -> void:
	var fur := _mat(Color(0.05, 0.05, 0.07, 0.0))
	var dark := _mat(Color(0.03, 0.03, 0.04, 0.0))
	var eye := _mat(Color(1.0, 0.35, 0.12, 0.0), 3.0)
	var torso := CapsuleMesh.new()
	torso.radius = 0.24
	torso.height = 1.15
	_part(torso, fur, Vector3(0, 0.62, 0)).rotation.x = PI * 0.5
	var chest := SphereMesh.new()
	chest.radius = 0.28
	chest.height = 0.6
	_part(chest, fur, Vector3(0, 0.68, -0.38))
	head = Node3D.new()
	head.position = Vector3(0, 0.82, -0.66)
	body.add_child(head)
	var skull := SphereMesh.new()
	skull.radius = 0.17
	skull.height = 0.3
	_part(skull, fur, Vector3.ZERO, head)
	var snout := BoxMesh.new()
	snout.size = Vector3(0.12, 0.1, 0.24)
	_part(snout, dark, Vector3(0, -0.04, -0.2), head)
	for side in [-1.0, 1.0]:
		var ear := CylinderMesh.new()
		ear.top_radius = 0.0
		ear.bottom_radius = 0.05
		ear.height = 0.16
		ear.radial_segments = 4
		_part(ear, dark, Vector3(side * 0.08, 0.16, 0.03), head).rotation.z = -side * 0.25
		var em := SphereMesh.new()
		em.radius = 0.028
		em.height = 0.04
		_part(em, eye, Vector3(side * 0.07, 0.03, -0.13), head)
	for i in 4:
		var hip := Node3D.new()
		hip.position = Vector3(0.14 if i % 2 == 0 else -0.14, 0.55, -0.34 if i < 2 else 0.36)
		body.add_child(hip)
		var leg := CylinderMesh.new()
		leg.top_radius = 0.06
		leg.bottom_radius = 0.035
		leg.height = 0.56
		leg.radial_segments = 6
		_part(leg, dark, Vector3(0, -0.28, 0), hip)
		legs.append(hip)
	tail = Node3D.new()
	tail.position = Vector3(0, 0.7, 0.58)
	body.add_child(tail)
	var tm := CylinderMesh.new()
	tm.top_radius = 0.03
	tm.bottom_radius = 0.08
	tm.height = 0.55
	tm.radial_segments = 6
	_part(tm, fur, Vector3(0, -0.2, 0.12), tail).rotation.x = -0.6
	var smoke := Fx.smoke(0.35)
	smoke.position = Vector3(0, 0.85, 0)
	smoke.amount = 10
	body.add_child(smoke)
	if world != null and world.sound != null:
		world.sound.play_at(world, global_position, "badger_growl", -6.0, 30.0)


## 홀림불: 푸르스름한 불덩이와 흔들리는 꼬리불, 둘레를 희미하게 비춘다.
func _build_wisp() -> void:
	var core := _mat(Color(0.75, 1.0, 0.9, 0.0), 4.0)
	var halo := _mat(Color(0.35, 0.95, 0.8, 0.0), 1.5)
	halo.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var ball := SphereMesh.new()
	ball.radius = 0.13
	ball.height = 0.26
	_part(ball, core, Vector3(0, 1.6, 0))
	var glow := SphereMesh.new()
	glow.radius = 0.32
	glow.height = 0.64
	_part(glow, halo, Vector3(0, 1.6, 0))
	var trail := Fx.sparks(0.5)
	var fm := trail.process_material.duplicate() as ParticleProcessMaterial
	fm.color_ramp = Fx.gradient([[0.0, Color(0.7, 1.0, 0.9, 0.9)], [1.0, Color(0.2, 0.6, 0.8, 0.0)]])
	fm.gravity = Vector3(0, 0.6, 0)
	trail.process_material = fm
	trail.position = Vector3(0, 1.6, 0)
	body.add_child(trail)
	light = OmniLight3D.new()
	light.light_color = Color(0.5, 1.0, 0.85)
	light.omni_range = 4.5
	light.light_energy = 0.0
	light.shadow_enabled = false
	light.position = Vector3(0, 1.6, 0)
	body.add_child(light)
	if world != null and world.sound != null:
		loop = world.sound.loop_3d(self, "whisper", -12.0, 14.0)
		if loop != null:
			loop.pitch_scale = 1.7


func describe() -> String:
	return "%s · %s" % [NAMES.get(kind, kind), "떼로 다니며 물어요" if kind == "wolf" else "불씨를 빨아 가요"]


func actions() -> Array[String]:
	return ["횃불을 휘두르거나 창·총으로 쫓아내요"]


## 서리귀처럼 체온을 빼앗지는 않는다
func chill() -> float:
	return 0.0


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
	recoil_t = 0.7
	dash_t = 0.0
	dash_cd = maxf(dash_cd, 3.0)
	world.sound.play_at(world, global_position + Vector3(0, 0.8, 0), "hurt_badger", 0.0, 30.0)


func banish(from: Vector3) -> void:
	if banished:
		return
	banished = true
	var away := global_position - from
	away.y = 0
	banish_dir = away.normalized() if away.length() > 0.01 else Vector3.FORWARD
	world.state.stats["banished"] = int(world.state.stats.get("banished", 0)) + 1
	world.tutorial_event("banish")
	world.sound.play_at(world, global_position + Vector3(0, 1.2, 0), "wraith_banish", 0.0, 40.0)
	Fx.burst(world, global_position + Vector3(0, 1.0 if kind == "wolf" else 1.6, 0), "ash" if kind == "wolf" else "frost")


## 다음 위치(테스트에서도 쓴다). 어스름이리는 hold 거리에서 돈다. fires: Vector4(x, y, z, 반경)
static func wolf_step(pos: Vector3, target: Vector3, hold: float, turn: float, fires: Array, dt: float) -> Vector3:
	var to := target - pos
	to.y = 0
	var dist := to.length()
	var move := Vector3.ZERO
	if dist > 0.01:
		var dir := to / dist
		move = dir * clampf(dist - hold, -1.0, 1.0) * WOLF_SPEED + Vector3(-dir.z, 0, dir.x) * turn * WOLF_SPEED * 0.6
	for f in fires:
		var away := pos - Vector3(f.x, f.y, f.z)
		away.y = 0
		var d := away.length()
		var keep: float = f.w * 1.5
		if d < keep and d > 0.01:
			move += away / d * WOLF_SPEED * 2.2 * (1.0 - d / keep + 0.3)
	return pos + move.limit_length(WOLF_SPEED * 1.4) * dt


## 홀림불의 다음 위치: 등불 곁(reach 안쪽)까지 와서 이리저리 맴돈다. 모닥불 불길은 피한다.
static func wisp_step(pos: Vector3, target: Vector3, wobble: Vector3, fires: Array, dt: float) -> Vector3:
	var to := target - pos
	to.y = 0
	var dist := to.length()
	var move := wobble * WISP_SPEED * 0.6
	if dist > WISP_REACH * 0.6:
		move += to / dist * WISP_SPEED
	for f in fires:
		var away := pos - Vector3(f.x, f.y, f.z)
		away.y = 0
		var d := away.length()
		var keep: float = f.w * 1.2
		if d < keep and d > 0.01:
			move += away / d * WISP_SPEED * 2.0
	return pos + move * dt


func _process(delta: float) -> void:
	t += delta
	var night: bool = world.state.is_night()
	fade = move_toward(fade, 1.0 if night and not banished else 0.0, delta * (1.8 if banished else 0.6))
	for m in mats:
		m.albedo_color.a = fade * (0.95 if kind == "wolf" else 0.85)
	if light != null:
		light.light_energy = (1.1 + 0.25 * sin(t * 9.0)) * fade * (1.6 if draining else 1.0)
	if loop != null:
		loop.volume_db = lerpf(-40.0, -10.0 if not draining else -4.0, fade)
	if fade <= 0.0 and (not night or banished):
		queue_free()
		return
	if banished:
		global_position += banish_dir * 8.0 * delta
		body.position.y += delta * (2.0 if kind == "wisp" else 0.4)
		return
	var player: Vector3 = world.player_position()
	var p := global_position
	_warn(player)
	draining = false
	if recoil_t > 0.0:
		recoil_t -= delta
		p += recoil_dir * (8.0 if kind == "wolf" else 6.0) * delta
	elif kind == "wolf":
		p = _wolf(delta, player, p)
	else:
		p = wisp_step(p, player, Vector3(sin(t * 1.3 + orbit), 0, cos(t * 0.9)), world.fire_sources(), delta)
		var dist := Vector2(player.x - p.x, player.z - p.z).length()
		if dist < WISP_REACH and fade > 0.6 and not world.state.dead and not world.state.ember_out() and not world.indoors():
			draining = true
			world.state.ember = maxf(0.0, world.state.ember - WISP_DRAIN * delta)
	# 2.19: 벽을 세운 집 안으로는 들어오지 못한다(문을 닫았든 열었든 벽 바깥을 맴돈다)
	p = world.keep_out_of_cabins(p)
	p.y = world.terrain.height_at(p.x, p.z)
	var moved := Vector2(p.x - global_position.x, p.z - global_position.z)
	global_position = p
	if kind == "wisp":
		body.position.y = sin(t * 2.1) * 0.25
		body.rotation.y += delta * 2.0
		return
	# 늑대: 가는 쪽을 보고 다리를 놀린다
	var face := Vector3(moved.x, 0, moved.y)
	if dash_t <= 0.0 and Vector2(player.x - p.x, player.z - p.z).length() < 9.0:
		face = Vector3(player.x - p.x, 0, player.z - p.z)
	if face.length() > 0.001:
		var yaw := atan2(face.x, face.z) + PI
		rotation.y = lerp_angle(rotation.y, yaw, minf(1.0, delta * 8.0))
	var speed := moved.length() / maxf(delta, 0.001)
	var gait := t * (6.0 + speed * 1.6)
	var swing := clampf(speed / WOLF_SPEED, 0.0, 1.3) * 0.55
	for i in legs.size():
		legs[i].rotation.x = sin(gait + (PI if i == 1 or i == 2 else 0.0)) * swing
	tail.rotation.x = 0.2 + sin(t * 3.0) * 0.15
	head.rotation.x = -0.25 if dash_t > 0.0 else sin(t * 1.4) * 0.08
	body.position.y = absf(sin(gait)) * 0.05 * swing


func _wolf(delta: float, player: Vector3, p: Vector3) -> Vector3:
	var s: SurvivalState = world.state
	var to := Vector3(player.x - p.x, 0, player.z - p.z)
	var dist := to.length()
	if dash_t > 0.0:
		dash_t -= delta
		p += dash_dir * WOLF_DASH * delta
		if world.indoors():
			# 2.19: 집 안으로 뛰어들다 벽에 막힌다
			dash_t = 0.0
			recoil_dir = -dash_dir
			recoil_t = 0.5
		elif dist < 1.4:
			dash_t = 0.0
			world.player_struck(p, WOLF_BITE, "어스름이리에게 물렸습니다", 0.7)
			world.sound.play_at(world, p + Vector3(0, 0.8, 0), "badger_bite", 0.0, 30.0)
			recoil_dir = -dash_dir
			recoil_t = 0.8
		return p
	var hold := maxf(3.5, s.light_radius() * WOLF_RESPECT)
	if world.player != null and world.player.held == "torch" and s.torch_time > 0.0:
		hold += 2.5
	p = wolf_step(p, player, hold, orbit, world.fire_sources(), delta)
	dash_cd -= delta
	if dash_cd <= 0.0 and fade > 0.8 and not s.dead and not s.near_fire and not world.indoors() and dist < hold + 5.0 and not _pack_dashing():
		dash_t = 0.6
		dash_cd = rng.randf_range(4.5, 8.0)
		dash_dir = to.normalized() if dist > 0.01 else Vector3.FORWARD
		world.sound.play_at(world, p + Vector3(0, 0.8, 0), "badger_growl", 2.0, 35.0)
	return p


## 밤마다 처음 가까이 왔을 때 한 번 알린다
func _warn(player: Vector3) -> void:
	if fade < 0.6 or global_position.distance_to(player) > 18.0:
		return
	var key := "warned_%s_%d" % [kind, world.state.day_number()]
	if world.has_meta(key):
		return
	world.set_meta(key, true)
	if kind == "wolf":
		world.state.note("어스름이리 떼가 빛 가장자리를 맴돌아요 · 모닥불 곁에서는 덤비지 못해요")
	else:
		world.state.note("홀림불이 등불의 불씨를 빨아 가요 · 횃불을 휘둘러 터뜨리세요")


## 떼 가운데 이미 뛰어드는 놈이 있는지(한 번에 한 마리씩)
func _pack_dashing() -> bool:
	for b in get_tree().get_nodes_in_group("night_beast"):
		if b != self and b.kind == "wolf" and b.dash_t > 0.0:
			return true
	return false
