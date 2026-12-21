extends Node3D
## 2.16 짓기: 집과 밭을 놓고(자리 고르기), 집을 단계마다 올리고, 저장·LAN으로 나눈다.
## 짓기 창에서 고르면 몸 앞에 반투명한 터가 보인다. 초록이면 {attack}로 놓고, 빨강이면 까닭을 보여 준다.
## {tool_next}/{tool_prev}로 돌리고 {aim}나 Esc로 그만둔다.
## 놓은 집·밭은 이 노드(world.builds)의 자식이다.
## 2.17: 보관 상자도 자식으로 놓는다. 화덕·침대는 가까운 다 지은 집 안에, 울타리는 바라보는 밭에 붙는다.
## 방장(또는 혼자)은 울타리 없는 밭으로 토끼를 부르고, 닿은 토끼는 작물을 갉아먹는다.

## 토끼가 밭을 알아채는 거리, 한 번 먹은 뒤 다시 먹기까지(월드 시계 초), 사람이 이만큼 가까우면 토끼가 오지 않는다
const LURE_RANGE := 28.0
const NIBBLE_GAP := 90.0
const GUARD_RANGE := 7.0
## 2.19 까마귀: 한 밭을 다시 쪼아 먹기까지(월드 시계 초), 1초마다 밭마다 떼가 날아올 확률,
## 사람이 이만큼 가까우면 내려앉지 않고 앉아 있던 떼도 날아간다, 이 안에 쉬는 떼를 부른다(없으면 멀리서 작은 떼가 온다),
## 한꺼번에 밭에 오는 떼 수
const RAID_GAP := 150.0
const RAID_CHANCE := 0.025
const RAID_SCARE := 9.0
const RAID_FROM := 120.0
const RAID_MAX := 2

var world: Node
var placing := ""
var yaw := 0.0
var spot := Vector3.ZERO
var why := ""
var ghost: MeshInstance3D
var ghost_mat: StandardMaterial3D
## 2.17 화덕·침대·울타리를 붙일 집이나 밭
var target: Node
var _pest_t := 1.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	ghost_mat = StandardMaterial3D.new()
	ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ghost_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	ghost_mat.no_depth_test = false
	ghost = MeshInstance3D.new()
	ghost.material_override = ghost_mat
	ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ghost.visible = false
	add_child(ghost)


func houses() -> Array:
	return get_children().filter(func(n: Node) -> bool: return n.is_in_group("house"))


func plots() -> Array:
	return get_children().filter(func(n: Node) -> bool: return n.is_in_group("plot"))


func chests() -> Array:
	return get_children().filter(func(n: Node) -> bool: return n.is_in_group("chest"))


func count_of(kind: String) -> int:
	match kind:
		"house":
			return houses().size()
		"plot":
			return plots().size()
		"chest":
			return chests().size()
	return 0


## 다 지은 집들
func finished_houses() -> Array:
	return houses().filter(func(h: Node) -> bool: return h.stage >= Cabin.STAGES)


# ── 자리 고르기 ──────────────────────────────────────

func begin(kind: String) -> String:
	var msg := Building.why_not_kind(world.state, kind, houses().size(), plots().size(), chests().size())
	if msg == "" and Building.attaches(kind) == "house" and finished_houses().is_empty():
		msg = "먼저 집을 다 지어야 해요 (문까지 달기)"
	if msg != "":
		return msg
	placing = kind
	target = null
	yaw = world.player.rotation.y
	if kind == "house":
		yaw = roundf(yaw / (PI * 0.5)) * PI * 0.5
	ghost.mesh = _ghost_mesh(kind)
	ghost.visible = true
	_update(0.0)
	if Building.attaches(kind) == "house":
		world.state.note(Controls.fmt("다 지은 집 안이나 곁에서 {attack} 짓기 · {aim} 그만두기"))
	elif Building.attaches(kind) == "plot":
		world.state.note(Controls.fmt("밭을 바라보고 {attack} 짓기 · {aim} 그만두기"))
	else:
		world.state.note(Controls.fmt("{attack} 짓기 · {tool_next} 돌리기 · {aim} 그만두기"))
	return ""


func cancel() -> void:
	placing = ""
	target = null
	ghost.visible = false


func turn(dir: int) -> void:
	if Building.attaches(placing) != "":
		return
	yaw += dir * PI * (0.5 if placing == "house" else 0.25)
	world.sound.play("ui", -10.0)
	_update(0.0)


func _process(delta: float) -> void:
	if placing != "":
		_update(delta)
	_pest_t -= delta
	if _pest_t <= 0.0:
		_pest_t = 1.0
		_pests()


func _update(_delta: float) -> void:
	var p: Node = world.player
	if p == null or not world.playing or world.state.dead or p.vehicle != null:
		cancel()
		return
	var info: Dictionary = Building.KINDS[placing]
	var fwd: Vector3 = -p.global_transform.basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	var at: Vector3 = p.global_position + fwd * float(info.get("ahead", 2.2))
	at.y = world.terrain.height_at(at.x, at.z)
	if Building.attaches(placing) != "":
		target = attach_target(placing, p.global_position, at)
		why = attach_problem(placing, target)
		if target != null:
			at = attach_spot(placing, target)
			yaw = target.rotation.y
	elif placing == "chest":
		var inside := finished_house_at(at)
		if inside != null:
			at.y = inside.slot(inside.global_transform.affine_inverse() * at).y
		why = chest_problem(at, yaw)
	else:
		why = site_problem(placing, at, yaw)
	spot = at
	var lack := Building.missing(world.state, Building.place_cost(placing))
	if why == "" and not lack.is_empty():
		why = "재료가 모자랍니다 · " + Items.describe(lack)
	ghost.global_position = at + Vector3(0, 0.05, 0)
	ghost.rotation = Vector3(0, yaw, 0)
	ghost_mat.albedo_color = Color(0.35, 1.0, 0.55, 0.35) if why == "" else Color(1.0, 0.35, 0.3, 0.35)


