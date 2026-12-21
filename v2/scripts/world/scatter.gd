extends Node3D
## 땅 위의 채집물과 장식 풀.
## 64m 칸마다 같은 시드로 늘 같은 자리에 만들고, 플레이어 둘레의 칸만 화면에 올린다.
## 마른 가지·돌멩이·갈대·억센 풀·산딸기는 맨손으로, 바위·유황 바위는 곡괭이로 캔다.

const CHUNK := 64.0
const SHOW := 150.0
const DROP := 205.0
const GRASS := 76.0
const SOLID_NEAR := 90.0
const FIXED_BASE := 900000
const TYPES := {
	"stick": {"name": "마른 나뭇가지", "give": {"branch": 1}, "regrow": 1, "hits": 1, "r": 0.45, "y": 0.06},
	"pebble": {"name": "돌멩이", "give": {"rock": 1}, "regrow": 2, "hits": 1, "r": 0.34, "y": 0.08},
	"reed": {"name": "갈대", "give": {"fiber": 3}, "regrow": 2, "hits": 1, "r": 0.5, "y": 0.6},
	## 2.18: 풀줄기가 너무 귀했다 → 한 번에 2개, 들판에 더 많이(아래 _generate), 야영지 둘레에 무더기(landmarks)
	"tuft": {"name": "억센 풀", "give": {"fiber": 2}, "regrow": 1, "hits": 1, "r": 0.45, "y": 0.3},
	"bush": {"name": "산딸기 덤불", "give": {"berry": 3}, "regrow": 2, "hits": 1, "r": 0.85, "y": 0.5},
	"boulder": {"name": "바위", "give": {"rock": 4}, "regrow": 8, "hits": 4, "tool": "pickaxe", "r": 1.15, "y": 0.55, "solid": true},
	"sulfur": {"name": "유황 바위", "give": {"sulfur": 2, "rock": 1}, "regrow": 5, "hits": 3, "tool": "pickaxe", "r": 1.0, "y": 0.45, "solid": true},
	"cactus": {"name": "선인장", "give": {"cactus": 1}, "regrow": 3, "hits": 2, "r": 0.5, "y": 1.0, "solid": true},
	"scrap": {"name": "녹슨 고철 더미", "give": {"scrap": 2}, "regrow": 6, "hits": 2, "r": 0.85, "y": 0.3},
}

var world: Node
var terrain: TerrainField
var seed_value := 0
var chunks := {}
var shown := {}
var taken := {}
var hits := {}
var fixed: Array[Dictionary] = []
var meshes := {}
var berry_mesh: Mesh
var grass_mesh: ArrayMesh
var grass_mat: ShaderMaterial
var timer := 0.0
var day := 1
## 2.16: 집과 밭 자리(x, z, 반지름). 그 안의 풀과 채집물은 걷어 낸다(바닥을 뚫고 나오지 않게).
var cleared: Array[Vector3] = []


func setup(world_node: Node, field: TerrainField, seed_in: int) -> void:
	world = world_node
	terrain = field
	seed_value = seed_in


func _ready() -> void:
	for t in TYPES:
		meshes[t] = _type_mesh(t)
	berry_mesh = _berries()
	grass_mesh = _grass_mesh()
	grass_mat = ShaderMaterial.new()
	grass_mat.shader = load("res://shaders/grass.gdshader")
	grass_mesh.surface_set_material(0, grass_mat)


## 유적·난파선 같은 곳에 고정 채집물을 둔다(지형을 만든 뒤, 칸을 보이기 전에 부른다).
func add_fixed(type: String, pos: Vector3, yaw: float = 0.0, s: float = 1.0) -> void:
	var e := {"gid": FIXED_BASE + fixed.size(), "type": type, "pos": pos, "yaw": yaw, "s": s}
	fixed.append(e)
	var key := _key_of(pos)
	if chunks.has(key):
		chunks[key].append(e)


func _key_of(p: Vector3) -> Vector2i:
	return Vector2i(int(floor((p.x + TerrainField.HALF) / CHUNK)), int(floor((p.z + TerrainField.HALF) / CHUNK)))


