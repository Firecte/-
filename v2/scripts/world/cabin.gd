class_name Cabin
extends StaticBody3D
## 2.16: 문을 열고 들어가는 오두막.
## 사막 모래폭풍 대피소(style "desert", 흙벽과 청록 띠, 지붕 위 깃발)와 플레이어가 지은 집(style "wood",
## 통나무 벽과 풀 지붕)이 함께 쓴다. 벽·지붕·문에 충돌이 있어 문을 열어야 드나들 수 있다.
## 안(INNER)에 있으면 비와 모래폭풍을 피하고, 새와 짐승이 덤비지 않는다. 문을 닫으면 모래가 들어오지 않는다.
## 지은 집은 단계마다 모습이 늘어난다: 1 돌 기초, 2 통나무 벽, 3 지붕, 4 문(완성). 지붕부터 비바람을 막는다.
## 문은 -Z 쪽 벽 가운데에 있고 안쪽으로 열린다.

const HALF := 2.8
const WALL := 0.24
## 안쪽 절반 너비(벽 안쪽 면에서 조금 떨어진 곳까지)
const INNER := HALF - WALL - 0.05
const HEIGHT := 2.6
const DOOR_W := 1.3
const DOOR_H := 2.15
const PEAK := 1.35
const EAVE := 0.4
const STAGES := 4
const STAGE_NAMES := ["", "돌 기초", "통나무 벽", "지붕", "문"]

var world: Node
var style := "wood"
var stage := STAGES
## 바닥 높이와 벽 밑동(이 노드 기준). 지형을 보고 정한다.
var floor_y := 0.12
var base_y := -0.3
var ground_front := 0.0
var door: StaticBody3D
var _parts: Array[Node] = []


## 사막 대피소 하나
static func desert(world_node: Node, at: Vector3, yaw: float) -> Cabin:
	var c := Cabin.new()
	c.world = world_node
	c.style = "desert"
	c.stage = STAGES
	c.name = "DesertHut"
	c.position = at
	c.rotation.y = yaw
	return c


## 플레이어가 짓는 집
static func house(world_node: Node, at: Vector3, yaw: float, built_stage: int) -> Cabin:
	var c := Cabin.new()
	c.world = world_node
	c.style = "wood"
	c.stage = clampi(built_stage, 1, STAGES)
	c.name = "House"
	c.position = at
	c.rotation.y = yaw
	return c


## 문이 사막 가운데(사람이 오는 쪽)를 보게 하는 각도. 오두막끼리 줄이 맞도록 90도 단위로.
static func face_yaw(from: Vector3, toward: Vector2) -> float:
	var d := Vector2(toward.x - from.x, toward.y - from.z)
	if d.length() < 0.01:
		return 0.0
	var yaw := atan2(-d.x, -d.y)
	return roundf(yaw / (PI * 0.5)) * PI * 0.5


func _ready() -> void:
	add_to_group("cabin")
	if style == "wood":
		add_to_group("house")
	_fit_ground()
	rebuild()


## 바닥을 둘레 땅 가운데 가장 높은 곳보다 조금 위에, 벽 밑동을 가장 낮은 곳보다 아래에 둔다.
func _fit_ground() -> void:
	var terrain: TerrainField = world.terrain
	var lo := INF
	var hi := -INF
	for x in [-HALF, 0.0, HALF]:
		for z in [-HALF, 0.0, HALF]:
			var p := global_transform * Vector3(x, 0, z) if is_inside_tree() else position + Vector3(x, 0, z).rotated(Vector3.UP, rotation.y)
			var h := terrain.height_at(p.x, p.z) - position.y
			lo = minf(lo, h)
			hi = maxf(hi, h)
	floor_y = hi + 0.12
	base_y = lo - 0.3
	var fp := position + Vector3(0, 0, -HALF - 1.1).rotated(Vector3.UP, rotation.y)
	ground_front = terrain.height_at(fp.x, fp.z) - position.y


func describe() -> String:
	if style == "desert":
		return "모래폭풍 대피 오두막"
	if stage >= STAGES:
		return "내 집"
	return "짓고 있는 집  %d / %d단계" % [stage, STAGES]


