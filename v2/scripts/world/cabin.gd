class_name Cabin
extends StaticBody3D
## 2.16: 문을 열고 들어가는 오두막.
## 사막 모래폭풍 대피소(style "desert", 둥근 흙벽과 원뿔 지붕)와 플레이어가 지은 집(style "wood",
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
## 2.17 집 안 살림: 화덕(world.fires 안의 모닥불, 이 집이 들고 있다)과 침대
var hearth := false
var hearth_fire: Node
var bed := false
var bed_body: StaticBody3D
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
	if style == "desert":
		return ["문을 열고 들어가면 비와 모래폭풍을 피해요"]
	if stage >= STAGES:
		var lines: Array[String] = ["문을 열고 들어가면 비와 모래폭풍을 피해요"]
		var can: Array[String] = []
		if not hearth:
			can.append("화덕")
		if not bed:
			can.append("침대")
		if not can.is_empty():
			lines.append(Controls.fmt("짓기 창({build})에서 %s 놓을 수 있어요" % Korean.josa("·".join(can), "을")))
		return lines
	var lines: Array[String] = []
	var need: Dictionary = Building.stage_cost(stage + 1)
	lines.append(Controls.hint("use", "%s 올리기 (%s)" % [STAGE_NAMES[stage + 1], Items.describe(need)]))
	return lines


## 이 점이 지붕 아래 안쪽인가(지붕을 올린 뒤부터)
func contains(p: Vector3) -> bool:
	if stage < 3 or not is_inside_tree():
		return false
	var l := global_transform.affine_inverse() * p
	var within := Vector2(l.x, l.z).length() < INNER if style == "desert" else absf(l.x) < INNER and absf(l.z) < INNER
	var ceiling := floor_y + HEIGHT + (0.0 if style == "desert" else 0.4)
	return within and l.y > base_y - 0.6 and l.y < ceiling


## 2.19: 벽(2단계)을 세운 뒤에는 p가 벽 바깥 margin만큼 떨어지도록 밀어낸 위치(높이는 그대로). 밖이면 p 그대로.
func push_out(p: Vector3, margin: float) -> Vector3:
	if stage < 2 or not is_inside_tree():
		return p
	var l := global_transform.affine_inverse() * p
	var r := HALF + margin
	if style == "desert":
		var flat := Vector2(l.x, l.z)
		if flat.length() >= r:
			return p
		var dir := flat.normalized() if flat.length() > 0.01 else Vector2(0, -1)
		l.x = dir.x * r
		l.z = dir.y * r
	else:
		if absf(l.x) >= r or absf(l.z) >= r:
			return p
		if absf(l.x) > absf(l.z):
			l.x = r if l.x >= 0.0 else -r
		else:
			l.z = r if l.z >= 0.0 else -r
	var out := global_transform * l
	out.y = p.y
	return out


## 2.19: p를 벽 안쪽(margin만큼 떨어져)으로 끌어들인다. 집 안에서 떨군 물건이 벽을 뚫고 나가지 않게.
func keep_inside(p: Vector3, margin: float) -> Vector3:
	if not is_inside_tree():
		return p
	var l := global_transform.affine_inverse() * p
	var lim := maxf(0.2, INNER - margin)
	if style == "desert":
		var flat := Vector2(l.x, l.z)
		if flat.length() <= lim:
			return p
		flat = flat.normalized() * lim
		l.x = flat.x
		l.z = flat.y
	else:
		if absf(l.x) <= lim and absf(l.z) <= lim:
			return p
		l.x = clampf(l.x, -lim, lim)
		l.z = clampf(l.z, -lim, lim)
	return global_transform * l


func door_closed() -> bool:
	return door != null and not door.open


## 단계에 맞춰 모양과 충돌을 다시 만든다.
func rebuild() -> void:
	# 2.18: 다시 만들어도 문은 열린 그대로 둔다(침대를 놓거나 저장을 불러올 때 문이 닫히던 것)
	var was_open: bool = door != null and is_instance_valid(door) and door.open
	var was_angle: float = door.angle if was_open else 0.0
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
	if style == "desert":
		var adobe := ShaderMaterial.new()
		adobe.shader = preload("res://shaders/adobe.gdshader")
		mesh.material_override = adobe
	mesh.visibility_range_end = 420.0
	_add(mesh)
	if stage >= STAGES:
		_add_door()
		if was_open:
			door.open = true
			door.angle = was_angle
			door.rotation.y = was_angle
	bed_body = null
	if style == "wood" and stage >= STAGES and bed:
		_add_bed()


## 집 기준 점(바닥 높이)을 월드 자리로
func slot(local: Vector3) -> Vector3:
	var l := Vector3(local.x, floor_y, local.z)
	return global_transform * l if is_inside_tree() else position + l.rotated(Vector3.UP, rotation.y)


