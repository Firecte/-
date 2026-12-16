class_name KilnModel
extends RefCounted
## 숯가마. 풀무를 눌러 온도를 올리고, 알맞은 온도 구간에 머물러 가지를 숯으로 굽는다.
## 너무 뜨거우면 숯이 재가 되고, 너무 식으면 덜 익는다.

const DURATION := 20.0
const NEED := 8.0

var rng := RandomNumberGenerator.new()
var temp := 0.2
var vel := 0.0
var t := 0.0
var in_zone := 0.0
var scorch := 0.0
var zone_lo := 0.55
var zone_hi := 0.75
var gust := 0.0
var gust_timer := 1.5


func start(seed_value: int, bellows_level: int = 0) -> void:
	rng.seed = seed_value
	temp = 0.2
	vel = 0.0
	t = 0.0
	in_zone = 0.0
	scorch = 0.0
	var widen := 0.05 * bellows_level
	zone_lo = 0.55 - widen
	zone_hi = 0.75 + widen


func update(dt: float, holding: bool) -> void:
	if done():
		return
	t += dt
	gust_timer -= dt
	if gust_timer <= 0.0:
		gust = rng.randf_range(-0.3, 0.3)
		gust_timer = rng.randf_range(1.0, 2.5)
	var accel := (0.9 if holding else -0.55) + gust
	vel = clampf(vel + accel * dt, -0.5, 0.5) * pow(0.4, dt)
	temp = clampf(temp + vel * dt, 0.0, 1.0)
	if temp >= zone_lo and temp <= zone_hi:
		in_zone += dt
	elif temp > zone_hi + 0.08:
		scorch += dt * 0.25


func in_zone_now() -> bool:
	return temp >= zone_lo and temp <= zone_hi


func progress() -> float:
	return clampf(in_zone / NEED, 0.0, 1.0)


func done() -> bool:
	return in_zone >= NEED or t >= DURATION or scorch >= 1.0


func quality() -> float:
	return progress() - scorch * 0.6


func rewards() -> Dictionary:
	if scorch >= 1.0:
		return {"charcoal": 0}
	var q := quality()
	var c := 0
	if q >= 0.95:
		c = 3
	elif q >= 0.66:
		c = 2
	elif q >= 0.33:
		c = 1
	return {"charcoal": c}
