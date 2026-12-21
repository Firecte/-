extends SceneTree
## LAN 협동 검사: 한 PC에서 두 게임을 띄워 루프백(127.0.0.1)으로 잇는다.
##   godot --headless --path v2 --script res://tests/lan_test.gd -- host &
##   godot --headless --path v2 --script res://tests/lan_test.gd -- client
## (tests/lan_test.sh가 둘을 함께 실행한다.) 다른 PC 사이의 LAN은 따로 확인해야 한다.
## 2.15: 끝에 online을 붙이면(-- host online / -- client online, tests/online_test.sh) 같은 일을 온라인 방으로 한다.
##   방장 프로세스가 검사용 MQTT 중계(tests/online/mini_broker.gd)를 띄우고, 방 코드를 파일로 넘긴다.
##   STUN은 끄고(인터넷 없이) 공유기 안 주소로 잇는다. 실제 인터넷 너머(공유기 구멍 뚫기)는 따로 확인해야 한다.

const PORT := 31499
const SEED := 5151
const SNAP_TREE := 50
const HOST_NAME := "불씨지기"
const MATE_NAME := "날쌘수달"

var failures := 0
var checks := 0
var role := "host"
var online := false
const BROKER_PORT := 18831
const CODE_FILE := "user://online_test_code.txt"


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
	online = args.size() > 1 and args[1] == "online"
	if online:
		OnlineRoom.brokers = PackedStringArray(["ws://127.0.0.1:%d/mqtt" % BROKER_PORT, "ws://127.0.0.1:1/mqtt"])
		OnlineRoom.stun_servers = []
		OnlineRoom.extra_lan = PackedStringArray(["127.0.0.1"])
		OnlineRoom.find_timeout_ms = 5000
	SaveGame.path = "user://lan_%s_save.json" % role
	Records.path = "user://lan_%s_records.json" % role
	Settings.path = "user://lan_%s_settings.cfg" % role
	SaveGame.erase()
	# 2.13: 호스트와 참가자가 서로 다른 캐릭터를 고른다
	Settings.character = "hangyeol" if role == "host" else "saemi"
	# 2.16: 저마다 정한 닉네임
	Settings.nickname = HOST_NAME if role == "host" else MATE_NAME
	Settings.save_settings()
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
	if online:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(CODE_FILE))
		var broker: Node = load("res://tests/online/mini_broker.gd").new()
		root.add_child(broker)
		check(broker.listen(BROKER_PORT) == OK, "the test relay listens")
		check(world.net.start_host_online(), "open an online room")
		var t1 := Time.get_ticks_msec()
		while world.net.room_code() == "" and Time.get_ticks_msec() - t1 < 15000:
			await wait(0.1)
		var code: String = world.net.room_code()
		check(code.length() == 9 and RoomCode.parse(code) != "", "the room gets a code like HK4M-7TRW (%s)" % code)
		check(world.net.is_host() and world.net.is_online_room(), "hosting an online room")
		var f := FileAccess.open(CODE_FILE, FileAccess.WRITE)
		f.store_string(code)
		f.close()
	else:
		check(world.net.start_host(), "open the forest on LAN")
	var early := pick_tree(world, 200)
	fell(world, early)
	world.spawn_pickup("rock", 2, Vector3(3, world.terrain.height_at(3, 6) + 0.2, 6), Vector3.ZERO)
	var t0 := Time.get_ticks_msec()
	while world.net.ready_peers.is_empty() and Time.get_ticks_msec() - t0 < 60000:
		await wait(0.1)
	check(not world.net.ready_peers.is_empty(), "a mate joins")
	await wait(1.5)
	# 2.17 방장 확인: 다 익은 밭 하나와 집터 하나를 놓아 둔다(참가자가 거두고 올린다)
	var plot: Node = world.builds.place("plot", open_spot(world, Vector3(-24, 0, 18), "plot"), 0.0)
	plot.plant("carrot", world.state.clock - 99999.0, true)
	world.builds.place("house", open_spot(world, Vector3(36, 0, -28), "house"), 0.0)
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
	# 2.16 닉네임·채팅
	var mid: int = world.net.ready_peers[0]
	check(world.net.names.get(mid, "") == MATE_NAME and mate.mate_name == MATE_NAME, "the mate shows up with the nickname they chose")
	check(world.net.roster_text().contains(HOST_NAME) and world.net.roster_text().contains(MATE_NAME), "the player list shows both nicknames")
	check(int(world.net.slots.get(mid, -1)) == 1 and mate.color == Net.COLORS[1] and world.net.mate_marks().size() == 1, "the mate gets the second colour, shown on the map marks")
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 15000 and not _heard(world, MATE_NAME, "안녕하세요"):
		await wait(0.1)
	check(_heard(world, MATE_NAME, "안녕하세요"), "a chat line from the mate arrives with their nickname")
	check(_heard(world, "", "%s님이 숲에 들어왔습니다" % MATE_NAME), "the join notice in the chat uses the nickname")
	world.chat.send_text("반가워요 " + MATE_NAME)
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 8000 and not _heard(world, MATE_NAME, "가짜"):
		await wait(0.1)
	check(_heard(world, MATE_NAME, "가짜") and not _heard(world, HOST_NAME, "가짜"), "a mate cannot speak in someone else's name")
	var picked := true
	for p in world.pickups.get_children():
		if p.id == "rock" and p.uid > 0 and not p.taken:
			picked = false
	check(picked, "a pickup taken by the mate disappears here")
	# 2.17: 동료가 선 자리에는 집터를 놓지 못한다
	check(world.builds.mate_in_way(mate.global_position) != "" and world.builds.mate_in_way(mate.global_position + Vector3(30, 0, 0)) == "", "a house site on top of the mate is refused")
	# 2.17: 동료가 집을 올리면 집을 한도까지 채운다(참가자의 집터가 거절되고 재료를 돌려받는지 본다)
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 20000 and world.builds.houses()[0].stage < 2:
		await wait(0.1)
	check(world.builds.houses()[0].stage == 2, "the mate raised the walls of the house (the host said yes)")
	var plots_left: Array = world.builds.plots()
	check(plots_left.size() == 1 and plots_left[0].crop == "", "the mate harvested the plot, and it is empty here too")
	var k := 0
	while world.builds.houses().size() < Building.MAX_HOUSES:
		world.builds.place("house", Vector3(-300 + k * 14, 0, -300), 0.0)
		k += 1
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 25000 and not _heard(world, MATE_NAME, "한도 확인"):
		await wait(0.1)
	check(_heard(world, MATE_NAME, "한도 확인"), "the mate finished the limit check")
	check(world.builds.houses().size() == Building.MAX_HOUSES, "no house beyond the shared limit appears")
	# 2.17 짐승 동기화: 방장 쪽 짐승이 동료를 친다
	world.strike_player(mid, mate.global_position + Vector3(1, 0, 0), 3.0, "검사용 멧돼지에게 들이받혔습니다", 0.2)
	# 2.17 서로 공격: 동료가 창으로 두 번 빠르게 찌르면 한 번만 들어간다
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 15000 and not _heard(world, MATE_NAME, "때렸어요"):
		await wait(0.05)
	check(int(world.net.last_hurt.get("d", 0)) == Pvp.damage("spear") and int(world.net.last_hurt.get("by", 0)) == mid, "a mate's spear thrust hurts the host by %d" % Pvp.damage("spear"))
	check(world.state.life > 100.0 - Pvp.damage("spear") * 2 + 1 and world.state.life < 100.0 - Pvp.damage("spear") + 1, "only one of two quick thrusts counts (life %.0f)" % world.state.life)
	world.net.set_pvp(false)
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 15000 and not _heard(world, MATE_NAME, "꺼짐 확인"):
		await wait(0.05)
	check(_heard(world, MATE_NAME, "꺼짐 확인"), "the mate saw fighting turned off")
	world.net.set_pvp(true)
	var shots := 0
	t0 = Time.get_ticks_msec()
	while shots < 3 and Time.get_ticks_msec() - t0 < 6000:
		if world.net.host_hit(1, mid, "gun") == "":
			shots += 1
		await wait(0.6)
	check(shots == 3, "three musket shots (35 each) land on the mate")
	var down_line := "%s님이 %s님을 쓰러뜨렸습니다" % [HOST_NAME, MATE_NAME]
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 8000 and not (_heard(world, "", down_line) and is_instance_valid(mate) and mate.dead):
		await wait(0.05)
	check(_heard(world, "", down_line), "the knock-out notice reaches the host's chat")
	var again_hit: String = world.net.host_hit(1, mid, "gun")
	check(again_hit.contains("쓰러졌"), "a knocked-out mate cannot be hit again (%s, dead %s)" % [again_hit, str(is_instance_valid(mate) and mate.dead)])
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 15000 and not _heard(world, MATE_NAME, "다시 시작"):
		await wait(0.05)
	await wait(0.3)
	var guard_hit: String = world.net.host_hit(1, mid, "gun")
	check(guard_hit.contains("보호"), "a mate who just respawned is protected for a while (%s)" % guard_hit)
	# 2.17 음성: 동료 목소리 묶음이 오고, 내 목소리도 보낸다
	for j in 5:
		world.net.voice.send_samples(tone(j))
		await wait(0.04)
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 8000 and world.net.voice.received < 5:
		await wait(0.05)
	check(world.net.voice.received >= 5 and world.net.voice.speakers.has(mid), "the mate's voice packets arrive and play (%d)" % world.net.voice.received)
	# 2.17 게임 중 닉네임 바꾸기
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 8000 and world.net.names.get(mid, "") != "새수달":
		await wait(0.05)
	check(world.net.names.get(mid, "") == "새수달" and _heard(world, "", "%s님이 이름을 새수달로 바꿨어요" % MATE_NAME), "the mate renames themselves in the middle of play")
	# 2.17: 함께할 때 방장이 다시 시작해도 모두의 시계는 그대로
	var before: float = world.state.clock
	world.respawn()
	check(absf(world.state.clock - before) < 1.0, "the host respawning does not skip everyone's clock to morning")
	# 2.17 집 안 살림·보관 상자: 동료의 집을 다 짓고 곁에 상자를 놓는다
	var hh: Node = world.builds.houses()[0]
	world.builds.set_stage(hh, Cabin.STAGES)
	var hp: Vector3 = hh.global_position
	world.net.event("house", {"at": [hp.x, hp.y, hp.z], "stage": Cabin.STAGES})
	var cs := open_spot(world, hp + Vector3(9, 0, 0), "chest")
	var chest: Node = world.builds.place("chest", cs, 0.0)
	world.state.grant({"rock": 5})
	world.builds.chest_put(chest, "rock", 5)
	await say(world, "살림 준비")
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 30000 and not _heard(world, "새수달", "살림 확인"):
		await wait(0.1)
	check(_heard(world, "새수달", "살림 확인"), "the mate finished the hearth and chest check")
	check(hh.hearth and is_instance_valid(hh.hearth_fire) and hh.hearth_fire.hearth, "the mate's hearth stands in the house here too")
	check(int(chest.items.get("rock", 0)) == 3 and int(chest.items.get("branch", 0)) == 3, "the mate put branches in and took stones out of the shared chest (%s)" % str(chest.items))
	# 2.18: 꽂은 횃불과 손에 든 도구가 동료에게 보이고, 동료가 뽑으면 여기서도 사라진다
	world.state.tools["axe"] = true
	world.player.sync_hotbar()
	world.state.add("torch", 1)
	world.player.select("torch")
	var planted: bool = world.plant_torch()
	world.player.select("axe")
	check(planted and world.torches.get_child_count() == 1 and world.player.held == "axe", "the host plants a torch and takes out the axe (2.18)")
	await say(world, "횃불 준비")
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 30000 and not _heard(world, "새수달", "횃불 확인"):
		await wait(0.1)
	check(_heard(world, "새수달", "횃불 확인"), "the mate finished the torch check")
	check(world.torches.get_child_count() == 0, "the mate pulled the planted torch out, so it is gone here too")
	var knife_here := false
	for pk in world.pickups.get_children():
		if pk.id == "knife":
			knife_here = true
	check(knife_here, "a tool the mate dropped from the bag lies on the ground here")
	# 2.19: 동료가 떨군 닳은 돌칼은 닳음을 그대로 담고, 내가 떨군 닳은 도끼는 동료에게도 같게 간다
	var knife_wear := -2
	for pk in world.pickups.get_children():
		if pk.id == "knife":
			knife_wear = pk.wear
	check(knife_wear == 12, "the mate's worn knife keeps its wear on the ground (2.19)")
	world.spawn_stacks({"axe": 1}, mate.global_position + Vector3(1.2, 1.0, 0), Vector3.ZERO, true, {"axe": 7})
	await say(world, "도끼 놓음")
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 20000 and not _heard(world, "새수달", "도끼 주움"):
		await wait(0.1)
	var axe_left := false
	for pk in world.pickups.get_children():
		if pk.id == "axe" and not pk.taken:
			axe_left = true
	check(_heard(world, "새수달", "도끼 주움") and not axe_left, "the mate picked up the worn axe, so it is gone here (2.19)")
	await wait(4.0)


