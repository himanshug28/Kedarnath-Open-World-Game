extends Node
## Temporary NPC footwear visual check at the gate-steps spot.

var _world: Node3D
var _player: CharacterBody3D
var _rig: Node3D
var _camera: Camera3D
var _temple: Node3D


func _ready() -> void:
	var packed := load("res://scenes/world/world.tscn") as PackedScene
	_world = packed.instantiate() as Node3D
	add_child(_world)
	_player = _world.get_node("Player") as CharacterBody3D
	_rig = _player.get_node("CameraRig") as Node3D
	_camera = _rig.get_node("Camera3D") as Camera3D
	_temple = _world.get_node("TerrainPrototype/Surroundings/KedarnathTempleLandmark") as Node3D
	var manager := _world.get_node("TerrainPrototype/Pilgrims")
	var terrain := _world.get_node("TerrainPrototype/Terrain")
	for i in 300:
		await get_tree().physics_frame
	var tx: Transform3D = _temple.global_transform
	print("[NPCFOOT] spot_t %.3f lateral %.2f spot %s" % [float(manager.get("footwear_t")), float(manager.get("footwear_lateral")), str(manager.get("footwear_spot"))])

	# Player barefoot at the designated spot (reference screenshot framing).
	var spot_world: Vector3 = tx * Vector3(-2.6, 0.0, 19.8)
	spot_world.y = float(terrain.sample_height(spot_world.x, spot_world.z)) + 0.3
	_player.global_position = spot_world
	_player.velocity = Vector3.ZERO
	for i in 45:
		await get_tree().physics_frame
	_temple.call("_remove_footwear")
	for i in 900:
		await get_tree().physics_frame
		if _player.barefoot:
			break
	print("[NPCFOOT] player barefoot %s zone_in %s zone_pos %s player_pos %s spot_local %s pending %s" % [str(_player.barefoot), str(_temple.get("_in_footwear_zone")), str(_temple.get_node("FootwearZone").global_position), str(_player.global_position), str(_temple.call("_footwear_spot_local")), str(_temple.get("_pending_footwear"))])
	_rig.set_process(false)
	_camera.global_position = tx * Vector3(7.0, 9.0, 30.0)
	_camera.look_at(tx * Vector3(-2.0, 0.5, 19.0), Vector3.UP)
	await get_tree().process_frame
	await get_tree().process_frame
	await _capture("exports/npcfoot_player_spot.png")

	# Drive one pilgrim through the removal at the spot.
	var npc: Node = null
	for candidate in manager.get_npcs():
		if float(candidate.get("direction")) > 0.0 and not bool(candidate.get("barefoot")):
			npc = candidate
			break
	npc.call("set_barefoot", false)
	var spot_t: float = float(manager.get("footwear_t"))
	for i in 3000:
		await get_tree().physics_frame
		if bool(npc.get("barefoot")):
			break
		if int(npc.get("state")) != 4:
			npc.set("state", 0)
			npc.set("t", spot_t - 0.002)
	print("[NPCFOOT] pilgrim barefoot %s at %s pairs %d" % [str(npc.get("barefoot")), str(npc.global_position), (manager.get("_placed_pairs") as Array).size()])
	_camera.global_position = (npc.global_position as Vector3) + Vector3(4.5, 4.0, 5.5)
	_camera.look_at((npc.global_position as Vector3) + Vector3(0.0, 0.8, 0.0), Vector3.UP)
	await get_tree().process_frame
	await get_tree().process_frame
	await _capture("exports/npcfoot_pilgrim_spot.png")

	get_tree().quit(0)


func _capture(path: String) -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var error := image.save_png(path)
	print("[NPCFOOT] shot %s (%s)" % [path, error_string(error)])
