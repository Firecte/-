extends "res://tests/demo_video.gd"
## 2.11 출시 영상(30초). 실제 게임을 대본대로 움직여 Godot 무비 메이커로 찍는다.
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path v2 --resolution 1920x1080 --fixed-fps 30 \
##       --write-movie /tmp/trailer/frame.png --script res://tests/trailer_video.gd -- /tmp/trailer
## 장면마다 자리 잡는 준비 프레임도 함께 찍히므로, 실제로 쓸 구간만 /tmp/trailer/trailer_cuts.json에 적는다.
## 이어 붙이고 음악을 까는 일은 tools/make_trailer.py가 한다:
##   python3 tools/make_trailer.py /tmp/trailer EmberGrove_trailer_30s.mp4
## 박자: 100bpm, 한 박 = 18프레임(0.6초). 장면은 박에 맞춰 바뀌고, 음악도 같은 박으로 만든다.
##   0  꺼진 불씨 → 4 되살아난 불씨와 제목 → 7 맨손 제작 → 9 나무 베기 → 14 짐승(맞은 뒤에만 이리저리 달아남)
##   21 화승총과 까마귀 → 25 미니게임 넷 → 31 자동차·배·수상비행기 → 38 밤의 서리귀 → 42 봉화대 → 46 끝 화면 → 50

const BEAT := 18

var out_dir := "/tmp/trailer"
var rec := false
var ranges: Array = []
var kept := 0
var cap := ""
var cap_top := false
var cap_on := false
var cap_a := 0.0
var title_on := false
var title_a := 0.0
var end_on := false
var end_a := 0.0
var cine: Camera3D
var glow_tex: GradientTexture2D
# 다른 영상(예: 2.17 플레이 영상)이 이어받아 바꾸는 글과 설정
var keep_notes := false
var beacon_line := "봉화대에 불을 옮겨라"
var end_tagline := "맨손으로 시작해, 등불 속 마지막 불씨를 지켜라"
var end_call := "스팀 출시 예정"
var end_foot := "개발 중인 화면입니다 · 2.11"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	SaveGame.path = "user://trailer_save.json"
	Records.path = "user://trailer_records.json"
	Settings.path = "user://trailer_settings.cfg"
	SaveGame.erase()
	World.next_mode = ""
	World.test_seed = SEED
	world = load("res://scenes/main.tscn").instantiate()
	world.set_meta("skip_save", true)
	root.add_child(world)
	var layer := CanvasLayer.new()
	layer.layer = 90
	root.add_child(layer)
	overlay = Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.draw.connect(_paint)
	layer.add_child(overlay)
	while not world.built:
		await frames(1)
	await frames(20)
	await _run()
	_save_cuts()
	quit()


func _run() -> void:
	var s: SurvivalState = world.state
	Settings.show_tutorial = false
	Settings.music = 0.0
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
	await _craft(s)
	await _chop(s)
	await _animals(s)
	await _gun(s)
	await _minigames(s)
	await _vehicles(s)
	await _night(s)
	await _beacon(s)


# ── 0~7박: 꺼진 불씨, 되살린 불씨, 제목 ─────────────────

func _hook(s: SurvivalState) -> void:
	world.hud.visible = false
	# 언덕 봉화대 곁(봉화대는 화면 밖)에서 해 질 녘 야영지 쪽 골짜기를 내려다본다.
	var hill: Vector3 = world.plan["beacons"][0]
	var out := Vector3(-hill.x, 0, -hill.z).normalized()
	var side := Vector3(-out.z, 0, out.x)
	var from := hill + side * 4.0 + out * 1.0
	if world.terrain.height_at(from.x, from.z) < hill.y - 1.5:
		from = hill + side * 2.6
	place(from, SurvivalState.DAY_SECONDS - 45.0, 0.0)
	s.ash_timer = 40.0
	s.add("tallow", 1)
	world.player.select("hand")
	look_at_point(hill + out * 160.0 + Vector3(0, -12.0, 0))
	fade = 1.0
	await frames(30)
	var yaw0: float = world.player.rotation.y
	var step := func(i: int) -> void:
		fade = clampf(1.0 - float(i) / 10.0, 0.0, 1.0)
		world.player.rotation.y = yaw0 - 0.0009 * i
		if s.ember_out():
			s.ash_timer = 40.0
		if i == 6:
			say("불씨가 꺼지면, 당신도 끝이다")
		elif i == 60:
			unsay()
		elif i == 4 * BEAT - 3:
			_feed("tallow")
		elif i == 4 * BEAT:
			title_on = true
		elif i == 7 * BEAT - 8:
			title_on = false
	await shoot(7 * BEAT, step)


