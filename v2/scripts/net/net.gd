class_name Net
extends Node
## 협동 (ENet). 한 사람이 숲을 열고(호스트), 동료가 들어온다.
## - LAN: 같은 공유기의 동료가 호스트 PC 주소로 들어온다.
## - 2.15 온라인 방: 인터넷 너머 동료가 방 코드로 들어온다(OnlineRoom이 방 코드로 서로 찾고 공유기 구멍을 뚫어
##   ENet 직접 연결을 연다). 연결된 뒤의 흐름과 사건은 LAN과 똑같다.
##
## 함께 나누는 것: 숲의 시드, 벤 나무와 꺾은 가지, 캔 채집물, 떨어진 물건(호스트가 만들고 번호를 붙인다),
##   모닥불, 봉화대, 고친 탈것과 운전 중인 탈것의 위치, 시간(호스트 기준), 동료의 모습.
## 각자 가지는 것: 등불 불씨, 생명·체온, 가방과 도구, 짐승·새·서리귀(각자 화면에 따로 산다).
## 들어온 동료의 진행은 호스트의 저장 파일에 남지 않는다(동료는 숲을 나가면 다시 처음부터).
##
## 흐름: join(ip) → hello(닉네임) → welcome(시드) → 같은 시드로 숲을 다시 만든다 → ready → snapshot(숲 상태) → 놀이.
## 2.16: 저마다 정한 닉네임(Settings.nickname)을 방장이 겹치지 않게 다듬어 모두에게 돌린다(roster).
##   동료 머리 위, 채팅(chat_msg, 방장이 보낸 사람 이름을 붙여 다시 보낸다), 들어옴·나감 알림에 나온다.
## 모든 사건은 호스트를 거친다. 참가자가 보낸 사건은 호스트가 적용하고 다른 참가자에게 다시 보낸다.

const PORT := 31431
const MAX_PEERS := 7
const MAX_PLAYERS := MAX_PEERS + 1   # 방장 포함 최대 8명
const VERSION := "2.18.0"
const POSE_RATE := 0.1
const CLOCK_RATE := 5.0
const FIRE_RATE := 10.0

## 장면을 다시 불러도 남는 값
static var host_next := false
static var host_next_online := false
static var test_port := 0
## 2.15 온라인 방(트리 뿌리에 붙어 장면을 다시 불러도 산다)
static var _room: OnlineRoom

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
var transport := ""   # "lan", "online"
var chat_times := {}   # peer id → 최근 채팅 시각들(방장이 도배를 막는다)
## 2.17 방장 확인: 참가자가 보낸 요청 번호 → 답을 받으면 부를 함수
var req_seq := 0
var pending := {}

## 2.17: 방장만 보내는 사건. 참가자가 보내면 방장은 버리고 다시 보내지도 않는다.
const HOST_ONLY := ["clock", "fires", "pickup_add", "pickup_take", "build", "house", "plot", "reply", "pvp", "hurt",
	"struck", "animal_dead", "furnish", "chest", "nibble", "torch_take"]
## 2.17 짐승 동기화: 방장이 참가자 곁 짐승 상태를 보내는 간격(초)과 거리, 한 번에 보낼 수
const ANIMAL := preload("res://scripts/actors/animal.gd")
const HERD_RATE := 0.1
const HERD_RANGE := 230.0
const HERD_MAX := 90
## 2.18: 한 묶음에 담는 짐승 수와 한 마리 크기(바이트). 60×13 = 780바이트로 한 꾸러미(MTU) 안에 든다.
const HERD_PACK := 60
const HERD_BYTES := 13
var herd_timer := 0.0
var _animal_index := {}
var _animal_index_n := -1

## 2.17 사람마다 다른 색(이름표·나침반·미니맵·전체 지도에 같이 쓴다). 방장이 들어온 차례대로 칸을 준다.
const COLORS := [Color("ffa94d"), Color("5cc8ff"), Color("9be15d"), Color("ff70b0"), Color("b18cff"), Color("ffe45c"), Color("ff5f57"), Color("c8f4ff")]
var slots := {}   # peer id → 색 칸

## 2.17 서로 공격: 방장의 설정(모두에게 간다), 방장이 재는 보호 끝 시각과 지난번에 맞힌 시각(ms)
var pvp := true
var protect_until := {}
var hit_times := {}
## 내 보호가 끝나는 시각(ms, 내 화면에 보여 준다)
var my_protect_until := 0
## 마지막으로 맞은 일 {"by", "d", "w"} (화면·검사용)
var last_hurt := {}


## 2.17 음성 대화(voice.gd)
var voice: Node
var _voice_counts := {}   # peer → [초, 그 초에 받은 묶음 수]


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
		transport = "online" if has_room() and _room.is_active() else "lan"
	if has_room():
		_connect_room()
	# 온라인 방장은 코드가 나오기 전(공인 주소 확인 중)에도 방장이다.
	if role == "" and has_room() and _room.mode == "host":
		role = "host"
		transport = "online"
	voice = Node.new()
	voice.name = "Voice"
	voice.set_script(load("res://scripts/net/voice.gd"))
	voice.net = self
	add_child(voice)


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
	if has_room():
		_room.close()
	transport = ""
	protect_until.clear()
	hit_times.clear()
	pending.clear()
	if multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	role = ""
	ready_peers.clear()
	names.clear()
	chat_times.clear()
	for id in mates:
		if is_instance_valid(mates[id]):
			mates[id].queue_free()
	mates.clear()


## 공유기 안 주소(192.168.x, 10.x, 172.16~31.x)와 Radmin VPN 주소(26.x)
static func is_private_v4(a: String) -> bool:
	var parts := a.split(".")
	if parts.size() != 4 or not a.is_valid_ip_address():
		return false
	if a.begins_with("192.168.") or a.begins_with("10.") or a.begins_with("26."):
		return true
	return a.begins_with("172.") and int(parts[1]) >= 16 and int(parts[1]) <= 31


