class_name SaveGame
extends RefCounted
## 진행 저장. 불씨, 소지품, 강화, 시간, 위치, 모닥불, 봉화대를 JSON 한 파일에 담는다.
## 쓰기 도중 꺼져도 이전 기록이 남도록 임시 파일에 쓴 뒤 바꿔 끼운다.

const PATH := "user://ember_grove_2.json"
const VERSION := 1


static func exists() -> bool:
	return FileAccess.file_exists(PATH)


static func erase() -> void:
	if exists():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))


static func snapshot(world: Node) -> Dictionary:
	var fires := []
	for f in world.fires.get_children():
		if f.is_queued_for_deletion():
			continue
		var p: Vector3 = f.global_position
		fires.append({"x": p.x, "z": p.z, "fuel": f.state.fuel})
	var lit := []
	for b in world.beacons.get_children():
		if b.lit:
			lit.append(b.index)
	var pp: Vector3 = world.player.global_position
	return {
		"version": VERSION,
		"state": world.state.to_dict(),
		"player": {"x": pp.x, "y": pp.y, "z": pp.z, "yaw": world.player.rotation.y},
		"fires": fires,
		"beacons": lit,
	}


static func save_from(world: Node) -> bool:
	var text := JSON.stringify(snapshot(world))
	var tmp := PATH + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	f.close()
	var dir := DirAccess.open("user://")
	if dir == null:
		return false
	if dir.file_exists(PATH.get_file()):
		dir.remove(PATH.get_file())
	return dir.rename(tmp.get_file(), PATH.get_file()) == OK


static func read() -> Dictionary:
	if not exists():
		return {}
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return {}
	var data: Variant = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY or int(data.get("version", 0)) != VERSION:
		return {}
	return data


static func load_into(world: Node) -> bool:
	var data := read()
	if data.is_empty():
		return false
	world.state.load_dict(data.get("state", {}))
	for f in world.fires.get_children():
		f.queue_free()
	for f in data.get("fires", []):
		if typeof(f) == TYPE_DICTIONARY:
			var x := clampf(float(f.get("x", 0.0)), -TerrainField.HALF, TerrainField.HALF)
			var z := clampf(float(f.get("z", 0.0)), -TerrainField.HALF, TerrainField.HALF)
			world.add_campfire(Vector3(x, 0, z), clampf(float(f.get("fuel", 0.0)), 0.0, CampfireState.FUEL_MAX))
	var lit: Array = data.get("beacons", [])
	for b in world.beacons.get_children():
		b.lit = lit.has(b.index) or lit.has(float(b.index))
		b._refresh()
	world.state.beacons_lit = 0
	for b in world.beacons.get_children():
		if b.lit:
			world.state.beacons_lit += 1
	var p: Dictionary = data.get("player", {})
	var x := clampf(float(p.get("x", 0.0)), -TerrainField.HALF + 4, TerrainField.HALF - 4)
	var z := clampf(float(p.get("z", 3.0)), -TerrainField.HALF + 4, TerrainField.HALF - 4)
	world.player.global_position = Vector3(x, world.terrain.height_at(x, z) + 0.4, z)
	world.player.rotation.y = float(p.get("yaw", 0.0))
	world.last_day = world.state.day_number()
	world.forest.new_day(world.last_day)
	world._refresh_dig_sites(world.last_day)
	return true
