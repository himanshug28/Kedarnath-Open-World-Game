extends Node3D
## Trail-side details: pebbles on the verge, signboards, prayer flags,
## a rest area and a wooden bridge over the river.
##
## The trail surface itself is the continuous stone road built by
## scripts/environment/trail_road.gd - no separate step boxes or raised blocks.

const HeightfieldScript = preload("res://scripts/environment/terrain_heightfield.gd")
const SignpostScene = preload("res://scenes/environment/props/signpost.tscn")
const Factory = preload("res://scripts/environment/vegetation_factory.gd")

var _hf: HeightfieldScript
var _stone_mat: StandardMaterial3D
var _wood_mat: StandardMaterial3D
var _rock_mat: ShaderMaterial
var _pebble_mesh: ArrayMesh


func _ready() -> void:
	_hf = HeightfieldScript.new()
	_stone_mat = _material(Color(0.42, 0.4, 0.37), 0.95)
	_wood_mat = _material(Color(0.33, 0.22, 0.12), 0.9)
	_rock_mat = Factory.rock_material()
	_pebble_mesh = Factory.make_rock_mesh()

	_place_trail_pebbles()
	_place_signposts()
	_place_prayer_flags()
	_build_rest_area()
	_build_bridge()


# --- Trail surface ---------------------------------------------------------------

func _place_trail_pebbles() -> void:
	var transforms: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var t := 0.0
	while t <= 1.0:
		var p: Vector3 = _hf.get_trail_point(t)
		for i in 6:
			var angle := rng.randf() * TAU
			# Keep pebbles on the verge, clear of the paved road surface.
			var dist := rng.randf_range(3.7, 5.2)
			var x := p.x + cos(angle) * dist
			var z := p.z + sin(angle) * dist
			var h: float = _hf.get_height(x, z)
			var s := rng.randf_range(0.05, 0.16)
			var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * 0.6, s))
			transforms.append(Transform3D(basis, Vector3(x, h, z)))
		t += 0.01

	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = _pebble_mesh
	multimesh.instance_count = transforms.size()
	for i in transforms.size():
		multimesh.set_instance_transform(i, transforms[i])
	var node := MultiMeshInstance3D.new()
	node.name = "TrailPebbles"
	node.multimesh = multimesh
	node.material_override = _rock_mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


# --- Signboards ------------------------------------------------------------------

func _place_signposts() -> void:
	var messages := [
		"Gaurikund 0 km  |  Kedarnath 14 km\nKeep to the stone trail.",
		"Jungle Chatti rest stop 2 km\nWatch your footing on wet rocks.",
		"Bheembali viewpoint\nPray, rest, continue.",
		"Linchauli - last water before the climb.",
	]
	var index := 0
	for t in [0.15, 0.35, 0.55, 0.75]:
		var p: Vector3 = _hf.get_trail_point(t)
		var ahead: Vector3 = _hf.get_trail_point(minf(t + 0.01, 1.0))
		var dir := (ahead - p).normalized()
		var side := Vector3(-dir.z, 0, dir.x)
		var sign := SignpostScene.instantiate() as Node3D
		var x := p.x + side.x * 2.6
		var z := p.z + side.z * 2.6
		sign.position = Vector3(x, _hf.get_height(x, z), z)
		sign.rotation.y = atan2(side.x, side.z)
		sign.set("message", messages[index % messages.size()])
		add_child(sign)
		index += 1


# --- Prayer flags ----------------------------------------------------------------

func _place_prayer_flags() -> void:
	_build_prayer_flags(0.45)
	_build_prayer_flags(0.85)


func _build_prayer_flags(t: float) -> void:
	var p: Vector3 = _hf.get_trail_point(t)
	var ahead: Vector3 = _hf.get_trail_point(minf(t + 0.01, 1.0))
	var dir := (ahead - p).normalized()
	var side := Vector3(-dir.z, 0, dir.x)
	var a := p + side * 5.0
	var b := p - side * 5.0
	a.y = _hf.get_height(a.x, a.z)
	b.y = _hf.get_height(b.x, b.z)

	var root := Node3D.new()
	root.name = "PrayerFlags"
	add_child(root)
	var pole := CylinderMesh.new()
	pole.top_radius = 0.05
	pole.bottom_radius = 0.08
	pole.height = 4.5
	_mesh(pole, _wood_mat, root, a + Vector3.UP * 2.25)
	_mesh(pole, _wood_mat, root, b + Vector3.UP * 2.25)

	var top_a := a + Vector3.UP * 4.3
	var top_b := b + Vector3.UP * 4.3
	var colors := [
		Color(0.85, 0.15, 0.12), Color(0.95, 0.75, 0.15), Color(0.9, 0.9, 0.88),
		Color(0.15, 0.55, 0.25), Color(0.15, 0.3, 0.75),
	]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 16
	for i in count:
		var u0 := float(i) / count
		var u1 := float(i + 0.75) / count
		var p0 := top_a.lerp(top_b, u0) - Vector3(0, sin(u0 * PI) * 0.6, 0)
		var p1 := top_a.lerp(top_b, u1) - Vector3(0, sin(u1 * PI) * 0.6, 0)
		var down := Vector3.DOWN * 0.55
		var color: Color = colors[i % colors.size()]
		color.a = 1.0
		_quad(st, p0, p1, p1 + down, p0 + down, color)

	var flags := MeshInstance3D.new()
	flags.name = "FlagLine"
	flags.mesh = st.commit()
	flags.material_override = Factory.foliage_material(0.06, 3.5)
	root.add_child(flags)


