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
	var ground := r.end.y - 24.0
	var c := Vector2(r.position.x + 210.0, ground)
	var big := 150.0
	var heat := model.temp
	var brick := Color(0.31, 0.21, 0.16)
	# 바닥과 가마에서 번지는 불빛
	draw_rect(Rect2(r.position.x, ground, r.size.x - 190.0, 24.0), Color(0.19, 0.15, 0.11))
	for k in 4:
		draw_circle(c + Vector2(0, -40), 80.0 + k * 34.0, Color(1.0, 0.45, 0.12, 0.045 * heat))
	# 굴뚝과 연기. 뜨거울수록 빨리, 그을음이 쌓이면 검게 피어오른다.
	var chimney := Rect2(c.x + 42.0, c.y - big - 22.0, 30.0, 64.0)
	draw_rect(chimney, Color(0.36, 0.25, 0.19))
	draw_rect(Rect2(chimney.position - Vector2(4, 4), Vector2(38, 10)), brick)
	var smoke := Color(0.55, 0.55, 0.55).lerp(Color(0.12, 0.12, 0.12), clampf(model.scorch * 1.5, 0.0, 1.0))
	for i in 6:
		var rise := fmod(t * (26.0 + 50.0 * heat) + i * 22.0, 132.0)
		var life := rise / 132.0
		var sp := Vector2(chimney.get_center().x + sin(t * 1.3 + i) * 10.0 * life + life * 24.0, chimney.position.y - 6.0 - rise)
		draw_circle(sp, 8.0 + 16.0 * life, Color(smoke, (0.32 + 0.3 * model.scorch) * (1.0 - life)))
	# 흙가마 돔과 벽돌 줄
	var dome := PackedVector2Array()
	for i in 33:
		var a := PI + PI * float(i) / 32.0
		dome.append(c + Vector2(cos(a), sin(a)) * big)
	draw_colored_polygon(dome, Color(0.43, 0.3, 0.23))
	var rings := [big, big - 28.0, big - 56.0, big - 84.0, big - 112.0]
	for row in 4:
		var outer: float = rings[row]
		var inner: float = rings[row + 1]
		var arc := PackedVector2Array()
		for i in 25:
			var a := PI + PI * float(i) / 24.0
			arc.append(c + Vector2(cos(a), sin(a)) * inner)
		draw_polyline(arc, brick, 2.0, true)
		var n := 9 - row
		for j in n:
			var a2 := PI + PI * (float(j) + 0.5 * float(row % 2) + 0.25) / float(n)
			var dir := Vector2(cos(a2), sin(a2))
			draw_line(c + dir * inner, c + dir * outer, brick, 2.0, true)
	draw_polyline(dome, brick.darkened(0.2), 3.0, true)
	# 아궁이: 온도에 따라 붉은빛에서 노란빛으로 달아오른다.
	var glow := Color(0.45, 0.1, 0.04).lerp(Color(1.0, 0.82, 0.42), heat)
	for k in 3:
		var shrink := float(k) * 9.0
		_arch(Vector2(c.x, ground), 58.0 - shrink, 100.0 - shrink * 1.4, Color(0.12, 0.04, 0.02).lerp(glow, float(k + 1) / 3.0))
	# 속에서 숯이 되어 가는 가지 세 개
	var char_col := Color(0.42, 0.27, 0.16).lerp(Color(0.12, 0.11, 0.11), model.progress())
	for i in 3:
		var lx := c.x - 38.0 + i * 26.0
		var log_rect := Rect2(lx, ground - 22.0 - (6.0 if i == 1 else 0.0), 24.0, 12.0)
		draw_rect(log_rect, char_col)
		draw_rect(Rect2(log_rect.position + Vector2(0, log_rect.size.y - 3.0), Vector2(log_rect.size.x, 3.0)), Color(1.0, 0.4, 0.1, 0.4 + 0.5 * heat))
	for i in 5:
		var fx := c.x - 36.0 + i * 18.0 + sin(t * 8.0 + i) * 3.0
		var fh := 18.0 + heat * 42.0 + sin(t * 11.0 + i * 2.0) * 6.0
		UiKit.flame(self, Vector2(fx, ground - 26.0 - fh * 0.4), fh, Color(1.0, 0.5, 0.12).lerp(Color(1.0, 0.85, 0.5), heat), t + i)
	# 가죽 풀무: 누르면 접히며 바람을 불어 넣는다.
	var nozzle := Vector2(c.x + big + 22.0, ground - 44.0)
	draw_line(nozzle + Vector2(-34.0, 0), nozzle, Color(0.28, 0.28, 0.3), 9.0)
	var open := 0.42 * (1.0 - pump * 0.7) + 0.06
	var board := 120.0
	var top_end := nozzle + Vector2(cos(-open), sin(-open)) * board
	var bot_end := nozzle + Vector2(cos(open), sin(open)) * board
	var leather := PackedVector2Array([nozzle, top_end, bot_end])
	draw_colored_polygon(leather, Color(0.5, 0.33, 0.21))
	for k in 4:
		var f := (float(k) + 1.0) / 5.0
		var a := top_end.lerp(bot_end, f)
		draw_line(nozzle.lerp(a, 0.25), a, Color(0.38, 0.24, 0.15), 2.0, true)
	var wood := Color(0.56, 0.4, 0.24)
	draw_line(nozzle, top_end, wood, 7.0, true)
	draw_line(nozzle, bot_end, wood, 7.0, true)
	draw_line(top_end, top_end + Vector2(26.0, -6.0), wood, 6.0, true)
	draw_line(bot_end, bot_end + Vector2(26.0, 6.0), wood, 6.0, true)
	if pump > 0.4:
		for i in 3:
			var k2 := fmod(t * 3.0 + i / 3.0, 1.0)
			draw_circle(nozzle + Vector2(-34.0 - k2 * 30.0, sin(i * 2.0 + t * 6.0) * 4.0), 4.0 * (1.0 - k2), Color(1, 1, 1, 0.35 * (1.0 - k2)))
	# 온도계: 초록 구간 안에 붉은 수은을 붙잡아 둔다.
	var gx := r.end.x - 130.0
	var tube := Rect2(gx, r.position.y + 8.0, 34.0, 300.0)
	var hot := model.temp > model.zone_hi + 0.08
	var edge := Color(1.0, 0.35, 0.25, 0.6 + 0.4 * sin(t * 12.0)) if hot else Color(1, 1, 1, 0.15)
	UiKit.panel(self, tube, Color(0.1, 0.11, 0.13), edge, 17)
	var zone_top := tube.end.y - tube.size.y * model.zone_hi
	var zone_bot := tube.end.y - tube.size.y * model.zone_lo
	var zone_col := Color(0.4, 0.85, 0.5, 0.35 + 0.3 * float(model.in_zone_now()))
	draw_rect(Rect2(gx + 3.0, zone_top, tube.size.x - 6.0, zone_bot - zone_top), zone_col)
	for k in 11:
		var ty0 := tube.end.y - tube.size.y * float(k) / 10.0
		draw_line(Vector2(gx - 8.0, ty0), Vector2(gx - (14.0 if k % 5 == 0 else 11.0), ty0), Color(1, 1, 1, 0.3), 1.5)
	var mercury := Color(0.85, 0.25, 0.12).lerp(Color(1.0, 0.75, 0.35), heat)
	var level := tube.end.y - tube.size.y * model.temp
	draw_rect(Rect2(gx + 11.0, level, 12.0, tube.end.y - level + 6.0), mercury)
	draw_circle(Vector2(gx + 17.0, tube.end.y + 16.0), 20.0, mercury)
	draw_circle(Vector2(gx + 11.0, tube.end.y + 10.0), 5.0, Color(1, 1, 1, 0.35))
	draw_colored_polygon(PackedVector2Array([Vector2(gx + 38.0, level), Vector2(gx + 50.0, level - 7.0), Vector2(gx + 50.0, level + 7.0)]), UiKit.TEXT)
	var verdict := "너무 뜨거워요!" if hot else ("알맞아요" if model.in_zone_now() else ("더 세게" if model.temp < model.zone_lo else "조금 식히기"))
	UiKit.text_center(self, verdict, gx + 17.0, tube.end.y + 58.0, 16, UiKit.LIFE if hot else (UiKit.GOOD if model.in_zone_now() else UiKit.DIM))
	# 진행
	var px := r.end.x - 330.0
	UiKit.text(self, "굽기", Vector2(px, r.position.y + 30), 16, UiKit.DIM)
	UiKit.bar(self, Rect2(px, r.position.y + 40, 150, 14), model.progress(), UiKit.GOOD)
	UiKit.text(self, "그을음", Vector2(px, r.position.y + 90), 16, UiKit.DIM)
	UiKit.bar(self, Rect2(px, r.position.y + 100, 150, 14), model.scorch, Color(0.5, 0.5, 0.5))
	UiKit.text(self, "남은 시간 %d초" % int(ceil(KilnModel.DURATION - model.t)), Vector2(px, r.position.y + 150), 16, UiKit.TEXT)
	var expect: int = model.rewards()["charcoal"]
	UiKit.text(self, "예상 숯", Vector2(px, r.position.y + 190), 16, UiKit.EMBER)
	for i in 3:
		var ic := Vector2(px + 84.0 + i * 34.0, r.position.y + 184.0)
		if i < expect:
			UiKit.icon(self, "charcoal", ic, 30.0)
		else:
			draw_circle(ic, 11.0, Color(1, 1, 1, 0.08))


## 아래가 열린 아궁이(사각형 위에 반원).
func _arch(bottom_center: Vector2, half_w: float, h: float, col: Color) -> void:
	var pts := PackedVector2Array()
	pts.append(bottom_center + Vector2(-half_w, 0))
	var top_y := bottom_center.y - h + half_w
	for i in 17:
		var a := PI + PI * float(i) / 16.0
		pts.append(Vector2(bottom_center.x + cos(a) * half_w, top_y + sin(a) * half_w))
	pts.append(bottom_center + Vector2(half_w, 0))
	draw_colored_polygon(pts, col)
