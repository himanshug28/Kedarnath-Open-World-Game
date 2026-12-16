extends Node3D
## Spawns and coordinates Yatra pilgrims along the trekking trail.
## Groups of 1-6 walk both directions, keep natural spacing and stop to
## rest or take photos. Density scales with the active graphics preset.

const HeightfieldScript = preload("res://scripts/environment/terrain_heightfield.gd")
const PilgrimNpc = preload("res://scripts/npcs/pilgrim_npc.gd")

@export var base_count := 44
@export var spacing_distance := 4.0

var _hf: HeightfieldScript
var path_length := 1.0
var _npcs: Array[PilgrimNpc] = []
## Designated footwear-removal spot (beside the temple gate steps, matching
## the reference screenshot): temple-local (-2.6, ground, 19.8).
var footwear_spot := Vector3.ZERO
var footwear_t := 0.96
var footwear_lateral := 0.0
var _placed_pairs: Array[Node3D] = []
const MAX_PLACED_PAIRS := 10
var _temple_xform := Transform3D.IDENTITY
var _darshan_occupants: Array = [null, null, null]


func _ready() -> void:
	_hf = HeightfieldScript.new()
	path_length = _compute_path_length()
	_compute_footwear_spot()
	_spawn_pilgrims()
	print("[PILGRIMS] %d pilgrims on the trail (path %.0f m)" % [_npcs.size(), path_length])


func _compute_path_length() -> float:
	var total := 0.0
	var prev: Vector3 = _hf.get_trail_point(0.0)
	for i in range(1, 201):
		var p: Vector3 = _hf.get_trail_point(float(i) / 200.0)
		total += prev.distance_to(p)
		prev = p
	return maxf(total, 1.0)


# --- Trail sampling (used by every pilgrim) -----------------------------------------

func sample_position(t: float, lateral: float) -> Vector3:
	var clamped := clampf(t, 0.0, 1.0)
	var p: Vector3 = _hf.get_trail_point(clamped)
	var ahead: Vector3 = _hf.get_trail_point(minf(clamped + 0.002, 1.0))
	var dir := ahead - p
	dir.y = 0.0
	if dir.length() < 0.001:
		dir = Vector3.FORWARD
	dir = dir.normalized()
	var side := Vector3(-dir.z, 0.0, dir.x)
	var pos := p + side * lateral
	pos.y = _hf.get_height(pos.x, pos.z)
	return pos


func sample_forward(t: float, direction: float) -> Vector3:
	var clamped := clampf(t, 0.0, 1.0)
	var p: Vector3 = _hf.get_trail_point(clamped)
	var ahead: Vector3 = _hf.get_trail_point(minf(clamped + 0.002, 1.0))
	var d := ahead - p
	d.y = 0.0
	if d.length() < 0.001:
		d = Vector3.FORWARD
	return d.normalized() * direction


func sample_ground(x: float, z: float) -> float:
	return _hf.get_height(x, z)


func get_npcs() -> Array[PilgrimNpc]:
	return _npcs


# --- Spawning -----------------------------------------------------------------------

func _spawn_pilgrims() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 424242
	var count := int(base_count * GraphicsSettings.npc_density)
	count = clampi(count, 4, 64)
	while _npcs.size() < count:
		var group_size := rng.randi_range(1, 6)
		var direction := 1.0 if rng.randf() < 0.62 else -1.0
		var base_t := rng.randf_range(0.06, 0.88)
		var group_speed := rng.randf_range(0.8, 1.4)
		for i in group_size:
			if _npcs.size() >= count:
				break
			var npc := PilgrimNpc.new()
			add_child(npc)
			var start_t := clampf(base_t - float(i) * rng.randf_range(0.002, 0.0045), 0.02, 0.98)
			var lateral := rng.randf_range(-1.8, 1.8)
			npc.setup(self, start_t, direction, group_speed * rng.randf_range(0.88, 1.12), lateral, rng.randi())
			_npcs.append(npc)


