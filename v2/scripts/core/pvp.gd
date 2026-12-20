class_name Pvp
extends RefCounted
## 2.17 함께하기에서 서로 공격하기. 때린 쪽 화면에서 맞혔는지 보고, 방장이 거리·빠르기·켜짐을 확인한 뒤
## 맞은 사람에게 알린다. 생명이 0이 되면 보통 죽음과 같다(가방을 잃고 야영지에서 다시 시작).
## 방장이 끄고 켤 수 있고(모두에게 보인다), 다시 시작하거나 막 들어온 사람은 잠깐 보호된다.
## 값과 판정은 노드와 분리해 헤드리스로 검사한다.

## 무기별 데미지(생명 100 기준)
const DAMAGE := {
	"hand": 4,
	"knife": 8,
	"torch": 6,
	"pickaxe": 9,
	"axe": 10,
	"spear": 14,
	"spear_throw": 18,
	"gun": 35,
}
## 손에 든 것으로 닿는 거리(m). 던진 창과 총은 맞힌 곳에서 판정한다.
const REACH := {
	"hand": 2.4,
	"knife": 2.4,
	"torch": 2.8,
	"pickaxe": 2.6,
	"axe": 2.6,
	"spear": 3.1,
	"spear_throw": 40.0,
	"gun": 120.0,
}
## 같은 사람이 다음에 때릴 수 있기까지(초). 손에 든 것의 휘두르기 간격보다 조금 짧게 잡는다.
const GAP := {
	"hand": 0.3,
	"knife": 0.34,
	"torch": 0.35,
	"pickaxe": 0.42,
	"axe": 0.42,
	"spear": 0.42,
	"spear_throw": 0.5,
	"gun": 0.5,
}
## 다시 시작하거나 막 들어온 뒤 보호되는 시간(초)
const PROTECT := 10.0
## 방장이 거리를 볼 때 더 봐주는 거리(위치가 늦게 오는 것)
const SLACK := 2.5
## 동료 몸의 판정 상자: 발에서 머리까지, 반지름
const BODY_BOTTOM := 0.05
const BODY_TOP := 1.85
const BODY_RADIUS := 0.42


static func weapon_ok(w: String) -> bool:
	return DAMAGE.has(w)


static func damage(w: String) -> int:
	return int(DAMAGE.get(w, 0))


static func reach(w: String) -> float:
	return float(REACH.get(w, 0.0))


## 손에 든 것과 가방으로 근접 무기를 고른다(짐승 때리기와 같게: 손이면서 창이 있으면 창으로 찌른다)
static func melee_weapon(held: String, has_spear: bool) -> String:
	match held:
		"spear":
			return "spear"
		"axe", "pickaxe", "torch", "knife":
			return held
		"hand":
			return "spear" if has_spear else "hand"
	# 2.18: 낚싯대·삽처럼 손에 보이기만 하는 도구는 맨손과 같다
	if held in Hotbar.PASSIVE:
		return "spear" if has_spear else "hand"
	return "hand"


## 광선(origin, 단위 dir)이 발이 base인 사람의 몸을 맞히면 맞힌 곳까지의 거리, 아니면 -1
static func ray_body(origin: Vector3, dir: Vector3, base: Vector3, max_dist: float) -> float:
	var a := base + Vector3(0, BODY_BOTTOM, 0)
	var b := base + Vector3(0, BODY_TOP, 0)
	# 광선과 세로 선분 사이 가장 가까운 점
	var u := dir
	var v := b - a
	var w := origin - a
	var uu := u.dot(u)
	var uv := u.dot(v)
	var vv := v.dot(v)
	var uw := u.dot(w)
	var vw := v.dot(w)
	var den := uu * vv - uv * uv
	var s := 0.0
	var t := 0.0
	if den < 0.000001:
		t = clampf(vw / vv, 0.0, 1.0)
		s = maxf(0.0, (uv * t - uw) / uu)
	else:
		s = (uv * vw - vv * uw) / den
		t = (uu * vw - uv * uw) / den
		if t < 0.0 or t > 1.0:
			t = clampf(t, 0.0, 1.0)
			s = (uv * t - uw) / uu
		s = maxf(s, 0.0)
	if s > max_dist:
		return -1.0
	var p := origin + u * s
	var q := a + v * t
	if p.distance_to(q) > BODY_RADIUS:
		return -1.0
	return s


## 점(날아가는 창끝)이 사람 몸 안에 들었나
static func point_in_body(p: Vector3, base: Vector3) -> bool:
	if p.y < base.y + BODY_BOTTOM - 0.1 or p.y > base.y + BODY_TOP + 0.1:
		return false
	return Vector2(p.x - base.x, p.z - base.z).length() < BODY_RADIUS + 0.12


## 방장이 확인한다. 빈 글이면 맞힌 것으로 친다.
## gap: 이 공격자가 지난번에 맞힌 뒤 지난 초(처음이면 큰 값). protect_left: 맞은 사람의 남은 보호 초.
static func why_not(on: bool, w: String, dist: float, gap: float, target_dead: bool, protect_left: float, target_name: String) -> String:
	if not on:
		return "서로 공격이 꺼져 있어요 (방장이 켤 수 있어요)"
	if not weapon_ok(w):
		return "없는 무기입니다"
	if target_dead:
		return "%s 이미 쓰러졌어요" % Korean.josa(target_name, "은")
	if protect_left > 0.0:
		return "%s 막 다시 시작해서 %d초 동안 보호돼요" % [Korean.josa(target_name, "은"), ceili(protect_left)]
	if dist > reach(w) + SLACK:
		return "너무 멀어요"
	if gap < float(GAP.get(w, 0.4)) * 0.7:
		return "너무 빨라요"
	return ""


## 맞은 사람이 보는 글
static func hurt_note(by_name: String, dmg: int, w: String) -> String:
	var how := ""
	match w:
		"spear_throw":
			how = "던진 창에 "
		"gun":
			how = "총에 "
	return "%s님에게 %s맞았습니다 (-%d)" % [by_name, how, dmg]


static func down_reason(by_name: String) -> String:
	return "%s님에게 쓰러졌습니다" % by_name