## 자리의 문제(빈 글이면 괜찮다). 둘레 땅 높이, 물, 사막, 가까운 다른 것과 나무, 2.17부터 동료가 선 곳도 본다.
## ignore_peer: 방장이 참가자의 요청을 볼 때 그 참가자(자기 몸은 참가자 쪽에서 이미 봤다)
func site_problem(kind: String, at: Vector3, turn_yaw: float, ignore_peer: int = -1) -> String:
	var terrain: TerrainField = world.terrain
	var r: float = Building.KINDS[kind]["radius"]
	var half: float = Cabin.HALF if kind == "house" else (0.5 if kind == "chest" else 0.9)
	var heights: Array = []
	var water := false
	for x in [-half, 0.0, half]:
		for z in [-half, 0.0, half]:
			var q := at + Vector3(x, 0, z).rotated(Vector3.UP, turn_yaw)
			heights.append(terrain.height_at(q.x, q.z))
			if terrain.is_water(q.x, q.z) and terrain.height_at(q.x, q.z) < TerrainField.WATER_Y + 0.2:
				water = true
	if not terrain.inside(at.x, at.z, 40.0):
		return "지도 가장자리에는 지을 수 없어요"
	var why_block := blocked(at, r)
	if why_block == "" and kind == "house":
		why_block = mate_in_way(at, ignore_peer)
	return Building.why_not_site(kind, heights, water, terrain.desert_at(at.x, at.z), why_block)


## 2.17: 집터 안(벽이 올라갈 자리)에 동료가 서 있으면 그 까닭. 동료가 벽 속에 갇히지 않게 한다.
func mate_in_way(at: Vector3, ignore_peer: int = -1) -> String:
	if world.net == null or not world.net.is_online():
		return ""
	for m: Vector3 in world.net.mate_positions(ignore_peer):
		if _flat(m, at) < Cabin.HALF * 1.42 + 0.8:
			return "동료가 집터 안에 있어요 · 비켜 달라고 해 주세요"
	return ""


# ── 2.17 화덕·침대·울타리·상자 자리 ────────────────────

## 화덕·침대: 내가 안에 있거나 가장 가까운(8m 안) 다 지은 집. 울타리: 바라보는 곳(at)에서 가장 가까운 밭.
func attach_target(kind: String, from: Vector3, at: Vector3) -> Node:
	if Building.attaches(kind) == "house":
		var inside := finished_house_at(from)
		if inside != null:
			return inside
		var best: Node = null
		var bd := 8.0
		for h in finished_houses():
			var d := _flat(h.global_position, from)
			if d < bd:
				bd = d
				best = h
		return best
	var best_p: Node = null
	var bp := 2.6
	for pl in plots():
		var d2 := minf(_flat(pl.global_position, at), _flat(pl.global_position, from) + 0.6)
		if d2 < bp:
			bp = d2
			best_p = pl
	return best_p


func attach_problem(kind: String, t: Node) -> String:
	if t == null:
		return "다 지은 집 안이나 곁에서 지어요" if Building.attaches(kind) == "house" else "밭을 바라보고 지어요"
	match kind:
		"hearth":
			if t.hearth:
				return "이 집에는 화덕이 이미 있어요"
			if _chest_near(t.slot(Building.HEARTH_SLOT), 1.1):
				return "보관 상자가 화덕 자리를 막고 있어요"
		"bed":
			if t.bed:
				return "이 집에는 침대가 이미 있어요"
			if _chest_near(t.slot(Building.BED_SLOT), 1.3):
				return "보관 상자가 침대 자리를 막고 있어요"
		"fence":
			if t.fenced:
				return "이 밭에는 울타리가 이미 있어요"
		"scarecrow":
			if t.scarecrow:
				return "이 밭에는 허수아비가 이미 있어요"
	return ""


func attach_spot(kind: String, t: Node) -> Vector3:
	match kind:
		"hearth":
			return t.slot(Building.HEARTH_SLOT)
		"bed":
			return t.slot(Building.BED_SLOT)
	return t.global_position


func _chest_near(p: Vector3, within: float) -> bool:
	for c in chests():
		if _flat(c.global_position, p) < within:
			return true
	return false


## 이 점을 품은 다 지은 집(지붕 아래 안쪽)
func finished_house_at(p: Vector3) -> Node:
	for h in finished_houses():
		var l: Vector3 = h.global_transform.affine_inverse() * p
		if absf(l.x) < Cabin.INNER and absf(l.z) < Cabin.INNER:
			return h
	return null


