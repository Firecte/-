class_name Nickname
extends RefCounted
## 2.16 함께하기 닉네임과 채팅 글 다듬기. 동료 머리 위, 채팅, 들어옴·나감 알림에 이 이름이 나온다.
## 받은 글은 그대로 그리기만 한다(서식 해석 없음). 길이·보이지 않는 글자만 여기서 정리한다.

const MAX_LEN := 12
const CHAT_LEN := 120
const ADJ := ["날쌘", "용감한", "조용한", "따뜻한", "졸린", "씩씩한", "느긋한", "반짝이는", "수줍은", "배고픈", "부지런한", "엉뚱한"]
const NOUN := ["여우", "곰", "부엉이", "다람쥐", "수달", "너구리", "고슴도치", "사슴", "오소리", "산토끼", "까치", "반딧불"]


## 앞뒤 빈칸·줄바꿈·보이지 않는 글자를 빼고, 사이 빈칸은 하나로, 길이는 limit까지
static func tidy(text: String, limit: int) -> String:
	var out := ""
	var space := false
	for ch in text:
		var c := ch.unicode_at(0)
		if c < 32 or c == 127 or (c >= 0x200B and c <= 0x200F) or (c >= 0x202A and c <= 0x202E) or c == 0xFEFF:
			if c == 9 or c == 10 or c == 13:
				space = out != ""
			continue
		if ch == " " or c == 0x3000:
			space = out != ""
			continue
		if space:
			out += " "
			space = false
		out += ch
	return out.substr(0, limit).strip_edges()


## 이름에는 { }를 쓰지 않는다(알림 글의 조작 키 자리 표시와 헷갈리지 않게).
static func clean(text: String) -> String:
	return tidy(text.replace("{", "").replace("}", ""), MAX_LEN)


static func clean_chat(text: String) -> String:
	return tidy(text, CHAT_LEN)


static func valid(text: String) -> bool:
	return clean(text) != ""


## 이미 쓰는 이름이면 뒤에 숫자를 붙인다(동료 둘이 같은 이름을 골라도 구별되게).
static func unique(name: String, taken: Array) -> String:
	if not taken.has(name):
		return name
	for n in range(2, 100):
		var tail := str(n)
		var cand := name.substr(0, MAX_LEN - tail.length()) + tail
		if not taken.has(cand):
			return cand
	return name


## 아무 이름(주사위)
static func suggest(rng: RandomNumberGenerator) -> String:
	return ADJ[rng.randi_range(0, ADJ.size() - 1)] + NOUN[rng.randi_range(0, NOUN.size() - 1)]
