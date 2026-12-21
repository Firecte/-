extends Control
## 화면 표시(2.1에서 정리). 위 왼쪽: 불씨·생명·체온, 위 가운데: 나침반, 위 오른쪽: 날짜·시간·날씨,
## 아래 가운데: 도구 칸, 가운데: 조준 대상과 할 수 있는 일, 왼쪽: 할 일 안내, 오른쪽: 얻은 물건.
## 미니게임 중에는 위쪽 상자와 도구 칸을 숨겨 미니게임 창과 겹치지 않는다.

var world: Node
var notes: Array = []
var toasts: Array = []
var t := 0.0
var shown_ember := 80.0
var ready_world := false


var _compass_tags: Array = []

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func world_ready() -> void:
	ready_world = true


func push_note(text: String) -> void:
	notes.append({"text": Controls.fmt(text), "until": t + 5.0})
	if notes.size() > 4:
		notes.pop_front()


## 보상을 받으면 오른쪽에 아이콘과 수량이 잠시 떠오른다.
func toast(rewards: Dictionary) -> void:
	for id in rewards:
		var n := int(rewards[id])
		if n <= 0:
			continue
		var merged := false
		for tt in toasts:
			if tt.id == id and t - float(tt.born) < 1.5:
				tt.n += n
				tt.born = t
				merged = true
		if not merged:
			toasts.append({"id": id, "n": n, "born": t})
	while toasts.size() > 6:
		toasts.pop_front()


func _process(delta: float) -> void:
	t += delta
	_broke_flash = maxf(0.0, _broke_flash - delta * 1.5)
	if world != null:
		shown_ember = lerpf(shown_ember, world.state.ember, minf(1.0, delta * 6.0))
	queue_redraw()


func _draw() -> void:
	if world == null or not ready_world or not world.playing or world.state.dead or world.menu_open():
		return
	var s: SurvivalState = world.state
	var view := size
	var mini := world.active_minigame != null
	if not mini:
		_draw_vitals(s)
		_draw_clock(s, view)
		_draw_compass(view)
		_draw_sand_warning(view)
		_draw_hotbar(s, view)
		_draw_aim(view)
		var below := _draw_tutorial(view)
		_draw_missions(below)
		_draw_minimap(view)
	else:
		_draw_mini_vitals(s)
	_draw_warning(s, view, mini)
	_draw_notes(view, mini)
	_draw_toasts(view)


# ── 불씨·생명·체온 ───────────────────────────────────

## 미니게임 중에는 왼쪽 위에 작은 줄로 불씨와 생명만 보여 준다(창이 가리지 않게).
func _draw_mini_vitals(s: SurvivalState) -> void:
	var r := Rect2(14, 14, 236, 40)
	UiKit.panel(self, r, Color(0.04, 0.06, 0.08, 0.66), Color(1.0, 0.62, 0.28, 0.22), 10)
	var ratio := clampf(shown_ember / s.ember_max(), 0.0, 1.0)
	UiKit.flame(self, r.position + Vector2(20, 22), 13.0, UiKit.EMBER_HOT, t)
	UiKit.bar(self, Rect2(r.position.x + 36, r.position.y + 10, 110, 9), ratio, UiKit.EMBER if ratio > 0.3 else Color(1.0, 0.35, 0.15))
	UiKit.bar(self, Rect2(r.position.x + 36, r.position.y + 23, 110, 7), s.life / 100.0, UiKit.LIFE)
	UiKit.text(self, "불씨 %d" % int(round(shown_ember)), r.position + Vector2(156, 25), 14, UiKit.EMBER_HOT)