func entries(key: Vector2i) -> Array:
	if not chunks.has(key):
		var list := _generate(key)
		for e in fixed:
			if _key_of(e.pos) == key:
				list.append(e)
		chunks[key] = list
	return chunks[key]


## 2.19: 채집물 배치판. 1 = 2.1~2.17(풀이 적던 때), 2 = 2.18부터. 저장의 "scatter_layout"과 맞춘다.
const LAYOUT := 2


## layout: 위 배치판(2.17 저장을 옮길 때만 1). 각 항목의 n은 칸 안에서 몇 번째 뽑기인지(자리가 같으면 n도 같다).
func _generate(key: Vector2i, layout: int = LAYOUT) -> Array:
	var out := []
	var high_tuft := 0.54 if layout >= 2 else 0.48
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed_value, key.x, key.y, 31])
	var x0 := key.x * CHUNK - TerrainField.HALF
	var z0 := key.y * CHUNK - TerrainField.HALF
	var k := 0
	for n in 34:
		var x := x0 + r.randf() * CHUNK
		var z := z0 + r.randf() * CHUNK
		var roll := r.randf()
		var yaw := r.randf() * TAU
		var s := r.randf_range(0.8, 1.25)
		if not terrain.inside(x, z, 20.0) or Vector2(x, z).length() < 5.0:
			continue
		var h := terrain.height_at(x, z)
		if h < TerrainField.WATER_Y + 0.15:
			continue
		var up := terrain.normal_at(x, z).y
		var desert := terrain.desert_at(x, z)
		var high := terrain.high_at(x, z)
		var forest := terrain.forest_at(x, z)
		var shore := h < TerrainField.WATER_Y + 1.1 and not terrain.lake_at(x, z).is_empty()
		var type := ""
		if shore:
			type = "reed" if roll < 0.55 else ("pebble" if roll < 0.68 else "")
		elif desert > 0.55:
			if roll < 0.2:
				type = "cactus"
			elif roll < 0.25:
				type = "pebble"
			elif roll < 0.29:
				type = "sulfur"
			elif roll < 0.31:
				type = "scrap"
			elif roll < 0.35:
				type = "boulder"
		elif high > 0.45:
			if up < 0.7:
				type = "boulder" if roll < 0.12 else ""
			elif roll < 0.16:
				type = "boulder"
			elif roll < 0.25:
				type = "sulfur"
			elif roll < 0.42:
				type = "pebble"
			elif roll < high_tuft:
				type = "tuft"
		else:
			var stick_p := 0.06 + forest * 0.36
			var bush_p := 0.05 + forest * 0.1
			var tuft_p := (0.36 - forest * 0.14) if layout >= 2 else (0.26 - forest * 0.18)
			if roll < stick_p:
				type = "stick"
			elif roll < stick_p + bush_p:
				type = "bush"
			elif roll < stick_p + bush_p + 0.14:
				type = "pebble"
			elif roll < stick_p + bush_p + 0.14 + tuft_p:
				type = "tuft"
			elif roll < stick_p + bush_p + 0.14 + tuft_p + 0.035:
				type = "boulder"
		if type == "":
			continue
		if TYPES[type].get("solid", false) and up < 0.62:
			continue
		# 건너뛴 자리의 번호도 유지해 기존 저장의 다음 채집물이 바뀌지 않는다.
		var gid := (key.y * TerrainField.CHUNKS + key.x) * 1000 + k
		k += 1
		if desert > 0.4 and world != null:
			var point := Vector3(x, h, z)
			if DesertRules.nearest(point, world.plan.shelters).distance_squared_to(point) < 36.0:
				continue
		out.append({"gid": gid, "type": type, "pos": Vector3(x, h, z), "yaw": yaw, "s": s, "n": n})
	return out


