extends SceneTree
## 화면 확인용 장면 캡처 (헤드리스가 아닌 실제 렌더링):
##   xvfb-run -a godot --path v2 --fixed-fps 60 --resolution 1280x720 --script res://tests/capture.gd -- <출력 폴더> [장면 이름...]
## 소프트웨어 렌더링은 느리므로 --fixed-fps로 한 프레임을 1/60초로 고정해야 미니게임 장면이 제때 찍힌다.

var out_dir := "user://shots"
var only: Array = []
var world: Node


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
		only = args.slice(1)
	DirAccess.make_dir_recursive_absolute(out_dir)
	world = load("res://scenes/main.tscn").instantiate()
	world.set_meta("skip_save", true)
	root.add_child(world)
	await frames(8)
	if wants("title"):
		await frames(30)
		await shot("00_title")
	world.start_game(false)
	world.state.inventory["branch"] = 6
	world.state.inventory["resin"] = 2
	world.state.inventory["tallow"] = 1
	world.state.inventory["stone"] = 4
	world.state.inventory["cooked"] = 1
	if wants("day"):
		await view(Vector3(0, 0, 6), 0.0, -0.08, 240.0, 85.0)
		await shot("01_day_clearing")
	if wants("forest"):
		await view(Vector3(30, 0, 30), 2.4, -0.05, 300.0, 80.0)
		await shot("02_day_forest")
	if wants("pond"):
		# 호수 북서쪽 언덕에서 해 질 녘 호수를 내려다본다.
		var hill := TerrainField.POND + Vector2(-0.8, 0.6).normalized() * 17.0
		var look := (TerrainField.POND - hill).normalized()
		await view(Vector3(hill.x, 0, hill.y), atan2(-look.x, -look.y), -0.14, SurvivalState.DAY_SECONDS - 50.0, 70.0)
		await shot("03_dusk_pond")
	if wants("night"):
		# 시작 모닥불(2.5, -2)을 바라본다.
		await view(Vector3(-0.5, 0, 4.5), -0.43, -0.16, SurvivalState.DAY_SECONDS + 150.0, 90.0)
		await shot("04_night_campfire")
	if wants("weak"):
		var spot := Vector3(40, 0, -30)
		await view(spot, 1.0, -0.06, SurvivalState.DAY_SECONDS + 200.0, 12.0)
		var fwd := Vector3(-sin(1.0), 0, -cos(1.0))
		var side := Vector3(-fwd.z, 0, fwd.x)
		for i in 3:
			var w := Node3D.new()
			w.set_script(load("res://scripts/actors/frost_wraith.gd"))
			w.world = world
			world.wraiths.add_child(w)
			var p: Vector3 = world.player.global_position + fwd * (5.0 + i * 1.5) + side * (float(i) - 1.0) * 2.2
			p.y = world.terrain.height_at(p.x, p.z)
			w.global_position = p
			w.fade = 1.0
		await frames(10)
		await shot("05_night_weak_wraiths")
		for w in world.wraiths.get_children():
			w.queue_free()
	if wants("beacon"):
		var b: Node3D = world.beacons.get_child(0)
		b.ignite()
		var bp: Vector3 = b.global_position
		var from := bp + Vector3(9, 0, 9)
		var yaw := atan2(from.x - bp.x, from.z - bp.z)
		await view(from, yaw, 0.05, SurvivalState.DAY_SECONDS + 260.0, 70.0)
		await shot("06_night_beacon")
	if wants("altar"):
		await view(Vector3(-2.5, 0, -1.5), 0.9, -0.25, 400.0, 80.0)
		await shot("07_altar")
	if wants("animals"):
		var a: Node3D = world.animals.get_child(0)
		var d: Node3D = null
		for x in world.animals.get_children():
			if x.kind == "deer":
				d = x
				break
		var base := Vector3(60, 0, 60)
		a.global_position = Vector3(base.x - 1.0, world.terrain.height_at(base.x - 1, base.z - 4), base.z - 4)
		d.global_position = Vector3(base.x + 1.6, world.terrain.height_at(base.x + 1.6, base.z - 6), base.z - 6)
		a.set_physics_process(false)
		d.set_physics_process(false)
		await view(base, 0.0, -0.12, 300.0, 80.0)
		await shot("08_animals")
		a.set_physics_process(true)
		d.set_physics_process(true)
	if wants("moths"):
		var patch: Node3D = world.moth_patches.get_child(0)
		var pp: Vector3 = patch.global_position
		await view(pp + Vector3(0, 0, 4), 0.0, -0.2, SurvivalState.DAY_SECONDS + 100.0, 80.0)
		for i in 3:
			patch.spawn_timer = 0.0
			await frames(3)
		await frames(40)
		await shot("09_moths")
	for kind in ["fishing", "rhythm", "kiln", "catch", "dig"]:
		if not wants(kind):
			continue
		world.state.inventory["branch"] = 6
		if kind == "fishing":
			var shore := find_shore()
			var to_pond := (TerrainField.POND - Vector2(shore.x, shore.z)).normalized()
			await view(shore, atan2(-to_pond.x, -to_pond.y), -0.3, 250.0, 80.0)
		else:
			await view(Vector3(0, 0, 6), 0.0, -0.08, 250.0, 80.0)
		world.open_minigame(kind, null)
		var p: Control = world.active_minigame
		if kind == "rhythm":
			await frames(150)
		elif kind == "kiln":
			await frames(30)
			p.model.temp = 0.66
			p.model.in_zone = 4.6
			p.model.scorch = 0.12
			p.pump = 1.0
			await frames(2)
		elif kind == "catch":
			await frames(150)
		elif kind == "dig":
			for i in [6, 12, 13, 18]:
				p.model.dig(i)
				p.reveal[i] = 0.0
			await frames(20)
		elif kind == "fishing":
			await frames(60)
		await shot("10_" + kind)
		world.close_minigame({})
		await frames(3)
	if wants("shop"):
		world.open_shop()
		await frames(5)
		await shot("11_shop")
		world.menu.resume()
	if wants("bag"):
		world.menu.show_inventory()
		await frames(5)
		await shot("12_bag")
		world.menu.resume()
	if wants("ash"):
		world.state.ash_timer = 28.0
		await view(Vector3(50, 0, 50), 0.5, -0.1, SurvivalState.DAY_SECONDS + 300.0, 0.0)
		await shot("13_ash")
	if wants("death"):
		world.state.die("불씨가 완전히 꺼졌습니다")
		await frames(10)
		await shot("14_death")
	quit()


func wants(name: String) -> bool:
	return only.is_empty() or only.has(name)


func frames(n: int) -> void:
	for i in n:
		await process_frame


func view(pos: Vector3, yaw: float, pitch: float, clock: float, ember: float) -> void:
	var p: CharacterBody3D = world.player
	p.global_position = Vector3(pos.x, world.terrain.height_at(pos.x, pos.z) + 0.1, pos.z)
	p.velocity = Vector3.ZERO
	p.rotation.y = yaw
	p.camera.rotation.x = pitch
	world.state.clock = clock
	world.state.ember = ember
	world.state.dead = false
	await frames(24)


## 호수 가장자리에서 물을 내려다볼 수 있는 곳.
func find_shore() -> Vector3:
	var c := TerrainField.POND
	var dir := Vector2(-0.8, 0.6).normalized()
	for i in 200:
		var d := float(i) * 0.25
		var q := c + dir * d
		if world.terrain.height_at(q.x, q.y) > TerrainField.WATER_Y + 0.5:
			var spot := q + dir * 1.5
			return Vector3(spot.x, 0, spot.y)
	return Vector3(c.x + 8.0, 0, c.y)


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
	print("saved ", name)
