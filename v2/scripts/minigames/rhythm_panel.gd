extends MinigamePanel
## 송진 받기 화면. 송진 방울이 오른쪽에서 흘러와 옹이 위 판정선에 닿을 때 두드린다.

var model := RhythmModel.new()
var pops: Array = []


func begin() -> void:
	title = "송진 받기"
	help = "방울이 원에 닿는 순간 클릭 또는 Space.  정확할수록 송진이 많이 맺힙니다."
	model.start(rng.randi())
	if target != null and target.is_in_group("tree_body"):
		world.forest.take_knot(target.index)


func step(delta: float) -> void:
	var before := model.misses
	model.update(delta)
	if model.misses > before:
		pops.append({"text": "놓침", "t": t, "col": UiKit.DIM})
	if model.done():
		var rw := model.rewards()
		var good: bool = rw["resin"] > 0
		var msg := "송진 %d방울을 받았습니다" % rw["resin"] if good else "송진이 맺히지 않았어요"
		if rw.get("stone", 0) > 0:
			msg = "완벽한 장단! 송진 속에서 불씨석이 나왔어요"
		finish(rw, msg, good)


func on_press() -> void:
	var j := model.press()
	match j:
		"perfect":
			world.sound.play("tap", -2.0, 0.02)
			pops.append({"text": "완벽!", "t": t, "col": UiKit.EMBER_HOT})
		"good":
			world.sound.play("tap", -6.0, 0.05)
			pops.append({"text": "좋아요", "t": t, "col": UiKit.WARM})
		"miss":
			world.sound.play("ui", -10.0)
			pops.append({"text": "너무 일러요", "t": t, "col": UiKit.DIM})


func draw_game(r: Rect2) -> void:
	# 나무껍질 줄무늬 배경
	var lane := Rect2(r.position.x, r.position.y + 70, r.size.x, 150)
	draw_rect(lane, Color(0.22, 0.15, 0.1))
	for i in 9:
		var y := lane.position.y + 8 + i * 16
		draw_line(Vector2(lane.position.x, y), Vector2(lane.end.x, y + sin(i * 1.7) * 4.0), Color(0.3, 0.2, 0.13), 3.0)
	var hit_x := lane.position.x + 110.0
	var cy := lane.get_center().y
	draw_circle(Vector2(hit_x, cy), 40.0, Color(1.0, 0.6, 0.2, 0.15))
	draw_arc(Vector2(hit_x, cy), 34.0, 0, TAU, 32, UiKit.EMBER, 3.0, true)
	UiKit.icon(self, "resin", Vector2(hit_x, cy), 30.0)
	var travel := lane.size.x - 140.0
	for i in model.notes.size():
		if model.judged[i] != "":
			continue
		var p := model.note_progress(i)
		if p < -0.05 or p > 1.15:
			continue
		var x := hit_x + (1.0 - p) * travel
		UiKit.icon(self, "resin", Vector2(x, cy), 34.0)
	for pop in pops:
		var age: float = t - pop["t"]
		if age < 0.8:
			UiKit.text_center(self, pop["text"], hit_x, cy - 52 - age * 30.0, 20, Color(pop["col"], 1.0 - age / 0.8))
	# 단지에 송진이 차오른다.
	var hits := model.perfects + model.goods
	var jar := Rect2(r.end.x - 90, r.position.y + 240, 70, 90)
	draw_rect(jar, Color(0.3, 0.3, 0.32, 0.6))
	var fill := clampf(float(hits) / model.notes.size(), 0.0, 1.0)
	draw_rect(Rect2(jar.position.x, jar.end.y - jar.size.y * fill, jar.size.x, jar.size.y * fill), Color(1.0, 0.62, 0.18, 0.9))
	draw_rect(jar, Color(0.9, 0.9, 0.9, 0.5), false, 2.0)
	UiKit.text(self, "완벽 %d   좋아요 %d   놓침 %d   연속 %d" % [model.perfects, model.goods, model.misses, model.combo],
		Vector2(r.position.x, r.position.y + 270), 18, UiKit.TEXT)
	var left := 0
	for j in model.judged:
		if j == "":
			left += 1
	UiKit.text(self, "남은 방울 %d" % left, Vector2(r.position.x, r.position.y + 300), 16, UiKit.DIM)


func _process(delta: float) -> void:
	super._process(delta)
	pops = pops.filter(func(p): return t - p["t"] < 1.0)
