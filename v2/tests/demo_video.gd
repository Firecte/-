extends SceneTree
## 2.1 소개 영상(약 20초). 실제 게임을 대본대로 움직여 Godot 무비 메이커로 녹화한다.
##   xvfb-run -a godot --path v2 --resolution 1280x720 --fixed-fps 30 \
##       --write-movie /tmp/demo/frame.png --script res://tests/demo_video.gd
## 숲을 만드는 동안의 불러오기 화면도 녹화되므로, 끝에 찍히는 "영상 시작 프레임" 번호부터 잘라 쓴다.
##   ffmpeg -framerate 30 -start_number <시작> -i /tmp/demo/frame%08d.png -ss <시작/30> -i /tmp/demo/frame.wav \
##       -c:v libx264 -crf 18 -pix_fmt yuv420p -c:a aac -shortest demo.mp4
## 장면: 타이틀 → 나무 베기와 쓰러짐 → 떨어진 것 줍기 → 맵 곳곳의 짐승과 새 → 화승총 사냥 → 사막의 자동차 → 배와 수상비행기 → 밤의 그림자 → 끝 카드

const FPS := 30
const SEED := 20261216

var world: Node
var overlay: Control
var fade := 1.0
var caption := ""
var caption_alpha := 0.0
var end_card := 0.0
var frame_no := 0
var start_frame := -1


func _initialize() -> void:
	SaveGame.path = "user://demo_save.json"
	Records.path = "user://demo_records.json"
	Settings.path = "user://demo_settings.cfg"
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
	overlay.draw.connect(_draw_overlay)
	layer.add_child(overlay)
	while not world.built:
		await frames(1)
	await frames(20)
	await _run()
	print("영상 시작 프레임 %d, 끝 프레임 %d (%.1f초)" % [start_frame, frame_no, float(frame_no - start_frame) / FPS])
	quit()


