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
	# 내 저장·기록·설정 파일은 건드리지 않는다.
	SaveGame.path = "user://test_save.json"
	Records.path = "user://test_records.json"
	Settings.path = "user://test_settings.cfg"
	_clean_files()
	ember_rules()
	fuel_rules()
	food_rules()
	campfire_rules()
	death_rules()
	day_rules()
	upgrade_rules()
	save_rules()
	start_rules()
	crafting_rules()
	controls_rules()
	weather_rules()
	desert_rules()
	tutorial_rules()
	records_rules()
	korean_rules()
	mission_rules()
	character_rules()
	backup_rules()
	fix_rules_2_14()
	twig_rules()
	online_rules()
	rules_2_16()
	nickname_rules()
	rules_2_17()
	rules_2_18()
	rules_2_19()
	fishing_rules()
	rhythm_rules()
	kiln_rules()
	catch_rules()
	dig_rules()
	moth_rules()
	wraith_rules()
	if OS.get_cmdline_user_args().has("217"):
		# 2.17 장면만(고치는 동안 빨리 돌리기)
		await scene_2_17()
		await create_timer(0.15).timeout
	elif OS.get_cmdline_user_args().has("218"):
		await scene_2_18()
		await create_timer(0.15).timeout
	elif OS.get_cmdline_user_args().has("219"):
		await scene_2_19()
		await create_timer(0.15).timeout
	elif not OS.get_cmdline_user_args().has("core"):
		await smoke_scene()
		await desert_scene()
		await continue_after_death()
		await new_game_confirm()
		await scene_2_14()
		await scene_2_16()
		await scene_2_17()
		await scene_2_18()
		await scene_2_19()
		# 마지막 월드를 지운 뒤 오디오 스레드가 반복 재생 중인 소리를 놓도록 기다린다.
		await create_timer(0.15).timeout
	_clean_files()
	print("%d checks, %d failed" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _clean_files() -> void:
	SaveGame.erase()
	for f in [Records.path, Settings.path]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))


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
	check(is_equal_approx(s.ember, 50.0 - SurvivalState.EMBER_DECAY_DAY * Characters.ember_factor(s.character) * 100.0), "ember decays by day")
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


# ── 2.1: 맨손 시작과 제작 ─────────────────────────────

func start_rules() -> void:
	var s := SurvivalState.new()
	check(s.count("branch") == 2 and s.count("berry") == 2, "start with two branches and two berries")
	var bare := true
	for id in Items.TOOLS:
		bare = bare and not s.has_tool(id)
	check(bare, "start bare-handed")
	check(Items.label("berry") == "산딸기", "berries are called 산딸기")
	s.add("rock", 5)
	s.die("test")
	s.respawn()
	check(s.count("rock") == 0 and s.count("branch") == 2, "death drops the bag and gives a fresh start kit")
	var t := fresh()
	t.tools["axe"] = true
	t.add("rock", 3)
	t.wear["axe"] = 40
	t.die("test")
	# 2.18: 가방 물건과 도구는 쓰러진 자리에 모두 떨군다(닳음은 남아 다시 주우면 이어 쓴다)
	check(not t.has_tool("axe") and int(t.death_drop.get("axe", 0)) == 1 and int(t.death_drop.get("rock", 0)) == 3, "death drops the bag and the tools where you fell")
	t.respawn()
	t.grant({"axe": 1})
	check(t.has_tool("axe") and Durability.left(t, "axe") == 40, "a dropped tool picked up again keeps its wear")


func crafting_rules() -> void:
	var s := fresh()
	check(Crafting.make(s, "axe", false) != "" and not s.has_tool("axe"), "no axe without materials")
	s.add("branch", 2)
	s.add("rock", 2)
	s.add("fiber", 2)
	check(Crafting.make(s, "axe", false) == "" and s.has_tool("axe"), "craft a stone axe")
	check(s.count("branch") == 0 and s.count("rock") == 0 and s.count("fiber") == 0, "crafting spends materials")
	s.add("branch", 2)
	s.add("rock", 2)
	s.add("fiber", 2)
	check(Crafting.why_not(s, "axe", false) == "이미 가지고 있습니다", "a tool is made only once")
	s.add("scrap", 5)
	s.add("log", 2)
	s.add("resin", 2)
	check(Crafting.make(s, "gun", false) != "" and not s.has_tool("gun"), "the gun needs the workbench")
	check(Crafting.make(s, "gun", true) == "" and s.has_tool("gun"), "craft the gun at the workbench")
	s.add("rock", 1)
	s.add("fiber", 1)
	check(Crafting.make(s, "spear", false) == "" and s.count("spear") == 1, "spears stack in the bag")
	s.add("charcoal", 1)
	s.add("sulfur", 1)
	check(Crafting.make(s, "powder", true) == "" and s.count("powder") == 3, "grind gunpowder")
	var known := true
	for r in Crafting.RECIPES:
		for k in r["needs"]:
			known = known and Items.DATA.has(k)
	check(known, "every recipe uses known materials")


func controls_rules() -> void:
	Settings.binds = {}
	Controls.setup()
	check(Controls.fmt("연료 ({feed})") == "연료 (Q)", "hints name the current key")
	check(Controls.hint("attack", "베기").begins_with("좌클릭"), "mouse buttons have Korean names")
	var g := InputEventKey.new()
	g.physical_keycode = KEY_G
	Controls.rebind("feed", g)
	check(Controls.fmt("{feed}") == "G", "rebinding changes the hint")
	var q := InputEventKey.new()
	q.physical_keycode = KEY_E
	Controls.rebind("feed", q)
	check(Controls.current_code("use") == "key:%d" % KEY_G, "a taken key swaps with the old one")
	Controls.reset()
	check(Controls.fmt("{feed}/{use}") == "Q/E", "reset restores the default keys")


func weather_rules() -> void:
	var script: GDScript = load("res://scripts/world/weather.gd")
	var a: Array = script.plan_day(42, 3)
	var b: Array = script.plan_day(42, 3)
	check(str(a) == str(b), "weather follows the seed")
	var some_rain := false
	for d in 20:
		for e in script.plan_day(7, d):
			some_rain = some_rain or e.kind in ["rain", "storm"]
	check(some_rain, "rain comes within twenty days")
	var dry := SurvivalState.new()
	var wet := SurvivalState.new()
	wet.rain = 1.0
	var under := SurvivalState.new()
	under.rain = 1.0
	under.sheltered = true
	check(wet.decay_rate() > dry.decay_rate() and is_equal_approx(under.decay_rate(), dry.decay_rate()), "rain soaks the ember unless sheltered")
	var car := SurvivalState.new()
	car.vehicle = "car"
	check(car.decay_rate() > dry.decay_rate(), "engines burn the ember")
	var f := CampfireState.new()
	var g := CampfireState.new()
	f.tick(60.0, 0.0)
	g.tick(60.0, 1.0)
	check(g.fuel < f.fuel, "rain eats campfire fuel")


func tutorial_rules() -> void:
	var t := Tutorial.new()
	check(t.current()["id"] == "sticks", "the first task is picking up sticks")
	for i in 3:
		t.event(null, "gather_stick")
	check(t.current()["id"] == "feed", "three sticks finish the first task")
	t.event(null, "feed")
	check(t.current()["id"] == "stuff", "feeding the lantern comes next")
	var copy := Tutorial.new()
	copy.load_dict(t.to_dict())
	check(copy.current()["id"] == "stuff", "tutorial progress is saved")


func records_rules() -> void:
	var s := SurvivalState.new()
	Records.note_day(5)
	check(int(Records.read()["best_day"]) == 4, "the longest survival is remembered")
	Records.note_day(3)
	check(int(Records.read()["best_day"]) == 4, "shorter runs keep the record")
	s.clock = SurvivalState.PERIOD * 2.0 + 10.0
	Records.finish(s)
	check(int(Records.read()["endings"]) == 1 and int(Records.read()["fastest_end"]) == 3, "an ending is recorded with its day")


# ── 장면 ─────────────────────────────────────────────

func frames(n: int) -> void:
	for i in n:
		await process_frame


func make_world(mode: String, seed_value: int) -> Node:
	World.next_mode = mode
	World.next_seed = seed_value
	var world: Node = load("res://scenes/main.tscn").instantiate()
	world.set_meta("skip_save", true)
	root.add_child(world)
	var guard := 0
	while not world.built and guard < 2000:
		guard += 1
		await process_frame
	# 2.18: 나무 베기는 도끼가 닿는 순간(0.42초 뒤)에 맞는다. 검사는 바로 맞게 한다.
	world.interact.chop_delay = 0.0
	return world


## 바라보게 하기
func face(world: Node, p: Vector3) -> void:
	var pl: Node = world.player
	var to: Vector3 = p - pl.camera.global_position
	pl.rotation.y = atan2(-to.x, -to.z)
	pl.camera.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())


func stand(world: Node, at: Vector3) -> void:
	world.player.global_position = Vector3(at.x, world.terrain.height_at(at.x, at.z) + 0.05, at.z)
	world.player.velocity = Vector3.ZERO


## 2.11: 토끼·사슴은 다가가도 달아나지 않는다. 한 대 맞으면 몇 초 동안 방향을 자꾸 바꾸며
## 이리저리 달아나고(곧장 멀어지지 않음), 그 뒤에는 다시 차분해진다. (사용자 요청)
func prey_rules(world: Node) -> void:
	stand(world, Vector3(0, 0, 6))
	await frames(5)
	var prey := {}
	for kind_name in ["deer", "rabbit"]:
		var nd := INF
		for a in world.animals.get_children():
			if a.kind == kind_name and a.alive():
				var dd: float = a.global_position.distance_to(world.player_position())
				if dd < nd:
					nd = dd
					prey[kind_name] = a
	var calm := true
	for kind_name in prey:
		var a: Node = prey[kind_name]
		stand(world, a.global_position + Vector3(2.0, 0, 0.6))
		for k in 60:
			await physics_frame
		if a.flee_timer > 0.0:
			calm = false
	check(calm, "deer and rabbits do not run away when the player walks right up to them")
	var deer: Node = prey["deer"]
	deer.scare(world.player_position())
	check(deer.flee_timer <= 0.0, "a gunshot or a torch does not make a deer run before it is hit")
	stand(world, deer.global_position + Vector3(2.0, 0, 0.6))
	await physics_frame
	var hp_before: int = deer.health
	deer.hit(1, world.player_position())
	check(deer.flee_timer > 0.0 and deer.health == hp_before - 1, "a hit deer panics")
	var turns := 0
	var last: Vector3 = deer.heading
	var path := 0.0
	var from: Vector3 = deer.global_position
	var prev: Vector3 = from
	for k in 240:
		await physics_frame
		if deer.heading.angle_to(last) > 0.6:
			turns += 1
		last = deer.heading
		path += Vector2(deer.global_position.x - prev.x, deer.global_position.z - prev.z).length()
		prev = deer.global_position
	var net := Vector2(prev.x - from.x, prev.z - from.z).length()
	check(turns >= 3 and path > 8.0 and net < path * 0.8, "a panicking deer darts about instead of running straight away (%d turns, %.1fm path, %.1fm away)" % [turns, path, net])
	for k in 600:
		if deer.flee_timer <= 0.0:
			break
		await physics_frame
	stand(world, deer.global_position + Vector3(1.6, 0, 0))
	for k in 60:
		await physics_frame
	check(deer.flee_timer <= 0.0, "after the panic the deer calms down and lets the player come close again")
	var rabbit: Node = prey["rabbit"]
	var killed: bool = rabbit.hit(1, world.player_position())
	check(not killed and rabbit.flee_timer > 0.0, "a rabbit survives one punch and runs off (an axe or spear still takes it at once)")


