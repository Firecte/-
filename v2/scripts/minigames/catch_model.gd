class_name CatchModel
extends RefCounted
## 솔방울 받기. 소나무를 흔들면 떨어지는 솔방울을 바구니로 받는다.
## 황금 솔방울은 불씨석이 되고, 얼음덩이를 받으면 솔방울 하나가 깨진다.

const DURATION := 18.0
const BASKET_W := 0.16
const LINE := 0.86

var rng := RandomNumberGenerator.new()
var basket := 0.5
var items: Array[Dictionary] = []
var t := 0.0
var spawn_timer := 0.6
var cones := 0
var golden := 0
var frost := 0
var events: Array[Dictionary] = []


func start(seed_value: int) -> void:
	rng.seed = seed_value
	basket = 0.5
	items.clear()
	events.clear()
	t = 0.0
	spawn_timer = 0.6
	cones = 0
	golden = 0
	frost = 0


func move_basket(dx: float) -> void:
	basket = clampf(basket + dx, BASKET_W * 0.5, 1.0 - BASKET_W * 0.5)


func update(dt: float) -> void:
	if done():
		return
	t += dt
	spawn_timer -= dt
	if spawn_timer <= 0.0 and t < DURATION - 1.2:
		spawn_timer = rng.randf_range(0.42, 0.75)
		var roll := rng.randf()
		var kind := "cone"
		if roll < 0.04:
			kind = "golden"
		elif roll < 0.26:
			kind = "frost"
		items.append({"x": rng.randf_range(0.06, 0.94), "y": 0.0, "kind": kind,
			"vy": rng.randf_range(0.36, 0.56) + t * 0.008, "spin": rng.randf() * TAU})
	var keep: Array[Dictionary] = []
	for it in items:
		var before: float = it["y"]
		it["y"] = before + float(it["vy"]) * dt
		it["spin"] = float(it["spin"]) + dt * 3.0
		if before < LINE and float(it["y"]) >= LINE and absf(float(it["x"]) - basket) <= BASKET_W * 0.5 + 0.025:
			_catch(it)
			continue
		if float(it["y"]) < 1.05:
			keep.append(it)
	items = keep


func _catch(it: Dictionary) -> void:
	match it["kind"]:
		"cone":
			cones += 1
		"golden":
			golden += 1
		"frost":
			frost += 1
			cones = maxi(0, cones - 1)
	events.append({"kind": it["kind"], "x": it["x"], "t": t})


func done() -> bool:
	return t >= DURATION


func rewards() -> Dictionary:
	return {"pinecone": cones, "stone": golden}
