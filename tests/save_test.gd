extends Node
## Headless test for the versioned save/load system.
## Run: godot --headless --path . res://tests/save_test.tscn

func _ready() -> void:
	var packed := load("res://scenes/world/world.tscn") as PackedScene
	if packed == null:
		_fail("world scene failed to load")
		return
	var world := packed.instantiate()
	add_child(world)
	for i in 30:
		await get_tree().physics_frame

	var player := world.get_node("Player") as Node3D
	if player == null:
		_fail("player not found")
		return
	player.global_position += Vector3(3, 0, 2)
	var saved_pos := player.global_position

	if not GameState.save_game():
		_fail("save_game returned false")
		return
	if not GameState.has_save():
		_fail("save file not found")
		return

	GameState.current_checkpoint = "corrupted-in-memory"
	if not GameState.load_game():
		_fail("load_game returned false")
		return
	if GameState.current_checkpoint != "Gaurikund":
		_fail("checkpoint was not restored")
		return

	var spawn: Variant = GameState.consume_pending_spawn()
	if not (spawn is Vector3):
		_fail("no pending spawn after load")
		return
	if (spawn as Vector3).distance_to(saved_pos) > 0.01:
		_fail("spawn position mismatch")
		return

	# --- Crafted/corrupted save hardening -------------------------------------
	# Infinity / out-of-world positions must be rejected (no spawn), while a
	# valid in-world position is preserved.
	_write_save('{"version":1,"player":{"position":[1e999,0,0]}}')
	if not GameState.load_game():
		_fail("load_game rejected a structurally valid save")
		return
	if GameState.consume_pending_spawn() != null:
		_fail("infinite spawn position was accepted")
		return
	_write_save('{"version":1,"player":{"position":[99999,0,-99999]}}')
	if not GameState.load_game():
		_fail("load_game rejected far-position save")
		return
	if GameState.consume_pending_spawn() != null:
		_fail("out-of-world spawn position was accepted")
		return
	_write_save('{"version":1,"trek_progress":"bogus","play_time":-50,"player":{"position":[10,20,30]}}')
	if not GameState.load_game():
		_fail("load_game rejected typed-edge save")
		return
	if GameState.trek_progress != 0.0 or GameState.play_time != 0.0:
		_fail("invalid numeric fields not sanitised (progress %f time %f)" % [GameState.trek_progress, GameState.play_time])
		return
	var edge_spawn: Variant = GameState.consume_pending_spawn()
	if not (edge_spawn is Vector3) or (edge_spawn as Vector3) != Vector3(10, 20, 30):
		_fail("valid in-world spawn was not preserved")
		return
	# Newer-than-supported version and oversized files are refused outright.
	_write_save('{"version":99}')
	if GameState.load_game():
		_fail("future-version save was accepted")
		return
	_write_save('{"version":1,"pad":"' + "x".repeat(1100000) + '"}')
	if GameState.load_game():
		_fail("oversized save was accepted")
		return
	print("[TEST] crafted-save hardening works")

	# Clean up so the developer's next run starts fresh.
	if FileAccess.file_exists(GameState.SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH))

	print("[TEST] PASS: save/load round-trip works")
	get_tree().quit(0)


func _write_save(text: String) -> void:
	var file := FileAccess.open(GameState.SAVE_PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _fail(reason: String) -> void:
	push_error("[TEST] FAIL: %s" % reason)
	get_tree().quit(1)
