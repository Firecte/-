class_name MqttWs
extends RefCounted
## 2.15 아주 작은 MQTT 3.1.1 클라이언트(WebSocket 위, QoS 0만). 온라인 방의 신호(방 코드로 서로 찾기)에 쓴다.
## 공개 무료 중계(브로커) 하나에 붙어 주제 하나를 구독하고, 같은 주제로 짧은 말을 보낸다.
## 끊기면 조금씩 간격을 늘려 다시 붙는다. 게임 데이터는 여기로 다니지 않는다(서로 직접 연결).

signal message(payload: PackedByteArray)

const KEEPALIVE_S := 30
const MAX_PACKET := 8192

var url := ""
var topic := ""
var ws: WebSocketPeer
var subscribed := false
var closed := false
var _connack := false
var _buf := PackedByteArray()
var _client_id := ""
var _ping_at := 0
var _retry_at := 0
var _wait := 2000
var _pid := 1


func _init(url_: String, topic_: String) -> void:
	url = url_
	topic = topic_
	_client_id = "eg-" + Crypto.new().generate_random_bytes(8).hex_encode()
	_open()


func _open() -> void:
	ws = WebSocketPeer.new()
	ws.supported_protocols = PackedStringArray(["mqtt"])
	ws.inbound_buffer_size = 1 << 16
	subscribed = false
	_connack = false
	_buf = PackedByteArray()
	_retry_at = 0
	if ws.connect_to_url(url) != OK:
		_schedule()


func _schedule() -> void:
	subscribed = false
	_retry_at = Time.get_ticks_msec() + _wait
	_wait = mini(30000, _wait * 2)


func poll() -> void:
	if closed:
		return
	var now := Time.get_ticks_msec()
	if _retry_at > 0:
		if now >= _retry_at:
			_open()
		return
	ws.poll()
	match ws.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			if not _connack and _ping_at == 0:
				_send(_connect_packet())
				_ping_at = now + KEEPALIVE_S * 500
			while ws.get_available_packet_count() > 0:
				_buf.append_array(ws.get_packet())
				if _buf.size() > MAX_PACKET * 4:
					ws.close()
					return
			_parse()
			if _connack and now >= _ping_at:
				_ping_at = now + KEEPALIVE_S * 500
				_send(PackedByteArray([0xC0, 0x00]))
		WebSocketPeer.STATE_CLOSED:
			_ping_at = 0
			_schedule()


func publish(payload: PackedByteArray) -> void:
	if not subscribed or payload.size() > MAX_PACKET:
		return
	var body := _str(topic)
	body.append_array(payload)
	var p := PackedByteArray([0x30])
	p.append_array(_varint(body.size()))
	p.append_array(body)
	_send(p)


func close() -> void:
	if closed:
		return
	closed = true
	if ws != null and ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		ws.send(PackedByteArray([0xE0, 0x00]))
		ws.close()


func _send(p: PackedByteArray) -> void:
	if ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		ws.send(p)


func _connect_packet() -> PackedByteArray:
	var body := _str("MQTT")
	body.append_array(PackedByteArray([0x04, 0x02, 0x00, KEEPALIVE_S]))  # 3.1.1, clean session
	body.append_array(_str(_client_id))
	var p := PackedByteArray([0x10])
	p.append_array(_varint(body.size()))
	p.append_array(body)
	return p


func _subscribe_packet() -> PackedByteArray:
	_pid = _pid % 65000 + 1
	var body := PackedByteArray([_pid >> 8, _pid & 0xFF])
	body.append_array(_str(topic))
	body.append(0x00)
	var p := PackedByteArray([0x82])
	p.append_array(_varint(body.size()))
	p.append_array(body)
	return p


func _parse() -> void:
	while _buf.size() >= 2:
		var mult := 1
		var length := 0
		var i := 1
		var complete := false
		while i < _buf.size() and i <= 4:
			var b := _buf[i]
			length += (b & 0x7F) * mult
			mult *= 128
			i += 1
			if b & 0x80 == 0:
				complete = true
				break
		if not complete:
			if i > 4:
				ws.close()
				_buf.clear()
			return
		if length > MAX_PACKET:
			ws.close()
			_buf.clear()
			return
		if _buf.size() < i + length:
			return
		var kind := _buf[0]
		var body := _buf.slice(i, i + length)
		_buf = _buf.slice(i + length)
		_handle(kind, body)


func _handle(kind: int, body: PackedByteArray) -> void:
	match kind >> 4:
		2:  # CONNACK
			if body.size() >= 2 and body[1] == 0:
				_connack = true
				_wait = 2000
				_send(_subscribe_packet())
			else:
				ws.close()
		9:  # SUBACK
			if body.size() >= 3 and body[2] != 0x80:
				subscribed = true
		3:  # PUBLISH
			if body.size() < 2:
				return
			var tl := (body[0] << 8) | body[1]
			var at := 2 + tl
			if ((kind >> 1) & 3) > 0:
				at += 2
			if at > body.size():
				return
			if body.slice(2, 2 + tl).get_string_from_utf8() != topic:
				return
			message.emit(body.slice(at))


static func _str(s: String) -> PackedByteArray:
	var b := s.to_utf8_buffer()
	var out := PackedByteArray([b.size() >> 8, b.size() & 0xFF])
	out.append_array(b)
	return out


static func _varint(n: int) -> PackedByteArray:
	var out := PackedByteArray()
	while true:
		var b := n % 128
		n = n / 128
		if n > 0:
			b |= 0x80
		out.append(b)
		if n == 0:
			break
	return out
