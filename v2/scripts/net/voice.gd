extends Node
## 2.17 함께하기 음성 대화(무료, 서버 없이, Godot 기본 기능만).
## 마이크(AudioStreamMicrophone) → 소리 잡기(AudioEffectCapture, 소리 나지 않는 버스) → 16kHz 한 줄 → ADPCM(약 64kbps)
## → 이미 열린 ENet 연결(net.gd의 voice_pkt, 방장이 다른 사람에게 다시 보낸다) → 사람마다 AudioStreamGenerator로 재생.
## 기본은 {voice}를 누르는 동안 말하기. {mic_toggle}이나 메뉴 버튼으로 '마이크 계속 켜기'(말소리가 들릴 때만 보낸다).
## 사람마다 음량(0~200%)과 음소거, 전체 음량, 가까운 사람 더 크게를 고를 수 있다. 메아리 지우기는 없어서 헤드셋을 권한다.

const MIC_BUS := "VoiceMic"

var net: Node
var world: Node
var mic_player: AudioStreamPlayer
var capture: AudioEffectCapture
var mic_on := false
## 2.18: Godot 4.5+의 마이크 직접 읽기(AudioServer.get_input_frames)를 쓰는 중.
## 예전 방식(AudioStreamMicrophone → 소리 버스 → AudioEffectCapture)은 마이크와 스피커 시계가 조금씩 어긋나
## 켜 둔 시간만큼 지연이 쌓였다(2.17에서 목소리가 점점 늦게 들리던 원인). 직접 읽을 수 없을 때만 예전 방식을 쓴다.
var direct := false
## 메뉴의 마이크 시험(혼자서도 소리 크기를 본다)
var testing := false
## 지금 내 목소리를 보내는 중
var sending := false
## 내 마이크 소리 크기(0~1, 화면 막대)
var level := 0.0
var _carry := {"pos": 0.0, "sum": 0.0, "cnt": 0}
var _pending := PackedFloat32Array()
var _enc := [0, 0]
var _hang := 0.0
var _since_release := 1.0e9
## 말하는 사람 peer → {"player", "pb", "last"(ms), "level"}
var speakers := {}
## 검사·화면용 수
var sent := 0
var received := 0


func _process(delta: float) -> void:
	if net != null:
		world = net.world
	var online: bool = net != null and net.is_online()
	if not online and not testing:
		if mic_on:
			stop_mic()
		if not speakers.is_empty():
			clear_speakers()
		sending = false
		return
	# 2.18: 끄기면 마이크를 열지 않는다. 누르고 말하기는 처음 누를 때 열고, 2.19부터는 뗀 뒤에도 잠시(PTT_WARM) 열어 두어
	# 다음에 누를 때 첫마디가 잘리지 않게 한다(누르지 않는 동안 읽은 소리는 보내지 않고 버린다).
	var held := ptt_held()
	_since_release = 0.0 if held else _since_release + delta
	if testing or VoiceRules.mic_wanted(Settings.mic_mode, held, _since_release):
		start_mic()
		_read_mic(delta)
	elif mic_on:
		stop_mic()
	else:
		sending = false
		level *= pow(0.02, delta)
	if online:
		_update_speakers()


# ── 마이크 ───────────────────────────────────────────

func input_ready() -> bool:
	return bool(ProjectSettings.get_setting("audio/driver/enable_input", false))


func start_mic() -> void:
	if mic_on or not input_ready():
		return
	apply_device()
	if AudioServer.set_input_device_active(true) == OK:
		direct = true
		# 켜기 전에 쌓여 있던 것은 버린다
		_discard_input(AudioServer.get_input_frames_available())
		mic_on = true
		return
	direct = false
	var idx := AudioServer.get_bus_index(MIC_BUS)
	if idx < 0:
		AudioServer.add_bus()
		idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, MIC_BUS)
		var cap := AudioEffectCapture.new()
		cap.buffer_length = 0.5
		AudioServer.add_bus_effect(idx, cap)
		# 소리는 잡기만 하고 내 스피커로는 내보내지 않는다
		AudioServer.set_bus_mute(idx, true)
	capture = AudioServer.get_bus_effect(idx, 0) as AudioEffectCapture
	if mic_player == null:
		mic_player = AudioStreamPlayer.new()
		mic_player.stream = AudioStreamMicrophone.new()
		mic_player.bus = MIC_BUS
		add_child(mic_player)
	mic_player.play()
	if capture != null:
		capture.clear_buffer()
	mic_on = true


