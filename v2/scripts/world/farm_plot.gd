extends StaticBody3D
## 2.16 밭 한 칸(1.8m 네모, 아홉 포기). 돌괭이로 일구고, 씨앗을 심으면 월드 시계를 따라 자란다.
## 바라보고 E: 심기 / 남은 시간 보기 / 거두기. 빈 밭에서 좌클릭: 심을 씨앗 바꾸기.
## 2.17: 비가 오면 빨리 자라고(Farming.rain_between), 울타리가 없으면 토끼가 와서 갉아먹는다.
## 몸은 지나다닐 수 있고(충돌 층 4), 조준 광선만 닿는다.

const SIZE := 1.8
const LAYER := 8

var world: Node
var crop := ""
var planted := 0.0
## 빈 밭에서 고른 씨앗(Farming.ORDER 안의 이름)
var choice := ""
var _shown_stage := -2
var _crop_mesh: MeshInstance3D
## 2.17 밭 귀퉁이 팻말: 심은 것(없으면 고른 씨앗)의 색. 멀리서도 무엇을 심었는지 보인다.
var _tag: MeshInstance3D
var _tag_for := "-"
var _timer := 0.0
## 2.17: 방장의 답을 기다리는 중(두 번 누르지 않게)
var asking := false
## 2.17 울타리를 둘렀으면 토끼가 작물을 먹지 못한다
var fenced := false
var _fence: MeshInstance3D
## 토끼가 마지막으로 갉아먹은 시각(월드 시계, 한동안 다시 먹지 않는다)
var nibbled_at := -1000.0


func _ready() -> void:
	add_to_group("plot")
	collision_layer = LAYER
	collision_mask = 0
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(SIZE, 0.3, SIZE)
	col.shape = box
	col.position = Vector3(0, 0.1, 0)
	add_child(col)
	var soil := MeshInstance3D.new()
	soil.mesh = _soil_mesh()
	soil.material_override = Shapes.material(0.97)
	soil.visibility_range_end = 220.0
	add_child(soil)
	_crop_mesh = MeshInstance3D.new()
	_crop_mesh.material_override = Shapes.material(0.85)
	_crop_mesh.visibility_range_end = 200.0
	add_child(_crop_mesh)
	_tag = MeshInstance3D.new()
	_tag.material_override = Shapes.material(0.8)
	_tag.visibility_range_end = 120.0
	add_child(_tag)
	_fence = MeshInstance3D.new()
	_fence.material_override = Shapes.material(0.92)
	_fence.visibility_range_end = 200.0
	add_child(_fence)
	refresh_fence()
	_refresh()


## 2.17 울타리: 말뚝과 가로대 두 줄, 촘촘한 살. 몸과 조준은 그대로 지나간다(밭은 넘어 들어가 돌본다).
func refresh_fence() -> void:
	if _fence == null:
		return
	if not fenced:
		_fence.mesh = null
		return
	var st := Shapes.begin()
	var wood := Color(0.52, 0.37, 0.22)
	var terrain: TerrainField = world.terrain
	var h := SIZE * 0.5 + 0.3
	var corners := [Vector3(-h, 0, -h), Vector3(h, 0, -h), Vector3(h, 0, h), Vector3(-h, 0, h)]
	for c in corners.size():
		var p: Vector3 = global_transform * corners[c]
		corners[c].y = terrain.height_at(p.x, p.z) - position.y
	for i in 4:
		var a: Vector3 = corners[i]
		var b: Vector3 = corners[(i + 1) % 4]
		var steps := 8
		for k in steps + 1:
			var q := a.lerp(b, float(k) / steps)
			var pq := global_transform * q
			q.y = terrain.height_at(pq.x, pq.z) - position.y
			var post := k == 0 or k == steps or k == 4
			Shapes.stick(st, q - Vector3(0, 0.1, 0), q + Vector3(0, 0.8 if post else 0.66, 0), 0.04 if post else 0.022, 0.03 if post else 0.016, wood.darkened(0.1 if post else 0.0), 5)
		for y in [0.28, 0.56]:
			Shapes.stick(st, a + Vector3(0, y, 0), b + Vector3(0, y, 0), 0.022, 0.022, wood.darkened(0.2), 5)
	_fence.mesh = Shapes.finish(st)


