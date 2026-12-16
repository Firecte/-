extends SceneTree
## 모든 스크립트를 불러 문법 오류를 찾는다. 사용: godot --headless --path . --script res://tests/check_scripts.gd

func _init() -> void:
	var bad := 0
	var files: Array[String] = []
	_walk("res://scripts", files)
	for f in files:
		var s: Script = load(f)
		if s == null or not s.can_instantiate():
			print("FAIL ", f)
			bad += 1
	print("checked ", files.size(), " scripts, ", bad, " failed")
	quit(1 if bad > 0 else 0)


func _walk(dir: String, out: Array[String]) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for sub in d.get_directories():
		_walk(dir + "/" + sub, out)
	for f in d.get_files():
		if f.ends_with(".gd"):
			out.append(dir + "/" + f)