func smoke_scene() -> void:
	var world: Node = await make_world("new", 4242)
	check(world.built and world.player != null and world.playing, "a new 1 km forest is built")
	check(world.forest.tree_count() > 3000, "the forest is large")
	var kinds := {}
	for l in world.terrain.lakes:
		kinds[l["kind"]] = true
	check(kinds.has("big") and kinds.has("pond"), "lakes are placed")
	check(world.terrain.desert_at(world.terrain.desert_c.x, world.terrain.desert_c.y) > 0.8, "a desert is placed")
	check(world.beacons.get_child_count() == SurvivalState.BEACON_COUNT, "three beacons are placed")
	check(world.vehicles.get_child_count() == 3, "car, boat and plane wait for repair")
	check(world.fire_sources().size() >= 1, "the starting campfire burns")
	# 짐승과 새는 2.0처럼 처음부터 맵 곳곳에 있다 (2.1 초판 버그: 플레이어 50m 밖에서만 생기고 멀어지면 사라짐)
	for k in 30:
		if world.spawner.populated:
			break
		await frames(1)
	var sp: Node = world.spawner
	var all_there := true
	for kind in sp.POPULATION:
		if sp.count_alive(kind) != int(sp.POPULATION[kind]):
			all_there = false
	check(all_there, "rabbits, deer, boars and the 2.16 animals live all over the map from the start")
	var quads := [0, 0, 0, 0]
	var near_camp := 0
	for a in world.animals.get_children():
		quads[(1 if a.global_position.x > 0.0 else 0) + (2 if a.global_position.z > 0.0 else 0)] += 1
		if Vector2(a.global_position.x, a.global_position.z).length() < 80.0:
			near_camp += 1
	check(quads.min() >= world.animals.get_child_count() / 10, "animals are spread over every part of the map")
	check(near_camp >= 4, "some animals are near the camp at the start")
	var flocks := {}
	for f in world.birds.get_children():
		flocks[f.kind] = int(flocks.get(f.kind, 0)) + 1
	check(int(flocks.get("duck", 0)) >= 4 and int(flocks.get("crow", 0)) == sp.CROW_FLOCKS, "ducks swim on lakes and crows rest in meadows")
	check(int(flocks.get("magpie", 0)) == sp.MAGPIE_FLOCKS and int(flocks.get("eagle", 0)) == sp.EAGLES, "2.16: magpie flocks and eagles live on the map")
	var before: int = world.animals.get_child_count()
	stand(world, Vector3(world.terrain.desert_c.x, 0, world.terrain.desert_c.y))
	await frames(200)
	check(world.animals.get_child_count() == before, "animals stay when the player goes far away")
	var victims := 0
	for a in world.animals.get_children():
		if a.kind == "rabbit" and victims < 3:
			a.queue_free()
			victims += 1
	await frames(1)
	var p_far: Vector3 = world.player_position()
	sp._refill(p_far)
	var refilled: bool = sp.count_alive("rabbit") > int(sp.POPULATION["rabbit"]) - 3
	var newest: Node = world.animals.get_child(world.animals.get_child_count() - 1)
	check(refilled and newest.global_position.distance_to(p_far) >= sp.REFILL_AWAY - 1.0, "hunted animals come back far from the player")
	await prey_rules(world)
	stand(world, Vector3(0, 0, 6))
	await frames(5)
	var s: SurvivalState = world.state
	# 맨손으로 가지 꺾기, 도끼로 베기
	var forest: Node = world.forest
	var best := -1
	var bd := 1e9
	for i in forest.positions.size():
		var d: float = forest.positions[i].distance_to(Vector3.ZERO)
		if forest.standing(i) and forest.kinds[i] != 2 and forest.branches[i] > 0 and d > 8.0 and d < bd and world.terrain.normal_at(forest.positions[i].x, forest.positions[i].z).y > 0.95:
			bd = d
			best = i
	var tp: Vector3 = forest.positions[best]
	stand(world, tp + Vector3(1.6, 0, 0.7))
	await frames(25)
	face(world, tp + Vector3(0, 1.2, 0))
	await frames(2)
	world.interact.refresh()
	check(world.interact.aim.get("type", "") == "node", "aim at a tree")
	var b0 := s.count("branch")
	world.interact.primary()
	check(s.count("branch") == b0 + 1, "bare hands snap a branch")
	s.tools["axe"] = true
	var hits := 0
	while (not forest.cutting.has(best) or forest.cutting[best].phase == 0) and hits < 12:
		world.player.cooldown = 0.0
		face(world, tp + Vector3(0, 1.0, 0))
		world.interact.refresh()
		world.interact.primary()
		hits += 1
		await frames(2)
	check(hits >= 2 and not forest.standing(best), "the axe takes several chops")
	var tree: Node = forest.cutting.get(best)
	check(tree != null and tree.phase != 0, "the cut tree starts to fall")
	for k in 900:
		if tree.phase == 4:
			break
		tree._process(1.0 / 60.0)
	check(tree.phase == 4, "the tree settles on the ground")
	check(absf(tree.theta - tree.land_theta) < 0.05, "the trunk lies at its landing angle")
	check(is_instance_valid(tree.log_body), "the fallen trunk can be aimed at")
	var before_logs := s.count("log")
	for k in 6:
		if not is_instance_valid(tree) or tree.phase == 5:
			break
		world.player.cooldown = 0.0
		world.interact._split(tree.log_body)
	await frames(10)
	var drops: int = world.pickups.get_child_count()
	check(drops >= 2, "the split trunk drops logs")
	for p in world.pickups.get_children():
		p.age = 1.0
		world.collect_pickup(p)
	await frames(40)
	check(s.count("log") > before_logs, "logs are picked up")
	check(forest.stumps.has(best), "a stump stays behind")
	# 다른 나무는 같은 시드라도 다르게 쓰러진다
	var fall_dirs := {}
	for i in [best + 1, best + 2, best + 3]:
		var probe := Node3D.new()
		probe.set_script(load("res://scripts/world/felled_tree.gd"))
		probe.setup(forest, i, forest.kinds[i], forest.scales[i], forest.yaws[i], forest.leafs[i], forest.meshes[forest.kinds[i]], 3)
		fall_dirs[str(probe.fall_dir.snapped(Vector3.ONE * 0.01))] = true
		probe.free()
	check(fall_dirs.size() == 3, "each tree falls its own way")
	# 제작과 작업대
	s.add("scrap", 6)
	s.add("log", 2)
	s.add("resin", 2)
	stand(world, world.plan["bench"] + Vector3(1.5, 0, 0))
	await frames(3)
	check(world.near_bench(), "the workbench is at the camp")
	check(world.craft("gun") == "" and s.has_tool("gun"), "craft a gun at the bench")
	# 총
	s.add("powder", 2)
	s.add("bullet", 2)
	world.player.select("gun")
	world.interact.gun_loaded = true
	world.player.cooldown = 0.0
	world.interact.primary()
	check(not world.interact.gun_loaded and s.stats["shots"] == 1, "the gun fires once")
	world.interact.start_reload()
	for k in 400:
		if world.interact.gun_loaded:
			break
		await frames(1)
	check(world.interact.gun_loaded and s.count("powder") == 1 and s.count("bullet") == 1, "reloading spends powder and a bullet")
	# 창 던지기
	world.player.select("hand")
	s.add("spear", 1)
	world.player.select("spear")
	world.player.cooldown = 0.0
	world.interact.secondary(true)
	await frames(30)
	world.interact.secondary(false)
	await frames(5)
	check(s.count("spear") == 0, "a thrown spear leaves the hand")
	# 탈것
	var car: Node = null
	for v in world.vehicles.get_children():
		if v.kind == "car":
			car = v
	var need: Dictionary = car.missing()
	for id in need:
		s.add(id, int(need[id]))
	stand(world, car.global_position + car.global_transform.basis.x * 2.5)
	world.use_vehicle(car)
	check(car.repaired, "the car is repaired with scrap, logs and hide")
	world.use_vehicle(car)
	await frames(2)
	check(world.player.vehicle == car and s.vehicle == "car", "get in the car")
	var start: Vector3 = car.global_position
	Input.action_press("move_forward")
	await frames(90)
	Input.action_release("move_forward")
	check(car.global_position.distance_to(start) > 1.0, "the car drives")
	# 비탈에서 차체가 기울면 앉은 자리와 시선도 함께 기운다
	# (2.1 첫 판 버그: 모래 언덕을 내려갈 때 좌석 등받이가 눈앞으로 와 화면을 가림)
	car.model.transform.basis = Basis()
	world.player._ride(1.0 / 60.0)
	var eye_flat: Vector3 = car.model.global_transform.affine_inverse() * world.player.camera.global_position
	car.model.transform.basis = Basis(Vector3.RIGHT, -0.5)
	world.player._ride(1.0 / 60.0)
	var eye_tilt: Vector3 = car.model.global_transform.affine_inverse() * world.player.camera.global_position
	var seat_back: Vector3 = car.model.global_transform * Vector3(-0.4, 1.3, 0.64)
	var ahead: Vector3 = -world.player.camera.global_transform.basis.z
	check(eye_flat.distance_to(eye_tilt) < 0.05 and ahead.dot(seat_back - world.player.camera.global_position) < 0.0,
		"on a slope the seat and the view tilt with the car body")
	world.exit_vehicle(true)
	await frames(3)
	check(world.player.vehicle == null and s.vehicle == "" and world.player.head.transform.basis.is_equal_approx(Basis()),
		"get out of the car (the view is upright again)")
	# 밤과 서리귀
	s.clock = SurvivalState.DAY_SECONDS + 30.0
	world.spawner.wraith_timer = 0.0
	await frames(8)
	check(world.wraiths.get_child_count() >= 1, "wraiths come at night")
	# 저장 왕복 (베다 만 나무도 홈이 그대로 남아야 한다)
	var half := -1
	for i in forest.positions.size():
		if i != best and forest.standing(i) and forest.kinds[i] == 0 and not forest.cutting.has(i):
			half = i
			break
	forest.chop(half, forest.positions[half] + Vector3(1, 0, 0))
	forest.chop(half, forest.positions[half] + Vector3(1, 0, 0))
	var half_hp: int = forest.cutting[half].hp
	var snap: Dictionary = SaveGame.snapshot(world)
	var parsed: Variant = JSON.parse_string(JSON.stringify(snap))
	check(parsed is Dictionary and int(parsed["version"]) == SaveGame.VERSION, "the save is plain JSON")
	check((parsed["felled"] as Dictionary).has(str(best)), "felled trees are saved")
	check((parsed["cutting"] as Dictionary).has(str(half)), "half-chopped trees are saved")
	var world2: Node = await make_world("new", 4242)
	SaveGame.apply(world2, parsed)
	await frames(3)
	check(not world2.forest.standing(best) and world2.state.has_tool("gun"), "a save restores the felled tree and tools")
	check(world2.forest.cutting.has(half) and world2.forest.cutting[half].hp == half_hp and world2.forest.cutting[half].phase == 0,
		"a save restores the notch of a half-chopped tree")
	var car2: Node = null
	for v in world2.vehicles.get_children():
		if v.kind == "car":
			car2 = v
	check(car2.repaired, "a save keeps repaired vehicles")
	world2.queue_free()
	await frames(2)
	# 미니게임 창은 아래에 붙고 위쪽은 비워 둔다 (2.0 버그: HUD를 가림)
	for kind in ["fishing", "rhythm", "kiln", "catch", "dig"]:
		s.inventory["branch"] = 8
		world.open_minigame(kind, null)
		await frames(2)
		var panel: Control = world.active_minigame
		check(panel != null, "minigame opens: " + kind)
		if panel != null:
			var r: Rect2 = panel.panel_rect()
			check(r.position.y >= 64.0 and r.end.y <= panel.size.y + 1.0, "minigame panel leaves the top HUD free: " + kind)
		world.close_minigame({})
		await frames(2)
		check(world.active_minigame == null, "minigame closes: " + kind)
	for show in ["show_inventory", "show_map", "show_shop", "show_lan"]:
		world.menu.call(show)
		await frames(2)
		check(world.menu.is_open(), "menu opens: " + show)
		world.menu.resume()
	world.menu.show_craft(true)
	await frames(2)
	check(world.menu.is_open(), "craft menu opens")
	world.menu.resume()
	s.die("test")
	await frames(3)
	check(world.death_shown, "the death screen shows")
	world.respawn()
	check(not s.dead, "respawn")
	world.queue_free()
	await frames(2)


## 2.0 버그: 죽은 채 저장된 판을 이어하면 사망 화면이 뜨지 않아 아무것도 할 수 없었다.
func continue_after_death() -> void:
	var world: Node = await make_world("new", 777)
	world.remove_meta("skip_save")
	world.state.die("test")
	await frames(3)
	world.autosave()
	check(SaveGame.exists(), "a game is saved")
	world.set_meta("skip_save", true)
	world.queue_free()
	await frames(2)
	var again: Node = await make_world("continue", 0)
	await frames(5)
	check(again.state.dead and again.death_shown and again.menu.is_open(), "continuing a dead save shows the death screen")
	again.respawn()
	await frames(2)
	check(not again.state.dead and not again.menu.is_open(), "respawn from a continued save")
	again.queue_free()
	await frames(2)


## 2.0 버그: '새로 시작'이 묻지 않고 저장을 지웠다.
func new_game_confirm() -> void:
	check(SaveGame.exists(), "a save exists before the new game test")
	var world: Node = await make_world("", 0)
	await frames(3)
	world.menu._ask_new_game()
	await frames(2)
	check(SaveGame.exists() and world.menu.current == "confirm", "new game asks before erasing the save")
	world.menu._back_from_confirm()
	await frames(2)
	check(SaveGame.exists() and world.menu.current == "title", "cancel keeps the save")
	world.queue_free()
	await frames(2)


func desert_rules() -> void:
	check(is_equal_approx(DesertRules.HOUR * 24, SurvivalState.PERIOD), "the storm cycle divides the day into 24 hours")
	for clock: float in [0.0, DesertRules.HOUR, SurvivalState.PERIOD]:
		check(DesertRules.storm_level(clock + 5) == 1.0 and DesertRules.storm_level(clock + 25) == 0.0, "sandstorm rises and clears every hour")
		# 2.13: 두 배 길어진 폭풍 (예전에는 13초에 걷혔다)
		check(DesertRules.storm_level(clock + 20) == 1.0, "2.13 sandstorm lasts twice as long")
	check(is_equal_approx(DesertRules.until_storm(2 * DesertRules.HOUR - 4.5), 4.5), "warning follows the world clock")
	check(not DesertRules.touches_cactus(Vector3(0, 3, 0), Vector3.ZERO, 1.0), "thorns cannot reach above a cactus")
	check(not DesertRules.under_roof(Vector3(0, 5, 0), Vector3.ZERO), "standing on top of a tent is exposed")
	check(DesertRules.nearest(Vector3.ZERO, []) == Vector3.INF, "empty shelter list has no marker")


## 2.11에서 수직 이륙하던 작은 못을 포함해, 모든 오리 떼의 이륙과 착수를 추적한다.
func duck_rules(world: Node) -> void:
	var lakes := {}
	for flock in world.birds.get_children():
		if flock.kind != "duck":
			continue
		lakes[flock.lake.kind] = true
		var afloat := true
		var flight_ok := true
		var horizontal := true
		var touchdown := true
		for step: float in [1.0 / 30.0, 1.0 / 60.0]:
			var start: Vector3 = flock.center
			for b in flock.birds:
				afloat = afloat and DuckFlight.open_water(world.terrain, b.pos)
			flock.take_off(start + Vector3(3, 0, 2))
			flight_ok = flight_ok and flock.mode == "fly" and start.distance_to(flock.target) >= 5.0
			var ticks := 0
			while flock.mode == "fly" and ticks < 1500:
				flock._process(step)
				ticks += 1
				for b in flock.birds:
					flight_ok = flight_ok and absf(b.vel.y) < 10.0 and b.pos.y > world.terrain.height_at(b.pos.x, b.pos.z)
					if b.pos.y > TerrainField.WATER_Y + 0.65:
						horizontal = horizontal and Vector2(b.pos.x - b.start.x, b.pos.z - b.start.z).length() > 0.35
			touchdown = touchdown and flock.mode == "rest" and flock.center == flock.target
			for b in flock.birds:
				touchdown = touchdown and absf(b.pos.y - DuckFlight.SURFACE) < 0.025 and absf(b.vel.y) < 0.5
				touchdown = touchdown and DuckFlight.open_water(world.terrain, b.pos) and world.terrain.lake_at(b.pos.x, b.pos.z).id == flock.lake.id
			flock._process(step)
			for b in flock.birds:
				touchdown = touchdown and absf(b.pos.y - DuckFlight.SURFACE) < 0.025
		check(afloat and flight_ok, "ducks start on open water and clear the shore")
		check(horizontal and touchdown, "ducks travel horizontally and slow to a floating landing")
	check(lakes.has("big") and lakes.has("pond") and lakes.has("oasis"), "flights cover a small pond, the island lake and the oasis")


