class_name Controls
extends RefCounted
## 조작 키. 키보드·마우스 키는 설정에서 바꿀 수 있고, 게임패드는 늘 함께 쓴다.

const ACTIONS := [
	["move_forward", "앞으로", "key:87"],
	["move_back", "뒤로", "key:83"],
	["move_left", "왼쪽", "key:65"],
	["move_right", "오른쪽", "key:68"],
	["jump", "뛰어오르기", "key:32"],
	["run", "달리기", "key:4194325"],
	["attack", "쓰기·때리기", "mouse:1"],
	["aim", "겨누기·던지기", "mouse:2"],
	["use", "줍기·살피기·타기", "key:69"],
	["feed", "등불에 연료", "key:81"],
	["campfire", "모닥불 피우기", "key:70"],
	["eat", "먹기", "key:82"],
	["craft", "제작", "key:67"],
	["build", "짓기 (집·밭)", "key:66"],
	["chat", "채팅 (함께하기)", "key:4194309"],
	["voice", "누르고 말하기 (함께하기)", "key:86"],
	["mic_toggle", "마이크 계속 켜기·끄기", "key:78"],
	["people", "함께하는 사람·음성", "key:80"],
	["inventory", "가방", "key:4194306"],
	["map", "지도", "key:77"],
	["missions", "임무", "key:74"],
	["pause", "멈춤", "key:4194305"],
	["descend", "내려가기(비행)", "key:4194326"],
	["slot_1", "도구 칸 1 (맨손)", "key:49"],
	["slot_2", "도구 칸 2", "key:50"],
	["slot_3", "도구 칸 3", "key:51"],
	["slot_4", "도구 칸 4", "key:52"],
	["slot_5", "도구 칸 5", "key:53"],
	["slot_6", "도구 칸 6", "key:54"],
	["slot_7", "도구 칸 7", "key:55"],
	["slot_8", "도구 칸 8", "key:56"],
	["slot_9", "도구 칸 9", "key:57"],
	["tool_next", "다음 도구", "mouse:5"],
	["tool_prev", "이전 도구", "mouse:4"],
	["fullscreen", "전체 화면", "key:4194342"],
]
## 바꿀 수 있는 키(설정 화면에 보이는 것)
const REBINDABLE := ["move_forward", "move_back", "move_left", "move_right", "jump", "run", "attack", "aim", "use",
	"feed", "campfire", "eat", "craft", "build", "chat", "voice", "mic_toggle", "people", "inventory", "map", "missions", "descend"]
const PAD := {
	"jump": [JOY_BUTTON_A], "use": [JOY_BUTTON_X], "feed": [JOY_BUTTON_Y], "eat": [JOY_BUTTON_B],
	"run": [JOY_BUTTON_LEFT_STICK], "campfire": [JOY_BUTTON_DPAD_UP], "craft": [JOY_BUTTON_DPAD_DOWN],
	"map": [JOY_BUTTON_DPAD_RIGHT], "build": [JOY_BUTTON_DPAD_LEFT], "inventory": [JOY_BUTTON_BACK], "pause": [JOY_BUTTON_START],
	"tool_next": [JOY_BUTTON_RIGHT_SHOULDER], "tool_prev": [JOY_BUTTON_LEFT_SHOULDER], "descend": [JOY_BUTTON_RIGHT_STICK],
}
const PAD_AXES := {
	"move_forward": [JOY_AXIS_LEFT_Y, -1.0], "move_back": [JOY_AXIS_LEFT_Y, 1.0],
	"move_left": [JOY_AXIS_LEFT_X, -1.0], "move_right": [JOY_AXIS_LEFT_X, 1.0],
	"attack": [JOY_AXIS_TRIGGER_RIGHT, 1.0], "aim": [JOY_AXIS_TRIGGER_LEFT, 1.0],
	"look_left": [JOY_AXIS_RIGHT_X, -1.0], "look_right": [JOY_AXIS_RIGHT_X, 1.0],
	"look_up": [JOY_AXIS_RIGHT_Y, -1.0], "look_down": [JOY_AXIS_RIGHT_Y, 1.0],
}


static func setup() -> void:
	for a in ACTIONS:
		var action: String = a[0]
		if InputMap.has_action(action):
			InputMap.erase_action(action)
		InputMap.add_action(action, 0.25)
		var code: String = Settings.binds.get(action, a[2])
		var ev := event_from(code)
		if ev == null:
			ev = event_from(a[2])
		InputMap.action_add_event(action, ev)
		for b in PAD.get(action, []):
			var jb := InputEventJoypadButton.new()
			jb.button_index = b
			InputMap.action_add_event(action, jb)
	for action in ["look_left", "look_right", "look_up", "look_down"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.15)
	for action in PAD_AXES:
		var jm := InputEventJoypadMotion.new()
		jm.axis = PAD_AXES[action][0]
		jm.axis_value = PAD_AXES[action][1]
		InputMap.action_add_event(action, jm)


static func event_from(code: String) -> InputEvent:
	var parts := code.split(":")
	if parts.size() != 2 or not parts[1].is_valid_int():
		return null
	if parts[0] == "key":
		var k := InputEventKey.new()
		k.physical_keycode = int(parts[1]) as Key
		return k
	if parts[0] == "mouse":
		var m := InputEventMouseButton.new()
		m.button_index = int(parts[1]) as MouseButton
		return m
	return null


static func code_of(ev: InputEvent) -> String:
	if ev is InputEventKey:
		var k := ev as InputEventKey
		var code := k.physical_keycode if k.physical_keycode != 0 else k.keycode
		return "key:%d" % code
	if ev is InputEventMouseButton:
		return "mouse:%d" % (ev as InputEventMouseButton).button_index
	return ""


static func rebind(action: String, ev: InputEvent) -> void:
	var code := code_of(ev)
	if code == "":
		return
	# 같은 키를 쓰던 다른 동작과 맞바꾼다.
	var old := current_code(action)
	for a in REBINDABLE:
		if a != action and current_code(a) == code:
			Settings.binds[a] = old
	Settings.binds[action] = code
	Settings.save_settings()
	setup()


static func reset() -> void:
	Settings.binds = {}
	Settings.save_settings()
	setup()


static func current_code(action: String) -> String:
	for a in ACTIONS:
		if a[0] == action:
			return Settings.binds.get(action, a[2])
	return ""


static func label_of(action: String) -> String:
	for a in ACTIONS:
		if a[0] == action:
			return a[1]
	return action


## 화면에 보여 줄 키 이름
static func key_label(action: String) -> String:
	var code := current_code(action)
	var parts := code.split(":")
	if parts.size() != 2:
		return "?"
	if parts[0] == "mouse":
		match int(parts[1]):
			1:
				return "좌클릭"
			2:
				return "우클릭"
			3:
				return "휠클릭"
			4:
				return "휠 위"
			5:
				return "휠 아래"
		return "마우스%s" % parts[1]
	var name := OS.get_keycode_string(int(parts[1]) as Key)
	match name:
		"Space":
			return "Space"
		"Escape":
			return "Esc"
	return name if name != "" else "?"


static func hint(action: String, text: String) -> String:
	return "%s  %s" % [key_label(action), text]


## 글 속의 {행동 이름}을 지금 쓰는 키 이름으로 바꾼다. 예: "연료 넣기 ({feed})" → "연료 넣기 (Q)"
static func fmt(text: String) -> String:
	if text.find("{") < 0:
		return text
	var out := text
	for a in ACTIONS:
		var token := "{%s}" % a[0]
		if out.find(token) >= 0:
			out = out.replace(token, key_label(a[0]))
	return out