func stop_mic() -> void:
	if direct:
		AudioServer.set_input_device_active(false)
		direct = false
	if mic_player != null:
		mic_player.stop()
	mic_on = false
	sending = false
	level = 0.0
	_pending.clear()


func apply_device() -> void:
	var list := AudioServer.get_input_device_list()
	AudioServer.input_device = Settings.mic_device if Settings.mic_device in list else "Default"


## 누르고 말하기 키를 누르고 있나(글을 쓰는 중이면 아니다)
func ptt_held() -> bool:
	if not InputMap.has_action("voice") or not Input.is_action_pressed("voice"):
		return false
	var focus := get_viewport().gui_get_focus_owner() if get_viewport() != null else null
	if focus is LineEdit or focus is TextEdit:
		return false
	if world != null and world.has_method("chatting") and world.chatting():
		return false
	return true


func _discard_input(frames: int) -> void:
	if frames > 0:
		AudioServer.get_input_frames(frames)


func _read_mic(delta: float) -> void:
	var buf := PackedVector2Array()
	var rate := AudioServer.get_mix_rate()
	if direct:
		# 마이크 표본을 바로 읽는다. 화면이 멈췄다 풀려 많이 쌓였으면 오래된 것은 버리고 최근 것만 보낸다.
		rate = AudioServer.get_input_mix_rate()
		if rate <= 0.0:
			rate = AudioServer.get_mix_rate()
		var waiting := AudioServer.get_input_frames_available()
		var skip := VoiceRules.mic_skip(waiting, rate)
		_discard_input(skip)
		if waiting - skip > 0:
			buf = AudioServer.get_input_frames(waiting - skip)
	elif capture != null:
		var avail := capture.get_frames_available()
		if avail > 0:
			buf = capture.get_buffer(avail)
	else:
		return
	if not buf.is_empty():
		var mono := VoiceRules.downmix(buf, rate / float(VoiceRules.RATE), _carry)
		var lv := VoiceRules.level(mono)
		level = maxf(lv, level * pow(0.02, delta))
		_pending.append_array(mono)
	else:
		level *= pow(0.02, delta)
	var r := VoiceRules.should_send(Settings.mic_mode, ptt_held(), level, _hang, delta, Settings.mic_gate)
	sending = bool(r[0]) and net != null and net.is_online()
	_hang = float(r[1])
	while _pending.size() >= VoiceRules.PACKET:
		var chunk := _pending.slice(0, VoiceRules.PACKET)
		_pending = _pending.slice(VoiceRules.PACKET)
		if sending:
			send_samples(VoiceRules.to_int16(chunk))
	# 오래 밀리면 버린다
	if _pending.size() > VoiceRules.PACKET * 4:
		_pending = _pending.slice(_pending.size() - VoiceRules.PACKET)


## 표본 묶음을 보낸다(검사에서도 직접 부른다)
func send_samples(s: PackedInt32Array) -> void:
	var pkt := Adpcm.encode(s, _enc)
	net.send_voice(pkt)
	sent += 1


## 마이크 방식 돌리기(N): 누르고 말하기 → 계속 켜기 → 끄기
func toggle_open() -> void:
	Settings.mic_mode = VoiceRules.next_mode(Settings.mic_mode)
	Settings.save_settings()
	if world != null:
		world.state.note(mode_line())


func mode_line() -> String:
	if Settings.mic_mode == "off":
		return "마이크 꺼짐 · 내 소리는 보내지 않아요 (%s로 누르고 말하기)" % Controls.key_label("mic_toggle")
	if Settings.mic_mode == "open":
		return "마이크 계속 켜짐 · 말소리가 들릴 때 보내요 (%s로 마이크 끄기)" % Controls.key_label("mic_toggle")
	return "누르고 말하기 · %s 누르는 동안 보내요 (%s로 계속 켜기)" % [Controls.key_label("voice"), Controls.key_label("mic_toggle")]