func desert_scene() -> void:
	var world: Node = await make_world("new", 20261216)
	for i in 30:
		if world.spawner.populated:
			break
		await frames(1)
	duck_rules(world)
	var sites: Array = world.plan.shelters
	check(sites.size() >= 10, "both desert routes offer shelter")
	check(sites == Landmarks.plan(world.terrain, world.world_seed).shelters, "shelters follow the seed")
	var state: SurvivalState = world.state
	var weather: Node = world.weather
	var protected := true
	state.clock = 2 * DesertRules.HOUR + 5.0
	weather._process(0.1)
	check(weather.sand == 0.0 and not weather.nearest_shelter.is_finite(), "camp is clear even when a desert storm is active")
	for site: Vector3 in sites:
		stand(world, site)
		weather._process(0.1)
		protected = protected and weather.in_shelter and state.sheltered and weather.sand > 0.8 and not weather.sand_fx.emitting
	check(protected, "each tent stops exposure and blowing sand")
	if not sites.is_empty():
		var site: Vector3 = sites[0]
		var safe_rate := state.decay_rate()
		stand(world, site + Vector3.RIGHT * 6.0)
		state.clock = 2 * DesertRules.HOUR - 5.0
		weather._process(0.1)
		check(weather.warning_seconds == 5 and weather.nearest_shelter == site and weather.sand == 0.0, "storm countdown points to the nearest tent")
		state.clock += 10.0
		weather._process(0.1)
		check(not state.sheltered and weather.sand_fx.emitting and state.decay_rate() > safe_rate, "leaving shelter restores exposure")
		stand(world, site)
		weather._process(0.1)
		check(is_equal_approx(state.decay_rate(), safe_rate), "shelter cancels the storm penalty")
		world.scatter.show_now(site)
	var cactus := {}
	for key in world.scatter.shown:
		for entry in world.scatter.entries(key):
			if entry.type == "cactus" and world.scatter.available(entry):
				cactus = entry
				break
		if not cactus.is_empty():
			break
	check(not cactus.is_empty(), "there is a visible cactus")
	if not cactus.is_empty():
		# 중심의 조준 구를 벗어난 꼭대기에도 몸체 충돌과 맞는 안내가 나와야 한다.
		stand(world, cactus.pos + Vector3.RIGHT * 2.0)
		await physics_frame
		await physics_frame
		face(world, cactus.pos + Vector3.UP * 1.86 * cactus.s)
		world.interact.refresh()
		var hint: Dictionary = world.interact.hint()
		check(world.interact.aim.get("gid", -1) == cactus.gid and hint.get("title") == "선인장", "aiming at the cactus tip identifies the resource")
		check(not hint.get("lines", []).is_empty(), "aiming at thorns offers a harvest action")
		var feet: Vector3 = cactus.pos + Vector3.RIGHT * 0.83
		var old_shake := Settings.hit_shake
		Settings.hit_shake = true
		state.life = 100.0
		world.player.vehicle = world.vehicles.get_child(0)
		world._check_thorns(0.1, feet)
		check(state.life == 100.0, "a vehicle shields the player from thorns")
		world.player.vehicle = null
		world._check_thorns(0.1, feet)
		check(state.life == 97.0 and world.player.hit_pulse > 0 and world.hurt_flash > 0, "nearby cactus hurts and triggers hit motion")
		world.prick()
		world._check_thorns(0.5, feet)
		check(state.life == 97.0, "gathering and contact share one cooldown")
		world._check_thorns(DesertRules.THORN_INTERVAL, feet)
		check(state.life == 94.0, "prolonged contact hurts again")
		state.tools["knife"] = true
		var harvest: Dictionary = world.scatter.work(cactus.gid, state)
		check(harvest.done and harvest.hurt == 0.0 and harvest.give.get("cactus") == 1, "using a knife can harvest in one motion without a hand injury")
		world._check_thorns(DesertRules.THORN_INTERVAL, feet)
		check(state.life == 94.0, "a harvested cactus cannot sting")
		for i in 24:
			await physics_frame
		check(world.player.hit_pulse == 0.0 and is_zero_approx(world.player.camera.rotation.z), "hit motion returns to level")
		Settings.hit_shake = false
		state.life = 2.0
		world.prick()
		check(state.dead and state.life == 0.0 and world.player.hit_pulse == 0.0, "thorns still kill when hit motion is disabled")
		Settings.hit_shake = old_shake
	world.queue_free()
	await frames(2)


## 조사: 받침에 맞춰 붙는다 (2.12까지 "돌곡괭이이(가)"로 보이던 문제)
func korean_rules() -> void:
	check(Korean.josa("돌곡괭이", "이") == "돌곡괭이가", "곡괭이가")
	check(Korean.josa("화승총", "이") == "화승총이", "화승총이")
	check(Korean.josa("돌도끼", "을") == "돌도끼를", "돌도끼를")
	check(Korean.josa("송진", "를") == "송진을", "송진을")
	check(Korean.josa("돌칼", "으로") == "돌칼로", "ㄹ 받침은 로")
	check(Korean.josa("화승총", "로") == "화승총으로", "화승총으로")
	check(Korean.josa("횃불", "와") == "횃불과", "횃불과")
	check(Korean.josa("탄환 (10)", "을") == "탄환 (10)을", "괄호 숫자 뒤 받침")
	check(Korean.josa("수상비행기", "은") == "수상비행기는", "비행기는")
	# 게임에 나오는 이름 전부: 이(가)·을(를)이 남지 않는다
	var names: Array = []
	for id in Items.DATA:
		names.append(Items.label(id))
	for r in Crafting.RECIPES:
		names.append(r["name"])
	for n in names:
		var t := Korean.josa(n, "이")
		check(not t.ends_with("이이") or n.ends_with("이이"), "이 겹침 " + n)
		check(t.ends_with("이") or t.ends_with("가"), "조사 붙음 " + n)


## 2.13 임무: 사건을 세고, 끝나면 보상을 한 번만 주고, 저장에서 살아난다
func mission_rules() -> void:
	var s := fresh()
	var before := s.count("stone")
	var got := Missions.event(s, "mine")
	check(got.is_empty() and Missions.count(s, "quarry") == 1, "mission counts an event")
	Missions.event(s, "mine")
	got = Missions.event(s, "mine")
	check(got.size() == 1 and Missions.done(s, "quarry"), "mission finishes at its goal")
	check(s.count("stone") == before + 1, "mission reward goes into the bag")
	Missions.event(s, "mine")
	check(s.count("stone") == before + 1, "a finished mission never pays twice")
	check(Missions.active(s, 2).size() == 2 and not Missions.active(s, 13).has(Missions.find("quarry")), "finished missions leave the HUD list")
	var d := s.to_dict()
	var s2 := fresh()
	s2.load_dict(JSON.parse_string(JSON.stringify(d)))
	check(Missions.done(s2, "quarry"), "mission progress survives a save")
	check(Missions.clean({"quarry": 99, "nope": 3, "hunter": -5}) == {"quarry": 3, "hunter": -1}, "loaded mission values are clamped")
	var old := fresh()
	old.load_dict({"clock": 100.0})
	check(old.missions.is_empty() and old.character == "dodam", "a 2.12 save starts with no missions as 도담")
	var ids := {}
	for m in Missions.LIST:
		ids[m["id"]] = true
		check(int(m["need"]) >= 1 and not (m["reward"] as Dictionary).is_empty(), "mission %s has a goal and a reward" % m["id"])
		for k in m["reward"]:
			check(Items.DATA.has(k), "mission reward %s is a real item" % k)
	check(ids.size() == Missions.LIST.size(), "mission ids are unique")
	var dead := fresh()
	dead.dead = true
	check(Missions.event(dead, "dawn").is_empty() and Missions.count(dead, "nights") == 0, "the dead do not finish missions")


## 2.13 캐릭터: 셋, 장점, 저장
func character_rules() -> void:
	check(Characters.ORDER.size() == 3, "three characters to choose from")
	check(Characters.valid("nobody") == "dodam", "unknown character falls back to 도담")
	var a := fresh()
	a.character = "dodam"
	var b := fresh()
	b.character = "saemi"
	check(a.decay_rate() < b.decay_rate(), "도담's ember burns slower")
	check(Characters.tool_cooldown("hangyeol") < 1.0 and Characters.tool_cooldown("saemi") == 1.0, "한결 swings tools faster")
	check(Characters.run_factor("saemi") > 1.0 and Characters.reveal_factor("saemi") > 1.0, "새미 runs faster and sees farther")
	b.character = "hangyeol"
	var c := fresh()
	c.load_dict(JSON.parse_string(JSON.stringify(b.to_dict())))
	check(c.character == "hangyeol", "the chosen character survives a save")
	for id in Characters.ORDER:
		var made := Characters.build_body(id)
		var root: Node3D = made["root"]
		check((made["legs"] as Array).size() == 2 and (made["arms"] as Array).size() == 2, "%s has two legs and two arms" % id)
		root.free()


## 2.13 저장: 직전 저장을 .bak으로 두고, 본 파일이 망가지면 .bak에서 읽는다
func backup_rules() -> void:
	SaveGame.erase()
	var f := FileAccess.open(SaveGame.path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": SaveGame.VERSION, "seed": 77}))
	f.close()
	f = FileAccess.open(SaveGame.backup_path(), FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": SaveGame.VERSION, "seed": 55}))
	f.close()
	check(SaveGame.peek_seed() == 77, "the main save is read first")
	f = FileAccess.open(SaveGame.path, FileAccess.WRITE)
	f.store_string("{broken")
	f.close()
	check(SaveGame.peek_seed() == 55, "a broken save falls back to the backup")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveGame.path))
	check(SaveGame.exists() and SaveGame.peek_seed() == 55, "the backup alone still counts as a save")
	SaveGame.erase()
	check(not SaveGame.exists() and not FileAccess.file_exists(SaveGame.backup_path()), "new game erases the backup too")
	# 한글 줄바꿈 도우미: 보이는 글자는 그대로
	var w := UiKit.keep_words("숲은 다시 따뜻해졌어요")
	check(w.replace(UiKit.JOIN, "") == "숲은 다시 따뜻해졌어요" and w.contains(UiKit.JOIN), "keep_words only adds invisible joiners")
	var it := UiKit.keep_items("벤 나무 3  ·  사냥 2")
	check(it.replace(UiKit.JOIN, "").replace(UiKit.NBSP, " ") == "벤 나무 3  ·  사냥 2", "keep_items keeps the visible text")




## 2.14: 2.13에서 찾은 버그 (규칙만)
func fix_rules_2_14() -> void:
	var s := fresh()
	s.ember = 0.01
	for k in 3:
		s.tick(0.1)
	check(s.ember_out() and s.ash_left() == int(SurvivalState.ASH_GRACE), "the ash countdown starts at 45 seconds")
	for k in 100:
		s.tick(0.1)
	check(s.ash_left() == int(ceil(s.ash_timer)) and s.ash_left() >= 34 and s.ash_left() <= 35, "10 seconds later it shows about 35 seconds left, not 10 (%d)" % s.ash_left())
	var a := fresh()
	a.stats["banished"] = 3
	var b := fresh()
	b.load_dict(JSON.parse_string(JSON.stringify(a.to_dict())))
	check(int(b.stats.get("banished", 0)) == 3, "banished shadows survive a save for the ending screen")


## 2.15: 온라인 방 코드, 신호 암호, STUN 답 읽기, MQTT 길이, 연결할 주소 순서
func online_rules() -> void:
	var codes := {}
	var all_ok := true
	for k in 200:
		var c := RoomCode.generate()
		codes[c] = true
		if c.length() != RoomCode.LENGTH or RoomCode.parse(c) != c:
			all_ok = false
		for ch in "0O1IL25S8B6G":
			if c.contains(ch):
				all_ok = false
	check(all_ok and codes.size() >= 199, "room codes are 8 clear characters and differ every time")
	check(RoomCode.parse(" hk4m-7trw ") == "HK4M7TRW" and RoomCode.display("HK4M7TRW") == "HK4M-7TRW", "a typed code is tidied (case, spaces, dash)")
	check(RoomCode.parse("HK4M-7TR") == "" and RoomCode.parse("HK4M-7TR0") == "" and RoomCode.parse("") == "", "a short code or one with a confusable letter is refused")
	check(RoomCode.topic("HK4M7TRW") == RoomCode.topic("HK4M7TRW") and RoomCode.topic("HK4M7TRW") != RoomCode.topic("HK4M7TRX") and not RoomCode.topic("HK4M7TRW").contains("HK4M"), "the relay topic comes from the code without showing it")
	var msg := {"t": "knock", "ver": "2.15.0", "pub": ["1.2.3.4", 5555]}
	var sealed := RoomCode.seal("HK4M7TRW", msg)
	var opened = RoomCode.open("HK4M7TRW", sealed)
	check(opened is Dictionary and opened["t"] == "knock" and int(opened["pub"][1]) == 5555, "a sealed message opens with the same code")
	check(RoomCode.open("HK4M7TRX", sealed) == null, "another code cannot open it")
	var hexs := sealed.hex_encode()
	var needle := "1.2.3.4".to_utf8_buffer().hex_encode()
	var at := hexs.find(needle)
	while at >= 0 and at % 2 == 1:
		at = hexs.find(needle, at + 1)
	check(at < 0, "the address is not readable on the relay")
	var bad := sealed.duplicate()
	bad[20] = bad[20] ^ 1
	check(RoomCode.open("HK4M7TRW", bad) == null and RoomCode.open("HK4M7TRW", PackedByteArray([1, 2, 3])) == null, "a tampered or broken message is dropped")
	# STUN 답: XOR-MAPPED-ADDRESS 203.0.113.7:40000
	var tx := PackedByteArray([1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12])
	var resp := PackedByteArray([0x01, 0x01, 0x00, 0x0C, 0x21, 0x12, 0xA4, 0x42])
	resp.append_array(tx)
	resp.append_array(PackedByteArray([0x00, 0x20, 0x00, 0x08, 0x00, 0x01, 40000 >> 8 ^ 0x21, 40000 & 0xFF ^ 0x12, 203 ^ 0x21, 0 ^ 0x12, 113 ^ 0xA4, 7 ^ 0x42]))
	check(Stun.parse(resp, tx) == ["203.0.113.7", 40000], "a STUN answer gives my public address")
	var other := tx.duplicate()
	other[0] = 99
	check(Stun.parse(resp, other).is_empty() and Stun.request(tx).size() == 20, "an answer to another request is ignored")
	check(MqttWs._varint(0) == PackedByteArray([0]) and MqttWs._varint(127) == PackedByteArray([127]) and MqttWs._varint(128) == PackedByteArray([0x80, 0x01]) and MqttWs._varint(16383) == PackedByteArray([0xFF, 0x7F]), "MQTT lengths are encoded like the spec")
	# 연결할 주소 순서: 다른 집이면 공인 주소, 같은 집이면 공유기 안 주소부터
	var far := OnlineRoom.pick_candidates(["5.6.7.8", 40001], {"pub": ["1.2.3.4", 31431], "lan": [["192.168.0.5", 31431], ["bad", 1], ["10.0.0.2", 99999]]})
	check(far == [["1.2.3.4", 31431]], "from another network try the host's public address (%s)" % str(far))
	var near := OnlineRoom.pick_candidates(["1.2.3.4", 40001], {"pub": ["1.2.3.4", 31431], "lan": [["192.168.0.5", 31431]]})
	check(near == [["192.168.0.5", 31431], ["1.2.3.4", 31431]], "in the same house try the inside address first")
	var blind := OnlineRoom.pick_candidates([], {"pub": [], "lan": [["192.168.0.5", 31431], ["192.168.0.5", 31431]]})
	check(blind == [["192.168.0.5", 31431]], "without public addresses try the inside ones (no repeats)")
	check(Net.is_private_v4("192.168.0.5") and Net.is_private_v4("26.12.0.3") and Net.is_private_v4("172.20.1.1") and not Net.is_private_v4("172.40.1.1") and not Net.is_private_v4("8.8.8.8"), "home and Radmin VPN addresses are shown for LAN")
	check(Net.online_error("rejected", "full").contains("8명") and Net.online_error("direct", "").contains("Radmin"), "failures explain what to do")


