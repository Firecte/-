class_name Building
extends RefCounted
## 2.16 짓기: 나뭇가지·돌·통나무·풀줄기로 집을 짓고, 돌괭이로 밭을 일군다.
## 2.17: 다 지은 집 안에 화덕·침대, 어디든 보관 상자, 밭에 울타리를 더한다. 2.19: 밭에 허수아비.
## 짓기 창({build})에서 고른 뒤 자리를 보고 놓는다. 집은 터를 놓은 뒤 단계마다 재료를 더해 올린다.
## 규칙(값, 자리 검사)은 여기 두고 노드와 분리해 헤드리스로 검사한다.

const KINDS := {
	"house": {"name": "집", "desc": "돌 기초 → 통나무 벽 → 풀 지붕 → 문. 지붕을 올리면 비와 모래폭풍, 새와 짐승을 피해요",
		"radius": 4.4, "ahead": 6.2, "icon": "log"},
	"plot": {"name": "밭", "desc": "돌괭이로 땅을 일궈 씨앗을 심어요. 비가 오면 빨리 자라요. 사막 모래땅에는 못 만들어요", "tool": "hoe",
		"radius": 1.3, "ahead": 2.6, "icon": "hoe"},
	# 2.17 집 안 살림, 보관 상자, 밭 울타리
	"hearth": {"name": "화덕", "desc": "다 지은 집 안 구석에 돌 화덕을 놓아요. 모닥불처럼 연료를 넣고 굽기도 하며, 비를 맞지 않고 천천히 타요",
		"where": "house", "icon": "rock"},
	"bed": {"name": "침대", "desc": "다 지은 집 안에 풀 침대를 놓아요. 누워 보면({use}) 쓰러져도 야영지 대신 이 집에서 다시 시작해요",
		"where": "house", "icon": "fiber"},
	"chest": {"name": "보관 상자", "desc": "물건을 넣어 두는 나무 상자(12가지, 가지마다 99개까지). 쓰러져도 상자 안 물건은 남고, 함께할 때는 모두 같이 써요",
		"radius": 0.6, "ahead": 1.8, "icon": "log"},
	"fence": {"name": "밭 울타리", "desc": "밭에 울타리를 둘러요. 울타리가 없으면 토끼가 와서 작물을 갉아먹어요",
		"where": "plot", "icon": "branch"},
	# 2.19 까마귀가 밭을 쪼아 먹는다. 울타리는 새를 막지 못한다.
	"scarecrow": {"name": "허수아비", "desc": "밭 귀퉁이에 허수아비를 세워요. 둘레 6m 안의 밭에는 까마귀가 내려앉지 못해요(울타리로는 새를 못 막아요)",
		"where": "plot", "icon": "fiber"},
}
## 2.19 허수아비가 까마귀를 쫓는 거리(m). 붙은 밭 둘레의 다른 밭도 지킨다.
const SCARECROW_RANGE := 6.0
## 처음 놓을 때 드는 재료(집은 1단계 돌 기초)
const COSTS := {
	"plot": {"branch": 3},
	"hearth": {"rock": 10, "log": 1},
	"bed": {"log": 2, "fiber": 8, "hide": 2},
	"chest": {"log": 3, "branch": 4, "fiber": 2},
	"fence": {"branch": 8, "fiber": 3},
	"scarecrow": {"branch": 5, "fiber": 6},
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
const MAX_CHESTS := 10
## 상자 하나에 넣는 물건 가짓수와 가지마다 개수
const CHEST_KINDS := 12
const CHEST_STACK := 99
## 집 안 살림 자리(집 기준, 문은 -Z). 화덕은 뒤 왼쪽 구석, 침대는 오른쪽 벽을 따라.
const HEARTH_SLOT := Vector3(-1.75, 0.0, 1.75)
const BED_SLOT := Vector3(1.85, 0.0, 0.9)
## 집터가 기울어도 되는 정도(터 둘레 땅 높낮이 차, m)
const HOUSE_SLOPE := 1.2
const PLOT_SLOPE := 0.7


static func stage_cost(stage: int) -> Dictionary:
	if stage < 1 or stage >= HOUSE_STAGES.size():
		return {}
	return HOUSE_STAGES[stage]


## 처음 놓을 때 드는 재료
static func place_cost(kind: String) -> Dictionary:
	return stage_cost(1) if kind == "house" else COSTS.get(kind, {})


## 집 안·밭에 더하는 것(자리를 고르지 않고 가까운 집·밭에 붙는다)
static func attaches(kind: String) -> String:
	return str(KINDS.get(kind, {}).get("where", ""))


static func cap(kind: String) -> int:
	match kind:
		"house":
			return MAX_HOUSES
		"plot":
			return MAX_PLOTS
		"chest":
			return MAX_CHESTS
	return 0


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
## counts: 종류 → 지금 있는 수(집·밭·상자 한도). 2.16 검사처럼 houses·plots 숫자로도 부를 수 있다.
static func why_not_kind(state: SurvivalState, kind: String, houses: int, plots: int, chests: int = 0) -> String:
	if not KINDS.has(kind):
		return "없는 것입니다"
	var info: Dictionary = KINDS[kind]
	if info.has("tool") and not state.has_tool(info["tool"]):
		return "%s 있어야 해요 (제작 창 {craft})" % Korean.josa(Items.label(info["tool"]), "이")
	if kind == "house" and houses >= MAX_HOUSES:
		return "집은 %d채까지 지을 수 있어요" % MAX_HOUSES
	if kind == "plot" and plots >= MAX_PLOTS:
		return "밭은 %d칸까지 일굴 수 있어요" % MAX_PLOTS
	if kind == "chest" and chests >= MAX_CHESTS:
		return "보관 상자는 %d개까지 놓을 수 있어요" % MAX_CHESTS
	if attaches(kind) == "house" and houses <= 0:
		return "먼저 집을 다 지어야 해요"
	if attaches(kind) == "plot" and plots <= 0:
		return "먼저 밭을 일궈야 해요"
	var lack := missing(state, place_cost(kind))
	if not lack.is_empty():
		return "재료가 모자랍니다 · " + Items.describe(lack)
	return ""


## 상자에 넣을 수 있는 수(빈 칸·가지마다 한도). 0이면 못 넣는다.
static func chest_room(items: Dictionary, id: String, want: int) -> int:
	if want <= 0 or not Items.DATA.has(id):
		return 0
	var have := int(items.get(id, 0))
	if have <= 0:
		var kinds := 0
		for k in items:
			if int(items[k]) > 0:
				kinds += 1
		if kinds >= CHEST_KINDS:
			return 0
	return clampi(CHEST_STACK - have, 0, want)


## 자리 검사. heights: 터 둘레(가운데 포함) 땅 높이들. 빈 글이면 놓을 수 있다.
static func why_not_site(kind: String, heights: Array, water: bool, desert: float, blocked: String) -> String:
	if water:
		return "물 위에는 지을 수 없어요"
	if blocked != "":
		return blocked
	if kind in ["plot", "fence", "scarecrow"] and desert > 0.45:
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
