extends Node3D
## 2.16 짓기: 집과 밭을 놓고(자리 고르기), 집을 단계마다 올리고, 저장·LAN으로 나눈다.
## 짓기 창에서 고르면 몸 앞에 반투명한 터가 보인다. 초록이면 {attack}로 놓고, 빨강이면 까닭을 보여 준다.
## {tool_next}/{tool_prev}로 돌리고 {aim}나 Esc로 그만둔다.
## 놓은 집·밭은 이 노드(world.builds)의 자식이다.

var world: Node
var placing := ""
var yaw := 0.0
var spot := Vector3.ZERO
var why := ""
var ghost: MeshInstance3D
var ghost_mat: StandardMaterial3D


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


# ── 자리 고르기 ──────────────────────────────────────

func begin(kind: String) -> String:
	var msg := Building.why_not_kind(world.state, kind, houses().size(), plots().size())
	if msg != "":
		return msg
	placing = kind
	yaw = world.player.rotation.y
	if kind == "house":
		yaw = roundf(yaw / (PI * 0.5)) * PI * 0.5
	ghost.mesh = _ghost_mesh(kind)
	ghost.visible = true
	_update(0.0)
	world.state.note(Controls.fmt("{attack} 짓기 · {tool_next} 돌리기 · {aim} 그만두기"))
	return ""


func cancel() -> void:
	placing = ""
	ghost.visible = false


func turn(dir: int) -> void:
	yaw += dir * PI * (0.5 if placing == "house" else 0.25)
	world.sound.play("ui", -10.0)
	_update(0.0)


func _process(delta: float) -> void:
	if placing != "":
		_update(delta)


func _update(_delta: float) -> void:
	var p: Node = world.player
	if p == null or not world.playing or world.state.dead or p.vehicle != null:
		cancel()
		return
	var info: Dictionary = Building.KINDS[placing]
	var fwd: Vector3 = -p.global_transform.basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	var at: Vector3 = p.global_position + fwd * float(info["ahead"])
	at.y = world.terrain.height_at(at.x, at.z)
	spot = at
	why = site_problem(placing, at, yaw)
	var lack := Building.missing(world.state, Building.place_cost(placing))
	if why == "" and not lack.is_empty():
		why = "재료가 모자랍니다 · " + Items.describe(lack)
	ghost.global_position = at + Vector3(0, 0.05, 0)
	ghost.rotation = Vector3(0, yaw, 0)
	ghost_mat.albedo_color = Color(0.35, 1.0, 0.55, 0.35) if why == "" else Color(1.0, 0.35, 0.3, 0.35)


## 자리의 문제(빈 글이면 괜찮다). 둘레 땅 높이, 물, 사막, 가까운 다른 것과 나무를 본다.
func site_problem(kind: String, at: Vector3, turn_yaw: float) -> String:
	var terrain: TerrainField = world.terrain
	var r: float = Building.KINDS[kind]["radius"]
	var half: float = Cabin.HALF if kind == "house" else 0.9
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
	return Building.why_not_site(kind, heights, water, terrain.desert_at(at.x, at.z), blocked(at, r))


## 다른 집·밭·오두막·모닥불·작업대·제단·탈것·봉화대·나무와 겹치면 그 까닭
func blocked(at: Vector3, r: float) -> String:
	for n in get_children():
		if n == ghost:
			continue
		var other: float = Building.KINDS["house" if n.is_in_group("house") else "plot"]["radius"]
		if _flat(n.global_position, at) < r + other - 0.4:
			return "다른 집이나 밭과 너무 가까워요"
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


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## 좌클릭: 지금 자리에 놓는다. 놓았으면 true.
func confirm() -> bool:
	if placing == "":
		return false
	_update(0.0)
	if why != "":
		world.state.note(why)
		world.sound.play("fail", -8.0)
		return false
	var kind := placing
	Building.spend(world.state, Building.place_cost(kind))
	cancel()
	if kind == "house":
		add_house(spot, yaw, 1, false)
		world.sound.play_at(world, spot, "build", 0.0, 30.0)
		world.state.note("집터를 놓았어요 · 바라보고 {use}로 벽과 지붕을 올려요")
	else:
		add_plot(spot, yaw, "", 0.0)
		world.sound.play_at(world, spot, "till", 0.0, 25.0)
		world.state.note("밭을 일궜어요 · 바라보고 {use}로 씨앗을 심어요")
	Fx.burst(world, spot + Vector3(0, 0.3, 0), "dust")
	world.player.hands.grab()
	world.tutorial_event("build_" + kind)
	if world.net != null:
		world.net.event("build", {"kind": kind, "at": [spot.x, spot.y, spot.z], "yaw": yaw})
	return true


# ── 놓기·올리기 ──────────────────────────────────────

func add_house(at: Vector3, turn_yaw: float, stage: int, door_open: bool) -> Node:
	var c := Cabin.house(world, at, turn_yaw, stage)
	add_child(c)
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
	Building.spend(world.state, cost)
	set_stage(house, next)
	world.player.hands.grab()
	world.sound.play_at(world, house.global_position, "build", 0.0, 30.0)
	Fx.burst(world, house.global_position + Vector3(0, 1.2, 0), "dust")
	if next >= Cabin.STAGES:
		world.state.stats["built"] = int(world.state.stats.get("built", 0)) + 1
		world.state.note("집을 다 지었어요! 문을 닫으면 비와 모래폭풍, 새와 짐승을 피해요")
		world.tutorial_event("house_done")
	else:
		world.state.note("%s 올렸어요 (%d / %d단계)" % [Korean.josa(Cabin.STAGE_NAMES[next], "을"), next, Cabin.STAGES])
	if world.net != null:
		var p: Vector3 = house.global_position
		world.net.event("house", {"at": [p.x, p.y, p.z], "stage": next})
	return true


func set_stage(house: Node, stage: int) -> void:
	house.stage = clampi(stage, 1, Cabin.STAGES)
	house.rebuild()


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
		else:
			d["kind"] = "plot"
			d["crop"] = n.crop
			d["planted"] = n.planted
		out.append(d)
	return out


func apply_saved(list: Variant) -> void:
	for n in get_children():
		if n != ghost:
			n.free()
	world.scatter.cleared.clear()
	if not list is Array:
		return
	var houses_n := 0
	var plots_n := 0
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
					add_house(at, turn_yaw, clampi(int(d.get("stage", 1)), 1, Cabin.STAGES), bool(d.get("door", false)))
					houses_n += 1
			"plot":
				if plots_n < Building.MAX_PLOTS:
					add_plot(at, turn_yaw, str(d.get("crop", "")), float(d.get("planted", 0.0)))
					plots_n += 1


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
		Shapes.box(st, Vector3(1.8, 0.12, 1.8), Shapes.xf(Vector3(0, 0.06, 0)), c)
	return Shapes.finish(st)