func _run() -> void:
	var s: SurvivalState = world.state
	Settings.show_tutorial = false
	world.weather.events.clear()
	# 1. 타이틀 (1.7초)
	start_frame = frame_no
	await fade_to(0.0, 0.2)
	await hold(0.75)
	await fade_to(1.0, 0.25)
	world.menu.hide_all()
	world.start_game(false)
	world.weather.events.clear()
	s.tools["axe"] = true
	s.tools["gun"] = true
	s.add("powder", 3)
	s.add("bullet", 3)
	_clear_notes()

	# 2. 도끼로 베기: 홈이 깊어지다 나무마다 다른 쪽으로 쓰러진다 (4.4초)
	var tree := _pick_tree()
	var forest: Node = world.forest
	var tp: Vector3 = forest.positions[tree]
	var fall := _fall_dir(tree)
	var stand := tp - fall * 1.75 + Vector3(-fall.z, 0, fall.x) * 0.35
	world.player.select("axe")
	place(stand, 300.0, 82.0)
	look_at_point(tp + Vector3(0, 0.75, 0))
	await frames(3)
	caption = "도끼로 칠수록 홈이 깊어지고, 나무마다 다른 쪽으로 쓰러진다"
	await fade_to(0.0, 0.25)
	var fell := false
	for k in 8:
		world.player.cooldown = 0.0
		world.interact.refresh()
		world.interact.primary()
		if forest.cutting.has(tree) and forest.cutting[tree].phase > 0:
			fell = true
			break
		await hold(0.42)
	var node: Node = forest.cutting.get(tree, null)
	print("베기: 나무 %d, 쓰러짐 %s" % [tree, str(fell)])
	# 쓰러지는 나무를 눈으로 따라간다: 고개를 들었다가 넘어가는 우듬지를 따라 내린다.
	var t0 := 0
	while node != null and node.phase < 3 and t0 < int(2.4 * FPS):
		var tip: Vector3 = tp + Vector3(0, node.height() * 0.55, 0).rotated(Vector3(fall.z, 0, -fall.x).normalized(), node.theta)
		_ease_look(tip, 0.12)
		await frames(1)
		t0 += 1
	await hold(0.3)
	await fade_to(1.0, 0.25)

	# 3. 떨어진 열매·가지 줍기 (1.8초)
	var crown: Vector3 = tp + fall * (node.height() * 0.62 if node != null else 6.0)
	var drops: Array = []
	for p in world.pickups.get_children():
		if p.global_position.distance_to(crown) < 6.0 and not p.taken:
			drops.append(p)
	drops.sort_custom(func(a: Node, b: Node) -> bool: return a.global_position.distance_to(crown) < b.global_position.distance_to(crown))
	world.player.select("hand")
	_clear_notes()
	print("떨어진 것 %d개" % drops.size())
	if not drops.is_empty():
		var first: Vector3 = drops[0].global_position
		var side := Vector3(-fall.z, 0, fall.x)
		if side.dot(first - crown) < 0.0:
			side = -side
		place(first + side * 1.7 - fall * 0.6, 300.0, 82.0)
		look_at_point(first)
	else:
		place(crown + Vector3(-fall.z, 0, fall.x) * 4.0, 300.0, 82.0)
		look_at_point(crown)
	caption = "쓰러질 때 떨어진 열매와 가지를 주워 쓴다"
	await fade_to(0.0, 0.25)
	for k in mini(2, drops.size()):
		await hold(0.35)
		if is_instance_valid(drops[k]):
			_ease_look(drops[k].global_position, 1.0)
			world.interact.collect(drops[k])
	await hold(0.3)
	await fade_to(1.0, 0.25)

	# 4. 맵 곳곳의 짐승과 새: 사슴 무리, 토끼, 멧돼지, 날아오르는 까마귀 (2.6초)
	# 사람은 뒤쪽 멀리 세워 두고(2.1에서는 다가가면 짐승이 달아났다. 멧돼지는 지금도 덤빈다)
	# 따로 둔 카메라로 풀을 뜯는 무리를 가까이서 천천히 옆으로 지나가며 본다.
	_clear_notes()
	var herd := _find_herd()
	var back := _clear_view(herd, 11.0)
	var across := Vector3(-back.z, 0, back.x)
	for k in 2:
		var rp: Vector3 = herd + back * (5.2 + k * 0.9) + across * (2.3 if k == 0 else -2.9)
		rp.y = world.terrain.height_at(rp.x, rp.z)
		world.spawner.spawn_animal("rabbit", rp)
	var bp: Vector3 = herd + back * 2.2 - across * 4.2
	bp.y = world.terrain.height_at(bp.x, bp.z)
	world.spawner.spawn_animal("boar", bp)
	var cp: Vector3 = herd + back * 3.6 + across * 4.6
	cp.y = world.terrain.height_at(cp.x, cp.z)
	world.spawner._spawn_flock("crow", cp, 6)
	var crows: Node = world.birds.get_child(world.birds.get_child_count() - 1)
	place(herd + back * 36.0, 380.0, 82.0)
	# 멀리 선 사람은 하늘을 보게 해 화면 가운데에 '줍기' 같은 안내가 뜨지 않게 한다.
	world.player.camera.rotation.x = 1.3
	var cam := Camera3D.new()
	cam.fov = 62.0
	cam.far = 900.0
	world.add_child(cam)
	var eye0: Vector3 = herd + back * 11.5 + across * 1.2
	var eye1: Vector3 = herd + back * 10.5 - across * 1.0
	var aim: Vector3 = herd + Vector3(0, 0.6, 0)
	aim.y = world.terrain.height_at(herd.x, herd.z) + 0.6
	var shot_t := [0.0]
	var dolly := func() -> void:
		shot_t[0] += 1.0 / 30.0
		var e: Vector3 = eye0.lerp(eye1, clampf(shot_t[0] / 2.6, 0.0, 1.0))
		e.y = world.terrain.height_at(e.x, e.z) + 1.5
		cam.global_position = e
		cam.look_at(aim, Vector3.UP)
	dolly.call()
	cam.make_current()
	caption = "토끼·사슴·멧돼지와 새가 숲 곳곳을 돌아다닌다"
	await fade_to(0.0, 0.25, dolly)
	await hold(0.9, dolly)
	crows.take_off(cp - across * 12.0)
	await hold(1.0, dolly)
	await fade_to(1.0, 0.25, dolly)
	world.player.camera.make_current()
	cam.queue_free()

	# 5. 화승총 사냥 (2.3초)
	_clear_notes()
	var field := _find_spot(func(v: Vector3) -> bool:
		return world.terrain.forest_at(v.x, v.z) < 0.25 and world.terrain.desert_at(v.x, v.z) < 0.1 \
			and world.terrain.normal_at(v.x, v.z).y > 0.97 and not world.terrain.is_water(v.x, v.z), 40.0, 160.0)
	# 총알 길을 막지 않게 가까운 짐승만 비킨다.
	for a in world.animals.get_children():
		if a.global_position.distance_to(field) < 30.0:
			a.queue_free()
	var dir := Vector3(0.6, 0, -0.8).normalized()
	var deer_at := field + dir * 16.5
	deer_at.y = world.terrain.height_at(deer_at.x, deer_at.z)
	var deer: Node = world.spawner.spawn_animal("deer", deer_at)
	deer.rotation.y = atan2(dir.x, dir.z) + PI * 0.5
	place(field, 330.0, 84.0)
	world.player.select("gun")
	world.interact.gun_loaded = true
	world.player.hands.aiming = true
	look_at_point(deer_at + Vector3(0, 0.95, 0))
	caption = "작업대에서 만든 화승총으로 사냥한다"
	await fade_to(0.0, 0.25, func(): _track(deer))
	await hold(0.75, func(): _track(deer))
	world.player.cooldown = 0.0
	world.interact.primary()
	await hold(1.0)
	print("사슴 맞힘: %s" % str(not is_instance_valid(deer) or deer.dying > 0.0))
	world.player.hands.aiming = false
	await fade_to(1.0, 0.25)
	world.player.select("hand")

	# 6. 고친 자동차로 사막을 달린다 (2.1초)
	_clear_notes()
	var car := _vehicle("car")
	var dc: Vector2 = world.terrain.desert_c
	var road := _find_spot(func(v: Vector3) -> bool:
		if world.terrain.desert_at(v.x, v.z) < 0.85 or world.terrain.normal_at(v.x, v.z).y < 0.96:
			return false
		var ahead := v + Vector3(dc.x - v.x, 0, dc.y - v.z).normalized() * 40.0
		return world.terrain.normal_at(ahead.x, ahead.z).y > 0.93, 0.0, 90.0, Vector3(dc.x, 0, dc.y))
	var to_c := Vector3(dc.x - road.x, 0, dc.y - road.z).normalized().rotated(Vector3.UP, 0.5)
	car.repaired = true
	car._refresh_look()
	car.global_position = Vector3(road.x, world.terrain.height_at(road.x, road.z), road.z)
	car.rotation.y = atan2(to_c.x, to_c.z) + PI
	place(road + car.global_transform.basis.x * 2.2, 400.0, 84.0)
	world.chunks.build_near_now(car.global_position, 240.0)
	world.use_vehicle(car)
	car.speed_v = 9.0
	await frames(2)
	world.player.camera.rotation.x = -0.1
	caption = "고장 난 차를 고쳐 사막을 달린다"
	Input.action_press("move_forward")
	await fade_to(0.0, 0.25)
	await hold(1.5)
	await fade_to(1.0, 0.25)
	Input.action_release("move_forward")
	world.exit_vehicle(true)
	await frames(2)

	# 7. 배와 수상비행기 (2.7초)
	_clear_notes()
	var boat := _vehicle("boat")
	boat.repaired = true
	boat._refresh_look()
	place(boat.global_position, 360.0, 82.0)
	world.use_vehicle(boat)
	boat.speed_v = 6.0
	await frames(2)
	world.player.camera.rotation.x = -0.08
	caption = "배와 수상비행기로 호수와 숲을 건넌다"
	Input.action_press("move_forward")
	await fade_to(0.0, 0.25)
	await hold(0.8)
	Input.action_release("move_forward")
	world.exit_vehicle(true)
	await frames(1)
	var plane := _vehicle("plane")
	plane.repaired = true
	plane._refresh_look()
	var big: Dictionary = world.terrain.lake_of_kind("big")
	var lc: Vector2 = big["c"]
	var start := Vector3(lc.x, 0, lc.y) + Vector3(1, 0, 0.4).normalized() * (float(big["r"]) + 70.0)
	# 비행기를 먼저 하늘에 올려 두고 타야 앉을 때 앞을 본다.
	plane.flying = true
	plane.speed_v = 28.0
	plane.global_position = Vector3(start.x, maxf(world.terrain.height_at(start.x, start.z), TerrainField.WATER_Y) + 48.0, start.z)
	var to_lake := Vector3(lc.x - start.x, 0, lc.y - start.z).normalized()
	plane.rotation.y = atan2(to_lake.x, to_lake.z) + PI
	place(start, 360.0, 82.0)
	world.chunks.build_near_now(plane.global_position, 260.0)
	world.use_vehicle(plane)
	await frames(2)
	world.player.camera.rotation.x = -0.32
	Input.action_press("move_forward")
	await hold(1.4)
	await fade_to(1.0, 0.25)
	Input.action_release("move_forward")
	plane.flying = false
	world.exit_vehicle(true)
	await frames(1)

	# 8. 밤: 서리귀와 재귀가 불을 노린다 (1.8초)
	_clear_notes()
	var fire: Vector3 = world.plan["fire"]
	for w in world.wraiths.get_children():
		w.queue_free()
	place(fire + Vector3(-2.2, 0, 8.5), SurvivalState.DAY_SECONDS + 200.0, 62.0)
	look_at_point(fire + Vector3(0, 1.0, -3.0))
	var fw: Node = world.spawner.spawn_wraith("frost", fire + Vector3(-8.0, 0, -6.0))
	var aw: Node = world.spawner.spawn_wraith("ash", fire + Vector3(6.5, 0, -8.5))
	fw.fade = 1.0
	aw.fade = 1.0
	s.add("torch", 1)
	world.player.select("torch")
	caption = "밤에는 서리귀와 재귀가 불씨를 노린다"
	await fade_to(0.0, 0.25)
	await hold(1.35)
	caption = ""
	# 9. 끝 카드 (1.5초)
	await card(1.5)