func _compute_footwear_spot() -> void:
	var temple := get_node_or_null("../Surroundings/KedarnathTempleLandmark") as Node3D
	if temple != null:
		_temple_xform = temple.global_transform
	else:
		var point: Vector3 = _hf.get_trail_point(0.97)
		var center := Vector3(point.x + 14.0, _hf.get_height(point.x + 14.0, point.z - 8.0), point.z - 8.0)
		_temple_xform = Transform3D(Basis(Vector3.UP, deg_to_rad(-55.0)), center)
	footwear_spot = _temple_xform * Vector3(-2.6, 0.0, 19.8)
	footwear_spot.y = _hf.get_height(footwear_spot.x, footwear_spot.z)
	# Nearest trail parameter and signed lateral offset of the spot.
	var best_t := 0.96
	var best_dist := 1.0e9
	for i in 401:
		var t: float = float(i) / 400.0
		var p: Vector3 = sample_position(t, 0.0)
		var dx: float = p.x - footwear_spot.x
		var dz: float = p.z - footwear_spot.z
		var d: float = dx * dx + dz * dz
		if d < best_dist:
			best_dist = d
			best_t = t
	footwear_t = best_t
	var base_point: Vector3 = sample_position(best_t, 0.0)
	var ahead: Vector3 = sample_position(minf(best_t + 0.002, 1.0), 0.0)
	var dir := ahead - base_point
	dir.y = 0.0
	dir = dir.normalized()
	var side := Vector3(-dir.z, 0.0, dir.x)
	footwear_lateral = (footwear_spot - base_point).dot(side)


## Leave a pair of shoes at the designated spot (grid of slots, capped).
func place_footwear(_npc: PilgrimNpc) -> void:
	if _placed_pairs.size() >= MAX_PLACED_PAIRS:
		return
	var slot: int = _placed_pairs.size()
	var col: int = slot % 5
	var row: int = slot / 5
	var pair := Node3D.new()
	pair.name = "PlacedFootwearPair"
	add_child(pair)
	var offset := Vector3((float(col) - 2.0) * 0.5, 0.0, (float(row) - 0.5) * 0.55)
	pair.global_position = footwear_spot + offset
	pair.rotation_degrees.y = -55.0 + float(slot) * 6.0
	_placed_pairs.append(pair)
	var shoe_mat := StandardMaterial3D.new()
	shoe_mat.albedo_color = Color(0.16, 0.09, 0.05)
	shoe_mat.roughness = 0.85
	for s: float in [-1.0, 1.0]:
		var sole := MeshInstance3D.new()
		var sole_mesh := BoxMesh.new()
		sole_mesh.size = Vector3(0.14, 0.05, 0.3)
		sole_mesh.material = shoe_mat
		sole.mesh = sole_mesh
		sole.position = Vector3(s * 0.17, 0.025, 0.0)
		pair.add_child(sole)
		var upper := MeshInstance3D.new()
		var upper_mesh := BoxMesh.new()
		upper_mesh.size = Vector3(0.13, 0.1, 0.19)
		upper_mesh.material = shoe_mat
		upper.mesh = upper_mesh
		upper.position = Vector3(s * 0.17, 0.09, 0.03)
		pair.add_child(upper)


# --- Temple route (entry -> darshan -> exit -> parikrama) ---------------------------
## All points are authored in temple-local space (front +Z, floor heights in
## local Y) on walkable lanes: up the gate steps on the west lane, through
## the gate, west of the Nandi, across the porch, through the doorway and
## mandapa to the sanctum; exit reverses on the east lane. Parikrama runs
## clockwise (deity on the right) on the ground around the plinth.

func _local_points(locals: Array[Vector3]) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for lp: Vector3 in locals:
		out.append(_temple_xform * lp)
	return out


func begin_temple_route(npc: PilgrimNpc) -> void:
	var locals: Array[Vector3] = [
		Vector3(-1.4, 0.35, 18.2), Vector3(-1.1, 0.72, 17.5),
		Vector3(-1.2, 0.98, 15.8), Vector3(-2.3, 0.98, 13.2),
		Vector3(-2.0, 1.35, 10.3), Vector3(-1.2, 1.35, 8.8),
		Vector3(-0.7, 1.15, 6.9), Vector3(-0.9, 1.05, 3.2),
		Vector3(0.0, 1.05, 0.6),
	]
	npc.route_points = _local_points(locals)
	npc.route_index = 0
	npc.route_phase = PilgrimNpc.RoutePhase.TO_QUEUE
	npc.route_active = true
	npc.state = PilgrimNpc.State.WALK


func claim_darshan_slot(npc: PilgrimNpc) -> int:
	for i in _darshan_occupants.size():
		if _darshan_occupants[i] == null:
			_darshan_occupants[i] = npc
			return i
	return -1


