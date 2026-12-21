class_name World
extends Node3D
## 2.1의 메인 장면. 새로 시작할 때마다 시드가 다른 1km 숲을 만들고,
## 생존 규칙·양손 동작·짐승과 새·날씨·그림자·탈것·미니게임·화면을 묶는다.

const AUTOSAVE := 30.0
const MINIGAMES := {
	"fishing": "res://scripts/minigames/fishing_panel.gd",
	"rhythm": "res://scripts/minigames/rhythm_panel.gd",
	"kiln": "res://scripts/minigames/kiln_panel.gd",
	"catch": "res://scripts/minigames/catch_panel.gd",
	"dig": "res://scripts/minigames/dig_panel.gd",
}
const START := Vector3(0, 0, 3.0)
const FOG_SIZE := 128

## 장면을 다시 불러올 때 넘겨주는 값: "" 제목 화면, "new" 새 숲, "continue" 이어하기, "join" LAN 참가
static var next_mode := ""
static var next_seed := 0
static var join_data := {}
## LAN 화면에서 고른 캐릭터: 저장된 숲을 열 때도 이 캐릭터로 들어간다
static var character_override := ""
## 검사·캡처용: 0이 아니면 타이틀 화면의 숲도 이 시드로 만든다.
static var test_seed := 0

var world_seed := 0
var state := SurvivalState.new()
var terrain: TerrainField
var chunks: Node3D
var rng := RandomNumberGenerator.new()
var playing := false
var built := false
var player: CharacterBody3D
var forest: Node3D
var scatter: Node3D
var spawner: Node
var weather: Node3D
var interact: Node
var net: Node
var sound: SoundBank
var hud: Control
## 2.16 함께하기 채팅
var chat: Control
var vignette: ColorRect
var menu: Control
var minigame_layer: Control
var active_minigame: Control
var loading: Control
var sun: DirectionalLight3D
var moon: DirectionalLight3D
var env: Environment
var sky_mat: ShaderMaterial
var fires: Node3D
var beacons: Node3D
var animals: Node3D
var birds: Node3D
var wraiths: Node3D
var moth_patches: Node3D
var dig_sites: Node3D
var pickups: Node3D
## 2.18 바닥에 꽂은 횃불(standing_torch.gd)
var torches: Node3D
var vehicles: Node3D
var props: Node3D
## 2.16: 지은 집과 밭(builder.gd)
var builds: Node3D
var altar: Node3D
var workbench: Node3D
var plan := {}
var save_timer := 0.0
var last_day := 0
## 2.14: '세 번의 밤' 임무로 센 마지막 날. 죽고 다시 시작해 다음 아침으로 넘어가거나,
## LAN 참가자의 시계가 호스트 시계로 뒤로 당겨졌다 다시 넘어갈 때는 세지 않는다.
var dawn_day := 0
var hurt_flash := 0.0
var thorn_cooldown := 0.0
var death_shown := false
var ending_shown := false
var ended := false
var fog: Image
var fog_dirty := true
var fog_timer := 0.0
var map_texture: ImageTexture
var tutorial := Tutorial.new()
var pickup_uid := 1
var local_uid := 1
var ash_beat: AudioStreamPlayer
var flash_light: OmniLight3D
var flash_t := 0.0
var cam_focus: Variant = null
var water_mat: ShaderMaterial


func _ready() -> void:
	sound = SoundBank.new()
	sound.name = "Sound"
	add_child(sound)
	Settings.load_settings()
	Controls.setup()
	Settings.apply_audio()
	_build_environment()
	_build_ui()
	loading.visible = true
	call_deferred("_build_world")


## 로딩 화면에 단계를 알리고 한 프레임 쉰다(불씨가 움직이게)
func _load_step(p: float, text: String) -> void:
	if loading != null:
		loading.set_step(p, text)
	await get_tree().process_frame


func _group_node(n: String) -> Node3D:
	var node := Node3D.new()
	node.name = n
	add_child(node)
	return node


# ── 세계 만들기 ──────────────────────────────────────

func _pick_seed() -> int:
	match next_mode:
		"new":
			return next_seed
		"join":
			return int(join_data.get("seed", 1))
	if test_seed != 0:
		return test_seed
	var saved := SaveGame.peek_seed()
	if saved != 0:
		return saved
	var r := RandomNumberGenerator.new()
	r.randomize()
	return r.randi_range(1, 2000000000)


func _build_world() -> void:
	# 2.18: 만드는 동안은 월드 처리를 멈추고, 단계 사이에 한 프레임씩 쉬어 로딩 화면의 불씨가 움직이게 한다
	process_mode = Node.PROCESS_MODE_DISABLED
	await get_tree().process_frame
	await get_tree().process_frame
	await _load_step(0.04, "땅을 고르는 중")
	world_seed = _pick_seed()
	rng.seed = world_seed
	terrain = TerrainField.new(world_seed)
	# 고해상도 지도는 지형 격자가 준비된 뒤, 나머지 월드를 만드는 동안 계산한다.
	terrain.build_grid()
	var map_job := Thread.new()
	var map_started := map_job.start(terrain.map_image.bind(1536)) == OK
	await _load_step(0.22, "산과 호수를 빚는 중")
	chunks = Node3D.new()
	chunks.name = "Terrain"
	chunks.set_script(load("res://scripts/world/terrain_chunks.gd"))
	chunks.setup(terrain)
	add_child(chunks)
	chunks.build_far()
	chunks.focus = START
	chunks.build_near_now(START, 200.0)
	var ground := StaticBody3D.new()
	ground.name = "Ground"
	var col := CollisionShape3D.new()
	col.shape = terrain.build_shape()
	col.scale = Vector3(TerrainField.STEP, 1, TerrainField.STEP)
	ground.add_child(col)
	add_child(ground)
	_build_water()
	await _load_step(0.42, "숲에 나무를 심는 중")
	fires = _group_node("Fires")
	beacons = _group_node("Beacons")
	animals = _group_node("Animals")
	birds = _group_node("Birds")
	wraiths = _group_node("Wraiths")
	moth_patches = _group_node("MothPatches")
	dig_sites = _group_node("DigSites")
	pickups = _group_node("Pickups")
	torches = _group_node("Torches")
	vehicles = _group_node("Vehicles")
	props = _group_node("Props")
	builds = Node3D.new()
	builds.name = "Builds"
	builds.set_script(load("res://scripts/world/builder.gd"))
	builds.world = self
	add_child(builds)
	plan = Landmarks.plan(terrain, world_seed)
	forest = Node3D.new()
	forest.name = "Forest"
	forest.set_script(load("res://scripts/world/forest.gd"))
	var ex: Array[Vector3] = []
	ex.assign(plan.exclusions)
	forest.setup(self, terrain, world_seed, ex)
	add_child(forest)
	await _load_step(0.58, "돌과 풀, 덤불을 놓는 중")
	scatter = Node3D.new()
	scatter.name = "Scatter"
	scatter.set_script(load("res://scripts/world/scatter.gd"))
	scatter.setup(self, terrain, world_seed)
	add_child(scatter)
	Landmarks.build(self, plan)
	await _load_step(0.7, "야영지와 봉화대를 세우는 중")
	player = CharacterBody3D.new()
	player.name = "Player"
	player.set_script(load("res://scripts/actors/player.gd"))
	player.world = self
	add_child(player)
	_place_player_at_start()
	interact = Node.new()
	interact.name = "Interact"
	interact.set_script(load("res://scripts/world/interact.gd"))
	interact.world = self
	add_child(interact)
	spawner = Node.new()
	spawner.name = "Spawner"
	spawner.set_script(load("res://scripts/world/spawner.gd"))
	spawner.setup(self, world_seed)
	add_child(spawner)
	weather = Node3D.new()
	weather.name = "Weather"
	weather.set_script(load("res://scripts/world/weather.gd"))
	weather.world = self
	add_child(weather)
	net = Node.new()
	net.name = "Net"
	net.set_script(load("res://scripts/net/net.gd"))
	net.world = self
	net.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(net)
	flash_light = OmniLight3D.new()
	flash_light.light_color = Color(1.0, 0.75, 0.4)
	flash_light.omni_range = 14.0
	flash_light.visible = false
	add_child(flash_light)
	fog = Image.create(FOG_SIZE, FOG_SIZE, false, Image.FORMAT_L8)
	fog.fill(Color(0, 0, 0))
	scatter.show_now(START)
	apply_settings()
	ash_beat = sound.ambient("heartbeat")
	sound.ambient("wind")
	sound.ambient("night")
	last_day = state.day_number()
	forest.new_day(last_day)
	spawner.refresh_dig_sites(last_day)
	await _load_step(0.86, "짐승과 새가 자리를 잡는 중")
	if map_started:
		while map_job.is_alive():
			await _load_step(0.94, "지도를 그리는 중")
		map_texture = ImageTexture.create_from_image(map_job.wait_to_finish())
	else:
		map_image()
	process_mode = Node.PROCESS_MODE_INHERIT
	built = true
	hud.world_ready()
	loading.set_step(1.0, "다 됐어요")
	loading.fade_out()
	var mode := next_mode
	next_mode = ""
	match mode:
		"new":
			start_game(false)
		"continue":
			start_game(true)
		"join":
			net.finish_join(join_data)
		_:
			menu.show_title(SaveGame.exists())
	if Net.host_next:
		Net.host_next = false
		if Net.host_next_online:
			Net.host_next_online = false
			net.start_host_online()
		else:
			net.start_host()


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