## 2.19: 2.17까지의 저장은 풀 비율이 달라 칸 안 번호(k)가 밀려 있다. 캔 자리를 같은 뽑기(n)·같은 종류의 지금 번호로 옮긴다.
## 지금 배치에서 그 자리가 비었거나 종류가 바뀌었으면 버린다(그 자리 채집물은 처음부터 있는 것으로 본다).
func remap_saved(d: Dictionary, from_layout: int) -> Dictionary:
	if from_layout >= LAYOUT:
		return d
	var out := {}
	var cache := {}
	for gid_s in d:
		var gid := int(gid_s)
		if gid >= FIXED_BASE or gid < 0:
			out[str(gid)] = d[gid_s]
			continue
		@warning_ignore("integer_division")
		var ci := gid / 1000
		@warning_ignore("integer_division")
		var key := Vector2i(ci % TerrainField.CHUNKS, ci / TerrainField.CHUNKS)
		if not cache.has(key):
			var old_by_k := {}
			for e in _generate(key, from_layout):
				old_by_k[int(e.gid) % 1000] = e
			var new_by_n := {}
			for e in _generate(key, LAYOUT):
				new_by_n[int(e.n)] = e
			cache[key] = [old_by_k, new_by_n]
		var old_e: Variant = cache[key][0].get(gid % 1000)
		if old_e == null:
			continue
		var new_e: Variant = cache[key][1].get(int(old_e.n))
		if new_e == null or str(new_e.type) != str(old_e.type):
			continue
		out[str(new_e.gid)] = d[gid_s]
	return out


## 모서리에 걸친 칸도 검사하되, 캐서 사라졌거나 아직 그려지지 않은 개체는 제외한다.
func touches_cactus(p: Vector3) -> bool:
	var lo := _key_of(p - Vector3(1.5, 0, 1.5))
	var hi := _key_of(p + Vector3(1.5, 0, 1.5))
	for z in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var key := Vector2i(x, z)
			if not shown.has(key):
				continue
			for e in entries(key):
				if e.type == "cactus" and available(e) and DesertRules.touches_cactus(p, e.pos, e.s):
					return true
	return false


func available(e: Dictionary) -> bool:
	if not cleared.is_empty() and is_cleared(e.pos.x, e.pos.z):
		return false
	if not taken.has(e.gid):
		return true
	var regrow: int = TYPES[e.type].regrow
	return regrow > 0 and day - int(taken[e.gid]) >= regrow


func is_cleared(x: float, z: float) -> bool:
	for c in cleared:
		if (x - c.x) * (x - c.x) + (z - c.y) * (z - c.y) < c.z * c.z:
			return true
	return false


## 집·밭을 놓은 자리를 걷어 내고, 이미 보이는 칸은 다시 그린다.
func clear_area(p: Vector3, r: float) -> void:
	cleared.append(Vector3(p.x, p.z, r))
	var lo := _key_of(p - Vector3(r, 0, r))
	var hi := _key_of(p + Vector3(r, 0, r))
	for z in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var key := Vector2i(x, z)
			if shown.has(key):
				# 2.18: 다시 짓기는 프레임 끝에(한 번만)
				if not _pending.has(key):
					_pending[key] = true
					_refresh_later.call_deferred(key)


# ── 보이기 ───────────────────────────────────────────

func _process(delta: float) -> void:
	timer -= delta
	if timer > 0.0 or world == null:
		return
	timer = 0.15
	var focus: Vector3 = world.player_position()
	var want := {}
	var reach := int(ceil(SHOW / CHUNK))
	var center := _key_of(focus)
	for dz in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			var key := center + Vector2i(dx, dz)
			if key.x < 0 or key.y < 0 or key.x >= TerrainField.CHUNKS or key.y >= TerrainField.CHUNKS:
				continue
			if _chunk_dist(key, focus) < SHOW:
				want[key] = true
	# 2.18: 달릴 때 한 번에 여러 칸(풀 포함)을 다시 지어 화면과 음성이 끊겼다 →
	# 0.15초마다 가까운 칸부터 두 칸씩만 짓는다(풀을 바꾸는 칸도 같이 센다).
	var budget := 2
	var order := want.keys()
	order.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return _chunk_dist(a, focus) < _chunk_dist(b, focus))
	for key in order:
		if budget <= 0:
			break
		if not shown.has(key):
			_show(key, focus)
			budget -= 1
	for key in shown.keys():
		if _chunk_dist(key, focus) > DROP:
			shown[key].queue_free()
			shown.erase(key)
		elif budget > 0:
			var has_grass: bool = shown[key].get_meta("grass", false)
			var wants_grass := _chunk_dist(key, focus) < GRASS
			if has_grass != wants_grass:
				_refresh(key)
				budget -= 1