func release_darshan_slot(npc: PilgrimNpc) -> void:
	for i in _darshan_occupants.size():
		if _darshan_occupants[i] == npc:
			_darshan_occupants[i] = null


func build_slot_points(slot: int) -> Array[Vector3]:
	var slot_x: float = (float(slot) - 1.0) * 1.25
	return _local_points([Vector3(-0.5, 1.05, -1.3), Vector3(slot_x * 0.5, 1.05, -1.9), Vector3(slot_x, 1.05, -2.15)])


func build_exit_points() -> Array[Vector3]:
	var locals: Array[Vector3] = [
		Vector3(0.0, 1.05, -1.3), Vector3(0.5, 1.05, 1.2), Vector3(0.7, 1.2, 6.9),
		Vector3(1.2, 1.35, 8.8), Vector3(2.0, 1.35, 10.3),
		Vector3(2.3, 0.98, 13.2), Vector3(1.2, 0.98, 15.8),
		Vector3(0.9, 0.72, 17.5), Vector3(0.9, 0.18, 18.7),
	]
	return _local_points(locals)


func build_parikrama_points() -> Array[Vector3]:
	# Clockwise (seen from above, deity on the right): west along the front,
	# around the back, east side forward, closing at the gate steps.
	var locals: Array[Vector3] = [
		Vector3(-3.5, 0.0, 20.5), Vector3(-9.0, 0.0, 21.0), Vector3(-12.5, 0.0, 18.0),
		Vector3(-12.8, 0.0, 8.0), Vector3(-12.8, 0.0, -2.0), Vector3(-12.5, 0.0, -10.0),
		Vector3(-9.0, 0.0, -14.5), Vector3(-4.0, 0.0, -15.5), Vector3(0.0, 0.0, -15.5),
		Vector3(4.0, 0.0, -15.5), Vector3(9.0, 0.0, -14.5), Vector3(12.5, 0.0, -10.0),
		Vector3(12.8, 0.0, -2.0), Vector3(12.8, 0.0, 8.0), Vector3(12.5, 0.0, 18.0),
		Vector3(9.0, 0.0, 21.0), Vector3(3.5, 0.0, 20.5), Vector3(0.9, 0.0, 19.8),
	]
	var out: Array[Vector3] = []
	for lp: Vector3 in locals:
		var w: Vector3 = _temple_xform * lp
		w.y = _hf.get_height(w.x, w.z)
		out.append(w)
	return out


func deity_world_pos() -> Vector3:
	return _temple_xform * Vector3(0.0, 2.4, -3.9)


func nearest_t_and_lateral(pos: Vector3) -> Vector2:
	var best_t := 0.5
	var best_dist := 1.0e9
	for i in 401:
		var t: float = float(i) / 400.0
		var p: Vector3 = sample_position(t, 0.0)
		var dx: float = p.x - pos.x
		var dz: float = p.z - pos.z
		var d: float = dx * dx + dz * dz
		if d < best_dist:
			best_dist = d
			best_t = t
	var base_point: Vector3 = sample_position(best_t, 0.0)
	var ahead: Vector3 = sample_position(minf(best_t + 0.002, 1.0), 0.0)
	var dir := ahead - base_point
	dir.y = 0.0
	dir = dir.normalized()
	var side := Vector3(-dir.z, 0.0, dir.x)
	return Vector2(best_t, (pos - base_point).dot(side))


func _process(_delta: float) -> void:
	# Footwear rule: pilgrims heading for the temple stop at the designated
	# spot beside the gate steps, remove their shoes, then continue barefoot.
	# Nobody enters the temple corridor wearing footwear.
	for npc in _npcs:
		if npc.direction > 0.0 and not npc.barefoot and npc.state == PilgrimNpc.State.WALK \
				and not npc.is_talking() and npc.t >= footwear_t - 0.004:
			npc.start_footwear_removal()
	# Natural spacing: slow down when another pilgrim is close ahead.
	for npc in _npcs:
		var nearest := 1.0e9
		for other in _npcs:
			if other == npc or other.direction != npc.direction:
				continue
			var ahead: float = (other.t - npc.t) * npc.direction
			if ahead > 0.0 and ahead < nearest:
				nearest = ahead
		var meters := nearest * path_length
		npc.spacing_factor = clampf(meters / spacing_distance, 0.2, 1.0)
