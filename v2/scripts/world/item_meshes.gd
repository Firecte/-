class_name ItemMeshes
extends RefCounted
## 땅에 떨어진 물건과 손에 든 물건의 모양. 물건마다 한 번 만들어 같이 쓴다.

static var _cache := {}
static var _glow := {}

const RADIUS := {
	"log": 0.2, "branch": 0.08, "pinecone": 0.09, "berry": 0.06, "rock": 0.13, "fiber": 0.07,
	"hide": 0.05, "feather": 0.04, "scrap": 0.1, "sulfur": 0.12, "charcoal": 0.08, "resin": 0.07,
	"meat": 0.08, "cooked": 0.08, "fish": 0.07, "grilled_fish": 0.07, "fish_oil": 0.08, "tallow": 0.08,
	"spark": 0.06, "stone": 0.08, "cactus": 0.1, "powder": 0.08, "bullet": 0.04, "spear": 0.05, "torch": 0.06,
	"pumpkin": 0.13, "pumpkin_roast": 0.13, "potato": 0.07, "baked_potato": 0.07, "corn": 0.06, "roast_corn": 0.06,
}
## 물에 뜨는 물건
const FLOATS := ["log", "branch", "pinecone", "berry", "fiber", "hide", "feather", "resin", "cactus", "spear", "torch", "charcoal"]


static func radius(id: String) -> float:
	return float(RADIUS.get(id, 0.08))


static func material() -> StandardMaterial3D:
	return Shapes.material(0.8)


## 빛나는 물건(불티, 불씨석, 송진)은 따로 빛을 낸다.
static func glow_material(id: String) -> Material:
	if not id in ["spark", "stone", "resin"]:
		return null
	if _glow.has(id):
		return _glow[id]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.emission_enabled = true
	m.emission = Items.color(id)
	m.emission_energy_multiplier = 1.4 if id != "resin" else 0.5
	m.roughness = 0.3
	_glow[id] = m
	return m


