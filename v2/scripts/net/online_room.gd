class_name OnlineRoom
extends Node
## 2.15 온라인 방 (방 코드, 최대 8명, 계정·서버·요금 없음).
##
## 1) 방장은 방 코드를 하나 뽑고, 공개 무료 MQTT 중계(여러 곳에 함께)에서 그 코드로 만든 주제를 듣는다.
## 2) 참가자는 코드를 넣으면 같은 주제로 "똑똑"(knock)을 보낸다. 말은 코드로 만든 키로 잠겨 있어(RoomCode)
##    코드를 모르는 사람은 읽거나 꾸밀 수 없다.
## 3) 서로의 공인 주소(STUN으로 알아냄)와 공유기 안 주소를 주고받은 뒤, 공유기 구멍 뚫기(UDP hole punching)로
##    ENet 직접 연결을 연다. 그다음 게임 데이터는 LAN과 똑같이 ENet으로 다닌다(Net).
## 회사·학교망, 일부 휴대폰 핫스팟처럼 막힌(대칭형 NAT) 망에서는 직접 연결이 안 될 수 있다 → Radmin VPN + LAN.
##
## 장면을 다시 불러도(참가자는 숲을 받을 때 장면을 다시 부른다) 살아 있도록 트리 뿌리에 붙는다(Net.room()).

## 방장: 방이 열렸다(보여 줄 코드, 예: HK4M-7TRW)
signal opened(display_code: String)
## 실패: bad_code, port, no_relay, no_room, rejected(detail: full/version), direct
signal failed(error: String, detail: String)
## 참가자: 방을 찾았고 이 주소로 직접 연결을 시도한다
signal connecting(address: String)

const DEFAULT_BROKERS := [
	"wss://broker.emqx.io:8084/mqtt",
	"wss://broker.hivemq.com:8884/mqtt",
	"wss://test.mosquitto.org:8081/mqtt",
]
const OPEN_TIMEOUT_MS := 15000
const FIND_TIMEOUT_MS := 20000
const KNOCK_EVERY_MS := 2000
const PUNCH_EVERY_MS := 200
const PUNCH_FOR_MS := 15000
const TRY_MS := 7000
const KEEP_NAT_MS := 20000
const SKEW_S := 120
const MAX_PUNCH_SESSIONS := 16

## 검사·설정용으로 바꿀 수 있는 값
static var brokers: PackedStringArray = PackedStringArray(DEFAULT_BROKERS)
static var stun_servers: Array = Stun.SERVERS
static var extra_lan: PackedStringArray = PackedStringArray()
static var find_timeout_ms := FIND_TIMEOUT_MS

var mode := ""    # "", "host", "join"
var phase := ""   # host: stun → relay → open / join: stun → find → connect → done
var code := ""
var version := ""
var max_players := 8
var port := 0
var my_id := ""
var pub: Array = []   # 내 공인 주소 [ip, port] (STUN이 안 되면 [])
var lan: Array = []   # 공유기 안 주소 [[ip, port], ...]
var host_info := {}
var candidates: Array = []
var try_index := -1

var _udp: PacketPeerUDP
var _stun: Stun
var _stun_hosts: Array = []
var _buses: Array = []
var _seen := {}
var _seen_order: Array = []
var _deadline := 0
var _next_knock := 0
var _punches := {}   # 참가자 id → {"to": [[ip, port]...], "until": ms, "next": ms}
var _try_until := 0
var _keep_nat_at := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func is_active() -> bool:
	return mode != ""


func display_code() -> String:
	return RoomCode.display(code)


# ── 방장 ─────────────────────────────────────────────

## 방을 연다. port_hint 포트를 먼저 써 보고, 쓰고 있으면 아무 포트나 쓴다.
func host(version_: String, max_: int, port_hint: int) -> void:
	close()
	mode = "host"
	version = version_
	max_players = max_
	my_id = _rand_id()
	code = RoomCode.generate()
	if not _bind_udp(port_hint):
		_fail("port", "")
		return
	phase = "stun"
	_stun = Stun.new(_udp, stun_servers)


func _host_after_stun() -> void:
	pub = _stun.result
	_stun_hosts = _stun.resolved
	_stun = null
	_udp.close()
	_udp = null
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(port, max_players - 1) != OK:
		_fail("port", "")
		return
	_api().multiplayer_peer = peer
	lan = _lan_list(port)
	_start_buses()
	phase = "relay"
	_deadline = Time.get_ticks_msec() + OPEN_TIMEOUT_MS
	_keep_nat_at = Time.get_ticks_msec() + KEEP_NAT_MS