## 2.14: 나무마다 0~3개의 곁가지 (사용자 요청)
func twig_rules() -> void:
	var counts := [0, 0, 0, 0]
	var same := true
	for i in 2000:
		var n := Twigs.count_for(i, 4242)
		counts[n] += 1
		if n != Twigs.count_for(i, 4242):
			same = false
	check(same, "the same forest always grows the same branches")
	check(counts.min() > 300, "trees carry 0, 1, 2 or 3 branches at random (%s)" % str(counts))
	var t0 := Twigs.slot(10, 4242, 0, 0)
	var t2 := Twigs.slot(10, 4242, 2, 0)
	check(t0.origin.y > 0.9 and t2.origin.y < 1.7 and t2.origin.y > t0.origin.y, "branches hang within arm's reach, one above another")
	check(Twigs.mesh(0) != null and Twigs.mesh(1) != null and Twigs.mesh(2) != null, "pine, maple and dead trees each have a branch model")


func _twig_tree(world: Node, n: int, kind: int = -1) -> int:
	var forest: Node = world.forest
	var best := -1
	var bd := 1e9
	for i in forest.tree_count():
		if not forest.standing(i) or forest.branch_max[i] != n or forest.branches[i] != n or (kind >= 0 and forest.kinds[i] != kind):
			continue
		var d: float = forest.positions[i].length()
		if d > 25.0 and d < bd and world.terrain.normal_at(forest.positions[i].x, forest.positions[i].z).y > 0.95:
			bd = d
			best = i
	return best


func _twig_hidden(world: Node, i: int, k: int) -> bool:
	return world.forest.twig_drawn[i * Twigs.MAX + k] == 0


## 2.14: 곁가지 꺾기와 2.13 버그 수정 (월드)
func scene_2_14() -> void:
	var world: Node = await make_world("new", 5353)
	await frames(5)
	var s: SurvivalState = world.state
	var forest: Node = world.forest
	world.player.select("hand")
	# 곁가지: 줄기에 보이고, 두 손으로 잡아 꺾어야 얻는다
	var i := _twig_tree(world, 3, 1)
	check(i >= 0, "a maple with three branches")
	check(not _twig_hidden(world, i, 0) and not _twig_hidden(world, i, 2), "its branches are drawn on the trunk")
	var mid: Vector3 = forest.twig_transform(i, 1) * Twigs.MID
	var tp: Vector3 = forest.positions[i]
	var away := Vector3(mid.x - tp.x, 0, mid.z - tp.z).normalized()
	stand(world, tp + away * 1.5)
	await frames(3)
	face(world, tp + Vector3(0, 1.3, 0) + away * 0.2)
	await frames(2)
	world.interact.refresh()
	check(world.interact.aim.get("type", "") == "node", "aim at the branchy tree")
	var b0 := s.count("branch")
	world.interact.primary()
	var gone := -1
	for k in 3:
		if not forest.has_twig(i, k):
			gone = k
	check(s.count("branch") == b0 + 1 and forest.branches[i] == 2, "bare hands snap one branch off")
	check(gone >= 0 and _twig_hidden(world, i, gone), "the snapped branch disappears from the trunk")
	check(world.player.hands.anim == "snap", "the hands play the snapping motion")
	var snapping := 0
	for c in forest.get_children():
		if c.get_script() == load("res://scripts/world/twig_snap.gd"):
			snapping += 1
	check(snapping == 1, "the branch bends and breaks off on screen")
	await create_timer(1.0).timeout
	snapping = 0
	for c in forest.get_children():
		if c.get_script() == load("res://scripts/world/twig_snap.gd"):
			snapping += 1
	check(snapping == 0, "the broken branch is gone after the motion")
	# 저장: 어느 자리가 꺾였는지까지 남는다 (2.13 저장은 개수로)
	var snap_d: Dictionary = SaveGame.snapshot(world)
	forest._set_twigs(i, 7)
	forest.apply_saved({}, snap_d["branches"], snap_d["twigs"])
	check(not forest.has_twig(i, gone) and forest.branches[i] == 2, "a save remembers which branch was snapped")
	forest.apply_saved({}, {str(i): 1}, {})
	check(forest.branches[i] == 1 and forest.has_twig(i, 0), "a 2.13 save (count only) still loads")
	forest.new_day(s.day_number() + 1)
	check(forest.branches[i] == 2, "a branch grows back each day")
	# 동료가 꺾은 가지: 내 가방은 그대로, 나무에서는 사라진다
	var b1 := s.count("branch")
	var k2: int = forest.pick_twig(i, world.player.camera.global_position, -world.player.camera.global_transform.basis.z)
	world.net._apply("snap", {"i": i, "k": k2}, 77)
	check(not forest.has_twig(i, k2) and s.count("branch") == b1, "a mate's snapped branch leaves my bag alone")
	# 가지 없는 나무
	var bare := _twig_tree(world, 0)
	if bare >= 0:
		stand(world, forest.positions[bare] + Vector3(1.4, 0, 0.4))
		await frames(3)
		face(world, forest.positions[bare] + Vector3(0, 1.2, 0))
		await frames(2)
		world.interact.refresh()
		world.player.cooldown = 0.0
		var b2 := s.count("branch")
		world.interact.primary()
		check(s.count("branch") == b2, "a tree with no branches gives nothing to bare hands")
	# 도끼로 베면 달린 곁가지도 줄기와 함께 쓰러진다
	var j := _twig_tree(world, 3)
	s.tools["axe"] = true
	forest.chop(j, forest.positions[j] + Vector3(1, 0, 0))
	var node: Node = forest.cutting[j]
	check(node.visual.get_child_count() >= 2 + 3 and _twig_hidden(world, j, 0), "a chopped tree takes its branches with it")
	# 죽고 다시 시작해 맞은 아침은 '세 번의 밤'으로 세지 않는다
	var n0 := Missions.count(s, "nights")
	s.die("검사")
	await frames(2)
	world.respawn()
	await frames(3)
	check(Missions.count(s, "nights") == n0, "a respawn morning does not count as a night survived")
	s.clock = (s.day_number()) * SurvivalState.PERIOD + 1.0
	await frames(3)
	check(Missions.count(s, "nights") == n0 + 1, "a morning reached alive still counts")
	s.clock -= SurvivalState.PERIOD * 0.5
	await frames(3)
	s.clock += SurvivalState.PERIOD * 0.5
	await frames(3)
	check(Missions.count(s, "nights") == n0 + 1, "a LAN clock pulled back and forth does not count twice")
	# 일시정지 메뉴에서 연 창은 닫으면 메뉴로
	world.menu.show_pause()
	world.menu.from_pause = true
	world.menu.show_inventory()
	world.menu.resume()
	check(world.menu.current == "pause", "closing the bag opened from the menu goes back to the menu")
	world.menu.resume()
	check(world.menu.current == "" and not paused, "closing the menu returns to the game")
	# LAN: 창을 열어도 게임이 멈추지 않고, 동료가 자른 통나무는 내 임무에 세지 않는다
	Net.test_port = 31588
	check(world.net.start_host(), "open the forest on LAN")
	for name in ["show_inventory", "show_map", "show_shop"]:
		world.menu.call(name)
		check(not paused, "on LAN %s does not freeze the game" % name)
		world.menu.resume()
	world.menu.show_craft(false)
	check(not paused, "on LAN the craft window does not freeze the game")
	var c0 := s.clock
	await create_timer(0.5).timeout
	check(s.clock > c0 + 0.3, "on LAN the clock keeps running while a window is open")
	world.menu.resume()
	var t := _twig_tree(world, 2)
	for k in 14:
		forest.chop(t, forest.positions[t] + Vector3(1, 0, 0))
		if forest.cutting.has(t) and forest.cutting[t].phase != 0:
			break
	var tree: Node = forest.cutting[t]
	for k in 900:
		if tree.phase == 4:
			break
		tree._process(1.0 / 60.0)
	var lumber0 := Missions.count(s, "lumber")
	var felled0: int = s.stats["felled"]
	for k in 12:
		if not forest.cutting.has(t):
			break
		world.net._apply("split", {"i": t}, 77)
	check(not forest.cutting.has(t) and Missions.count(s, "lumber") == lumber0 and s.stats["felled"] == felled0, "a mate's split log does not count for my lumber mission")
	world.net.shutdown()
	# LAN 들어가기에 실패한 뒤 이어하면 저장된 캐릭터 그대로
	world.menu.hide_all()
	s.character = "dodam"
	SaveGame.save_from(world)
	World.character_override = "saemi"
	world.continue_game()
	await frames(3)
	check(s.character == "dodam" and World.character_override == "", "continuing after a failed LAN join keeps the saved character")
	SaveGame.erase()
	world.queue_free()
	await frames(3)


## 2.16: 짓기·농사·새 어종 규칙(노드 없이)
func rules_2_16() -> void:
	check(Building.total_house_cost() == {"rock": 8, "log": 8, "branch": 22, "fiber": 10}, "a whole house costs stones, logs, branches and grass fibre")
	var s := fresh()
	check(Building.why_not_kind(s, "plot", 0, 0).contains("돌괭이"), "a field needs a stone hoe")
	s.tools["hoe"] = true
	s.grant({"branch": 3})
	check(Building.why_not_kind(s, "plot", 0, 0) == "", "with a hoe and three branches a field can be dug")
	check(Building.why_not_kind(s, "plot", 0, Building.MAX_PLOTS) != "", "fields have a limit")
	check(Building.why_not_kind(s, "house", 0, 0).contains("재료"), "a house needs eight stones for its base first")
	s.grant({"rock": 8})
	check(Building.why_not_kind(s, "house", 0, 0) == "" and Building.why_not_kind(s, "house", Building.MAX_HOUSES, 0) != "", "eight stones start a house, up to the house limit")
	var flat := [3.0, 3.1, 3.2, 3.0]
	check(Building.why_not_site("house", flat, false, 0.0, "") == "", "flat dry ground is a building site")
	check(Building.why_not_site("house", flat, true, 0.0, "") != "", "no building on water")
	check(Building.why_not_site("house", [3.0, 5.0], false, 0.0, "") != "", "no building on a steep slope")
	check(Building.why_not_site("plot", flat, false, 0.8, "") != "" and Building.why_not_site("house", flat, false, 0.8, "") == "", "no fields on desert sand, but houses are fine")
	check(Building.why_not_site("house", flat, false, 0.0, "나무가 있어요") == "나무가 있어요", "the reason a site is blocked is shown")
	check(not Crafting.recipe("hoe").is_empty() and Items.TOOLS.has("hoe"), "the stone hoe can be crafted")
	# 농사
	var grow := Farming.grow_seconds("corn")
	check(Farming.growth("corn", 100.0, 100.0) == 0.0 and Farming.growth("corn", 100.0, 100.0 + grow) == 1.0, "crops grow with the world clock")
	check(Farming.stage(0.0) == 0 and Farming.stage(0.2) == 1 and Farming.stage(0.6) == 2 and Farming.stage(1.0) == 3, "seed, sprout, growing, ripe")
	var ok_all := true
	for c in Farming.ORDER:
		var h := Farming.harvest(c, 77)
		if h != Farming.harvest(c, 77) or int(h.get(Farming.CROPS[c]["seed"], 0)) < 1 or h.size() < 2 or not Items.FOOD_ORDER.has(c):
			ok_all = false
	check(ok_all, "every crop gives food and at least one seed back, the same each time")
	check(Farming.CROPS["carrot"]["days"] < Farming.CROPS["pumpkin"]["days"], "pumpkins take longer than carrots")
	check(Farming.forage("tuft", 0.1) == {"carrot_seed": 1} and Farming.forage("tuft", 0.9).is_empty() and Farming.forage("rock", 0.0).is_empty(), "pulling grass sometimes finds a carrot seed")
	var cooked_ok := true
	for raw in ["potato", "corn", "pumpkin"]:
		if not Items.RAW_FOODS.has(raw):
			cooked_ok = false
	check(cooked_ok, "potatoes, corn and pumpkins can be roasted at the fire")
	# 새 어종: 작은 못에는 대형 어종이 없고, 큰 호수에서는 가끔 걸린다
	var ids := {}
	for sp in FishingModel.SPECIES:
		ids[sp["id"]] = sp.get("big", false)
	check(ids.size() == 10 and ids.has("crucian") and ids.has("catfish") and ids.has("eel") and ids["pike"] and ids["sturgeon"] and ids["pirarucu"], "six new fish, three of them big")
	var pond_big := 0
	var lake_big := 0
	for i in 600:
		var a := FishingModel.new()
		a.start(i, 0, "pond")
		if a.big():
			pond_big += 1
		var b := FishingModel.new()
		b.start(i, 0, "big")
		if b.big():
			lake_big += 1
	check(pond_big == 0 and lake_big > 10, "big fish live in big lakes, not in small ponds (%d)" % lake_big)
	var landed := 0
	var tries := 0
	var longest := 0.0
	for i in 3000:
		var f := FishingModel.new()
		f.start(9000 + i, 1, "big")
		if not f.big():
			continue
		tries += 1
		var steps := 0
		while not f.done() and steps < 10000:
			steps += 1
			if f.phase == FishingModel.Phase.BITE and f.bite_t > 0.2:
				f.press()
			var hold := f.phase == FishingModel.Phase.REEL and f.tension < 0.55 and f.thrash < 0.35
			f.update(0.02, hold)
		if f.phase == FishingModel.Phase.CAUGHT:
			landed += 1
			longest = maxf(longest, steps * 0.02)
			if landed == 1:
				check(f.length_cm >= 70 and f.message.contains("cm"), "a big catch tells its length")
		if tries >= 12:
			break
	check(tries >= 12 and landed >= 10 and longest < 150.0, "a careful angler lands big fish too, in a long but fair fight (%d/%d, longest %.0fs)" % [landed, tries, longest])


