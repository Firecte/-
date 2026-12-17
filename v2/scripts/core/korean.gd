class_name Korean
extends RefCounted
## 한국어 조사. 앞말의 받침을 보고 이/가, 을/를, 은/는, 과/와, 으로/로를 골라 붙인다.
##   Korean.josa("돌곡괭이", "이")  -> "돌곡괭이가"
##   Korean.josa("돌도끼", "을")    -> "돌도끼를"
##   Korean.josa("화승총", "로")    -> "화승총으로"
## (2.12까지는 "%s이(가)"를 그대로 붙여 "돌곡괭이이(가)", "돌곡괭이이 있어야"처럼 보였다.)

## 받침이 있을 때 / 없을 때 쓰는 조사. 어느 쪽을 넘겨도 된다.
const PAIRS := {
	"이": ["이", "가"], "가": ["이", "가"],
	"을": ["을", "를"], "를": ["을", "를"],
	"은": ["은", "는"], "는": ["은", "는"],
	"과": ["과", "와"], "와": ["과", "와"],
	"이나": ["이나", "나"], "나": ["이나", "나"],
	"으로": ["으로", "로"], "로": ["으로", "로"],
}

## 숫자를 읽을 때의 받침: 영 일 이 삼 사 오 육 칠 팔 구 (ㄹ 받침은 일·칠·팔)
const DIGIT_FINAL := [true, true, false, true, false, false, true, true, true, false]
const DIGIT_RIEUL := [false, true, false, false, false, false, false, true, true, false]


static func josa(word: String, particle: String) -> String:
	var pair: Array = PAIRS.get(particle, [particle, particle])
	var fin := final_of(word)
	var use_first: bool = fin > 0
	if pair[0] == "으로" and fin == 8:
		use_first = false   # ㄹ 받침 뒤에는 '로' (예: 돌칼로)
	return word + (pair[0] if use_first else pair[1])


## 마지막으로 읽히는 글자의 받침 번호(0이면 받침 없음, 8이면 ㄹ). 괄호·띄어쓰기·문장부호는 건너뛴다.
static func final_of(word: String) -> int:
	var i := word.length() - 1
	while i >= 0:
		var c := word.unicode_at(i)
		if c >= 0xAC00 and c <= 0xD7A3:
			return (c - 0xAC00) % 28
		if c >= 48 and c <= 57:
			var d := c - 48
			return 8 if DIGIT_RIEUL[d] else (1 if DIGIT_FINAL[d] else 0)
		if (c >= 65 and c <= 90) or (c >= 97 and c <= 122):
			# 영문은 끝 글자로 어림한다: L은 ㄹ, M·N은 받침 있음, 나머지는 없음.
			var u := char(c).to_upper()
			return 8 if u == "L" else (4 if u == "M" or u == "N" else 0)
		i -= 1
	return 0