func _on_knock(d: Dictionary) -> void:
	var who := str(d.get("f", ""))
	if str(d.get("ver", "")) != version:
		_send({"t": "no", "to": who, "why": "version", "ver": version})
		return
	if _api().get_peers().size() + 1 >= max_players:
		_send({"t": "no", "to": who, "why": "full"})
		return
	_send({"t": "open", "to": who, "pub": pub, "lan": lan})
	if not _punches.has(who) and _punches.size() >= MAX_PUNCH_SESSIONS:
		return
	var to: Array = []
	var p = d.get("pub", [])
	if _endpoint_ok(p):
		to.append([str(p[0]), int(p[1])])
	var l = d.get("lan", [])
	if l is Array:
		for e in l.slice(0, 6):
			if _endpoint_ok(e):
				to.append([str(e[0]), int(e[1])])
	var now := Time.get_ticks_msec()
	_punches[who] = {"to": to, "until": now + PUNCH_FOR_MS, "next": now}


func _host_tick(now: int) -> void:
	var enet := _enet()
	if enet == null:
		return
	for who in _punches.keys():
		var s: Dictionary = _punches[who]
		if now > int(s["until"]):
			_punches.erase(who)
			continue
		if now >= int(s["next"]):
			s["next"] = now + PUNCH_EVERY_MS
			for e in s["to"]:
				enet.socket_send(e[0], e[1], "EGpunch".to_ascii_buffer())
	# 공유기가 공인 포트를 잊지 않도록 가끔 밖으로 짧은 꾸러미를 보낸다.
	if now >= _keep_nat_at:
		_keep_nat_at = now + KEEP_NAT_MS
		for s2 in _stun_hosts:
			enet.socket_send(str(s2[0]), int(s2[1]), "EGkeep".to_ascii_buffer())


# ── 참가자 ───────────────────────────────────────────

func join(code_text: String, version_: String) -> void:
	close()
	var c := RoomCode.parse(code_text)
	if c == "":
		_fail("bad_code", "")
		return
	mode = "join"
	code = c
	version = version_
	my_id = _rand_id()
	if not _bind_udp(0):
		_fail("port", "")
		return
	phase = "stun"
	_stun = Stun.new(_udp, stun_servers)


func _join_after_stun() -> void:
	pub = _stun.result
	_stun = null
	lan = _lan_list(port)
	_start_buses()
	phase = "find"
	_deadline = Time.get_ticks_msec() + find_timeout_ms
	_next_knock = 0


func _on_open(d: Dictionary) -> void:
	host_info = d
	candidates = pick_candidates(pub, d)
	if candidates.is_empty():
		_fail("direct", "")
		return
	# 내 공유기에도 구멍을 낸다: 방장 주소로 먼저 몇 번 보내 두면 방장이 보낸 꾸러미가 들어올 수 있다.
	if _udp != null:
		for i in 3:
			for e in candidates:
				_udp.set_dest_address(e[0], e[1])
				_udp.put_packet("EGpunch".to_ascii_buffer())
		_udp.close()
		_udp = null
	phase = "connect"
	try_index = -1
	_try_next()


## 방장이 알려 준 주소 중 시도할 순서. 같은 공유기(같은 집)면 안쪽 주소부터, 다른 망이면 공인 주소만.
## 내 공인 주소를 모르면(STUN이 막힘) 공인 주소 다음에 안쪽 주소도 시도한다.
static func pick_candidates(my_pub: Array, d: Dictionary) -> Array:
	var hp = d.get("pub", [])
	var hl: Array = []
	var raw = d.get("lan", [])
	if raw is Array:
		for e in raw.slice(0, 6):
			if _endpoint_ok(e):
				hl.append([str(e[0]), int(e[1])])
	var list: Array = []
	if _endpoint_ok(hp):
		var hpp := [str(hp[0]), int(hp[1])]
		if not my_pub.is_empty() and str(my_pub[0]) == hpp[0]:
			list = hl + [hpp]
		elif my_pub.is_empty():
			list = [hpp] + hl
		else:
			list = [hpp]
	else:
		list = hl
	var out: Array = []
	for e in list:
		if not out.has(e):
			out.append(e)
	return out


func _try_next() -> void:
	try_index += 1
	if try_index >= candidates.size():
		_fail("direct", "")
		return
	var e: Array = candidates[try_index]
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(e[0], e[1], 0, 0, 0, port) != OK:
		_try_until = 0
		return
	_api().multiplayer_peer = peer
	_try_until = Time.get_ticks_msec() + TRY_MS
	connecting.emit("%s:%d" % [e[0], e[1]])


## ENet이 이 주소로는 연결하지 못했다고 알려 오면(Net._on_failed) 다음 주소를 시도한다. 시도할 게 있으면 true
func retry_next() -> bool:
	if mode != "join" or phase != "connect":
		return false
	# 주소를 막 바꾼 뒤에 앞 시도의 실패 소식이 늦게 올 수 있다: 지금 시도가 실제로 끊겼을 때만 넘어간다.
	var peer := _api().multiplayer_peer
	if peer is ENetMultiplayerPeer and peer.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
		_try_until = 0   # 다음 프레임에 다음 주소
	return true