## 2.16 닉네임·채팅 글 다듬기
func nickname_rules() -> void:
	check(Nickname.clean("  날쌘   수달  ") == "날쌘 수달", "nicknames lose extra spaces")
	check(Nickname.clean("가나다라마바사아자차카타파하") == "가나다라마바사아자차카타", "nicknames are cut at twelve letters")
	check(Nickname.clean("\n\t\u200b") == "" and not Nickname.valid("   "), "an empty or invisible nickname is not a nickname")
	check(Nickname.clean("{attack}곰") == "attack곰", "nicknames cannot carry key placeholders")
	check(Nickname.unique("곰", ["곰", "곰2"]) == "곰3" and Nickname.unique("여우", ["곰"]) == "여우", "two mates with the same nickname are told apart")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var sug := Nickname.suggest(rng)
	check(Nickname.valid(sug) and sug.length() <= Nickname.MAX_LEN, "the dice suggests a short nickname (%s)" % sug)
	check(Nickname.clean_chat("  안녕\n하세요  ") == "안녕 하세요" and Nickname.clean_chat("가".repeat(300)).length() == Nickname.CHAT_LEN, "chat lines are tidied and capped")
	check(Controls.key_label("chat") == "Enter" or Controls.key_label("chat") != "?", "the chat key has a label")


## 2.16 장면: 벌꿀오소리는 물고 물러나고, 온순한 짐승은 안 덤빈다. 사막 오두막 문, 집 짓기, 밭.
func scene_2_16() -> void:
	var world: Node = await make_world("new", 4242)
	await frames(5)
	var s: SurvivalState = world.state
	check(s.count("carrot_seed") == Farming.STARTER["carrot_seed"], "a new game starts with a few carrot seeds")
	check(not world.chat.can_chat() and not world.chat.send_text("혼자"), "chat is only for playing together")
	var spot := Vector3.INF
	for r in range(30, 200, 7):
		for a in 16:
			var p := Vector3(cos(a * TAU / 16) * r, 0, sin(a * TAU / 16) * r)
			p.y = world.terrain.height_at(p.x, p.z)
			if world.builds.site_problem("house", p + Vector3(0, 0, -Building.KINDS["house"]["ahead"]), 0.0) == "":
				spot = p
				break
		if spot != Vector3.INF:
			break
	check(spot != Vector3.INF, "an open meadow for a house")
	# 벌꿀오소리
	stand(world, spot)
	await frames(2)
	var badger: Node = null
	for a in world.animals.get_children():
		if a.kind == "badger" and a.alive():
			badger = a
			break
	var life0: float = s.life
	badger.global_position = world.player_position() + Vector3(4.0, 0.3, 0.0)
	var bit := 0
	for k in 900:
		await physics_frame
		if badger.mode == "rest":
			break
	bit = badger.bites
	check(bit >= 1 and s.life < life0, "a honey badger rushes in and bites (%d bites, life %.0f → %.0f)" % [bit, life0, s.life])
	check(badger.mode == "rest" and bit <= badger.BITES, "after a few bites it backs off")
	badger.global_position = spot + Vector3(80, 0, 80)
	# 온순한 짐승
	var gentle_ok := true
	var life1: float = s.life
	for kind_name in ["turtle", "horse", "elephant", "armadillo"]:
		var g: Node = null
		for a in world.animals.get_children():
			if a.kind == kind_name and a.alive():
				g = a
				break
		if g == null:
			gentle_ok = false
			continue
		var back: Vector3 = g.global_position
		g.global_position = world.player_position() + Vector3(2.5, 0.3, 0.5)
		for k in 60:
			await physics_frame
		if kind_name in ["turtle", "armadillo"]:
			g.hit(1, world.player_position())
			await physics_frame
			check(g.curl > 0.0, "a hit %s curls up" % kind_name)
		g.global_position = back
	check(gentle_ok and s.life >= life1 - 0.01, "turtles, horses, elephants and armadillos never attack")
	# 사막 오두막
	var huts := get_nodes_in_group("cabin")
	check(huts.size() == world.plan.shelters.size() and huts.size() > 0, "every desert shelter is now a hut with a door")
	var hut: Node = huts[0]
	var site: Vector3 = hut.global_position
	world.player.global_position = site + Vector3(0, hut.floor_y + 0.2, 0)
	world.player.velocity = Vector3.ZERO
	s.clock = 2 * DesertRules.HOUR + 5.0
	for k in 3:
		await physics_frame
	world.weather._process(0.1)
	check(world.weather.indoors and world.weather.in_shelter and world.weather.door_shut and s.sheltered, "inside the hut with the door shut the sandstorm cannot reach you")
	check(hut.door.toggle() and hut.door.open, "the hut door opens with E")
	world.weather._process(0.1)
	check(world.weather.indoors and not world.weather.door_shut, "an open door lets some sand in")
	hut.door.toggle()
	# 집 짓기
	s.clock = 400.0
	s.grant({"rock": 8, "log": 8, "branch": 25, "fiber": 10})
	s.tools["hoe"] = true
	stand(world, spot)
	world.player.rotation.y = 0.0
	await frames(2)
	check(world.builds.begin("house") == "", "pick the house in the build menu")
	world.builds._update(0.0)
	check(world.builds.confirm() and world.builds.houses().size() == 1, "place the stone base")
	var house: Node = world.builds.houses()[0]
	check(house.stage == 1 and s.count("rock") == 0, "the base takes eight stones")
	while house.stage < Cabin.STAGES:
		if not world.builds.raise(house):
			break
	check(house.stage == Cabin.STAGES and house.door != null and s.count("log") == 0 and s.count("fiber") == 0, "walls, roof and door go up one stage at a time")
	check(int(s.stats["built"]) >= 1 and Missions.done(s, "house"), "finishing a house counts for the mission")
	world.player.global_position = house.global_position + Vector3(0, house.floor_y + 0.2, 0)
	world.player.velocity = Vector3.ZERO
	await physics_frame
	world.weather._process(0.1)
	check(world.weather.indoors and world.indoors(), "a finished house counts as indoors")
	# 밭
	var plotted := false
	for a in 24:
		var q: Vector3 = spot + Vector3(cos(a * 0.26) * 10.0, 0, sin(a * 0.26) * 10.0)
		stand(world, q)
		world.player.rotation.y = a * 0.7
		await physics_frame
		if world.builds.begin("plot") == "":
			world.builds._update(0.0)
			if world.builds.why == "" and world.builds.confirm():
				plotted = true
				break
		world.builds.cancel()
	check(plotted, "dig a field with the stone hoe")
	var plot: Node = world.builds.plots()[0]
	s.grant({"corn_seed": 1})
	plot.choice = "corn"
	check(plot.use() and plot.crop == "corn" and s.count("corn_seed") == 0, "plant corn")
	check(not plot.ripe() and not plot.use(), "unripe corn cannot be picked")
	s.clock += Farming.grow_seconds("corn") + 1.0
	var corn0 := s.count("corn")
	check(plot.ripe() and plot.use() and s.count("corn") > corn0 and s.count("corn_seed") >= 1 and plot.crop == "", "ripe corn is harvested with seeds to plant again")
	plot.choice = "carrot"
	plot.use()
	var snap: Dictionary = SaveGame.snapshot(world)
	world.builds.apply_saved(snap["builds"])
	await frames(2)
	var back_house: Node = world.builds.houses()[0]
	check(world.builds.houses().size() == 1 and back_house.stage == Cabin.STAGES and world.builds.plots().size() == 1 and world.builds.plots()[0].crop == "carrot", "houses and fields are saved")
	world.queue_free()
	await frames(3)


# ── 2.17 ─────────────────────────────────────────────

## 2.18 규칙(노드 없이): 내구도, 아래 칸 차례, 돌칼, 떨군 도구 주고받기
func rules_2_18() -> void:
	var s := fresh()
	s.tools["axe"] = true
	check(Durability.left(s, "axe") == Durability.max_of("axe"), "a new axe is at full durability")
	for k in Durability.max_of("axe") - 1:
		Durability.use(s, "axe")
	check(s.has_tool("axe") and Durability.left(s, "axe") == 1, "an axe wears down with use")
	check(Durability.use(s, "axe") and not s.has_tool("axe") and s.broke.has("axe"), "a worn-out axe breaks")
	check(not Durability.use(s, "axe"), "a broken axe cannot wear further")
	s.add("branch", 2)
	s.add("rock", 2)
	s.add("fiber", 2)
	s.wear["axe"] = 3
	check(Crafting.make(s, "axe", false) == "" and Durability.left(s, "axe") == Durability.max_of("axe"), "a newly made axe is brand new")
	s.add("spear", 2)
	s.wear["spear"] = 1
	check(Durability.use(s, "spear") and s.count("spear") == 1 and Durability.left(s, "spear") == Durability.max_of("spear"), "a worn spear breaks and the next one is new")
	check(Durability.left(s, "torch") == 0 and Durability.ratio(s, "torch") == 1.0, "torches burn instead of wearing")
	check(Durability.clean({"axe": 999, "nope": 3, "knife": 5}) == {"knife": 5}, "saved wear is cleaned")
	# 2.18 버그 7: 마이크 끄기
	check(VoiceRules.next_mode("ptt") == "open" and VoiceRules.next_mode("open") == "off" and VoiceRules.next_mode("off") == "ptt", "N cycles push-to-talk, open mic and off")
	check(not VoiceRules.mic_wanted("off", true, 0.0) and not VoiceRules.mic_wanted("ptt", false, VoiceRules.PTT_WARM + 1.0) and VoiceRules.mic_wanted("ptt", true, 0.0) and VoiceRules.mic_wanted("open", false, 9.0), "the mic is only opened when it is wanted")
	# 2.19: 누르고 말하기는 뗀 뒤에도 잠시 열어 두어 다음 첫마디가 잘리지 않는다(처음 누르기 전에는 열지 않는다)
	check(VoiceRules.mic_wanted("ptt", false, 5.0) and not VoiceRules.mic_wanted("ptt", false, 1.0e9), "push-to-talk keeps the mic warm between turns but not before the first press")
	# 2.18: 목소리가 점점 늦어지지 않게(받는 쪽은 조용한 틈에 따라잡고, 마이크는 쌓인 옛 소리를 버림)
	check(VoiceRules.keep_packet(0.1, 0.0) and VoiceRules.keep_packet(0.25, 0.2), "a short voice queue keeps every packet, a longer one still keeps speech")
	check(not VoiceRules.keep_packet(0.25, 0.005) and not VoiceRules.keep_packet(VoiceRules.MAX_QUEUE + 0.01, 0.3), "a late voice queue drops quiet packets, and anything past the limit")
	check(VoiceRules.mic_skip(800, 48000.0) == 0 and VoiceRules.mic_skip(48000, 48000.0) == 48000 - int(VoiceRules.MIC_KEEP * 48000.0), "after a stall only the newest microphone sound is sent")
	# 따라잡기 흉내: 보내는 쪽이 0.1% 빠르면(시계 어긋남) 받는 대기열이 끝없이 늘지 않고 한도 안에 머문다
	var q := 0.12
	var worst := 0.0
	for i in 30000:
		var lv := 0.2 if (i % 25) < 18 else 0.003
		if VoiceRules.keep_packet(q, lv):
			q += 0.04
		q = maxf(0.0, q - 0.04 / 1.001)
		worst = maxf(worst, q)
	check(worst <= VoiceRules.MAX_QUEUE + 0.05, "with clocks drifting for 20 minutes the voice delay stays bounded (%.2fs)" % worst)
	# 아래 칸: 맨손이 먼저, 그 뒤로 얻은 차례
	var h := fresh()
	check(Hotbar.sync([], h) == ["hand"], "the hotbar starts with bare hands")
	h.tools["knife"] = true
	var bar := Hotbar.sync(["hand"], h)
	h.tools["axe"] = true
	bar = Hotbar.sync(bar, h)
	h.add("spear", 1)
	bar = Hotbar.sync(bar, h)
	check(bar == ["hand", "knife", "axe", "spear"], "tools fill the hotbar in the order they were made")
	h.tools["knife"] = false
	bar = Hotbar.sync(bar, h)
	check(bar == ["hand", "axe", "spear"], "a lost tool leaves the hotbar and the rest move up")
	check(Hotbar.clean(["axe", "hand", "x", "axe"]) == ["hand", "axe"], "a saved hotbar is cleaned")
	h.hotbar = bar
	var d := h.to_dict()
	var h2 := fresh()
	h2.load_dict(d)
	check(h2.hotbar == ["hand", "axe", "spear"], "the hotbar order is saved")
	# 돌칼과 손에 보이기만 하는 도구
	check(Pvp.melee_weapon("knife", true) == "knife" and Pvp.damage("knife") > Pvp.damage("hand"), "a stone knife is a melee weapon")
	check(Pvp.melee_weapon("rod", true) == "spear" and Pvp.melee_weapon("hoe", false) == "hand", "carried tools fight like bare hands")
	# 떨군 도구도 주고받는다(하나씩)
	check(Net.clean_items({"axe": 5, "rock": 3, "x": 1}) == {"axe": 1, "rock": 3}, "dropped tools travel one at a time")
	check(Items.storable("axe") and Items.storable("rock") and not Items.storable("house"), "tools and items can lie on the ground")


func rules_2_17() -> void:
	var s := SurvivalState.new()
	s.clock = 700.0
	s.respawn(false)
	check(s.clock == 700.0 and not s.dead, "playing together, respawning keeps the shared clock")
	s.respawn()
	check(not s.is_night() and s.clock > 700.0, "alone, respawning still skips to the next morning")
	var items := Net.clean_items({"rock": 3, "nope": 5, "log": -2, "branch": 500})
	check(items == {"rock": 3, "branch": 99}, "items the host sends are cleaned (unknown, negative and huge counts)")
	check("reply" in Net.HOST_ONLY and "pickup_take" in Net.HOST_ONLY and "build" in Net.HOST_ONLY, "only the host may send replies, take shared pickups and place builds")
	pvp_rules()
	voice_rules()
	check(UiKit.initial("날쌘수달") == "날" and UiKit.initial(" maple") == "M" and UiKit.initial("") == "?", "map marks show the first letter of a name")
	var cols := {}
	for c in Net.COLORS:
		cols[c.to_html()] = true
	check(Net.COLORS.size() == Net.MAX_PLAYERS and cols.size() == Net.MAX_PLAYERS, "eight players get eight different colours")
	var kinds_ok := true
	for k in ["rabbit", "deer", "boar", "badger", "horse", "elephant"]:
		kinds_ok = kinds_ok and Net.kind_name(Net.kind_index(k)) == k
	check(kinds_ok and Net.kind_index("dragon") < 0, "animal kinds go over the wire as small numbers and come back")
	big_fish_time()
	home_rules()


