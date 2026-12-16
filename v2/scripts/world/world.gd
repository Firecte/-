extends Node3D
## 2.0의 메인 장면. 지형, 숲, 호수, 동물, 서리귀, 모닥불, 봉화대, 미니게임과 화면을 묶는다.

const RABBITS := 14
const DEER := 6
const MOTH_PATCHES := 16
const DIG_SITES := 7
const SEED := 4589
const AUTOSAVE := 30.0
const MINIGAMES := {
	"fishing": "res://scripts/minigames/fishing_panel.gd",
	"rhythm": "res://scripts/minigames/rhythm_panel.gd",
	"kiln": "res://scripts/minigames/kiln_panel.gd",
	"catch": "res://scripts/minigames/catch_panel.gd",
	"dig": "res://scripts/minigames/dig_panel.gd",
}

var state := SurvivalState.new()
var terrain := TerrainField.new(SEED)
var rng := RandomNumberGenerator.new()
var playing := false
var player: CharacterBody3D
var forest: Node3D
var sound: SoundBank
var hud: Control
var vignette: ColorRect
var menu: Control
var minigame_layer: Control
var active_minigame: Control
var sun: DirectionalLight3D
var moon: DirectionalLight3D
var env: Environment
var sky_mat: ShaderMaterial
var fires: Node3D
var beacons: Node3D
var animals: Node3D
var wraiths: Node3D
var moth_patches: Node3D
var dig_sites: Node3D
var altar: Node3D
var wraith_timer := 0.0
var animal_timer := 0.0
var save_timer := 0.0
var last_day := 0
var hurt_flash := 0.0
var ash_beat: AudioStreamPlayer
var music: AudioStreamPlayer


func _ready() -> void:
	rng.seed = SEED
	sound = SoundBank.new()
	sound.name = "Sound"
	add_child(sound)
	_build_environment()
	_build_terrain()
	_build_water()
	forest = Node3D.new()
	forest.name = "Forest"
	forest.set_script(load("res://scripts/world/forest.gd"))
	forest.setup(self, terrain, SEED)
	add_child(forest)
	fires = _group_node("Fires")
	beacons = _group_node("Beacons")
	animals = _group_node("Animals")
	wraiths = _group_node("Wraiths")
	moth_patches = _group_node("MothPatches")
	dig_sites = _group_node("DigSites")
	_place_landmarks()
	for i in RABBITS:
		_spawn_animal("rabbit")
	for i in DEER:
		_spawn_animal("deer")
	player = CharacterBody3D.new()
	player.name = "Player"
	player.set_script(load("res://scripts/actors/player.gd"))
	player.world = self
	add_child(player)
	_place_player_at_start()
	_build_ui()
	Settings.load_settings()
	apply_settings()
	ash_beat = sound.ambient("heartbeat")
	music = sound.ambient("music")
	sound.ambient("wind")
	sound.ambient("night")
	last_day = state.day_number()
	forest.new_day(last_day)
	menu.show_title(SaveGame.exists())


func _group_node(n: String) -> Node3D:
	var node := Node3D.new()
	node.name = n
	add_child(node)
	return node


# ── 세계 만들기 ──────────────────────────────────────

func _build_environment() -> void:
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	add_child(sun)
	moon = DirectionalLight3D.new()
	moon.light_color = Color(0.55, 0.66, 1.0)
	moon.shadow_enabled = false
	moon.light_energy = 0.0
	add_child(moon)
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/sky.gdshader")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.0
	env.fog_enabled = true
	env.fog_sky_affect = 0.35
	env.fog_height = -2.0
	env.fog_height_density = 0.04
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.05
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _build_terrain() -> void:
	var body := StaticBody3D.new()
	body.name = "Ground"
	var mesh := MeshInstance3D.new()
	mesh.mesh = terrain.build_mesh()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	mesh.material_override = m
	body.add_child(mesh)
	var col := CollisionShape3D.new()
	col.shape = terrain.build_shape()
	body.add_child(col)
	add_child(body)


