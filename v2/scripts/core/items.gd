class_name Items
extends RefCounted
## 모든 소지품의 이름, 종류, 효과를 한곳에 모은다.
## 연료(fuel)는 등불 속 불씨를 살리고, 재료(material)는 제작에, 음식(food)은 생명과 체온에,
## 탄약(ammo)은 총에, 불씨석(currency)은 제단 강화에 쓴다.
## camp는 모닥불에 넣었을 때 늘어나는 모닥불 연료다. 통나무처럼 등불에는 안 들어가는 큰 연료도 있다.

const DATA := {
	"branch": {"name": "나뭇가지", "kind": "fuel", "fuel": 8.0, "camp": 14.0, "color": Color(0.62, 0.43, 0.26),
		"desc": "나무에서 꺾거나 쓰러진 나무에서 줍는 가장 흔한 연료이자 재료"},
	"log": {"name": "통나무", "kind": "material", "camp": 35.0, "color": Color(0.55, 0.37, 0.22),
		"desc": "쓰러뜨린 나무를 잘라 얻습니다. 모닥불을 오래 태우고 제작에 씁니다"},
	"rock": {"name": "돌", "kind": "material", "color": Color(0.58, 0.57, 0.55),
		"desc": "땅에서 줍거나 바위를 캐서 얻습니다"},
	"fiber": {"name": "풀줄기", "kind": "material", "color": Color(0.62, 0.7, 0.34),
		"desc": "억새 덤불을 뽑아 얻는 끈. 도구를 묶습니다"},
	"hide": {"name": "가죽", "kind": "material", "color": Color(0.6, 0.42, 0.28),
		"desc": "사냥한 짐승에게서 얻습니다"},
	"feather": {"name": "깃털", "kind": "material", "color": Color(0.9, 0.88, 0.82),
		"desc": "새를 사냥해 얻습니다"},
	"scrap": {"name": "고철", "kind": "material", "color": Color(0.5, 0.46, 0.44),
		"desc": "옛 사람들이 남긴 쇠붙이. 사막 유적과 잔해에서 찾습니다"},
	"sulfur": {"name": "유황", "kind": "material", "color": Color(0.95, 0.85, 0.25),
		"desc": "사막의 노란 바위를 캐서 얻습니다. 화약의 재료"},
	"powder": {"name": "화약", "kind": "ammo", "color": Color(0.25, 0.24, 0.26),
		"desc": "총 한 발에 하나씩 씁니다"},
	"bullet": {"name": "탄환", "kind": "ammo", "color": Color(0.62, 0.6, 0.58),
		"desc": "총 한 발에 하나씩 씁니다"},
	"spear": {"name": "돌창", "kind": "weapon", "color": Color(0.7, 0.55, 0.38),
		"desc": "찌르기 ({attack}) · 눌렀다 떼면 던지기 ({aim}). 던진 창은 다시 주워요"},
	"torch": {"name": "횃불", "kind": "weapon", "color": Color(1.0, 0.55, 0.2),
		"desc": "손에 들면 밝게 타오르고, 휘두르면 서리귀가 물러납니다"},
	"pinecone": {"name": "솔방울", "kind": "fuel", "fuel": 10.0, "camp": 12.0, "color": Color(0.55, 0.36, 0.2),
		"desc": "소나무를 흔들거나 베면 떨어지는 불쏘시개"},
	"spark": {"name": "불티", "kind": "fuel", "fuel": 12.0, "color": Color(1.0, 0.72, 0.3),
		"desc": "불티나비에게서 얻는 작은 불꽃"},
	"charcoal": {"name": "숯", "kind": "fuel", "fuel": 15.0, "camp": 30.0, "color": Color(0.22, 0.22, 0.24),
		"desc": "숯가마에서 구워 낸 오래 타는 연료. 화약 재료"},
	"resin": {"name": "송진", "kind": "fuel", "fuel": 20.0, "camp": 20.0, "color": Color(0.95, 0.62, 0.18),
		"desc": "송진 옹이에서 받거나 소나무를 베면 얻는 끈끈한 기름"},
	"fish_oil": {"name": "물고기 기름", "kind": "fuel", "fuel": 25.0, "camp": 25.0, "color": Color(0.85, 0.8, 0.45),
		"desc": "기름치에서 짜낸 기름"},
	"tallow": {"name": "짐승 기름", "kind": "fuel", "fuel": 30.0, "camp": 30.0, "color": Color(0.96, 0.9, 0.74),
		"desc": "사냥한 짐승의 기름. 가장 크게 타오릅니다"},
	"berry": {"name": "산딸기", "kind": "food", "life": 6.0, "warmth": 0.0, "color": Color(0.82, 0.2, 0.3),
		"desc": "덤불을 흔들거나 나무를 베면 떨어집니다"},
	"cactus": {"name": "선인장 열매", "kind": "food", "life": 10.0, "warmth": -6.0, "color": Color(0.85, 0.3, 0.45),
		"desc": "사막 선인장의 열매. 몸을 식혀 줍니다"},
	"meat": {"name": "생고기", "kind": "food", "life": 8.0, "warmth": 0.0, "cooks_to": "cooked",
		"color": Color(0.8, 0.33, 0.33), "desc": "모닥불 곁에서 구워 먹어요 ({eat})"},
	"cooked": {"name": "구운 고기", "kind": "food", "life": 35.0, "warmth": 15.0, "color": Color(0.6, 0.32, 0.18),
		"desc": "생명과 체온을 크게 회복"},
	"fish": {"name": "생선", "kind": "food", "life": 6.0, "warmth": 0.0, "cooks_to": "grilled_fish",
		"color": Color(0.55, 0.7, 0.8), "desc": "모닥불 곁에서 구워 먹어요 ({eat})"},
	"grilled_fish": {"name": "구운 생선", "kind": "food", "life": 25.0, "warmth": 10.0,
		"color": Color(0.82, 0.6, 0.35), "desc": "생명과 체온을 회복"},
	"stone": {"name": "불씨석", "kind": "currency", "color": Color(1.0, 0.45, 0.25),
		"desc": "불지기 제단에서 등불을 강화하는 재화"},
	# 2.16 농사: 씨앗(seed)과 거둔 작물
	"carrot_seed": {"name": "당근 씨앗", "kind": "seed", "color": Color(0.9, 0.62, 0.3),
		"desc": "억센 풀을 뜯으면 가끔 나와요. 밭에 심어요"},
	"seed_potato": {"name": "씨감자", "kind": "seed", "color": Color(0.7, 0.55, 0.35),
		"desc": "산딸기 덤불 둘레에서 가끔 나와요. 밭에 심어요"},
	"corn_seed": {"name": "옥수수 씨앗", "kind": "seed", "color": Color(0.98, 0.84, 0.32),
		"desc": "갈대를 뜯으면 가끔 나와요. 밭에 심어요"},
	"pumpkin_seed": {"name": "호박씨", "kind": "seed", "color": Color(0.95, 0.9, 0.7),
		"desc": "산딸기 덤불에서 드물게 나와요. 밭에 심어요"},
	"carrot": {"name": "당근", "kind": "food", "life": 8.0, "warmth": 0.0, "color": Color(0.95, 0.5, 0.12),
		"desc": "밭에서 거둔 당근. 날로 먹어요"},
	"potato": {"name": "감자", "kind": "food", "life": 4.0, "warmth": 0.0, "cooks_to": "baked_potato",
		"color": Color(0.76, 0.6, 0.38), "desc": "모닥불에 구우면 든든해요 ({eat})"},
	"baked_potato": {"name": "군감자", "kind": "food", "life": 24.0, "warmth": 10.0, "color": Color(0.62, 0.42, 0.22),
		"desc": "생명과 체온을 회복"},
	"corn": {"name": "옥수수", "kind": "food", "life": 6.0, "warmth": 0.0, "cooks_to": "roast_corn",
		"color": Color(0.98, 0.82, 0.25), "desc": "모닥불에 구워 먹어요 ({eat})"},
	"roast_corn": {"name": "구운 옥수수", "kind": "food", "life": 20.0, "warmth": 8.0, "color": Color(0.85, 0.62, 0.2),
		"desc": "생명과 체온을 회복"},
	"pumpkin": {"name": "호박", "kind": "food", "life": 10.0, "warmth": 0.0, "cooks_to": "pumpkin_roast",
		"color": Color(0.95, 0.55, 0.12), "desc": "모닥불에 구우면 가장 든든한 음식이 돼요 ({eat})"},
	"pumpkin_roast": {"name": "구운 호박", "kind": "food", "life": 40.0, "warmth": 18.0, "color": Color(0.82, 0.4, 0.12),
		"desc": "생명과 체온을 크게 회복"},
}

