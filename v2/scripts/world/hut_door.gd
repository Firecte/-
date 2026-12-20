extends StaticBody3D
## 2.16 오두막·집의 문. 바라보고 E로 열고 닫는다. 안쪽으로 돌아 열리고, 닫힌 문은 드나들 수 없다.
## LAN·온라인에서는 "door" 사건으로 모두의 화면에서 같이 열리고 닫힌다.

const OPEN_ANGLE := -1.45
const SPEED := 3.2

var cabin: Node
var open := false
var angle := 0.0


func _ready() -> void:
	add_to_group("door")
	var st := Shapes.begin()
	var w: float = cabin.DOOR_W - 0.06
	var h: float = cabin.DOOR_H - 0.04
	var wood := Color(0.5, 0.33, 0.2) if cabin.style == "wood" else Color("855536")
	var strap := Color(0.22, 0.17, 0.13)
	Shapes.box(st, Vector3(w, h, 0.08), Shapes.xf(Vector3(w * 0.5, h * 0.5, 0)), wood)
	for k in 4:
		var x := w * (k + 0.5) / 4.0
		Shapes.box(st, Vector3(0.015, h - 0.06, 0.085), Shapes.xf(Vector3(x + w / 8.0, h * 0.5, 0)), wood.darkened(0.25))
	for y in [0.35, h - 0.35]:
		Shapes.box(st, Vector3(w - 0.08, 0.1, 0.1), Shapes.xf(Vector3(w * 0.5, y, 0)), strap)
	# 손잡이(안팎)
	for z in [-0.07, 0.07]:
		Shapes.ball(st, 0.04, Shapes.xf(Vector3(w - 0.14, h * 0.48, z)), Color(0.8, 0.62, 0.3), 6, 4, true)
	var mi := MeshInstance3D.new()
	mi.mesh = Shapes.finish(st)
	mi.material_override = Shapes.material(0.9)
	mi.visibility_range_end = 300.0
	add_child(mi)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(w, h, 0.1)
	col.shape = box
	col.position = Vector3(w * 0.5, h * 0.5, 0)
	add_child(col)


func describe() -> String:
	return ("오두막 문" if cabin.style == "desert" else "집 문") + (" · 열림" if open else "")


func actions() -> Array[String]:
	return [Controls.hint("use", "문 닫기" if open else "문 열기")]


## 바라보고 E. 문간에 서 있으면 닫지 않는다(문에 끼이지 않게).
func toggle() -> bool:
	if open and _someone_in_doorway():
		cabin.world.state.note("문간에서 한 걸음 비켜야 문을 닫을 수 있어요")
		return false
	set_open(not open, true)
	return true


func set_open(v: bool, by_me: bool) -> void:
	if v == open:
		return
	open = v
	var w: Node = cabin.world
	w.sound.play_at(w, global_position + Vector3(0, 1.0, 0), "door_open" if open else "door_close", 0.0, 25.0)
	if by_me and w.net != null:
		var p := global_position
		w.net.event("door", {"at": [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)], "open": open})


func _someone_in_doorway() -> bool:
	var center: Vector3 = cabin.global_transform * Vector3(0, cabin.floor_y + 1.0, -cabin.HALF + cabin.WALL * 0.5)
	var p: Vector3 = cabin.world.player_position()
	if Vector2(p.x - center.x, p.z - center.z).length() < 1.25:
		var l: Vector3 = cabin.global_transform.affine_inverse() * p
		return absf(l.x) < cabin.DOOR_W * 0.5 + 0.35 and l.z > -cabin.HALF - 0.6 and l.z < -cabin.HALF + 1.6
	return false


func _process(delta: float) -> void:
	var want := OPEN_ANGLE if open else 0.0
	if angle != want:
		angle = move_toward(angle, want, delta * SPEED)
		rotation.y = angle
