class_name Fx
extends RefCounted
## 입자 효과 모음: 불꽃, 불티, 연기, 타격 먼지, 서리, 물보라.
## 재질과 곡선은 한 번만 만들어 모든 효과가 공유한다.

static var _flame_mat: ShaderMaterial
static var _smoke_mat: ShaderMaterial
static var _quad: QuadMesh
static var _cache := {}


static func flame_material() -> ShaderMaterial:
	if _flame_mat == null:
		_flame_mat = ShaderMaterial.new()
		_flame_mat.shader = load("res://shaders/flame.gdshader")
	return _flame_mat


static func smoke_material() -> ShaderMaterial:
	if _smoke_mat == null:
		_smoke_mat = ShaderMaterial.new()
		_smoke_mat.shader = load("res://shaders/smoke.gdshader")
	return _smoke_mat


static func quad(material: Material) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	q.material = material
	return q


static func gradient(stops: Array) -> GradientTexture1D:
	var g := Gradient.new()
	var offsets := PackedFloat32Array()
	var colors := PackedColorArray()
	for s in stops:
		offsets.append(s[0])
		colors.append(s[1])
	g.offsets = offsets
	g.colors = colors
	var tex := GradientTexture1D.new()
	tex.gradient = g
	return tex


static func curve(points: Array) -> CurveTexture:
	var c := Curve.new()
	for p in points:
		c.add_point(Vector2(p[0], p[1]))
	var tex := CurveTexture.new()
	tex.curve = c
	return tex


static func _process(key: String, build: Callable) -> ParticleProcessMaterial:
	if not _cache.has(key):
		_cache[key] = build.call()
	return _cache[key]


static func _particles(amount: int, lifetime: float, process: ParticleProcessMaterial, mesh: Mesh) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = lifetime
	p.process_material = process
	p.draw_pass_1 = mesh
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 8, 6))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


static func flame(size: float = 1.0) -> GPUParticles3D:
	var pm := _process("flame", func():
		var m := ParticleProcessMaterial.new()
		m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		m.emission_sphere_radius = 0.22
		m.direction = Vector3.UP
		m.spread = 12.0
		m.initial_velocity_min = 0.5
		m.initial_velocity_max = 1.1
		m.gravity = Vector3(0, 0.9, 0)
		m.damping_min = 0.4
		m.damping_max = 0.9
		m.scale_min = 0.45
		m.scale_max = 0.8
		m.scale_curve = curve([[0.0, 0.6], [0.25, 1.0], [1.0, 0.1]])
		# 아래는 노란 속불, 위로 갈수록 붉게 식는다. 겹쳐 더해져도 하얗게 바래지 않도록 채도를 높게 둔다.
		m.color_ramp = gradient([[0.0, Color(1.0, 0.68, 0.26, 0.9)], [0.3, Color(1.0, 0.42, 0.08, 0.85)],
			[0.7, Color(0.8, 0.15, 0.03, 0.45)], [1.0, Color(0.25, 0.04, 0.01, 0.0)]])
		m.turbulence_enabled = true
		m.turbulence_noise_strength = 0.6
		m.turbulence_noise_scale = 2.0
		return m)
	# 작은 불일수록 입자 수를 줄여, 좁은 곳에 겹쳐 쌓여 하얗게 뜨지 않게 한다.
	var p := _particles(clampi(int(round(44.0 * size)), 6, 48), 0.9, pm, quad(flame_material()))
	p.scale = Vector3.ONE * size
	p.set_instance_shader_parameter("strength", clampf(0.45 + 0.55 * size, 0.5, 1.0))
	return p


static func sparks(size: float = 1.0) -> GPUParticles3D:
	var pm := _process("sparks", func():
		var m := ParticleProcessMaterial.new()
		m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		m.emission_sphere_radius = 0.25
		m.direction = Vector3.UP
		m.spread = 30.0
		m.initial_velocity_min = 1.2
		m.initial_velocity_max = 2.6
		m.gravity = Vector3(0, 0.4, 0)
		m.scale_min = 0.05
		m.scale_max = 0.1
		m.color_ramp = gradient([[0.0, Color(1.0, 0.85, 0.45, 1.0)], [0.7, Color(1.0, 0.4, 0.1, 0.8)], [1.0, Color(0.6, 0.1, 0.0, 0.0)]])
		m.turbulence_enabled = true
		m.turbulence_noise_strength = 1.6
		m.turbulence_noise_scale = 1.4
		return m)
	var p := _particles(16, 1.8, pm, quad(flame_material()))
	p.scale = Vector3.ONE * size
	return p


