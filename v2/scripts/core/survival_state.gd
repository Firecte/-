class_name SurvivalState
extends RefCounted
## 불씨의 숲 2.0의 핵심 규칙. 화면이나 노드와 분리해 헤드리스 테스트로 검증한다.
## 플레이어는 등불 속 불씨를 들고 다닌다. 불씨는 빛, 온기, 모닥불의 씨앗이며
## 꺼진 뒤 잿불 유예 시간 안에 되살리지 못하면 죽는다.

const DAY_SECONDS := 720.0
const NIGHT_SECONDS := 480.0
const PERIOD := DAY_SECONDS + NIGHT_SECONDS
const START_CLOCK := 60.0

const BASE_EMBER_MAX := 100.0
const EMBER_DECAY_DAY := 0.09
const EMBER_DECAY_NIGHT := 0.16
const EMBER_RUN_FACTOR := 1.4
const EMBER_DRENCH_FACTOR := 8.0
const EMBER_FIRE_RECHARGE := 4.0
const EMBER_RELIGHT := 12.0
const ASH_GRACE := 45.0
const CAMPFIRE_EMBER_COST := 15.0
const CAMPFIRE_BRANCHES := 3
const BEACON_COUNT := 3
const BEACON_EMBER_COST := 25.0
const BEACON_DECAY_RELIEF := 0.15
const WICK_RELIEF := 0.12
const CLOAK_RELIEF := 0.35

var clock := START_CLOCK
var ember := 80.0
var life := 100.0
var warmth := 100.0
var ash_timer := 0.0
var dead := false
var death_reason := ""
var near_fire := false
var running := false
## 깊은 물에 몸이 잠기면 불씨가 젖는다.
var drenched := false
## 서리귀가 가까이 있을 때 초당 깎이는 체온. 월드가 매 프레임 채운다.
var frost_pressure := 0.0
var beacons_lit := 0
var inventory := {}
var upgrades := {"wick": 0, "glass": 0, "cloak": 0, "rod": 0, "net": 0, "bellows": 0}
var stats := {"hunted": 0, "fish": 0, "moths": 0, "minigames": 0, "fires": 0, "deaths": 0}
var notes: Array[String] = []


func _init() -> void:
	_reset_inventory()


func _reset_inventory() -> void:
	inventory = {}
	for id in Items.DATA:
		inventory[id] = 0
	inventory["branch"] = 3
	inventory["berry"] = 2


func note(text: String) -> void:
	notes.append(text)


func take_notes() -> Array[String]:
	var out := notes.duplicate()
	notes.clear()
	return out


func count(id: String) -> int:
	return int(inventory.get(id, 0))


func add(id: String, amount: int = 1) -> void:
	inventory[id] = count(id) + amount


func grant(rewards: Dictionary) -> void:
	for id in rewards:
		add(id, int(rewards[id]))


func spend(id: String, amount: int = 1) -> bool:
	if count(id) < amount:
		return false
	inventory[id] = count(id) - amount
	return true


# ── 시간 ─────────────────────────────────────────────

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


# ── 불씨 ─────────────────────────────────────────────

func ember_max() -> float:
	return BASE_EMBER_MAX + 25.0 * int(upgrades["glass"])


func ember_ratio() -> float:
	return ember / ember_max()


func ember_out() -> bool:
	return ember <= 0.0


## 강화와 봉화대가 불씨의 소모를 줄인다.
func decay_rate() -> float:
	var rate := EMBER_DECAY_NIGHT if is_night() else EMBER_DECAY_DAY
	if running:
		rate *= EMBER_RUN_FACTOR
	if drenched:
		rate *= EMBER_DRENCH_FACTOR
	rate *= 1.0 - WICK_RELIEF * int(upgrades["wick"])
	rate *= 1.0 - BEACON_DECAY_RELIEF * beacons_lit
	return rate