# ── 장면 도구 ─────────────────────────────────────────

func frames(n: int) -> void:
	for i in n:
		await process_frame
		frame_no += 1
		overlay.queue_redraw()


func hold(seconds: float, each: Callable = Callable()) -> void:
	for i in int(round(seconds * FPS)):
		if each.is_valid():
			each.call()
		await frames(1)


func fade_to(target: float, seconds: float, each: Callable = Callable()) -> void:
	var from := fade
	var n := maxi(1, int(round(seconds * FPS)))
	for i in n:
		fade = lerpf(from, target, float(i + 1) / n)
		caption_alpha = 1.0 - fade
		if each.is_valid():
			each.call()
		await frames(1)


func card(seconds: float) -> void:
	var n := int(round(seconds * FPS))
	for i in n:
		end_card = clampf(float(i) / (0.5 * FPS), 0.0, 1.0)
		await frames(1)


func place(pos: Vector3, clock: float, ember: float) -> void:
	var p: CharacterBody3D = world.player
	var y: float = world.terrain.height_at(pos.x, pos.z)
	if world.terrain.is_water(pos.x, pos.z):
		y = maxf(y, TerrainField.WATER_Y)
	p.global_position = Vector3(pos.x, y + 0.1, pos.z)
	p.velocity = Vector3.ZERO
	world.chunks.focus = p.global_position
	world.chunks.build_near_now(p.global_position, 200.0)
	world.scatter.show_now(p.global_position)
	var s: SurvivalState = world.state
	s.clock = clock
	s.ember = ember
	s.ash_timer = 0.0
	s.dead = false
	s.life = maxf(s.life, 90.0)
	s.warmth = maxf(s.warmth, 90.0)
	if world.state.torch_time <= 0.0:
		world.state.torch_time = 200.0


