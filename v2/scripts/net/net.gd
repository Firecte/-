class_name Net
extends Node
## LAN 협동 (ENet). 한 사람이 숲을 열고(호스트), 같은 공유기의 동료가 주소로 들어온다.
##
## 함께 나누는 것: 숲의 시드, 벤 나무와 꺾은 가지, 캔 채집물, 떨어진 물건(호스트가 만들고 번호를 붙인다),
##   모닥불, 봉화대, 고친 탈것과 운전 중인 탈것의 위치, 시간(호스트 기준), 동료의 모습.
## 각자 가지는 것: 등불 불씨, 생명·체온, 가방과 도구, 짐승·새·서리귀(각자 화면에 따로 산다).
## 들어온 동료의 진행은 호스트의 저장 파일에 남지 않는다(동료는 숲을 나가면 다시 처음부터).
##
## 흐름: join(ip) → hello → welcome(시드) → 같은 시드로 숲을 다시 만든다 → ready → snapshot(숲 상태) → 놀이.
## 모든 사건은 호스트를 거친다. 참가자가 보낸 사건은 호스트가 적용하고 다른 참가자에게 다시 보낸다.

const PORT := 31431
const MAX_PEERS := 7
const VERSION := "2.14.0"
const POSE_RATE := 0.1
const CLOCK_RATE := 5.0
const FIRE_RATE := 10.0

## 장면을 다시 불러도 남는 값
static var host_next := false
static var test_port := 0

var world: Node
var role := ""   # "", "host", "client"
var ready_peers: Array[int] = []
var mates := {}  # peer id → 아바타 노드
var names := {}  # peer id → 이름
var pose_timer := 0.0
var clock_timer := 0.0
var fire_timer := 0.0
var joining_ip := ""
var status := ""


func _ready() -> void:
	var mp := multiplayer
	mp.peer_connected.connect(_on_peer_connected)
	mp.peer_disconnected.connect(_on_peer_disconnected)
	mp.connected_to_server.connect(_on_connected)
	mp.connection_failed.connect(_on_failed)
	mp.server_disconnected.connect(_on_server_gone)
	# 장면을 다시 불렀어도(참가 중) 연결은 살아 있다.
	if mp.multiplayer_peer != null and not (mp.multiplayer_peer is OfflineMultiplayerPeer):
		role = "host" if mp.is_server() else "client"


func port() -> int:
	return test_port if test_port != 0 else PORT


func is_client() -> bool:
	return role == "client"


func is_host() -> bool:
	return role == "host"


func is_online() -> bool:
	return role != ""


func mate_count() -> int:
	return mates.size()


func shutdown() -> void:
	if multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	role = ""
	ready_peers.clear()
	for id in mates:
		if is_instance_valid(mates[id]):
			mates[id].queue_free()
	mates.clear()


## 이 PC의 LAN 주소(동료에게 알려 줄 것)
func local_addresses() -> PackedStringArray:
	var out := PackedStringArray()
	for a in IP.get_local_addresses():
		if a.begins_with("192.168.") or a.begins_with("10.") or (a.begins_with("172.") and a.split(".").size() == 4 and int(a.split(".")[1]) >= 16 and int(a.split(".")[1]) <= 31):
			out.append(a)
	if out.is_empty():
		out.append("127.0.0.1")
	return out


# ── 호스트 ───────────────────────────────────────────

## 타이틀의 '내 숲 열기': 저장된 숲(없으면 새 숲)을 열고 바로 호스트가 된다.
func host_from_title() -> void:
	if SaveGame.exists() and SaveGame.peek_seed() == world.world_seed:
		world.continue_game(true)
		start_host()
		return
	host_next = true
	if SaveGame.exists():
		world.continue_game(true)
	else:
		world.new_game()


