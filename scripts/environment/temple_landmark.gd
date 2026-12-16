extends Node3D
## Procedurally modelled Kedarnath Temple landmark at the end of the trail.
##
## Rebuilt from shaped geometry (not a textured cube) following the real
## temple's massing as seen in reference photographs:
##  - grey ashlar-stone mandapa hall with corner quoins, course bands and a
##    stepped cornice
##  - triangular front gable (pediment) with raking cornice, blue edge trim
##    and a central medallion, under blue-grey pitched roof slabs
##  - pillared entrance porch with blue/red painted door surround, arched
##    voussoirs, planked wooden doors with brass studs, and carved niches
##    with statues flanking the door
##  - a stepped, tapering stone shikhara rising behind the gable, capped by
##    a small red-banded chamber and a golden kalasha finial
##  - stone-paved courtyard plinth with entrance steps and metal railing
##  - a dark weathered stone Nandi bull seated in the traditional resting
##    pose on a pedestal before the entrance, facing the temple
##  - a marigold floral arch over the entrance pediment with hanging garland
##    strands and the Devanagari sign "जय श्री केदार" in its centre
##  - a hollow interior: mandapa with pillars, a railed Garbhagriha with the
##    triangular Kedarnath Ji stone form under a canopy, diya lamps and
##    incense; hinged doors that open for barefoot darshan (footwear removal
##    at the porch, Z-key Garbhagriha entry tween)
##
## Local axes: +Z is the temple front (entrance), the root sits on the
## heightfield at the plinth centre and is yawed to face the trail.
## Stonework shading is world-space procedural masonry (temple_stone.gdshader);
## collision is a set of boxes/cylinders matching the walls and main masses.

const HeightfieldScript = preload("res://scripts/environment/terrain_heightfield.gd")
const TempleStoneShader = preload("res://shaders/temple_stone.gdshader")
# Devanagari-capable font (Noto Sans Devanagari Bold, SIL OFL 1.1 - see
# assets/fonts/OFL.txt) so the entrance sign renders on every platform.
const TempleTextFont = preload("res://assets/fonts/NotoSansDevanagari-Bold.ttf")
const TempleArchText := "जय श्री केदार"

var _stone: Material
var _stone_trim: Material
var _stone_dark: Material
var _paving: Material
var _slate: Material
var _slate_blue: Material
var _wood: Material
var _wood_dark: Material
var _blue: Material
var _red: Material
var _orange_red: Material
var _gold: Material
var _metal: Material
var _dark_opening: Material
var _bench_orange: Material
var _nandi_stone: Material
var _flower_orange: Material
var _flower_yellow: Material
var _flower_red: Material
var _flowers_orange: Array[Transform3D] = []
var _flowers_yellow: Array[Transform3D] = []
var _flowers_red: Array[Transform3D] = []
var _silver: Material
var _leaf_green: Material
var _clay: Material
var _flame_mat: Material
var _deity_stone: Material
var _door_pivot_l: Node3D
var _door_pivot_r: Node3D
var _door_amount := 0.0
var _door_target := 0.0
var _placed_shoes: Node3D
var _player_ref: Player = null
var _in_footwear_zone := false
var _in_door_zone := false
var _in_mandapa_zone := false
var _in_garbhagriha_zone := false
var _last_prompt := ""
var _tween_active := false
var _tween_path: Array[Vector3] = []
var _tween_lengths: Array[float] = []
var _tween_total := 0.0
var _tween_distance := 0.0
var _tween_exit := false
var _pending_footwear := -1
var _pending_footwear_timer := 0.0
var _flames: Array[MeshInstance3D] = []
var _sanctum_light: OmniLight3D = null
var _mandapa_light: OmniLight3D = null
var _flicker_time := 0.0
var _rail_bar_transforms: Array[Transform3D] = []


func _ready() -> void:
	var hf: HeightfieldScript = HeightfieldScript.new()
	var point: Vector3 = hf.get_trail_point(0.97)
	var temple_x := point.x + 14.0
	var temple_z := point.z - 8.0
	var ground_y: float = hf.get_height(temple_x, temple_z)
	position = Vector3(temple_x, ground_y, temple_z)
	# Face the entrance toward the trail point the pilgrims approach from.
	rotation_degrees.y = -55.0

	_build_materials(ground_y)
	_build_plinth_and_courtyard()
	_build_hall()
	_build_interior()
	_build_gables_and_roof()
	_build_shikhara()
	_build_entrance()
	_build_floral_decoration()
	_build_nandi()
	_build_interactions()
	_build_collisions()
	print("[TEMPLE] Kedarnath Temple landmark built at (%.1f, %.1f)" % [temple_x, temple_z])


# --- Materials --------------------------------------------------------------------

func _build_materials(base_y: float) -> void:
	_stone = _stone_material(Color(0.55, 0.52, 0.46), 0.55, 1.15, base_y)
	_stone_trim = _stone_material(Color(0.63, 0.60, 0.53), 0.42, 0.92, base_y)
	_stone_dark = _stone_material(Color(0.43, 0.41, 0.38), 0.7, 1.45, base_y)
	_paving = _stone_material(Color(0.57, 0.54, 0.48), 0.95, 1.5, base_y - 3.0)
	_slate = _stone_material(Color(0.33, 0.39, 0.49), 0.85, 1.35, base_y)
	_slate_blue = _plain(Color(0.22, 0.40, 0.72), 0.65, 0.0)
	_wood = _plain(Color(0.40, 0.23, 0.11), 0.8, 0.0)
	_wood_dark = _plain(Color(0.20, 0.12, 0.06), 0.9, 0.0)
	_blue = _plain(Color(0.12, 0.22, 0.68), 0.6, 0.0)
	_red = _plain(Color(0.68, 0.12, 0.08), 0.6, 0.0)
	_orange_red = _plain(Color(0.70, 0.21, 0.06), 0.65, 0.0)
	_gold = _plain(Color(0.85, 0.62, 0.18), 0.3, 0.9)
	_metal = _plain(Color(0.74, 0.77, 0.79), 0.42, 0.6)
	_dark_opening = _plain(Color(0.07, 0.06, 0.05), 1.0, 0.0)
	_bench_orange = _plain(Color(0.82, 0.36, 0.05), 0.75, 0.0)
	# Weathered dark stone for the Nandi statue: very large courses so the
	# joints read as carved block boundaries, not tiles.
	_nandi_stone = _stone_material(Color(0.41, 0.39, 0.35), 1.7, 2.9, base_y - 2.0)
	# Marigold flowers: saturated orange/yellow with a few deep red heads.
	_flower_orange = _plain(Color(0.92, 0.48, 0.04), 0.9, 0.0)
	_flower_yellow = _plain(Color(0.98, 0.75, 0.08), 0.9, 0.0)
	_flower_red = _plain(Color(0.85, 0.28, 0.03), 0.9, 0.0)
	_silver = _plain(Color(0.82, 0.84, 0.86), 0.32, 0.9)
	_leaf_green = _plain(Color(0.16, 0.38, 0.10), 0.85, 0.0)
	_clay = _plain(Color(0.45, 0.26, 0.14), 0.9, 0.0)
	_deity_stone = _stone_material(Color(0.38, 0.35, 0.31), 1.15, 2.1, base_y - 2.0)
	var flame := StandardMaterial3D.new()
	flame.albedo_color = Color(1.0, 0.62, 0.15)
	flame.emission_enabled = true
	flame.emission = Color(1.0, 0.55, 0.12)
	flame.emission_energy_multiplier = 2.4
	flame.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flame_mat = flame