func _soil_mesh() -> Mesh:
	var st := Shapes.begin()
	var dirt := Color(0.36, 0.25, 0.16)
	var terrain: TerrainField = world.terrain
	# 밭이랑 세 줄(땅을 따라 높이를 맞춘다)
	for k in 3:
		var x := (k - 1) * SIZE / 3.0
		for j in 3:
			var z := (j - 1) * SIZE / 3.0
			var p := global_transform * Vector3(x, 0, z) if is_inside_tree() else position + Vector3(x, 0, z)
			var y := terrain.height_at(p.x, p.z) - position.y
			Shapes.box(st, Vector3(SIZE / 3.0 - 0.08, 0.16, SIZE / 3.0 + 0.02), Shapes.xf(Vector3(x, y + 0.02, z)), dirt.lerp(dirt.darkened(0.15), float((k + j) % 2)))
	# 모서리 말뚝과 낮은 가지 울타리
	var wood := Color(0.45, 0.31, 0.19)
	var h := SIZE * 0.5 + 0.08
	var corners := [Vector3(-h, 0, -h), Vector3(h, 0, -h), Vector3(h, 0, h), Vector3(-h, 0, h)]
	for i in 4:
		var a: Vector3 = corners[i]
		var b: Vector3 = corners[(i + 1) % 4]
		var pa := global_transform * a if is_inside_tree() else position + a
		var pb := global_transform * b if is_inside_tree() else position + b
		a.y = terrain.height_at(pa.x, pa.z) - position.y
		b.y = terrain.height_at(pb.x, pb.z) - position.y
		Shapes.stick(st, a - Vector3(0, 0.1, 0), a + Vector3(0, 0.42, 0), 0.035, 0.028, wood)
		Shapes.stick(st, a + Vector3(0, 0.3, 0), b + Vector3(0, 0.3, 0), 0.018, 0.018, wood.darkened(0.1))
	return Shapes.finish(st)


## 심은 뒤 내린 비(2.17: 비가 오면 빨리 자란다)
func wet() -> float:
	return Farming.rain_between(world.world_seed, planted, world.state.clock) if crop != "" else 0.0


func growth() -> float:
	return Farming.growth(crop, planted, world.state.clock, wet()) if crop != "" else 0.0


func raining() -> bool:
	return world.weather != null and world.weather.rain > 0.15


func ripe() -> bool:
	return crop != "" and growth() >= 1.0


func describe() -> String:
	if crop == "":
		var owned := Farming.seeds_owned(world.state)
		if not owned.is_empty():
			return "밭 · 비어 있음 · 고른 씨앗: %s" % Items.label(Farming.CROPS[_pick(owned)]["seed"])
		return "밭 · 비어 있음"
	var name: String = Farming.CROPS[crop]["name"]
	if ripe():
		return "%s · 다 익었어요!" % name
	return "%s · 자라는 중 %d%%%s" % [name, int(growth() * 100.0), " · 비를 맞아 빨리 자라요" if raining() else ""]


func actions() -> Array[String]:
	var s: SurvivalState = world.state
	if crop == "":
		var owned := Farming.seeds_owned(s)
		if owned.is_empty():
			return ["심을 씨앗이 없어요 · 풀·갈대·덤불을 뜯으면 가끔 나와요"]
		var pick := _pick(owned)
		var seed_id: String = Farming.CROPS[pick]["seed"]
		var lines: Array[String] = [Controls.hint("use", "%s 심기 (%d개 있음)" % [Items.label(seed_id), s.count(seed_id)])]
		if owned.size() > 1:
			lines.append(Controls.hint("attack", "다른 씨앗 고르기"))
		return lines
	var fence_line := "울타리를 둘렀어요 · 토끼가 못 들어와요" if fenced else Controls.fmt("울타리가 없으면 토끼가 갉아먹어요 · 짓기 창({build})에서 밭 울타리")
	if ripe():
		return [Controls.hint("use", "거두기"), fence_line]
	var left := Farming.seconds_left(crop, planted, s.clock, wet())
	return ["다 익기까지 약 %d분 %02d초 (비가 오면 더 빨리)" % [int(left) / 60, int(left) % 60], fence_line]


