extends Control
## 숲을 만드는 동안 보이는 화면.
## 2.18: 등불 속 불씨가 일렁이며 타오르고 불티가 날린다. 숲을 만드는 단계마다 한 번씩 그려지므로(world._build_world가
## 단계 사이에 한 프레임씩 쉰다) 불꽃이 움직이고, 다 만들면 fade_out으로 천천히 걷히며 게임 화면이 드러난다.

var t := 0.0
var progress := 0.0
var step := ""
var _shown := 0.0
var _fading := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	# 숲을 만드는 동안 월드의 처리를 멈춰 두어도 이 화면은 움직인다
	process_mode = Node.PROCESS_MODE_ALWAYS
	visibility_changed.connect(func() -> void:
		if visible and not _fading:
			modulate.a = 1.0)


## 숲 만들기의 한 단계(0~1과 지금 하는 일)
func set_step(p: float, text: String) -> void:
	progress = clampf(p, 0.0, 1.0)
	step = text
	queue_redraw()


## 다 만들었으면 seconds 동안 검은 화면과 불씨가 함께 옅어지며 걷힌다.
func fade_out(seconds: float = 0.9) -> void:
	if not visible:
		return
	_fading = true
	progress = 1.0
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(self, "modulate:a", 0.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func() -> void:
		visible = false
		modulate.a = 1.0
		_fading = false
		progress = 0.0
		step = "")


func _process(delta: float) -> void:
	t += delta
	_shown = move_toward(_shown, progress, delta * 1.5)
	if visible:
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.04, 0.05))
	var c := size * 0.5 + Vector2(0, -30)
	_draw_ember(c, t)
	UiKit.text_center(self, "숲을 만드는 중…", c.x, c.y + 104, 26, UiKit.TEXT, UiKit.title_font())
	UiKit.text_center(self, step if step != "" else "호수와 사막, 바위 언덕이 자리를 잡고 있어요", c.x, c.y + 138, 16, UiKit.DIM)
	# 진행 막대
	var w := 320.0
	var bar := Rect2(c.x - w * 0.5, c.y + 160, w, 6)
	draw_rect(bar, Color(1, 1, 1, 0.08))
	draw_rect(Rect2(bar.position, Vector2(w * _shown, 6)), Color(UiKit.EMBER, 0.85))


## 타오르는 불씨: 번지는 빛, 숯불 바닥, 겹친 불꽃 셋(서로 다른 빠르기로 일렁임), 위로 날리는 불티
func _draw_ember(c: Vector2, time: float) -> void:
	var pulse := 0.5 + 0.5 * sin(time * 2.3) * 0.6 + 0.2 * sin(time * 5.1)
	for k in 6:
		var r := 150.0 - k * 22.0
		draw_circle(c + Vector2(0, -6), r, Color(1.0, 0.45 + k * 0.03, 0.12, (0.025 + k * 0.012) * (0.8 + 0.4 * pulse)))
	# 숯불 바닥
	for i in 7:
		var x := (float(i) - 3.0) * 13.0
		var glow := 0.55 + 0.45 * sin(time * 3.0 + i * 1.7)
		draw_circle(c + Vector2(x, 38 - absf(x) * 0.12), 9.0 - absf(float(i) - 3.0) * 0.8, Color(0.55 + 0.4 * glow, 0.16 + 0.2 * glow, 0.05, 0.95))
	# 불꽃(바깥 → 안)
	var lick := 1.0 + 0.08 * sin(time * 9.0) + 0.05 * sin(time * 13.7)
	_flame(c + Vector2(0, 40), 92.0 * lick, Color(0.95, 0.32, 0.08, 0.9), time * 1.0, 0.16)
	_flame(c + Vector2(-2, 40), 70.0 * (1.0 + 0.1 * sin(time * 11.0 + 1.0)), Color(1.0, 0.55, 0.14, 0.95), time * 1.3 + 2.0, 0.12)
	_flame(c + Vector2(2, 40), 44.0 * (1.0 + 0.12 * sin(time * 15.0 + 2.0)), Color(1.0, 0.86, 0.45, 1.0), time * 1.7 + 4.0, 0.09)
	# 불티
	for i in 14:
		var seed := float(i) * 12.9898
		var life := fmod(time * (0.35 + fmod(seed, 0.3)) + fmod(seed * 0.37, 1.0), 1.0)
		var x := sin(seed) * 26.0 + sin(time * 2.0 + seed) * 10.0 * life
		var y := 20.0 - life * 170.0
		var a := (1.0 - life) * (0.5 + 0.5 * sin(time * 20.0 + seed))
		draw_circle(c + Vector2(x, y), 2.2 * (1.0 - life) + 0.6, Color(1.0, 0.7 + 0.3 * (1.0 - life), 0.3, a))


## 끝이 일렁이는 불꽃 하나. base는 불꽃 밑, h는 높이.
func _flame(base: Vector2, h: float, col: Color, time: float, sway: float) -> void:
	var pts := PackedVector2Array()
	var n := 28
	for i in n:
		var a := float(i) / float(n) * TAU
		# 아래는 둥글고 위는 뾰족한 물방울 꼴
		var up := -cos(a)
		var r := 0.5 + 0.5 * pow(absf(sin(a * 0.5)), 1.5)
		var p := Vector2(sin(a) * 0.36 * r, -(up * 0.5 + 0.5) * r)
		var k := clampf(-p.y, 0.0, 1.0)
		p.x += (sin(time * 6.0 + k * 3.0) * sway + sin(time * 3.7) * sway * 0.6) * k * k
		pts.append(base + p * h * Vector2(1.0, 1.25))
	draw_colored_polygon(pts, col)
