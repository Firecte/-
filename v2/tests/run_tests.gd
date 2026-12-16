extends SceneTree
## 헤드리스 검사
##   godot --headless --path v2 --script res://tests/run_tests.gd            (전체)
##   godot --headless --path v2 --script res://tests/run_tests.gd -- core    (장면 제외)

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
	food_rules()
	campfire_rules()
	death_rules()
	day_rules()
	upgrade_rules()
	save_rules()
	fishing_rules()
	rhythm_rules()
	kiln_rules()
	catch_rules()
	dig_rules()
	moth_rules()
	wraith_rules()
	if not OS.get_cmdline_user_args().has("core"):
		await smoke_scene()
	print("%d checks, %d failed" % [checks, failures])
	quit(1 if failures > 0 else 0)


func run(s: SurvivalState, seconds: float, dt: float = 0.1) -> void:
	for i in int(round(seconds / dt)):
		if s.dead:
			return
		s.tick(dt)


func fresh() -> SurvivalState:
	var s := SurvivalState.new()
	for id in Items.DATA:
		s.inventory[id] = 0
	return s


# ── 불씨 규칙 ────────────────────────────────────────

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
	var w := SurvivalState.new()
	w.ember = 50.0
	w.drenched = true
	run(w, 10.0)
	check(w.ember < 50.0 - SurvivalState.EMBER_DECAY_DAY * 10.0 * 7.0, "deep water drenches the ember")
	var f := SurvivalState.new()
	f.ember = 20.0
	f.near_fire = true
	run(f, 10.0)
	check(is_equal_approx(f.ember, 60.0), "campfire recharges the ember")
	var big := SurvivalState.new()
	big.ember = 99.0
	big.near_fire = true
	run(big, 10.0)
	check(is_equal_approx(big.ember, 100.0), "ember is capped")
	var weak := SurvivalState.new()
	weak.ember = 10.0
	check(weak.light_radius() < s.light_radius(), "light radius follows ember")


func fuel_rules() -> void:
	var s := fresh()
	s.ember = 85.0
	s.inventory["branch"] = 2
	s.inventory["resin"] = 1
	s.inventory["tallow"] = 1
	check(s.feed_ember() == "branch", "small room picks the branch")
	s.ember = 40.0
	check(s.feed_ember() == "tallow", "large room picks tallow")
	check(is_equal_approx(s.ember, 70.0), "tallow adds 30")
	s.ember = 99.5
	check(s.feed_ember() == "", "full ember refuses fuel")
	s.ember = 50.0
	check(s.feed_ember("resin") == "resin" and is_equal_approx(s.ember, 70.0), "feed a chosen fuel")
	var e := fresh()
	e.ember = 10.0
	check(e.feed_ember() == "", "no fuel")
	e.add("berry")
	check(e.feed_ember("berry") == "", "food is not fuel")
	var c := fresh()
	c.inventory["branch"] = 3
	c.ember = 30.0
	check(c.plant_campfire(), "plant campfire")
	check(is_equal_approx(c.ember, 15.0) and c.count("branch") == 0, "campfire costs ember and branches")
	check(not c.plant_campfire(), "cannot plant without branches")
	var reserve := fresh()
	reserve.inventory["charcoal"] = 2
	reserve.inventory["pinecone"] = 1
	check(is_equal_approx(reserve.fuel_reserve(), 40.0), "fuel reserve sums the bag")


func food_rules() -> void:
	var m := fresh()
	m.life = 50.0
	m.inventory["meat"] = 1
	m.near_fire = true
	check(m.eat() == "cooked" and is_equal_approx(m.life, 85.0), "cook and eat at the fire")
	var f := fresh()
	f.life = 96.0
	f.inventory["cooked"] = 1
	f.inventory["berry"] = 1
	check(f.eat() == "berry", "a nearly full belly eats the smallest food")
	var g := fresh()
	g.life = 40.0
	g.inventory["fish"] = 1
	g.near_fire = true
	check(g.eat() == "grilled_fish", "fish is grilled at the fire")
	check(fresh().eat() == "", "nothing to eat")


func campfire_rules() -> void:
	var f := CampfireState.new()
	check(f.lit(), "new campfire is lit")
	check(f.feed_branch(), "feed a burning fire")
	f.tick(10000.0)
	check(not f.lit(), "campfire burns out")
	check(not f.feed_branch(), "cannot feed a dead fire")
	check(f.relight() and f.lit(), "relight from the ember")


