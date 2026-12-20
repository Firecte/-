class_name SurvivalState
extends RefCounted
## 불씨의 숲 2.1의 핵심 규칙. 화면이나 노드와 분리해 헤드리스 테스트로 검증한다.
## 플레이어는 허리에 찬 등불 속 불씨를 지킨다. 불씨는 빛, 온기, 모닥불의 씨앗이며
## 꺼진 뒤 잿불 유예 시간 안에 되살리지 못하면 죽는다. 맨손으로 시작해 도구를 만들어 간다.

const DAY_SECONDS := 720.0
const NIGHT_SECONDS := 480.0
const PERIOD := DAY_SECONDS + NIGHT_SECONDS
const START_CLOCK := 60.0

const BASE_EMBER_MAX := 100.0
const EMBER_DECAY_DAY := 0.09
const EMBER_DECAY_NIGHT := 0.16
const EMBER_RUN_FACTOR := 1.4
const EMBER_DRENCH_FACTOR := 8.0
const EMBER_RAIN_FACTOR := 0.7
## 2.13: 모래폭풍 피해 두 배 (불씨가 +60% → +120% 더 빨리 닳는다)
const EMBER_SANDSTORM_FACTOR := 1.2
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
const SCARF_RELIEF := 0.25
const TORCH_SECONDS := 240.0
## 탈것의 불씨 엔진은 등불의 불씨를 나눠 받아 달린다.
const VEHICLE_FACTOR := {"car": 1.5, "boat": 1.25, "plane": 2.0}

var clock := START_CLOCK
var ember := 80.0
var life := 100.0
var warmth := 100.0
var ash_timer := 0.0
var dead := false
## 2.18: 쓰러질 때 가방에 있던 물건(월드가 그 자리에 떨군 뒤 비운다)
var death_drop := {}
var death_reason := ""
var near_fire := false
var running := false
## 깊은 물에 몸이 잠기면 불씨가 젖는다.
var drenched := false
## 비(0~1), 모래폭풍(0~1), 나무 아래나 지붕 밑이면 sheltered. 월드가 매 프레임 채운다.
var rain := 0.0
var sandstorm := 0.0
var sheltered := false
## 지금 서 있는 곳의 사막 정도(0~1). 사막은 낮에 덥고 밤에 춥다.
var desert := 0.0
var vehicle := ""
## 손에 든 횃불이 타는 남은 시간(초). 0이면 꺼져 있다.
var torch_time := 0.0
## 서리귀가 가까이 있을 때 초당 깎이는 체온. 월드가 매 프레임 채운다.
var frost_pressure := 0.0
var beacons_lit := 0
var inventory := {}
var tools := {}
## 2.18 도구 닳음(Durability): 도구 id → 남은 횟수. 없으면 새것.
var wear := {}
## 2.18 방금 부서진 도구(월드가 소리를 내고 손을 비운 뒤 비운다)
var broke: Array[String] = []
## 2.18 아래 도구 칸의 차례(Hotbar). 맨손이 늘 첫 칸.
var hotbar: Array = ["hand"]
## 2.17: 누워 본 침대 자리. 쓰러지면 야영지 대신 이 집에서 다시 시작한다(없으면 INF).
var home := Vector3.INF
var upgrades := {"wick": 0, "glass": 0, "cloak": 0, "rod": 0, "net": 0, "bellows": 0, "scarf": 0}
## 2.14: "banished"(쫓아낸 서리귀·재귀)도 기본 키에 넣는다. 전에는 저장은 되는데 불러올 때 빠져
## 엔딩 화면의 '쫓아낸 그림자'가 이어하기 뒤 0으로 돌아갔다.
var stats := {"hunted": 0, "birds": 0, "fish": 0, "moths": 0, "minigames": 0, "fires": 0, "deaths": 0,
	"felled": 0, "crafted": 0, "shots": 0, "banished": 0, "harvests": 0, "big_fish": 0, "built": 0}