func look_at_point(target: Vector3) -> void:
	var p: CharacterBody3D = world.player
	var eye: Vector3 = p.global_position + Vector3(0, 1.62, 0)
	var to := target - eye
	p.rotation.y = atan2(-to.x, -to.z)
	p.camera.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())


## 지금 보는 방향에서 target 쪽으로 조금씩 돌린다 (k=1이면 바로)
func _ease_look(target: Vector3, k: float) -> void:
	var p: CharacterBody3D = world.player
	var eye: Vector3 = p.camera.global_position
	var to := target - eye
	p.rotation.y = lerp_angle(p.rotation.y, atan2(-to.x, -to.z), k)
	p.camera.rotation.x = lerpf(p.camera.rotation.x, atan2(to.y, Vector2(to.x, to.z).length()), k)


func _track(a: Node) -> void:
	if is_instance_valid(a):
		_ease_look(a.global_position + Vector3(0, 0.95, 0), 0.5)


func _clear_notes() -> void:
	world.state.notes.clear()
	world.hud.notes.clear()
	world.hud.toasts.clear()


func _vehicle(kind: String) -> Node:
	for v in world.vehicles.get_children():
		if v.kind == kind:
			return v
	return null


## felled_tree.gd와 같은 시드로 이 나무가 쓰러질 방향을 미리 안다.
func _fall_dir(i: int) -> Vector3:
	var r := RandomNumberGenerator.new()
	r.seed = hash(Vector3i(i, world.world_seed, 7))
	var a := r.randf() * TAU
	return Vector3(sin(a), 0, cos(a))


