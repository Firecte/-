extends Control
## 화면 표시. 불씨 게이지가 가장 크고 가운데에 가깝다. 게임의 중심이 불씨이기 때문이다.

var world: Node
var notes: Array = []
var font: Font

const EMBER := Color(1.0, 0.58, 0.2)
const LIFE := Color(0.93, 0.42, 0.42)
const WARM := Color(0.98, 0.82, 0.45)
const PANEL := Color(0.04, 0.09, 0.12, 0.78)
const TEXT := Color(1.0, 0.98, 0.91)
const COLD := Color(0.62, 0.86, 1.0)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = ThemeDB.fallback_font


func push_note(text: String, now: float) -> void:
	notes.append([text, now + 4.0])
	if notes.size() > 4:
		notes.pop_front()


func _process(_delta: float) -> void:
	queue_redraw()


func _text(s: String, pos: Vector2, size: int, col: Color) -> void:
	draw_string(font, pos + Vector2(1, 2), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0, 0, 0, 0.7))
	draw_string(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func _bar(pos: Vector2, w: float, h: float, v: float, col: Color) -> void:
	draw_rect(Rect2(pos - Vector2(2, 2), Vector2(w + 4, h + 4)), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(pos, Vector2(w, h)), Color(0.2, 0.2, 0.22))
	draw_rect(Rect2(pos, Vector2(w * clampf(v, 0.0, 1.0), h)), col)


func _draw() -> void:
	if world == null:
		return
	var s: SurvivalState = world.state
	var view := size
	var now := Time.get_ticks_msec() / 1000.0

	if not world.playing and not s.dead:
		_intro(view)
		return

	# 불씨: 화면 아래 가운데. 꺼지면 잿불 카운트다운으로 바뀐다.
	var bw := 420.0
	var bx := (view.x - bw) * 0.5
	var by := view.y - 92.0
	draw_rect(Rect2(bx - 16, by - 40, bw + 32, 78), PANEL)
	if s.ember_out():
		var pulse := 0.5 + 0.5 * sin(now * 8.0)
		_text("잿불  ·  %d초 안에 Q로 되살리세요" % int(ceil(s.ash_timer)), Vector2(bx, by - 12), 22, LIFE.lerp(TEXT, pulse))
		_bar(Vector2(bx, by), bw, 14, s.ash_timer / SurvivalState.ASH_GRACE, Color(0.55, 0.15, 0.08))
	else:
		var low := s.ember < 25.0
		_text("불씨  %d" % int(ceil(s.ember)) + ("   ·   약해지고 있어요" if low else ""), Vector2(bx, by - 12), 22, LIFE if low else EMBER)
		_bar(Vector2(bx, by), bw, 14, s.ember / SurvivalState.EMBER_MAX, EMBER)
	_text("Q 연료 넣기   F 모닥불 피우기   E 먹기·굽기", Vector2(bx, by + 34), 15, TEXT)

	# 생명과 체온: 왼쪽 위.
	draw_rect(Rect2(16, 16, 250, 92), PANEL)
	_text("생명  %d" % int(ceil(s.life)), Vector2(28, 42), 17, TEXT)
	_bar(Vector2(120, 31), 132, 10, s.life / 100.0, LIFE)
	_text("체온  %d" % int(s.warmth), Vector2(28, 70), 17, TEXT)
	_bar(Vector2(120, 59), 132, 10, s.warmth / 100.0, WARM if s.warmth > 30 else COLD)
	_text("모닥불 곁" if s.near_fire else ("서리귀의 냉기!" if s.frost_pressure > 0 else ""), Vector2(28, 98), 15,
		WARM if s.near_fire else COLD)

	# 시간과 소지품: 오른쪽 위.
	var rx := view.x - 300
	draw_rect(Rect2(rx, 16, 284, 150), PANEL)
	var phase := "밤  ·  아침까지" if s.is_night() else "낮  ·  밤까지"
	var left := s.seconds_to_switch()
	_text("%d일차   %s %02d:%02d" % [s.day_number(), phase, left / 60, left % 60], Vector2(rx + 14, 42), 17,
		COLD if s.is_night() else WARM)
	var inv: Dictionary = s.inventory
	_text("나뭇가지 %d    송진 %d    기름 %d" % [inv["branch"], inv["resin"], inv["tallow"]], Vector2(rx + 14, 74), 16, TEXT)
	_text("생고기 %d    구운 고기 %d" % [inv["meat"], inv["cooked"]], Vector2(rx + 14, 100), 16, TEXT)
	_text("타오르는 모닥불 %d" % world.lit_fire_positions().size(), Vector2(rx + 14, 126), 15, EMBER)
	_text("Esc 마우스 풀기", Vector2(rx + 14, 152), 13, TEXT)

	# 조준점과 대상.
	var c := view * 0.5
	draw_rect(Rect2(c.x - 9, c.y - 1, 18, 2), TEXT)
	draw_rect(Rect2(c.x - 1, c.y - 9, 2, 18), TEXT)
	var aim: String = world.aim_text()
	if aim != "":
		_text(aim, c + Vector2(18, 30), 16, WARM)

	# 알림.
	var y := view.y - 150.0
	for i in range(notes.size() - 1, -1, -1):
		if notes[i][1] < now:
			continue
		_text(notes[i][0], Vector2(bx, y), 17, WARM)
		y -= 24

	if s.dead:
		draw_rect(Rect2(Vector2.ZERO, view), Color(0.03, 0.05, 0.08, 0.82))
		_text("불씨가 꺼졌습니다", Vector2(c.x - 170, c.y - 40), 42, LIFE)
		_text(s.death_reason, Vector2(c.x - 170, c.y + 4), 20, TEXT)
		_text("소지품을 모두 잃었습니다.  Enter  새 불씨로 다시 시작", Vector2(c.x - 170, c.y + 44), 18, WARM)


func _intro(view: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, view), Color(0.03, 0.06, 0.08, 0.72))
	var x := 90.0
	_text("E M B E R   G R O V E   2 . 0", Vector2(x, 130), 18, EMBER)
	_text("불씨의 숲", Vector2(x, 200), 64, TEXT)
	var lines := [
		"당신은 숲의 마지막 불씨를 등불에 담아 지니고 있습니다.",
		"불씨는 시간이 지나면 약해지고, 밤과 달리기에는 더 빨리 줄어듭니다.",
		"나뭇가지와 송진, 사냥으로 얻은 짐승 기름을 넣어 불씨를 지키세요.",
		"불씨를 나눠 모닥불을 피우면 그 곁에서 불씨가 다시 자랍니다. 모닥불도 연료가 필요합니다.",
		"불씨가 약하면 빛이 좁아지고, 어둠 속 서리귀가 다가옵니다.",
		"불씨가 꺼지면 45초 안에 되살려야 합니다. 그렇지 못하면 죽습니다.",
	]
	var y := 270.0
	for l in lines:
		_text(l, Vector2(x, y), 19, TEXT)
		y += 32
	_text("WASD 이동   Shift 달리기   Space 점프   좌클릭 가지 꺾기·사냥·모닥불 돌보기", Vector2(x, y + 26), 17, WARM)
	_text("Q 불씨에 연료   F 모닥불 피우기   E 굽기·먹기   Esc 마우스 풀기", Vector2(x, y + 54), 17, WARM)
	_text("클릭하거나 Enter를 눌러 숲으로 들어가기", Vector2(x, y + 110), 24, EMBER)