## 등불 빛의 반경(m). 불씨가 약할수록 어둠이 가까워진다.
func light_radius() -> float:
	if ember_out():
		return 1.2
	return 3.0 + 10.0 * minf(1.0, ember / BASE_EMBER_MAX)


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
		if near_fire and not drenched:
			ember = minf(ember_max(), ember + EMBER_FIRE_RECHARGE * dt)
			return
		ember = maxf(0.0, ember - decay_rate() * dt)
		if ember_out():
			ash_timer = ASH_GRACE
			note("불씨가 꺼졌습니다! %d초 안에 Q로 연료를 넣거나 모닥불로 가세요" % int(ASH_GRACE))
		return
	if near_fire and not drenched:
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
		rate = -1.6 * (1.0 - 0.7 * minf(1.0, ember / BASE_EMBER_MAX))
		rate *= 1.0 - CLOAK_RELIEF * int(upgrades["cloak"])
	else:
		rate = 2.0
	if drenched:
		rate -= 3.0
	warmth = clampf(warmth + (rate - frost_pressure) * dt, 0.0, 100.0)
	if warmth <= 0.0:
		life -= 3.0 * dt
	elif warmth > 60.0 and life < 100.0:
		life = minf(100.0, life + 0.15 * dt)
	if life <= 0.0:
		die("추위에 쓰러졌습니다")


## 남은 공간에 가장 알맞은 연료를 고른다. 낭비가 적은 쪽을 우선한다.
func pick_fuel() -> String:
	var room := ember_max() - ember
	var best := ""
	var smallest := ""
	for id in Items.FUEL_ORDER:
		if count(id) <= 0:
			continue
		if smallest == "":
			smallest = id
		if Items.fuel_value(id) <= room + 0.01:
			best = id
	return best if best != "" else smallest


func fuel_reserve() -> float:
	var total := 0.0
	for id in Items.FUEL_ORDER:
		total += Items.fuel_value(id) * count(id)
	return total


## Q. 불씨에 연료를 넣는다. 잿불 상태에서도 되살릴 수 있다.
func feed_ember(id: String = "") -> String:
	if dead:
		return ""
	if ember_max() - ember < 1.0:
		note("불씨가 이미 가득합니다")
		return ""
	if drenched:
		note("물속에서는 불씨에 연료를 넣을 수 없습니다")
		return ""
	var kind := id if id != "" else pick_fuel()
	if kind == "" or count(kind) <= 0 or Items.fuel_value(kind) <= 0.0:
		note("넣을 연료가 없습니다. 가지를 꺾거나 미니게임으로 연료를 모으세요")
		return ""
	spend(kind)
	var revived := ember_out()
	ember = minf(ember_max(), ember + Items.fuel_value(kind))
	ash_timer = 0.0
	note(("잿불에서 불씨를 되살렸습니다 · " if revived else "불씨에 ") + "%s +%d" % [Items.label(kind), int(Items.fuel_value(kind))])
	return kind


func can_plant_campfire() -> String:
	if count("branch") < CAMPFIRE_BRANCHES:
		return "나뭇가지 %d개가 필요합니다" % CAMPFIRE_BRANCHES
	if ember < CAMPFIRE_EMBER_COST + 5.0:
		return "불씨가 너무 약해 나눌 수 없습니다"
	if drenched:
		return "물속에서는 불을 피울 수 없습니다"
	return ""


## F. 불씨 일부를 덜어 모닥불을 피운다. 성공하면 true.
func plant_campfire() -> bool:
	var why := can_plant_campfire()
	if why != "":
		note(why)
		return false
	spend("branch", CAMPFIRE_BRANCHES)
	ember -= CAMPFIRE_EMBER_COST
	stats["fires"] += 1
	note("불씨를 나눠 모닥불을 피웠습니다")
	return true


