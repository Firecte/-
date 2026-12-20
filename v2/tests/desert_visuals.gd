extends SceneTree
## 지도·사막 외형 회귀 검사. 실제 화면은 capture.gd -- ... hut216 desert_detail oasis dunes.
var failed := 0
var checks := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		printerr("FAIL ", message)

func _initialize() -> void:
	SaveGame.path = "user://desert_visuals_save.json"
	Records.path = "user://desert_visuals_records.json"
	Settings.path = "user://desert_visuals_settings.cfg"
	World.next_mode = ""
	World.test_seed = 20261216
	var world: Node = load("res://scenes/main.tscn").instantiate()
	world.set_meta("skip_save", true)
	root.add_child(world)
	while not world.built:
		await process_frame
	await physics_frame
	var texture: Texture2D = world.map_image()
	check(texture.get_width() == 1536 and texture.get_height() == 1536, "map source is 1536 square")
	check(world.map_image() == texture, "map texture is cached across HUD frames")
	world.fog.fill(Color.WHITE)
	world.fog_dirty = true
	check(world.fog_texture().get_image().get_pixel(0, 0).a == 0.0, "explored map stays transparent through fog on all renderers")
	# Headless dummy renderer does not read back ImageTexture.update; test new upload data.
	world._fog_texture = null
	world.fog.fill(Color.BLACK)
	world.fog_dirty = true
	check(world.fog_texture().get_image().get_pixel(0, 0).a == 1.0, "unexplored map remains hidden")
	var sites := DesertScenery.sites(world.terrain, world.plan, world.world_seed)
	check(sites == DesertScenery.sites(world.terrain, world.plan, world.world_seed), "scenery is seed deterministic")
	check(sites.size() >= 8 and sites.size() <= 20, "desert has bounded, scattered outcrops")
	for i in sites.size():
		for j in i:
			check(Vector2(sites[i].x - sites[j].x, sites[i].z - sites[j].z).length() >= 40.0, "open sand between clusters")
		for shelter: Vector3 in world.plan.shelters:
			check(Vector2(sites[i].x - shelter.x, sites[i].z - shelter.z).length() >= 23.0, "shelter approach stays clear")
	var hut: Cabin = get_nodes_in_group("cabin")[0]
	check(hut.contains(hut.to_global(Vector3(0, hut.floor_y + 1, 0))), "round hut center is protected")
	check(not hut.contains(hut.to_global(Vector3(2.3, hut.floor_y + 1, 2.3))), "outside circular wall is not indoors")
	check(not hut.contains(hut.to_global(Vector3(2.4, hut.floor_y + Cabin.HEIGHT + 0.2, 0))), "standing above the eave is not indoors")
	var space := hut.get_world_3d().direct_space_state
	var center := Vector3(0, hut.floor_y + 1.0, 0)
	for angle in [PI * 0.5, PI, PI * 1.5]:
		var end := center + Vector3(sin(angle), 0, -cos(angle)) * 4.0
		var q := PhysicsRayQueryParameters3D.create(hut.to_global(center), hut.to_global(end), 1)
		var hit := space.intersect_ray(q)
		check(not hit.is_empty() and hit.collider == hut, "round walls have matching solid collision at %s: %s" % [angle, hit])
	var ray := PhysicsRayQueryParameters3D.create(hut.to_global(center), hut.to_global(center + Vector3(0, 0, -4)), 1)
	var closed := space.intersect_ray(ray)
	check(not closed.is_empty() and closed.collider == hut.door, "closed door blocks entrance")
	hut.door.open = true
	hut.door.angle = hut.door.OPEN_ANGLE
	hut.door.rotation.y = hut.door.angle
	await physics_frame
	await physics_frame
	var opened := space.intersect_ray(ray)
	check(opened.is_empty(), "open doorway has no invisible round wall")
	# 저장·LAN에서 add_house를 거치는 집도 동일하게 새 장식을 비운다.
	var outcrop: Node3D = get_nodes_in_group("desert_scenery")[0]
	var at: Vector3 = outcrop.position
	world.builds.add_house(at, 0.0, 4, false)
	# 2.18: 겹친 장식은 그 자리에서 숨기고 무리에서 빼며, 프레임 끝에 지운다(클릭 처리 도중 충돌체가 사라지지 않게)
	check(not is_instance_valid(outcrop) or (outcrop.is_queued_for_deletion() and not outcrop.visible and not outcrop.is_in_group("desert_scenery")), "restored house clears new overlapping scenery")
	print("desert visuals: %d checks, %d failed" % [checks, failed])
	world.queue_free()
	for frame in 4:
		await process_frame
	quit(1 if failed else 0)
