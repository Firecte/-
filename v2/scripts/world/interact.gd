extends Node
## 조준과 손 동작.
## 바라보는 것을 고르고(나무, 채집물, 떨어진 물건, 짐승, 불, 탈것…),
## 좌클릭(쓰기·때리기), 우클릭(창 던지기·총 겨누기), E(줍기·살피기·타기)를 처리한다.

const GUN_RANGE := 120.0
const GUN_RELOAD := 2.6
const SPEAR_SPEED := 24.0

var world: Node
var aim := {}
var gun_loaded := false
var reload_left := 0.0
var aim_timer := 0.0
## 2.18 나무 베기: 도끼를 들어 올렸다 내려치는 순간(초)에 맞는다. 검사는 0으로 둔다.
var chop_delay := 0.42
## 2.18 나무 한 번 베는 데 걸리는 시간(초, 캐릭터마다 조금 다르다). 전에는 0.5초라 너무 빨랐다.
const CHOP_TIME := 0.92


func _process(delta: float) -> void:
	if world == null or not world.built:
		return
	if reload_left > 0.0:
		reload_left -= delta
		if reload_left <= 0.0:
			gun_loaded = true
			world.sound.play("gun_ready", -6.0)
	aim_timer -= delta
	if aim_timer <= 0.0:
		aim_timer = 0.08
		refresh()


# ── 조준 ─────────────────────────────────────────────

func refresh() -> void:
	aim = {}
	var player: Node = world.player
	if player == null or player.vehicle != null or not world.playing:
		return
	var origin: Vector3 = player.aim_origin()
	var dir: Vector3 = player.aim_dir()
	var best_d: float = player.REACH + 0.3
	var node: Node = player.target()
	if node != null:
		var d: float = player.target_distance()
		if d < best_d:
			best_d = d
			aim = {"type": "node", "node": node, "dist": d}
	var sc: Dictionary = world.scatter.aim(origin, dir, minf(best_d, player.REACH), player.ray)
	if not sc.is_empty() and sc.dist < best_d:
		best_d = sc.dist
		aim = {"type": "scatter", "gid": sc.gid, "entry": sc.entry, "pos": sc.pos, "dist": sc.dist}
	for p in get_tree().get_nodes_in_group("pickup"):
		if not p.can_take():
			continue
		var c: Vector3 = p.global_position + Vector3(0, 0.08, 0)
		var to := c - origin
		var d2 := to.length()
		if d2 > player.REACH + 0.6 or d2 > best_d + 0.6:
			continue
		var ang := rad_to_deg(dir.angle_to(to / maxf(d2, 0.001)))
		if ang < 12.0 + 10.0 / maxf(d2, 0.5):
			best_d = d2 - 0.6
			aim = {"type": "pickup", "node": p, "dist": d2}
	var moth: Node3D = world.nearest_moth()
	if moth != null:
		var md := moth.global_position.distance_to(origin)
		if md < best_d:
			best_d = md
			aim = {"type": "moth", "node": moth, "dist": md}
	if aim.is_empty():
		var wp: Variant = player.water_point()
		if wp != null:
			aim = {"type": "water", "pos": wp, "dist": origin.distance_to(wp)}


