extends Control
## 화면 표시. 불씨 게이지가 가장 크고 가운데에 있다. 게임의 중심이 불씨이기 때문이다.

var world: Node
var notes: Array = []
var toasts: Array = []
var t := 0.0
var shown_ember := 80.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func push_note(text: String) -> void:
	notes.append({"text": text, "until": t + 4.5})
	if notes.size() > 4:
		notes.pop_front()


## 보상을 받으면 오른쪽에 아이콘과 수량이 잠시 떠오른다.
func toast(rewards: Dictionary) -> void:
	for id in rewards:
		var n := int(rewards[id])
		if n > 0:
			toasts.append({"id": id, "n": n, "born": t})
	while toasts.size() > 6:
		toasts.pop_front()


func _process(delta: float) -> void:
	t += delta
	if world != null:
		shown_ember = lerpf(shown_ember, world.state.ember, minf(1.0, delta * 6.0))
	queue_redraw()


func _draw() -> void:
	if world == null or not world.playing or world.state.dead:
		return
	var s: SurvivalState = world.state
	var view := size
	_draw_ember(s, view)
	_draw_vitals(s)
	_draw_clock(s, view)
	_draw_bag(s, view)
	if world.active_minigame == null and not world.menu_open():
		_draw_aim(view)
	_draw_notes(view)
	_draw_toasts(view)


func _draw_ember(s: SurvivalState, view: Vector2) -> void:
	var w := 440.0
	var x := (view.x - w) * 0.5
	var y := view.y - 104.0
	UiKit.panel(self, Rect2(x - 20, y - 18, w + 40, 92))
	var icon_c := Vector2(x + 14, y + 22)
	if s.ember_out():
		var pulse := 0.5 + 0.5 * sin(t * 8.0)
		UiKit.flame(self, icon_c, 26.0, Color(0.55, 0.12, 0.05).lerp(UiKit.LIFE, pulse), t)
		UiKit.text(self, "잿불  ·  %d초 안에 Q로 연료를 넣으세요" % int(ceil(s.ash_timer)), Vector2(x + 40, y + 10), 20,
			UiKit.LIFE.lerp(UiKit.TEXT, pulse))
		UiKit.bar(self, Rect2(x + 40, y + 24, w - 40, 14), s.ash_timer / SurvivalState.ASH_GRACE, Color(0.62, 0.16, 0.08))
	else:
		var ratio := shown_ember / s.ember_max()
		var low := s.ember < 25.0
		var col := UiKit.EMBER.lerp(UiKit.EMBER_HOT, ratio)
		if low:
			col = col.lerp(UiKit.LIFE, 0.5 + 0.5 * sin(t * 5.0))
		UiKit.flame(self, icon_c, 18.0 + 10.0 * minf(1.0, ratio), col, t)
		var label := "불씨  %d / %d" % [int(ceil(s.ember)), int(s.ember_max())]
		UiKit.text(self, label, Vector2(x + 40, y + 10), 20, col)
		var info := "연료 비축 %d" % int(s.fuel_reserve())
		if s.near_fire:
			info = "모닥불 곁에서 불씨가 자라는 중"
		elif s.drenched:
			info = "물에 젖어 불씨가 빠르게 꺼집니다!"
		elif low:
			info = "불씨가 약해지고 있어요  ·  Q"
		UiKit.text(self, info, Vector2(x + w - UiKit.text_width(info, 15), y + 10), 15, UiKit.LIFE if s.drenched or low else UiKit.DIM)
		UiKit.bar(self, Rect2(x + 40, y + 24, w - 40, 14), ratio, col)
	UiKit.text(self, "Q 연료    F 모닥불    E 사용·미니게임    R 먹기    Tab 가방", Vector2(x + 40, y + 62), 14, UiKit.DIM)


