extends MinigamePanel
## 숯가마 화면. 풀무를 눌러 가마 온도를 알맞은 구간에 붙잡아 둔다.

var model := KilnModel.new()
var pump := 0.0
var was_holding := false


func begin() -> void:
	title = "숯가마"
	help = "누르고 있으면 풀무가 바람을 넣어 온도가 오릅니다. 초록 구간을 지키세요. (가지 %d개 사용)" % CampfireState.KILN_BRANCHES
	world.state.spend("branch", CampfireState.KILN_BRANCHES)
	model.start(rng.randi(), int(world.state.upgrades["bellows"]))


func step(delta: float) -> void:
	var h := holding()
	model.update(delta, h)
	pump = lerpf(pump, 1.0 if h else 0.0, minf(1.0, delta * 10.0))
	if h and not was_holding:
		world.sound.play("bellows", -8.0, 0.1)
	was_holding = h
	if model.done():
		var rw := model.rewards()
		var n: int = rw["charcoal"]
		var msg := "숯 %d덩이가 잘 구워졌습니다" % n if n > 0 else ("너무 뜨거워 재가 되었어요" if model.scorch >= 0.5 else "온도가 모자라 덜 구워졌어요")
		finish(rw, msg, n > 0)


func draw_game(r: Rect2) -> void:
	# 가마
	var base := Vector2(r.position.x + 230, r.position.y + 320)
	var temp_col := Color(0.4, 0.12, 0.05).lerp(Color(1.0, 0.8, 0.4), model.temp)
	draw_circle(base + Vector2(0, -60), 150.0, Color(0.32, 0.28, 0.26))
	draw_rect(Rect2(base.x - 150, base.y - 60, 300, 60), Color(0.32, 0.28, 0.26))
	draw_circle(base + Vector2(0, -60), 130.0, Color(0.26, 0.22, 0.2))
	var mouth := Rect2(base.x - 50, base.y - 90, 100, 80)
	draw_rect(mouth, temp_col)
	draw_circle(Vector2(base.x, base.y - 90), 50.0, temp_col)
	for i in 5:
		var fx := base.x - 36 + i * 18 + sin(t * 8.0 + i) * 3.0
		var fh := 20.0 + model.temp * 40.0 + sin(t * 11.0 + i * 2.0) * 6.0
		UiKit.flame(self, Vector2(fx, base.y - 22 - fh * 0.4), fh, Color(1.0, 0.55, 0.15).lerp(Color(1.0, 0.9, 0.6), model.temp), t + i)
	if model.scorch > 0.05:
		for i in 4:
			var sy := fmod(t * 40.0 + i * 30.0, 120.0)
			draw_circle(Vector2(base.x + sin(t + i) * 20.0, base.y - 220 - sy), 14.0 + sy * 0.2, Color(0.3, 0.3, 0.3, 0.4 * model.scorch * (1.0 - sy / 120.0)))
	# 풀무
	var bx := base.x + 200
	var squeeze := 1.0 - pump * 0.45
	draw_colored_polygon(PackedVector2Array([Vector2(bx, base.y - 40), Vector2(bx + 90, base.y - 40 - 40 * squeeze),
		Vector2(bx + 90, base.y - 40 + 40 * squeeze)]), Color(0.45, 0.3, 0.2))
	draw_line(Vector2(bx, base.y - 40), Vector2(base.x + 150, base.y - 40), Color(0.3, 0.3, 0.3), 6.0)
	# 온도계
	var gx := r.end.x - 150
	var gauge := Rect2(gx, r.position.y + 10, 46, 320)
	UiKit.panel(self, gauge, Color(0.12, 0.12, 0.14), Color(0, 0, 0, 0), 23)
	var zone_top := gauge.end.y - gauge.size.y * model.zone_hi
	var zone_bot := gauge.end.y - gauge.size.y * model.zone_lo
	draw_rect(Rect2(gx + 4, zone_top, 38, zone_bot - zone_top), Color(0.4, 0.85, 0.5, 0.45 + 0.25 * float(model.in_zone_now())))
	var ty := gauge.end.y - gauge.size.y * model.temp
	draw_rect(Rect2(gx - 8, ty - 3, 62, 6), temp_col.lightened(0.3))
	UiKit.text(self, "온도", Vector2(gx + 2, gauge.end.y + 26), 15, UiKit.DIM)
	# 진행
	var px := r.end.x - 300
	UiKit.text(self, "굽기", Vector2(px, r.position.y + 30), 16, UiKit.DIM)
	UiKit.bar(self, Rect2(px, r.position.y + 40, 120, 14), model.progress(), UiKit.GOOD)
	UiKit.text(self, "그을음", Vector2(px, r.position.y + 90), 16, UiKit.DIM)
	UiKit.bar(self, Rect2(px, r.position.y + 100, 120, 14), model.scorch, Color(0.5, 0.5, 0.5))
	UiKit.text(self, "남은 시간 %d" % int(ceil(KilnModel.DURATION - model.t)), Vector2(px, r.position.y + 150), 16, UiKit.TEXT)
	var expect: int = model.rewards()["charcoal"]
	UiKit.text(self, "예상 숯 %d" % expect, Vector2(px, r.position.y + 180), 18, UiKit.EMBER)