## 호수마다 물판을 하나씩. 가장자리는 지형 아래로 숨는다.
func _build_water() -> void:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/water.gdshader")
	water_mat = m
	for lake in terrain.lakes:
		var water := MeshInstance3D.new()
		water.name = "Water_%d" % lake.id
		var plane := PlaneMesh.new()
		var size: float = float(lake.r) * 2.6 + 12.0
		plane.size = Vector2(size, size)
		var sub := clampi(int(size / 3.0), 8, 96)
		plane.subdivide_width = sub
		plane.subdivide_depth = sub
		water.mesh = plane
		water.material_override = m
		var c: Vector2 = lake.c
		water.position = Vector3(c.x, TerrainField.WATER_Y, c.y)
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(water)


func _place_player_at_start() -> void:
	player.global_position = Vector3(START.x, terrain.height_at(START.x, START.z) + 0.3, START.z)
	player.rotation.y = 0.0
	player.velocity = Vector3.ZERO


## hearth(2.17): 집 안 화덕. pos.y(집 바닥)에 놓고 집과 같은 쪽을 본다.
func add_campfire(pos: Vector3, fuel: float = -1.0, hearth := false, yaw := 0.0) -> Node:
	var f := StaticBody3D.new()
	f.set_script(load("res://scripts/actors/campfire.gd"))
	f.world = self
	f.hearth = hearth
	# 2.18: 집 바닥 위에 놓은 모닥불은 바닥 높이(예전 저장처럼 높이가 0이면 그 자리 바닥·땅)
	var gy := ground_at(pos)
	f.position = pos if hearth else Vector3(pos.x, pos.y if pos.y > gy - 0.05 and pos.y < gy + 0.8 else gy, pos.z)
	f.rotation.y = yaw
	if fuel >= 0.0:
		f.state.fuel = fuel
	fires.add_child(f)
	return f


func add_vehicle(kind: String, pos: Vector3, yaw: float, repaired: bool = false) -> Node:
	var v := StaticBody3D.new()
	v.set_script(load("res://scripts/actors/vehicle.gd"))
	v.world = self
	v.kind = kind
	v.repaired = repaired
	v.position = pos
	v.rotation.y = yaw
	vehicles.add_child(v)
	return v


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
	chat = Control.new()
	chat.set_script(load("res://scripts/ui/chat.gd"))
	chat.world = self
	layer.add_child(chat)
	minigame_layer = Control.new()
	minigame_layer.name = "Minigames"
	minigame_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	minigame_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(minigame_layer)
	menu = Control.new()
	menu.set_script(load("res://scripts/ui/menu.gd"))
	menu.world = self
	layer.add_child(menu)
	loading = Control.new()
	loading.set_script(load("res://scripts/ui/loading.gd"))
	layer.add_child(loading)


# ── 진행 ─────────────────────────────────────────────

func start_game(load_save: bool) -> void:
	if load_save and SaveGame.exists():
		if not SaveGame.load_into(self):
			state.note("저장을 읽지 못해 새 숲에서 시작합니다")
	playing = true
	death_shown = false
	menu.hide_all()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	sound.play("ignite", -6.0)
	if not load_save:
		state.character = Characters.valid(Settings.character)
	if character_override != "":
		state.character = Characters.valid(character_override)
		character_override = ""
	player.hands.set_look(state.character)
	dawn_day = state.day_number()
	if not load_save:
		tutorial.reset()
		state.grant(Farming.STARTER)
		state.note("등불 속 불씨가 꺼지면 죽어요. 떨어진 가지를 주워 불씨에 넣으세요 ({feed})")
	if state.dead:
		_on_death()


## 새 숲: 저장을 지우고 새 시드로 장면을 다시 만든다.
func new_game() -> void:
	SaveGame.erase()
	var r := RandomNumberGenerator.new()
	r.randomize()
	next_seed = r.randi_range(1, 2000000000)
	next_mode = "new"
	net.shutdown()
	get_tree().reload_current_scene()


func continue_game(for_lan: bool = false) -> void:
	# 2.14: LAN 화면에서 고른 캐릭터는 LAN으로 숲을 열 때만 쓴다. 들어가기에 실패한 뒤 그냥 이어하면
	# 저장된 캐릭터가 LAN 화면에서 고른 캐릭터로 바뀌던 문제.
	if not for_lan:
		character_override = ""
	if SaveGame.peek_seed() == world_seed:
		start_game(true)
	else:
		next_mode = "continue"
		get_tree().reload_current_scene()


func to_title() -> void:
	autosave()
	net.shutdown()
	next_mode = ""
	get_tree().reload_current_scene()


func menu_open() -> bool:
	return menu != null and menu.is_open()


## 2.16: 채팅 입력 중(움직이거나 도구를 쓰지 않는다)
func chatting() -> bool:
	return chat != null and chat.opened


func player_position() -> Vector3:
	return player.global_position if player != null and player.is_inside_tree() else START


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
	if state.torch_time > 0.0 and player != null and player.held == "torch":
		var tp: Vector3 = player.global_position
		out.append(Vector4(tp.x, tp.y, tp.z, 2.5))
	if torches != null:
		for st in torches.get_children():
			if st.lit():
				var sp: Vector3 = st.global_position
				out.append(Vector4(sp.x, sp.y, sp.z, StandingTorch.RADIUS))
	return out