func _draw_vitals(s: SurvivalState) -> void:
	UiKit.panel(self, Rect2(16, 16, 268, 96))
	UiKit.heart(self, Vector2(36, 40), 20.0, UiKit.LIFE)
	UiKit.text(self, "%d" % int(ceil(s.life)), Vector2(52, 47), 17, UiKit.TEXT)
	UiKit.bar(self, Rect2(92, 34, 176, 11), s.life / 100.0, UiKit.LIFE)
	var cold := s.warmth < 30.0
	UiKit.thermo(self, Vector2(36, 70), 22.0, UiKit.COLD if cold else UiKit.WARM)
	UiKit.text(self, "%d" % int(s.warmth), Vector2(52, 77), 17, UiKit.TEXT)
	UiKit.bar(self, Rect2(92, 64, 176, 11), s.warmth / 100.0, UiKit.COLD if cold else UiKit.WARM)
	var status := ""
	var col := UiKit.DIM
	if s.frost_pressure > 0.0:
		status = "서리귀가 체온을 빼앗고 있어요!"
		col = UiKit.COLD
	elif s.near_fire:
		status = "모닥불 곁 · 몸이 따뜻해집니다"
		col = UiKit.WARM
	elif s.drenched:
		status = "깊은 물 · 불씨가 젖고 있어요"
		col = UiKit.COLD
	elif s.is_night():
		status = "밤 · 불씨가 더 빨리 줄어요"
	UiKit.text(self, status, Vector2(30, 102), 14, col)


func _draw_clock(s: SurvivalState, view: Vector2) -> void:
	var w := 300.0
	var x := view.x - w - 16
	UiKit.panel(self, Rect2(x, 16, w, 96))
	var night := s.is_night()
	var c := Vector2(x + 28, 44)
	if night:
		draw_circle(c, 11.0, Color(0.85, 0.9, 1.0))
		draw_circle(c + Vector2(5, -3), 10.0, UiKit.PANEL.lightened(0.05))
	else:
		draw_circle(c, 10.0, UiKit.WARM)
		for i in 8:
			var a := float(i) / 8.0 * TAU + t * 0.2
			draw_line(c + Vector2(cos(a), sin(a)) * 13.0, c + Vector2(cos(a), sin(a)) * 17.0, UiKit.WARM, 2.0)
	var left := s.seconds_to_switch()
	UiKit.text(self, "%d일차   %s %02d:%02d" % [s.day_number(), "아침까지" if night else "밤까지", left / 60, left % 60],
		Vector2(x + 52, 51), 18, UiKit.COLD if night else UiKit.WARM)
	UiKit.icon(self, "stone", Vector2(x + 28, 84), 22.0)
	UiKit.text(self, "불씨석 %d" % s.count("stone"), Vector2(x + 46, 91), 16, UiKit.TEXT)
	var beacon_text := "봉화대 %d / %d" % [s.beacons_lit, SurvivalState.BEACON_COUNT]
	UiKit.text(self, beacon_text, Vector2(x + 150, 91), 16, UiKit.EMBER)
	_draw_compass(Vector2(view.x * 0.5, 34))


## 가장 가까운 꺼진 봉화대 방향을 알려 준다.
func _draw_compass(c: Vector2) -> void:
	var target: Node3D = null
	var best := INF
	var p: Vector3 = world.player_position()
	for b in world.beacons.get_children():
		if b.lit:
			continue
		var d: float = b.global_position.distance_to(p)
		if d < best:
			best = d
			target = b
	if target == null:
		UiKit.text_center(self, "세 봉화대가 모두 타오릅니다", c.x, c.y + 6, 16, UiKit.EMBER)
		return
	var to: Vector3 = target.global_position - p
	var fwd: Vector3 = -world.player.global_transform.basis.z
	var ang := atan2(fwd.x * to.z - fwd.z * to.x, fwd.x * to.x + fwd.z * to.z)
	UiKit.panel(self, Rect2(c.x - 92, c.y - 20, 184, 40), UiKit.PANEL, UiKit.PANEL_EDGE, 20)
	var dir := Vector2(sin(ang), -cos(ang))
	var tip := c + Vector2(-60, 0) + dir * 12.0
	var side := Vector2(-dir.y, dir.x) * 7.0
	draw_colored_polygon(PackedVector2Array([tip, c + Vector2(-60, 0) - dir * 7.0 + side, c + Vector2(-60, 0) - dir * 7.0 - side]), UiKit.EMBER)
	UiKit.text(self, "봉화대  %dm" % int(best), Vector2(c.x - 40, c.y + 7), 16, UiKit.TEXT)