func _pick(owned: Array[String]) -> String:
	if choice in owned:
		return choice
	return owned[0]


## 좌클릭: 심을 씨앗을 바꾼다
func cycle_choice() -> void:
	var owned := Farming.seeds_owned(world.state)
	if owned.size() < 2:
		return
	var i := owned.find(_pick(owned))
	choice = owned[(i + 1) % owned.size()]
	world.state.note("심을 씨앗: %s (%d개 있음)" % [Items.label(Farming.CROPS[choice]["seed"]), world.state.count(Farming.CROPS[choice]["seed"])])
	world.sound.play("ui", -8.0)
	_refresh_tag()


## E. 한 일이 있으면 true
func use() -> bool:
	var s: SurvivalState = world.state
	if crop == "":
		var owned := Farming.seeds_owned(s)
		if owned.is_empty():
			s.note("심을 씨앗이 없어요 · 풀·갈대·덤불을 뜯으면 가끔 나와요")
			return false
		var pick := _pick(owned)
		var seed_id: String = Farming.CROPS[pick]["seed"]
		if asking:
			return false
		s.spend(seed_id)
		# 2.17: 참가자는 방장에게 묻는다. 동료가 먼저 심었으면 씨앗을 돌려받는다.
		if _ask():
			asking = true
			world.net.request("plant_req", {"at": _at(), "crop": pick}, func(ok: bool, d: Dictionary) -> void:
				asking = false
				if ok:
					_planted(seed_id)
				else:
					s.grant({seed_id: 1})
					s.note("%s · 씨앗을 돌려받았어요" % str(d.get("msg", "심지 못했어요"))))
			return true
		plant(pick, s.clock, true)
		_planted(seed_id)
		return true
	if ripe():
		if asking:
			return false
		# 2.17: 참가자는 방장이 거둔 몫을 받는다(둘이 함께 거두면 한 사람만)
		if _ask():
			asking = true
			world.net.request("harvest_req", {"at": _at(), "crop": crop}, func(ok: bool, d: Dictionary) -> void:
				asking = false
				if ok:
					_harvested(Net.clean_items(d.get("got", {})))
				else:
					s.note(str(d.get("msg", "거두지 못했어요"))))
			return true
		var got := harvest_yield()
		clear(true)
		_harvested(got)
		return true
	s.note("%s 아직 자라는 중이에요 (%d%%)" % [Korean.josa(Farming.CROPS[crop]["name"], "이"), int(growth() * 100.0)])
	return false


## 이 밭에서 거두는 몫(자리와 심은 때로 정해진다. 방장과 참가자가 같은 값을 얻는다)
func harvest_yield() -> Dictionary:
	return Farming.harvest(crop, hash([snappedf(global_position.x, 0.1), snappedf(global_position.z, 0.1), int(planted)]))


func _ask() -> bool:
	return world.net != null and world.net.is_client()


func _planted(seed_id: String) -> void:
	world.state.note("%s 심었어요 · 다 익으면 거둬요" % Korean.josa(Items.label(seed_id), "을"))
	world.tutorial_event("plant")


func _harvested(got: Dictionary) -> void:
	var s: SurvivalState = world.state
	s.grant(got)
	world.hud.toast(got)
	world.sound.play_at(world, global_position, "harvest", 0.0, 20.0)
	Fx.burst(world, global_position + Vector3(0, 0.4, 0), "leaf")
	s.stats["harvests"] = int(s.stats.get("harvests", 0)) + 1
	world.tutorial_event("harvest")


func plant(what: String, at_clock: float, by_me: bool) -> void:
	crop = what
	planted = at_clock
	world.sound.play_at(world, global_position, "plant", 0.0, 20.0)
	_refresh()
	if by_me and world.net != null:
		world.net.event("plot", {"at": _at(), "crop": crop, "planted": planted})


func clear(by_me: bool) -> void:
	crop = ""
	planted = 0.0
	_refresh()
	if by_me and world.net != null:
		world.net.event("plot", {"at": _at(), "crop": "", "planted": 0.0})