func _stone_material(base: Color, row_height: float, block_length: float, base_y: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = TempleStoneShader
	mat.set_shader_parameter("base_color", base)
	mat.set_shader_parameter("joint_color", Color(0.22, 0.21, 0.19))
	mat.set_shader_parameter("row_height", row_height)
	mat.set_shader_parameter("block_length", block_length)
	mat.set_shader_parameter("base_y", base_y)
	return mat


func _plain(color: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	if metallic > 0.5:
		mat.emission_enabled = true
		mat.emission = color.darkened(0.55)
		mat.emission_energy_multiplier = 0.35
	return mat


# --- Plinth and courtyard -----------------------------------------------------------

func _build_plinth_and_courtyard() -> void:
	# Deep plinth (buried well below the sloping ground) and its paving slab.
	_tbox("Plinth", Vector3(20.0, 4.0, 29.0), Vector3(0.0, -1.2, 2.5), _stone_dark)
	_tbox("CourtyardPaving", Vector3(19.2, 0.18, 28.2), Vector3(0.0, 0.89, 2.5), _paving)
	# Stone kerbs along the platform sides.
	for s: float in [-1.0, 1.0]:
		_tbox("SideKerb", Vector3(0.45, 0.55, 28.4), Vector3(s * 9.85, 1.1, 2.5), _stone_trim)
	# Terraced entrance steps spilling out of the front gate down the slope.
	var step_tops: Array[float] = [0.72, 0.45, 0.18, -0.10]
	for i in step_tops.size():
		var top_y: float = step_tops[i]
		var height: float = top_y + 3.2
		_tbox("GateStep", Vector3(3.8, height, 0.55), Vector3(0.0, top_y - height * 0.5, 17.35 + float(i) * 0.55), _stone_trim)
	# (The Nandi statue on its pedestal stands here - see _build_nandi.)
	_build_railing()


func _build_railing() -> void:
	var rail_y := 1.53
	var top_y := 2.12
	# Front runs either side of the 3.8 m gate opening.
	for run in [[-9.6, -1.9], [1.9, 9.6]]:
		var run_arr: Array = run
		var length: float = float(run_arr[1]) - float(run_arr[0])
		var center_x: float = (float(run_arr[0]) + float(run_arr[1])) * 0.5
		_tbox("RailTopFront", Vector3(length, 0.09, 0.09), Vector3(center_x, top_y, 16.2), _metal)
		_tbox("RailMidFront", Vector3(length, 0.07, 0.07), Vector3(center_x, rail_y + 0.25, 16.2), _metal)
		_rail_bars(float(run_arr[0]), float(run_arr[1]), 16.2, true)
	# Side runs from the facade line to the front corners.
	for s: float in [-1.0, 1.0]:
		var x := s * 9.7
		_tbox("RailTopSide", Vector3(0.09, 0.09, 8.2), Vector3(x, top_y, 12.1), _metal)
		_tbox("RailMidSide", Vector3(0.07, 0.07, 8.2), Vector3(x, rail_y + 0.25, 12.1), _metal)
		_rail_bars_side(x)
	# Stouter posts at corners, gate ends and along the runs.
	var post_positions: Array[Vector3] = [
		Vector3(-9.6, 0, 16.2), Vector3(-1.9, 0, 16.2), Vector3(1.9, 0, 16.2), Vector3(9.6, 0, 16.2),
		Vector3(-5.7, 0, 16.2), Vector3(5.7, 0, 16.2),
		Vector3(-9.7, 0, 12.1), Vector3(9.7, 0, 12.1), Vector3(-9.7, 0, 8.0), Vector3(9.7, 0, 8.0),
	]
	for p: Vector3 in post_positions:
		_tbox("RailPost", Vector3(0.15, 1.3, 0.15), Vector3(p.x, 1.58, p.z), _metal)
	# Gate posts with stone caps.
	for s: float in [-1.0, 1.0]:
		_tbox("GatePost", Vector3(0.4, 1.55, 0.4), Vector3(s * 1.95, 1.7, 16.2), _stone_trim)
		_tcyl("GatePostCap", 0.06, 0.42, 0.35, Vector3(s * 1.95, 2.62, 16.2), _stone_trim, 4, Vector3(0.0, 45.0, 0.0))
	_build_rail_bars_multimesh()


func _rail_bars(x0: float, x1: float, z: float, _along_x: bool) -> void:
	var x := x0 + 0.17
	while x < x1 - 0.05:
		_rail_bar_transforms.append(Transform3D(Basis.IDENTITY, Vector3(x, 1.52, z)))
		x += 0.34


func _rail_bars_side(x: float) -> void:
	var z := 8.2
	while z < 16.0:
		_rail_bar_transforms.append(Transform3D(Basis.IDENTITY, Vector3(x, 1.52, z)))
		z += 0.34


func _build_rail_bars_multimesh() -> void:
	# All railing pickets in one MultiMesh draw call (was ~120 instances).
	if _rail_bar_transforms.is_empty():
		return
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.06, 1.12, 0.06)
	mesh.material = _metal
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = _rail_bar_transforms.size()
	for i in _rail_bar_transforms.size():
		multimesh.set_instance_transform(i, _rail_bar_transforms[i])
	var node := MultiMeshInstance3D.new()
	node.name = "RailBars"
	node.multimesh = multimesh
	add_child(node)


# --- Main hall ----------------------------------------------------------------------

func _build_hall() -> void:
	# Hollow hall: separate wall masses with a real doorway opening in the
	# front wall, so the interior behind the doors is genuine 3D space.
	# Front wall segments flank and cap the 2.5 m doorway (top at y4.75).
	_tbox("FrontWallLeft", Vector3(6.25, 5.5, 0.6), Vector3(-4.375, 3.55, 6.7), _stone)
	_tbox("FrontWallRight", Vector3(6.25, 5.5, 0.6), Vector3(4.375, 3.55, 6.7), _stone)
	_tbox("FrontWallTop", Vector3(2.5, 1.55, 0.6), Vector3(0.0, 5.525, 6.7), _stone)
	# Side and back walls.
	for s: float in [-1.0, 1.0]:
		_tbox("SideWall", Vector3(0.6, 5.5, 12.4), Vector3(s * 7.2, 3.55, 0.2), _stone)
	_tbox("BackWall", Vector3(15.0, 5.5, 0.6), Vector3(0.0, 3.55, -5.7), _stone)
	# Corner quoins and a skirting course.
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_tbox("Quoin", Vector3(0.95, 5.5, 0.95), Vector3(sx * 7.35, 3.55, 0.5 + sz * 6.15), _stone_trim)
	_tbox("HallSkirt", Vector3(15.5, 0.7, 13.5), Vector3(0.0, 1.15, 0.5), _stone_trim)
	# String course halfway up and the stepped eave cornice.
	_tbox("StringCourse", Vector3(15.35, 0.45, 13.35), Vector3(0.0, 4.55, 0.5), _stone_trim)
	_tbox("CorniceLower", Vector3(16.0, 0.35, 14.0), Vector3(0.0, 6.05, 0.5), _stone_trim)
	_tbox("CorniceUpper", Vector3(15.6, 0.3, 13.6), Vector3(0.0, 5.82, 0.5), _stone)
	# Carved frieze band and dentils on the front facade.
	_tbox("FriezeBand", Vector3(15.35, 0.55, 0.3), Vector3(0.0, 5.35, 7.06), _stone_trim)
	var dx := -7.0
	while dx <= 7.0:
		_tbox("Dentil", Vector3(0.34, 0.34, 0.25), Vector3(dx, 4.98, 7.14), _stone_trim)
		dx += 0.95
	# Carved square relief panels on the front wings.
	for s: float in [-1.0, 1.0]:
		_tbox("ReliefPanel", Vector3(1.5, 1.5, 0.14), Vector3(s * 5.7, 3.35, 7.04), _stone_trim)
		_tbox("ReliefPanelInner", Vector3(0.95, 0.95, 0.2), Vector3(s * 5.7, 3.35, 7.08), _stone_dark)
	# Small windows on both sides and the back.
	for s: float in [-1.0, 1.0]:
		for wz: float in [3.2, -2.8]:
			_tbox("SideWindow", Vector3(0.18, 1.25, 0.95), Vector3(s * 7.52, 3.9, wz), _dark_opening)
			_tbox("SideWindowLintel", Vector3(0.32, 0.3, 1.35), Vector3(s * 7.55, 4.68, wz), _stone_trim)
			_tbox("SideWindowSill", Vector3(0.32, 0.25, 1.3), Vector3(s * 7.55, 3.12, wz), _stone_trim)
		_tbox("BackWindow", Vector3(0.95, 1.25, 0.18), Vector3(s * 3.5, 3.9, -6.0), _dark_opening)
		_tbox("BackWindowLintel", Vector3(1.35, 0.3, 0.3), Vector3(s * 3.5, 4.68, -6.02), _stone_trim)


# --- Interior and Garbhagriha ---------------------------------------------------------

func _build_interior() -> void:
	# Stone floor and ceiling closing the mandapa volume.
	_tbox("InteriorFloor", Vector3(13.8, 0.25, 11.8), Vector3(0.0, 0.92, 0.45), _stone_dark)
	_tbox("ThresholdStep", Vector3(2.6, 0.32, 0.6), Vector3(0.0, 1.12, 6.15), _stone_trim)
	_tbox("InteriorCeiling", Vector3(14.2, 0.35, 12.6), Vector3(0.0, 6.15, 0.2), _stone_dark)
	# Carved frieze line running around the inner walls.
	for s: float in [-1.0, 1.0]:
		_tbox("InteriorFriezeSide", Vector3(0.18, 0.4, 11.6), Vector3(s * 6.82, 4.6, 0.4), _stone_trim)
	_tbox("InteriorFriezeBack", Vector3(13.6, 0.4, 0.18), Vector3(0.0, 4.6, -5.32), _stone_trim)
	# Four mandapa pillars with bases and capitals.
	for sx: float in [-1.0, 1.0]:
		for pz: float in [3.8, -0.6]:
			var px: float = sx * 4.6
			_tbox("PillarBase", Vector3(0.75, 0.5, 0.75), Vector3(px, 1.3, pz), _stone_trim)
			_tcyl("PillarShaft", 0.26, 0.30, 3.4, Vector3(px, 3.25, pz), _stone, 12, Vector3.ZERO)
			_tbox("PillarCapital", Vector3(0.85, 0.4, 0.85), Vector3(px, 5.15, pz), _stone_trim)
			_tbox("PillarBracket", Vector3(1.15, 0.3, 1.15), Vector3(px, 5.5, pz), _stone_dark)

	# Garbhagriha partition wall with a 1.7 m doorway, and sanctum side walls.
	for s: float in [-1.0, 1.0]:
		_tbox("SanctumPartition", Vector3(6.05, 4.95, 0.5), Vector3(s * 3.875, 3.52, -1.6), _stone)
		_tbox("SanctumSideWall", Vector3(0.5, 4.95, 3.8), Vector3(s * 3.4, 3.52, -3.5), _stone)
	_tbox("SanctumLintelWall", Vector3(1.7, 1.5, 0.5), Vector3(0.0, 5.25, -1.6), _stone)
	# Stone door frame on the sanctum opening, dressed with a marigold strand.
	for s: float in [-1.0, 1.0]:
		_tbox("SanctumFramePost", Vector3(0.38, 2.7, 0.68), Vector3(s * 1.02, 2.4, -1.6), _stone_trim)
	_tbox("SanctumFrameLintel", Vector3(2.45, 0.42, 0.68), Vector3(0.0, 3.82, -1.6), _stone_trim)
	for i in 9:
		var lx: float = -1.0 + float(i) * 0.25
		var sag: float = 3.58 - (1.0 - absf(lx)) * 0.22
		_tsphere("SanctumGarland", 0.085, Vector3(lx, sag, -1.22), _flower_yellow if i % 2 == 0 else _flower_orange)
	# Brass railing across the sanctum, keeping devotees before the deity.
	for rx: float in [-3.0, -2.0, -1.0, 0.0, 1.0, 2.0, 3.0]:
		_tcyl("SanctumRailPost", 0.045, 0.045, 0.95, Vector3(rx, 1.52, -2.7), _gold, 10, Vector3.ZERO)
	_tbox("SanctumRailTop", Vector3(6.3, 0.08, 0.08), Vector3(0.0, 1.98, -2.7), _gold)
	_tbox("SanctumRailMid", Vector3(6.3, 0.06, 0.06), Vector3(0.0, 1.6, -2.7), _gold)

	_build_deity()
	_build_diyas_and_lights()
	_build_incense()


func _build_deity() -> void:
	# Traditional stone pedestal (pitha) with front step.
	_tbox("DeityPedestalBase", Vector3(2.2, 0.5, 1.4), Vector3(0.0, 1.3, -3.9), _stone_dark)
	_tbox("DeityPedestalTop", Vector3(2.45, 0.18, 1.65), Vector3(0.0, 1.64, -3.9), _stone_trim)
	_tbox("DeityStep", Vector3(1.8, 0.35, 0.6), Vector3(0.0, 1.22, -2.95), _stone_trim)
	# Kedarnath Ji: the self-manifest irregular triangular rock form - stacked
	# weathered stone masses tapering to a soft apex, never a plain cylinder.
	_tsphere("KedarnathJiBase", 0.55, Vector3(-0.06, 1.98, -3.95), _deity_stone, Vector3(0.0, 15.0, 0.0), Vector3(1.18, 0.58, 0.88), self)
	_tsphere("KedarnathJiMiddle", 0.50, Vector3(0.05, 2.38, -3.88), _deity_stone, Vector3(0.0, -12.0, 0.0), Vector3(0.86, 0.78, 0.72), self)
	_tsphere("KedarnathJiApex", 0.42, Vector3(-0.02, 2.82, -3.92), _deity_stone, Vector3(0.0, 30.0, 0.0), Vector3(0.58, 0.95, 0.62), self)
	_tsphere("KedarnathJiLumpL", 0.20, Vector3(-0.48, 1.92, -3.55), _deity_stone, Vector3.ZERO, Vector3(1.0, 0.8, 1.0), self)
	_tsphere("KedarnathJiLumpR", 0.17, Vector3(0.46, 2.05, -4.2), _deity_stone, Vector3.ZERO, Vector3(1.0, 0.85, 1.0), self)
	# Silver covering plate on the front of the form, with a small trident ornament.
	_tsphere("KedarnathJiSilverCover", 0.34, Vector3(0.0, 2.72, -3.50), _silver, Vector3(-14.0, 0.0, 0.0), Vector3(0.58, 0.85, 0.24), self)
	_tcyl("SilverTridentShaft", 0.025, 0.025, 0.75, Vector3(0.72, 2.15, -3.45), _silver, 8, Vector3(0.0, 0.0, -8.0))
	for tx: float in [-0.09, 0.0, 0.09]:
		_tcyl("SilverTridentProng", 0.012, 0.018, 0.22, Vector3(0.72 + tx, 2.6, -3.45), _silver, 6, Vector3.ZERO)
	# Bilva leaves fanned on the silver cover.
	for i in 5:
		var ang: float = deg_to_rad(-40.0 + float(i) * 20.0)
		var lx: float = sin(ang) * 0.30
		var ly: float = 2.42 + cos(ang) * 0.10
		_tsphere("BilvaLeaf", 0.075, Vector3(lx, ly, -3.36), _leaf_green, Vector3(-18.0, 0.0, rad_to_deg(ang)), Vector3(1.9, 0.75, 0.28), self)
	# Marigold garland draped over the form, plus one hanging strand.
	for i in 13:
		var ga: float = PI * float(i) / 12.0
		var gx: float = cos(ga) * 0.58
		var gy: float = 2.42 + sin(ga) * 0.52
		_tsphere("DeityGarland", 0.082, Vector3(gx, gy, -3.48), _flower_orange if i % 2 == 0 else _flower_yellow)
	for i in 4:
		_tsphere("DeityGarlandStrand", 0.078, Vector3(0.0, 2.30 - float(i) * 0.16, -3.42), _flower_yellow if i % 2 == 0 else _flower_orange)
	# Brass offering plate with flowers and fruit on the pedestal step.
	_tcyl("OfferingPlate", 0.30, 0.24, 0.05, Vector3(-0.55, 1.76, -3.35), _gold, 18, Vector3.ZERO)
	var fruit_mats: Array[Material] = [_bench_orange, _red, _leaf_green]
	for i in 6:
		var fa: float = TAU * float(i) / 6.0
		_tsphere("OfferingFruit", 0.07, Vector3(-0.55 + cos(fa) * 0.15, 1.84, -3.35 + sin(fa) * 0.15), fruit_mats[i % 3])
	_tsphere("OfferingFlowers", 0.09, Vector3(0.45, 1.80, -3.30), _flower_orange, Vector3.ZERO, Vector3(1.2, 0.6, 1.2), self)
	# Canopy (chhatra) over the deity: brass pillars, silver slab, gold finial.
	for sx: float in [-1.0, 1.0]:
		for pz: float in [-3.25, -4.55]:
			_tcyl("CanopyPillar", 0.055, 0.055, 2.55, Vector3(sx * 1.05, 3.0, pz), _gold, 10, Vector3.ZERO)
	_tbox("CanopySlab", Vector3(2.6, 0.16, 2.0), Vector3(0.0, 4.38, -3.9), _silver)
	_tbox("CanopySlabTop", Vector3(1.7, 0.14, 1.35), Vector3(0.0, 4.62, -3.9), _silver)
	_tsphere("CanopyFinial", 0.14, Vector3(0.0, 4.85, -3.9), _gold)
	for i in 9:
		var cx: float = -1.15 + float(i) * 0.29
		_tcyl("CanopyFringe", 0.01, 0.05, 0.18, Vector3(cx, 4.22, -2.95), _gold, 6, Vector3(180.0, 0.0, 0.0))


func _build_diyas_and_lights() -> void:
	# Clay diya lamps with flickering flames around the sanctum.
	var diya_positions: Array[Vector3] = [
		Vector3(-0.85, 1.73, -3.25), Vector3(0.85, 1.73, -3.25),
		Vector3(-2.2, 1.08, -2.2), Vector3(2.2, 1.08, -2.2),
		Vector3(-2.2, 1.08, -5.0), Vector3(2.2, 1.08, -5.0),
		Vector3(-1.35, 1.08, -1.15), Vector3(1.35, 1.08, -1.15),
		Vector3(-5.2, 1.08, 2.0), Vector3(5.2, 1.08, 2.0),
	]
	for p: Vector3 in diya_positions:
		_tcyl("DiyaBowl", 0.13, 0.08, 0.08, p, _clay, 12, Vector3.ZERO)
		var flame := _tsphere("DiyaFlame", 0.055, p + Vector3(0.0, 0.11, 0.0), _flame_mat, Vector3.ZERO, Vector3(0.55, 1.25, 0.55), self)
		_flames.append(flame)
	_sanctum_light = OmniLight3D.new()
	_sanctum_light.name = "SanctumLight"
	_sanctum_light.position = Vector3(0.0, 3.4, -3.0)
	_sanctum_light.light_color = Color(1.0, 0.72, 0.38)
	_sanctum_light.light_energy = 1.35
	_sanctum_light.omni_range = 8.0
	_sanctum_light.omni_attenuation = 1.1
	add_child(_sanctum_light)
	_mandapa_light = OmniLight3D.new()
	_mandapa_light.name = "MandapaLight"
	_mandapa_light.position = Vector3(0.0, 4.3, 2.5)
	_mandapa_light.light_color = Color(1.0, 0.76, 0.45)
	_mandapa_light.light_energy = 0.75
	_mandapa_light.omni_range = 11.0
	_mandapa_light.omni_attenuation = 1.15
	add_child(_mandapa_light)


func _build_incense() -> void:
	# Incense holder with sticks beside the deity, and a slow smoke drift.
	# Offset to the side so the smoke never sits on the darshan axis.
	var base := Vector3(0.62, 1.45, -2.95)
	_tcyl("IncenseHolder", 0.09, 0.12, 0.1, base, _clay, 12, Vector3.ZERO)
	for i in 3:
		_tsegment("IncenseStick", base + Vector3(-0.04 + float(i) * 0.04, 0.03, 0.0), base + Vector3(-0.08 + float(i) * 0.06, 0.37, -0.03), 0.008, 0.005, _clay, self)
	var particles := GPUParticles3D.new()
	particles.name = "IncenseSmoke"
	particles.amount = 16
	particles.lifetime = 4.0
	particles.preprocess = 4.0
	particles.position = base + Vector3(0.0, 0.42, 0.0)
	var process := ParticleProcessMaterial.new()
	process.direction = Vector3(0.12, 1.0, -0.05)
	process.spread = 7.0
	process.initial_velocity_min = 0.08
	process.initial_velocity_max = 0.18
	process.gravity = Vector3.ZERO
	process.scale_min = 0.4
	process.scale_max = 0.9
	particles.process_material = process
	var quad := QuadMesh.new()
	quad.size = Vector2(0.16, 0.16)
	var smoke_mat := StandardMaterial3D.new()
	smoke_mat.albedo_color = Color(0.85, 0.87, 0.9, 0.38)
	smoke_mat.albedo_texture = _smoke_texture()
	smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smoke_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	smoke_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	smoke_mat.no_depth_test = false
	quad.material = smoke_mat
	particles.draw_pass_1 = quad
	add_child(particles)


func _smoke_texture() -> ImageTexture:
	# Soft radial puff so billboarded smoke quads have no visible square edges.
	var size := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var dx: float = (float(x) - 31.5) / 31.5
			var dy: float = (float(y) - 31.5) / 31.5
			var d: float = sqrt(dx * dx + dy * dy)
			var a: float = clampf(1.0 - d, 0.0, 1.0)
			a = a * a * (3.0 - 2.0 * a)
			img.set_pixel(x, y, Color(0.92, 0.93, 0.95, a))
	return ImageTexture.create_from_image(img)


# --- Gables and pitched roof ----------------------------------------------------------

func _build_gables_and_roof() -> void:
	# Front and back triangular gable walls.
	_tgable("FrontGable", 15.4, 3.3, 1.1, Vector3(0.0, 6.3, 6.0), _stone, 0.0)
	_tgable("BackGable", 15.4, 3.3, 1.1, Vector3(0.0, 6.3, -6.0), _stone, 180.0)
	# Blue-grey pitched roof slabs with ridge beam.
	_tbox("RoofSlabRight", Vector3(9.3, 0.35, 15.4), Vector3(4.0, 7.95, 0.5), _slate, Vector3(0.0, 0.0, -23.7))
	_tbox("RoofSlabLeft", Vector3(9.3, 0.35, 15.4), Vector3(-4.0, 7.95, 0.5), _slate, Vector3(0.0, 0.0, 23.7))
	_tbox("RidgeBeam", Vector3(0.55, 0.45, 15.4), Vector3(0.0, 9.72, 0.5), _stone_trim)
	# Raking cornice boards following the front pediment slopes, blue trim below.
	_tbox("RakingCorniceRight", Vector3(8.6, 0.5, 0.55), Vector3(3.85, 7.95, 7.22), _stone_trim, Vector3(0.0, 0.0, -23.2))
	_tbox("RakingCorniceLeft", Vector3(8.6, 0.5, 0.55), Vector3(-3.85, 7.95, 7.22), _stone_trim, Vector3(0.0, 0.0, 23.2))
	_tbox("PedimentTrimRight", Vector3(8.6, 0.26, 0.3), Vector3(3.85, 7.62, 7.24), _slate_blue, Vector3(0.0, 0.0, -23.2))
	_tbox("PedimentTrimLeft", Vector3(8.6, 0.26, 0.3), Vector3(-3.85, 7.62, 7.24), _slate_blue, Vector3(0.0, 0.0, 23.2))
	# Small medallion relief high in the pediment, above the floral arch sign.
	_tcyl("MedallionDisc", 0.58, 0.58, 0.16, Vector3(0.0, 8.95, 7.16), _stone_trim, 24, Vector3(90.0, 0.0, 0.0))
	_ttorus("MedallionRing", 0.54, 0.72, Vector3(0.0, 8.95, 7.23), _stone_dark, Vector3(90.0, 0.0, 0.0))
	_tcyl("MedallionFigureBody", 0.14, 0.22, 0.42, Vector3(0.0, 8.84, 7.28), _gold, 12, Vector3.ZERO)
	_tsphere("MedallionFigureHead", 0.15, Vector3(0.0, 9.16, 7.28), _gold)


# --- Shikhara tower -------------------------------------------------------------------

func _build_shikhara() -> void:
	var cz := -1.8
	# Stepped tapering tiers (square frustums) with protruding rib bands.
	_tfrustum("ShikharaTier1", 8.4, 7.2, 2.6, Vector3(0.0, 6.8, cz), _stone)
	_tbox("ShikharaBand1", Vector3(7.65, 0.38, 7.65), Vector3(0.0, 8.28, cz), _stone_trim)
	_tfrustum("ShikharaTier2", 7.0, 5.9, 2.6, Vector3(0.0, 9.75, cz), _stone)
	_tbox("ShikharaBand2", Vector3(6.35, 0.38, 6.35), Vector3(0.0, 11.24, cz), _stone_trim)
	_tfrustum("ShikharaTier3", 5.7, 4.7, 2.4, Vector3(0.0, 12.55, cz), _stone)
	_tbox("ShikharaBand3", Vector3(5.15, 0.38, 5.15), Vector3(0.0, 13.94, cz), _stone_trim)
	_tfrustum("ShikharaTier4", 4.5, 3.6, 2.0, Vector3(0.0, 15.05, cz), _stone)
	_tbox("ShikharaCap", Vector3(4.35, 0.4, 4.35), Vector3(0.0, 16.22, cz), _stone_trim)
	# Upper chamber with arched openings and a red frieze band.
	_tbox("Chamber", Vector3(3.6, 1.7, 3.6), Vector3(0.0, 17.25, cz), _stone_dark)
	for ox: float in [-1.1, 0.0, 1.1]:
		_tbox("ChamberOpening", Vector3(0.55, 0.95, 0.16), Vector3(ox, 17.25, cz + 1.82), _dark_opening)
	for s: float in [-1.0, 1.0]:
		_tbox("ChamberOpeningSide", Vector3(0.16, 0.95, 0.55), Vector3(s * 1.82, 17.25, cz), _dark_opening)
	_tbox("ChamberRedBand", Vector3(3.95, 0.72, 3.95), Vector3(0.0, 18.12, cz), _orange_red)
	_tbox("ChamberCap", Vector3(4.25, 0.35, 4.25), Vector3(0.0, 18.6, cz), _stone_trim)
	# Golden kalasha finial.
	_tcyl("FinialBase", 0.62, 0.74, 0.5, Vector3(0.0, 19.0, cz), _gold, 16, Vector3.ZERO)
	_tsphere("FinialBulb", 0.58, Vector3(0.0, 19.75, cz), _gold)
	_tcyl("FinialSpire", 0.04, 0.5, 1.55, Vector3(0.0, 20.75, cz), _gold, 16, Vector3.ZERO)
	_tsphere("FinialTip", 0.16, Vector3(0.0, 21.6, cz), _gold)


# --- Entrance porch, doors and niches ---------------------------------------------------

func _build_entrance() -> void:
	# Porch platform, steps down to the courtyard, pillars, lintel and roof.
	_tbox("PorchFloor", Vector3(5.6, 0.75, 2.8), Vector3(0.0, 0.98, 8.3), _stone_trim)
	_tbox("PorchStep1", Vector3(4.4, 0.8, 0.5), Vector3(0.0, 0.95, 9.95), _stone_trim)
	_tbox("PorchStep2", Vector3(4.4, 0.55, 0.5), Vector3(0.0, 0.83, 10.45), _stone_trim)
	for s: float in [-1.0, 1.0]:
		_tbox("PorchPillarBase", Vector3(0.8, 0.5, 0.8), Vector3(s * 2.05, 1.6, 8.9), _stone_trim)
		_tcyl("PorchPillar", 0.28, 0.32, 3.0, Vector3(s * 2.05, 3.35, 8.9), _stone_trim, 14, Vector3.ZERO)
		_tbox("PorchPillarCapital", Vector3(0.85, 0.45, 0.85), Vector3(s * 2.05, 5.05, 8.9), _stone_trim)
	_tbox("PorchLintel", Vector3(5.6, 0.55, 1.3), Vector3(0.0, 5.05, 8.35), _stone_trim)
	_tbox("PorchRoof", Vector3(6.0, 0.32, 3.0), Vector3(0.0, 5.48, 8.3), _slate)
	# Small entrance gable layered on the facade below the main pediment.
	_tgable("EntranceGable", 5.2, 1.15, 0.8, Vector3(0.0, 5.62, 6.9), _stone_trim, 0.0)
	# Hanging brass bell under the porch lintel.
	_tcyl("Bell", 0.05, 0.24, 0.42, Vector3(0.0, 4.55, 8.9), _gold, 14, Vector3.ZERO)

	# Doorway: painted blue/red surround and planked wooden doors hung on
	# hinge pivots at the jambs, swinging inward into the mandapa.
	for s: float in [-1.0, 1.0]:
		_tbox("DoorFrameBlue", Vector3(0.42, 3.9, 0.3), Vector3(s * 1.55, 3.2, 7.12), _blue)
		_tbox("DoorTrimRed", Vector3(0.18, 3.55, 0.34), Vector3(s * 1.28, 3.12, 7.14), _red)
	for s: float in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.name = "DoorPivotL" if s < 0.0 else "DoorPivotR"
		pivot.position = Vector3(s * 1.15, 0.0, 7.18)
		add_child(pivot)
		if s < 0.0:
			_door_pivot_l = pivot
		else:
			_door_pivot_r = pivot
		var leaf_cx: float = -s * 0.57
		_tbox("DoorLeaf", Vector3(1.12, 3.3, 0.14), Vector3(leaf_cx, 3.0, 0.0), _wood, Vector3.ZERO, pivot)
		_tsphere("DoorHandle", 0.09, Vector3(-s * 0.95, 2.9, 0.14), _gold, Vector3.ZERO, Vector3.ONE, pivot)
		for gx: float in [-0.42, -0.14, 0.14, 0.42]:
			_tbox("DoorGroove", Vector3(0.05, 3.3, 0.05), Vector3(leaf_cx + gx, 3.0, 0.09), _wood_dark, Vector3.ZERO, pivot)
		for gy: float in [2.05, 2.75, 3.45, 4.15]:
			for gx2: float in [-0.28, 0.28]:
				_tcyl("DoorStud", 0.09, 0.09, 0.06, Vector3(leaf_cx + gx2, gy, 0.10), _gold, 10, Vector3(90.0, 0.0, 0.0), pivot)
		var door_body := StaticBody3D.new()
		door_body.name = "DoorCollisionL" if s < 0.0 else "DoorCollisionR"
		door_body.collision_layer = 1
		door_body.collision_mask = 0
		pivot.add_child(door_body)
		var door_shape := CollisionShape3D.new()
		var door_box := BoxShape3D.new()
		door_box.size = Vector3(1.12, 3.3, 0.18)
		door_shape.shape = door_box
		door_shape.position = Vector3(leaf_cx, 3.0, 0.0)
		door_body.add_child(door_shape)
	_tbox("DoorFrameTop", Vector3(3.5, 0.45, 0.3), Vector3(0.0, 5.08, 7.12), _blue)
	_tbox("DoorTrimTopRed", Vector3(2.75, 0.2, 0.34), Vector3(0.0, 4.82, 7.14), _red)
	_tbox("DoorThreshold", Vector3(3.0, 0.18, 0.5), Vector3(0.0, 1.44, 7.25), _stone_trim)
	# Layered voussoir arches over the doorway (blue outer, red inner).
	for i in 9:
		var ang := PI * float(i) / 8.0
		var dir := Vector2(cos(ang), sin(ang))
		var rot_z := rad_to_deg(ang) - 90.0
		_tbox("DoorArchBlue", Vector3(0.46, 0.3, 0.32), Vector3(dir.x * 1.52, 4.62 + dir.y * 1.52, 7.16), _blue, Vector3(0.0, 0.0, rot_z))
		_tbox("DoorArchRed", Vector3(0.36, 0.22, 0.36), Vector3(dir.x * 1.28, 4.62 + dir.y * 1.28, 7.18), _red, Vector3(0.0, 0.0, rot_z))

	# Flanking niches with statues.
	for s: float in [-1.0, 1.0]:
		_build_niche(s)


func _build_niche(s: float) -> void:
	var cx := s * 3.4
	_tbox("NichePanel", Vector3(1.15, 2.3, 0.22), Vector3(cx, 2.9, 7.05), _dark_opening)
	for e: float in [-1.0, 1.0]:
		_tbox("NicheFrame", Vector3(0.22, 2.5, 0.28), Vector3(cx + e * 0.68, 2.95, 7.1), _blue)
	_tbox("NicheSill", Vector3(1.55, 0.25, 0.42), Vector3(cx, 1.68, 7.16), _stone_trim)
	for i in 5:
		var ang := PI * float(i) / 4.0
		var dir := Vector2(cos(ang), sin(ang))
		_tbox("NicheArch", Vector3(0.3, 0.2, 0.28), Vector3(cx + dir.x * 0.68, 4.02 + dir.y * 0.68, 7.12), _blue, Vector3(0.0, 0.0, rad_to_deg(ang) - 90.0))
	# Seated guardian statue figure.
	_tbox("StatueBase", Vector3(0.55, 0.3, 0.42), Vector3(cx, 1.95, 7.3), _stone_trim)
	_tcyl("StatueBody", 0.2, 0.32, 0.95, Vector3(cx, 2.58, 7.3), _stone_trim, 12, Vector3.ZERO)
	_tsphere("StatueHead", 0.19, Vector3(cx, 3.28, 7.3), _stone_trim)
	_tcyl("StatueCrown", 0.02, 0.17, 0.34, Vector3(cx, 3.55, 7.3), _gold, 10, Vector3.ZERO)


# --- Floral entrance decoration ---------------------------------------------------------

func _build_floral_decoration() -> void:
	_flowers_orange.clear()
	_flowers_yellow.clear()
	_flowers_red.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210
	var group := Node3D.new()
	group.name = "FloralDecoration"
	add_child(group)

	# Dense vertical marigold strands hanging over the pediment face, from the
	# sloping top edge down to the frieze - the backdrop for the sign text.
	var sx := -3.3
	while sx <= 3.31:
		var top_y: float = 9.52 - absf(sx) * (3.25 / 7.7)
		var y: float = 6.5
		while y < top_y:
			_flower(group, Vector3(sx + rng.randf_range(-0.025, 0.025), y, 7.17 + rng.randf_range(0.0, 0.05)), rng)
			y += 0.155
		sx += 0.33

	# Elliptical garland arch framing the sign (flattened to fit the pediment).
	var arch_center := Vector3(0.0, 7.95, 7.24)
	var arch_steps := 44
	for i in arch_steps + 1:
		var ang: float = PI * float(i) / float(arch_steps)
		var dir := Vector2(cos(ang), sin(ang))
		_flower(group, arch_center + Vector3(dir.x * 2.9, dir.y * 1.55, 0.08), rng, 1.35)
		_flower(group, arch_center + Vector3(dir.x * 2.62, dir.y * 1.32, 0.11), rng, 1.18)
		if i % 5 == 2:
			_flower(group, arch_center + Vector3(dir.x * 2.76, dir.y * 1.44, 0.14), rng, 1.45)

	# Short fringe hanging from the porch roof front edge.
	var fx := -2.85
	while fx <= 2.86:
		var fy := 4.62
		while fy < 5.28:
			_flower(group, Vector3(fx + rng.randf_range(-0.02, 0.02), fy, 9.86), rng)
			fy += 0.16
		fx += 0.29

	# Sagging swag garlands strung between the porch pillars.
	for s: float in [-1.0, 1.0]:
		var a := Vector3(s * 2.45, 5.12, 9.28)
		var b := Vector3(0.0, 4.55, 9.38)
		for i in 13:
			var t: float = float(i) / 12.0
			_flower(group, a.lerp(b, t), rng)

	# Vertical strands flanking the doorway on the facade.
	for s2: float in [-1.0, 1.0]:
		var vy := 1.8
		while vy < 5.25:
			_flower(group, Vector3(s2 * 2.62 + rng.randf_range(-0.02, 0.02), vy, 7.18), rng)
			vy += 0.155

	_make_flower_multimesh(group, "MarigoldOrange", _flowers_orange, _flower_orange)
	_make_flower_multimesh(group, "MarigoldYellow", _flowers_yellow, _flower_yellow)
	_make_flower_multimesh(group, "MarigoldRed", _flowers_red, _flower_red)

	# The sign itself: exact Devanagari text, centred in the garland arch and
	# seated just proud of the flower backdrop so it reads over the garlands.
	var label := Label3D.new()
	label.name = "TempleArchText"
	label.text = TempleArchText
	label.font = TempleTextFont
	label.font_size = 128
	label.pixel_size = 0.0058
	label.modulate = Color(1.0, 0.94, 0.80)
	label.outline_modulate = Color(0.32, 0.07, 0.02)
	label.outline_size = 12
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.shaded = true
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	label.position = Vector3(0.0, 8.02, 7.36)
	group.add_child(label)


func _flower(_group: Node3D, pos: Vector3, rng: RandomNumberGenerator, scale_boost := 1.0) -> void:
	var s: float = rng.randf_range(0.78, 1.28) * scale_boost
	var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.75, 0.95), s))
	var transform := Transform3D(basis, pos)
	var roll: float = rng.randf()
	if roll < 0.60:
		_flowers_orange.append(transform)
	elif roll < 0.88:
		_flowers_yellow.append(transform)
	else:
		_flowers_red.append(transform)