func _draw_bag(s: SurvivalState, view: Vector2) -> void:
	var ids: Array[String] = []
	for id in Items.FUEL_ORDER:
		if s.count(id) > 0:
			ids.append(id)
	for id in ["cooked", "grilled_fish", "berry", "meat", "fish"]:
		if s.count(id) > 0:
			ids.append(id)
	if ids.is_empty():
		return
	var x := view.x - 132.0
	var y := 128.0
	UiKit.panel(self, Rect2(x, y, 116, 14 + ids.size() * 34))
	for i in ids.size():
		var cy := y + 24 + i * 34
		UiKit.icon(self, ids[i], Vector2(x + 22, cy), 24.0)
		UiKit.text(self, "× %d" % s.count(ids[i]), Vector2(x + 42, cy + 6), 16, UiKit.TEXT)
		if Items.fuel_value(ids[i]) > 0.0:
			UiKit.text(self, "+%d" % int(Items.fuel_value(ids[i])), Vector2(x + 84, cy + 5), 12, UiKit.EMBER)


func _draw_aim(view: Vector2) -> void:
	var c := view * 0.5
	var hints: Array[String] = world.use_hint()
	var target: Node = world.aim_target()
	if target != null or not hints.is_empty():
		draw_arc(c, 9.0, 0, TAU, 24, UiKit.WARM, 2.0, true)
		draw_circle(c, 2.0, UiKit.WARM)
	else:
		draw_circle(c, 2.5, Color(1, 1, 1, 0.8))
	var y := c.y + 34
	if target != null:
		UiKit.text_center(self, target.describe(), c.x, y, 18, UiKit.TEXT)
		y += 24
	for h in hints:
		UiKit.text_center(self, h, c.x, y, 15, UiKit.WARM)
		y += 21


func _draw_notes(view: Vector2) -> void:
	# 불씨 패널(아래쪽 122px) 바로 위에 알림을 쌓는다. 밝은 낮에도 읽히도록 반투명 바탕을 깐다.
	# 낚시처럼 아래쪽에 작은 미니게임 창이 뜨면 나침반 아래로 옮겨 아래로 쌓고,
	# 가운데를 덮는 큰 미니게임 창이 떠 있는 동안에는 그리지 않는다.
	var mg: Node = world.active_minigame
	if mg != null and not mg.compact:
		return
	var top_mode := mg != null
	var bottom := 104.0 if top_mode else view.y - 132.0
	var order := range(notes.size() - 1, -1, -1)
	if top_mode:
		order = range(notes.size())
	for i in order:
		var n: Dictionary = notes[i]
		var left: float = n["until"] - t
		if left <= 0.0:
			continue
		var a := clampf(left, 0.0, 1.0)
		var text: String = n["text"]
		var w := UiKit.text_width(text, 17) + 32.0
		UiKit.panel(self, Rect2(view.x * 0.5 - w * 0.5, bottom - 30.0, w, 30.0), Color(0.05, 0.08, 0.1, 0.62 * a), Color(0, 0, 0, 0), 15)
		UiKit.text_center(self, text, view.x * 0.5, bottom - 9.0, 17, Color(UiKit.WARM, a))
		bottom += 36.0 if top_mode else -36.0


func _draw_toasts(view: Vector2) -> void:
	var keep := []
	var y := view.y - 230.0
	for i in range(toasts.size() - 1, -1, -1):
		var tt: Dictionary = toasts[i]
		var age: float = t - tt["born"]
		if age > 2.6:
			continue
		keep.push_front(tt)
		var a := clampf(2.6 - age, 0.0, 1.0)
		var rise := minf(age * 40.0, 16.0)
		var x := view.x - 250.0
		UiKit.panel(self, Rect2(x, y - rise, 220, 40), Color(0.05, 0.08, 0.1, 0.8 * a), Color(1.0, 0.62, 0.28, 0.5 * a), 20)
		UiKit.icon(self, tt["id"], Vector2(x + 24, y - rise + 20), 26.0)
		UiKit.text(self, "+%d  %s" % [tt["n"], Items.label(tt["id"])], Vector2(x + 46, y - rise + 27), 17, Color(UiKit.TEXT, a))
		y -= 46
	toasts = keep