## 이 PC의 LAN 주소(동료에게 알려 줄 것). 2.15: Radmin VPN 주소(26.x)도 보여 준다.
func local_addresses() -> PackedStringArray:
	var out := PackedStringArray()
	for a in IP.get_local_addresses():
		if is_private_v4(a):
			out.append(a)
	if out.is_empty():
		out.append("127.0.0.1")
	return out


# ── 호스트 ───────────────────────────────────────────

## 타이틀의 '내 숲 열기': 저장된 숲(없으면 새 숲)을 열고 바로 호스트가 된다. online이면 온라인 방으로 연다.
func host_from_title(online: bool = false) -> void:
	if SaveGame.exists() and SaveGame.peek_seed() == world.world_seed:
		world.continue_game(true)
		if online:
			start_host_online()
		else:
			start_host()
		return
	host_next = true
	host_next_online = online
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
	transport = "lan"
	names = {1: my_name()}
	pvp = Settings.pvp
	status = "LAN에 열림 · 주소 " + ", ".join(local_addresses())
	world.state.note("숲을 LAN에 열었습니다 · 동료는 %s 로 들어와요" % local_addresses()[0])
	return true


# ── 2.15 온라인 방 ──────────────────────────────────

static func has_room() -> bool:
	return _room != null and is_instance_valid(_room)


func room() -> OnlineRoom:
	if not has_room():
		_room = OnlineRoom.new()
		_room.name = "OnlineRoom"
		get_tree().root.add_child(_room)
	_connect_room()
	return _room


func _connect_room() -> void:
	if not _room.opened.is_connected(_on_room_opened):
		_room.opened.connect(_on_room_opened)
		_room.failed.connect(_on_room_failed)
		_room.connecting.connect(_on_room_connecting)


func is_online_room() -> bool:
	return transport == "online"


## 방장이 보여 줄 방 코드(아직 여는 중이면 "")
func room_code() -> String:
	if has_room() and _room.mode == "host" and _room.phase == "open":
		return _room.display_code()
	return ""


## 지금 숲을 온라인 방으로 연다(방 코드가 나오면 알려 준다).
func start_host_online() -> bool:
	if is_online():
		return is_host()
	role = "host"
	transport = "online"
	names = {1: my_name()}
	pvp = Settings.pvp
	status = "온라인 방을 여는 중…"
	if world.playing:
		world.state.note(status)
	room().host(VERSION, MAX_PLAYERS, port())
	return true


## 방 코드로 들어간다(타이틀의 함께하기 화면).
func join_online(code_text: String) -> void:
	var c := RoomCode.parse(code_text)
	if c == "":
		world.menu.lan_message("방 코드를 확인해 주세요. 8글자예요 (예: HK4M-7TRW)")
		return
	shutdown()
	role = "client"
	transport = "online"
	world.menu.lan_message("방 %s 찾는 중…" % RoomCode.display(c))
	room().join(c, VERSION)


func _on_room_opened(code: String) -> void:
	status = "온라인 방 " + code
	DisplayServer.clipboard_set(code)
	var text := "온라인 방이 열렸어요 · 방 코드 %s (복사됨) · 친구는 '함께하기'에서 이 코드로 들어와요" % code
	if world.playing:
		world.state.note(text)
	world.menu.lan_message(text)
	world.menu.refresh_net()


func _on_room_failed(error: String, detail: String) -> void:
	var text := online_error(error, detail)
	var was_host := is_host()
	shutdown()
	status = text
	if was_host and world.playing:
		world.state.note(text)
	world.menu.lan_message(text)
	world.menu.refresh_net()


func _on_room_connecting(address: String) -> void:
	world.menu.lan_message("방을 찾았어요. 직접 연결하는 중… (%s)" % address)


static func online_error(error: String, detail: String) -> String:
	match error:
		"bad_code":
			return "방 코드를 확인해 주세요. 8글자예요 (예: HK4M-7TRW)"
		"port":
			return "이 PC에서 온라인 방에 쓸 포트를 열지 못했어요"
		"no_relay":
			return "온라인 중계에 연결하지 못했어요. 인터넷 연결을 확인하거나 잠시 뒤 다시 해 보세요"
		"no_room":
			return "그 코드의 방을 찾지 못했어요. 코드가 맞는지, 방장이 방을 열어 두었는지 확인하세요"
		"rejected":
			if detail == "full":
				return "방이 가득 찼어요 (최대 %d명)" % MAX_PLAYERS
			if detail == "version":
				return "게임 버전이 달라요. 모두 %s로 맞춰 주세요" % VERSION
			return "방장이 들어오기를 거절했어요"
		"direct":
			return "방은 찾았지만 직접 연결을 열지 못했어요. 회사·학교 망이나 휴대폰 핫스팟에서는 막힐 수 있어요. Radmin VPN을 켜고 LAN으로 들어와 보세요"
	return "온라인 연결에 실패했어요 (%s)" % error


func _on_peer_connected(id: int) -> void:
	if is_client() and id != 1:
		return


func _on_peer_disconnected(id: int) -> void:
	ready_peers.erase(id)
	chat_times.erase(id)
	if mates.has(id):
		var who: String = names.get(id, "동료")
		if is_instance_valid(mates[id]):
			mates[id].queue_free()
		mates.erase(id)
		world.state.note("%s님이 숲을 떠났습니다" % who)
		_chat_system("%s님이 숲을 떠났습니다" % who)
	names.erase(id)
	slots.erase(id)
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
	if not names.has(1):
		names[1] = my_name()
	var want := Nickname.clean(str(data.get("name", "")))
	if want == "":
		want = "동료 %d" % names.size()
	names[id] = Nickname.unique(want, names.values())
	slots[1] = 0
	if not slots.has(id):
		var used: Array = slots.values()
		for k in COLORS.size():
			if not k in used:
				slots[id] = k
				break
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
	protect_until[id] = Time.get_ticks_msec() + int(Pvp.PROTECT * 1000.0)
	snapshot.rpc_id(id, _world_snapshot())
	world.state.note("%s님이 숲에 들어왔습니다" % names.get(id, "동료"))
	_chat_system("%s님이 숲에 들어왔습니다" % names.get(id, "동료"))
	world.sound.play("objective", -6.0)
	_send_roster()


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
	d["slots"] = slots.duplicate()
	d["pvp"] = pvp
	d["animals"] = _animal_list()
	d["host_pos"] = [world.player.global_position.x, world.player.global_position.z]
	var ps := []
	for p in world.pickups.get_children():
		if p.taken or p.uid <= 0:
			continue
		ps.append({"u": p.uid, "id": p.id, "n": p.amount, "x": p.global_position.x, "y": p.global_position.y, "z": p.global_position.z,
			"l": snappedf(p.life_left(), 1.0), "w": p.wear})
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
	transport = "lan"
	joining_ip = ip
	world.menu.lan_message("%s 에 연결하는 중…" % ip)