# ── 7~9박: 맨손으로 시작해 제작 ─────────────────────────

func _craft(s: SurvivalState) -> void:
	world.hud.visible = true
	var fire: Vector3 = world.plan["fire"]
	s.tools["axe"] = false
	for id in ["branch", "rock", "fiber"]:
		s.add(id, 6)
	place(fire + Vector3(-1.0, 0, 9.0), 200.0, 80.0)
	look_at_point(fire + Vector3(0, 0.6, 0))
	await frames(10)
	# 제작 창이 열리면 게임이 멈춘다. 만드는 소리는 바로 들리게 소리만 멈추지 않게 둔다.
	world.sound.process_mode = Node.PROCESS_MODE_ALWAYS
	world.menu.show_craft(false)
	await frames(4)
	var step := func(i: int) -> void:
		if i == 2:
			say("맨손으로 시작해")
		elif i == 2 * BEAT - 6:
			unsay()
		if i == 10:
			var b := _craft_button("axe")
			if b != null:
				b.grab_focus()
		elif i == 15:
			var b2 := _craft_button("axe")
			if b2 != null:
				b2.pressed.emit()
	await shoot(2 * BEAT, step)
	world.menu.resume()
	world.sound.process_mode = Node.PROCESS_MODE_INHERIT
	print("제작: 돌도끼 %s" % str(s.has_tool("axe")))


# ── 9~14박: 나무 베기 ───────────────────────────────────

func _chop(s: SurvivalState) -> void:
	s.tools["axe"] = true
	var tree := _pick_tree()
	var forest: Node = world.forest
	var tp: Vector3 = forest.positions[tree]
	var fall := _fall_dir(tree)
	var stand := tp - fall * 1.75 + Vector3(-fall.z, 0, fall.x) * 0.35
	world.player.select("axe")
	place(stand, 300.0, 82.0)
	look_at_point(tp + Vector3(0, 0.75, 0))
	await frames(8)
	# 홈을 파는 앞의 두 번은 찍지 않는다.
	for k in 2:
		_swing()
		await frames(13)
	await frames(6)
	var axis := Vector3(fall.z, 0, -fall.x).normalized()
	# 쓰러지는 모습은 옆 12m에서 본다. 시선을 가리는 나무가 적은 쪽을 고른다.
	var across := Vector3(-fall.z, 0, fall.x)
	var mid := tp + fall * 4.0
	if _trees_between(mid - across * 12.0, mid) + _trees_near(mid - across * 12.0, 3.0) * 3 \
			< _trees_between(mid + across * 12.0, mid) + _trees_near(mid + across * 12.0, 3.0) * 3:
		across = -across
	var watch := mid + across * 12.0
	watch.y = world.terrain.height_at(watch.x, watch.z) + 1.7
	var st := {"side": false}
	var step := func(i: int) -> void:
		if i == 2:
			say("도구를 만들어 나무를 베고")
		elif i == 5 * BEAT - 6:
			unsay()
		var node: Node = forest.cutting.get(tree, null)
		var falling: bool = node != null and node.phase > 0
		if not falling and i % 9 == 3 and i < 60:
			_swing()
		if falling and not st["side"] and i >= BEAT and node.theta > 0.05:
			st["side"] = true
			world.hud.visible = false
			cine.global_position = watch
			cine.look_at(tp + Vector3(0, node.height() * 0.45, 0), Vector3.UP)
			cine.make_current()
		if st["side"]:
			var tip: Vector3 = tp + Vector3(0, node.height() * 0.45, 0).rotated(axis, node.theta)
			cine.global_position = cine.global_position.lerp(watch - across * 1.5, 0.01)
			var want := cine.global_transform.looking_at(tip.lerp(mid + Vector3(0, 1.0, 0), 0.35), Vector3.UP)
			cine.global_transform = cine.global_transform.interpolate_with(want, 0.15)
		elif falling:
			var tip2: Vector3 = tp + Vector3(0, node.height() * 0.55, 0).rotated(axis, node.theta)
			_ease_look(tip2, 0.12)
	await shoot(5 * BEAT, step)
	world.player.camera.make_current()
	world.hud.visible = true
	var done: Node = forest.cutting.get(tree, null)
	print("베기: 나무 %d, 단계 %d" % [tree, done.phase if done != null else -1])


# ── 14~21박: 짐승은 다가가도 그대로, 맞으면 이리저리 달아난다 ──

