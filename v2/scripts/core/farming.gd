class_name Farming
extends RefCounted
## 2.16 농사: 돌괭이로 일군 밭에 씨앗을 심으면 월드 시계를 따라 자라고, 다 익으면 거둔다.
## 자라는 정도는 심은 시각(clock)으로 정하므로 저장·이어하기·LAN 참가자에게도 같다.
## 거두면 먹을 것과 씨앗 몇 개가 다시 나온다. 씨앗은 풀·갈대·덤불을 뜯을 때 가끔 나온다.
## 2.17: 비가 오는 동안에는 RAIN_BOOST만큼 더 빨리 자란다. 날씨 일정은 시드로 정해져 있어
## 심은 때부터 지금까지 내린 비(세기 × 초)를 모두가 똑같이 계산한다. 토끼가 갉아먹으면 자람이 되돌아간다.

const WEATHER := preload("res://scripts/world/weather.gd")
## 비를 맞는 1초마다 더 자라는 초(세기 1일 때). 0.6이면 비 오는 동안 1.6배 빠르기.
const RAIN_BOOST := 0.6
## 토끼가 한 번 갉아먹으면 되돌아가는 자람(0~1)
const NIBBLE := 0.35

## days: 다 자라는 데 걸리는 게임 날(1일 = SurvivalState.PERIOD초)
const CROPS := {
	"carrot": {"name": "당근", "seed": "carrot_seed", "days": 0.4, "yield": {"carrot": [2, 3]}, "seeds": [1, 2],
		"leaf": Color(0.32, 0.62, 0.24), "fruit": Color(0.95, 0.5, 0.12)},
	"potato": {"name": "감자", "seed": "seed_potato", "days": 0.6, "yield": {"potato": [3, 4]}, "seeds": [1, 2],
		"leaf": Color(0.28, 0.5, 0.22), "fruit": Color(0.76, 0.6, 0.38)},
	"corn": {"name": "옥수수", "seed": "corn_seed", "days": 0.8, "yield": {"corn": [2, 3]}, "seeds": [1, 2],
		"leaf": Color(0.42, 0.62, 0.22), "fruit": Color(0.98, 0.82, 0.25)},
	"pumpkin": {"name": "호박", "seed": "pumpkin_seed", "days": 1.1, "yield": {"pumpkin": [1, 2]}, "seeds": [1, 2],
		"leaf": Color(0.25, 0.48, 0.2), "fruit": Color(0.95, 0.55, 0.12)},
}
const ORDER := ["carrot", "potato", "corn", "pumpkin"]
## 채집할 때 씨앗이 나올 확률: 채집물 종류 → [[씨앗, 확률], ...]
const FORAGE := {
	"tuft": [["carrot_seed", 0.22]],
	"reed": [["corn_seed", 0.25]],
	"bush": [["seed_potato", 0.18], ["pumpkin_seed", 0.1]],
}
## 새 게임을 시작할 때 주는 씨앗
const STARTER := {"carrot_seed": 2}


static func crop_of_seed(seed_id: String) -> String:
	for c in CROPS:
		if CROPS[c]["seed"] == seed_id:
			return c
	return ""


static func grow_seconds(crop: String) -> float:
	return float(CROPS[crop]["days"]) * SurvivalState.PERIOD


## 0(막 심음) ~ 1(다 익음). wet: 심은 뒤 내린 비(rain_between)
static func growth(crop: String, planted: float, clock: float, wet: float = 0.0) -> float:
	if not CROPS.has(crop):
		return 0.0
	return clampf((clock - planted + RAIN_BOOST * wet) / grow_seconds(crop), 0.0, 1.0)


static var _plans := {}


## a~b 사이에 내린 비(세기 × 초). 소나기와 밤 폭풍을 센다. 같은 시드면 누구나 같은 값.
static func rain_between(seed_value: int, a: float, b: float) -> float:
	if b <= a:
		return 0.0
	var total := 0.0
	var d0 := int(a / SurvivalState.PERIOD) + 1
	var d1 := int(b / SurvivalState.PERIOD) + 1
	for dn in range(maxi(1, d0 - 1), d1 + 1):
		var key := Vector2i(seed_value, dn)
		if not _plans.has(key):
			if _plans.size() > 48:
				_plans.clear()
			_plans[key] = WEATHER.plan_day(seed_value, dn)
		for e: Dictionary in _plans[key]:
			if e.kind == "rain" or e.kind == "storm":
				var lo := maxf(a, float(e.start))
				var hi := minf(b, float(e.end))
				if hi > lo:
					total += (hi - lo) * float(e.power)
	return total


## 토끼가 갉아먹은 뒤의 심은 시각(자람이 NIBBLE만큼 늦어진다)
static func nibbled(crop: String, planted: float) -> float:
	return planted + NIBBLE * grow_seconds(crop)


## 0 씨앗, 1 싹, 2 자람, 3 익음
static func stage(g: float) -> int:
	if g >= 1.0:
		return 3
	if g >= 0.45:
		return 2
	if g >= 0.12:
		return 1
	return 0


## 남은 시간(앞으로 비가 오지 않는다고 볼 때)
static func seconds_left(crop: String, planted: float, clock: float, wet: float = 0.0) -> float:
	if not CROPS.has(crop):
		return 0.0
	return maxf(0.0, planted + grow_seconds(crop) - clock - RAIN_BOOST * wet)


## 가진 씨앗 가운데 심을 수 있는 종류들(순서대로)
static func seeds_owned(state: SurvivalState) -> Array[String]:
	var out: Array[String] = []
	for c in ORDER:
		if state.count(CROPS[c]["seed"]) > 0:
			out.append(c)
	return out


## 거두기. 같은 밭·같은 심은 시각이면 같은 수확(다시 해도 똑같다).
static func harvest(crop: String, key: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = key
	var out := {}
	var y: Dictionary = CROPS[crop]["yield"]
	for id in y:
		out[id] = rng.randi_range(int(y[id][0]), int(y[id][1]))
	var s: Array = CROPS[crop]["seeds"]
	out[CROPS[crop]["seed"]] = rng.randi_range(int(s[0]), int(s[1]))
	return out


## 채집 한 번에 덤으로 나오는 씨앗(없으면 빈 사전)
static func forage(scatter_type: String, roll: float) -> Dictionary:
	if not FORAGE.has(scatter_type):
		return {}
	var acc := 0.0
	for e in FORAGE[scatter_type]:
		acc += float(e[1])
		if roll < acc:
			return {str(e[0]): 1}
	return {}
