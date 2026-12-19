class_name Stun
extends RefCounted
## 2.15 STUN(RFC 5389) 바인딩 요청: 공유기 밖에서 보이는 내 주소(공인 IP와 포트)를 묻는다.
## 한 UDP 소켓으로 여러 STUN 서버에 묻고, 먼저 온 답을 쓴다. 답이 없으면(막힌 망) 빈 배열.
##
##   var probe := Stun.new(udp, Stun.SERVERS)   # udp: bind()만 한 PacketPeerUDP
##   매 프레임 probe.poll() → probe.done이면 probe.result = [ip, port] 또는 []

const SERVERS := [["stun.l.google.com", 19302], ["stun1.l.google.com", 19302], ["stun.cloudflare.com", 3478]]
const COOKIE := 0x2112A442
const TIMEOUT_MS := 2500
const RESEND_MS := 500

var udp: PacketPeerUDP
var servers: Array = []   # [host, port, resolve_id, ip]
var txid := PackedByteArray()
var result: Array = []
var done := false
var resolved: Array = []  # 이름을 푼 서버 [ip, port] (방장이 연결을 살려 둘 때 쓴다)
var _started := 0
var _sent_at := -100000


func _init(socket: PacketPeerUDP, list: Array) -> void:
	udp = socket
	txid = Crypto.new().generate_random_bytes(12)
	_started = Time.get_ticks_msec()
	for s in list:
		var host := str(s[0])
		var port := int(s[1])
		if host.is_valid_ip_address():
			servers.append([host, port, -1, host])
		else:
			servers.append([host, port, IP.resolve_hostname_queue_item(host, IP.TYPE_IPV4), ""])
	if servers.is_empty():
		done = true


static func request(tx: PackedByteArray) -> PackedByteArray:
	var p := PackedByteArray([0x00, 0x01, 0x00, 0x00, 0x21, 0x12, 0xA4, 0x42])
	p.append_array(tx)
	return p


## 답에서 [ip, port]를 꺼낸다. 다른 요청의 답이거나 망가졌으면 []
static func parse(p: PackedByteArray, tx: PackedByteArray) -> Array:
	if p.size() < 20 or p[0] != 0x01 or p[1] != 0x01:
		return []
	if p.decode_u32(4) != _swap32(COOKIE) or p.slice(8, 20) != tx:
		return []
	var length := (p[2] << 8) | p[3]
	var i := 20
	var mapped: Array = []
	while i + 4 <= mini(p.size(), 20 + length):
		var t := (p[i] << 8) | p[i + 1]
		var n := (p[i + 2] << 8) | p[i + 3]
		var v := i + 4
		if v + n > p.size():
			break
		if (t == 0x0020 or t == 0x0001) and n >= 8 and p[v + 1] == 0x01:
			var port := (p[v + 2] << 8) | p[v + 3]
			var a := [p[v + 4], p[v + 5], p[v + 6], p[v + 7]]
			if t == 0x0020:
				port ^= COOKIE >> 16
				a = [a[0] ^ 0x21, a[1] ^ 0x12, a[2] ^ 0xA4, a[3] ^ 0x42]
			var ip := "%d.%d.%d.%d" % a
			if t == 0x0020:
				return [ip, port]
			mapped = [ip, port]
		i = v + n + ((4 - n % 4) % 4)
	return mapped


static func _swap32(v: int) -> int:
	return ((v & 0xFF) << 24) | ((v & 0xFF00) << 8) | ((v >> 8) & 0xFF00) | ((v >> 24) & 0xFF)


func poll() -> void:
	if done:
		return
	var now := Time.get_ticks_msec()
	for s in servers:
		if s[3] == "" and s[2] >= 0:
			var st := IP.get_resolve_item_status(s[2])
			if st == IP.RESOLVER_STATUS_DONE:
				s[3] = IP.get_resolve_item_address(s[2])
				IP.erase_resolve_item(s[2])
				s[2] = -1
				if str(s[3]) != "":
					resolved.append([s[3], s[1]])
			elif st == IP.RESOLVER_STATUS_ERROR or st == IP.RESOLVER_STATUS_NONE:
				IP.erase_resolve_item(s[2])
				s[2] = -1
	if now - _sent_at >= RESEND_MS:
		_sent_at = now
		for s in servers:
			if str(s[3]) != "":
				udp.set_dest_address(s[3], s[1])
				udp.put_packet(request(txid))
	while udp.get_available_packet_count() > 0:
		var r := parse(udp.get_packet(), txid)
		if not r.is_empty():
			result = r
			_finish()
			return
	if now - _started > TIMEOUT_MS:
		_finish()


func _finish() -> void:
	done = true
	for s in servers:
		if s[2] >= 0:
			IP.erase_resolve_item(s[2])
			s[2] = -1
