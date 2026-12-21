class_name Durability
extends RefCounted
## 2.18 도구·무기 내구도. 쓸 때마다 닳고, 다 닳으면 부서져 다시 만들어야 한다.
## 창은 쌓이는 물건이라 손에 든 한 자루만 닳는다(부서지면 한 자루가 줄고 다음 자루는 새것).
## 횃불은 원래처럼 타는 시간으로 닳는다. 값과 판정은 노드와 분리해 헤드리스로 검사한다.

## 새것일 때 쓸 수 있는 횟수
const MAX := {
	"axe": 90, "pickaxe": 70, "knife": 60, "spear": 30, "hoe": 24, "shovel": 24,
	"rod": 30, "net": 40, "basket": 20, "gun": 45,
}
## 이만큼 남으면 곧 부서진다고 알린다(비율)
const WARN := 0.15


static func tracked(id: String) -> bool:
	return MAX.has(id)


static func max_of(id: String) -> int:
	return int(MAX.get(id, 0))


static func owned(state: SurvivalState, id: String) -> bool:
	return state.count("spear") > 0 if id == "spear" else state.has_tool(id)


## 남은 횟수(닳지 않는 것은 0)
static func left(state: SurvivalState, id: String) -> int:
	if not tracked(id):
		return 0
	return clampi(int(state.wear.get(id, max_of(id))), 0, max_of(id))


## 남은 비율 0~1 (닳지 않는 것은 1)
static func ratio(state: SurvivalState, id: String) -> float:
	if not tracked(id):
		return 1.0
	return float(left(state, id)) / float(max_of(id))


## 한 번(amount번) 쓴다. 부서졌으면 true. 가지고 있지 않으면 아무 일도 없다.
static func use(state: SurvivalState, id: String, amount: int = 1) -> bool:
	if not tracked(id) or amount <= 0 or not owned(state, id):
		return false
	var before := left(state, id)
	var n := before - amount
	if n > 0:
		state.wear[id] = n
		if float(n) / max_of(id) <= WARN and float(before) / max_of(id) > WARN:
			state.note("%s 곧 부서질 것 같아요" % Korean.josa(Items.label(id), "이"))
		return false
	state.wear.erase(id)
	if id == "spear":
		state.spend("spear")
		if state.count("spear") > 0:
			state.note("돌창 한 자루가 부서졌어요 · %d자루 남았어요" % state.count("spear"))
		else:
			state.note("돌창이 부서졌어요 · 제작 창({craft})에서 다시 만드세요")
	else:
		state.tools[id] = false
		state.note("%s 부서졌어요 · 제작 창({craft})에서 다시 만드세요" % Korean.josa(Items.label(id), "이"))
	state.broke.append(id)
	return true


## 새로 만들었을 때(다시 새것)
static func fresh(state: SurvivalState, id: String) -> void:
	state.wear.erase(id)


## 저장에서 읽은 값을 고친다
static func clean(raw: Variant) -> Dictionary:
	var out := {}
	if raw is Dictionary:
		for id in raw:
			var k := str(id)
			if tracked(k):
				var n := clampi(int(raw[id]), 1, max_of(k))
				if n < max_of(k):
					out[k] = n
	return out


## 2.19: 바닥 물건·저장·동료에게서 온 '남은 횟수'를 고친다. -1은 새것(닳지 않는 것도 -1).
static func clean_left(id: String, raw: Variant) -> int:
	if not tracked(id) or not (raw is int or raw is float):
		return -1
	var n := int(raw)
	if n < 0 or n >= max_of(id):
		return -1
	return maxi(1, n)


## 2.19: 내가 가진 것의 남은 횟수(새것이면 -1). 떨굴 때 바닥 물건에 옮겨 담는다.
static func left_or_new(state: SurvivalState, id: String) -> int:
	if not tracked(id) or not state.wear.has(id):
		return -1
	return left(state, id)


## 2.19: 주운 도구의 남은 횟수를 내 것으로 삼는다(-1이면 새것)
static func take(state: SurvivalState, id: String, left_n: int) -> void:
	if not tracked(id):
		return
	if left_n < 0 or left_n >= max_of(id):
		state.wear.erase(id)
	else:
		state.wear[id] = maxi(1, left_n)


## 2.19: 바닥 도구가 내 것보다 많이 남았는가(이미 가진 도구를 주울 때 바꿔 쥘지)
static func better(state: SurvivalState, id: String, ground_left: int) -> bool:
	if not tracked(id):
		return false
	var theirs := max_of(id) if ground_left < 0 else ground_left
	return theirs > left(state, id)
