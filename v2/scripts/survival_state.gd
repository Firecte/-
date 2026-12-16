class_name SurvivalState
extends RefCounted
## 불씨의 숲 2.0의 핵심 규칙. 화면이나 노드와 분리해 헤드리스 테스트로 검증한다.
## 플레이어는 등불 속 불씨를 들고 다닌다. 불씨는 빛, 온기, 모닥불의 씨앗이며
## 꺼진 뒤 잿불 유예 시간 안에 되살리지 못하면 죽는다.

const DAY_SECONDS := 720.0
const NIGHT_SECONDS := 480.0
const PERIOD := DAY_SECONDS + NIGHT_SECONDS
const START_CLOCK := 60.0

const EMBER_MAX := 100.0
const EMBER_DECAY_DAY := 0.09
const EMBER_DECAY_NIGHT := 0.16
const EMBER_RUN_FACTOR := 1.4
const EMBER_FIRE_RECHARGE := 4.0
const EMBER_RELIGHT := 12.0
const ASH_GRACE := 45.0
const CAMPFIRE_EMBER_COST := 15.0
const CAMPFIRE_BRANCHES := 3

## 연료별로 불씨가 되살아나는 양. 사냥에서 얻는 기름이 가장 크다.
const FUEL := {"branch": 8.0, "resin": 20.0, "tallow": 30.0}
const ITEM_NAMES := {
	"branch": "나뭇가지", "resin": "송진", "tallow": "짐승 기름",
	"meat": "생고기", "cooked": "구운 고기",
}

var clock := START_CLOCK
var ember := 80.0
var life := 100.0
var warmth := 100.0
var ash_timer := 0.0
var dead := false
var death_reason := ""
var near_fire := false
var running := false
## 서리귀가 가까이 있을 때 초당 깎이는 체온. 월드가 매 프레임 채운다.
var frost_pressure := 0.0
var inventory := {}
var notes: Array[String] = []


func _init() -> void:
	_reset_inventory()


func _reset_inventory() -> void:
	inventory = {"branch": 3, "resin": 0, "tallow": 0, "meat": 0, "cooked": 0}


func note(text: String) -> void:
	notes.append(text)


func take_notes() -> Array[String]:
	var out := notes.duplicate()
	notes.clear()
	return out


func is_night() -> bool:
	return fmod(clock, PERIOD) >= DAY_SECONDS


func day_number() -> int:
	return int(clock / PERIOD) + 1


## 0(한밤)~1(한낮). 해 뜨고 지는 구간을 부드럽게 잇는다.
func daylight() -> float:
	var t := fmod(clock, PERIOD)
	var dawn := smoothstep(-60.0, 60.0, t if t < PERIOD - 60.0 else t - PERIOD)
	var dusk := 1.0 - smoothstep(DAY_SECONDS - 90.0, DAY_SECONDS + 30.0, t)
	return clampf(minf(dawn, dusk), 0.0, 1.0)


func seconds_to_switch() -> int:
	var t := fmod(clock, PERIOD)
	return int(ceil((PERIOD if t >= DAY_SECONDS else DAY_SECONDS) - t))


func ember_out() -> bool:
	return ember <= 0.0


## 등불 빛의 반경(m). 불씨가 약할수록 어둠이 가까워진다.
func light_radius() -> float:
	if ember_out():
		return 1.2
	return 3.0 + 10.0 * ember / EMBER_MAX


func tick(dt: float) -> void:
	if dead:
		return
	clock += dt
	_tick_ember(dt)
	if dead:
		return
	_tick_warmth(dt)


func _tick_ember(dt: float) -> void:
	if not ember_out():
		if near_fire:
			ember = minf(EMBER_MAX, ember + EMBER_FIRE_RECHARGE * dt)
			return
		var rate := EMBER_DECAY_NIGHT if is_night() else EMBER_DECAY_DAY
		if running:
			rate *= EMBER_RUN_FACTOR
		ember = maxf(0.0, ember - rate * dt)
		if ember_out():
			ash_timer = ASH_GRACE
			note("불씨가 꺼졌습니다! %d초 안에 Q로 연료를 넣거나 모닥불로 가세요" % int(ASH_GRACE))
		return
	if near_fire:
		ember = EMBER_RELIGHT
		ash_timer = 0.0
		note("모닥불에서 불씨를 다시 옮겨 붙였습니다")
		return
	ash_timer -= dt
	if ash_timer <= 0.0:
		die("불씨가 완전히 꺼졌습니다")


