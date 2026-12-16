extends Node3D
## 2.0의 메인 장면. 지형, 숲, 동물, 서리귀, 모닥불과 불씨 규칙을 묶는다.

const TREE_COUNT := 380
const RABBITS := 14
const DEER := 6
const MAX_WRAITHS := 4
const SEED := 4589

var state := SurvivalState.new()
var terrain := TerrainField.new(SEED)
var rng := RandomNumberGenerator.new()
var playing := false
var player: CharacterBody3D
var hud: Control
var sun: DirectionalLight3D
var env: Environment
var sky_mat: ProceduralSkyMaterial
var fires: Node3D
var animals: Node3D
var wraiths: Node3D
var wraith_timer := 0.0
var animal_timer := 0.0


func _ready() -> void:
	rng.seed = SEED
	_build_environment()
	_build_terrain()
	fires = Node3D.new(); fires.name = "Fires"; add_child(fires)
	animals = Node3D.new(); animals.name = "Animals"; add_child(animals)
	wraiths = Node3D.new(); wraiths.name = "Wraiths"; add_child(wraiths)
	_plant_forest()
	for i in RABBITS:
		_spawn_animal("rabbit")
	for i in DEER:
		_spawn_animal("deer")
	player = CharacterBody3D.new()
	player.name = "Player"
	player.set_script(load("res://scripts/player.gd"))
	player.world = self
	player.position = Vector3(0, terrain.height_at(0, 0) + 0.2, 0)
	add_child(player)
	# 첫 모닥불은 출발지에 이미 타고 있다.
	_add_campfire(Vector3(2.5, terrain.height_at(2.5, -2.0), -2.0))
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Control.new()
	hud.set_script(load("res://scripts/hud.gd"))
	hud.world = self
	layer.add_child(hud)


func _build_environment() -> void:
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-50, 30, 0)
	add_child(sun)
	sky_mat = ProceduralSkyMaterial.new()
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_density = 0.012
	env.glow_enabled = true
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


func _plant_forest() -> void:
	var script := load("res://scripts/tree.gd")
	var placed := 0
	var tries := 0
	while placed < TREE_COUNT and tries < TREE_COUNT * 6:
		tries += 1
		var x := rng.randf_range(-TerrainField.HALF + 12, TerrainField.HALF - 12)
		var z := rng.randf_range(-TerrainField.HALF + 12, TerrainField.HALF - 12)
		if Vector2(x, z).length() < 9.0:
			continue
		# 숲이 군락을 이루도록 노이즈가 높은 곳에 더 많이 심는다.
		if terrain.detail.get_noise_2d(x * 0.3, z * 0.3) < -0.15:
			continue
		var tree := StaticBody3D.new()
		tree.set_script(script)
		tree.position = Vector3(x, terrain.height_at(x, z) - 0.1, z)
		add_child(tree)
		placed += 1


func _spawn_animal(kind: String) -> void:
	var a := CharacterBody3D.new()
	a.set_script(load("res://scripts/animal.gd"))
	a.setup(kind, self, rng.randi())
	var ang := rng.randf() * TAU
	var r := rng.randf_range(14.0, TerrainField.HALF - 20.0)
	var x := cos(ang) * r
	var z := sin(ang) * r
	a.position = Vector3(x, terrain.height_at(x, z) + 0.3, z)
	animals.add_child(a)


func _spawn_wraith() -> void:
	var w := Node3D.new()
	w.set_script(load("res://scripts/frost_wraith.gd"))
	w.world = self
	var ang := rng.randf() * TAU
	var p := player_position() + Vector3(cos(ang), 0, sin(ang)) * 26.0
	p.x = clampf(p.x, -TerrainField.HALF + 8, TerrainField.HALF - 8)
	p.z = clampf(p.z, -TerrainField.HALF + 8, TerrainField.HALF - 8)
	p.y = terrain.height_at(p.x, p.z)
	w.position = p
	wraiths.add_child(w)


func _add_campfire(pos: Vector3) -> Node:
	var f := StaticBody3D.new()
	f.set_script(load("res://scripts/campfire.gd"))
	f.position = pos
	fires.add_child(f)
	return f


func player_position() -> Vector3:
	return player.global_position if player != null and player.is_inside_tree() else Vector3.ZERO


func lit_fire_positions() -> Array:
	var out := []
	for f in fires.get_children():
		if f.lit():
			out.append(f.global_position)
	return out


func aim_text() -> String:
	if state.dead:
		return ""
	var t: Node = player.target()
	return t.describe() if t != null else ""


