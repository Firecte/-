extends Control
## 메뉴 화면: 타이틀(이어하기·새로 시작 확인·LAN·기록), 일시정지, 설정(화면·소리·조작·게임),
## 가방, 제작, 지도, 불지기 제단(상점), 사망, 엔딩.

var world: Node
var screens := {}
var current := ""
var shop_list: VBoxContainer
var shop_stones: Label
var shop_msg: Label
var bag_grid: GridContainer
var bag_info: Label
var craft_list: VBoxContainer
var craft_msg: Label
var craft_head: Label
var craft_bench := false
## 2.16 짓기 창
var build_list: VBoxContainer
var build_msg: Label
## 2.17 보관 상자 창
var chest_node: Node
var chest_bag: GridContainer
var chest_box: GridContainer
var chest_head: Label
var chest_msg: Label
var death_reason: Label
var death_stats: Label
var ending_stats: Label
var continue_button: Button
var records_label: Label
var title_help: Label
var pause_net: Label
var pause_host: Button
var pause_host_online: Button
var pause_copy: Button
## 2.17 방장: 서로 공격 켜고 끄기
var pause_pvp: Button
var lan_code: LineEdit
var confirm_text: Label
var confirm_yes: Callable
var confirm_back := "title"
var lan_status: Label
var lan_ip: LineEdit
var map_view: Control
var settings_back := "pause"
## 일시정지 메뉴에서 가방·제작·지도·임무를 열었는지 (닫으면 메뉴로 돌아간다)
var from_pause := false
var bind_buttons := {}
var waiting_bind := ""
var t := 0.0
## 2.13: 캐릭터 고르기, 임무, 만든 사람·라이선스
var character_then: Callable
var character_cards := {}
var character_views: Array[SubViewport] = []
var lan_char_buttons := {}
var lan_char_perk: Label
## 2.16 닉네임
var lan_nick: Label
var nick_edit: LineEdit
var nick_msg: Label
var nick_then: Callable
var nick_back: Callable
var nick_rng := RandomNumberGenerator.new()
## 2.17 함께하는 사람·음성 화면
var people_list: VBoxContainer
var people_mic: Button
var people_level: ProgressBar
var people_state: Label
var people_pvp: Button
var people_rows := {}   # peer id → {"name": Label}
var pause_people: Button
var credits_back := "title"
var missions_list: VBoxContainer
var missions_head: Label


class IconView extends Control:
	var id := ""

	func _draw() -> void:
		UiKit.icon(self, id, size * 0.5, minf(size.x, size.y) * 0.9)


## 지도: 지형 그림 위에 안개(가 보지 않은 곳)를 덮고 표시를 그린다.
class MapView extends Control:
	var world: Node
	var fog_tex: ImageTexture
	var t := 0.0

	func refresh() -> void:
		var fog: Image = world.fog
		var img := Image.create(fog.get_width(), fog.get_height(), false, Image.FORMAT_RGBA8)
		for y in fog.get_height():
			for x in fog.get_width():
				var v := fog.get_pixel(x, y).r
				img.set_pixel(x, y, Color(0.03, 0.04, 0.05, 1.0 - v))
		fog_tex = ImageTexture.create_from_image(img)

	func _process(delta: float) -> void:
		t += delta
		if visible:
			queue_redraw()

	func _to_map(p: Vector3, r: Rect2) -> Vector2:
		return r.position + Vector2((p.x + TerrainField.HALF) / TerrainField.SIZE, (p.z + TerrainField.HALF) / TerrainField.SIZE) * r.size

	func _draw() -> void:
		if world == null or not world.built:
			return
		var side := minf(size.x, size.y)
		var r := Rect2((size.x - side) * 0.5, (size.y - side) * 0.5, side, side)
		draw_texture_rect(world.map_image(), r, false)
		if fog_tex != null:
			draw_texture_rect(fog_tex, r, false)
		draw_rect(r, Color(1.0, 0.62, 0.28, 0.5), false, 2.0)
		# 모래폭풍 대피소는 수가 많아 맨 아래에 작게 깐다 (예전에는 봉화대·탈것 이름을 덮었다)
		for site: Vector3 in world.plan.shelters:
			UiKit.shelter(self, _to_map(site, r), 0.5)
		# 2.16: 밭과 내가 지은 집
		for pl in world.builds.plots():
			draw_rect(Rect2(_to_map(pl.global_position, r) - Vector2(2.5, 2.5), Vector2(5, 5)), Color(0.55, 0.8, 0.35))
		for h in world.builds.houses():
			UiKit.house(self, _to_map(h.global_position, r), 0.7, h.stage >= Cabin.STAGES)
		# 야영지, 작업대, 모닥불
		UiKit.flame(self, _to_map(Vector3.ZERO, r), 9.0, UiKit.EMBER, t)
		for f in world.fires.get_children():
			if f.lit():
				draw_circle(_to_map(f.global_position, r), 3.5, UiKit.EMBER_HOT)
		var names: Array = []
		# 봉화대(늘 보인다: 목표)
		for b in world.beacons.get_children():
			var p := _to_map(b.global_position, r)
			var col := UiKit.EMBER if b.lit else Color(0.85, 0.9, 1.0)
			draw_colored_polygon(PackedVector2Array([p + Vector2(0, -10), p + Vector2(7, 6), p + Vector2(-7, 6)]), col)
			names.append([Landmarks.BEACON_NAMES[b.index], p + Vector2(0, 22), 12, col])
		# 탈것(가 본 곳만)
		for v in world.vehicles.get_children():
			var vp: Vector3 = v.global_position
			if _seen(vp):
				var mp := _to_map(vp, r)
				draw_rect(Rect2(mp - Vector2(5, 4), Vector2(10, 8)), Color(0.6, 0.85, 0.7) if v.repaired else Color(0.6, 0.6, 0.6))
				names.append([v.NAMES[v.kind], mp + Vector2(0, 18), 11, Color(0.75, 0.9, 0.8)])
		# 2.17 동료: 제 색 화살표·첫 글자와 이름(가 보지 않은 곳이어도 보인다)
		var online: bool = world.net != null and world.net.is_online()
		var me: Vector3 = world.player_position()
		var mp2 := _to_map(me, r)
		var people: Array = []
		if online:
			for m in world.net.mate_marks():
				var pm := _to_map(m.pos, r)
				UiKit.player_mark(self, pm, m.yaw, m.color, UiKit.initial(str(m.name)), 9.0, m.dead)
				people.append([str(m.name) + ("  (쓰러짐)" if m.dead else ""), pm, 13, Color(0.6, 0.6, 0.6) if m.dead else m.color])
			people.push_front(["나 (%s)" % world.net.my_name(), mp2, 13, Color(1, 1, 1)])
		# 이름은 어두운 띠를 깔고 맨 위에 쓴다. 사람 이름은 겹치지 않는 쪽(아래·위·오른쪽·왼쪽)에 쓴다.
		var taken: Array[Rect2] = []
		for n in names:
			var w := UiKit.text_width(n[0], n[2])
			var at: Vector2 = n[1]
			var box := Rect2(at.x - w * 0.5 - 4, at.y - n[2] - 1, w + 8, n[2] + 7)
			taken.append(box)
			draw_rect(box, Color(0.02, 0.03, 0.04, 0.62))
			UiKit.text_center(self, n[0], at.x, at.y, n[2], n[3])
		for n in people:
			var w2 := UiKit.text_width(n[0], n[2])
			var c0: Vector2 = n[1]
			var tries := [Vector2(0, 30), Vector2(0, -22), Vector2(w2 * 0.5 + 20, 5), Vector2(-w2 * 0.5 - 20, 5), Vector2(0, 50), Vector2(0, -42)]
			var pick: Rect2 = Rect2()
			var at2 := c0
			var free := false
			for off: Vector2 in tries:
				at2 = c0 + off
				pick = Rect2(at2.x - w2 * 0.5 - 4, at2.y - n[2] - 1, w2 + 8, n[2] + 7)
				var clash := false
				for tb in taken:
					if tb.intersects(pick):
						clash = true
						break
				if not clash:
					free = true
					break
			# 자리가 없으면 이름은 왼쪽 위 목록에만 쓴다(첫 글자 표시는 남는다)
			if not free:
				continue
			taken.append(pick)
			draw_rect(pick, Color(0.02, 0.03, 0.04, 0.72))
			UiKit.text_center(self, n[0], at2.x, at2.y, n[2], n[3])
		# 함께하는 사람 목록: 색·첫 글자·이름·나와의 거리
		if online:
			var rows: Array[Dictionary] = world.net.mate_marks()
			var lw := 150.0
			for m in rows:
				lw = maxf(lw, UiKit.text_width("%s  %dm  (쓰러짐)" % [str(m.name), 9999], 13) + 40.0)
			var lr := Rect2(r.position + Vector2(10, 10), Vector2(lw, 26 + rows.size() * 22))
			draw_rect(lr, Color(0.02, 0.03, 0.04, 0.78))
			UiKit.text(self, "함께하는 사람 %d명" % (rows.size() + 1), lr.position + Vector2(10, 18), 13, UiKit.WARM)
			var y := lr.position.y + 38
			for m in rows:
				var col: Color = Color(0.6, 0.6, 0.6) if m.dead else m.color
				var dc := Vector2(lr.position.x + 18, y - 5)
				draw_circle(dc, 8.0, Color(0.02, 0.03, 0.04))
				draw_circle(dc, 6.8, col)
				UiKit.text_center(self, UiKit.initial(str(m.name)), dc.x, dc.y + 4, 10, Color(0.05, 0.05, 0.06), UiKit.title_font())
				var far := Vector2(m.pos.x - me.x, m.pos.z - me.z).length()
				UiKit.text(self, "%s  %dm%s" % [str(m.name), int(far), "  (쓰러짐)" if m.dead else ""], Vector2(dc.x + 14, y), 13, col)
				y += 22
		# 나
		var yaw: float = world.player.rotation.y
		var my_col: Color = world.net.color_of(world.net.my_id()) if online else Color(0.2, 0.2, 0.22)
		draw_arc(mp2, 18 + sin(t * 3.0) * 2.0, 0, TAU, 28, Color(1, 1, 1, 0.55), 2.0)
		UiKit.player_mark(self, mp2, yaw, my_col, "", 13.0, false, true)

	func _seen(p: Vector3) -> bool:
		var fog: Image = world.fog
		var x := int((p.x + TerrainField.HALF) / TerrainField.SIZE * fog.get_width())
		var y := int((p.z + TerrainField.HALF) / TerrainField.SIZE * fog.get_height())
		if x < 0 or y < 0 or x >= fog.get_width() or y >= fog.get_height():
			return false
		return fog.get_pixel(x, y).r > 0.3


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = _build_theme()
	_build_title()
	_build_confirm()
	_build_lan()
	_build_nick()
	_build_pause()
	_build_settings()
	_build_shop()
	_build_bag()
	_build_craft()
	_build_build()
	_build_chest()
	_build_map()
	_build_death()
	_build_ending()
	_build_characters()
	_build_credits()
	_build_missions()
	_build_people()
	hide_all()


