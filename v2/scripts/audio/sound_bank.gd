class_name SoundBank
extends Node
## 효과음과 환경음을 코드로 합성한다. 음원 파일 없이 실행 파일 하나로 소리가 난다.
## 모든 소리는 22,050Hz 모노 16비트이며 시작할 때 한 번만 만든다.

const RATE := 22050

var streams := {}
var rng := RandomNumberGenerator.new()
var players: Array[AudioStreamPlayer] = []
var ambience := {}


func _ready() -> void:
	rng.seed = 2026
	_build_all()
	for i in 10:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		players.append(p)


func play(id: String, volume_db: float = 0.0, pitch_jitter: float = 0.0) -> void:
	if not streams.has(id):
		return
	var free: AudioStreamPlayer = null
	for p in players:
		if not p.playing:
			free = p
			break
	if free == null:
		free = players[0]
	free.stream = streams[id]
	free.volume_db = volume_db
	free.pitch_scale = 1.0 + rng.randf_range(-pitch_jitter, pitch_jitter)
	free.play()


func play_at(parent: Node, at: Vector3, id: String, volume_db: float = 0.0, max_distance: float = 25.0) -> void:
	if not streams.has(id) or parent == null or not parent.is_inside_tree():
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = streams[id]
	p.volume_db = volume_db
	p.max_distance = max_distance
	p.unit_size = 4.0
	p.pitch_scale = 1.0 + rng.randf_range(-0.06, 0.06)
	parent.add_child(p)
	p.global_position = at
	p.play()
	p.finished.connect(p.queue_free)