func _make_flower_multimesh(parent: Node3D, mesh_name: String, transforms: Array[Transform3D], mat: Material) -> void:
	if transforms.is_empty():
		return
	var sphere := SphereMesh.new()
	sphere.radius = 0.09
	sphere.height = 0.18
	sphere.radial_segments = 10
	sphere.rings = 5
	sphere.material = mat
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = sphere
	multimesh.instance_count = transforms.size()
	for i in transforms.size():
		multimesh.set_instance_transform(i, transforms[i])
	var node := MultiMeshInstance3D.new()
	node.name = mesh_name
	node.multimesh = multimesh
	parent.add_child(node)


# --- Nandi statue -----------------------------------------------------------------------

func _build_nandi() -> void:
	# Stone pedestal: moulded base, shaft and cap slab on the courtyard paving.
	_tbox("NandiPedestalBase", Vector3(2.05, 0.28, 3.35), Vector3(0.0, 1.12, 13.2), _stone_dark)
	_tbox("NandiPedestal", Vector3(1.75, 0.5, 3.0), Vector3(0.0, 1.5, 13.2), _stone)
	_tbox("NandiPedestalTop", Vector3(2.0, 0.18, 3.3), Vector3(0.0, 1.84, 13.2), _stone_trim)

	# The bull: built facing -Z (toward the temple entrance), origin at the
	# pedestal top, scaled a touch under its authored size. Seated resting
	# pose: haunches down, forelegs folded under the chest, head raised.
	var nandi := Node3D.new()
	nandi.name = "NandiStatue"
	nandi.position = Vector3(0.0, 1.93, 13.2)
	nandi.scale = Vector3.ONE * 0.88
	add_child(nandi)

	var stone := _nandi_stone
	# Body mass: haunches, chest and the zebu hump.
	_tsphere("NandiBody", 0.85, Vector3(0.0, 0.88, 0.30), stone, Vector3.ZERO, Vector3(0.95, 1.02, 1.38), nandi)
	_tsphere("NandiChest", 0.62, Vector3(0.0, 1.02, -0.55), stone, Vector3.ZERO, Vector3(1.0, 1.05, 1.05), nandi)
	_tsphere("NandiHump", 0.40, Vector3(0.0, 1.66, -0.52), stone, Vector3.ZERO, Vector3(0.95, 0.9, 1.1), nandi)
	# Neck and dewlap.
	_tsegment("NandiNeck", Vector3(0.0, 1.02, -0.82), Vector3(0.0, 1.62, -1.10), 0.50, 0.34, stone, nandi)
	_tsphere("NandiDewlap", 0.34, Vector3(0.0, 0.92, -1.02), stone, Vector3.ZERO, Vector3(0.55, 1.0, 0.75), nandi)
	# Head: skull, muzzle, nose bridge.
	_tsphere("NandiHead", 0.42, Vector3(0.0, 1.74, -1.38), stone, Vector3.ZERO, Vector3(0.64, 0.70, 1.28), nandi)
	_tsphere("NandiMuzzle", 0.30, Vector3(0.0, 1.60, -1.82), stone, Vector3.ZERO, Vector3(0.78, 0.62, 0.95), nandi)
	_tbox("NandiNoseBridge", Vector3(0.34, 0.28, 0.55), Vector3(0.0, 1.78, -1.66), stone, Vector3(-18.0, 0.0, 0.0), nandi)
	for s: float in [-1.0, 1.0]:
		_tsphere("NandiNostril", 0.055, Vector3(s * 0.13, 1.56, -2.07), _dark_opening, Vector3.ZERO, Vector3.ONE, nandi)
	_tbox("NandiMouth", Vector3(0.32, 0.045, 0.06), Vector3(0.0, 1.47, -2.0), _dark_opening, Vector3(-10.0, 0.0, 0.0), nandi)
	# Eyes (painted red as at Kedarnath) with brow ridges, forehead tilak.
	for s: float in [-1.0, 1.0]:
		_tsphere("NandiEye", 0.062, Vector3(s * 0.245, 1.84, -1.70), _red, Vector3.ZERO, Vector3.ONE, nandi)
		_tsphere("NandiBrow", 0.10, Vector3(s * 0.25, 1.95, -1.67), stone, Vector3.ZERO, Vector3(1.25, 0.5, 0.85), nandi)
	_tbox("NandiTilak", Vector3(0.11, 0.34, 0.05), Vector3(0.0, 1.97, -1.64), _bench_orange, Vector3(-28.0, 0.0, 0.0), nandi)
	_tsphere("NandiTopFlower", 0.09, Vector3(0.0, 2.07, -1.40), _bench_orange, Vector3.ZERO, Vector3.ONE, nandi)
	# Curved horns built from tapering segments, and drooping ears.
	for s: float in [-1.0, 1.0]:
		var p0 := Vector3(s * 0.28, 1.93, -1.30)
		var p1 := Vector3(s * 0.52, 2.02, -1.34)
		var p2 := Vector3(s * 0.68, 2.0, -1.52)
		var p3 := Vector3(s * 0.70, 1.88, -1.72)
		_tsphere("NandiHornBase", 0.135, p0, stone, Vector3.ZERO, Vector3.ONE, nandi)
		_tsegment("NandiHorn1", p0, p1, 0.11, 0.09, stone, nandi)
		_tsegment("NandiHorn2", p1, p2, 0.09, 0.064, stone, nandi)
		_tsegment("NandiHorn3", p2, p3, 0.064, 0.032, stone, nandi)
		_tsphere("NandiEar", 0.22, Vector3(s * 0.52, 1.70, -1.22), stone, Vector3(0.0, 0.0, s * -42.0), Vector3(1.4, 0.5, 0.85), nandi)
		_tsphere("NandiEarInner", 0.125, Vector3(s * 0.56, 1.68, -1.24), _stone_dark, Vector3(0.0, 0.0, s * -42.0), Vector3(1.25, 0.4, 0.7), nandi)
	# Double necklace cords with brass bells hanging at the front of the neck.
	_ttorus("NandiNecklace", 0.40, 0.52, Vector3(0.0, 1.34, -0.98), _stone_dark, Vector3(68.0, 0.0, 0.0), nandi)
	_ttorus("NandiNecklace2", 0.50, 0.585, Vector3(0.0, 1.20, -0.88), _stone_dark, Vector3(72.0, 0.0, 14.0), nandi)
	for bx: float in [-0.40, -0.20, 0.0, 0.20, 0.40]:
		var bell_y: float = 1.08 - (0.40 - absf(bx)) * 0.22
		_tsphere("NandiBell", 0.075, Vector3(bx, bell_y, -1.27), _gold, Vector3.ZERO, Vector3(1.0, 1.15, 1.0), nandi)
		_tcyl("NandiBellCap", 0.032, 0.055, 0.08, Vector3(bx, bell_y + 0.09, -1.27), _gold, 10, Vector3.ZERO, nandi)
	# Folded forelegs: upper leg down to the knee, forearm folded back along
	# the pedestal with the hoof tucked under the chest.
	for s: float in [-1.0, 1.0]:
		var shoulder := Vector3(s * 0.36, 0.88, -0.95)
		var knee := Vector3(s * 0.44, 0.30, -1.22)
		var fetlock := Vector3(s * 0.40, 0.16, -0.78)
		_tsegment("NandiForelegUpper", shoulder, knee, 0.19, 0.16, stone, nandi)
		_tsphere("NandiKnee", 0.175, knee, stone, Vector3.ZERO, Vector3.ONE, nandi)
		_tsegment("NandiForelegFolded", knee, fetlock, 0.145, 0.125, stone, nandi)
		_tbox("NandiForeHoof", Vector3(0.25, 0.16, 0.32), Vector3(s * 0.40, 0.14, -0.66), _stone_dark, Vector3.ZERO, nandi)
	# Rounded hind thighs at the rear sides with folded shins and hooves.
	for s: float in [-1.0, 1.0]:
		_tsphere("NandiThigh", 0.50, Vector3(s * 0.72, 0.62, 0.85), stone, Vector3.ZERO, Vector3(0.55, 0.85, 1.15), nandi)
		_tsegment("NandiHindShin", Vector3(s * 0.82, 0.35, 0.55), Vector3(s * 0.84, 0.16, 0.05), 0.14, 0.115, stone, nandi)
		_tbox("NandiHindHoof", Vector3(0.23, 0.15, 0.3), Vector3(s * 0.84, 0.13, -0.08), _stone_dark, Vector3.ZERO, nandi)
	# Tail curving down the rear flank with a dark tuft.
	_tsegment("NandiTail1", Vector3(0.18, 1.35, 1.42), Vector3(0.42, 0.95, 1.58), 0.07, 0.055, stone, nandi)
	_tsegment("NandiTail2", Vector3(0.42, 0.95, 1.58), Vector3(0.52, 0.52, 1.62), 0.055, 0.045, stone, nandi)
	_tcyl("NandiTailTuft", 0.02, 0.11, 0.36, Vector3(0.55, 0.3, 1.64), _stone_dark, 10, Vector3(0.0, 0.0, -10.0), nandi)
	# Beaded garland carved diagonally across each flank, and the orange
	# painted sacred marking on the haunch.
	for s: float in [-1.0, 1.0]:
		var ga := Vector3(s * 0.50, 1.50, -0.75)
		var gb := Vector3(s * 0.82, 0.52, 0.48)
		for i in 10:
			var t: float = float(i) / 9.0
			var bead_pos: Vector3 = ga.lerp(gb, t) + Vector3(s * sin(t * PI) * 0.14, -sin(t * PI) * 0.06, 0.0)
			_tsphere("NandiFlankBead", 0.058, bead_pos, _stone_trim, Vector3.ZERO, Vector3.ONE, nandi)
		_ttorus("NandiFlankMarking", 0.17, 0.31, Vector3(s * 0.83, 0.98, 0.58), _bench_orange, Vector3(0.0, 90.0, 0.0), nandi)
		_tsphere("NandiFlankMarkingDot", 0.07, Vector3(s * 0.86, 0.98, 0.58), _bench_orange, Vector3.ZERO, Vector3(0.5, 1.0, 1.0), nandi)


