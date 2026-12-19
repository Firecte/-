class_name Twigs
extends RefCounted
## 나무 줄기에 실제로 달린 곁가지 (2.14, 사용자 요청).
## 나무마다 0~3개가 무작위로 달려 있고(같은 숲 시드면 늘 같다), 맨손으로 하나씩 꺾어야 나뭇가지를 얻는다.
## 꺾은 자리는 비고, 하루가 지나면 하나씩 다시 난다. 숲(forest.gd)이 칸마다 MultiMesh로 그린다.

const MAX := 3
## 자리마다 줄기에서의 높이(나무 크기 1일 때, m). 손이 닿는 높이에 단다.
const HEIGHTS := [1.02, 1.3, 1.58]
const BARK := [Color(0.36, 0.25, 0.18), Color(0.38, 0.27, 0.19), Color(0.24, 0.19, 0.16)]
## 잎 꼭짓점은 알파 0으로 표시해 셰이더가 나무의 잎 색을 입힌다.
const LEAF_MARK := Color(1, 1, 1, 0)

static var _meshes: Array[ArrayMesh] = []
static var _mat: ShaderMaterial


## 나무 한 그루에 달린 가지 수(0~3). 숲 시드와 나무 번호로 정해 저장·LAN에서도 같다.
static func count_for(i: int, world_seed: int) -> int:
	var r := RandomNumberGenerator.new()
	r.seed = hash(Vector3i(i, world_seed, 23))
	return r.randi_range(0, MAX)


## k번째 가지의 나무 기준 자리(나무의 회전·크기를 곱하기 전). 가지는 +X 쪽으로 뻗는다.
static func slot(i: int, world_seed: int, k: int, kind: int) -> Transform3D:
	var r := RandomNumberGenerator.new()
	r.seed = hash(Vector3i(i, world_seed, 31 + k))
	var base := float(hash(Vector2i(i, world_seed)) % 628) / 100.0
	var a := base + k * 2.2 + r.randf_range(-0.35, 0.35)
	var h: float = HEIGHTS[k] + r.randf_range(-0.07, 0.07)
	var tilt := r.randf_range(0.32, 0.62)
	var length := r.randf_range(0.85, 1.1)
	var trunk: Vector3 = [Vector3(0.26, 0.12, 6.0), Vector3(0.24, 0.13, 4.4), Vector3(0.3, 0.1, 5.2)][kind]
	var radius := lerpf(trunk.x, trunk.y, h / trunk.z)
	var turn := Basis(Vector3.UP, a)
	var b := turn * Basis(Vector3(0, 0, 1), tilt) * Basis().scaled(Vector3.ONE * length)
	return Transform3D(b, turn * Vector3(radius * 0.8, h, 0))


## 가지 가운데쯤(조준해서 고를 때 쓴다), 가지 좌표
const MID := Vector3(0.45, 0.02, 0)
const TIP := Vector3(0.85, 0.05, 0)


static func mesh(kind: int) -> ArrayMesh:
	if _meshes.is_empty():
		for k in 3:
			_meshes.append(_build(k))
	return _meshes[kind]


static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/twig.gdshader")
	return _mat


static func _build(kind: int) -> ArrayMesh:
	var st := Shapes.begin()
	var bark: Color = BARK[kind]
	match kind:
		0:  # 소나무: 곧은 가지에 솔잎 뭉치 둘
			Shapes.stick(st, Vector3(-0.05, 0, 0), Vector3(0.9, 0.06, 0), 0.04, 0.012, bark)
			Shapes.stick(st, Vector3(0.5, 0.03, 0), Vector3(0.72, 0.02, 0.16), 0.014, 0.008, bark)
			Shapes.ball(st, 0.2, Shapes.xf(Vector3(0.72, 0.0, 0.03), Vector3.ZERO, Vector3(1.25, 0.55, 1.0)), LEAF_MARK, 7, 3)
			Shapes.ball(st, 0.15, Shapes.xf(Vector3(0.4, 0.0, -0.04), Vector3.ZERO, Vector3(1.1, 0.5, 0.95)), LEAF_MARK, 6, 3)
		1:  # 단풍나무: 갈라진 잔가지 끝에 잎 뭉치
			Shapes.stick(st, Vector3(-0.05, 0, 0), Vector3(0.82, 0.08, 0), 0.038, 0.012, bark)
			Shapes.stick(st, Vector3(0.45, 0.04, 0), Vector3(0.7, 0.16, -0.18), 0.016, 0.008, bark)
			Shapes.ball(st, 0.17, Shapes.xf(Vector3(0.84, 0.1, 0.0)), LEAF_MARK, 7, 4)
			Shapes.ball(st, 0.13, Shapes.xf(Vector3(0.7, 0.18, -0.2)), LEAF_MARK, 6, 3)
			Shapes.ball(st, 0.1, Shapes.xf(Vector3(0.5, 0.06, 0.1)), LEAF_MARK, 6, 3)
		2:  # 불탄 고목: 마른 가지, 잎 없음
			Shapes.stick(st, Vector3(-0.05, 0, 0), Vector3(0.92, 0.1, 0.02), 0.036, 0.01, bark)
			Shapes.stick(st, Vector3(0.38, 0.03, 0), Vector3(0.62, 0.2, 0.14), 0.014, 0.006, bark)
			Shapes.stick(st, Vector3(0.66, 0.07, 0), Vector3(0.82, 0.06, -0.14), 0.01, 0.005, bark)
	st.generate_normals()
	var m := Shapes.finish(st)
	m.surface_set_material(0, material())
	return m