func death_rules() -> void:
	var s := fresh()
	s.ember = 0.5
	run(s, 10.0)
	check(s.ember_out() and not s.dead, "ash grace begins")
	s.add("tallow")
	check(s.feed_ember() == "tallow" and not s.ember_out(), "fuel revives ash")
	var d := fresh()
	d.ember = 0.5
	run(d, SurvivalState.ASH_GRACE + 20.0)
	check(d.dead and d.death_reason.contains("불씨"), "ember out kills after the grace")
	var l := fresh()
	l.ember = 0.5
	run(l, 10.0)
	l.near_fire = true
	l.tick(0.1)
	check(not l.ember_out(), "a campfire relights the ember")
	d.upgrades["wick"] = 2
	d.beacons_lit = 1
	d.respawn()
	check(not d.dead and d.ember == 60.0 and not d.is_night(), "respawn at morning with a new ember")
	check(d.upgrades["wick"] == 2 and d.beacons_lit == 1, "upgrades and beacons survive death")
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


func upgrade_rules() -> void:
	var s := fresh()
	s.inventory["stone"] = 3
	check(Shop.buy(s, "wick") == "", "buy the first wick")
	check(s.upgrades["wick"] == 1 and s.count("stone") == 0, "wick costs three stones")
	check(Shop.buy(s, "wick") != "", "cannot afford the second wick")
	var base := SurvivalState.new()
	check(s.decay_rate() < base.decay_rate(), "wick slows the ember")
	s.inventory["stone"] = 99
	Shop.buy(s, "glass")
	check(is_equal_approx(s.ember_max(), 125.0), "glass raises the ember cap")
	Shop.buy(s, "glass")
	check(Shop.price(s, "glass") == -1 and Shop.buy(s, "glass") != "", "glass is capped")
	var before := s.count("tallow")
	check(Shop.buy(s, "trade_tallow") == "" and s.count("tallow") == before + 2, "trade stones for tallow")
	var b := SurvivalState.new()
	b.ember = 50.0
	check(not b.light_beacon() or b.beacons_lit == 1, "beacon needs ember")
	b.ember = 90.0
	b.beacons_lit = 0
	check(b.light_beacon() and b.beacons_lit == 1 and is_equal_approx(b.ember, 65.0), "light a beacon")
	check(b.decay_rate() < SurvivalState.new().decay_rate(), "beacons slow the ember")
	var cloak := SurvivalState.new()
	cloak.upgrades["cloak"] = 1
	cloak.clock = SurvivalState.DAY_SECONDS + 10.0
	var plain := SurvivalState.new()
	plain.clock = cloak.clock
	run(cloak, 60.0)
	run(plain, 60.0)
	check(cloak.warmth > plain.warmth, "cloak keeps the night cold away")


func save_rules() -> void:
	var s := SurvivalState.new()
	s.clock = 3456.0
	s.ember = 77.0
	s.inventory["resin"] = 4
	s.upgrades["glass"] = 1
	s.beacons_lit = 2
	s.stats["fish"] = 5
	var copy := SurvivalState.new()
	copy.load_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	check(is_equal_approx(copy.clock, 3456.0) and is_equal_approx(copy.ember, 77.0), "save keeps time and ember")
	check(copy.count("resin") == 4 and copy.upgrades["glass"] == 1, "save keeps bag and upgrades")
	check(copy.beacons_lit == 2 and copy.stats["fish"] == 5, "save keeps beacons and stats")
	var bad := SurvivalState.new()
	bad.load_dict({"ember": 9999, "life": -5, "beacons_lit": 99, "inventory": {"resin": -3}, "upgrades": {"wick": 50}})
	check(bad.ember <= bad.ember_max() and bad.life == 0.0 and bad.beacons_lit == 3, "tampered save is clamped")
	check(bad.count("resin") == 0 and bad.upgrades["wick"] == 3, "tampered bag and upgrades are clamped")


# ── 미니게임 ─────────────────────────────────────────

## 줄이 팽팽하면 놓고 느슨하면 감는 단순한 낚시꾼.
func fish_once(seed_value: int, rod: int = 0) -> FishingModel:
	var f := FishingModel.new()
	f.start(seed_value, rod)
	var steps := 0
	while not f.done() and steps < 5000:
		steps += 1
		if f.phase == FishingModel.Phase.BITE and f.bite_t > 0.2:
			f.press()
		var hold := f.phase == FishingModel.Phase.REEL and f.tension < 0.55 and f.thrash < 0.35
		f.update(0.02, hold)
	return f