## HUD에 보여 줄 이름과 할 수 있는 일
func hint() -> Dictionary:
	if aim.has("node") and not is_instance_valid(aim["node"]):
		aim = {}
	var s: SurvivalState = world.state
	var b: Node = world.builds
	if b != null and b.placing != "":
		var head: String = "%s 짓기 · 자리 고르기" % Building.KINDS[b.placing]["name"]
		var lines0: Array[String] = []
		lines0.append(b.why if b.why != "" else Controls.hint("attack", "여기에 짓기 (%s)" % Items.describe(Building.place_cost(b.placing))))
		lines0.append(Controls.fmt("{tool_next} 돌리기 · {aim} 그만두기"))
		return {"title": head, "lines": lines0}
	if world.player != null and world.player.vehicle != null:
		var v: Node = world.player.vehicle
		var lines: Array[String] = [Controls.hint("use", "내리기")]
		if v.kind == "plane":
			lines.append(Controls.fmt("{move_forward}/{move_back} 속도 · {move_left}/{move_right} 방향 · {jump} 오르기 · {descend} 내리기"))
		else:
			lines.append(Controls.fmt("{move_forward}/{move_back} 속도 · {move_left}/{move_right} 방향"))
		return {"title": v.describe(), "lines": lines}
	match aim.get("type", ""):
		"node":
			var n: Node = aim.node
			if not is_instance_valid(n):
				return {}
			var lines2: Array[String] = []
			if n.has_method("actions"):
				lines2.assign(n.actions())
			return {"title": n.describe(), "lines": lines2}
		"scatter":
			return {"title": world.scatter.describe_entry(aim.entry), "lines": world.scatter.entry_actions(aim.entry, s)}
		"pickup":
			var p: Node = aim.node
			if not is_instance_valid(p):
				return {}
			return {"title": p.describe(), "lines": [Controls.hint("use", "줍기")]}
		"moth":
			return {"title": aim.node.describe(), "lines": aim.node.actions()}
		"water":
			return {"title": "물가", "lines": [Controls.hint("use", "낚시하기") if s.has_tool("rod") else "낚싯대가 있어야 낚시할 수 있어요 (제작 창 {craft})"]}
	return {}


# ── 좌클릭 ───────────────────────────────────────────

func primary() -> void:
	var player: Node = world.player
	if player.cooldown > 0.0 or player.vehicle != null:
		return
	match player.held:
		"gun":
			_fire()
			return
		"torch":
			# 2.19: 휠로 꺼낸 꺼진 횃불은 좌클릭으로 불을 붙인다
			if world.state.torch_time <= 0.0:
				player.cooldown = 0.3
				player.torch_wanted = true
				world.light_torch()
				return
			_torch_swing()
			return
	refresh()
	if _melee_wraith():
		return
	if _melee_bird():
		return
	if _melee_mate():
		return
	match aim.get("type", ""):
		"pickup":
			collect(aim.node)
		"scatter":
			_work_scatter()
		"moth":
			_net(aim.node)
		"node":
			var n: Node = aim.node
			if n.is_in_group("tree_body"):
				_tree(n.index)
			elif n.is_in_group("fallen_log"):
				_split(n)
			elif n.is_in_group("animal"):
				_strike(n)
			elif n.is_in_group("campfire"):
				player.hands.grab()
				player.cooldown = 0.4
				world.tend_fire(n)
			elif n.is_in_group("plot") and n.crop == "":
				player.cooldown = 0.3
				n.cycle_choice()
			else:
				_swing_empty()
		_:
			_swing_empty()


## 2.18 내구도: 도구를 한 번 쓴다. 부서지면 월드가 소리를 내고 손을 비운다.
func wear(id: String, amount: int = 1) -> void:
	if Durability.use(world.state, id, amount):
		world.tool_broke(id)


func _swing_empty() -> void:
	var player: Node = world.player
	player.cooldown = 0.35
	if player.held in ["axe", "pickaxe"]:
		player.hands.chop()
	elif player.held == "spear":
		player.hands.thrust()
	elif player.held == "knife":
		player.hands.stab()
	else:
		player.hands.punch()
	world.sound.play("swish", -14.0, 0.1)