## 보관 상자 자리: 다 지은 집 안이면 벽·문·화덕·침대 자리를 피하고, 밖이면 밭처럼 본다.
func chest_problem(at: Vector3, turn_yaw: float) -> String:
	var h := finished_house_at(at)
	if h == null:
		for x in houses():
			if _flat(x.global_position, at) < Cabin.HALF * 1.42 + 0.5:
				return "집 안(다 지은 집)이나 집에서 조금 떨어진 곳에 놓아요"
		var why_site := site_problem("chest", at, turn_yaw)
		if why_site == "" and _chest_near(at, 1.0):
			why_site = "다른 상자와 너무 가까워요"
		return why_site
	var l: Vector3 = h.global_transform.affine_inverse() * at
	if absf(l.x) > Cabin.INNER - 0.5 or absf(l.z) > Cabin.INNER - 0.38:
		return "벽에 너무 붙었어요"
	if l.z < -Cabin.INNER + 1.3 and absf(l.x) < 1.0:
		return "문을 막아요"
	if Vector2(l.x - Building.HEARTH_SLOT.x, l.z - Building.HEARTH_SLOT.z).length() < 1.1:
		return "화덕 자리예요"
	if absf(l.x - Building.BED_SLOT.x) < 1.0 and absf(l.z - Building.BED_SLOT.z) < 1.4:
		return "침대 자리예요"
	if _chest_near(at, 1.0):
		return "다른 상자와 너무 가까워요"
	return ""


## 2.17 방장: 참가자가 놓겠다는 집·밭을 확인한다(한도, 자리). 빈 글이면 놓아도 된다.
func check_remote_build(kind: String, at: Vector3, turn_yaw: float, from: int) -> String:
	if not Building.KINDS.has(kind):
		return "없는 것입니다"
	if kind == "house" and houses().size() >= Building.MAX_HOUSES:
		return "이 숲에는 집이 이미 %d채예요 (함께 쓰는 한도)" % Building.MAX_HOUSES
	if kind == "plot" and plots().size() >= Building.MAX_PLOTS:
		return "이 숲에는 밭이 이미 %d칸이에요 (함께 쓰는 한도)" % Building.MAX_PLOTS
	if kind == "chest" and chests().size() >= Building.MAX_CHESTS:
		return "이 숲에는 보관 상자가 이미 %d개예요 (함께 쓰는 한도)" % Building.MAX_CHESTS
	if Building.attaches(kind) != "":
		return "없는 것입니다"
	if kind == "chest":
		var inside := finished_house_at(at)
		at.y = world.terrain.height_at(at.x, at.z) if inside == null else inside.slot(inside.global_transform.affine_inverse() * at).y
		return chest_problem(at, turn_yaw)
	at.y = world.terrain.height_at(at.x, at.z)
	var why_site := site_problem(kind, at, turn_yaw, from)
	if why_site == "" and kind == "house" and _flat(world.player.global_position, at) < Cabin.HALF * 1.42 + 0.8:
		why_site = "방장이 집터 안에 있어요 · 비켜 달라고 해 주세요"
	return why_site


## 다른 집·밭·오두막·모닥불·작업대·제단·탈것·봉화대·나무와 겹치면 그 까닭
func blocked(at: Vector3, r: float) -> String:
	for n in get_children():
		if n == ghost:
			continue
		var other: float = Building.KINDS["house" if n.is_in_group("house") else ("chest" if n.is_in_group("chest") else "plot")]["radius"]
		if _flat(n.global_position, at) < r + other - 0.4:
			return "다른 집·밭·상자와 너무 가까워요"
	for s: Vector3 in world.plan.get("shelters", []):
		if _flat(s, at) < r + 4.6:
			return "사막 오두막과 너무 가까워요"
	for group in [world.fires, world.vehicles, world.beacons]:
		for n in group.get_children():
			if _flat(n.global_position, at) < r + 1.6:
				return "모닥불·탈것·봉화대와 너무 가까워요"
	for n in [world.workbench, world.altar]:
		if n != null and _flat(n.global_position, at) < r + 1.6:
			return "야영지 작업대·제단과 너무 가까워요"
	if not world.forest.trees_near(at, r + 0.6).is_empty():
		return "나무가 있어요 · 베어 내거나 트인 곳을 고르세요"
	return ""


static func _v3(a: Variant) -> Vector3:
	if a is Array and a.size() >= 3:
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return Vector3.ZERO


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## 좌클릭: 지금 자리에 놓는다. 놓았으면 true.
func confirm() -> bool:
	if placing == "" or world.player == null or not is_instance_valid(world.player):
		return false
	_update(0.0)
	if why != "":
		world.state.note(why)
		world.sound.play("fail", -8.0)
		return false
	var kind := placing
	var cost := Building.place_cost(kind)
	var tgt := target
	Building.spend(world.state, cost)
	cancel()
	world.player.hands.grab()
	# 2.17 화덕·침대·울타리: 집·밭에 붙인다(참가자는 방장에게 묻는다)
	if Building.attaches(kind) != "":
		var tp: Vector3 = tgt.global_position
		if world.net != null and world.net.is_client():
			world.state.note("방장에게 확인하는 중…")
			world.net.request("furnish_req", {"kind": kind, "at": [tp.x, tp.y, tp.z]}, func(ok: bool, d: Dictionary) -> void:
				if ok:
					_furnished(kind, attach_spot(kind, tgt) if is_instance_valid(tgt) else tp)
				else:
					world.state.grant(cost)
					world.state.note("%s · 재료를 돌려받았어요" % str(d.get("msg", "지을 수 없어요")))
					world.sound.play("fail", -8.0))
			return true
		furnish(kind, tgt)
		if world.net != null:
			world.net.event("furnish", {"kind": kind, "at": [tp.x, tp.y, tp.z]})
		_furnished(kind, attach_spot(kind, tgt))
		return true
	# 2.17: 참가자는 방장에게 먼저 묻는다(한도·자리). 안 되면 재료를 돌려받는다.
	if world.net != null and world.net.is_client():
		var at := spot
		world.state.note("방장에게 확인하는 중…")
		world.net.request("build_req", {"kind": kind, "at": [at.x, at.y, at.z], "yaw": yaw}, func(ok: bool, d: Dictionary) -> void:
			if ok:
				_built(kind, at)
			else:
				world.state.grant(cost)
				world.state.note("%s · 재료를 돌려받았어요" % str(d.get("msg", "지을 수 없어요")))
				world.sound.play("fail", -8.0))
		return true
	# 2.18: 튕김을 찾을 수 있게 기록(logs/godot.log)에 남긴다
	print("[짓기] %s 놓는 중 %s" % [kind, str(spot.snappedf(0.1))])
	place(kind, spot, yaw)
	_built(kind, spot)
	if kind == "plot" and Durability.use(world.state, "hoe", 2):
		world.tool_broke("hoe")
	print("[짓기] %s 놓음" % kind)
	return true