func _process(delta: float) -> void:
	t += delta
	if current == "title":
		queue_redraw()
	_tick_people()


# ── 테마 ─────────────────────────────────────────────

func _box(fill: Color, edge: Color, radius: int = 12, pad: int = 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = edge
	s.set_border_width_all(2)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad * 0.6
	s.content_margin_bottom = pad * 0.6
	s.anti_aliasing = true
	return s


func _build_theme() -> Theme:
	var th := Theme.new()
	th.default_font = UiKit.body_font()
	th.default_font_size = 18
	th.set_stylebox("normal", "Button", _box(Color(0.1, 0.13, 0.15, 0.92), Color(1.0, 0.62, 0.28, 0.35)))
	th.set_stylebox("hover", "Button", _box(Color(0.22, 0.15, 0.1, 0.96), Color(1.0, 0.66, 0.3, 0.9)))
	th.set_stylebox("pressed", "Button", _box(Color(0.35, 0.18, 0.08, 1.0), Color(1.0, 0.75, 0.4, 1.0)))
	th.set_stylebox("focus", "Button", _box(Color(0, 0, 0, 0), Color(1.0, 0.75, 0.4, 0.8)))
	th.set_stylebox("disabled", "Button", _box(Color(0.08, 0.09, 0.1, 0.7), Color(0.4, 0.4, 0.4, 0.3)))
	th.set_color("font_color", "Button", UiKit.TEXT)
	th.set_color("font_hover_color", "Button", UiKit.EMBER_HOT)
	th.set_color("font_pressed_color", "Button", UiKit.EMBER_HOT)
	th.set_color("font_disabled_color", "Button", Color(0.55, 0.55, 0.55))
	th.set_color("font_color", "Label", UiKit.TEXT)
	th.set_stylebox("panel", "PanelContainer", _box(Color(0.05, 0.08, 0.1, 0.93), Color(1.0, 0.62, 0.28, 0.45), 18, 26))
	th.set_stylebox("normal", "LineEdit", _box(Color(0.08, 0.1, 0.12, 1.0), Color(1.0, 0.62, 0.28, 0.4), 8, 10))
	th.set_stylebox("normal", "OptionButton", _box(Color(0.1, 0.13, 0.15, 0.92), Color(1.0, 0.62, 0.28, 0.35)))
	th.set_stylebox("hover", "OptionButton", _box(Color(0.22, 0.15, 0.1, 0.96), Color(1.0, 0.66, 0.3, 0.9)))
	var track := _box(Color(0.2, 0.2, 0.22), Color(0, 0, 0, 0), 6, 0)
	track.content_margin_top = 4
	track.content_margin_bottom = 4
	th.set_stylebox("slider", "HSlider", track)
	var fill := _box(UiKit.EMBER, Color(0, 0, 0, 0), 6, 0)
	fill.content_margin_top = 4
	fill.content_margin_bottom = 4
	th.set_stylebox("grabber_area", "HSlider", fill)
	th.set_stylebox("grabber_area_highlight", "HSlider", fill)
	return th


func _screen(name_id: String, width: float) -> VBoxContainer:
	var root := CenterContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(width, 0)
	root.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	screens[name_id] = root
	return box


## wrap이 참이면 너비에 맞춰 줄을 바꾼다. 가로 줄 안의 짧은 글은 wrap을 끈다.
func _label(parent: Node, text: String, size_px: int, col: Color = UiKit.TEXT, title_font: bool = false, wrap: bool = true) -> Label:
	var l := Label.new()
	l.text = UiKit.keep_words(text) if wrap else text
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", col)
	if title_font:
		l.add_theme_font_override("font", UiKit.title_font())
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	parent.add_child(l)
	return l


func _button(parent: Node, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 44)
	b.pressed.connect(func():
		if world != null and world.sound != null:
			world.sound.play("ui", -6.0)
		action.call())
	parent.add_child(b)
	return b


func _row(parent: Node, title: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	var l := _label(row, title, 16, UiKit.TEXT, false, false)
	l.custom_minimum_size = Vector2(150, 0)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return row


func _slider(parent: Node, title: String, min_v: float, max_v: float, step: float, value: float, on_change: Callable, fmt: String = "%s") -> void:
	var row := _row(parent, title)
	var s := HSlider.new()
	s.min_value = min_v
	s.max_value = max_v
	s.step = step
	s.value = value
	s.custom_minimum_size = Vector2(240, 26)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(s)
	var v := _label(row, _slider_text(value, step, fmt), 15, UiKit.DIM, false, false)
	v.custom_minimum_size = Vector2(58, 0)
	s.value_changed.connect(func(x):
		v.text = _slider_text(x, step, fmt)
		on_change.call(x))


## 슬라이더 옆 숫자: 0~1 음량은 %, 정수 칸은 소수점 없이 (예전에는 "100.0%", "0.8")
func _slider_text(x: float, step: float, fmt: String) -> String:
	if fmt == "pct":
		return "%d%%" % roundi(x * 100.0)
	if fmt == "deg":
		return "%d°" % roundi(x)
	var shown := "%d" % roundi(x) if step >= 1.0 else ("%.1f" % snappedf(x, step))
	return fmt % shown


func _toggle(parent: Node, title: String, value: bool, on_change: Callable) -> void:
	var row := _row(parent, title)
	var c := CheckButton.new()
	c.button_pressed = value
	c.toggled.connect(func(on): on_change.call(on))
	row.add_child(c)


func _choice(parent: Node, title: String, labels: Array, index: int, on_change: Callable) -> void:
	var row := _row(parent, title)
	var o := OptionButton.new()
	for l in labels:
		o.add_item(str(l))
	o.selected = index
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	o.item_selected.connect(func(i): on_change.call(i))
	row.add_child(o)


# ── 타이틀 ───────────────────────────────────────────

func _build_title() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	screens["title"] = root
	var col := VBoxContainer.new()
	col.position = Vector2(96, 110)
	col.custom_minimum_size = Vector2(560, 0)
	col.add_theme_constant_override("separation", 10)
	root.add_child(col)
	_label(col, "E M B E R   G R O V E   2 . 1 7", 18, UiKit.EMBER)
	_label(col, "불씨의 숲", 88, UiKit.TEXT, true)
	_label(col, "숲의 마지막 불씨를 허리 등불에 담았습니다.\n맨손으로 시작해 도구를 만들고, 세 봉화대에 불을 옮기세요.", 20, UiKit.TEXT)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 10)
	col.add_child(spacer)
	var buttons := VBoxContainer.new()
	buttons.custom_minimum_size = Vector2(320, 0)
	buttons.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	buttons.add_theme_constant_override("separation", 8)
	col.add_child(buttons)
	continue_button = _button(buttons, "이어하기", func(): world.continue_game())
	_button(buttons, "새 숲에서 시작", func(): _ask_new_game())
	_button(buttons, "함께하기 (온라인·LAN)", func(): show_lan())
	var pair := HBoxContainer.new()
	pair.add_theme_constant_override("separation", 8)
	buttons.add_child(pair)
	var set_b := _button(pair, "설정", func(): show_settings("title"))
	set_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var cred_b := _button(pair, "만든 사람", func(): show_credits("title"))
	cred_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(buttons, "끝내기", func(): get_tree().quit())
	records_label = _label(col, "", 14, UiKit.DIM)
	title_help = _label(col, "", 14, UiKit.DIM)


func _ask_new_game() -> void:
	if SaveGame.exists():
		confirm("지금 저장된 숲이 사라지고, 처음 보는 새 숲이 만들어집니다.\n정말 새로 시작할까요?", func(): show_characters(func(): world.new_game()), "title")
	else:
		show_characters(func(): world.new_game())


func _draw() -> void:
	if current != "title":
		return
	var w := size.x
	var h := size.y
	var stops := [[0.0, 0.86], [0.3, 0.66], [0.55, 0.28], [0.8, 0.0]]
	for i in stops.size() - 1:
		var x0: float = stops[i][0] * w
		var x1: float = stops[i + 1][0] * w
		var c0 := Color(0.02, 0.04, 0.05, stops[i][1])
		var c1 := Color(0.02, 0.04, 0.05, stops[i + 1][1])
		draw_polygon(PackedVector2Array([Vector2(x0, 0), Vector2(x1, 0), Vector2(x1, h), Vector2(x0, h)]),
			PackedColorArray([c0, c1, c1, c0]))
	for k in 18:
		var seed_x := fmod(float(k) * 97.31, 1.0)
		var px := fmod(k * 173.0 + 40.0, w)
		var py := size.y - fmod(t * (24.0 + k * 3.0) + k * 61.0, size.y + 40.0)
		var r := 1.5 + fmod(k * 0.37, 1.0) * 2.5 + seed_x
		draw_circle(Vector2(px + sin(t + k) * 12.0, py), r * 2.5, Color(1.0, 0.5, 0.15, 0.12))
		draw_circle(Vector2(px + sin(t + k) * 12.0, py), r, Color(1.0, 0.7, 0.3, 0.8))


# ── 확인 창 ──────────────────────────────────────────

func _build_confirm() -> void:
	var box := _screen("confirm", 520)
	_label(box, "확인", 34, UiKit.TEXT, true)
	confirm_text = _label(box, "", 18)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	var yes := _button(row, "네, 새로 시작", func():
		hide_all()
		confirm_yes.call())
	yes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var no := _button(row, "아니요", func(): _back_from_confirm())
	no.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func confirm(text: String, yes: Callable, back: String) -> void:
	confirm_text.text = UiKit.keep_words(text)
	confirm_yes = yes
	confirm_back = back
	_show("confirm")


func _back_from_confirm() -> void:
	if confirm_back == "title":
		show_title(SaveGame.exists())
	else:
		show_pause()


# ── LAN ──────────────────────────────────────────────

func _build_lan() -> void:
	var box := _screen("lan", 620)
	_label(box, "함께하기", 34, UiKit.TEXT, true)
	_label(box, "한 사람이 숲을 열고 친구가 들어와요(최대 %d명). 인터넷 너머 친구는 방 코드로, 같은 와이파이의 친구는 PC 주소로 들어와요." % Net.MAX_PLAYERS, 15, UiKit.DIM)
	var nrow := _row(box, "내 닉네임")
	lan_nick = _label(nrow, "", 18, UiKit.EMBER_HOT, true, false)
	lan_nick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lan_nick.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_button(nrow, "바꾸기", func(): show_nick(func(): show_lan(), func(): show_lan()))
	var crow := _row(box, "내 캐릭터")
	var group := ButtonGroup.new()
	for id in Characters.ORDER:
		var cb := Button.new()
		cb.text = Characters.info(id)["name"]
		cb.toggle_mode = true
		cb.button_group = group
		cb.custom_minimum_size = Vector2(96, 38)
		cb.pressed.connect(func(): _pick_lan_character(id))
		crow.add_child(cb)
		lan_char_buttons[id] = cb
	lan_char_perk = _label(box, "", 14, UiKit.DIM)
	_label(box, "내 숲 열기 (지금 저장된 숲, 없으면 새 숲)", 16, UiKit.EMBER, false)
	var hosts := HBoxContainer.new()
	hosts.add_theme_constant_override("separation", 8)
	box.add_child(hosts)
	var ob := _button(hosts, "온라인 방 열기 (방 코드)", func():
		World.character_override = Settings.character
		world.net.host_from_title(true))
	ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var lb := _button(hosts, "LAN에 열기", func():
		World.character_override = Settings.character
		world.net.host_from_title(false))
	lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var crow2 := _row(box, "방 코드")
	lan_code = LineEdit.new()
	lan_code.placeholder_text = "예: HK4M-7TRW"
	lan_code.max_length = 12
	lan_code.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	crow2.add_child(lan_code)
	_button(crow2, "코드로 들어가기", func():
		World.character_override = Settings.character
		world.net.join_online(lan_code.text))
	var row := _row(box, "LAN 주소")
	lan_ip = LineEdit.new()
	lan_ip.text = "192.168.0.2"
	lan_ip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lan_ip)
	_button(row, "주소로 들어가기", func():
		World.character_override = Settings.character
		world.net.join(lan_ip.text.strip_edges()))
	lan_status = _label(box, "", 15, UiKit.WARM)
	_button(box, "돌아가기", func():
		world.net.shutdown()
		show_title(SaveGame.exists()))


