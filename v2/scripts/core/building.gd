class_name Building
extends RefCounted
## 2.16 짓기: 나뭇가지·돌·통나무·풀줄기로 집을 짓고, 돌괭이로 밭을 일군다.
## 짓기 창({build})에서 고른 뒤 자리를 보고 놓는다. 집은 터를 놓은 뒤 단계마다 재료를 더해 올린다.
## 규칙(값, 자리 검사)은 여기 두고 노드와 분리해 헤드리스로 검사한다.

const KINDS := {
	"house": {"name": "집", "desc": "돌 기초 → 통나무 벽 → 풀 지붕 → 문. 지붕을 올리면 비와 모래폭풍, 새와 짐승을 피해요",
		"radius": 4.4, "ahead": 6.2},
	"plot": {"name": "밭", "desc": "돌괭이로 땅을 일궈 씨앗을 심어요. 사막 모래땅에는 못 만들어요", "tool": "hoe",
		"radius": 1.3, "ahead": 2.6},
}
## 집 단계별 재료. 1단계(돌 기초)는 터를 놓을 때 낸다.
const HOUSE_STAGES := [
	{},
	{"rock": 8},
	{"log": 6, "branch": 10},
	{"branch": 12, "fiber": 8},
	{"log": 2, "fiber": 2},
]
const PLOT_COST := {"branch": 3}
const MAX_HOUSES := 6
const MAX_PLOTS := 24
## 집터가 기울어도 되는 정도(터 둘레 땅 높낮이 차, m)
const HOUSE_SLOPE := 1.2
const PLOT_SLOPE := 0.7


static func stage_cost(stage: int) -> Dictionary:
	if stage < 1 or stage >= HOUSE_STAGES.size():
		return {}
	return HOUSE_STAGES[stage]


## 처음 놓을 때 드는 재료
static func place_cost(kind: String) -> Dictionary:
	return stage_cost(1) if kind == "house" else PLOT_COST


static func total_house_cost() -> Dictionary:
	var out := {}
	for c: Dictionary in HOUSE_STAGES:
		for id in c:
			out[id] = int(out.get(id, 0)) + int(c[id])
	return out


static func missing(state: SurvivalState, cost: Dictionary) -> Dictionary:
	var out := {}
	for id in cost:
		var lack := int(cost[id]) - state.count(id)
		if lack > 0:
			out[id] = lack
	return out


static func spend(state: SurvivalState, cost: Dictionary) -> void:
	for id in cost:
		state.spend(id, int(cost[id]))


## 지을 수 없는 이유(빈 글이면 지을 수 있다). 재료는 따로 본다.
static func why_not_kind(state: SurvivalState, kind: String, houses: int, plots: int) -> String:
	if not KINDS.has(kind):
		return "없는 것입니다"
	var info: Dictionary = KINDS[kind]
	if info.has("tool") and not state.has_tool(info["tool"]):
		return "%s 있어야 해요 (제작 창 {craft})" % Korean.josa(Items.label(info["tool"]), "이")
	if kind == "house" and houses >= MAX_HOUSES:
		return "집은 %d채까지 지을 수 있어요" % MAX_HOUSES
	if kind == "plot" and plots >= MAX_PLOTS:
		return "밭은 %d칸까지 일굴 수 있어요" % MAX_PLOTS
	var lack := missing(state, place_cost(kind))
	if not lack.is_empty():
		return "재료가 모자랍니다 · " + Items.describe(lack)
	return ""


## 자리 검사. heights: 터 둘레(가운데 포함) 땅 높이들. 빈 글이면 놓을 수 있다.
static func why_not_site(kind: String, heights: Array, water: bool, desert: float, blocked: String) -> String:
	if water:
		return "물 위에는 지을 수 없어요"
	if blocked != "":
		return blocked
	if kind == "plot" and desert > 0.45:
		return "모래땅에서는 농사를 지을 수 없어요"
	if heights.is_empty():
		return "땅을 찾지 못했어요"
	var lo := INF
	var hi := -INF
	for h: float in heights:
		lo = minf(lo, h)
		hi = maxf(hi, h)
	if lo < TerrainField.WATER_Y + 0.25:
		return "물가에 너무 붙었어요"
	if hi - lo > (HOUSE_SLOPE if kind == "house" else PLOT_SLOPE):
		return "땅이 너무 기울었어요"
	return ""