## 방장이나 혼자일 때: 놓고 함께하는 사람에게 알린다
func place(kind: String, at: Vector3, turn_yaw: float) -> Node:
	var n: Node
	match kind:
		"house":
			n = add_house(at, turn_yaw, 1, false)
		"chest":
			n = add_chest(at, turn_yaw, {})
		_:
			n = add_plot(at, turn_yaw, "", 0.0)
	if world.net != null:
		world.net.event("build", {"kind": kind, "at": [at.x, at.y, at.z], "yaw": turn_yaw})
	return n


func _built(kind: String, at: Vector3) -> void:
	if kind == "house":
		world.sound.play_at(world, at, "build", 0.0, 30.0)
		world.state.note("집터를 놓았어요 · 바라보고 {use}로 벽과 지붕을 올려요")
	elif kind == "chest":
		world.sound.play_at(world, at, "build", -4.0, 20.0)
		world.state.note("보관 상자를 놓았어요 · 바라보고 {use}로 열어요. 쓰러져도 상자 안 물건은 남아요")
	else:
		world.sound.play_at(world, at, "till", 0.0, 25.0)
		world.state.note("밭을 일궜어요 · 바라보고 {use}로 씨앗을 심어요")
	Fx.burst(world, at + Vector3(0, 0.3, 0), "dust")
	world.tutorial_event("build_" + kind)


# ── 2.17 화덕·침대·울타리 ───────────────────────────

## 집·밭에 붙인다(방장이나 혼자일 때, 또는 방장이 알려 왔을 때). fuel: 저장된 화덕 연료
func furnish(kind: String, t: Node, fuel: float = -1.0) -> void:
	if t == null or not is_instance_valid(t):
		return
	match kind:
		"hearth":
			if t.hearth and is_instance_valid(t.hearth_fire):
				return
			t.hearth = true
			t.hearth_fire = world.add_campfire(t.slot(Building.HEARTH_SLOT), fuel, true, t.rotation.y)
		"bed":
			if t.bed:
				return
			t.bed = true
			t.rebuild()
			_off_bed(t)
		"fence":
			t.fenced = true
			t.refresh_fence()
		"scarecrow":
			t.scarecrow = true
			t.refresh_scarecrow()


## 침대가 생긴 자리에 내가 서 있으면 침대 곁으로 비킨다
func _off_bed(house: Node) -> void:
	var pl: Node3D = world.player
	if pl == null or house.bed_body == null:
		return
	var l: Vector3 = house.bed_body.global_transform.affine_inverse() * pl.global_position
	if absf(l.x) < 0.75 and absf(l.z) < 1.25 and l.y < 1.0:
		pl.global_position = house.bed_body.wake_spot()


func _furnished(kind: String, at: Vector3) -> void:
	world.sound.play_at(world, at, "build", -2.0, 25.0)
	Fx.burst(world, at + Vector3(0, 0.4, 0), "dust")
	match kind:
		"hearth":
			world.sound.play_at(world, at, "ignite", -4.0, 20.0)
			world.state.note("화덕을 놓았어요 · 연료를 넣으면({attack}) 비를 맞지 않고 오래 타요. 굽기({use})도 돼요")
		"bed":
			world.state.note("침대를 놓았어요 · 누워 보면({use}) 쓰러져도 이 집에서 다시 시작해요")
		"fence":
			world.state.note("밭에 울타리를 둘렀어요 · 이제 토끼가 작물을 먹지 못해요")
		"scarecrow":
			world.state.note("허수아비를 세웠어요 · 둘레 %dm 밭에는 까마귀가 내려앉지 못해요" % int(Building.SCARECROW_RANGE))
	world.tutorial_event("build_" + kind)


## 저장·방장 알림의 자리로 집·밭 찾기
func attach_at(kind: String, at: Vector3) -> Node:
	return near(at, "house", 1.0) if Building.attaches(kind) == "house" else near(at, "plot", 0.6)


## 방장: 참가자가 붙이겠다는 것을 확인하고 붙인다. 빈 글이면 붙였다.
func check_remote_furnish(kind: String, at: Vector3) -> String:
	if Building.attaches(kind) == "":
		return "없는 것입니다"
	var t := attach_at(kind, at)
	if t == null or (Building.attaches(kind) == "house" and t.stage < Cabin.STAGES):
		return "집이나 밭을 찾지 못했어요"
	var why_not := attach_problem(kind, t)
	if why_not != "":
		return why_not.replace("이 집에는", "동료가 먼저 놓아 이 집에는").replace("이 밭에는", "동료가 먼저 %s 이 밭에는" % ("세워" if kind == "scarecrow" else "둘러"))
	furnish(kind, t)
	var tp: Vector3 = t.global_position
	world.net.event("furnish", {"kind": kind, "at": [tp.x, tp.y, tp.z]})
	return ""


# ── 2.17 보관 상자 ───────────────────────────────────

