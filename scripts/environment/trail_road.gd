extends Node3D
## Continuous stone-paved Kedarnath trekking road.
##
## One connected, spline-smoothed ribbon mesh follows the trail centreline:
## the centreline is densely sampled from the terrain heightfield, its corners
## are rounded with a moving-average filter, and every vertex is projected onto
## the terrain surface a couple of centimetres above it. Because the road hugs
## the ground there are no floating sections, gaps, vertical walls or separate
## raised blocks - collision comes from the streamed terrain heightfield below,
## so the player and pilgrims keep walking smoothly.
##
## Stone slabs, thin joints, cracks, weathering and surface relief are drawn by
## res://shaders/stone_road.gdshader using the ribbon's UVs (U = metres across,
## V = metres along the trail), so the pattern never stretches with the path.

const HeightfieldScript = preload("res://scripts/environment/terrain_heightfield.gd")
const RoadShader = preload("res://shaders/stone_road.gdshader")

const SAMPLE_STEP := 0.6
const SMOOTH_RADIUS := 8
const SMOOTH_PASSES := 3
const HALF_WIDTH := 2.55
const WIDTH_VARIATION := 0.35
const SKIRT := 0.6
const CENTER_LIFT := 0.035
const EDGE_LIFT := 0.018
const SKIRT_DROP := 0.035
const CROWN := 0.012
const STEP_PERIOD := 1.15
const STEP_LIFT := 0.024
const COLUMNS := 13
const ROWS_PER_SEGMENT := 128

var _hf: HeightfieldScript
var _width_noise := FastNoiseLite.new()
var _material: ShaderMaterial
var _rows: Array[PackedVector3Array] = []
var _normals: Array[PackedVector3Array] = []
var _uvs: Array[PackedVector2Array] = []
var _colors: Array[PackedColorArray] = []
var _distances := PackedFloat32Array()


func _ready() -> void:
	_hf = HeightfieldScript.new()
	_width_noise.seed = 271
	_width_noise.frequency = 0.05
	_material = ShaderMaterial.new()
	_material.shader = RoadShader
	_build()


func _build() -> void:
	var centerline := _build_centerline()
	_distances.resize(centerline.size())
	var total := 0.0
	for i in centerline.size():
		if i > 0:
			total += centerline[i].distance_to(centerline[i - 1])
		_distances[i] = total
	for i in centerline.size():
		_build_row(centerline, i, _distances[i])
	_build_normals()
	var segments := _build_segments()
	print("[TRAIL] continuous stone road: %d rows, %d segments, %.0f m" % [centerline.size(), segments, total])


## Dense polyline samples of the trail with the sharp polyline corners rounded
## off, re-projected onto the terrain height at every point.
func _build_centerline() -> PackedVector3Array:
	var path_length := _path_length()
	var count := maxi(int(path_length / SAMPLE_STEP), 2)
	var points: Array[Vector2] = []
	points.resize(count + 1)
	for i in count + 1:
		var p := _hf.get_trail_point(float(i) / float(count))
		points[i] = Vector2(p.x, p.z)
	for _pass in SMOOTH_PASSES:
		var smoothed: Array[Vector2] = []
		smoothed.resize(points.size())
		for i in points.size():
			var sum := Vector2.ZERO
			var samples := 0
			for j in range(-SMOOTH_RADIUS, SMOOTH_RADIUS + 1):
				sum += points[clampi(i + j, 0, points.size() - 1)]
				samples += 1
			smoothed[i] = sum / float(samples)
		points = smoothed
	var centerline := PackedVector3Array()
	centerline.resize(points.size())
	for i in points.size():
		var p := points[i]
		centerline[i] = Vector3(p.x, _hf.get_height(p.x, p.y), p.y)
	return centerline