func _draw_vitals(s: SurvivalState) -> void:
	var r := Rect2(14, 14, 262, 92)
	UiKit.panel(self, r, Color(0.04, 0.06, 0.08, 0.72), Color(1.0, 0.62, 0.28, 0.25), 12)
	var c := Vector2(58, 60)
	var ratio := clampf(shown_ember / s.ember_max(), 0.0, 1.0)
	var ring_col := UiKit.EMBER if ratio > 0.3 else (Color(1.0, 0.35, 0.15) if not s.ember_out() else Color(0.5, 0.15, 0.08))
	draw_arc(c, 34, 0, TAU, 40, Color(0.15, 0.15, 0.17, 0.9), 7.0, true)
	if ratio > 0.0:
		draw_arc(c, 34, -PI * 0.5, -PI * 0.5 + TAU * ratio, 40, ring_col, 7.0, true)
	if s.ember_out():
		var pulse := 0.5 + 0.5 * sin(t * 6.0)
		UiKit.flame(self, c, 18.0, Color(0.6, 0.15, 0.06).lerp(Color(1.0, 0.3, 0.1), pulse), t)
		UiKit.text_center(self, "%d" % s.ash_left(), c.x, c.y + 8, 18, UiKit.TEXT)
	else:
		UiKit.flame(self, c, 14.0 + 10.0 * ratio, UiKit.EMBER.lerp(UiKit.EMBER_HOT, ratio), t)
	UiKit.text(self, "불씨  %d" % int(round(shown_ember)), Vector2(104, 38), 18, UiKit.EMBER_HOT if not s.ember_out() else Color(1.0, 0.45, 0.3), UiKit.title_font())
	var rate := s.decay_rate()
	var label := "초당 -%.2f" % rate
	if s.near_fire:
		label = "불 곁에서 채워져요"
	elif s.rain > 0.2 and not s.sheltered:
		label = "비에 젖어 빨리 줄어요"
	elif s.sandstorm > 0.2 and not s.sheltered:
		label = "모래 바람에 깎여요"
	elif s.vehicle != "":
		label = "탈것이 불씨를 써요"
	UiKit.text(self, label, Vector2(104, 56), 12, UiKit.DIM)
	UiKit.heart(self, Vector2(112, 76), 12.0, UiKit.LIFE)
	UiKit.bar(self, Rect2(124, 71, 140, 8), s.life / 100.0, UiKit.LIFE)
	UiKit.thermo(self, Vector2(112, 95), 12.0, UiKit.COLD if s.warmth < 40.0 else UiKit.WARM)
	UiKit.bar(self, Rect2(124, 89, 140, 8), s.warmth / 100.0, UiKit.COLD if s.warmth < 40.0 else UiKit.WARM)


# ── 시간·날씨 ────────────────────────────────────────

func _draw_clock(s: SurvivalState, view: Vector2) -> void:
	var w := 210.0
	var r := Rect2(view.x - w - 14, 14, w, 62)
	UiKit.panel(self, r, Color(0.04, 0.06, 0.08, 0.72), Color(1.0, 0.62, 0.28, 0.2), 12)
	var night := s.is_night()
	var ic := r.position + Vector2(28, 31)
	if night:
		draw_circle(ic, 11, Color(0.85, 0.88, 1.0))
		draw_circle(ic + Vector2(5, -4), 10, Color(0.04, 0.06, 0.08, 1.0))
	else:
		draw_circle(ic, 9, Color(1.0, 0.85, 0.45))
		for k in 8:
			var a := float(k) / 8.0 * TAU + t * 0.2
			draw_line(ic + Vector2(cos(a), sin(a)) * 12, ic + Vector2(cos(a), sin(a)) * 16, Color(1.0, 0.85, 0.45), 2.0)
	UiKit.text(self, "%d일차 %s" % [s.day_number(), "밤" if night else "낮"], r.position + Vector2(50, 27), 17, UiKit.TEXT, UiKit.title_font())
	var left := s.seconds_to_switch()
	var sub := "%s까지 %d:%02d" % ["아침" if night else "밤", left / 60, left % 60]
	var wl: String = world.weather.label() if world.weather != null else ""
	if wl != "":
		sub += " · " + wl
	UiKit.text(self, sub, r.position + Vector2(50, 47), 12, UiKit.COLD if night else UiKit.DIM)
	if world.net != null and world.net.is_online():
		var lan: String = ("LAN 호스트 · 동료 %d명" % world.net.mate_count()) if world.net.is_host() else "LAN 참가 중 · 동료의 숲"
		if world.net.is_online_room():
			var code: String = world.net.room_code()
			if world.net.is_host():
				lan = ("온라인 방 %s · 동료 %d명" % [code, world.net.mate_count()]) if code != "" else "온라인 방 여는 중…"
			else:
				lan = "온라인 참가 중 · 동료의 숲"
		# 2.17: 서로 공격 켜짐/꺼짐(방장 설정)과 다시 시작한 뒤 남은 보호
		lan += " · 서로 공격 " + ("켜짐" if world.net.pvp else "꺼짐")
		UiKit.text(self, lan, Vector2(r.position.x + 8, r.end.y + 18), 12, UiKit.WARM)
		var guard: float = world.net.protect_left()
		if guard > 0.0 and world.net.pvp:
			UiKit.text(self, "보호 중 %d초 · 동료에게 맞지 않아요" % ceili(guard), Vector2(r.position.x + 8, r.end.y + 34), 12, UiKit.COLD)


# ── 나침반: 야영지, 봉화대, 가까운 모닥불, 고친 탈것 ──