func actions() -> Array[String]:
	if style == "desert" or stage >= STAGES:
		return ["문을 열고 들어가면 비와 모래폭풍을 피해요"]
	var lines: Array[String] = []
	var need: Dictionary = Building.stage_cost(stage + 1)
	lines.append(Controls.hint("use", "%s 올리기 (%s)" % [STAGE_NAMES[stage + 1], Items.describe(need)]))
	return lines


## 이 점이 지붕 아래 안쪽인가(지붕을 올린 뒤부터)
func contains(p: Vector3) -> bool:
	if stage < 3 or not is_inside_tree():
		return false
	var l := global_transform.affine_inverse() * p
	return absf(l.x) < INNER and absf(l.z) < INNER and l.y > base_y - 0.6 and l.y < floor_y + HEIGHT + 0.4


func door_closed() -> bool:
	return door != null and not door.open


## 단계에 맞춰 모양과 충돌을 다시 만든다.
func rebuild() -> void:
	for n in _parts:
		if is_instance_valid(n):
			n.queue_free()
	_parts.clear()
	door = null
	var st := Shapes.begin()
	if style == "desert":
		_desert_body(st)
	else:
		_wood_body(st)
	var mesh := MeshInstance3D.new()
	mesh.mesh = Shapes.finish(st)
	mesh.material_override = Shapes.material(0.92)
	mesh.visibility_range_end = 420.0
	_add(mesh)
	if stage >= STAGES:
		_add_door()


func _add(n: Node) -> void:
	add_child(n)
	_parts.append(n)


func _solid(pos: Vector3, size: Vector3, rot := Vector3.ZERO) -> void:
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	col.shape = box
	col.position = pos
	col.rotation = rot
	_add(col)


# ── 공통 뼈대 ────────────────────────────────────────

func _floor(st: SurfaceTool, top: Color, side: Color) -> void:
	var h := floor_y - base_y
	Shapes.box(st, Vector3(HALF * 2.0, h, HALF * 2.0), Shapes.xf(Vector3(0, base_y + h * 0.5, 0)), side)
	Shapes.box(st, Vector3(HALF * 2.0 - 0.1, 0.03, HALF * 2.0 - 0.1), Shapes.xf(Vector3(0, floor_y + 0.005, 0)), top)
	_solid(Vector3(0, base_y + h * 0.5, 0), Vector3(HALF * 2.0, h, HALF * 2.0))
	# 문 앞 디딤판: 바닥이 땅보다 높으면 비탈을 놓는다
	var rise := floor_y - ground_front
	if rise > 0.14:
		var run := maxf(1.0, rise * 2.4)
		var ang := atan2(rise, run)
		var length := sqrt(run * run + rise * rise)
		var c := Vector3(0, ground_front + rise * 0.5 - 0.05, -HALF - run * 0.5)
		Shapes.box(st, Vector3(DOOR_W + 0.5, 0.12, length), Shapes.xf(c, Vector3(-ang, 0, 0)), side.darkened(0.1))
		_solid(c, Vector3(DOOR_W + 0.5, 0.12, length), Vector3(-ang, 0, 0))


## 네 벽의 충돌(앞벽은 문 자리를 비운다)
func _wall_solids() -> void:
	var h := floor_y + HEIGHT - base_y
	var cy := base_y + h * 0.5
	_solid(Vector3(0, cy, HALF - WALL * 0.5), Vector3(HALF * 2.0, h, WALL))
	_solid(Vector3(HALF - WALL * 0.5, cy, 0), Vector3(WALL, h, HALF * 2.0))
	_solid(Vector3(-HALF + WALL * 0.5, cy, 0), Vector3(WALL, h, HALF * 2.0))
	var side_w := HALF - DOOR_W * 0.5
	for s in [-1.0, 1.0]:
		_solid(Vector3(s * (DOOR_W * 0.5 + side_w * 0.5), cy, -HALF + WALL * 0.5), Vector3(side_w, h, WALL))
	var top := floor_y + HEIGHT
	var lintel := top - (floor_y + DOOR_H)
	_solid(Vector3(0, floor_y + DOOR_H + lintel * 0.5, -HALF + WALL * 0.5), Vector3(DOOR_W, lintel, WALL))
	# 문이 열려 있어도 바닥 아래로 새지 않게 문턱 아래를 막는다
	if floor_y - base_y > 0.05:
		_solid(Vector3(0, base_y + (floor_y - base_y) * 0.5, -HALF + WALL * 0.5), Vector3(DOOR_W, floor_y - base_y, WALL))


