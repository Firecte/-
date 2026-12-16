class_name RhythmModel
extends RefCounted
## 송진 받기. 나무 망치로 송진 옹이를 박자에 맞춰 두드린다.
## 음표가 판정선에 닿는 순간 누르면 송진이 한 방울씩 맺힌다.

const TRAVEL := 1.6
const PERFECT := 0.08
const GOOD := 0.16
const LEAD_IN := 1.2

var notes: Array[float] = []
var judged: Array[String] = []
var t := 0.0
var perfects := 0
var goods := 0
var misses := 0
var combo := 0
var last := ""
var last_t := -10.0


func start(seed_value: int, count: int = 10) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	notes.clear()
	judged.clear()
	var at := LEAD_IN + TRAVEL
	for i in count:
		notes.append(at)
		judged.append("")
		at += [0.5, 0.75, 0.75, 1.0][rng.randi_range(0, 3)]
	t = 0.0
	perfects = 0
	goods = 0
	misses = 0
	combo = 0


func update(dt: float) -> void:
	t += dt
	for i in notes.size():
		if judged[i] == "" and t > notes[i] + GOOD:
			_judge(i, "miss")


## 누른 순간 가장 가까운 음표를 판정한다. 너무 이른 헛손질은 다음 음표를 놓친다.
func press() -> String:
	var best := -1
	var best_d := 1.0e9
	for i in notes.size():
		if judged[i] != "":
			continue
		var d := absf(t - notes[i])
		if d < best_d:
			best_d = d
			best = i
	if best < 0:
		return ""
	if best_d <= PERFECT:
		_judge(best, "perfect")
	elif best_d <= GOOD:
		_judge(best, "good")
	elif notes[best] - t < 0.35:
		_judge(best, "miss")
	else:
		return ""
	return judged[best]


func _judge(i: int, result: String) -> void:
	judged[i] = result
	last = result
	last_t = t
	match result:
		"perfect":
			perfects += 1
			combo += 1
		"good":
			goods += 1
			combo += 1
		_:
			misses += 1
			combo = 0


func done() -> bool:
	return not notes.is_empty() and judged[judged.size() - 1] != "" and t > notes[notes.size() - 1] + 0.4


## 음표가 화면 오른쪽에서 판정선까지 오는 진행도(0~1). 1이 판정선이다.
func note_progress(i: int) -> float:
	return 1.0 - (notes[i] - t) / TRAVEL


func rewards() -> Dictionary:
	var hits := perfects + goods
	var resin := 0
	if hits >= notes.size() - 1:
		resin = 3
	elif hits >= 7:
		resin = 2
	elif hits >= 4:
		resin = 1
	var out := {"resin": resin}
	if perfects == notes.size():
		out["stone"] = 1
	return out