func _animals(s: SurvivalState) -> void:
	_clear_notes()
	world.hud.visible = true
	world.player.select("axe")
	var herd := _find_herd()
	for a in world.animals.get_children():
		if a.kind == "boar" and a.global_position.distance_to(herd) < 50.0:
			a.queue_free()
	var back := _clear_view(herd, 9.0)
	place(herd + back * 9.0, 380.0, 82.0)
	look_at_point(herd + Vector3(0, 0.8, 0))
	await frames(12)
	var target: Node = null
	var best := INF
	for a in world.animals.get_children():
		if a.kind == "deer" and a.alive():
			var d: float = a.global_position.distance_to(world.player.global_position)
			if d < best:
				best = d
				target = a
	if target == null:
		print("짐승 장면: 사슴이 없습니다")
		return
	var st := {"hit": false, "start": target.global_position, "far": 0.0}
	var step := func(i: int) -> void:
		if i == 2:
			say("짐승을 쫓아 사냥하고")
		elif i == 7 * BEAT - 6:
			unsay()
		if not is_instance_valid(target):
			return
		var p: Node3D = world.player
		var to: Vector3 = target.global_position - p.global_position
		to.y = 0.0
		if not st["hit"]:
			_ease_look(target.global_position + Vector3(0, 0.75, 0), 0.25)
			if to.length() > 2.3 and i < 3 * BEAT:
				Input.action_press("move_forward")
			else:
				Input.action_release("move_forward")
			if i == 3 * BEAT:
				_swing()
				if target.flee_timer <= 0.0:
					world.player.cooldown = 0.0
					world.interact._strike(target)
				st["hit"] = true
				st["start"] = target.global_position
		else:
			_track(target)
			st["far"] = maxf(float(st["far"]), target.global_position.distance_to(st["start"]))
	await shoot(7 * BEAT, step)
	Input.action_release("move_forward")
	print("짐승: 맞은 사슴 달아남 %s, 가장 멀리 %.1fm" % [str(is_instance_valid(target) and target.flee_timer > 0.0), float(st["far"])])


# ── 21~25박: 화승총, 총소리에 날아오르는 까마귀 ──────────

func _gun(s: SurvivalState) -> void:
	_clear_notes()
	s.tools["gun"] = true
	s.add("powder", 3)
	s.add("bullet", 3)
	var field := _find_spot(func(v: Vector3) -> bool:
		return world.terrain.forest_at(v.x, v.z) < 0.25 and world.terrain.desert_at(v.x, v.z) < 0.1 \
			and world.terrain.normal_at(v.x, v.z).y > 0.97 and not world.terrain.is_water(v.x, v.z), 40.0, 160.0)
	for a in world.animals.get_children():
		if a.global_position.distance_to(field) < 30.0:
			a.queue_free()
	var dir := Vector3(0.6, 0, -0.8).normalized()
	var side := Vector3(-dir.z, 0, dir.x)
	var deer_at := field + dir * 11.0
	deer_at.y = world.terrain.height_at(deer_at.x, deer_at.z)
	var deer: Node = world.spawner.spawn_animal("deer", deer_at)
	deer.rotation.y = atan2(dir.x, dir.z) + PI * 0.5
	var crow_at := field + dir * 12.5 + side * 4.5
	crow_at.y = world.terrain.height_at(crow_at.x, crow_at.z)
	world.spawner._spawn_flock("crow", crow_at, 7)
	place(field, 330.0, 84.0)
	world.player.select("gun")
	world.interact.gun_loaded = true
	world.player.hands.aiming = true
	look_at_point(deer_at + Vector3(0, 0.95, 0))
	await frames(16)
	var box := {"deer": deer}
	var step := func(i: int) -> void:
		if i == 2:
			say("화승총으로 사냥하고")
		elif i == 4 * BEAT - 6:
			unsay()
		if i < BEAT * 3 / 2 and is_instance_valid(box["deer"]):
			_track(box["deer"])
		elif i == BEAT * 3 / 2:
			world.player.cooldown = 0.0
			world.interact.primary()
	await shoot(4 * BEAT, step)
	print("사슴 맞힘: %s" % str(not is_instance_valid(deer) or deer.dying > 0.0))
	world.player.hands.aiming = false
	world.player.select("hand")


# ── 25~31박: 미니게임 넷 (낚시, 송진 받기, 솔방울 받기, 숯가마) ──