func _draw_compass(view: Vector2) -> void:
	var w := 460.0
	var c := Vector2(view.x * 0.5, 28)
	var r := Rect2(c.x - w * 0.5, 10, w, 56)
	UiKit.panel(self, r, Color(0.025, 0.04, 0.055, 0.92), Color(0.8, 0.87, 0.92, 0.35), 10)
	var player: Node3D = world.player
	var yaw := player.rotation.y
	var heading := fposmod(-yaw, TAU)
	var dirs := {"북": 0.0, "동": PI * 0.5, "남": PI, "서": PI * 1.5}
	for k in dirs:
		var dx := wrapf(dirs[k] - heading, -PI, PI)
		if absf(dx) < PI * 0.5:
			var x := c.x + dx / (PI * 0.5) * w * 0.5
			UiKit.text_center(self, k, x, c.y - 2, 16, UiKit.WARM if k == "북" else UiKit.TEXT)
	for k in 24:
		var a := float(k) / 24.0 * TAU
		var dx2 := wrapf(a - heading, -PI, PI)
		if absf(dx2) < PI * 0.5 and k % 6 != 0:
			var x2 := c.x + dx2 / (PI * 0.5) * w * 0.5
			draw_line(Vector2(x2, c.y + 1), Vector2(x2, c.y + 5), Color(1, 1, 1, 0.55), 1.0, true)
	draw_line(Vector2(c.x, 10), Vector2(c.x, 16), UiKit.WARM, 2.0, true)
	var pos: Vector3 = player.global_position
	_marker(c, w, heading, pos, Vector3.ZERO, Color(1.0, 0.7, 0.35), "camp")
	for b in world.beacons.get_children():
		_marker(c, w, heading, pos, b.global_position, Color(1.0, 0.55, 0.2) if b.lit else Color(0.75, 0.8, 0.9), "beacon")
	for v in world.vehicles.get_children():
		if v.repaired:
			_marker(c, w, heading, pos, v.global_position, Color(0.6, 0.85, 0.7), "vehicle")
	# 2.17: 동료마다 제 색과 이름 첫 글자, 이름과 거리
	if world.net != null and world.net.is_online():
		for m in world.net.mate_marks():
			_marker(c, w, heading, pos, m.pos, Color(0.6, 0.6, 0.6) if m.dead else m.color, "mate", str(m.name))


	if world.weather.nearest_shelter.is_finite() and not world.weather.in_shelter:
		_marker(c, w, heading, pos, world.weather.nearest_shelter, Color("73f4dc"), "shelter")
	# 거리 글자: 가까운 것부터, 이미 쓴 글자와 겹치면 건너뛴다 (예전에는 "1940m"과 "2042m"가 포개졌다)
	# 동료가 먼저(겹치면 동료 표시를 남긴다), 그다음 가까운 것부터
	_compass_tags.sort_custom(func(p, q):
		if (p.kind == "mate") != (q.kind == "mate"):
			return p.kind == "mate"
		return p.dist < q.dist)
	var used: Array[float] = []
	var icons: Array[float] = []
	for tag in _compass_tags:
		var crowded := false
		for ix in icons:
			if absf(ix - tag.x) < 20.0:
				crowded = true
		if crowded:
			continue
		icons.append(tag.x)
		if tag.kind == "mate":
			_compass_mate(tag.x, c.y + 13, tag.col, str(tag.name))
		else:
			_compass_icon(tag.x, c.y + 14, tag.col, tag.kind)
		if not tag.label:
			continue
		var words := "%dm" % int(tag.dist)
		if tag.kind == "mate":
			words = "%s %dm" % [str(tag.name).substr(0, 5), int(tag.dist)]
		var half_w := maxf(31.0, UiKit.text_width(words, 13) * 0.5 + 4.0)
		var free := true
		for ux in used:
			if absf(ux - tag.x) < half_w + 31.0:
				free = false
				break
		if free:
			used.append(tag.x)
			UiKit.text_center(self, words, tag.x, c.y + 34, 13, tag.col)
	_compass_tags.clear()


func _draw_sand_warning(view: Vector2) -> void:
	var weather: Node = world.weather
	var site: Vector3 = weather.nearest_shelter
	if not site.is_finite():
		return
	var inside: bool = weather.in_shelter
	var notice := ""
	if weather.warning_seconds > 0:
		notice = "모래폭풍까지 %d초" % weather.warning_seconds
	elif weather.sand > 0.05:
		notice = "모래폭풍"
	elif not inside:
		return
	var protected: bool = world.state.sheltered
	if not notice.is_empty():
		notice += "   ·   "
	if inside:
		notice += "오두막 안은 안전해요" if weather.door_shut else "오두막 안 · 문을 닫으면 모래가 안 들어와요"
	elif protected:
		notice += "바람을 피하고 있어요"
	else:
		notice += "대피 오두막 %dm" % ceili(world.player_position().distance_to(site))
	var box := Rect2(view.x * 0.5 - 180, 68, 360, 31)
	var color := Color("73f4dc") if protected else UiKit.EMBER_HOT
	UiKit.panel(self, box, Color(0.045, 0.07, 0.08, 0.88), Color(color, 0.6), 9)
	UiKit.shelter(self, box.position + Vector2(19, 15))
	UiKit.text_center(self, notice, view.x * 0.5 + 10, box.position.y + 21, 14, color)