func fishing_rules() -> void:
	var caught := 0
	var species := {}
	for i in 40:
		var f := fish_once(1000 + i)
		if f.phase == FishingModel.Phase.CAUGHT:
			caught += 1
			species[f.species["id"]] = true
			check(not f.rewards().is_empty(), "a catch pays")
	check(caught >= 34, "a careful angler lands most fish (%d/40)" % caught)
	var early := FishingModel.new()
	early.start(7)
	early.update(0.1, false)
	early.press()
	check(early.phase == FishingModel.Phase.LOST and early.rewards().is_empty(), "pulling too early loses the fish")
	var late := FishingModel.new()
	late.start(8)
	for i in 600:
		late.update(0.02, false)
	check(late.phase == FishingModel.Phase.LOST, "ignoring the bite loses the fish")
	var greedy := FishingModel.new()
	greedy.start(9)
	while greedy.phase != FishingModel.Phase.BITE:
		greedy.update(0.02, false)
	greedy.press()
	for i in 1000:
		greedy.update(0.02, true)
	check(greedy.phase == FishingModel.Phase.LOST and greedy.message.contains("끊어"), "reeling nonstop snaps the line")
	var carp_plain := 0
	var carp_rod := 0
	for i in 400:
		var a := FishingModel.new()
		a.start(i, 0)
		if a.species["id"] == "carp":
			carp_plain += 1
		var b := FishingModel.new()
		b.start(i, 1)
		if b.species["id"] == "carp":
			carp_rod += 1
	check(carp_rod > carp_plain, "a sturdy rod finds rare carp more often")


func rhythm_rules() -> void:
	var perfect := RhythmModel.new()
	perfect.start(3)
	var i := 0
	while not perfect.done():
		perfect.update(0.01)
		if i < perfect.notes.size() and perfect.t >= perfect.notes[i]:
			perfect.press()
			i += 1
	check(perfect.perfects == perfect.notes.size(), "perfect taps are all perfect")
	check(perfect.rewards()["resin"] == 3 and perfect.rewards().get("stone", 0) == 1, "perfect run pays resin and a stone")
	var idle := RhythmModel.new()
	idle.start(3)
	while not idle.done():
		idle.update(0.02)
	check(idle.misses == idle.notes.size() and idle.rewards()["resin"] == 0, "idle hands get nothing")
	var spam := RhythmModel.new()
	spam.start(5)
	while not spam.done():
		spam.update(0.02)
		spam.press()
	check(spam.rewards()["resin"] <= 1, "button mashing is not rewarded (%d)" % spam.rewards()["resin"])


func kiln_rules() -> void:
	var good := KilnModel.new()
	good.start(11)
	while not good.done():
		var mid := (good.zone_lo + good.zone_hi) * 0.5
		good.update(0.02, good.temp + good.vel * 0.6 < mid)
	check(good.rewards()["charcoal"] >= 2, "a steady hand bakes charcoal (%d)" % good.rewards()["charcoal"])
	var cold := KilnModel.new()
	cold.start(11)
	while not cold.done():
		cold.update(0.05, false)
	check(cold.rewards()["charcoal"] == 0, "a cold kiln bakes nothing")
	var hot := KilnModel.new()
	hot.start(11)
	while not hot.done():
		hot.update(0.05, true)
	check(hot.rewards()["charcoal"] == 0 and hot.scorch > 0.5, "a roaring kiln burns it to ash")
	var wide := KilnModel.new()
	wide.start(1, 1)
	check(wide.zone_hi - wide.zone_lo > good.zone_hi - good.zone_lo, "bellows widen the zone")


func catch_rules() -> void:
	var c := CatchModel.new()
	c.start(21)
	while not c.done():
		var target := c.basket
		var best_y := -1.0
		for it in c.items:
			if it["kind"] != "frost" and float(it["y"]) > best_y and float(it["y"]) < CatchModel.LINE:
				best_y = float(it["y"])
				target = float(it["x"])
		c.move_basket(clampf(target - c.basket, -0.03, 0.03))
		c.update(0.02)
	check(c.rewards()["pinecone"] >= 6, "chasing cones fills the basket (%d)" % c.rewards()["pinecone"])
	var lazy := CatchModel.new()
	lazy.start(21)
	while not lazy.done():
		lazy.update(0.05)
	check(lazy.rewards()["pinecone"] < c.rewards()["pinecone"], "standing still catches less")
	var frost := CatchModel.new()
	frost.start(1)
	frost.cones = 2
	frost._catch({"kind": "frost", "x": 0.5})
	check(frost.cones == 1 and frost.frost == 1, "frost clumps break a cone")


