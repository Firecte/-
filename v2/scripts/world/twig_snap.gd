extends Node3D
## 꺾이는 곁가지 한 개 (2.14). 밑동을 축으로 아래로 휘어지다가 뚝 부러진다.
## 내가 꺾었으면 부러진 가지가 손으로 들어오고(그때 얻은 것을 보여 준다), 동료가 꺾었으면 떨어지며 사라진다.

const BEND_TIME := 0.26
const LIFE := 0.66

var world: Node
var kind := 0
var start := Transform3D()
var to_hand := true
var on_break := Callable()
var t := 0.0
var broke := false
var piece: MeshInstance3D
var from := Transform3D()
var fall_v := Vector3.ZERO


func setup(world_node: Node, tree_kind: int, at: Transform3D, leaf: Color, hand: bool, after_break: Callable = Callable()) -> void:
	world = world_node
	kind = tree_kind
	start = at
	to_hand = hand
	on_break = after_break
	piece = MeshInstance3D.new()
	piece.mesh = Twigs.mesh(tree_kind)
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.set_instance_shader_parameter("solo_leaf", Color(leaf.r, leaf.g, leaf.b, 1.0))
	add_child(piece)


func _ready() -> void:
	global_transform = start


func _process(delta: float) -> void:
	t += delta
	if not broke:
		# 손에 잡혀 아래로 휘어진다. 끝으로 갈수록 빨리, 부러지기 직전에 떨린다.
		var k := clampf(t / BEND_TIME, 0.0, 1.0)
		var bend := 0.8 * k * k + sin(t * 70.0) * 0.035 * k
		global_transform = start * Transform3D(Basis(Vector3(0, 0, 1), -bend), Vector3.ZERO)
		if t >= BEND_TIME:
			_break()
		return
	var u := clampf((t - BEND_TIME) / (LIFE - BEND_TIME), 0.0, 1.0)
	var e := u * u * (3.0 - 2.0 * u)
	if to_hand and world != null and is_instance_valid(world.player):
		var cam: Camera3D = world.player.camera
		var hand: Vector3 = cam.global_transform * Vector3(0.12, -0.3, -0.42)
		# 가지와 나무의 크기를 떼어 놓고 돌린 뒤 다시 곱한다(돌림은 크기 없는 기저끼리만 섞을 수 있다)
		var size := from.basis.x.length()
		var b0 := from.basis.orthonormalized()
		var b1 := (cam.global_transform.basis * Basis(Vector3.UP, PI * 0.5)).orthonormalized()
		var b := b0.slerp(b1, e).scaled(Vector3.ONE * size * lerpf(1.0, 0.35, e))
		global_transform = Transform3D(b, from.origin.lerp(hand, e))
	else:
		fall_v.y -= 9.8 * delta
		global_position += fall_v * delta
		rotate_object_local(Vector3(0, 0, 1), -delta * 3.0)
		piece.scale = Vector3.ONE * maxf(0.01, 1.0 - u)
	if u >= 1.0:
		queue_free()


func _break() -> void:
	broke = true
	from = global_transform
	var mid: Vector3 = global_transform * Twigs.MID
	if world != null:
		world.sound.play_at(world, mid, "snap_branch", -2.0, 25.0)
		Fx.burst(world, mid, "wood" if kind == 2 else "leaf")
		if to_hand:
			world.shake_camera(mid, 0.12)
	fall_v = Vector3(0, 0.6, 0)
	if on_break.is_valid():
		on_break.call()
