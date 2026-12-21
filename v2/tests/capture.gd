extends SceneTree
## 화면 확인용 장면 캡처 (헤드리스가 아닌 실제 렌더링):
##   xvfb-run -a godot --path v2 --fixed-fps 60 --resolution 1280x720 --script res://tests/capture.gd -- <출력 폴더> [장면 이름...]
## 소프트웨어 렌더링은 느리므로 --fixed-fps로 한 프레임을 1/60초로 고정해야 움직이는 장면이 제때 찍힌다.
## 장면 이름: title camp lantern chop forest meadow lake sunlit oasis dunes shelter refuge thorns desert hills car boat plane animals birds night rain sand
##           fishing rhythm kiln catch dig gun craft bag map settings missions credits death ending
##           characters mates (2.13)

const SEED := 20261216

var out_dir := "user://shots"
var only: Array = []
var world: Node


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
		only = args.slice(1)
	DirAccess.make_dir_recursive_absolute(out_dir)
	World.next_mode = ""
	World.test_seed = SEED
	# 내 저장·기록·설정은 건드리지 않는다.
	SaveGame.path = "user://capture_save.json"
	Records.path = "user://capture_records.json"
	Settings.path = "user://capture_settings.cfg"
	SaveGame.erase()
	world = load("res://scenes/main.tscn").instantiate()
	world.set_meta("skip_save", true)
	root.add_child(world)
	while not world.built:
		await process_frame
	await frames(10)
	if wants("title"):
		await frames(30)
		await shot("00_title")
	if wants("characters"):
		world.menu.show_characters(Callable())
		await frames(20)
		await shot("00_characters")
	if wants("nick"):
		# 2.16: 처음 함께하기에 들어가면 닉네임부터 정한다
		Settings.nickname = ""
		world.menu.show_lan()
		world.menu.nick_edit.text = "날쌘수달"
		await frames(12)
		await shot("00_nickname")
	Settings.nickname = "불씨지기"
	if wants("together"):
		world.menu.show_lan()
		world.menu.lan_code.text = "HK4M-7TRW"
		world.menu.lan_message("방 HK4M-7TRW 찾는 중…")
		await frames(12)
		await shot("00_together")
	world.menu.hide_all()
	world.start_game(false)
	Settings.show_tutorial = true
	var s: SurvivalState = world.state
	var plan: Dictionary = world.plan
	var fire: Vector3 = plan["fire"]
	if wants("camp"):
		await look(Vector3(-1.0, 0, 9.0), fire + Vector3(0, 0.6, 0), 200.0)
		await shot("01_camp_morning")
	if wants("lantern"):
		await look(Vector3(6.0, 0, 10.0), Vector3(6.0, 0, 18.0), SurvivalState.DAY_SECONDS + 120.0, 70.0)
		world.player.camera.rotation.x = -0.95
		await frames(12)
		await shot("02_belt_lantern_night")
	if wants("chop"):
		await chop_scene()
	if wants("twigs"):
		await twig_scene()
	if wants("forest"):
		var p := find_spot(func(v: Vector3) -> bool: return world.terrain.forest_at(v.x, v.z) > 0.7, 80.0, 220.0)
		await look(p, p + Vector3(30, 2, -10), 420.0)
		await shot("06_deep_forest")
	if wants("meadow"):
		var field := find_spot(func(v: Vector3) -> bool: return world.terrain.forest_at(v.x, v.z) < 0.15 and world.terrain.desert_at(v.x, v.z) < 0.1, 60.0, 175.0)
		await look(field, field + Vector3(10, 0, 24), 72.0, 80.0, 8)
		await shot("06_meadow")
	if wants("lake"):
		var lake: Dictionary = world.terrain.lake_of_kind("big")
		var c: Vector2 = lake.c
		var shore := shore_of(lake, Vector2(-1, 0.48))
		await look(shore, Vector3(c.x, TerrainField.WATER_Y - 3.0, c.y), 440.0, 80.0, 8)
		await shot("07_big_lake")
	if wants("sunlit"):
		var lake: Dictionary = world.terrain.lake_of_kind("big")
		var c: Vector2 = lake.c
		var shore := shore_of(lake, Vector2(0.47, 0.88))
		await look(shore, Vector3(c.x, TerrainField.WATER_Y - 10.0, c.y), 675.0, 80.0, 8)
		await shot("07_sunlit")
	if wants("oasis"):
		var lake: Dictionary = world.terrain.lake_of_kind("oasis")
		var c: Vector2 = lake.c
		var shore := shore_of(lake, Vector2(-0.2, -1))
		await look(shore, Vector3(c.x, TerrainField.WATER_Y + 1.6, c.y), 120.0, 80.0, 8)
		await shot("08_oasis")
	if wants("dunes"):
		var dc: Vector2 = world.terrain.desert_c
		var ridge := find_spot(func(v: Vector3) -> bool: return v.y > 7.0 and world.terrain.desert_at(v.x, v.z) > 0.85, 75.0, 138.0, Vector3(dc.x, 0, dc.y))
		await look(ridge, ridge + Vector3(15, -2, 35), 33.0, 80.0, 8)
		await shot("08_dunes")
	if wants("shelter"):
		var site: Vector3 = plan.shelters[0]
		await look(site + Vector3(8, 0, 12), site + Vector3.UP * 2, 94.0, 80.0, 8)
		await shot("08_shelter")
	if wants("refuge"):
		var site: Vector3 = plan.shelters[0]
		await look(site, site + Vector3(0, 3, -6), 105.0, 80.0, 8)
		await shot("08_refuge")
	if wants("thorns"):
		var site: Vector3 = plan.shelters[0]
		world.scatter.show_now(site)
		var closest: Vector3 = Vector3.INF
		for key in world.scatter.shown:
			for e in world.scatter.entries(key):
				if e.type == "cactus" and site.distance_to(e.pos) < site.distance_to(closest):
					closest = e.pos
		if closest.is_finite():
			await look(closest + Vector3(0, 0, 0.88), closest + Vector3.UP * 1.4, 120.0, 80.0, 2)
			await shot("08_thorns")
	if wants("desert"):
		var beacon: Vector3 = plan["beacons"][1]
		var from := find_spot(func(v: Vector3) -> bool: return world.terrain.desert_at(v.x, v.z) > 0.8, 18.0, 40.0, beacon)
		await look(from, beacon + Vector3(0, 3.0, 0), 320.0)
		await shot("08_desert_ruins")
	if wants("hills"):
		# 언덕 봉화대 뒤에 서서 야영지 쪽 아래 풍경을 내려다본다.
		var hill: Vector3 = plan["beacons"][0]
		var out := Vector3(-hill.x, 0, -hill.z).normalized()
		var from2 := hill - out * 4.0
		for dist: float in [9.0, 7.0, 5.0]:
			var f := hill - out * dist
			if world.terrain.height_at(f.x, f.z) > hill.y - 1.2:
				from2 = f
				break
		await look(from2, hill + out * 160.0 + Vector3(0, -16, 0), 650.0)
		await shot("09_hills_view")
	if wants("car"):
		var car := vehicle("car")
		car.repaired = true
		car._refresh_look()
		var cp: Vector3 = car.global_position
		await look(cp + car.global_transform.basis.x * 5.0 + car.global_transform.basis.z * 3.0, cp + Vector3(0, 0.6, 0), 300.0)
		await shot("10_car")
		world.player.global_position = cp + car.global_transform.basis.x * 2.0
		world.use_vehicle(car)
		await frames(5)
		Input.action_press("move_forward")
		await frames(80)
		await shot("11_car_driving")
		Input.action_release("move_forward")
		world.exit_vehicle(true)
		await frames(5)
	if wants("boat"):
		var boat := vehicle("boat")
		boat.repaired = true
		boat._refresh_look()
		var dock: Dictionary = plan["boat"]
		var shore2: Vector3 = dock["shore"]
		var bp: Vector3 = boat.global_position
		await look(shore2 + (shore2 - bp).normalized() * 4.0 + Vector3(2, 0, 0), bp + Vector3(0, 0.4, 0), 330.0)
		await shot("12_boat_dock")
		world.player.global_position = bp + Vector3(0, 0.5, 0)
		world.use_vehicle(boat)
		await frames(5)
		Input.action_press("move_forward")
		await frames(90)
		await shot("12_boat_ride")
		Input.action_release("move_forward")
		world.exit_vehicle(true)
		await frames(5)
	if wants("plane"):
		var plane := vehicle("plane")
		plane.repaired = true
		plane._refresh_look()
		var pp: Vector3 = plane.global_position
		await look(pp + plane.global_transform.basis.x * 7.0 + plane.global_transform.basis.z * 6.0, pp + Vector3(0, 1.0, 0), 360.0)
		await shot("13_plane")
		world.player.global_position = pp + plane.global_transform.basis.x * 2.0
		world.use_vehicle(plane)
		await frames(5)
		plane.flying = true
		plane.speed_v = 26.0
		plane.global_position = Vector3(pp.x, world.terrain.height_at(pp.x, pp.z) + 55.0, pp.z)
		world.chunks.build_near_now(plane.global_position, 260.0)
		world.player.camera.rotation.x = -0.25
		await frames(40)
		await shot("14_plane_flight")
		plane.flying = false
		world.exit_vehicle(true)
		await frames(5)
	if wants("animals"):
		var base := find_spot(func(v: Vector3) -> bool: return world.terrain.forest_at(v.x, v.z) > 0.2 and world.terrain.forest_at(v.x, v.z) < 0.5 and world.terrain.normal_at(v.x, v.z).y > 0.95, 40.0, 120.0)
		for a in world.animals.get_children():
			a.queue_free()
		await look(base, base + Vector3(0, 0.5, -8), 330.0)
		var fwd := Vector3(0, 0, -1)
		var kinds := ["rabbit", "deer", "boar"]
		for i in 3:
			var at: Vector3 = base + fwd * (5.5 + i * 1.2) + Vector3((float(i) - 1.0) * 2.4, 0, 0)
			at.y = world.terrain.height_at(at.x, at.z)
			var an: Node = world.spawner.spawn_animal(kinds[i], at)
			an.rotation.y = 0.9 * (float(i) - 1.0) + PI * 0.5
			an.set_physics_process(false)
		await frames(20)
		await shot("15_animals")
		for a in world.animals.get_children():
			a.queue_free()
	if wants("animals216"):
		# 2.16 짐승: 사나운 벌꿀오소리와 온순한 거북이·말·코끼리·아르마딜로
		var base2 := find_spot(func(v: Vector3) -> bool: return world.terrain.forest_at(v.x, v.z) < 0.1 and world.terrain.desert_at(v.x, v.z) < 0.3 and world.terrain.normal_at(v.x, v.z).y > 0.97, 60.0, 260.0)
		for a in world.animals.get_children():
			a.queue_free()
		for f in world.birds.get_children():
			f.queue_free()
		await look(base2, base2 + Vector3(0, 1.2, -10), 330.0)
		var row := [["elephant", Vector3(-4.6, 0, -13.0), 1.2], ["horse", Vector3(3.6, 0, -10.5), -1.9], ["badger", Vector3(-1.6, 0, -5.0), 0.7],
			["turtle", Vector3(0.9, 0, -4.6), -0.6], ["armadillo", Vector3(2.6, 0, -5.6), -2.2], ["elephant", Vector3(-8.5, 0, -16.0), 1.0]]
		for r in row:
			var at3: Vector3 = base2 + (r[1] as Vector3)
			at3.y = world.terrain.height_at(at3.x, at3.z)
			var an2: Node = world.spawner.spawn_animal(r[0], at3)
			an2.rotation.y = float(r[2])
			an2.set_physics_process(false)
		await frames(20)
		await shot("40_animals_2_16")
		for a in world.animals.get_children():
			a.queue_free()
	if wants("birds216"):
		var base3 := find_spot(func(v: Vector3) -> bool: return world.terrain.forest_at(v.x, v.z) < 0.15 and world.terrain.normal_at(v.x, v.z).y > 0.95, 60.0, 260.0)
		for f in world.birds.get_children():
			f.queue_free()
		await look(base3, base3 + Vector3(0, 3.2, -8), 330.0)
		world.spawner._spawn_flock("magpie", base3 + Vector3(0, 0, -6), 4)
		world.spawner._spawn_flock("eagle", base3 + Vector3(0, 0, -12), 1)
		var mag: Node = world.birds.get_child(world.birds.get_child_count() - 2)
		var eag: Node = world.birds.get_child(world.birds.get_child_count() - 1)
		mag._start_harass()
		for i in mag.birds.size():
			var bd: Dictionary = mag.birds[i]
			bd.pos = base3 + Vector3(-2.4 + i * 1.6, 2.6 + 0.5 * (i % 2), -4.5 - (i % 2) * 1.5)
			bd.cool = 99.0
		var eb: Dictionary = eag.birds[0]
		eag.calm = 99.0
		eb.pos = base3 + Vector3(1.5, 6.5, -11)
		await frames(3)
		mag.set_process(false)
		eag.set_process(false)
		for i in mag.birds.size():
			var bd2: Dictionary = mag.birds[i]
			(bd2.node as Node3D).position = bd2.pos
			(bd2.node as Node3D).rotation.y = 0.4 + i
			bd2.wings[0].rotation.z = -0.7
			bd2.wings[1].rotation.z = 0.7
		(eb.node as Node3D).position = eb.pos
		(eb.node as Node3D).rotation = Vector3(-0.5, 0.3, 0)
		eb.wings[0].rotation.z = -0.25
		eb.wings[1].rotation.z = 0.25
		await frames(5)
		await shot("41_birds_2_16")
	if wants("thatch_detail"):
		world.weather.forced = {"sand": 0.0}
		world.fog.fill(Color.WHITE)
		world.fog_dirty = true
		for hut: Cabin in get_nodes_in_group("cabin"):
			var roof_rng := RandomNumberGenerator.new()
			roof_rng.seed = hash([hut.position.x, hut.position.z])
			if roof_rng.randf() >= 0.5:
				continue
			await look(hut.to_global(Vector3(5, 0, -11)), hut.to_global(Vector3(0, hut.floor_y + 2, 0)), 330.0)
			await shot("52_thatched_hut")
			break
	if wants("desert_detail"):
		world.weather.forced = {"sand": 0.0}
		world.fog.fill(Color(1, 1, 1))
		world.fog_dirty = true
		var sites := DesertScenery.sites(world.terrain, world.plan, world.world_seed)
		if not sites.is_empty():
			var at: Vector3 = sites[0]
			await look(at + Vector3(16, 0, 22), at + Vector3(0, 3, 0), 330.0)
			await shot("50_desert_outcrops")
		var huts := get_nodes_in_group("cabin")
		for i in mini(3, huts.size()):
			var h: Cabin = huts[i]
			var front := h.to_global(Vector3(6, 0, -12))
			await look(front, h.to_global(Vector3(0, h.floor_y + 2.0, 0)), 330.0)
			await shot("51_round_hut_%d" % i)
	if wants("hut216"):
		# 2.16 사막 오두막: 밖에서 본 모습과 문을 연 안쪽
		var site: Vector3 = world.plan.shelters[0]
		var hut: Node = null
		for c in world.props.get_children():
			if c is Cabin and Vector2(c.global_position.x - site.x, c.global_position.z - site.z).length() < 0.5:
				hut = c
		var front: Vector3 = hut.global_transform * Vector3(2.5, 0, -Cabin.HALF - 7.5)
		await look(front, hut.global_position + Vector3(0, 1.8, 0), 330.0)
		await shot("42_desert_hut")
		hut.door.set_open(true, false)
		await frames(40)
		var door_view: Vector3 = hut.global_transform * Vector3(0.0, 0, -Cabin.HALF - 2.6)
		await look(door_view, hut.global_transform * Vector3(0, 1.2, 1.0), 330.0)
		await shot("43_desert_hut_door")
		world.weather.forced = {"sand": 1.0}
		world.state.clock = 2 * DesertRules.HOUR + 6.0
		hut.door.set_open(false, false)
		await frames(40)
		var inside: Vector3 = hut.global_transform * Vector3(1.4, 0, 1.6)
		world.player.global_position = inside + Vector3(0, hut.floor_y + 0.1, 0)
		await frames(2)
		var eye: Vector3 = world.player.camera.global_position
		var to: Vector3 = (hut.global_transform * Vector3(-0.5, hut.floor_y + 1.2, -Cabin.HALF)) - eye
		world.player.rotation.y = atan2(-to.x, -to.z)
		world.player.camera.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
		await frames(30)
		await shot("44_desert_hut_inside_storm")
		world.weather.forced = {}
	if wants("house216"):
		# 2.16 집 짓기: 단계별 집과 밭
		var spot := find_spot(func(v: Vector3) -> bool: return world.terrain.forest_at(v.x, v.z) < 0.08 and world.terrain.desert_at(v.x, v.z) < 0.25 and world.terrain.normal_at(v.x, v.z).y > 0.985 and world.forest.trees_near(v, 14.0).is_empty(), 30.0, 220.0)
		var b: Node = world.builds
		var row := [[Vector3(-7.0, 0, -4.0), 1], [Vector3(0.0, 0, -6.5), 2], [Vector3(7.5, 0, -4.0), 4]]
		for r in row:
			var at4: Vector3 = spot + (r[0] as Vector3) * 1.0
			at4.y = world.terrain.height_at(at4.x, at4.z)
			b.add_house(at4, 0.0, int(r[1]), false)
		var crops := ["carrot", "potato", "corn", "pumpkin"]
		for i in 4:
			var pa: Vector3 = spot + Vector3(-3.0 + i * 2.1, 0, 4.0)
			pa.y = world.terrain.height_at(pa.x, pa.z)
			var plot: Node = b.add_plot(pa, 0.0, crops[i], world.state.clock - Farming.grow_seconds(crops[i]) * (1.0 if i != 1 else 0.6))
		await look(spot + Vector3(0, 0, 12.5), spot + Vector3(0, 1.0, -3.0), 330.0)
		await shot("45_houses_and_farm")
		world.builds.houses()[1].stage = 3
		world.builds.houses()[1].rebuild()
		var last: Node = world.builds.houses()[2]
		last.door.set_open(true, false)
		await frames(40)
		await look(last.global_transform * Vector3(-1.2, 0, -Cabin.HALF - 4.5), last.global_transform * Vector3(0, 1.4, 0), 330.0)
		await shot("46_house_door")
		var plot2: Node = world.builds.plots()[2]
		await look(plot2.global_position + Vector3(-2.2, 0, 2.6), plot2.global_position + Vector3(0.6, 0.2, 0), 330.0)
		await shot("47_farm_close")
	if wants("home217"):
		# 2.17 집 안 화덕·침대·상자, 밭 울타리와 토끼, 상자 창, 짓기 창
		var spot7 := find_spot(func(v: Vector3) -> bool: return world.terrain.forest_at(v.x, v.z) < 0.08 and world.terrain.desert_at(v.x, v.z) < 0.25 and world.terrain.normal_at(v.x, v.z).y > 0.985 and world.forest.trees_near(v, 14.0).is_empty(), 240.0, 380.0)
		var b7: Node = world.builds
		var h7: Node = b7.add_house(spot7, 0.0, Cabin.STAGES, true)
		b7.furnish("hearth", h7, 80.0)
		b7.furnish("bed", h7)
		var c7: Node = b7.add_chest(h7.slot(Vector3(-1.7, 0, -0.4)), PI * 0.5, {"log": 12, "rock": 30, "meat": 4, "fiber": 9})
		world.state.home = h7.bed_body.global_position
		var eye7: Vector3 = h7.slot(Vector3(0.2, 0, -1.9))
		world.player.global_position = eye7 + Vector3(0, 0.1, 0)
		world.chunks.build_near_now(eye7, 220.0)
		world.state.clock = SurvivalState.DAY_SECONDS + 80.0
		await frames(3)
		var to7: Vector3 = h7.slot(Vector3(0.6, 0.75, 1.4)) - world.player.camera.global_position
		world.player.rotation.y = atan2(-to7.x, -to7.z)
		world.player.camera.rotation.x = atan2(to7.y, Vector2(to7.x, to7.z).length())
		await frames(40)
		await shot("65_house_hearth_bed")
		var pa7: Vector3 = spot7 + Vector3(-2.0, 0, 8.5)
		pa7.y = world.terrain.height_at(pa7.x, pa7.z)
		var pb7: Vector3 = spot7 + Vector3(1.6, 0, 8.5)
		pb7.y = world.terrain.height_at(pb7.x, pb7.z)
		world.state.clock = 330.0
		var fenced7: Node = b7.add_plot(pa7, 0.0, "corn", 330.0 - Farming.grow_seconds("corn") * 0.75)
		b7.furnish("fence", fenced7)
		b7.add_plot(pb7, 0.0, "pumpkin", 330.0 - Farming.grow_seconds("pumpkin") * 0.6)
		var bun: Node = world.spawner.spawn_animal("rabbit", pb7 + Vector3(0.9, 0, 0.6))
		bun.set_physics_process(false)
		bun.look_at(pb7, Vector3.UP)
		await look(spot7 + Vector3(-0.5, 0, 13.5), spot7 + Vector3(0, 0.3, 8.0), 330.0)
		await shot("66_fence_and_rabbit")
		world.menu.show_chest(c7)
		await frames(10)
		await shot("67_chest")
		world.menu.resume()
		world.state.grant({"rock": 12, "log": 4, "branch": 14, "fiber": 12, "hide": 2})
		world.state.tools["hoe"] = true
		world.menu.show_build()
		await frames(10)
		await shot("68_build_menu_217")
		world.menu.resume()
	if wants("build_menu"):
		world.state.grant({"rock": 9, "branch": 5})
		world.state.tools["hoe"] = true
		world.menu.show_build()
		await frames(10)
		await shot("48_build_menu")
		world.menu.resume()
		world.builds.begin("house")
		await frames(10)
		await shot("49_build_ghost")
		world.builds.cancel()
	if wants("birds"):
		var lake2: Dictionary = world.terrain.lake_of_kind("mid")
		var shore3 := shore_of(lake2, Vector2(-1, 0.3))
		var c2: Vector2 = lake2["c"]
		var at2 := Vector3(c2.x, TerrainField.WATER_Y, c2.y).lerp(shore3, 0.75)
		at2.y = TerrainField.WATER_Y
		world.spawner._spawn_flock("duck", at2, 5)
		var crows := shore3 + (shore3 - Vector3(c2.x, 0, c2.y)).normalized() * 12.0
		world.spawner._spawn_flock("crow", Vector3(crows.x, world.terrain.height_at(crows.x, crows.z), crows.z), 6)
		await look(shore3 + (shore3 - Vector3(c2.x, 0, c2.y)).normalized() * 6.0, at2 + Vector3(0, 0.5, 0), 380.0)
		for f in world.birds.get_children():
			if f.kind == "crow":
				f.take_off(world.player_position())
		await frames(60)
		await shot("16_birds")
	if wants("night"):
		await look(Vector3(-2.0, 0, 9.0), fire + Vector3(0, 0.8, 0), SurvivalState.DAY_SECONDS + 200.0, 60.0)
		for w in world.wraiths.get_children():
			w.queue_free()
		var fw: Node = world.spawner.spawn_wraith("frost", fire + Vector3(-9, 0, -6))
		var aw: Node = world.spawner.spawn_wraith("ash", fire + Vector3(7, 0, -9))
		fw.fade = 1.0
		aw.fade = 1.0
		await frames(30)
		await shot("17_night_wraiths")
		for w in world.wraiths.get_children():
			w.queue_free()
	if wants("rain"):
		world.weather.forced = {"storm": 1.0}
		world.weather.rain = 1.0
		world.weather.storm = 1.0
		var p2 := find_spot(func(v: Vector3) -> bool: return world.terrain.forest_at(v.x, v.z) > 0.3, 30.0, 90.0)
		await look(p2, p2 + Vector3(10, 1, -20), SurvivalState.DAY_SECONDS + 80.0, 70.0)
		await frames(30)
		await shot("18_storm")
		world.weather.forced = {}
		world.weather.rain = 0.0
		world.weather.storm = 0.0
	if wants("sand"):
		var dc: Vector2 = world.terrain.desert_c
		var p3 := Vector3(dc.x, 0, dc.y)
		await look(p3, p3 + Vector3(20, 2, -10), 405.0, 80.0, 30)
		await shot("19_sandstorm")
	for kind in ["fishing", "rhythm", "kiln", "catch", "dig"]:
		if wants(kind):
			await minigame(kind)
	if wants("gun"):
		s.tools["gun"] = true
		s.add("powder", 4)
		s.add("bullet", 4)
		world.interact.gun_loaded = true
		await look(Vector3(-1.0, 0, 12.0), Vector3(6.0, 6.0, -30.0), 260.0)
		world.player.select("gun")
		world.player.hands.aiming = true
		await frames(30)
		await shot("25_gun_aim")
		world.player.hands.aiming = false
		world.player.select("hand")
	if wants("mates"):
		# LAN 동료 셋이 각자 고른 캐릭터로 서 있는 모습 (2.13)
		var spots := [Vector3(-1.6, 0, 4.2), Vector3(0.0, 0, 3.6), Vector3(1.6, 0, 4.2)]
		var made: Array[Node3D] = []
		for k in 3:
			var a := Node3D.new()
			a.set_script(load("res://scripts/net/mate.gd"))
			a.mate_name = "동료 %d" % (k + 1)
			a.character = Characters.ORDER[k]
			world.add_child(a)
			var p: Vector3 = spots[k]
			a.target = Vector3(p.x, world.terrain.height_at(p.x, p.z), p.z)
			a.target_yaw = 0.0
			made.append(a)
		await look(Vector3(0, 0, 0.2), Vector3(0, 1.0, 4.0), 260.0, 75.0, 20)
		await shot("42_mates")
		for a in made:
			a.queue_free()
	if wants("s218"):
		await scene_218(s, fire)
	if wants("s219"):
		await scene_219(s)
	if wants("pause_online"):
		var r: OnlineRoom = world.net.room()
		r.mode = "host"
		r.phase = "open"
		r.code = "HK4M7TRW"
		world.net.role = "host"
		world.net.transport = "online"
		world.menu.show_pause()
		await frames(10)
		await shot("35_pause_online")
		world.menu.resume()
		world.hud.queue_redraw()
		await frames(6)
		await shot("35_hud_online")
		r.close()
		world.net.role = ""
		world.net.transport = ""
	if wants("chat216"):
		# 2.16: 함께하기 채팅과 서로의 닉네임
		world.net.role = "host"
		world.net.transport = "lan"
		world.net.names = {1: "불씨지기", 2: "날쌘수달", 3: "졸린부엉이"}
		var spots2 := [Vector3(-1.2, 0, 4.4), Vector3(1.3, 0, 4.0)]
		var chars := ["saemi", "hangyeol"]
		for k in 2:
			var a: Node3D = world.net._avatar(k + 2)
			a.set_character(chars[k])
			var p: Vector3 = spots2[k]
			a.target = Vector3(p.x, world.terrain.height_at(p.x, p.z), p.z)
			a.target_yaw = 0.3 - k * 0.6
		world.chat.system("날쌘수달님이 숲에 들어왔습니다")
		world.chat.add("날쌘수달", "안녕하세요! 대피 오두막 어디 있어요?", "mate")
		world.chat.system("졸린부엉이님이 숲에 들어왔습니다")
		world.chat.add("불씨지기", "사막 쪽 청록 깃발이요. 문 닫고 있으면 모래 안 들어와요", "me")
		world.chat.add("졸린부엉이", "저 지금 집 짓는 중인데 통나무 남는 분 계세요? 지붕 올리려면 가지도 열두 개 더 있어야 해요", "mate")
		await look(Vector3(0, 0, 0.6), Vector3(0, 1.2, 4.2), 260.0, 75.0, 20)
		await shot("50_chat_lines")
		world.chat.open_chat()
		world.chat.input.text = "곧 갈게요, 통나무 두 개 있어요"
		world.chat.input.caret_column = world.chat.input.text.length()
		await frames(8)
		await shot("51_chat_typing")
		world.chat.close_chat()
		for id in world.net.mates.keys():
			world.net.mates[id].queue_free()
		world.net.mates.clear()
		world.net.names = {}
		world.net.role = ""
		world.net.transport = ""
		world.chat.clear()
	if wants("players217"):
		# 2.17: 동료마다 다른 색, 바라보는 쪽 화살표와 이름 첫 글자(미니맵·나침반·전체 지도), 쓰러진 동료는 회색
		world.net.role = "host"
		world.net.transport = "lan"
		world.net.names = {1: "불씨지기", 2: "날쌘수달", 3: "졸린부엉이", 4: "반짝이", 5: "Maple"}
		world.net.slots = {1: 0, 2: 1, 3: 2, 4: 3, 5: 4}
		var where := [Vector3(18, 0, 30), Vector3(-34, 0, 12), Vector3(8, 0, -42), Vector3(260, 0, 180)]
		for k in 4:
			var a: Node3D = world.net._avatar(k + 2)
			var p: Vector3 = where[k]
			a.target = Vector3(p.x, world.terrain.height_at(p.x, p.z), p.z)
			a.global_position = a.target
			a.target_yaw = 0.8 * k
			a.dead = k == 2
		world.net._refresh_tags()
		await look(Vector3(0, 0, 0.5), Vector3(0, 1.4, 20.0), 260.0, 75.0, 20)
		await shot("60_players_hud")
		world.fog.fill(Color(1, 1, 1))
		world.fog_dirty = true
		world.menu.show_map()
		await frames(8)
		await shot("61_players_map")
		world.menu.resume()
		await frames(3)
		if wants("people217"):
			# 2.17: 음성 대화(말하는 사람 표시, 마이크 계속 켜기)와 함께하는 사람 화면(사람별 음량·음소거)
			Settings.mic_mode = "open"
			Settings.voice_people = {"졸린부엉이": 1.4}
			Settings.voice_muted = {"Maple": true}
			var v: Node = world.net.voice
			v._hang = 100.0
			var pk := Adpcm.encode(PackedInt32Array([0, 4000, 8000, 4000, 0, -4000, -8000, -4000]), [0, 0])
			world.chat.system("날쌘수달님이 숲에 들어왔습니다")
			world.chat.add("날쌘수달", "목소리 들려요?", "mate", world.net.color_of(2))
			world.chat.add("불씨지기", "잘 들려요! 오두막 앞에서 봐요", "me", world.net.color_of(1))
			v.receive(2, pk)
			v.receive(3, pk)
			# 느린 화면 찍기에서도 '말하는 중'이 보이게 마지막 받은 때를 앞으로 당겨 둔다
			v.speakers[2].last = Time.get_ticks_msec() + 600000
			v.speakers[3].last = Time.get_ticks_msec() + 600000
			for k in 20:
				v.level = 0.08
				await frames(1)
			await shot("63_voice_hud")
			world.menu.show_people()
			for k in 12:
				v.level = 0.08
				await frames(1)
			await shot("64_people_voice")
			world.menu.resume()
			Settings.mic_mode = "ptt"
			Settings.voice_people = {}
			Settings.voice_muted = {}
			world.chat.clear()
		if wants("uiscale217"):
			Settings.ui_scale = 1.25
			Settings.apply_display(world.get_viewport())
			await frames(8)
			await shot("62_ui_scale_125")
			Settings.ui_scale = 1.0
			Settings.apply_display(world.get_viewport())
			await frames(3)
		for id in world.net.mates.keys():
			world.net.mates[id].queue_free()
		world.net.mates.clear()
		world.net.names = {}
		world.net.slots = {}
		world.net.role = ""
		world.net.transport = ""
	for name in ["craft", "bag", "map", "settings", "missions", "credits"]:
		if not wants(name):
			continue
		match name:
			"craft":
				s.add("branch", 3)
				s.add("rock", 3)
				s.add("fiber", 2)
				world.menu.show_craft(false)
			"bag":
				world.menu.show_inventory()
			"map":
				world.fog.fill(Color(1, 1, 1))
				world.fog_dirty = true
				world.menu.show_map()
			"settings":
				world.menu.show_settings("pause")
			"missions":
				for ev in ["mine", "mine", "mine", "hunt", "fish", "fish", "dawn"]:
					Missions.event(s, ev)
				world.menu.show_missions()
			"credits":
				world.menu.show_credits("title")
		await frames(8)
		await shot("3%d_%s" % [["craft", "bag", "map", "settings", "missions", "credits"].find(name), name])
		world.menu.resume()
		await frames(3)
	if wants("death"):
		s.die("%d초 안에 불씨를 되살리지 못했어요" % int(SurvivalState.ASH_GRACE))
		await frames(10)
		await shot("40_death")
		world.respawn()
		await frames(5)
	if wants("ending"):
		s.beacons_lit = 3
		world._on_ending()
		await frames(10)
		await shot("41_ending")
	world.queue_free()
	await frames(3)
	quit()