func _tree(i: int) -> void:
	var player: Node = world.player
	var forest: Node = world.forest
	# 2.19: 맨손이면 곁가지부터 꺾는다(도끼가 있어도). 다 꺾었거나 도끼를 들었으면 벤다.
	if forest.will_chop(i):
		# 2.18: 크게 들어 올렸다 내려친다. 도끼가 닿는 순간에 소리·나무 조각·베기가 일어난다.
		player.cooldown = CHOP_TIME * Characters.tool_cooldown(world.state.character)
		if player.hand_like():
			player.hands.use_tool_briefly("axe", player.cooldown + 0.2)
		player.hands.chop(true)
		var hit_at: Vector3 = player.ray.get_collision_point() if player.ray.is_colliding() else forest.positions[i] + Vector3(0, 1.0, 0)
		var land := func() -> void:
			if not forest.standing(i) and not forest.cutting.has(i):
				return
			world.sound.play_at(world, hit_at, "chop_wood", 0.0, 40.0)
			Fx.burst(world, hit_at, "wood")
			player.shake = maxf(player.shake, 0.12)
			forest.chop(i, player.global_position)
			var at: Vector3 = player.global_position
			world.net.event("chop", {"i": i, "from": [at.x, at.y, at.z]})
			world.tutorial_event("chop")
			wear("axe")
		if chop_delay <= 0.0:
			land.call()
		else:
			get_tree().create_timer(chop_delay, false).timeout.connect(land)
		return
	# 2.14: 줄기에 실제로 달린 곁가지를 두 손으로 잡아 아래로 꺾는다. 꺾여야 가방에 들어온다.
	var cam: Camera3D = player.camera
	var k: int = forest.pick_twig(i, cam.global_position, -cam.global_transform.basis.z)
	if k < 0:
		player.cooldown = 0.4
		player.hands.punch()
		world.sound.play("thump", -8.0, 0.1)
		if forest.branch_max[i] == 0:
			world.state.note("이 나무에는 꺾을 곁가지가 없어요. 가지가 달린 나무를 찾아보세요")
		else:
			world.state.note("이 나무의 가지는 다 꺾었어요. 하루가 지나면 하나씩 다시 나요")
		return
	player.cooldown = 0.62
	# 얻은 것은 바로 가방에 넣고, 가지가 뚝 부러지는 순간 화면에 보여 준다
	var got := {}
	got.merge(forest.snap_twig(i, k, true, func(): world.hud.toast(got)))
	player.hands.snap_branch()
	world.net.event("snap", {"i": i, "k": k})
	world.state.grant(got)
	world.tutorial_event("branch")


func _split(log_body: Node) -> void:
	var player: Node = world.player
	if not player.held_auto_axe():
		player.cooldown = 0.35
		player.hands.punch()
		world.state.note("쓰러진 나무는 도끼로 잘라야 통나무가 됩니다")
		return
	player.cooldown = 0.7 * Characters.tool_cooldown(world.state.character)
	if player.hand_like():
		player.hands.use_tool_briefly("axe")
	player.hands.chop()
	wear("axe")
	var at: Vector3 = player.ray.get_collision_point() if player.ray.is_colliding() else log_body.global_position
	world.sound.play_at(world, at, "chop_log", 0.0, 40.0)
	Fx.burst(world, at, "wood")
	world.net.event("split", {"i": log_body.tree.index})
	log_body.tree.split_hit()


