extends Node3D
## Headless gameplay test: spawns the player on flat ground, walks forward,
## then jumps. Run: godot --headless --path . res://tests/player_movement_test.tscn

var _failed := false


func _ready() -> void:
	var player_scene := load("res://scenes/player/player.tscn") as PackedScene
	if player_scene == null:
		_fail("Could not load player scene")
		return
	var player := player_scene.instantiate() as CharacterBody3D
	player.position = Vector3(0, 0.5, 0)
	add_child(player)
	await get_tree().physics_frame
	await get_tree().physics_frame

	var start := player.global_position
	Input.action_press("move_forward")
	for i in 45:
		await get_tree().physics_frame
	Input.action_release("move_forward")
	var moved := player.global_position.distance_to(start)
	print("[TEST] Player moved %.3f m" % moved)
	if moved < 0.5:
		_fail("Player did not move")
		return

	var y_before := player.global_position.y
	Input.action_press("jump")
	await get_tree().physics_frame
	Input.action_release("jump")
	var peak := y_before
	for i in 20:
		await get_tree().physics_frame
		peak = maxf(peak, player.global_position.y)
	print("[TEST] Jump raised player %.2f m" % (peak - y_before))
	if peak <= y_before + 0.2:
		_fail("Jump did not raise the player")
		return

	print("[TEST] PASS: third-person movement + jump work")
	get_tree().quit(0)


func _fail(reason: String) -> void:
	if _failed:
		return
	_failed = true
	push_error("[TEST] FAIL: %s" % reason)
	get_tree().quit(1)