func _on_connected() -> void:
	hello.rpc_id(1, {"version": VERSION, "name": Settings.nickname})


func _on_failed() -> void:
	# 온라인: 이 주소로 안 되면 방장의 다음 주소(같은 집이면 공유기 안 주소)를 시도한다.
	if transport == "online" and has_room() and _room.retry_next():
		return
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
	_take_slots(d.get("slots", {}))
	_take_names(d.get("names", {}))
	pvp = bool(d.get("pvp", true))
	_take_animals(d.get("animals", []))
	my_protect_until = Time.get_ticks_msec() + int(Pvp.PROTECT * 1000.0)
	var hp: Array = d.get("host_pos", [0.0, 3.0])
	var at := Vector3(float(hp[0]) + 2.0, 0, float(hp[1]) + 2.0)
	world.loading.fade_out()
	world.start_game(false)
	world.player.global_position = Vector3(at.x, world.terrain.height_at(at.x, at.z) + 0.5, at.z)
	world.state.note("동료의 숲에 들어왔습니다 · 불씨와 가방은 각자 따로예요")
	_chat_system("%s 들어왔어요 · %s 채팅" % [Korean.josa(my_name(), "으로"), Korean.josa(Controls.key_label("chat"), "으로")])
	_chat_system(pvp_line())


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
		if not ready_peers.has(from) or kind in HOST_ONLY:
			return
		# 2.17: 줍기·거두기·심기·짓기·때리기는 방장이 먼저 확인하고 답한다(둘이 같이 받는 일을 막는다)
		if kind.ends_with("_req"):
			_answer(kind, data, from)
			return
		# 다른 참가자에게 다시 보낸다(2.17: 보낸 사람 번호 _by를 방장이 붙인다)
		data["_by"] = from
		for p in ready_peers:
			if p != from:
				ev.rpc_id(p, kind, data)
	elif from != 1:
		return
	_apply(kind, data, from)


# ── 2.17 방장 확인 ───────────────────────────────────

## 참가자: 방장에게 물어보고, 답이 오면 done(ok, 답)을 부른다.
func request(kind: String, data: Dictionary, done: Callable) -> void:
	if not is_client():
		return
	req_seq += 1
	data["r"] = req_seq
	pending[req_seq] = done
	ev.rpc_id(1, kind, data)


func _reply(to: int, r: int, ok: bool, extra: Dictionary = {}) -> void:
	var d := {"r": r, "ok": ok}
	d.merge(extra, true)
	ev.rpc_id(to, "reply", d)


## 방장이 다른 사람(to를 뺀 모두)에게 알린다
func tell_others(kind: String, data: Dictionary, except: int) -> void:
	for p in ready_peers:
		if p != except:
			ev.rpc_id(p, kind, data)


## 참가자 to가 at 가까이에 있나(포즈가 늦게 오는 것을 감안해 넉넉히)
func _near_peer(to: int, at: Vector3, within: float) -> bool:
	if not mates.has(to) or not is_instance_valid(mates[to]):
		return true
	var a: Node3D = mates[to]
	var p: Vector3 = a.target if "target" in a else a.global_position
	return Vector2(p.x - at.x, p.z - at.z).length() < within


