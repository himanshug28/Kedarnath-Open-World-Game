extends Node3D
## Procedural Himalayan vegetation scatter using MultiMeshInstance3D.
##
## The 512 x 512 m area is split into 4 x 4 cells of 128 m. Each cell owns its
## own MultiMesh nodes, so Godot's visibility ranges give us real distance LOD
## (near detailed trees / far simplified trees) and cheap culling per cell.
##
## Placement rules: slope, altitude (treeline), distance to trail and river,
## moisture and forest-patch noise - no uniform repetition.

const Factory = preload("res://scripts/environment/vegetation_factory.gd")
const HeightfieldScript = preload("res://scripts/environment/terrain_heightfield.gd")

const CELL_SIZE := 128.0
const CELLS_PER_SIDE := 4
const HALF_AREA := 256.0

@export var density_multiplier := 1.0
@export var master_seed := 20260214

class ScatterCell:
	var pine_near: Array[Transform3D] = []
	var pine_far: Array[Transform3D] = []
	var deodar_near: Array[Transform3D] = []
	var deodar_far: Array[Transform3D] = []
	var shrub: Array[Transform3D] = []
	var grass: Array[Transform3D] = []
	var flower: Array[Transform3D] = []
	var rock: Array[Transform3D] = []
	var boulder: Array[Transform3D] = []

var _hf: HeightfieldScript
var _temple_center := Vector2.ZERO
var _forest_noise := FastNoiseLite.new()

var _pine: ArrayMesh
var _pine_far: ArrayMesh
var _deodar: ArrayMesh
var _deodar_far: ArrayMesh
var _shrub: ArrayMesh
var _grass: ArrayMesh
var _flower: ArrayMesh
var _rock: ArrayMesh

var _tree_mat: ShaderMaterial
var _grass_mat: ShaderMaterial
var _shrub_mat: ShaderMaterial
var _flower_mat: ShaderMaterial
var _rock_mat: ShaderMaterial

var _instance_total := 0
var _node_total := 0


func _ready() -> void:
	_hf = HeightfieldScript.new()
	# Keep the temple plinth and courtyard clear of scatter (temple_landmark.gd
	# places the temple this far from the same trail point).
	var temple_point: Vector3 = _hf.get_trail_point(0.97)
	_temple_center = Vector2(temple_point.x + 14.0, temple_point.z - 8.0)
	_forest_noise.seed = 501
	_forest_noise.frequency = 0.008
	_forest_noise.fractal_octaves = 3

	_build_resources()
	var density := _density()
	var cells: Array[ScatterCell] = []
	for i in CELLS_PER_SIDE * CELLS_PER_SIDE:
		cells.append(ScatterCell.new())

	_scatter_trees(cells, density)
	_scatter_shrubs(cells, density)
	_scatter_grass(cells, density)
	_scatter_rocks(cells, density)
	_scatter_flowers(cells, density)
	_create_multimeshes(cells)
	print("[VEGETATION] %d instances in %d MultiMesh nodes (density %.2f)" % [_instance_total, _node_total, density])


func _near_temple(px: float, pz: float) -> bool:
	return Vector2(px, pz).distance_to(_temple_center) < 21.0


func _density() -> float:
	return density_multiplier * GraphicsSettings.vegetation_density


func _build_resources() -> void:
	_pine = Factory.make_pine_mesh(true)
	_pine_far = Factory.make_pine_mesh(false)
	_deodar = Factory.make_deodar_mesh(true)
	_deodar_far = Factory.make_deodar_mesh(false)
	_shrub = Factory.make_shrub_mesh()
	_grass = Factory.make_grass_mesh()
	_flower = Factory.make_flower_mesh()
	_rock = Factory.make_rock_mesh()
	_tree_mat = Factory.foliage_material(0.012, 1.1)
	_grass_mat = Factory.foliage_material(0.22, 3.2)
	_shrub_mat = Factory.foliage_material(0.05, 2.0)
	_flower_mat = Factory.foliage_material(0.12, 2.8)
	_rock_mat = Factory.rock_material()


func _cell_index(x: float, z: float) -> int:
	var cx := clampi(floori((x + HALF_AREA) / CELL_SIZE), 0, CELLS_PER_SIDE - 1)
	var cz := clampi(floori((z + HALF_AREA) / CELL_SIZE), 0, CELLS_PER_SIDE - 1)
	return cz * CELLS_PER_SIDE + cx


# --- Scattering -----------------------------------------------------------------