## 2.17 집 안 살림, 보관 상자, 비와 토끼
func home_rules() -> void:
	var s := SurvivalState.new()
	check(Building.attaches("hearth") == "house" and Building.attaches("bed") == "house" and Building.attaches("fence") == "plot" and Building.attaches("chest") == "", "a hearth and a bed go in a house, a fence round a field, a chest anywhere")
	check(Building.why_not_kind(s, "hearth", 0, 0).contains("집"), "a hearth needs a house first")
	check(Building.why_not_kind(s, "fence", 0, 0).contains("밭"), "a fence needs a field first")
	s.grant({"rock": 10, "log": 1})
	check(Building.why_not_kind(s, "hearth", 1, 0) == "", "ten stones and a log make a hearth")
	s.grant({"log": 3, "branch": 4, "fiber": 2})
	check(Building.why_not_kind(s, "chest", 0, 0, 0) == "" and Building.why_not_kind(s, "chest", 0, 0, Building.MAX_CHESTS) != "", "a chest costs logs, branches and fibre, up to the chest limit")
	var box := {}
	for i in Building.CHEST_KINDS:
		box[Items.DATA.keys()[i]] = 1
	var other: String = Items.DATA.keys()[Building.CHEST_KINDS]
	check(Building.chest_room(box, other, 5) == 0 and Building.chest_room(box, Items.DATA.keys()[0], 500) == Building.CHEST_STACK - 1, "a chest holds 12 kinds of things, 99 of each")
	# 비: 같은 시드면 같은 비, 비를 맞은 작물은 더 자란다
	var wet := 0.0
	var rainy_day := 0
	for d in range(2, 30):
		var a := float(d - 1) * SurvivalState.PERIOD
		wet = Farming.rain_between(77, a, a + SurvivalState.PERIOD)
		if wet > 30.0:
			rainy_day = d
			break
	check(rainy_day > 0 and is_equal_approx(wet, Farming.rain_between(77, float(rainy_day - 1) * SurvivalState.PERIOD, float(rainy_day) * SurvivalState.PERIOD)), "rain over a day is the same for everyone (%.0f rain-seconds)" % wet)
	check(Farming.growth("corn", 0.0, 300.0, 100.0) > Farming.growth("corn", 0.0, 300.0, 0.0), "rain makes crops grow faster")
	check(absf(Farming.growth("corn", Farming.nibbled("corn", 0.0), 600.0) - (Farming.growth("corn", 0.0, 600.0) - Farming.NIBBLE)) < 0.01, "a rabbit's nibble sets a crop back")
	# 다시 시작할 침대 자리는 저장된다
	var st := SurvivalState.new()
	st.home = Vector3(12.5, 3.0, -40.0)
	var back := SurvivalState.new()
	back.load_dict(JSON.parse_string(JSON.stringify(st.to_dict())))
	check(back.has_home() and back.home.distance_to(st.home) < 0.01, "the bed to wake up at is saved")
	back.load_dict({"home": [1e12, 0, 0]})
	check(not back.has_home(), "a broken home spot is ignored")


## 2.17: 대형 어종은 줄을 잘 다루면 40초 안팎이면 잡힌다(2.16은 1분 넘게 걸림)
func big_fish_time() -> void:
	var total := 0.0
	var caught := 0
	for trial in 12:
		var m := FishingModel.new()
		m.start(500 + trial, 0, "big")
		for sp in FishingModel.SPECIES:
			if sp.id == "pirarucu":
				m.species = sp
		m.phase = FishingModel.Phase.REEL
		m.tension = 0.35
		m.progress = 0.0
		var t := 0.0
		var holding := true
		while m.phase == FishingModel.Phase.REEL and t < 300.0:
			if m.tension > 0.8:
				holding = false
			elif m.tension < 0.55:
				holding = true
			m._reel(0.05, holding)
			t += 0.05
		if m.phase == FishingModel.Phase.CAUGHT:
			caught += 1
			total += t
	var avg := total / maxf(1, caught)
	check(caught >= 10 and avg > 20.0 and avg < 45.0, "the biggest fish takes about 40 s with a careful hand (%.0f s, %d/12 caught)" % [avg, caught])


func pvp_rules() -> void:
	check(Pvp.damage("hand") == 4 and Pvp.damage("torch") == 6 and Pvp.damage("pickaxe") == 9 and Pvp.damage("axe") == 10, "fighting damage: hand 4, torch 6, pickaxe 9, axe 10")
	check(Pvp.damage("spear") == 14 and Pvp.damage("spear_throw") == 18 and Pvp.damage("gun") == 35 and Pvp.damage("rock") == 0, "spear 14, thrown spear 18, musket 35")
	check(Pvp.melee_weapon("hand", true) == "spear" and Pvp.melee_weapon("hand", false) == "hand" and Pvp.melee_weapon("axe", true) == "axe", "an empty hand thrusts the spear in the bag, like hunting")
	var o := Vector3(0, 1.6, 0)
	check(absf(Pvp.ray_body(o, Vector3(0, 0, -1), Vector3(0, 0, -2.0), 3.0) - 2.0) < 0.05, "a straight look hits the body in front")
	check(Pvp.ray_body(o, Vector3(0, 0, -1), Vector3(1.0, 0, -2.0), 3.0) < 0.0, "a mate a metre to the side is missed")
	check(Pvp.ray_body(o, Vector3(0, 0, -1), Vector3(0, 0, -5.0), 3.0) < 0.0, "a mate beyond reach is missed")
	check(Pvp.ray_body(o, Vector3(0, -1, -1).normalized(), Vector3(0, 0, -1.2), 3.0) > 0.0, "looking down at a mate's legs still hits")
	check(Pvp.point_in_body(Vector3(0.2, 1.0, -3.0), Vector3(0, 0, -3.0)) and not Pvp.point_in_body(Vector3(0, 2.4, -3.0), Vector3(0, 0, -3.0)), "a thrown spear tip inside the body counts, above the head does not")
	check(Pvp.why_not(true, "spear", 3.0, 9.0, false, 0.0, "수달") == "", "the host accepts a hit in reach")
	check(Pvp.why_not(false, "spear", 3.0, 9.0, false, 0.0, "수달").contains("꺼져"), "fighting off: refused")
	check(Pvp.why_not(true, "spear", 9.0, 9.0, false, 0.0, "수달") == "너무 멀어요", "too far: refused")
	check(Pvp.why_not(true, "gun", 60.0, 9.0, false, 0.0, "수달") == "", "a musket reaches far")
	check(Pvp.why_not(true, "axe", 2.0, 0.1, false, 0.0, "수달") == "너무 빨라요", "too fast: refused")
	check(Pvp.why_not(true, "hand", 2.0, 9.0, true, 0.0, "수달").contains("쓰러졌"), "a knocked-out mate cannot be hit")
	check(Pvp.why_not(true, "hand", 2.0, 9.0, false, 6.2, "수달").contains("7초"), "a protected mate cannot be hit (seconds shown)")
	check(Pvp.hurt_note("불씨지기", 35, "gun") == "불씨지기님에게 총에 맞았습니다 (-35)" and Pvp.down_reason("불씨지기") == "불씨지기님에게 쓰러졌습니다", "the hit and knock-out lines name who did it")


func scene_2_17() -> void:
	var world: Node = await make_world("new", 4242)
	await frames(5)
	# 지도: 1536 그림이 빨리 나온다(2.16 동료판 9.6초 → 1초 안)
	var t0 := Time.get_ticks_msec()
	var big: Image = world.terrain.map_image(1536)
	var ms := Time.get_ticks_msec() - t0
	check(big.get_width() == 1536 and ms < 3000, "the 1536 px map is drawn quickly (%d ms)" % ms)
	# 집에 갇히지 않기: 벽이 올라가는 자리에 서 있으면 문 앞으로 옮겨진다
	var s: SurvivalState = world.state
	var spot := Vector3.INF
	for r in range(30, 200, 7):
		for a in 16:
			var p := Vector3(cos(a * TAU / 16) * r, 0, sin(a * TAU / 16) * r)
			p.y = world.terrain.height_at(p.x, p.z)
			if world.builds.site_problem("house", p, 0.0) == "":
				spot = p
				break
		if spot != Vector3.INF:
			break
	check(spot != Vector3.INF, "an open meadow for a house (2.17)")
	var h: Node = world.builds.place("house", spot, 0.0)
	world.player.global_position = h.global_transform * Vector3(Cabin.HALF - 0.1, 0.6, 0.5)
	world.builds.set_stage(h, 2)
	var l: Vector3 = h.global_transform.affine_inverse() * world.player.global_position
	check(l.z < -Cabin.HALF, "standing where a wall goes up moves you out in front of the door")
	world.player.global_position = h.global_transform * Vector3(0, 0.6, 0.3)
	world.builds.set_stage(h, 3)
	l = h.global_transform.affine_inverse() * world.player.global_position
	check(absf(l.z - 0.3) < 0.01, "standing inside the room is fine")
	await home_scene(world, h)
	world.queue_free()
	await frames(3)


## 2.18 장면: 아래 칸, 돌칼, 내구도, 횃불 꽂기, 밤 짐승, 서리귀 체력, 쓰러지면 떨구기, 오르기, 풀줄기
func scene_2_18() -> void:
	var world: Node = await make_world("new", 5151)
	await frames(5)
	world.menu.hide_all()
	world.start_game(false)
	await frames(5)
	var s: SurvivalState = world.state
	var pl: Node = world.player
	check(not world.loading.visible or world.loading.modulate.a < 1.0, "the loading screen fades out once the forest is ready")
	# 야영지 둘레 억센 풀 무더기(풀줄기)
	var tufts := 0
	for e in world.scatter.fixed:
		if e.type == "tuft" and Vector2(e.pos.x, e.pos.z).length() < 30.0:
			tufts += 1
	check(tufts >= 12, "tufts of grass (fiber) grow around the camp (%d)" % tufts)
	check(int(world.scatter.TYPES["tuft"]["give"]["fiber"]) == 2, "a tuft gives two fiber")
	# 2.18 버그 5: 짐승 묶음은 한 번에 60마리, 13바이트씩(1200바이트 안쪽)
	var herd_list: Array = []
	for a in world.animals.get_children():
		if a.alive() and herd_list.size() < Net.HERD_PACK:
			herd_list.append(a)
	var packed: PackedByteArray = Net.pack_herd(herd_list)
	var rows: Array = Net.unpack_herd(packed)
	check(herd_list.size() == Net.HERD_PACK and packed.size() == Net.HERD_PACK * Net.HERD_BYTES and packed.size() <= 1200, "a herd packet of %d animals is %d bytes, under the MTU" % [herd_list.size(), packed.size()])
	check(rows.size() == herd_list.size() and int(rows[0][0]) == int(herd_list[0].uid) and absf(float(rows[0][2]) - herd_list[0].global_position.x) < 0.05, "a herd packet unpacks to the same animals")
	# 아래 칸: 얻은 차례, 숫자 키, 휠
	s.tools["knife"] = true
	pl.sync_hotbar()
	s.tools["axe"] = true
	pl.sync_hotbar()
	check(s.hotbar == ["hand", "knife", "axe"], "the knife made first sits before the axe")
	pl.select_index(1)
	check(pl.held == "knife", "key 2 takes out the stone knife")
	pl.cycle(1)
	check(pl.held == "axe", "the wheel turns to the next tool")
	pl.cycle(1)
	check(pl.held == "hand", "and back round to bare hands")
	pl.select("knife")
	await frames(3)
	check(pl.hands.items["knife"].visible, "the stone knife shows in the hand")
	check(pl.held_auto_axe() == false and pl.hand_like() == false, "holding the knife does not swing the axe for you")
	pl.select("hand")
	# 내구도: 부서지면 손이 비고 칸에서 빠진다
	pl.select("axe")
	s.wear["axe"] = 1
	world.interact.wear("axe")
	await frames(2)
	check(not s.has_tool("axe") and pl.held == "hand" and not s.hotbar.has("axe"), "a broken axe leaves the hand and the hotbar")
	# 횃불 꽂기·뽑기
	s.add("torch", 2)
	pl.select("torch")
	await frames(2)
	check(s.torch_time > 0.0, "taking out a torch lights it")
	var burn: float = s.torch_time
	check(world.plant_torch() and world.torches.get_child_count() == 1, "a torch can be planted in the ground")
	var st: Node = world.torches.get_child(0)
	check(s.torch_time == 0.0 and pl.held == "hand" and absf(st.time_left - burn) < 1.0, "the planted torch keeps its burn time")
	var near := false
	for f in world.fire_sources():
		if Vector3(f.x, f.y, f.z).distance_to(st.global_position) < 0.1:
			near = true
	check(near, "a planted torch keeps night creatures away")
	var snap: Dictionary = SaveGame.snapshot(world)
	check(snap.get("torches", []).size() == 1, "planted torches are saved")
	world.take_torch(st)
	await frames(2)
	check(s.torch_time > 0.0 and pl.held == "torch" and world.torches.get_child_count() == 0, "pulling it out again carries it on")
	pl.select("hand")
	s.torch_time = 0.0
	# 밤 짐승
	s.clock = SurvivalState.DAY_SECONDS + 30.0
	var at: Vector3 = pl.global_position + Vector3(8, 0, 0)
	var wolf: Node = world.spawner.spawn_wraith("wolf", at)
	var wisp: Node = world.spawner.spawn_wraith("wisp", at + Vector3(0, 0, 3))
	var frost: Node = world.spawner.spawn_wraith("frost", at + Vector3(0, 0, -3))
	await frames(3)
	check(wolf.is_in_group("wraith") and wisp.is_in_group("wraith"), "the new night creatures are chased off like wraiths")
	check(wolf.describe().contains("어스름이리") and wisp.describe().contains("홀림불"), "the dusk wolf and the will-o'-wisp have names")
	frost.hurt(pl.global_position, 1.0)
	check(not frost.banished and frost.hp > 0.0, "one torch swing no longer banishes a frost wraith")
	frost.hurt(pl.global_position, 1.0)
	frost.hurt(pl.global_position, 1.0)
	check(frost.banished, "three swings do")
	wolf.hurt(pl.global_position, 1.0)
	check(not wolf.banished and wolf.recoil_t > 0.0, "a struck wolf backs off")
	wolf.hurt(pl.global_position, 1.0)
	wisp.hurt(pl.global_position, 1.0)
	check(wolf.banished and wisp.banished, "a second hit scatters the wolf, one pops the wisp")
	var e0: float = s.ember
	var wisp2: Node = world.spawner.spawn_wraith("wisp", pl.global_position + Vector3(1.0, 0, 0))
	for k in 60:
		wisp2.fade = 1.0
		wisp2._process(1.0 / 60.0)
	check(s.ember < e0, "a will-o'-wisp beside you sips the ember")
	var script: GDScript = load("res://scripts/actors/night_beast.gd")
	var wp := Vector3(30, 0, 0)
	for k in 400:
		wp = script.wolf_step(wp, Vector3.ZERO, 6.0, 1.0, [], 0.05)
	check(absf(Vector2(wp.x, wp.z).length() - 6.0) < 1.5, "dusk wolves circle at the edge of the light")
	var wf := Vector3(30, 0, 0)
	for k in 400:
		wf = script.wolf_step(wf, Vector3.ZERO, 1.0, 1.0, [Vector4(0, 0, 0, CampfireState.WARM_RADIUS)], 0.05)
	check(Vector2(wf.x, wf.z).length() > CampfireState.WARM_RADIUS, "they keep away from a campfire")
	s.clock = SurvivalState.START_CLOCK
	for w in world.wraiths.get_children():
		w.queue_free()
	# 쓰러지면 그 자리에 모두 떨군다(도구도)
	s.tools["knife"] = true
	s.add("rock", 7)
	var here: Vector3 = pl.global_position
	var before: int = world.pickups.get_child_count()
	s.die("test")
	await frames(4)
	var dropped := {}
	for p in world.pickups.get_children():
		if p.global_position.distance_to(here) < 6.0:
			dropped[p.id] = int(dropped.get(p.id, 0)) + int(p.amount)
	check(world.pickups.get_child_count() > before and int(dropped.get("rock", 0)) == 7 and int(dropped.get("knife", 0)) == 1, "falling drops the bag and the tools where you fell")
	world.menu.hide_all()
	world.respawn()
	await frames(3)
	# 오르기: 바닥 각도
	check(pl.floor_max_angle > deg_to_rad(50.0), "steeper hills can be walked up")
	check(Player_run() < 7.0, "sprinting is a little slower")
	world.queue_free()
	await frames(3)