## 나침반의 동료: 제 색 동그라미에 이름 첫 글자
func _compass_mate(x: float, y: float, col: Color, who: String) -> void:
	draw_circle(Vector2(x, y), 9.5, Color(0.02, 0.03, 0.04, 0.95))
	draw_circle(Vector2(x, y), 8.0, col)
	UiKit.text_center(self, UiKit.initial(who), x, y + 4.5, 12, Color(0.05, 0.05, 0.06), UiKit.title_font())


func _marker(c: Vector2, w: float, heading: float, from: Vector3, to: Vector3, col: Color, kind: String, who: String = "") -> void:
	var d := Vector2(to.x - from.x, to.z - from.z)
	var dist := d.length()
	if dist < 3.0:
		return
	var a := fposmod(atan2(d.x, -d.y), TAU)
	var dx := wrapf(a - heading, -PI, PI)
	var clamped := clampf(dx, -PI * 0.5, PI * 0.5)
	var x := c.x + clamped / (PI * 0.5) * w * 0.5
	_compass_tags.append({"x": x, "dist": dist, "col": col, "kind": kind, "label": absf(dx) < PI * 0.5, "name": who})


func _compass_icon(x: float, y: float, col: Color, kind: String) -> void:
	match kind:
		"camp":
			UiKit.flame(self, Vector2(x, y), 9.0, col, t)
		"beacon":
			draw_colored_polygon(PackedVector2Array([Vector2(x, y - 9), Vector2(x + 6, y + 5), Vector2(x - 6, y + 5)]), col)
		"shelter":
			UiKit.shelter(self, Vector2(x, y))
		"mate":
			draw_circle(Vector2(x, y - 3), 4.0, col)
			draw_colored_polygon(PackedVector2Array([Vector2(x - 6, y + 7), Vector2(x + 6, y + 7), Vector2(x, y)]), col)
		_:
			draw_rect(Rect2(x - 5, y - 4, 10, 8), col)


# ── 도구 칸 ──────────────────────────────────────────

## 2.19: 도구 칸 자리. 미니맵과 겹치지 않게 오른쪽 끝을 미니맵 앞에서 멈추고, 그래도 넘치면 칸을 줄인다(글자 125%·도구 많을 때).
static func hotbar_layout(view: Vector2, n: int, minimap: bool) -> Dictionary:
	var slot := 50.0
	var gap := 6.0
	var w := n * slot + (n - 1) * gap
	var left_limit := 16.0
	var right_limit := view.x - 16.0
	if minimap:
		right_limit = view.x - MINI_SIZE - 18.0 - 12.0
	var avail := maxf(120.0, right_limit - left_limit)
	if w > avail:
		var k := avail / w
		slot *= k
		gap *= k
		w = avail
	var x0 := (view.x - w) * 0.5
	if x0 + w > right_limit:
		x0 = maxf(left_limit, right_limit - w)
	return {"slot": slot, "gap": gap, "w": w, "x0": x0, "left": left_limit, "right": right_limit}


