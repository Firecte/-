extends Control
## 타이틀, 일시정지, 설정, 가방, 불지기 제단(상점), 사망 화면.

var world: Node
var screens := {}
var current := ""
var theme_built: Theme
var shop_list: VBoxContainer
var shop_stones: Label
var shop_msg: Label
var bag_grid: GridContainer
var bag_info: Label
var death_reason: Label
var death_stats: Label
var continue_button: Button
var t := 0.0


class IconView extends Control:
	var id := ""

	func _draw() -> void:
		UiKit.icon(self, id, size * 0.5, minf(size.x, size.y) * 0.9)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = _build_theme()
	_build_title()
	_build_pause()
	_build_settings()
	_build_shop()
	_build_bag()
	_build_death()
	hide_all()


func _process(delta: float) -> void:
	t += delta
	if current == "title":
		queue_redraw()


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
	th.default_font_size = 19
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
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	screens[name_id] = root
	return box


## wrap이 참이면 너비에 맞춰 줄을 바꾼다. 가로 줄(HBox) 안의 짧은 글은 wrap을 끄지 않으면
## 최소 너비가 0이 되어 한 글자씩 세로로 쪼개진다.
func _label(parent: Node, text: String, size_px: int, col: Color = UiKit.TEXT, title_font: bool = false, wrap: bool = true) -> Label:
	var l := Label.new()
	l.text = text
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
	b.custom_minimum_size = Vector2(0, 48)
	b.pressed.connect(func():
		if world != null and world.sound != null:
			world.sound.play("ui", -6.0)
		action.call())
	parent.add_child(b)
	return b


# ── 화면 만들기 ──────────────────────────────────────

func _build_title() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	screens["title"] = root
	var col := VBoxContainer.new()
	col.position = Vector2(96, 150)
	col.custom_minimum_size = Vector2(560, 0)
	col.add_theme_constant_override("separation", 10)
	root.add_child(col)
	_label(col, "E M B E R   G R O V E   2", 18, UiKit.EMBER)
	_label(col, "불씨의 숲", 88, UiKit.TEXT, true)
	_label(col, "숲의 마지막 불씨를 등불에 담았습니다.\n꺼지지 않게 지키면, 숲에 다시 불이 돌아옵니다.", 21, UiKit.TEXT)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 18)
	col.add_child(spacer)
	var buttons := VBoxContainer.new()
	buttons.custom_minimum_size = Vector2(320, 0)
	buttons.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	buttons.add_theme_constant_override("separation", 10)
	col.add_child(buttons)
	continue_button = _button(buttons, "이어하기", func(): world.start_game(true))
	_button(buttons, "새로 시작", func(): world.new_game())
	_button(buttons, "설정", func(): show_settings("title"))
	_button(buttons, "끝내기", func(): get_tree().quit())
	_label(col, "WASD 이동 · Shift 달리기 · 좌클릭 가지 꺾기·사냥 · Q 불씨에 연료 · E 미니게임", 15, UiKit.DIM)


func _draw() -> void:
	if current != "title":
		return
	# 타이틀 뒤로 어둠이 왼쪽에서 번지고, 불씨가 천천히 떠오른다.
	var w := size.x
	var h := size.y
	# 겹치는 띠 대신 꼭짓점 색을 보간하는 사각형 몇 개로 매끈하게 어둡힌다.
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


func _build_pause() -> void:
	var box := _screen("pause", 420)
	_label(box, "잠시 쉬기", 40, UiKit.TEXT, true)
	_button(box, "계속하기", func(): resume())
	_button(box, "가방 보기", func(): show_inventory())
	_button(box, "설정", func(): show_settings("pause"))
	_button(box, "저장하고 타이틀로", func():
		world.autosave()
		get_tree().paused = false
		get_tree().reload_current_scene())
	_button(box, "저장하고 끝내기", func():
		world.autosave()
		get_tree().quit())


