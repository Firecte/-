extends Control
## 2.16 함께하기 채팅. 함께하기(온라인 방·LAN) 중이면 늘 켜져 있다.
## {chat}(Enter)로 입력 칸을 열고, Enter로 보내고, Esc로 닫는다. 입력 중에는 움직이지 않는다.
## 왼쪽, 임무 상자 아래에 최근 글이 몇 줄 떠 있다가 사라지고, 입력 칸을 열면 더 많이 보인다.
## 들어옴·나감 알림도 여기에 회색으로 남는다. 받은 글은 서식 없이 그대로 그린다.

## 2.17: 기록을 더 많이 남기고, 입력 칸을 열면 휠·PageUp/PageDown으로 지난 글을 본다
const KEEP := 200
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
## 입력 칸을 연 동안 거슬러 올라간 글 수(0이면 맨 아래)
var scroll := 0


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
	# 2.17: 입력 칸을 연 동안 휠로 지난 글을 본다
	if opened and event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			scroll_by(1)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			scroll_by(-1)
			get_viewport().set_input_as_handled()
		return
	if not (event is InputEventKey) or not event.pressed:
		return
	if opened:
		if event.keycode == KEY_PAGEUP:
			scroll_by(4)
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_PAGEDOWN:
			scroll_by(-4)
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE and not event.echo:
			close_chat()
			get_viewport().set_input_as_handled()
		return
	if event.echo:
		return
	if event.is_action_pressed("chat") and can_chat() and world.builds.placing == "":
		open_chat()
		get_viewport().set_input_as_handled()


func scroll_by(n: int) -> void:
	scroll = clampi(scroll + n, 0, maxi(0, lines.size() - 1))
	queue_redraw()


func open_chat() -> void:
	if opened:
		return
	opened = true
	scroll = 0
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
	add(world.net.my_name(), msg, "me", world.net.color_of(world.net.my_id()))
	return true


## col: 말한 사람의 색(2.17, 지도 표시와 같은 색). 비우면 예전 색.
func add(who: String, text: String, kind: String, col: Color = Color(0, 0, 0, 0)) -> void:
	var head := "" if kind == "system" else who + ":"
	var headw := 0.0 if head == "" else UiKit.text_width(head, SIZE, UiKit.title_font()) + 8.0
	lines.append({"name": who, "text": text, "kind": kind, "born": t, "head": head, "headw": headw, "col": col,
		"rows": _wrap(text, WIDTH - 12.0 - headw, WIDTH - 12.0)})
	while lines.size() > KEEP:
		lines.pop_front()
	if opened and scroll > 0:
		scroll = mini(scroll + 1, lines.size() - 1)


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
	var top := lines.size() - 1 - (scroll if opened else 0)
	for i in range(top, -1, -1):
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
					var pc: Color = l.get("col", Color(0, 0, 0, 0))
					if pc.a > 0.0:
						col = Color(pc.lerp(Color.WHITE, 0.2), a)
					UiKit.text(self, str(l.head), Vector2(20, ly), SIZE, col, UiKit.title_font())
				UiKit.text(self, text, Vector2(x, ly), SIZE, Color(UiKit.TEXT, a))
			shown += 1
	if opened:
		var older := maxi(0, top + 1 - limit)
		if scroll > 0 or older > 0:
			var tip := "휠·PageUp으로 지난 글 보기" if scroll == 0 else "지난 글 %d개 위 · 휠·PageDown으로 내려가기" % scroll
			UiKit.text(self, tip, Vector2(20, y - LINE_H * limit - 12), 12, Color(UiKit.DIM, 0.9))
	if not opened and can_chat():
		var hint := Controls.fmt("{chat} 채팅 · {voice} 누르고 말하기 · {mic_toggle} 마이크 계속 켜기 · {people} 사람·음성")
		UiKit.text(self, hint, Vector2(20, y + 26), 12, Color(UiKit.DIM, 0.8))
	_draw_voice(y)


## 2.17 음성: 내 마이크 상태와 지금 말하는 사람
func _draw_voice(y: float) -> void:
	var v: Node = world.net.voice
	if v == null:
		return
	var open: bool = Settings.mic_mode == "open"
	var x := 20.0
	var by := y + 50.0
	var label := ""
	var col := UiKit.DIM
	if v.sending:
		label = "말하는 중"
		col = UiKit.GOOD
	elif open:
		label = "마이크 계속 켜짐"
		col = UiKit.WARM
	elif Settings.mic_mode == "off":
		label = "마이크 꺼짐"
		col = UiKit.DIM
	if label != "":
		var w := UiKit.text_width(label, 13) + 54.0
		UiKit.panel(self, Rect2(x - 8, by - 16, w + 46, 24), Color(0.04, 0.06, 0.08, 0.7), Color(col, 0.5), 6)
		_mic_icon(Vector2(x + 4, by - 4), col)
		UiKit.text(self, label, Vector2(x + 18, by + 1), 13, col)
		var bar := Rect2(x + 22 + UiKit.text_width(label, 13), by - 8, 60, 6)
		draw_rect(bar, Color(1, 1, 1, 0.12))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(v.level * 6.0, 0.0, 1.0), bar.size.y)), col)
	# 말하는 사람들(제 색)
	var names: Array = []
	for id in world.net.names:
		if int(id) != world.net.my_id() and v.speaking(int(id)) and not Settings.is_muted(str(world.net.names[id])):
			names.append(int(id))
	var sx := x + (190.0 if label != "" else 0.0)
	for id in names:
		var nm := str(world.net.names[id])
		var c: Color = world.net.color_of(id)
		var w2 := UiKit.text_width(nm, 13) + 30.0
		UiKit.panel(self, Rect2(sx - 8, by - 16, w2, 24), Color(0.04, 0.06, 0.08, 0.7), Color(c, 0.6), 6)
		_mic_icon(Vector2(sx + 4, by - 4), c)
		UiKit.text(self, nm, Vector2(sx + 16, by + 1), 13, c)
		sx += w2 + 6.0


func _mic_icon(c: Vector2, col: Color) -> void:
	draw_rect(Rect2(c.x - 3, c.y - 7, 6, 10), col)
	draw_arc(c + Vector2(0, 0), 6.0, 0.0, PI, 10, col, 1.5, true)
	draw_line(c + Vector2(0, 6), c + Vector2(0, 9), col, 1.5, true)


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