## 출발지 근처, 평평한 곳의 단풍나무 중 머뭇거림이 짧고 빨리 쓰러지는 나무
func _pick_tree() -> int:
	var forest: Node = world.forest
	var best := -1
	var best_d := INF
	for i in forest.positions.size():
		if forest.kinds[i] != 1 or not forest.standing(i):
			continue
		var p: Vector3 = forest.positions[i]
		var d := Vector2(p.x, p.z).length()
		if d < 26.0 or d > 90.0 or world.terrain.normal_at(p.x, p.z).y < 0.97:
			continue
		var r := RandomNumberGenerator.new()
		r.seed = hash(Vector3i(i, world.world_seed, 7))
		r.randf()
		var hesitate := r.randf_range(0.35, 1.4)
		r.randf_range(0.04, 0.11)
		var speed := r.randf_range(0.8, 1.3)
		if hesitate > 0.6 or speed < 1.05:
			continue
		# 쓰러지는 쪽이 탁 트여 있어야 잘 보인다.
		var fall := _fall_dir(i)
		var open := true
		for j in forest.trees_near(p + fall * 5.0, 3.5):
			if j != i and forest.standing(j):
				open = false
				break
		if open and d < best_d:
			best_d = d
			best = i
	if best < 0:
		for i in forest.positions.size():
			if forest.kinds[i] == 1 and forest.standing(i):
				return i
	return best


## 탁 트인 곳에서 사슴이 셋 이상 모인 무리의 가운데. 없으면 출발지 가까운 풀밭에 무리를 하나 둔다.
func _find_herd() -> Vector3:
	var best := Vector3.INF
	var best_score := -INF
	var deer: Array = world.animals.get_children().filter(func(a: Node) -> bool: return a.kind == "deer" and a.alive())
	for a in deer:
		var p: Vector3 = a.global_position
		if world.terrain.forest_at(p.x, p.z) > 0.45 or world.terrain.normal_at(p.x, p.z).y < 0.95:
			continue
		var group: Array = deer.filter(func(b: Node) -> bool: return b.global_position.distance_to(p) < 9.0)
		if group.size() < 3:
			continue
		var c := Vector3.ZERO
		for b in group:
			c += b.global_position
		c /= float(group.size())
		var score := float(group.size()) * 100.0 - Vector2(c.x, c.z).length()
		if score > best_score:
			best_score = score
			best = c
	if best == Vector3.INF:
		best = _find_spot(func(v: Vector3) -> bool: return world.terrain.forest_at(v.x, v.z) < 0.3 and world.terrain.normal_at(v.x, v.z).y > 0.96, 40.0, 140.0)
		best.y = world.terrain.height_at(best.x, best.z)
		world.spawner._spawn_group("deer", best, 3)
	return best