func Player_run() -> float:
	return float(load("res://scripts/actors/player.gd").RUN)


## 2.17: 화덕·침대·상자·울타리, 토끼, 다시 시작
func home_scene(world: Node, h: Node) -> void:
	var s: SurvivalState = world.state
	var b: Node = world.builds
	world.playing = true
	b.set_stage(h, Cabin.STAGES)
	var inside: Vector3 = h.slot(Vector3(0, 0, 0.3)) + Vector3(0, 0.4, 0)
	world.player.global_position = inside
	s.grant({"rock": 10, "log": 4, "fiber": 8, "hide": 2})
	check(b.begin("hearth") == "" and b.target == h and b.why == "", "inside a finished house, the hearth goes to its corner")
	check(b.confirm() and h.hearth and is_instance_valid(h.hearth_fire) and h.hearth_fire.hearth, "the hearth is built")
	await frames(3)
	world.player.global_position = inside
	await frames(2)
	check(s.near_fire, "by a lit hearth you warm up and the ember refills")
	var f0: float = h.hearth_fire.state.fuel
	world.weather.forced = {"rain": 1.0}
	h.hearth_fire._process(10.0)
	check(f0 - h.hearth_fire.state.fuel < CampfireState.BURN_RATE * 10.0 * 0.6, "a hearth burns slowly and out of the rain")
	world.weather.forced = {}
	s.grant({"rock": 10, "log": 1})
	check(b.begin("hearth") == "" and b.why.contains("이미"), "only one hearth per house")
	b.cancel()
	# 2.18 버그 1·2: 침대를 놓아도 문은 열린 그대로, 집 안 모닥불 자리는 집 바닥 높이
	if h.door != null and not h.door.open:
		h.door.set_open(true, true)
	check(b.begin("bed") == "" and b.confirm() and h.bed and h.bed_body != null, "a bed is built along the side wall")
	check(h.door != null and is_instance_valid(h.door) and h.door.open, "placing a bed keeps the door open (2.18)")
	world.player.global_position = inside
	var spot_y: float = world.player.fire_spot().y
	check(spot_y >= h.global_position.y + h.floor_y - 0.02, "a fire lit inside the house sits on its floor, not under it (2.18)")
	world.lie_down(h.bed_body)
	check(s.has_home() and h.bed_body.is_home(), "lying on the bed makes it home")
	s.die("test")
	world.respawn()
	var wl: Vector3 = h.global_transform.affine_inverse() * world.player.global_position
	check(absf(wl.x) < Cabin.INNER and absf(wl.z) < Cabin.INNER and not s.dead, "after falling you wake up beside your bed, not at the camp")
	# 보관 상자: 집 안 빈 곳과 집 밖
	s.grant({"log": 6, "branch": 8, "fiber": 4})
	var spot: Vector3 = h.slot(Vector3(-1.6, 0, -0.2))
	check(b.chest_problem(spot, 0.0) == "", "a chest fits in the free corner of the house")
	check(b.chest_problem(h.slot(Building.HEARTH_SLOT), 0.0) != "" and b.chest_problem(h.slot(Vector3(0, 0, -Cabin.INNER + 0.6)), 0.0) != "", "but not on the hearth or in the doorway")
	var c: Node = b.place("chest", spot, 0.0)
	s.grant({"rock": 30})
	var rocks := s.count("rock")
	b.chest_put(c, "rock", 25)
	check(int(c.items.get("rock", 0)) == 25 and s.count("rock") == rocks - 25, "putting stones in moves them out of the bag")
	b.chest_take(c, "rock", 5)
	check(int(c.items.get("rock", 0)) == 20 and s.count("rock") == rocks - 20, "taking some back")
	# 밭과 울타리, 토끼
	var pspot := Vector3.INF
	for r2 in range(14, 90, 4):
		for a2 in 12:
			var q: Vector3 = h.global_position + Vector3(cos(a2 * TAU / 12) * r2, 0, sin(a2 * TAU / 12) * r2)
			q.y = world.terrain.height_at(q.x, q.z)
			if b.site_problem("plot", q, 0.0) == "":
				pspot = q
				break
		if pspot != Vector3.INF:
			break
	var plot: Node = b.place("plot", pspot, 0.0)
	plot.plant("carrot", s.clock - 200.0, true)
	var g0: float = plot.growth()
	var bunny: Node = world.spawner.spawn_animal("rabbit", pspot + Vector3(0.3, 0, 0.3))
	world.player.global_position = pspot + Vector3(30, 2, 0)
	b._pests()
	check(plot.growth() < g0 or plot.crop == "", "a rabbit at an open field nibbles the crop")
	plot.plant("carrot", s.clock - 200.0, true)
	plot.nibbled_at = -1000.0
	s.grant({"branch": 8, "fiber": 3})
	world.player.global_position = pspot + Vector3(0, 0.5, 2.4)
	world.player.rotation.y = 0.0
	check(b.begin("fence") == "" and b.target == plot and b.confirm() and plot.fenced, "a fence goes round the field")
	g0 = plot.growth()
	world.player.global_position = pspot + Vector3(30, 2, 0)
	b._pests()
	check(is_equal_approx(plot.growth(), g0) and plot.crop == "carrot", "a fenced field is safe from rabbits")
	# 저장하고 다시 읽기
	var fuel_saved: float = h.hearth_fire.state.fuel
	var hpos: Vector3 = h.global_position
	var saved: Array = JSON.parse_string(JSON.stringify(b.to_save()))
	b.apply_saved(saved)
	await frames(2)
	var h2: Node = b.near(hpos, "house", 1.0)
	var c2: Node = b.near(spot, "chest", 0.6)
	var p2: Node = b.near(pspot, "plot", 0.6)
	check(h2 != null and h2.hearth and h2.bed and is_instance_valid(h2.hearth_fire) and absf(h2.hearth_fire.state.fuel - fuel_saved) < 0.2, "a saved house keeps its hearth (with fuel) and bed")
	check(c2 != null and int(c2.items.get("rock", 0)) == 20 and p2 != null and p2.fenced, "a saved chest keeps its things and a field its fence")
	var hearths := 0
	for f in world.fires.get_children():
		if f.hearth:
			hearths += 1
	check(hearths == 1, "loading does not double the hearth fire")
	if is_instance_valid(bunny):
		bunny.queue_free()


func voice_rules() -> void:
	# ADPCM: 440Hz 소리를 줄였다 풀면 거의 같다
	var tone := PackedInt32Array()
	for i in VoiceRules.PACKET:
		tone.append(int(sin(TAU * 440.0 * i / VoiceRules.RATE) * 12000.0))
	var st := [0, 0]
	var pkt := Adpcm.encode(tone, st)
	check(pkt.size() == Adpcm.HEADER + VoiceRules.PACKET / 2, "a 40 ms voice packet is %d bytes (about 66 kbps)" % pkt.size())
	var back := Adpcm.decode(pkt)
	var err := 0.0
	for i in range(40, tone.size()):
		err += absf(back[i] - tone[i])
	err /= float(tone.size() - 40)
	check(back.size() == tone.size() and err < 700.0, "ADPCM round trip keeps the voice (mean error %.0f of 12000)" % err)
	var pkt2 := Adpcm.encode(tone, st)
	var back2 := Adpcm.decode(pkt2)
	check(absf(back2[0] - tone[0]) < 1500.0, "each packet carries its own start, so a lost packet does not break the next")
	check(Adpcm.decode(PackedByteArray([1, 2])).is_empty(), "a broken packet decodes to nothing")
	var odd := Adpcm.decode(Adpcm.encode(PackedInt32Array([100, 200, 300]), [0, 0]), 3)
	check(odd.size() == 3, "an odd number of samples survives")
	# 48kHz 스테레오 → 16kHz 한 줄
	var buf := PackedVector2Array()
	for i in 4800:
		var v := sin(TAU * 300.0 * i / 48000.0) * 0.5
		buf.append(Vector2(v, v))
	var carry := {}
	var mono := VoiceRules.downmix(buf, 3.0, carry)
	check(mono.size() == 1600, "100 ms at 48 kHz becomes 1600 samples at 16 kHz")
	var mono2 := VoiceRules.downmix(buf.slice(0, 1000), 2.75625, carry)
	check(mono2.size() >= 362 and mono2.size() <= 363, "44.1 kHz input is resampled too (fractions carry over)")
	check(absf(VoiceRules.level(mono) - 0.5 / sqrt(2.0)) < 0.03, "the mic level is measured (RMS)")
	# 보낼지
	check(VoiceRules.should_send("ptt", true, 0.0, 0.0, 0.016)[0] and not VoiceRules.should_send("ptt", false, 0.9, 0.0, 0.016)[0], "push-to-talk sends only while the key is held")
	var r1 := VoiceRules.should_send("open", false, 0.05, 0.0, 0.016)
	var r2 := VoiceRules.should_send("open", false, 0.001, r1[1], 0.2)
	var r3 := VoiceRules.should_send("open", false, 0.001, r2[1], 0.3)
	check(r1[0] and r2[0] and not r3[0], "always-on mic sends while you talk, a little after, then stops in silence")
	check(VoiceRules.gain(1.0, 1.0, 5.0, true, false) == 1.0 and is_equal_approx(VoiceRules.gain(1.0, 1.0, 400.0, true, false), VoiceRules.FLOOR) and VoiceRules.gain(1.0, 1.0, 400.0, false, false) == 1.0, "near voices are louder, far ones fade to a floor (or stay equal when turned off)")
	check(VoiceRules.gain(1.0, 1.5, 0.0, true, true) == 0.0 and is_equal_approx(VoiceRules.gain(0.5, 1.5, 0.0, true, false), 0.75), "per-person volume and mute")
	Settings.voice_people = {"수달": 1.6}
	Settings.voice_muted = {"부엉이": true}
	check(Settings.voice_of("수달") == 1.6 and Settings.voice_of("누구") == 1.0 and Settings.is_muted("부엉이") and not Settings.is_muted("수달"), "volume and mute are remembered by nickname")
	Settings.voice_people = {}
	Settings.voice_muted = {}
	check(InputMap.has_action("voice") and Controls.current_code("voice") == "key:86" and Controls.current_code("mic_toggle") == "key:78", "push to talk is V, always-on mic toggles with N")
	check(bool(ProjectSettings.get_setting("audio/driver/enable_input", false)), "microphone input is enabled in the project")


## 2.19 규칙: 도구 닳음 옮겨 담기, 도구 칸과 미니맵, 허수아비
func rules_2_19() -> void:
	var s := fresh()
	s.tools["axe"] = true
	check(Durability.left_or_new(s, "axe") == -1, "a new axe hands on as new")
	s.wear["axe"] = 30
	check(Durability.left_or_new(s, "axe") == 30, "a worn axe hands on its uses left")
	check(Durability.clean_left("axe", 999.0) == -1 and Durability.clean_left("axe", 12.0) == 12 and Durability.clean_left("rock", 5) == -1 and Durability.clean_left("axe", "x") == -1, "wear from a save or a mate is cleaned")
	check(Durability.better(s, "axe", -1) and not Durability.better(s, "axe", 10) and not Durability.better(s, "axe", 30), "only a less worn axe on the ground is worth swapping for")
	Durability.take(s, "axe", 9)
	check(int(s.wear.get("axe", 0)) == 9, "picking up a worn axe carries on its wear")
	Durability.take(s, "axe", -1)
	check(not s.wear.has("axe"), "picking up a new one is new")
	var hud_script: GDScript = load("res://scripts/ui/hud.gd")
	var view := Vector2(1280, 720) / 1.25
	var mini_left: float = view.x - float(hud_script.MINI_SIZE) - 18.0
	var ok := true
	for n in range(1, Hotbar.ORDER.size() + 1):
		var lay: Dictionary = hud_script.hotbar_layout(view, n, true)
		if float(lay.x0) + float(lay.w) > mini_left - 4.0 or float(lay.x0) < 0.0:
			ok = false
	check(ok, "at 125%% text the hotbar never runs under the minimap (up to %d slots)" % Hotbar.ORDER.size())
	var lay2: Dictionary = hud_script.hotbar_layout(Vector2(1280, 720), 4, true)
	check(is_equal_approx(float(lay2.slot), 50.0) and absf(float(lay2.x0) + float(lay2.w) * 0.5 - 640.0) < 0.5, "a short hotbar stays centred at full size")
	check(Building.attaches("scarecrow") == "plot" and Building.place_cost("scarecrow").has("fiber"), "a scarecrow stands by a field")
	check(Building.why_not_kind(s, "scarecrow", 0, 0).contains("밭"), "a scarecrow needs a field first")