func _work_scatter() -> void:
	var player: Node = world.player
	var s: SurvivalState = world.state
	var e: Dictionary = aim.entry
	var info: Dictionary = world.scatter.TYPES[e.type]
	var tool: String = info.get("tool", "")
	if tool != "":
		if not player.held_auto(tool):
			player.cooldown = 0.35
			player.hands.punch()
			world.sound.play("thump", -8.0)
			world.state.note("%s 있어야 캘 수 있어요. 제작 창({craft})에서 만드세요" % Korean.josa(Items.label(tool), "이"))
			return
		player.cooldown = 0.55 * Characters.tool_cooldown(world.state.character)
		if player.hand_like():
			player.hands.use_tool_briefly(tool)
		player.hands.chop()
		wear(tool)
		world.sound.play_at(world, aim.pos, "pick_stone", 0.0, 35.0)
		Fx.burst(world, aim.pos + Vector3(0, 0.3, 0), "rock")
	else:
		player.cooldown = 0.38
		if e.type == "cactus" and s.has_tool("knife"):
			if player.held != "knife":
				player.hands.use_tool_briefly("knife")
			player.hands.chop()
			wear("knife")
		else:
			player.hands.grab()
	var r: Dictionary = world.scatter.work(aim.gid, s)
	if not r.ok:
		if r.msg != "":
			s.note(r.msg)
		return
	if r.hurt > 0.0:
		world.prick()
	if not r.done:
		if tool == "":
			world.sound.play("rustle", -6.0, 0.1)
		return
	world.net.event("take", {"gid": aim.gid})
	if s.dead:
		return
	if tool != "":
		world.sound.play_at(world, aim.pos, "rock_break", 2.0, 40.0)
		world.spawn_drops(aim.pos + Vector3(0, 0.4, 0), r.give, 1.2, "request")
		world.tutorial_event("mine")
		return
	var sfx := {"stick": "pickup_stick", "pebble": "pickup_stone", "reed": "pickup_grass", "tuft": "pickup_grass",
		"bush": "pick_berry", "cactus": "pick_berry", "scrap": "pickup_scrap"}
	world.sound.play(sfx.get(r.type, "pickup"), -4.0, 0.08)
	# 2.16: 풀·갈대·덤불에서 가끔 씨앗이 함께 나온다
	var got: Dictionary = r.give.duplicate()
	var seeds := Farming.forage(r.type, randf())
	for id in seeds:
		got[id] = int(got.get(id, 0)) + int(seeds[id])
	s.grant(got)
	world.hud.toast(got)
	world.tutorial_event("gather_" + r.type)


func _strike(animal: Node) -> void:
	var player: Node = world.player
	var s: SurvivalState = world.state
	var dmg := 1
	if player.held == "spear" or (player.hand_like() and s.count("spear") > 0):
		if player.held != "spear":
			player.hands.use_tool_briefly("spear")
		player.hands.thrust()
		dmg = 2
		player.cooldown = 0.55
		world.sound.play("spear_hit", -2.0, 0.1)
		wear("spear")
	elif player.held in ["axe", "pickaxe"]:
		player.hands.chop()
		dmg = 2
		player.cooldown = 0.55
		world.sound.play("hit", -3.0, 0.1)
		wear(player.held)
	elif player.held == "knife":
		# 2.18 돌칼: 빠르게 찌른다
		player.hands.stab()
		dmg = 2
		player.cooldown = 0.42
		world.sound.play("hit", -4.0, 0.1)
		wear("knife")
	else:
		player.hands.punch()
		player.cooldown = 0.4
		world.sound.play("punch", -3.0, 0.1)
	world.hit_animal(animal, dmg, player.global_position)


## 2.17 서로 공격: 바로 앞 동료를 손에 든 것으로 친다(방장이 켠 숲에서만). 맞혔는지는 방장이 확인한다.
func _melee_mate() -> bool:
	var player: Node = world.player
	var w := Pvp.melee_weapon(player.held, world.state.count("spear") > 0)
	var id := mate_in_reach(Pvp.reach(w))
	if id < 0:
		return false
	match w:
		"spear":
			if player.held != "spear":
				player.hands.use_tool_briefly("spear")
			player.hands.thrust()
			player.cooldown = 0.55
			world.sound.play("spear_hit", -2.0, 0.1)
		"axe", "pickaxe":
			player.hands.chop()
			player.cooldown = 0.55 * Characters.tool_cooldown(world.state.character)
			world.sound.play("hit", -3.0, 0.1)
		"knife":
			player.hands.stab()
			player.cooldown = 0.42
			world.sound.play("hit", -4.0, 0.1)
		_:
			player.hands.punch()
			player.cooldown = 0.4
			world.sound.play("punch", -3.0, 0.1)
	_struck_mate(id, w)
	wear(w)
	return true