func add_chest(at: Vector3, turn_yaw: float, items: Variant) -> Node:
	var c := StaticBody3D.new()
	c.set_script(load("res://scripts/world/chest.gd"))
	c.world = world
	c.position = at
	c.rotation.y = turn_yaw
	add_child(c)
	c.set_items(items)
	if finished_house_at(at) == null:
		world.scatter.clear_area(at, 0.8)
		DesertScenery.clear_area(world, at, 0.8)
	return c


func _chest_at(c: Node) -> Array:
	var p: Vector3 = c.global_position
	return [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)]


## 가방 → 상자. 할 말이 있으면 돌려준다(빈 글이면 넣었거나 묻는 중).
func chest_put(c: Node, id: String, want: int) -> String:
	var s: SurvivalState = world.state
	var n := mini(want, s.count(id))
	if n <= 0 or not is_instance_valid(c):
		return ""
	if c.asking:
		return "방장에게 확인하는 중…"
	var room := Building.chest_room(c.items, id, n)
	if room <= 0:
		return "상자에 자리가 없어요 (%d가지, 가지마다 %d개)" % [Building.CHEST_KINDS, Building.CHEST_STACK]
	s.spend(id, room)
	_after_bag_change(id)
	world.sound.play("ui", -8.0)
	if world.net != null and world.net.is_client():
		c.asking = true
		world.net.request("chest_req", {"at": _chest_at(c), "op": "put", "id": id, "n": room}, func(ok: bool, d: Dictionary) -> void:
			if is_instance_valid(c):
				c.asking = false
			var put_n := clampi(int(d.get("n", 0)), 0, room) if ok else 0
			if put_n < room:
				s.grant({id: room - put_n})
				s.note("상자가 가득 차서 %d개를 돌려받았어요" % (room - put_n))
			world.menu.refresh_chest())
		return ""
	c.put(id, room)
	chest_changed(c)
	return ""


## 상자 → 가방
func chest_take(c: Node, id: String, want: int) -> String:
	var s: SurvivalState = world.state
	if not is_instance_valid(c) or want <= 0 or int(c.items.get(id, 0)) <= 0:
		return ""
	if c.asking:
		return "방장에게 확인하는 중…"
	world.sound.play("ui", -8.0)
	if world.net != null and world.net.is_client():
		c.asking = true
		world.net.request("chest_req", {"at": _chest_at(c), "op": "take", "id": id, "n": want}, func(ok: bool, d: Dictionary) -> void:
			if is_instance_valid(c):
				c.asking = false
			if ok:
				s.grant(Net.clean_items(d.get("got", {})))
			else:
				s.note("동료가 먼저 꺼냈어요")
			world.menu.refresh_chest())
		return ""
	var got: int = c.take(id, want)
	s.grant({id: got})
	chest_changed(c)
	return ""


## 방장: 참가자의 넣기·빼기. [ok, 답]
func answer_chest(d: Dictionary) -> Array:
	var c := near(_v3(d.get("at", [0, 0, 0])), "chest", 0.6)
	var id := str(d.get("id", ""))
	var n := clampi(int(d.get("n", 0)), 0, Building.CHEST_STACK)
	if c == null or not Items.DATA.has(id) or n <= 0:
		return [false, {}]
	if str(d.get("op", "")) == "put":
		var put_n: int = c.put(id, n)
		chest_changed(c)
		return [true, {"n": put_n}]
	var got: int = c.take(id, n)
	if got <= 0:
		return [false, {}]
	chest_changed(c)
	return [true, {"got": {id: got}}]


## 상자 내용이 바뀌었다: 함께하는 사람에게 알리고 열린 창을 고친다
func chest_changed(c: Node) -> void:
	if world.net != null and not world.net.is_client():
		world.net.event("chest", {"at": _chest_at(c), "items": c.items.duplicate()})
	world.menu.refresh_chest()


## 넣은 물건이 손에 든 것이면 손으로 바꾼다(창·횃불을 모두 넣었을 때)
func _after_bag_change(id: String) -> void:
	var pl: Node = world.player
	if pl != null:
		pl.sync_hotbar()


# ── 2.17 토끼와 밭 ──────────────────────────────────

## 방장이나 혼자일 때 1초마다: 울타리 없는 작물 곁 토끼를 부르고, 닿은 토끼는 갉아먹는다.
func _pests() -> void:
	if world == null or not world.playing or (world.net != null and world.net.is_client()):
		return
	_bird_raids()
	var crops: Array = plots().filter(func(pl: Node) -> bool: return pl.crop != "" and not pl.fenced)
	if crops.is_empty():
		return
	var rabbits: Array = []
	for a in get_tree().get_nodes_in_group("animal"):
		if a.kind == "rabbit" and a.alive() and not a.puppet:
			rabbits.append(a)
	for pl in crops:
		var at: Vector3 = pl.global_position
		var guard: Dictionary = world.nearest_player(at)
		var guarded: bool = float(guard.dist) < GUARD_RANGE
		var hungry: bool = world.state.clock - pl.nibbled_at > NIBBLE_GAP
		for r in rabbits:
			var d := _flat(r.global_position, at)
			if d > LURE_RANGE:
				continue
			if guarded:
				if r.lure.is_finite() and _flat(r.lure, at) < 0.5:
					r.lure = Vector3.INF
				continue
			if d < 1.3 and hungry:
				nibble(pl)
				r.lure = Vector3.INF
				hungry = false
			elif hungry and not r.lure.is_finite() and r.flee_timer <= 0.0 and _rng.randf() < 0.08:
				r.lure_to(at + Vector3(_rng.randf_range(-0.4, 0.4), 0, _rng.randf_range(-0.4, 0.4)))