func _process(delta: float) -> void:
	if not built:
		return
	var p := player_position()
	chunks.focus = p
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
	state.vehicle = player.vehicle.kind if player.vehicle != null else ""
	hurt_flash = maxf(hurt_flash - delta * 1.5, minf(1.0, chill / 9.0))
	if playing and not menu_open() and not state.dead and active_minigame == null:
		_check_thorns(delta, p)
		state.tick(delta)
		save_timer += delta
		if save_timer >= AUTOSAVE:
			save_timer = 0.0
			autosave()
	elif playing and active_minigame != null and not state.dead:
		state.tick(delta)
	elif playing and menu_open() and not state.dead and net != null and net.is_online():
		# 2.14: LAN에서는 가방·제작·지도·메뉴를 열어도 숲의 시간이 흐른다. 전에는 방장이 창을 열면
		# 시계와 모닥불이 멈춰, 동료 화면의 시간과 연료가 몇 초마다 뒤로 되돌아갔다.
		state.tick(delta)
	# 2.0 버그: 죽은 채 저장된 판을 이어하면 사망 화면이 뜨지 않았다. 이제는 한 번이라도 안 띄웠으면 띄운다.
	if playing and state.dead and not death_shown:
		_on_death()
	if state.day_number() != last_day:
		last_day = state.day_number()
		_on_new_day()
	if state.beacons_lit >= SurvivalState.BEACON_COUNT and not ending_shown and playing and not state.dead:
		_on_ending()
	for n in state.take_notes():
		hud.push_note(n)
	fog_timer -= delta
	if fog_timer <= 0.0:
		fog_timer = 0.5
		_reveal(p)
	tutorial.tick(self)
	flash_t = maxf(0.0, flash_t - delta * 12.0)
	flash_light.visible = flash_t > 0.0
	flash_light.light_energy = flash_t * 6.0
	_update_sky()
	_update_audio()
	_update_vignette()


func _on_new_day() -> void:
	forest.new_day(last_day)
	scatter.new_day(last_day)
	spawner.refresh_dig_sites(last_day)
	if playing:
		state.note("%d일차 아침이 밝았습니다. 새 송진 옹이와 빛나는 균열이 생겼어요" % last_day)
		Records.note_day(last_day)
		if not state.dead and last_day > dawn_day:
			dawn_day = last_day
			tutorial_event("dawn")
		autosave()


