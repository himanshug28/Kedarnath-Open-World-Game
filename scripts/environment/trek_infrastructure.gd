extends Node3D
## Kedarnath trek infrastructure: utility poles with overhead cables,
## green trekking shelters, stone retaining walls - all placed on the
## streamed terrain and merged into MultiMeshes where possible.

const HeightfieldScript = preload("res://scripts/environment/terrain_heightfield.gd")

var _hf: HeightfieldScript
var _stone_mat: StandardMaterial3D
var _wood_mat: StandardMaterial3D
var _roof_mat: StandardMaterial3D
var _cable_mat: StandardMaterial3D


func _ready() -> void:
	_hf = HeightfieldScript.new()
	_stone_mat = _material(Color(0.44, 0.42, 0.38), 0.95)
	_wood_mat = _material(Color(0.3, 0.2, 0.11), 0.9)
	_roof_mat = _material(Color(0.12, 0.34, 0.18), 0.7)
	_cable_mat = _material(Color(0.07, 0.07, 0.08), 0.6)
	_build_power_line()
	_build_shelters()
	_build_retaining_walls()


# --- Utility line -----------------------------------------------------------------

func _build_power_line() -> void:
	var pole_transforms: Array[Transform3D] = []
	var arm_transforms: Array[Transform3D] = []
	var cable_transforms: Array[Transform3D] = []
	var tops: Array[Vector3] = []
	var sides: Array[Vector3] = []
	var ts: Array[float] = [0.07, 0.18, 0.29, 0.4, 0.51, 0.62, 0.73, 0.84, 0.93]

	for t in ts:
		var p: Vector3 = _hf.get_trail_point(t)
		var ahead: Vector3 = _hf.get_trail_point(minf(t + 0.004, 1.0))
		var dir := ahead - p
		dir.y = 0.0
		dir = dir.normalized()
		var side := Vector3(-dir.z, 0.0, dir.x)
		var pos := p + side * 5.5
		var ground: float = _hf.get_height(pos.x, pos.z)
		var pole_height := 8.0
		pole_transforms.append(Transform3D(Basis(), Vector3(pos.x, ground + pole_height * 0.5 - 0.2, pos.z)))
		var yaw := atan2(dir.x, dir.z)
		var top := Vector3(pos.x, ground + pole_height - 0.9, pos.z)
		arm_transforms.append(Transform3D(Basis(Vector3.UP, yaw), top))
		tops.append(top)
		sides.append(side)

	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.09
	pole_mesh.bottom_radius = 0.14
	pole_mesh.height = 8.0
	pole_mesh.radial_segments = 6
	_multimesh("PowerPoles", pole_mesh, _wood_mat, pole_transforms, true)

	var arm_mesh := BoxMesh.new()
	arm_mesh.size = Vector3(2.0, 0.1, 0.1)
	_multimesh("PowerCrossarms", arm_mesh, _wood_mat, arm_transforms, true)

	for i in range(tops.size() - 1):
		var a := tops[i]
		var b := tops[i + 1]
		var s := sides[i]
		for offset: float in [-0.65, 0.0, 0.65]:
			var pa := a + s * offset
			var pb := b + s * offset
			var prev := pa
			for seg in range(1, 9):
				var u := float(seg) / 8.0
				var cur := pa.lerp(pb, u) - Vector3.UP * sin(u * PI) * 1.3
				var mid := (prev + cur) * 0.5
				var d := cur - prev
				var length := d.length()
				var basis := Basis(Quaternion(Vector3.UP, d.normalized())) * Basis.from_scale(Vector3(1.0, length, 1.0))
				cable_transforms.append(Transform3D(basis, mid))
				prev = cur

	var cable_mesh := CylinderMesh.new()
	cable_mesh.top_radius = 0.02
	cable_mesh.bottom_radius = 0.02
	cable_mesh.height = 1.0
	cable_mesh.radial_segments = 4
	_multimesh("OverheadCables", cable_mesh, _cable_mat, cable_transforms, false)


# --- Shelters ---------------------------------------------------------------------