# --- Rest area -------------------------------------------------------------------

func _build_rest_area() -> void:
	var p: Vector3 = _hf.get_trail_point(0.62)
	var ahead: Vector3 = _hf.get_trail_point(0.63)
	var dir := (ahead - p).normalized()
	var side := Vector3(-dir.z, 0, dir.x)
	var center := p + side * 4.0
	center.y = _hf.get_height(center.x, center.z)

	var root := Node3D.new()
	root.name = "RestArea"
	add_child(root)

	var platform := CylinderMesh.new()
	platform.top_radius = 3.2
	platform.bottom_radius = 3.4
	platform.height = 0.5
	platform.radial_segments = 14
	_mesh(platform, _stone_mat, root, center + Vector3.DOWN * 0.15)

	var bench := BoxMesh.new()
	bench.size = Vector3(2.2, 0.45, 0.5)
	var bench_yaw := rad_to_deg(atan2(dir.x, dir.z))
	for offset in [Vector3(2.2, 0, 0), Vector3(-2.2, 0, 0)]:
		_mesh(bench, _wood_mat, root, center + offset + Vector3.UP * 0.35, Vector3(0, bench_yaw, 0))

	var stone := SphereMesh.new()
	stone.radius = 0.28
	stone.height = 0.4
	stone.radial_segments = 6
	stone.rings = 3
	for i in 8:
		var angle := TAU * i / 8.0
		_mesh(stone, _stone_mat, root, center + Vector3(cos(angle) * 0.9, 0.15, sin(angle) * 0.9))

	var log_mesh := CylinderMesh.new()
	log_mesh.top_radius = 0.08
	log_mesh.bottom_radius = 0.1
	log_mesh.height = 0.9
	for i in 3:
		_mesh(log_mesh, _wood_mat, root, center + Vector3.UP * 0.25, Vector3(0, i * 60.0, 90.0))

	var sign := SignpostScene.instantiate() as Node3D
	sign.position = center + Vector3(2.8, 0, 1.5)
	sign.set("message", "Rest point\nDrink water, check the weather, breathe.")
	add_child(sign)


# --- Bridge ----------------------------------------------------------------------

func _build_bridge() -> void:
	var trail_mid: Vector3 = _hf.get_trail_point(0.45)
	var river_center: Vector2 = _hf.get_closest_river_point(trail_mid.x, trail_mid.z)
	var toward := Vector2(trail_mid.x - river_center.x, trail_mid.z - river_center.y).normalized()
	if toward == Vector2.ZERO:
		toward = Vector2.RIGHT
	var half := 9.0
	var end_a := river_center + toward * half
	var end_b := river_center - toward * half
	var h_a: float = _hf.get_height(end_a.x, end_a.y)
	var h_b: float = _hf.get_height(end_b.x, end_b.y)
	var deck_y := maxf(h_a, h_b) + 0.35

	var root := Node3D.new()
	root.name = "Bridge"
	root.position = Vector3(river_center.x, deck_y, river_center.y)
	root.rotation.y = atan2(-toward.y, toward.x)
	add_child(root)

	var plank := BoxMesh.new()
	plank.size = Vector3(0.72, 0.09, 2.2)
	var x := -half
	while x <= half:
		_mesh(plank, _wood_mat, root, Vector3(x, 0, 0))
		x += 0.8

	var beam := BoxMesh.new()
	beam.size = Vector3(half * 2.0 + 0.6, 0.16, 0.16)
	_mesh(beam, _wood_mat, root, Vector3(0, -0.13, 0.9))
	_mesh(beam, _wood_mat, root, Vector3(0, -0.13, -0.9))

	var rail := BoxMesh.new()
	rail.size = Vector3(half * 2.0 + 0.6, 0.08, 0.08)
	_mesh(rail, _wood_mat, root, Vector3(0, 1.0, 1.05))
	_mesh(rail, _wood_mat, root, Vector3(0, 1.0, -1.05))

	var post := BoxMesh.new()
	post.size = Vector3(0.12, 1.0, 0.12)
	var px := -half
	while px <= half:
		_mesh(post, _wood_mat, root, Vector3(px, 0.5, 1.05))
		_mesh(post, _wood_mat, root, Vector3(px, 0.5, -1.05))
		px += 3.0

	# Support posts reaching the real ground so the bridge never floats.
	var support := BoxMesh.new()
	support.size = Vector3(0.2, 1.0, 0.2)
	for corner in [Vector2(-half, -0.9), Vector2(-half, 0.9), Vector2(half, -0.9), Vector2(half, 0.9)]:
		var local := Vector3(corner.x, 0, corner.y)
		var world := root.transform * local
		var ground: float = _hf.get_height(world.x, world.z)
		var height := maxf(deck_y - ground + 0.3, 0.5)
		var instance := _mesh(support, _wood_mat, root, Vector3(corner.x, -height * 0.5, corner.y))
		instance.scale = Vector3(1.0, height, 1.0)


# --- Helpers ---------------------------------------------------------------------

func _material(color: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material


func _mesh(mesh: Mesh, material: Material, parent: Node3D, position: Vector3, rot_degrees := Vector3.ZERO) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	instance.rotation_degrees = rot_degrees
	parent.add_child(instance)
	return instance


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	var normal := (b - a).cross(d - a).normalized()
	var vertices: Array[Vector3] = [a, b, c, a, c, d]
	for vertex in vertices:
		st.set_normal(normal)
		st.set_color(color)
		st.add_vertex(vertex)
