class_name AnimalBodies
extends RefCounted
## 2.16에 들어온 짐승의 모양: 벌꿀오소리, 거북이, 말, 코끼리, 아르마딜로.
## animal.gd의 _part/_pivot/_leg로 조각을 붙인다. 모두 -Z 쪽을 바라본다.
## 다리는 [앞왼, 앞오, 뒤왼, 뒤오] 순서로 넣어야 animal.gd의 걸음(대각선 짝)이 맞는다.


static func build(a: Node, kind: String) -> void:
	match kind:
		"badger":
			_badger(a)
		"turtle":
			_turtle(a)
		"horse":
			_horse(a)
		"elephant":
			_elephant(a)
		"armadillo":
			_armadillo(a)


## 거북이는 머리와 다리를 등딱지 속으로, 아르마딜로는 몸을 공처럼 만다. pose 0~1.
static func curl(a: Node, pose: float) -> void:
	if pose <= 0.0 and not a.has_meta("curled"):
		return
	if pose <= 0.0:
		a.remove_meta("curled")
	else:
		a.set_meta("curled", true)
	var legs: Array = a.legs
	match a.kind:
		"turtle":
			a.head_node.position.z = lerpf(-0.36, -0.2, pose)
			a.head_node.scale = Vector3.ONE * lerpf(1.0, 0.55, pose)
			for l in legs:
				(l as Node3D).scale = Vector3(1.0, lerpf(1.0, 0.3, pose), 1.0)
			a.rig.position.y -= 0.08 * pose
		"armadillo":
			var hide := maxf(0.02, 1.0 - pose)
			a.head_node.scale = Vector3.ONE * hide
			if a.tail != null:
				a.tail.scale = Vector3.ONE * hide
			for l in legs:
				(l as Node3D).scale = Vector3(1.0, maxf(0.05, 1.0 - pose), 1.0)
			a.body_node.scale = Vector3(1.0 + 0.12 * pose, 1.0 + 0.5 * pose, 1.0 - 0.42 * pose)
			a.body_node.rotation.x = sin(a.t * 3.0) * 0.06 * pose
			a.rig.position.y -= 0.02 * pose


static func _badger(a: Node) -> void:
	var black := Color(0.09, 0.08, 0.08)
	var mantle := Color(0.8, 0.79, 0.74).lerp(Color(0.66, 0.64, 0.58), a.rng.randf())
	a.body_node = a._pivot(a.rig, Vector3(0, 0.27, 0))
	var st := Shapes.begin()
	Shapes.ball(st, 0.19, Shapes.xf(Vector3(0, 0, 0.02), Vector3.ZERO, Vector3(1.08, 0.86, 2.1)), black, 10, 6, true)
	# 머리부터 꼬리까지 덮은 은회색 등털
	Shapes.ball(st, 0.185, Shapes.xf(Vector3(0, 0.065, 0.02), Vector3.ZERO, Vector3(1.0, 0.6, 2.02)), mantle, 10, 6, true)
	a._part(a.body_node, Shapes.finish(st), Vector3.ZERO)
	a.head_node = a._pivot(a.body_node, Vector3(0, 0.02, -0.37))
	var hs := Shapes.begin()
	Shapes.ball(hs, 0.11, Shapes.xf(Vector3(0, 0, -0.04), Vector3(0.1, 0, 0), Vector3(0.95, 0.85, 1.25)), black, 8, 5, true)
	Shapes.ball(hs, 0.106, Shapes.xf(Vector3(0, 0.04, -0.01), Vector3.ZERO, Vector3(0.97, 0.58, 1.2)), mantle, 8, 5, true)
	Shapes.stick(hs, Vector3(0, -0.02, -0.12), Vector3(0, -0.035, -0.21), 0.05, 0.03, black, 6)
	Shapes.ball(hs, 0.02, Shapes.xf(Vector3(0, -0.03, -0.215)), Color(0.02, 0.02, 0.02), 5, 3, true)
	for side in [-1.0, 1.0]:
		Shapes.ball(hs, 0.014, Shapes.xf(Vector3(0.055 * side, 0.0, -0.12)), Color(0.35, 0.22, 0.12), 5, 3, true)
		# 드러난 이빨
		Shapes.box(hs, Vector3(0.012, 0.025, 0.012), Shapes.xf(Vector3(0.02 * side, -0.06, -0.19)), Color(0.95, 0.93, 0.85))
	a._part(a.head_node, Shapes.finish(hs), Vector3.ZERO)
	a.tail = a._pivot(a.body_node, Vector3(0, 0.06, 0.4))
	var ts := Shapes.begin()
	Shapes.stick(ts, Vector3.ZERO, Vector3(0, 0.02, 0.15), 0.04, 0.015, mantle.darkened(0.3), 5)
	a._part(a.tail, Shapes.finish(ts), Vector3.ZERO)
	for z in [-0.22, 0.24]:
		for side in [-1.0, 1.0]:
			a._leg(a.rig, Vector3(0.13 * side, 0.2, z), 0.2, 0.05, 0.042, black, Color(0.78, 0.74, 0.66))


