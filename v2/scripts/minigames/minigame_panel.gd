class_name MinigamePanel
extends Control
## 미니게임 화면의 공통 틀. 제목과 도움말, 결과 카드를 그리고 입력을 나눠 준다.
## 각 미니게임은 begin(), step(), draw_game()을 채운다.

var world: Node
var target: Node
var kind := ""
var title := ""
var help := ""
var compact := false
var finished := false
var result := {}
var result_text := ""
var result_good := false
var end_timer := 0.0
var t := 0.0
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	rng.randomize()


func begin() -> void:
	pass


func step(_delta: float) -> void:
	pass


func draw_game(_r: Rect2) -> void:
	pass


func on_press() -> void:
	pass


func on_click(_pos: Vector2) -> void:
	pass


func finish_cleanup() -> void:
	pass


func holding() -> bool:
	return Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_physical_key_pressed(KEY_SPACE)


func cancel() -> void:
	if finished:
		return
	finish({}, "그만두었습니다", false)


func finish(rewards: Dictionary, text: String, good: bool) -> void:
	if finished:
		return
	finished = true
	result = rewards
	result_text = text
	result_good = good
	end_timer = 2.0
	if not good and world != null:
		world.sound.play("fail", -8.0)


func _process(delta: float) -> void:
	t += delta
	if finished:
		end_timer -= delta
		if end_timer <= 0.0:
			world.close_minigame(result)
			return
	else:
		step(delta)
	queue_redraw()


func _input(event: InputEvent) -> void:
	if finished:
		if (event is InputEventMouseButton or event is InputEventKey) and event.pressed and end_timer < 1.6:
			end_timer = 0.0
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		on_press()
		on_click(event.position)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE:
		on_press()
		get_viewport().set_input_as_handled()


## 창은 화면 아래에 붙인다. 위쪽에는 카메라가 바라보는 실제 대상(물가, 나무, 불, 균열)이 보인다.
func panel_rect() -> Rect2:
	if compact:
		var w := minf(600.0, size.x - 40.0)
		return Rect2((size.x - w) * 0.5, size.y - 216.0, w, 198.0)
	var w2 := minf(880.0, size.x - 40.0)
	var h := minf(430.0, size.y - 200.0)
	return Rect2((size.x - w2) * 0.5, size.y - h - 18.0, w2, h)


## 카메라가 대상을 화면 위쪽에 두도록 아래로 숙이는 각도
func focus_lift() -> float:
	return 0.17 if compact else 0.4


func _draw() -> void:
	var r := panel_rect()
	UiKit.panel(self, r, Color(0.04, 0.07, 0.09, 0.8), Color(1.0, 0.62, 0.28, 0.45), 18)
	UiKit.text(self, title, r.position + Vector2(24, 40), 28, UiKit.TEXT, UiKit.title_font())
	UiKit.text(self, touch_help(help) if TouchMode.active else help, r.position + Vector2(24, 68), 15, UiKit.DIM)
	if not TouchMode.active:  # 터치에서는 화면 오른쪽 위의 [그만두기] 버튼을 쓴다
		UiKit.text(self, Controls.key_label("pause") + " 그만두기", r.position + Vector2(r.size.x - 110, 36), 14, UiKit.DIM)
	var inner := Rect2(r.position + Vector2(24, 84), r.size - Vector2(48, 104))
	draw_game(inner)
	if finished:
		var card := Rect2(r.position + Vector2(r.size.x * 0.5 - 220, r.size.y * 0.5 - 60), Vector2(440, 120))
		UiKit.panel(self, card, Color(0.06, 0.05, 0.04, 0.96), UiKit.EMBER if result_good else Color(0.6, 0.6, 0.6, 0.6), 16)
		UiKit.text_center(self, result_text, card.get_center().x, card.position.y + 44, 22, UiKit.EMBER_HOT if result_good else UiKit.TEXT)
		UiKit.text_center(self, Items.describe(result), card.get_center().x, card.position.y + 80, 18, UiKit.WARM)


## 터치 화면에서는 '클릭'·'Space'·'마우스' 대신 손가락 말로 안내한다.
static func touch_help(text: String) -> String:
	return text.replace("마우스나 A·D로", "화면을 좌우로 끌어").replace("클릭 또는 Space", "화면 누르기").replace("칸을 클릭해", "칸을 눌러").replace("클릭!", "화면을 눌러요!").replace("클릭", "누르기")
