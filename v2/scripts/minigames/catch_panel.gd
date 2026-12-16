extends MinigamePanel
## 솔방울 받기 화면. 흔들린 소나무에서 떨어지는 솔방울을 바구니로 받는다.

var model := CatchModel.new()
var seen_events := 0


func begin() -> void:
	title = "솔방울 받기"
	help = "마우스나 A·D로 바구니를 움직이세요. 황금 솔방울은 불씨석! 얼음덩이는 피하세요."
	model.start(rng.randi())
	if target != null and target.is_in_group("tree_body"):
		world.forest.mark_shaken(target.index)
		Fx.burst(world, world.forest.top_of(target.index), "leaf")
	world.sound.play("chop", -6.0)


func _input(event: InputEvent) -> void:
	if not finished and event is InputEventMouseMotion:
		model.move_basket(event.relative.x * 0.0016)
	super._input(event)


func step(delta: float) -> void:
	var dir := 0.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		dir -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		dir += 1.0
	model.move_basket(dir * delta * 1.3)
	model.update(delta)
	while seen_events < model.events.size():
		var e: Dictionary = model.events[seen_events]
		seen_events += 1
		match e["kind"]:
			"cone":
				world.sound.play("pickup", -10.0, 0.1)
			"golden":
				world.sound.play("coin", -4.0)
			"frost":
				world.sound.play("frost", -4.0)
				world.state.warmth = maxf(0.0, world.state.warmth - 4.0)
	if model.done():
		var rw := model.rewards()
		var good: bool = rw["pinecone"] > 0 or rw["stone"] > 0
		finish(rw, "솔방울 %d개를 받았습니다" % rw["pinecone"] if good else "하나도 받지 못했어요", good)


func draw_game(r: Rect2) -> void:
	# 위쪽은 소나무 가지, 아래쪽은 숲 바닥
	draw_rect(r, Color(0.08, 0.12, 0.12))
	for i in 7:
		var cx := r.position.x + r.size.x * (float(i) + 0.5) / 7.0
		var sway := sin(t * 9.0 + i) * 6.0 * maxf(0.0, 1.0 - t * 0.3)
		draw_colored_polygon(PackedVector2Array([Vector2(cx - 70 + sway, r.position.y + 50), Vector2(cx + sway, r.position.y - 6),
			Vector2(cx + 70 + sway, r.position.y + 50)]), Color(0.14, 0.3, 0.22))
	draw_rect(Rect2(r.position.x, r.end.y - 30, r.size.x, 30), Color(0.25, 0.2, 0.14))
	for it in model.items:
		var p := Vector2(r.position.x + float(it["x"]) * r.size.x, r.position.y + float(it["y"]) * r.size.y)
		match it["kind"]:
			"cone":
				UiKit.icon(self, "pinecone", p, 30.0)
			"golden":
				draw_circle(p, 22.0, Color(1.0, 0.8, 0.3, 0.25))
				UiKit._ellipse(self, p, Vector2(10, 14), Color(1.0, 0.78, 0.25))
			"frost":
				var pts := PackedVector2Array()
				for k in 6:
					var a := float(k) / 6.0 * TAU + float(it["spin"])
					pts.append(p + Vector2(cos(a), sin(a)) * (14.0 if k % 2 == 0 else 9.0))
				draw_colored_polygon(pts, Color(0.75, 0.9, 1.0))
	var bx := r.position.x + model.basket * r.size.x
	var by := r.position.y + CatchModel.LINE * r.size.y
	var bw := CatchModel.BASKET_W * r.size.x
	draw_colored_polygon(PackedVector2Array([Vector2(bx - bw * 0.5, by - 6), Vector2(bx + bw * 0.5, by - 6),
		Vector2(bx + bw * 0.4, by + 26), Vector2(bx - bw * 0.4, by + 26)]), Color(0.6, 0.42, 0.22))
	for k in 3:
		draw_line(Vector2(bx - bw * 0.45, by + 2 + k * 8), Vector2(bx + bw * 0.45, by + 2 + k * 8), Color(0.45, 0.3, 0.16), 2.0)
	UiKit.text(self, "솔방울 %d   황금 %d   얼음 %d" % [model.cones, model.golden, model.frost], Vector2(r.position.x + 10, r.position.y + 80), 18, UiKit.TEXT)
	UiKit.text(self, "남은 시간 %d" % int(ceil(CatchModel.DURATION - model.t)), Vector2(r.end.x - 130, r.position.y + 80), 16, UiKit.TEXT)
