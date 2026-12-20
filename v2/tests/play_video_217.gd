extends "res://tests/trailer_video.gd"
## 2.17 플레이 영상(30초). 출시 영상(trailer_video.gd)과 같은 박자·음악 틀에, 2.12~2.17에서 생긴 것을 담는다.
## 함께하는 동료 둘(날쌘수달, 졸린부엉이)은 실제 접속 대신 아바타를 세워 대본대로 움직인다.
##   python3 tools/make_trailer.py render /tmp/play217 godot res://tests/play_video_217.gd
##   python3 tools/make_trailer.py build /tmp/play217 EmberGrove2_17_play_30s.mp4
## 박자(100bpm, 한 박 18프레임):
##   0 꺼진 불씨 → 4 제목 → 7 함께하기(이름표·채팅) → 11 음성 대화(말하는 사람, 사람별 음량)
##   15 함께 집 짓기 → 19 화덕·침대·보관 상자 → 23 비 오는 밭·울타리·토끼 → 27 지도의 동료
##   31 덤비는 벌꿀오소리 → 35 서로 공격 → 38 밤의 서리귀 → 42 함께 봉화대 → 46 끝 화면 → 50

const OTTER := 2
const OWL := 3
const MATES := {2: ["날쌘수달", "saemi"], 3: ["졸린부엉이", "hangyeol"], 4: ["반짝이", "dodam"], 5: ["Maple", "saemi"]}

var home: Node
var talk := {}


func _run() -> void:
	end_tagline = "친구와 함께, 등불 속 마지막 불씨를 지켜라"
	end_foot = "개발 중인 화면입니다 · 2.17"
	beacon_line = "함께 봉화대에 불을 옮겨라"
	var s: SurvivalState = world.state
	Settings.show_tutorial = false
	Settings.music = 0.0
	Settings.nickname = "불씨지기"
	Settings.pvp = true
	world.menu.hide_all()
	world.start_game(false)
	world.weather.events.clear()
	world.weather.rain = 0.0
	Settings.apply_audio()
	cine = Camera3D.new()
	cine.fov = 55.0
	cine.far = 1500.0
	world.add_child(cine)
	await _hook(s)
	_join()
	await _together(s)
	await _voice(s)
	await _build(s)
	await _home(s)
	await _farm(s)
	await _map(s)
	await _badger(s)
	await _pvp(s)
	await _night_home(s)
	await _beacon_together(s)


# ── 동료 아바타 ─────────────────────────────────────────

## 방장으로 함께하는 숲을 연 것처럼 둔다(실제 연결은 없다). 동료 넷 중 둘이 화면에 나온다.
func _join() -> void:
	var n: Node = world.net
	n.role = "host"
	n.transport = "lan"
	n.pvp = true
	n.names = {1: "불씨지기"}
	n.slots = {1: 0}
	var k := 1
	for id in MATES:
		n.names[id] = MATES[id][0]
		n.slots[id] = k
		k += 1
	for id in MATES:
		var a: Node3D = n._avatar(id)
		a.set_character(MATES[id][1])
		a.ember = 80.0
	n._refresh_tags()
	# 화면 밖 동료 둘은 멀리 둔다(지도에만 보인다).
	_put(4, Vector3(250, 0, 170), 0.6)
	_put(5, Vector3(-280, 0, -130), 2.2)


func _mate(id: int) -> Node3D:
	return world.net.mates[id]


## 동료를 p(땅 높이로 맞춤)에 바로 세운다
func _put(id: int, p: Vector3, yaw: float) -> void:
	var a := _mate(id)
	var q := Vector3(p.x, world.terrain.height_at(p.x, p.z), p.z)
	a.target = q
	a.global_position = q
	a.target_yaw = yaw
	a.rotation.y = yaw
	a.placed = true
	a.dead = false


## 동료가 to를 바라보게(플레이어와 같은 방향 계산)
func _face(id: int, to: Vector3) -> void:
	var a := _mate(id)
	var d := to - a.global_position
	a.target_yaw = atan2(-d.x, -d.z)


