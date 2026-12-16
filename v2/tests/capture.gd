extends SceneTree
## 화면 확인용 장면 캡처 (헤드리스 아님):
##   godot --path v2 --script res://tests/capture.gd -- <출력 폴더>

var out_dir := "user://shots"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	var world: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	await frames(5)
	await shot(world, "00_intro")
	world.playing = true
	var scenes := [
		["01_day", 200.0, 80.0, 0.0, -0.05],
		["02_dusk", SurvivalState.DAY_SECONDS - 40.0, 70.0, 2.4, -0.1],
		["03_night_strong", SurvivalState.DAY_SECONDS + 120.0, 95.0, 2.6, -0.2],
		["04_night_weak", SurvivalState.DAY_SECONDS + 120.0, 12.0, 0.4, -0.15],
		["05_ash", SurvivalState.DAY_SECONDS + 150.0, 0.0, 1.0, -0.1],
	]
	for s in scenes:
		world.state.clock = s[1]
		world.state.ember = s[2]
		if s[2] <= 0.0:
			world.state.ash_timer = 31.0
		world.player.rotation.y = s[3]
		world.player.camera.rotation.x = s[4]
		await frames(20)
		await shot(world, s[0])
	quit()


func frames(n: int) -> void:
	for i in n:
		await process_frame


func shot(_world: Node, name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
	print("saved ", name)