func _minigames(s: SurvivalState) -> void:
	_clear_notes()
	s.inventory["branch"] = 8
	for id in ["rod", "net", "knife", "basket", "shovel"]:
		s.tools[id] = true
	var cut := BEAT * 6 / 4
	# 낚시: 입질을 채고 줄을 감는 중
	var pond: Dictionary = world.terrain.lake_of_kind("pond")
	var pc: Vector2 = pond["c"]
	place(_shore_of(pond, Vector2(-0.8, 0.6)), 250.0, 80.0)
	look_at_point(Vector3(pc.x, TerrainField.WATER_Y, pc.y))
	world.player.camera.rotation.x = -0.35
	await frames(6)
	world.open_minigame("fishing", null)
	var fp: Control = world.active_minigame
	await frames(3)
	fp.model.t = fp.model.wait - 0.02
	await frames(2)
	fp.on_press()
	fp.model.tension = 0.5
	fp.model.progress = 0.3
	await frames(3)
	var fish := func(i: int) -> void:
		if i == 2:
			say("미니게임으로 연료를 모아", true)
		if is_instance_valid(fp):
			fp.model.progress = minf(0.92, fp.model.progress + 0.014)
			fp.model.tension = 0.55 + 0.18 * sin(i * 0.45)
	await shoot(cut, fish)
	print("낚시: 창 %s, 단계 %s" % [str(is_instance_valid(fp)), str(fp.model.phase) if is_instance_valid(fp) else "-"])
	world.close_minigame({})
	await frames(3)
	# 송진 받기: 방울이 원에 닿을 때마다 완벽하게 두드린다
	var rp: Control = await _open_at_tree("rhythm", -1)
	rp.model.t = RhythmModel.LEAD_IN + RhythmModel.TRAVEL - 0.42
	var rhythm := func(_i: int) -> void:
		var m: RhythmModel = rp.model
		for k in m.notes.size():
			if m.judged[k] == "" and m.t >= m.notes[k] - 0.02:
				rp.on_press()
				break
	await shoot(cut, rhythm)
	print("송진: 창 %s, 완벽 %s" % [str(is_instance_valid(rp)), str(rp.model.perfects) if is_instance_valid(rp) else "-"])
	world.close_minigame({})
	await frames(3)
	# 솔방울 받기: 바구니가 떨어지는 솔방울을 따라간다(미리 3초 흘려 화면을 채운다)
	var cp: Control = await _open_at_tree("catch", 0)
	for k in 90:
		_steer_basket(cp.model)
		cp.model.update(1.0 / FPS)
	var catching := func(_i: int) -> void:
		_steer_basket(cp.model)
	await shoot(cut, catching)
	print("솔방울: 창 %s, 받음 %s" % [str(is_instance_valid(cp)), str(cp.model.cones) if is_instance_valid(cp) else "-"])
	world.close_minigame({})
	await frames(3)
	# 숯가마: 풀무질로 온도를 알맞은 구간에 둔다
	var fire: Vector3 = world.plan["fire"]
	place(fire + Vector3(0.4, 0, 3.0), 260.0, 80.0)
	look_at_point(fire)
	await frames(4)
	world.open_minigame("kiln", world.fires.get_child(0))
	var kp: Control = world.active_minigame
	await frames(4)
	kp.model.in_zone = 4.6
	kp.model.scorch = 0.08
	var kiln := func(i: int) -> void:
		kp.model.temp = 0.64 + 0.05 * sin(i * 0.35)
		kp.model.vel = 0.0
		if i % 12 == 1:
			kp.pump = 1.0
			world.sound.play("bellows", -8.0, 0.1)
		if i == cut - 6:
			unsay()
	await shoot(cut, kiln)
	print("숯가마: 창 %s" % str(is_instance_valid(kp)))
	world.close_minigame({})
	await frames(3)


func _open_at_tree(kind: String, tree_kind: int) -> Control:
	var forest: Node = world.forest
	var best := -1
	var bd := INF
	for i in forest.positions.size():
		if not forest.standing(i) or (tree_kind >= 0 and forest.kinds[i] != tree_kind):
			continue
		var d: float = forest.positions[i].distance_to(Vector3(0, 0, 10))
		if d < bd and d > 12.0:
			bd = d
			best = i
	var tp: Vector3 = forest.positions[best]
	place(tp + Vector3(2.2, 0, 1.4), 260.0, 80.0)
	look_at_point(tp + Vector3(0, 1.4, 0))
	await frames(4)
	world.interact.refresh()
	var target: Node = world.interact.aim.get("node", null)
	if target == null or not target.is_in_group("tree_body"):
		for b in get_nodes_in_group("tree_body"):
			if b.index == best:
				target = b
				break
	world.open_minigame(kind, target)
	await frames(2)
	return world.active_minigame