func _build_row(centerline: PackedVector3Array, index: int, distance: float) -> void:
	var count := centerline.size()
	var previous := centerline[maxi(index - 1, 0)]
	var following := centerline[mini(index + 1, count - 1)]
	var along := following - previous
	along.y = 0.0
	if along.length() < 0.001:
		along = Vector3.FORWARD
	along = along.normalized()
	var side := Vector3(-along.z, 0.0, along.x)
	var center := centerline[index]
	var half := HALF_WIDTH + _width_noise.get_noise_1d(distance) * WIDTH_VARIATION
	var span := _distances[mini(index + 1, count - 1)] - _distances[maxi(index - 1, 0)]
	var slope := 0.0
	if span > 0.01:
		slope = (centerline[mini(index + 1, count - 1)].y - centerline[maxi(index - 1, 0)].y) / span
	var step_amount := smoothstep(0.10, 0.18, absf(slope))
	var step_phase := fposmod(distance / STEP_PERIOD, 1.0)

	var positions := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	positions.resize(COLUMNS + 2)
	uvs.resize(COLUMNS + 2)
	colors.resize(COLUMNS + 2)

	var skirt_offset := half + SKIRT
	for column in COLUMNS + 2:
		var offset := 0.0
		var lift := 0.0
		var edge := 0.0
		if column == 0:
			offset = -skirt_offset
			lift = -SKIRT_DROP
		elif column == COLUMNS + 1:
			offset = skirt_offset
			lift = -SKIRT_DROP
		else:
			var s := -1.0 + 2.0 * float(column - 1) / float(COLUMNS - 1)
			offset = s * half
			lift = lerpf(CENTER_LIFT, EDGE_LIFT, absf(s)) + (1.0 - s * s) * CROWN
			lift += step_amount * STEP_LIFT * step_phase
			edge = clampf((half - absf(offset)) / 0.8, 0.0, 1.0)
		var x := center.x + side.x * offset
		var z := center.z + side.z * offset
		positions[column] = Vector3(x, _hf.get_height(x, z) + lift, z)
		uvs[column] = Vector2(offset, distance)
		colors[column] = Color(edge, step_amount, _hf.get_moisture(x, z), 1.0)

	_rows.append(positions)
	_uvs.append(uvs)
	_colors.append(colors)


func _build_normals() -> void:
	var row_count := _rows.size()
	for i in row_count:
		var positions := _rows[i]
		var column_count := positions.size()
		var normal_row := PackedVector3Array()
		normal_row.resize(column_count)
		for column in column_count:
			var along := _rows[mini(i + 1, row_count - 1)][column] - _rows[maxi(i - 1, 0)][column]
			var across := positions[mini(column + 1, column_count - 1)] - positions[maxi(column - 1, 0)]
			var normal := across.cross(along)
			if normal.length() < 0.0001:
				normal = Vector3.UP
			elif normal.y < 0.0:
				normal = -normal
			normal_row[column] = normal.normalized()
		_normals.append(normal_row)


func _build_segments() -> int:
	var row_count := _rows.size()
	var segment_count := int(ceil(float(row_count - 1) / float(ROWS_PER_SEGMENT)))
	for segment in segment_count:
		var start := segment * ROWS_PER_SEGMENT
		var end := mini(start + ROWS_PER_SEGMENT, row_count - 1)
		_create_segment(segment, start, end)
	return segment_count


func _create_segment(segment: int, start: int, end: int) -> void:
	var local_rows := end - start + 1
	var column_count := _rows[0].size()
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	vertices.resize(local_rows * column_count)
	normals.resize(local_rows * column_count)
	uvs.resize(local_rows * column_count)
	colors.resize(local_rows * column_count)

	for row in local_rows:
		var row_index := start + row
		for column in column_count:
			var i := row * column_count + column
			vertices[i] = _rows[row_index][column]
			normals[i] = _normals[row_index][column]
			uvs[i] = _uvs[row_index][column]
			colors[i] = _colors[row_index][column]

	# Godot front faces are clockwise viewed from the front: for an upward
	# facing quad that is the order whose cross product points DOWN, matching
	# the terrain chunks (see terrain_chunk.gd).
	var keep_order := (vertices[1] - vertices[0]).cross(vertices[column_count] - vertices[0]).y < 0.0
	for row in local_rows - 1:
		for column in column_count - 1:
			var i0 := row * column_count + column
			var i1 := i0 + 1
			var i2 := i0 + column_count
			var i3 := i2 + 1
			if keep_order:
				indices.append(i0)
				indices.append(i1)
				indices.append(i2)
				indices.append(i1)
				indices.append(i3)
				indices.append(i2)
			else:
				indices.append(i0)
				indices.append(i2)
				indices.append(i1)
				indices.append(i1)
				indices.append(i2)
				indices.append(i3)

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var instance := MeshInstance3D.new()
	instance.name = "RoadSegment_%d" % segment
	instance.mesh = mesh
	instance.material_override = _material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(instance)


func _path_length() -> float:
	var total := 0.0
	var previous := _hf.get_trail_point(0.0)
	for i in range(1, 201):
		var p := _hf.get_trail_point(float(i) / 200.0)
		total += previous.distance_to(p)
		previous = p
	return maxf(total, 1.0)