func _on_death() -> void:
	death_shown = true
	if active_minigame != null:
		close_minigame({})
	if player.vehicle != null:
		exit_vehicle(true)
	# 2.18: 가방 물건을 쓰러진 자리에 모두 떨군다
	if not state.death_drop.is_empty():
		# 2.19: 도구의 닳음은 떨군 물건에 옮겨 담는다(주운 사람이 이어 쓴다)
		var wear := {}
		for id in state.death_drop:
			var w := Durability.left_or_new(state, str(id))
			if w >= 0:
				wear[id] = w
			state.wear.erase(id)
		# 2.19: 손이 닿지 않는 깊은 물에서 쓰러지면 가까운 물가에 떨군다
		var at: Vector3 = player.global_position + Vector3(0, 0.8, 0)
		if is_deep_water(at):
			var shore := shore_near(at)
			if shore.is_finite():
				at = shore + Vector3(0, 0.8, 0)
				state.note("물이 깊어 떨군 물건이 가까운 물가로 떠밀려 갔어요")
		drop_items(state.death_drop, at, Vector3.ZERO, true, wear)
		state.death_drop = {}
	sound.play("death", -2.0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	menu.show_death()
	autosave()


func respawn() -> void:
	# 2.17: 함께할 때는 시계를 넘기지 않는다(방장이 죽어도 모두의 시간이 아침으로 건너뛰지 않게).
	state.respawn(net == null or not net.is_online())
	# 혼자일 때 다시 시작하면 다음 날 아침으로 넘어간다. 살아서 맞은 아침이 아니므로 임무로 세지 않는다.
	dawn_day = maxi(dawn_day, state.day_number())
	death_shown = false
	_place_player_at_start()
	# 2.17: 누워 본 침대가 남아 있으면 그 집에서 일어난다
	var bed := home_bed()
	if bed != null:
		player.global_position = bed.wake_spot()
		player.rotation.y = bed.global_rotation.y + PI * 0.5
		state.note("집 침대에서 다시 일어났어요")
	elif state.has_home():
		state.home = Vector3.INF
		state.note("침대가 없어져 야영지에서 다시 시작해요")
	for w in wraiths.get_children():
		w.queue_free()
	menu.hide_all()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	sound.play("ignite", -4.0)
	player.select("hand")
	if net != null:
		net.on_respawn()


## 2.17 누워 본 침대(다시 시작할 곳). 없으면 null.
func home_bed() -> Node:
	if not state.has_home():
		return null
	for b in get_tree().get_nodes_in_group("bed"):
		if is_instance_valid(b) and b.is_inside_tree() and (b as Node3D).global_position.distance_to(state.home) < 1.2:
			return b
	return null


## 2.17 침대에 누워 보기: 다시 시작할 곳으로 정한다
func lie_down(bed: Node) -> void:
	if bed.is_home():
		state.note("이미 이 침대에서 다시 시작해요")
		return
	state.home = (bed as Node3D).global_position
	player.hands.grab()
	sound.play("ui", -4.0)
	state.note("이 침대를 다시 시작할 곳으로 정했어요 · 쓰러지면 야영지 대신 여기서 일어나요")
	tutorial_event("bed")
	autosave()


func _on_ending() -> void:
	ending_shown = true
	ended = true
	Records.finish(state)
	autosave()
	sound.play("ending_chime", 0.0)
	menu.show_ending()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func autosave() -> void:
	if has_meta("skip_save") or not playing or not built or (net != null and net.is_client()):
		return
	SaveGame.save_from(self)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		autosave()


# ── 지도 안개 ────────────────────────────────────────

func _reveal(p: Vector3) -> void:
	var r := 70.0 if player.vehicle == null or not player.vehicle.is_flying() else 140.0
	r *= Characters.reveal_factor(state.character)
	var cx := (p.x + TerrainField.HALF) / TerrainField.SIZE * FOG_SIZE
	var cz := (p.z + TerrainField.HALF) / TerrainField.SIZE * FOG_SIZE
	var rr := r / TerrainField.SIZE * FOG_SIZE
	for y in range(int(cz - rr) - 1, int(cz + rr) + 2):
		for x in range(int(cx - rr) - 1, int(cx + rr) + 2):
			if x < 0 or y < 0 or x >= FOG_SIZE or y >= FOG_SIZE:
				continue
			var d := Vector2(x + 0.5 - cx, y + 0.5 - cz).length() / rr
			if d < 1.0:
				var v := clampf((1.0 - d) * 2.5, 0.0, 1.0)
				if v > fog.get_pixel(x, y).r:
					fog.set_pixel(x, y, Color(v, v, v))
					fog_dirty = true


func fog_bytes() -> String:
	return Marshalls.raw_to_base64(fog.get_data().compress(FileAccess.COMPRESSION_DEFLATE))


func load_fog(b64: String) -> void:
	if b64 == "":
		return
	var raw := Marshalls.base64_to_raw(b64).decompress(FOG_SIZE * FOG_SIZE, FileAccess.COMPRESSION_DEFLATE)
	if raw.size() == FOG_SIZE * FOG_SIZE:
		fog = Image.create_from_data(FOG_SIZE, FOG_SIZE, false, Image.FORMAT_L8, raw)
		fog_dirty = true


func map_image() -> ImageTexture:
	if map_texture == null:
		map_texture = ImageTexture.create_from_image(terrain.map_image(1536))
	return map_texture


## 미니맵에 덮을 안개(가 보지 않은 곳은 어둡게). 안개가 걷힐 때만 다시 만든다.
var _fog_texture: ImageTexture


func fog_texture() -> ImageTexture:
	if _fog_texture != null and not fog_dirty:
		return _fog_texture
	var src := fog.get_data()
	var out := PackedByteArray()
	out.resize(src.size() * 4)
	for i in src.size():
		# RGBA를 명시해 Compatibility 렌더러에서도 안개의 투명도를 유지한다.
		out[i * 4] = 8
		out[i * 4 + 1] = 12
		out[i * 4 + 2] = 16
		out[i * 4 + 3] = 255 - src[i]
	var img := Image.create_from_data(FOG_SIZE, FOG_SIZE, false, Image.FORMAT_RGBA8, out)
	if _fog_texture == null:
		_fog_texture = ImageTexture.create_from_image(img)
	else:
		_fog_texture.update(img)
	fog_dirty = false
	return _fog_texture


# ── 하늘, 소리, 화면 효과 ─────────────────────────────

func _update_sky() -> void:
	var d := state.daylight()
	var t := fmod(state.clock, SurvivalState.PERIOD)
	var day_phase := clampf(t / SurvivalState.DAY_SECONDS, 0.0, 1.0)
	var elevation := sin(day_phase * PI)
	sun.rotation = Vector3(-lerpf(4.0, 176.0, day_phase) * PI / 180.0, deg_to_rad(28.0), 0)
	var dusk := clampf(1.0 - absf(elevation - 0.15) * 4.0, 0.0, 1.0) * (1.0 if t < SurvivalState.DAY_SECONDS + 60.0 else 0.0)
	var mod: Vector3 = weather.sky_mod() if weather != null else Vector3.ZERO
	var gloom := mod.x
	sun.light_energy = 1.25 * d * (1.0 - gloom * 0.7)
	sun.light_color = Color(1.0, 0.62, 0.4).lerp(Color(1.0, 0.95, 0.86), clampf(elevation * 1.6, 0.0, 1.0))
	sun.visible = d > 0.01
	var night_phase := clampf((t - SurvivalState.DAY_SECONDS) / SurvivalState.NIGHT_SECONDS, 0.0, 1.0)
	moon.rotation = Vector3(-lerpf(20.0, 160.0, night_phase) * PI / 180.0, deg_to_rad(-40.0), 0)
	moon.light_energy = 0.16 * (1.0 - d) * (1.0 - gloom) + mod.y * 1.6
	moon.visible = d < 0.99 or mod.y > 0.01
	sky_mat.set_shader_parameter("sun_dir", sun.global_transform.basis.z)
	sky_mat.set_shader_parameter("moon_dir", moon.global_transform.basis.z)
	sky_mat.set_shader_parameter("daylight", d * (1.0 - gloom * 0.5))
	sky_mat.set_shader_parameter("dusk", dusk * (1.0 - gloom))
	env.ambient_light_color = Color(0.1, 0.13, 0.22).lerp(Color(0.62, 0.62, 0.6), d).lerp(Color(0.7, 0.75, 0.9), mod.y)
	env.ambient_light_energy = lerpf(0.22, 0.75, d) * (1.0 - gloom * 0.35) + mod.y * 2.0
	var fog_day := Color(0.66, 0.68, 0.62).lerp(Color(0.9, 0.62, 0.42), dusk * 0.7).lerp(Color(0.5, 0.53, 0.56), gloom)
	var fog_col := Color(0.04, 0.06, 0.1).lerp(fog_day, d)
	fog_col = fog_col.lerp(Color(0.78, 0.58, 0.36) * maxf(d, 0.25), mod.z)
	env.fog_light_color = fog_col
	env.fog_sky_affect = lerpf(0.35, 0.94, mod.z)
	env.fog_density = lerpf(0.016, 0.0042, d) + dusk * 0.003 + gloom * 0.006 + mod.z * 0.05
	env.fog_height_density = lerpf(0.07, 0.03, d)
	if water_mat != null:
		water_mat.set_shader_parameter("sun_dir", sun.global_transform.basis.z)
		water_mat.set_shader_parameter("sun_color", sun.light_color)
		water_mat.set_shader_parameter("sky_amount", d * (1.0 - gloom * 0.6))


func _update_audio() -> void:
	var d := state.daylight()
	var in_game := playing and not state.dead
	sound.ambient("wind").volume_db = lerpf(-12.0, -18.0, d) if in_game else -26.0
	sound.ambient("night").volume_db = lerpf(-14.0, -50.0, d) if in_game else -80.0
	ash_beat.volume_db = -4.0 if in_game and state.ember_out() else -80.0
	var region := terrain.region_name(player_position().x, player_position().z) if built else ""
	sound.update_music(self, region)


func _update_vignette() -> void:
	var m := vignette.material as ShaderMaterial
	m.set_shader_parameter("cold", clampf((40.0 - state.warmth) / 40.0, 0.0, 1.0) if playing else 0.0)
	m.set_shader_parameter("ash", 1.0 if playing and state.ember_out() and not state.dead else 0.0)
	m.set_shader_parameter("dark", clampf((30.0 - state.ember) / 30.0, 0.0, 1.0) * (1.0 - state.daylight() * 0.6) if playing else 0.0)
	m.set_shader_parameter("hurt", hurt_flash)
	m.set_shader_parameter("sand", state.sandstorm if playing and not state.sheltered else 0.0)


func apply_settings() -> void:
	Settings.apply_audio()
	Settings.apply_display(get_viewport())
	if player != null:
		player.mouse_sensitivity = 0.0025 * Settings.sensitivity
		player.base_fov = Settings.fov
	var high := Settings.quality == "high"
	if water_mat != null:
		water_mat.set_shader_parameter("reflections", high)
	env.ssao_enabled = high
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.4
	sun.directional_shadow_max_distance = 90.0 if high else 50.0
	RenderingServer.directional_shadow_atlas_set_size(4096 if high else 2048, true)
	get_viewport().msaa_3d = Viewport.MSAA_2X if high else Viewport.MSAA_DISABLED


# ── 입력 ─────────────────────────────────────────────

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("fullscreen"):
		Settings.toggle_fullscreen(get_viewport())
		return
	if not built or not playing or state.dead:
		return
	if active_minigame != null:
		if event.is_action_pressed("pause"):
			active_minigame.cancel()
		return
	if menu_open() or chatting():
		return
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	# 2.16 짓기: 자리를 고르는 동안에는 좌클릭이 놓기, 휠이 돌리기, 우클릭·Esc·짓기 키가 그만두기다.
	if builds.placing != "":
		if event.is_action_pressed("attack"):
			# 2.18: 입력을 처리하는 도중이 아니라 프레임 끝에서 놓는다(밭 놓다 튕김 막기)
			builds.confirm.call_deferred()
			return
		if event.is_action_pressed("aim") or event.is_action_pressed("pause") or event.is_action_pressed("build"):
			builds.cancel()
			state.note("짓기를 그만뒀어요")
			return
		if event.is_action_pressed("tool_next"):
			builds.turn(1)
			return
		if event.is_action_pressed("tool_prev"):
			builds.turn(-1)
			return
	if event.is_action_pressed("attack"):
		interact.primary()
	elif event.is_action_pressed("aim"):
		interact.secondary(true)
	elif event.is_action_released("aim"):
		interact.secondary(false)
	elif event.is_action_pressed("pause"):
		menu.show_pause()
	elif event.is_action_pressed("inventory"):
		menu.show_inventory()
	elif event.is_action_pressed("craft"):
		open_craft(near_bench())
	elif event.is_action_pressed("build"):
		open_build()
	elif event.is_action_pressed("map"):
		menu.show_map()
	elif event.is_action_pressed("missions"):
		menu.show_missions()
	# 2.17 함께하기: 사람·음성 화면, 마이크 계속 켜기
	elif event.is_action_pressed("people") and net != null and net.is_online():
		menu.show_people()
	elif event.is_action_pressed("mic_toggle") and net != null and net.is_online():
		net.voice.toggle_open()
	elif event.is_action_pressed("feed"):
		feed_lantern()
	elif event.is_action_pressed("campfire"):
		plant_campfire()
	elif event.is_action_pressed("eat"):
		if state.eat() != "":
			player.hands.eat()
			sound.play("eat", -4.0, 0.08)
	elif event.is_action_pressed("use"):
		interact.use()
	elif event.is_action_pressed("tool_next"):
		player.cycle(1)
	elif event.is_action_pressed("tool_prev"):
		player.cycle(-1)
	else:
		# 2.18: 숫자 키는 아래 칸의 차례(얻은 차례로 채워진다)
		for k in Hotbar.KEYS:
			if event.is_action_pressed("slot_%d" % (k + 1)):
				player.select_index(k)


# ── 행동 ─────────────────────────────────────────────

func feed_lantern() -> void:
	if state.feed_ember() != "":
		player.hands.feed()
		sound.play("feed", -4.0, 0.08)
		Fx.burst(self, player.lantern_rig.global_position, "ember")
		tutorial_event("feed")


## 2.18 횃불 꽂기(횃불을 들고 우클릭): 타고 있던 횃불을 발 앞 땅에 꽂는다. 꺼져 있으면 새 횃불에 불을 붙여 꽂는다.
func plant_torch() -> bool:
	if state.dead or player.vehicle != null:
		return false
	var fwd: Vector3 = -player.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var at: Vector3 = player.global_position + fwd * 1.1
	if terrain.is_water(at.x, at.z) and terrain.height_at(at.x, at.z) < TerrainField.WATER_Y:
		state.note("물에는 횃불을 꽂을 수 없어요")
		return false
	var time := state.torch_time
	if time <= 0.0:
		if not state.light_torch():
			return false
		time = state.torch_time
	at.y = ground_at(at)
	state.torch_time = 0.0
	add_torch(at, time)
	if net != null:
		net.event("torch_plant", {"at": [at.x, at.y, at.z], "time": time})
	player.hands.grab()
	player.select("hand")
	sound.play_at(self, at, "thud", -6.0, 20.0)
	state.note("횃불을 꽂았어요 · 둘레를 밝히고 밤 짐승이 못 다가와요. 바라보고 {use}로 뽑아요")
	tutorial_event("plant_torch")
	return true


func add_torch(at: Vector3, time: float) -> Node:
	var st := StaticBody3D.new()
	st.set_script(load("res://scripts/world/standing_torch.gd"))
	st.world = self
	st.time_left = clampf(time, 1.0, SurvivalState.TORCH_SECONDS)
	st.position = at
	torches.add_child(st)
	return st


## 꽂아 둔 횃불 at 곁(0.6m 안)의 것
func torch_at(at: Vector3) -> Node:
	for st in torches.get_children():
		if st.global_position.distance_to(at) < 0.6 and not st.is_queued_for_deletion():
			return st
	return null


## 뽑아 든다. 손의 횃불이 꺼져 있으면 그대로 이어 타고, 이미 타는 횃불을 들었으면 반 넘게 남은 것만 가방에 넣는다.
func take_torch(st: Node) -> void:
	if st == null or not is_instance_valid(st) or not st.lit():
		return
	var at: Vector3 = st.global_position
	player.hands.grab()
	# 함께하기 참가자는 방장에게 묻는다(둘이 같이 뽑아 두 개가 되지 않게)
	if net != null and net.is_client():
		net.request("torch_req", {"at": [at.x, at.y, at.z]}, func(ok: bool, d: Dictionary) -> void:
			if ok:
				_took_torch(float(d.get("left", 0.0)))
			else:
				state.note(str(d.get("msg", "뽑지 못했어요"))))
		return
	var left: float = st.time_left
	st.queue_free()
	if net != null:
		net.event("torch_take", {"at": [at.x, at.y, at.z]})
	_took_torch(left)


func _took_torch(left: float) -> void:
	left = clampf(left, 0.0, SurvivalState.TORCH_SECONDS)
	if left <= 0.0:
		return
	if state.torch_time <= 0.0:
		state.torch_time = left
		player.select("torch")
		player.hands.torch_lit = true
		state.note("꽂아 둔 횃불을 뽑아 들었어요 (%d초 남음)" % int(left))
	elif left > SurvivalState.TORCH_SECONDS * 0.5:
		state.add("torch", 1)
		state.note("횃불을 끄고 가방에 넣었어요")
	else:
		state.note("반 넘게 탄 횃불이라 꺼서 버렸어요")
	sound.play("equip", -6.0, 0.1)


func light_torch() -> bool:
	if state.light_torch():
		sound.play("ignite", -6.0, 0.1)
		player.hands.torch_lit = true
		return true
	return false


func near_bench() -> bool:
	return workbench != null and workbench.global_position.distance_to(player_position()) < Crafting.BENCH_RADIUS


func open_craft(at_bench: bool) -> void:
	sound.play("ui", -6.0)
	menu.show_craft(at_bench)


func craft(id: String) -> String:
	var msg := Crafting.make(state, id, near_bench())
	if msg == "":
		sound.play("craft", -4.0, 0.05)
		tutorial_event("craft_" + id)
		player.hands.grab()
	return msg


## 모닥불 돌보기: 타고 있으면 연료(통나무 먼저), 꺼졌으면 불씨로 다시 붙인다.
func tend_fire(f: Node) -> void:
	# 2.18: 집 화덕이면 '화덕'이라고 부른다
	var what := "화덕" if f.hearth else "모닥불"
	if f.lit():
		var fuel := state.pick_camp_fuel()
		if fuel == "":
			state.note("%s에 넣을 연료가 없습니다 (통나무·가지·솔방울…)" % what)
		elif f.state.feed(Items.camp_value(fuel)):
			net.event("fire_feed", {"at": [f.global_position.x, 0, f.global_position.z], "amount": Items.camp_value(fuel)})
			state.spend(fuel)
			state.note("%s에 %s 넣었습니다" % [what, Korean.josa(Items.label(fuel), "을")])
			sound.play("feed_fire" if fuel != "log" else "log_drop", -4.0, 0.1)
			tutorial_event("fire_" + fuel)
		else:
			state.note("%s 충분히 타고 있습니다" % Korean.josa(what, "이"))
	elif state.ember >= 10.0:
		f.state.relight()
		net.event("fire_relight", {"at": [f.global_position.x, 0, f.global_position.z]})
		state.ember -= 8.0
		state.note("불씨를 나눠 꺼진 %s 다시 붙였습니다" % Korean.josa(what, "을"))
		sound.play("ignite", -4.0)
	else:
		state.note("불씨가 너무 약해 다시 붙일 수 없습니다")


func cook_at(f: Node) -> void:
	var cooked := 0
	for raw in Items.RAW_FOODS:
		while state.count(raw) > 0:
			state.spend(raw)
			state.add(Items.DATA[raw]["cooks_to"])
			cooked += 1
	if cooked > 0:
		sound.play("sizzle", -2.0)
		state.note("%s에 %d개를 구웠습니다. 먹기 ({eat})" % ["화덕" if f != null and f.hearth else "모닥불", cooked])
		player.hands.grab()
		tutorial_event("cook")


func plant_campfire() -> void:
	if state.plant_campfire():
		var spot: Vector3 = player.fire_spot()
		add_campfire(spot)
		net.event("fire_add", {"at": [spot.x, spot.y, spot.z]})
		sound.play("ignite", -2.0)
		player.hands.grab()
		tutorial_event("campfire")


func light_beacon(b: Node) -> void:
	if b.lit:
		state.note("이미 타오르는 봉화대입니다")
		return
	if state.light_beacon():
		b.ignite()
		net.event("beacon", {"index": b.get_index()})
		tutorial_event("beacon")
		sound.play("ignite", 0.0)
		sound.play("beacon", -2.0)
		autosave()


func open_shop() -> void:
	sound.play("ui", -6.0)
	menu.show_shop()


func use_vehicle(v: Node) -> void:
	if not v.repaired:
		var miss: Dictionary = v.missing()
		if miss.is_empty():
			v.repair()
			net.event("repair", {"kind": v.kind})
			sound.play("repair", -2.0)
			state.note("%s 고쳤습니다! 타기 ({use})" % Korean.josa(v.NAMES[v.kind], "을"))
			tutorial_event("repair")
		else:
			state.note("고치려면 더 필요해요: " + Items.describe(miss))
		return
	if v.driver != null:
		state.note("이미 누가 타고 있어요")
		return
	if state.ember_out():
		state.note("불씨가 꺼져서 탈것을 움직일 수 없습니다")
		return
	v.set_driver(player)
	player.enter_vehicle(v)
	net.event("drive", {"kind": v.kind, "on": true})
	sound.play("engine_start", -2.0)
	tutorial_event("drive")


func exit_vehicle(force: bool = false) -> void:
	var v: Node = player.vehicle
	if v == null:
		return
	var spot: Vector3 = v.exit_spot()
	if spot == Vector3.INF:
		if not force:
			state.note("여기서는 내릴 곳이 없어요. 물가 가까이로 가세요")
			return
		spot = v.global_position + Vector3(0, 1.5, 0)
	if v.is_flying() and not force:
		state.note("하늘에서는 내릴 수 없어요")
		return
	v.set_driver(null)
	player.exit_vehicle(spot)
	net.event("drive", {"kind": v.kind, "on": false})
	sound.play("door", -6.0)


# ── 물건과 짐승 ──────────────────────────────────────

## shared가 참이면 LAN 동료와 함께 보는 물건(호스트가 번호를 붙여 알린다). 거짓이면 내 화면에만 있다.
## 2.19: life(남은 시간, 0이면 기본)와 wear(도구의 남은 쓰임, -1이면 새것)를 함께 실어 동료에게도 같은 값을 알린다.
func spawn_pickup(id: String, amount: int, at: Vector3, vel: Vector3, shared: bool = true, life: float = 0.0, wear: int = -1) -> Node3D:
	var p := Node3D.new()
	p.set_script(load("res://scripts/actors/pickup.gd"))
	p.world = self
	p.id = id
	p.amount = amount
	if life > 0.0:
		p.lifetime = life
	p.wear = Durability.clean_left(id, wear)
	if shared:
		p.uid = pickup_uid
		pickup_uid += 1
	else:
		p.uid = -local_uid
		local_uid += 1
	p.vel = vel
	p.resting = vel == Vector3.ZERO
	pickups.add_child(p)
	p.global_position = at
	p.room = cabin_at(at)
	if shared and net != null:
		net.on_pickup_spawned(p)
	return p


## 여러 물건을 튀어 나오게 떨어뜨린다. 열매·깃털처럼 작은 것은 하나씩.
## mode: "replica" 모두의 화면에서 똑같이 일어나는 일(나무가 쓰러짐 등). LAN에서는 호스트만 만든다.
##       "request" 나만 한 일(바위 캐기). 참가자는 호스트에게 만들어 달라고 한다.
##       "local"   내 화면에만 있는 것(짐승·새). 나만 줍는다.
func spawn_drops(at: Vector3, items: Dictionary, spread: float, mode: String = "replica") -> void:
	if net != null and net.is_client():
		if mode == "replica":
			return
		if mode == "request":
			net.event("drops", {"at": [at.x, at.y, at.z], "items": items, "spread": spread})
			return
	for id in items:
		var n: int = items[id]
		var per := 1 if id in ["berry", "feather", "log", "spear"] else 2
		while n > 0:
			var take := mini(per, n)
			n -= take
			var a := rng.randf() * TAU
			var v := Vector3(cos(a) * spread * rng.randf_range(0.4, 1.0), rng.randf_range(2.5, 4.5), sin(a) * spread * rng.randf_range(0.4, 1.0))
			spawn_pickup(id, take, at + Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2)), v, mode != "local")