func show_lan() -> void:
	# 2.16: 처음 함께하기에 들어오면 먼저 닉네임을 정한다.
	if Settings.nickname == "":
		show_nick(func(): show_lan(), func(): show_title(SaveGame.exists()))
		return
	lan_nick.text = Settings.nickname
	lan_status.text = "내 PC 주소(LAN): " + ", ".join(world.net.local_addresses())
	_pick_lan_character(Settings.character)
	_show("lan")


## LAN에서 쓸 캐릭터. 친구 화면에는 이 캐릭터로 보인다.
func _pick_lan_character(id: String) -> void:
	id = Characters.valid(id)
	Settings.character = id
	Settings.save_settings()
	if lan_char_buttons.has(id):
		lan_char_buttons[id].button_pressed = true
	if lan_char_perk != null:
		var d := Characters.info(id)
		lan_char_perk.text = UiKit.keep_words("%s · %s: %s. 친구 화면에는 이 캐릭터로 보여요." % [d["name"], d["role"], d["perk"]])


func lan_message(text: String) -> void:
	if lan_status != null:
		lan_status.text = UiKit.keep_words(text)


# ── 2.16 닉네임 ──────────────────────────────────────

func _build_nick() -> void:
	var box := _screen("nick", 560)
	_label(box, "닉네임 정하기", 34, UiKit.TEXT, true)
	_label(box, "함께하기에서 친구와 동료에게 보일 이름이에요. 서로의 머리 위와 채팅, 들어옴·나감 알림에 이 이름이 나와요. (%d글자까지, 나중에 바꿀 수 있어요)" % Nickname.MAX_LEN, 15, UiKit.DIM)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	nick_edit = LineEdit.new()
	nick_edit.max_length = Nickname.MAX_LEN
	nick_edit.placeholder_text = "예: 날쌘수달"
	nick_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nick_edit.add_theme_font_size_override("font_size", 20)
	nick_edit.text_submitted.connect(func(_s: String): _confirm_nick())
	row.add_child(nick_edit)
	_button(row, "아무 이름", func():
		nick_rng.randomize()
		nick_edit.text = Nickname.suggest(nick_rng)
		nick_msg.text = "")
	nick_msg = _label(box, "", 15, UiKit.WARM)
	_button(box, "이 이름으로 시작", func(): _confirm_nick())
	_button(box, "돌아가기", func(): _leave_nick())


## 닉네임 화면. then: 정한 뒤 할 일, back: 돌아가기
func show_nick(then: Callable, back: Callable) -> void:
	nick_then = then
	nick_back = back
	nick_edit.text = Settings.nickname
	if nick_edit.text == "":
		nick_rng.randomize()
		nick_edit.placeholder_text = "예: " + Nickname.suggest(nick_rng)
	nick_msg.text = ""
	_show("nick")
	nick_edit.grab_focus()
	nick_edit.caret_column = nick_edit.text.length()


func _confirm_nick() -> void:
	var n := Nickname.clean(nick_edit.text)
	if n == "":
		nick_msg.text = "닉네임을 적거나 '아무 이름'을 눌러 주세요"
		return
	Settings.nickname = n
	Settings.save_settings()
	# 2.17: 함께하는 중에도 바꿀 수 있다(방장이 겹치지 않게 다듬어 모두에게 알린다)
	if world.net.is_online():
		world.net.rename(n)
	if nick_then.is_valid():
		nick_then.call()
	else:
		show_lan()


func _leave_nick() -> void:
	if nick_back.is_valid():
		nick_back.call()
	else:
		show_title(SaveGame.exists())


# ── 일시정지 ─────────────────────────────────────────

func _build_pause() -> void:
	var box := _screen("pause", 420)
	_label(box, "잠시 쉬기", 38, UiKit.TEXT, true)
	_button(box, "계속하기", func(): resume())
	# 2.14: 메뉴에서 연 창은 닫으면 메뉴로 돌아온다 (전에는 바로 게임으로 나갔다)
	_button(box, "가방", func():
		from_pause = true
		show_inventory())
	_button(box, "제작", func():
		from_pause = true
		show_craft(world.near_bench()))
	_button(box, "지도", func():
		from_pause = true
		show_map())
	_button(box, "임무", func():
		from_pause = true
		show_missions())
	_button(box, "설정", func(): show_settings("pause"))
	pause_people = _button(box, "함께하는 사람·음성 (%s)" % Controls.key_label("people"), func():
		from_pause = true
		show_people())
	pause_host_online = _button(box, "온라인 방 열기 (방 코드로 초대)", func():
		_with_nick(func():
			world.net.start_host_online()
			show_pause()))
	pause_host = _button(box, "LAN에 열기 (같은 와이파이)", func():
		_with_nick(func():
			world.net.start_host()
			show_pause()))
	pause_net = _label(box, "", 14, UiKit.WARM)
	pause_pvp = _button(box, "", func():
		world.net.set_pvp(not world.net.pvp if world.net.is_online() else not Settings.pvp)
		_refresh_pause_net())
	pause_copy = _button(box, "방 코드 복사", func():
		var c: String = world.net.room_code()
		if c != "":
			DisplayServer.clipboard_set(c)
			pause_net.text = UiKit.keep_words("방 코드 %s를 복사했어요. 친구에게 보내 주세요" % c))
	_button(box, "저장하고 타이틀로", func():
		get_tree().paused = false
		world.to_title())
	_button(box, "저장하고 끝내기", func():
		world.autosave()
		get_tree().quit())


# ── 설정 ─────────────────────────────────────────────