## 박공 지붕(용마루는 앞뒤로). 두 비탈과 앞뒤 삼각 벽.
func _roof(st: SurfaceTool, cover: Color, edge: Color, gable: Color) -> void:
	var top := floor_y + HEIGHT
	var span := HALF + EAVE
	var ang := atan2(PEAK, HALF)
	var slope := span / cos(ang)
	var length := HALF * 2.0 + EAVE * 2.0
	for s in [-1.0, 1.0]:
		var c := Vector3(s * span * 0.5, top + PEAK - span * 0.5 * tan(ang) + 0.06, 0)
		var rot := Vector3(0, 0, -s * ang)
		Shapes.box(st, Vector3(slope, 0.14, length), Shapes.xf(c, rot), cover)
		Shapes.box(st, Vector3(0.1, 0.18, length + 0.02), Shapes.xf(c + Vector3(s * (slope * 0.5 - 0.05) * cos(ang), -(slope * 0.5 - 0.05) * sin(ang), 0), rot), edge)
		_solid(c, Vector3(slope, 0.14, length), rot)
	Shapes.box(st, Vector3(0.2, 0.2, length + 0.06), Shapes.xf(Vector3(0, top + PEAK + 0.06, 0)), edge)
	for z in [-HALF + WALL * 0.5, HALF - WALL * 0.5]:
		var zz: float = z
		var a := Vector3(-HALF, top, zz)
		var b := Vector3(HALF, top, zz)
		var c2 := Vector3(0, top + PEAK, zz)
		for off in [-WALL * 0.5, WALL * 0.5]:
			var o := Vector3(0, 0, off)
			Shapes.quad(st, a + o, b + o, c2 + o, c2 + o, gable)
			Shapes.quad(st, b + o, a + o, c2 + o, c2 + o, gable)


func _add_door() -> void:
	var d := StaticBody3D.new()
	d.set_script(load("res://scripts/world/hut_door.gd"))
	d.cabin = self
	d.position = Vector3(-DOOR_W * 0.5 + 0.03, floor_y, -HALF + WALL * 0.5)
	_add(d)
	door = d


# ── 사막 오두막 ──────────────────────────────────────

func _desert_body(st: SurfaceTool) -> void:
	var clay := Color("d8b48a")
	var clay_dark := Color("b88f63")
	var trim := Color("137582")
	var timber := Color("593827")
	var canvas := Color("ffdf9f")
	_floor(st, Color("c9a77c"), clay_dark)
	var top := floor_y + HEIGHT
	var h := top - base_y
	# 흙벽
	Shapes.box(st, Vector3(HALF * 2.0, h, WALL), Shapes.xf(Vector3(0, base_y + h * 0.5, HALF - WALL * 0.5)), clay)
	for s in [-1.0, 1.0]:
		Shapes.box(st, Vector3(WALL, h, HALF * 2.0), Shapes.xf(Vector3(s * (HALF - WALL * 0.5), base_y + h * 0.5, 0)), clay)
	_front_wall(st, clay, h)
	_wall_solids()
	# 청록 띠와 모서리 기둥
	for s in [-1.0, 1.0]:
		for t in [-1.0, 1.0]:
			Shapes.box(st, Vector3(0.3, h + 0.05, 0.3), Shapes.xf(Vector3(s * (HALF - 0.1), base_y + h * 0.5, t * (HALF - 0.1))), timber)
	_bands(st, trim, top - 0.35)
	_bands(st, trim, floor_y + 0.25)
	# 문틀과 작은 창
	_door_frame(st, trim)
	for s in [-1.0, 1.0]:
		_window(st, Vector3(s * (HALF + 0.005), floor_y + 1.45, 0.0), Vector3(0, PI * 0.5, 0), trim, Color("2a2420"))
	_roof(st, canvas, trim, clay)
	# 멀리서도 보이는 청록 깃발(예전 천막과 같은 표시)
	var pole_base := Vector3(-HALF + 0.3, top - 0.2, HALF - 0.3)
	Shapes.stick(st, pole_base, pole_base + Vector3(0, 3.6, 0), 0.07, 0.05, timber)
	Shapes.box(st, Vector3(2.2, 1.1, 0.05), Shapes.xf(pole_base + Vector3(1.1, 3.0, 0)), trim)
	Shapes.box(st, Vector3(0.25, 1.1, 0.06), Shapes.xf(pole_base + Vector3(0.38, 3.0, 0)), canvas)


