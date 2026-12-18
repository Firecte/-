class_name TouchMode
extends RefCounted
## 휴대폰·태블릿 터치 조작 (2.13 안드로이드판).
## 안드로이드에서는 늘 켜지고, PC에서는 `godot --path v2 -- --touch`로 켜서 시험한다.
## 터치 중에는 마우스를 붙잡지 않고, 손가락에서 흉내 낸 마우스 단추가 '쓰기'로 읽히지 않게 한다.

static var active := false

## 화면 버튼 이름. 안내 글의 {행동}은 "줍기 버튼", 조준 안내는 "[줍기]  줍기"처럼 쓴다.
const LABELS := {
	"jump": "점프", "run": "달리기", "attack": "쓰기", "aim": "겨누기", "use": "줍기",
	"feed": "연료", "campfire": "모닥불", "eat": "먹기", "craft": "제작", "inventory": "가방",
	"map": "지도", "missions": "임무", "pause": "메뉴", "descend": "내려가기",
}
## 버튼이 아닌 조작
const OTHER := {
	"move_forward": "스틱 위", "move_back": "아래", "move_left": "스틱 왼쪽", "move_right": "오른쪽",
	"tool_next": "도구 칸", "tool_prev": "도구 칸", "fullscreen": "",
}


static func detect() -> void:
	active = is_mobile() or "--touch" in OS.get_cmdline_user_args()


static func is_mobile() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("android")


## 게임으로 돌아갈 때: PC에서는 마우스를 붙잡고, 터치에서는 그대로 둔다.
static func capture_mouse() -> void:
	if not active:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## 안내 글 속 이름 ("줍기 버튼")
static func label(action: String) -> String:
	if action.begins_with("slot_"):
		return "도구 칸 " + action.substr(5)
	if LABELS.has(action):
		return "%s 버튼" % LABELS[action]
	return OTHER.get(action, "")


## 조준 안내 첫머리 ("[줍기]")
static func tag(action: String) -> String:
	return "[%s]" % LABELS.get(action, action)


## 화면 버튼이 눌린 것처럼 동작을 보낸다(_input·_unhandled_input까지 그대로 간다).
static func send(action: String, pressed: bool) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = pressed
	ev.strength = 1.0 if pressed else 0.0
	Input.parse_input_event(ev)


## 안드로이드 뒤로 가기 = Esc (일시정지, 창 닫기, 미니게임 그만두기)
static func send_escape() -> void:
	for pressed in [true, false]:
		var k := InputEventKey.new()
		k.keycode = KEY_ESCAPE
		k.physical_keycode = KEY_ESCAPE
		k.pressed = pressed
		Input.parse_input_event(k)