func _build_shelters() -> void:
	var ts: Array[float] = [0.22, 0.52, 0.8]
	for t in ts:
		var p: Vector3 = _hf.get_trail_point(t)
		var ahead: Vector3 = _hf.get_trail_point(minf(t + 0.004, 1.0))
		var dir := ahead - p
		dir.y = 0.0
		dir = dir.normalized()
		var side := Vector3(-dir.z, 0.0, dir.x)
		var h_left: float = _hf.get_height(p.x + side.x * 10.0, p.z + side.z * 10.0)
		var h_right: float = _hf.get_height(p.x - side.x * 10.0, p.z - side.z * 10.0)
		var chosen := side if h_left <= h_right else -side
		var pos := p + chosen * 10.0
		var ground: float = _hf.get_height(pos.x, pos.z)

		var root := Node3D.new()
		root.name = "Shelter_%d" % int(t * 100.0)
		root.position = Vector3(pos.x, ground, pos.z)
		root.rotation.y = atan2(chosen.x, chosen.z)
		add_child(root)

		_shelter_box(root, "Floor", Vector3(5.2, 0.3, 4.0), Vector3(0, -0.1, 0), _stone_mat)
		_shelter_box(root, "BackWall", Vector3(5.2, 2.4, 0.3), Vector3(0, 1.2, 1.85), _stone_mat)
		_shelter_box(root, "LeftWall", Vector3(0.3, 2.4, 3.7), Vector3(-2.45, 1.2, 0), _stone_mat)
		_shelter_box(root, "RightWall", Vector3(0.3, 2.4, 3.7), Vector3(2.45, 1.2, 0), _stone_mat)
		_shelter_box(root, "FrontLeft", Vector3(1.5, 2.4, 0.3), Vector3(-1.85, 1.2, -1.85), _stone_mat)
		_shelter_box(root, "FrontRight", Vector3(1.5, 2.4, 0.3), Vector3(1.85, 1.2, -1.85), _stone_mat)
		_shelter_box(root, "RidgeBeam", Vector3(5.8, 0.18, 0.18), Vector3(0, 3.1, 0), _wood_mat)
		_shelter_box(root, "Bench", Vector3(3.2, 0.4, 0.5), Vector3(0, 0.45, 1.2), _wood_mat)
		_shelter_box(root, "SignPost", Vector3(0.1, 1.6, 0.1), Vector3(3.1, 0.8, -2.2), _wood_mat)
		_shelter_box(root, "SignBoard", Vector3(1.2, 0.4, 0.08), Vector3(3.1, 1.55, -2.2), _wood_mat)

		var roof_front := _shelter_box(root, "RoofFront", Vector3(5.8, 0.12, 2.4), Vector3(0, 2.7, -1.0), _roof_mat)
		roof_front.rotation_degrees.x = 22.0
		var roof_back := _shelter_box(root, "RoofBack", Vector3(5.8, 0.12, 2.4), Vector3(0, 2.7, 1.0), _roof_mat)
		roof_back.rotation_degrees.x = -22.0


# --- Retaining walls ----------------------------------------------------------------

func _build_retaining_walls() -> void:
	var block_transforms: Array[Transform3D] = []
	var stretches: Array[float] = [0.1, 0.34, 0.66]
	for start in stretches:
		for i in 34:
			var t := start + i * 0.002
			var p: Vector3 = _hf.get_trail_point(t)
			var ahead: Vector3 = _hf.get_trail_point(minf(t + 0.004, 1.0))
			var dir := ahead - p
			dir.y = 0.0
			dir = dir.normalized()
			var side := Vector3(-dir.z, 0.0, dir.x)
			var h_left: float = _hf.get_height(p.x + side.x * 4.0, p.z + side.z * 4.0)
			var h_right: float = _hf.get_height(p.x - side.x * 4.0, p.z - side.z * 4.0)
			var downhill := side if h_left < h_right else -side
			var pos := p + downhill * 3.5
			var ground: float = _hf.get_height(pos.x, pos.z)
			var yaw := atan2(dir.x, dir.z)
			for row in 3:
				var stagger := 0.31 if row % 2 == 0 else 0.0
				var block_pos := Vector3(pos.x + dir.x * stagger, ground + 0.16 + row * 0.31, pos.z + dir.z * stagger)
				var basis := Basis(Vector3.UP, yaw + randf_range(-0.06, 0.06))
				block_transforms.append(Transform3D(basis, block_pos))

	var block_mesh := BoxMesh.new()
	block_mesh.size = Vector3(0.44, 0.3, 0.62)
	_multimesh("RetainingWallBlocks", block_mesh, _stone_mat, block_transforms, true)


# --- Helpers -----------------------------------------------------------------------

func _material(color: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material


func _shelter_box(parent: Node3D, node_name: String, size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	parent.add_child(instance)
	return instance


func _multimesh(node_name: String, mesh: Mesh, material: Material, transforms: Array[Transform3D], shadows: bool) -> void:
	if transforms.is_empty():
		return
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = transforms.size()
	for i in transforms.size():
		multimesh.set_instance_transform(i, transforms[i])
	var node := MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = multimesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