## 무리를 볼 카메라 방향(무리에서 카메라로). 카메라 시야(좌우 약 50도) 안에서
## 무리보다 가까이 선 나무가 가장 적은 쪽을 고른다. 카메라 가까운 나무일수록 크게 가린다.
func _clear_view(at: Vector3, dist: float) -> Vector3:
	var forest: Node = world.forest
	var best := Vector3(0, 0, 1)
	var best_n := INF
	for k in 36:
		var a := float(k) / 36.0 * TAU
		var d := Vector3(cos(a), 0, sin(a))
		var cam := at + d * dist
		if world.terrain.is_water(cam.x, cam.z) or world.terrain.normal_at(cam.x, cam.z).y < 0.92:
			continue
		var n := 0.0
		for j in forest.trees_near(cam, dist + 4.0):
			if not forest.standing(j):
				continue
			var tp: Vector3 = forest.positions[j]
			var rel := Vector3(tp.x - cam.x, 0, tp.z - cam.z)
			var r := rel.length()
			if r < 1.0:
				n += 50.0
				continue
			if rel.angle_to(-d) < 0.9 + atan(2.2 / r):
				n += 1.0 + 30.0 / r
		# 카메라 뒤쪽 바로 곁의 나무도 화면 가장자리를 가린다.
		for j in forest.trees_near(cam, 3.0):
			if forest.standing(j):
				n += 8.0
		if n < best_n:
			best_n = n
			best = d
	print("짐승 장면: 시야를 가리는 나무 점수 %.1f" % best_n)
	return best


func _find_spot(accept: Callable, min_r: float, max_r: float, center := Vector3.ZERO) -> Vector3:
	var r := RandomNumberGenerator.new()
	r.seed = 99
	var p: Vector3 = world.terrain.random_land(r, Vector2(center.x, center.z), min_r, max_r, accept, 400)
	if p == Vector3.INF:
		return Vector3(center.x + min_r, 0, center.z)
	return p


func _draw_overlay() -> void:
	var view := overlay.size
	if caption != "" and caption_alpha > 0.01:
		var w := UiKit.text_width(caption, 24, UiKit.title_font()) + 44.0
		var rect := Rect2(28.0, view.y - 196.0, w, 46.0)
		UiKit.panel(overlay, rect, Color(0.04, 0.06, 0.08, 0.78 * caption_alpha), Color(1.0, 0.62, 0.28, 0.55 * caption_alpha), 23)
		UiKit.text(overlay, caption, rect.position + Vector2(22.0, 31.0), 24, Color(UiKit.TEXT, caption_alpha), UiKit.title_font())
	if fade > 0.0:
		overlay.draw_rect(Rect2(Vector2.ZERO, view), Color(0, 0, 0, fade))
	if end_card > 0.0:
		overlay.draw_rect(Rect2(Vector2.ZERO, view), Color(0.02, 0.03, 0.04, 0.74 * end_card))
		var c := view * 0.5
		UiKit.text_center(overlay, "불씨의 숲 2.1", c.x, c.y - 10.0, 64, Color(UiKit.TEXT, end_card), UiKit.title_font())
		UiKit.text_center(overlay, "맨손으로 시작해 등불 속 불씨를 지켜라", c.x, c.y + 40.0, 22, Color(UiKit.WARM, end_card))
		UiKit.text_center(overlay, "나무 베기 · 사냥 · 자동차와 배와 수상비행기 · 1km 숲과 사막 · LAN 협동", c.x, c.y + 76.0, 16, Color(UiKit.DIM, end_card))
		UiKit.text_center(overlay, "Godot 4 · 2.1 미리보기 화면", c.x, c.y + 104.0, 14, Color(UiKit.DIM, end_card * 0.8))