## 동료를 dir 쪽으로 speed m/s만큼 걷게 한다(한 프레임)
func _walk(id: int, dir: Vector3, speed: float) -> void:
	var a := _mate(id)
	var q: Vector3 = a.target + dir.normalized() * speed / FPS
	q.y = world.terrain.height_at(q.x, q.z)
	a.target = q
	a.target_yaw = atan2(-dir.x, -dir.z)


func _yaw_to(from: Vector3, to: Vector3) -> float:
	var d := to - from
	return atan2(-d.x, -d.z)


## 말하는 중 표시: 말하는 동안 매 프레임 '마지막으로 받은 때'를 지금으로 둔다(소리는 보내지 않는다)
func _speak() -> void:
	var v: Node = world.net.voice
	for id in talk:
		if talk[id]:
			var sp: Dictionary = v._speaker(id)
			sp.last = Time.get_ticks_msec()
			sp.level = 0.3
	v.level = 0.06


func frames(n: int) -> void:
	for i in n:
		if not talk.is_empty():
			_speak()
		if end_on:
			for id in world.net.mates:
				var m: Node3D = world.net.mates[id]
				if is_instance_valid(m) and m.tag.visible:
					m.tag.visible = false
		await super.frames(1)


# ── 7~11박: 함께하기. 동료 이름표와 채팅 ──────────────────

func _together(s: SurvivalState) -> void:
	_clear_notes()
	world.hud.visible = true
	world.player.select("hand")
	var fire: Vector3 = world.plan["fire"]
	var stand := fire + Vector3(-1.0, 0, 11.0)
	place(stand, 250.0, 84.0)
	var dir := (fire - stand)
	dir.y = 0.0
	dir = dir.normalized()
	var side := Vector3(-dir.z, 0, dir.x)
	_put(OTTER, stand + dir * 2.4 - side * 1.2, atan2(-dir.x, -dir.z))
	_put(OWL, stand + dir * 3.1 + side * 1.4, atan2(-dir.x, -dir.z))
	look_at_point(stand + dir * 8.0 + Vector3(0, 1.2, 0))
	world.chat.clear()
	await frames(12)
	var c: Node = world.chat
	var n: Node = world.net
	var step := func(i: int) -> void:
		if i == 2:
			say("친구와 함께 · 최대 8명")
		elif i == 4 * BEAT - 6:
			unsay()
		if i == 4:
			c.system("날쌘수달님이 숲에 들어왔습니다")
		elif i == 16:
			c.add("날쌘수달", "같이 집 지어요!", "mate", n.color_of(OTTER))
		elif i == 34:
			c.add("졸린부엉이", "통나무는 제가 모을게요", "mate", n.color_of(OWL))
		elif i == 54:
			c.add("불씨지기", "좋아요, 저는 돌 캘게요", "me", n.color_of(1))
		# 앞서 걷다가 돌아서서 나를 본다
		if i < 40:
			_walk(OTTER, dir.rotated(Vector3.UP, 0.25), 1.5)
			_walk(OWL, dir.rotated(Vector3.UP, -0.2), 1.4)
		else:
			_face(OTTER, world.player.global_position)
			_face(OWL, world.player.global_position)
		var mid: Vector3 = (_mate(OTTER).global_position + _mate(OWL).global_position) * 0.5
		_ease_look(mid + Vector3(0, 1.1, 0), 0.06)
	await shoot(4 * BEAT, step)


# ── 11~15박: 음성 대화. 말하는 사람 표시와 사람별 음량 ─────