# ── 지은 집 ──────────────────────────────────────────

func _wood_body(st: SurfaceTool) -> void:
	var stone := Color(0.55, 0.54, 0.51)
	var bark := Color(0.47, 0.32, 0.2)
	var plank := Color(0.62, 0.45, 0.3)
	var thatch := Color(0.78, 0.66, 0.38)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([position.x, position.z])
	# 1단계: 돌 기초와 바닥
	_floor(st, plank, stone.darkened(0.15))
	for k in 28:
		var u := k / 28.0 * 4.0
		var side := int(u)
		var f := u - side
		var p := Vector3.ZERO
		match side:
			0:
				p = Vector3(-HALF + f * HALF * 2.0, 0, -HALF)
			1:
				p = Vector3(HALF, 0, -HALF + f * HALF * 2.0)
			2:
				p = Vector3(HALF - f * HALF * 2.0, 0, HALF)
			_:
				p = Vector3(-HALF, 0, HALF - f * HALF * 2.0)
		p.y = floor_y - 0.08
		Shapes.rock(st, rng.randf_range(0.26, 0.36), Shapes.xf(p, Vector3(0, rng.randf() * TAU, 0), Vector3(1.0, 0.7, 1.0)), stone.lerp(Color(0.48, 0.46, 0.44), rng.randf()), rng.randf() * 10.0)
	if stage < 2:
		return
	# 2단계: 통나무를 눕혀 쌓은 벽(모서리에서 엇갈린다)
	var top := floor_y + HEIGHT
	var r := 0.13
	var y := floor_y + r
	var row := 0
	while y < top:
		var col := bark.lerp(bark.darkened(0.15), float(row % 2))
		var ext := 0.12 if row % 2 == 0 else 0.0
		Shapes.cyl(st, r, r, HALF * 2.0 + ext * 2.0, Shapes.xf(Vector3(0, y, HALF - WALL * 0.5), Vector3(0, 0, PI * 0.5)), col, 7)
		for s in [-1.0, 1.0]:
			Shapes.cyl(st, r, r, HALF * 2.0 + (0.12 - ext) * 2.0, Shapes.xf(Vector3(s * (HALF - WALL * 0.5), y + r * 0.3, 0), Vector3(PI * 0.5, 0, 0)), col.darkened(0.05), 7)
		# 앞벽: 문 높이 아래는 문 자리를 비운다
		if y < floor_y + DOOR_H:
			var seg := HALF - DOOR_W * 0.5
			for s in [-1.0, 1.0]:
				Shapes.cyl(st, r, r, seg + ext, Shapes.xf(Vector3(s * (DOOR_W * 0.5 + (seg + ext) * 0.5), y, -HALF + WALL * 0.5), Vector3(0, 0, PI * 0.5)), col, 7)
		else:
			Shapes.cyl(st, r, r, HALF * 2.0 + ext * 2.0, Shapes.xf(Vector3(0, y, -HALF + WALL * 0.5), Vector3(0, 0, PI * 0.5)), col, 7)
		y += r * 1.9
		row += 1
	# 벽 안쪽 판자(틈이 보이지 않게)
	var h := top - floor_y
	Shapes.box(st, Vector3(HALF * 2.0 - WALL * 2.0, h, 0.04), Shapes.xf(Vector3(0, floor_y + h * 0.5, HALF - WALL - 0.02)), plank.darkened(0.1))
	for s in [-1.0, 1.0]:
		Shapes.box(st, Vector3(0.04, h, HALF * 2.0 - WALL * 2.0), Shapes.xf(Vector3(s * (HALF - WALL - 0.02), floor_y + h * 0.5, 0)), plank.darkened(0.1))
	_door_frame(st, bark.darkened(0.25))
	for s in [-1.0, 1.0]:
		_window(st, Vector3(s * (HALF + 0.01), floor_y + 1.45, 0.4), Vector3(0, PI * 0.5, 0), bark.darkened(0.3), Color(0.98, 0.78, 0.42))
	_wall_solids()
	if stage < 3:
		return
	# 3단계: 풀을 엮어 덮은 지붕
	_roof(st, thatch, thatch.darkened(0.3), bark)
	# 굴뚝 대신 연기 구멍 덮개
	Shapes.box(st, Vector3(0.5, 0.25, 0.5), Shapes.xf(Vector3(0, top + PEAK + 0.2, HALF * 0.4)), stone)