# --- Darshan interactions: footwear, doors, Garbhagriha entry ---------------------------

func _process(delta: float) -> void:
	_update_flames(delta)
	if _door_amount != _door_target:
		_door_amount = move_toward(_door_amount, _door_target, delta / 1.7)
		_apply_door_angle()
	if _pending_footwear >= 0:
		_pending_footwear_timer -= delta
		if _pending_footwear_timer <= 0.0:
			_apply_pending_footwear()
	if _tween_active:
		_update_darshan_tween(delta)
	else:
		_handle_temple_keys()
	_update_prompts()
	_update_door_for_pilgrims()
	_update_door_autoclose()


func _get_player() -> Player:
	if _player_ref != null and is_instance_valid(_player_ref):
		return _player_ref
	_player_ref = get_tree().get_first_node_in_group("player") as Player
	return _player_ref


func _build_interactions() -> void:
	_build_placed_footwear()
	var spot := _footwear_spot_local()
	_make_zone("FootwearZone", spot + Vector3(0.0, 1.1, 0.0), 1.8, "footwear")
	_make_zone("DoorZone", Vector3(0.0, 1.9, 8.8), 2.5, "door")
	_make_zone("MandapaZone", Vector3(0.0, 2.2, 2.8), 5.2, "mandapa")
	_make_zone("GarbhagrihaZone", Vector3(0.0, 2.0, -2.1), 2.6, "garbhagriha")


