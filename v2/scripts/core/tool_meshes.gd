class_name ToolMeshes
extends RefCounted
## 손에 드는 도구 모양(2.18). 1인칭 손(hands.gd)과 동료 아바타(mate.gd)가 같이 쓴다.
## 손잡이를 쥐는 곳이 원점, 도구 끝은 +Y 쪽이다(화승총만 총구가 -Z).

const WOOD := Color(0.47, 0.33, 0.2)
const STONE := Color(0.46, 0.46, 0.47)
const CORD := Color(0.62, 0.56, 0.36)
## 손에 들고 쓰는 도구들(이 밖의 도구는 맨손처럼 쓴다)
const HELD := ["axe", "pickaxe", "spear", "torch", "gun", "knife", "rod", "net", "shovel", "hoe", "basket"]

static var _cache := {}


static func mesh(id: String) -> Mesh:
	if _cache.has(id):
		return _cache[id]
	var st := Shapes.begin()
	match id:
		"axe":
			Shapes.stick(st, Vector3(0, -0.1, 0), Vector3(0, 0.42, 0), 0.017, 0.015, WOOD)
			Shapes.rock(st, 0.07, Transform3D(Basis.from_euler(Vector3(0, 0, PI * 0.5)).scaled(Vector3(0.55, 1.5, 0.45)), Vector3(0, 0.37, -0.07)), STONE, 1.4, 0.12, 1.0, 6, 3)
			Shapes.cyl(st, 0.024, 0.024, 0.06, Shapes.xf(Vector3(0, 0.37, 0)), CORD, 6)
		"pickaxe":
			Shapes.stick(st, Vector3(0, -0.1, 0), Vector3(0, 0.46, 0), 0.017, 0.015, WOOD)
			Shapes.stick(st, Vector3(0, 0.42, 0.02), Vector3(0, 0.36, -0.2), 0.03, 0.008, STONE)
			Shapes.stick(st, Vector3(0, 0.42, -0.02), Vector3(0, 0.38, 0.16), 0.028, 0.01, STONE)
			Shapes.cyl(st, 0.024, 0.024, 0.06, Shapes.xf(Vector3(0, 0.42, 0)), CORD, 6)
		"spear":
			Shapes.stick(st, Vector3(0, -0.55, 0), Vector3(0, 0.75, 0), 0.016, 0.014, WOOD)
			Shapes.rock(st, 0.05, Transform3D(Basis().scaled(Vector3(0.6, 2.2, 0.3)), Vector3(0, 0.86, 0)), STONE, 2.0, 0.08, 1.0, 6, 3)
			Shapes.cyl(st, 0.02, 0.02, 0.06, Shapes.xf(Vector3(0, 0.76, 0)), CORD, 6)
		"gun":
			# 화승총: 나무 개머리, 쇠 총열, 불씨 심지 집게
			Shapes.box(st, Vector3(0.05, 0.08, 0.32), Shapes.xf(Vector3(0, -0.02, 0.18)), WOOD.darkened(0.1))
			Shapes.box(st, Vector3(0.045, 0.05, 0.42), Shapes.xf(Vector3(0, 0.01, -0.18)), WOOD)
			Shapes.cyl(st, 0.016, 0.018, 0.72, Shapes.xf(Vector3(0, 0.045, -0.3), Vector3(PI * 0.5, 0, 0)), Color(0.22, 0.22, 0.24), 8)
			Shapes.box(st, Vector3(0.012, 0.05, 0.012), Shapes.xf(Vector3(0.03, 0.04, 0.02), Vector3(-0.6, 0, 0)), Color(0.4, 0.34, 0.2))
			Shapes.ball(st, 0.012, Shapes.xf(Vector3(0.03, 0.07, 0.0)), Color(1.0, 0.45, 0.15), 5, 3)
		"rod":
			# 낚싯대: 가늘어지는 대, 손잡이 감은 줄, 작은 나무 얼레
			Shapes.stick(st, Vector3(0, -0.12, 0), Vector3(0, 1.5, 0), 0.016, 0.005, WOOD.lightened(0.1))
			Shapes.cyl(st, 0.021, 0.021, 0.16, Shapes.xf(Vector3(0, 0.0, 0)), CORD, 6)
			Shapes.cyl(st, 0.035, 0.035, 0.03, Shapes.xf(Vector3(0.035, 0.12, 0), Vector3(0, 0, PI * 0.5)), WOOD.darkened(0.2), 8)
		"knife":
			Shapes.stick(st, Vector3(0, -0.06, 0), Vector3(0, 0.05, 0), 0.016, 0.014, WOOD)
			Shapes.rock(st, 0.04, Transform3D(Basis().scaled(Vector3(0.35, 2.4, 0.2)), Vector3(0, 0.13, 0)), STONE, 3.0, 0.08, 1.0, 6, 3)
		"net":
			# 잠자리채: 긴 자루, 덩굴 테, 성긴 그물
			Shapes.stick(st, Vector3(0, -0.15, 0), Vector3(0, 0.75, 0), 0.014, 0.012, WOOD.lightened(0.1))
			for k in 10:
				var a0 := float(k) / 10.0 * TAU
				var a1 := float(k + 1) / 10.0 * TAU
				Shapes.stick(st, Vector3(sin(a0) * 0.14, 0.9 + cos(a0) * 0.14, 0), Vector3(sin(a1) * 0.14, 0.9 + cos(a1) * 0.14, 0), 0.008, 0.008, CORD.darkened(0.2), 4)
			Shapes.ball(st, 0.12, Shapes.xf(Vector3(0, 0.9, 0.06), Vector3.ZERO, Vector3(1.0, 1.0, 0.6)), Color(0.85, 0.82, 0.7, 1.0), 6, 4)
		"shovel":
			Shapes.stick(st, Vector3(0, -0.1, 0), Vector3(0, 0.6, 0), 0.016, 0.015, WOOD)
			Shapes.box(st, Vector3(0.14, 0.2, 0.025), Shapes.xf(Vector3(0, 0.7, 0)), WOOD.darkened(0.15))
		"hoe":
			Shapes.stick(st, Vector3(0, -0.1, 0), Vector3(0, 0.6, 0), 0.016, 0.015, WOOD)
			Shapes.box(st, Vector3(0.05, 0.05, 0.2), Shapes.xf(Vector3(0, 0.58, -0.1)), STONE)
			Shapes.cyl(st, 0.022, 0.022, 0.05, Shapes.xf(Vector3(0, 0.58, 0)), CORD, 6)
		"basket":
			Shapes.cyl(st, 0.13, 0.1, 0.16, Shapes.xf(Vector3(0, 0.12, 0)), Color(0.66, 0.52, 0.3), 9)
			Shapes.stick(st, Vector3(-0.11, 0.2, 0), Vector3(0, 0.34, 0), 0.01, 0.01, WOOD, 4)
			Shapes.stick(st, Vector3(0, 0.34, 0), Vector3(0.11, 0.2, 0), 0.01, 0.01, WOOD, 4)
		"torch":
			# 2.18 횃불: 짧은 손잡이, 감은 가죽끈, 송진 먹인 천 머리(밝은 주황 테)
			Shapes.stick(st, Vector3(0, -0.16, 0), Vector3(0, 0.24, 0), 0.018, 0.022, Color(0.42, 0.29, 0.18))
			Shapes.cyl(st, 0.026, 0.026, 0.05, Shapes.xf(Vector3(0, 0.02, 0)), Color(0.3, 0.2, 0.13), 7)
			Shapes.cyl(st, 0.045, 0.036, 0.1, Shapes.xf(Vector3(0, 0.29, 0)), Color(0.26, 0.17, 0.1), 7)
			Shapes.cyl(st, 0.048, 0.048, 0.018, Shapes.xf(Vector3(0, 0.33, 0)), Color(0.95, 0.5, 0.15), 7)
		_:
			Shapes.stick(st, Vector3(0, -0.1, 0), Vector3(0, 0.3, 0), 0.016, 0.014, WOOD)
	var m := Shapes.finish(st)
	_cache[id] = m
	return m


## 도구가 손을 떠난 끝(불꽃 자리) 높이
static func tip(id: String) -> float:
	match id:
		"torch":
			return 0.38
		"spear":
			return 0.9
		"rod":
			return 1.5
	return 0.4