func dig_rules() -> void:
	var d := DigModel.new()
	d.start(5)
	check(d.treasures.size() == 3 and d.remaining() == 3, "three buried treasures")
	var first: int = d.treasures.keys()[0]
	check(d.heat(first) == 0, "heat is zero on a treasure")
	for i in d.treasures.keys():
		d.dig(i)
	check(d.done() and d.found["stone"] == 1 and d.found["charcoal"] == 2, "finding everything pays it all")
	check(d.dig(0) == "", "a finished dig refuses more")
	var e := DigModel.new()
	e.start(6)
	var empty := -1
	for i in DigModel.SIZE * DigModel.SIZE:
		if not e.treasures.has(i):
			empty = i
			break
	check(e.dig(empty) == "empty" and e.dig(empty) == "", "cannot dig the same tile twice")
	check(e.heat(empty) >= 1, "empty tiles hint the distance")
	for i in DigModel.SIZE * DigModel.SIZE:
		e.dig(i)
	check(e.digs_left == 0 and e.done(), "digs run out")


func moth_rules() -> void:
	check(MothRules.chance(1.0, 5.0, false, 0) > 0.6, "a close calm swing catches")
	check(MothRules.chance(1.0, 5.0, true, 0) < MothRules.chance(1.0, 5.0, false, 0), "running spooks moths")
	check(MothRules.chance(3.0, 5.0, false, 0) == 0.0 and MothRules.chance(3.0, 5.0, false, 1) > 0.0, "a fine net reaches farther")
	check(MothRules.chance(1.0, 60.0, false, 1) == 0.0, "must face the moth")
	check(MothRules.rewards(true).has("stone"), "golden moths carry a stone")


func wraith_rules() -> void:
	var script: GDScript = load("res://scripts/actors/frost_wraith.gd")
	var p := Vector3(20, 0, 0)
	for i in 300:
		p = script.step_toward(p, Vector3.ZERO, 6.0, [], 0.1)
	check(p.length() > 5.0 * script.LIGHT_RESPECT and p.length() < 6.5, "wraith waits at the light edge")
	var q := Vector3(20, 0, 0)
	for i in 300:
		q = script.step_toward(q, Vector3.ZERO, 1.0, [], 0.1)
	check(q.length() < script.TOUCH, "wraith reaches a dark player")
	var r := Vector3(20, 0, 0)
	for i in 300:
		r = script.step_toward(r, Vector3.ZERO, 1.0, [Vector4(0, 0, 0, CampfireState.WARM_RADIUS)], 0.1)
	check(r.length() > CampfireState.WARM_RADIUS, "wraith keeps away from a campfire")
	check(script.chill_at(1.0) > script.chill_at(3.0) and script.chill_at(10.0) == 0.0, "chill fades with distance")


# ── 장면 ─────────────────────────────────────────────

func smoke_scene() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn")
	var world: Node = scene.instantiate()
	world.set_meta("skip_save", true)
	root.add_child(world)
	for i in 10:
		await process_frame
	check(world.player != null, "main scene loads")
	check(world.fire_sources().size() >= 1, "starting campfire burns")
	check(world.animals.get_child_count() == world.RABBITS + world.DEER, "animals spawned")
	check(world.forest.tree_count() > 200, "forest planted")
	check(world.beacons.get_child_count() == SurvivalState.BEACON_COUNT, "beacons placed")
	check(world.dig_sites.get_child_count() > 0 and world.moth_patches.get_child_count() > 0, "minigame spots placed")
	world.start_game(false)
	var before: int = world.fires.get_child_count()
	world.state.ember = 60.0
	world.state.inventory["branch"] = 3
	world.plant_campfire()
	check(world.fires.get_child_count() == before + 1, "F plants a campfire in the world")
	for kind in ["fishing", "rhythm", "kiln", "catch", "dig"]:
		world.state.inventory["branch"] = 5
		world.open_minigame(kind, null)
		await process_frame
		check(world.active_minigame != null, "minigame opens: " + kind)
		world.close_minigame({})
		await process_frame
		check(world.active_minigame == null, "minigame closes: " + kind)
	world.open_shop()
	await process_frame
	check(world.menu.showing_shop(), "shop opens")
	world.menu.resume()
	world.state.clock = SurvivalState.DAY_SECONDS + 5.0
	world.wraith_timer = 0.0
	for i in 5:
		await process_frame
	check(world.wraiths.get_child_count() >= 1, "wraith appears at night")
	world.state.die("test")
	world.respawn()
	check(not world.state.dead, "respawn")
	world.queue_free()
	await process_frame