func show_now(focus: Vector3) -> void:
	var reach := int(ceil(SHOW / CHUNK))
	var center := _key_of(focus)
	for dz in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			var key := center + Vector2i(dx, dz)
			if key.x < 0 or key.y < 0 or key.x >= TerrainField.CHUNKS or key.y >= TerrainField.CHUNKS:
				continue
			if _chunk_dist(key, focus) < SHOW and not shown.has(key):
				_show(key, focus)


func _chunk_dist(key: Vector2i, p: Vector3) -> float:
	var cx := (key.x + 0.5) * CHUNK - TerrainField.HALF
	var cz := (key.y + 0.5) * CHUNK - TerrainField.HALF
	var dx := maxf(absf(p.x - cx) - CHUNK * 0.5, 0.0)
	var dz := maxf(absf(p.z - cz) - CHUNK * 0.5, 0.0)
	return sqrt(dx * dx + dz * dz)


func _xf(e: Dictionary) -> Transform3D:
	var n := terrain.normal_at(e.pos.x, e.pos.z)
	var b := Basis(Vector3.UP, e.yaw)
	var tilt := 0.6 if e.type in ["stick", "pebble", "scrap", "boulder", "sulfur"] else 0.15
	var axis := Vector3.UP.cross(n)
	if axis.length() > 0.001:
		b = Basis(axis.normalized(), Vector3.UP.angle_to(n) * tilt) * b
	return Transform3D(b.scaled(Vector3.ONE * e.s), e.pos)


func _show(key: Vector2i, focus: Vector3) -> void:
	var node := Node3D.new()
	node.name = "Scatter_%d_%d" % [key.x, key.y]
	var groups := {}
	var berries := []
	for e in entries(key):
		var ok := available(e)
		if not cleared.is_empty() and is_cleared(e.pos.x, e.pos.z):
			continue
		if e.type == "bush":
			if not groups.has("bush"):
				groups["bush"] = []
			groups["bush"].append(e)
			if ok:
				berries.append(e)
			continue
		if not ok:
			continue
		if not groups.has(e.type):
			groups[e.type] = []
		groups[e.type].append(e)
		if TYPES[e.type].get("solid", false) and _chunk_dist(key, focus) < SOLID_NEAR + CHUNK:
			_add_collider(node, e)
	for t in groups:
		node.add_child(_multimesh(meshes[t], groups[t], t in ["boulder", "sulfur", "bush", "cactus", "scrap"]))
	if not berries.is_empty():
		node.add_child(_multimesh(berry_mesh, berries, false))
	var grass := _chunk_dist(key, focus) < GRASS
	if grass:
		_add_grass(node, key)
	node.set_meta("grass", grass)
	add_child(node)
	shown[key] = node


var _pending := {}


func _refresh_later(key: Vector2i) -> void:
	_pending.erase(key)
	if shown.has(key) and is_inside_tree():
		_refresh(key)


func _refresh(key: Vector2i) -> void:
	if shown.has(key):
		shown[key].queue_free()
		shown.erase(key)
	_show(key, world.player_position())


