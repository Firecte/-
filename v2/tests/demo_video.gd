extends SceneTree
## 20초 소개 영상. 실제 게임을 대본대로 움직여 Godot 무비 메이커로 녹화한다.
##   xvfb-run -a godot --path v2 --resolution 1280x720 --fixed-fps 30 \
##       --write-movie /tmp/demo/frame.png --script res://tests/demo_video.gd
##   ffmpeg -framerate 30 -i /tmp/demo/frame%08d.png -i /tmp/demo/frame.wav \
##       -c:v libx264 -crf 18 -pix_fmt yuv420p -c:a aac -shortest demo.mp4
## 장면: 타이틀 → 가지 꺾어 불씨 먹이기 → 솔방울 받기 → 해 질 녘 낚시 → 밤의 서리귀 → 봉화대 밝히기

const FPS := 30

var world: Node
var overlay: Control
var fade := 0.0
var caption := ""
var caption_alpha := 0.0
var end_card := 0.0


func _initialize() -> void:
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
	await frames(1)
	world.menu.show_title(false)
	await _run()
	quit()


func _run() -> void:
	# 1. 타이틀 (2.2초)
	await hold(1.9)
	await fade_to(1.0, 0.3)
	world.start_game(false)
	var s: SurvivalState = world.state
	s.inventory["branch"] = 5
	s.inventory["resin"] = 2
	s.inventory["tallow"] = 1
	s.inventory["stone"] = 3
	s.inventory["cooked"] = 1
	s.inventory["berry"] = 2
	_clear_notes()

	# 2. 낮: 단풍나무 가지를 꺾어 불씨에 넣는다 (3.3초)
	var tree := _pick_tree(1, 9.0, 22.0)
	var tp: Vector3 = world.forest.positions[tree]
	var away := Vector3(-tp.x, 0, -tp.z).normalized()
	var spot := tp + away * 4.4
	# 불씨 84에서는 빈자리(16)에 가장 잘 맞는 연료가 나뭇가지(+8)라 Q가 가지를 넣는다.
	place(spot, _yaw_to(spot, tp) + 0.22, -0.04, 280.0, 84.0)
	caption = "가지를 꺾어 등불 속 불씨에 넣는다"
	await fade_to(0.0, 0.25)
	await turn_and_walk(_yaw_to(spot, tp), -0.02, 0.55)
	await hold(0.15)
	world.primary_action()
	await hold(0.55)
	world.player.cooldown = 0.0
	world.primary_action()
	await hold(0.6)
	key(KEY_Q)
	await hold(0.9)
	await fade_to(1.0, 0.25)

	# 3. 솔방울 받기 미니게임 (3.2초)
	place(Vector3(4, 0, 8), 0.6, -0.05, 300.0, 74.0)
	world.open_minigame("catch", null)
	var catch_panel: Control = world.active_minigame
	for i in 40:
		_auto_basket(catch_panel, 0.05)
		catch_panel.model.update(0.05)
	catch_panel.t = 2.0
	catch_panel.seen_events = catch_panel.model.events.size()
	caption = "미니게임으로 연료와 불씨석을 모은다"
	await fade_to(0.0, 0.2, func(): _auto_basket(catch_panel, 1.0 / FPS))
	await hold(2.6, func(): _auto_basket(catch_panel, 1.0 / FPS))
	await fade_to(1.0, 0.25, func(): _auto_basket(catch_panel, 1.0 / FPS))
	world.close_minigame(catch_panel.model.rewards())
	_clear_notes()

	# 4. 해 질 녘 호수 낚시 (3.5초)
	var hill := TerrainField.POND + Vector2(-0.8, 0.6).normalized() * 10.5
	var to_pond := (TerrainField.POND - hill).normalized()
	place(Vector3(hill.x, 0, hill.y), atan2(-to_pond.x, -to_pond.y), -0.3, SurvivalState.DAY_SECONDS - 70.0, 70.0)
	await frames(2)
	world.open_minigame("fishing", null)
	var fish: Control = world.active_minigame
	fish.model.wait = 1.0
	fish.model.nibbles.assign([0.35])
	caption = "해 질 녘 호수 낚시"
	await fade_to(0.0, 0.25)
	await until(func(): return fish.model.phase == FishingModel.Phase.BITE, 1.2)
	await hold(0.2)
	key(KEY_SPACE, true)
	await frames(1)
	fish.model.species = FishingModel.SPECIES[1]
	fish.model.progress = 0.7
	fish.model.tension = 0.3
	fish.model.thrash = 0.0
	fish.model.thrash_timer = 9.0
	await until(func(): return fish.model.done(), 2.0)
	key(KEY_SPACE, false)
	await hold(0.55)
	await fade_to(1.0, 0.25)
	fish.end_timer = 0.0
	await frames(2)
	_clear_notes()

	# 5. 밤: 불씨가 약하면 서리귀가 다가온다. 연료를 넣으면 빛이 커져 물러난다. (4.0초)
	var night_spot := Vector3(40, 0, -30)
	place(night_spot, 1.0, -0.05, SurvivalState.DAY_SECONDS + 200.0, 11.0)
	s.inventory["tallow"] = 1
	s.inventory["resin"] = 2
	var fwd := Vector3(-sin(1.0), 0, -cos(1.0))
	var side := Vector3(-fwd.z, 0, fwd.x)
	for i in 3:
		var w := Node3D.new()
		w.set_script(load("res://scripts/actors/frost_wraith.gd"))
		w.world = world
		world.wraiths.add_child(w)
		var p: Vector3 = world.player.global_position + fwd * (6.5 + i * 1.6) + side * (float(i) - 1.0) * 2.6
		p.y = world.terrain.height_at(p.x, p.z)
		w.global_position = p
		w.fade = 1.0
	caption = "불씨가 약하면 서리귀가 다가온다"
	await fade_to(0.0, 0.25)
	await hold(1.9)
	caption = "연료를 넣어 불씨를 살리면 빛이 커져 물러난다"
	key(KEY_Q)
	await hold(0.35)
	key(KEY_Q)
	await hold(1.2)
	await fade_to(1.0, 0.25)
	for w in world.wraiths.get_children():
		w.queue_free()
	_clear_notes()

	# 6. 봉화대에 불씨를 나눠 밝힌다 + 마지막 카드 (3.8초)
	var b: Node3D = world.beacons.get_child(0)
	var bp: Vector3 = b.global_position
	var from := bp + Vector3(7.5, 0, 7.5)
	place(from, _yaw_to(from, bp), 0.02, SurvivalState.DAY_SECONDS + 260.0, 82.0)
	caption = "봉화대를 밝혀 숲에 불을 되돌린다"
	await fade_to(0.0, 0.25)
	key(KEY_W, true)
	await hold(0.45)
	key(KEY_W, false)
	await hold(0.3)
	world.light_beacon(b)
	await pitch_to(0.16, 1.3)
	caption = ""
	await card(1.6)