var notes: Array[String] = []
## 2.13: 고른 캐릭터(Characters)와 임무 진행(Missions: 임무 id → 센 수, 끝낸 임무는 -1)
var character := "dodam"
var missions := {}


func _init() -> void:
	_reset_inventory()
	for id in Items.TOOLS:
		tools[id] = false


func _reset_inventory() -> void:
	inventory = {}
	for id in Items.DATA:
		inventory[id] = 0
	inventory["branch"] = 2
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
		if Items.TOOLS.has(id):
			tools[id] = true
		else:
			add(id, int(rewards[id]))


func spend(id: String, amount: int = 1) -> bool:
	if count(id) < amount:
		return false
	inventory[id] = count(id) - amount
	return true


func has_home() -> bool:
	return home.is_finite()


func has_tool(id: String) -> bool:
	return bool(tools.get(id, false))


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


## 해 질 녘(밤 3분 전부터)
func is_dusk() -> bool:
	var t := fmod(clock, PERIOD)
	return t > DAY_SECONDS - 180.0 and t < DAY_SECONDS + 60.0


# ── 불씨 ─────────────────────────────────────────────

func ember_max() -> float:
	return BASE_EMBER_MAX + 25.0 * int(upgrades["glass"])


func ember_ratio() -> float:
	return ember / ember_max()


func ember_out() -> bool:
	return ember <= 0.0


## 강화와 봉화대가 불씨의 소모를 줄이고, 비와 모래폭풍, 탈것은 늘린다.
func decay_rate() -> float:
	var rate := EMBER_DECAY_NIGHT if is_night() else EMBER_DECAY_DAY
	if running:
		rate *= EMBER_RUN_FACTOR
	if drenched:
		rate *= EMBER_DRENCH_FACTOR
	if not sheltered:
		rate *= 1.0 + EMBER_RAIN_FACTOR * rain * (1.0 - desert)
		rate *= 1.0 + EMBER_SANDSTORM_FACTOR * sandstorm
	if vehicle != "":
		rate *= float(VEHICLE_FACTOR.get(vehicle, 1.0))
	rate *= 1.0 - WICK_RELIEF * int(upgrades["wick"])
	rate *= 1.0 - BEACON_DECAY_RELIEF * beacons_lit
	rate *= Characters.ember_factor(character)
	return rate


## 등불 빛의 반경(m). 불씨가 약할수록 어둠이 가까워진다. 손에 든 횃불이 빛을 보탠다.
func light_radius() -> float:
	var r := 1.2 if ember_out() else 3.0 + 10.0 * minf(1.0, ember / BASE_EMBER_MAX)
	if torch_time > 0.0:
		r = maxf(r, 10.0)
	return r


func tick(dt: float) -> void:
	if dead:
		return
	clock += dt
	if torch_time > 0.0:
		torch_time = maxf(0.0, torch_time - dt * (1.0 + rain))
		if torch_time <= 0.0:
			note("횃불이 다 타서 꺼졌습니다")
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
			note("불씨가 꺼졌습니다! %d초 안에 연료를 넣거나({feed}) 모닥불로 가세요" % int(ASH_GRACE))
		return
	if near_fire and not drenched:
		ember = EMBER_RELIGHT
		ash_timer = 0.0
		note("모닥불에서 불씨를 다시 옮겨 붙였습니다")
		return
	ash_timer -= dt
	if ash_timer <= 0.0:
		die("%d초 안에 불씨를 되살리지 못했어요" % int(ASH_GRACE))


## 잿불일 때 죽기까지 남은 초 (화면에 보이는 숫자). 2.13까지는 0부터 거꾸로 올라갔다.
func ash_left() -> int:
	return int(ceil(ash_timer)) if ember_out() else 0


func cold_relief() -> float:
	return (1.0 - CLOAK_RELIEF * int(upgrades["cloak"])) * (1.0 - SCARF_RELIEF * int(upgrades["scarf"]))


