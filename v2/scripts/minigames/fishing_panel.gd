extends MinigamePanel
## 호수 낚시 화면. 찌는 실제 물 위에 떠 있고, 화면 아래에는 줄의 긴장과 감은 정도가 보인다.

var model := FishingModel.new()
var bobber: Node3D
var line_mesh: MeshInstance3D
var immediate: ImmediateMesh
var water_at := Vector3.ZERO
var last_phase := -1


func begin() -> void:
	title = "호수 낚시"
	help = "찌가 크게 잠길 때 클릭!  걸리면 꾹 눌러 감고, 줄이 팽팽하면 놓으세요."
	compact = true
	var wp: Variant = world.player.water_point()
	water_at = wp if wp != null else world.player_position() + Vector3(0, 0, -4)
	world.player.hands.fishing = true
	# 2.16: 작은 못에는 대형 어종이 없다
	var lake: Dictionary = world.terrain.lake_at(water_at.x, water_at.z)
	model.start(rng.randi(), int(world.state.upgrades["rod"]), str(lake.get("kind", "big")))
	bobber = Node3D.new()
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.95, 0.95, 0.92)
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.85, 0.15, 0.1)
	red.emission_enabled = true
	red.emission = Color(0.9, 0.2, 0.1)
	red.emission_energy_multiplier = 0.6
	var low := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.07
	s.height = 0.14
	low.mesh = s
	low.material_override = white
	bobber.add_child(low)
	var top := MeshInstance3D.new()
	var s2 := SphereMesh.new()
	s2.radius = 0.07
	s2.height = 0.07
	s2.is_hemisphere = true
	top.mesh = s2
	top.material_override = red
	top.position.y = 0.01
	bobber.add_child(top)
	world.add_child(bobber)
	bobber.global_position = water_at
	immediate = ImmediateMesh.new()
	line_mesh = MeshInstance3D.new()
	line_mesh.mesh = immediate
	var lm := StandardMaterial3D.new()
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.albedo_color = Color(0.9, 0.9, 0.85, 0.7)
	lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	line_mesh.material_override = lm
	line_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(line_mesh)
	world.sound.play_at(world, water_at, "plop", -4.0)


func step(delta: float) -> void:
	model.update(delta, holding())
	if model.phase != last_phase:
		if model.phase == FishingModel.Phase.BITE:
			world.sound.play_at(world, water_at, "splash", 0.0)
			Fx.burst(world, water_at, "splash")
		elif model.phase == FishingModel.Phase.NIBBLE:
			world.sound.play_at(world, water_at, "plop", -12.0)
		last_phase = model.phase
	var bob := sin(t * 2.4) * 0.015
	var jitter := Vector3.ZERO
	if model.phase == FishingModel.Phase.REEL:
		var pull: Vector3 = world.player_position() - water_at
		pull.y = 0
		var reeled: Vector3 = water_at + pull.normalized() * minf(pull.length() - 1.5, model.progress * pull.length() * 0.7)
		jitter = Vector3(sin(t * 31.0), 0, cos(t * 27.0)) * 0.05 * model.thrash
		bobber.global_position = Vector3(reeled.x, TerrainField.WATER_Y - 0.05, reeled.z) + jitter
		if rng.randf() < model.thrash * (0.09 if model.big() else 0.05):
			Fx.burst(world, bobber.global_position, "splash")
	else:
		bobber.global_position = water_at + Vector3(0, bob - model.dip * 0.14, 0)
	_draw_line()
	if model.done():
		if model.phase == FishingModel.Phase.CAUGHT:
			world.state.stats["fish"] += 1
			world.tutorial_event("fish")
			if model.big():
				world.state.stats["big_fish"] = int(world.state.stats.get("big_fish", 0)) + 1
				world.tutorial_event("big_fish")
				world.sound.play_at(world, bobber.global_position, "big_splash", 2.0, 40.0)
				Fx.burst(world, bobber.global_position, "splash")
			finish(model.rewards(), model.message, true)
		else:
			finish({}, model.message, false)


func _draw_line() -> void:
	immediate.clear_surfaces()
	var a: Vector3 = world.player.rod_tip()
	var b := bobber.global_position + Vector3(0, 0.05, 0)
	immediate.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	var sag := 0.6 if model.phase != FishingModel.Phase.REEL else 0.6 * (1.0 - clampf(model.tension, 0.0, 1.0))
	for i in 13:
		var k := float(i) / 12.0
		var p := a.lerp(b, k)
		p.y -= sin(k * PI) * sag
		immediate.surface_add_vertex(p)
	immediate.surface_end()


func on_press() -> void:
	model.press()
	if model.phase == FishingModel.Phase.REEL:
		world.sound.play("hit", -10.0)


func draw_game(r: Rect2) -> void:
	var y := r.position.y + 6
	var msg := model.message
	var col := UiKit.TEXT
	match model.phase:
		FishingModel.Phase.WAIT:
			msg = "찌를 지켜보세요 ..."
		FishingModel.Phase.NIBBLE:
			msg = "톡톡 ... 아직 아니에요"
			col = UiKit.DIM
		FishingModel.Phase.BITE:
			msg = "지금 당기세요!"
			col = UiKit.EMBER_HOT
	UiKit.text(self, msg, Vector2(r.position.x, y + 18), 20, col)
	if model.phase == FishingModel.Phase.REEL or (finished and model.phase == FishingModel.Phase.CAUGHT):
		var tension_col := UiKit.GOOD.lerp(UiKit.LIFE, clampf((model.tension - 0.5) / 0.4, 0.0, 1.0))
		UiKit.text(self, "줄 긴장", Vector2(r.position.x, y + 52), 15, UiKit.DIM)
		UiKit.bar(self, Rect2(r.position.x + 70, y + 40, r.size.x - 70, 14), model.tension, tension_col)
		draw_line(Vector2(r.position.x + 70 + (r.size.x - 70) * 0.85, y + 36), Vector2(r.position.x + 70 + (r.size.x - 70) * 0.85, y + 58), UiKit.LIFE, 2.0)
		UiKit.text(self, "감은 줄", Vector2(r.position.x, y + 82), 15, UiKit.DIM)
		UiKit.bar(self, Rect2(r.position.x + 70, y + 70, r.size.x - 70, 14), model.progress, UiKit.EMBER)
		if model.slack > 0.5:
			UiKit.text(self, "줄이 느슨해요! 감으세요", Vector2(r.position.x + 70, y + 108), 15, UiKit.WARM)
	else:
		var w := r.size.x
		var mark := Rect2(r.position.x, y + 44, w, 12)
		UiKit.bar(self, mark, 0.0, UiKit.EMBER)
		var dip_x := r.position.x + w * 0.5 + sin(t * 2.4) * 6.0
		draw_circle(Vector2(dip_x, y + 50 + model.dip * 10.0), 8.0, Color(0.95, 0.3, 0.2))


func finish_cleanup() -> void:
	world.player.hands.fishing = false
	if is_instance_valid(bobber):
		bobber.queue_free()
	if is_instance_valid(line_mesh):
		line_mesh.queue_free()
