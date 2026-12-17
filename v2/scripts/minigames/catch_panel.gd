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
	# 저녁 숲: 위는 어스름 하늘, 아래로 갈수록 숲 바닥의 어둠
	var sky := Color(0.13, 0.2, 0.24)
	var floor_c := Color(0.06, 0.1, 0.09)
	draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([sky, sky, floor_c, floor_c]))
	var ground_y := r.end.y - 30.0
	# 멀리 서 있는 나무 그림자
	for i in 10:
		var fx := r.position.x + r.size.x * (float(i) + 0.3) / 10.0
		var fh := 80.0 + fmod(i * 37.0, 60.0)
		draw_colored_polygon(PackedVector2Array([Vector2(fx - 30, ground_y), Vector2(fx, ground_y - fh), Vector2(fx + 30, ground_y)]), Color(0.08, 0.14, 0.13))
	# 흔들리는 소나무 가지 두 겹. 막 흔든 직후에 가장 크게 흔들린다.
	var shake := maxf(0.15, 1.0 - model.t * 0.25)
	# 가지는 놀이판 안쪽에서만 그린다.
	var half_w := 70.0
	for layer in 2:
		var col := Color(0.11, 0.25, 0.18) if layer == 0 else Color(0.16, 0.33, 0.23)
		var dy := 0.0 if layer == 0 else 18.0
		var n := 7 if layer == 0 else 6
		for i in n:
			var k := (float(i) + 0.5 * layer) / 6.0
			var cx := lerpf(r.position.x + half_w + 6.0, r.end.x - half_w - 6.0, k)
			var sway := sin(t * 9.0 + i * 1.3 + layer) * 5.0 * shake
			draw_colored_polygon(PackedVector2Array([Vector2(cx - half_w + sway, r.position.y + 48 + dy), Vector2(cx + sway, r.position.y + 2 + dy),
				Vector2(cx + half_w + sway, r.position.y + 48 + dy)]), col)
	# 숲 바닥과 풀
	draw_rect(Rect2(r.position.x, ground_y, r.size.x, 30), Color(0.25, 0.2, 0.14))
	for i in 46:
		var gx := r.position.x + fmod(i * 53.0 + 11.0, r.size.x)
		draw_line(Vector2(gx, ground_y + 3), Vector2(gx + 3, ground_y - 7 - fmod(i * 7.0, 6.0)), Color(0.3, 0.45, 0.25), 2.0)
	# 떨어지는 것들. 바닥에 닿으면 그리지 않는다.
	for it in model.items:
		var p := Vector2(r.position.x + float(it["x"]) * r.size.x, r.position.y + float(it["y"]) * r.size.y)
		if p.y > ground_y - 6.0:
			continue
		match it["kind"]:
			"cone":
				UiKit.icon(self, "pinecone", p, 30.0)
			"golden":
				draw_circle(p, 22.0 + sin(t * 8.0) * 3.0, Color(1.0, 0.8, 0.3, 0.25))
				UiKit._ellipse(self, p, Vector2(10, 14), Color(1.0, 0.78, 0.25))
				for k in 4:
					var y := p.y - 8.0 + k * 5.0
					draw_line(Vector2(p.x - 7, y), Vector2(p.x + 7, y + 2), Color(0.8, 0.5, 0.1), 1.5)
			"frost":
				var pts := PackedVector2Array()
				for k in 6:
					var a := float(k) / 6.0 * TAU + float(it["spin"])
					pts.append(p + Vector2(cos(a), sin(a)) * (14.0 if k % 2 == 0 else 9.0))
				draw_circle(p, 18.0, Color(0.6, 0.85, 1.0, 0.15))
				draw_colored_polygon(pts, Color(0.75, 0.9, 1.0))
	# 엮은 바구니
	var bx := r.position.x + model.basket * r.size.x
	var by := r.position.y + CatchModel.LINE * r.size.y
	var bw := CatchModel.BASKET_W * r.size.x
	var body := PackedVector2Array([Vector2(bx - bw * 0.5, by - 6), Vector2(bx + bw * 0.5, by - 6),
		Vector2(bx + bw * 0.4, by + 26), Vector2(bx - bw * 0.4, by + 26)])
	draw_colored_polygon(body, Color(0.6, 0.42, 0.22))
	for k in 3:
		draw_line(Vector2(bx - bw * 0.46 + k * 2, by + 3 + k * 8), Vector2(bx + bw * 0.46 - k * 2, by + 3 + k * 8), Color(0.45, 0.3, 0.16), 2.0)
	for k in 7:
		var ux := bx - bw * 0.42 + bw * 0.84 * float(k) / 6.0
		draw_line(Vector2(ux, by - 4), Vector2(ux * 0.94 + bx * 0.06, by + 24), Color(0.5, 0.34, 0.18), 1.5)
	draw_line(Vector2(bx - bw * 0.52, by - 6), Vector2(bx + bw * 0.52, by - 6), Color(0.72, 0.52, 0.3), 4.0)
	# 받을 때마다 바구니 위로 떠오르는 글씨
	for e in model.events:
		var age: float = model.t - float(e["t"])
		if age > 0.8:
			continue
		var label := "+1"
		var col2 := UiKit.WARM
		match e["kind"]:
			"golden":
				label = "불씨석!"
				col2 = UiKit.EMBER_HOT
			"frost":
				label = "얼음! -1"
				col2 = UiKit.COLD
		var ex := r.position.x + float(e["x"]) * r.size.x
		UiKit.text_center(self, label, ex, by - 18.0 - age * 40.0, 20, Color(col2, 1.0 - age / 0.8))
	# 떨어지는 얼음·솔방울이 글자를 가리지 않게 어두운 띠를 깐다
	var score := "솔방울 %d   황금 %d   얼음 %d" % [model.cones, model.golden, model.frost]
	var left := "남은 시간 %d초" % int(ceil(CatchModel.DURATION - model.t))
	var lw := UiKit.text_width(left, 16)
	draw_rect(Rect2(r.position.x + 4, r.position.y + 64, UiKit.text_width(score, 18) + 14, 28), Color(0.02, 0.03, 0.04, 0.7))
	draw_rect(Rect2(r.end.x - lw - 18, r.position.y + 64, lw + 14, 28), Color(0.02, 0.03, 0.04, 0.7))
	UiKit.text(self, score, Vector2(r.position.x + 10, r.position.y + 84), 18, UiKit.TEXT)
	UiKit.text(self, left, Vector2(r.end.x - lw - 11, r.position.y + 84), 16, UiKit.TEXT)
