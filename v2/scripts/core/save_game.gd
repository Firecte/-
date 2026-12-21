class_name SaveGame
extends RefCounted
## 한 판의 저장. 내 PC의 user:// 폴더(EmberGrove2)에 JSON으로 남긴다.
## 2.1(버전 2)은 숲의 시드, 벤 나무, 캔 채집물, 떨어진 물건, 탈것, 지도 안개, 안내 단계까지 담는다.
## 쓰는 도중 꺼져도 망가지지 않게 임시 파일에 쓴 뒤 바꿔 끼운다.
## 2.13: 바꿔 끼우기 전에 직전 저장을 .bak으로 남기고, 본 파일을 못 읽으면 .bak에서 이어 한다.
## 2.16: "builds"(지은 집·밭: 자리, 방향, 단계, 문, 작물, 심은 시각)가 더해졌다. 형식 번호는 그대로(없으면 빈 목록).
## 2.17: "builds"에 화덕(연료)·침대·울타리·보관 상자(물건)가, "state"에 다시 시작할 집("home")이 더해졌다.

const PATH := "user://ember_grove_2_1.json"
const VERSION := 2
const MAX_PICKUPS := 240

## 실제로 읽고 쓰는 경로. 검사와 캡처는 다른 파일로 바꿔 내 저장을 건드리지 않는다.
static var path := PATH


static func exists() -> bool:
	return FileAccess.file_exists(path) or FileAccess.file_exists(backup_path())


static func backup_path() -> String:
	return path + ".bak"


static func erase() -> void:
	for p in [path, backup_path(), path + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


## 저장된 숲의 시드. 없거나 읽을 수 없으면 0.
static func peek_seed() -> int:
	var d := read()
	if d.is_empty():
		return 0
	return int(d.get("seed", 0))


static func snapshot(world: Node) -> Dictionary:
	var fires := []
	for f in world.fires.get_children():
		# 2.17 집 화덕은 집과 함께 "builds"에 남는다
		if not f.hearth:
			fires.append({"x": f.global_position.x, "y": f.global_position.y, "z": f.global_position.z, "fuel": f.state.fuel})
	var beacons := []
	for b in world.beacons.get_children():
		beacons.append(b.lit)
	var pickups := []
	for p in world.pickups.get_children():
		if p.taken or pickups.size() >= MAX_PICKUPS:
			continue
		# 2.19: 남은 시간(l)과 도구 닳음(w)도 남긴다(전에는 불러오면 모두 20분·새것)
		pickups.append({"id": p.id, "n": p.amount, "x": p.global_position.x, "y": p.global_position.y, "z": p.global_position.z,
			"l": snappedf(p.life_left(), 1.0), "w": p.wear})
	# 2.18 꽂아 둔 횃불
	var torches := []
	if world.torches != null:
		for st in world.torches.get_children():
			if st.lit() and not st.is_queued_for_deletion():
				torches.append([snappedf(st.global_position.x, 0.01), snappedf(st.global_position.y, 0.01), snappedf(st.global_position.z, 0.01), snappedf(st.time_left, 0.1)])
	var vehicles := []
	for v in world.vehicles.get_children():
		vehicles.append(v.to_dict())
	var p: Vector3 = world.player_position()
	return {
		"version": VERSION,
		"seed": world.world_seed,
		"state": world.state.to_dict(),
		"player": {"x": p.x, "y": p.y, "z": p.z, "yaw": world.player.rotation.y, "held": world.player.held},
		"fires": fires,
		"torches": torches,
		"beacons": beacons,
		"felled": world.forest.saved_felled(),
		"cutting": world.forest.saved_cutting(),
		"branches": world.forest.saved_branches(),
		"twigs": world.forest.saved_twigs(),
		"gathered": world.scatter.saved(),
		"scatter_layout": world.scatter.LAYOUT,
		"pickups": pickups,
		"vehicles": vehicles,
		"builds": world.builds.to_save(),
		"fog": world.fog_bytes(),
		"tutorial": world.tutorial.to_dict(),
		"ended": world.ended,
		"gun_loaded": world.interact.gun_loaded,
	}


static func save_from(world: Node) -> bool:
	var data := snapshot(world)
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data))
	f.close()
	# 방금 쓴 임시 파일이 제대로 읽히는지 먼저 본다.
	if _parse(tmp).is_empty():
		return false
	var dir := DirAccess.open("user://")
	if dir == null:
		return false
	var main := path.get_file()
	var bak := backup_path().get_file()
	if dir.file_exists(main):
		if dir.file_exists(bak):
			dir.remove(bak)
		if dir.rename(main, bak) != OK:
			return false
	if dir.rename(tmp.get_file(), main) != OK:
		# 바꿔 끼우기에 실패하면 직전 저장을 되돌려 놓는다.
		if dir.file_exists(bak) and not dir.file_exists(main):
			dir.copy(backup_path(), path)
		return false
	return true


static func read() -> Dictionary:
	var d := _parse(path)
	if d.is_empty():
		d = _parse(backup_path())
	return d


static func _parse(p: String) -> Dictionary:
	if not FileAccess.file_exists(p):
		return {}
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		return {}
	# JSON.parse_string은 깨진 파일에서 오류를 찍으므로 조용히 읽는다(백업으로 넘어가면 그만).
	var json := JSON.new()
	if json.parse(f.get_as_text()) != OK or not json.data is Dictionary:
		return {}
	var d: Dictionary = json.data
	if int(d.get("version", 0)) != VERSION:
		return {}
	return d