## 2.18: 가방 물건을 바닥에 떨군다(쓰러질 때 모두, 가방 창에서 골라서). 종류마다 한 무더기(99개까지)로 놓는다.
## 함께할 때 참가자는 방장에게 만들어 달라고 해 모두가 같은 물건을 보고 주울 수 있다.
const DROP_MAX := 999


## wear: 도구별 남은 쓰임(2.19). 바닥 물건에 옮겨 담아 다시 줍는 사람이 그대로 이어 쓴다.
func drop_items(items: Dictionary, at: Vector3, toss: Vector3 = Vector3.ZERO, death := false, wear: Dictionary = {}) -> void:
	var clean := Net.clean_items(items, DROP_MAX)
	if clean.is_empty():
		return
	if net != null and net.is_client():
		net.event("bag_drop", {"at": [at.x, at.y, at.z], "items": clean, "toss": [toss.x, toss.y, toss.z], "death": death, "wear": wear})
		return
	spawn_stacks(clean, at, toss, death, wear)


## 2.18 가방 창에서 골라 떨구기: 앞으로 살짝 던져 놓는다(동료와 물건을 주고받을 때)
func drop_from_bag(id: String, amount: int) -> int:
	var tool := Items.TOOLS.has(id)
	var n := (1 if state.has_tool(id) else 0) if tool else mini(amount, state.count(id))
	if n <= 0 or state.dead:
		return 0
	# 2.19: 도구는 닳은 만큼 바닥 물건에 옮겨 담는다(돌창은 모두 떨굴 때만 든 자루의 닳음을 함께)
	var wear := {}
	if Durability.tracked(id) and (tool or n >= state.count(id)):
		var w := Durability.left_or_new(state, id)
		if w >= 0:
			wear[id] = w
		state.wear.erase(id)
	if tool:
		state.tools[id] = false
		player.sync_hotbar()
	else:
		state.spend(id, n)
	var fwd: Vector3 = -player.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	# 2.19: 집 안에서는 발 앞에 살짝 내려놓는다(벽 너머로 던지지 않게)
	if cabin_at(player.global_position + Vector3(0, 0.5, 0)) != null:
		drop_items({id: n}, player.global_position + fwd * 0.35 + Vector3(0, 0.7, 0), fwd * 0.6, false, wear)
	else:
		drop_items({id: n}, player.global_position + fwd * 0.8 + Vector3(0, 1.1, 0), fwd * 2.0, false, wear)
	builds._after_bag_change(id)
	sound.play("pickup", -10.0, 0.1)
	if tool:
		state.note("%s 떨궜어요 · 바라보고 {use}로 다시 주워요" % Korean.josa(Items.label(id), "을"))
	else:
		state.note("%s %d개를 떨궜어요 · 바라보고 {use}로 다시 주워요" % [Items.label(id), n])
	return n