func _multimesh(mesh: Mesh, list: Array, shadow: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = list.size()
	for n in list.size():
		mm.set_instance_transform(n, _xf(list[n]))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = Shapes.material(0.9)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mmi


func _add_collider(node: Node3D, e: Dictionary) -> void:
	var body := StaticBody3D.new()
	body.set_meta("scatter_entry", e)
	var col := CollisionShape3D.new()
	if e.type == "cactus":
		var c := CylinderShape3D.new()
		c.radius = 0.35 * e.s
		c.height = 2.0 * e.s
		col.shape = c
		col.position.y = c.height * 0.5
	else:
		var s := SphereShape3D.new()
		s.radius = TYPES[e.type].r * e.s * 0.85
		col.shape = s
		col.position.y = TYPES[e.type].y * e.s * 0.6
	body.add_child(col)
	body.position = e.pos
	node.add_child(body)


func _add_grass(node: Node3D, key: Vector2i) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed_value, key.x, key.y, 77])
	var x0 := key.x * CHUNK - TerrainField.HALF
	var z0 := key.y * CHUNK - TerrainField.HALF
	var xfs: Array[Transform3D] = []
	var cols: Array[Color] = []
	var count := 2200 if Settings.quality == "high" else 900
	for n in count:
		var x := x0 + r.randf() * CHUNK
		var z := z0 + r.randf() * CHUNK
		var roll := r.randf()
		var yaw := r.randf() * TAU
		var s := r.randf_range(0.6, 1.25)
		var h := terrain.height_at(x, z)
		if h < TerrainField.WATER_Y + 0.25 or Vector2(x, z).length() < 3.5:
			continue
		if not cleared.is_empty() and is_cleared(x, z):
			continue
		var desert := terrain.desert_at(x, z)
		var high := terrain.high_at(x, z)
		var forest := terrain.forest_at(x, z)
		var keep := lerpf(0.88, 0.027, desert) * (1.0 - high * 0.7) * (1.0 - forest * 0.35)
		if h > 24.0 or terrain.normal_at(x, z).y < 0.8:
			keep *= 0.2
		if roll > keep:
			continue
		var col := Color(0.72, 0.86, 0.5).lerp(Color(0.37, 0.6, 0.31), forest)
		col = col.lerp(Color(0.82, 0.74, 0.44), clampf(desert * 1.8 + high * 0.5, 0.0, 1.0))
		var pollen := smoothstep(0.43, 0.94, sin(x * 0.33) * cos(z * 0.19) + r.randf() * 0.26)
		col = col.lerp(Color(1.0, 0.71, 0.25), pollen * 0.84)
		if desert > 0.8:
			s *= 1.5
			col = Color(0.85, 0.59, 0.23)
		xfs.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(s, s * r.randf_range(0.8, 1.3), s)), Vector3(x, h - 0.03, z)))
		cols.append(col)
	if xfs.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = grass_mesh
	mm.instance_count = xfs.size()
	for n in xfs.size():
		mm.set_instance_transform(n, xfs[n])
		mm.set_instance_color(n, cols[n])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = GRASS + 10.0
	mmi.visibility_range_end_margin = 12.0
	mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	node.add_child(mmi)


# ── 조준과 채집 ──────────────────────────────────────

## 시선과 만나는 가장 가까운 채집물. 없으면 빈 사전.
func aim(origin: Vector3, dir: Vector3, max_d: float, ray: RayCast3D) -> Dictionary:
	var best := {}
	var best_d := max_d
	# 선인장 끝처럼 중심의 조준 구 밖이라도 실제 몸체에 시선이 닿으면 손을 뻗을 수 있다.
	var body := ray.get_collider()
	if body != null and body.has_meta("scatter_entry"):
		var hit: Dictionary = body.get_meta("scatter_entry")
		var at := ray.get_collision_point()
		if available(hit) and origin.distance_to(at) < best_d:
			best_d = origin.distance_to(at)
			best = {"gid": hit.gid, "type": hit.type, "pos": at, "dist": best_d, "entry": hit}
	var center := _key_of(origin)
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var key := center + Vector2i(dx, dz)
			if not chunks.has(key):
				continue
			for e in chunks[key]:
				if absf(e.pos.x - origin.x) > max_d + 2.0 or absf(e.pos.z - origin.z) > max_d + 2.0:
					continue
				if e.type != "bush" and not available(e):
					continue
				var info: Dictionary = TYPES[e.type]
				var c: Vector3 = e.pos + Vector3(0, info.y * e.s, 0)
				var rad: float = info.r * e.s
				var oc := origin - c
				var b := oc.dot(dir)
				var cc := oc.dot(oc) - rad * rad
				var disc := b * b - cc
				if disc < 0.0:
					continue
				var d := -b - sqrt(disc)
				if d < 0.0:
					d = 0.0
				if d < best_d:
					best_d = d
					best = {"gid": e.gid, "type": e.type, "pos": c, "dist": d, "entry": e}
	return best


