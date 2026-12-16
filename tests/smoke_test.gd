extends Node
## Loads every core scene and verifies required input actions exist.
## Run: godot --headless --path . res://tests/smoke_test.tscn

const SCENES := [
	"res://scenes/ui/main_menu.tscn",
	"res://scenes/ui/hud.tscn",
	"res://scenes/ui/pause_menu.tscn",
	"res://scenes/ui/touch_controls.tscn",
	"res://scenes/ui/dialogue_ui.tscn",
	"res://scenes/player/player.tscn",
	"res://scenes/environment/props/pine_tree.tscn",
	"res://scenes/environment/props/rock.tscn",
	"res://scenes/environment/props/signpost.tscn",
	"res://scenes/environment/test_environment.tscn",
	"res://scenes/environment/terrain_prototype.tscn",
	"res://scenes/world/world.tscn",
]

const REQUIRED_ACTIONS := [
	"move_forward", "move_back", "move_left", "move_right",
	"sprint", "jump", "interact", "pause", "chant",
]


func _ready() -> void:
	var failed := 0
	for action in REQUIRED_ACTIONS:
		if not InputMap.has_action(action):
			push_error("Missing input action: %s" % action)
			failed += 1
		elif InputMap.action_get_events(action).is_empty():
			push_error("Input action has no events: %s" % action)
			failed += 1
	for path in SCENES:
		var packed := load(path) as PackedScene
		if packed == null:
			push_error("Failed to load scene: %s" % path)
			failed += 1
			continue
		var instance := packed.instantiate()
		add_child(instance)
		await get_tree().process_frame
		instance.queue_free()
		await get_tree().process_frame
		print("[SMOKE] OK %s" % path)
	if failed == 0:
		print("[SMOKE] ALL TESTS PASSED")
	else:
		print("[SMOKE] FAILED: %d problem(s)" % failed)
	get_tree().quit(0 if failed == 0 else 1)