static func _turtle(a: Node) -> void:
	var shell := Color(0.34, 0.31, 0.17).lerp(Color(0.27, 0.24, 0.15), a.rng.randf())
	var scute := shell.darkened(0.3)
	var skin := Color(0.47, 0.5, 0.33).lerp(Color(0.4, 0.42, 0.3), a.rng.randf())
	a.body_node = a._pivot(a.rig, Vector3(0, 0.16, 0))
	var st := Shapes.begin()
	Shapes.ball(st, 0.3, Shapes.xf(Vector3(0, 0.02, 0), Vector3.ZERO, Vector3(1.0, 0.52, 1.25)), shell, 12, 6, true)
	Shapes.ball(st, 0.31, Shapes.xf(Vector3(0, -0.02, 0), Vector3.ZERO, Vector3(1.03, 0.17, 1.28)), shell.darkened(0.12), 12, 4, true)
	Shapes.ball(st, 0.28, Shapes.xf(Vector3(0, -0.05, 0), Vector3.ZERO, Vector3(0.95, 0.14, 1.2)), Color(0.78, 0.7, 0.48), 10, 4, true)
	# 등딱지 무늬(비늘판)
	for c in [Vector2(0, -0.15), Vector2(0, 0.05), Vector2(0, 0.24), Vector2(0.15, -0.07), Vector2(-0.15, -0.07), Vector2(0.15, 0.15), Vector2(-0.15, 0.15)]:
		var k := 1.0 - pow(c.x / 0.3, 2) - pow(c.y / 0.375, 2)
		var y := 0.02 + 0.156 * sqrt(maxf(k, 0.0))
		Shapes.ball(st, 0.075, Shapes.xf(Vector3(c.x, y - 0.005, c.y), Vector3(-c.y * 1.2, 0, c.x * 1.6), Vector3(1.0, 0.28, 1.0)), scute, 7, 3, true)
	a._part(a.body_node, Shapes.finish(st), Vector3.ZERO)
	a.head_node = a._pivot(a.body_node, Vector3(0, 0.0, -0.36))
	var hs := Shapes.begin()
	Shapes.stick(hs, Vector3(0, 0, 0.06), Vector3(0, 0.02, -0.05), 0.045, 0.042, skin, 6)
	Shapes.ball(hs, 0.07, Shapes.xf(Vector3(0, 0.025, -0.09), Vector3.ZERO, Vector3(0.9, 0.85, 1.3)), skin, 8, 5, true)
	for side in [-1.0, 1.0]:
		Shapes.ball(hs, 0.012, Shapes.xf(Vector3(0.042 * side, 0.05, -0.13)), Color(0.05, 0.05, 0.04), 5, 3, true)
	a._part(a.head_node, Shapes.finish(hs), Vector3.ZERO)
	a.tail = a._pivot(a.body_node, Vector3(0, -0.02, 0.37))
	var ts := Shapes.begin()
	Shapes.stick(ts, Vector3.ZERO, Vector3(0, -0.02, 0.08), 0.025, 0.006, skin, 5)
	a._part(a.tail, Shapes.finish(ts), Vector3.ZERO)
	for z in [-0.2, 0.2]:
		for side in [-1.0, 1.0]:
			a._leg(a.rig, Vector3(0.21 * side, 0.12, z), 0.12, 0.05, 0.045, skin, skin.darkened(0.25))