func _section(parent: Node, title: String) -> void:
	var l := _label(parent, title, 20, UiKit.EMBER, true)
	l.custom_minimum_size = Vector2(0, 30)


func _build_settings() -> void:
	var box := _screen("settings", 720)
	_label(box, "설정", 36, UiKit.TEXT, true)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 470)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	_section(list, "화면")
	_choice(list, "창 모드", Settings.WINDOW_LABELS, Settings.WINDOW_MODES.find(Settings.window_mode), func(i):
		Settings.window_mode = Settings.WINDOW_MODES[i]
		_apply())
	_slider(list, "3D 해상도", 50, 100, 5, Settings.render_scale * 100.0, func(x):
		Settings.render_scale = x / 100.0
		_apply(), "%s%%")
	_slider(list, "글자·창 크기", 100, 125, 5, Settings.ui_scale * 100.0, func(x):
		Settings.ui_scale = x / 100.0
		_apply(), "%s%%")
	_toggle(list, "수직 동기화", Settings.vsync, func(on):
		Settings.vsync = on
		_apply())
	var fps_labels := ["제한 없음", "30", "60", "120", "144"]
	_choice(list, "프레임 제한", fps_labels, Settings.FPS_CAPS.find(Settings.max_fps), func(i):
		Settings.max_fps = Settings.FPS_CAPS[i]
		_apply())
	_choice(list, "그래픽 품질", ["높음", "낮음 (빠름)"], 0 if Settings.quality == "high" else 1, func(i):
		Settings.quality = "high" if i == 0 else "low"
		_apply())
	_slider(list, "시야각", 60.0, 100.0, 1.0, Settings.fov, func(x):
		Settings.fov = x
		_apply(), "deg")
	_section(list, "소리")
	_slider(list, "전체", 0.0, 1.0, 0.05, Settings.volume, func(x):
		Settings.volume = x
		_apply(), "pct")
	_slider(list, "음악", 0.0, 1.0, 0.05, Settings.music, func(x):
		Settings.music = x
		_apply(), "pct")
	_slider(list, "효과음", 0.0, 1.0, 0.05, Settings.sfx, func(x):
		Settings.sfx = x
		_apply(), "pct")
	_slider(list, "주변 소리", 0.0, 1.0, 0.05, Settings.ambience, func(x):
		Settings.ambience = x
		_apply(), "pct")
	_section(list, "음성 대화 (함께하기)")
	_choice(list, "마이크", ["%s 누르고 말하기" % Controls.key_label("voice"), "계속 켜기 (말소리가 들릴 때 보냄)", "끄기 (내 소리를 보내지 않음)"], ["ptt", "open", "off"].find(Settings.mic_mode), func(i):
		Settings.mic_mode = ["ptt", "open", "off"][clampi(i, 0, 2)]
		_apply())
	var devices := AudioServer.get_input_device_list()
	var dev_labels: Array = []
	for d in devices:
		dev_labels.append("기본 마이크" if d == "Default" else d)
	_choice(list, "마이크 장치", dev_labels, maxi(0, Array(devices).find(Settings.mic_device)), func(i):
		Settings.mic_device = devices[i]
		_apply()
		if world != null:
			world.net.voice.apply_device())
	_slider(list, "계속 켜기 감도", 1.0, 10.0, 1.0, _gate_to_ui(Settings.mic_gate), func(x):
		Settings.mic_gate = _ui_to_gate(x)
		_apply())
	_slider(list, "목소리 전체 크기", 0.0, 2.0, 0.05, Settings.voice_volume, func(x):
		Settings.voice_volume = x
		_apply(), "pct")
	_toggle(list, "가까운 사람 목소리 더 크게", Settings.voice_near, func(on):
		Settings.voice_near = on
		_apply())
	_label(list, "사람마다 음량과 음소거는 함께할 때 Esc 메뉴의 '함께하는 사람·음성'(%s)에서 바꿔요. 내 목소리가 메아리로 돌아가지 않게 헤드셋을 권해요." % Controls.key_label("people"), 13, UiKit.DIM)
	_section(list, "조작")
	_slider(list, "마우스 감도", 0.2, 3.0, 0.1, Settings.sensitivity, func(x):
		Settings.sensitivity = x
		_apply())
	_slider(list, "게임패드 감도", 0.3, 3.0, 0.1, Settings.pad_sensitivity, func(x):
		Settings.pad_sensitivity = x
		_apply())
	_toggle(list, "위아래 반전", Settings.invert_y, func(on):
		Settings.invert_y = on
		_apply())
	_label(list, "키를 바꾸려면 오른쪽 단추를 누르고 새 키(또는 마우스 단추)를 누르세요. 게임패드는 늘 함께 쓸 수 있어요.", 13, UiKit.DIM)
	for action in Controls.REBINDABLE:
		var row := _row(list, Controls.label_of(action))
		var b := Button.new()
		b.custom_minimum_size = Vector2(200, 36)
		b.text = Controls.key_label(action)
		b.pressed.connect(func():
			waiting_bind = action
			b.text = "새 키를 누르세요…")
		row.add_child(b)
		bind_buttons[action] = b
	_button(list, "키를 처음대로", func():
		Controls.reset()
		_refresh_binds())
	_label(list, "게임패드: 왼쪽 막대 이동 · 오른쪽 막대 보기 · RT 쓰기 · LT 겨누기 · A 점프 · X 줍기 · Y 등불 · B 먹기 · LB/RB 도구 · 십자 위 모닥불 · 아래 제작 · 오른쪽 지도", 13, UiKit.DIM)
	_section(list, "게임")
	_toggle(list, "피격 시 화면 흔들림", Settings.hit_shake, func(on):
		Settings.hit_shake = on
		_apply())
	_toggle(list, "할 일 안내 보이기", Settings.show_tutorial, func(on):
		Settings.show_tutorial = on
		_apply())
	_toggle(list, "조준 도움말 보이기", Settings.show_hints, func(on):
		Settings.show_hints = on
		_apply())
	_toggle(list, "미니맵 보이기 (오른쪽 아래)", Settings.show_minimap, func(on):
		Settings.show_minimap = on
		_apply())
	_section(list, "정보")
	_button(list, "만든 사람과 라이선스", func(): show_credits("settings"))
	_button(box, "돌아가기", func(): _leave_settings())


func _refresh_binds() -> void:
	for action in bind_buttons:
		bind_buttons[action].text = Controls.key_label(action)


func _leave_settings() -> void:
	waiting_bind = ""
	Settings.save_settings()
	if settings_back == "title":
		show_title(SaveGame.exists())
	else:
		show_pause()


func _apply() -> void:
	Settings.save_settings()
	if world != null:
		world.apply_settings()


# ── 제단(상점) ───────────────────────────────────────

func _build_shop() -> void:
	var box := _screen("shop", 720)
	var head := HBoxContainer.new()
	box.add_child(head)
	var title := _label(head, "불지기 제단", 36, UiKit.TEXT, true, false)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var gem := IconView.new()
	gem.id = "stone"
	gem.custom_minimum_size = Vector2(30, 30)
	gem.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(gem)
	shop_stones = _label(head, "", 22, UiKit.EMBER, false, false)
	shop_stones.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_label(box, "미니게임에서 모은 불씨석을 바치면 등불과 도구가 강해집니다.", 16, UiKit.DIM)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 380)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	shop_list = VBoxContainer.new()
	shop_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shop_list.add_theme_constant_override("separation", 8)
	scroll.add_child(shop_list)
	shop_msg = _label(box, "", 17, UiKit.WARM)
	_button(box, "닫기", func(): resume())


func _refresh_shop() -> void:
	var s: SurvivalState = world.state
	shop_stones.text = "불씨석 %d" % s.count("stone")
	for c in shop_list.get_children():
		c.queue_free()
	for e in Shop.CATALOG:
		var id: String = e["id"]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		shop_list.add_child(row)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var lv := Shop.level(s, id)
		var max_lv: int = e["costs"].size()
		var name_text: String = e["name"]
		if not e.get("repeat", false):
			name_text += "   " + "●".repeat(lv) + "○".repeat(max_lv - lv)
		_label(info, name_text, 19, UiKit.TEXT)
		_label(info, Controls.fmt(e["desc"]), 15, UiKit.DIM)
		var price := Shop.price(s, id)
		var b := Button.new()
		b.custom_minimum_size = Vector2(150, 52)
		b.text = "완료" if price < 0 else "불씨석 %d" % price
		b.disabled = price < 0 or s.count("stone") < price
		b.pressed.connect(func():
			var why := Shop.buy(s, id)
			if why == "":
				world.sound.play("coin", -4.0)
				shop_msg.text = "%s 얻었습니다" % Korean.josa(e["name"], "을")
				world.autosave()
			else:
				world.sound.play("fail", -8.0)
				shop_msg.text = UiKit.keep_words(why)
			_refresh_shop())
		row.add_child(b)


# ── 가방 ─────────────────────────────────────────────

func _build_bag() -> void:
	var box := _screen("bag", 860)
	_label(box, "가방", 36, UiKit.TEXT, true)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 400)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	bag_grid = GridContainer.new()
	bag_grid.columns = 2
	bag_grid.add_theme_constant_override("h_separation", 16)
	bag_grid.add_theme_constant_override("v_separation", 4)
	scroll.add_child(bag_grid)
	bag_info = _label(box, "", 15, UiKit.DIM)
	_button(box, "닫기", func(): resume())