## 2.17 침대: 통나무 틀, 풀 요, 가죽 이불, 베개. 누워 보면 다시 시작할 곳이 된다.
func _add_bed() -> void:
	var b := StaticBody3D.new()
	b.set_script(load("res://scripts/world/bed.gd"))
	b.house = self
	b.position = Vector3(Building.BED_SLOT.x, floor_y, Building.BED_SLOT.z)
	var st := Shapes.begin()
	var wood := Color(0.42, 0.28, 0.17)
	var straw := Color(0.82, 0.7, 0.42)
	var hide := Color(0.6, 0.42, 0.28)
	var w := 0.95
	var l := 2.0
	for sx in [-1.0, 1.0]:
		Shapes.cyl(st, 0.07, 0.07, l, Shapes.xf(Vector3(sx * (w * 0.5 - 0.06), 0.16, 0), Vector3(PI * 0.5, 0, 0)), wood, 6)
	for sz in [-1.0, 1.0]:
		Shapes.cyl(st, 0.07, 0.07, w, Shapes.xf(Vector3(0, 0.16, sz * (l * 0.5 - 0.06)), Vector3(0, 0, PI * 0.5)), wood.darkened(0.1), 6)
		for sx in [-1.0, 1.0]:
			Shapes.cyl(st, 0.06, 0.07, 0.32 if sz > 0 else 0.22, Shapes.xf(Vector3(sx * (w * 0.5 - 0.06), 0.14 if sz > 0 else 0.1, sz * (l * 0.5 - 0.06))), wood.darkened(0.2), 6)
	Shapes.box(st, Vector3(w - 0.14, 0.16, l - 0.14), Shapes.xf(Vector3(0, 0.28, 0)), straw)
	Shapes.box(st, Vector3(w - 0.08, 0.06, l * 0.6), Shapes.xf(Vector3(0, 0.38, -l * 0.17)), hide)
	Shapes.ball(st, 0.22, Shapes.xf(Vector3(0, 0.42, l * 0.5 - 0.3), Vector3.ZERO, Vector3(1.5, 0.45, 0.8)), straw.lightened(0.15), 7, 4)
	var m := MeshInstance3D.new()
	m.mesh = Shapes.finish(st)
	m.material_override = Shapes.material(0.95)
	m.visibility_range_end = 140.0
	b.add_child(m)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(w, 0.5, l)
	col.shape = box
	col.position.y = 0.25
	b.add_child(col)
	bed_body = b
	_add(b)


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
	if style == "desert":
		Shapes.cyl(st, HALF, HALF, h, Shapes.xf(Vector3(0, base_y + h * 0.5, 0)), side, 48)
		Shapes.cyl(st, HALF - 0.05, HALF - 0.05, 0.03, Shapes.xf(Vector3(0, floor_y + 0.005, 0)), top, 48)
		var col := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = HALF
		shape.height = h
		col.shape = shape
		col.position.y = base_y + h * 0.5
		_add(col)
	else:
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