func _build_water() -> void:
	var water := MeshInstance3D.new()
	water.name = "Water"
	var plane := PlaneMesh.new()
	plane.size = Vector2(TerrainField.SIZE, TerrainField.SIZE)
	plane.subdivide_width = 96
	plane.subdivide_depth = 96
	water.mesh = plane
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/water.gdshader")
	water.material_override = m
	water.position.y = TerrainField.WATER_Y
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)


func _place_landmarks() -> void:
	# 출발지: 첫 모닥불과 불지기 제단
	add_campfire(Vector3(2.5, 0, -2.0))
	altar = StaticBody3D.new()
	altar.set_script(load("res://scripts/actors/altar.gd"))
	altar.position = Vector3(-4.5, terrain.height_at(-4.5, -5.5), -5.5)
	altar.rotation.y = 0.5
	add_child(altar)
	var spots := terrain.high_points(SurvivalState.BEACON_COUNT, 55.0, 105.0)
	for i in spots.size():
		var b := StaticBody3D.new()
		b.set_script(load("res://scripts/actors/beacon.gd"))
		b.world = self
		b.index = i
		b.position = spots[i] - Vector3(0, 0.3, 0)
		beacons.add_child(b)
	var placed := 0
	var tries := 0
	while placed < MOTH_PATCHES and tries < 400:
		tries += 1
		var p := _random_ground(18.0, 112.0)
		if p.y < TerrainField.WATER_Y + 0.4:
			continue
		var patch := Node3D.new()
		patch.set_script(load("res://scripts/actors/moth_patch.gd"))
		patch.world = self
		patch.position = p
		moth_patches.add_child(patch)
		placed += 1
	_refresh_dig_sites(1)


func _random_ground(min_r: float, max_r: float) -> Vector3:
	var a := rng.randf() * TAU
	var r := rng.randf_range(min_r, max_r)
	var x := clampf(cos(a) * r, -TerrainField.HALF + 14, TerrainField.HALF - 14)
	var z := clampf(sin(a) * r, -TerrainField.HALF + 14, TerrainField.HALF - 14)
	return Vector3(x, terrain.height_at(x, z), z)


func _refresh_dig_sites(day: int) -> void:
	for d in dig_sites.get_children():
		d.queue_free()
	var day_rng := RandomNumberGenerator.new()
	day_rng.seed = day * 104729 + 3
	var placed := 0
	var tries := 0
	while placed < DIG_SITES and tries < 300:
		tries += 1
		var a := day_rng.randf() * TAU
		var r := day_rng.randf_range(16.0, 110.0)
		var x := cos(a) * r
		var z := sin(a) * r
		var h := terrain.height_at(x, z)
		if h < TerrainField.WATER_Y + 0.5 or not terrain.inside(x, z, 14.0):
			continue
		var site := StaticBody3D.new()
		site.set_script(load("res://scripts/actors/dig_site.gd"))
		site.position = Vector3(x, h, z)
		dig_sites.add_child(site)
		placed += 1


func _place_player_at_start() -> void:
	player.global_position = Vector3(0, terrain.height_at(0, 0) + 0.3, 3.0)
	player.rotation.y = 0.0
	player.velocity = Vector3.ZERO


func _spawn_animal(kind: String) -> void:
	var a := CharacterBody3D.new()
	a.set_script(load("res://scripts/actors/animal.gd"))
	a.setup(kind, self, rng.randi())
	var p := _random_ground(16.0, TerrainField.HALF - 22.0)
	if p.y < TerrainField.WATER_Y + 0.3:
		p = _random_ground(16.0, 60.0)
	a.position = p + Vector3(0, 0.3, 0)
	animals.add_child(a)


func _spawn_wraith() -> void:
	var w := Node3D.new()
	w.set_script(load("res://scripts/actors/frost_wraith.gd"))
	w.world = self
	var ang := rng.randf() * TAU
	var p := player_position() + Vector3(cos(ang), 0, sin(ang)) * 26.0
	p.x = clampf(p.x, -TerrainField.HALF + 8, TerrainField.HALF - 8)
	p.z = clampf(p.z, -TerrainField.HALF + 8, TerrainField.HALF - 8)
	p.y = terrain.height_at(p.x, p.z)
	w.position = p
	wraiths.add_child(w)


