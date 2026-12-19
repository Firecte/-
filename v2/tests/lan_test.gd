extends SceneTree
## LAN 협동 검사: 한 PC에서 두 게임을 띄워 루프백(127.0.0.1)으로 잇는다.
##   godot --headless --path v2 --script res://tests/lan_test.gd -- host &
##   godot --headless --path v2 --script res://tests/lan_test.gd -- client
## (tests/lan_test.sh가 둘을 함께 실행한다.) 다른 PC 사이의 LAN은 따로 확인해야 한다.

const PORT := 31499
const SEED := 5151
const SNAP_TREE := 50

var failures := 0
var checks := 0
var role := "host"


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL  [%s] %s" % [role, label])
	else:
		print("ok    [%s] %s" % [role, label])


func wait(sec: float) -> void:
	await create_timer(sec).timeout


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	role = args[0] if args.size() > 0 else "host"
	SaveGame.path = "user://lan_%s_save.json" % role
	Records.path = "user://lan_%s_records.json" % role
	Settings.path = "user://lan_%s_settings.cfg" % role
	SaveGame.erase()
	# 2.13: 호스트와 참가자가 서로 다른 캐릭터를 고른다
	Settings.character = "hangyeol" if role == "host" else "saemi"
	Net.test_port = PORT
	if role == "host":
		await host()
	else:
		await client()
	if is_instance_valid(current_scene):
		current_scene.net.shutdown()
		current_scene.queue_free()
		await wait(0.2)
	print("[%s] %d checks, %d failed" % [role, checks, failures])
	quit(1 if failures > 0 else 0)


func make_world(mode: String, seed_value: int) -> Node:
	World.next_mode = mode
	World.next_seed = seed_value
	World.test_seed = seed_value if mode == "" else 0
	var world: Node = load("res://scenes/main.tscn").instantiate()
	world.set_meta("skip_save", true)
	root.add_child(world)
	current_scene = world
	while not world.built:
		await process_frame
	return world


func fell(world: Node, i: int) -> void:
	var forest: Node = world.forest
	for k in 12:
		forest.chop(i, forest.positions[i] + Vector3(1, 0, 0))
		world.net.event("chop", {"i": i, "from": [forest.positions[i].x + 1, 0, forest.positions[i].z]})
		if forest.cutting.has(i) and forest.cutting[i].phase != 0:
			break


func pick_tree(world: Node, from_index: int) -> int:
	var forest: Node = world.forest
	for i in range(from_index, forest.tree_count()):
		if forest.standing(i) and forest.kinds[i] != 2:
			return i
	return -1


# ── 호스트 ───────────────────────────────────────────

func host() -> void:
	var world: Node = await make_world("new", SEED)
	check(world.net.start_host(), "open the forest on LAN")
	var early := pick_tree(world, 200)
	fell(world, early)
	world.spawn_pickup("rock", 2, Vector3(3, world.terrain.height_at(3, 6) + 0.2, 6), Vector3.ZERO)
	var t0 := Time.get_ticks_msec()
	while world.net.ready_peers.is_empty() and Time.get_ticks_msec() - t0 < 60000:
		await wait(0.1)
	check(not world.net.ready_peers.is_empty(), "a mate joins")
	await wait(1.5)
	var late := pick_tree(world, 400)
	fell(world, late)
	world.state.ember = 90.0
	world.light_beacon(world.beacons.get_child(0))
	world.state.inventory["branch"] = 5
	var fires: int = world.fires.get_child_count()
	world.plant_campfire()
	check(world.fires.get_child_count() == fires + 1, "plant a campfire")
	# 동료가 하는 일을 기다린다
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 20000:
		if world.forest.branches[twig_tree(world)] < 3 and world.scatter.taken.size() > 0 and world.net.mate_count() > 0:
			break
		await wait(0.2)
	var tt := twig_tree(world)
	check(world.forest.branches[tt] == 2 and not world.forest.has_twig(tt, 1), "the very branch snapped by the mate is gone here too")
	check(world.scatter.taken.size() > 0, "an item gathered by the mate is gone here too")
	check(world.net.mate_count() == 1, "the mate is shown")
	var mate: Node3D = world.net.mates.values()[0]
	check(mate.global_position.distance_to(Vector3.ZERO) > 0.5, "the mate's position arrives")
	check(world.state.character == "hangyeol" and mate.character == "saemi", "the mate appears as the character they chose")
	var picked := true
	for p in world.pickups.get_children():
		if p.id == "rock" and p.uid > 0 and not p.taken:
			picked = false
	check(picked, "a pickup taken by the mate disappears here")
	await wait(4.0)


