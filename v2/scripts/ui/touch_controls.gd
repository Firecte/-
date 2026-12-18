extends Control
## 터치 화면 조작 (2.13 안드로이드판).
## 왼쪽 화면: 누른 자리에 생기는 이동 스틱. 오른쪽 화면: 끌어서 둘러보기.
## 오른쪽 아래: 쓰기·줍기·점프·겨누기와 연료·모닥불·먹기·달리기. 미니맵 밑: 제작·가방·지도·임무·메뉴.
## 도구 칸과 미니맵도 누를 수 있다. 버튼은 키를 누른 것과 같은 동작(InputEventAction)을 보낸다.

var world: Node

## 손가락 번호 → {"role": "stick"|"look"|"button"|"tap", "id": 버튼 이름}
var touches := {}
var stick_index := -1
var stick_origin := Vector2.ZERO
var stick_pos := Vector2.ZERO
var stick_vec := Vector2.ZERO
var run_on := false
## 누르고 있는 버튼 이름 → 보낸 동작
var held := {}
var repeat_t := 0.0
var last_mode := ""
var t := 0.0

const STICK_R := 72.0
const DEAD := 0.12
const REPEAT := 0.3
const MOVE := ["move_left", "move_right", "move_forward", "move_back"]


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## 지금 보여 줄 버튼 묶음: "" (숨김), "walk", "vehicle", "minigame"
func mode() -> String:
	if world == null or not world.built or not world.playing or world.state.dead:
		return ""
	if world.menu_open():
		return ""
	if world.active_minigame != null:
		return "minigame"
	if world.player.vehicle != null:
		return "vehicle"
	return "walk"


## 버튼 자리. 기준 화면은 높이 720(가로는 휴대폰 비율에 따라 1280~1600).
## kind: hold(누르는 동안), repeat(누르는 동안 되풀이), toggle(달리기)
func buttons(view: Vector2, m: String = "") -> Array:
	if m == "":
		m = mode()
	var k := Settings.touch_size
	var w := view.x
	var h := view.y
	var out := []
	if m == "minigame":
		out.append({"id": "quit", "label": "그만두기", "action": "pause", "rect": Rect2(w - 150, 18, 132, 46)})
		return out
	if m == "":
		return out
	# 미니맵 밑 창 버튼
	var mini: Rect2 = world.hud.minimap_rect(view)
	var row := [["craft", "제작"], ["inventory", "가방"], ["map", "지도"], ["missions", "임무"], ["pause", "메뉴"]]
	if m == "vehicle":
		row = [["map", "지도"], ["pause", "메뉴"]]
	var bw := 54.0
	var x := w - 18.0 - row.size() * bw - (row.size() - 1) * 6.0
	var y := mini.end.y + 12.0
	for r in row:
		out.append({"id": r[0], "label": r[1], "action": r[0], "rect": Rect2(x, y, bw, 38)})
		x += bw + 6.0
	if m == "vehicle":
		out.append({"id": "use", "label": "내리기", "action": "use", "c": Vector2(w - 252, h - 104), "r": 46.0 * k})
		if world.player.vehicle.kind == "plane":
			out.append({"id": "jump", "label": "오르기", "action": "jump", "c": Vector2(w - 118, h - 150), "r": 58.0 * k})
			out.append({"id": "descend", "label": "내려가기", "action": "descend", "c": Vector2(w - 110, h - 292), "r": 44.0 * k})
		return out
	out.append({"id": "attack", "label": "쓰기", "action": "attack", "c": Vector2(w - 118, h - 150), "r": 62.0 * k, "kind": "repeat"})
	out.append({"id": "use", "label": "줍기", "action": "use", "c": Vector2(w - 252, h - 104), "r": 46.0 * k})
	out.append({"id": "jump", "label": "점프", "action": "jump", "c": Vector2(w - 214, h - 236), "r": 40.0 * k})
	out.append({"id": "aim", "label": "겨누기", "action": "aim", "c": Vector2(w - 96, h - 292), "r": 40.0 * k})
	out.append({"id": "feed", "label": "연료", "action": "feed", "c": Vector2(w - 82, h - 374), "r": 32.0 * k})
	out.append({"id": "campfire", "label": "모닥불", "action": "campfire", "c": Vector2(w - 160, h - 374), "r": 32.0 * k})
	out.append({"id": "eat", "label": "먹기", "action": "eat", "c": Vector2(w - 238, h - 374), "r": 32.0 * k})
	out.append({"id": "run", "label": "달리기", "action": "run", "c": Vector2(w - 344, h - 58), "r": 34.0 * k, "kind": "toggle"})
	return out


func _hit(b: Dictionary, p: Vector2) -> bool:
	if b.has("rect"):
		return (b.rect as Rect2).grow(6).has_point(p)
	return p.distance_to(b.c) <= float(b.r) + 8.0


func button_at(p: Vector2) -> Dictionary:
	for b in buttons(size):
		if _hit(b, p):
			return b
	return {}


## 도구 칸 번호(0~5), 없으면 -1
func slot_at(p: Vector2) -> int:
	if mode() != "walk":
		return -1
	var rects: Array = world.hud.hotbar_rects(size)
	for i in rects.size():
		if (rects[i] as Rect2).grow(3).has_point(p):
			return i
	return -1


# ── 입력 ─────────────────────────────────────────────

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var e := event as InputEventScreenTouch
		if e.pressed:
			_down(e.index, e.position)
		else:
			_up(e.index)
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		_drag(d.index, d.position, d.relative)


