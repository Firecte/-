extends Node3D
## 날씨: 맑음, 소나기, 밤 폭풍(천둥 번개), 강풍, 사막의 정기 모래폭풍.
## 날마다 시드로 정해진 일정이 있다. 비는 불씨와 모닥불을 빨리 줄이고, 나무 밑에서는 덜 맞는다.
## 모래 폭풍은 사막에서 불씨를 깎고 앞을 가린다.

var world: Node
var rain := 0.0
var wind := 0.0
var storm := 0.0
var sand := 0.0
var nearest_shelter := Vector3.INF
var in_shelter := false
## 2.16: 벽과 지붕이 있는 곳(사막 오두막, 지은 집) 안. 새·짐승이 덤비지 않는다.
var indoors := false
var door_shut := false
var warning_seconds := 0
var wet := 0.0
var events: Array[Dictionary] = []
var day := -1
var rain_fx: GPUParticles3D
var sand_fx: GPUParticles3D
var flash := 0.0
var bolt_timer := 8.0
var thunder_delay := -1.0
var rain_loop: AudioStreamPlayer
var gust_loop: AudioStreamPlayer
var t := 0.0
## 검사·캡처용으로 날씨를 강제로 켠다. 예: {"storm": 1.0}
var forced := {}
## 이번 모래폭풍 동안 대피소 아래에 있었던 시간 (임무 "모래폭풍 피하기")
var shelter_time := 0.0
var storm_seen := false


func _ready() -> void:
	# 월드가 불씨 소모량을 계산하기 전에 지붕 안팎과 날씨를 먼저 갱신한다.
	process_priority = -1
	rain_fx = _rain_particles()
	add_child(rain_fx)
	sand_fx = _sand_particles()
	add_child(sand_fx)
	rain_loop = world.sound.ambient("rain")
	gust_loop = world.sound.ambient("gust")


func _rain_particles() -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(14, 0.5, 14)
	pm.direction = Vector3(0.1, -1, 0)
	pm.spread = 4.0
	pm.initial_velocity_min = 16.0
	pm.initial_velocity_max = 20.0
	pm.gravity = Vector3(0, -6, 0)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.025, 0.55)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.75, 0.82, 0.9, 0.35)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	quad.material = m
	var p := GPUParticles3D.new()
	p.amount = 1400
	p.lifetime = 1.1
	p.process_material = pm
	p.draw_pass_1 = quad
	p.visibility_aabb = AABB(Vector3(-16, -24, -16), Vector3(32, 30, 32))
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


func _sand_particles() -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(16, 4, 16)
	pm.direction = Vector3(1, 0.05, 0.3)
	pm.spread = 12.0
	pm.initial_velocity_min = 9.0
	pm.initial_velocity_max = 15.0
	pm.gravity = Vector3(0, -0.4, 0)
	pm.scale_min = 0.4
	pm.scale_max = 1.6
	pm.color_ramp = Fx.gradient([[0.0, Color(0.85, 0.66, 0.42, 0.0)], [0.2, Color(0.85, 0.66, 0.42, 0.45)], [1.0, Color(0.8, 0.6, 0.4, 0.0)]])
	var p := GPUParticles3D.new()
	p.amount = 500
	p.lifetime = 2.0
	p.process_material = pm
	p.draw_pass_1 = Fx.quad(Fx.smoke_material())
	p.visibility_aabb = AABB(Vector3(-20, -6, -20), Vector3(40, 14, 40))
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## 하루치 날씨 일정. 같은 시드·같은 날이면 늘 같다.
static func plan_day(seed_value: int, day_n: int) -> Array[Dictionary]:
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed_value, day_n, 991])
	var out: Array[Dictionary] = []
	var base := float(day_n - 1) * SurvivalState.PERIOD
	if day_n >= 1 and r.randf() < (0.3 if day_n == 1 else 0.5):
		var start := r.randf_range(200.0, SurvivalState.DAY_SECONDS - 200.0)
		if day_n == 1:
			start = maxf(start, 420.0)
		out.append({"kind": "rain", "start": base + start, "end": base + start + r.randf_range(110.0, 260.0), "power": r.randf_range(0.5, 1.0)})
	if day_n >= 2 and r.randf() < 0.3:
		var s2 := SurvivalState.DAY_SECONDS + r.randf_range(60.0, 300.0)
		out.append({"kind": "storm", "start": base + s2, "end": base + s2 + r.randf_range(120.0, 220.0), "power": 1.0})
	if r.randf() < 0.45:
		var s3 := r.randf_range(100.0, SurvivalState.PERIOD - 200.0)
		out.append({"kind": "gale", "start": base + s3, "end": base + s3 + r.randf_range(120.0, 240.0), "power": r.randf_range(0.6, 1.0)})
	return out


func _level(kind: String, clock: float) -> float:
	var v: float = forced.get(kind, 0.0)
	for e in events:
		if e.kind != kind:
			continue
		var ramp := 25.0
		var a := clampf((clock - e.start) / ramp, 0.0, 1.0)
		var b := clampf((e.end - clock) / ramp, 0.0, 1.0)
		v = maxf(v, minf(a, b) * e.power)
	return v


