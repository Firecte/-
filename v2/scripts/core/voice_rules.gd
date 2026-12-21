class_name VoiceRules
extends RefCounted
## 2.17 음성 대화 규칙(노드와 분리해 헤드리스로 검사한다).
## 마이크 소리를 16kHz 한 줄로 줄이고, 40ms씩 묶어 ADPCM으로 보낸다. 받는 쪽은 사람마다 음량·음소거·거리를 본다.

const RATE := 16000
## 묶음 하나의 표본 수(40ms)
const PACKET := 640
## 계속 켜기에서 말소리로 볼 크기(RMS)와, 말이 끊긴 뒤 조금 더 보내는 시간(초)
const GATE := 0.012
const HANG := 0.4
## 받는 쪽 소리 대기열 한도(초): 넘으면 묶음을 버려 늦어지지 않게 한다
## 2.18: 달릴 때(화면이 잠깐 멈출 때) 묶음이 몰려 와 버려지며 말이 뭉개졌다 → 0.22에서 0.35로
const MAX_QUEUE := 0.35
## 2.18: 대기열이 이보다 길면 조용한 묶음(말과 말 사이)을 버려 지연을 따라잡는다
const CATCHUP := 0.18
## 조용한 묶음으로 볼 크기(RMS)
const QUIET := 0.015
## 2.18: 마이크에서 한 번에 이보다 많이 쌓여 있으면(화면이 멈췄던 뒤) 오래된 것을 버리고 최근 것만 보낸다(초)
const MIC_KEEP := 0.12
## 말이 끊긴 뒤 다시 시작할 때 앞에 까는 고요(초): 늦게 온 묶음 때문에 끊기지 않게(2.18: 0.06 → 0.12)
const PREBUFFER := 0.12
## 2.18: 말하는 도중 대기열이 이만큼 아래로 비면 짧은 고요를 깔아 다시 여유를 둔다(뚝뚝 끊김 막기)
const LOW_WATER := 0.02
const REFILL := 0.08
## 받는 쪽 소리 대기열의 크기(초)
const BUFFER := 1.0
## 가까운 사람 목소리가 더 크게: 이 거리까지는 그대로, 멀면 줄되 바닥 아래로는 줄지 않는다
const NEAR := 12.0
const FAR := 140.0
const FLOOR := 0.3
## 한 사람이 1초에 보낼 수 있는 묶음 수(방장이 넘는 것은 버린다)
## 2.18: 보내는 쪽 화면이 멈췄다 풀리면 묶음이 몰려 나간다 → 40에서 60으로(보통 25)
const MAX_RATE := 60


## 스테레오 입력을 한 줄로 합치고 ratio(입력 표본률 / 16000)만큼 줄인다(구간 평균).
## carry = {"pos", "sum", "cnt"}: 이어지는 호출 사이에 남은 것
static func downmix(buf: PackedVector2Array, ratio: float, carry: Dictionary) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	if ratio <= 0.0:
		return out
	var pos: float = carry.get("pos", 0.0)
	var sum: float = carry.get("sum", 0.0)
	var cnt: int = carry.get("cnt", 0)
	for v in buf:
		sum += (v.x + v.y) * 0.5
		cnt += 1
		pos += 1.0
		if pos >= ratio:
			pos -= ratio
			out.append(sum / float(cnt))
			sum = 0.0
			cnt = 0
	carry["pos"] = pos
	carry["sum"] = sum
	carry["cnt"] = cnt
	return out


static func to_int16(f: PackedFloat32Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(f.size())
	for i in f.size():
		out[i] = clampi(int(round(f[i] * 32767.0)), -32768, 32767)
	return out


static func to_frames(s: PackedInt32Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(s.size())
	for i in s.size():
		var v := float(s[i]) / 32768.0
		out[i] = Vector2(v, v)
	return out


## 소리 크기(RMS, 0~1)
static func level(f: PackedFloat32Array) -> float:
	if f.is_empty():
		return 0.0
	var acc := 0.0
	for x in f:
		acc += x * x
	return sqrt(acc / float(f.size()))


static func level_int(s: PackedInt32Array) -> float:
	if s.is_empty():
		return 0.0
	var acc := 0.0
	for x in s:
		var v := float(x) / 32768.0
		acc += v * v
	return sqrt(acc / float(s.size()))


## 보낼지: "ptt"면 키를 누른 동안, "open"이면 말소리가 들릴 때(끊긴 뒤 HANG초 더).
## hang: 남은 덤 시간(초). [보낼지, 새 hang]
static func should_send(mode: String, held: bool, lvl: float, hang: float, delta: float, gate: float = GATE) -> Array:
	if mode == "off":
		return [false, 0.0]
	if mode == "open":
		if lvl >= gate:
			return [true, HANG]
		var left := maxf(0.0, hang - delta)
		return [left > 0.0, left]
	return [held, 0.0]


## 2.19: 누르고 말하기에서 마지막으로 뗀 뒤 마이크 장치를 열어 두는 시간(초).
## 누를 때마다 장치를 새로 열면 여는 동안의 첫마디가 잘린다. 대화가 오가는 동안은 열어 두고(보내지는 않음) 조용해지면 닫는다.
const PTT_WARM := 90.0


## 2.18: 마이크를 실제로 열어 둘지. 끄기면 안 열고, 누르고 말하기는 처음 누를 때 열어 뗀 뒤 tail초까지 열어 둔다.
static func mic_wanted(mode: String, held: bool, since_release: float, tail: float = PTT_WARM) -> bool:
	match mode:
		"off":
			return false
		"open":
			return true
	return held or since_release < tail


## 다음 마이크 방식(N 키): 누르고 말하기 → 계속 켜기 → 끄기 → 누르고 말하기
static func next_mode(mode: String) -> String:
	match mode:
		"ptt":
			return "open"
		"open":
			return "off"
	return "ptt"


## 2.18: 받은 묶음을 대기열에 넣을지. queued: 지금 대기열(초), lvl: 묶음 소리 크기.
## 너무 밀렸으면 버리고, 조금 밀렸으면 조용한 묶음만 버려 말소리는 지키면서 지연을 줄인다.
static func keep_packet(queued: float, lvl: float) -> bool:
	if queued > MAX_QUEUE:
		return false
	if queued > CATCHUP and lvl < QUIET:
		return false
	return true


## 2.18: 마이크에 쌓인 표본 중 버릴 수(오래된 것부터). avail: 쌓인 수, rate: 마이크 표본률
static func mic_skip(avail: int, rate: float) -> int:
	return maxi(0, avail - int(MIC_KEEP * rate))


## 거리에 따른 크기(가까운 사람 더 크게를 끄면 늘 1)
static func distance_gain(dist: float, near_on: bool) -> float:
	if not near_on or dist <= NEAR:
		return 1.0
	var k := clampf((dist - NEAR) / (FAR - NEAR), 0.0, 1.0)
	return lerpf(1.0, FLOOR, k)


## 최종 음량(배수): 전체 × 사람별 × 거리. 음소거면 0.
static func gain(master: float, person: float, dist: float, near_on: bool, muted: bool) -> float:
	if muted:
		return 0.0
	return clampf(master, 0.0, 2.0) * clampf(person, 0.0, 2.0) * distance_gain(dist, near_on)