## 바구니를 가장 먼저 떨어질 솔방울 쪽으로 (얼음덩이는 따라가지 않는다)
func _steer_basket(m: CatchModel) -> void:
	var goal := -1.0
	var lowest := -1.0
	for it in m.items:
		var y: float = it["y"]
		if it["kind"] == "frost" or y > CatchModel.LINE or y < lowest:
			continue
		lowest = y
		goal = it["x"]
	if goal >= 0.0:
		m.move_basket(clampf(goal - m.basket, -1.6 / FPS, 1.6 / FPS))


# ── 31~38박: 자동차, 배, 수상비행기 ─────────────────────

func _vehicles(s: SurvivalState) -> void:
	_clear_notes()
	var car := _vehicle("car")
	var dc: Vector2 = world.terrain.desert_c
	var road := _find_spot(func(v: Vector3) -> bool:
		if world.terrain.desert_at(v.x, v.z) < 0.85 or world.terrain.normal_at(v.x, v.z).y < 0.96:
			return false
		var ahead := v + Vector3(dc.x - v.x, 0, dc.y - v.z).normalized() * 40.0
		return world.terrain.normal_at(ahead.x, ahead.z).y > 0.93, 0.0, 90.0, Vector3(dc.x, 0, dc.y))
	var to_c := Vector3(dc.x - road.x, 0, dc.y - road.z).normalized().rotated(Vector3.UP, 0.5)
	var best_score := -INF
	var best_dir := to_c
	for k in 13:
		var turn := -1.2 + 0.2 * float(k)
		var d := to_c.rotated(Vector3.UP, turn)
		var score := -absf(turn) * 0.3
		for m in range(1, 10):
			var q := road + d * (float(m) * 5.0)
			if world.terrain.is_water(q.x, q.z):
				score -= 10.0
			score += world.terrain.normal_at(q.x, q.z).y + 0.2 * world.terrain.desert_at(q.x, q.z)
		if score > best_score:
			best_score = score
			best_dir = d
	to_c = best_dir
	car.repaired = true
	car._refresh_look()
	car.global_position = Vector3(road.x, world.terrain.height_at(road.x, road.z), road.z)
	car.rotation.y = atan2(to_c.x, to_c.z) + PI
	place(road + car.global_transform.basis.x * 2.2, 400.0, 84.0)
	world.chunks.build_near_now(car.global_position, 240.0)
	world.use_vehicle(car)
	car.speed_v = 9.0
	await frames(2)
	Input.action_press("move_forward")
	world.hud.visible = false
	var drive := func(i: int) -> void:
		var b: Basis = car.global_transform.basis
		var fwd := -b.z
		fwd.y = 0.0
		fwd = fwd.normalized()
		var right := Vector3(-fwd.z, 0, fwd.x)
		var want: Vector3 = car.global_position - fwd * 7.5 + right * 3.0 + Vector3.UP * 2.2
		want.y = maxf(want.y, world.terrain.height_at(want.x, want.z) + 1.2)
		cine.global_position = want if i < 0 else cine.global_position.lerp(want, 0.3)
		cine.look_at(car.global_position + fwd * 7.0 + Vector3.UP * 0.8, Vector3.UP)
		if i == 2:
			say("차와 배, 비행기로 숲과 사막을 누비고")
	drive.call(-1)
	cine.make_current()
	for k in 12:
		drive.call(0)
		await frames(1)
	await shoot(2 * BEAT, drive)
	Input.action_release("move_forward")
	world.exit_vehicle(true)
	world.player.camera.make_current()
	world.hud.visible = true
	await frames(2)

	var boat := _vehicle("boat")
	boat.repaired = true
	boat._refresh_look()
	place(boat.global_position, 360.0, 82.0)
	world.use_vehicle(boat)
	boat.speed_v = 6.0
	await frames(2)
	world.player.camera.rotation.x = -0.08
	Input.action_press("move_forward")
	await frames(10)
	await shoot(2 * BEAT, func(_i: int) -> void: pass)
	Input.action_release("move_forward")
	world.exit_vehicle(true)
	await frames(2)

	# 수상비행기는 뒤따르는 카메라로 호수 위를 나는 모습을 본다.
	var plane := _vehicle("plane")
	plane.repaired = true
	plane._refresh_look()
	var big: Dictionary = world.terrain.lake_of_kind("big")
	var lc: Vector2 = big["c"]
	var start := Vector3(lc.x, 0, lc.y) + Vector3(1, 0, 0.4).normalized() * (float(big["r"]) + 70.0)
	plane.flying = true
	plane.speed_v = 28.0
	plane.global_position = Vector3(start.x, maxf(world.terrain.height_at(start.x, start.z), TerrainField.WATER_Y) + 48.0, start.z)
	var to_lake := Vector3(lc.x - start.x, 0, lc.y - start.z).normalized()
	plane.rotation.y = atan2(to_lake.x, to_lake.z) + PI
	place(start, 360.0, 82.0)
	world.chunks.build_near_now(plane.global_position, 260.0)
	world.use_vehicle(plane)
	await frames(2)
	Input.action_press("move_forward")
	world.hud.visible = false
	var chase := func(i: int) -> void:
		var b: Basis = plane.global_transform.basis
		var fwd := -b.z
		fwd.y = 0.0
		fwd = fwd.normalized()
		var right := Vector3(-fwd.z, 0, fwd.x)
		var want: Vector3 = plane.global_position - fwd * 14.0 + Vector3.UP * 4.2 - right * 5.5
		cine.global_position = want if i < 0 else cine.global_position.lerp(want, 0.35)
		cine.look_at(plane.global_position + fwd * 9.0 - Vector3.UP * 1.2, Vector3.UP)
		if i == 3 * BEAT - 6:
			unsay()
	chase.call(-1)
	cine.make_current()
	for k in 8:
		chase.call(0)
		await frames(1)
	await shoot(3 * BEAT, chase)
	Input.action_release("move_forward")
	plane.flying = false
	world.exit_vehicle(true)
	world.player.camera.make_current()
	await frames(2)