func _voice(s: SurvivalState) -> void:
	_clear_notes()
	Settings.mic_mode = "open"
	Settings.voice_people = {"졸린부엉이": 1.4}
	Settings.voice_muted = {}
	world.net.voice._hang = 100.0
	var p: Vector3 = world.player.global_position
	_face(OTTER, p)
	_face(OWL, p)
	var step := func(i: int) -> void:
		if i == 2:
			say("목소리로 이야기하고 · V 누르고 말하기")
		elif i == 2 * BEAT - 4:
			unsay()
		elif i == 2 * BEAT + 4:
			say("사람마다 음량 · 음소거", true)
		elif i == 4 * BEAT - 6:
			unsay()
		talk[OTTER] = i < 26 or (i > 44 and i < 64)
		talk[OWL] = i > 16 and i < 50
		if i == 2 * BEAT:
			world.menu.show_people()
		var mid: Vector3 = (_mate(OTTER).global_position + _mate(OWL).global_position) * 0.5
		_ease_look(mid + Vector3(0, 1.3, 0), 0.08)
	await shoot(4 * BEAT, step)
	world.menu.resume()
	talk.clear()
	world.net.voice.clear_speakers()
	for id in [OTTER, OWL]:
		_mate(id).talking = false
	Settings.mic_mode = "ptt"
	Settings.voice_people = {}
	world.chat.clear()


# ── 15~19박: 함께 집 짓기 ────────────────────────────────

func _build(s: SurvivalState) -> void:
	_clear_notes()
	var site := _find_spot(func(v: Vector3) -> bool:
		return world.terrain.forest_at(v.x, v.z) < 0.08 and world.terrain.desert_at(v.x, v.z) < 0.25 \
			and world.terrain.normal_at(v.x, v.z).y > 0.985 and world.forest.trees_near(v, 15.0).is_empty() \
			and not world.terrain.is_water(v.x, v.z), 40.0, 220.0)
	site.y = world.terrain.height_at(site.x, site.z)
	place(site + Vector3(0, 0, -14), 300.0, 84.0)
	home = world.builds.add_house(site, 0.0, 1, false)
	var eye: Vector3 = home.to_global(Vector3(2.2, 0, -Cabin.HALF - 6.0))
	place(eye, 300.0, 84.0)
	world.player.select("hand")
	_put(OTTER, home.to_global(Vector3(-Cabin.HALF - 1.1, 0, -1.2)), 0.0)
	_face(OTTER, home.global_position)
	_put(OWL, home.to_global(Vector3(Cabin.HALF + 0.6, 0, -Cabin.HALF - 1.4)), 0.0)
	_face(OWL, home.global_position)
	look_at_point(home.global_position + Vector3(0, 1.0, 0))
	world.state.grant({"log": 20, "branch": 40, "rock": 30, "fiber": 20})
	await frames(16)
	keep_notes = true
	var step := func(i: int) -> void:
		if i == 2:
			say("가지와 돌로 함께 집을 짓고")
		elif i == 4 * BEAT - 6:
			unsay()
		if i == 8 or i == 28 or i == 48:
			world.state.notes.clear()
			world.hud.notes.clear()
			world.builds.raise(home)
		_ease_look(home.global_position + Vector3(0, 1.0 + 0.012 * i, 0), 0.1)
	await shoot(4 * BEAT, step)
	keep_notes = false
	print("집 짓기: %d단계" % home.stage)


# ── 19~23박: 화덕·침대·보관 상자 ─────────────────────────