func loop_3d(parent: Node, id: String, volume_db: float, max_distance: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = streams.get(id)
	p.volume_db = volume_db
	p.max_distance = max_distance
	p.unit_size = 3.0
	p.autoplay = true
	parent.add_child(p)
	return p


## 바람, 풀벌레 같은 배경음. 음량은 월드가 시간대에 맞춰 바꾼다.
func ambient(id: String) -> AudioStreamPlayer:
	if ambience.has(id):
		return ambience[id]
	var p := AudioStreamPlayer.new()
	p.stream = streams.get(id)
	p.volume_db = -80.0
	p.autoplay = true
	add_child(p)
	ambience[id] = p
	return p


# ── 합성 ─────────────────────────────────────────────

func _build_all() -> void:
	streams["crackle"] = _loop(_crackle(3.0), 0.08)
	streams["wind"] = _loop(_wind(6.0), 0.3)
	streams["night"] = _loop(_crickets(4.0), 0.05)
	streams["whisper"] = _loop(_whisper(3.0), 0.2)
	streams["heartbeat"] = _loop(_heartbeat(), 0.01)
	WorkerThreadPool.add_task(_build_music)
	streams["step"] = _wav(_step())
	streams["chop"] = _wav(_knock(170.0, 0.28, 0.5))
	streams["tap"] = _wav(_knock(880.0, 0.12, 0.15))
	streams["hit"] = _wav(_thump())
	streams["feed"] = _wav(_whoosh(0.7, true))
	streams["swish"] = _wav(_whoosh(0.28, false))
	streams["ignite"] = _wav(_ignite())
	streams["pickup"] = _wav(_notes([1318.5, 1975.5], 0.09, 0.35, 0.3))
	streams["coin"] = _wav(_notes([1046.5, 1318.5, 1568.0, 2093.0], 0.07, 0.5, 0.28))
	streams["success"] = _wav(_notes([523.3, 659.3, 784.0, 1046.5], 0.11, 1.0, 0.35))
	streams["fail"] = _wav(_notes([392.0, 311.1], 0.18, 0.7, 0.3))
	streams["splash"] = _wav(_splash())
	streams["plop"] = _wav(_plop())
	streams["ui"] = _wav(_knock(1500.0, 0.05, 0.08))
	streams["frost"] = _wav(_frost_crack())
	streams["bellows"] = _wav(_whoosh(0.45, false))


func _wav(data: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(data.size() * 2)
	for i in data.size():
		bytes.encode_s16(i * 2, int(clampf(data[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	return w


## 끝과 처음을 겹쳐 끊김 없이 되풀이되게 만든다.
func _loop(data: PackedFloat32Array, fade_seconds: float) -> AudioStreamWAV:
	var f := int(fade_seconds * RATE)
	var n := data.size() - f
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		out[i] = data[i]
	for i in f:
		var k := float(i) / f
		out[i] = data[i] * k + data[n + i] * (1.0 - k)
	var w := _wav(out)
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = n
	return w


func _buffer(seconds: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(seconds * RATE))
	return b


func _crackle(seconds: float) -> PackedFloat32Array:
	var b := _buffer(seconds + 0.08)
	var brown := 0.0
	var low := 0.0
	for i in b.size():
		brown = clampf(brown * 0.995 + rng.randf_range(-1, 1) * 0.06, -1.0, 1.0)
		low += (brown - low) * 0.05
		b[i] = low * 0.35
	var pops := int(seconds * 14.0)
	for k in pops:
		var at := rng.randi_range(0, b.size() - 400)
		var span := rng.randi_range(40, 260)
		var amp := rng.randf_range(0.15, 0.75) * (1.0 if rng.randf() < 0.8 else 1.6)
		var prev := 0.0
		for j in span:
			var e := pow(1.0 - float(j) / span, 3.0)
			var v := rng.randf_range(-1, 1)
			b[at + j] += (v - prev) * amp * e
			prev = v
	return b


func _wind(seconds: float) -> PackedFloat32Array:
	var b := _buffer(seconds + 0.3)
	var lp := 0.0
	var lp2 := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var cut := 0.02 + 0.03 * (0.5 + 0.5 * sin(t * TAU / seconds * 2.0))
		lp += (rng.randf_range(-1, 1) - lp) * cut
		lp2 += (lp - lp2) * cut
		var amp := 0.55 + 0.45 * sin(t * TAU / seconds + 1.3)
		b[i] = lp2 * 3.2 * amp
	return b


func _crickets(seconds: float) -> PackedFloat32Array:
	var b := _buffer(seconds + 0.05)
	var t0 := 0.1
	while t0 < seconds - 0.4:
		var chirps := rng.randi_range(2, 4)
		var pitch := rng.randf_range(4100.0, 4600.0)
		var amp := rng.randf_range(0.05, 0.12)
		for c in chirps:
			var start := int((t0 + c * 0.075) * RATE)
			var span := int(0.045 * RATE)
			for j in span:
				var tt := float(j) / RATE
				var env := sin(PI * float(j) / span)
				var am := 0.5 + 0.5 * sin(tt * TAU * 60.0)
				if start + j < b.size():
					b[start + j] += sin(tt * TAU * pitch) * env * am * amp
		t0 += rng.randf_range(0.45, 1.1)
	return b


func _whisper(seconds: float) -> PackedFloat32Array:
	var b := _buffer(seconds + 0.2)
	var hp_prev := 0.0
	var hp := 0.0
	var lfo := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var n := rng.randf_range(-1, 1)
		hp = 0.92 * (hp + n - hp_prev)
		hp_prev = n
		lfo += (rng.randf_range(-1, 1) * 2.0 - lfo) * 0.0008
		var breath := clampf(0.4 + lfo + 0.35 * sin(t * TAU * 0.7), 0.0, 1.0)
		var tone := sin(t * TAU * (196.0 + 6.0 * sin(t * TAU * 3.0))) * 0.06
		b[i] = hp * 0.22 * breath + tone * breath
	return b


func _heartbeat() -> PackedFloat32Array:
	var b := _buffer(0.92)
	for beat in [0.0, 0.26]:
		var start := int(beat * RATE)
		for j in int(0.16 * RATE):
			var tt := float(j) / RATE
			var e := exp(-tt * 28.0)
			b[start + j] += sin(tt * TAU * (70.0 - tt * 120.0)) * e * (0.9 if beat == 0.0 else 0.65)
	return b


func _build_music() -> void:
	var data := _music(19.2)
	call_deferred("_music_ready", data)


func _music_ready(data: PackedFloat32Array) -> void:
	streams["music"] = _loop(data, 0.05)
	if ambience.has("music"):
		var p: AudioStreamPlayer = ambience["music"]
		p.stream = streams["music"]
		p.play()


## 기타처럼 퉁기는 소리(카플러스-스트롱)로 오음계 선율을 만든다. 타이틀과 모닥불 곁에서 흐른다.
## 작업 스레드에서 만들므로 공용 난수 대신 자체 난수를 쓴다.
func _music(seconds: float) -> PackedFloat32Array:
	var b := _buffer(seconds + 0.05)
	var hz := [196.0, 220.0, 246.9, 293.7, 329.6, 392.0, 440.0, 493.9, 587.3]
	var beat := 0.4
	var chords := [[0, 2, 4], [1, 3, 5], [0, 3, 5], [2, 4, 6]]
	var steps := int(seconds / beat)
	var melody_rng := RandomNumberGenerator.new()
	melody_rng.seed = 1606
	var note := 4
	for s in steps:
		var chord: Array = chords[int(s / 8.0) % chords.size()]
		if s % 8 == 0:
			for k in chord:
				_pluck(b, s * beat + 0.02 * k, hz[k] * 0.5, 0.16, 0.996, melody_rng)
		if s % 2 == 0 or melody_rng.randf() < 0.35:
			note = clampi(note + melody_rng.randi_range(-2, 2), 2, hz.size() - 1)
			if melody_rng.randf() < 0.5:
				note = chord[melody_rng.randi_range(0, 2)] + 2
			_pluck(b, s * beat, hz[clampi(note, 0, hz.size() - 1)], 0.2, 0.994, melody_rng)
	return b


func _pluck(b: PackedFloat32Array, at: float, freq: float, amp: float, decay: float, r: RandomNumberGenerator) -> void:
	var period := int(RATE / freq)
	var ring := PackedFloat32Array()
	ring.resize(period)
	for i in period:
		ring[i] = r.randf_range(-1, 1)
	var start := int(at * RATE)
	var length := mini(int(1.8 * RATE), b.size() - start)
	var idx := 0
	for j in length:
		var nxt := (idx + 1) % period
		var v := (ring[idx] + ring[nxt]) * 0.5 * decay
		ring[idx] = v
		idx = nxt
		var attack := minf(1.0, float(j) / 60.0)
		b[start + j] += v * amp * attack


func _step() -> PackedFloat32Array:
	var b := _buffer(0.13)
	var lp := 0.0
	for i in b.size():
		var t := float(i) / RATE
		lp += (rng.randf_range(-1, 1) - lp) * 0.25
		b[i] = lp * exp(-t * 38.0) * 0.9
	return b


func _knock(freq: float, seconds: float, noise: float) -> PackedFloat32Array:
	var b := _buffer(seconds)
	for i in b.size():
		var t := float(i) / RATE
		var e := exp(-t * 30.0)
		b[i] = (sin(t * TAU * freq) * 0.6 + sin(t * TAU * freq * 2.03) * 0.25) * e
		b[i] += rng.randf_range(-1, 1) * noise * exp(-t * 160.0)
	return b


func _thump() -> PackedFloat32Array:
	var b := _buffer(0.22)
	var lp := 0.0
	for i in b.size():
		var t := float(i) / RATE
		lp += (rng.randf_range(-1, 1) - lp) * 0.2
		b[i] = sin(t * TAU * (130.0 - t * 300.0)) * exp(-t * 18.0) * 0.8 + lp * exp(-t * 40.0) * 0.5
	return b


func _whoosh(seconds: float, crackle: bool) -> PackedFloat32Array:
	var b := _buffer(seconds)
	var lp := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var u := t / seconds
		var cut := 0.03 + 0.25 * u
		lp += (rng.randf_range(-1, 1) - lp) * cut
		b[i] = lp * sin(PI * u) * 1.4
		if crackle and rng.randf() < 0.002:
			b[i] += rng.randf_range(-0.8, 0.8)
	return b


func _ignite() -> PackedFloat32Array:
	var b := _whoosh(1.0, true)
	for i in b.size():
		var t := float(i) / RATE
		b[i] += sin(t * TAU * (80.0 + t * 40.0)) * exp(-t * 4.0) * 0.4
	return b


func _notes(freqs: Array, gap: float, seconds: float, amp: float) -> PackedFloat32Array:
	var b := _buffer(seconds)
	for k in freqs.size():
		var start := int(k * gap * RATE)
		for j in b.size() - start:
			var t := float(j) / RATE
			var e := minf(1.0, t * 200.0) * exp(-t * 6.0)
			var f: float = freqs[k]
			b[start + j] += (sin(t * TAU * f) + 0.3 * sin(t * TAU * f * 2.0)) * e * amp
	return b


func _splash() -> PackedFloat32Array:
	var b := _buffer(0.55)
	var prev := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var n := rng.randf_range(-1, 1)
		b[i] = (n - prev * 0.6) * exp(-t * 9.0) * 0.5
		prev = n
	return b


func _plop() -> PackedFloat32Array:
	var b := _buffer(0.16)
	var phase := 0.0
	for i in b.size():
		var t := float(i) / RATE
		phase += TAU * (650.0 - t * 2800.0) / RATE
		b[i] = sin(phase) * exp(-t * 22.0) * 0.7
	return b


func _frost_crack() -> PackedFloat32Array:
	var b := _buffer(0.4)
	var prev := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var n := rng.randf_range(-1, 1)
		b[i] = (n - prev) * exp(-t * 14.0) * 0.45 + sin(t * TAU * 2600.0) * exp(-t * 30.0) * 0.2
		prev = n
	return b