func _tick_warmth(dt: float) -> void:
	var rate: float
	if near_fire:
		rate = 10.0
	elif ember_out():
		rate = -4.0
	elif is_night():
		# 밝은 불씨일수록 밤의 냉기를 막아 준다. 사막의 밤은 더 춥다.
		rate = -1.6 * (1.0 - 0.7 * minf(1.0, ember / BASE_EMBER_MAX)) * (1.0 + 0.6 * desert)
		rate *= cold_relief()
	else:
		rate = 2.0 + 2.0 * desert
	if drenched:
		rate -= 3.0
	if rain > 0.0 and not sheltered and not near_fire:
		rate -= 1.2 * rain * (1.0 - desert)
	if torch_time > 0.0 and rate < 0.0:
		rate *= 0.7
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
		note("넣을 연료가 없습니다. 나뭇가지를 꺾거나 미니게임으로 연료를 모으세요")
		return ""
	spend(kind)
	var revived := ember_out()
	ember = minf(ember_max(), ember + Items.fuel_value(kind))
	ash_timer = 0.0
	note(("잿불에서 불씨를 되살렸습니다 · " if revived else "불씨에 ") + "%s +%d" % [Items.label(kind), int(Items.fuel_value(kind))])
	return kind


## 모닥불에 넣기 가장 좋은 것: 통나무 → 나뭇가지 → 그 밖의 연료 순.
func pick_camp_fuel() -> String:
	for id in Items.CAMP_ORDER:
		if count(id) > 0:
			return id
	return ""


func can_plant_campfire() -> String:
	if count("branch") < CAMPFIRE_BRANCHES:
		return "나뭇가지 %d개가 필요합니다" % CAMPFIRE_BRANCHES
	if ember < CAMPFIRE_EMBER_COST + 5.0:
		return "불씨가 너무 약해 나눌 수 없습니다"
	if drenched:
		return "물속에서는 불을 피울 수 없습니다"
	if vehicle != "":
		return "탈것에서 내려야 불을 피울 수 있습니다"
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


## 횃불에 불씨를 옮겨 붙인다. 손에 들고 있는 동안 탄다.
func light_torch() -> bool:
	if torch_time > 0.0:
		return true
	if count("torch") <= 0:
		note("횃불이 없습니다. 나뭇가지와 송진으로 만드세요")
		return false
	if ember_out():
		note("불씨가 꺼져 횃불을 붙일 수 없습니다")
		return false
	spend("torch")
	torch_time = TORCH_SECONDS
	note("횃불에 불씨를 옮겨 붙였습니다")
	return true


# ── 음식 ─────────────────────────────────────────────

## R. 불 옆이면 날것을 굽고, 지금 몸에 가장 알맞은 음식을 먹는다.
func eat() -> String:
	if near_fire:
		for raw in Items.RAW_FOODS:
			if count(raw) > 0:
				spend(raw)
				add(Items.DATA[raw]["cooks_to"])
				note("%s 구웠습니다" % Korean.josa(Items.label(raw), "을"))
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
	warmth = clampf(warmth + float(Items.DATA[pick]["warmth"]), 0.0, 100.0)
	note("%s 먹었습니다 · 생명 +%d" % [Korean.josa(Items.label(pick), "을"), int(Items.DATA[pick]["life"])])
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
	torch_time = 0.0
	vehicle = ""
	stats["deaths"] += 1
	# 2.18: 가방 물건과 도구는 쓰러진 자리에 모두 떨군다(월드가 death_drop을 보고 바닥에 놓는다).
	# 도구의 닳음(wear)은 남겨 두어 다시 주우면 그대로 이어 쓴다.
	death_drop = {}
	for id in inventory:
		if int(inventory[id]) > 0:
			death_drop[id] = int(inventory[id])
	for id in tools:
		if tools[id]:
			death_drop[id] = 1
			tools[id] = false
	hotbar = ["hand"]
	_reset_inventory()
	inventory["branch"] = 0
	inventory["berry"] = 0


