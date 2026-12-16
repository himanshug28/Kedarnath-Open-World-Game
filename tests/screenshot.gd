extends Node
## Dev utility: renders a scene for a few frames and saves a PNG screenshot.
## Usage (windowed, not headless):
##   godot --path . res://tests/screenshot.tscn -- <scene-path> <output.png>
## Defaults to the world scene.

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var scene_path := "res://scenes/world/world.tscn"
	var output := "res://exports/screenshot_world.png"
	if args.size() > 0:
		scene_path = args[0]
	if args.size() > 1:
		output = args[1]

	var packed := load(scene_path) as PackedScene
	if packed == null:
		push_error("Could not load scene: %s" % scene_path)
		get_tree().quit(1)
		return
	add_child(packed.instantiate())
	for i in 40:
		await get_tree().process_frame
	var image := get_viewport().get_texture().get_image()
	var error := image.save_png(output)
	print("[SHOT] %s -> %s (%s)" % [scene_path, output, error_string(error)])
	get_tree().quit(0 if error == OK else 1)
