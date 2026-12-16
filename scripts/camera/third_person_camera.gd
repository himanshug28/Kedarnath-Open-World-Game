extends Node3D
## Over-the-shoulder third-person camera with collision, zoom and
## mouse + touch input. The rig is top_level: it follows the player but
## never inherits the character's rotation.

@export var target_path: NodePath
@export var mouse_sensitivity := 0.0022
@export var touch_sensitivity := 0.35
@export var min_pitch_deg := -60.0
@export var max_pitch_deg := 35.0
@export var min_distance := 1.6
@export var max_distance := 6.5
@export var start_distance := 3.6
@export var distance_step := 0.45
@export var shoulder_offset := 0.42
@export var pivot_height := 1.5
@export var follow_speed := 14.0
@export var collision_margin := 0.22
@export var collision_mask: int = 1  ## World layer

var _yaw := 0.0
var _pitch := deg_to_rad(-8.0)
var _distance := 3.6
var _current_distance := 3.6
var _target: Node3D
var _space: PhysicsDirectSpaceState3D

@onready var camera: Camera3D = $Camera3D


func _ready() -> void:
	top_level = true
	if target_path != NodePath():
		_target = get_node_or_null(target_path) as Node3D
	if _target == null:
		_target = get_parent() as Node3D
	_space = get_world_3d().direct_space_state
	_distance = start_distance
	_current_distance = start_distance
	if _target != null:
		global_position = _target.global_position + Vector3(0, pivot_height, 0)


func get_yaw_basis() -> Basis:
	return Basis(Vector3.UP, _yaw)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_rotate(Vector2(event.relative.x, event.relative.y) * mouse_sensitivity)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_distance = clampf(_distance - distance_step, min_distance, max_distance)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_distance = clampf(_distance + distance_step, min_distance, max_distance)
		elif event.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _rotate(delta: Vector2) -> void:
	_yaw -= delta.x
	_pitch = clampf(_pitch - delta.y, deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))


func _process(delta: float) -> void:
	var touch_delta := TouchBridge.consume_camera_delta()
	if touch_delta != Vector2.ZERO:
		_rotate(touch_delta * touch_sensitivity * 0.01)

	if _target != null:
		var pivot := _target.global_position + Vector3(0, pivot_height, 0)
		global_position = global_position.lerp(pivot, clampf(follow_speed * delta, 0.0, 1.0))
	rotation = Vector3(0, _yaw, 0)
	_update_camera(delta)


func _update_camera(delta: float) -> void:
	var rot := Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, _pitch)
	var from := global_position
	var desired := rot * Vector3(shoulder_offset, 0, _distance)
	var allowed := _distance
	if _space != null:
		var query := PhysicsRayQueryParameters3D.create(from, from + desired, collision_mask)
		query.collide_with_areas = false
		query.collide_with_bodies = true
		var exclude: Array[RID] = []
		if _target is CollisionObject3D:
			exclude.append((_target as CollisionObject3D).get_rid())
		query.exclude = exclude
		var hit := _space.intersect_ray(query)
		if not hit.is_empty():
			allowed = maxf(from.distance_to(hit.position) - collision_margin, min_distance * 0.5)
	_current_distance = lerpf(_current_distance, allowed, clampf(delta * 12.0, 0.0, 1.0))
	camera.global_position = from + rot * Vector3(shoulder_offset, 0, _current_distance)
	camera.look_at(from, Vector3.UP)