## 지금 숲을 LAN에 연다.
func start_host() -> bool:
	if is_online():
		return is_host()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port(), MAX_PEERS)
	if err != OK:
		status = "숲을 열 수 없습니다 (포트 %d 사용 중?)" % port()
		world.state.note(status)
		return false
	multiplayer.multiplayer_peer = peer
	role = "host"
	status = "LAN에 열림 · 주소 " + ", ".join(local_addresses())
	world.state.note("숲을 LAN에 열었습니다 · 동료는 %s 로 들어와요" % local_addresses()[0])
	return true


func _on_peer_connected(id: int) -> void:
	if is_client() and id != 1:
		return


func _on_peer_disconnected(id: int) -> void:
	ready_peers.erase(id)
	if mates.has(id):
		var who: String = names.get(id, "동료")
		if is_instance_valid(mates[id]):
			mates[id].queue_free()
		mates.erase(id)
		world.state.note("%s님이 숲을 떠났습니다" % who)
	for v in world.vehicles.get_children():
		if v.driver != null and v.driver.get_meta("peer", -1) == id:
			v.set_driver(null)
	if is_host():
		for p in ready_peers:
			_left.rpc_id(p, id)


@rpc("authority", "call_remote", "reliable")
func _left(id: int) -> void:
	_on_peer_disconnected(id)


@rpc("any_peer", "call_remote", "reliable")
func hello(data: Dictionary) -> void:
	if not is_host():
		return
	var id := multiplayer.get_remote_sender_id()
	if str(data.get("version", "")) != VERSION:
		_refuse.rpc_id(id, "버전이 다릅니다 (호스트 %s, 내 게임 %s)" % [VERSION, str(data.get("version", "?"))])
		return
	names[id] = "동료 %d" % (names.size() + 1)
	welcome.rpc_id(id, {"seed": world.world_seed, "name": names[id]})


@rpc("authority", "call_remote", "reliable")
func _refuse(reason: String) -> void:
	status = reason
	world.menu.lan_message(reason)
	shutdown()


@rpc("any_peer", "call_remote", "reliable")
func ready_to_play() -> void:
	if not is_host():
		return
	var id := multiplayer.get_remote_sender_id()
	if not ready_peers.has(id):
		ready_peers.append(id)
	snapshot.rpc_id(id, _world_snapshot())
	world.state.note("%s님이 숲에 들어왔습니다" % names.get(id, "동료"))
	world.sound.play("objective", -6.0)


## 개인 상태(불씨·가방·위치·안내)를 뺀 숲의 상태
func _world_snapshot() -> Dictionary:
	var d: Dictionary = SaveGame.snapshot(world)
	d.erase("state")
	d.erase("player")
	d.erase("tutorial")
	d.erase("fog")
	d.erase("gun_loaded")
	d["clock"] = world.state.clock
	d["beacons_lit"] = world.state.beacons_lit
	d["names"] = names.duplicate()
	d["host_pos"] = [world.player.global_position.x, world.player.global_position.z]
	var ps := []
	for p in world.pickups.get_children():
		if p.taken or p.uid <= 0:
			continue
		ps.append({"u": p.uid, "id": p.id, "n": p.amount, "x": p.global_position.x, "y": p.global_position.y, "z": p.global_position.z})
	d["pickups"] = ps
	return d


# ── 참가자 ───────────────────────────────────────────

func join(ip: String) -> void:
	if ip == "":
		world.menu.lan_message("호스트의 주소를 적어 주세요 (예: 192.168.0.12)")
		return
	shutdown()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip, port())
	if err != OK:
		world.menu.lan_message("연결을 시작할 수 없습니다")
		return
	multiplayer.multiplayer_peer = peer
	role = "client"
	joining_ip = ip
	world.menu.lan_message("%s 에 연결하는 중…" % ip)


func _on_connected() -> void:
	hello.rpc_id(1, {"version": VERSION})


func _on_failed() -> void:
	world.menu.lan_message("연결하지 못했습니다. 주소와 같은 공유기인지 확인하세요")
	shutdown()