## 방장: 참가자의 요청에 답한다.
func _answer(kind: String, d: Dictionary, from: int) -> void:
	var r := int(d.get("r", 0))
	match kind:
		"torch_req":
			# 2.18 꽂아 둔 횃불 뽑기: 먼저 뽑은 사람만
			var at_t := _v3(d.get("at", [0, 0, 0]))
			var st: Node = world.torch_at(at_t)
			if st != null and st.lit() and _near_peer(from, at_t, 10.0):
				var left: float = st.time_left
				st.queue_free()
				tell_others("torch_take", {"at": [at_t.x, at_t.y, at_t.z]}, -1)
				_reply(from, r, true, {"left": left})
			else:
				_reply(from, r, false, {"msg": "동료가 먼저 뽑았어요"})
		"pickup_req":
			var u := int(d.get("u", 0))
			for p in world.pickups.get_children():
				if p.uid == u and u > 0 and not p.taken:
					if not _near_peer(from, p.global_position, 14.0):
						break
					p.taken = true
					var got := {str(p.id): int(p.amount)}
					p.queue_free()
					tell_others("pickup_take", {"u": u}, -1)
					# 2.19: 도구의 닳음도 함께 건넨다
					_reply(from, r, true, {"got": got, "w": p.wear})
					return
			_reply(from, r, false, {"msg": "동료가 먼저 주웠어요"})
		"harvest_req":
			var at := _v3(d.get("at", [0, 0, 0]))
			var pl: Node = world.builds.near(at, "plot", 0.6)
			if pl != null and pl.ripe() and pl.crop == str(d.get("crop", "")) and _near_peer(from, at, 12.0):
				var got2: Dictionary = pl.harvest_yield()
				pl.clear(true)
				_reply(from, r, true, {"got": got2, "crop": str(d.get("crop", ""))})
			else:
				_reply(from, r, false, {"msg": "동료가 먼저 거뒀어요"})
		"plant_req":
			var at2 := _v3(d.get("at", [0, 0, 0]))
			var crop := str(d.get("crop", ""))
			var pl2: Node = world.builds.near(at2, "plot", 0.6)
			if pl2 != null and pl2.crop == "" and Farming.CROPS.has(crop) and _near_peer(from, at2, 12.0):
				pl2.plant(crop, world.state.clock, true)
				_reply(from, r, true)
			else:
				_reply(from, r, false, {"msg": "동료가 먼저 심었어요"})
		"house_req":
			var at3 := _v3(d.get("at", [0, 0, 0]))
			var next := int(d.get("stage", 0))
			var h: Node = world.builds.near(at3, "house", 1.0)
			if h != null and h.stage == next - 1 and next <= Cabin.STAGES and _near_peer(from, at3, 16.0):
				world.builds.set_stage(h, next)
				var hp: Vector3 = h.global_position
				event("house", {"at": [hp.x, hp.y, hp.z], "stage": next})
				_reply(from, r, true, {"stage": next})
			else:
				_reply(from, r, false, {"msg": "동료가 먼저 올렸어요"})
		"rename_req":
			var want := Nickname.clean(str(d.get("name", "")))
			if want == "" or not names.has(from):
				_reply(from, r, false, {"msg": "쓸 수 없는 이름이에요"})
				return
			var final := _rename(from, want)
			_reply(from, r, true, {"name": final})
		"animal_hit_req":
			var ha: Node = animal_of(int(d.get("u", 0)))
			if ha == null or not ha.alive() or not _near_peer(from, ha.global_position, 140.0):
				_reply(from, r, false, {})
				return
			var killed: bool = ha.hit(clampi(int(d.get("d", 1)), 1, 8), _pos_of(from), false)
			_reply(from, r, true, {"killed": killed})
		"hit_req":
			var why_hit := host_hit(from, int(d.get("to", 0)), str(d.get("w", "")))
			_reply(from, r, why_hit == "", {"msg": why_hit})
		# 2.17 화덕·침대·울타리, 보관 상자
		"furnish_req":
			var fk := str(d.get("kind", ""))
			var fat := _v3(d.get("at", [0, 0, 0]))
			if not _near_peer(from, fat, 16.0):
				_reply(from, r, false, {"msg": "너무 멀어요"})
				return
			var why_f: String = world.builds.check_remote_furnish(fk, fat)
			_reply(from, r, why_f == "", {"msg": why_f})
		"chest_req":
			if not _near_peer(from, _v3(d.get("at", [0, 0, 0])), 12.0):
				_reply(from, r, false, {})
				return
			var res: Array = world.builds.answer_chest(d)
			_reply(from, r, bool(res[0]), res[1])
		"build_req":
			var kind2 := str(d.get("kind", ""))
			var at4 := _v3(d.get("at", [0, 0, 0]))
			var why: String = world.builds.check_remote_build(kind2, at4, float(d.get("yaw", 0.0)), from)
			if why == "" and not _near_peer(from, at4, 20.0):
				why = "너무 멀어요"
			if why != "":
				_reply(from, r, false, {"msg": why})
				return
			world.builds.place(kind2, at4, float(d.get("yaw", 0.0)))
			_reply(from, r, true, {"kind": kind2})
		_:
			_reply(from, r, false, {})


## 참가자: 방장의 답
func _on_reply(d: Dictionary) -> void:
	var r := int(d.get("r", 0))
	if not pending.has(r):
		return
	var done: Callable = pending[r]
	pending.erase(r)
	if done.is_valid():
		done.call(bool(d.get("ok", false)), d)


