extends Node
## Dev utility: opens a conversation with the nearest pilgrim and saves a
## screenshot of the dialogue UI. Run windowed:
##   godot --path . --resolution 1280x720 res://tests/dialogue_screenshot.tscn

func _ready() -> void:
	var packed := load("res://scenes/world/world.tscn") as PackedScene
	add_child(packed.instantiate())
	for i in 40:
		await get_tree().process_frame
	var world := get_child(0)
	var manager: Node = world.get_node("TerrainPrototype/Pilgrims")
	var player := world.get_node("Player") as Node3D
	var npcs: Array = manager.get_npcs()
	var nearest: Node3D = null
	var nearest_distance := 1.0e9
	for entry in npcs:
		var npc := entry as Node3D
		var distance := player.global_position.distance_to(npc.global_position)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest = npc
	if nearest == null:
		push_error("No pilgrim found")
		get_tree().quit(1)
		return
	DialogueManager.open_conversation(nearest)
	for i in 25:
		await get_tree().process_frame
	var options: Array = DialogueManager.get_current_options()
	if options.size() > 1:
		DialogueManager.select_option(str((options[0] as Dictionary).get("id", "")))
	for i in 40:
		await get_tree().process_frame
	var image := get_viewport().get_texture().get_image()
	var error := image.save_png("res://exports/screenshot_dialogue.png")
	print("[SHOT] dialogue screenshot: %s" % error_string(error))
	get_tree().quit(0 if error == OK else 1)