func _on_server_gone() -> void:
	shutdown()
	if world.built and world.playing:
		world.state.note("호스트와 연결이 끊겼습니다")
		world.to_title()
	else:
		world.menu.lan_message("호스트와 연결이 끊겼습니다")


@rpc("authority", "call_remote", "reliable")
func welcome(data: Dictionary) -> void:
	world.menu.lan_message("숲을 받는 중…")
	World.next_mode = "join"
	World.join_data = {"seed": int(data.get("seed", 1)), "name": str(data.get("name", ""))}
	# 시드가 같으면 그대로, 다르면 같은 숲을 새로 만든다(연결은 장면을 다시 불러도 이어진다).
	get_tree().call_deferred("reload_current_scene")


## 같은 시드의 숲을 다 만든 뒤(world.gd가 부른다)
func finish_join(_data: Dictionary) -> void:
	world.menu.hide_all()
	world.loading.visible = true
	ready_to_play.rpc_id(1)


@rpc("authority", "call_remote", "reliable")
func snapshot(d: Dictionary) -> void:
	world.state = SurvivalState.new()
	world.tutorial.reset()
	world.tutorial.done = true
	SaveGame.apply_world(world, d)
	for p in world.pickups.get_children():
		p.free()
	for pd in d.get("pickups", []):
		spawn_remote_pickup(pd)
	world.state.clock = float(d.get("clock", world.state.clock))
	world.state.beacons_lit = clampi(int(d.get("beacons_lit", 0)), 0, SurvivalState.BEACON_COUNT)
	names = {}
	var hp: Array = d.get("host_pos", [0.0, 3.0])
	var at := Vector3(float(hp[0]) + 2.0, 0, float(hp[1]) + 2.0)
	world.loading.visible = false
	world.start_game(false)
	world.player.global_position = Vector3(at.x, world.terrain.height_at(at.x, at.z) + 0.5, at.z)
	world.state.note("동료의 숲에 들어왔습니다 · 불씨와 가방은 각자 따로예요")


# ── 사건 주고받기 ────────────────────────────────────

## 내가 한 일을 다른 사람에게 알린다.
func event(kind: String, data: Dictionary) -> void:
	if is_host():
		for p in ready_peers:
			ev.rpc_id(p, kind, data)
	elif is_client():
		ev.rpc_id(1, kind, data)


@rpc("any_peer", "call_remote", "reliable")
func ev(kind: String, data: Dictionary) -> void:
	var from := multiplayer.get_remote_sender_id()
	if is_host():
		if not ready_peers.has(from):
			return
		# 다른 참가자에게 다시 보낸다
		for p in ready_peers:
			if p != from:
				ev.rpc_id(p, kind, data)
	_apply(kind, data, from)


