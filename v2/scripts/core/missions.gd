class_name Missions
extends RefCounted
## 임무 (2.13). 첫날 안내(Tutorial)와 따로, 숲 곳곳에서 할 일을 정해 두고 해내면 보상을 준다.
## 진행은 SurvivalState.missions(임무 id → 센 수, 끝내고 보상을 받은 임무는 -1)에 남아 저장된다.
## 셀 사건은 월드의 tutorial_event()로 들어오는 이름과 같다.

const LIST := [
	{"id": "campfire", "title": "내 모닥불", "text": "가지를 모아 모닥불 피우기 ({campfire})", "need": 1, "events": ["campfire"], "reward": {"resin": 2}},
	{"id": "lumber", "title": "나무꾼의 하루", "text": "나무를 쓰러뜨려 통나무로 다 쪼개기", "need": 5, "events": ["felled"], "reward": {"charcoal": 2}},
	{"id": "quarry", "title": "돌 캐는 사람", "text": "곡괭이로 바위나 유황 바위 캐기", "need": 3, "events": ["mine"], "reward": {"stone": 1}},
	{"id": "hunter", "title": "사냥꾼", "text": "토끼·사슴·멧돼지 사냥하기", "need": 3, "events": ["hunt"], "reward": {"tallow": 2}},
	{"id": "angler", "title": "물가의 낚시꾼", "text": "물고기 낚기", "need": 3, "events": ["fish"], "reward": {"fish_oil": 2}},
	{"id": "birder", "title": "하늘 사냥", "text": "창이나 화승총으로 새 잡기", "need": 2, "events": ["bird"], "reward": {"bullet": 2, "powder": 1}},
	{"id": "cook", "title": "모닥불 요리사", "text": "고기나 생선 굽기", "need": 3, "events": ["cook"], "reward": {"resin": 2}},
	{"id": "games", "title": "숲의 솜씨꾼", "text": "미니게임에서 보상 받기", "need": 4, "events": ["minigame"], "reward": {"stone": 1}},
	{"id": "repair", "title": "고장 난 탈것", "text": "자동차·배·수상비행기 중 하나 고치기", "need": 1, "events": ["repair"], "reward": {"powder": 2}},
	{"id": "storm", "title": "모래폭풍 피하기", "text": "사막 모래폭풍을 청록 깃발 오두막 안에서 넘기기", "need": 1, "events": ["storm_sheltered"], "reward": {"stone": 1}},
	{"id": "wraiths", "title": "밤을 지키는 불", "text": "횃불·창·총으로 서리귀나 재귀 쫓아내기", "need": 3, "events": ["banish"], "reward": {"stone": 1}},
	{"id": "nights", "title": "세 번의 밤", "text": "살아서 아침 맞기", "need": 3, "events": ["dawn"], "reward": {"stone": 2}},
	{"id": "beacon", "title": "첫 봉화", "text": "봉화대 하나에 불씨 옮기기", "need": 1, "events": ["beacon"], "reward": {"charcoal": 3}},
	# 2.16
	{"id": "house", "title": "내 집", "text": "짓기 창({build})에서 집터를 놓고 문까지 달기", "need": 1, "events": ["house_done"], "reward": {"stone": 2}},
	{"id": "farmer", "title": "첫 수확", "text": "밭에 씨앗을 심어 거두기 (돌괭이로 밭 일구기)", "need": 2, "events": ["harvest"], "reward": {"carrot_seed": 2, "pumpkin_seed": 1}},
	{"id": "big_fish", "title": "큰 물고기", "text": "대형 어종 낚기", "need": 1, "events": ["big_fish"], "reward": {"fish_oil": 3}},
]


static func find(id: String) -> Dictionary:
	for m in LIST:
		if m["id"] == id:
			return m
	return {}


static func count(s: SurvivalState, id: String) -> int:
	return int(s.missions.get(id, 0))


static func done(s: SurvivalState, id: String) -> bool:
	return count(s, id) < 0


static func done_count(s: SurvivalState) -> int:
	var n := 0
	for m in LIST:
		if done(s, m["id"]):
			n += 1
	return n


## 사건 하나를 센다. 이번에 끝난 임무를 돌려주고, 보상은 바로 가방에 넣는다.
static func event(s: SurvivalState, ev: String) -> Array[Dictionary]:
	var finished: Array[Dictionary] = []
	if s.dead:
		return finished
	for m in LIST:
		var id: String = m["id"]
		if done(s, id) or not (ev in m["events"]):
			continue
		var c := count(s, id) + 1
		if c >= int(m["need"]):
			s.missions[id] = -1
			s.grant(m["reward"])
			finished.append(m)
		else:
			s.missions[id] = c
	return finished


## 화면 구석에 보여 줄 임무: 많이 해낸 것부터 n개
static func active(s: SurvivalState, n: int) -> Array[Dictionary]:
	var open: Array[Dictionary] = []
	for m in LIST:
		if not done(s, m["id"]):
			open.append(m)
	open.sort_custom(func(a, b):
		var ra := float(count(s, a["id"])) / float(a["need"])
		var rb := float(count(s, b["id"])) / float(b["need"])
		if absf(ra - rb) > 0.001:
			return ra > rb
		return LIST.find(a) < LIST.find(b))
	return open.slice(0, n)


static func line(s: SurvivalState, m: Dictionary) -> String:
	var need: int = m["need"]
	if need > 1:
		return "%s  %d/%d" % [m["text"], mini(count(s, m["id"]), need), need]
	return m["text"]


## 저장에서 읽은 값을 허용 범위로 (모르는 임무는 버린다)
static func clean(raw: Variant) -> Dictionary:
	var out := {}
	if not raw is Dictionary:
		return out
	var d: Dictionary = raw
	for m in LIST:
		var id: String = m["id"]
		if d.has(id):
			out[id] = clampi(int(d[id]), -1, int(m["need"]))
	return out
