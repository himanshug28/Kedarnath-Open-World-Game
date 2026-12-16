extends Node
## Headless integration test for streamed terrain:
## loads the world, waits for chunks, checks the heightfield is finite and
## that the player actually stands on (and walks across) the terrain.
## Run: godot --headless --path . res://tests/terrain_test.tscn

func _ready() -> void:
	var packed := load("res://scenes/world/world.tscn") as PackedScene
	if packed == null:
		_fail("world scene failed to load")
		return
	var world := packed.instantiate()
	add_child(world)
	var terrain: Node3D = world.get_node("TerrainPrototype/Terrain")
	var player := world.get_node("Player") as CharacterBody3D
	if terrain == null or player == null:
		_fail("missing terrain or player")
		return

	var bad_height := false
	for i in 17:
		for j in 17:
			var h: float = terrain.sample_height(-240.0 + i * 30.0, -240.0 + j * 30.0)
			if is_nan(h) or is_inf(h):
				bad_height = true
	if bad_height:
		_fail("heightfield produced NaN/Inf")
		return

	for i in 240:
		await get_tree().physics_frame

	var chunks: int = terrain.get_loaded_chunk_count()
	var ground: float = terrain.sample_height(player.global_position.x, player.global_position.z)
	print("[TEST] chunks loaded: %d" % chunks)
	print("[TEST] player y %.2f | terrain %.2f | on_floor %s" % [player.global_position.y, ground, player.is_on_floor()])
	if chunks <= 0:
		_fail("no terrain chunks streamed")
		return
	# The whole 8 x 8 grid must stay resident: partial loading left holes in
	# the world that the coarse outer skirt showed through.
	if chunks < 64:
		_fail("terrain grid incomplete (%d of 64 chunks)" % chunks)
		return
	# Front-face regression guard. Godot front faces are clockwise viewed from
	# the front, so an upward-facing terrain triangle's right-handed cross
	# product points DOWN (cross.y < 0) while its stored normal points up.
	# The opposite order renders the terrain only from underneath (invisible
	# from above, props apparently floating) - do not "fix" this by sign.
	var bad_facing := 0
	var checked_facing := 0
	var facing_instances: Array[MeshInstance3D] = []
	for child in terrain.get_children():
		var mesh_node := child.get_node_or_null("Mesh") as MeshInstance3D
		if mesh_node != null:
			facing_instances.append(mesh_node)
	var skirt_node := world.get_node_or_null("TerrainPrototype/Surroundings/OuterSkirt") as MeshInstance3D
	if skirt_node != null:
		facing_instances.append(skirt_node)
	for instance in facing_instances:
		var arrays: Array = instance.mesh.surface_get_arrays(0)
		var verts = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
		var idx = arrays[Mesh.ARRAY_INDEX] as PackedInt32Array
		var stride := maxi(idx.size() / 300, 3)
		for t in range(0, idx.size() / 3, stride):
			var a: Vector3 = verts[idx[t * 3]]
			var b: Vector3 = verts[idx[t * 3 + 1]]
			var c: Vector3 = verts[idx[t * 3 + 2]]
			var cross := (b - a).cross(c - a)
			if cross.length() < 0.0001:
				continue
			checked_facing += 1
			if cross.y >= 0.0:
				bad_facing += 1
	print("[TEST] upward-facing triangles checked: %d, wrongly wound: %d" % [checked_facing, bad_facing])
	if checked_facing == 0 or bad_facing > 0:
		_fail("terrain triangles are wound backwards (invisible from above)")
		return
	if not player.is_on_floor():
		_fail("player is not standing on the terrain")
		return
	if absf(player.global_position.y - ground) > 1.5:
		_fail("player height does not match the terrain")
		return

	# Ground collision must exist along the whole trail, matching the surface.
	var pilgrims := world.get_node("TerrainPrototype/Pilgrims")
	var space := player.get_world_3d().direct_space_state
	for i in range(0, 101, 10):
		var t := float(i) / 100.0
		var p: Vector3 = pilgrims.sample_position(t, 0.0)
		var expected: float = terrain.sample_height(p.x, p.z)
		var query := PhysicsRayQueryParameters3D.create(Vector3(p.x, expected + 60.0, p.z), Vector3(p.x, -100.0, p.z), 1)
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			_fail("no ground collision at trail t=%.1f" % t)
			return
		var hit_position: Vector3 = hit["position"]
		if absf(hit_position.y - expected) > 1.0:
			_fail("collision mismatch at trail t=%.1f: %.2f m" % [t, hit_position.y - expected])
			return

	Input.action_press("move_forward")
	for i in 90:
		await get_tree().physics_frame
	Input.action_release("move_forward")
	await get_tree().physics_frame
	var ground2: float = terrain.sample_height(player.global_position.x, player.global_position.z)
	print("[TEST] after walking: y %.2f | terrain %.2f | on_floor %s" % [player.global_position.y, ground2, player.is_on_floor()])
	if player.global_position.y < ground2 - 2.0:
		_fail("player fell through the terrain")
		return

	print("[TEST] PASS: streamed terrain collision works")
	get_tree().quit(0)


func _fail(reason: String) -> void:
	push_error("[TEST] FAIL: %s" % reason)
	get_tree().quit(1)