# ── 38~42박: 밤, 서리귀를 도끼로 쫓아낸다 ────────────────

func _night(s: SurvivalState) -> void:
	_clear_notes()
	world.hud.visible = true
	var fire: Vector3 = world.plan["fire"]
	for w in world.wraiths.get_children():
		w.queue_free()
	world.player.select("axe")
	var stand := fire + Vector3(-2.2, 0, 8.5)
	place(stand, SurvivalState.DAY_SECONDS + 200.0, 62.0)
	var to_fire := fire - stand
	to_fire.y = 0.0
	to_fire = to_fire.normalized()
	var side := Vector3(-to_fire.z, 0, to_fire.x)
	var fw_at := stand + to_fire * 3.4 + side * 1.2
	fw_at.y = world.terrain.height_at(fw_at.x, fw_at.z)
	var fw: Node = world.spawner.spawn_wraith("frost", fw_at)
	fw.fade = 1.0
	var aw_at := fire + side * 7.5 + to_fire * 4.0
	aw_at.y = world.terrain.height_at(aw_at.x, aw_at.z)
	var aw: Node = world.spawner.spawn_wraith("ash", aw_at)
	aw.fade = 1.0
	look_at_point(fw_at + Vector3(0, 1.2, 0))
	await frames(10)
	# 쫓겨난 서리귀는 곧 지워지므로 상자에 담아 넘긴다(람다가 지워진 노드를 붙잡지 않게).
	var box := {"w": fw}
	var step := func(i: int) -> void:
		if i == 2:
			say("밤의 그림자를 물리쳐")
		elif i == 4 * BEAT - 6:
			unsay()
		var w: Node = box["w"] if is_instance_valid(box["w"]) else null
		if i < 2 * BEAT and w != null:
			_ease_look(w.global_position + Vector3(0, 1.2, 0), 0.3)
		elif i == 2 * BEAT:
			_swing()
			if w != null and not w.banished:
				world.player.hands.chop()
				world.sound.play("hit", -3.0, 0.1)
				w.banish(world.player.global_position)
	await shoot(4 * BEAT, step)
	print("밤: 서리귀 쫓아냄 %s" % str(not is_instance_valid(fw) or fw.banished))


# ── 42~50박: 봉화대에 불을 옮기고 끝 화면 ────────────────