# ── 장면 도구 ─────────────────────────────────────────

func frames(n: int) -> void:
	for i in n:
		await process_frame
		overlay.queue_redraw()


func hold(seconds: float, each: Callable = Callable()) -> void:
	for i in int(round(seconds * FPS)):
		if each.is_valid():
			each.call()
		await frames(1)


func until(cond: Callable, limit: float) -> void:
	for i in int(round(limit * FPS)):
		if cond.call():
			return
		await frames(1)


func fade_to(target: float, seconds: float, each: Callable = Callable()) -> void:
	var start := fade
	var n := maxi(1, int(round(seconds * FPS)))
	for i in n:
		fade = lerpf(start, target, float(i + 1) / n)
		caption_alpha = 1.0 - fade
		if each.is_valid():
			each.call()
		await frames(1)


func card(seconds: float) -> void:
	var n := int(round(seconds * FPS))
	for i in n:
		end_card = clampf(float(i) / (0.5 * FPS), 0.0, 1.0)
		await frames(1)


func place(pos: Vector3, yaw: float, pitch: float, clock: float, ember: float) -> void:
	var p: CharacterBody3D = world.player
	p.global_position = Vector3(pos.x, world.terrain.height_at(pos.x, pos.z) + 0.1, pos.z)
	p.velocity = Vector3.ZERO
	p.rotation.y = yaw
	p.camera.rotation.x = pitch
	world.state.clock = clock
	world.state.ember = ember
	world.state.ash_timer = 0.0
	world.state.warmth = maxf(world.state.warmth, 90.0)