func _make_zone(zone_name: String, pos: Vector3, radius: float, zone_id: String) -> void:
	var area := Area3D.new()
	area.name = zone_name
	area.position = pos
	area.collision_layer = 0
	area.collision_mask = 2
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	shape.shape = sphere
	area.add_child(shape)
	add_child(area)
	area.body_entered.connect(_on_zone_entered.bind(zone_id))
	area.body_exited.connect(_on_zone_exited.bind(zone_id))


func _on_zone_entered(body: Node3D, zone_id: String) -> void:
	if body == null or not body.is_in_group("player"):
		return
	match zone_id:
		"footwear":
			_in_footwear_zone = true
		"door":
			_in_door_zone = true
		"mandapa":
			_in_mandapa_zone = true
		"garbhagriha":
			_in_garbhagriha_zone = true


func _on_zone_exited(body: Node3D, zone_id: String) -> void:
	if body == null or not body.is_in_group("player"):
		return
	match zone_id:
		"footwear":
			_in_footwear_zone = false
		"door":
			_in_door_zone = false
		"mandapa":
			_in_mandapa_zone = false
		"garbhagriha":
			_in_garbhagriha_zone = false


## Designated footwear spot from the reference screenshot: on the ground
## beside the bottom gate step, outside the railing/corridor (temple-local
## (-2.6, terrain, 19.8)) - shared with the pilgrim NPCs.
func _footwear_spot_local() -> Vector3:
	var hf: HeightfieldScript = HeightfieldScript.new()
	var world: Vector3 = global_transform * Vector3(-2.6, 0.0, 19.8)
	var ground_y: float = hf.get_height(world.x, world.z)
	return Vector3(-2.6, ground_y - position.y, 19.8)