func _draw_hotbar(s: SurvivalState, view: Vector2) -> void:
	var player: Node = world.player
	if player.vehicle != null:
		return
	# 2.18: 칸은 고정이 아니다. 맨손 다음에 가진 도구가 얻은 차례대로 온다(휠로 돌려 꺼낸다).
	var bar: Array = s.hotbar
	var n: int = bar.size()
	var lay := hotbar_layout(view, n, Settings.show_minimap)
	var slot: float = lay.slot
	var gap: float = lay.gap
	var w: float = lay.w
	var x0: float = lay.x0
	var left_limit: float = lay.left
	var right_limit: float = lay.right
	var y := view.y - slot - 16
	for i in n:
		var id: String = str(bar[i])
		var sel: bool = player.held == id
		var r := Rect2(x0 + i * (slot + gap), y, slot, slot)
		var fill := Color(0.06, 0.08, 0.1, 0.8 if sel else 0.55)
		var edge := UiKit.EMBER if sel else Color(1, 1, 1, 0.12)
		if _broke_flash > 0.0 and id == "hand":
			edge = Color(1.0, 0.35, 0.25, _broke_flash)
		UiKit.panel(self, r, fill, edge, 9)
		UiKit.icon(self, id, r.get_center() + Vector2(0, -2), slot * 0.56)
		if i < Hotbar.KEYS:
			UiKit.text(self, str(i + 1), r.position + Vector2(5, 14), 11, UiKit.DIM)
		var sub := ""
		match id:
			"spear":
				sub = str(s.count("spear")) if s.count("spear") > 0 else ""
			"torch":
				if s.torch_time > 0.0:
					sub = "%d초" % int(s.torch_time)
				elif s.count("torch") > 0:
					sub = str(s.count("torch"))
			"gun":
				if s.has_tool("gun"):
					sub = "장전" if world.interact.gun_loaded else ("장전 중" if world.interact.reload_left > 0.0 else "%d발" % mini(s.count("powder"), s.count("bullet")))
		if sub != "":
			UiKit.text(self, sub, r.position + Vector2(slot - UiKit.text_width(sub, 11) - 5, slot - 5), 11, UiKit.WARM)
		# 2.18 내구도 막대(닳은 것만)
		var left := Durability.ratio(s, id)
		if Durability.tracked(id) and left < 0.999:
			var br := Rect2(r.position.x + 6, r.end.y - 5, slot - 12, 3)
			draw_rect(br, Color(0, 0, 0, 0.55))
			var col := Color(0.45, 0.85, 0.4) if left > 0.5 else (Color(0.95, 0.75, 0.3) if left > Durability.WARN else Color(1.0, 0.35, 0.25))
			draw_rect(Rect2(br.position, Vector2(br.size.x * left, br.size.y)), col)
	var label: String = Hotbar.label(player.held)
	if player.held == "hand":
		label = "맨손 · 가진 도구를 알아서 꺼내 써요"
	elif player.held in Hotbar.PASSIVE:
		label += " · 맨손처럼 알아서 꺼내 써요"
	elif player.held == "torch":
		# 2.19: 휠로 꺼낸 꺼진 횃불은 좌클릭으로 붙인다
		label += Controls.fmt(" · {attack} 불 붙이기" if s.torch_time <= 0.0 else " · {aim} 바닥에 꽂기")
	if Durability.tracked(player.held):
		label += " · 내구도 %d%%" % int(round(Durability.ratio(s, player.held) * 100.0))
	if n > 1:
		label += Controls.fmt(" · 휠로 바꾸기")
	# 손에 든 총·풀숲 위에서도 읽히게 어두운 띠를 깐다
	var lw := UiKit.text_width(label, 13)
	var cx := clampf(x0 + w * 0.5, left_limit + lw * 0.5 + 8.0, maxf(left_limit + lw * 0.5 + 8.0, right_limit - lw * 0.5 - 8.0))
	UiKit.panel(self, Rect2(cx - lw * 0.5 - 8, y - 25, lw + 16, 22), Color(0.03, 0.04, 0.05, 0.55), Color(0, 0, 0, 0), 8)
	UiKit.text_center(self, label, cx, y - 8, 13, UiKit.TEXT)


## 2.18: 도구가 부서지면 잠깐 맨손 칸을 붉게 비춘다
var _broke_flash := 0.0


func flash_tool(_id: String) -> void:
	_broke_flash = 1.0


# ── 조준 ─────────────────────────────────────────────

func _draw_aim(view: Vector2) -> void:
	var c := view * 0.5
	var info: Dictionary = world.interact.hint() if world.interact != null else {}
	var player: Node = world.player
	if player.vehicle == null:
		var col := Color(1, 1, 1, 0.85) if not info.is_empty() else Color(1, 1, 1, 0.45)
		if player.held == "gun" and player.hands.aiming:
			draw_arc(c, 10, 0, TAU, 24, Color(1, 1, 1, 0.7), 1.5, true)
			draw_circle(c, 1.5, Color(1, 0.4, 0.3))
		else:
			draw_circle(c, 2.5 if not info.is_empty() else 2.0, col)
		if player.hands.winding:
			draw_arc(c, 16, -PI * 0.5, -PI * 0.5 + TAU * player.hands.windup, 24, UiKit.WARM, 2.5, true)
	if info.is_empty():
		return
	var title: String = info.get("title", "")
	var lines: Array = info.get("lines", []) if Settings.show_hints or player.vehicle != null else []
	var y := c.y + 34
	if player.vehicle != null:
		y = view.y - 110
	# 역광과 밝은 사막에서도 채집 안내를 읽을 수 있게 한다.
	if world.interact.aim.get("type") == "scatter" and player.vehicle == null:
		var width := UiKit.text_width(title, 17)
		for line in lines:
			width = maxf(width, UiKit.text_width(Controls.fmt(str(line)), 13))
		var box := Rect2(c.x - width * 0.5 - 14, y - 22, width + 28, 32 + lines.size() * 21)
		UiKit.panel(self, box, Color(0.04, 0.06, 0.08, 0.68), Color(1, 1, 1, 0.12), 9)
	UiKit.text_center(self, title, c.x, y, 17, UiKit.TEXT)
	for i in lines.size():
		UiKit.text_center(self, Controls.fmt(str(lines[i])), c.x, y + 22 + i * 19, 13, UiKit.WARM if i == 0 else UiKit.DIM)


