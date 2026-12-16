extends Node
## Temporary sign rendering check with the Noto font.

var _world: Node3D
var _camera: Camera3D
var _temple: Node3D


func _ready() -> void:
	var packed := load("res://scenes/world/world.tscn") as PackedScene
	_world = packed.instantiate() as Node3D
	add_child(_world)
	var player := _world.get_node("Player") as CharacterBody3D
	var rig := player.get_node("CameraRig") as Node3D
	_camera = rig.get_node("Camera3D") as Camera3D
	_temple = _world.get_node("TerrainPrototype/Surroundings/KedarnathTempleLandmark") as Node3D
	var terrain := _world.get_node("TerrainPrototype/Terrain")
	for i in 900:
		await get_tree().physics_frame
		if int(terrain.get_loaded_chunk_count()) >= 64 and i > 200:
			break
	player.visible = false
	_world.get_node("TerrainPrototype/Pilgrims").visible = false
	_world.get_node("HUD").visible = false
	_world.get_node("TouchControls").visible = false
	rig.set_process(false)
	_camera.global_position = _temple.global_transform * Vector3(3.0, 9.5, 23.0)
	_camera.look_at(_temple.global_transform * Vector3(0.0, 8.0, 7.0), Vector3.UP)
	for i in 20:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var error := image.save_png("res://exports/sign_noto.png")
	print("[SIGN] %s" % error_string(error))
	get_tree().quit(0)
