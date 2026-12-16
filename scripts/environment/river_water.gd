extends Node3D
## Animated river ribbon following the Mandakini-inspired channel, plus a
## small waterfall with mist particles at a rock ledge.

const HeightfieldScript = preload("res://scripts/environment/terrain_heightfield.gd")
const WATER_SHADER = preload("res://shaders/mountain_stream.gdshader")

const SAMPLE_STEP := 6.0

var _hf: HeightfieldScript


func _ready() -> void:
	_hf = HeightfieldScript.new()
	_build_river_ribbon()
	_build_waterfall()


# --- River ribbon ----------------------------------------------------------------

func _build_river_ribbon() -> void:
	var points: PackedVector2Array = _chaikin(_hf.river_points, 2)
	var samples := _sample_polyline(points, SAMPLE_STEP)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var length := 0.0

	for i in samples.size():
		var p: Vector2 = samples[i]
		var dir: Vector2
		if i < samples.size() - 1:
			dir = samples[i + 1] - p
		else:
			dir = p - samples[i - 1]
		dir = dir.normalized()
		var side := Vector2(-dir.y, dir.x)
		if i > 0:
			length += p.distance_to(samples[i - 1])
		var width := 8.0 + sin(length * 0.06) * 1.8
		var center_y: float = _hf.get_height(p.x, p.y) + 0.9
		vertices.append(Vector3(p.x + side.x * width * 0.5, center_y, p.y + side.y * width * 0.5))
		vertices.append(Vector3(p.x - side.x * width * 0.5, center_y, p.y - side.y * width * 0.5))
		normals.append(Vector3.UP)
		normals.append(Vector3.UP)
		uvs.append(Vector2(0.0, length / 6.0))
		uvs.append(Vector2(1.0, length / 6.0))

	for i in samples.size() - 1:
		var a := i * 2
		var b := a + 2
		indices.append(a)
		indices.append(b)
		indices.append(a + 1)
		indices.append(a + 1)
		indices.append(b)
		indices.append(b + 1)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _water_material(0.8, 1.0))

	var instance := MeshInstance3D.new()
	instance.name = "RiverSurface"
	instance.mesh = mesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)


# --- Waterfall -------------------------------------------------------------------

func _build_waterfall() -> void:
	var points: PackedVector2Array = _chaikin(_hf.river_points, 2)
	var samples := _sample_polyline(points, SAMPLE_STEP)
	var center: Vector2 = samples[samples.size() / 2]
	var river_y: float = _hf.get_height(center.x, center.y) + 0.9
	var bank_x := center.x + 11.0
	var bank_y: float = _hf.get_height(bank_x, center.y)

	var rock_material := StandardMaterial3D.new()
	rock_material.albedo_color = Color(0.3, 0.29, 0.27)
	rock_material.roughness = 0.95

	var ledge := StaticBody3D.new()
	ledge.name = "WaterfallLedge"
	ledge.collision_layer = 1
	ledge.collision_mask = 0
	ledge.position = Vector3(bank_x, bank_y + 3.0, center.y)
	add_child(ledge)

	var ledge_mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(7.0, 10.0, 6.0)
	ledge_mesh.mesh = box
	ledge_mesh.material_override = rock_material
	ledge.add_child(ledge_mesh)
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(7.0, 10.0, 6.0)
	shape.shape = box_shape
	ledge.add_child(shape)

	# Falling water sheet on the river-facing side of the ledge.
	var fall_height := maxf(bank_y + 8.0 - river_y, 2.0)
	var fall := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(3.2, fall_height)
	fall.mesh = quad
	fall.material_override = _water_material(2.4, 1.4)
	fall.position = Vector3(bank_x - 3.6, river_y + fall_height * 0.5, center.y)
	fall.rotation_degrees.y = 90.0
	fall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fall)

	# Mist particles at the base.
	var particles := GPUParticles3D.new()
	particles.name = "Mist"
	particles.amount = 24
	particles.lifetime = 1.6
	particles.position = Vector3(bank_x - 4.0, river_y + 0.5, center.y)
	particles.emitting = true
	var process := ParticleProcessMaterial.new()
	process.direction = Vector3(-0.3, 1.0, 0.0)
	process.spread = 35.0
	process.initial_velocity_min = 0.4
	process.initial_velocity_max = 1.2
	process.gravity = Vector3(0.0, 0.25, 0.0)
	process.scale_min = 0.6
	process.scale_max = 1.6
	particles.process_material = process
	var mist_quad := QuadMesh.new()
	mist_quad.size = Vector2(1.2, 1.2)
	var mist_material := StandardMaterial3D.new()
	mist_material.albedo_color = Color(0.9, 0.95, 1.0, 0.18)
	mist_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mist_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mist_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	mist_quad.material = mist_material
	particles.draw_pass_1 = mist_quad
	add_child(particles)


# --- Helpers ---------------------------------------------------------------------

func _water_material(speed: float, foam: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = WATER_SHADER
	material.set_shader_parameter("flow_speed", speed)
	material.set_shader_parameter("foam_amount", foam)
	return material


func _sample_polyline(points: PackedVector2Array, step: float) -> Array[Vector2]:
	var result: Array[Vector2] = []
	for i in range(points.size() - 1):
		var a := points[i]
		var b := points[i + 1]
		var segment := a.distance_to(b)
		var count := maxi(1, int(ceil(segment / step)))
		for j in count:
			result.append(a.lerp(b, float(j) / count))
	result.append(points[points.size() - 1])
	return result


func _chaikin(points: PackedVector2Array, iterations: int) -> PackedVector2Array:
	var current := points
	for _i in iterations:
		var next := PackedVector2Array()
		next.append(current[0])
		for j in range(current.size() - 1):
			var a := current[j]
			var b := current[j + 1]
			next.append(a.lerp(b, 0.25))
			next.append(a.lerp(b, 0.75))
		next.append(current[current.size() - 1])
		current = next
	return current