## 조준선 위 reach 안에서 가장 가까운 동료(다른 것에 가려지지 않은). 없으면 -1.
func mate_in_reach(reach: float) -> int:
	var net: Node = world.net
	if net == null or not net.is_online() or not net.pvp:
		return -1
	var player: Node = world.player
	var origin: Vector3 = player.aim_origin()
	var dir: Vector3 = player.aim_dir()
	var best := reach
	if aim.has("dist"):
		best = minf(best, float(aim["dist"]) + 0.2)
	var found := -1
	for id in net.mates:
		var a: Node3D = net.mates[id]
		if not is_instance_valid(a) or a.dead or a.riding:
			continue
		var d := Pvp.ray_body(origin, dir, a.global_position, best)
		if d >= 0.0 and d < best:
			best = d
			found = int(id)
	return found


func _struck_mate(id: int, w: String) -> void:
	var a: Node3D = world.net.mates.get(id)
	if a != null and is_instance_valid(a):
		a.flinch()
		Fx.burst(world, a.global_position + Vector3(0, 1.2, 0), "dust")
	world.net.try_hit(id, w)


func _melee_wraith() -> bool:
	var player: Node = world.player
	if not player.held in ["spear", "axe", "pickaxe", "knife"] and not (player.hand_like() and world.state.count("spear") > 0):
		return false
	var origin: Vector3 = player.global_position
	var fwd: Vector3 = player.aim_dir()
	for w in get_tree().get_nodes_in_group("wraith"):
		var to: Vector3 = w.global_position - origin
		to.y = 0
		if to.length() < 3.0 and Vector3(fwd.x, 0, fwd.z).normalized().dot(to.normalized()) > 0.5 and not w.banished:
			# 2.18: 서리귀는 여러 번 맞아야 흩어진다(창 1.5, 도끼·곡괭이 1.2, 돌칼 1)
			var power := 1.5
			var used := "spear"
			if player.held in ["axe", "pickaxe"]:
				player.hands.chop()
				power = 1.2
				used = player.held
			elif player.held == "knife":
				player.hands.stab()
				power = 1.0
				used = "knife"
			else:
				player.hands.thrust()
			player.cooldown = 0.5
			w.hurt(origin, power)
			wear(used)
			return true
	return false


## 2.16: 덤벼드는 까치·독수리처럼 바로 앞(2.7m 안)에 온 새를 손에 든 것으로 친다.
func _melee_bird() -> bool:
	var player: Node = world.player
	var origin: Vector3 = player.aim_origin()
	var dir: Vector3 = player.aim_dir()
	for f in get_tree().get_nodes_in_group("flock"):
		var i: int = f.melee_target(origin, dir)
		if i < 0:
			continue
		if player.held == "spear" or (player.hand_like() and world.state.count("spear") > 0):
			player.hands.thrust()
			wear("spear")
		elif player.held in ["axe", "pickaxe"]:
			player.hands.chop()
			wear(player.held)
		elif player.held == "knife":
			player.hands.stab()
			wear("knife")
		else:
			player.hands.punch()
		player.cooldown = 0.45
		world.sound.play("swish", -10.0, 0.1)
		f.kill(i)
		return true
	return false


func _torch_swing() -> void:
	var player: Node = world.player
	player.cooldown = 0.45
	player.hands.torch_swing()
	world.sound.play("torch_whoosh", -4.0, 0.1)
	var origin: Vector3 = player.global_position
	var fwd: Vector3 = player.aim_dir()
	fwd.y = 0
	fwd = fwd.normalized()
	for w in get_tree().get_nodes_in_group("wraith"):
		var to: Vector3 = w.global_position - origin
		to.y = 0
		if to.length() < 4.2 and fwd.dot(to.normalized()) > 0.2:
			w.hurt(origin, 1.0)
	world.scare_animals(origin, 4.0)
	for f in get_tree().get_nodes_in_group("flock"):
		var i: int = f.melee_target(player.aim_origin(), player.aim_dir())
		if i >= 0:
			f.kill(i)
			break
	refresh()
	var mid := mate_in_reach(Pvp.reach("torch"))
	if mid >= 0:
		_struck_mate(mid, "torch")
	if aim.get("type", "") == "node" and aim.node.is_in_group("campfire") and not aim.node.lit():
		world.tend_fire(aim.node)