func _process(delta: float) -> void:
	var p := player_position()
	state.near_fire = false
	for fp in lit_fire_positions():
		if fp.distance_to(p) < CampfireState.WARM_RADIUS:
			state.near_fire = true
	var chill := 0.0
	for w in wraiths.get_children():
		if w.chilling():
			chill += 12.0
	state.frost_pressure = chill
	if playing:
		state.tick(delta)
		_tick_spawns(delta)
	for n in state.take_notes():
		hud.push_note(n, Time.get_ticks_msec() / 1000.0)
	if state.dead and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_update_sky()


func _tick_spawns(delta: float) -> void:
	wraith_timer -= delta
	if state.is_night() and wraith_timer <= 0.0:
		wraith_timer = 20.0
		if wraiths.get_child_count() < MAX_WRAITHS:
			_spawn_wraith()
	animal_timer -= delta
	if animal_timer <= 0.0:
		animal_timer = 30.0
		var rabbits := 0
		var deer := 0
		for a in animals.get_children():
			if a.kind == "rabbit": rabbits += 1
			else: deer += 1
		if rabbits < RABBITS: _spawn_animal("rabbit")
		if deer < DEER: _spawn_animal("deer")


func _update_sky() -> void:
	var d := state.daylight()
	var phase := fmod(state.clock, SurvivalState.PERIOD) / SurvivalState.DAY_SECONDS
	sun.rotation_degrees.x = lerpf(-10.0, -170.0, clampf(phase, 0.0, 1.0))
	sun.light_energy = 1.1 * d
	sun.light_color = Color(1.0, 0.72, 0.5).lerp(Color(1.0, 0.96, 0.88), d)
	sky_mat.sky_top_color = Color(0.02, 0.03, 0.07).lerp(Color(0.32, 0.5, 0.72), d)
	sky_mat.sky_horizon_color = Color(0.06, 0.07, 0.12).lerp(Color(0.85, 0.7, 0.55), d)
	sky_mat.ground_horizon_color = sky_mat.sky_horizon_color
	sky_mat.ground_bottom_color = Color(0.02, 0.02, 0.03).lerp(Color(0.2, 0.22, 0.2), d)
	env.ambient_light_color = Color(0.05, 0.07, 0.12).lerp(Color(0.55, 0.58, 0.6), d)
	env.ambient_light_energy = lerpf(0.12, 0.7, d)
	env.fog_light_color = Color(0.03, 0.05, 0.08).lerp(Color(0.55, 0.62, 0.6), d)


func _unhandled_input(event: InputEvent) -> void:
	if state.dead:
		if event is InputEventKey and event.pressed and event.keycode == KEY_ENTER:
			respawn()
		return
	if not playing:
		if (event is InputEventMouseButton and event.pressed) or (event is InputEventKey and event.pressed and event.keycode == KEY_ENTER):
			playing = true
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	if event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			interact()
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			KEY_Q:
				state.feed_ember()
			KEY_F:
				plant_campfire()
			KEY_E:
				state.eat()


## 좌클릭: 조준한 대상에 따라 가지 꺾기, 사냥, 모닥불 돌보기.
func interact() -> void:
	if player.cooldown > 0.0:
		return
	player.cooldown = player.HIT_COOLDOWN
	var t: Node = player.target()
	if t == null:
		return
	if t.is_in_group("tree"):
		var got: String = t.harvest()
		if got != "":
			state.add(got)
			state.note("%s +1" % SurvivalState.ITEM_NAMES[got])
	elif t.is_in_group("animal"):
		var loot: Dictionary = t.hit()
		for k in loot:
			state.add(k, loot[k])
		if not loot.is_empty():
			state.note("사냥 성공 · 고기 +%d  기름 +%d" % [loot.get("meat", 0), loot.get("tallow", 0)])
	elif t.is_in_group("campfire"):
		tend_fire(t)


func tend_fire(f: Node) -> void:
	if f.lit():
		if state.inventory["branch"] <= 0:
			state.note("모닥불에 넣을 나뭇가지가 없습니다")
		elif f.state.feed_branch():
			state.inventory["branch"] -= 1
			state.note("모닥불에 가지를 넣었습니다")
		else:
			state.note("모닥불이 충분히 타고 있습니다")
	elif state.ember >= 10.0:
		f.state.relight()
		state.ember -= 8.0
		state.note("불씨를 나눠 꺼진 모닥불을 다시 붙였습니다")
	else:
		state.note("불씨가 너무 약해 다시 붙일 수 없습니다")


func plant_campfire() -> void:
	if state.plant_campfire():
		_add_campfire(player.fire_spot())


func respawn() -> void:
	state.respawn()
	player.global_position = Vector3(0, terrain.height_at(0, 0) + 0.2, 0)
	player.velocity = Vector3.ZERO
	for w in wraiths.get_children():
		w.queue_free()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