static func mesh(id: String) -> Mesh:
	if _cache.has(id):
		return _cache[id]
	var st := Shapes.begin()
	var c := Items.color(id)
	match id:
		"log":
			var bark := Color(0.36, 0.25, 0.16)
			Shapes.cyl(st, 0.17, 0.19, 0.95, Shapes.xf(Vector3(0, 0.18, 0), Vector3(0, 0, PI * 0.5)), bark, 8)
			Shapes.cyl(st, 0.15, 0.15, 0.02, Shapes.xf(Vector3(0.48, 0.18, 0), Vector3(0, 0, PI * 0.5)), Color(0.86, 0.7, 0.48), 8)
			Shapes.cyl(st, 0.17, 0.17, 0.02, Shapes.xf(Vector3(-0.48, 0.18, 0), Vector3(0, 0, PI * 0.5)), Color(0.82, 0.66, 0.44), 8)
			Shapes.stick(st, Vector3(0.1, 0.3, 0.05), Vector3(0.22, 0.42, 0.14), 0.03, 0.015, bark)
		"branch":
			var wood := Color(0.42, 0.3, 0.19)
			Shapes.stick(st, Vector3(-0.38, 0.04, 0), Vector3(0.38, 0.05, 0.03), 0.035, 0.02, wood)
			Shapes.stick(st, Vector3(0.05, 0.045, 0.01), Vector3(0.24, 0.06, 0.16), 0.02, 0.01, wood)
			Shapes.stick(st, Vector3(-0.15, 0.04, 0), Vector3(-0.3, 0.05, -0.12), 0.018, 0.009, wood)
		"pinecone":
			for k in 4:
				var y := 0.04 + k * 0.035
				var r := 0.075 - absf(k - 1.2) * 0.016
				Shapes.cyl(st, r * 0.7, r, 0.04, Shapes.xf(Vector3(0, y, 0), Vector3(0, k * 0.4, 0)), Color(0.45, 0.28, 0.15).darkened(k * 0.05), 7)
		"berry":
			Shapes.ball(st, 0.045, Shapes.xf(Vector3(0, 0.045, 0)), Color(0.82, 0.14, 0.2), 6, 4, true)
			Shapes.ball(st, 0.04, Shapes.xf(Vector3(0.06, 0.04, 0.02)), Color(0.7, 0.1, 0.18), 6, 4, true)
			Shapes.ball(st, 0.038, Shapes.xf(Vector3(0.02, 0.04, 0.065)), Color(0.86, 0.22, 0.22), 6, 4, true)
			Shapes.box(st, Vector3(0.06, 0.005, 0.03), Shapes.xf(Vector3(0.03, 0.09, 0.03), Vector3(0, 0.4, 0.3)), Color(0.25, 0.5, 0.22))
		"rock":
			Shapes.rock(st, 0.13, Shapes.xf(Vector3(0, 0.07, 0)), Color(0.5, 0.5, 0.48), 3.1, 0.25)
		"sulfur":
			Shapes.rock(st, 0.11, Shapes.xf(Vector3(0, 0.06, 0)), Color(0.86, 0.78, 0.2), 1.7, 0.3)
			Shapes.box(st, Vector3(0.04, 0.09, 0.04), Shapes.xf(Vector3(0.04, 0.12, 0.02), Vector3(0.3, 0, 0.4)), Color(0.98, 0.9, 0.3))
		"fiber":
			var g := Color(0.62, 0.66, 0.32)
			for k in 7:
				var a := float(k) / 7.0 * TAU
				Shapes.stick(st, Vector3(-0.22, 0.03, cos(a) * 0.025), Vector3(0.24, 0.035 + sin(a) * 0.02, sin(a) * 0.04), 0.008, 0.005, g.darkened(k * 0.04), 4)
			Shapes.cyl(st, 0.035, 0.035, 0.03, Shapes.xf(Vector3(0, 0.035, 0), Vector3(0, 0, PI * 0.5)), Color(0.45, 0.35, 0.2), 6)
		"hide":
			Shapes.box(st, Vector3(0.46, 0.03, 0.34), Shapes.xf(Vector3(0, 0.02, 0), Vector3(0, 0.3, 0.04)), Color(0.6, 0.44, 0.3))
			Shapes.box(st, Vector3(0.3, 0.035, 0.2), Shapes.xf(Vector3(0.02, 0.04, 0.02), Vector3(0, -0.2, 0)), Color(0.66, 0.5, 0.34))
		"feather":
			Shapes.stick(st, Vector3(-0.16, 0.01, 0), Vector3(0.16, 0.02, 0), 0.004, 0.002, Color(0.85, 0.82, 0.75), 4)
			Shapes.quad(st, Vector3(-0.1, 0.012, 0), Vector3(0.16, 0.02, 0.0), Vector3(0.12, 0.018, 0.045), Vector3(-0.08, 0.012, 0.03), Color(0.32, 0.3, 0.34))
			Shapes.quad(st, Vector3(-0.1, 0.012, 0), Vector3(-0.08, 0.012, -0.03), Vector3(0.12, 0.018, -0.04), Vector3(0.16, 0.02, 0.0), Color(0.36, 0.34, 0.38))
		"scrap":
			Shapes.box(st, Vector3(0.24, 0.02, 0.16), Shapes.xf(Vector3(0, 0.03, 0), Vector3(0.1, 0.3, 0.12)), Color(0.48, 0.3, 0.2))
			Shapes.cyl(st, 0.025, 0.025, 0.3, Shapes.xf(Vector3(0.02, 0.06, 0.05), Vector3(0, 0.8, PI * 0.5)), Color(0.42, 0.4, 0.38), 6)
			Shapes.box(st, Vector3(0.08, 0.06, 0.06), Shapes.xf(Vector3(-0.08, 0.05, -0.04), Vector3(0, 0.5, 0)), Color(0.55, 0.36, 0.22))
		"charcoal":
			Shapes.rock(st, 0.08, Shapes.xf(Vector3(0, 0.04, 0)), Color(0.1, 0.09, 0.09), 5.2, 0.35, 0.4, 6, 4)
			Shapes.rock(st, 0.06, Shapes.xf(Vector3(0.08, 0.03, 0.03)), Color(0.13, 0.11, 0.1), 2.2, 0.35, 0.4, 6, 4)
		"resin":
			Shapes.ball(st, 0.07, Shapes.xf(Vector3(0, 0.05, 0), Vector3.ZERO, Vector3(1, 0.7, 1)), Color(1.0, 0.62, 0.15), 8, 5, true)
		"meat", "cooked":
			var flesh := Color(0.72, 0.22, 0.2) if id == "meat" else Color(0.48, 0.26, 0.14)
			Shapes.ball(st, 0.1, Shapes.xf(Vector3(0, 0.07, 0), Vector3.ZERO, Vector3(1.3, 0.7, 1.0)), flesh, 7, 4)
			Shapes.stick(st, Vector3(0.08, 0.07, 0), Vector3(0.24, 0.08, 0.02), 0.018, 0.016, Color(0.93, 0.9, 0.82))
			Shapes.ball(st, 0.026, Shapes.xf(Vector3(0.25, 0.08, 0.02)), Color(0.95, 0.92, 0.85), 6, 3)
		"fish", "grilled_fish":
			var skin := Color(0.62, 0.7, 0.74) if id == "fish" else Color(0.62, 0.42, 0.22)
			Shapes.ball(st, 0.07, Shapes.xf(Vector3(0, 0.05, 0), Vector3.ZERO, Vector3(2.4, 0.8, 0.6)), skin, 8, 5)
			Shapes.quad(st, Vector3(-0.15, 0.05, 0), Vector3(-0.25, 0.1, 0), Vector3(-0.25, 0.0, 0), Vector3(-0.2, 0.05, 0), skin.darkened(0.2))
			Shapes.ball(st, 0.01, Shapes.xf(Vector3(0.12, 0.065, 0.035)), Color(0.05, 0.05, 0.05), 4, 2)
		"fish_oil":
			Shapes.cyl(st, 0.05, 0.065, 0.13, Shapes.xf(Vector3(0, 0.065, 0)), Color(0.75, 0.62, 0.4), 8)
			Shapes.cyl(st, 0.025, 0.03, 0.04, Shapes.xf(Vector3(0, 0.15, 0)), Color(0.45, 0.3, 0.18), 6)
		"tallow":
			Shapes.box(st, Vector3(0.14, 0.08, 0.1), Shapes.xf(Vector3(0, 0.04, 0), Vector3(0, 0.3, 0)), Color(0.94, 0.88, 0.72))
		"spark", "stone":
			Shapes.ball(st, 0.06 if id == "spark" else 0.075, Shapes.xf(Vector3(0, 0.08, 0), Vector3(0.3, 0.2, 0.1)), c, 4, 2)
		"cactus":
			Shapes.cyl(st, 0.07, 0.08, 0.26, Shapes.xf(Vector3(0, 0.08, 0), Vector3(0, 0, PI * 0.5)), Color(0.34, 0.55, 0.3), 8)
			Shapes.ball(st, 0.03, Shapes.xf(Vector3(0.13, 0.08, 0)), Color(0.95, 0.5, 0.6), 6, 3)
		"powder":
			Shapes.ball(st, 0.08, Shapes.xf(Vector3(0, 0.07, 0), Vector3.ZERO, Vector3(1, 1.1, 1)), Color(0.32, 0.3, 0.28), 7, 4)
			Shapes.cyl(st, 0.02, 0.035, 0.05, Shapes.xf(Vector3(0, 0.16, 0)), Color(0.45, 0.35, 0.22), 6)
		"bullet":
			for k in 3:
				Shapes.ball(st, 0.022, Shapes.xf(Vector3(k * 0.05 - 0.05, 0.022, (k % 2) * 0.03)), Color(0.45, 0.46, 0.5), 6, 4)
		"spear":
			Shapes.stick(st, Vector3(-0.8, 0.04, 0), Vector3(0.62, 0.04, 0), 0.022, 0.018, Color(0.5, 0.36, 0.22))
			Shapes.rock(st, 0.06, Transform3D(Basis.from_euler(Vector3(0, 0, -PI * 0.5)).scaled(Vector3(0.6, 2.0, 0.35)), Vector3(0.74, 0.04, 0)), Color(0.42, 0.42, 0.44), 2.0, 0.1, 1.0, 6, 3)
			Shapes.cyl(st, 0.026, 0.026, 0.06, Shapes.xf(Vector3(0.6, 0.04, 0), Vector3(0, 0, PI * 0.5)), Color(0.62, 0.55, 0.32), 6)
		"torch":
			Shapes.stick(st, Vector3(-0.3, 0.03, 0), Vector3(0.22, 0.04, 0), 0.022, 0.026, Color(0.45, 0.32, 0.2))
			Shapes.cyl(st, 0.045, 0.04, 0.12, Shapes.xf(Vector3(0.26, 0.04, 0), Vector3(0, 0, PI * 0.5)), Color(0.32, 0.22, 0.12), 7)
		"carrot_seed", "seed_potato", "corn_seed", "pumpkin_seed":
			Shapes.ball(st, 0.07, Shapes.xf(Vector3(0, 0.06, 0), Vector3.ZERO, Vector3(1, 0.85, 1)), Color(0.78, 0.66, 0.46), 7, 4)
			Shapes.cyl(st, 0.025, 0.04, 0.05, Shapes.xf(Vector3(0, 0.13, 0)), Color(0.7, 0.58, 0.4), 6)
			Shapes.ball(st, 0.025, Shapes.xf(Vector3(0.05, 0.1, 0.03)), c, 5, 3)
		"carrot":
			Shapes.stick(st, Vector3(-0.12, 0.04, 0), Vector3(0.1, 0.04, 0), 0.04, 0.008, c, 6)
			Shapes.stick(st, Vector3(-0.12, 0.04, 0), Vector3(-0.2, 0.08, 0.02), 0.012, 0.006, Color(0.3, 0.6, 0.25), 4)
		"potato", "baked_potato":
			Shapes.ball(st, 0.07, Shapes.xf(Vector3(0, 0.05, 0), Vector3(0, 0.4, 0), Vector3(1.3, 0.8, 1.0)), c, 7, 4)
		"corn", "roast_corn":
			Shapes.ball(st, 0.05, Shapes.xf(Vector3(0, 0.05, 0), Vector3(0, 0, PI * 0.5), Vector3(1, 2.8, 1)), c, 7, 4)
			Shapes.ball(st, 0.045, Shapes.xf(Vector3(0.1, 0.05, 0), Vector3(0, 0, PI * 0.5), Vector3(1, 1.6, 1.1)), Color(0.5, 0.68, 0.3), 6, 3)
		"pumpkin", "pumpkin_roast":
			Shapes.ball(st, 0.13, Shapes.xf(Vector3(0, 0.1, 0), Vector3.ZERO, Vector3(1.15, 0.8, 1.15)), c, 9, 6, true)
			Shapes.stick(st, Vector3(0, 0.19, 0), Vector3(0.02, 0.25, 0), 0.015, 0.012, Color(0.35, 0.3, 0.15), 4)
		_:
			Shapes.box(st, Vector3(0.12, 0.08, 0.1), Shapes.xf(Vector3(0, 0.04, 0)), c)
	var m := Shapes.finish(st)
	_cache[id] = m
	return m