## 방장이 준 물건 목록을 믿을 만한 값으로 다듬는다
static func clean_items(raw: Variant, cap: int = 99) -> Dictionary:
	var out := {}
	if raw is Dictionary:
		for id in raw:
			# 2.18: 쓰러질 때 떨군 도구도 주고받는다(도구는 하나씩)
			if Items.storable(str(id)):
				var n := clampi(int(raw[id]), 0, 1 if Items.TOOLS.has(str(id)) else cap)
				if n > 0:
					out[str(id)] = n
	return out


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
		"bag_drop":
			# 2.18: 참가자가 가방 물건을 떨궜다(골라서, 또는 쓰러져서). 방장이 무더기로 놓아 모두에게 알린다.
			if is_host() and from != 0:
				var t: Array = d.get("toss", [0, 0, 0])
				var toss := Vector3(clampf(float(t[0]), -6, 6), clampf(float(t[1]), -2, 6), clampf(float(t[2]), -6, 6)) if t is Array and t.size() >= 3 else Vector3.ZERO
				var at_b := _v3(d.get("at", [0, 0, 0]))
				if mates.has(from) and is_instance_valid(mates[from]) and at_b.distance_to(mates[from].global_position) > 12.0:
					at_b = mates[from].global_position + Vector3(0, 0.8, 0)
				var wear: Dictionary = d.get("wear", {}) if d.get("wear", {}) is Dictionary else {}
				world.spawn_stacks(clean_items(d.get("items", {}), World.DROP_MAX), at_b, toss, bool(d.get("death", false)), wear)
		"drops":
			if is_host():
				var items := {}
				var raw: Dictionary = d.get("items", {})
				for id in raw:
					if Items.DATA.has(str(id)):
						items[str(id)] = clampi(int(raw[id]), 0, 20)
				world.spawn_drops(_v3(d.get("at", [0, 0, 0])), items, clampf(float(d.get("spread", 1.0)), 0.0, 3.0))
		"reply":
			if is_client() and from == 1:
				_on_reply(d)
		# 2.17 서로 공격
		"pvp":
			if is_client() and from == 1:
				pvp = bool(d.get("on", true))
				_chat_system(pvp_line())
				world.state.note(pvp_line())
		"hurt":
			if is_client() and from == 1:
				hurt_me(int(d.get("by", 0)), clampi(int(d.get("d", 0)), 0, 100), str(d.get("w", "hand")), _v3(d.get("at", [0, 0, 0])))
		# 2.17 짐승 동기화
		"struck":
			if is_client() and from == 1:
				world.player_struck(_v3(d.get("at", [0, 0, 0])), clampf(float(d.get("d", 0.0)), 0.0, 60.0), str(d.get("why", "")), clampf(float(d.get("k", 1.0)), 0.0, 1.5))
		"animal_dead":
			if is_client() and from == 1:
				var dead_a: Node = animal_of(int(d.get("u", 0)))
				if dead_a != null:
					dead_a.die_remote()
		"scare":
			if is_host():
				var at_s := _v3(d.get("at", [0, 0, 0]))
				var rad := clampf(float(d.get("r", 4.0)), 0.0, 80.0)
				for a in get_tree().get_nodes_in_group("animal"):
					if a.global_position.distance_to(at_s) < rad:
						a.scare(at_s)
		"respawned":
			if is_host():
				protect_until[from] = Time.get_ticks_msec() + int(Pvp.PROTECT * 1000.0)
		"downed":
			var victim := int(d.get("_by", from)) if from == 1 and d.has("_by") else from
			var by := int(d.get("by", 0))
			_chat_system("%s님이 %s님을 쓰러뜨렸습니다" % [_name_of(by), _name_of(victim)])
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
		# 2.16 짓기·문·밭
		"build":
			var at2 := _v3(d.get("at", [0, 0, 0]))
			var b: Node = world.builds
			if b.near(at2, "house", 0.5) == null and b.near(at2, "plot", 0.5) == null and b.near(at2, "chest", 0.5) == null:
				if str(d.get("kind", "")) == "house" and b.houses().size() < Building.MAX_HOUSES:
					b.add_house(at2, float(d.get("yaw", 0.0)), 1, false)
				elif str(d.get("kind", "")) == "plot" and b.plots().size() < Building.MAX_PLOTS:
					b.add_plot(at2, float(d.get("yaw", 0.0)), "", 0.0)
				elif str(d.get("kind", "")) == "chest" and b.chests().size() < Building.MAX_CHESTS:
					b.add_chest(at2, float(d.get("yaw", 0.0)), {})
		"furnish":
			var fk2 := str(d.get("kind", ""))
			world.builds.furnish(fk2, world.builds.attach_at(fk2, _v3(d.get("at", [0, 0, 0]))))
		"chest":
			var ch: Node = world.builds.near(_v3(d.get("at", [0, 0, 0])), "chest", 0.6)
			if ch != null:
				ch.set_items(d.get("items", {}))
				world.menu.refresh_chest()
		"nibble":
			world.builds.nibble_note(_v3(d.get("at", [0, 0, 0])), str(d.get("crop", "작물")), bool(d.get("gone", false)), "crow" if str(d.get("by", "")) == "crow" else "rabbit")
		"house":
			var h: Node = world.builds.near(_v3(d.get("at", [0, 0, 0])), "house", 1.0)
			if h != null:
				world.builds.set_stage(h, clampi(int(d.get("stage", 1)), 1, Cabin.STAGES))
		"torch_plant":
			var tp := _v3(d.get("at", [0, 0, 0]))
			if tp.is_finite() and absf(tp.x) < TerrainField.HALF and absf(tp.z) < TerrainField.HALF and world.torch_at(tp) == null:
				world.add_torch(tp, clampf(float(d.get("time", 0.0)), 1.0, SurvivalState.TORCH_SECONDS))
		"torch_take":
			var st2: Node = world.torch_at(_v3(d.get("at", [0, 0, 0])))
			if st2 != null:
				st2.queue_free()
		"door":
			var dp := _v3(d.get("at", [0, 0, 0]))
			for door in get_tree().get_nodes_in_group("door"):
				if (door as Node3D).global_position.distance_to(dp) < 0.6:
					door.set_open(bool(d.get("open", false)), false)
					break
		"plot":
			var pl: Node = world.builds.near(_v3(d.get("at", [0, 0, 0])), "plot", 0.6)
			if pl != null:
				var crop := str(d.get("crop", ""))
				if Farming.CROPS.has(crop) and pl.crop == crop:
					# 2.17: 같은 작물이면 심은 시각만 고친다(토끼가 갉아먹음)
					pl.planted = float(d.get("planted", pl.planted))
					pl._refresh()
				elif Farming.CROPS.has(crop):
					pl.plant(crop, float(d.get("planted", world.state.clock)), false)
				else:
					pl.clear(false)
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
	if not Items.storable(id):
		return
	var at := Vector3(float(d.get("x", 0)), float(d.get("y", 0)), float(d.get("z", 0)))
	var vel := Vector3(float(d.get("vx", 0)), float(d.get("vy", 0)), float(d.get("vz", 0)))
	# 2.19: 남은 시간과 도구 닳음도 방장 것과 같게(전에는 참가자 화면에서 늘 20분·새것)
	var life := clampf(float(d.get("l", 0.0)), 0.0, World.DEATH_DROP_LIFE)
	var p: Node3D = world.spawn_pickup(id, clampi(int(d.get("n", 1)), 1, 99), at, vel, false, maxf(life, 1.0) if d.has("l") else 0.0, Durability.clean_left(id, d.get("w", -1)))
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
		"vx": v.x, "vy": v.y, "vz": v.z, "l": snappedf(p.life_left(), 1.0), "w": p.wear}
	for peer in ready_peers:
		ev.rpc_id(peer, "pickup_add", d)


## 방장이 함께 보는 물건을 주웠다(참가자는 pickup_req로 묻는다)
func on_pickup_taken(p: Node) -> void:
	if p.uid > 0 and is_host():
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
		herd_timer -= delta
		if herd_timer <= 0.0 and not ready_peers.is_empty():
			herd_timer = HERD_RATE
			_send_herd()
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
	a.mate_name = str(names.get(id, "동료" if id != 1 else "방장"))
	a.color = color_of(id)
	world.add_child(a)
	mates[id] = a
	return a