# ── 나무 베기 ────────────────────────────────────────

## 2.14: 줄기에 달린 곁가지(소나무·단풍·고목)와 맨손으로 꺾는 모습
func twig_scene() -> void:
	var forest: Node = world.forest
	world.player.select("hand")
	var names := ["pine", "maple", "dead"]
	var first := -1
	for kind in 3:
		var best := -1
		var bd := 1e9
		for i in forest.positions.size():
			if not forest.standing(i) or forest.kinds[i] != kind or forest.branch_max[i] != 3:
				continue
			var d: float = forest.positions[i].distance_to(Vector3(0, 0, 0))
			var n: Vector3 = world.terrain.normal_at(forest.positions[i].x, forest.positions[i].z)
			if d < bd and d > 20.0 and n.y > 0.96:
				bd = d
				best = i
		if best < 0:
			continue
		if kind == 1:
			first = best
		var tp: Vector3 = forest.positions[best]
		var mid: Vector3 = forest.twig_transform(best, 1) * Twigs.MID
		var away := Vector3(mid.x - tp.x, 0, mid.z - tp.z).normalized()
		var side := Vector3(-away.z, 0, away.x)
		await look(tp + away * 2.2 + side * 1.4, tp + Vector3(0, 1.3 * forest.scales[best], 0), 300.0)
		await shot("03_twigs_%s" % names[kind])
	if first < 0:
		return
	var t2: Vector3 = forest.positions[first]
	var m2: Vector3 = forest.twig_transform(first, 1) * Twigs.MID
	var dir := Vector3(m2.x - t2.x, 0, m2.z - t2.z).normalized()
	await look(t2 + dir * 1.9 + Vector3(-dir.z, 0, dir.x) * 0.9, m2, 300.0)
	world.player.cooldown = 0.0
	world.interact.refresh()
	world.interact.primary()
	await frames(11)
	await shot("03_twig_snap_bend")
	await frames(12)
	await shot("03_twig_snap_to_hand")
	await frames(30)
	await shot("03_twig_snap_after")


