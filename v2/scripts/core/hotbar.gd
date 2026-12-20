class_name Hotbar
extends RefCounted
## 2.18 아래 도구 칸. 고정된 여섯 칸 대신 가진 도구를 얻은 차례대로 채운다(맨손은 늘 첫 칸).
## 숫자 키 1~9로 고르고, 휠로 돌려 꺼낸다. 잃거나 부서진 도구는 빠지고 뒤의 것이 앞으로 온다.

## 같은 때에 얻었을 때의 차례
const ORDER := ["hand", "axe", "pickaxe", "spear", "knife", "torch", "gun", "hoe", "rod", "net", "shovel", "basket"]
## 들고 있어도 맨손처럼 대상에 맞는 도구를 저절로 꺼내 쓰는 것(손에 보이기만 한다)
const PASSIVE := ["rod", "net", "shovel", "basket", "hoe"]
const KEYS := 9


static func owned(state: SurvivalState, id: String) -> bool:
	match id:
		"hand":
			return true
		"spear":
			return state.count("spear") > 0
		"torch":
			return state.count("torch") > 0 or state.torch_time > 0.0
	return Items.TOOLS.has(id) and state.has_tool(id)


## 차례를 지키며 가진 것만 남기고 새로 얻은 것을 뒤에 붙인다
static func sync(list: Array, state: SurvivalState) -> Array:
	var out: Array = ["hand"]
	for id in list:
		var k := str(id)
		if k != "hand" and ORDER.has(k) and not out.has(k) and owned(state, k):
			out.append(k)
	for k in ORDER:
		if not out.has(k) and owned(state, k):
			out.append(k)
	return out


static func label(id: String) -> String:
	return "맨손" if id == "hand" else Items.label(id)


## 저장에서 읽은 차례(모르는 이름은 뺀다)
static func clean(raw: Variant) -> Array:
	var out: Array = ["hand"]
	if raw is Array:
		for id in raw:
			var k := str(id)
			if ORDER.has(k) and not out.has(k):
				out.append(k)
	return out