func _front_wall(st: SurfaceTool, col: Color, h: float) -> void:
	var side_w := HALF - DOOR_W * 0.5
	for s in [-1.0, 1.0]:
		Shapes.box(st, Vector3(side_w, h, WALL), Shapes.xf(Vector3(s * (DOOR_W * 0.5 + side_w * 0.5), base_y + h * 0.5, -HALF + WALL * 0.5)), col)
	var top := floor_y + HEIGHT
	var lintel := top - (floor_y + DOOR_H)
	Shapes.box(st, Vector3(DOOR_W, lintel, WALL), Shapes.xf(Vector3(0, floor_y + DOOR_H + lintel * 0.5, -HALF + WALL * 0.5)), col)
	if floor_y - base_y > 0.05:
		Shapes.box(st, Vector3(DOOR_W, floor_y - base_y, WALL), Shapes.xf(Vector3(0, base_y + (floor_y - base_y) * 0.5, -HALF + WALL * 0.5)), col.darkened(0.1))


func _bands(st: SurfaceTool, col: Color, y: float) -> void:
	Shapes.box(st, Vector3(HALF * 2.0 + 0.04, 0.16, 0.04), Shapes.xf(Vector3(0, y, HALF + 0.005)), col)
	for s in [-1.0, 1.0]:
		Shapes.box(st, Vector3(0.04, 0.16, HALF * 2.0 + 0.04), Shapes.xf(Vector3(s * (HALF + 0.005), y, 0)), col)
		var seg := HALF - DOOR_W * 0.5 - 0.1
		Shapes.box(st, Vector3(seg, 0.16, 0.04), Shapes.xf(Vector3(s * (HALF - seg * 0.5 + 0.02), y, -HALF - 0.005)), col)


func _door_frame(st: SurfaceTool, col: Color) -> void:
	var z := -HALF - 0.02
	for s in [-1.0, 1.0]:
		Shapes.box(st, Vector3(0.12, DOOR_H + 0.1, 0.06), Shapes.xf(Vector3(s * (DOOR_W * 0.5 + 0.04), floor_y + DOOR_H * 0.5, z)), col)
	Shapes.box(st, Vector3(DOOR_W + 0.3, 0.14, 0.07), Shapes.xf(Vector3(0, floor_y + DOOR_H + 0.07, z)), col)


func _window(st: SurfaceTool, at: Vector3, rot: Vector3, frame: Color, glass: Color) -> void:
	Shapes.box(st, Vector3(0.7, 0.6, 0.03), Shapes.xf(at, rot), glass)
	var basis := Basis.from_euler(rot)
	for o in [Vector3(0, 0.33, 0), Vector3(0, -0.33, 0)]:
		Shapes.box(st, Vector3(0.84, 0.08, 0.05), Shapes.xf(at + basis * o, rot), frame)
	for o in [Vector3(0.38, 0, 0), Vector3(-0.38, 0, 0), Vector3(0, 0, 0)]:
		Shapes.box(st, Vector3(0.07, 0.66, 0.05), Shapes.xf(at + basis * o, rot), frame)