## 방장·혼자: 무더기로 놓는다. toss가 없으면 둘레로 흩어진다.
## 2.19: 쓰러져 떨군 물건은 1시간 남는다. 남은 시간과 도구 닳음은 spawn_pickup에서 동료에게도 같이 알린다.
const DEATH_DROP_LIFE := 3600.0


func spawn_stacks(items: Dictionary, at: Vector3, toss: Vector3, death: bool, wear: Dictionary = {}) -> void:
	var i := 0
	var n_kinds := maxi(1, items.size())
	for id in items:
		var n: int = items[id]
		var w := Durability.clean_left(str(id), wear.get(id, -1))
		while n > 0:
			var take := mini(n, 99)
			n -= take
			var a := float(i) / float(n_kinds) * TAU + 0.3
			var v := toss + Vector3(cos(a), 0, sin(a)) * (1.6 if toss == Vector3.ZERO else 0.4) + Vector3(0, 2.6, 0)
			spawn_pickup(id, take, at, v, true, DEATH_DROP_LIFE if death else 0.0, w)
			w = -1
			i += 1


func collect_pickup(p: Node) -> void:
	if not p.can_take():
		return
	var id: String = p.id
	var at: Vector3 = p.global_position
	# 2.19: 이미 가진 도구는 바닥 것이 더 많이 남았을 때만 바꿔 쥔다(쓰던 것은 그 자리에 둔다). 아니면 그대로 둔다.
	var swap := false
	if Items.TOOLS.has(id) and state.has_tool(id):
		if not Durability.better(state, id, p.wear):
			state.note("이미 %s 있어요 · 가방 창에서 내 것을 떨구면 바꿔 쥘 수 있어요" % Korean.josa(Items.label(id), "이"))
			return
		swap = true
	_pickup_sound(id)
	# 2.17: 참가자가 함께 보는 물건을 주우면 방장이 먼저 확인한다(둘이 같이 주워 두 배가 되지 않게)
	if net != null and net.is_client() and p.uid > 0:
		net.request("pickup_req", {"u": p.uid}, func(ok: bool, d: Dictionary) -> void:
			if ok:
				var got2 := Net.clean_items(d.get("got", {}))
				for k in got2:
					_take_with_wear(str(k), Durability.clean_left(str(k), d.get("w", -1)), at, swap and k == id)
				state.grant(got2)
				hud.toast(got2)
				for k in got2:
					tutorial_event("pickup_" + str(k))
			else:
				state.note(str(d.get("msg", "동료가 먼저 주웠어요"))))
		p.fly_to(player.camera.global_position - Vector3(0, 0.4, 0))
		return
	var got := {id: p.amount}
	_take_with_wear(id, p.wear, at, swap)
	state.grant(got)
	hud.toast(got)
	if net != null:
		net.on_pickup_taken(p)
	p.fly_to(player.camera.global_position - Vector3(0, 0.4, 0))
	tutorial_event("pickup_" + id)