func _apply(kind: String, d: Dictionary, from: int) -> void:
	var forest: Node = world.forest
	match kind:
		"chop":
			var i := int(d.get("i", -1))
			if i >= 0 and i < forest.tree_count():
				forest.chop(i, _v3(d.get("from", [0, 0, 0])))
		"snap":
			var i2 := int(d.get("i", -1))
			if i2 >= 0 and i2 < forest.tree_count():
				var k2 := int(d.get("k", -1))
				if forest.has_twig(i2, k2):
					forest.snap_twig(i2, k2, false)
				else:
					forest.snap(i2, false)
		"split":
			var i3 := int(d.get("i", -1))
			if forest.cutting.has(i3) and is_instance_valid(forest.cutting[i3]):
				forest.cutting[i3].split_hit(false)
		"take":
			world.scatter.take(int(d.get("gid", -1)))
		"drops":
			if is_host():
				var items := {}
				var raw: Dictionary = d.get("items", {})
				for id in raw:
					if Items.DATA.has(str(id)):
						items[str(id)] = clampi(int(raw[id]), 0, 20)
				world.spawn_drops(_v3(d.get("at", [0, 0, 0])), items, clampf(float(d.get("spread", 1.0)), 0.0, 3.0))
		"pickup_add":
			spawn_remote_pickup(d)
		"pickup_take":
			var u := int(d.get("u", 0))
			for p in world.pickups.get_children():
				if p.uid == u and not p.taken:
					p.taken = true
					p.queue_free()
		"fire_add":
			var at := _v3(d.get("at", [0, 0, 0]))
			world.add_campfire(at, float(d.get("fuel", -1.0)))
		"fire_feed":
			var f := _fire_at(_v3(d.get("at", [0, 0, 0])))
			if f != null:
				f.state.feed(float(d.get("amount", 0.0)))
		"fire_relight":
			var f2 := _fire_at(_v3(d.get("at", [0, 0, 0])))
			if f2 != null:
				f2.state.relight()
		"beacon":
			var bi := int(d.get("index", -1))
			if bi >= 0 and bi < world.beacons.get_child_count():
				var b: Node = world.beacons.get_child(bi)
				if not b.lit:
					b.ignite()
					world.state.beacons_lit = mini(SurvivalState.BEACON_COUNT, world.state.beacons_lit + 1)
					world.state.note("동료가 %s에 불을 붙였습니다!" % Landmarks.BEACON_NAMES[bi])
		"repair":
			var v := _vehicle(str(d.get("kind", "")))
			if v != null and not v.repaired:
				v.repaired = true
				v._refresh_look()
		"drive":
			var v2 := _vehicle(str(d.get("kind", "")))
			if v2 != null:
				if bool(d.get("on", false)):
					v2.set_driver(_avatar(from))
				elif v2.driver != null and v2.driver.get_meta("peer", -1) == from:
					v2.set_driver(null)
		"clock":
			if is_client():
				var c := float(d.get("clock", world.state.clock))
				if absf(c - world.state.clock) > 2.0:
					world.state.clock = c
		"fires":
			if is_client():
				for fd in d.get("list", []):
					var f3 := _fire_at(Vector3(float(fd[0]), 0, float(fd[1])))
					if f3 != null:
						f3.state.fuel = clampf(float(fd[2]), 0.0, CampfireState.FUEL_MAX)


func spawn_remote_pickup(d: Dictionary) -> void:
	var id := str(d.get("id", ""))
	if not Items.DATA.has(id):
		return
	var at := Vector3(float(d.get("x", 0)), float(d.get("y", 0)), float(d.get("z", 0)))
	var vel := Vector3(float(d.get("vx", 0)), float(d.get("vy", 0)), float(d.get("vz", 0)))
	var p: Node3D = world.spawn_pickup(id, clampi(int(d.get("n", 1)), 1, 99), at, vel, false)
	p.uid = int(d.get("u", 0))


func _fire_at(p: Vector3) -> Node:
	var best: Node = null
	var bd := 1.5
	for f in world.fires.get_children():
		var d: float = Vector2(f.global_position.x - p.x, f.global_position.z - p.z).length()
		if d < bd:
			bd = d
			best = f
	return best


func _vehicle(kind: String) -> Node:
	for v in world.vehicles.get_children():
		if v.kind == kind:
			return v
	return null


func _v3(a: Variant) -> Vector3:
	if a is Array and (a as Array).size() >= 3:
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return Vector3.ZERO


static func v3a(v: Vector3) -> Array:
	return [snappedf(v.x, 0.01), snappedf(v.y, 0.01), snappedf(v.z, 0.01)]


# ── world.gd가 부르는 곳 ─────────────────────────────

func on_pickup_spawned(p: Node) -> void:
	if not is_host():
		return
	var v: Vector3 = p.vel
	var d := {"u": p.uid, "id": p.id, "n": p.amount, "x": p.global_position.x, "y": p.global_position.y, "z": p.global_position.z,
		"vx": v.x, "vy": v.y, "vz": v.z}
	for peer in ready_peers:
		ev.rpc_id(peer, "pickup_add", d)


