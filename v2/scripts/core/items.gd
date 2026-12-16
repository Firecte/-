class_name Items
extends RefCounted
## 모든 소지품의 이름, 종류, 효과를 한곳에 모은다.
## 연료(fuel)는 불씨를 살리고, 음식(food)은 생명과 체온을, 불씨석(stone)은 제단에서 쓰는 재화다.

const DATA := {
	"branch": {"name": "나뭇가지", "kind": "fuel", "fuel": 8.0, "color": Color(0.62, 0.43, 0.26),
		"desc": "나무에서 꺾는 가장 흔한 연료"},
	"pinecone": {"name": "솔방울", "kind": "fuel", "fuel": 10.0, "color": Color(0.55, 0.36, 0.2),
		"desc": "소나무를 흔들어 받는 불쏘시개"},
	"spark": {"name": "불티", "kind": "fuel", "fuel": 12.0, "color": Color(1.0, 0.72, 0.3),
		"desc": "불티나비에게서 얻는 작은 불꽃"},
	"charcoal": {"name": "숯", "kind": "fuel", "fuel": 15.0, "color": Color(0.22, 0.22, 0.24),
		"desc": "숯가마에서 구워 낸 오래 타는 연료"},
	"resin": {"name": "송진", "kind": "fuel", "fuel": 20.0, "color": Color(0.95, 0.62, 0.18),
		"desc": "송진 옹이에서 받아 낸 끈끈한 기름"},
	"fish_oil": {"name": "물고기 기름", "kind": "fuel", "fuel": 25.0, "color": Color(0.85, 0.8, 0.45),
		"desc": "기름치에서 짜낸 기름"},
	"tallow": {"name": "짐승 기름", "kind": "fuel", "fuel": 30.0, "color": Color(0.96, 0.9, 0.74),
		"desc": "사냥한 짐승의 기름. 가장 크게 타오른다"},
	"berry": {"name": "산열매", "kind": "food", "life": 6.0, "warmth": 0.0, "color": Color(0.82, 0.2, 0.3),
		"desc": "넓은잎나무에서 따는 열매"},
	"meat": {"name": "생고기", "kind": "food", "life": 8.0, "warmth": 0.0, "cooks_to": "cooked",
		"color": Color(0.8, 0.33, 0.33), "desc": "모닥불 곁에서 R을 누르면 굽습니다"},
	"cooked": {"name": "구운 고기", "kind": "food", "life": 35.0, "warmth": 15.0, "color": Color(0.6, 0.32, 0.18),
		"desc": "생명과 체온을 크게 회복"},
	"fish": {"name": "생선", "kind": "food", "life": 6.0, "warmth": 0.0, "cooks_to": "grilled_fish",
		"color": Color(0.55, 0.7, 0.8), "desc": "모닥불 곁에서 R을 누르면 굽습니다"},
	"grilled_fish": {"name": "구운 생선", "kind": "food", "life": 25.0, "warmth": 10.0,
		"color": Color(0.82, 0.6, 0.35), "desc": "생명과 체온을 회복"},
	"stone": {"name": "불씨석", "kind": "currency", "color": Color(1.0, 0.45, 0.25),
		"desc": "불지기 제단에서 등불을 강화하는 재화"},
}

const FUEL_ORDER := ["branch", "pinecone", "spark", "charcoal", "resin", "fish_oil", "tallow"]
const FOOD_ORDER := ["berry", "fish", "meat", "grilled_fish", "cooked"]
const RAW_FOODS := ["meat", "fish"]


static func label(id: String) -> String:
	return DATA[id]["name"] if DATA.has(id) else id


static func fuel_value(id: String) -> float:
	return float(DATA[id].get("fuel", 0.0)) if DATA.has(id) else 0.0


static func color(id: String) -> Color:
	return DATA[id]["color"] if DATA.has(id) else Color.WHITE


## 보상 사전을 "숯 2 · 불씨석 1"처럼 읽기 좋게 만든다.
static func describe(rewards: Dictionary) -> String:
	var parts: Array[String] = []
	for id in rewards:
		if int(rewards[id]) > 0:
			parts.append("%s %d" % [label(id), int(rewards[id])])
	return " · ".join(parts) if not parts.is_empty() else "얻은 것 없음"
