extends StaticBody3D
## 쓰러진 나무 줄기의 충돌체. 조준하면 줄기(felled_tree)에게 이름과 할 일을 묻는다.

var tree: Node


func _ready() -> void:
	add_to_group("fallen_log")


func describe() -> String:
	return tree.describe()


func actions() -> Array[String]:
	return tree.actions()
