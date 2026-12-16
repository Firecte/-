extends Control
## 숲을 만드는 동안 보이는 화면.

var t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _process(delta: float) -> void:
	t += delta
	if visible:
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.04, 0.05))
	var c := size * 0.5
	UiKit.flame(self, c + Vector2(0, -40), 34.0, UiKit.EMBER, t)
	UiKit.text_center(self, "숲을 만드는 중…", c.x, c.y + 40, 26, UiKit.TEXT, UiKit.title_font())
	UiKit.text_center(self, "호수와 사막, 바위 언덕이 자리를 잡고 있어요", c.x, c.y + 74, 16, UiKit.DIM)