## 토끼가 밭을 갉아먹었다(방장이나 혼자일 때). 가까운 사람에게 알린다.
func nibble(pl: Node) -> void:
	var name: String = Farming.CROPS[pl.crop]["name"]
	var gone: bool = pl.nibble()
	var at: Vector3 = pl.global_position
	world.sound.play_at(world, at, "harvest", -10.0, 20.0)
	Fx.burst(world, at + Vector3(0, 0.3, 0), "leaf")
	nibble_note(at, name, gone)
	if world.net != null:
		world.net.event("nibble", {"at": [at.x, at.y, at.z], "crop": name, "gone": gone})


func nibble_note(at: Vector3, crop_name: String, gone: bool, by: String = "rabbit") -> void:
	if world.player == null or world.player.global_position.distance_to(at) > 70.0:
		return
	if by == "crow":
		if gone:
			world.state.note("까마귀가 밭의 %s 싹을 다 쪼아 먹었어요! 짓기 창({build})에서 허수아비를 세워요" % crop_name)
		else:
			world.state.note("까마귀가 밭의 %s 쪼아 먹었어요 · 허수아비를 세우면 막을 수 있어요" % Korean.josa(crop_name, "을"))
		return
	if gone:
		world.state.note("토끼가 밭의 %s 싹을 다 먹어 버렸어요! 짓기 창({build})에서 밭 울타리를 둘러요" % crop_name)
	else:
		world.state.note("토끼가 밭의 %s 갉아먹었어요 · 울타리를 두르면 막을 수 있어요" % Korean.josa(crop_name, "을"))


# ── 2.19 까마귀 ──────────────────────────────────────

## 허수아비가 지키는 자리인가(둘레 SCARECROW_RANGE 안 밭에 허수아비가 있다)
func scared(at: Vector3) -> bool:
	for pl in plots():
		if pl.scarecrow and _flat(pl.global_position, at) < Building.SCARECROW_RANGE:
			return true
	return false


func _raider_of(pl: Node) -> Node:
	for f in get_tree().get_nodes_in_group("flock"):
		if f.kind == "crow" and f.raid_plot == pl:
			return f
	return null


## 방장(또는 혼자): 낮에 사람이 멀고 허수아비가 없는 밭에 까마귀 떼를 부른다. 사람이 다가오거나 허수아비가 서면 날려 보낸다.
func _bird_raids() -> void:
	var raiding := 0
	for f in get_tree().get_nodes_in_group("flock"):
		if f.kind == "crow" and f.raid_plot != null:
			raiding += 1
	for pl in plots():
		var at: Vector3 = pl.global_position
		var raider := _raider_of(pl)
		var guard: Dictionary = world.nearest_player(at)
		var person_near: bool = float(guard.dist) < RAID_SCARE
		if raider != null:
			if person_near or pl.crop == "" or scared(at):
				for f in get_tree().get_nodes_in_group("flock"):
					if f.kind == "crow" and f.raid_plot == pl:
						f.end_raid(guard.pos if person_near else at + Vector3(1, 0, 0))
			continue
		if pl.crop == "" or person_near or world.state.is_night() or raiding >= RAID_MAX:
			continue
		if world.state.clock - pl.pecked_at < RAID_GAP or scared(at) or _rng.randf() >= RAID_CHANCE:
			continue
		if send_crows(pl, guard.pos):
			raiding += 1


## 가까이 쉬는 까마귀 떼를 밭으로 보낸다. 없으면 사람 반대쪽 멀리서 작은 떼가 날아온다. 보냈으면 true.
func send_crows(pl: Node, person: Vector3) -> bool:
	var at: Vector3 = pl.global_position
	var best: Node = null
	var bd := RAID_FROM
	for f in get_tree().get_nodes_in_group("flock"):
		if f.kind != "crow" or f.mode != "rest" or f.raid_plot != null or f.alive_count() == 0:
			continue
		var d := _flat(f.center, at)
		if d < bd:
			bd = d
			best = f
	if best == null:
		var away := Vector3(at.x - person.x, 0, at.z - person.z)
		var base_a := atan2(away.z, away.x) if away.length() > 0.5 else _rng.randf() * TAU
		for k in 12:
			var a := base_a + _rng.randf_range(-1.0, 1.0)
			var p := at + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(70.0, 100.0)
			if not world.terrain.inside(p.x, p.z, 40.0) or world.terrain.is_water(p.x, p.z):
				continue
			p.y = world.terrain.height_at(p.x, p.z)
			var f := Node3D.new()
			f.set_script(load("res://scripts/actors/flock.gd"))
			f.setup(world, "crow", p, _rng.randi_range(3, 5), _rng.randi())
			f.visitor = true
			world.birds.add_child(f)
			best = f
			break
	if best == null:
		return false
	best.start_raid(pl)
	return true


## 떼가 밭에 내려앉았다: 가까운 사람에게 알린다
func crows_landed(pl: Node) -> void:
	if world.player != null and world.player.global_position.distance_to(pl.global_position) < 80.0:
		world.state.note("까마귀 떼가 밭에 내려앉았어요! 다가가면 날아가요")


## 내려앉은 떼가 다 쪼았다(방장이나 혼자일 때)
func bird_peck(pl: Node) -> void:
	if pl == null or not is_instance_valid(pl) or pl.crop == "" or scared(pl.global_position):
		return
	var name: String = Farming.CROPS[pl.crop]["name"]
	var gone: bool = pl.peck()
	var at: Vector3 = pl.global_position
	world.sound.play_at(world, at, "harvest", -10.0, 20.0)
	Fx.burst(world, at + Vector3(0, 0.3, 0), "leaf")
	nibble_note(at, name, gone, "crow")
	if world.net != null:
		world.net.event("nibble", {"at": [at.x, at.y, at.z], "crop": name, "gone": gone, "by": "crow"})


