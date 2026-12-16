class_name DigModel
extends RefCounted
## 불씨석 발굴. 빛나는 균열 아래 5×5 땅에 불씨석 하나와 숯 두 덩이가 묻혀 있다.
## 판 칸은 남은 보물과의 거리만큼 따뜻하게 빛난다. 일곱 번 안에 찾아낸다.

const SIZE := 5
const DIGS := 7

var treasures := {}
var dug := {}
var digs_left := DIGS
var found := {"stone": 0, "charcoal": 0}


func start(seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	treasures.clear()
	dug.clear()
	digs_left = DIGS
	found = {"stone": 0, "charcoal": 0}
	var cells: Array[int] = []
	for i in SIZE * SIZE:
		cells.append(i)
	for k in ["stone", "charcoal", "charcoal"]:
		var pick := rng.randi_range(0, cells.size() - 1)
		treasures[cells[pick]] = k
		cells.remove_at(pick)


## 칸을 판다. 보물이면 그 종류를, 아니면 "empty"를, 팔 수 없으면 ""를 돌려준다.
func dig(i: int) -> String:
	if done() or i < 0 or i >= SIZE * SIZE or dug.has(i):
		return ""
	digs_left -= 1
	dug[i] = true
	if treasures.has(i):
		var kind: String = treasures[i]
		found[kind] += 1
		return kind
	return "empty"


func remaining() -> int:
	var n := 0
	for i in treasures:
		if not dug.has(i):
			n += 1
	return n


## 남은 보물까지의 맨해튼 거리. 다 찾았으면 -1.
func heat(i: int) -> int:
	var best := -1
	for j in treasures:
		if dug.has(j):
			continue
		var d: int = absi(i % SIZE - int(j) % SIZE) + absi(i / SIZE - int(j) / SIZE)
		if best < 0 or d < best:
			best = d
	return best


func done() -> bool:
	return digs_left <= 0 or remaining() == 0


func rewards() -> Dictionary:
	return found.duplicate()