## 2.17 토끼가 갉아먹는다(방장이나 혼자일 때). 자람이 되돌아가고, 싹이 작으면 다 먹힌다. 다 먹혔으면 true.
func nibble() -> bool:
	if crop == "" or fenced:
		return false
	nibbled_at = world.state.clock
	if growth() <= Farming.NIBBLE:
		clear(true)
		return true
	planted = Farming.nibbled(crop, planted)
	_refresh()
	if world.net != null:
		world.net.event("plot", {"at": _at(), "crop": crop, "planted": planted})
	return false


func _at() -> Array:
	return [snappedf(global_position.x, 0.01), snappedf(global_position.y, 0.01), snappedf(global_position.z, 0.01)]


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = 1.0
	var st := -1 if crop == "" else Farming.stage(growth())
	if st != _shown_stage:
		_refresh()
	elif crop == "":
		_refresh_tag()


func _refresh() -> void:
	_refresh_tag()
	var st := -1 if crop == "" else Farming.stage(growth())
	_shown_stage = st
	if st < 0:
		_crop_mesh.mesh = null
		return
	_crop_mesh.mesh = _plants(crop, st)


## 2.17 팻말: 심은 작물, 비었으면 고른 씨앗(가진 것 가운데)의 색
func _refresh_tag() -> void:
	if _tag == null:
		return
	var what := crop
	if what == "" and world != null and world.state != null:
		var owned := Farming.seeds_owned(world.state)
		what = _pick(owned) if not owned.is_empty() else ""
	if what == _tag_for:
		return
	_tag_for = what
	if what == "":
		_tag.mesh = null
		return
	var st := Shapes.begin()
	var h := SIZE * 0.5 + 0.08
	var base := Vector3(-h, 0, h)
	var p := global_transform * base if is_inside_tree() else position + base
	base.y = world.terrain.height_at(p.x, p.z) - position.y
	var wood := Color(0.5, 0.36, 0.22)
	Shapes.stick(st, base - Vector3(0, 0.1, 0), base + Vector3(0, 0.72, 0), 0.025, 0.02, wood)
	var info: Dictionary = Farming.CROPS[what]
	var board: Color = info["fruit"]
	Shapes.box(st, Vector3(0.36, 0.22, 0.04), Shapes.xf(base + Vector3(0, 0.66, 0)), board)
	Shapes.box(st, Vector3(0.38, 0.03, 0.05), Shapes.xf(base + Vector3(0, 0.555, 0)), wood.darkened(0.2))
	# 빈 밭(고른 씨앗만)일 때는 팻말에 초록 잎 하나를 더 그려 '심을 것'임을 알린다
	if crop == "":
		Shapes.ball(st, 0.06, Shapes.xf(base + Vector3(0, 0.8, 0), Vector3.ZERO, Vector3(1.4, 0.5, 0.9)), info["leaf"], 6, 3)
	_tag.mesh = Shapes.finish(st)


## 아홉 포기의 모양(단계마다 다르다)
func _plants(what: String, st: int) -> Mesh:
	var m := Shapes.begin()
	var info: Dictionary = Farming.CROPS[what]
	var leaf: Color = info["leaf"]
	var fruit: Color = info["fruit"]
	var terrain: TerrainField = world.terrain
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([what, int(planted)])
	for k in 3:
		for j in 3:
			var x := (k - 1) * SIZE / 3.0 + rng.randf_range(-0.05, 0.05)
			var z := (j - 1) * SIZE / 3.0 + rng.randf_range(-0.05, 0.05)
			var p := global_transform * Vector3(x, 0, z)
			var y := terrain.height_at(p.x, p.z) - position.y + 0.1
			var base := Vector3(x, y, z)
			var yaw := rng.randf() * TAU
			match st:
				0:
					Shapes.ball(m, 0.05, Shapes.xf(base, Vector3.ZERO, Vector3(1.4, 0.5, 1.4)), Color(0.3, 0.2, 0.12), 6, 3)
				1:
					for a in [yaw, yaw + PI]:
						var tip := base + Vector3(cos(a) * 0.08, 0.1, sin(a) * 0.08)
						Shapes.stick(m, base, tip, 0.012, 0.004, leaf, 4)
						Shapes.ball(m, 0.035, Shapes.xf(tip, Vector3(0, -a, 0), Vector3(1.6, 0.3, 0.9)), leaf.lightened(0.1), 5, 3)
				_:
					_grown(m, what, base, yaw, st == 3, leaf, fruit, rng)
	return Shapes.finish(m)