func turn_and_walk(yaw: float, pitch: float, walk_seconds: float) -> void:
	var p: CharacterBody3D = world.player
	var y0 := p.rotation.y
	var x0: float = p.camera.rotation.x
	key(KEY_W, true)
	var n := int(round(walk_seconds * FPS))
	for i in n:
		var k := smoothstep(0.0, 1.0, float(i + 1) / n)
		p.rotation.y = lerp_angle(y0, yaw, k)
		p.camera.rotation.x = lerpf(x0, pitch, k)
		await frames(1)
	key(KEY_W, false)


func pitch_to(pitch: float, seconds: float) -> void:
	var p: CharacterBody3D = world.player
	var x0: float = p.camera.rotation.x
	var n := int(round(seconds * FPS))
	for i in n:
		p.camera.rotation.x = lerpf(x0, pitch, smoothstep(0.0, 1.0, float(i + 1) / n))
		await frames(1)


func key(code: Key, pressed: Variant = null) -> void:
	# pressed를 주지 않으면 눌렀다 떼기.
	if pressed == null:
		_send_key(code, true)
		_send_key(code, false)
	else:
		_send_key(code, bool(pressed))


func _send_key(code: Key, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = down
	Input.parse_input_event(ev)


func _clear_notes() -> void:
	world.state.notes.clear()
	world.hud.notes.clear()
	world.hud.toasts.clear()


func _yaw_to(from: Vector3, to: Vector3) -> float:
	var d := to - from
	return atan2(-d.x, -d.z)


## 출발지 근처의 나무 하나 (종류, 최소·최대 거리)
func _pick_tree(kind: int, min_r: float, max_r: float) -> int:
	var f: Node = world.forest
	var best := 0
	var best_d := INF
	for i in f.positions.size():
		if f.kinds[i] != kind:
			continue
		var d: float = Vector2(f.positions[i].x, f.positions[i].z).length()
		if d < min_r or d > max_r:
			continue
		if absf(d - (min_r + max_r) * 0.5) < best_d:
			best_d = absf(d - (min_r + max_r) * 0.5)
			best = i
	return best


## 솔방울 받기 자동 조종: 가장 낮은 솔방울을 쫓고 얼음은 피한다.
func _auto_basket(panel: Control, dt: float) -> void:
	var m: CatchModel = panel.model
	var target := m.basket
	var lowest := -1.0
	for it in m.items:
		var y: float = it["y"]
		if it["kind"] != "frost" and y < CatchModel.LINE and y > lowest:
			lowest = y
			target = it["x"]
	m.move_basket(clampf(target - m.basket, -1.6 * dt, 1.6 * dt))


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
		overlay.draw_rect(Rect2(Vector2.ZERO, view), Color(0.02, 0.03, 0.04, 0.72 * end_card))
		var c := view * 0.5
		UiKit.text_center(overlay, "불씨의 숲 2.0", c.x, c.y - 6.0, 64, Color(UiKit.TEXT, end_card), UiKit.title_font())
		UiKit.text_center(overlay, "불씨가 꺼지면 끝이다  ·  사냥하고, 줍고, 놀며 불을 지켜라", c.x, c.y + 44.0, 20, Color(UiKit.WARM, end_card))
		UiKit.text_center(overlay, "Godot 4 개발 중 화면", c.x, c.y + 80.0, 15, Color(UiKit.DIM, end_card))