## 2.19: 주운 도구의 닳음을 이어받는다. swap이면 쓰던 같은 도구를 닳은 그대로 그 자리에 내려놓는다.
## 돌창은 가진 것이 없을 때만 바닥 자루의 닳음을 받는다(가진 것이 있으면 든 자루가 그대로).
func _take_with_wear(id: String, left_n: int, at: Vector3, swap: bool) -> void:
	if not Durability.tracked(id):
		return
	if swap:
		var mine := Durability.left_or_new(state, id)
		state.tools[id] = false
		drop_items({id: 1}, at + Vector3(0, 0.4, 0), Vector3.ZERO, false, {id: mine} if mine >= 0 else {})
		state.note("더 튼튼한 %s 바꿔 쥐었어요 · 쓰던 것은 그 자리에 두었어요" % Korean.josa(Items.label(id), "로"))
	elif not Items.TOOLS.has(id) and state.count(id) > 0:
		return
	Durability.take(state, id, left_n)


func _pickup_sound(id: String) -> void:
	var sfx := "pickup"
	match Items.kind(id):
		"food":
			sfx = "pick_berry"
	match id:
		"log":
			sfx = "pickup_log"
		"branch":
			sfx = "pickup_stick"
		"rock", "sulfur":
			sfx = "pickup_stone"
		"scrap", "bullet":
			sfx = "pickup_scrap"
	sound.play(sfx, -4.0, 0.08)


## by_me: 내가 잡았나. 2.17: 함께할 때는 짐승이 모두에게 같으므로 고기·가죽도 함께 보는 물건으로 떨군다(방장이 만든다).
func on_animal_killed(a: Node, loot: Dictionary, by_me: bool = true) -> void:
	var shared: bool = net != null and net.is_online()
	spawn_drops(a.global_position + Vector3(0, 0.6, 0), loot, 1.0, "replica" if shared else "local")
	if shared and net.is_host():
		net.event("animal_dead", {"u": a.uid})
	if by_me:
		tutorial_event("hunt")


# ── 2.17 함께하기: 짐승은 방장이 움직인다 ────────────

## p에서 가장 가까운 사람 {pos, peer, dist}. 혼자면 나.
func nearest_player(p: Vector3) -> Dictionary:
	var best := {"pos": player_position(), "peer": 1, "dist": player_position().distance_to(p)}
	if net != null and net.is_host():
		for id in net.mates:
			var m: Node3D = net.mates[id]
			if is_instance_valid(m) and not m.dead:
				var d := m.global_position.distance_to(p)
				if d < float(best.dist):
					best = {"pos": m.global_position, "peer": int(id), "dist": d}
	return best


## 짐승이 이 사람에게 닿을 수 있나(탈것·쓰러짐, outdoors면 집 안도 본다)
func can_reach_player(peer: int, outdoors: bool) -> bool:
	if peer <= 1 or net == null or not net.mates.has(peer):
		return player.vehicle == null and not state.dead and not (outdoors and indoors())
	var m: Node3D = net.mates[peer]
	if not is_instance_valid(m) or m.dead or m.riding:
		return false
	return not (outdoors and cabin_at(m.global_position) != null)


## 짐승이 사람을 친다. 동료면 그 사람 화면으로 보낸다.
func strike_player(peer: int, from: Vector3, damage: float, reason: String, knock: float = 1.0) -> void:
	if peer <= 1 or net == null or not net.is_host():
		player_struck(from, damage, reason, knock)
	else:
		net.strike(peer, from, damage, reason, knock)


## 짐승 맞히기. 참가자는 모습만 보이고 방장에게 알린다(쓰러뜨렸는지는 방장이 답한다).
func hit_animal(a: Node, damage: int, from: Vector3) -> void:
	if net != null and net.is_client():
		a.hit_fx()
		net.request("animal_hit_req", {"u": a.uid, "d": damage}, func(ok: bool, d: Dictionary) -> void:
			if ok and bool(d.get("killed", false)):
				state.stats["hunted"] += 1
				tutorial_event("hunt"))
		return
	a.hit(damage, from)


## 큰 소리(총)·불빛(횃불): 짐승이 놀란다. 참가자는 방장에게도 알린다.
func scare_animals(at: Vector3, radius: float) -> void:
	for a in get_tree().get_nodes_in_group("animal"):
		if a.global_position.distance_to(at) < radius:
			a.scare(at)
	if net != null and net.is_client():
		net.event("scare", {"at": Net.v3a(at), "r": radius})


func _check_thorns(delta: float, feet: Vector3) -> void:
	thorn_cooldown = maxf(0.0, thorn_cooldown - delta)
	if thorn_cooldown <= 0.0 and player.vehicle == null and scatter.touches_cactus(feet):
		prick()


func prick() -> void:
	if state.dead or thorn_cooldown > 0.0:
		return
	thorn_cooldown = DesertRules.THORN_INTERVAL
	state.hurt(DesertRules.THORN_DAMAGE, "선인장 가시에 찔렸습니다")
	sound.play("ouch", -4.0, 0.1)
	hurt_flash = maxf(hurt_flash, 0.55)
	player.hit_reaction(0.85)


## knock: 밀려나는 세기(1이 멧돼지 들이받기). 작은 짐승·새는 조금만 민다.
func player_struck(from: Vector3, damage: float, reason: String, knock: float = 1.0) -> void:
	if state.dead:
		return
	state.hurt(damage, reason)
	hurt_flash = 1.0
	sound.play("hurt", -2.0, 0.1)
	player.hit_reaction(clampf(0.5 + knock * 0.5, 0.5, 1.0))
	if player.vehicle == null:
		var away := player.global_position - from
		away.y = 0
		player.velocity += away.normalized() * 6.0 * knock + Vector3(0, 3.0 * knock, 0)


## 지붕과 벽이 있는 곳(사막 오두막, 지은 집) 안에 있는지. 새와 짐승이 들어오지 못한다.
func indoors() -> bool:
	return weather != null and weather.indoors


