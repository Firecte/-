extends SceneTree
## 터치 조작 검사 (2.13 안드로이드판): 손가락 입력을 흉내 내 실제 게임에서 이동·둘러보기·버튼을 확인한다.
##   godot --headless --path v2 --script res://tests/touch_test.gd -- --touch
## 휴대폰 실기기의 감촉(버튼 크기, 손가락 가림)은 사람이 직접 확인해야 한다.

const SEED := 20261216

var failures := 0
var checks := 0
var world: Node
var touch: Control


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL  %s" % label)
	else:
		print("ok    %s" % label)


func frames(n: int) -> void:
	for i in n:
		await physics_frame


## 시험 좌표(1280×720 기준 화면)를 실제 창 픽셀로 바꾼다. 헤드리스 창은 64×64라 크게 줄어든다.
func to_window(p: Vector2) -> Vector2:
	return root.get_final_transform() * p


func finger(index: int, pos: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = to_window(pos)
	e.pressed = pressed
	Input.parse_input_event(e)


func drag(index: int, pos: Vector2, rel: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = to_window(pos)
	e.relative = root.get_final_transform().basis_xform(rel)
	Input.parse_input_event(e)


func tap(pos: Vector2) -> void:
	finger(0, pos, true)
	await frames(2)
	finger(0, pos, false)
	await frames(2)


func button_center(id: String) -> Vector2:
	for b in touch.buttons(touch.size):
		if b.id == id:
			return (b.rect as Rect2).get_center() if b.has("rect") else (b.c as Vector2)
	return Vector2(-1, -1)


func _initialize() -> void:
	SaveGame.path = "user://touch_test_save.json"
	Records.path = "user://touch_test_records.json"
	Settings.path = "user://touch_test_settings.cfg"
	SaveGame.erase()
	World.next_mode = ""
	World.test_seed = SEED
	world = load("res://scenes/main.tscn").instantiate()
	world.set_meta("skip_save", true)
	root.add_child(world)
	while not world.built:
		await process_frame
	await frames(5)
	check(TouchMode.active, "touch mode is on with --touch")
	touch = world.touch
	check(touch != null, "touch controls are built")
	var mouse_bound := false
	for ev in InputMap.action_get_events("attack"):
		if ev is InputEventMouseButton:
			mouse_bound = true
	check(not mouse_bound, "a finger's emulated mouse click is not bound to attack")
	check(Controls.key_label("use") == "줍기 버튼" and Controls.fmt("({feed})") == "(연료 버튼)" and Controls.hint("attack", "베기") == "[쓰기]  베기", "hints name the touch buttons")
	check(touch.mode() == "", "no touch buttons on the title screen")
	world.menu.hide_all()
	world.start_game(false)
	await frames(10)
	check(touch.mode() == "walk", "walking buttons appear in game")
	check(Input.mouse_mode != Input.MOUSE_MODE_CAPTURED, "touch never captures the mouse")
	var view: Vector2 = touch.size
	var player: CharacterBody3D = world.player

	# 이동 스틱: 왼쪽 아래를 누르고 위로 끌면 앞으로 걷는다
	var start := player.global_position
	var fwd := -player.global_transform.basis.z
	finger(0, Vector2(200, view.y - 160), true)
	await frames(2)
	drag(0, Vector2(200, view.y - 240), Vector2(0, -80))
	await frames(60)
	check(Input.get_vector("move_left", "move_right", "move_forward", "move_back").y < -0.9, "stick pushed up = full forward")
	var moved := (player.global_position - start)
	check(moved.dot(fwd) > 1.5, "dragging the stick walks forward (%.1fm)" % moved.dot(fwd))
	finger(0, Vector2(200, view.y - 240), false)
	await frames(3)
	check(Input.get_vector("move_left", "move_right", "move_forward", "move_back") == Vector2.ZERO, "lifting the finger stops")

	# 둘러보기: 오른쪽 화면을 끌면 고개를 돌린다. 흉내 낸 클릭은 쓰기가 아니다.
	var yaw := player.rotation.y
	finger(1, Vector2(view.x * 0.6, 300), true)
	await frames(2)
	check(not Input.is_action_pressed("attack"), "touching the look area does not swing")
	drag(1, Vector2(view.x * 0.6 + 100, 300), Vector2(100, 0))
	await frames(2)
	finger(1, Vector2(view.x * 0.6 + 100, 300), false)
	await frames(2)
	check(absf(angle_difference(yaw, player.rotation.y)) > 0.3, "dragging right turns the view")

	# 두 손가락: 걸으면서 둘러보기
	start = player.global_position
	yaw = player.rotation.y
	finger(0, Vector2(180, view.y - 160), true)
	finger(1, Vector2(view.x * 0.55, 320), true)
	await frames(2)
	drag(0, Vector2(180, view.y - 240), Vector2(0, -80))
	drag(1, Vector2(view.x * 0.55 - 60, 320), Vector2(-60, 0))
	await frames(40)
	check(player.global_position.distance_to(start) > 1.0 and absf(angle_difference(yaw, player.rotation.y)) > 0.15, "walk and look at the same time")
	finger(0, Vector2(180, view.y - 240), false)
	finger(1, Vector2(view.x * 0.55 - 60, 320), false)
	await frames(3)

	# 쓰기 버튼: 누르는 동안 눌림, 떼면 놓임
	var atk := button_center("attack")
	finger(2, atk, true)
	await frames(3)
	check(Input.is_action_pressed("attack"), "holding the attack button presses attack")
	await frames(30)
	check(Input.is_action_pressed("attack"), "attack stays pressed while held (repeats)")
	finger(2, atk, false)
	await frames(3)
	check(not Input.is_action_pressed("attack"), "releasing the attack button lets go")

	# 달리기 켜기
	await tap(button_center("run"))
	check(touch.run_on, "run button toggles running on")
	finger(0, Vector2(200, view.y - 160), true)
	await frames(2)
	drag(0, Vector2(200, view.y - 240), Vector2(0, -80))
	await frames(5)
	check(Input.is_action_pressed("run") and world.state.running, "running while the stick is pushed")
	finger(0, Vector2(200, view.y - 240), false)
	await frames(3)
	check(not touch.run_on and not Input.is_action_pressed("run"), "running stops when the stick is released")

	# 도구 칸 누르기
	world.state.grant({"axe": 1})
	var rects: Array = world.hud.hotbar_rects(view)
	await tap((rects[1] as Rect2).get_center())
	check(player.held == "axe", "tapping slot 2 takes the axe")
	await tap((rects[0] as Rect2).get_center())
	check(player.held == "hand", "tapping slot 1 goes back to bare hands")

	# 창 버튼과 뒤로 가기
	await tap(button_center("inventory"))
	check(world.menu.current == "bag", "bag button opens the bag")
	check(touch.mode() == "", "buttons hide while a window is open")
	world.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await frames(3)
	check(world.menu.current == "", "back closes the bag")
	await tap(button_center("missions"))
	check(world.menu.current == "missions", "missions button opens missions")
	world.menu.resume()
	await frames(3)
	world.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await frames(3)
	check(world.menu.current == "pause", "back in game opens the pause menu")
	world.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await frames(3)
	check(world.menu.current == "" and not paused, "back again resumes")
	await tap(world.hud.minimap_rect(view).get_center())
	check(world.menu.current == "map", "tapping the minimap opens the full map")
	world.menu.resume()
	await frames(3)

	# 휴대폰을 내려놓으면(다른 앱) 멈춘다
	world.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	await frames(2)
	check(world.menu.current == "pause", "leaving the app pauses the game")
	world.menu.resume()
	await frames(3)

	# 버튼끼리, 도구 칸·미니맵과 겹치지 않는다 (1280·1600 가로 모두)
	for w in [1280.0, 1600.0]:
		var v := Vector2(w, 720.0)
		var list: Array = touch.buttons(v, "walk")
		var overlap := false
		for i in list.size():
			for j in range(i + 1, list.size()):
				if _hits(list[i], list[j]):
					overlap = true
					printerr("  overlap %s / %s" % [list[i].id, list[j].id])
			for r in world.hud.hotbar_rects(v):
				if _rect_of(list[i]).intersects(r):
					overlap = true
					printerr("  overlap %s / hotbar" % list[i].id)
			if _rect_of(list[i]).intersects(world.hud.minimap_rect(v)):
				overlap = true
				printerr("  overlap %s / minimap" % list[i].id)
		check(not overlap, "buttons do not overlap at %dx720" % int(w))

	# 미니게임 중에는 [그만두기]만
	check(touch.buttons(view, "minigame").size() == 1, "minigame shows only the quit button")

	print("%d checks, %d failed" % [checks, failures])
	world.queue_free()
	await process_frame
	quit(1 if failures > 0 else 0)


func _hits(a: Dictionary, b: Dictionary) -> bool:
	if a.has("c") and b.has("c"):
		return (a.c as Vector2).distance_to(b.c) < float(a.r) + float(b.r) + 4.0
	return _rect_of(a).intersects(_rect_of(b))


func _rect_of(b: Dictionary) -> Rect2:
	if b.has("rect"):
		return b.rect
	var r: float = b.r
	return Rect2(b.c - Vector2(r, r), Vector2(r, r) * 2.0)