## 2.19 장면: 집 안과 밤 짐승, 꽂은 횃불과 비, 집 안 떨구기, 휠과 횃불, 맨손 곁가지, 그루터기, 반짝이는 물건,
## 깊은 물, 닳음 건네기, 까마귀와 허수아비, 2.17 저장의 채집물
func scene_2_19() -> void:
	var world: Node = await make_world("new", 5151)
	await frames(5)
	world.menu.hide_all()
	world.start_game(false)
	await frames(5)
	var s: SurvivalState = world.state
	var pl: Node = world.player
	# 밤 짐승은 집 안으로 들어오지 못하고, 집 안에서는 물거나 불씨를 빨지 못한다
	var spot := Vector3.INF
	for r in range(30, 200, 7):
		for a in 16:
			var p := Vector3(cos(a * TAU / 16) * r, 0, sin(a * TAU / 16) * r)
			p.y = world.terrain.height_at(p.x, p.z)
			if world.builds.site_problem("house", p, 0.0) == "":
				spot = p
				break
		if spot != Vector3.INF:
			break
	var h: Node = world.builds.place("house", spot, 0.0)
	world.builds.set_stage(h, Cabin.STAGES)
	if h.door != null and h.door.open:
		h.door.set_open(false, true)
	var inside: Vector3 = h.slot(Vector3(0, 0, 0.3)) + Vector3(0, 0.4, 0)
	pl.global_position = inside
	s.clock = SurvivalState.DAY_SECONDS + 30.0
	await physics_frame
	await physics_frame
	await frames(2)
	check(world.indoors(), "standing inside the finished house")
	world.spawner.spawn_wraith("wolf", inside + Vector3(6, 0, 0))
	world.spawner.spawn_wraith("wolf", inside + Vector3(6, 0, 2))
	world.spawner.spawn_wraith("wisp", inside + Vector3(-5, 0, 0))
	world.spawner.spawn_wraith("frost", inside + Vector3(0, 0, -6))
	await frames(2)
	var hp0: float = s.life
	var e0: float = s.ember
	for i in 200:
		pl.global_position = inside
		for w in world.wraiths.get_children():
			if is_instance_valid(w) and not w.is_queued_for_deletion():
				w._process(0.1)
	check(s.life == hp0 and s.ember == e0, "night creatures cannot bite or drain you inside a house (2.19)")
	var in_house := 0
	for w in world.wraiths.get_children():
		var l: Vector3 = h.global_transform.affine_inverse() * w.global_position
		if absf(l.x) < Cabin.HALF and absf(l.z) < Cabin.HALF:
			in_house += 1
	check(in_house == 0, "and they stay outside the walls")
	for w in world.wraiths.get_children():
		w.queue_free()
	s.clock = SurvivalState.START_CLOCK
	await frames(2)
	# 지붕 아래 꽂은 횃불은 비에 빨리 타지 않는다
	var roofed: Node = world.add_torch(inside + Vector3(0.6, -0.4, 0.6), 100.0)
	var open_air: Node = world.add_torch(spot + Vector3(9, 0, 9), 100.0)
	world.weather.rain = 1.0
	roofed._process(1.0)
	open_air._process(1.0)
	check(roofed.time_left > 98.9 and open_air.time_left < 98.5, "a torch planted under a roof does not burn faster in the rain (%.1f, %.1f)" % [roofed.time_left, open_air.time_left])
	world.weather.rain = 0.0
	roofed.queue_free()
	open_air.queue_free()
	# 집 안 벽 앞에서 떨군 물건은 벽 밖으로 나가지 않는다
	for p in world.pickups.get_children():
		p.free()
	var near_wall: Vector3 = h.global_transform * Vector3(Cabin.HALF - 0.7, h.floor_y + 0.1, 0.0)
	pl.global_position = near_wall
	pl.rotation.y = h.rotation.y - PI * 0.5
	s.add("rock", 5)
	s.add("berry", 5)
	world.drop_from_bag("rock", 99)
	world.drop_from_bag("berry", 99)
	for i in 120:
		for p in world.pickups.get_children():
			p._process(1.0 / 60.0)
	var outside := 0
	for p in world.pickups.get_children():
		var l2: Vector3 = h.global_transform.affine_inverse() * p.global_position
		if absf(l2.x) > Cabin.INNER or absf(l2.z) > Cabin.INNER:
			outside += 1
	check(world.pickups.get_child_count() == 2 and outside == 0, "things dropped by a wall inside a house stay inside (2.19)")
	# 떨어진 물건은 테두리가 반짝인다
	var mi: MeshInstance3D = null
	for c in world.pickups.get_child(0).get_children():
		if c is MeshInstance3D:
			mi = c
	check(mi != null and mi.material_overlay != null and (mi.material_overlay as ShaderMaterial).shader.resource_path.ends_with("pickup_outline.gdshader"), "dropped things glow round the edge")
	for p in world.pickups.get_children():
		p.free()
	# 휠로 횃불 칸을 지나기만 해서는 불이 붙지 않는다
	pl.global_position = spot + Vector3(12, 1, 12)
	s.torch_time = 0.0
	s.add("torch", 3)
	pl.select("hand")
	pl.sync_hotbar()
	var torches: int = s.count("torch")
	for k in s.hotbar.size() + 1:
		pl.cycle(1)
		pl._update_lantern(s, 0.05)
	check(s.count("torch") == torches and s.torch_time <= 0.0, "turning the wheel past the torch does not light one (2.19)")
	pl.select("hand")
	pl.cycle(0)
	while pl.held != "torch":
		pl.cycle(1)
	world.interact.primary()
	check(s.count("torch") == torches - 1 and s.torch_time > 0.0, "a click lights the torch taken out with the wheel")
	pl.select("hand")
	s.torch_time = 0.0
	# 도끼가 있어도 맨손이면 곁가지부터 꺾고, 도끼를 들면 벤다
	var forest: Node = world.forest
	var ti := _twig_tree(world, 2)
	check(ti >= 0, "a tree with two branches")
	s.tools["axe"] = true
	pl.sync_hotbar()
	pl.select("hand")
	var b0 := s.count("branch")
	pl.cooldown = 0.0
	world.interact._tree(ti)
	check(s.count("branch") == b0 + 1 and forest.branches[ti] == 1 and not forest.cutting.has(ti), "with an axe in the bag, bare hands still snap a branch (2.19)")
	check(forest.actions(ti)[0].contains("꺾기"), "the hint says snap, not chop")
	pl.select("axe")
	pl.cooldown = 0.0
	world.interact._tree(ti)
	check(forest.cutting.has(ti) and forest.branches[ti] == 1, "holding the axe chops the tree")
	# 그루터기 윗면은 위를 본다(속이 비어 보이지 않는다)
	var si := -1
	for i in forest.tree_count():
		if forest.standing(i) and not forest.cutting.has(i):
			si = i
			break
	forest._make_stump(si)
	var arr: Array = (forest.stumps[si].mesh as ArrayMesh).surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var top_up := false
	var side_out := true
	for v in verts.size():
		if verts[v].x == 0.0 and verts[v].z == 0.0:
			top_up = norms[v].y > 0.9
		elif verts[v].y < 0.0 and Vector2(norms[v].x, norms[v].z).dot(Vector2(verts[v].x, verts[v].z)) < 0.0:
			side_out = false
	check(top_up and side_out, "a stump's cut face and bark face outward (no hollow look)")
	# 깊은 물에서 쓰러지면 떨군 물건이 물가로
	var deep := Vector3.ZERO
	var bd := 0.0
	for x in range(-480, 480, 8):
		for z in range(-480, 480, 8):
			var hh: float = world.terrain.height_at(x, z)
			if TerrainField.WATER_Y - hh > bd:
				bd = TerrainField.WATER_Y - hh
				deep = Vector3(x, hh, z)
	check(world.is_deep_water(deep), "the deepest lake is deeper than a hand can reach (%.1fm)" % bd)
	var shore: Vector3 = world.shore_near(deep)
	check(shore.is_finite() and not world.terrain.is_water(shore.x, shore.z), "the nearest shore is found")
	pl.global_position = Vector3(deep.x, TerrainField.WATER_Y - 0.6, deep.z)
	s.add("rock", 4)
	s.tools["axe"] = true
	s.wear["axe"] = 33
	s.die("test")
	await frames(4)
	if not s.death_drop.is_empty():
		world._on_death()
	for i in 240:
		for p in world.pickups.get_children():
			p._process(1.0 / 60.0)
	var reachable := true
	var axe_wear := -2
	var long_life := true
	for p in world.pickups.get_children():
		if TerrainField.WATER_Y - world.ground_at(p.global_position) > world.DEEP_WATER:
			reachable = false
		if p.id == "axe":
			axe_wear = p.wear
		if p.lifetime < 3000.0:
			long_life = false
	check(world.pickups.get_child_count() >= 2 and reachable, "falling in deep water leaves your things on the shore (2.19)")
	check(axe_wear == 33 and not s.wear.has("axe") and long_life, "the dropped axe keeps its wear, and the pile lasts an hour")
	# 저장했다 불러오면 남은 시간과 닳음이 그대로
	var snap: Dictionary = SaveGame.snapshot(world)
	var back: Dictionary = JSON.parse_string(JSON.stringify(snap))
	SaveGame.apply(world, back)
	await frames(2)
	var kept := false
	for p in world.pickups.get_children():
		if p.id == "axe" and p.wear == 33 and p.lifetime > 3000.0:
			kept = true
	check(kept, "a save keeps a dropped pile's time and a dropped tool's wear (2.19)")
	world.menu.hide_all()
	world.respawn()
	await frames(2)
	# 이미 가진 도구: 더 튼튼할 때만 바꿔 쥐고, 쓰던 것은 그 자리에
	for p in world.pickups.get_children():
		p.free()
	s.tools["axe"] = true
	s.wear["axe"] = 20
	var ax: Node = world.spawn_pickup("axe", 1, pl.global_position + Vector3(0, 1, 0), Vector3.ZERO, true)
	ax.age = 1.0
	world.collect_pickup(ax)
	await frames(2)
	var left_on_ground := -2
	for p in world.pickups.get_children():
		if p != ax and not p.taken and p.id == "axe":
			left_on_ground = p.wear
	check(s.has_tool("axe") and not s.wear.has("axe") and left_on_ground == 20, "picking up a new axe swaps it for my worn one, left on the ground (2.19)")
	var worn: Node = null
	for p in world.pickups.get_children():
		if p != ax and not p.taken and p.id == "axe":
			worn = p
	worn.age = 1.0
	world.collect_pickup(worn)
	check(is_instance_valid(worn) and not worn.taken and not s.wear.has("axe"), "a more worn axe is left alone, not destroyed")
	s.wear["axe"] = 15
	world.drop_from_bag("axe", 1)
	await frames(1)
	var mine: Node = null
	for p in world.pickups.get_children():
		if p != worn and not p.taken and p.id == "axe":
			mine = p
	check(mine != null and mine.wear == 15 and not s.wear.has("axe"), "dropping a worn axe puts its wear on the ground")
	mine.age = 1.0
	world.collect_pickup(mine)
	check(s.has_tool("axe") and int(s.wear.get("axe", 0)) == 15, "and picking it back up carries it on")
	for p in world.pickups.get_children():
		p.free()
	# 까마귀가 사람 없는 밭에 내려앉아 쪼아 먹고, 허수아비가 있으면 오지 못한다
	var plot_at := Vector3.INF
	for r in range(20, 160, 6):
		for a in 12:
			var q := spot + Vector3(cos(a * TAU / 12) * r, 0, sin(a * TAU / 12) * r)
			q.y = world.terrain.height_at(q.x, q.z)
			if world.builds.site_problem("plot", q, 0.0) == "":
				plot_at = q
				break
		if plot_at != Vector3.INF:
			break
	var plot: Node = world.builds.place("plot", plot_at, 0.0)
	plot.plant("carrot", s.clock - Farming.grow_seconds("carrot") * 0.6, false)
	pl.global_position = plot_at + Vector3(40, 2, 0)
	var g0: float = plot.growth()
	check(world.builds.send_crows(plot, pl.global_position), "a crow flock is sent to the unwatched field")
	var crows: Node = world.builds._raider_of(plot)
	for i in 900:
		if plot.pecked_at > -1000.0:
			break
		crows._process(0.05)
	check(plot.pecked_at > -1000.0 and plot.growth() < g0 - 0.1, "crows land on the field and peck the crop (2.19)")
	check(world.builds.send_crows(plot, pl.global_position), "they can be sent again")
	world.builds.furnish("scarecrow", plot)
	world.builds._bird_raids()
	check(world.builds.scared(plot.global_position) and world.builds._raider_of(plot) == null, "a scarecrow sends them off and keeps the field safe")
	var saved_builds: Array = world.builds.to_save()
	var has_scarecrow := false
	for d in saved_builds:
		if d.get("kind", "") == "plot" and bool(d.get("scarecrow", false)):
			has_scarecrow = true
	check(has_scarecrow, "a field's scarecrow is saved")
	# 2.17 저장의 캔 자리는 지금 배치 번호로 옮긴다(풀 비율이 바뀌어 번호가 밀렸다)
	var moved := false
	var key := Vector2i(TerrainField.CHUNKS / 2, TerrainField.CHUNKS / 2)
	for dx in 6:
		var k2 := key + Vector2i(dx, 0)
		var old_list: Array = world.scatter._generate(k2, 1)
		var new_list: Array = world.scatter._generate(k2, 2)
		for e in old_list:
			for e2 in new_list:
				if e2.n == e.n and e2.type == e.type and e2.gid != e.gid:
					var remapped: Dictionary = world.scatter.remap_saved({str(e.gid): 3}, 1)
					moved = remapped.has(str(e2.gid)) and not remapped.has(str(e.gid))
					break
			if moved:
				break
		if moved:
			break
	check(moved, "a 2.17 save's gathered spot moves to its 2.18 number (2.19)")
	var same := {"123": 2}
	check(world.scatter.remap_saved(same, 2) == same, "a 2.18 save is left as it is")
	world.queue_free()
	await frames(3)
