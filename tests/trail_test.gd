extends Node
## Headless test for the continuous stone-paved trekking road:
## verifies that the old raised-block paving is gone, that the road is one
## connected indexed mesh per segment with proper UVs, that every sampled
## vertex sits on the terrain (no floating or buried sections) and that the
## road spans the whole route.
## Run: godot --headless --path . res://tests/trail_test.tscn

const COLUMN_COUNT := 15  # must match trail_road.gd: COLUMNS + 2 skirt vertices

func _ready() -> void:
	var packed := load("res://scenes/world/world.tscn") as PackedScene
	if packed == null:
		_fail("world scene failed to load")
		return
	var world := packed.instantiate()
	add_child(world)
	for i in 40:
		await get_tree().physics_frame

	if world.get_node_or_null("TerrainPrototype/TrailPaving") != null:
		_fail("old raised-block TrailPaving node is still present")
		return
	var details := world.get_node_or_null("TerrainPrototype/TrekDetails")
	if details != null and details.get_node_or_null("TrailSteps") != null:
		_fail("old cube-like TrailSteps are still present")
		return

	var road := world.get_node_or_null("TerrainPrototype/TrailRoad")
	if road == null:
		_fail("TrailRoad node missing")
		return
	var terrain := world.get_node("TerrainPrototype/Terrain")

	var vertices_total := 0
	var bad_facing := 0
	var checked_facing := 0
	var max_deviation := 0.0
	var min_z := 1.0e9
	var max_z := -1.0e9
	var previous_min_z := 1.0e9
	var first_segment := true
	for child in road.get_children():
		if child is MultiMeshInstance3D:
			_fail("road still uses separate block instances: " + child.name)
			return
		var instance := child as MeshInstance3D
		if instance == null or instance.mesh == null:
			continue
		var arrays: Array = instance.mesh.surface_get_arrays(0)
		var vertices = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
		if vertices.is_empty():
			_fail("road segment has no vertices: " + instance.name)
			return
		var uv_data = arrays[Mesh.ARRAY_TEX_UV]
		if not (uv_data is PackedVector2Array) or (uv_data as PackedVector2Array).is_empty():
			_fail("road segment is missing UVs: " + instance.name)
			return
		if arrays[Mesh.ARRAY_INDEX] == null:
			_fail("road segment is not an indexed connected mesh: " + instance.name)
			return
		# Same Godot clockwise front-face rule as the terrain: upward road
		# triangles have cross.y < 0 (see terrain_test.gd).
		var road_idx = arrays[Mesh.ARRAY_INDEX] as PackedInt32Array
		for t in range(0, road_idx.size() / 3, 97):
			var ra: Vector3 = vertices[road_idx[t * 3]]
			var rb: Vector3 = vertices[road_idx[t * 3 + 1]]
			var rc: Vector3 = vertices[road_idx[t * 3 + 2]]
			var rcross := (rb - ra).cross(rc - ra)
			if rcross.length() < 0.0001:
				continue
			checked_facing += 1
			if rcross.y >= 0.0:
				bad_facing += 1
		if vertices.size() % COLUMN_COUNT != 0:
			_fail("road segment grid is malformed: " + instance.name)
			return
		vertices_total += vertices.size()

		var segment_min_z := 1.0e9
		var segment_max_z := -1.0e9
		for i in range(0, vertices.size(), 23):
			var p: Vector3 = vertices[i]
			segment_min_z = minf(segment_min_z, p.z)
			segment_max_z = maxf(segment_max_z, p.z)
			var ground: float = terrain.sample_height(p.x, p.z)
			max_deviation = maxf(max_deviation, absf(p.y - ground))
		min_z = minf(min_z, segment_min_z)
		max_z = maxf(max_z, segment_max_z)

		# Segments share their boundary row, so there must be no gap between them.
		if not first_segment:
			var gap := previous_min_z - segment_max_z
			if gap > 2.0:
				_fail("disconnected road segment gap of %.1f m" % gap)
				return
		previous_min_z = segment_min_z
		first_segment = false

	print("[TEST] road vertices: %d, z span %.0f..%.0f m, max terrain deviation %.3f m" % [vertices_total, min_z, max_z, max_deviation])
	if vertices_total < 8000:
		_fail("road mesh is too sparse (%d vertices)" % vertices_total)
		return
	if max_z - min_z < 400.0:
		_fail("road does not extend along the whole route")
		return
	if max_deviation > 0.15:
		_fail("road deviates %.2f m from the terrain surface" % max_deviation)
		return
	print("[TEST] road triangles checked: %d, wrongly wound: %d" % [checked_facing, bad_facing])
	if checked_facing == 0 or bad_facing > 0:
		_fail("road triangles are wound backwards (invisible from above)")
		return

	# Trail profile continuity.
	var pilgrims := world.get_node("TerrainPrototype/Pilgrims")
	var prev: Vector3 = pilgrims.sample_position(0.0, 0.0)
	for i in range(1, 101):
		var p: Vector3 = pilgrims.sample_position(float(i) / 100.0, 0.0)
		if absf(p.y - prev.y) > 4.0:
			_fail("trail discontinuity at t=%.2f" % (float(i) / 100.0))
			return
		prev = p

	print("[TEST] PASS: continuous stone road covers the route, follows the terrain and the old blocks are gone")
	get_tree().quit(0)


func _fail(reason: String) -> void:
	push_error("[TEST] FAIL: " + reason)
	get_tree().quit(1)