func chop_scene() -> void:
	var s: SurvivalState = world.state
	var forest: Node = world.forest
	var best := -1
	var bd := 1e9
	for i in forest.positions.size():
		if not forest.standing(i) or forest.kinds[i] != 1:
			continue
		var d: float = forest.positions[i].distance_to(Vector3(0, 0, 0))
		var n: Vector3 = world.terrain.normal_at(forest.positions[i].x, forest.positions[i].z)
		if d < bd and d > 30.0 and n.y > 0.97:
			bd = d
			best = i
	var tp: Vector3 = forest.positions[best]
	s.tools["axe"] = true
	world.player.select("axe")
	await look(tp + Vector3(1.7, 0, 0.9), tp + Vector3(0, 0.9, 0), 300.0)
	for k in 2:
		world.player.cooldown = 0.0
		world.interact.refresh()
		world.interact.primary()
		await frames(18)
	await frames(6)
	await shot("03_chop_notch")
	for k in 8:
		if not forest.cutting.has(best) or forest.cutting[best].phase != 0:
			break
		world.player.cooldown = 0.0
		world.interact.refresh()
		world.interact.primary()
		await frames(18)
	var node: Node = forest.cutting[best]
	var side := Vector3(-node.fall_dir.z, 0, node.fall_dir.x)
	var watch: Vector3 = tp + side * 11.0 + node.fall_dir * 3.0
	await look(watch, tp + node.fall_dir * 3.0 + Vector3(0, 2.4, 0), 300.0, 80.0, 4)
	while node.phase < 2 or node.theta < 0.55:
		await frames(1)
	await shot("04_chop_falling")
	while node.phase < 4:
		await frames(4)
	await frames(30)
	world.player.select("hand")
	var mid: Vector3 = tp + node.fall_dir * node.height() * 0.62
	await look(mid + side * 5.5 - node.fall_dir * 1.0, mid + Vector3(0, -0.9, 0), 300.0, 80.0, 8)
	await shot("05_chop_fallen_drops")