# ── 놓기·올리기 ──────────────────────────────────────

func add_house(at: Vector3, turn_yaw: float, stage: int, door_open: bool) -> Node:
	var c := Cabin.house(world, at, turn_yaw, stage)
	add_child(c)
	if world.playing:
		nudge_out(c)
	if door_open and c.door != null:
		c.door.open = true
		c.door.angle = c.door.OPEN_ANGLE
		c.door.rotation.y = c.door.angle
	world.scatter.clear_area(at, Cabin.HALF + 0.8)
	DesertScenery.clear_area(world, at, Cabin.HALF + 2.0)
	return c


func add_plot(at: Vector3, turn_yaw: float, crop: String, planted: float) -> Node:
	var p := StaticBody3D.new()
	p.set_script(load("res://scripts/world/farm_plot.gd"))
	p.world = world
	p.position = at
	p.rotation.y = turn_yaw
	if Farming.CROPS.has(crop):
		p.crop = crop
		p.planted = planted
	add_child(p)
	world.scatter.clear_area(at, 1.4)
	DesertScenery.clear_area(world, at, 1.4)
	return p


## 집 한 단계 올리기(바라보고 E). 올렸으면 true.
func raise(house: Node) -> bool:
	if house.stage >= Cabin.STAGES:
		return false
	var next: int = house.stage + 1
	var cost := Building.stage_cost(next)
	var lack := Building.missing(world.state, cost)
	if not lack.is_empty():
		world.state.note("%s 올리려면 재료가 모자랍니다 · %s" % [Korean.josa(Cabin.STAGE_NAMES[next], "을"), Items.describe(lack)])
		return false
	if house.has_meta("asking"):
		return false
	Building.spend(world.state, cost)
	world.player.hands.grab()
	var p: Vector3 = house.global_position
	# 2.17: 참가자는 방장에게 묻는다. 동료가 같은 단계를 먼저 올렸으면 재료를 돌려받는다.
	if world.net != null and world.net.is_client():
		house.set_meta("asking", true)
		world.net.request("house_req", {"at": [p.x, p.y, p.z], "stage": next}, func(ok: bool, d: Dictionary) -> void:
			if is_instance_valid(house):
				house.remove_meta("asking")
			if ok:
				_raised(house, next)
			else:
				world.state.grant(cost)
				world.state.note("%s · 재료를 돌려받았어요" % str(d.get("msg", "올리지 못했어요")))
				world.sound.play("fail", -8.0))
		return true
	set_stage(house, next)
	_raised(house, next)
	if world.net != null:
		world.net.event("house", {"at": [p.x, p.y, p.z], "stage": next})
	return true


func _raised(house: Node, next: int) -> void:
	if is_instance_valid(house):
		world.sound.play_at(world, house.global_position, "build", 0.0, 30.0)
		Fx.burst(world, house.global_position + Vector3(0, 1.2, 0), "dust")
	if next >= Cabin.STAGES:
		world.state.stats["built"] = int(world.state.stats.get("built", 0)) + 1
		world.state.note("집을 다 지었어요! 문을 닫으면 비와 모래폭풍, 새와 짐승을 피해요")
		world.tutorial_event("house_done")
	else:
		world.state.note("%s 올렸어요 (%d / %d단계)" % [Korean.josa(Cabin.STAGE_NAMES[next], "을"), next, Cabin.STAGES])


func set_stage(house: Node, stage: int) -> void:
	house.stage = clampi(stage, 1, Cabin.STAGES)
	house.rebuild()
	nudge_out(house)


## 2.17: 내 몸이 새로 올라간 벽·기초에 걸쳤으면 문 앞으로 옮긴다(동료가 지은 집에 갇히지 않게).
func nudge_out(house: Node) -> void:
	var pl: Node3D = world.player
	if pl == null or not is_instance_valid(house) or not house.is_inside_tree():
		return
	var l: Vector3 = house.global_transform.affine_inverse() * pl.global_position
	var edge := maxf(absf(l.x), absf(l.z))
	var inside: bool = house.stage >= 2 and edge < Cabin.INNER - 0.45
	if edge > Cabin.HALF + 0.45 or inside:
		return
	var out: Vector3 = house.global_transform * Vector3(0, 0, -Cabin.HALF - 1.6)
	out.y = world.terrain.height_at(out.x, out.z) + 0.3
	pl.global_position = out
	if "velocity" in pl:
		pl.velocity = Vector3.ZERO


func near(p: Vector3, group: String, within: float = 1.0) -> Node:
	var best: Node = null
	var bd := within
	for n in get_children():
		if n.is_in_group(group):
			var d := _flat(n.global_position, p)
			if d < bd:
				bd = d
				best = n
	return best


# ── 저장 ─────────────────────────────────────────────

func to_save() -> Array:
	var out := []
	for n in get_children():
		if n == ghost:
			continue
		var p: Vector3 = n.global_position
		var d := {"x": snappedf(p.x, 0.01), "y": snappedf(p.y, 0.01), "z": snappedf(p.z, 0.01), "yaw": snappedf(n.rotation.y, 0.001)}
		if n.is_in_group("house"):
			d["kind"] = "house"
			d["stage"] = n.stage
			d["door"] = n.door != null and n.door.open
			# 2.17 집 안 살림
			d["bed"] = n.bed
			if n.hearth:
				d["hearth"] = snappedf(n.hearth_fire.state.fuel, 0.1) if is_instance_valid(n.hearth_fire) else 0.0
		elif n.is_in_group("chest"):
			d["kind"] = "chest"
			d["items"] = n.items.duplicate()
		else:
			d["kind"] = "plot"
			d["crop"] = n.crop
			d["planted"] = n.planted
			d["fenced"] = n.fenced
			if n.scarecrow:
				d["scarecrow"] = true
		out.append(d)
	return out