func _tick_warmth(dt: float) -> void:
	var rate: float
	if near_fire:
		rate = 10.0
	elif ember_out():
		rate = -4.0
	elif is_night():
		# 밝은 불씨일수록 밤의 냉기를 막아 준다.
		rate = -1.6 * (1.0 - 0.7 * ember / EMBER_MAX)
	else:
		rate = 2.0
	warmth = clampf(warmth + (rate - frost_pressure) * dt, 0.0, 100.0)
	if warmth <= 0.0:
		life -= 3.0 * dt
	elif warmth > 60.0 and life < 100.0:
		life = minf(100.0, life + 0.15 * dt)
	if life <= 0.0:
		die("추위에 쓰러졌습니다")


## 남은 공간에 가장 알맞은 연료를 고른다. 낭비가 적은 쪽을 우선한다.
func pick_fuel() -> String:
	var room := EMBER_MAX - ember
	var best := ""
	var smallest := ""
	for kind in ["branch", "resin", "tallow"]:
		if inventory[kind] <= 0:
			continue
		if smallest == "":
			smallest = kind
		if FUEL[kind] <= room + 0.01:
			best = kind
	return best if best != "" else smallest


## Q. 불씨에 연료를 넣는다. 잿불 상태에서도 되살릴 수 있다.
func feed_ember() -> String:
	if dead:
		return ""
	if EMBER_MAX - ember < 1.0:
		note("불씨가 이미 가득합니다")
		return ""
	var kind := pick_fuel()
	if kind == "":
		note("넣을 연료가 없습니다. 나무에서 가지를 꺾거나 사냥하세요")
		return ""
	inventory[kind] -= 1
	var revived := ember_out()
	ember = minf(EMBER_MAX, ember + FUEL[kind])
	ash_timer = 0.0
	note(("잿불에서 불씨를 되살렸습니다 · " if revived else "불씨에 ") + "%s +%d" % [ITEM_NAMES[kind], int(FUEL[kind])])
	return kind


func can_plant_campfire() -> String:
	if inventory["branch"] < CAMPFIRE_BRANCHES:
		return "나뭇가지 %d개가 필요합니다" % CAMPFIRE_BRANCHES
	if ember < CAMPFIRE_EMBER_COST + 5.0:
		return "불씨가 너무 약해 나눌 수 없습니다"
	return ""


## F. 불씨 일부를 덜어 모닥불을 피운다. 성공하면 true.
func plant_campfire() -> bool:
	var why := can_plant_campfire()
	if why != "":
		note(why)
		return false
	inventory["branch"] -= CAMPFIRE_BRANCHES
	ember -= CAMPFIRE_EMBER_COST
	note("불씨를 나눠 모닥불을 피웠습니다")
	return true


func add(kind: String, amount: int = 1) -> void:
	inventory[kind] = inventory.get(kind, 0) + amount


## E. 불 옆이면 생고기를 굽고, 구운 고기를 먹는다.
func eat() -> String:
	if near_fire and inventory["meat"] > 0:
		inventory["meat"] -= 1
		inventory["cooked"] += 1
		note("고기를 구웠습니다")
	if inventory["cooked"] > 0:
		inventory["cooked"] -= 1
		life = minf(100.0, life + 35.0)
		warmth = minf(100.0, warmth + 15.0)
		note("구운 고기를 먹었습니다 · 생명 +35")
		return "cooked"
	if inventory["meat"] > 0:
		inventory["meat"] -= 1
		life = minf(100.0, life + 8.0)
		note("생고기를 먹었습니다 · 생명 +8")
		return "meat"
	note("먹을 것이 없습니다")
	return ""


func hurt(amount: float, reason: String) -> void:
	if dead:
		return
	life -= amount
	if life <= 0.0:
		die(reason)


func die(reason: String) -> void:
	if dead:
		return
	dead = true
	life = 0.0
	death_reason = reason
	_reset_inventory()
	inventory["branch"] = 0


## 다음 아침, 새 불씨로 다시 시작한다.
func respawn() -> void:
	dead = false
	death_reason = ""
	life = 100.0
	warmth = 100.0
	ember = 60.0
	ash_timer = 0.0
	_reset_inventory()
	clock = ceil(clock / PERIOD) * PERIOD + START_CLOCK
	note("새 불씨를 받아 다시 시작합니다")
