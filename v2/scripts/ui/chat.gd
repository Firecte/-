extends Control
## 2.16 함께하기 채팅. 함께하기(온라인 방·LAN) 중이면 늘 켜져 있다.
## {chat}(Enter)로 입력 칸을 열고, Enter로 보내고, Esc로 닫는다. 입력 중에는 움직이지 않는다.
## 왼쪽, 임무 상자 아래에 최근 글이 몇 줄 떠 있다가 사라지고, 입력 칸을 열면 더 많이 보인다.
## 들어옴·나감 알림도 여기에 회색으로 남는다. 받은 글은 서식 없이 그대로 그린다.

const KEEP := 40
const SHOW_CLOSED := 6
const SHOW_OPEN := 8
const LIFE := 14.0
const LINE_H := 24.0
const SIZE := 15
const COOLDOWN := 0.35
const WIDTH := 460.0

var world: Node
var lines: Array = []   # {name, text, kind("me"/"mate"/"system"), born}
var opened := false
var input: LineEdit
var t := 0.0
var last_sent := -10.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	input = LineEdit.new()
	input.max_length = Nickname.CHAT_LEN
	input.placeholder_text = "동료에게 할 말 (Enter 보내기 · Esc 닫기)"
	input.visible = false
	input.context_menu_enabled = false
	input.add_theme_font_override("font", UiKit.body_font())
	input.add_theme_font_size_override("font_size", 16)
	input.add_theme_color_override("font_color", UiKit.TEXT)
	input.add_theme_color_override("font_placeholder_color", Color(UiKit.DIM, 0.7))
	var box := UiKit.panel_style(Color(0.04, 0.06, 0.08, 0.86), Color(0.55, 0.85, 0.9, 0.45), 8)
	box = box.duplicate()
	box.content_margin_left = 12
	box.content_margin_right = 12
	box.content_margin_top = 6
	box.content_margin_bottom = 6
	input.add_theme_stylebox_override("normal", box)
	input.add_theme_stylebox_override("focus", box)
	input.text_submitted.connect(_on_submit)
	input.editing_toggled.connect(func(on: bool):
		if not on and opened:
			close_chat())
	add_child(input)


func _process(delta: float) -> void:
	t += delta
	if opened and not can_chat():
		close_chat()
	_place_input()
	queue_redraw()


## 함께하는 중이고, 메뉴·미니게임·죽음 화면이 아닐 때 쓸 수 있다.
func can_chat() -> bool:
	return world != null and world.net != null and world.net.is_online() and world.playing \
		and not world.state.dead and not world.menu_open() and world.active_minigame == null


## 채팅 줄의 바닥(입력 칸 바로 위). 아래 왼쪽 알림(최대 세 줄)과 겹치지 않게 그보다 위에 둔다.
func _bottom() -> float:
	return size.y - 262.0


func _place_input() -> void:
	input.position = Vector2(14, _bottom() + 8)
	input.size = Vector2(WIDTH, 36)


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if opened:
		if event.keycode == KEY_ESCAPE:
			close_chat()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("chat") and can_chat() and world.builds.placing == "":
		open_chat()
		get_viewport().set_input_as_handled()


func open_chat() -> void:
	if opened:
		return
	opened = true
	input.text = ""
	input.visible = true
	input.grab_focus()
	input.edit()


func close_chat() -> void:
	if not opened:
		return
	opened = false
	if input.is_editing():
		input.unedit()
	input.release_focus()
	input.visible = false


func _on_submit(text: String) -> void:
	send_text(text)
	close_chat()


## 보내기. 보냈으면 true.
func send_text(text: String) -> bool:
	var msg := Nickname.clean_chat(text)
	if msg == "" or world.net == null or not world.net.is_online():
		return false
	if t - last_sent < COOLDOWN:
		return false
	last_sent = t
	world.net.say(msg)
	add(world.net.my_name(), msg, "me")
	return true


