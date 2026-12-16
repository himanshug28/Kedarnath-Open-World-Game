extends StaticBody3D
## One streamed terrain chunk: an ArrayMesh surface plus HeightMapShape3D
## collision (physics layer 1 = World).
##
## Vertex colours baked here drive the terrain shader:
##   R = trail weight (dirt path), G = moisture, B = macro variation.

var chunk_coord := Vector2i.ZERO


func setup(heightfield: RefCounted, coord: Vector2i, size: float, mesh_step: float, material: Material, half_area := 256.0) -> void:
	chunk_coord = coord
	collision_layer = 1
	collision_mask = 0
	var origin := Vector3(-half_area + coord.x * size, 0.0, -half_area + coord.y * size)
	_build_mesh(heightfield, origin, size, mesh_step, material)
	_build_collision(heightfield, origin, size)


func _build_mesh(heightfield: RefCounted, origin: Vector3, size: float, step: float, material: Material) -> void:
	var count := int(round(size / step)) + 1
	var vertex_count := count * count
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	vertices.resize(vertex_count)
	normals.resize(vertex_count)
	uvs.resize(vertex_count)
	colors.resize(vertex_count)

	for iz in count:
		for ix in count:
			var wx := origin.x + ix * step
			var wz := origin.z + iz * step
			var wy: float = heightfield.get_height(wx, wz)
			var i := iz * count + ix
			vertices[i] = Vector3(wx, wy, wz)
			normals[i] = _normal_at(heightfield, wx, wz, step)
			uvs[i] = Vector2(wx, wz) * 0.1
			var trail: float = heightfield.get_trail_weight(wx, wz)
			var moisture: float = heightfield.get_moisture(wx, wz)
			var macro := clampf(0.5 + (wy - 40.0) / 160.0, 0.0, 1.0)
			colors[i] = Color(trail, moisture, macro, 1.0)

	# Godot front faces are clockwise when viewed from the front, so an
	# upward-facing terrain triangle must be ordered (i0, i1, i2). The reverse
	# order renders only from underneath and is backface-culled from above.
	for iz in count - 1:
		for ix in count - 1:
			var i0 := iz * count + ix
			var i1 := i0 + 1
			var i2 := i0 + count
			var i3 := i2 + 1
			indices.append(i0)
			indices.append(i1)
			indices.append(i2)
			indices.append(i1)
			indices.append(i3)
			indices.append(i2)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material)
	var instance := MeshInstance3D.new()
	instance.name = "Mesh"
	instance.mesh = mesh
	instance.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(instance)


func _build_collision(heightfield: RefCounted, origin: Vector3, size: float) -> void:
	const STEP := 2.0
	var count := int(size / STEP) + 1
	var data := PackedFloat32Array()
	data.resize(count * count)
	for iz in count:
		for ix in count:
			data[iz * count + ix] = heightfield.get_height(origin.x + ix * STEP, origin.z + iz * STEP)

	var shape := HeightMapShape3D.new()
	shape.map_width = count
	shape.map_depth = count
	shape.map_data = data

	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	# HeightMapShape3D samples are 1 unit apart, so scale the shape to the
	# real sample spacing and centre it on the chunk.
	collision.scale = Vector3(STEP, 1.0, STEP)
	collision.position = Vector3(origin.x + size * 0.5, 0.0, origin.z + size * 0.5)
	add_child(collision)


func _normal_at(heightfield: RefCounted, x: float, z: float, step: float) -> Vector3:
	var h_l: float = heightfield.get_height(x - step, z)
	var h_r: float = heightfield.get_height(x + step, z)
	var h_d: float = heightfield.get_height(x, z - step)
	var h_u: float = heightfield.get_height(x, z + step)
	return Vector3(h_l - h_r, 2.0 * step, h_d - h_u).normalized()