func find(gid: int) -> Dictionary:
	if gid >= FIXED_BASE:
		var n := gid - FIXED_BASE
		return fixed[n] if n < fixed.size() else {}
	var chunk_id := gid / 1000
	var key := Vector2i(chunk_id % TerrainField.CHUNKS, chunk_id / TerrainField.CHUNKS)
	for e in entries(key):
		if e.gid == gid:
			return e
	return {}


# Player.target()은 인자 없는 describe()를 가진 노드를 독립된 조준 대상으로 본다.
func describe_entry(e: Dictionary) -> String:
	var info: Dictionary = TYPES[e.type]
	if e.type == "bush" and not available(e):
		return "산딸기 덤불 · 열매가 다시 열리길 기다려요"
	var need: int = info.hits
	var done: int = hits.get(e.gid, 0)
	if need > 1 and done > 0:
		return "%s · %d/%d" % [info.name, done, need]
	return info.name


func entry_actions(e: Dictionary, s: SurvivalState) -> Array[String]:
	var info: Dictionary = TYPES[e.type]
	if e.type == "bush" and not available(e):
		return []
	var tool: String = info.get("tool", "")
	if tool != "" and not s.has_tool(tool):
		return ["%s 있어야 캘 수 있어요" % Korean.josa(Items.label(tool), "이")]
	if e.type == "cactus" and not s.has_tool("knife"):
		return [Controls.hint("attack", "따기 (돌칼 없이 따면 찔려요)")]
	if e.type == "cactus":
		return [Controls.hint("attack", "돌칼로 따기 · 가시에 닿지 않게 거리를 두세요")]
	return [Controls.hint("attack", "캐기" if tool != "" else ("따기" if e.type == "bush" else "줍기"))]


## 한 번 손을 쓴다. {"ok", "done", "give", "msg", "hurt"}
func work(gid: int, s: SurvivalState) -> Dictionary:
	var e := find(gid)
	if e.is_empty() or not available(e):
		return {"ok": false, "msg": ""}
	var info: Dictionary = TYPES[e.type]
	var tool: String = info.get("tool", "")
	if tool != "" and not s.has_tool(tool):
		return {"ok": false, "msg": "%s 필요합니다. 제작 창({craft})에서 만들어 보세요" % Korean.josa(Items.label(tool), "이")}
	var need: int = info.hits
	if e.type == "cactus" and s.has_tool("knife"):
		need = 1
	var done: int = hits.get(gid, 0) + 1
	hits[gid] = done
	var out := {"ok": true, "done": false, "give": {}, "msg": "", "hurt": 0.0, "type": e.type, "pos": e.pos}
	if e.type == "cactus" and not s.has_tool("knife"):
		out.hurt = DesertRules.THORN_DAMAGE
	if done < need:
		return out
	hits.erase(gid)
	taken[gid] = day
	out.done = true
	out.give = (info.give as Dictionary).duplicate()
	if e.type == "boulder" and hash([gid, day]) % 4 == 0:
		out.give["sulfur"] = 1
	if e.type == "bush" and s.has_tool("basket"):
		out.give["berry"] += 1
	_refresh(_key_of(e.pos))
	return out


func take(gid: int) -> void:
	var e := find(gid)
	if e.is_empty():
		return
	taken[gid] = day
	hits.erase(gid)
	if shown.has(_key_of(e.pos)):
		_refresh(_key_of(e.pos))


func new_day(d: int) -> void:
	day = d
	for key in shown.keys():
		_refresh(key)


func saved() -> Dictionary:
	var out := {}
	for gid in taken:
		out[str(gid)] = taken[gid]
	return out


func apply_saved(d: Dictionary) -> void:
	taken.clear()
	for k in d:
		taken[int(k)] = int(d[k])
	for key in shown.keys():
		_refresh(key)


# ── 모양 ─────────────────────────────────────────────