func _join_tick(now: int) -> void:
	if phase == "find":
		if _udp != null:
			while _udp.get_available_packet_count() > 0:
				_udp.get_packet()   # 방장이 보낸 구멍 뚫기 꾸러미는 버린다
		if now >= _next_knock and _any_ready():
			_next_knock = now + KNOCK_EVERY_MS
			_send({"t": "knock", "ver": version, "pub": pub, "lan": lan})
	elif phase == "connect":
		var peer := _api().multiplayer_peer
		if peer is ENetMultiplayerPeer and peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
			phase = "done"
			_stop_buses()
		elif now >= _try_until:
			if peer is ENetMultiplayerPeer:
				peer.close()
			_try_next()


# ── 공통 ─────────────────────────────────────────────

func close() -> void:
	_stop_buses()
	if _udp != null:
		_udp.close()
		_udp = null
	_stun = null
	_punches.clear()
	candidates.clear()
	host_info = {}
	try_index = -1
	mode = ""
	phase = ""
	code = ""
	pub = []
	lan = []


func _process(_delta: float) -> void:
	if mode == "":
		return
	var now := Time.get_ticks_msec()
	if _stun != null:
		_stun.poll()
		if _stun.done:
			if mode == "host":
				_host_after_stun()
			else:
				_join_after_stun()
		return
	for b: MqttWs in _buses:
		b.poll()
	if mode == "host":
		if phase == "relay":
			if _any_ready():
				phase = "open"
				opened.emit(display_code())
			elif now > _deadline:
				_fail("no_relay", "")
				return
		if phase == "open" or phase == "relay":
			_host_tick(now)
	elif mode == "join":
		if phase == "find" and now > _deadline:
			_fail("no_relay" if not _any_ready() else "no_room", "")
			return
		_join_tick(now)


func _fail(error: String, detail: String) -> void:
	var was := mode
	close()
	if was != "" or error == "bad_code":
		failed.emit(error, detail)


func _start_buses() -> void:
	_stop_buses()
	var t := RoomCode.topic(code)
	for url in brokers:
		var b := MqttWs.new(url, t)
		b.message.connect(_on_payload)
		_buses.append(b)


func _stop_buses() -> void:
	for b: MqttWs in _buses:
		b.close()
	_buses.clear()


func _any_ready() -> bool:
	for b: MqttWs in _buses:
		if b.subscribed:
			return true
	return false


func _send(d: Dictionary) -> void:
	d["f"] = my_id
	d["n"] = Crypto.new().generate_random_bytes(6).hex_encode()
	d["ts"] = int(Time.get_unix_time_from_system())
	var sealed := RoomCode.seal(code, d)
	for b: MqttWs in _buses:
		b.publish(sealed)


func _on_payload(payload: PackedByteArray) -> void:
	if mode == "":
		return
	var d = RoomCode.open(code, payload)
	if d == null:
		return
	var from := str(d.get("f", ""))
	var nonce := str(d.get("n", ""))
	if from == "" or from == my_id or from.length() > 40 or nonce == "" or _seen.has(nonce):
		return
	if absf(float(d.get("ts", 0)) - Time.get_unix_time_from_system()) > SKEW_S:
		return
	_seen[nonce] = true
	_seen_order.append(nonce)
	if _seen_order.size() > 512:
		for old in _seen_order.slice(0, 256):
			_seen.erase(old)
		_seen_order = _seen_order.slice(256)
	var t := str(d.get("t", ""))
	if mode == "host" and phase == "open" and t == "knock":
		_on_knock(d)
	elif mode == "join" and phase == "find" and str(d.get("to", "")) == my_id:
		if t == "open":
			_on_open(d)
		elif t == "no":
			_fail("rejected", str(d.get("why", "")))


func _bind_udp(hint: int) -> bool:
	_udp = PacketPeerUDP.new()
	if hint > 0 and _udp.bind(hint) == OK:
		port = hint
		return true
	_udp = PacketPeerUDP.new()
	if _udp.bind(0) != OK:
		_udp = null
		return false
	port = _udp.get_local_port()
	return true


static func _lan_list(p: int) -> Array:
	var out: Array = []
	for a in IP.get_local_addresses():
		if Net.is_private_v4(a):
			out.append([a, p])
	for a in extra_lan:
		out.append([a, p])
	return out.slice(0, 6)


static func _endpoint_ok(e) -> bool:
	if not e is Array or e.size() != 2:
		return false
	var ip := str(e[0])
	if not ip.is_valid_ip_address() or ip.contains(":"):
		return false
	var p := int(e[1])
	return p >= 1 and p <= 65535


static func _rand_id() -> String:
	return Crypto.new().generate_random_bytes(8).hex_encode()


func _api() -> MultiplayerAPI:
	return get_tree().get_multiplayer()


func _enet() -> ENetConnection:
	var peer := _api().multiplayer_peer
	if peer is ENetMultiplayerPeer:
		return (peer as ENetMultiplayerPeer).host
	return null