func _beacon(s: SurvivalState) -> void:
	_clear_notes()
	world.hud.visible = false
	var b: Node3D = world.beacons.get_child(0)
	var bp: Vector3 = b.global_position
	var out := Vector3(-bp.x, 0, -bp.z).normalized()
	var side := Vector3(-out.z, 0, out.x)
	place(bp + out * 2.4, SurvivalState.DAY_SECONDS - 30.0, 70.0)
	world.player.select("hand")
	var e0 := bp + out * 8.5 + side * 3.2
	var e1 := bp + out * 5.4 + side * 1.9
	var n := 8 * BEAT
	var cam := func(i: int) -> void:
		var k := clampf(float(i) / float(n), 0.0, 1.0)
		k = k * k * (3.0 - 2.0 * k)
		var e: Vector3 = e0.lerp(e1, k)
		e.y = maxf(world.terrain.height_at(e.x, e.z), bp.y - 1.0) + 1.0 + 1.2 * k
		cine.global_position = e
		cine.look_at(bp + Vector3(0, 2.6 + 0.6 * k, 0), Vector3.UP)
	cam.call(0)
	cine.make_current()
	await frames(10)
	var step := func(i: int) -> void:
		cam.call(i)
		if i == 2:
			say(beacon_line)
		elif i == 4 * BEAT - 6:
			unsay()
		if i == 6:
			world.light_beacon(b)
			Fx.burst(world, bp + Vector3(0, 3.6, 0), "ember")
		elif i == 4 * BEAT:
			end_on = true
		if i >= n - 9:
			fade = clampf(float(i - (n - 9) + 1) / 9.0, 0.0, 1.0)
	await shoot(n, step)
	print("봉화대: 밝힘 %s" % str(b.lit))


# ── 찍기와 자막 ─────────────────────────────────────────

func frames(n: int) -> void:
	for i in n:
		await process_frame
		frame_no += 1
		if rec:
			kept += 1
		cap_a = move_toward(cap_a, 1.0 if cap_on else 0.0, 1.0 / 6.0)
		title_a = move_toward(title_a, 1.0 if title_on else 0.0, 1.0 / 8.0)
		end_a = move_toward(end_a, 1.0 if end_on else 0.0, 1.0 / 10.0)
		if not keep_notes and world != null and world.built and world.state != null:
			world.state.notes.clear()
			world.hud.notes.clear()
		overlay.queue_redraw()


## n프레임을 찍는다. step은 매 프레임 장면 안의 프레임 번호(0부터)를 받아 장면을 움직인다.
func shoot(n: int, step: Callable) -> void:
	# 무비 메이커가 쓰는 그림 번호는 상태를 바꾼 프레임 번호보다 하나 작다
	# (frame_no가 k일 때 바꾼 화면이 frame{k-1}.png에 담긴다. 720p 시험 촬영에서 장면 끝 그림으로 확인).
	rec = true
	ranges.append([frame_no - 1, -1])
	for i in n:
		step.call(i)
		await frames(1)
	rec = false
	ranges[ranges.size() - 1][1] = frame_no - 2


func say(text: String, top := false) -> void:
	cap = text
	cap_top = top
	cap_on = true


func unsay() -> void:
	cap_on = false


func _swing() -> void:
	world.player.cooldown = 0.0
	world.interact.refresh()
	world.interact.primary()


func _feed(id: String) -> void:
	var got: String = world.state.feed_ember(id)
	print("불씨 넣기: %s → 불씨 %.0f" % [got, world.state.ember])
	if got != "":
		world.player.hands.feed()
		world.sound.play("feed", -4.0, 0.08)
		Fx.burst(world, world.player.lantern_rig.global_position, "ember")


func _craft_button(id: String) -> Button:
	var idx := -1
	for i in Crafting.RECIPES.size():
		if Crafting.RECIPES[i]["id"] == id:
			idx = i
	var list: Node = world.menu.craft_list
	if idx < 0 or idx >= list.get_child_count():
		return null
	var row: Node = list.get_child(idx)
	return row.get_child(row.get_child_count() - 1) as Button


## 호수 가장자리의 마른 땅 (dir 쪽)
func _shore_of(lake: Dictionary, dir: Vector2) -> Vector3:
	var c: Vector2 = lake["c"]
	var d := dir.normalized()
	var start: float = float(lake["r"]) * 0.5
	for i in 400:
		var q := c + d * (start + float(i) * 0.5)
		if world.terrain.height_at(q.x, q.y) > TerrainField.WATER_Y + 0.4:
			var spot := q + d * 2.0
			return Vector3(spot.x, 0, spot.y)
	return Vector3(c.x + float(lake["r"]) + 6.0, 0, c.y)