func _refresh_bag() -> void:
	var s: SurvivalState = world.state
	for c in bag_grid.get_children():
		c.queue_free()
	for id in Items.DATA:
		if s.count(id) <= 0:
			continue
		_bag_row(id, Items.label(id), s.count(id))
	for id in Items.TOOLS:
		if s.has_tool(id):
			_bag_row(id, Items.label(id), -1)
	if bag_grid.get_child_count() == 0:
		_label(bag_grid, "가방이 비어 있어요. 떨어진 가지와 돌을 주워 보세요.", 16, UiKit.DIM)
	var ups: Array[String] = []
	for e in Shop.CATALOG:
		if not e.get("repeat", false) and Shop.level(s, e["id"]) > 0:
			ups.append("%s %d단계" % [e["name"], Shop.level(s, e["id"])])
	bag_info.text = UiKit.keep_items("연료 비축 %d  ·  벤 나무 %d  ·  사냥 %d  ·  새 %d  ·  물고기 %d  ·  만든 것 %d  ·  지은 집 %d  ·  거둔 작물 %d\n강화: %s" % [
		int(s.fuel_reserve()), int(s.stats.get("felled", 0)), s.stats["hunted"], int(s.stats.get("birds", 0)), s.stats["fish"], int(s.stats.get("crafted", 0)),
		int(s.stats.get("built", 0)), int(s.stats.get("harvests", 0)),
		", ".join(ups) if not ups.is_empty() else "없음 (불지기 제단에서 불씨석으로 강화)"])


func _bag_row(id: String, label: String, n: int) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(400, 38)
	row.add_theme_constant_override("separation", 8)
	var ic := IconView.new()
	ic.id = id
	ic.custom_minimum_size = Vector2(32, 32)
	row.add_child(ic)
	var text := "%s  × %d" % [label, n] if n >= 0 else "%s (도구)" % label
	if Durability.tracked(id) and (n < 0 or id == "spear"):
		text += "  · 내구도 %d%%" % int(round(Durability.ratio(world.state, id) * 100.0))
	var l := _label(row, text, 16, UiKit.TEXT, false, false)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if n >= 0:
		var d: Dictionary = Items.DATA[id]
		var extra := ""
		if float(d.get("fuel", 0)) > 0.0:
			extra = "불씨 +%d" % int(d["fuel"])
		elif d["kind"] == "food":
			extra = "생명 +%d" % int(d["life"])
		if extra != "":
			var x := _label(row, extra, 13, UiKit.EMBER if d["kind"] != "food" else UiKit.GOOD, false, false)
			x.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		# 2.18: 골라서 바닥에 떨구기(누르면 모두, Shift를 누른 채 누르면 하나)
		var drop := Button.new()
		drop.text = "떨구기"
		drop.tooltip_text = "누르면 모두, Shift를 누른 채 누르면 하나씩 바닥에 떨궈요"
		drop.add_theme_font_size_override("font_size", 13)
		drop.custom_minimum_size = Vector2(58, 30)
		drop.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		drop.pressed.connect(func() -> void:
			world.drop_from_bag(id, 1 if Input.is_key_pressed(KEY_SHIFT) else 9999)
			_refresh_bag())
		row.add_child(drop)
	else:
		# 2.18: 도구도 떨궈 동료에게 건넬 수 있다
		var give := Button.new()
		give.text = "떨구기"
		give.tooltip_text = "바닥에 떨궈 동료가 주울 수 있게 해요"
		give.add_theme_font_size_override("font_size", 13)
		give.custom_minimum_size = Vector2(58, 30)
		give.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		give.pressed.connect(func() -> void:
			world.drop_from_bag(id, 1)
			_refresh_bag())
		row.add_child(give)
	bag_grid.add_child(row)


# ── 제작 ─────────────────────────────────────────────

func _build_craft() -> void:
	var box := _screen("craft", 820)
	craft_head = _label(box, "제작", 36, UiKit.TEXT, true)
	_label(box, "모은 재료로 도구와 무기를 만듭니다. 화승총·화약·탄환은 야영지 작업대 곁에서만 만들 수 있어요.", 15, UiKit.DIM)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 410)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	craft_list = VBoxContainer.new()
	craft_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	craft_list.add_theme_constant_override("separation", 6)
	scroll.add_child(craft_list)
	craft_msg = _label(box, "", 16, UiKit.WARM)
	_button(box, "닫기", func(): resume())


func _refresh_craft() -> void:
	var s: SurvivalState = world.state
	craft_bench = world.near_bench()
	craft_head.text = "제작 · 작업대 곁" if craft_bench else "제작"
	for c in craft_list.get_children():
		c.queue_free()
	for r in Crafting.RECIPES:
		var id: String = r["id"]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		craft_list.add_child(row)
		var ic := IconView.new()
		ic.id = id if not r.has("upgrade") else "feather"
		if r.has("gives"):
			ic.id = (r["gives"] as Dictionary).keys()[0]
		ic.custom_minimum_size = Vector2(40, 40)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(ic)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var title: String = r["name"]
		if r.get("bench", false):
			title += "  · 작업대"
		_label(info, title, 18, UiKit.TEXT, false, false)
		var cost: Array[String] = []
		for k in r["needs"]:
			var have := s.count(k)
			var need: int = r["needs"][k]
			cost.append("%s %d/%d" % [Items.label(k), mini(have, need), need])
		_label(info, "  ".join(cost) + "   —  " + Controls.fmt(str(r.get("desc", ""))), 14, UiKit.DIM)
		var why := Crafting.why_not(s, id, craft_bench)
		var b := Button.new()
		b.custom_minimum_size = Vector2(130, 46)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.text = "만들기" if why == "" else ("있음" if why == "이미 가지고 있습니다" else "부족")
		b.disabled = why != ""
		b.tooltip_text = why
		b.pressed.connect(func():
			var msg: String = world.craft(id)
			craft_msg.text = UiKit.keep_words(msg if msg != "" else "%s 만들었습니다" % Korean.josa(r["name"], "을"))
			world.sound.play("fail" if msg != "" else "ui", -8.0)
			_refresh_craft())
		row.add_child(b)


# ── 짓기 (2.16) ──────────────────────────────────────

func _build_build() -> void:
	var box := _screen("build", 820)
	_label(box, "짓기", 36, UiKit.TEXT, true)
	_label(box, "나뭇가지·돌·통나무·풀줄기로 집을 짓고, 돌괭이로 밭을 일궈요. 다 지은 집에는 화덕과 침대를, 밭에는 울타리를 더해요. 고른 뒤 보이는 터가 초록이면 놓을 수 있어요.", 15, UiKit.DIM)
	# 2.17: 짓는 것이 여섯 가지라 목록을 굴린다
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 430)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	build_list = VBoxContainer.new()
	build_list.add_theme_constant_override("separation", 8)
	build_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(build_list)
	build_msg = _label(box, "", 16, UiKit.WARM)
	_button(box, "닫기", func(): resume())


func show_build() -> void:
	get_tree().paused = not world.net.is_online()
	build_msg.text = ""
	_refresh_build()
	_show("build")


func _refresh_build() -> void:
	var s: SurvivalState = world.state
	for c in build_list.get_children():
		c.queue_free()
	var counts := {"house": world.builds.houses().size(), "plot": world.builds.plots().size(), "chest": world.builds.chests().size()}
	var done_houses: int = world.builds.finished_houses().size()
	for kind in Building.KINDS:
		var info: Dictionary = Building.KINDS[kind]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		build_list.add_child(row)
		var ic := IconView.new()
		ic.id = str(info.get("icon", "log"))
		ic.custom_minimum_size = Vector2(40, 40)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(ic)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(col)
		var cap := Building.cap(kind)
		_label(col, "%s  (%d / %d)" % [info["name"], counts[kind], cap] if cap > 0 else str(info["name"]), 18, UiKit.TEXT, false, false)
		var cost := Building.place_cost(kind)
		var parts: Array[String] = []
		for k in cost:
			parts.append("%s %d/%d" % [Items.label(k), mini(s.count(k), int(cost[k])), int(cost[k])])
		var line := "놓기: " + "  ".join(parts)
		if kind == "house":
			var rest: Array[String] = []
			for st in range(2, Cabin.STAGES + 1):
				rest.append("%s %s" % [Cabin.STAGE_NAMES[st], Items.describe(Building.stage_cost(st))])
			line += "\n그다음 바라보고 {use}: " + " → ".join(rest)
		_label(col, Controls.fmt(line + "\n" + str(info["desc"])), 14, UiKit.DIM)
		var why := Building.why_not_kind(s, kind, counts["house"], counts["plot"], counts["chest"])
		if why == "" and Building.attaches(kind) == "house" and done_houses == 0:
			why = "먼저 집을 다 지어야 해요 (문까지 달기)"
		var b := Button.new()
		b.custom_minimum_size = Vector2(150, 46)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.text = "자리 고르기" if why == "" else "부족"
		b.disabled = why != ""
		b.tooltip_text = Controls.fmt(why)
		b.pressed.connect(func():
			resume()
			var msg: String = world.builds.begin(kind)
			if msg != "":
				world.state.note(msg))
		row.add_child(b)
		if why != "":
			var w := _label(build_list, Controls.fmt(why), 13, UiKit.WARM)
			w.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


# ── 2.17 보관 상자 ───────────────────────────────────

