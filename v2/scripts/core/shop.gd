class_name Shop
extends RefCounted
## 불지기 제단. 미니게임에서 모은 불씨석으로 등불과 도구를 강화한다.

const CATALOG := [
	{"id": "wick", "name": "등불 심지", "costs": [3, 6, 10],
		"desc": "불씨가 단계마다 12% 느리게 줄어듭니다"},
	{"id": "glass", "name": "두꺼운 등불 유리", "costs": [5, 9],
		"desc": "불씨를 25 더 담을 수 있습니다"},
	{"id": "cloak", "name": "털 망토", "costs": [4],
		"desc": "밤의 추위가 35% 덜합니다"},
	{"id": "rod", "name": "튼튼한 낚싯대", "costs": [3],
		"desc": "입질을 받을 시간이 늘고 귀한 물고기가 잘 낚입니다"},
	{"id": "net", "name": "고운 잠자리채", "costs": [2],
		"desc": "불티나비를 더 멀리서, 더 잘 잡습니다"},
	{"id": "bellows", "name": "가죽 풀무", "costs": [3],
		"desc": "숯가마의 알맞은 온도 구간이 넓어집니다"},
	{"id": "trade_tallow", "name": "짐승 기름 2개", "costs": [1], "repeat": true,
		"desc": "불씨석 1개를 짐승 기름 2개로 바꿉니다"},
	{"id": "trade_food", "name": "구운 고기 1개", "costs": [1], "repeat": true,
		"desc": "불씨석 1개를 구운 고기로 바꿉니다"},
]


static func entry(id: String) -> Dictionary:
	for e in CATALOG:
		if e["id"] == id:
			return e
	return {}


static func max_level(id: String) -> int:
	var e := entry(id)
	return 0 if e.is_empty() else e["costs"].size()


static func level(state: SurvivalState, id: String) -> int:
	return int(state.upgrades.get(id, 0))


## 다음 구매 가격. 더 살 수 없으면 -1.
static func price(state: SurvivalState, id: String) -> int:
	var e := entry(id)
	if e.is_empty():
		return -1
	if e.get("repeat", false):
		return e["costs"][0]
	var lv := level(state, id)
	return -1 if lv >= e["costs"].size() else e["costs"][lv]


## 구매한다. 실패하면 이유를, 성공하면 빈 문자열을 돌려준다.
static func buy(state: SurvivalState, id: String) -> String:
	var cost := price(state, id)
	if cost < 0:
		return "이미 최고 단계입니다"
	if state.count("stone") < cost:
		return "불씨석이 %d개 더 필요합니다" % (cost - state.count("stone"))
	state.spend("stone", cost)
	match id:
		"trade_tallow":
			state.add("tallow", 2)
		"trade_food":
			state.add("cooked", 1)
		_:
			state.upgrades[id] = level(state, id) + 1
	state.note("%s 얻었습니다" % Korean.josa(entry(id)["name"], "을"))
	return ""