func _scatter_trees(cells: Array[ScatterCell], density: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = master_seed + 1
	var step := 6.5
	var steps := int(500.0 / step)
	for iz in steps:
		for ix in steps:
			var px := -250.0 + ix * step + rng.randf_range(-2.8, 2.8)
			var pz := -250.0 + iz * step + rng.randf_range(-2.8, 2.8)
			if _near_temple(px, pz):
				continue
			if _hf.get_trail_distance(px, pz) < 6.0:
				continue
			if _hf.get_river_distance(px, pz) < 7.0:
				continue
			var h: float = _hf.get_height(px, pz)
			if h > 118.0:
				continue
			var n: Vector3 = _hf.get_normal(px, pz, 2.0)
			if n.y < 0.68:
				continue
			var patch := _forest_noise.get_noise_2d(px, pz) * 0.5 + 0.5
			var altitude_fade := 1.0 - smoothstep(60.0, 115.0, h)
			var chance := smoothstep(0.32, 0.72, patch) * 0.45 * altitude_fade * density
			if Vector2(px, pz).distance_to(Vector2(-6, 236)) < 16.0:
				chance *= 0.2
			if rng.randf() >= chance:
				continue
			var s := rng.randf_range(0.65, 1.5)
			var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.9, 1.15), s))
			var transform := Transform3D(basis, Vector3(px, h - 0.1, pz))
			var cell := cells[_cell_index(px, pz)]
			if h > 42.0 or rng.randf() < 0.4:
				cell.pine_near.append(transform)
				cell.pine_far.append(transform)
			else:
				cell.deodar_near.append(transform)
				cell.deodar_far.append(transform)


func _scatter_shrubs(cells: Array[ScatterCell], density: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = master_seed + 2
	var step := 7.0
	var steps := int(500.0 / step)
	for iz in steps:
		for ix in steps:
			var px := -250.0 + ix * step + rng.randf_range(-3.0, 3.0)
			var pz := -250.0 + iz * step + rng.randf_range(-3.0, 3.0)
			if _near_temple(px, pz):
				continue
			if _hf.get_trail_distance(px, pz) < 4.5:
				continue
			if _hf.get_river_distance(px, pz) < 5.0:
				continue
			var h: float = _hf.get_height(px, pz)
			if h > 125.0:
				continue
			var n: Vector3 = _hf.get_normal(px, pz, 2.0)
			if n.y < 0.55:
				continue
			var moisture: float = _hf.get_moisture(px, pz)
			if rng.randf() >= (0.2 + moisture * 0.3) * density:
				continue
			var s := rng.randf_range(0.6, 1.6)
			var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.2), s))
			cells[_cell_index(px, pz)].shrub.append(Transform3D(basis, Vector3(px, h - 0.05, pz)))


func _scatter_grass(cells: Array[ScatterCell], density: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = master_seed + 3
	var step := 2.6
	var steps := int(500.0 / step)
	for iz in steps:
		for ix in steps:
			var px := -250.0 + ix * step + rng.randf_range(-1.2, 1.2)
			var pz := -250.0 + iz * step + rng.randf_range(-1.2, 1.2)
			if _near_temple(px, pz):
				continue
			var trail: float = _hf.get_trail_distance(px, pz)
			if trail < 4.0:
				continue
			if _hf.get_river_distance(px, pz) < 3.5:
				continue
			var h: float = _hf.get_height(px, pz)
			if h > 130.0:
				continue
			var n: Vector3 = _hf.get_normal(px, pz, 2.0)
			if n.y < 0.55:
				continue
			var altitude_fade := 1.0 - smoothstep(65.0, 130.0, h)
			var chance := 0.6 * altitude_fade * density
			if trail < 12.0:
				chance *= 1.5
			if rng.randf() >= chance:
				continue
			var s := rng.randf_range(0.7, 1.5)
			var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, rng.randf_range(0.8, 1.4), s))
			cells[_cell_index(px, pz)].grass.append(Transform3D(basis, Vector3(px, h, pz)))