static func _horse(a: Node) -> void:
	var coats := [Color(0.45, 0.27, 0.15), Color(0.3, 0.19, 0.11), Color(0.68, 0.66, 0.62), Color(0.14, 0.12, 0.11), Color(0.76, 0.6, 0.4)]
	var coat: Color = coats[a.rng.randi() % coats.size()]
	var mane := coat.darkened(0.6) if coat.get_luminance() > 0.2 else Color(0.08, 0.07, 0.07)
	if coat.get_luminance() > 0.55:
		mane = Color(0.9, 0.88, 0.84)
	a.body_node = a._pivot(a.rig, Vector3(0, 1.22, 0))
	var st := Shapes.begin()
	Shapes.ball(st, 0.37, Shapes.xf(Vector3(0, 0, 0.02), Vector3.ZERO, Vector3(0.95, 1.0, 2.15)), coat, 10, 6, true)
	Shapes.ball(st, 0.33, Shapes.xf(Vector3(0, 0.03, -0.5), Vector3.ZERO, Vector3(0.95, 1.05, 1.0)), coat, 9, 6, true)
	Shapes.ball(st, 0.34, Shapes.xf(Vector3(0, 0.05, 0.5)), coat, 9, 6, true)
	a._part(a.body_node, Shapes.finish(st), Vector3.ZERO)
	var neck: Node3D = a._pivot(a.body_node, Vector3(0, 0.16, -0.62))
	var ns := Shapes.begin()
	Shapes.stick(ns, Vector3.ZERO, Vector3(0, 0.55, -0.28), 0.17, 0.11, coat, 8)
	for k in 8:
		var u := k / 7.0
		var at := Vector3(0, 0.12, 0.08).lerp(Vector3(0, 0.64, -0.2), u)
		Shapes.box(ns, Vector3(0.05, 0.16, 0.11), Shapes.xf(at, Vector3(-0.45, 0, 0)), mane)
	a._part(neck, Shapes.finish(ns), Vector3.ZERO)
	neck.rotation.x = -0.12
	a.head_node = a._pivot(neck, Vector3(0, 0.58, -0.3))
	var hs := Shapes.begin()
	Shapes.ball(hs, 0.12, Shapes.xf(Vector3(0, 0, -0.02), Vector3.ZERO, Vector3(0.85, 1.0, 1.1)), coat, 8, 5, true)
	Shapes.stick(hs, Vector3(0, -0.02, -0.04), Vector3(0, -0.2, -0.4), 0.1, 0.075, coat, 8)
	Shapes.ball(hs, 0.08, Shapes.xf(Vector3(0, -0.21, -0.42), Vector3.ZERO, Vector3(1.0, 0.95, 1.1)), coat.darkened(0.25), 7, 4, true)
	for side in [-1.0, 1.0]:
		Shapes.ball(hs, 0.02, Shapes.xf(Vector3(0.085 * side, 0.0, -0.1)), Color(0.04, 0.03, 0.03), 5, 3, true)
		Shapes.ball(hs, 0.015, Shapes.xf(Vector3(0.035 * side, -0.22, -0.5)), Color(0.05, 0.04, 0.04), 4, 2, true)
	# 앞머리 갈기
	Shapes.box(hs, Vector3(0.06, 0.1, 0.12), Shapes.xf(Vector3(0, 0.1, -0.05), Vector3(0.6, 0, 0)), mane)
	a._part(a.head_node, Shapes.finish(hs), Vector3.ZERO)
	for side in [-1.0, 1.0]:
		var ear: Node3D = a._pivot(a.head_node, Vector3(0.06 * side, 0.09, 0.03))
		var es := Shapes.begin()
		Shapes.stick(es, Vector3.ZERO, Vector3(0.01 * side, 0.13, 0.02), 0.03, 0.006, coat, 5)
		a._part(ear, Shapes.finish(es), Vector3.ZERO)
		a.ears.append(ear)
	a.tail = a._pivot(a.body_node, Vector3(0, 0.2, 0.78))
	var ts := Shapes.begin()
	Shapes.stick(ts, Vector3.ZERO, Vector3(0, -0.22, 0.22), 0.06, 0.05, mane, 6)
	Shapes.stick(ts, Vector3(0, -0.22, 0.22), Vector3(0, -0.72, 0.3), 0.055, 0.02, mane, 6)
	a._part(a.tail, Shapes.finish(ts), Vector3.ZERO)
	var socks: bool = a.rng.randf() < 0.35
	for z in [-0.5, 0.52]:
		for side in [-1.0, 1.0]:
			var leg_col := coat
			a._leg(a.rig, Vector3(0.18 * side, 1.1, z), 1.08, 0.095 if z > 0 else 0.085, 0.05, leg_col,
				Color(0.85, 0.83, 0.78) if socks else Color(0.12, 0.1, 0.09))