func _update_mates(_delta: float) -> void:
	pass


## 나침반·지도에 보여 줄 동료 위치(ignore: 뺄 사람)
func mate_positions(ignore: int = -1) -> Array:
	var out := []
	for id in mates:
		var a: Node3D = mates[id]
		if is_instance_valid(a) and int(id) != ignore:
			out.append(a.global_position)
	return out


# ── 2.16 닉네임·채팅 ─────────────────────────────────

## 내 이름: 정한 닉네임(없으면 방장/동료)
func my_name() -> String:
	if is_client():
		var mine: Variant = names.get(multiplayer.get_unique_id(), null)
		if mine != null:
			return str(mine)
	if Settings.nickname != "":
		return Settings.nickname
	return "방장" if not is_client() else "동료"


## 함께하는 사람들(나 먼저)
func roster_text() -> String:
	var me := multiplayer.get_unique_id() if is_online() else 1
	var others: Array[String] = []
	for id in names:
		if int(id) != me:
			others.append(str(names[id]) + (" (방장)" if int(id) == 1 else ""))
	var head := "함께 %d명 · 나(%s)" % [others.size() + 1, my_name()]
	return head + (", " + ", ".join(others) if not others.is_empty() else "")


func _send_roster() -> void:
	if not is_host():
		return
	for p in ready_peers:
		roster.rpc_id(p, {"n": names, "c": slots})
	_refresh_tags()


@rpc("authority", "call_remote", "reliable")
func roster(list: Dictionary) -> void:
	_take_slots(list.get("c", {}))
	_take_names(list.get("n", {}))


func _take_slots(list: Variant) -> void:
	if not (list is Dictionary):
		return
	slots = {}
	for k in list:
		if str(k).is_valid_int():
			slots[int(k)] = clampi(int(list[k]), 0, COLORS.size() - 1)


## 내 번호(혼자면 1)
func my_id() -> int:
	return multiplayer.get_unique_id() if is_online() else 1


## 이 사람의 색
func color_of(id: int) -> Color:
	return COLORS[int(slots.get(id, posmod(id, COLORS.size())))]


## 지도·나침반에 그릴 동료들 {id, pos, yaw, name, color, dead}
func mate_marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id in mates:
		var a: Node3D = mates[id]
		if is_instance_valid(a):
			out.append({"id": int(id), "pos": a.global_position, "yaw": a.rotation.y, "name": str(a.mate_name),
				"color": color_of(int(id)), "dead": bool(a.dead)})
	return out


func _take_names(list: Variant) -> void:
	if not (list is Dictionary):
		return
	names = {}
	for k in list:
		var nm := Nickname.clean(str(list[k]))
		if str(k).is_valid_int() and nm != "":
			names[int(k)] = nm
	_refresh_tags()


func _refresh_tags() -> void:
	for id in mates:
		if is_instance_valid(mates[id]):
			if names.has(id):
				mates[id].mate_name = str(names[id])
			mates[id].color = color_of(int(id))


## 채팅 보내기(내 화면에는 chat.gd가 이미 적었다)
func say(text: String) -> void:
	if is_host():
		for p in ready_peers:
			chat_msg.rpc_id(p, 1, text)
	elif is_client():
		chat_msg.rpc_id(1, 0, text)


## 채팅 받기. id는 말한 사람(참가자가 방장에게 보낼 때는 0이고, 방장이 보낸 사람을 붙인다).
@rpc("any_peer", "call_remote", "reliable")
func chat_msg(id: int, text: String) -> void:
	var from := multiplayer.get_remote_sender_id()
	var msg := Nickname.clean_chat(text)
	if msg == "":
		return
	if is_host():
		if not ready_peers.has(from) or not _chat_allowed(from):
			return
		id = from
		for p in ready_peers:
			if p != from:
				chat_msg.rpc_id(p, id, msg)
	elif from != 1:
		return
	if id == multiplayer.get_unique_id():
		return
	# 2.17: 방장이 보내는 알림 줄(이름 바꿈 등)
	if id == -1 and from == 1:
		_chat_system(msg)
		return
	if world.chat != null:
		world.chat.add(str(names.get(id, "동료")), msg, "mate", color_of(id))
	world.sound.play("chat", -8.0)


## 방장 쪽 도배 막기: 한 사람이 5초에 6번까지
func _chat_allowed(id: int) -> bool:
	var now := Time.get_ticks_msec()
	var list: Array = chat_times.get(id, [])
	var keep: Array = []
	for at in list:
		if now - int(at) < 5000:
			keep.append(at)
	if keep.size() >= 6:
		chat_times[id] = keep
		return false
	keep.append(now)
	chat_times[id] = keep
	return true


func _chat_system(text: String) -> void:
	if world != null and world.chat != null:
		world.chat.system(text)


# ── 2.17 서로 공격 ───────────────────────────────────

func pvp_line() -> String:
	return "서로 공격: 켜짐 · 동료를 때리면 생명이 줄어요" if pvp else "서로 공격: 꺼짐 · 동료를 때려도 다치지 않아요"


## 방장: 켜고 끈다(모두에게 알린다)
func set_pvp(on: bool) -> void:
	pvp = on
	Settings.pvp = on
	Settings.save_settings()
	if is_host():
		event("pvp", {"on": on})
		_chat_system(pvp_line())


func _name_of(id: int) -> String:
	if is_online() and id == multiplayer.get_unique_id():
		return my_name()
	return str(names.get(id, "방장" if id == 1 else "동료"))


func _pos_of(id: int) -> Vector3:
	if id == 1 and is_host():
		return world.player.global_position
	if mates.has(id) and is_instance_valid(mates[id]):
		return mates[id].target
	return Vector3(INF, INF, INF)


func _dead_of(id: int) -> bool:
	if id == 1 and is_host():
		return world.state.dead
	if mates.has(id) and is_instance_valid(mates[id]):
		return mates[id].dead
	return true