func _scatter_rocks(cells: Array[ScatterCell], density: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = master_seed + 4
	var step := 9.0
	var steps := int(500.0 / step)
	for iz in steps:
		for ix in steps:
			var px := -250.0 + ix * step + rng.randf_range(-4.0, 4.0)
			var pz := -250.0 + iz * step + rng.randf_range(-4.0, 4.0)
			if _near_temple(px, pz):
				continue
			var trail: float = _hf.get_trail_distance(px, pz)
			var river: float = _hf.get_river_distance(px, pz)
			var h: float = _hf.get_height(px, pz)
			var n: Vector3 = _hf.get_normal(px, pz, 2.0)
			var slope := 1.0 - n.y
			var chance := 0.0
			if river < 14.0:
				chance = 0.55
			elif trail < 8.0:
				chance = 0.4
			elif slope > 0.3:
				chance = 0.25
			if chance <= 0.0 or rng.randf() >= chance * density:
				continue
			var scale_vec := Vector3(rng.randf_range(0.4, 1.9), rng.randf_range(0.25, 1.0), rng.randf_range(0.4, 1.9))
			var up := n.lerp(Vector3.UP, 0.4).normalized()
			var basis := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(scale_vec)
			# Embed rocks into the ground (never floating on slopes).
			cells[_cell_index(px, pz)].rock.append(Transform3D(basis, Vector3(px, h - maxf(0.25, scale_vec.y * 0.4), pz)))
			# Occasional large mossy boulder.
			if rng.randf() < 0.08 * density:
				var boulder_scale := Vector3(rng.randf_range(2.0, 4.5), rng.randf_range(1.2, 2.8), rng.randf_range(2.0, 4.5))
				var boulder_basis := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(boulder_scale)
				cells[_cell_index(px, pz)].boulder.append(Transform3D(boulder_basis, Vector3(px, h - boulder_scale.y * 0.45, pz)))


func _scatter_flowers(cells: Array[ScatterCell], density: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = master_seed + 5
	var step := 6.0
	var steps := int(500.0 / step)
	for iz in steps:
		for ix in steps:
			var px := -250.0 + ix * step + rng.randf_range(-2.5, 2.5)
			var pz := -250.0 + iz * step + rng.randf_range(-2.5, 2.5)
			if _near_temple(px, pz):
				continue
			if _hf.get_trail_distance(px, pz) < 4.2:
				continue
			if _hf.get_river_distance(px, pz) < 4.0:
				continue
			var h: float = _hf.get_height(px, pz)
			if h > 92.0:
				continue
			var n: Vector3 = _hf.get_normal(px, pz, 2.0)
			if n.y < 0.75:
				continue
			if _hf.get_moisture(px, pz) < 0.45:
				continue
			if rng.randf() >= 0.13 * density:
				continue
			var s := rng.randf_range(0.7, 1.6)
			var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s))
			cells[_cell_index(px, pz)].flower.append(Transform3D(basis, Vector3(px, h, pz)))


# --- MultiMesh creation -----------------------------------------------------------

func _create_multimeshes(cells: Array[ScatterCell]) -> void:
	for cz in CELLS_PER_SIDE:
		for cx in CELLS_PER_SIDE:
			var cell := cells[cz * CELLS_PER_SIDE + cx]
			_add_multimesh("pine_near", cell.pine_near, _pine, _tree_mat, 0.0, 150.0, true, cx, cz)
			_add_multimesh("pine_far", cell.pine_far, _pine_far, _tree_mat, 150.0, 430.0, false, cx, cz)
			_add_multimesh("deodar_near", cell.deodar_near, _deodar, _tree_mat, 0.0, 150.0, true, cx, cz)
			_add_multimesh("deodar_far", cell.deodar_far, _deodar_far, _tree_mat, 150.0, 430.0, false, cx, cz)
			_add_multimesh("shrub", cell.shrub, _shrub, _shrub_mat, 0.0, 170.0, false, cx, cz)
			_add_multimesh("grass", cell.grass, _grass, _grass_mat, 0.0, 55.0, false, cx, cz)
			_add_multimesh("flower", cell.flower, _flower, _flower_mat, 0.0, 55.0, false, cx, cz)
			_add_multimesh("rock", cell.rock, _rock, _rock_mat, 0.0, 230.0, true, cx, cz)
			_add_multimesh("boulder", cell.boulder, _rock, _rock_mat, 0.0, 320.0, true, cx, cz)


func _add_multimesh(kind: String, transforms: Array[Transform3D], mesh: Mesh, material: Material, begin: float, end: float, shadows: bool, cx: int, cz: int) -> void:
	if transforms.is_empty():
		return
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = transforms.size()
	# Instance transforms are authored in world space; rebase them onto the
	# cell centre and put the NODE there too, so visibility ranges are
	# measured per cell (the designed LOD) instead of from the world origin.
	var center := Vector3(-HALF_AREA + (float(cx) + 0.5) * CELL_SIZE, 0.0, -HALF_AREA + (float(cz) + 0.5) * CELL_SIZE)
	center.y = _hf.get_height(center.x, center.z)
	for i in transforms.size():
		var local_t: Transform3D = transforms[i]
		local_t.origin -= center
		multimesh.set_instance_transform(i, local_t)
	var node := MultiMeshInstance3D.new()
	node.name = "%s_%d_%d" % [kind, cx, cz]
	node.multimesh = multimesh
	node.material_override = material
	node.position = center
	node.visibility_range_begin = begin
	node.visibility_range_end = end
	node.visibility_range_begin_margin = 10.0
	node.visibility_range_end_margin = 10.0
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	_instance_total += transforms.size()
	_node_total += 1
