class_name FishingModel
extends RefCounted
## 호수 낚시. 찌가 살짝 흔들리는 입질에 속지 말고, 크게 잠길 때 당긴다.
## 걸린 뒤에는 줄을 감되 팽팽해지면 손을 놓아 줄이 끊어지지 않게 한다.

enum Phase { WAIT, NIBBLE, BITE, REEL, CAUGHT, LOST }

const SPECIES := [
	{"id": "minnow", "name": "송사리", "weight": 60.0, "strength": 0.55, "reward": {"fish": 1}},
	{"id": "trout", "name": "송어", "weight": 25.0, "strength": 0.85, "reward": {"fish": 2}},
	{"id": "oilfish", "name": "기름치", "weight": 12.0, "strength": 1.0, "reward": {"fish": 1, "fish_oil": 1}},
	{"id": "carp", "name": "불꼬리 잉어", "weight": 3.0, "strength": 1.3, "reward": {"fish": 1, "stone": 2}},
]
const SLACK_LIMIT := 2.5

var phase := Phase.WAIT
var rng := RandomNumberGenerator.new()
var rod := 0
var species: Dictionary = {}
var wait := 4.0
var nibbles: Array[float] = []
var t := 0.0
var bite_window := 0.75
var bite_t := 0.0
var tension := 0.35
var progress := 0.0
var thrash := 0.0
var thrash_timer := 1.0
var slack := 0.0
var dip := 0.0
var message := ""


func start(seed_value: int, rod_level: int = 0) -> void:
	rng.seed = seed_value
	rod = rod_level
	species = _roll()
	wait = rng.randf_range(3.0, 7.0)
	nibbles.clear()
	for i in rng.randi_range(1, 3):
		nibbles.append(rng.randf_range(0.8, wait - 0.9))
	nibbles.sort()
	bite_window = 0.75 * (1.5 if rod_level > 0 else 1.0)
	phase = Phase.WAIT
	t = 0.0
	tension = 0.35
	progress = 0.0
	slack = 0.0
	message = "찌를 지켜보세요. 크게 잠길 때 클릭!"


func _roll() -> Dictionary:
	var weights: Array[float] = []
	var total := 0.0
	for s in SPECIES:
		var w: float = s["weight"]
		if rod > 0 and s["id"] == "carp":
			w *= 2.7
		elif rod > 0 and s["id"] == "oilfish":
			w *= 1.3
		weights.append(w)
		total += w
	var r := rng.randf() * total
	for i in SPECIES.size():
		r -= weights[i]
		if r <= 0.0:
			return SPECIES[i]
	return SPECIES[0]


func done() -> bool:
	return phase == Phase.CAUGHT or phase == Phase.LOST


func update(dt: float, holding: bool) -> void:
	match phase:
		Phase.WAIT, Phase.NIBBLE:
			t += dt
			var nib := false
			for n in nibbles:
				if t >= n and t < n + 0.3:
					nib = true
			phase = Phase.NIBBLE if nib else Phase.WAIT
			dip = 0.3 if nib else 0.0
			if t >= wait:
				phase = Phase.BITE
				bite_t = 0.0
				dip = 1.0
				message = "지금 당기세요!"
		Phase.BITE:
			bite_t += dt
			if bite_t > bite_window:
				_lose("늦었습니다. 물고기가 미끼만 먹고 달아났어요")
		Phase.REEL:
			_reel(dt, holding)


## 클릭. 기다리는 중이나 입질 때 당기면 물고기가 달아난다.
func press() -> void:
	match phase:
		Phase.WAIT:
			_lose("너무 일찍 당겼습니다")
		Phase.NIBBLE:
			_lose("입질에 속았습니다. 물고기가 놀라 달아났어요")
		Phase.BITE:
			phase = Phase.REEL
			dip = 0.6
			thrash_timer = rng.randf_range(0.6, 1.4)
			message = "%s! 꾹 눌러 감고, 줄이 팽팽하면 놓으세요" % species["name"]


func _reel(dt: float, holding: bool) -> void:
	var s: float = species["strength"]
	thrash_timer -= dt
	if thrash_timer <= 0.0:
		thrash = rng.randf_range(0.5, 1.0) * s
		thrash_timer = rng.randf_range(0.9, 1.9)
	thrash = maxf(0.0, thrash - dt * 1.6)
	if holding:
		tension += (0.42 * s + thrash * 0.9) * dt
		progress += 0.16 / s * dt * (1.0 if tension < 0.85 else 0.5)
	else:
		tension += (thrash * 0.5 - 0.55) * dt
		progress -= 0.03 * s * dt
	tension = clampf(tension, 0.0, 1.2)
	progress = clampf(progress, 0.0, 1.0)
	slack = slack + dt if tension < 0.05 else 0.0
	dip = 0.4 + thrash * 0.4
	if tension >= 1.0:
		_lose("줄이 끊어졌습니다")
	elif slack >= SLACK_LIMIT:
		_lose("줄이 너무 느슨해서 빠져나갔어요")
	elif progress >= 1.0:
		phase = Phase.CAUGHT
		dip = 0.0
		message = "%s 낚았습니다!" % Korean.josa(species["name"], "을")


func _lose(why: String) -> void:
	phase = Phase.LOST
	dip = 0.0
	message = why


func rewards() -> Dictionary:
	return species["reward"].duplicate() if phase == Phase.CAUGHT else {}