func _net(moth: Node3D) -> void:
	var player: Node = world.player
	var s: SurvivalState = world.state
	player.cooldown = 0.42
	player.hands.punch()
	if not s.has_tool("net"):
		s.note("불티나비는 잠자리채로 잡아요. 제작 창({craft})에서 만드세요")
		return
	world.sound.play("swish", -6.0, 0.1)
	wear("net")
	var cam: Camera3D = player.camera
	var to: Vector3 = moth.global_position - cam.global_position
	var ang := rad_to_deg((-cam.global_transform.basis.z).angle_to(to.normalized()))
	var chance := MothRules.chance(to.length(), ang, s.running, int(s.upgrades["net"]))
	if world.rng.randf() < chance:
		var rewards := MothRules.rewards(moth.golden)
		s.grant(rewards)
		s.stats["moths"] += 1
		world.hud.toast(rewards)
		world.sound.play("coin" if moth.golden else "pickup", -4.0)
		Fx.burst(world, moth.global_position, "spark")
		moth.queue_free()
	else:
		s.note("놓쳤어요! 천천히 다가가 정면으로 휘둘러 보세요")
		moth.spook = 1.5


func collect(p: Node) -> void:
	if p == null or not is_instance_valid(p) or not p.can_take():
		return
	var player: Node = world.player
	player.hands.grab()
	player.cooldown = maxf(player.cooldown, 0.25)
	world.collect_pickup(p)


# ── 총 ───────────────────────────────────────────────

func can_reload() -> bool:
	var s: SurvivalState = world.state
	return s.count("powder") > 0 and s.count("bullet") > 0


func start_reload() -> bool:
	if reload_left > 0.0 or gun_loaded:
		return false
	if not can_reload():
		world.state.note("화약과 탄환이 있어야 장전할 수 있어요 (작업대에서 만들어요)")
		return false
	world.state.spend("powder")
	world.state.spend("bullet")
	reload_left = GUN_RELOAD
	world.player.hands.start_reload(GUN_RELOAD)
	world.sound.play("reload", -4.0)
	return true