# ── 안내·경고·알림 ───────────────────────────────────

## 첫날 안내. 그린 상자 아래쪽 y를 돌려준다 (임무 상자가 그 밑에 붙는다).
func _draw_tutorial(_view: Vector2) -> float:
	if not Settings.show_tutorial:
		return 116.0
	var text: String = Controls.fmt(world.tutorial.text())
	if text == "":
		return 116.0
	var w := minf(UiKit.text_width(text, 14) + 36.0, 380.0)
	var r := Rect2(14, 116, w, 52)
	UiKit.panel(self, r, Color(0.04, 0.06, 0.08, 0.6), Color(0.55, 0.9, 0.62, 0.35), 10)
	UiKit.text(self, "할 일", r.position + Vector2(14, 20), 12, UiKit.GOOD)
	UiKit.text(self, text, r.position + Vector2(14, 40), 14, UiKit.TEXT)
	return r.end.y + 8.0


# ── 임무 (2.13) ──────────────────────────────────────

func _draw_missions(y: float) -> void:
	if not Settings.show_tutorial:
		return
	var s: SurvivalState = world.state
	var list := Missions.active(s, 2)
	if list.is_empty():
		return
	var lines: Array[String] = []
	var w := UiKit.text_width("임무", 12) + 120.0
	for m in list:
		var l := Controls.fmt(Missions.line(s, m))
		lines.append(l)
		w = maxf(w, UiKit.text_width(l, 13) + 36.0)
	w = minf(w, 380.0)
	var r := Rect2(14, y, w, 30 + lines.size() * 19)
	UiKit.panel(self, r, Color(0.04, 0.06, 0.08, 0.55), Color(1.0, 0.8, 0.42, 0.3), 10)
	UiKit.text(self, Controls.fmt("임무  %d/%d  ·  전체 보기 ({missions})") % [Missions.done_count(s), Missions.LIST.size()], r.position + Vector2(14, 19), 12, UiKit.WARM)
	for i in lines.size():
		UiKit.text(self, lines[i], r.position + Vector2(14, 38 + i * 19), 13, UiKit.TEXT)


# ── 미니맵 (2.13): 오른쪽 아래, 북쪽이 위, 내 위치와 방향 ─────

const MINI_SIZE := 224.0
const MINI_RANGE := 110.0   # 가운데에서 가장자리까지(m)