func _home(s: SurvivalState) -> void:
	_clear_notes()
	var b: Node = world.builds
	b.furnish("hearth", home, 90.0)
	b.furnish("bed", home)
	var chest: Node = b.add_chest(home.slot(Vector3(-1.7, 0, -0.4)), PI * 0.5,
		{"log": 12, "rock": 30, "meat": 4, "fiber": 9, "carrot": 6, "fish": 3})
	world.state.home = home.bed_body.global_position
	var eye: Vector3 = home.slot(Vector3(0.2, 0, -1.9))
	place(eye, SurvivalState.DAY_SECONDS + 80.0, 84.0)
	world.player.global_position = eye + Vector3(0, 0.1, 0)
	# 졸린부엉이는 안쪽 벽 가운데서 화덕 불을 쬔다(화덕을 가리지 않게)
	_put(OWL, home.slot(Vector3(0.5, 0, 2.0)), 0.0)
	_face(OWL, home.slot(Building.HEARTH_SLOT))
	_put(OTTER, home.to_global(Vector3(-Cabin.HALF - 3.0, 0, -6.0)), 0.0)
	await frames(3)
	var a: Vector3 = home.slot(Building.HEARTH_SLOT + Vector3(0.3, 0.6, -0.2))
	var z: Vector3 = home.slot(Building.BED_SLOT + Vector3(-0.5, 0.4, 0.0))
	var to: Vector3 = a - world.player.camera.global_position
	world.player.rotation.y = atan2(-to.x, -to.z)
	world.player.camera.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
	await frames(24)
	var step := func(i: int) -> void:
		if i == 2:
			say("화덕 · 침대 · 보관 상자로 집을 꾸미고")
		elif i == 36:
			unsay()
		elif i == 44:
			say("화덕 · 침대 · 보관 상자로 집을 꾸미고", true)
		elif i == 4 * BEAT - 6:
			unsay()
		if i < 42:
			var k := smoothstep(0.0, 1.0, float(i) / 40.0)
			_ease_look(a.lerp(z, k), 0.2)
		elif i == 42:
			world.menu.show_chest(chest)
	await shoot(4 * BEAT, step)
	world.menu.resume()


# ── 23~27박: 비 오는 밭, 울타리, 토끼 ────────────────────

func _farm(s: SurvivalState) -> void:
	_clear_notes()
	var b: Node = world.builds
	var pa: Vector3 = home.to_global(Vector3(-1.7, 0, -Cabin.HALF - 4.2))
	pa.y = world.terrain.height_at(pa.x, pa.z)
	var pb: Vector3 = home.to_global(Vector3(1.7, 0, -Cabin.HALF - 4.2))
	pb.y = world.terrain.height_at(pb.x, pb.z)
	var clock := 330.0
	var fenced: Node = b.add_plot(pa, 0.0, "corn", clock - Farming.grow_seconds("corn") * 0.12)
	b.furnish("fence", fenced)
	var open: Node = b.add_plot(pb, 0.0, "pumpkin", clock - Farming.grow_seconds("pumpkin") * 0.55)
	var eye: Vector3 = home.to_global(Vector3(-0.6, 0, -Cabin.HALF - 10.0))
	place(eye, clock, 84.0)
	_put(OTTER, home.to_global(Vector3(-3.6, 0, -Cabin.HALF - 3.2)), 0.0)
	_face(OTTER, pa)
	_put(OWL, home.to_global(Vector3(5.0, 0, -Cabin.HALF - 8.0)), 0.0)
	_face(OWL, pb)
	for an in world.animals.get_children():
		if an.global_position.distance_to(pb) < 40.0:
			an.queue_free()
	var bun: Node = world.spawner.spawn_animal("rabbit", pb + home.global_transform.basis * Vector3(3.2, 0, -1.6))
	world.weather.forced = {"rain": 1.0}
	world.weather.rain = 1.0
	look_at_point(home.to_global(Vector3(0, 0.6, -Cabin.HALF - 4.0)))
	await frames(20)
	# 토끼가 사람 곁 밭을 피하는 규칙(_pests)은 이 장면 동안 멈추고, 닿으면 직접 갉아먹게 한다.
	world.builds._pest_t = 999.0
	bun.lure_to(pb)
	var grow: float = Farming.grow_seconds("corn") * 0.75 / float(4 * BEAT)
	var box := {"bun": bun, "ate": false}
	var step := func(i: int) -> void:
		world.weather.rain = 1.0
		if i == 2:
			say("비가 오면 쑥쑥 · 울타리로 토끼를 막고")
		elif i == 4 * BEAT - 6:
			unsay()
		fenced.planted -= grow
		if i % 6 == 0:
			fenced._refresh()
		var r: Node = box["bun"] if is_instance_valid(box["bun"]) else null
		if r != null and not box["ate"] and r.global_position.distance_to(pb) < 1.3:
			box["ate"] = true
			b.nibble(open)
	await shoot(4 * BEAT, step)
	world.weather.forced = {}
	world.weather.rain = 0.0
	world.builds._pest_t = 1.0
	print("밭: 옥수수 %.2f, 토끼 갉아먹음 %s" % [fenced.growth(), str(box["ate"])])