func _fire() -> void:
	var player: Node = world.player
	var s: SurvivalState = world.state
	if reload_left > 0.0:
		return
	if not gun_loaded:
		start_reload()
		player.cooldown = 0.4
		return
	if s.ember < 3.0:
		s.note("불씨가 약해 화승 심지에 불을 붙일 수 없어요")
		player.cooldown = 0.4
		return
	gun_loaded = false
	player.cooldown = 0.6
	s.stats["shots"] = int(s.stats.get("shots", 0)) + 1
	wear("gun")
	player.hands.fire()
	player.shake = maxf(player.shake, 0.55)
	var muzzle: Vector3 = player.hands.muzzle()
	world.sound.play("gunshot", 0.0, 0.05)
	Fx.burst(world, muzzle, "gunsmoke")
	Fx.burst(world, muzzle, "spark")
	world.muzzle_flash(muzzle)
	var origin: Vector3 = player.aim_origin()
	var dir: Vector3 = player.aim_dir()
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * GUN_RANGE)
	q.exclude = [player.get_rid()]
	var hit: Dictionary = space.intersect_ray(q)
	var best_d := GUN_RANGE
	var best: Variant = null
	if not hit.is_empty():
		best_d = origin.distance_to(hit.position)
		best = hit
	for f in get_tree().get_nodes_in_group("flock"):
		var h: Dictionary = f.hit_test(origin, dir, best_d, 0.25)
		if not h.is_empty() and h.dist < best_d:
			best_d = h.dist
			best = {"flock": f, "index": h.index}
	# 2.17 서로 공격: 동료도 총에 맞는다
	if world.net != null and world.net.is_online() and world.net.pvp:
		for id in world.net.mates:
			var mate: Node3D = world.net.mates[id]
			if not is_instance_valid(mate) or mate.dead or mate.riding:
				continue
			var md := Pvp.ray_body(origin, dir, mate.global_position, best_d)
			if md >= 0.0 and md < best_d:
				best_d = md
				best = {"mate": int(id)}
	for w in get_tree().get_nodes_in_group("wraith"):
		var c: Vector3 = w.global_position + Vector3(0, 1.4, 0)
		var oc := origin - c
		var b := oc.dot(dir)
		var disc := b * b - (oc.dot(oc) - 0.7 * 0.7)
		if disc >= 0.0:
			var d := -b - sqrt(disc)
			if d > 0.0 and d < best_d:
				best_d = d
				best = {"wraith": w}
	if best is Dictionary:
		var bd: Dictionary = best
		if bd.has("mate"):
			_struck_mate(int(bd["mate"]), "gun")
		elif bd.has("flock"):
			bd.flock.kill(bd.index)
		elif bd.has("wraith"):
			bd.wraith.hurt(origin, 3.0)
		elif bd.has("collider"):
			var col: Object = bd.collider
			var n: Node = col as Node
			while n != null and not n.is_in_group("animal"):
				n = n.get_parent()
			if n != null:
				world.hit_animal(n, 6, origin)
			else:
				Fx.burst(world, bd.position, "dust")
				world.sound.play_at(world, bd.position, "ricochet", -4.0, 50.0)
	world.scare_animals(origin, 70.0)
	for f2 in get_tree().get_nodes_in_group("flock"):
		if f2.center.distance_to(origin) < 90.0:
			f2.take_off(origin)
	world.tutorial_event("shoot")
	if can_reload():
		get_tree().create_timer(0.5).timeout.connect(start_reload)


# ── 우클릭 ───────────────────────────────────────────

func secondary(pressed: bool) -> void:
	var player: Node = world.player
	if player.vehicle != null:
		return
	match player.held:
		"gun":
			player.hands.aiming = pressed
		"spear":
			if pressed:
				if world.state.count("spear") > 0:
					player.hands.winding = true
			elif player.hands.winding:
				_throw()
		"torch":
			# 2.18: 횃불을 들고 우클릭하면 발 앞 땅에 꽂는다
			if pressed and player.cooldown <= 0.0:
				player.cooldown = 0.4
				world.plant_torch()


func _throw() -> void:
	var player: Node = world.player
	var s: SurvivalState = world.state
	if s.count("spear") <= 0:
		player.hands.winding = false
		return
	var power: float = clampf(player.hands.windup, 0.35, 1.0)
	# 2.18: 던진 창은 닳음을 지니고 날아간다(주우면 새 자루로 센다). 손에 남은 창은 새것부터.
	s.wear.erase("spear")
	s.spend("spear")
	player.hands.throw_spear()
	player.cooldown = 0.6
	world.sound.play("throw", -2.0, 0.1)
	var p := Node3D.new()
	p.set_script(load("res://scripts/actors/spear_projectile.gd"))
	p.world = world
	var dir: Vector3 = player.aim_dir()
	p.vel = dir * SPEAR_SPEED * power + Vector3(0, 1.2, 0) + player.velocity * 0.5
	world.add_child(p)
	p.global_position = player.aim_origin() + dir * 0.6 + player.camera.global_transform.basis.x * 0.2
	world.tutorial_event("throw")
	if s.count("spear") <= 0:
		player.get_tree().create_timer(0.4).timeout.connect(func(): player.select("hand"))