func add_campfire(pos: Vector3, fuel: float = -1.0) -> Node:
	var f := StaticBody3D.new()
	f.set_script(load("res://scripts/actors/campfire.gd"))
	f.world = self
	f.position = Vector3(pos.x, terrain.height_at(pos.x, pos.z), pos.z)
	if fuel >= 0.0:
		f.state.fuel = fuel
	fires.add_child(f)
	return f


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.name = "UI"
	add_child(layer)
	vignette = ColorRect.new()
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vm := ShaderMaterial.new()
	vm.shader = load("res://shaders/vignette.gdshader")
	vignette.material = vm
	layer.add_child(vignette)
	hud = Control.new()
	hud.set_script(load("res://scripts/ui/hud.gd"))
	hud.world = self
	layer.add_child(hud)
	minigame_layer = Control.new()
	minigame_layer.name = "Minigames"
	minigame_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	minigame_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(minigame_layer)
	menu = Control.new()
	menu.set_script(load("res://scripts/ui/menu.gd"))
	menu.world = self
	layer.add_child(menu)


# ── 진행 ─────────────────────────────────────────────

func start_game(load_save: bool) -> void:
	if load_save and SaveGame.exists():
		SaveGame.load_into(self)
	playing = true
	menu.hide_all()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	sound.play("ignite", -6.0)
	if not load_save:
		state.note("불씨가 꺼지지 않게 지키세요. Q로 연료를 넣고, E로 미니게임을 즐겨요")


func new_game() -> void:
	SaveGame.erase()
	state = SurvivalState.new()
	for f in fires.get_children():
		f.queue_free()
	for b in beacons.get_children():
		b.lit = false
		b._refresh()
	add_campfire(Vector3(2.5, 0, -2.0))
	_place_player_at_start()
	last_day = state.day_number()
	forest.new_day(last_day)
	_refresh_dig_sites(last_day)
	start_game(false)


func menu_open() -> bool:
	return menu != null and menu.is_open()


func player_position() -> Vector3:
	return player.global_position if player != null and player.is_inside_tree() else Vector3.ZERO


## 서리귀와 체온 계산에 쓰는 불: Vector4(x, y, z, 반경)
func fire_sources() -> Array:
	var out := []
	for f in fires.get_children():
		if f.lit():
			var p: Vector3 = f.global_position
			out.append(Vector4(p.x, p.y, p.z, f.radius()))
	for b in beacons.get_children():
		if b.lit:
			var p: Vector3 = b.global_position
			out.append(Vector4(p.x, p.y, p.z, b.radius()))
	return out


func _process(delta: float) -> void:
	var p := player_position()
	state.near_fire = false
	for f in fire_sources():
		if Vector3(f.x, f.y, f.z).distance_to(p) < f.w:
			state.near_fire = true
	var chill := 0.0
	for w in wraiths.get_children():
		chill += w.chill()
	if chill > 0.0 and state.frost_pressure == 0.0 and sound != null:
		sound.play("frost", -8.0, 0.1)
	state.frost_pressure = chill
	hurt_flash = maxf(hurt_flash - delta * 1.5, minf(1.0, chill / 9.0))
	var was_dead := state.dead
	if playing and not menu_open():
		state.tick(delta)
		_tick_spawns(delta)
		save_timer += delta
		if save_timer >= AUTOSAVE:
			save_timer = 0.0
			autosave()
	if state.dead and not was_dead:
		_on_death()
	if state.day_number() != last_day:
		last_day = state.day_number()
		_on_new_day()
	for n in state.take_notes():
		hud.push_note(n)
	_update_sky()
	_update_audio()
	_update_vignette()


func _tick_spawns(delta: float) -> void:
	wraith_timer -= delta
	var cap := mini(3 + state.day_number(), 8)
	if state.is_night() and wraith_timer <= 0.0:
		wraith_timer = 18.0
		if wraiths.get_child_count() < cap:
			_spawn_wraith()
	animal_timer -= delta
	if animal_timer <= 0.0:
		animal_timer = 25.0
		var rabbits := 0
		var deer := 0
		for a in animals.get_children():
			if not a.is_in_group("animal"):
				continue
			if a.kind == "rabbit":
				rabbits += 1
			else:
				deer += 1
		if rabbits < RABBITS:
			_spawn_animal("rabbit")
		if deer < DEER:
			_spawn_animal("deer")