func on_pickup_taken(p: Node) -> void:
	if p.uid > 0:
		event("pickup_take", {"u": p.uid})


# ── 매 프레임: 내 모습, 운전 중인 탈것, 시간 ────────

func _process(delta: float) -> void:
	if not is_online() or world == null or not world.built:
		return
	_update_mates(delta)
	if not world.playing:
		return
	pose_timer -= delta
	if pose_timer <= 0.0:
		pose_timer = POSE_RATE
		var pl: Node = world.player
		var d := {"x": pl.global_position.x, "y": pl.global_position.y, "z": pl.global_position.z,
			"yaw": pl.rotation.y, "pitch": pl.camera.rotation.x, "held": pl.held, "ember": world.state.ember,
			"dead": world.state.dead, "ch": world.state.character}
		if pl.vehicle != null:
			var v: Node3D = pl.vehicle
			d["veh"] = v.kind
			d["vx"] = v.global_position.x
			d["vy"] = v.global_position.y
			d["vz"] = v.global_position.z
			d["vb"] = [v.rotation.x, v.rotation.y, v.rotation.z]
		if is_host():
			for p in ready_peers:
				pose.rpc_id(p, 1, d)
		else:
			pose.rpc_id(1, 0, d)
	if is_host():
		clock_timer -= delta
		if clock_timer <= 0.0:
			clock_timer = CLOCK_RATE
			event("clock", {"clock": world.state.clock})
		fire_timer -= delta
		if fire_timer <= 0.0:
			fire_timer = FIRE_RATE
			var list := []
			for f in world.fires.get_children():
				list.append([snappedf(f.global_position.x, 0.01), snappedf(f.global_position.z, 0.01), snappedf(f.state.fuel, 0.1)])
			event("fires", {"list": list})


## 동료의 모습. id 0은 보낸 사람 자신(호스트가 받아 번호를 붙인다).
@rpc("any_peer", "call_remote", "unreliable_ordered")
func pose(id: int, d: Dictionary) -> void:
	var from := multiplayer.get_remote_sender_id()
	if is_host():
		if not ready_peers.has(from):
			return
		id = from
		for p in ready_peers:
			if p != from:
				pose.rpc_id(p, id, d)
	elif from != 1:
		return
	if id == multiplayer.get_unique_id():
		return
	var a := _avatar(id)
	a.target = Vector3(float(d.get("x", 0)), float(d.get("y", 0)), float(d.get("z", 0)))
	a.target_yaw = float(d.get("yaw", 0))
	a.held = str(d.get("held", "hand"))
	a.ember = float(d.get("ember", 50))
	a.dead = bool(d.get("dead", false))
	a.riding = d.has("veh")
	a.set_character(str(d.get("ch", "dodam")))
	if d.has("veh"):
		var v := _vehicle(str(d["veh"]))
		if v != null:
			var b: Array = d.get("vb", [0, 0, 0])
			v.remote_target = Vector3(float(d["vx"]), float(d["vy"]), float(d["vz"]))
			v.remote_rot = Vector3(float(b[0]), float(b[1]), float(b[2]))
			if v.driver == null:
				v.set_driver(a)


func _avatar(id: int) -> Node3D:
	if mates.has(id) and is_instance_valid(mates[id]):
		return mates[id]
	var a := Node3D.new()
	a.set_script(load("res://scripts/net/mate.gd"))
	a.set_meta("peer", id)
	a.mate_name = names.get(id, "동료" if id != 1 else "호스트")
	world.add_child(a)
	mates[id] = a
	return a


func _update_mates(_delta: float) -> void:
	pass


## 나침반·지도에 보여 줄 동료 위치
func mate_positions() -> Array:
	var out := []
	for id in mates:
		var a: Node3D = mates[id]
		if is_instance_valid(a):
			out.append(a.global_position)
	return out