func _process(delta: float) -> void:
	t += delta
	var s: SurvivalState = world.state
	var d := s.day_number()
	if d != day:
		day = d
		events = plan_day(world.world_seed, d)
		events.append_array(plan_day(world.world_seed, d - 1))
	var p: Vector3 = world.player_position()
	var desert: float = world.terrain.desert_at(p.x, p.z)
	var target_rain := maxf(_level("rain", s.clock), _level("storm", s.clock))
	target_rain *= 1.0 - smoothstep(0.35, 0.7, desert)
	rain = move_toward(rain, target_rain, delta * 0.08)
	storm = move_toward(storm, _level("storm", s.clock), delta * 0.1)
	wind = move_toward(wind, maxf(_level("gale", s.clock), storm * 0.8) + 0.15, delta * 0.1)
	# 일반 강풍과 분리한다. 모래폭풍은 한 게임 시간마다 사막 안에서만 분다.
	var exposure := smoothstep(0.4, 0.75, desert)
	nearest_shelter = DesertRules.nearest(p, world.plan.shelters) if exposure > 0.0 else Vector3.INF
	# 2.16: 오두막·지은 집 안(지붕 아래). 사막 오두막이면 폭풍 임무도 센다.
	var cabin: Node = world.cabin_at(p)
	indoors = cabin != null
	door_shut = cabin != null and cabin.door_closed()
	in_shelter = cabin != null and cabin.style == "desert"
	var remaining := DesertRules.until_storm(s.clock)
	warning_seconds = ceili(remaining) if exposure > 0.0 and remaining <= DesertRules.WARNING else 0
	sand = float(forced.get("sand", DesertRules.storm_level(s.clock))) * exposure
	wet = move_toward(wet, 1.0 if rain > 0.2 else 0.0, delta * (0.05 if rain > 0.2 else 0.01))
	var covered_vehicle: bool = world.player != null and world.player.vehicle != null and world.player.vehicle.kind != "boat"
	var sheltered: bool = indoors or covered_vehicle or world.forest.sheltered(p)
	s.sheltered = sheltered
	s.rain = rain
	s.sandstorm = sand
	s.desert = desert
	_track_storm(delta)
	var cam: Camera3D = world.player.camera if world.player != null else null
	if cam != null:
		rain_fx.global_position = cam.global_position + Vector3(0, 9, 0) + world.player.velocity * 0.5
		sand_fx.global_position = cam.global_position - Vector3(10, 0, 3)
	rain_fx.emitting = rain > 0.05 and world.playing
	rain_fx.amount_ratio = clampf(rain, 0.05, 1.0)
	sand_fx.emitting = sand > 0.05 and world.playing and not sheltered
	sand_fx.amount_ratio = clampf(sand, 0.05, 1.0)
	if world.chunks != null:
		world.chunks.set_wet(wet)
	# 번개
	flash = maxf(0.0, flash - delta * 4.0)
	if storm > 0.5 and world.playing:
		bolt_timer -= delta
		if bolt_timer <= 0.0:
			bolt_timer = randf_range(7.0, 18.0)
			flash = 1.0
			thunder_delay = randf_range(0.6, 2.5)
	if thunder_delay > 0.0:
		thunder_delay -= delta
		if thunder_delay <= 0.0:
			world.sound.play("thunder", -2.0, 0.1)
	var on: bool = world.playing and not s.dead
	rain_loop.volume_db = lerpf(-60.0, -6.0, rain) if on and rain > 0.02 else -80.0
	if sheltered and rain > 0.02:
		rain_loop.volume_db -= 5.0
	gust_loop.volume_db = lerpf(-40.0, -8.0, clampf(maxf(wind - 0.15, sand) * 1.2, 0.0, 1.0)) if on else -80.0
	if on and sheltered and sand > 0.0:
		gust_loop.volume_db -= sand * (22.0 if indoors and door_shut else 14.0)


## 하늘·안개에 더할 값: x=어두워짐, y=번개, z=모래 안개
func sky_mod() -> Vector3:
	# 문을 닫은 오두막 안에는 모래 안개가 거의 들지 않는다.
	var keep := 1.0
	if indoors:
		keep = 0.06 if door_shut else 0.22
	elif world.state.sheltered:
		keep = 0.22
	return Vector3(clampf(rain * 0.55 + storm * 0.25, 0.0, 0.8), flash, sand * keep)


func label() -> String:
	if sand > 0.05:
		return "모래폭풍"
	if storm > 0.3:
		return "폭풍우"
	if rain > 0.3:
		return "비"
	if wind > 0.5:
		return "강풍"
	return ""


## 폭풍이 한창일 때 대피소 아래 8초 이상 있다가 폭풍이 지나가면 임무 사건을 보낸다.
func _track_storm(delta: float) -> void:
	if sand > 0.5:
		storm_seen = true
		if in_shelter and world.playing:
			shelter_time += delta
	elif sand < 0.05 and storm_seen:
		if shelter_time >= 8.0 and world.playing:
			world.tutorial_event("storm_sheltered")
		storm_seen = false
		shelter_time = 0.0