func _grown(m: SurfaceTool, what: String, base: Vector3, yaw: float, ripe_now: bool, leaf: Color, fruit: Color, rng: RandomNumberGenerator) -> void:
	var grow := 1.0 if ripe_now else 0.6
	match what:
		"carrot":
			for i in 5:
				var a := yaw + i * TAU / 5.0
				Shapes.stick(m, base, base + Vector3(cos(a) * 0.1, 0.28 * grow, sin(a) * 0.1), 0.012, 0.006, leaf, 4)
			if ripe_now:
				Shapes.cyl(m, 0.035, 0.045, 0.06, Shapes.xf(base + Vector3(0, -0.01, 0)), fruit, 6)
		"potato":
			for i in 6:
				var a := yaw + i * TAU / 6.0
				var tip := base + Vector3(cos(a) * 0.16, 0.2 * grow, sin(a) * 0.16)
				Shapes.stick(m, base, tip, 0.015, 0.008, leaf, 4)
				Shapes.ball(m, 0.06 * grow, Shapes.xf(tip, Vector3.ZERO, Vector3(1.2, 0.5, 1.2)), leaf.lightened(0.08), 5, 3)
			if ripe_now:
				for i in 3:
					Shapes.ball(m, 0.025, Shapes.xf(base + Vector3(rng.randf_range(-0.1, 0.1), 0.24, rng.randf_range(-0.1, 0.1))), Color(0.95, 0.95, 0.9), 4, 2)
		"corn":
			var top := base + Vector3(0, 1.4 * grow, 0)
			Shapes.stick(m, base, top, 0.028, 0.015, leaf.darkened(0.05), 5)
			for i in 4:
				var a := yaw + i * 1.7
				var at := base.lerp(top, 0.25 + i * 0.17)
				Shapes.stick(m, at, at + Vector3(cos(a) * 0.3 * grow, 0.12, sin(a) * 0.3 * grow), 0.02, 0.004, leaf, 4)
			Shapes.stick(m, top, top + Vector3(0, 0.15, 0), 0.01, 0.003, Color(0.85, 0.75, 0.45), 4)
			if ripe_now:
				var cob := base.lerp(top, 0.55) + Vector3(cos(yaw) * 0.05, 0, sin(yaw) * 0.05)
				Shapes.ball(m, 0.045, Shapes.xf(cob, Vector3(0, 0, 0.4), Vector3(1.0, 2.6, 1.0)), fruit, 6, 4)
				Shapes.ball(m, 0.05, Shapes.xf(cob + Vector3(0, -0.04, 0), Vector3(0, 0, 0.4), Vector3(1.0, 2.0, 1.0)), leaf.lightened(0.2), 6, 4)
		"pumpkin":
			for i in 3:
				var a := yaw + i * 2.1
				var tip := base + Vector3(cos(a) * 0.22, 0.12 * grow, sin(a) * 0.22)
				Shapes.stick(m, base, tip, 0.012, 0.008, leaf.darkened(0.1), 4)
				Shapes.ball(m, 0.09 * grow, Shapes.xf(tip, Vector3.ZERO, Vector3(1.3, 0.35, 1.3)), leaf, 6, 3)
			if ripe_now:
				var pc := base + Vector3(cos(yaw + 1.0) * 0.08, 0.06, sin(yaw + 1.0) * 0.08)
				Shapes.ball(m, 0.15, Shapes.xf(pc, Vector3.ZERO, Vector3(1.15, 0.85, 1.15)), fruit, 9, 6, true)
				Shapes.stick(m, pc + Vector3(0, 0.12, 0), pc + Vector3(0.02, 0.18, 0), 0.015, 0.012, Color(0.35, 0.3, 0.15), 4)