func apply_saved(list: Variant) -> void:
	for n in get_children():
		if n != ghost:
			n.free()
	for f in world.fires.get_children():
		if f.hearth:
			f.free()
	world.scatter.cleared.clear()
	if not list is Array:
		return
	var houses_n := 0
	var plots_n := 0
	var chests_n := 0
	for d in list:
		if not d is Dictionary:
			continue
		var at := Vector3(float(d.get("x", 0)), float(d.get("y", 0)), float(d.get("z", 0)))
		at.x = clampf(at.x, -TerrainField.HALF + 20.0, TerrainField.HALF - 20.0)
		at.z = clampf(at.z, -TerrainField.HALF + 20.0, TerrainField.HALF - 20.0)
		at.y = world.terrain.height_at(at.x, at.z)
		var turn_yaw := float(d.get("yaw", 0))
		match str(d.get("kind", "")):
			"house":
				if houses_n < Building.MAX_HOUSES:
					var h := add_house(at, turn_yaw, clampi(int(d.get("stage", 1)), 1, Cabin.STAGES), bool(d.get("door", false)))
					houses_n += 1
					if h.stage >= Cabin.STAGES:
						if bool(d.get("bed", false)):
							furnish("bed", h)
						if d.has("hearth"):
							furnish("hearth", h, clampf(float(d.get("hearth", 0.0)), 0.0, CampfireState.FUEL_MAX))
			"plot":
				if plots_n < Building.MAX_PLOTS:
					var pl := add_plot(at, turn_yaw, str(d.get("crop", "")), float(d.get("planted", 0.0)))
					plots_n += 1
					if bool(d.get("fenced", false)):
						furnish("fence", pl)
					if bool(d.get("scarecrow", false)):
						furnish("scarecrow", pl)
			"chest":
				if chests_n < Building.MAX_CHESTS:
					# 집 안 상자는 바닥 높이를 저장된 값으로(땅보다 높다)
					var cy := clampf(float(d.get("y", at.y)), at.y - 0.5, at.y + 2.0)
					add_chest(Vector3(at.x, cy, at.z), turn_yaw, d.get("items", {}))
					chests_n += 1


# ── 터 모양 ──────────────────────────────────────────

func _ghost_mesh(kind: String) -> Mesh:
	var st := Shapes.begin()
	var c := Color.WHITE
	if kind == "house":
		var h := Cabin.HALF
		Shapes.box(st, Vector3(h * 2.0, 0.08, h * 2.0), Shapes.xf(Vector3(0, 0.04, 0)), c)
		for s in [-1.0, 1.0]:
			Shapes.box(st, Vector3(0.15, 1.2, h * 2.0), Shapes.xf(Vector3(s * (h - 0.08), 0.6, 0)), c)
		Shapes.box(st, Vector3(h * 2.0, 1.2, 0.15), Shapes.xf(Vector3(0, 0.6, h - 0.08)), c)
		# 문 자리 표시(앞)
		for s in [-1.0, 1.0]:
			Shapes.box(st, Vector3(h - Cabin.DOOR_W * 0.5, 1.2, 0.15), Shapes.xf(Vector3(s * (Cabin.DOOR_W * 0.5 + (h - Cabin.DOOR_W * 0.5) * 0.5), 0.6, -h + 0.08)), c)
		Shapes.box(st, Vector3(0.3, 0.05, 1.0), Shapes.xf(Vector3(0, 0.1, -h - 0.6)), c)
	else:
		match kind:
			"hearth":
				Shapes.box(st, Vector3(1.4, 1.1, 0.9), Shapes.xf(Vector3(0, 0.55, 0.12)), c)
			"bed":
				Shapes.box(st, Vector3(0.95, 0.45, 2.0), Shapes.xf(Vector3(0, 0.22, 0)), c)
			"chest":
				Shapes.box(st, Vector3(0.92, 0.6, 0.58), Shapes.xf(Vector3(0, 0.3, 0)), c)
			"fence":
				var h := 1.2
				for s2 in [-1.0, 1.0]:
					Shapes.box(st, Vector3(h * 2.0, 0.7, 0.06), Shapes.xf(Vector3(0, 0.35, s2 * h)), c)
					Shapes.box(st, Vector3(0.06, 0.7, h * 2.0), Shapes.xf(Vector3(s2 * h, 0.35, 0)), c)
			"scarecrow":
				var sp: Vector3 = load("res://scripts/world/farm_plot.gd").SCARECROW_SPOT
				Shapes.box(st, Vector3(0.08, 1.75, 0.08), Shapes.xf(sp + Vector3(0, 0.88, 0)), c)
				Shapes.box(st, Vector3(1.24, 0.08, 0.08), Shapes.xf(sp + Vector3(0, 1.29, 0)), c)
				Shapes.box(st, Vector3(1.8, 0.04, 1.8), Shapes.xf(Vector3(0, 0.03, 0)), c)
			_:
				Shapes.box(st, Vector3(1.8, 0.12, 1.8), Shapes.xf(Vector3(0, 0.06, 0)), c)
	return Shapes.finish(st)
