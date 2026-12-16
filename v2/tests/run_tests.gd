extends SceneTree
## 헤드리스 검사:  godot --headless --path v2 --script res://tests/run_tests.gd

var failures := 0
var checks := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL  ", label)


func _initialize() -> void:
	ember_rules()
	fuel_rules()
	campfire_rules()
	death_rules()
	day_rules()
	wraith_rules()
	await smoke_scene()
	print("%d checks, %d failed" % [checks, failures])
	quit(1 if failures > 0 else 0)


func run(s: SurvivalState, seconds: float, dt: float = 0.1) -> void:
	for i in int(round(seconds / dt)):
		if s.dead:
			return
		s.tick(dt)


func ember_rules() -> void:
	var s := SurvivalState.new()
	s.ember = 50.0
	run(s, 100.0)
	check(is_equal_approx(s.ember, 50.0 - SurvivalState.EMBER_DECAY_DAY * 100.0), "ember decays by day")
	var r := SurvivalState.new()
	r.ember = 50.0
	r.running = true
	run(r, 100.0)
	check(r.ember < s.ember, "running burns the ember faster")
	var n := SurvivalState.new()
	n.clock = SurvivalState.DAY_SECONDS + 10.0
	n.ember = 50.0
	run(n, 100.0)
	check(n.ember < s.ember, "night burns the ember faster")
	var f := SurvivalState.new()
	f.ember = 20.0
	f.near_fire = true
	run(f, 10.0)
	check(is_equal_approx(f.ember, 60.0), "campfire recharges the ember")
	check(s.light_radius() > SurvivalState.new().light_radius() - 10.0 and s.light_radius() < 13.0, "light radius follows ember")


func fuel_rules() -> void:
	var s := SurvivalState.new()
	s.ember = 85.0
	s.inventory = {"branch": 2, "resin": 1, "tallow": 1, "meat": 0, "cooked": 0}
	check(s.feed_ember() == "branch", "small room picks the branch")
	s.ember = 40.0
	check(s.feed_ember() == "tallow", "large room picks tallow")
	check(is_equal_approx(s.ember, 70.0), "tallow adds 30")
	s.ember = 99.5
	check(s.feed_ember() == "", "full ember refuses fuel")
	var e := SurvivalState.new()
	e.inventory["branch"] = 0
	e.ember = 10.0
	check(e.feed_ember() == "", "no fuel")
	var c := SurvivalState.new()
	c.ember = 30.0
	check(c.plant_campfire(), "plant campfire")
	check(is_equal_approx(c.ember, 15.0) and c.inventory["branch"] == 0, "campfire costs ember and branches")
	check(not c.plant_campfire(), "cannot plant without branches")
	var m := SurvivalState.new()
	m.life = 50.0
	m.inventory["meat"] = 1
	m.near_fire = true
	check(m.eat() == "cooked" and is_equal_approx(m.life, 85.0), "cook and eat at the fire")


func campfire_rules() -> void:
	var f := CampfireState.new()
	check(f.lit(), "new campfire is lit")
	check(f.feed_branch(), "feed a burning fire")
	f.tick(10000.0)
	check(not f.lit(), "campfire burns out")
	check(not f.feed_branch(), "cannot feed a dead fire")
	check(f.relight() and f.lit(), "relight from the ember")


func death_rules() -> void:
	var s := SurvivalState.new()
	s.ember = 0.5
	s.inventory["branch"] = 0
	run(s, 10.0)
	check(s.ember_out() and not s.dead, "ash grace begins")
	s.add("tallow")
	check(s.feed_ember() == "tallow" and not s.ember_out(), "fuel revives ash")
	var d := SurvivalState.new()
	d.ember = 0.5
	d.inventory["branch"] = 0
	run(d, SurvivalState.ASH_GRACE + 20.0)
	check(d.dead and d.death_reason.contains("불씨"), "ember out kills after the grace")
	var l := SurvivalState.new()
	l.ember = 0.5
	l.inventory["branch"] = 0
	run(l, 10.0)
	l.near_fire = true
	l.tick(0.1)
	check(not l.ember_out(), "a campfire relights the ember")
	d.respawn()
	check(not d.dead and d.ember == 60.0 and not d.is_night(), "respawn at morning with a new ember")
	var cold := SurvivalState.new()
	cold.frost_pressure = 30.0
	run(cold, 120.0)
	check(cold.dead, "wraith chill kills")


func day_rules() -> void:
	var s := SurvivalState.new()
	check(not s.is_night() and s.daylight() > 0.9, "starts in daylight")
	s.clock = SurvivalState.DAY_SECONDS + 200.0
	check(s.is_night() and s.daylight() < 0.05, "deep night is dark")
	check(s.day_number() == 1, "day number")
	s.clock = SurvivalState.PERIOD + 300.0
	check(s.day_number() == 2 and not s.is_night(), "second day")


func wraith_rules() -> void:
	var script: GDScript = load("res://scripts/frost_wraith.gd")
	var p := Vector3(20, 0, 0)
	for i in 200:
		p = script.step_toward(p, Vector3.ZERO, 6.0, [], 0.1)
	check(p.length() > 5.0 and p.length() < 7.0, "wraith waits at the light edge")
	var q := Vector3(20, 0, 0)
	for i in 200:
		q = script.step_toward(q, Vector3.ZERO, 1.0, [], 0.1)
	check(q.length() < 1.8, "wraith reaches a dark player")
	var r := Vector3(20, 0, 0)
	for i in 200:
		r = script.step_toward(r, Vector3.ZERO, 1.0, [Vector3.ZERO], 0.1)
	check(r.length() > 4.0, "wraith keeps away from a campfire")


func smoke_scene() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn")
	var world: Node = scene.instantiate()
	root.add_child(world)
	for i in 10:
		await process_frame
	check(world.get_tree() != null and world.player != null, "main scene loads")
	check(world.lit_fire_positions().size() == 1, "starting campfire burns")
	check(world.animals.get_child_count() == world.RABBITS + world.DEER, "animals spawned")
	check(get_nodes_in_group("tree").size() > 200, "forest planted")
	world.playing = true
	var before: int = world.fires.get_child_count()
	world.state.ember = 60.0
	world.state.inventory["branch"] = 3
	world.plant_campfire()
	check(world.fires.get_child_count() == before + 1, "F plants a campfire in the world")
	world.state.clock = SurvivalState.DAY_SECONDS + 5.0
	world.wraith_timer = 0.0
	for i in 5:
		await process_frame
	check(world.wraiths.get_child_count() >= 1, "wraith appears at night")
	world.state.die("test")
	world.respawn()
	check(not world.state.dead and world.wraiths.get_child_count() >= 0, "respawn")
	world.queue_free()
	await process_frame
