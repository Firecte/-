extends StaticBody3D
## 2.17 다 지은 집 안의 풀 침대. 누워 보면({use}) 다시 시작할 곳이 이 집이 된다.
## 쓰러지면 야영지 대신 이 침대 곁에서 일어난다(집이 남아 있는 동안).

var house: Node


func _ready() -> void:
	add_to_group("bed")


func world() -> Node:
	return house.world if house != null else null


func is_home() -> bool:
	var w: Node = world()
	if w == null or w.state == null or not w.state.has_home():
		return false
	return w.state.home.distance_to(global_position) < 1.2


func describe() -> String:
	return "내 침대 · 여기서 다시 시작해요" if is_home() else "침대"


func actions() -> Array[String]:
	if is_home():
		return ["쓰러지면 야영지 대신 이 침대 곁에서 일어나요"]
	return [Controls.hint("use", "누워 보기 (다시 시작할 곳으로 정하기)")]


## 침대 곁 일어날 자리(방 가운데 쪽)
func wake_spot() -> Vector3:
	return global_transform * Vector3(-0.95, 0.35, 0.0)