func _build_chest() -> void:
	var box := _screen("chest", 860)
	_label(box, "보관 상자", 32, UiKit.TEXT, true)
	_label(box, "누르면 모두 옮기고, Shift를 누른 채 누르면 하나씩 옮겨요. 쓰러져 가방을 잃어도 상자 안 물건은 남아요. 함께할 때는 모두가 같은 상자를 써요.", 14, UiKit.DIM)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	box.add_child(row)
	var sides: Array[GridContainer] = []
	for side in 2:
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(col)
		var head := _label(col, "가방 → 상자에 넣기" if side == 0 else "상자", 18, UiKit.WARM, false, false)
		if side == 1:
			chest_head = head
		var scroll := ScrollContainer.new()
		scroll.custom_minimum_size = Vector2(0, 360)
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		col.add_child(scroll)
		var grid := GridContainer.new()
		grid.columns = 2
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 6)
		scroll.add_child(grid)
		sides.append(grid)
	chest_bag = sides[0]
	chest_box = sides[1]
	chest_msg = _label(box, "", 15, UiKit.WARM)
	_button(box, "닫기 (%s)" % Controls.key_label("use"), func(): resume())


func show_chest(c: Node) -> void:
	chest_node = c
	get_tree().paused = not world.net.is_online()
	chest_msg.text = ""
	_show("chest")
	refresh_chest()


## 상자 창이 열려 있으면 다시 그린다(함께하는 사람이 바꿨을 때도)
func refresh_chest() -> void:
	if current != "chest":
		return
	if chest_node == null or not is_instance_valid(chest_node):
		resume()
		return
	var s: SurvivalState = world.state
	for g in [chest_bag, chest_box]:
		for c in g.get_children():
			c.queue_free()
	var bag_ids: Array[String] = []
	for id in Items.DATA:
		if s.count(id) > 0:
			bag_ids.append(id)
	for id in bag_ids:
		_chest_button(chest_bag, id, s.count(id), true)
	if bag_ids.is_empty():
		_label(chest_bag, "가방이 비었어요", 14, UiKit.DIM)
	# 2.18: 가방과 같은 차례(물건 표 순서)로 보인다(예전에는 영어 이름 순)
	var box_ids: Array = []
	for id in Items.DATA:
		if chest_node.items.has(id):
			box_ids.append(id)
	for id in chest_node.items:
		if not box_ids.has(id):
			box_ids.append(id)
	for id in box_ids:
		_chest_button(chest_box, str(id), int(chest_node.items[id]), false)
	if box_ids.is_empty():
		_label(chest_box, "상자가 비었어요", 14, UiKit.DIM)
	chest_head.text = "상자 → 가방으로 꺼내기  (%d / %d가지)" % [chest_node.kinds(), Building.CHEST_KINDS]


func _chest_button(grid: GridContainer, id: String, n: int, put: bool) -> void:
	var b := Button.new()
	b.text = "%s ×%d" % [Items.label(id), n]
	b.custom_minimum_size = Vector2(190, 40)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.tooltip_text = "누르면 모두, Shift를 누른 채 누르면 하나"
	b.pressed.connect(func():
		var one := Input.is_key_pressed(KEY_SHIFT)
		var msg: String
		if put:
			msg = world.builds.chest_put(chest_node, id, 1 if one else mini(n, Building.CHEST_STACK))
		else:
			msg = world.builds.chest_take(chest_node, id, 1 if one else n)
		chest_msg.text = msg
		refresh_chest())
	grid.add_child(b)


# ── 지도 ─────────────────────────────────────────────

func _build_map() -> void:
	var box := _screen("map", 760)
	_label(box, "지도", 32, UiKit.TEXT, true)
	map_view = MapView.new()
	map_view.custom_minimum_size = Vector2(0, 520)
	box.add_child(map_view)
	_label(box, "삼각형은 봉화대, 불꽃은 야영지, 네모는 탈것, 청록색 지붕은 모래폭풍 대피 오두막, 나무색 지붕은 내가 지은 집, 초록 점은 밭, 흰 화살표는 나, 색 화살표(이름 첫 글자)는 함께하는 동료입니다.", 14, UiKit.DIM)
	_button(box, "닫기", func(): resume())


# ── 사망, 엔딩 ───────────────────────────────────────

func _build_death() -> void:
	var box := _screen("death", 560)
	_label(box, "불씨가 꺼졌습니다", 44, UiKit.LIFE, true)
	death_reason = _label(box, "", 20, UiKit.TEXT)
	death_stats = _label(box, "", 16, UiKit.DIM)
	_label(box, "소지품을 잃었습니다. 만든 도구와 강화, 밝힌 봉화대는 남아 있어요.", 16, UiKit.WARM)
	_button(box, "새 불씨로 다시 시작  (Enter)", func(): world.respawn())
	_button(box, "타이틀로", func(): world.to_title())


func _build_ending() -> void:
	var box := _screen("ending", 640)
	_label(box, "숲에 불이 돌아왔습니다", 44, UiKit.EMBER_HOT, true)
	_label(box, "세 봉화대가 서로를 비추며 밤을 밀어냅니다. 서리귀는 흩어지고, 숲은 다시 따뜻해졌어요.", 18, UiKit.TEXT)
	ending_stats = _label(box, "", 16, UiKit.DIM)
	_button(box, "이 숲을 계속 돌아다니기", func(): resume())
	_button(box, "새 숲에서 처음부터", func(): world.new_game())


# ── 캐릭터 고르기 (2.13) ─────────────────────────────

func _build_characters() -> void:
	var box := _screen("character", 1040)
	_label(box, "캐릭터 고르기", 34, UiKit.TEXT, true)
	_label(box, "셋 다 같은 숲에서 같은 불씨를 지켜요. 생김새와 작은 장점 하나가 달라요. LAN에서는 친구 화면에 고른 캐릭터로 보여요.", 15, UiKit.DIM)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	box.add_child(row)
	for id in Characters.ORDER:
		var d := Characters.info(id)
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(320, 0)
		row.add_child(card)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 6)
		card.add_child(col)
		var holder := SubViewportContainer.new()
		holder.stretch = true
		holder.custom_minimum_size = Vector2(300, 250)
		col.add_child(holder)
		var vp := SubViewport.new()
		vp.own_world_3d = true
		vp.transparent_bg = false
		vp.size = Vector2i(300, 250)
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		holder.add_child(vp)
		_stage(vp, id)
		character_views.append(vp)
		_label(col, "%s · %s" % [d["name"], d["role"]], 24, UiKit.TEXT, true)
		_label(col, d["desc"], 14, UiKit.DIM)
		_label(col, "장점: " + d["perk"], 15, UiKit.WARM)
		_button(col, Korean.josa(d["name"], "로") + " 시작", func(): _pick_character(id))
		character_cards[id] = card
	_button(box, "돌아가기", func(): show_title(SaveGame.exists()))


## 고르는 화면의 작은 무대: 캐릭터, 빛, 카메라. 화면이 보일 때만 그린다.
func _stage(vp: SubViewport, id: String) -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.07, 0.09, 0.11)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.55, 0.6, 0.68)
	e.ambient_light_energy = 0.22
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-32), deg_to_rad(-30), 0)
	sun.light_energy = 0.8
	sun.light_color = Color(1.0, 0.93, 0.82)
	vp.add_child(sun)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.62, 0.3)
	glow.omni_range = 3.0
	glow.light_energy = 1.4
	var made := Characters.build_body(id)
	var body: Node3D = made["root"]
	body.name = "Body"
	body.rotation.y = 0.45
	vp.add_child(body)
	glow.position = made["lamp"] + Vector3(0, 0.05, -0.1)
	body.add_child(glow)
	var lamp := MeshInstance3D.new()
	var core := SphereMesh.new()
	core.radius = 0.06
	core.height = 0.12
	lamp.mesh = core
	var cm := StandardMaterial3D.new()
	cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cm.albedo_color = Color(1.0, 0.65, 0.3)
	lamp.material_override = cm
	lamp.position = made["lamp"]
	body.add_child(lamp)
	var ground := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.75
	disc.bottom_radius = 0.75
	disc.height = 0.04
	ground.mesh = disc
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.3, 0.36, 0.2)
	ground.material_override = gm
	ground.position = Vector3(0, -0.02, 0)
	vp.add_child(ground)
	var cam := Camera3D.new()
	cam.fov = 30.0
	var eye := Vector3(0, 1.25, 3.5)
	cam.transform = Transform3D(Basis.looking_at(Vector3(0, 1.02, 0) - eye, Vector3.UP), eye)
	vp.add_child(cam)


func show_characters(then: Callable) -> void:
	character_then = then
	for id in character_cards:
		var sel: bool = id == Settings.character
		var st := UiKit.panel_style(Color(0.08, 0.1, 0.12, 0.9), UiKit.EMBER if sel else Color(1, 1, 1, 0.1), 12).duplicate()
		st.set_content_margin_all(12)
		character_cards[id].add_theme_stylebox_override("panel", st)
	for vp in character_views:
		vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_show("character")


func _pick_character(id: String) -> void:
	Settings.character = Characters.valid(id)
	Settings.save_settings()
	for vp in character_views:
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	hide_all()
	if character_then.is_valid():
		character_then.call()


# ── 만든 사람과 라이선스 (2.13) ───────────────────────