## 내 화면에서 동료 target을 무기 w로 맞혔다. 방장이 확인하면 맞은 사람에게 간다.
func try_hit(target: int, w: String) -> void:
	if not is_online():
		return
	if is_host():
		_hit_answer(host_hit(1, target, w))
	elif is_client():
		request("hit_req", {"to": target, "w": w}, func(ok: bool, d: Dictionary) -> void:
			_hit_answer("" if ok else str(d.get("msg", ""))))


func _hit_answer(why: String) -> void:
	if why != "" and why != "너무 빨라요":
		world.state.note(why)


## 방장: 공격자 attacker가 target을 w로 맞혔다고 한다. 빈 글이면 맞은 것으로 쳤다.
func host_hit(attacker: int, target: int, w: String) -> String:
	if not is_host() or target == attacker or not (target == 1 or ready_peers.has(target)):
		return "맞힐 수 없어요"
	var now := Time.get_ticks_msec()
	var apos := _pos_of(attacker)
	var tpos := _pos_of(target)
	var gap := float(now - int(hit_times.get(attacker, -1000000))) / 1000.0
	var left := maxf(0.0, float(int(protect_until.get(target, 0)) - now) / 1000.0)
	var why := Pvp.why_not(pvp, w, apos.distance_to(tpos), gap, _dead_of(target), left, _name_of(target))
	if why != "":
		return why
	hit_times[attacker] = now
	# 먼저 때리면 내 보호는 끝난다
	protect_until.erase(attacker)
	var dmg := Pvp.damage(w)
	if target == 1:
		hurt_me(attacker, dmg, w, apos)
	else:
		ev.rpc_id(target, "hurt", {"by": attacker, "d": dmg, "w": w, "at": v3a(apos)})
	return ""


## 내가 동료에게 맞았다
func hurt_me(by: int, dmg: int, w: String, from_pos: Vector3) -> void:
	var s: SurvivalState = world.state
	if s.dead or dmg <= 0:
		return
	var who := _name_of(by)
	last_hurt = {"by": by, "d": dmg, "w": w}
	world.player_struck(from_pos, float(dmg), Pvp.down_reason(who), 0.45)
	s.note(Pvp.hurt_note(who, dmg, w))
	if s.dead:
		_chat_system("%s님이 %s님을 쓰러뜨렸습니다" % [who, my_name()])
		event("downed", {"by": by})


## 다시 시작하면 잠깐 보호된다(world.respawn이 부른다)
func on_respawn() -> void:
	if not is_online():
		return
	my_protect_until = Time.get_ticks_msec() + int(Pvp.PROTECT * 1000.0)
	if is_host():
		protect_until[1] = my_protect_until
	else:
		event("respawned", {})
	if pvp:
		world.state.note("%d초 동안 동료에게 맞지 않아요" % int(Pvp.PROTECT))


## 내 보호가 남은 초(없으면 0)
func protect_left() -> float:
	return maxf(0.0, float(my_protect_until - Time.get_ticks_msec()) / 1000.0)


# ── 2.17 음성 대화 ───────────────────────────────────

## 내 목소리 묶음을 보낸다(방장은 모두에게, 참가자는 방장에게)
func send_voice(pkt: PackedByteArray) -> void:
	if is_host():
		for p in ready_peers:
			voice_pkt.rpc_id(p, 1, pkt)
	elif is_client():
		voice_pkt.rpc_id(1, 0, pkt)


## 소리 묶음. 늦게 온 것은 버려도 되므로 믿지 않는 순서 통로(2번)로 보낸다. id는 말한 사람(참가자가 보낼 때는 0).
@rpc("any_peer", "call_remote", "unreliable_ordered", 2)
func voice_pkt(id: int, pkt: PackedByteArray) -> void:
	var from := multiplayer.get_remote_sender_id()
	if pkt.size() < Adpcm.HEADER or pkt.size() > 4096:
		return
	if is_host():
		if not ready_peers.has(from) or not _voice_allowed(from):
			return
		id = from
		for p in ready_peers:
			if p != from:
				voice_pkt.rpc_id(p, id, pkt)
	elif from != 1:
		return
	if id == multiplayer.get_unique_id() or voice == null:
		return
	voice.receive(id, pkt)


## 방장: 한 사람이 1초에 VoiceRules.MAX_RATE개까지만 다시 보낸다
func _voice_allowed(id: int) -> bool:
	var sec := Time.get_ticks_msec() / 1000
	var c: Array = _voice_counts.get(id, [sec, 0])
	if int(c[0]) != sec:
		c = [sec, 0]
	c[1] = int(c[1]) + 1
	_voice_counts[id] = c
	return int(c[1]) <= VoiceRules.MAX_RATE


# ── 2.17 게임 중 닉네임 바꾸기 ───────────────────────

## 내 닉네임을 바꾼다(방장이 겹치지 않게 다듬어 모두에게 알린다)
func rename(want: String) -> void:
	if is_host():
		_rename(1, want)
	elif is_client():
		request("rename_req", {"name": want}, func(ok: bool, d: Dictionary) -> void:
			if not ok:
				world.state.note(str(d.get("msg", "이름을 바꾸지 못했어요"))))


## 방장: id의 이름을 바꾸고 목록·채팅으로 알린다. 다듬은 이름을 돌려준다.
func _rename(id: int, want: String) -> String:
	var before := str(names.get(id, ""))
	var others: Array = []
	for k in names:
		if int(k) != id:
			others.append(names[k])
	var final := Nickname.unique(Nickname.clean(want), others)
	if final == "" or final == before:
		return before
	names[id] = final
	_send_roster()
	var line := "%s님이 이름을 %s 바꿨어요" % [before, Korean.josa(final, "으로")]
	_chat_system(line)
	for p in ready_peers:
		chat_msg.rpc_id(p, -1, line)
	return final


# ── 2.17 짐승 동기화 ─────────────────────────────────