const FUEL_ORDER := ["branch", "pinecone", "spark", "charcoal", "resin", "fish_oil", "tallow"]
const CAMP_ORDER := ["log", "branch", "pinecone", "charcoal", "resin", "fish_oil", "tallow"]
const FOOD_ORDER := ["potato", "berry", "corn", "carrot", "cactus", "fish", "meat", "pumpkin", "roast_corn", "baked_potato",
	"grilled_fish", "cooked", "pumpkin_roast"]
const RAW_FOODS := ["meat", "fish", "potato", "corn", "pumpkin"]
const SEED_ORDER := ["carrot_seed", "seed_potato", "corn_seed", "pumpkin_seed"]
const MATERIAL_ORDER := ["log", "rock", "fiber", "hide", "feather", "scrap", "sulfur", "powder", "bullet", "spear", "torch"]

## 손에 드는 도구와 무기. 맨손은 언제나 있다.
const TOOLS := {
	"axe": {"name": "돌도끼", "desc": "나무를 베어 쓰러뜨립니다"},
	"pickaxe": {"name": "돌곡괭이", "desc": "바위와 유황 바위를 캡니다"},
	"knife": {"name": "돌칼", "desc": "송진 옹이를 따고, 짐승에게서 가죽을 더 얻습니다"},
	"rod": {"name": "낚싯대", "desc": "물가를 바라보고 낚시합니다 ({use})"},
	"net": {"name": "잠자리채", "desc": "불티나비를 잡습니다"},
	"shovel": {"name": "나무 삽", "desc": "빛나는 균열을 팝니다"},
	"basket": {"name": "바구니", "desc": "소나무를 흔들어 솔방울을 받습니다"},
	"gun": {"name": "화승총", "desc": "멀리 있는 짐승과 새를 쏩니다. 화약과 탄환이 필요합니다"},
	"hoe": {"name": "돌괭이", "desc": "짓기 창({build})에서 밭을 일굽니다"},
}


## 2.18: 가방에 넣거나 바닥에 떨굴 수 있는 것(물건과 도구)
static func storable(id: String) -> bool:
	return DATA.has(id) or TOOLS.has(id)


static func label(id: String) -> String:
	if DATA.has(id):
		return DATA[id]["name"]
	if TOOLS.has(id):
		return TOOLS[id]["name"]
	return id


static func kind(id: String) -> String:
	return DATA[id]["kind"] if DATA.has(id) else ""


static func fuel_value(id: String) -> float:
	return float(DATA[id].get("fuel", 0.0)) if DATA.has(id) else 0.0


static func camp_value(id: String) -> float:
	return float(DATA[id].get("camp", 0.0)) if DATA.has(id) else 0.0


static func color(id: String) -> Color:
	return DATA[id]["color"] if DATA.has(id) else Color.WHITE


## 보상 사전을 "숯 2 · 불씨석 1"처럼 읽기 좋게 만든다.
static func describe(rewards: Dictionary) -> String:
	var parts: Array[String] = []
	for id in rewards:
		if int(rewards[id]) > 0:
			parts.append("%s %d" % [label(id), int(rewards[id])])
	return " · ".join(parts) if not parts.is_empty() else "얻은 것 없음"
