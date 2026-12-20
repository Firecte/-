extends StaticBody3D
## 2.17 보관 상자. 짓기 창에서 놓고, 바라보고 {use}로 열어 가방의 물건을 넣고 뺀다.
## 12가지, 가지마다 99개까지. 쓰러져 가방을 잃어도 상자 안 물건은 남는다.
## 함께할 때는 방장의 상자가 기준이다: 참가자는 방장에게 넣기·빼기를 묻고, 바뀐 내용은 모두에게 간다.

var world: Node
var items := {}
## 방장의 답을 기다리는 중(두 번 누르지 않게)
var asking := false
var _lid: MeshInstance3D
var _open_t := 0.0


func _ready() -> void:
	add_to_group("chest")
	var st := Shapes.begin()
	var wood := Color(0.5, 0.34, 0.2)
	var band := Color(0.3, 0.2, 0.12)
	Shapes.box(st, Vector3(0.9, 0.48, 0.56), Shapes.xf(Vector3(0, 0.26, 0)), wood)
	for x in [-0.36, 0.0, 0.36]:
		Shapes.box(st, Vector3(0.06, 0.5, 0.58), Shapes.xf(Vector3(x, 0.26, 0)), band)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			Shapes.box(st, Vector3(0.08, 0.06, 0.08), Shapes.xf(Vector3(sx * 0.42, 0.03, sz * 0.25)), band.darkened(0.2))
	var body := MeshInstance3D.new()
	body.mesh = Shapes.finish(st)
	body.material_override = Shapes.material(0.9)
	body.visibility_range_end = 140.0
	add_child(body)
	var ls := Shapes.begin()
	Shapes.box(ls, Vector3(0.94, 0.12, 0.6), Shapes.xf(Vector3(0, 0.06, 0.3)), wood.lightened(0.06))
	Shapes.box(ls, Vector3(0.12, 0.12, 0.04), Shapes.xf(Vector3(0, 0.0, 0.61)), Color(0.75, 0.6, 0.3))
	_lid = MeshInstance3D.new()
	_lid.mesh = Shapes.finish(ls)
	_lid.material_override = Shapes.material(0.85)
	_lid.position = Vector3(0, 0.5, -0.3)
	_lid.visibility_range_end = 140.0
	add_child(_lid)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.94, 0.62, 0.6)
	col.shape = box
	col.position.y = 0.31
	add_child(col)


func kinds() -> int:
	var n := 0
	for k in items:
		if int(items[k]) > 0:
			n += 1
	return n


func describe() -> String:
	var n := kinds()
	return "보관 상자 · 비어 있음" if n == 0 else "보관 상자 · %d / %d가지" % [n, Building.CHEST_KINDS]


func actions() -> Array[String]:
	return [Controls.hint("use", "열기 (넣기·꺼내기)")]


## 뚜껑을 잠깐 연다(열 때마다)
func peek() -> void:
	_open_t = 1.2


func _process(delta: float) -> void:
	var want := -1.1 if _open_t > 0.0 else 0.0
	_open_t = maxf(0.0, _open_t - delta)
	if world != null and world.menu != null and world.menu.current == "chest" and world.menu.chest_node == self:
		want = -1.1
	_lid.rotation.x = lerpf(_lid.rotation.x, want, minf(1.0, delta * 8.0))


## 상자 안 물건을 정리된 값으로 바꾼다(저장·방장에게서 받은 값)
func set_items(d: Variant) -> void:
	items = {}
	if not d is Dictionary:
		return
	for id in d:
		var k := str(id)
		var n := clampi(int(d[id]), 0, Building.CHEST_STACK)
		if Items.DATA.has(k) and n > 0 and items.size() < Building.CHEST_KINDS:
			items[k] = n


## 넣기(방장이나 혼자일 때 바로). 실제로 넣은 수.
func put(id: String, n: int) -> int:
	var room := Building.chest_room(items, id, n)
	if room > 0:
		items[id] = int(items.get(id, 0)) + room
	return room


## 꺼내기. 실제로 꺼낸 수.
func take(id: String, n: int) -> int:
	var have := int(items.get(id, 0))
	var got := clampi(n, 0, have)
	if got <= 0:
		return 0
	if have - got <= 0:
		items.erase(id)
	else:
		items[id] = have - got
	return got
