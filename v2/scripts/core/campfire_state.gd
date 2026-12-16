class_name CampfireState
extends RefCounted
## 모닥불도 연료가 떨어지면 꺼진다. 한 번 꺼진 모닥불은 불씨로만 다시 붙일 수 있다.
## 통나무가 가장 오래 타고, 비가 오면 빨리 타며, 재귀가 덮으면 연료가 줄어든다.

const FUEL_MAX := 100.0
const START_FUEL := 60.0
const BURN_RATE := 0.15
const RAIN_BURN := 0.5
const BRANCH_FUEL := 20.0
const WARM_RADIUS := 4.5
const BEACON_RADIUS := 8.0
const KILN_BRANCHES := 3

var fuel := START_FUEL


func lit() -> bool:
	return fuel > 0.0


## rain: 0~1 빗줄기 세기
func tick(dt: float, rain: float = 0.0) -> void:
	fuel = maxf(0.0, fuel - BURN_RATE * (1.0 + RAIN_BURN * rain) * dt)


## 연료 하나를 넣는다(통나무 35, 가지 14…). 꺼진 불이나 가득 찬 불에는 넣을 수 없다.
func feed(amount: float) -> bool:
	if not lit() or fuel > FUEL_MAX - amount * 0.5:
		return false
	fuel = minf(FUEL_MAX, fuel + amount)
	return true


## 2.0과 같은 가지 하나 넣기(검사 호환)
func feed_branch() -> bool:
	return feed(BRANCH_FUEL)


func smother(amount: float) -> void:
	fuel = maxf(0.0, fuel - amount)


## 꺼진 모닥불에 불씨를 나눠 다시 붙인다.
func relight() -> bool:
	if lit():
		return false
	fuel = START_FUEL * 0.5
	return true


func strength() -> float:
	return fuel / FUEL_MAX