static func smoke(size: float = 1.0) -> GPUParticles3D:
	var pm := _process("smoke", func():
		var m := ParticleProcessMaterial.new()
		m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		m.emission_sphere_radius = 0.2
		m.direction = Vector3.UP
		m.spread = 10.0
		m.initial_velocity_min = 0.5
		m.initial_velocity_max = 0.8
		m.gravity = Vector3(0.15, 0.25, 0.05)
		m.scale_min = 0.6
		m.scale_max = 1.0
		m.scale_curve = curve([[0.0, 0.4], [1.0, 2.6]])
		m.color_ramp = gradient([[0.0, Color(0.3, 0.28, 0.27, 0.0)], [0.2, Color(0.32, 0.3, 0.29, 0.35)], [1.0, Color(0.4, 0.4, 0.42, 0.0)]])
		return m)
	var p := _particles(14, 4.0, pm, quad(smoke_material()))
	p.position.y = 1.0
	p.scale = Vector3.ONE * size
	p.visibility_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 12, 8))
	return p


## 한 번 터지는 효과. 끝나면 스스로 사라진다.
static func burst(parent: Node, at: Vector3, kind: String) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var pm := _process("burst_" + kind, func():
		var m := ParticleProcessMaterial.new()
		m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		m.emission_sphere_radius = 0.15
		m.direction = Vector3.UP
		m.spread = 70.0
		m.initial_velocity_min = 1.0
		m.initial_velocity_max = 2.8
		m.gravity = Vector3(0, -4.0, 0)
		m.scale_min = 0.06
		m.scale_max = 0.14
		match kind:
			"wood":
				m.color_ramp = gradient([[0.0, Color(0.7, 0.5, 0.3, 1.0)], [1.0, Color(0.4, 0.3, 0.2, 0.0)]])
			"leaf":
				m.color_ramp = gradient([[0.0, Color(0.5, 0.7, 0.3, 1.0)], [1.0, Color(0.9, 0.5, 0.2, 0.0)]])
				m.gravity = Vector3(0, -1.2, 0)
			"fur":
				m.color_ramp = gradient([[0.0, Color(0.95, 0.9, 0.82, 1.0)], [1.0, Color(0.7, 0.6, 0.5, 0.0)]])
				m.gravity = Vector3(0, -1.5, 0)
			"frost":
				m.color_ramp = gradient([[0.0, Color(0.75, 0.92, 1.0, 1.0)], [1.0, Color(0.4, 0.6, 1.0, 0.0)]])
				m.gravity = Vector3(0, 0.6, 0)
			"splash":
				m.color_ramp = gradient([[0.0, Color(0.75, 0.9, 1.0, 0.9)], [1.0, Color(0.4, 0.6, 0.7, 0.0)]])
				m.gravity = Vector3(0, -6.0, 0)
				m.initial_velocity_min = 1.5
				m.initial_velocity_max = 3.0
				m.spread = 35.0
			"dust":
				m.color_ramp = gradient([[0.0, Color(0.62, 0.56, 0.46, 0.7)], [1.0, Color(0.5, 0.46, 0.4, 0.0)]])
				m.gravity = Vector3(0, 0.3, 0)
				m.emission_sphere_radius = 0.8
				m.initial_velocity_min = 0.6
				m.initial_velocity_max = 2.0
				m.scale_min = 0.5
				m.scale_max = 1.2
			"sand":
				m.color_ramp = gradient([[0.0, Color(0.9, 0.72, 0.5, 0.8)], [1.0, Color(0.8, 0.6, 0.4, 0.0)]])
				m.gravity = Vector3(0, -2.0, 0)
			"rock":
				m.color_ramp = gradient([[0.0, Color(0.62, 0.6, 0.56, 1.0)], [1.0, Color(0.4, 0.4, 0.38, 0.0)]])
				m.gravity = Vector3(0, -7.0, 0)
				m.initial_velocity_min = 1.5
				m.initial_velocity_max = 3.5
			"feather":
				m.color_ramp = gradient([[0.0, Color(0.3, 0.28, 0.3, 1.0)], [1.0, Color(0.5, 0.48, 0.45, 0.0)]])
				m.gravity = Vector3(0, -0.6, 0)
				m.initial_velocity_max = 1.6
			"gunsmoke":
				m.color_ramp = gradient([[0.0, Color(0.8, 0.78, 0.74, 0.7)], [1.0, Color(0.6, 0.6, 0.6, 0.0)]])
				m.gravity = Vector3(0, 0.5, 0)
				m.direction = Vector3(0, 0.2, -1)
				m.spread = 25.0
				m.scale_min = 0.25
				m.scale_max = 0.6
			"ash":
				m.color_ramp = gradient([[0.0, Color(0.3, 0.28, 0.27, 0.9)], [1.0, Color(0.15, 0.14, 0.14, 0.0)]])
				m.gravity = Vector3(0, 0.8, 0)
				m.scale_min = 0.12
				m.scale_max = 0.3
			_:
				m.color_ramp = gradient([[0.0, Color(1.0, 0.85, 0.45, 1.0)], [1.0, Color(1.0, 0.3, 0.05, 0.0)]])
				m.gravity = Vector3(0, 1.0, 0)
		return m)
	var p := _particles(18, 0.9, pm, quad(flame_material() if kind in ["ember", "frost", "spark"] else smoke_material()))
	p.one_shot = true
	p.explosiveness = 0.95
	p.emitting = true
	parent.add_child(p)
	p.global_position = at
	p.get_tree().create_timer(p.lifetime + 0.3).timeout.connect(p.queue_free)