## 방장: 짐승이 동료를 쳤다
func strike(peer: int, from: Vector3, damage: float, reason: String, knock: float) -> void:
	if is_host() and ready_peers.has(peer):
		ev.rpc_id(peer, "struck", {"at": v3a(from), "d": damage, "why": reason, "k": knock})


## 번호로 짐승 찾기
func animal_of(u: int) -> Node:
	var list: Node = world.animals
	if list.get_child_count() != _animal_index_n:
		_animal_index.clear()
		for a in list.get_children():
			_animal_index[int(a.uid)] = a
		_animal_index_n = list.get_child_count()
	var a2: Variant = _animal_index.get(u, null)
	if a2 != null and is_instance_valid(a2):
		return a2
	# 바뀐 것이 있으면 다시 찾는다
	for a in list.get_children():
		if int(a.uid) == u:
			_animal_index[u] = a
			return a
	return null


static func kind_index(kind: String) -> int:
	return ANIMAL.KINDS.keys().find(kind)


static func kind_name(i: int) -> String:
	var keys: Array = ANIMAL.KINDS.keys()
	return str(keys[i]) if i >= 0 and i < keys.size() else ""


## 살아 있는 짐승 모두(들어올 때 한 번): [번호, 종류, x, z, 바라봄, 생명]
func _animal_list() -> Array:
	var out := []
	for a in world.animals.get_children():
		if a.alive():
			out.append([int(a.uid), kind_index(a.kind), snappedf(a.global_position.x, 0.01), snappedf(a.global_position.z, 0.01), snappedf(a.rotation.y, 0.01), int(a.health)])
	return out


## 참가자: 방장의 짐승 목록에 맞춘다(없는 것은 지우고, 모르는 것은 만들고, 모두 따라가기로)
func _take_animals(list: Variant) -> void:
	if not (list is Array):
		return
	var keep := {}
	for e in list:
		if e is Array and (e as Array).size() >= 6:
			keep[int(e[0])] = e
	for a in world.animals.get_children():
		if not keep.has(int(a.uid)):
			a.free()
	_animal_index_n = -1
	for u in keep:
		var e: Array = keep[u]
		var a2: Node = animal_of(int(u))
		var at := Vector3(float(e[2]), 0, float(e[3]))
		at.y = world.terrain.height_at(at.x, at.z)
		if a2 == null:
			var kind := kind_name(int(e[1]))
			if kind == "":
				continue
			a2 = world.spawner.spawn_animal(kind, at, int(u))
		a2.puppet = true
		a2.net_state(at, float(e[4]), 0.0, 0, int(e[5]))
	_animal_index_n = -1


## 방장: 참가자마다 곁의 짐승 상태를 보낸다(믿지 않는 통로, 초당 10번)
func _send_herd() -> void:
	var animals: Array = world.animals.get_children()
	for p in ready_peers:
		if not mates.has(p) or not is_instance_valid(mates[p]):
			continue
		var c: Vector3 = mates[p].global_position
		var picked: Array = []
		for a in animals:
			if a.alive():
				var d: float = Vector2(a.global_position.x - c.x, a.global_position.z - c.z).length()
				if d < HERD_RANGE:
					picked.append([d, a])
		if picked.size() > HERD_MAX:
			picked.sort_custom(func(x, y): return x[0] < y[0])
			picked.resize(HERD_MAX)
		# 2.18: 한 마리 13바이트로 줄이고 HERD_PACK마리씩 나눠 보낸다(예전 32바이트×90마리는 2.9KB라 쪼개져 잘 잃었다)
		for start in range(0, picked.size(), HERD_PACK):
			var chunk: Array = []
			for pa in picked.slice(start, start + HERD_PACK):
				chunk.append(pa[1])
			herd.rpc_id(p, pack_herd(chunk))


## 짐승 묶음: 마리마다 번호(4) 종류(1) x·z(2+2, 1/32m) 방향(1) 빠르기(1, 0.1m/s) 상태(1) 생명(1)
static func pack_herd(list: Array) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	for a in list:
		b.put_u32(int(a.uid))
		b.put_u8(kind_index(a.kind))
		b.put_16(clampi(roundi(a.global_position.x * 32.0), -32767, 32767))
		b.put_16(clampi(roundi(a.global_position.z * 32.0), -32767, 32767))
		b.put_u8(posmod(roundi(a.rotation.y / TAU * 256.0), 256))
		b.put_u8(clampi(roundi(float(a.net_speed) * 10.0), 0, 255))
		b.put_u8(clampi(int(a.net_flags()), 0, 255))
		b.put_u8(clampi(int(a.health), 0, 255))
	return b.data_array


## pack_herd를 풀어 [번호, 종류, x, z, 방향, 빠르기, 상태, 생명] 목록으로
static func unpack_herd(data: PackedByteArray) -> Array:
	var out: Array = []
	var b := StreamPeerBuffer.new()
	b.data_array = data
	var n := data.size() / HERD_BYTES
	for i in mini(n, HERD_MAX):
		var u := b.get_u32()
		var k := b.get_u8()
		var x := b.get_16() / 32.0
		var z := b.get_16() / 32.0
		var yaw := b.get_u8() / 256.0 * TAU
		var spd := b.get_u8() / 10.0
		var flags := b.get_u8()
		var hp := b.get_u8()
		out.append([u, k, x, z, yaw, spd, flags, hp])
	return out


@rpc("authority", "call_remote", "unreliable_ordered", 3)
func herd(data: PackedByteArray) -> void:
	if not is_client() or world == null or not world.built:
		return
	for e in unpack_herd(data):
		var u := int(e[0])
		var a: Node = animal_of(u)
		var at := Vector3(float(e[2]), 0, float(e[3]))
		if a == null:
			var kind := kind_name(int(e[1]))
			if kind == "":
				continue
			at.y = world.terrain.height_at(at.x, at.z)
			a = world.spawner.spawn_animal(kind, at, u)
			_animal_index_n = -1
		if not a.alive():
			continue
		a.puppet = true
		a.net_state(at, float(e[4]), float(e[5]), int(e[6]), int(e[7]))