func _build_credits() -> void:
	var box := _screen("credits", 820)
	_label(box, "만든 사람과 라이선스", 32, UiKit.TEXT, true)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 470)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	_section(list, "불씨의 숲 2.18 (Ember Grove)")
	_label(list, "만든 곳: 불씨의 숲 팀", 15, UiKit.TEXT)
	_label(list, "효과음과 음악은 모두 이 게임을 위해 코드로 합성했습니다. 그림과 모양은 게임 안에서 코드로 만듭니다.", 14, UiKit.DIM)
	_section(list, "온라인 방")
	_label(list, "방 코드로 서로를 찾을 때 공개 무료 MQTT 중계(EMQX broker.emqx.io, HiveMQ broker.hivemq.com, Eclipse Mosquitto test.mosquitto.org)와 공개 STUN(Google, Cloudflare)을 씁니다. 중계에는 방 코드로 잠근 짧은 연결 정보만 오가고, 게임 데이터는 플레이어끼리 직접 주고받습니다. 직접 연결이라 같은 방의 플레이어에게는 서로의 인터넷 주소가 보일 수 있어요.", 14, UiKit.DIM)
	_section(list, "글꼴")
	_label(list, "고운바탕 (Gowun Batang) · Copyright 2021 The Gowun Batang Project Authors (github.com/yangheeryu/Gowun-Batang)", 14, UiKit.DIM)
	_label(list, "고운돋움 (Gowun Dodum) · Copyright 2021 The Gowun Dodum Project Authors (github.com/yangheeryu/Gowun-Dodum)", 14, UiKit.DIM)
	_label(list, "두 글꼴은 SIL Open Font License 1.1을 따릅니다. 전문은 게임 폴더의 OFL-*.txt에 있습니다.", 14, UiKit.DIM)
	_section(list, "엔진: Godot Engine")
	_label(list, "This game uses Godot Engine, available under the following license:", 14, UiKit.DIM, false, true)
	_plain(list, Engine.get_license_text())
	_section(list, "Godot에 포함된 외부 구성 요소")
	var parts := PackedStringArray()
	for info in Engine.get_copyright_info():
		var lines := PackedStringArray()
		for p in info.get("parts", []):
			var who := ", ".join(PackedStringArray(p.get("copyright", [])))
			lines.append("  © %s  (%s)" % [who, str(p.get("license", ""))])
		parts.append("%s\n%s" % [str(info.get("name", "")), "\n".join(lines)])
	_plain(list, "\n\n".join(parts))
	_section(list, "라이선스 전문")
	var lic := Engine.get_license_info()
	for name in lic:
		_plain(list, "── %s ──\n%s" % [name, str(lic[name])])
	_button(box, "돌아가기", func(): _leave_credits())


## 영어 원문은 그대로(낱말 이음 없이) 줄을 바꾼다.
func _plain(parent: Node, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", UiKit.DIM)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)


func show_credits(back: String) -> void:
	credits_back = back
	_show("credits")


func _leave_credits() -> void:
	if credits_back == "settings":
		_show("settings")
	else:
		show_title(SaveGame.exists())


# ── 임무 (2.13) ──────────────────────────────────────

func _build_missions() -> void:
	var box := _screen("missions", 760)
	_label(box, "임무", 34, UiKit.TEXT, true)
	missions_head = _label(box, "", 15, UiKit.DIM)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 440)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	missions_list = VBoxContainer.new()
	missions_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	missions_list.add_theme_constant_override("separation", 6)
	scroll.add_child(missions_list)
	_button(box, "닫기", func(): resume())


func show_missions() -> void:
	get_tree().paused = not world.net.is_online()
	var s: SurvivalState = world.state
	missions_head.text = UiKit.keep_words("끝낸 임무 %d / %d · 해내면 보상이 바로 가방에 들어와요. 화면 왼쪽에는 거의 끝나 가는 임무 둘이 보여요." % [Missions.done_count(s), Missions.LIST.size()])
	for c in missions_list.get_children():
		c.queue_free()
	for m in Missions.LIST:
		var done := Missions.done(s, m["id"])
		var row := PanelContainer.new()
		var st := UiKit.panel_style(Color(0.08, 0.1, 0.12, 0.7), UiKit.GOOD if done else Color(1, 1, 1, 0.08), 10).duplicate()
		st.set_content_margin_all(10)
		row.add_theme_stylebox_override("panel", st)
		missions_list.add_child(row)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 2)
		row.add_child(col)
		var head := ("✓ " if done else "") + str(m["title"])
		_label(col, head, 18, UiKit.GOOD if done else UiKit.TEXT, true)
		var need: int = m["need"]
		var prog := "끝냄" if done else ("%d / %d" % [mini(Missions.count(s, m["id"]), need), need])
		_label(col, "%s  ·  %s" % [Controls.fmt(m["text"]), prog], 14, UiKit.DIM)
		_label(col, "보상: " + Items.describe(m["reward"]), 14, UiKit.WARM)
	_show("missions")


# ── 전환 ─────────────────────────────────────────────

func _show(id: String) -> void:
	for k in screens:
		screens[k].visible = k == id
	current = id
	if not (id in ["pause", "bag", "craft", "build", "map", "missions", "settings", "people", "nick"]):
		from_pause = false
	mouse_filter = Control.MOUSE_FILTER_STOP if id != "" else Control.MOUSE_FILTER_IGNORE
	if id != "":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		fit_screen(id)
	queue_redraw()


## 2.18: 창이 화면보다 길면(글자 125% 등) 가장 긴 굴리기 칸을 줄여 닫기 단추까지 보이게 한다.
func fit_screen(id: String) -> void:
	if not screens.has(id):
		return
	var root: Control = screens[id]
	var panel: Control = root.get_child(0) if root.get_child_count() > 0 else null
	if panel == null:
		return
	var scrolls: Array = []
	_find_scrolls(panel, scrolls)
	for sc: ScrollContainer in scrolls:
		if not sc.has_meta("full_h"):
			sc.set_meta("full_h", sc.custom_minimum_size.y)
		sc.custom_minimum_size.y = float(sc.get_meta("full_h"))
	if scrolls.is_empty():
		return
	var room := get_viewport_rect().size.y - 24.0
	var need := panel.get_combined_minimum_size().y
	if need <= room:
		return
	scrolls.sort_custom(func(a: ScrollContainer, b: ScrollContainer) -> bool: return a.custom_minimum_size.y > b.custom_minimum_size.y)
	var over := need - room
	for sc: ScrollContainer in scrolls:
		var cut := minf(over, sc.custom_minimum_size.y - 140.0)
		if cut <= 0.0:
			continue
		sc.custom_minimum_size.y -= cut
		over -= cut
		if over <= 0.0:
			break


func _find_scrolls(n: Node, out: Array) -> void:
	for c in n.get_children():
		if c is ScrollContainer:
			out.append(c)
		else:
			_find_scrolls(c, out)


func hide_all() -> void:
	_show("")


func is_open() -> bool:
	return current != ""


func showing_shop() -> bool:
	return current == "shop"


func show_title(has_save: bool) -> void:
	continue_button.visible = has_save
	records_label.text = UiKit.keep_items("  ·  ".join(Records.lines()))
	title_help.text = UiKit.keep_items(Controls.fmt("{move_forward}{move_left}{move_back}{move_right} 이동 · {attack} 쓰기 · {use} 줍기·살피기 · {feed} 등불에 연료 · {craft} 제작 · {map} 지도 · 1~9·휠 도구 · {fullscreen} 전체 화면"))
	_show("title")


## 2.16: 닉네임이 없으면 먼저 정하고 할 일을 한다(일시정지 메뉴에서 방을 열 때).
func _with_nick(then: Callable) -> void:
	if Settings.nickname != "":
		then.call()
		return
	show_nick(then, func(): show_pause())


func show_pause() -> void:
	# LAN에서는 동료가 계속 움직이므로 세계를 멈추지 않는다.
	get_tree().paused = not world.net.is_online()
	_refresh_pause_net()
	_show("pause")


func _refresh_pause_net() -> void:
	var net: Node = world.net
	pause_host.visible = not net.is_online()
	pause_host_online.visible = not net.is_online()
	pause_copy.visible = net.is_host() and net.room_code() != ""
	pause_pvp.visible = not net.is_client()
	pause_people.visible = net.is_online()
	pause_people.text = "함께하는 사람·음성 (%s)" % Controls.key_label("people")
	var pvp_on: bool = net.pvp if net.is_online() else Settings.pvp
	pause_pvp.text = "서로 공격: %s  (누르면 %s)" % ["켜짐" if pvp_on else "꺼짐", "끔" if pvp_on else "켬"]
	if net.is_host() and net.is_online_room():
		var c: String = net.room_code()
		if c == "":
			pause_net.text = "온라인 방을 여는 중…"
		else:
			pause_net.text = "온라인 방 코드 %s · 동료 %d명 (최대 %d명)" % [c, net.mate_count(), Net.MAX_PLAYERS]
	elif net.is_host():
		pause_net.text = "LAN에 열림 · 동료 %d명 · 내 주소 %s" % [net.mate_count(), ", ".join(net.local_addresses())]
	elif net.is_client():
		pause_net.text = "동료의 숲에 들어와 있어요 (저장은 호스트 PC에만 남아요)"
	else:
		pause_net.text = ""
	if net.is_online():
		pause_net.text = UiKit.keep_words(pause_net.text + "\n" + net.roster_text())


## 연결 상태가 바뀌면(온라인 방 열림·실패) 일시정지 화면 글을 새로 쓴다.
func refresh_net() -> void:
	if current == "pause":
		_refresh_pause_net()


func show_settings(back: String) -> void:
	settings_back = back
	_refresh_binds()
	_show("settings")


func show_shop() -> void:
	get_tree().paused = not world.net.is_online()
	shop_msg.text = ""
	_refresh_shop()
	_show("shop")


func show_inventory() -> void:
	get_tree().paused = not world.net.is_online()
	_refresh_bag()
	_show("bag")


func show_craft(_at_bench: bool) -> void:
	get_tree().paused = not world.net.is_online()
	craft_msg.text = ""
	_refresh_craft()
	_show("craft")


func show_map() -> void:
	get_tree().paused = not world.net.is_online()
	map_view.world = world
	map_view.refresh()
	_show("map")