## 2.14: 양쪽이 같은 시드로 고르는, 곁가지가 셋 달린 나무
func twig_tree(world: Node) -> int:
	for i in range(SNAP_TREE, world.forest.tree_count()):
		if world.forest.branch_max[i] == 3 and world.forest.kinds[i] != 2:
			return i
	return SNAP_TREE


# ── 참가자 ───────────────────────────────────────────

func client() -> void:
	var world: Node = await make_world("", 999)
	await wait(0.5)
	world.net.join("127.0.0.1")
	# 시드를 받으면 같은 숲을 다시 만든다(장면이 바뀐다)
	var t0 := Time.get_ticks_msec()
	var joined: Node = null
	while Time.get_ticks_msec() - t0 < 90000:
		var w: Node = current_scene
		if w != null and is_instance_valid(w) and w != world and w.built and w.playing:
			joined = w
			break
		await wait(0.1)
	check(joined != null, "join the host's forest")
	if joined == null:
		return
	world = joined
	check(world.world_seed == SEED, "the same forest seed")
	check(world.net.is_client(), "connected as a mate")
	var early := -1
	for i in range(200, world.forest.tree_count()):
		if world.forest.kinds[i] != 2:
			early = i
			break
	check(not world.forest.standing(early), "a tree felled before joining is down here too")
	var shared := false
	for p in world.pickups.get_children():
		if p.id == "rock" and p.uid > 0:
			shared = true
	check(shared, "the host's pickups arrive")
	check(world.state.count("branch") == 2 and not world.state.has_tool("axe"), "a mate starts with a fresh bag")
	# 내가 하는 일
	world.player.global_position = Vector3(4, world.terrain.height_at(4, 8) + 0.3, 8)
	var tt := twig_tree(world)
	var got: Dictionary = world.forest.snap_twig(tt, 1, true)
	world.net.event("snap", {"i": tt, "k": 1})
	check(not got.is_empty() and not world.forest.has_twig(tt, 1), "snap the middle branch of a tree")
	var key := Vector2i(0, 0)
	var gid := -1
	for e in world.scatter.entries(key):
		if world.scatter.available(e) and world.scatter.TYPES[e.type].get("tool", "") == "":
			gid = int(e.gid)
			break
	world.scatter.take(gid)
	world.net.event("take", {"gid": gid})
	for p in world.pickups.get_children():
		if p.id == "rock" and p.uid > 0:
			p.age = 1.0
			world.collect_pickup(p)
	check(world.state.count("rock") >= 2, "pick up a shared rock")
	# 호스트가 하는 일을 기다린다
	t0 = Time.get_ticks_msec()
	var late := -1
	for i in range(400, world.forest.tree_count()):
		if world.forest.kinds[i] != 2:
			late = i
			break
	while Time.get_ticks_msec() - t0 < 20000:
		if not world.forest.standing(late) and world.state.beacons_lit >= 1 and world.fires.get_child_count() >= 2:
			break
		await wait(0.2)
	check(not world.forest.standing(late), "the host's chopping fells the tree here")
	check(world.state.beacons_lit >= 1 and world.beacons.get_child(0).lit, "the host's beacon is lit here")
	check(world.fires.get_child_count() >= 2, "the host's new campfire appears here")
	check(world.net.mate_count() == 1, "the host is shown")
	var host_mate: Node3D = world.net.mates.values()[0]
	check(world.state.character == "saemi" and host_mate.character == "hangyeol", "the host appears as the character they chose")
	await wait(3.0)