func _on_new_day() -> void:
	forest.new_day(last_day)
	_refresh_dig_sites(last_day)
	state.note("%d일차 아침이 밝았습니다. 새 송진 옹이와 빛나는 균열이 생겼어요" % last_day)
	autosave()


func _on_death() -> void:
	if active_minigame != null:
		close_minigame({})
	sound.play("fail", -2.0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	menu.show_death()
	autosave()


func respawn() -> void:
	state.respawn()
	_place_player_at_start()
	for w in wraiths.get_children():
		w.queue_free()
	menu.hide_all()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	sound.play("ignite", -4.0)


func autosave() -> void:
	if has_meta("skip_save") or not playing:
		return
	SaveGame.save_from(self)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		autosave()


# ── 하늘, 소리, 화면 효과 ─────────────────────────────

func _update_sky() -> void:
	var d := state.daylight()
	var t := fmod(state.clock, SurvivalState.PERIOD)
	var day_phase := clampf(t / SurvivalState.DAY_SECONDS, 0.0, 1.0)
	var elevation := sin(day_phase * PI)
	sun.rotation = Vector3(-lerpf(4.0, 176.0, day_phase) * PI / 180.0, deg_to_rad(28.0), 0)
	var dusk := clampf(1.0 - absf(elevation - 0.15) * 4.0, 0.0, 1.0) * (1.0 if t < SurvivalState.DAY_SECONDS + 60.0 else 0.0)
	sun.light_energy = 1.25 * d
	sun.light_color = Color(1.0, 0.62, 0.4).lerp(Color(1.0, 0.95, 0.86), clampf(elevation * 1.6, 0.0, 1.0))
	sun.visible = d > 0.01
	var night_phase := clampf((t - SurvivalState.DAY_SECONDS) / SurvivalState.NIGHT_SECONDS, 0.0, 1.0)
	moon.rotation = Vector3(-lerpf(20.0, 160.0, night_phase) * PI / 180.0, deg_to_rad(-40.0), 0)
	moon.light_energy = 0.16 * (1.0 - d)
	moon.visible = d < 0.99
	sky_mat.set_shader_parameter("sun_dir", sun.global_transform.basis.z)
	sky_mat.set_shader_parameter("moon_dir", moon.global_transform.basis.z)
	sky_mat.set_shader_parameter("daylight", d)
	sky_mat.set_shader_parameter("dusk", dusk)
	env.ambient_light_color = Color(0.1, 0.13, 0.22).lerp(Color(0.62, 0.62, 0.6), d)
	env.ambient_light_energy = lerpf(0.22, 0.75, d)
	var fog_day := Color(0.66, 0.68, 0.62).lerp(Color(0.9, 0.62, 0.42), dusk * 0.7)
	env.fog_light_color = Color(0.04, 0.06, 0.1).lerp(fog_day, d)
	env.fog_density = lerpf(0.018, 0.0055, d) + dusk * 0.004
	env.fog_height_density = lerpf(0.07, 0.03, d)


func _update_audio() -> void:
	var d := state.daylight()
	var in_game := playing and not state.dead
	sound.ambient("wind").volume_db = lerpf(-12.0, -18.0, d) if in_game else -26.0
	sound.ambient("night").volume_db = lerpf(-14.0, -50.0, d) if in_game else -80.0
	var title := not playing
	var cozy := in_game and state.near_fire and state.is_night()
	music.volume_db = -10.0 if title else (-16.0 if cozy else -80.0)
	ash_beat.volume_db = -4.0 if in_game and state.ember_out() else -80.0


func _update_vignette() -> void:
	var m := vignette.material as ShaderMaterial
	m.set_shader_parameter("cold", clampf((40.0 - state.warmth) / 40.0, 0.0, 1.0) if playing else 0.0)
	m.set_shader_parameter("ash", 1.0 if playing and state.ember_out() and not state.dead else 0.0)
	m.set_shader_parameter("dark", clampf((30.0 - state.ember) / 30.0, 0.0, 1.0) * (1.0 - state.daylight() * 0.6) if playing else 0.0)
	m.set_shader_parameter("hurt", hurt_flash)


func apply_settings() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.0001, Settings.volume)))
	player.mouse_sensitivity = 0.0025 * Settings.sensitivity
	player.base_fov = Settings.fov
	var high := Settings.quality == "high"
	env.ssao_enabled = high
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.4
	sun.directional_shadow_max_distance = 90.0 if high else 50.0
	RenderingServer.directional_shadow_atlas_set_size(4096 if high else 2048, true)
	get_viewport().msaa_3d = Viewport.MSAA_2X if high else Viewport.MSAA_DISABLED


