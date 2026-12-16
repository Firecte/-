extends Node3D
## 불꽃풀 군락. 밤이면 꽃망울이 은은히 빛나고, 해 질 녘부터 불티나비가 모여든다.

const MAX_MOTHS := 3
const FLY_RADIUS := 3.2

var world: Node
var rng := RandomNumberGenerator.new()
var bloom_mat: StandardMaterial3D
var spawn_timer := 0.0
var moths: Array[Node3D] = []
var t := 0.0

static var _stem_mesh: Mesh
static var _bud_mesh: Mesh
static var _stem_mat: StandardMaterial3D


func _ready() -> void:
	add_to_group("moth_patch")
	rng.seed = hash(global_position)
	if _stem_mesh == null:
		var s := CylinderMesh.new()
		s.top_radius = 0.012
		s.bottom_radius = 0.02
		s.height = 0.5
		s.radial_segments = 4
		_stem_mesh = s
		var b := SphereMesh.new()
		b.radius = 0.06
		b.height = 0.14
		b.radial_segments = 6
		b.rings = 3
		_bud_mesh = b
		_stem_mat = StandardMaterial3D.new()
		_stem_mat.albedo_color = Color(0.2, 0.35, 0.18)
	bloom_mat = StandardMaterial3D.new()
	bloom_mat.albedo_color = Color(0.9, 0.35, 0.12)
	bloom_mat.emission_enabled = true
	bloom_mat.emission = Color(1.0, 0.45, 0.15)
	for i in 14:
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.1, 1.4)
		var h := rng.randf_range(0.35, 0.65)
		var base := Vector3(cos(a) * r, 0, sin(a) * r)
		var stem := MeshInstance3D.new()
		stem.mesh = _stem_mesh
		stem.material_override = _stem_mat
		stem.position = base + Vector3(0, h * 0.5, 0)
		stem.scale = Vector3(1, h / 0.5, 1)
		stem.rotation = Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2))
		add_child(stem)
		var bud := MeshInstance3D.new()
		bud.mesh = _bud_mesh
		bud.material_override = bloom_mat
		bud.position = base + Vector3(0, h, 0)
		add_child(bud)


func _process(delta: float) -> void:
	t += delta
	var d: float = world.state.daylight()
	bloom_mat.emission_energy_multiplier = lerpf(2.6, 0.2, d) * (0.85 + 0.15 * sin(t * 2.0))
	moths = moths.filter(func(m): return is_instance_valid(m))
	if d < 0.5:
		spawn_timer -= delta
		if spawn_timer <= 0.0 and moths.size() < MAX_MOTHS:
			spawn_timer = rng.randf_range(4.0, 9.0)
			var m := Node3D.new()
			m.set_script(load("res://scripts/actors/moth.gd"))
			m.patch = self
			m.golden = rng.randf() < MothRules.GOLDEN_CHANCE
			m.seed_value = rng.randi()
			world.add_child(m)
			m.global_position = global_position + Vector3(rng.randf_range(-1, 1), 0.8, rng.randf_range(-1, 1))
			moths.append(m)