# ── 27~31박: 지도에서 동료 자리 ──────────────────────────

func _map(s: SurvivalState) -> void:
	_clear_notes()
	world.fog.fill(Color(1, 1, 1))
	world.fog_dirty = true
	_mate(OWL).dead = false
	world.menu.show_map()
	await frames(4)
	var step := func(i: int) -> void:
		if i == 2:
			say("지도에서 서로의 자리를 보고", true)
		elif i == 4 * BEAT - 6:
			unsay()
	await shoot(4 * BEAT, step)
	world.menu.resume()


# ── 31~35박: 덤비는 벌꿀오소리에 함께 맞선다 ─────────────

func _field() -> Vector3:
	return _find_spot(func(v: Vector3) -> bool:
		return world.terrain.forest_at(v.x, v.z) < 0.25 and world.terrain.desert_at(v.x, v.z) < 0.1 \
			and world.terrain.normal_at(v.x, v.z).y > 0.97 and not world.terrain.is_water(v.x, v.z) \
			and world.forest.trees_near(v, 10.0).size() < 2, 40.0, 160.0)


func _badger(s: SurvivalState) -> void:
	_clear_notes()
	world.player.select("axe")
	s.tools["axe"] = true
	var field := _field()
	for an in world.animals.get_children():
		if an.global_position.distance_to(field) < 40.0:
			an.queue_free()
	for f in world.birds.get_children():
		if f.global_position.distance_to(field) < 60.0:
			f.queue_free()
	var dir := Vector3(0.6, 0, -0.8).normalized()
	var side := Vector3(-dir.z, 0, dir.x)
	place(field, 330.0, 84.0)
	_put(OTTER, field + side * 1.9 - dir * 0.8, 0.0)
	_face(OTTER, field + dir * 6.0)
	_put(OWL, field - side * 2.4 - dir * 1.6, 0.0)
	_face(OWL, field + dir * 6.0)
	var at := field + dir * 5.8 + side * 0.4
	at.y = world.terrain.height_at(at.x, at.z)
	var bad: Node = world.spawner.spawn_animal("badger", at)
	bad.rotation.y = atan2(-dir.x, -dir.z) + PI
	look_at_point(at + Vector3(0, 0.3, 0))
	await frames(6)
	var box := {"a": bad, "hit": false}
	var step := func(i: int) -> void:
		if i == 2:
			say("덤비는 짐승에 함께 맞서고")
		elif i == 4 * BEAT - 6:
			unsay()
		var a: Node = box["a"] if is_instance_valid(box["a"]) else null
		if a == null:
			return
		_ease_look(a.global_position + Vector3(0, 0.35, 0), 0.3)
		var d: float = a.global_position.distance_to(world.player.global_position)
		if not box["hit"] and (d < 1.9 and i > 20 or i == 3 * BEAT):
			box["hit"] = true
			_swing()
			if a.flee_timer <= 0.0:
				world.player.cooldown = 0.0
				world.interact._strike(a)
	await shoot(4 * BEAT, step)
	print("벌꿀오소리: 맞힘 %s" % str(box["hit"]))
	s.life = maxf(s.life, 80.0)


# ── 35~38박: 서로 공격(켠 숲에서만) ──────────────────────