# ── 미니게임 ─────────────────────────────────────────

func minigame(kind: String) -> void:
	var s: SurvivalState = world.state
	s.inventory["branch"] = 8
	for id in ["rod", "net", "knife", "basket", "shovel"]:
		s.tools[id] = true
	var target: Node = null
	var fire: Vector3 = world.plan["fire"]
	match kind:
		"fishing":
			var lake: Dictionary = world.terrain.lake_of_kind("pond")
			var c: Vector2 = lake["c"]
			var shore := shore_of(lake, Vector2(-0.8, 0.6))
			await look(shore, Vector3(c.x, TerrainField.WATER_Y, c.y), 250.0)
			world.player.camera.rotation.x = -0.35
			await frames(4)
		"rhythm", "catch":
			var forest: Node = world.forest
			var want := 0 if kind == "catch" else -1
			var best := -1
			var bd := 1e9
			for i in forest.positions.size():
				if not forest.standing(i) or (want >= 0 and forest.kinds[i] != want):
					continue
				var d: float = forest.positions[i].distance_to(Vector3(0, 0, 10))
				if d < bd and d > 12.0:
					bd = d
					best = i
			var tp: Vector3 = forest.positions[best]
			await look(tp + Vector3(2.2, 0, 1.4), tp + Vector3(0, 1.4, 0), 260.0)
			world.interact.refresh()
			target = world.interact.aim.get("node", null)
			if target == null:
				target = find_tree_body(best)
		"kiln":
			await look(fire + Vector3(0.4, 0, 3.0), fire, 260.0)
			for f in world.fires.get_children():
				target = f
				break
		"dig":
			var site: Node3D = world.dig_sites.get_child(0)
			await look(site.global_position + Vector3(0.5, 0, 2.6), site.global_position, 260.0)
			target = site
	world.open_minigame(kind, target)
	var p: Control = world.active_minigame
	if p == null:
		print("minigame did not open: ", kind)
		return
	match kind:
		"rhythm":
			await frames(150)
		"kiln":
			await frames(30)
			p.model.temp = 0.66
			p.model.in_zone = 4.6
			p.model.scorch = 0.12
			p.pump = 1.0
			await frames(2)
		"catch":
			await frames(150)
		"dig":
			for i in [6, 12, 13, 18]:
				p.model.dig(i)
				p.reveal[i] = 0.0
			await frames(20)
		"fishing":
			await frames(70)
	await shot("2%d_%s" % [["fishing", "rhythm", "kiln", "catch", "dig"].find(kind), kind])
	world.close_minigame({})
	await frames(4)