## 2.17: start 가까이에서 지을 수 있는 자리(양쪽이 따로 찾지 않는다. 방장이 놓고 알린다)
func open_spot(world: Node, start: Vector3, kind: String) -> Vector3:
	for ring in 40:
		for k in 12:
			var a := k * TAU / 12.0
			var p := start + Vector3(cos(a), 0, sin(a)) * ring * 3.0
			p.y = world.terrain.height_at(p.x, p.z)
			if world.builds.site_problem(kind, p, 0.0) == "":
				return p
	return Vector3(start.x, world.terrain.height_at(start.x, start.z), start.z)


## 채팅 줄 가운데 who(빈 글이면 알림 줄)가 text를 말한 줄이 있나
func _heard(world: Node, who: String, text: String) -> bool:
	for l in world.chat.lines:
		if (who == "" and l.kind == "system" and str(l.text).contains(text)) or (who != "" and str(l.name) == who and str(l.text).contains(text)):
			return true
	return false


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
	if online:
		var code := ""
		var t2 := Time.get_ticks_msec()
		while code == "" and Time.get_ticks_msec() - t2 < 30000:
			if FileAccess.file_exists(CODE_FILE):
				code = FileAccess.get_file_as_string(CODE_FILE).strip_edges()
			await wait(0.2)
		check(code != "", "the host's room code arrives")
		var outcome := {}
		var r: OnlineRoom = world.net.room()
		var on_fail := func(e: String, d: String): outcome.merge({"e": e, "d": d}, true)
		r.failed.connect(on_fail)
		# 틀린 코드 꼴
		world.net.join_online("HK4M-7TR")
		check(not world.net.is_online(), "a malformed code is refused at once")
		# 없는 방
		var missing := "ACDE-FHJK" if code != "ACDE-FHJK" else "KJHF-EDCA"
		world.net.join_online(missing)
		t2 = Time.get_ticks_msec()
		while not outcome.has("e") and Time.get_ticks_msec() - t2 < 15000:
			await wait(0.1)
		check(outcome.get("e", "") == "no_room", "an unknown code finds no room (%s)" % outcome.get("e", "-"))
		check(not world.net.is_online(), "after a failed join we are offline")
		# 다른 버전
		outcome.clear()
		r.join(code, "0.0.0")
		t2 = Time.get_ticks_msec()
		while not outcome.has("e") and Time.get_ticks_msec() - t2 < 15000:
			await wait(0.1)
		check(outcome.get("e", "") == "rejected" and outcome.get("d", "") == "version", "the host refuses another game version")
		r.failed.disconnect(on_fail)
		world.net.shutdown()
		world.net.join_online(code.to_lower().replace("-", " "))
	else:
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
	if online:
		check(world.net.is_online_room(), "joined through the online room (after the scene reload too)")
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
	var rock_uid := 0
	for p in world.pickups.get_children():
		if p.id == "rock" and p.uid > 0:
			p.age = 1.0
			rock_uid = p.uid
			world.collect_pickup(p)
	t0 = Time.get_ticks_msec()
	while world.state.count("rock") < 2 and Time.get_ticks_msec() - t0 < 8000:
		await wait(0.05)
	check(world.state.count("rock") >= 2, "pick up a shared rock (the host says yes)")
	var again := await ask(world, "pickup_req", {"u": rock_uid})
	check(again.get("ok", true) == false and world.state.count("rock") == 2, "the same pickup cannot be taken twice")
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
	# 2.16 닉네임·채팅
	check(host_mate.mate_name == HOST_NAME and world.net.my_name() == MATE_NAME, "the host shows up with their nickname, and I keep mine")
	check(world.net.color_of(1) == Net.COLORS[0] and world.net.color_of(world.net.my_id()) == Net.COLORS[1] and host_mate.color == Net.COLORS[0], "each player has their own colour (host first, me second)")
	check(world.chat.send_text("안녕하세요!"), "send a chat line")
	check(not world.chat.send_text("   "), "an empty line is not sent")
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 15000 and not _heard(world, HOST_NAME, "반가워요"):
		await wait(0.1)
	check(_heard(world, HOST_NAME, "반가워요 " + MATE_NAME), "the host's reply arrives with the host's nickname")
	# 남의 이름(방장 번호)으로 말해 보기: 방장이 보낸 사람 이름을 붙인다
	world.net.chat_msg.rpc_id(1, 1, "가짜")
	await wait(1.0)
	await client_2_17(world)
	await wait(3.0)


