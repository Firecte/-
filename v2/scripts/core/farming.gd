class_name Farming
extends RefCounted
## 2.16 농사: 돌괭이로 일군 밭에 씨앗을 심으면 월드 시계를 따라 자라고, 다 익으면 거둔다.
## 자라는 정도는 심은 시각(clock)으로 정하므로 저장·이어하기·LAN 참가자에게도 같다.
## 거두면 먹을 것과 씨앗 몇 개가 다시 나온다. 씨앗은 풀·갈대·덤불을 뜯을 때 가끔 나온다.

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


## 0(막 심음) ~ 1(다 익음)
static func growth(crop: String, planted: float, clock: float) -> float:
	if not CROPS.has(crop):
		return 0.0
	return clampf((clock - planted) / grow_seconds(crop), 0.0, 1.0)


## 0 씨앗, 1 싹, 2 자람, 3 익음
static func stage(g: float) -> int:
	if g >= 1.0:
		return 3
	if g >= 0.45:
		return 2
	if g >= 0.12:
		return 1
	return 0


static func seconds_left(crop: String, planted: float, clock: float) -> float:
	if not CROPS.has(crop):
		return 0.0
	return maxf(0.0, planted + grow_seconds(crop) - clock)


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
