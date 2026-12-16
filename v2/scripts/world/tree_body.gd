extends StaticBody3D
## 나무 한 그루의 충돌체. 조준하면 숲에게 이름과 할 수 있는 일을 묻는다.

var forest: Node
var index := 0


func _ready() -> void:
	add_to_group("tree_body")


func describe() -> String:
	return forest.describe(index)


func actions() -> Array[String]:
	return forest.actions(index)