func _draw_minimap(view: Vector2) -> void:
	if not Settings.show_minimap or not world.built:
		return
	var r := Rect2(view.x - MINI_SIZE - 18.0, view.y - MINI_SIZE - 18.0, MINI_SIZE, MINI_SIZE)
	UiKit.panel(self, r.grow(5), Color(0.025, 0.04, 0.055, 0.96), Color(1.0, 0.62, 0.28, 0.5), 10)
	var me: Vector3 = world.player_position()
	var half := MINI_RANGE
	# 지도 끝에서는 창을 멈추고 내 표시가 가장자리로 간다
	var cx := clampf(me.x, -TerrainField.HALF + half, TerrainField.HALF - half)
	var cz := clampf(me.z, -TerrainField.HALF + half, TerrainField.HALF - half)
	var origin := Vector2(cx - half, cz - half)
	var tex: Texture2D = world.map_image()
	var ts := tex.get_size()
	var k := ts.x / TerrainField.SIZE
	draw_texture_rect_region(tex, r, Rect2((origin + Vector2(TerrainField.HALF, TerrainField.HALF)) * k, Vector2(half * 2.0, half * 2.0) * k))
	var fog: Texture2D = world.fog_texture()
	var kf := float(World.FOG_SIZE) / TerrainField.SIZE
	draw_texture_rect_region(fog, r, Rect2((origin + Vector2(TerrainField.HALF, TerrainField.HALF)) * kf, Vector2(half * 2.0, half * 2.0) * kf))
	var to_mini := func(p: Vector3) -> Vector2:
		return r.position + (Vector2(p.x, p.z) - origin) / (half * 2.0) * MINI_SIZE
	var inner := r.grow(-6)
	# 대피 오두막, 내 집, 야영지, 모닥불
	for site: Vector3 in world.plan.shelters:
		var sp: Vector2 = to_mini.call(site)
		if inner.has_point(sp):
			draw_circle(sp, 8.0, Color(0.02, 0.04, 0.05, 0.9))
			UiKit.shelter(self, sp, 0.56)
	for h in world.builds.houses():
		var hp: Vector2 = to_mini.call(h.global_position)
		if inner.has_point(hp):
			draw_circle(hp, 8.0, Color(0.02, 0.04, 0.05, 0.9))
			UiKit.house(self, hp, 0.56, h.stage >= Cabin.STAGES)
	var camp: Vector2 = to_mini.call(Vector3.ZERO)
	if inner.has_point(camp):
		UiKit.flame(self, camp, 7.0, UiKit.EMBER, t)
	for f in world.fires.get_children():
		var fp: Vector2 = to_mini.call(f.global_position)
		if f.lit() and inner.has_point(fp):
			draw_circle(fp, 2.5, UiKit.EMBER_HOT)
	for v in world.vehicles.get_children():
		var vp: Vector2 = to_mini.call(v.global_position)
		if inner.has_point(vp):
			draw_rect(Rect2(vp - Vector2(4, 3), Vector2(8, 6)), Color(0.6, 0.85, 0.7) if v.repaired else Color(0.62, 0.62, 0.62))
	# 봉화대는 창 밖이면 가장자리에 붙여 방향을 알려 준다
	for b in world.beacons.get_children():
		var bp: Vector2 = to_mini.call(b.global_position)
		var col := UiKit.EMBER if b.lit else Color(0.85, 0.9, 1.0)
		var edge := not inner.has_point(bp)
		bp = bp.clamp(inner.position, inner.end)
		var sz := 5.0 if edge else 7.0
		draw_colored_polygon(PackedVector2Array([bp + Vector2(0, -sz), bp + Vector2(sz * 0.8, sz * 0.6), bp + Vector2(-sz * 0.8, sz * 0.6)]), Color(col, 0.75 if edge else 1.0))
	# 2.17 동료: 제 색 화살표(바라보는 쪽)와 이름 첫 글자. 창 밖이면 가장자리에 붙은 작은 화살표로 방향을 알려 준다.
	var online: bool = world.net != null and world.net.is_online()
	if online:
		var edge_box := inner.grow(-6)
		for m in world.net.mate_marks():
			var mp: Vector2 = to_mini.call(m.pos)
			if inner.has_point(mp):
				UiKit.player_mark(self, mp, m.yaw, m.color, UiKit.initial(str(m.name)), 7.5, m.dead)
			else:
				var ctr := r.get_center()
				var dir := (mp - ctr).normalized()
				var ep := _edge_point(ctr, dir, edge_box)
				var col: Color = Color(0.6, 0.6, 0.6) if m.dead else m.color
				var side := Vector2(-dir.y, dir.x)
				draw_colored_polygon(PackedVector2Array([ep + dir * 9.0, ep - dir * 3.0 + side * 7.0, ep - dir * 3.0 - side * 7.0]), Color(0.02, 0.03, 0.04, 0.95))
				draw_colored_polygon(PackedVector2Array([ep + dir * 7.0, ep - dir * 1.5 + side * 5.0, ep - dir * 1.5 - side * 5.0]), col)
				var lp := ep - dir * 12.0
				draw_circle(lp, 7.5, Color(0.02, 0.03, 0.04, 0.95))
				draw_circle(lp, 6.0, col)
				UiKit.text_center(self, UiKit.initial(str(m.name)), lp.x, lp.y + 3.8, 10, Color(0.05, 0.05, 0.06), UiKit.title_font())
	# 나: 바라보는 쪽을 가리키는 큰 흰 화살표(함께할 때는 내 색 테두리)
	var pp: Vector2 = (to_mini.call(me) as Vector2).clamp(inner.position, inner.end)
	var yaw: float = world.player.rotation.y
	var my_col: Color = world.net.color_of(world.net.my_id()) if online else Color(0.2, 0.2, 0.22)
	UiKit.player_mark(self, pp, yaw, my_col, "", 10.0, false, true)
	# 북쪽 표시와 전체 지도 키
	UiKit.panel(self, Rect2(r.position.x + MINI_SIZE * 0.5 - 14, r.position.y + 3, 28, 24), Color(0.02, 0.04, 0.05, 0.92), Color.TRANSPARENT, 4)
	UiKit.text_center(self, "북", r.position.x + MINI_SIZE * 0.5, r.position.y + 21, 14, UiKit.TEXT)
	# 지형과 겹쳐도 읽히는 실제 거리 눈금
	var scale_box := Rect2(r.position + Vector2(6, MINI_SIZE - 34), Vector2(67, 28))
	UiKit.panel(self, scale_box, Color(0.02, 0.04, 0.05, 0.9), Color.TRANSPARENT, 4)
	var a := scale_box.position + Vector2(8, 21)
	var b := a + Vector2(50.0 / (MINI_RANGE * 2.0) * MINI_SIZE, 0)
	draw_line(a, b, UiKit.TEXT, 2.0, true)
	for end in [a, b]:
		draw_line(end - Vector2(0, 3), end + Vector2(0, 3), UiKit.TEXT, 1.0, true)
	UiKit.text(self, "50 m", scale_box.position + Vector2(8, 14), 12, UiKit.TEXT)
	var hint := Controls.fmt("전체 지도 {map}")
	UiKit.text(self, hint, Vector2(r.end.x - UiKit.text_width(hint, 13) - 4, r.position.y - 10), 13, UiKit.TEXT)