func find_tree_body(i: int) -> Node:
	for b in get_nodes_in_group("tree_body"):
		if b.index == i:
			return b
	return null


# ── 도움 함수 ────────────────────────────────────────

## 2.18: 아래 칸·돌칼, 크게 내려치는 도끼, 손의 횃불, 꽂은 횃불, 헤엄, 새 밤 짐승, 동료 손의 도구, 로딩, 가방
func scene_218(s: SurvivalState, fire: Vector3) -> void:
	var pl: Node = world.player
	for id in ["knife", "axe", "pickaxe", "hoe", "rod"]:
		s.tools[id] = true
		pl.sync_hotbar()
	s.add("spear", 2)
	s.add("torch", 3)
	pl.sync_hotbar()
	s.wear["axe"] = 30
	s.wear["knife"] = 8
	var field := find_spot(func(v: Vector3) -> bool: return world.terrain.forest_at(v.x, v.z) < 0.2 and world.terrain.desert_at(v.x, v.z) < 0.1, 40.0, 160.0)
	await look(field, field + Vector3(10, 0.5, 24), 140.0)
	pl.select("knife")
	await frames(20)
	await shot("70_hotbar_knife")
	# 나무 베기: 크게 들어 올린 순간
	var best := -1
	var bd := 1e9
	for i in world.forest.positions.size():
		var d: float = world.forest.positions[i].distance_to(field)
		if world.forest.standing(i) and d < bd:
			bd = d
			best = i
	var tp: Vector3 = world.forest.positions[best]
	await look(tp + Vector3(1.7, 0, 0.6), tp + Vector3(0, 1.1, 0), 150.0)
	pl.select("axe")
	await frames(12)
	pl.hands.chop(true)
	await frames(18)
	await shot("71_chop_windup")
	await frames(10)
	await shot("71b_chop_strike")
	pl.select("hand")
	# 밤: 손의 횃불
	await look(Vector3(-2.0, 0, 9.0), fire + Vector3(6, 1.0, -6), SurvivalState.DAY_SECONDS + 220.0, 60.0)
	for w in world.wraiths.get_children():
		w.queue_free()
	pl.select("torch")
	await frames(24)
	await shot("72_torch_held")
	# 꽂은 횃불
	world.plant_torch()
	var tt: Node3D = world.torches.get_child(world.torches.get_child_count() - 1)
	pl.global_position += Vector3(0, 0, 2.2)
	await frames(2)
	var eye: Vector3 = pl.camera.global_position
	var to: Vector3 = tt.global_position + Vector3(0, 0.6, 0) - eye
	pl.rotation.y = atan2(-to.x, -to.z)
	pl.camera.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
	await frames(24)
	await shot("73_torch_planted")
	# 새 밤 짐승: 어스름이리 셋, 홀림불 하나
	var here: Vector3 = pl.global_position
	var fwd: Vector3 = -pl.global_transform.basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	var made: Array[Node] = []
	for k in 3:
		var w: Node = world.spawner.spawn_wraith("wolf", here + fwd * (7.0 + k * 1.5) + fwd.cross(Vector3.UP) * (k - 1) * 2.2)
		made.append(w)
	made.append(world.spawner.spawn_wraith("wisp", here + fwd * 4.5 + fwd.cross(Vector3.UP) * -1.5))
	for w in made:
		w.fade = 1.0
		w.dash_cd = 99.0
	pl.camera.rotation.x = -0.12
	await frames(30)
	await shot("74_night_beasts")
	for w in world.wraiths.get_children():
		w.queue_free()
	for st in world.torches.get_children():
		st.queue_free()
	pl.select("hand")
	# 헤엄: 큰 호수 가운데
	var lake: Dictionary = world.terrain.lake_of_kind("big")
	var c: Vector2 = lake.c
	var deep := Vector3(c.x, 0, c.y)
	for r in range(4, 80, 3):
		var hit := false
		for a in 12:
			var q := Vector3(c.x + cos(a * TAU / 12.0) * r, 0, c.y + sin(a * TAU / 12.0) * r)
			if world.terrain.is_water(q.x, q.z) and world.terrain.height_at(q.x, q.z) < TerrainField.WATER_Y - 2.5:
				deep = q
				hit = true
				break
		if hit:
			break
	await look(deep, Vector3(c.x, TerrainField.WATER_Y + 0.5, c.y) + (Vector3(c.x, 0, c.y) - deep).normalized() * 30.0, 300.0)
	pl.global_position = Vector3(deep.x, TerrainField.WATER_Y - 1.3, deep.z)
	Input.action_press("move_forward")
	await frames(40)
	await shot("75_swim")
	Input.action_release("move_forward")
	# 동료 손의 도구(밤): 횃불·도끼·창
	await look(Vector3(0, 0, 0.2), Vector3(0, 1.0, 4.0), SurvivalState.DAY_SECONDS + 240.0, 70.0, 20)
	var spots := [Vector3(-1.7, 0, 4.4), Vector3(0.0, 0, 3.8), Vector3(1.7, 0, 4.4)]
	var held := ["torch", "axe", "spear"]
	var mates: Array[Node3D] = []
	for k in 3:
		var a := Node3D.new()
		a.set_script(load("res://scripts/net/mate.gd"))
		a.mate_name = "동료 %d" % (k + 1)
		a.character = Characters.ORDER[k]
		a.held = held[k]
		world.add_child(a)
		var p: Vector3 = spots[k]
		a.target = Vector3(p.x, world.terrain.height_at(p.x, p.z), p.z)
		a.target_yaw = PI
		mates.append(a)
	await frames(24)
	await shot("76_mates_tools")
	for a in mates:
		a.queue_free()
	# 가방: 도구와 내구도, 떨구기
	world.menu.show_inventory()
	await frames(8)
	await shot("77_bag_tools")
	world.menu.resume()
	await frames(3)
	# 로딩: 타오르는 불씨
	world.loading.visible = true
	world.loading.modulate.a = 1.0
	world.loading.set_step(0.58, "짐승과 새를 풀어 놓는 중")
	await frames(20)
	await shot("78_loading")
	world.loading.visible = false


