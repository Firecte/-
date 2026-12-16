class_name CampfireState
extends RefCounted
## 모닥불도 연료가 떨어지면 꺼진다. 한 번 꺼진 모닥불은 불씨로만 다시 붙일 수 있다.

const FUEL_MAX := 100.0
const START_FUEL := 60.0
const BURN_RATE := 0.15
const BRANCH_FUEL := 20.0
const WARM_RADIUS := 4.5
const BEACON_RADIUS := 8.0
const KILN_BRANCHES := 3

var fuel := START_FUEL


func lit() -> bool:
	return fuel > 0.0


func tick(dt: float) -> void:
	fuel = maxf(0.0, fuel - BURN_RATE * dt)


## 나뭇가지 하나를 넣는다. 꺼진 불에는 넣을 수 없다.
func feed_branch() -> bool:
	if not lit() or fuel > FUEL_MAX - BRANCH_FUEL * 0.5:
		return false
	fuel = minf(FUEL_MAX, fuel + BRANCH_FUEL)
	return true


## 꺼진 모닥불에 불씨를 나눠 다시 붙인다.
func relight() -> bool:
	if lit():
		return false
	fuel = START_FUEL * 0.5
	return true


func strength() -> float:
	return fuel / FUEL_MAX