static func _elephant(a: Node) -> void:
	var grey := Color(0.5, 0.48, 0.46).lerp(Color(0.43, 0.4, 0.38), a.rng.randf())
	var ivory := Color(0.93, 0.9, 0.8)
	a.body_node = a._pivot(a.rig, Vector3(0, 1.95, 0))
	var st := Shapes.begin()
	Shapes.ball(st, 0.95, Shapes.xf(Vector3(0, 0, 0.1), Vector3.ZERO, Vector3(0.95, 0.98, 1.42)), grey, 12, 8, true)
	Shapes.ball(st, 0.7, Shapes.xf(Vector3(0, 0.36, -0.25), Vector3.ZERO, Vector3(1.0, 0.6, 1.25)), grey.darkened(0.04), 10, 6, true)
	a._part(a.body_node, Shapes.finish(st), Vector3.ZERO)
	a.head_node = a._pivot(a.body_node, Vector3(0, 0.32, -1.22))
	var hs := Shapes.begin()
	Shapes.ball(hs, 0.56, Shapes.xf(Vector3(0, 0, -0.1), Vector3.ZERO, Vector3(0.95, 1.02, 0.92)), grey, 10, 7, true)
	for side in [-1.0, 1.0]:
		Shapes.ball(hs, 0.04, Shapes.xf(Vector3(0.38 * side, 0.04, -0.38)), Color(0.08, 0.06, 0.05), 5, 3, true)
		if a.size >= 1.0:
			Shapes.stick(hs, Vector3(0.2 * side, -0.36, -0.42), Vector3(0.25 * side, -0.72, -0.92), 0.065, 0.04, ivory, 7)
			Shapes.stick(hs, Vector3(0.25 * side, -0.72, -0.92), Vector3(0.22 * side, -0.62, -1.14), 0.04, 0.012, ivory, 6)
	a._part(a.head_node, Shapes.finish(hs), Vector3.ZERO)
	a.trunk = a._pivot(a.head_node, Vector3(0, -0.12, -0.58))
	var tr := Shapes.begin()
	var pts := [Vector3.ZERO, Vector3(0, -0.45, -0.16), Vector3(0, -0.95, -0.13), Vector3(0, -1.32, -0.03), Vector3(0, -1.5, -0.13)]
	var rad := [0.21, 0.16, 0.12, 0.09, 0.07]
	for i in pts.size() - 1:
		Shapes.stick(tr, pts[i], pts[i + 1], rad[i], rad[i + 1], grey.darkened(0.03 * i), 8)
	Shapes.ball(tr, 0.075, Shapes.xf(pts[4]), grey.darkened(0.12), 6, 4, true)
	a._part(a.trunk, Shapes.finish(tr), Vector3.ZERO)
	for side in [-1.0, 1.0]:
		var ear: Node3D = a._pivot(a.head_node, Vector3(0.42 * side, 0.1, 0.02))
		var es := Shapes.begin()
		Shapes.ball(es, 0.5, Shapes.xf(Vector3(0.04 * side, -0.16, 0.26), Vector3.ZERO, Vector3(0.12, 1.0, 0.85)), grey.lightened(0.04), 10, 6, true)
		Shapes.ball(es, 0.4, Shapes.xf(Vector3(0.0, -0.16, 0.24), Vector3.ZERO, Vector3(0.1, 0.95, 0.8)), Color(0.62, 0.5, 0.48), 9, 5, true)
		a._part(ear, Shapes.finish(es), Vector3.ZERO)
		a.ears.append(ear)
	a.tail = a._pivot(a.body_node, Vector3(0, 0.15, 1.42))
	var ts := Shapes.begin()
	Shapes.stick(ts, Vector3.ZERO, Vector3(0, -0.85, 0.15), 0.05, 0.03, grey, 5)
	Shapes.ball(ts, 0.06, Shapes.xf(Vector3(0, -0.9, 0.16), Vector3.ZERO, Vector3(0.8, 1.6, 0.8)), Color(0.15, 0.13, 0.12), 5, 3, true)
	a._part(a.tail, Shapes.finish(ts), Vector3.ZERO)
	for z in [-0.75, 0.85]:
		for side in [-1.0, 1.0]:
			a._leg(a.rig, Vector3(0.5 * side, 1.4, z), 1.4, 0.27, 0.23, grey, grey.lightened(0.3))