func _pvp(s: SurvivalState) -> void:
	_clear_notes()
	world.player.select("axe")
	var p: Vector3 = world.player.global_position
	var fwd: Vector3 = -world.player.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var spot: Vector3 = p + fwd * 2.3
	_put(OTTER, spot, _yaw_to(spot, p))
	_put(OWL, p + fwd * 5.5 + Vector3(-fwd.z, 0, fwd.x) * 2.6, 0.0)
	_face(OWL, spot)
	look_at_point(spot + Vector3(0, 1.4, 0))
	await frames(6)
	keep_notes = true
	var a := _mate(OTTER)
	var step := func(i: int) -> void:
		if i == 2:
			say("원하면 서로 겨루고 · 서로 공격 켜기")
		elif i == 3 * BEAT - 6:
			unsay()
		_ease_look(a.global_position + Vector3(0, 1.4 if not a.dead else 0.5, 0), 0.2)
		if i == 6 or i == 36:
			world.player.cooldown = 0.0
			world.player.hands.chop()
			world.sound.play("hit", -3.0, 0.1)
			a.flinch()
			Fx.burst(world, a.global_position + Vector3(0, 1.2, 0), "dust")
		if i == 16:
			a.target = a.target.lerp(world.player.global_position, 0.3)
		elif i == 20:
			world.net.hurt_me(OTTER, Pvp.damage("axe"), "axe", a.global_position)
		elif i == 24:
			a.target = spot
		if i == 38:
			a.dead = true
			world.chat.system("불씨지기님이 날쌘수달님을 쓰러뜨렸습니다")
	await shoot(3 * BEAT, step)
	keep_notes = false
	a.dead = false
	world.chat.clear()
	s.life = maxf(s.life, 80.0)


# ── 38~42박: 밤, 집 앞에서 서리귀를 쫓는다 ───────────────

func _night_home(s: SurvivalState) -> void:
	_clear_notes()
	for w in world.wraiths.get_children():
		w.queue_free()
	world.player.select("axe")
	home.door.set_open(true, false)
	for an in world.animals.get_children():
		if an.global_position.distance_to(home.global_position) < 30.0:
			an.queue_free()
	var stand: Vector3 = home.to_global(Vector3(2.6, 0, -Cabin.HALF - 8.0))
	place(stand, SurvivalState.DAY_SECONDS + 200.0, 66.0)
	_put(OTTER, home.to_global(Vector3(-1.0, 0, -Cabin.HALF - 1.6)), 0.0)
	_put(OWL, home.to_global(Vector3(1.3, 0, -Cabin.HALF - 2.4)), 0.0)
	var to_home: Vector3 = home.global_position - stand
	to_home.y = 0.0
	to_home = to_home.normalized()
	var side := Vector3(-to_home.z, 0, to_home.x)
	var fw_at := stand + to_home * 4.2 - side * 2.4
	_face(OTTER, fw_at)
	_face(OWL, fw_at)
	fw_at.y = world.terrain.height_at(fw_at.x, fw_at.z)
	var fw: Node = world.spawner.spawn_wraith("frost", fw_at)
	fw.fade = 1.0
	look_at_point(home.to_global(Vector3(0, 1.4, -Cabin.HALF)))
	await frames(14)
	var box := {"w": fw}
	var step := func(i: int) -> void:
		if i == 2:
			say("밤의 그림자는 함께 물리치고")
		elif i == 4 * BEAT - 6:
			unsay()
		var w: Node = box["w"] if is_instance_valid(box["w"]) else null
		if i < 18:
			_ease_look(home.to_global(Vector3(0, 1.4, -Cabin.HALF)), 0.2)
		elif i < 2 * BEAT and w != null:
			_ease_look(w.global_position + Vector3(0, 1.2, 0), 0.22)
		elif i == 2 * BEAT:
			_swing()
			if w != null and not w.banished:
				world.player.hands.chop()
				world.sound.play("hit", -3.0, 0.1)
				w.banish(world.player.global_position)
	await shoot(4 * BEAT, step)
	print("밤: 서리귀 쫓아냄 %s" % str(not is_instance_valid(fw) or fw.banished))


# ── 42~50박: 함께 봉화대 → 끝 화면 ───────────────────────

func _beacon_together(s: SurvivalState) -> void:
	var b: Node3D = world.beacons.get_child(0)
	var bp: Vector3 = b.global_position
	var out := Vector3(-bp.x, 0, -bp.z).normalized()
	var side := Vector3(-out.z, 0, out.x)
	_put(OTTER, bp + out * 0.6 + side * 3.0, 0.0)
	_face(OTTER, bp)
	_put(OWL, bp + out * 1.4 - side * 2.8, 0.0)
	_face(OWL, bp)
	await _beacon(s)
