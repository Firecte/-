extends SceneTree
## 손·도구 자세를 빠르게 찍어 보는 실험실 (세계를 만들지 않는다):
##   xvfb-run -a godot --path v2 --fixed-fps 60 --resolution 960x540 --script res://tests/pose_lab.gd -- <출력 폴더>

var out_dir := "/tmp/poses"
var hands: Node3D
var cam: Camera3D


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	var scene := Node3D.new()
	root.add_child(scene)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.68, 0.8)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.62, 0.66)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	scene.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.6, 0)
	sun.light_energy = 1.2
	scene.add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 60)
	ground.mesh = plane
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.55, 0.6, 0.38)
	ground.material_override = gm
	scene.add_child(ground)
	cam = Camera3D.new()
	cam.fov = 75.0
	cam.near = 0.04
	cam.position = Vector3(0, 1.62, 0)
	scene.add_child(cam)
	var view := Node3D.new()
	cam.add_child(view)
	hands = Node3D.new()
	hands.set_script(load("res://scripts/actors/hands.gd"))
	view.add_child(hands)
	await frames(10)
	for id in ["hand", "axe", "pickaxe", "spear", "torch", "gun", "rod"]:
		hands.fishing = id == "rod"
		hands.set_held("hand" if id == "rod" else id)
		hands.torch_lit = id == "torch"
		await frames(40)
		await shot("idle_" + id)
	hands.fishing = false
	hands.set_held("axe")
	await frames(30)
	for k in [0.15, 0.3, 0.45, 0.6]:
		hands.chop()
		hands.anim_len = 1000.0
		hands.anim_t = k
		await frames(12)
		await shot("chop_%02d" % int(k * 100))
	hands.anim = ""
	hands.set_held("gun")
	hands.aiming = true
	await frames(40)
	await shot("gun_aim")
	hands.aiming = false
	hands.set_held("hand")
	await frames(30)
	hands.punch()
	hands.anim_len = 1000.0
	hands.anim_t = 0.5
	await frames(12)
	await shot("punch")
	hands.anim = ""
	hands.feed()
	hands.anim_len = 1000.0
	hands.anim_t = 0.5
	await frames(12)
	await shot("feed")
	hands.anim = ""
	quit()


func frames(n: int) -> void:
	for i in n:
		await process_frame


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("saved ", name)