static func _armadillo(a: Node) -> void:
	var shell := Color(0.6, 0.52, 0.42).lerp(Color(0.54, 0.5, 0.45), a.rng.randf())
	var band := shell.darkened(0.25)
	var skin := Color(0.74, 0.62, 0.55)
	a.body_node = a._pivot(a.rig, Vector3(0, 0.19, 0))
	var st := Shapes.begin()
	Shapes.ball(st, 0.16, Shapes.xf(Vector3(0, 0.01, 0), Vector3.ZERO, Vector3(1.0, 0.92, 1.75)), shell, 10, 6, true)
	for k in 6:
		var z := -0.16 + k * 0.065
		var s := sqrt(maxf(0.0, 1.0 - pow(z / 0.28, 2)))
		Shapes.ball(st, 0.163, Shapes.xf(Vector3(0, 0.012, z), Vector3.ZERO, Vector3(1.02 * s, 0.93 * s, 0.12)), band, 10, 4, true)
	Shapes.ball(st, 0.13, Shapes.xf(Vector3(0, -0.05, 0), Vector3.ZERO, Vector3(0.9, 0.6, 1.6)), skin, 8, 4, true)
	a._part(a.body_node, Shapes.finish(st), Vector3.ZERO)
	a.head_node = a._pivot(a.body_node, Vector3(0, -0.01, -0.27))
	var hs := Shapes.begin()
	Shapes.stick(hs, Vector3.ZERO, Vector3(0, -0.05, -0.16), 0.055, 0.018, skin.darkened(0.08), 6)
	Shapes.ball(hs, 0.055, Shapes.xf(Vector3(0, 0.02, -0.03), Vector3.ZERO, Vector3(1.0, 0.7, 1.3)), shell, 7, 4, true)
	for side in [-1.0, 1.0]:
		Shapes.ball(hs, 0.025, Shapes.xf(Vector3(0.035 * side, 0.065, 0.01), Vector3.ZERO, Vector3(0.5, 1.4, 0.3)), skin, 5, 3, true)
		Shapes.ball(hs, 0.008, Shapes.xf(Vector3(0.038 * side, 0.02, -0.07)), Color(0.04, 0.03, 0.03), 4, 2, true)
	a._part(a.head_node, Shapes.finish(hs), Vector3.ZERO)
	a.tail = a._pivot(a.body_node, Vector3(0, 0.0, 0.27))
	var ts := Shapes.begin()
	Shapes.stick(ts, Vector3.ZERO, Vector3(0, -0.09, 0.22), 0.035, 0.008, band, 6)
	a._part(a.tail, Shapes.finish(ts), Vector3.ZERO)
	for z in [-0.12, 0.13]:
		for side in [-1.0, 1.0]:
			a._leg(a.rig, Vector3(0.09 * side, 0.12, z), 0.12, 0.028, 0.024, skin, Color(0.3, 0.25, 0.2))