func wants(name: String) -> bool:
	return only.is_empty() or only.has(name)


## 2.19: 반짝이는 떨어진 물건, 그루터기, 까마귀와 허수아비, 글자 125%·도구 12개, 휠로 꺼낸 꺼진 횃불
func scene_219(s: SurvivalState) -> void:
	var pl: Node = world.player
	for w in world.wraiths.get_children():
		w.queue_free()
	var field := find_spot(func(v: Vector3) -> bool: return world.terrain.forest_at(v.x, v.z) < 0.2 and world.terrain.desert_at(v.x, v.z) < 0.1 and world.terrain.normal_at(v.x, v.z).y > 0.97, 40.0, 160.0)
	# 떨어진 물건 테두리 반짝임(낮, 해 질 녘)
	var drop_at := field + Vector3(0, 0, -3.2)
	drop_at.y = world.terrain.height_at(drop_at.x, drop_at.z)
	var things := {"rock": 3, "branch": 4, "axe": 1, "berry": 5, "meat": 1, "knife": 1}
	var k := 0
	for id in things:
		var a := float(k) / things.size() * TAU
		var p: Node = world.spawn_pickup(id, things[id], drop_at + Vector3(cos(a) * 1.1, 0.02, sin(a) * 0.9), Vector3.ZERO, false)
		p.rotation.y = a * 2.0
		k += 1
	await look(field + Vector3(0.0, 0, 0.6), drop_at + Vector3(0, 0.1, 0), 260.0, 80.0, 30)
	await shot("80_pickups_glow_day")
	await look(field + Vector3(0.0, 0, 0.6), drop_at + Vector3(0, 0.1, 0), SurvivalState.DAY_SECONDS - 40.0, 80.0, 30)
	await shot("81_pickups_glow_dusk")
	for p in world.pickups.get_children():
		p.queue_free()
	# 그루터기: 벤 자리 윗면
	var best := -1
	var bd := 1e9
	for i in world.forest.positions.size():
		var d: float = world.forest.positions[i].distance_to(field)
		if world.forest.standing(i) and world.forest.kinds[i] != 2 and d < bd:
			bd = d
			best = i
	world.forest.apply_saved({str(best): 1}, {})
	var tp: Vector3 = world.forest.positions[best]
	await look(tp + Vector3(1.4, 0, 1.0), tp + Vector3(0, 0.45, 0), 300.0)
	await shot("82_stump")
	# 까마귀가 내려앉은 밭과 허수아비를 세운 밭
	var b: Node = world.builds
	var pa := field + Vector3(8, 0, 2)
	var pb := pa + Vector3(7.5, 0, -2.5)
	var plot_a: Node = b.add_plot(pa, 0.0, "carrot", s.clock - Farming.grow_seconds("carrot") * 0.6)
	var plot_b: Node = b.add_plot(pb, 0.0, "corn", s.clock - Farming.grow_seconds("corn") * 0.6)
	b.furnish("fence", plot_b)
	b.furnish("scarecrow", plot_b)
	await look(pa + Vector3(-3.2, 0, 4.2), pa + (pb - pa) * 0.45 + Vector3(0, 0.3, 0), 320.0, 80.0, 10)
	var f := Node3D.new()
	f.set_script(load("res://scripts/actors/flock.gd"))
	f.setup(world, "crow", pa + Vector3(0, 0, 0), 5, 4242)
	world.birds.add_child(f)
	f.raid_plot = plot_a
	f.raid_t = -999.0
	# 찍는 동안 가까이 선 사람 때문에 날아가지 않게(밭 지키기 판정도 잠시 멈춘다)
	f.calm = 1.0e6
	b.set_process(false)
	for bird in f.birds:
		bird.pos = pa + Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.6, 0.6))
	await frames(40)
	await shot("83_crows_and_scarecrow")
	b.set_process(true)
	f.queue_free()
	plot_a.queue_free()
	plot_b.queue_free()
	# 글자 125%, 도구 12개: 도구 칸이 미니맵 앞에서 멈춘다
	for id in ["axe", "pickaxe", "knife", "gun", "hoe", "rod", "net", "shovel", "basket"]:
		s.tools[id] = true
	s.add("spear", 2)
	s.add("torch", 2)
	s.torch_time = 0.0
	pl.sync_hotbar()
	Settings.show_minimap = true
	Settings.ui_scale = 1.25
	Settings.apply_display(world.get_viewport())
	pl.select("hand")
	while pl.held != "torch":
		pl.cycle(1)
	await look(field, field + Vector3(10, 0.5, 24), 140.0, 80.0, 20)
	await shot("84_hotbar_125_unlit_torch")
	Settings.ui_scale = 1.0
	Settings.apply_display(world.get_viewport())
	pl.select("hand")
	await frames(3)


