extends MinigamePanel
## 불씨석 발굴 화면. 땅을 한 칸씩 파면 남은 보물과의 거리만큼 흙이 따뜻하게 빛난다.

var model := DigModel.new()
var reveal := {}


func begin() -> void:
	title = "불씨석 발굴"
	help = "칸을 클릭해 파세요. 붉을수록 가깝고 푸를수록 멉니다. 일곱 번 안에 찾아내세요."
	model.start(rng.randi())
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _grid_rect(r: Rect2) -> Rect2:
	var side := minf(r.size.y - 10.0, 360.0)
	return Rect2(r.position.x + 20, r.position.y + 6, side, side)


func on_click(pos: Vector2) -> void:
	var g := _grid_rect(Rect2(panel_rect().position + Vector2(24, 84), panel_rect().size - Vector2(48, 104)))
	if not g.has_point(pos):
		return
	var cell := g.size.x / DigModel.SIZE
	var cx := int((pos.x - g.position.x) / cell)
	var cy := int((pos.y - g.position.y) / cell)
	var i := cy * DigModel.SIZE + cx
	var got := model.dig(i)
	if got == "":
		return
	reveal[i] = t
	match got:
		"stone":
			world.sound.play("coin", -2.0)
		"charcoal":
			world.sound.play("pickup", -4.0)
		_:
			world.sound.play("step", -2.0, 0.2)
	if model.done():
		var rw := model.rewards()
		var good: bool = rw["stone"] > 0 or rw["charcoal"] > 0
		var msg := "불씨석을 찾았습니다!" if rw["stone"] > 0 else ("숯을 캐냈어요" if good else "아무것도 찾지 못했어요")
		finish(rw, msg, good)


func draw_game(r: Rect2) -> void:
	var g := _grid_rect(r)
	var cell := g.size.x / DigModel.SIZE
	for i in DigModel.SIZE * DigModel.SIZE:
		var x := i % DigModel.SIZE
		var y := i / DigModel.SIZE
		var rect := Rect2(g.position + Vector2(x, y) * cell + Vector2(3, 3), Vector2(cell - 6, cell - 6))
		if not model.dug.has(i):
			UiKit.panel(self, rect, Color(0.32, 0.24, 0.17), Color(0.45, 0.34, 0.24), 8)
			var hover := get_local_mouse_position()
			if rect.has_point(hover) and not finished:
				draw_rect(rect, Color(1, 0.8, 0.5, 0.15))
			continue
		var pop := clampf((t - float(reveal.get(i, 0.0))) * 4.0, 0.0, 1.0)
		UiKit.panel(self, rect, Color(0.1, 0.07, 0.05), Color(0, 0, 0, 0), 8)
		if model.treasures.has(i):
			UiKit.icon(self, model.treasures[i], rect.get_center(), cell * 0.6 * pop)
		else:
			var h := model.heat(i)
			var col := Color(0.35, 0.5, 0.8)
			if h == 1:
				col = Color(1.0, 0.3, 0.12)
			elif h == 2:
				col = Color(1.0, 0.6, 0.2)
			elif h == 3:
				col = Color(0.95, 0.85, 0.4)
			elif h < 0:
				col = Color(0.3, 0.3, 0.3)
			draw_circle(rect.get_center(), cell * 0.28 * pop, Color(col, 0.35))
			draw_circle(rect.get_center(), cell * 0.16 * pop, col)
	var ix := g.end.x + 40
	UiKit.text(self, "남은 삽질  %d" % model.digs_left, Vector2(ix, g.position.y + 30), 22, UiKit.TEXT)
	UiKit.text(self, "찾은 것", Vector2(ix, g.position.y + 80), 16, UiKit.DIM)
	UiKit.icon(self, "stone", Vector2(ix + 18, g.position.y + 112), 28.0)
	UiKit.text(self, "불씨석 %d / 1" % model.found["stone"], Vector2(ix + 40, g.position.y + 119), 18, UiKit.TEXT)
	UiKit.icon(self, "charcoal", Vector2(ix + 18, g.position.y + 150), 28.0)
	UiKit.text(self, "숯 %d / 2" % model.found["charcoal"], Vector2(ix + 40, g.position.y + 157), 18, UiKit.TEXT)
	var legend := [[Color(1.0, 0.3, 0.12), "바로 옆"], [Color(1.0, 0.6, 0.2), "두 칸"], [Color(0.95, 0.85, 0.4), "세 칸"], [Color(0.35, 0.5, 0.8), "멀어요"]]
	for k in legend.size():
		draw_circle(Vector2(ix + 12, g.position.y + 210 + k * 26), 7.0, legend[k][0])
		UiKit.text(self, legend[k][1], Vector2(ix + 28, g.position.y + 216 + k * 26), 15, UiKit.DIM)


func finish_cleanup() -> void:
	if is_instance_valid(target):
		target.queue_free()