func add(who: String, text: String, kind: String) -> void:
	var head := "" if kind == "system" else who + ":"
	var headw := 0.0 if head == "" else UiKit.text_width(head, SIZE, UiKit.title_font()) + 8.0
	lines.append({"name": who, "text": text, "kind": kind, "born": t, "head": head, "headw": headw,
		"rows": _wrap(text, WIDTH - 12.0 - headw, WIDTH - 12.0)})
	while lines.size() > KEEP:
		lines.pop_front()


func system(text: String) -> void:
	add("", text, "system")


func clear() -> void:
	lines.clear()
	close_chat()


func _draw() -> void:
	if world == null or not world.playing or world.state.dead or world.menu_open() or world.active_minigame != null:
		return
	if world.net == null or not world.net.is_online():
		return
	var y := _bottom()
	var limit := SHOW_OPEN if opened else SHOW_CLOSED
	var shown := 0
	if opened:
		# 함께하는 사람들(입력 칸 오른쪽)
		var who: String = world.net.roster_text()
		var hw := UiKit.text_width(who, 14) + 26.0
		var rx := 14.0 + WIDTH + 10.0
		UiKit.panel(self, Rect2(rx, y + 8, hw, 36), Color(0.04, 0.06, 0.08, 0.8), Color(0.55, 0.85, 0.9, 0.3), 8)
		UiKit.text(self, who, Vector2(rx + 13, y + 31), 14, Color(0.7, 0.92, 0.95))
		UiKit.panel(self, Rect2(10, y - LINE_H * limit - 6, WIDTH + 8, LINE_H * limit + 8), Color(0.03, 0.05, 0.07, 0.45), Color(1, 1, 1, 0.05), 8)
	for i in range(lines.size() - 1, -1, -1):
		if shown >= limit:
			break
		var l: Dictionary = lines[i]
		var age: float = t - float(l.born)
		var a := 1.0 if opened else clampf(LIFE - age, 0.0, 1.0)
		if a <= 0.0:
			break
		var rows: Array = l.rows
		# 아래 줄부터 위로 그린다(첫 줄에 이름).
		for r in range(rows.size() - 1, -1, -1):
			if shown >= limit:
				break
			var ly := y - shown * LINE_H
			var x := 20.0 + (float(l.headw) if r == 0 else 0.0)
			var text: String = rows[r]
			if not opened:
				var w := UiKit.text_width(text, SIZE) + (float(l.headw) if r == 0 else 0.0) + 20.0
				UiKit.panel(self, Rect2(12, ly - 18, minf(w, WIDTH + 8), 23), Color(0.04, 0.06, 0.08, 0.5 * a), Color(1, 1, 1, 0.0), 6)
			if l.kind == "system":
				UiKit.text(self, text, Vector2(x, ly), SIZE - 1, Color(0.72, 0.74, 0.72, a))
			else:
				if r == 0:
					var col := Color(1.0, 0.8, 0.45, a) if l.kind == "me" else Color(0.6, 0.9, 0.98, a)
					UiKit.text(self, str(l.head), Vector2(20, ly), SIZE, col, UiKit.title_font())
				UiKit.text(self, text, Vector2(x, ly), SIZE, Color(UiKit.TEXT, a))
			shown += 1
	if not opened and can_chat():
		var hint := Controls.fmt("{chat} 채팅")
		UiKit.text(self, hint, Vector2(20, y + 26), 12, Color(UiKit.DIM, 0.8))


## 줄 나누기: 첫 줄은 이름 뒤 남은 폭, 다음 줄부터 온 폭. 띄어쓰기에서 먼저 끊고, 안 되면 글자에서 끊는다.
func _wrap(s: String, first_w: float, w: float) -> Array:
	var rows: Array = []
	var rest := s
	var room := first_w
	while rest != "" and rows.size() < 6:
		if UiKit.text_width(rest, SIZE) <= room:
			rows.append(rest)
			break
		var n := rest.length()
		while n > 1 and UiKit.text_width(rest.substr(0, n), SIZE) > room:
			n -= 1
		var cut := rest.substr(0, n).rfind(" ")
		if cut > n / 3:
			n = cut
		rows.append(rest.substr(0, n).strip_edges())
		rest = rest.substr(n).strip_edges()
		room = w
	if rows.is_empty():
		rows.append("")
	return rows