## 저장한 판을 지금 숲에 되살린다. 시드가 다르면 false(숲을 다시 만들어야 한다).
static func load_into(world: Node) -> bool:
	var d := read()
	if d.is_empty() or int(d.get("seed", 0)) != world.world_seed:
		return false
	return apply(world, d)


static func apply(world: Node, d: Dictionary) -> bool:
	# 2.19: 배치판 표시가 없는 저장은 2.18(도구 칸 "hotbar"가 있음) 아니면 2.17 이전이다
	if not d.has("scatter_layout"):
		var st: Variant = d.get("state", {})
		d["scatter_layout"] = 2 if st is Dictionary and (st as Dictionary).has("hotbar") else 1
	world.state.load_dict(d.get("state", {}))
	apply_world(world, d)
	for p in world.pickups.get_children():
		p.free()
	for pd in d.get("pickups", []):
		if pd is Dictionary and Items.storable(str(pd.get("id", ""))):
			var id := str(pd.id)
			var life := clampf(float(pd.get("l", 0.0)), 30.0, World.DEATH_DROP_LIFE) if pd.has("l") else 0.0
			world.spawn_pickup(id, clampi(int(pd.get("n", 1)), 1, 99), Vector3(float(pd.get("x", 0)), float(pd.get("y", 0)), float(pd.get("z", 0))), Vector3.ZERO,
				true, life, Durability.clean_left(id, pd.get("w", -1)))
	world.load_fog(str(d.get("fog", "")))
	world.tutorial.load_dict(d.get("tutorial", {}))
	world.interact.gun_loaded = bool(d.get("gun_loaded", false))
	var pd2: Dictionary = d.get("player", {})
	var x := clampf(float(pd2.get("x", 0)), -TerrainField.HALF + 24.0, TerrainField.HALF - 24.0)
	var z := clampf(float(pd2.get("z", 3)), -TerrainField.HALF + 24.0, TerrainField.HALF - 24.0)
	world.player.global_position = Vector3(x, world.terrain.height_at(x, z) + 0.4, z)
	world.player.rotation.y = float(pd2.get("yaw", 0))
	world.last_day = world.state.day_number()
	world.forest.new_day(world.last_day, false)
	world.scatter.new_day(world.last_day)
	world.spawner.refresh_dig_sites(world.last_day)
	var held := str(pd2.get("held", "hand"))
	world.player.held = "hand"
	world.player.sync_hotbar()
	if held in Hotbar.ORDER:
		world.player.select(held, false)
	return true


## 숲의 상태(모닥불, 봉화대, 벤 나무, 캔 채집물, 탈것)만 되살린다. LAN 참가자도 이것을 받는다.
static func apply_world(world: Node, d: Dictionary) -> void:
	for f in world.fires.get_children():
		f.free()
	if world.torches != null:
		for st in world.torches.get_children():
			st.free()
		var tl: Variant = d.get("torches", [])
		if tl is Array:
			for td in tl:
				if td is Array and td.size() >= 4:
					var tp := Vector3(float(td[0]), float(td[1]), float(td[2]))
					if tp.is_finite() and absf(tp.x) < TerrainField.HALF and absf(tp.z) < TerrainField.HALF:
						world.add_torch(tp, clampf(float(td[3]), 1.0, SurvivalState.TORCH_SECONDS))
	for fd in d.get("fires", []):
		if fd is Dictionary:
			world.add_campfire(Vector3(float(fd.get("x", 0)), float(fd.get("y", 0)), float(fd.get("z", 0))), clampf(float(fd.get("fuel", 0)), 0.0, CampfireState.FUEL_MAX))
	var lit: Array = d.get("beacons", [])
	var bs: Array = world.beacons.get_children()
	for i in bs.size():
		bs[i].lit = i < lit.size() and bool(lit[i])
		bs[i]._refresh()
	var twigs: Variant = d.get("twigs", {})
	world.forest.apply_saved(d.get("felled", {}), d.get("branches", {}), twigs if twigs is Dictionary else {})
	var cut: Variant = d.get("cutting", {})
	if cut is Dictionary:
		world.forest.apply_cutting(cut)
	# 2.19: 예전 배치판으로 저장한 캔 자리는 지금 번호로 옮긴다
	var gathered: Variant = d.get("gathered", {})
	if gathered is Dictionary:
		world.scatter.apply_saved(world.scatter.remap_saved(gathered, int(d.get("scatter_layout", world.scatter.LAYOUT))))
	var vs: Array = d.get("vehicles", [])
	for v in world.vehicles.get_children():
		for vd in vs:
			if vd is Dictionary and str(vd.get("kind", "")) == v.kind:
				v.global_position = Vector3(float(vd.get("x", 0)), float(vd.get("y", 0)), float(vd.get("z", 0)))
				v.rotation.y = float(vd.get("yaw", 0))
				v.repaired = bool(vd.get("repaired", false))
				v._refresh_look()
				break
	# 2.16 지은 집과 밭(2.15 이전 저장에는 없다)
	world.builds.apply_saved(d.get("builds", []))
	world.ended = bool(d.get("ended", false))
	world.ending_shown = world.ended
