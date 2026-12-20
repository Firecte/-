class_name Crafting
extends RefCounted
## 맨손으로 시작해 모은 재료로 도구와 무기를 만든다. (1.6의 작업대·돌도끼·곡괭이를 이어받았다)
## bench가 참인 것은 야영지의 작업대 곁에서만 만들 수 있다.
## tool은 한 번 만들면 계속 쓰는 도구, gives는 소지품으로 쌓이는 것, upgrade는 몸에 걸치는 것이다.

const BENCH_RADIUS := 4.5

const RECIPES := [
	{"id": "axe", "name": "돌도끼", "needs": {"branch": 2, "rock": 2, "fiber": 2}, "tool": "axe",
		"desc": "나무를 베어 쓰러뜨립니다. 통나무와 열매가 떨어져요"},
	{"id": "pickaxe", "name": "돌곡괭이", "needs": {"branch": 2, "rock": 3, "fiber": 2}, "tool": "pickaxe",
		"desc": "바위와 사막의 유황 바위를 캡니다"},
	{"id": "spear", "name": "돌창", "needs": {"branch": 2, "rock": 1, "fiber": 1}, "gives": {"spear": 1},
		"desc": "찌르기 ({attack}) · 눌렀다 떼면 던지기 ({aim})"},
	{"id": "knife", "name": "돌칼", "needs": {"rock": 2, "fiber": 1}, "tool": "knife",
		"desc": "송진 옹이를 따고, 사냥감에서 가죽을 하나 더 얻습니다"},
	{"id": "torch", "name": "횃불", "needs": {"branch": 1, "resin": 1}, "gives": {"torch": 1},
		"desc": "4분 동안 밝게 탑니다. 휘두르면 서리귀가 물러납니다"},
	{"id": "rod", "name": "낚싯대", "needs": {"branch": 2, "fiber": 3}, "tool": "rod",
		"desc": "물가를 바라보고 낚시합니다 ({use})"},
	{"id": "net", "name": "잠자리채", "needs": {"branch": 2, "fiber": 4}, "tool": "net",
		"desc": "해 질 녘 빛나는 꽃 곁의 불티나비를 잡습니다"},
	{"id": "shovel", "name": "나무 삽", "needs": {"branch": 2, "rock": 1, "fiber": 1}, "tool": "shovel",
		"desc": "빛나는 균열을 파서 불씨석을 찾습니다"},
	{"id": "basket", "name": "바구니", "needs": {"fiber": 5, "branch": 1}, "tool": "basket",
		"desc": "소나무를 흔들어 떨어지는 솔방울을 받습니다"},
	{"id": "hoe", "name": "돌괭이", "needs": {"branch": 2, "rock": 2, "fiber": 1}, "tool": "hoe",
		"desc": "짓기 창({build})에서 밭을 일궈 씨앗을 심습니다"},
	{"id": "gun", "name": "화승총", "needs": {"scrap": 5, "log": 2, "resin": 2}, "tool": "gun", "bench": true,
		"desc": "불씨로 심지를 당겨 쏘는 총. 화약과 탄환이 한 발씩 듭니다"},
	{"id": "powder", "name": "화약 3개", "needs": {"charcoal": 1, "sulfur": 1}, "gives": {"powder": 3}, "bench": true,
		"desc": "숯과 유황을 빻아 섞습니다"},
	{"id": "bullet", "name": "탄환 4개", "needs": {"scrap": 1}, "gives": {"bullet": 4}, "bench": true,
		"desc": "고철을 녹여 둥글게 빚습니다"},
	{"id": "scarf", "name": "새털 목도리", "needs": {"feather": 6, "fiber": 2}, "upgrade": "scarf", "bench": true,
		"desc": "밤의 추위가 25% 덜합니다"},
	{"id": "torch_bundle", "name": "횃불 3개", "needs": {"branch": 3, "resin": 2, "fiber": 1}, "gives": {"torch": 3}, "bench": true,
		"desc": "작업대에서 한꺼번에 묶습니다"},
]


static func recipe(id: String) -> Dictionary:
	for r in RECIPES:
		if r["id"] == id:
			return r
	return {}


## 만들 수 없는 이유. 만들 수 있으면 빈 문자열.
static func why_not(state: SurvivalState, id: String, near_bench: bool) -> String:
	var r := recipe(id)
	if r.is_empty():
		return "없는 제작법입니다"
	if r.has("tool") and state.has_tool(r["tool"]):
		return "이미 가지고 있습니다"
	if r.has("upgrade") and int(state.upgrades.get(r["upgrade"], 0)) > 0:
		return "이미 가지고 있습니다"
	if r.get("bench", false) and not near_bench:
		return "야영지의 작업대 곁에서 만들 수 있습니다"
	var short := missing(state, id)
	if not short.is_empty():
		return "재료가 모자랍니다 · " + Items.describe(short)
	return ""


## 모자란 재료와 개수.
static func missing(state: SurvivalState, id: String) -> Dictionary:
	var out := {}
	var r := recipe(id)
	for item in r.get("needs", {}):
		var lack := int(r["needs"][item]) - state.count(item)
		if lack > 0:
			out[item] = lack
	return out


## 만든다. 성공하면 빈 문자열, 실패하면 이유.
static func make(state: SurvivalState, id: String, near_bench: bool) -> String:
	var why := why_not(state, id, near_bench)
	if why != "":
		return why
	var r := recipe(id)
	for item in r["needs"]:
		state.spend(item, int(r["needs"][item]))
	if r.has("tool"):
		state.tools[r["tool"]] = true
		Durability.fresh(state, r["tool"])
	if r.has("gives"):
		state.grant(r["gives"])
	if r.has("upgrade"):
		state.upgrades[r["upgrade"]] = 1
	state.stats["crafted"] = int(state.stats.get("crafted", 0)) + 1
	state.note("%s 만들었습니다" % Korean.josa(r["name"], "을"))
	return ""