func _down(index: int, p: Vector2) -> void:
	var m := mode()
	if m == "":
		return
	var b := button_at(p)
	if not b.is_empty():
		touches[index] = {"role": "button", "id": b.id}
		_press(b)
		return
	if m == "minigame":
		return
	var slot := slot_at(p)
	if slot >= 0:
		touches[index] = {"role": "tap"}
		_tap("slot_%d" % (slot + 1))
		return
	if Settings.show_minimap and world.hud.minimap_rect(size).has_point(p):
		touches[index] = {"role": "tap"}
		_tap("map")
		return
	if p.x < size.x * 0.42 and stick_index < 0:
		stick_index = index
		stick_origin = _stick_home(p)
		stick_pos = p
		touches[index] = {"role": "stick"}
		_update_stick()
		return
	touches[index] = {"role": "look"}


func _up(index: int) -> void:
	if not touches.has(index):
		return
	var info: Dictionary = touches[index]
	touches.erase(index)
	match info.role:
		"stick":
			stick_index = -1
			stick_vec = Vector2.ZERO
			run_on = false
			_apply_move()
		"button":
			_release(str(info.id))


func _drag(index: int, p: Vector2, rel: Vector2) -> void:
	if not touches.has(index):
		return
	match touches[index].role:
		"stick":
			stick_pos = p
			_update_stick()
		"look":
			if world.player != null:
				world.player.touch_look(rel)


## 스틱 가운데: 누른 자리(화면 가장자리에 너무 붙으면 안쪽으로)
func _stick_home(p: Vector2) -> Vector2:
	return Vector2(clampf(p.x, STICK_R + 16.0, size.x * 0.42), clampf(p.y, size.y * 0.35, size.y - STICK_R - 16.0))


func _update_stick() -> void:
	var v := (stick_pos - stick_origin) / STICK_R
	if v.length() > 1.0:
		# 손가락이 멀리 가면 스틱 가운데가 따라온다
		stick_origin = stick_pos - v.normalized() * STICK_R
		v = v.normalized()
	stick_vec = v if v.length() > DEAD else Vector2.ZERO
	_apply_move()


func _apply_move() -> void:
	var v := stick_vec
	_axis("move_left", maxf(0.0, -v.x))
	_axis("move_right", maxf(0.0, v.x))
	_axis("move_forward", maxf(0.0, -v.y))
	_axis("move_back", maxf(0.0, v.y))
	if run_on and v != Vector2.ZERO:
		Input.action_press("run")
	else:
		Input.action_release("run")


func _axis(action: String, s: float) -> void:
	if s > 0.01:
		Input.action_press(action, s)
	else:
		Input.action_release(action)


func _press(b: Dictionary) -> void:
	var kind: String = b.get("kind", "hold")
	if kind == "toggle":
		run_on = not run_on
		_apply_move()
		return
	held[b.id] = b.action
	repeat_t = REPEAT
	TouchMode.send(b.action, true)


func _release(id: String) -> void:
	if not held.has(id):
		return
	var action: String = held[id]
	held.erase(id)
	TouchMode.send(action, false)


func _tap(action: String) -> void:
	TouchMode.send(action, true)
	TouchMode.send(action, false)


## 창이 열리거나 미니게임이 시작되면 누르던 것을 모두 놓는다.
func release_all() -> void:
	for id in held.keys():
		_release(str(id))
	touches.clear()
	stick_index = -1
	stick_vec = Vector2.ZERO
	run_on = false
	_apply_move()


func _process(delta: float) -> void:
	t += delta
	var m := mode()
	if m != last_mode:
		if last_mode != "":
			release_all()
		last_mode = m
	# 쓰기 버튼을 누르고 있으면 도끼질·채집을 되풀이한다
	if held.has("attack"):
		repeat_t -= delta
		if repeat_t <= 0.0:
			repeat_t = REPEAT
			TouchMode.send("attack", false)
			TouchMode.send("attack", true)
	queue_redraw()


# ── 그리기 ───────────────────────────────────────────

func _draw() -> void:
	var m := mode()
	if m == "":
		return
	if m != "minigame":
		_draw_stick()
	for b in buttons(size, m):
		var on: bool = held.has(b.id) or (b.id == "run" and run_on)
		var fill := Color(1.0, 0.58, 0.2, 0.55) if on else Color(0.05, 0.07, 0.09, 0.42)
		var edge := Color(1.0, 0.75, 0.45, 0.9) if on else Color(1, 1, 1, 0.32)
		if b.has("rect"):
			var r: Rect2 = b.rect
			UiKit.panel(self, r, fill, edge, 10)
			UiKit.text_center(self, b.label, r.get_center().x, r.get_center().y + 6, 15, UiKit.TEXT)
			continue
		var c: Vector2 = b.c
		var rad: float = b.r
		draw_circle(c, rad, fill)
		draw_arc(c, rad, 0.0, TAU, 40, edge, 2.0, true)
		var fs := 17 if rad >= 50.0 else (15 if rad >= 38.0 else 13)
		UiKit.text_center(self, b.label, c.x, c.y + fs * 0.35, fs, UiKit.TEXT)


func _draw_stick() -> void:
	var home := Vector2(150.0, size.y - 170.0)
	var base := stick_origin if stick_index >= 0 else home
	var a := 0.9 if stick_index >= 0 else 0.4
	draw_circle(base, STICK_R, Color(0.05, 0.07, 0.09, 0.3 * a))
	draw_arc(base, STICK_R, 0.0, TAU, 48, Color(1, 1, 1, 0.35 * a), 2.0, true)
	var knob := base + stick_vec * STICK_R
	draw_circle(knob, 30.0, Color(1, 1, 1, 0.28 * a + 0.1))
	draw_arc(knob, 30.0, 0.0, TAU, 32, Color(1, 1, 1, 0.5 * a), 1.5, true)
	if stick_index < 0:
		UiKit.text_center(self, "이동", home.x, home.y + 5, 13, Color(1, 1, 1, 0.55))
