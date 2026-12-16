extends Node3D
## Builds the wider world around the streamed 512 m terrain:
##  - an outer terrain skirt (low resolution, same heightfield + collision)
##  - three enormous layered Himalayan mountain walls with snow streaks
##  - a respectful Kedarnath temple landmark silhouette at the trail's end

const HeightfieldScript = preload("res://scripts/environment/terrain_heightfield.gd")
const TerrainShader = preload("res://shaders/terrain.gdshader")
const TempleLandmarkScript = preload("res://scripts/environment/temple_landmark.gd")

const SKIRT_HALF := 704.0
const SKIRT_STEP := 16.0
const INNER_HALF := 256.0

var _hf: HeightfieldScript


func _ready() -> void:
	_hf = HeightfieldScript.new()
	_build_outer_skirt()
	_build_distant_peaks()
	_build_temple_landmark()


# --- Outer terrain skirt ----------------------------------------------------------

func _build_outer_skirt() -> void:
	var count := int(SKIRT_HALF * 2.0 / SKIRT_STEP) + 1
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	vertices.resize(count * count)
	normals.resize(count * count)
	colors.resize(count * count)

	for iz in count:
		for ix in count:
			var x := -SKIRT_HALF + ix * SKIRT_STEP
			var z := -SKIRT_HALF + iz * SKIRT_STEP
			var h: float = _hf.get_height(x, z)
			# Tuck the skirt slightly under the streamed inner terrain so the
			# seam can never show a crack.
			var edge := maxf(absf(x), absf(z))
			if edge <= INNER_HALF + SKIRT_STEP * 2.0:
				h -= 2.0
			var i := iz * count + ix
			vertices[i] = Vector3(x, h, z)
			var normal: Vector3 = _hf.get_normal(x, z, SKIRT_STEP)
			normals[i] = normal
			var moisture: float = _hf.get_moisture(x, z)
			colors[i] = Color(0.0, moisture, clampf(0.5 + (h - 40.0) / 160.0, 0.0, 1.0), 1.0)

	var faces := PackedVector3Array()
	for iz in count - 1:
		for ix in count - 1:
			var x0 := -SKIRT_HALF + ix * SKIRT_STEP
			var z0 := -SKIRT_HALF + iz * SKIRT_STEP
			# Skip quads fully inside the streamed area.
			if x0 >= -INNER_HALF and x0 + SKIRT_STEP <= INNER_HALF and z0 >= -INNER_HALF and z0 + SKIRT_STEP <= INNER_HALF:
				continue
			var i0 := iz * count + ix
			var i1 := i0 + 1
			var i2 := i0 + count
			var i3 := i2 + 1
			# Clockwise viewed from above = Godot front face (see terrain_chunk.gd).
			indices.append(i0)
			indices.append(i1)
			indices.append(i2)
			indices.append(i1)
			indices.append(i3)
			indices.append(i2)
			faces.append(vertices[i0])
			faces.append(vertices[i1])
			faces.append(vertices[i2])
			faces.append(vertices[i1])
			faces.append(vertices[i3])
			faces.append(vertices[i2])

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := ShaderMaterial.new()
	material.shader = TerrainShader
	mesh.surface_set_material(0, material)

	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "OuterSkirt"
	mesh_instance.mesh = mesh
	add_child(mesh_instance)

	var body := StaticBody3D.new()
	body.name = "OuterSkirtCollision"
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	add_child(body)


# --- Distant peaks ---------------------------------------------------------------

func _build_distant_peaks() -> void:
	# Near, mid and far walls: huge steep faces that dominate the horizon.
	_add_peak_layer(640.0, 300.0, 760.0, Color(0.30, 0.34, 0.40), Color(0.92, 0.95, 0.99), 260)
	_add_peak_layer(980.0, 420.0, 900.0, Color(0.38, 0.44, 0.53), Color(0.90, 0.94, 0.99), 240)
	_add_peak_layer(1380.0, 520.0, 1050.0, Color(0.46, 0.53, 0.64), Color(0.88, 0.92, 0.98), 200)


func _add_peak_layer(radius: float, min_height: float, max_height: float, rock_color: Color, snow_color: Color, segments: int) -> void:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()

	for i in segments:
		var angle := TAU * i / segments
		var ridge := _ridge_shape(angle, radius)
		var top := min_height + ridge * (max_height - min_height)
		var wobble := sin(angle * 17.0 + radius * 0.01) * radius * 0.025
		var r_base := radius * 1.05 + wobble
		var r_mid := radius * 0.97 + wobble * 0.5
		var r_top := radius + wobble * 0.25

		# Three rows: base, mid shoulder and jagged top.
		vertices.append(Vector3(cos(angle) * r_base, -140.0, sin(angle) * r_base))
		vertices.append(Vector3(cos(angle) * r_mid, top * 0.45, sin(angle) * r_mid))
		vertices.append(Vector3(cos(angle) * r_top, top, sin(angle) * r_top))

		var inward := Vector3(-cos(angle), 0.15, -sin(angle)).normalized()
		normals.append(inward)
		normals.append(inward)
		normals.append(inward)

		var streak := sin(angle * 37.0 + radius) * 0.5 + 0.5
		var streak2 := sin(angle * 11.0 + 2.3) * 0.5 + 0.5
		var base_color := rock_color.darkened(0.38)
		var mid_snow := smoothstep(0.5, 0.85, ridge) * 0.35 + streak * 0.22 * smoothstep(0.3, 0.7, ridge)
		var mid_color := rock_color.darkened(0.1).lerp(snow_color, mid_snow)
		var top_snow := smoothstep(0.35, 0.8, ridge) * 0.85 + streak2 * 0.15
		var top_color := rock_color.lerp(snow_color, clampf(top_snow, 0.0, 1.0))

		colors.append(base_color)
		colors.append(mid_color)
		colors.append(top_color)

	for i in segments:
		var a := i * 3
		var b := ((i + 1) % segments) * 3
		# Base -> mid
		indices.append(a)
		indices.append(b)
		indices.append(a + 1)
		indices.append(a + 1)
		indices.append(b)
		indices.append(b + 1)
		# Mid -> top
		indices.append(a + 1)
		indices.append(b + 1)
		indices.append(a + 2)
		indices.append(a + 2)
		indices.append(b + 1)
		indices.append(b + 2)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 1.0
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, material)

	var instance := MeshInstance3D.new()
	instance.name = "MountainWall_%d" % int(radius)
	instance.mesh = mesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)


func _ridge_shape(angle: float, radius: float) -> float:
	var v := sin(angle * 3.0 + radius * 0.01) * 0.5 + 0.5
	v = v * 0.55 + (sin(angle * 11.0 + 1.7) * 0.5 + 0.5) * 0.3
	v = v * 0.72 + (sin(angle * 29.0 + radius) * 0.5 + 0.5) * 0.28
	return clampf(v, 0.0, 1.0)



# --- Temple landmark -----------------------------------------------------------------

func _build_temple_landmark() -> void:
	var temple: Node3D = TempleLandmarkScript.new()
	temple.name = "KedarnathTempleLandmark"
	add_child(temple)