## 가운데 c에서 dir 쪽으로 갈 때 box 가장자리에 닿는 점
func _edge_point(c: Vector2, dir: Vector2, box: Rect2) -> Vector2:
	var tx := INF
	var ty := INF
	if absf(dir.x) > 0.0001:
		tx = ((box.end.x if dir.x > 0.0 else box.position.x) - c.x) / dir.x
	if absf(dir.y) > 0.0001:
		ty = ((box.end.y if dir.y > 0.0 else box.position.y) - c.y) / dir.y
	return c + dir * minf(tx, ty)


func _draw_warning(s: SurvivalState, view: Vector2, mini: bool) -> void:
	var msg := ""
	var col := UiKit.TEXT
	if s.ember_out():
		msg = "잿불! %d초 안에 연료를 넣으세요 (%s)" % [s.ash_left(), Controls.key_label("feed")]
		col = Color(1.0, 0.5, 0.35)
	elif s.ember < 20.0:
		msg = "불씨가 약해요. 연료를 넣으세요 (%s)" % Controls.key_label("feed")
		col = UiKit.EMBER
	elif s.warmth < 25.0:
		msg = "몸이 얼고 있어요. 불 곁으로 가세요"
		col = UiKit.COLD
	elif s.drenched:
		msg = "물속에서는 불씨가 빨리 젖어요"
		col = UiKit.COLD
	if msg == "":
		return
	var y := 66.0 if not mini else 24.0
	if not mini and world.weather.nearest_shelter.is_finite():
		y += 40.0
	var pulse := 0.7 + 0.3 * sin(t * 5.0)
	UiKit.text_center(self, msg, view.x * 0.5, y + 14, 16, Color(col, pulse))


func _draw_notes(view: Vector2, mini: bool) -> void:
	var y := view.y - 150.0 if not mini else 160.0
	var shown := 0
	for i in range(notes.size() - 1, -1, -1):
		var n: Dictionary = notes[i]
		var left: float = n.until - t
		if left <= 0.0:
			continue
		var a := clampf(left, 0.0, 1.0)
		var text: String = n.text
		var w := UiKit.text_width(text, 14) + 28.0
		var r := Rect2(14, y - shown * 34, w, 28)
		UiKit.panel(self, r, Color(0.04, 0.06, 0.08, 0.6 * a), Color(1, 1, 1, 0.06 * a), 8)
		UiKit.text(self, text, r.position + Vector2(14, 19), 14, Color(UiKit.TEXT, a))
		shown += 1
		if shown >= 3:
			break


func _draw_toasts(view: Vector2) -> void:
	var y := view.y * 0.5 - 40
	var shown := 0
	for i in range(toasts.size() - 1, -1, -1):
		var tt: Dictionary = toasts[i]
		var age: float = t - float(tt.born)
		if age > 2.6:
			continue
		var a := clampf(2.6 - age, 0.0, 1.0)
		var slide := clampf(age * 6.0, 0.0, 1.0)
		var x := view.x - 190 + (1.0 - slide) * 40
		var r := Rect2(x, y + shown * 38, 176, 32)
		UiKit.panel(self, r, Color(0.04, 0.06, 0.08, 0.7 * a), Color(1.0, 0.62, 0.28, 0.3 * a), 8)
		UiKit.icon(self, tt.id, r.position + Vector2(18, 16), 20)
		UiKit.text(self, "+%d %s" % [int(tt.n), Items.label(tt.id)], r.position + Vector2(36, 21), 14, Color(UiKit.WARM, a))
		shown += 1
		if shown >= 4:
			break