## 검사용 목소리: 40ms 사인파
func tone(k: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in VoiceRules.PACKET:
		out.append(int(sin(TAU * (300.0 + k * 40.0) * i / VoiceRules.RATE) * 9000.0))
	return out


## 채팅 보내기(채팅은 연달아 보내지 못하므로 잠깐 기다렸다가)
func say(world: Node, text: String) -> void:
	var t0 := Time.get_ticks_msec()
	while not world.chat.send_text(text) and Time.get_ticks_msec() - t0 < 5000:
		await wait(0.1)


## 참가자: 방장에게 묻고 답을 기다린다
func ask(world: Node, kind: String, data: Dictionary) -> Dictionary:
	var res := {}
	world.net.request(kind, data, func(ok: bool, d: Dictionary) -> void:
		res.merge(d, true)
		res["ok"] = ok)
	var t0 := Time.get_ticks_msec()
	while not res.has("ok") and Time.get_ticks_msec() - t0 < 8000:
		await wait(0.05)
	return res


## 2.17 방장 확인: 거두기·집 올리기·한도
func client_2_17(world: Node) -> void:
	var s: SurvivalState = world.state
	# 짐승 동기화: 내 화면의 짐승은 방장을 따라간다
	var all_puppet := true
	for a in world.animals.get_children():
		if not a.puppet:
			all_puppet = false
	check(all_puppet and world.animals.get_child_count() > 100, "animals on my screen follow the host (%d)" % world.animals.get_child_count())
	var prey: Node = null
	for a in world.animals.get_children():
		if a.alive() and a.kind == "rabbit":
			prey = a
			break
	world.player.global_position = prey.global_position + Vector3(3, 0.6, 0)
	await wait(1.2)
	check(prey.net_target != Vector3.INF and Vector2(prey.net_target.x - prey.global_position.x, prey.net_target.z - prey.global_position.z).length() < 6.0, "the host keeps sending where nearby animals are")
	var drops_before: int = world.pickups.get_child_count()
	var shot := await ask(world, "animal_hit_req", {"u": prey.uid, "d": 8})
	check(bool(shot.get("killed", false)), "hunting a shared animal: the host takes the hit and it falls")
	var t1 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t1 < 4000 and (world.pickups.get_child_count() <= drops_before or (is_instance_valid(prey) and prey.alive())):
		await wait(0.05)
	check(not is_instance_valid(prey) or not prey.alive(), "it falls on my screen too")
	check(world.pickups.get_child_count() > drops_before, "its meat drops for everyone to pick up")
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 15000 and (world.builds.plots().is_empty() or world.builds.houses().is_empty()):
		await wait(0.1)
	check(world.builds.plots().size() == 1 and world.builds.houses().size() == 1, "the host's plot and house site arrive")
	if world.builds.plots().is_empty() or world.builds.houses().is_empty():
		return
	var plot: Node = world.builds.plots()[0]
	check(plot.ripe(), "the host's carrots are ripe here too")
	world.player.global_position = plot.global_position + Vector3(0, 0.5, 2.0)
	await wait(0.4)
	var carrots := s.count("carrot")
	plot.use()
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 8000 and (s.count("carrot") == carrots or plot.crop != ""):
		await wait(0.05)
	check(s.count("carrot") > carrots and plot.crop == "", "harvest the host's plot (the host says yes)")
	var twice := await ask(world, "harvest_req", {"at": plot._at(), "crop": "carrot"})
	check(twice.get("ok", true) == false, "the same plot cannot be harvested twice")
	# 집 올리기
	var h: Node = world.builds.houses()[0]
	world.player.global_position = h.global_transform * Vector3(0, 0.5, -Cabin.HALF - 2.5)
	await wait(0.4)
	s.inventory["log"] = 6
	s.inventory["branch"] = 10
	check(world.builds.raise(h), "ask to raise the walls")
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 8000 and h.stage < 2:
		await wait(0.05)
	check(h.stage == 2 and s.count("log") == 0, "the walls go up and the logs are used")
	# 내 화면이 한 단계 늦었다고 치고 다시 올려 본다: 방장이 거절하고 재료를 돌려준다
	h.stage = 1
	s.inventory["log"] = 6
	s.inventory["branch"] = 10
	world.builds.raise(h)
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 8000 and h.has_meta("asking"):
		await wait(0.05)
	check(s.count("log") == 6 and s.count("branch") == 10, "raising a stage a mate already raised gives the materials back")
	h.stage = 2
	# 한도: 방장이 집을 6채로 채우면 내 집터는 거절되고 돌을 돌려받는다
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 15000 and world.builds.houses().size() < Building.MAX_HOUSES:
		await wait(0.1)
	check(world.builds.houses().size() == Building.MAX_HOUSES, "the host's houses fill the shared limit")
	var spot := Vector3.ZERO
	for ring in range(4, 60):
		var p := Vector3(140 - ring * 3.0, 0, 120)
		p.y = world.terrain.height_at(p.x, p.z)
		if world.builds.site_problem("house", p, 0.0) == "":
			spot = p
			break
	check(spot != Vector3.ZERO, "find an open place for a house")
	world.player.rotation.y = 0.0
	world.player.global_position = spot + Vector3(0, 0.5, Building.KINDS["house"]["ahead"])
	await wait(0.4)
	s.inventory["rock"] = 8
	world.builds.placing = "house"
	world.builds.yaw = 0.0
	check(world.builds.confirm(), "ask the host to place a house")
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 8000 and s.count("rock") < 8:
		await wait(0.05)
	check(s.count("rock") == 8 and world.builds.houses().size() == Building.MAX_HOUSES, "over the host's limit the house is refused and the stones come back")
	var life_s := s.life
	await say(world, "한도 확인")
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 6000 and s.life > life_s - 2.5:
		await wait(0.05)
	check(s.life <= life_s - 2.5, "an animal moved by the host can hurt me (life %.0f → %.0f)" % [life_s, s.life])
	# 2.17 서로 공격
	var host_mate: Node3D = world.net.mates[1]
	world.player.global_position = host_mate.global_position + Vector3(1.2, 0.3, 0)
	await wait(0.6)
	check(world.net.pvp, "fighting is on by default and the host's setting arrives")
	var hit1 := await ask(world, "hit_req", {"to": 1, "w": "spear"})
	var hit2 := await ask(world, "hit_req", {"to": 1, "w": "spear"})
	check(hit1.get("ok", false) == true, "a spear thrust at the host lands (the host checks reach and timing)")
	check(hit2.get("ok", true) == false and str(hit2.get("msg", "")).contains("빨라요"), "hitting again too fast is refused")
	await say(world, "때렸어요")
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 15000 and world.net.pvp:
		await wait(0.05)
	check(not world.net.pvp and _heard(world, "", "서로 공격: 꺼짐"), "the host turns fighting off and everyone sees it")
	var hit3 := await ask(world, "hit_req", {"to": 1, "w": "spear"})
	check(hit3.get("ok", true) == false and str(hit3.get("msg", "")).contains("꺼져"), "with fighting off a hit does nothing")
	s.inventory["rock"] = 8
	s.life = 100.0
	s.warmth = 100.0
	await say(world, "꺼짐 확인")
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 20000 and not s.dead:
		await wait(0.05)
	check(s.dead and s.death_reason.contains(HOST_NAME), "the host's musket knocks me out (%s)" % s.death_reason)
	check(s.count("rock") == 0, "falling to a mate is a normal death: the bag is lost")
	check(_heard(world, "", "%s님이 %s님을 쓰러뜨렸습니다" % [HOST_NAME, MATE_NAME]), "the knock-out shows in my chat")
	await wait(2.0)
	world.respawn()
	check(not s.dead and world.net.protect_left() > 8.0, "after respawning I am protected for 10 seconds")
	await say(world, "다시 시작")
	# 2.17 음성: 내 목소리 묶음을 보내고 방장의 것을 받는다
	await wait(0.5)
	for j in 5:
		world.net.voice.send_samples(tone(j))
		await wait(0.04)
	check(world.net.voice.sent >= 5, "my voice packets go out")
	world.net.rename("새수달")
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 8000 and world.net.voice.received < 5:
		await wait(0.05)
	check(world.net.voice.received >= 5 and world.net.voice.speakers.has(1), "the host's voice reaches me (%d packets)" % world.net.voice.received)
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 8000 and world.net.my_name() != "새수달":
		await wait(0.05)
	check(world.net.my_name() == "새수달" and host_mate.mate_name == HOST_NAME, "renaming in play reaches everyone")
	# 2.17 집 안 살림·보관 상자(방장이 확인)
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 20000 and not (_heard(world, HOST_NAME, "살림 준비") and world.builds.chests().size() > 0 and not world.builds.finished_houses().is_empty()):
		await wait(0.1)
	check(not world.builds.finished_houses().is_empty() and world.builds.chests().size() == 1, "the host's finished house and chest appear here")
	if world.builds.finished_houses().is_empty() or world.builds.chests().is_empty():
		return
	var house: Node = world.builds.finished_houses()[0]
	var chest: Node = world.builds.chests()[0]
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 5000 and int(chest.items.get("rock", 0)) != 5:
		await wait(0.05)
	check(int(chest.items.get("rock", 0)) == 5, "the host's stones show in the shared chest")
	world.player.global_position = house.slot(Vector3(0, 0, 0.3)) + Vector3(0, 0.4, 0)
	await wait(0.6)
	var hp: Vector3 = house.global_position
	var fr := await ask(world, "furnish_req", {"kind": "hearth", "at": [hp.x, hp.y, hp.z]})
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 4000 and not house.hearth:
		await wait(0.05)
	check(fr.get("ok", false) and house.hearth and is_instance_valid(house.hearth_fire), "my hearth in the house: the host says yes and it appears")
	var twice_f := await ask(world, "furnish_req", {"kind": "hearth", "at": [hp.x, hp.y, hp.z]})
	check(not twice_f.get("ok", true) and str(twice_f.get("msg", "")).contains("이미"), "a second hearth in the same house is refused")
	world.player.global_position = chest.global_position + Vector3(0, 0.5, 1.5)
	await wait(0.6)
	s.grant({"branch": 3})
	var b0 := s.count("branch")
	var r0 := s.count("rock")
	world.builds.chest_put(chest, "branch", 3)
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 6000 and int(chest.items.get("branch", 0)) != 3:
		await wait(0.05)
	check(int(chest.items.get("branch", 0)) == 3 and s.count("branch") == b0 - 3, "putting branches in the shared chest (the host says yes)")
	world.builds.chest_take(chest, "rock", 2)
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 6000 and s.count("rock") != r0 + 2:
		await wait(0.05)
	check(s.count("rock") == r0 + 2 and int(chest.items.get("rock", 0)) == 3, "taking stones out of the shared chest")
	await say(world, "살림 확인")
	# 2.18 꽂은 횃불·든 도구·떨군 도구
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 20000 and not (_heard(world, HOST_NAME, "횃불 준비") and world.torches.get_child_count() > 0):
		await wait(0.1)
	check(world.torches.get_child_count() == 1, "the host's planted torch stands here too (2.18)")
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 3000 and not (host_mate.held == "axe" and host_mate.held_node != null):
		await wait(0.05)
	check(host_mate.held == "axe" and host_mate.held_node != null, "the host's axe shows in their hand")
	if world.torches.get_child_count() > 0:
		var tt: Node = world.torches.get_child(0)
		world.player.global_position = tt.global_position + Vector3(1.5, 0.5, 0)
		await wait(0.8)
		s.torch_time = 0.0
		world.take_torch(tt)
		t0 = Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 5000 and (s.torch_time <= 0.0 or world.torches.get_child_count() > 0):
			await wait(0.05)
		check(s.torch_time > 0.0 and world.torches.get_child_count() == 0, "pulling out the host's torch: the host says yes and I carry it")
	s.tools["knife"] = true
	# 2.19: 닳은 돌칼은 닳은 그대로 바닥에 놓인다
	s.wear["knife"] = 12
	check(world.drop_from_bag("knife", 1) == 1 and not s.has_tool("knife") and not s.wear.has("knife"), "dropping a tool from the bag")
	await wait(1.0)
	await say(world, "횃불 확인")
	# 2.19: 방장이 떨군 닳은 도끼(쓰러질 때처럼)는 남은 시간과 닳음이 같게 오고, 주우면 닳음을 이어받는다
	t0 = Time.get_ticks_msec()
	var ax: Node = null
	while Time.get_ticks_msec() - t0 < 15000 and ax == null:
		for pk in world.pickups.get_children():
			if pk.id == "axe" and pk.uid > 0 and not pk.taken:
				ax = pk
		await wait(0.1)
	check(ax != null and ax.wear == 7 and ax.lifetime > 3000.0, "the host's worn axe arrives with its wear and its long lifetime (2.19)")
	if ax != null:
		world.player.global_position = ax.global_position + Vector3(1.0, 0.3, 0)
		ax.age = 1.0
		s.tools["axe"] = false
		world.collect_pickup(ax)
		t0 = Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 6000 and not s.has_tool("axe"):
			await wait(0.05)
		check(s.has_tool("axe") and int(s.wear.get("axe", -1)) == 7, "picking it up carries on its wear (2.19)")
	await say(world, "도끼 주움")