# ── 입력 ─────────────────────────────────────────────

func _unhandled_input(event: InputEvent) -> void:
	if not playing or state.dead:
		return
	if active_minigame != null:
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			active_minigame.cancel()
		return
	if menu_open():
		return
	if event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			primary_action()
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				menu.show_pause()
			KEY_TAB:
				menu.show_inventory()
			KEY_Q:
				if state.feed_ember() != "":
					sound.play("feed", -4.0, 0.08)
					Fx.burst(self, player.lantern_rig.global_position, "ember")
			KEY_F:
				plant_campfire()
			KEY_R:
				if state.eat() != "":
					sound.play("pickup", -8.0, 0.05)
			KEY_E:
				use_action()


## 조준 대상. 나비는 충돌체가 없으므로 시선 원뿔 안에서 따로 찾는다.
func aim_target() -> Node:
	var t: Node = player.target()
	var moth := nearest_moth()
	if moth != null:
		var md := moth.global_position.distance_to(player.camera.global_position)
		if t == null or md < player.target_distance():
			return moth
	return t


func nearest_moth() -> Node3D:
	var cam: Camera3D = player.camera
	var fwd := -cam.global_transform.basis.z
	var best: Node3D = null
	var best_d := INF
	var reach := MothRules.reach(int(state.upgrades["net"])) + 0.6
	for m in get_tree().get_nodes_in_group("moth"):
		var to: Vector3 = m.global_position - cam.global_position
		var d := to.length()
		if d > reach or d < 0.01:
			continue
		var ang := rad_to_deg(fwd.angle_to(to / d))
		if ang < MothRules.CONE_DEG and d < best_d:
			best = m
			best_d = d
	return best


## 좌클릭: 가지 꺾기, 사냥, 나비 잡기, 모닥불 돌보기.
func primary_action() -> void:
	if player.cooldown > 0.0:
		return
	player.cooldown = player.HIT_COOLDOWN
	var t := aim_target()
	if t == null:
		player.set_tool("hatchet")
		player.swing()
		sound.play("swish", -14.0, 0.1)
		return
	if t.is_in_group("moth"):
		_swing_net(t)
	elif t.is_in_group("tree_body"):
		player.set_tool("hatchet")
		player.swing()
		var got: Dictionary = forest.harvest(t.index)
		sound.play("chop", -4.0, 0.1)
		Fx.burst(self, player.ray.get_collision_point(), "wood")
		if not got.is_empty():
			state.grant(got)
			hud.toast(got)
		else:
			state.note("꺾을 가지가 없습니다. 조금 뒤에 다시 자라요")
	elif t.is_in_group("animal"):
		player.set_tool("hatchet")
		player.swing()
		sound.play("hit", -3.0, 0.1)
		var loot: Dictionary = t.hit()
		if not loot.is_empty():
			state.grant(loot)
			state.stats["hunted"] += 1
			hud.toast(loot)
			sound.play("pickup", -6.0)
	elif t.is_in_group("campfire"):
		tend_fire(t)
	else:
		player.swing()


func _swing_net(moth: Node3D) -> void:
	player.set_tool("net")
	player.swing()
	sound.play("swish", -6.0, 0.1)
	var cam: Camera3D = player.camera
	var to: Vector3 = moth.global_position - cam.global_position
	var ang := rad_to_deg((-cam.global_transform.basis.z).angle_to(to.normalized()))
	var chance := MothRules.chance(to.length(), ang, state.running, int(state.upgrades["net"]))
	if rng.randf() < chance:
		var rewards := MothRules.rewards(moth.golden)
		state.grant(rewards)
		state.stats["moths"] += 1
		hud.toast(rewards)
		sound.play("coin" if moth.golden else "pickup", -4.0)
		Fx.burst(self, moth.global_position, "spark")
		moth.queue_free()
	else:
		state.note("놓쳤어요! 천천히 다가가 정면으로 휘둘러 보세요")
		moth.spook = 1.5