## 원형 흙벽. 앞 30도는 문 자리로 비우고, 각 벽 조각의 실제 꼭짓점으로 충돌을 만든다.
func _desert_body(st: SurfaceTool) -> void:
	var clay := Color("d4b58c")
	var chalk := Color("eee0c5")
	var timber := Color("62412c")
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([position.x, position.z])
	var thatched := rng.randf() < 0.5
	_floor(st, Color("c3a37a"), clay.darkened(0.18))
	var top := floor_y + HEIGHT
	var inner := HALF - WALL
	for i in 44:
		var a := PI / 12.0 + i * (TAU - PI / 6.0) / 44.0
		var b := PI / 12.0 + (i + 1) * (TAU - PI / 6.0) / 44.0
		var da := Vector3(sin(a), 0, -cos(a))
		var db := Vector3(sin(b), 0, -cos(b))
		# 충돌 조각을 8mm 정도 겹쳐 정확히 이음새를 지나는 광선·플레이어도 막는다.
		var ca := Vector3(sin(a - 0.003), 0, -cos(a - 0.003))
		var cb := Vector3(sin(b + 0.003), 0, -cos(b + 0.003))
		var points := PackedVector3Array()
		for y in [base_y, top]:
			for v in [ca * HALF, cb * HALF, ca * inner, cb * inner]:
				points.append(v + Vector3.UP * y)
		var shape := ConvexPolygonShape3D.new()
		shape.points = points
		var col := CollisionShape3D.new()
		col.shape = shape
		_add(col)
		# 작은 색 변화로 햇볕에 바랜 회벽과 아래쪽의 흙 얼룩을 표현한다.
		for row in 7:
			var low := lerpf(base_y, top, row / 7.0)
			var high := lerpf(base_y, top, (row + 1) / 7.0)
			var color := clay.lerp(chalk, smoothstep(0.0, 4.0, row) * 0.72).darkened(rng.randf_range(0.0, 0.065))
			Shapes.quad(st, da * HALF + Vector3.UP * low, db * HALF + Vector3.UP * low, db * HALF + Vector3.UP * high, da * HALF + Vector3.UP * high, color)
		Shapes.quad(st, db * inner + Vector3.UP * base_y, da * inner + Vector3.UP * base_y, da * inner + Vector3.UP * top, db * inner + Vector3.UP * top, clay.darkened(0.08))
		Shapes.quad(st, da * inner + Vector3.UP * top, da * HALF + Vector3.UP * top, db * HALF + Vector3.UP * top, db * inner + Vector3.UP * top, chalk)
	# 좁은 목재 문과 흙 문설주. 기존 문 위치를 유지해 저장·동기화 좌표가 바뀌지 않는다.
	for side in [-1.0, 1.0]:
		var c := Vector3(side * (DOOR_W * 0.5 + 0.06), base_y + (top - base_y) * 0.5, -HALF + WALL * 0.5)
		var size := Vector3(0.12, top - base_y, WALL + 0.06)
		Shapes.box(st, size, Shapes.xf(c), chalk)
		_solid(c, size)
	var lintel := Vector3(DOOR_W, HEIGHT - DOOR_H, WALL + 0.06)
	var lc := Vector3(0, floor_y + DOOR_H + lintel.y * 0.5, -HALF + WALL * 0.5)
	Shapes.box(st, lintel, Shapes.xf(lc), chalk)
	_solid(lc, lintel)
	_door_frame(st, timber)
	# 원뿔형 회벽 지붕 / 겹쳐 엮은 풀 지붕 두 가지. 서로 같은 실내와 출입 동작.
	var roof_h := 2.7
	var radius := HALF + (0.36 if thatched else 0.05)
	var cover := Color("b38b4c") if thatched else chalk
	Shapes.cyl(st, 0.055, radius, roof_h, Shapes.xf(Vector3(0, top + roof_h * 0.5, 0)), cover, 48)
	if thatched:
		for tier in 4:
			var y := tier * roof_h / 4.0
			var r := radius * (1.0 - y / roof_h)
			Shapes.cyl(st, maxf(0.04, r - radius / 4.0), r + 0.12, roof_h / 4.0 + 0.06, Shapes.xf(Vector3(0, top + y + roof_h / 8.0, 0)), cover.darkened(tier % 2 * 0.12), 48)
		for k in 120:
			var a := k * TAU / 120.0
			var d := Vector3(sin(a), 0, cos(a))
			Shapes.stick(st, d * (radius + 0.08) + Vector3.UP * top, d * 0.12 + Vector3.UP * (top + roof_h - 0.08), 0.012, 0.006, cover.darkened(rng.randf_range(0.08, 0.28)), 4)
	var roof_points := PackedVector3Array([Vector3(0, top + roof_h, 0)])
	for k in 48:
		roof_points.append(Vector3(sin(k * TAU / 48.0) * radius, top, cos(k * TAU / 48.0) * radius))
	var roof_shape := ConvexPolygonShape3D.new()
	roof_shape.points = roof_points
	var roof_col := CollisionShape3D.new()
	roof_col.shape = roof_shape
	_add(roof_col)
	# 길찾기 표식은 작은 청록 현판으로 남긴다.
	Shapes.box(st, Vector3(0.28, 0.3, 0.04), Shapes.xf(Vector3(0.96, floor_y + 1.65, -2.65)), Color("287e79"))
	# 2.17: 지붕보다 높은 청록 깃발을 되살렸다(둥근 오두막이 된 뒤 폭풍 속 멀리서 찾기 어려웠다).
	var pole_base := Vector3(-(HALF + 0.3) * 0.72, base_y, -(HALF + 0.3) * 0.72)
	var pole_top := Vector3(pole_base.x, top + roof_h + 1.3, pole_base.z)
	Shapes.stick(st, pole_base, pole_top, 0.08, 0.06, timber)
	_solid(Vector3(pole_base.x, (base_y + pole_top.y) * 0.5, pole_base.z), Vector3(0.16, pole_top.y - base_y, 0.16))
	_add_flag(pole_top)


## 사막 오두막 깃발: 모래폭풍 속에서도 보이게 살짝 스스로 빛나는 청록 천
func _add_flag(pole_top: Vector3) -> void:
	var fst := Shapes.begin()
	var teal := Color("2fc9b5")
	Shapes.box(fst, Vector3(1.9, 1.0, 0.05), Shapes.xf(pole_top + Vector3(0.95, -0.55, 0)), teal)
	Shapes.box(fst, Vector3(0.3, 1.0, 0.06), Shapes.xf(pole_top + Vector3(0.45, -0.55, 0)), Color("f2e6cc"))
	var flag := MeshInstance3D.new()
	flag.mesh = Shapes.finish(fst)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.emission_enabled = true
	mat.emission = Color("2fc9b5")
	mat.emission_energy_multiplier = 0.55
	flag.material_override = mat
	flag.visibility_range_end = 700.0
	flag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add(flag)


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