## 2.18: 발 디딜 높이. 지은 집·오두막의 바닥 위면 바닥 높이, 아니면 땅 높이(집 안에 놓은 모닥불·횃불이 바닥에 묻히지 않게).
func ground_at(p: Vector3) -> float:
	var y: float = terrain.height_at(p.x, p.z)
	for c in get_tree().get_nodes_in_group("cabin"):
		var d: Vector3 = c.global_position - p
		if d.x * d.x + d.z * d.z > 25.0 or not c.is_inside_tree():
			continue
		var l: Vector3 = c.global_transform.affine_inverse() * Vector3(p.x, y, p.z)
		var inside: bool = Vector2(l.x, l.z).length() < Cabin.HALF if c.style == "desert" else absf(l.x) < Cabin.HALF and absf(l.z) < Cabin.HALF
		if inside:
			y = maxf(y, c.global_position.y + c.floor_y)
	return y


## p가 들어 있는 오두막·집(지붕까지 올린 것). 없으면 null.
func cabin_at(p: Vector3) -> Node:
	for c in get_tree().get_nodes_in_group("cabin"):
		var d: Vector3 = c.global_position - p
		if d.x * d.x + d.z * d.z < 16.0 and c.contains(p):
			return c
	return null


## 2.19: 손이 바닥에 닿지 않는 깊은 물인가(떨군 물건을 다시 주울 수 없는 곳). pickup.gd의 DEEP과 같은 값.
const DEEP_WATER := 2.4


func is_deep_water(p: Vector3) -> bool:
	return terrain.height_at(p.x, p.z) < TerrainField.WATER_Y - DEEP_WATER


## 2.19: p에서 가장 가까운 마른 물가(물에서 1m 더 들어간 땅). 없으면 INF.
## 같은 곳을 여러 물건이 연달아 물으므로 마지막 답을 잠깐 기억한다.
var _shore_cache := {"from": Vector3.INF, "to": Vector3.INF}


func shore_near(p: Vector3, max_r: float = 120.0) -> Vector3:
	var last: Vector3 = _shore_cache.from
	if last.is_finite() and Vector2(last.x - p.x, last.z - p.z).length() < 3.0:
		return _shore_cache.to
	var found := Vector3.INF
	var r := 2.0
	while r <= max_r and not found.is_finite():
		var steps := clampi(int(r * 1.2), 12, 72)
		var best := INF
		for k in steps:
			var a := float(k) / steps * TAU
			var dir := Vector3(cos(a), 0, sin(a))
			var q := p + dir * r
			if not terrain.inside(q.x, q.z, 10.0) or terrain.height_at(q.x, q.z) < TerrainField.WATER_Y + 0.05:
				continue
			var q2 := p + dir * (r + 1.0)
			if terrain.height_at(q2.x, q2.z) < TerrainField.WATER_Y + 0.05:
				continue
			# 흩어져 굴러도 물에 다시 빠지지 않게 되도록 3m 더 뭍으로
			var q3 := p + dir * (r + 3.5)
			if terrain.height_at(q3.x, q3.z) >= TerrainField.WATER_Y + 0.2:
				q2 = q3
			# 같은 고리 안에서는 아무 데나(먼저 찾은 쪽)
			if best == INF:
				best = r
				found = Vector3(q2.x, ground_at(q2), q2.z)
		r += 1.5
	_shore_cache = {"from": p, "to": found}
	return found


## 2.19: 밤 짐승이 벽을 세운 집·오두막 안으로 들어오지 못하게, 벽 안쪽에 든 위치를 가장 가까운 벽 바깥으로 민다.
func keep_out_of_cabins(p: Vector3, margin: float = 0.45) -> Vector3:
	for c in get_tree().get_nodes_in_group("cabin"):
		var d: Vector3 = c.global_position - p
		if d.x * d.x + d.z * d.z < 30.0:
			p = c.push_out(p, margin)
	return p


func open_build() -> void:
	sound.play("ui", -6.0)
	menu.show_build()


func player_crushed(dir: Vector3) -> void:
	player_struck(player.global_position - dir, 35.0, "쓰러지는 나무에 깔렸습니다")


func shake_camera(at: Vector3, strength: float) -> void:
	var d := at.distance_to(player_position())
	player.shake = maxf(player.shake, strength * clampf(1.0 - d / 35.0, 0.0, 1.0))


func muzzle_flash(at: Vector3) -> void:
	flash_light.global_position = at
	flash_t = 1.0


# ── 조준 도우미 ──────────────────────────────────────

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


func tutorial_event(id: String) -> void:
	tutorial.event(self, id)
	for m in Missions.event(state, id):
		state.note("임무 완료: %s · 보상 %s" % [m["title"], Items.describe(m["reward"])])
		hud.toast(m["reward"])
		sound.play("objective", -4.0)


# ── 미니게임 ─────────────────────────────────────────

## 2.18 내구도: 도구가 부서졌다. 소리를 내고, 들고 있었으면 맨손으로.
func tool_broke(id: String) -> void:
	state.broke.erase(id)
	sound.play("rock_break", -4.0, 0.1)
	if player != null:
		player.shake = maxf(player.shake, 0.2)
		player.sync_hotbar()
		player.hands.temp_timer = 0.0
	hud.flash_tool(id)


## 2.18 미니게임마다 닳는 도구(한 번 할 때)
const MINIGAME_TOOLS := {"fishing": ["rod", 2], "rhythm": ["knife", 2], "catch": ["basket", 2], "dig": ["shovel", 3]}


func open_minigame(kind: String, target: Node) -> void:
	if active_minigame != null or state.dead:
		return
	if state.ember_out():
		state.note("잿불 상태에서는 다른 일을 할 수 없습니다. 먼저 불씨를 살리세요")
		return
	if MINIGAME_TOOLS.has(kind):
		var wt: Array = MINIGAME_TOOLS[kind]
		if Durability.use(state, wt[0], wt[1]):
			tool_broke(wt[0])
	var panel := Control.new()
	panel.set_script(load(MINIGAMES[kind]))
	panel.world = self
	panel.target = target
	panel.kind = kind
	minigame_layer.add_child(panel)
	active_minigame = panel
	player.busy = true
	cam_focus = _focus_point(kind, target)
	panel.begin()
	sound.play("ui", -6.0)


func _focus_point(kind: String, target: Node) -> Variant:
	if kind == "fishing":
		var wp: Variant = player.water_point()
		return wp
	if target == null:
		return null
	if kind in ["rhythm", "catch"] and target.is_in_group("tree_body"):
		return forest.positions[target.index] + Vector3(0, 1.6 if kind == "rhythm" else 3.0, 0)
	return (target as Node3D).global_position + Vector3(0, 0.5, 0)


## 미니게임이 끝나면 보상을 받고 플레이어를 풀어 준다.
func close_minigame(rewards: Dictionary) -> void:
	if active_minigame == null:
		return
	var panel := active_minigame
	active_minigame = null
	player.busy = false
	cam_focus = null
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
		tutorial_event("minigame")
	if not menu_open() and not state.dead:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(delta: float) -> void:
	# 미니게임 중에는 카메라가 대상(물가, 나무, 불)을 천천히 바라본다.
	if cam_focus != null and player != null:
		var cam: Camera3D = player.camera
		var to: Vector3 = (cam_focus as Vector3) - cam.global_position
		var yaw := atan2(-to.x, -to.z)
		var pitch := atan2(to.y, Vector2(to.x, to.z).length())
		player.rotation.y = lerp_angle(player.rotation.y, yaw, minf(1.0, delta * 3.0))
		var lift: float = active_minigame.focus_lift() if active_minigame != null else 0.0
		cam.rotation.x = lerpf(cam.rotation.x, clampf(pitch - lift, -1.3, 0.9), minf(1.0, delta * 3.0))
