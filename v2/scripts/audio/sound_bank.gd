class_name SoundBank
extends Node
## 소리 묶음. tools/make_audio.py로 미리 합성한 효과음(행동마다 여러 변형), 환경음 고리, 배경 음악 6곡을 쓴다.
## 효과음은 SFX, 바람·비·풀벌레는 Ambience, 음악은 Music 묶음(버스)으로 나가 설정에서 따로 조절한다.

const MUSIC_FADE := 3.0

var streams := {}
var loops := {}
var music_streams := {}
var rng := RandomNumberGenerator.new()
var players: Array[AudioStreamPlayer] = []
var ambience := {}
var music_a: AudioStreamPlayer
var music_b: AudioStreamPlayer
var music_now := ""
var music_gain := 0.0


func _ready() -> void:
	rng.randomize()
	Settings.apply_audio()
	for id in SoundManifest.SFX:
		var list: Array = []
		for path in SoundManifest.SFX[id]:
			var s: Resource = load(path)
			if s != null:
				list.append(s)
		streams[id] = list
	for id in SoundManifest.LOOPS:
		var s2: AudioStreamWAV = load(SoundManifest.LOOPS[id])
		if s2 != null:
			s2.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s2.loop_begin = 0
			s2.loop_end = int(s2.get_length() * s2.mix_rate)
			loops[id] = s2
	for i in 14:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		players.append(p)
	# 2.18: 가방·지도·제작 창을 열어 게임이 멈춰도 배경음악은 계속 흐른다
	music_a = AudioStreamPlayer.new()
	music_a.bus = "Music"
	music_a.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(music_a)
	music_b = AudioStreamPlayer.new()
	music_b.bus = "Music"
	music_b.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(music_b)


func has(id: String) -> bool:
	return streams.has(id) or loops.has(id)


func _pick(id: String) -> AudioStream:
	if streams.has(id):
		var list: Array = streams[id]
		if list.is_empty():
			return null
		return list[rng.randi() % list.size()]
	return loops.get(id)


func play(id: String, volume_db: float = 0.0, pitch_jitter: float = 0.0) -> void:
	var s := _pick(id)
	if s == null:
		return
	var free: AudioStreamPlayer = null
	for p in players:
		if not p.playing:
			free = p
			break
	if free == null:
		free = players[rng.randi() % players.size()]
	free.stream = s
	free.volume_db = volume_db
	free.pitch_scale = 1.0 + rng.randf_range(-pitch_jitter, pitch_jitter)
	free.play()


func play_at(parent: Node, at: Vector3, id: String, volume_db: float = 0.0, max_distance: float = 25.0) -> void:
	var s := _pick(id)
	if s == null or parent == null or not parent.is_inside_tree():
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.bus = "SFX"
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
	p.stream = loops.get(id)
	p.bus = "SFX"
	p.volume_db = volume_db
	p.max_distance = max_distance
	p.unit_size = 3.0
	p.autoplay = true
	parent.add_child(p)
	return p


## 바람, 풀벌레, 비 같은 배경음. 음량은 월드가 시간대와 날씨에 맞춰 바꾼다.
func ambient(id: String) -> AudioStreamPlayer:
	if ambience.has(id):
		return ambience[id]
	var p := AudioStreamPlayer.new()
	p.stream = loops.get(id)
	p.bus = "Ambience"
	p.volume_db = -80.0
	p.autoplay = true
	add_child(p)
	ambience[id] = p
	return p


# ── 배경 음악 ────────────────────────────────────────

func _music_stream(id: String) -> AudioStream:
	if music_streams.has(id):
		return music_streams[id]
	var s: AudioStream = load(SoundManifest.MUSIC.get(id, ""))
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = id != "ending"
	music_streams[id] = s
	return s


## 지금 어울리는 곡: 제목 화면, 낮 숲, 밤, 모닥불 곁, 사막, 엔딩.
func pick_music(world: Node, region: String) -> String:
	if not world.playing:
		return "title"
	var s: SurvivalState = world.state
	if world.ending_shown and world.menu_open():
		return "ending"
	if s.dead:
		return ""
	if s.near_fire and (s.is_night() or s.is_dusk()):
		return "campfire"
	if s.is_night():
		return "night"
	if region == "붉은 모래 사막":
		return "desert"
	return "forest"


func update_music(world: Node, region: String) -> void:
	var want := pick_music(world, region)
	if want != music_now:
		music_now = want
		var old := music_a
		music_a = music_b
		music_b = old
		if want != "":
			music_a.stream = _music_stream(want)
			music_a.volume_db = -60.0
			music_a.play()
	var dt := get_process_delta_time()
	var target := -9.0 if music_now == "title" or music_now == "ending" else (-13.0 if music_now == "campfire" else -16.0)
	if music_now != "" and music_a.playing:
		music_a.volume_db = move_toward(music_a.volume_db, target, dt * 60.0 / MUSIC_FADE)
	if music_b.playing:
		music_b.volume_db = move_toward(music_b.volume_db, -60.0, dt * 60.0 / MUSIC_FADE)
		if music_b.volume_db <= -59.0:
			music_b.stop()