func _save_cuts() -> void:
	var f := FileAccess.open(out_dir.path_join("trailer_cuts.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"fps": FPS, "beat": BEAT, "kept": kept, "frames": frame_no, "ranges": ranges}))
	f.close()
	print("쓸 프레임 %d개 (%.2f초), 전체 %d프레임, 구간 %d개" % [kept, float(kept) / FPS, frame_no, ranges.size()])


func _paint() -> void:
	var view := overlay.size
	var t := float(frame_no) / FPS
	if cap != "" and cap_a > 0.01:
		var font := UiKit.title_font()
		var w := UiKit.text_width(cap, 26, font) + 60.0
		var y := 30.0 if cap_top else view.y - 182.0
		var rect := Rect2((view.x - w) * 0.5, y + (1.0 - cap_a) * 8.0, w, 50.0)
		UiKit.panel(overlay, rect, Color(0.04, 0.06, 0.08, 0.8 * cap_a), Color(1.0, 0.62, 0.28, 0.6 * cap_a), 25)
		UiKit.text_center(overlay, cap, view.x * 0.5, rect.position.y + 34.0, 26, Color(UiKit.TEXT, cap_a), font)
	if title_a > 0.01:
		var c := view * 0.5 + Vector2(0, -20)
		overlay.draw_rect(Rect2(Vector2.ZERO, view), Color(0, 0, 0, 0.3 * title_a))
		_glow(c + Vector2(0, -16), title_a)
		UiKit.flame(overlay, c + Vector2(0, -104), 22.0, Color(UiKit.EMBER_HOT, title_a), t)
		UiKit.text_center(overlay, "불씨의 숲", c.x, c.y + 18.0 - (1.0 - title_a) * 10.0, 96, Color(UiKit.TEXT, title_a), UiKit.title_font())
		UiKit.text_center(overlay, "E M B E R   G R O V E", c.x, c.y + 64.0, 22, Color(UiKit.WARM, title_a), UiKit.title_font())
	if end_a > 0.01:
		var c2 := view * 0.5 + Vector2(0, -40)
		overlay.draw_rect(Rect2(Vector2.ZERO, view), Color(0.02, 0.025, 0.03, 0.66 * end_a))
		_glow(c2 + Vector2(0, -14), end_a)
		UiKit.flame(overlay, c2 + Vector2(0, -96), 20.0, Color(UiKit.EMBER_HOT, end_a), t)
		UiKit.text_center(overlay, "불씨의 숲", c2.x, c2.y + 14.0, 84, Color(UiKit.TEXT, end_a), UiKit.title_font())
		UiKit.text_center(overlay, "E M B E R   G R O V E", c2.x, c2.y + 56.0, 20, Color(UiKit.WARM, end_a), UiKit.title_font())
		UiKit.text_center(overlay, end_tagline, c2.x, c2.y + 112.0, 24, Color(UiKit.TEXT, end_a))
		UiKit.text_center(overlay, end_call, c2.x, c2.y + 166.0, 30, Color(UiKit.EMBER_HOT, end_a), UiKit.title_font())
		UiKit.text_center(overlay, end_foot, view.x * 0.5, view.y - 26.0, 14, Color(UiKit.DIM, 0.8 * end_a))
	if fade > 0.0:
		overlay.draw_rect(Rect2(Vector2.ZERO, view), Color(0, 0, 0, fade))


## 글자 뒤에 번지는 따뜻한 불빛
func _glow(c: Vector2, a: float) -> void:
	if glow_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1.0, 0.55, 0.2, 0.34))
		g.set_color(1, Color(1.0, 0.45, 0.12, 0.0))
		g.add_point(0.4, Color(1.0, 0.5, 0.16, 0.14))
		glow_tex = GradientTexture2D.new()
		glow_tex.gradient = g
		glow_tex.fill = GradientTexture2D.FILL_RADIAL
		glow_tex.fill_from = Vector2(0.5, 0.5)
		glow_tex.fill_to = Vector2(1.0, 0.5)
		glow_tex.width = 256
		glow_tex.height = 256
	var size := Vector2(780.0, 400.0)
	overlay.draw_texture_rect(glow_tex, Rect2(c - size * 0.5, size), false, Color(1, 1, 1, a))


func _trees_near(p: Vector3, r: float) -> int:
	var n := 0
	for j in world.forest.trees_near(p, r):
		if world.forest.standing(j):
			n += 1
	return n


## a에서 b까지 시선을 가리는 서 있는 나무 수
func _trees_between(a: Vector3, b: Vector3) -> int:
	var n := 0
	var seen := {}
	for k in 6:
		var p := a.lerp(b, float(k) / 6.0)
		for j in world.forest.trees_near(p, 2.2):
			if world.forest.standing(j) and not seen.has(j):
				seen[j] = true
				n += 1
	return n