func show_death() -> void:
	var s: SurvivalState = world.state
	Records.note_death()
	death_reason.text = UiKit.keep_words(s.death_reason)
	death_stats.text = UiKit.keep_items("%d일차  ·  밝힌 봉화대 %d / %d  ·  사냥 %d  ·  물고기 %d" % [
		s.day_number(), s.beacons_lit, SurvivalState.BEACON_COUNT, s.stats["hunted"], s.stats["fish"]])
	_show("death")


func show_ending() -> void:
	var s: SurvivalState = world.state
	ending_stats.text = UiKit.keep_items("%d일차에 해냈어요  ·  벤 나무 %d  ·  사냥 %d  ·  새 %d  ·  물고기 %d  ·  쫓아낸 그림자 %d" % [
		s.day_number(), int(s.stats.get("felled", 0)), s.stats["hunted"], int(s.stats.get("birds", 0)), s.stats["fish"], int(s.stats.get("banished", 0))])
	_show("ending")


func resume() -> void:
	if from_pause and current in ["bag", "craft", "build", "map", "missions", "people"]:
		from_pause = false
		show_pause()
		return
	from_pause = false
	get_tree().paused = false
	waiting_bind = ""
	_show("")
	if world.playing and not world.state.dead:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _input(event: InputEvent) -> void:
	# 키 바꾸기 기다리는 중: 다음 키나 마우스 단추를 그 동작에 묶는다.
	if waiting_bind == "" or current != "settings":
		return
	var ok := false
	if event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).keycode == KEY_ESCAPE:
			waiting_bind = ""
			_refresh_binds()
			get_viewport().set_input_as_handled()
			return
		ok = true
	elif event is InputEventMouseButton and event.pressed:
		ok = true
	if ok:
		Controls.rebind(waiting_bind, event)
		waiting_bind = ""
		_refresh_binds()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		if not (event is InputEventJoypadButton and event.pressed):
			return
	match current:
		"nick":
			if event.is_action_pressed("pause"):
				_leave_nick()
				get_viewport().set_input_as_handled()
		"pause", "shop", "confirm", "lan":
			if event.is_action_pressed("pause"):
				if current == "confirm":
					_back_from_confirm()
				elif current == "lan":
					world.net.shutdown()
					show_title(SaveGame.exists())
				else:
					resume()
				get_viewport().set_input_as_handled()
		"bag":
			if event.is_action_pressed("pause") or event.is_action_pressed("inventory"):
				resume()
				get_viewport().set_input_as_handled()
		"craft":
			if event.is_action_pressed("pause") or event.is_action_pressed("craft"):
				resume()
				get_viewport().set_input_as_handled()
		"build":
			if event.is_action_pressed("pause") or event.is_action_pressed("build"):
				resume()
				get_viewport().set_input_as_handled()
		"chest":
			if event.is_action_pressed("pause") or event.is_action_pressed("use") or event.is_action_pressed("inventory"):
				resume()
				get_viewport().set_input_as_handled()
		"map":
			if event.is_action_pressed("pause") or event.is_action_pressed("map"):
				resume()
				get_viewport().set_input_as_handled()
		"settings":
			if event.is_action_pressed("pause"):
				_leave_settings()
				get_viewport().set_input_as_handled()
		"character":
			if event.is_action_pressed("pause"):
				show_title(SaveGame.exists())
				get_viewport().set_input_as_handled()
		"credits":
			if event.is_action_pressed("pause"):
				_leave_credits()
				get_viewport().set_input_as_handled()
		"missions":
			if event.is_action_pressed("pause") or event.is_action_pressed("missions"):
				resume()
				get_viewport().set_input_as_handled()
		"people":
			if event.is_action_pressed("pause") or event.is_action_pressed("people"):
				resume()
				get_viewport().set_input_as_handled()
			elif event.is_action_pressed("mic_toggle"):
				world.net.voice.toggle_open()
				_refresh_people_state()
				get_viewport().set_input_as_handled()
		"death":
			if event is InputEventKey and (event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER):
				world.respawn()
				get_viewport().set_input_as_handled()
		"title":
			if event is InputEventKey and (event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER):
				if SaveGame.exists():
					world.continue_game()
				else:
					show_characters(func(): world.new_game())
				get_viewport().set_input_as_handled()


# ── 2.17 함께하는 사람·음성 ──────────────────────────

func _gate_to_ui(g: float) -> float:
	return clampf(roundf(11.0 - g / 0.006), 1.0, 10.0)


func _ui_to_gate(x: float) -> float:
	return clampf((11.0 - x) * 0.006, 0.003, 0.06)


func _build_people() -> void:
	var box := _screen("people", 680)
	_label(box, "함께하는 사람 · 음성", 32, UiKit.TEXT, true)
	people_state = _label(box, "", 14, UiKit.WARM)
	var mic_row := HBoxContainer.new()
	mic_row.add_theme_constant_override("separation", 10)
	box.add_child(mic_row)
	people_mic = _button(mic_row, "", func():
		world.net.voice.toggle_open()
		_refresh_people_state())
	people_mic.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var lv := VBoxContainer.new()
	lv.custom_minimum_size = Vector2(170, 0)
	mic_row.add_child(lv)
	_label(lv, "내 마이크 소리", 12, UiKit.DIM, false, false)
	people_level = ProgressBar.new()
	people_level.min_value = 0.0
	people_level.max_value = 1.0
	people_level.show_percentage = false
	people_level.custom_minimum_size = Vector2(170, 14)
	lv.add_child(people_level)
	_label(box, "사람마다 목소리 크기(0~200%)와 음소거를 고를 수 있어요. 메아리가 생기지 않게 헤드셋을 권해요.", 13, UiKit.DIM)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 250)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	people_list = VBoxContainer.new()
	people_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	people_list.add_theme_constant_override("separation", 6)
	scroll.add_child(people_list)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	var nb := _button(row, "내 닉네임 바꾸기", func():
		show_nick(func(): show_people(), func(): show_people()))
	nb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	people_pvp = _button(row, "", func():
		world.net.set_pvp(not world.net.pvp)
		_refresh_people_state())
	people_pvp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(box, "돌아가기", func(): resume())


func show_people() -> void:
	if world == null or not world.net.is_online():
		return
	get_tree().paused = false
	_rebuild_people()
	_refresh_people_state()
	_show("people")


func _rebuild_people() -> void:
	for c in people_list.get_children():
		c.queue_free()
	people_rows.clear()
	var net: Node = world.net
	var ids: Array = net.names.keys()
	ids.sort()
	var me: int = net.my_id()
	for id in ids:
		var nm := str(net.names[id])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		people_list.add_child(row)
		var dot := ColorRect.new()
		dot.color = net.color_of(int(id))
		dot.custom_minimum_size = Vector2(14, 14)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(dot)
		var who := nm + (" (방장)" if int(id) == 1 else "") + (" · 나" if int(id) == me else "")
		var l := _label(row, who, 16, net.color_of(int(id)).lerp(Color.WHITE, 0.3), false, false)
		l.custom_minimum_size = Vector2(200, 0)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		people_rows[int(id)] = {"name": l, "base": who}
		if int(id) == me:
			continue
		var sl := HSlider.new()
		sl.min_value = 0.0
		sl.max_value = 2.0
		sl.step = 0.1
		sl.value = Settings.voice_of(nm)
		sl.custom_minimum_size = Vector2(170, 24)
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(sl)
		var pct := _label(row, "%d%%" % roundi(sl.value * 100.0), 14, UiKit.DIM, false, false)
		pct.custom_minimum_size = Vector2(52, 0)
		pct.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sl.value_changed.connect(func(x: float) -> void:
			pct.text = "%d%%" % roundi(x * 100.0)
			Settings.voice_people[nm] = x
			Settings.save_settings())
		var mute := CheckButton.new()
		mute.text = "음소거"
		mute.button_pressed = Settings.is_muted(nm)
		mute.toggled.connect(func(on: bool) -> void:
			if on:
				Settings.voice_muted[nm] = true
			else:
				Settings.voice_muted.erase(nm)
			Settings.save_settings())
		row.add_child(mute)


func _refresh_people_state() -> void:
	var net: Node = world.net
	var v: Node = net.voice
	match Settings.mic_mode:
		"open":
			people_mic.text = "마이크 계속 켜짐 (누르면 마이크 끄기)"
		"off":
			people_mic.text = "마이크 꺼짐 (누르면 %s 누르고 말하기)" % Controls.key_label("voice")
		_:
			people_mic.text = "%s 누르고 말하기 (누르면 마이크 계속 켜기)" % Controls.key_label("voice")
	var head := "함께 %d명" % net.names.size()
	if not v.input_ready():
		head += " · 이 게임에서 마이크를 쓸 수 없어요"
	head += " · " + net.pvp_line()
	people_state.text = UiKit.keep_words(head)
	people_pvp.visible = net.is_host()
	people_pvp.text = "서로 공격: %s (누르면 %s)" % ["켜짐" if net.pvp else "꺼짐", "끔" if net.pvp else "켬"]


## 열려 있는 동안 말하는 사람과 내 마이크 막대를 새로 쓴다
func _tick_people() -> void:
	if current != "people" or world == null:
		return
	var net: Node = world.net
	if not net.is_online():
		resume()
		return
	if net.names.size() != people_rows.size():
		_rebuild_people()
	var v: Node = net.voice
	people_level.value = clampf(v.level * 6.0, 0.0, 1.0)
	people_level.modulate = UiKit.GOOD if v.sending else Color(0.8, 0.8, 0.8)
	for id in people_rows:
		var talk: bool = v.sending if id == net.my_id() else v.speaking(id)
		var muted: bool = id != net.my_id() and Settings.is_muted(str(net.names.get(id, "")))
		people_rows[id].name.text = people_rows[id].base + ("  · 말하는 중" if talk else "") + ("  · 음소거" if muted else "")
