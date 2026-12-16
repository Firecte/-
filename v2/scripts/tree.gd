extends StaticBody3D
## 나무에서 가지를 꺾는다. 다 꺾으면 잠시 뒤 다시 자란다.

const MAX_BRANCHES := 4
const REGROW := 120.0
const RESIN_CHANCE := 0.2

var branches := MAX_BRANCHES
var regrow_timer := 0.0
var rng := RandomNumberGenerator.new()
var crown: MeshInstance3D


func _ready() -> void:
	add_to_group("tree")
	rng.seed = hash(global_position)
	var height := rng.randf_range(4.5, 7.5)
	var trunk := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.16
	cyl.bottom_radius = 0.28
	cyl.height = height
	cyl.radial_segments = 6
	trunk.mesh = cyl
	trunk.position.y = height * 0.5
	trunk.material_override = _mat(Color(0.30, 0.20, 0.14))
	add_child(trunk)
	crown = MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = rng.randf_range(1.4, 2.1)
	cone.height = height * 0.75
	cone.radial_segments = 7
	crown.mesh = cone
	crown.position.y = height * 0.72
	crown.material_override = _mat(Color(0.13, 0.27, 0.22).lerp(Color(0.32, 0.22, 0.12), rng.randf() * 0.35))
	add_child(crown)
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.35
	shape.height = height
	col.shape = shape
	col.position.y = height * 0.5
	add_child(col)


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.95
	return m


func _process(delta: float) -> void:
	if branches < MAX_BRANCHES:
		regrow_timer += delta
		if regrow_timer >= REGROW:
			regrow_timer = 0.0
			branches += 1
			_refresh()


func describe() -> String:
	return "나무 · 가지 %d/%d" % [branches, MAX_BRANCHES] if branches > 0 else "나무 · 가지가 자라는 중"


## 좌클릭. 꺾은 재료 이름을 돌려준다.
func harvest() -> String:
	if branches <= 0:
		return ""
	branches -= 1
	_refresh()
	return "resin" if rng.randf() < RESIN_CHANCE else "branch"


func _refresh() -> void:
	crown.scale = Vector3.ONE * (0.7 + 0.3 * branches / float(MAX_BRANCHES))