func _type_mesh(t: String) -> Mesh:
	var st := Shapes.begin()
	match t:
		"stick":
			var wood := Color(0.4, 0.3, 0.2)
			Shapes.stick(st, Vector3(-0.42, 0.04, 0), Vector3(0.42, 0.05, 0.05), 0.035, 0.022, wood)
			Shapes.stick(st, Vector3(0.0, 0.045, 0.02), Vector3(0.22, 0.06, 0.2), 0.02, 0.01, wood)
			Shapes.stick(st, Vector3(-0.2, 0.04, 0.0), Vector3(-0.32, 0.05, -0.15), 0.018, 0.009, wood)
			Shapes.stick(st, Vector3(-0.3, 0.03, 0.12), Vector3(0.18, 0.04, 0.2), 0.02, 0.014, wood.darkened(0.15))
		"pebble":
			Shapes.rock(st, 0.15, Shapes.xf(Vector3(0, 0.05, 0)), Color(0.55, 0.54, 0.5), 1.3, 0.3)
			Shapes.rock(st, 0.1, Shapes.xf(Vector3(0.18, 0.03, 0.08)), Color(0.48, 0.47, 0.45), 4.2, 0.3)
		"reed":
			for k in 9:
				var a := float(k) * 2.4
				var r := 0.06 + (k % 3) * 0.06
				var base := Vector3(cos(a) * r, 0, sin(a) * r)
				var tip := base + Vector3(cos(a) * 0.12, 1.1 + (k % 4) * 0.18, sin(a) * 0.12)
				Shapes.stick(st, base, tip, 0.014, 0.006, Color(0.5, 0.6, 0.3).lerp(Color(0.72, 0.68, 0.4), (k % 3) / 3.0), 4)
				if k % 3 == 0:
					Shapes.cyl(st, 0.03, 0.03, 0.2, Shapes.xf(tip + Vector3(0, -0.12, 0)), Color(0.42, 0.26, 0.14), 6)
		"tuft":
			# 2.18: 키를 키우고 이삭을 달아 풀밭에서도 눈에 띄게
			for k in 12:
				var a := float(k) * 2.1
				var base := Vector3(cos(a) * 0.08, 0, sin(a) * 0.08)
				var tip := base + Vector3(cos(a) * 0.27, 0.68 + (k % 3) * 0.14, sin(a) * 0.27)
				Shapes.stick(st, base, tip, 0.017, 0.004, Color(0.6, 0.64, 0.3).lerp(Color(0.8, 0.74, 0.42), (k % 4) / 4.0), 3)
				if k % 3 == 0:
					Shapes.cyl(st, 0.016, 0.01, 0.14, Shapes.xf(tip + Vector3(0, -0.04, 0)), Color(0.88, 0.8, 0.52), 4)
		"bush":
			var leaf := Color(0.2, 0.38, 0.2)
			Shapes.ball(st, 0.62, Shapes.xf(Vector3(0, 0.42, 0), Vector3.ZERO, Vector3(1.1, 0.8, 1.0)), leaf, 8, 5)
			Shapes.ball(st, 0.45, Shapes.xf(Vector3(0.45, 0.32, 0.2)), leaf.lightened(0.08), 7, 4)
			Shapes.ball(st, 0.42, Shapes.xf(Vector3(-0.38, 0.3, -0.25)), leaf.darkened(0.1), 7, 4)
			Shapes.ball(st, 0.36, Shapes.xf(Vector3(-0.1, 0.72, 0.2)), leaf.lightened(0.04), 7, 4)
		"boulder":
			Shapes.rock(st, 1.0, Shapes.xf(Vector3(0, 0.45, 0), Vector3.ZERO, Vector3(1.2, 0.85, 1.0)), Color(0.5, 0.49, 0.46), 2.7, 0.24)
			Shapes.rock(st, 0.45, Shapes.xf(Vector3(0.95, 0.15, 0.3)), Color(0.46, 0.45, 0.43), 6.1, 0.3)
		"sulfur":
			Shapes.rock(st, 0.85, Shapes.xf(Vector3(0, 0.35, 0), Vector3.ZERO, Vector3(1.1, 0.8, 1.0)), Color(0.55, 0.5, 0.36), 5.3, 0.26)
			for k in 6:
				var a := float(k) * 1.05
				var p := Vector3(cos(a) * 0.55, 0.55 + (k % 2) * 0.2, sin(a) * 0.5)
				Shapes.box(st, Vector3(0.12, 0.3, 0.12), Shapes.xf(p, Vector3(cos(a) * 0.5, a, sin(a) * 0.5)), Color(0.95, 0.85, 0.22))
		"cactus":
			var g := Color(0.3, 0.52, 0.3)
			Shapes.cyl(st, 0.2, 0.26, 1.9, Shapes.xf(Vector3(0, 0.95, 0)), g, 8)
			Shapes.ball(st, 0.2, Shapes.xf(Vector3(0, 1.9, 0)), g, 8, 4)
			Shapes.stick(st, Vector3(0.2, 0.9, 0), Vector3(0.55, 0.95, 0), 0.12, 0.12, g)
			Shapes.stick(st, Vector3(0.55, 0.9, 0), Vector3(0.55, 1.45, 0), 0.12, 0.11, g)
			Shapes.stick(st, Vector3(-0.2, 1.2, 0), Vector3(-0.48, 1.25, 0.05), 0.1, 0.1, g)
			Shapes.stick(st, Vector3(-0.48, 1.2, 0.05), Vector3(-0.48, 1.6, 0.05), 0.1, 0.09, g)
			Shapes.ball(st, 0.07, Shapes.xf(Vector3(0.05, 2.08, 0)), Color(0.95, 0.45, 0.55), 6, 3)
		"scrap":
			var rust := Color(0.5, 0.3, 0.18)
			Shapes.box(st, Vector3(0.9, 0.05, 0.55), Shapes.xf(Vector3(0, 0.1, 0), Vector3(0.2, 0.3, 0.15)), rust)
			Shapes.box(st, Vector3(0.6, 0.05, 0.4), Shapes.xf(Vector3(0.2, 0.25, -0.1), Vector3(-0.3, 1.0, 0.2)), rust.darkened(0.15))
			Shapes.cyl(st, 0.06, 0.06, 0.9, Shapes.xf(Vector3(-0.1, 0.18, 0.25), Vector3(0, 0.6, PI * 0.5)), Color(0.4, 0.38, 0.36), 6)
			Shapes.cyl(st, 0.22, 0.22, 0.12, Shapes.xf(Vector3(-0.4, 0.15, -0.2), Vector3(PI * 0.5, 0, 0.2)), Color(0.18, 0.17, 0.16), 10)
			Shapes.box(st, Vector3(0.25, 0.2, 0.2), Shapes.xf(Vector3(0.35, 0.12, 0.3), Vector3(0, 0.4, 0)), Color(0.55, 0.4, 0.25))
	return Shapes.finish(st)