func _build_placed_footwear() -> void:
	_placed_shoes = Node3D.new()
	_placed_shoes.name = "PlacedFootwear"
	_placed_shoes.position = _footwear_spot_local()
	_placed_shoes.rotation_degrees.y = -30.0
	_placed_shoes.visible = false
	add_child(_placed_shoes)
	var shoe_mat := _plain(Color(0.16, 0.09, 0.05), 0.8, 0.0)
	for s: float in [-1.0, 1.0]:
		_tbox("PlacedShoeSole", Vector3(0.14, 0.05, 0.3), Vector3(s * 0.17, 0.025, 0.0), shoe_mat, Vector3.ZERO, _placed_shoes)
		_tbox("PlacedShoeUpper", Vector3(0.13, 0.1, 0.19), Vector3(s * 0.17, 0.09, 0.03), shoe_mat, Vector3.ZERO, _placed_shoes)
		_tsphere("PlacedShoeToe", 0.075, Vector3(s * 0.17, 0.06, -0.13), shoe_mat, Vector3.ZERO, Vector3(0.9, 0.55, 1.0), _placed_shoes)


func _handle_temple_keys() -> void:
	var player := _get_player()
	if player == null:
		return
	if Input.is_action_just_pressed("interact"):
		if _in_footwear_zone:
			if player.barefoot:
				_wear_footwear()
			else:
				_remove_footwear()
		elif _in_door_zone:
			if not player.barefoot:
				player.notify("पहले जूते-चप्पल उतारें / Remove footwear first")
			elif _door_target < 1.0:
				_door_target = 1.0
	if Input.is_action_just_pressed("enter_garbhagriha"):
		if _in_garbhagriha_zone:
			_start_darshan_tween(true)
		elif (_in_door_zone or _in_mandapa_zone) and _door_target > 0.5:
			_start_darshan_tween(false)
		elif not player.barefoot and (_in_door_zone or _in_mandapa_zone):
			player.notify("पहले जूते-चप्पल उतारें / Remove footwear first")