# ── E ────────────────────────────────────────────────

func use() -> void:
	var player: Node = world.player
	var s: SurvivalState = world.state
	if player.vehicle != null:
		world.exit_vehicle()
		return
	refresh()
	match aim.get("type", ""):
		"pickup":
			collect(aim.node)
			return
		"scatter":
			var info: Dictionary = world.scatter.TYPES[aim.entry.type]
			if info.get("tool", "") == "":
				_work_scatter()
			else:
				s.note("도구로 캐요 ({attack})")
			return
		"moth":
			_net(aim.node)
			return
		"water":
			if not s.has_tool("rod"):
				s.note("낚싯대가 있어야 낚시할 수 있어요 (가지 2, 풀줄기 3)")
				return
			world.open_minigame("fishing", null)
			return
		"node":
			_use_node(aim.node)
			return
	s.note("떨어진 물건 줍기, 불·작업대·탈것·봉화대 살피기 ({use})")


func _use_node(t: Node) -> void:
	var s: SurvivalState = world.state
	if t.is_in_group("tree_body"):
		var forest: Node = world.forest
		if forest.has_knot(t.index):
			if s.has_tool("knife"):
				world.open_minigame("rhythm", t)
			else:
				s.note("송진 옹이는 돌칼로 껍질을 따야 받을 수 있어요")
		elif forest.can_shake(t.index):
			if s.has_tool("basket"):
				world.open_minigame("catch", t)
			else:
				s.note("바구니가 있어야 솔방울을 받을 수 있어요")
		else:
			s.note("이 나무에서는 할 수 있는 일이 없습니다")
		return
	if t.is_in_group("campfire"):
		if not t.lit():
			s.note("꺼진 %s입니다. 불씨를 나눠 다시 붙이세요 ({attack})" % ("화덕" if t.hearth else "모닥불"))
		elif s.count("meat") > 0 or s.count("fish") > 0:
			world.cook_at(t)
		elif s.count("branch") < CampfireState.KILN_BRANCHES:
			s.note("숯가마에는 나뭇가지 %d개가 필요합니다" % CampfireState.KILN_BRANCHES)
		else:
			world.open_minigame("kiln", t)
		return
	if t.is_in_group("dig_site"):
		if s.has_tool("shovel"):
			world.open_minigame("dig", t)
		else:
			s.note("나무 삽이 있어야 균열을 팔 수 있어요")
		return
	if t.is_in_group("altar"):
		world.open_shop()
		return
	if t.is_in_group("workbench"):
		world.open_craft(true)
		return
	if t.is_in_group("beacon"):
		world.light_beacon(t)
		return
	if t.is_in_group("vehicle"):
		world.use_vehicle(t)
		return
	if t.is_in_group("fallen_log"):
		s.note("쓰러진 나무는 도끼로 잘라 통나무로 만들어요 ({attack})")
		return
	if t.is_in_group("animal"):
		s.note("때리기 ({attack}) · 창은 눌렀다 떼면 던져요 ({aim})")
		return
	if t.is_in_group("standing_torch"):
		world.take_torch(t)
		return
	# 2.16: 문, 짓는 집, 밭
	if t.is_in_group("door"):
		if t.toggle():
			world.player.hands.grab()
		return
	if t.is_in_group("cabin"):
		if t.style == "wood" and t.stage < Cabin.STAGES:
			world.builds.raise(t)
		else:
			s.note("문을 열고 들어가면 비와 모래폭풍을 피해요")
		return
	if t.is_in_group("plot"):
		if t.use():
			world.player.hands.grab()
		return
	# 2.17 침대, 보관 상자
	if t.is_in_group("bed"):
		world.lie_down(t)
		return
	if t.is_in_group("chest"):
		world.player.hands.grab()
		t.peek()
		world.menu.show_chest(t)
		return
	s.note("이것으로는 할 수 있는 일이 없습니다")