## 다음 아침, 새 불씨로 다시 시작한다. 도구와 강화, 봉화대는 남는다.
## next_morning: 혼자일 때만 다음 날 아침으로 넘어간다(2.17: 함께할 때는 모두의 시계를 지킨다)
func respawn(next_morning: bool = true) -> void:
	dead = false
	death_reason = ""
	life = 100.0
	warmth = 100.0
	ember = 60.0
	ash_timer = 0.0
	drenched = false
	torch_time = 0.0
	vehicle = ""
	_reset_inventory()
	if next_morning:
		clock = ceil(clock / PERIOD) * PERIOD + START_CLOCK
	note("새 불씨를 받아 다시 시작합니다")


# ── 저장 ─────────────────────────────────────────────

func to_dict() -> Dictionary:
	return {
		"clock": clock, "ember": ember, "life": life, "warmth": warmth,
		"ash_timer": ash_timer, "dead": dead, "death_reason": death_reason,
		"beacons_lit": beacons_lit, "inventory": inventory.duplicate(), "tools": tools.duplicate(),
		"upgrades": upgrades.duplicate(), "stats": stats.duplicate(), "torch_time": torch_time,
		"character": character, "missions": missions.duplicate(),
		"home": [home.x, home.y, home.z] if has_home() else [],
		"wear": wear.duplicate(), "hotbar": hotbar.duplicate(),
	}


## 손상되거나 조작된 값은 허용 범위로 되돌린다.
func load_dict(d: Dictionary) -> void:
	clock = clampf(float(d.get("clock", START_CLOCK)), 0.0, 1.0e9)
	life = clampf(float(d.get("life", 100.0)), 0.0, 100.0)
	warmth = clampf(float(d.get("warmth", 100.0)), 0.0, 100.0)
	beacons_lit = clampi(int(d.get("beacons_lit", 0)), 0, BEACON_COUNT)
	var up: Dictionary = d.get("upgrades", {})
	for k in upgrades:
		var cap := 1 if k == "scarf" else Shop.max_level(k)
		upgrades[k] = clampi(int(up.get(k, 0)), 0, cap)
	ember = clampf(float(d.get("ember", 80.0)), 0.0, ember_max())
	ash_timer = clampf(float(d.get("ash_timer", 0.0)), 0.0, ASH_GRACE)
	dead = bool(d.get("dead", false))
	death_reason = str(d.get("death_reason", ""))
	torch_time = clampf(float(d.get("torch_time", 0.0)), 0.0, TORCH_SECONDS)
	if ember_out() and ash_timer <= 0.0 and not dead:
		ash_timer = ASH_GRACE
	var inv: Dictionary = d.get("inventory", {})
	for id in Items.DATA:
		inventory[id] = clampi(int(inv.get(id, 0)), 0, 9999)
	var tl: Dictionary = d.get("tools", {})
	for id in Items.TOOLS:
		tools[id] = bool(tl.get(id, false))
	wear = Durability.clean(d.get("wear", {}))
	hotbar = Hotbar.sync(Hotbar.clean(d.get("hotbar", [])), self)
	var st: Dictionary = d.get("stats", {})
	for k in stats:
		stats[k] = maxi(0, int(st.get(k, 0)))
	# 2.12 이전 저장에는 없다: 처음 캐릭터(도담)와 빈 임무로 이어 한다.
	character = Characters.valid(str(d.get("character", "dodam")))
	home = Vector3.INF
	var hv: Variant = d.get("home", [])
	if hv is Array and hv.size() == 3:
		var hp := Vector3(float(hv[0]), float(hv[1]), float(hv[2]))
		if hp.is_finite() and absf(hp.x) < TerrainField.HALF and absf(hp.z) < TerrainField.HALF:
			home = hp
	missions = Missions.clean(d.get("missions", {}))