func _update_prompts() -> void:
	var player := _get_player()
	if player == null:
		return
	var text := ""
	if not _tween_active:
		if _in_footwear_zone:
			text = "Wear Footwear / जूते-चप्पल पहनें" if player.barefoot else "Remove Footwear / जूते-चप्पल उतारें"
		elif _in_garbhagriha_zone:
			text = "[Z] Exit Garbhagriha / गर्भगृह से बाहर निकलें"
		elif _in_door_zone:
			if _door_target > 0.5:
				text = "[Z] Enter Garbhagriha / गर्भगृह में प्रवेश करें"
			elif player.barefoot:
				text = "Enter Temple / मंदिर में प्रवेश करें"
			else:
				text = "Remove Footwear / जूते-चप्पल उतारें"
		elif _in_mandapa_zone and _door_target > 0.5 and player.barefoot:
			text = "[Z] Enter Garbhagriha / गर्भगृह में प्रवेश करें"
	if text != _last_prompt:
		_last_prompt = text
		player.show_interaction_prompt(text)


func _remove_footwear() -> void:
	var player := _get_player()
	if player == null or player.barefoot or _pending_footwear >= 0:
		return
	player.visual.play_footwear_animation()
	_pending_footwear = 1
	_pending_footwear_timer = 0.6


func _wear_footwear() -> void:
	var player := _get_player()
	if player == null or not player.barefoot or _pending_footwear >= 0:
		return
	player.visual.play_footwear_animation()
	_pending_footwear = 0
	_pending_footwear_timer = 0.6


func _apply_pending_footwear() -> void:
	var player := _get_player()
	if player != null:
		if _pending_footwear == 1:
			player.set_barefoot(true)
			if _placed_shoes != null:
				_placed_shoes.visible = true
		else:
			player.set_barefoot(false)
			if _placed_shoes != null:
				_placed_shoes.visible = false
	_pending_footwear = -1


func _apply_door_angle() -> void:
	var eased: float = _door_amount * _door_amount * (3.0 - 2.0 * _door_amount)
	var ang: float = eased * deg_to_rad(105.0)
	if _door_pivot_l != null:
		_door_pivot_l.rotation.y = ang
	if _door_pivot_r != null:
		_door_pivot_r.rotation.y = -ang


func _update_door_autoclose() -> void:
	if _door_target < 1.0 or _tween_active:
		return
	var player := _get_player()
	if player == null:
		return
	var inv: Transform3D = global_transform.affine_inverse()
	# Never close on anyone inside: pilgrims on the temple route count too.
	for node in get_tree().get_nodes_in_group("pilgrim"):
		var npc := node as Node3D
		if npc == null:
			continue
		var lp: Vector3 = inv * npc.global_position
		if lp.z < 8.0 and lp.z > -7.0 and absf(lp.x) < 8.0:
			return
	var local: Vector3 = inv * player.global_position
	if local.z > 12.0 and absf(local.x) < 9.5:
		_door_target = 0.0


func _update_door_for_pilgrims() -> void:
	# Barefoot pilgrims on the temple route open the doors as they approach
	# the porch, so their waypoint path through the doorway is never blocked.
	if _door_target > 0.5:
		return
	var inv: Transform3D = global_transform.affine_inverse()
	for node in get_tree().get_nodes_in_group("pilgrim"):
		var npc := node as Node3D
		if npc == null or not bool(npc.get("barefoot")):
			continue
		var lp: Vector3 = inv * npc.global_position
		if lp.distance_to(Vector3(0.0, 1.8, 8.8)) < 5.0:
			_door_target = 1.0
			return


func _start_darshan_tween(exit_tween: bool) -> void:
	var player := _get_player()
	if player == null or _tween_active or DialogueManager.is_open:
		return
	if not exit_tween:
		if not player.barefoot:
			player.notify("पहले जूते-चप्पल उतारें / Remove footwear first")
			return
		if _door_target < 1.0:
			return
	ChantManager.stop_player_chant()
	_tween_path.clear()
	_tween_lengths.clear()
	_tween_path.append(player.global_position)
	var local_points: Array[Vector3] = []
	if exit_tween:
		local_points = [Vector3(0.0, 1.05, 0.5), Vector3(0.0, 1.2, 6.9), Vector3(0.0, 1.35, 10.6)]
	else:
		local_points = [Vector3(0.0, 1.35, 9.6), Vector3(0.0, 1.2, 6.9), Vector3(0.0, 1.05, 3.0), Vector3(0.0, 1.05, -0.5), Vector3(0.0, 1.05, -2.15)]
	for lp: Vector3 in local_points:
		_tween_path.append(global_transform * lp)
	_tween_total = 0.0
	for i in range(_tween_path.size() - 1):
		var seg: float = _tween_path[i].distance_to(_tween_path[i + 1])
		_tween_lengths.append(seg)
		_tween_total += seg
	_tween_distance = 0.0
	_tween_exit = exit_tween
	_tween_active = true
	player.set_physics_process(false)
	player.velocity = Vector3.ZERO


func _update_darshan_tween(delta: float) -> void:
	var player := _get_player()
	if player == null:
		_tween_active = false
		return
	_tween_distance += 3.0 * delta
	var dist: float = minf(_tween_distance, _tween_total)
	var pos := _tween_path[_tween_path.size() - 1]
	var travelled := 0.0
	for i in range(_tween_path.size() - 1):
		var seg: float = _tween_lengths[i]
		if travelled + seg >= dist:
			var t: float = (dist - travelled) / maxf(seg, 0.001)
			pos = _tween_path[i].lerp(_tween_path[i + 1], t)
			var dirv: Vector3 = _tween_path[i + 1] - _tween_path[i]
			dirv.y = 0.0
			if dirv.length() > 0.01:
				var target_yaw: float = atan2(-dirv.x, -dirv.z)
				player.visual.rotation.y = lerp_angle(player.visual.rotation.y, target_yaw, clampf(delta * 6.0, 0.0, 1.0))
			break
		travelled += seg
	player.global_position = pos
	player.visual.update_animation(delta, 2.4, true, false, false, false)
	if _tween_distance >= _tween_total:
		_tween_active = false
		player.set_physics_process(true)
		player.velocity = Vector3.ZERO
		if not _tween_exit:
			var deity_dir: Vector3 = (global_transform * Vector3(0.0, 2.0, -3.9)) - player.global_position
			deity_dir.y = 0.0
			if deity_dir.length() > 0.01:
				player.visual.rotation.y = atan2(-deity_dir.x, -deity_dir.z)


