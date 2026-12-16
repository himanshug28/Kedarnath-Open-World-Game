extends Node
## Autoload bridge between the on-screen touch controls and gameplay code.
## The UI writes here; the player and camera read from here every frame.
## This keeps the Android touch layer decoupled from Player/Camera scripts.

var move_vector := Vector2.ZERO      ## x = strafe, y = forward(-)/back(+) like Input.get_vector
var camera_delta := Vector2.ZERO     ## accumulated drag delta in pixels


func push_camera_delta(delta: Vector2) -> void:
	camera_delta += delta


func consume_camera_delta() -> Vector2:
	var delta := camera_delta
	camera_delta = Vector2.ZERO
	return delta


func reset() -> void:
	move_vector = Vector2.ZERO
	camera_delta = Vector2.ZERO