## E: 미니게임, 상점, 봉화대.
func use_action() -> void:
	var t := aim_target()
	if t != null:
		if t.is_in_group("tree_body"):
			if forest.has_knot(t.index):
				open_minigame("rhythm", t)
			elif forest.can_shake(t.index):
				open_minigame("catch", t)
			else:
				state.note("이 나무에서는 할 수 있는 일이 없습니다")
			return
		if t.is_in_group("campfire"):
			if not t.lit():
				state.note("꺼진 모닥불에서는 숯을 구울 수 없습니다")
			elif state.count("branch") < CampfireState.KILN_BRANCHES:
				state.note("숯가마에는 나뭇가지 %d개가 필요합니다" % CampfireState.KILN_BRANCHES)
			else:
				open_minigame("kiln", t)
			return
		if t.is_in_group("dig_site"):
			open_minigame("dig", t)
			return
		if t.is_in_group("altar"):
			open_shop()
			return
		if t.is_in_group("beacon"):
			light_beacon(t)
			return
	var wp: Variant = player.water_point()
	if wp != null:
		open_minigame("fishing", null)
		return
	state.note("E는 나무, 모닥불, 균열, 제단, 물가를 바라보고 누르세요")


func use_hint() -> Array[String]:
	var t := aim_target()
	if t != null and t.has_method("actions"):
		return t.actions()
	if t == null and player.water_point() != null:
		return ["E  낚시하기"]
	return []


func tend_fire(f: Node) -> void:
	player.swing()
	if f.lit():
		if state.count("branch") <= 0:
			state.note("모닥불에 넣을 나뭇가지가 없습니다")
		elif f.state.feed_branch():
			state.spend("branch")
			state.note("모닥불에 가지를 넣었습니다")
			sound.play("feed", -6.0, 0.1)
		else:
			state.note("모닥불이 충분히 타고 있습니다")
	elif state.ember >= 10.0:
		f.state.relight()
		state.ember -= 8.0
		state.note("불씨를 나눠 꺼진 모닥불을 다시 붙였습니다")
		sound.play("ignite", -4.0)
	else:
		state.note("불씨가 너무 약해 다시 붙일 수 없습니다")


func plant_campfire() -> void:
	if state.plant_campfire():
		add_campfire(player.fire_spot())
		sound.play("ignite", -2.0)


func light_beacon(b: Node) -> void:
	if b.lit:
		state.note("이미 타오르는 봉화대입니다")
		return
	if state.light_beacon():
		b.ignite()
		sound.play("ignite", 0.0)
		sound.play("success", -2.0)
		autosave()


func open_shop() -> void:
	sound.play("ui", -6.0)
	menu.show_shop()


# ── 미니게임 ─────────────────────────────────────────

func open_minigame(kind: String, target: Node) -> void:
	if active_minigame != null or state.dead:
		return
	if state.ember_out():
		state.note("잿불 상태에서는 다른 일을 할 수 없습니다. 먼저 불씨를 살리세요")
		return
	var panel := Control.new()
	panel.set_script(load(MINIGAMES[kind]))
	panel.world = self
	panel.target = target
	panel.kind = kind
	minigame_layer.add_child(panel)
	active_minigame = panel
	player.busy = true
	panel.begin()
	sound.play("ui", -6.0)


## 미니게임이 끝나면 보상을 받고 플레이어를 풀어 준다.
func close_minigame(rewards: Dictionary) -> void:
	if active_minigame == null:
		return
	var panel := active_minigame
	active_minigame = null
	player.busy = false
	player.set_tool("hatchet")
	panel.finish_cleanup()
	panel.queue_free()
	var total := 0
	for k in rewards:
		total += int(rewards[k])
	if total > 0:
		state.grant(rewards)
		state.stats["minigames"] += 1
		hud.toast(rewards)
		sound.play("coin" if rewards.get("stone", 0) > 0 else "success", -4.0)
	if not menu_open() and not state.dead:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
