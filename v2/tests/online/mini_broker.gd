extends Node
## 검사용 아주 작은 MQTT(WebSocket) 중계. 실제 공개 중계 대신 같은 PC에서 온라인 방 신호를 주고받게 한다.
## QoS 0 PUBLISH를 같은 주제를 구독한 모든 연결에 그대로 돌린다(보낸 쪽 포함, 실제 중계와 같다).

var server := TCPServer.new()
var clients: Array = []
var published := 0


func listen(port: int) -> Error:
	return server.listen(port, "127.0.0.1")


func _process(_delta: float) -> void:
	while server.is_connection_available():
		var ws := WebSocketPeer.new()
		ws.supported_protocols = PackedStringArray(["mqtt"])
		ws.accept_stream(server.take_connection())
		clients.append({"ws": ws, "buf": PackedByteArray(), "topics": []})
	for c in clients.duplicate():
		var ws: WebSocketPeer = c["ws"]
		ws.poll()
		match ws.get_ready_state():
			WebSocketPeer.STATE_OPEN:
				while ws.get_available_packet_count() > 0:
					c["buf"].append_array(ws.get_packet())
				_parse(c)
			WebSocketPeer.STATE_CLOSED:
				clients.erase(c)


func _parse(c: Dictionary) -> void:
	var buf: PackedByteArray = c["buf"]
	while buf.size() >= 2:
		var mult := 1
		var length := 0
		var i := 1
		var done := false
		while i < buf.size() and i <= 4:
			var b := buf[i]
			length += (b & 0x7F) * mult
			mult *= 128
			i += 1
			if b & 0x80 == 0:
				done = true
				break
		if not done or buf.size() < i + length:
			break
		var kind := buf[0]
		var body := buf.slice(i, i + length)
		var whole := buf.slice(0, i + length)
		buf = buf.slice(i + length)
		_handle(c, kind, body, whole)
	c["buf"] = buf


func _handle(c: Dictionary, kind: int, body: PackedByteArray, whole: PackedByteArray) -> void:
	var ws: WebSocketPeer = c["ws"]
	match kind >> 4:
		1:
			ws.send(PackedByteArray([0x20, 0x02, 0x00, 0x00]))
		8:
			var tl := (body[2] << 8) | body[3]
			c["topics"].append(body.slice(4, 4 + tl).get_string_from_utf8())
			ws.send(PackedByteArray([0x90, 0x03, body[0], body[1], 0x00]))
		3:
			published += 1
			var tl2 := (body[0] << 8) | body[1]
			var topic := body.slice(2, 2 + tl2).get_string_from_utf8()
			for o in clients:
				if o["topics"].has(topic) and (o["ws"] as WebSocketPeer).get_ready_state() == WebSocketPeer.STATE_OPEN:
					(o["ws"] as WebSocketPeer).send(whole)
		12:
			ws.send(PackedByteArray([0xD0, 0x00]))
		14:
			ws.close()
