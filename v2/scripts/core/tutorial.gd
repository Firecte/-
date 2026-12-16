class_name Tutorial
extends RefCounted
## 첫날 안내: 할 일을 하나씩 보여 주고, 해내면 다음으로 넘어간다. 마지막은 봉화대 세 곳.

const STEPS := [
	{"id": "sticks", "text": "떨어진 마른 가지 3개 줍기 (바라보고 {use})", "need": 3, "events": ["gather_stick", "branch", "pickup_branch"]},
	{"id": "feed", "text": "허리 등불의 불씨에 가지 넣기 ({feed})", "need": 1, "events": ["feed"]},
	{"id": "stuff", "text": "돌멩이 2개와 억센 풀(풀줄기) 2개 모으기", "need": 1, "events": []},
	{"id": "axe", "text": "제작 창({craft})에서 돌도끼 만들기", "need": 1, "events": ["craft_axe"]},
	{"id": "chop", "text": "도끼로 나무를 쓰러뜨리고 통나무로 잘라 줍기", "need": 1, "events": ["pickup_log"]},
	{"id": "fire", "text": "야영지 모닥불에 통나무 넣기 ({attack})", "need": 1, "events": ["fire_log"]},
	{"id": "night", "text": "첫 밤을 버티기 · 서리귀는 불 가까이 못 와요", "need": 1, "events": []},
	{"id": "beacons", "text": "봉화대 세 곳에 불씨 옮기기 (지도 {map}에서 위치 확인)", "need": 3, "events": []},
]

var step := 0
var count := 0
var done := false


func reset() -> void:
	step = 0
	count = 0
	done = false


func current() -> Dictionary:
	if done or step >= STEPS.size():
		return {}
	return STEPS[step]


func text() -> String:
	var s := current()
	if s.is_empty():
		return ""
	var need: int = s.need
	if need > 1:
		return "%s  %d/%d" % [s.text, mini(count, need), need]
	return s.text


func event(world: Node, id: String) -> void:
	var s := current()
	if s.is_empty():
		return
	if id in s.events:
		count += 1
		if count >= int(s.need):
			_advance(world)


## 상태로 판단하는 단계(모으기, 밤 버티기, 봉화대)
func tick(world: Node) -> void:
	var s := current()
	if s.is_empty() or not world.playing:
		return
	var st: SurvivalState = world.state
	match s.id:
		"stuff":
			if st.count("rock") >= 2 and st.count("fiber") >= 2:
				_advance(world)
		"axe":
			if st.has_tool("axe"):
				_advance(world)
		"night":
			if st.day_number() >= 2:
				_advance(world)
		"beacons":
			count = st.beacons_lit
			if st.beacons_lit >= 3:
				_advance(world)


func _advance(world: Node) -> void:
	step += 1
	count = 0
	if step >= STEPS.size():
		done = true
		return
	if world == null:
		return
	world.sound.play("objective", -6.0)
	world.state.note("새 할 일: " + STEPS[step].text)


func to_dict() -> Dictionary:
	return {"step": step, "count": count, "done": done}


func load_dict(d: Dictionary) -> void:
	step = clampi(int(d.get("step", 0)), 0, STEPS.size())
	count = maxi(0, int(d.get("count", 0)))
	done = bool(d.get("done", false)) or step >= STEPS.size()