func _berries() -> Mesh:
	var st := Shapes.begin()
	var spots := [Vector3(0.5, 0.55, 0.25), Vector3(-0.3, 0.7, 0.45), Vector3(0.2, 0.85, -0.4), Vector3(-0.55, 0.45, -0.2),
		Vector3(0.65, 0.3, -0.25), Vector3(-0.1, 0.98, 0.1), Vector3(0.1, 0.5, 0.6), Vector3(-0.45, 0.6, -0.5), Vector3(0.75, 0.45, 0.3)]
	for p in spots:
		Shapes.ball(st, 0.07, Shapes.xf(p), Color(0.85, 0.12, 0.18), 6, 3)
	return Shapes.finish(st)


func _grass_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 안쪽의 긴 잎과 바깥쪽으로 휜 짧은 잎. 같은 포기를 돌려 심어 바람결을 만든다.
	for k in 11:
		var a := k * 2.4
		var d := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-d.z, 0, d.x) * (0.035 + 0.012 * (k % 3))
		var base := d * (0.025 * k)
		var tip := base + d * (0.13 + 0.012 * k) + Vector3.UP * (0.63 - k * 0.032 + 0.08 * sin(k))
		var normal := (d + Vector3.UP * 1.7).normalized()
		for v: Vector3 in [base - side, tip, base + side]:
			st.set_normal(normal)
			st.set_uv(Vector2(k / 10.0, 1.0 if v == tip else 0.0))
			st.add_vertex(v)
	return st.commit()