func frames(n: int) -> void:
	for i in n:
		await process_frame


func vehicle(kind: String) -> Node:
	for v in world.vehicles.get_children():
		if v.kind == kind:
			return v
	return null


## pos에 서서 target을 바라본다. 주변 지형과 풀을 미리 만들어 둔다.
func look(pos: Vector3, target: Vector3, clock: float, ember: float = 80.0, wait := 24) -> void:
	var p: CharacterBody3D = world.player
	var y: float = world.terrain.height_at(pos.x, pos.z)
	if world.terrain.is_water(pos.x, pos.z):
		y = maxf(y, TerrainField.WATER_Y)
	p.global_position = Vector3(pos.x, y + 0.1, pos.z)
	p.velocity = Vector3.ZERO
	world.chunks.focus = p.global_position
	world.chunks.build_near_now(p.global_position, 220.0)
	world.scatter.show_now(p.global_position)
	world.state.clock = clock
	world.state.ember = ember
	world.state.dead = false
	await frames(2)
	var eye: Vector3 = p.camera.global_position
	var to := target - eye
	p.rotation.y = atan2(-to.x, -to.z)
	p.camera.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
	await frames(wait)


## 조건을 만족하는 땅 한 점 (center 둘레 min_r~max_r)
func find_spot(accept: Callable, min_r: float, max_r: float, center := Vector3.ZERO) -> Vector3:
	var r := RandomNumberGenerator.new()
	r.seed = 77
	var p: Vector3 = world.terrain.random_land(r, Vector2(center.x, center.z), min_r, max_r, accept, 400)
	if p == Vector3.INF:
		return center + Vector3(min_r, 0, 0)
	return p


## 호수 가장자리의 마른 땅 (dir 쪽)
func shore_of(lake: Dictionary, dir: Vector2) -> Vector3:
	var c: Vector2 = lake["c"]
	var d := dir.normalized()
	var start: float = float(lake["r"]) * 0.5
	for i in 400:
		var q := c + d * (start + float(i) * 0.5)
		if world.terrain.height_at(q.x, q.y) > TerrainField.WATER_Y + 0.4:
			var spot := q + d * 2.0
			return Vector3(spot.x, 0, spot.y)
	return Vector3(c.x + float(lake["r"]) + 6.0, 0, c.y)


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
	print("saved ", name)