# ── 듣기 ─────────────────────────────────────────────

func _speaker(id: int) -> Dictionary:
	if speakers.has(id) and is_instance_valid(speakers[id].player):
		return speakers[id]
	var p := AudioStreamPlayer.new()
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = VoiceRules.RATE
	gen.buffer_length = VoiceRules.BUFFER
	p.stream = gen
	p.bus = "Master"
	add_child(p)
	p.play()
	var pb: AudioStreamGeneratorPlayback = p.get_stream_playback()
	# 대기열 크기: 엔진이 2의 거듭제곱으로 잡으므로 비었을 때 넣을 수 있는 수로 잰다
	var cap: int = pb.get_frames_available() if pb != null else int(VoiceRules.BUFFER * VoiceRules.RATE)
	var sp := {"player": p, "pb": pb, "cap": cap, "last": -100000, "level": 0.0, "dropped": 0}
	speakers[id] = sp
	return sp


## 동료의 소리 묶음을 받는다
func receive(id: int, pkt: PackedByteArray) -> void:
	received += 1
	var samples := Adpcm.decode(pkt)
	if samples.is_empty():
		return
	var sp := _speaker(id)
	var now := Time.get_ticks_msec()
	var restart: bool = now - int(sp.last) > 300
	sp.last = now
	sp.level = VoiceRules.level_int(samples)
	if Settings.is_muted(_name(id)):
		return
	var pb: AudioStreamGeneratorPlayback = sp.pb
	if pb == null:
		return
	var queued: int = maxi(0, int(sp.cap) - pb.get_frames_available())
	# 2.18: 밀렸으면 말 사이 조용한 묶음부터 버려 지연을 따라잡는다(너무 밀렸으면 무엇이든)
	if not VoiceRules.keep_packet(float(queued) / VoiceRules.RATE, float(sp.level)):
		sp.dropped = int(sp.dropped) + 1
		return
	var pad := 0.0
	if restart:
		pad = VoiceRules.PREBUFFER
	elif queued < int(VoiceRules.LOW_WATER * VoiceRules.RATE):
		# 말하는 도중 대기열이 바닥났다(묶음이 늦게 왔다): 짧게 쉬어 여유를 다시 만든다
		pad = VoiceRules.REFILL
	if pad > 0.0:
		var hush := PackedVector2Array()
		hush.resize(int(pad * VoiceRules.RATE))
		pb.push_buffer(hush)
	if pb.can_push_buffer(samples.size()):
		pb.push_buffer(VoiceRules.to_frames(samples))


func _name(id: int) -> String:
	return net._name_of(id) if net != null else "동료"


## 말하는 중인가(최근 0.3초 안에 소리가 왔다)
func speaking(id: int) -> bool:
	return speakers.has(id) and Time.get_ticks_msec() - int(speakers[id].last) < 300


func _update_speakers() -> void:
	var me: Vector3 = world.player_position() if world != null and world.player != null else Vector3.ZERO
	for id in speakers.keys():
		var sp: Dictionary = speakers[id]
		if not is_instance_valid(sp.player):
			speakers.erase(id)
			continue
		var dist := 0.0
		if net.mates.has(id) and is_instance_valid(net.mates[id]):
			dist = me.distance_to(net.mates[id].global_position)
		elif not net.names.has(id):
			# 떠난 사람
			sp.player.queue_free()
			speakers.erase(id)
			continue
		var nm := _name(id)
		var g := VoiceRules.gain(Settings.voice_volume, Settings.voice_of(nm), dist, Settings.voice_near, Settings.is_muted(nm))
		sp.player.volume_db = linear_to_db(maxf(g, 0.0001))
		if net.mates.has(id) and is_instance_valid(net.mates[id]):
			net.mates[id].talking = speaking(id) and not Settings.is_muted(nm)


func clear_speakers() -> void:
	for id in speakers:
		if is_instance_valid(speakers[id].player):
			speakers[id].player.queue_free()
	speakers.clear()