func _update_flames(delta: float) -> void:
	_flicker_time += delta
	for i in _flames.size():
		var flame := _flames[i]
		if flame != null and is_instance_valid(flame):
			var s: float = 1.0 + sin(_flicker_time * 11.0 + float(i) * 1.7) * 0.16 + sin(_flicker_time * 23.0 + float(i)) * 0.07
			flame.scale = Vector3(0.55, 1.25 * s, 0.55)
	if _sanctum_light != null:
		_sanctum_light.light_energy = 1.35 + sin(_flicker_time * 9.0) * 0.07
	if _mandapa_light != null:
		_mandapa_light.light_energy = 0.75 + sin(_flicker_time * 7.0 + 1.3) * 0.04


# --- Collision --------------------------------------------------------------------------

func _build_collisions() -> void:
	var body := StaticBody3D.new()
	body.name = "TempleCollision"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	_tcoll_box(body, Vector3(20.0, 4.0, 29.0), Vector3(0.0, -1.2, 2.5))
	# Hollow hall walls (doorway stays open between the front segments;
	# the hinged door leaves carry their own collision).
	_tcoll_box(body, Vector3(6.25, 5.5, 0.6), Vector3(-4.375, 3.55, 6.7))
	_tcoll_box(body, Vector3(6.25, 5.5, 0.6), Vector3(4.375, 3.55, 6.7))
	_tcoll_box(body, Vector3(2.5, 1.55, 0.6), Vector3(0.0, 5.525, 6.7))
	for sw: float in [-1.0, 1.0]:
		_tcoll_box(body, Vector3(0.6, 5.5, 12.4), Vector3(sw * 7.2, 3.55, 0.2))
		_tcoll_box(body, Vector3(0.5, 4.95, 3.8), Vector3(sw * 3.4, 3.52, -3.5))
		_tcoll_box(body, Vector3(6.05, 4.95, 0.5), Vector3(sw * 3.875, 3.52, -1.6))
	_tcoll_box(body, Vector3(15.0, 5.5, 0.6), Vector3(0.0, 3.55, -5.7))
	_tcoll_box(body, Vector3(1.7, 1.5, 0.5), Vector3(0.0, 5.25, -1.6))
	# Mandapa pillars and the sanctum railing.
	for px: float in [-4.6, 4.6]:
		for pz2: float in [3.8, -0.6]:
			_tcoll_cyl(body, 0.42, 4.4, Vector3(px, 3.25, pz2))
	_tcoll_box(body, Vector3(6.3, 1.0, 0.18), Vector3(0.0, 1.55, -2.7))
	# Deity pedestal and form.
	_tcoll_box(body, Vector3(2.45, 0.75, 1.65), Vector3(0.0, 1.35, -3.9))
	_tcoll_box(body, Vector3(1.5, 2.1, 1.15), Vector3(0.0, 2.75, -3.9))
	_tcoll_box(body, Vector3(5.6, 0.75, 2.8), Vector3(0.0, 0.98, 8.3))
	_tcoll_box(body, Vector3(4.4, 0.8, 0.5), Vector3(0.0, 0.95, 9.95))
	_tcoll_box(body, Vector3(4.4, 0.55, 0.5), Vector3(0.0, 0.83, 10.45))
	for s: float in [-1.0, 1.0]:
		_tcoll_cyl(body, 0.4, 3.4, Vector3(s * 2.05, 3.3, 8.9))
	# Shikhara tiers approximated as stacked boxes.
	_tcoll_box(body, Vector3(8.4, 2.6, 8.4), Vector3(0.0, 6.8, -1.8))
	_tcoll_box(body, Vector3(7.0, 2.6, 7.0), Vector3(0.0, 9.75, -1.8))
	_tcoll_box(body, Vector3(5.7, 2.4, 5.7), Vector3(0.0, 12.55, -1.8))
	_tcoll_box(body, Vector3(4.5, 2.0, 4.5), Vector3(0.0, 15.05, -1.8))
	_tcoll_box(body, Vector3(3.6, 1.7, 3.6), Vector3(0.0, 17.25, -1.8))
	# Entrance steps and gate.
	var step_tops: Array[float] = [0.72, 0.45, 0.18, -0.10]
	for i in step_tops.size():
		var top_y: float = step_tops[i]
		var height: float = top_y + 3.2
		_tcoll_box(body, Vector3(3.8, height, 0.55), Vector3(0.0, top_y - height * 0.5, 17.35 + float(i) * 0.55))
	# Railing runs (gate stays open).
	_tcoll_box(body, Vector3(7.7, 1.25, 0.25), Vector3(-5.75, 1.55, 16.2))
	_tcoll_box(body, Vector3(7.7, 1.25, 0.25), Vector3(5.75, 1.55, 16.2))
	for s: float in [-1.0, 1.0]:
		_tcoll_box(body, Vector3(0.25, 1.25, 8.2), Vector3(s * 9.7, 1.55, 12.1))
	# Nandi pedestal and the seated bull's mass (head extends toward temple).
	_tcoll_box(body, Vector3(2.05, 0.95, 3.35), Vector3(0.0, 1.45, 13.2))
	_tcoll_box(body, Vector3(1.7, 2.0, 3.7), Vector3(0.0, 2.85, 13.15))


func _tcoll_box(parent: Node3D, size: Vector3, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position = pos
	parent.add_child(cs)


func _tcoll_cyl(parent: Node3D, radius: float, height: float, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	cs.shape = shape
	cs.position = pos
	parent.add_child(cs)


# --- Mesh helpers -------------------------------------------------------------------------

func _host(parent_node: Node3D) -> Node3D:
	return self if parent_node == null else parent_node


func _tbox(box_name: String, size: Vector3, pos: Vector3, mat: Material, rot_deg := Vector3.ZERO, parent_node: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = box_name
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	_host(parent_node).add_child(mi)
	return mi


func _tcyl(cyl_name: String, r_top: float, r_bot: float, height: float, pos: Vector3, mat: Material, segments: int, rot_deg: Vector3, parent_node: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = cyl_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = r_top
	mesh.bottom_radius = r_bot
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = 1
	mesh.material = mat
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	_host(parent_node).add_child(mi)
	return mi


func _tsphere(sphere_name: String, radius: float, pos: Vector3, mat: Material, rot_deg := Vector3.ZERO, scale_vec := Vector3.ONE, parent_node: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = sphere_name
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 20
	mesh.rings = 12
	mesh.material = mat
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scale_vec
	_host(parent_node).add_child(mi)
	return mi


func _tsegment(seg_name: String, a: Vector3, b: Vector3, r_a: float, r_b: float, mat: Material, parent_node: Node3D) -> MeshInstance3D:
	# Tapered cylinder stretched between two points (limbs, horns, tail).
	var dir := b - a
	var length: float = dir.length()
	var mi := MeshInstance3D.new()
	mi.name = seg_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = r_b
	mesh.bottom_radius = r_a
	mesh.height = length
	mesh.radial_segments = 12
	mesh.rings = 1
	mesh.material = mat
	mi.mesh = mesh
	mi.transform = Transform3D(Basis(Quaternion(Vector3.UP, dir.normalized())), (a + b) * 0.5)
	parent_node.add_child(mi)
	return mi


func _ttorus(torus_name: String, inner_r: float, outer_r: float, pos: Vector3, mat: Material, rot_deg: Vector3, parent_node: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = torus_name
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner_r
	mesh.outer_radius = outer_r
	mesh.rings = 28
	mesh.ring_segments = 10
	mesh.material = mat
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	_host(parent_node).add_child(mi)
	return mi


func _tfrustum(frustum_name: String, w_bot: float, w_top: float, height: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	# CylinderMesh with 4 radial segments is a square frustum; its vertices sit
	# on the diagonals, so yaw 45 degrees aligns its faces with the axes.
	var mi := MeshInstance3D.new()
	mi.name = frustum_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = w_top / 1.41421
	mesh.bottom_radius = w_bot / 1.41421
	mesh.height = height
	mesh.radial_segments = 4
	mesh.rings = 1
	mesh.material = mat
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees.y = 45.0
	add_child(mi)
	return mi


func _ttri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, outward: Vector3) -> void:
	# Godot front faces are clockwise viewed from outside: if the right-handed
	# cross product points along the outward normal, swap to face outward.
	var p1 := b
	var p2 := c
	if (p1 - a).cross(p2 - a).dot(outward) > 0.0:
		var tmp := p1
		p1 = p2
		p2 = tmp
	var normal := outward.normalized()
	st.set_normal(normal)
	st.add_vertex(a)
	st.set_normal(normal)
	st.add_vertex(p1)
	st.set_normal(normal)
	st.add_vertex(p2)


func _tquad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, outward: Vector3) -> void:
	_ttri(st, a, b, c, outward)
	_ttri(st, a, c, d, outward)


func _tgable(gable_name: String, width: float, height: float, depth: float, pos: Vector3, mat: Material, yaw_deg: float) -> MeshInstance3D:
	var hw := width * 0.5
	var a := Vector3(-hw, 0.0, 0.0)
	var b := Vector3(hw, 0.0, 0.0)
	var c := Vector3(0.0, height, 0.0)
	var d := Vector3(-hw, 0.0, depth)
	var e := Vector3(hw, 0.0, depth)
	var f := Vector3(0.0, height, depth)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_ttri(st, d, f, e, Vector3(0.0, 0.0, 1.0))
	_ttri(st, a, b, c, Vector3(0.0, 0.0, -1.0))
	_tquad(st, d, f, c, a, Vector3(-height, hw, 0.0))
	_tquad(st, e, b, c, f, Vector3(height, hw, 0.0))
	_tquad(st, a, d, e, b, Vector3(0.0, -1.0, 0.0))
	var mi := MeshInstance3D.new()
	mi.name = gable_name
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees.y = yaw_deg
	add_child(mi)
	return mi