func _slider(parent: Node, title: String, min_v: float, max_v: float, step: float, value: float, on_change: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	parent.add_child(row)
	var l := _label(row, title, 18)
	l.custom_minimum_size = Vector2(130, 0)
	var s := HSlider.new()
	s.min_value = min_v
	s.max_value = max_v
	s.step = step
	s.value = value
	s.custom_minimum_size = Vector2(260, 28)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(s)
	var v := _label(row, str(value), 16, UiKit.DIM)
	v.custom_minimum_size = Vector2(54, 0)
	s.value_changed.connect(func(x):
		v.text = str(snappedf(x, step))
		on_change.call(x))


var settings_back := "pause"


func _build_settings() -> void:
	var box := _screen("settings", 560)
	_label(box, "설정", 40, UiKit.TEXT, true)
	_slider(box, "마우스 감도", 0.2, 3.0, 0.1, Settings.sensitivity, func(x):
		Settings.sensitivity = x
		_apply())
	_slider(box, "전체 음량", 0.0, 1.0, 0.05, Settings.volume, func(x):
		Settings.volume = x
		_apply())
	_slider(box, "시야각", 60.0, 100.0, 1.0, Settings.fov, func(x):
		Settings.fov = x
		_apply())
	var q := HBoxContainer.new()
	q.add_theme_constant_override("separation", 10)
	box.add_child(q)
	var ql := _label(q, "그래픽", 18)
	ql.custom_minimum_size = Vector2(130, 0)
	var high := _button(q, "높음", func():
		Settings.quality = "high"
		_apply())
	var low := _button(q, "낮음 (빠름)", func():
		Settings.quality = "low"
		_apply())
	high.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	low.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(box, "돌아가기", func():
		Settings.save_settings()
		if settings_back == "title":
			show_title(SaveGame.exists())
		else:
			show_pause())


func _apply() -> void:
	if world != null:
		world.apply_settings()


func _build_shop() -> void:
	var box := _screen("shop", 720)
	var head := HBoxContainer.new()
	box.add_child(head)
	var title := _label(head, "불지기 제단", 38, UiKit.TEXT, true, false)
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
	_button(box, "닫기  (Esc)", func(): resume())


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
		_label(info, e["desc"], 15, UiKit.DIM)
		var price := Shop.price(s, id)
		var b := Button.new()
		b.custom_minimum_size = Vector2(150, 52)
		b.text = "완료" if price < 0 else "불씨석 %d" % price
		b.disabled = price < 0 or s.count("stone") < price
		b.pressed.connect(func():
			var why := Shop.buy(s, id)
			if why == "":
				world.sound.play("coin", -4.0)
				shop_msg.text = "%s을(를) 얻었습니다" % e["name"]
				world.autosave()
			else:
				world.sound.play("fail", -8.0)
				shop_msg.text = why
			_refresh_shop())
		row.add_child(b)


func _build_bag() -> void:
	var box := _screen("bag", 760)
	_label(box, "가방", 38, UiKit.TEXT, true)
	bag_grid = GridContainer.new()
	bag_grid.columns = 2
	bag_grid.add_theme_constant_override("h_separation", 18)
	bag_grid.add_theme_constant_override("v_separation", 6)
	box.add_child(bag_grid)
	bag_info = _label(box, "", 16, UiKit.DIM)
	_button(box, "닫기  (Tab)", func(): resume())


func _refresh_bag() -> void:
	var s: SurvivalState = world.state
	for c in bag_grid.get_children():
		c.queue_free()
	for id in Items.DATA:
		var row := HBoxContainer.new()
		row.custom_minimum_size = Vector2(340, 40)
		row.add_theme_constant_override("separation", 10)
		var ic := IconView.new()
		ic.id = id
		ic.custom_minimum_size = Vector2(34, 34)
		row.add_child(ic)
		var d: Dictionary = Items.DATA[id]
		var text := "%s  × %d" % [d["name"], s.count(id)]
		var l := _label(row, text, 17, UiKit.TEXT if s.count(id) > 0 else UiKit.DIM, false, false)
		l.custom_minimum_size = Vector2(170, 0)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var extra := ""
		if d["kind"] == "fuel":
			extra = "불씨 +%d" % int(d["fuel"])
		elif d["kind"] == "food":
			extra = "생명 +%d" % int(d["life"])
		elif d["kind"] == "currency":
			extra = "제단에서 강화"
		var x := _label(row, extra, 14, UiKit.EMBER if d["kind"] == "fuel" else (UiKit.GOOD if d["kind"] == "food" else UiKit.WARM), false, false)
		x.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bag_grid.add_child(row)
	var ups: Array[String] = []
	for e in Shop.CATALOG:
		if not e.get("repeat", false) and Shop.level(s, e["id"]) > 0:
			ups.append("%s %d단계" % [e["name"], Shop.level(s, e["id"])])
	bag_info.text = "연료 비축 %d  ·  사냥 %d  ·  물고기 %d  ·  불티나비 %d  ·  미니게임 %d\n강화: %s" % [
		int(s.fuel_reserve()), s.stats["hunted"], s.stats["fish"], s.stats["moths"], s.stats["minigames"],
		", ".join(ups) if not ups.is_empty() else "없음 (불지기 제단에서 불씨석으로 강화)"]


func _build_death() -> void:
	var box := _screen("death", 560)
	_label(box, "불씨가 꺼졌습니다", 44, UiKit.LIFE, true)
	death_reason = _label(box, "", 20, UiKit.TEXT)
	death_stats = _label(box, "", 16, UiKit.DIM)
	_label(box, "소지품을 모두 잃었습니다. 강화와 밝힌 봉화대는 남아 있습니다.", 16, UiKit.WARM)
	_button(box, "새 불씨로 다시 시작  (Enter)", func(): world.respawn())
	_button(box, "타이틀로", func(): get_tree().reload_current_scene())


# ── 전환 ─────────────────────────────────────────────

func _show(id: String) -> void:
	for k in screens:
		screens[k].visible = k == id
	current = id
	mouse_filter = Control.MOUSE_FILTER_STOP if id != "" else Control.MOUSE_FILTER_IGNORE
	if id != "":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	queue_redraw()


func hide_all() -> void:
	_show("")


func is_open() -> bool:
	return current != ""


func showing_shop() -> bool:
	return current == "shop"


func show_title(has_save: bool) -> void:
	continue_button.visible = has_save
	_show("title")


func show_pause() -> void:
	get_tree().paused = true
	_show("pause")


func show_settings(back: String) -> void:
	settings_back = back
	_show("settings")


func show_shop() -> void:
	get_tree().paused = true
	shop_msg.text = ""
	_refresh_shop()
	_show("shop")


func show_inventory() -> void:
	get_tree().paused = true
	_refresh_bag()
	_show("bag")


func show_death() -> void:
	var s: SurvivalState = world.state
	death_reason.text = s.death_reason
	death_stats.text = "%d일차  ·  밝힌 봉화대 %d / %d  ·  사냥 %d  ·  물고기 %d" % [
		s.day_number(), s.beacons_lit, SurvivalState.BEACON_COUNT, s.stats["hunted"], s.stats["fish"]]
	_show("death")


func resume() -> void:
	get_tree().paused = false
	_show("")
	if world.playing and not world.state.dead:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match current:
		"pause", "shop":
			if event.keycode == KEY_ESCAPE:
				resume()
				get_viewport().set_input_as_handled()
		"bag":
			if event.keycode == KEY_ESCAPE or event.keycode == KEY_TAB:
				resume()
				get_viewport().set_input_as_handled()
		"settings":
			if event.keycode == KEY_ESCAPE:
				Settings.save_settings()
				if settings_back == "title":
					show_title(SaveGame.exists())
				else:
					show_pause()
				get_viewport().set_input_as_handled()
		"death":
			if event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
				world.respawn()
				get_viewport().set_input_as_handled()
		"title":
			if event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
				world.start_game(SaveGame.exists())
				get_viewport().set_input_as_handled()