## 봉화대에 불씨를 나눠 영원히 타오르게 한다.
func light_beacon() -> bool:
	if ember < BEACON_EMBER_COST + 10.0:
		note("봉화대를 밝히려면 불씨가 %d 이상 필요합니다" % int(BEACON_EMBER_COST + 10.0))
		return false
	ember -= BEACON_EMBER_COST
	beacons_lit = mini(BEACON_COUNT, beacons_lit + 1)
	if beacons_lit >= BEACON_COUNT:
		note("세 봉화대가 모두 타오릅니다. 숲에 불이 돌아왔습니다!")
	else:
		note("봉화대가 타오릅니다 · 불씨가 %d%% 느리게 줄어듭니다" % int(BEACON_DECAY_RELIEF * 100.0 * beacons_lit))
	return true


# ── 음식 ─────────────────────────────────────────────

## R. 불 옆이면 날것을 굽고, 지금 몸에 가장 알맞은 음식을 먹는다.
func eat() -> String:
	if near_fire:
		for raw in Items.RAW_FOODS:
			if count(raw) > 0:
				spend(raw)
				add(Items.DATA[raw]["cooks_to"])
				note("%s을(를) 구웠습니다" % Items.label(raw))
				break
	var missing := 100.0 - life
	var best := ""
	var smallest := ""
	for id in Items.FOOD_ORDER:
		if count(id) <= 0:
			continue
		if smallest == "":
			smallest = id
		if float(Items.DATA[id]["life"]) <= missing + 5.0:
			best = id
	var pick := best if best != "" else smallest
	if pick == "":
		note("먹을 것이 없습니다")
		return ""
	spend(pick)
	life = minf(100.0, life + float(Items.DATA[pick]["life"]))
	warmth = minf(100.0, warmth + float(Items.DATA[pick]["warmth"]))
	note("%s을(를) 먹었습니다 · 생명 +%d" % [Items.label(pick), int(Items.DATA[pick]["life"])])
	return pick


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
	stats["deaths"] += 1
	_reset_inventory()
	inventory["branch"] = 0
	inventory["berry"] = 0


## 다음 아침, 새 불씨로 다시 시작한다. 강화와 봉화대는 남는다.
func respawn() -> void:
	dead = false
	death_reason = ""
	life = 100.0
	warmth = 100.0
	ember = 60.0
	ash_timer = 0.0
	drenched = false
	_reset_inventory()
	clock = ceil(clock / PERIOD) * PERIOD + START_CLOCK
	note("새 불씨를 받아 다시 시작합니다")


# ── 저장 ─────────────────────────────────────────────

func to_dict() -> Dictionary:
	return {
		"clock": clock, "ember": ember, "life": life, "warmth": warmth,
		"ash_timer": ash_timer, "dead": dead, "death_reason": death_reason,
		"beacons_lit": beacons_lit, "inventory": inventory.duplicate(),
		"upgrades": upgrades.duplicate(), "stats": stats.duplicate(),
	}


## 손상되거나 조작된 값은 허용 범위로 되돌린다.
func load_dict(d: Dictionary) -> void:
	clock = clampf(float(d.get("clock", START_CLOCK)), 0.0, 1.0e9)
	life = clampf(float(d.get("life", 100.0)), 0.0, 100.0)
	warmth = clampf(float(d.get("warmth", 100.0)), 0.0, 100.0)
	beacons_lit = clampi(int(d.get("beacons_lit", 0)), 0, BEACON_COUNT)
	var up: Dictionary = d.get("upgrades", {})
	for k in upgrades:
		upgrades[k] = clampi(int(up.get(k, 0)), 0, Shop.max_level(k))
	ember = clampf(float(d.get("ember", 80.0)), 0.0, ember_max())
	ash_timer = clampf(float(d.get("ash_timer", 0.0)), 0.0, ASH_GRACE)
	dead = bool(d.get("dead", false))
	death_reason = str(d.get("death_reason", ""))
	if ember_out() and ash_timer <= 0.0 and not dead:
		ash_timer = ASH_GRACE
	var inv: Dictionary = d.get("inventory", {})
	for id in Items.DATA:
		inventory[id] = clampi(int(inv.get(id, 0)), 0, 9999)
	var st: Dictionary = d.get("stats", {})
	for k in stats:
		stats[k] = maxi(0, int(st.get(k, 0)))
