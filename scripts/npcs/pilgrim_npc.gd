extends Node3D
## One Indian Yatra pilgrim walking the Kedarnath trail.
## Built and animated procedurally from primitives (no external assets).
## The manager owns the trail parameter; this node follows it and animates.

enum State { WALK, REST, PHOTO, IDLE, FOOTWEAR, DARSHAN }
enum RoutePhase { NONE, TO_QUEUE, QUEUE_WAIT, TO_SLOT, AT_DARSHAN, EXITING, PARIKRAMA }

const InteractionAreaScript = preload("res://scripts/npcs/pilgrim_interaction_area.gd")

var manager: Node
var t := 0.5
var direction := 1.0
var speed := 1.0
var lateral := 0.0
var spacing_factor := 1.0
var state: State = State.WALK
## True once footwear has been removed at the temple steps spot; the pilgrim
## then continues barefoot toward the temple corridor.
var barefoot := false
var variant_key := "male"
var display_name := "Pilgrim"

var _talking := false
var _talker: Node3D = null
var _talk_phase := 0.0
var _cheer_timer := 0.0
var _namaste_timer := 0.0

var _rng := RandomNumberGenerator.new()
var _phase := 0.0
var _amp := 0.0
var _state_timer := 0.0
var _event_timer := 10.0
var _home_lateral := 0.0
var _rest_target := 2.2
var _personal_speed_scale := 1.0
var _has_camera := false
var _has_stick := false

var _hips: Node3D
var _torso: Node3D
var _head: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _elbow_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _knee_l: Node3D
var _knee_r: Node3D
var _camera_node: MeshInstance3D
## Shared across all pilgrims: identical parts reuse one mesh/material
## resource instead of allocating new ones per pilgrim (44x fewer uploads).
static var _material_cache := {}
static var _mesh_cache := {}
var _shoe_l: MeshInstance3D
var _shoe_r: MeshInstance3D
var _foot_l: MeshInstance3D
var _foot_r: MeshInstance3D
var _footwear_total := 1.8
var _footwear_applied := false
## Waypoint route state (temple entry -> darshan -> exit -> parikrama).
## While route_active the pilgrim steers along manager-built waypoints
## instead of the trail parameter; trail walking resumes after parikrama.
var route_active := false
var route_phase: RoutePhase = RoutePhase.NONE
var route_points: Array[Vector3] = []
var route_index := 0
var darshan_slot := -1
var _route_retry_timer := 0.0


func setup(mgr: Node, start_t: float, dir: float, spd: float, lat: float, rng_seed: int) -> void:
	manager = mgr
	t = start_t
	direction = dir
	speed = spd
	lateral = lat
	_home_lateral = lat
	_rng.seed = rng_seed
	_event_timer = _rng.randf_range(8.0, 30.0)
	add_to_group("pilgrim")
	_build()


# --- Construction -----------------------------------------------------------------

func _build() -> void:
	var rng := _rng
	var body_scale := rng.randf_range(0.9, 1.05)
	var is_child := rng.randf() < 0.08
	var is_elder := rng.randf() < 0.2
	var is_woman := rng.randf() < 0.45
	if is_child:
		body_scale *= 0.72
	elif is_elder:
		body_scale *= 0.96
		_personal_speed_scale = 0.8
	if is_elder:
		variant_key = "elder"
	elif is_woman:
		variant_key = "female"
	else:
		variant_key = "male"
	var cities: Array[String] = ["Delhi", "Haridwar", "Rishikesh", "Mumbai", "Jaipur", "Lucknow", "Dehradun", "Pune"]
	display_name = "Pilgrim from %s" % cities[rng.randi() % cities.size()]

	var skin := Color(0.58, 0.4, 0.28).lerp(Color(0.76, 0.56, 0.4), rng.randf())
	var shawl_palette: Array[Color] = [
		Color(0.9, 0.42, 0.08), Color(0.72, 0.1, 0.1), Color(0.85, 0.7, 0.1),
		Color(0.72, 0.14, 0.42), Color(0.16, 0.36, 0.7), Color(0.2, 0.5, 0.25),
		Color(0.86, 0.84, 0.78),
	]
	var shawl: Color = shawl_palette[rng.randi() % shawl_palette.size()]
	var scarf: Color = shawl_palette[rng.randi() % shawl_palette.size()]
	var pants := Color(0.82, 0.8, 0.72) if not is_woman else Color(0.18, 0.2, 0.3)
	if rng.randf() < 0.35:
		pants = Color(0.22, 0.22, 0.24)
	var hair := Color(0.06, 0.05, 0.05) if not is_elder else Color(0.82, 0.82, 0.8)
	var shoe := Color(0.1, 0.08, 0.06)

	var skin_mat := _material(skin, 0.65)
	var shawl_mat := _material(shawl, 0.9)
	var scarf_mat := _material(scarf, 0.9)
	var pants_mat := _material(pants, 0.9)
	var hair_mat := _material(hair, 0.8)
	var shoe_mat := _material(shoe, 0.8)
	var wood_mat := _material(Color(0.36, 0.25, 0.13), 0.8)
	var pack_mat := _material(Color(0.12, 0.2, 0.32).lerp(Color(0.3, 0.1, 0.1), rng.randf()), 0.85)

	var root := Node3D.new()
	root.name = "Body"
	root.scale = Vector3.ONE * body_scale
	add_child(root)

	_hips = Node3D.new()
	_hips.name = "Hips"
	_hips.position.y = 0.95
	root.add_child(_hips)
	_box(_hips, "LowerRobe", Vector3(0.34, 0.3, 0.28), Vector3(0, 0.02, 0), pants_mat)

	_torso = Node3D.new()
	_torso.name = "Torso"
	_torso.position.y = 0.12
	_hips.add_child(_torso)
	_box(_torso, "Chest", Vector3(0.37, 0.42, 0.24), Vector3(0, 0.2, 0), shawl_mat)
	_box(_torso, "Scarf", Vector3(0.4, 0.1, 0.3), Vector3(0, 0.4, 0), scarf_mat)
	if is_elder:
		_torso.rotation.x = 0.18

	_head = Node3D.new()
	_head.name = "Head"
	_head.position.y = 0.47
	_torso.add_child(_head)
	_capsule(_head, "Neck", 0.05, 0.09, Vector3(0, 0.02, 0), skin_mat)
	_sphere(_head, "Head", 0.105, Vector3(0, 0.12, 0), skin_mat, Vector3(1.0, 1.12, 1.0))
	if is_woman:
		_sphere(_head, "HeadScarf", 0.118, Vector3(0, 0.13, 0.012), scarf_mat, Vector3(1.0, 0.95, 1.0))
	else:
		_sphere(_head, "Hair", 0.108, Vector3(0, 0.145, 0.01), hair_mat, Vector3(1.0, 0.72, 1.0))
	if is_elder and not is_woman:
		_sphere(_head, "Beard", 0.06, Vector3(0, 0.03, -0.075), hair_mat, Vector3(0.85, 1.3, 0.7))

	_arm_l = _limb_root(_torso, "ArmL", Vector3(-0.235, 0.38, 0))
	_arm_r = _limb_root(_torso, "ArmR", Vector3(0.235, 0.38, 0))
	for arm in [_arm_l, _arm_r]:
		_capsule(arm, "UpperArm", 0.06, 0.3, Vector3(0, -0.15, 0), shawl_mat)
		var elbow := Node3D.new()
		elbow.name = "Elbow"
		elbow.position.y = -0.3
		arm.add_child(elbow)
		_capsule(elbow, "Forearm", 0.052, 0.27, Vector3(0, -0.135, 0), skin_mat)
		_sphere(elbow, "Hand", 0.052, Vector3(0, -0.285, 0), skin_mat)
		if arm == _arm_r:
			_elbow_r = elbow

	# Backpack.
	if rng.randf() < 0.42:
		_box(_torso, "Backpack", Vector3(0.28, 0.36, 0.16), Vector3(0, 0.2, 0.17), pack_mat)
		_box(_torso, "PackTop", Vector3(0.24, 0.1, 0.14), Vector3(0, 0.41, 0.17), pack_mat)

	# Walking stick in the right hand.
	_has_stick = rng.randf() < 0.36
	if _has_stick:
		_cylinder(_elbow_r, "WalkingStick", 0.018, 1.15, Vector3(0.02, -0.83, 0.02), wood_mat)

	# Camera in the right hand (shown while taking a photo).
	_has_camera = rng.randf() < 0.16
	if _has_camera:
		_camera_node = _box(_elbow_r, "Camera", Vector3(0.1, 0.07, 0.06), Vector3(0, -0.3, -0.04), _material(Color(0.05, 0.05, 0.06), 0.4))
		_camera_node.visible = false

	_leg_l = _limb_root(_hips, "LegL", Vector3(-0.1, -0.06, 0))
	_leg_r = _limb_root(_hips, "LegR", Vector3(0.1, -0.06, 0))
	for leg in [_leg_l, _leg_r]:
		_capsule(leg, "Thigh", 0.075, 0.42, Vector3(0, -0.21, 0), pants_mat)
		var knee := Node3D.new()
		knee.name = "Knee"
		knee.position.y = -0.43
		leg.add_child(knee)
		_capsule(knee, "Shin", 0.062, 0.4, Vector3(0, -0.2, 0), pants_mat)
		var shoe_node := _box(knee, "Shoe", Vector3(0.13, 0.1, 0.27), Vector3(0, -0.42, -0.05), shoe_mat)
		var foot_node := _box(knee, "BareFoot", Vector3(0.11, 0.055, 0.25), Vector3(0, -0.445, -0.05), skin_mat)
		foot_node.visible = false
		if leg == _leg_l:
			_knee_l = knee
			_shoe_l = shoe_node
			_foot_l = foot_node
		else:
			_knee_r = knee
			_shoe_r = shoe_node
			_foot_r = foot_node

	# Interaction zone on the "Interactables" physics layer (ray target).
	var area: Area3D = InteractionAreaScript.new()
	area.name = "InteractionArea"
	area.collision_layer = 8
	area.collision_mask = 0
	area.monitoring = false
	area.monitorable = false
	area.set("npc", self)
	var area_shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 1.2
	area_shape.shape = sphere
	area_shape.position.y = 1.0
	area.add_child(area_shape)
	add_child(area)


# --- Per-frame behaviour ------------------------------------------------------------

func _process(delta: float) -> void:
	if manager == null:
		return
	_cheer_timer = maxf(_cheer_timer - delta, 0.0)
	_namaste_timer = maxf(_namaste_timer - delta, 0.0)
	_update_state(delta)
	_update_position(delta)
	_animate(delta)


## Swap worn shoes for bare feet (or back) on the character model.
func set_barefoot(value: bool) -> void:
	barefoot = value
	if _shoe_l != null:
		_shoe_l.visible = not value
	if _shoe_r != null:
		_shoe_r.visible = not value
	if _foot_l != null:
		_foot_l.visible = value
	if _foot_r != null:
		_foot_r.visible = value


## Stop at the footwear spot and bend down to remove shoes/slippers.
func start_footwear_removal() -> void:
	if barefoot or state == State.FOOTWEAR:
		return
	state = State.FOOTWEAR
	_footwear_total = 1.8
	_state_timer = _footwear_total
	_footwear_applied = false


func _update_state(delta: float) -> void:
	if _talking:
		return
	if state == State.FOOTWEAR:
		_state_timer -= delta
		if not _footwear_applied and _state_timer < _footwear_total * 0.5:
			_footwear_applied = true
			set_barefoot(true)
			if manager != null and manager.has_method("place_footwear"):
				manager.place_footwear(self)
		if _state_timer <= 0.0:
			state = State.WALK
			_event_timer = maxf(_event_timer, 6.0)
			# Barefoot and temple-bound: continue into the temple route.
			if direction > 0.0 and manager != null and manager.has_method("begin_temple_route"):
				manager.begin_temple_route(self)
		return
	if state == State.DARSHAN:
		_state_timer -= delta
		if _state_timer <= 0.0:
			if manager != null and manager.has_method("release_darshan_slot"):
				manager.release_darshan_slot(self)
			darshan_slot = -1
			state = State.WALK
			if manager != null and manager.has_method("build_exit_points"):
				route_points = manager.build_exit_points()
				route_index = 0
				route_phase = RoutePhase.EXITING
		return
	if route_active:
		return
	if state == State.WALK:
		_event_timer -= delta
		if _event_timer <= 0.0:
			_event_timer = _rng.randf_range(12.0, 35.0)
			var roll := _rng.randf()
			if roll < 0.35:
				state = State.REST
				_state_timer = _rng.randf_range(5.0, 12.0)
				var side := 1.0 if _home_lateral >= 0.0 else -1.0
				_rest_target = side * _rng.randf_range(2.0, 2.7)
			elif roll < 0.5 and _has_camera:
				state = State.PHOTO
				_state_timer = _rng.randf_range(2.5, 4.5)
			else:
				state = State.IDLE
				_state_timer = _rng.randf_range(2.0, 5.0)
	else:
		_state_timer -= delta
		if _state_timer <= 0.0:
			state = State.WALK


func _update_position(delta: float) -> void:
	if route_active and not _talking:
		_update_route(delta)
		return
	if _talking:
		if _talker != null and is_instance_valid(_talker):
			var to_talker := _talker.global_position - global_position
			to_talker.y = 0.0
			if to_talker.length() > 0.01:
				var target_yaw := atan2(-to_talker.x, -to_talker.z)
				rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * 8.0, 0.0, 1.0))
		return
	if state == State.WALK:
		t += direction * speed * _personal_speed_scale * spacing_factor * delta / manager.path_length
		if t > 1.0:
			t -= 1.0
			if barefoot:
				set_barefoot(false)
		elif t < 0.0:
			t += 1.0
			if barefoot:
				set_barefoot(false)
		lateral = move_toward(lateral, _home_lateral, delta * 0.6)
	elif state == State.FOOTWEAR:
		# Halted at the spot: step sideways onto the footwear lane beside the
		# temple steps while bending to remove the shoes.
		var target_lateral: float = float(manager.get("footwear_lateral")) if manager != null else lateral
		lateral = move_toward(lateral, target_lateral, delta * 1.3)
	elif state == State.REST:
		lateral = move_toward(lateral, _rest_target, delta * 0.8)

	var pos: Vector3 = manager.sample_position(t, lateral)
	global_position = pos
	var forward: Vector3 = manager.sample_forward(t, direction)
	var target_yaw := atan2(-forward.x, -forward.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * 6.0, 0.0, 1.0))


func _animate(delta: float) -> void:
	var blend := clampf(delta * 5.0, 0.0, 1.0)
	if _talking:
		_animate_talk(delta, blend)
		return
	if _cheer_timer > 0.0:
		_animate_cheer(blend)
		return
	if state == State.DARSHAN:
		_leg_l.rotation.x = lerpf(_leg_l.rotation.x, 0.0, blend)
		_leg_r.rotation.x = lerpf(_leg_r.rotation.x, 0.0, blend)
		_knee_l.rotation.x = lerpf(_knee_l.rotation.x, 0.0, blend)
		_knee_r.rotation.x = lerpf(_knee_r.rotation.x, 0.0, blend)
		_hips.position.y = lerpf(_hips.position.y, 0.95, blend)
		if _namaste_timer > 0.0:
			_animate_namaste(blend)
		else:
			_arm_l.rotation.x = lerpf(_arm_l.rotation.x, 0.0, blend)
			_arm_r.rotation.x = lerpf(_arm_r.rotation.x, 0.0, blend)
		return
	if _namaste_timer > 0.0:
		_animate_namaste(blend)
		return
	if state == State.FOOTWEAR:
		_animate_footwear(blend)
		return
	if state == State.WALK:
		_phase += delta * (3.2 + speed * 2.4)
		_amp = lerpf(_amp, 0.62, blend)
		var swing := sin(_phase) * _amp
		_leg_l.rotation.x = swing
		_leg_r.rotation.x = -swing
		_knee_l.rotation.x = -maxf(0.0, cos(_phase)) * _amp * 1.1
		_knee_r.rotation.x = -maxf(0.0, cos(_phase + PI)) * _amp * 1.1
		_arm_l.rotation.x = -swing * 0.7
		_arm_r.rotation.x = swing * 0.7
		_hips.position.y = lerpf(_hips.position.y, 0.95 + absf(sin(_phase * 2.0)) * 0.02, blend)
		_torso.rotation.x = lerpf(_torso.rotation.x, 0.05, blend)
		_head.rotation.x = sin(_phase * 0.5) * 0.03
	elif state == State.REST:
		_amp = lerpf(_amp, 0.0, blend)
		_leg_l.rotation.x = lerpf(_leg_l.rotation.x, 1.35, blend)
		_leg_r.rotation.x = lerpf(_leg_r.rotation.x, 1.25, blend)
		_knee_l.rotation.x = lerpf(_knee_l.rotation.x, -1.45, blend)
		_knee_r.rotation.x = lerpf(_knee_r.rotation.x, -1.5, blend)
		_arm_l.rotation.x = lerpf(_arm_l.rotation.x, 0.45, blend)
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, 0.35, blend)
		_hips.position.y = lerpf(_hips.position.y, 0.52, blend)
		_torso.rotation.x = lerpf(_torso.rotation.x, 0.12, blend)
		_head.rotation.x = lerpf(_head.rotation.x, 0.06, blend)
	elif state == State.PHOTO:
		_amp = lerpf(_amp, 0.0, blend)
		_arm_l.rotation.x = lerpf(_arm_l.rotation.x, -2.25, blend)
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, -2.25, blend)
		_arm_l.rotation.z = lerpf(_arm_l.rotation.z, 0.35, blend)
		_arm_r.rotation.z = lerpf(_arm_r.rotation.z, -0.35, blend)
		_leg_l.rotation.x = lerpf(_leg_l.rotation.x, 0.0, blend)
		_leg_r.rotation.x = lerpf(_leg_r.rotation.x, 0.0, blend)
		_knee_l.rotation.x = lerpf(_knee_l.rotation.x, 0.0, blend)
		_knee_r.rotation.x = lerpf(_knee_r.rotation.x, 0.0, blend)
		_hips.position.y = lerpf(_hips.position.y, 0.95, blend)
	else:
		_amp = lerpf(_amp, 0.0, blend)
		_leg_l.rotation.x = lerpf(_leg_l.rotation.x, 0.0, blend)
		_leg_r.rotation.x = lerpf(_leg_r.rotation.x, 0.0, blend)
		_knee_l.rotation.x = lerpf(_knee_l.rotation.x, 0.0, blend)
		_knee_r.rotation.x = lerpf(_knee_r.rotation.x, 0.0, blend)
		_arm_l.rotation.x = lerpf(_arm_l.rotation.x, 0.0, blend)
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, 0.0, blend)
		_hips.position.y = lerpf(_hips.position.y, 0.95, blend)

	if _camera_node != null:
		_camera_node.visible = state == State.PHOTO


# --- Temple route: entry, darshan, exit, parikrama -----------------------------------
## Waypoint steering built by the manager (temple-local lanes converted to
## world points). Phases: TO_QUEUE (footwear spot -> mandapa), QUEUE_WAIT
## (claim a darshan slot), TO_SLOT, AT_DARSHAN (Namaste facing the deity),
## EXITING (sanctum -> gate steps), PARIKRAMA (clockwise around the temple).

func _update_route(delta: float) -> void:
	match route_phase:
		RoutePhase.TO_QUEUE, RoutePhase.TO_SLOT, RoutePhase.EXITING, RoutePhase.PARIKRAMA:
			state = State.WALK
			_move_along_route(delta)
		RoutePhase.QUEUE_WAIT:
			state = State.IDLE
			_route_retry_timer -= delta
			if _route_retry_timer <= 0.0:
				_route_retry_timer = 0.4
				_try_claim_slot()
		RoutePhase.AT_DARSHAN:
			state = State.DARSHAN
			if manager != null and manager.has_method("deity_world_pos"):
				var to_deity: Vector3 = (manager.deity_world_pos() as Vector3) - global_position
				to_deity.y = 0.0
				if to_deity.length() > 0.01:
					var target_yaw := atan2(-to_deity.x, -to_deity.z)
					rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * 5.0, 0.0, 1.0))


func _try_claim_slot() -> void:
	if manager == null or not manager.has_method("claim_darshan_slot"):
		return
	var slot: int = int(manager.claim_darshan_slot(self))
	if slot < 0:
		return
	darshan_slot = slot
	route_points = manager.build_slot_points(slot)
	route_index = 0
	route_phase = RoutePhase.TO_SLOT
	state = State.WALK


func _move_along_route(delta: float) -> void:
	if route_index >= route_points.size():
		_on_route_finished()
		return
	var target: Vector3 = route_points[route_index]
	var to_target: Vector3 = target - global_position
	var planar := Vector3(to_target.x, 0.0, to_target.z)
	var dist: float = planar.length()
	var spd: float = speed * _personal_speed_scale
	# Simple forward spacing: slow when another pilgrim is directly ahead.
	if manager != null and manager.has_method("get_npcs"):
		var dirn: Vector3 = planar.normalized() if dist > 0.001 else Vector3.ZERO
		for other in manager.get_npcs():
			var o := other as Node3D
			if o == null or o == self:
				continue
			var rel: Vector3 = o.global_position - global_position
			rel.y = 0.0
			if rel.length() < 1.15 and rel.normalized().dot(dirn) > 0.6:
				spd *= 0.25
				break
	var step: float = spd * delta
	if dist <= maxf(step, 0.30):
		global_position = target
		route_index += 1
		if route_index >= route_points.size():
			_on_route_finished()
		return
	global_position += to_target.normalized() * step
	var target_yaw := atan2(-planar.x, -planar.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * 6.0, 0.0, 1.0))


func _on_route_finished() -> void:
	match route_phase:
		RoutePhase.TO_QUEUE:
			route_phase = RoutePhase.QUEUE_WAIT
			_route_retry_timer = 0.0
			state = State.IDLE
		RoutePhase.TO_SLOT:
			route_phase = RoutePhase.AT_DARSHAN
			state = State.DARSHAN
			_state_timer = _rng.randf_range(4.0, 7.0)
			_namaste_timer = _state_timer
		RoutePhase.EXITING:
			route_points = manager.build_parikrama_points()
			route_index = 0
			route_phase = RoutePhase.PARIKRAMA
			state = State.WALK
		RoutePhase.PARIKRAMA:
			route_active = false
			route_phase = RoutePhase.NONE
			route_points.clear()
			# Resume the trail southbound from the nearest trail point.
			if manager != null and manager.has_method("nearest_t_and_lateral"):
				var tl: Vector2 = manager.nearest_t_and_lateral(global_position)
				t = tl.x
				lateral = clampf(tl.y, -2.7, 2.7)
				_home_lateral = lateral
			direction = -1.0
			state = State.WALK
			_event_timer = maxf(_event_timer, 6.0)


# --- Interaction, talking and chanting ----------------------------------------------

func is_talking() -> bool:
	return _talking


func start_talk(talker: Node) -> void:
	_talking = true
	_talker = talker as Node3D
	_talk_phase = 0.0
	_namaste_timer = 0.9 if _rng.randf() < 0.7 else 0.0
	state = State.WALK
	spacing_factor = 1.0


func end_talk() -> void:
	_talking = false
	_talker = null
	state = State.WALK
	_event_timer = maxf(_event_timer, 3.0)


## Raise the hands and show a chant bubble above the head.
func chant_pose(text: String, leader := true) -> void:
	_cheer_timer = 1.9
	_spawn_bubble(text, leader)


## Bend down at the footwear spot: crouch, reach to the feet, straighten.
func _animate_footwear(blend: float) -> void:
	var progress: float = clampf(1.0 - _state_timer / maxf(_footwear_total, 0.001), 0.0, 1.0)
	var bend: float = sin(progress * PI)
	_amp = lerpf(_amp, 0.0, blend)
	_hips.position.y = lerpf(_hips.position.y, 0.95 - 0.30 * bend, blend)
	_torso.rotation.x = lerpf(_torso.rotation.x, -0.72 * bend, blend)
	_head.rotation.x = lerpf(_head.rotation.x, -0.30 * bend, blend)
	_arm_l.rotation.x = lerpf(_arm_l.rotation.x, 0.55 * bend, blend)
	_arm_r.rotation.x = lerpf(_arm_r.rotation.x, 0.55 * bend, blend)
	_arm_l.rotation.z = lerpf(_arm_l.rotation.z, 0.18 * bend, blend)
	_arm_r.rotation.z = lerpf(_arm_r.rotation.z, -0.18 * bend, blend)
	_leg_l.rotation.x = lerpf(_leg_l.rotation.x, -0.5 * bend, blend)
	_leg_r.rotation.x = lerpf(_leg_r.rotation.x, -0.5 * bend, blend)
	_knee_l.rotation.x = lerpf(_knee_l.rotation.x, 1.0 * bend, blend)
	_knee_r.rotation.x = lerpf(_knee_r.rotation.x, 1.0 * bend, blend)


func _animate_talk(delta: float, blend: float) -> void:
	_talk_phase += delta * 3.2
	_leg_l.rotation.x = lerpf(_leg_l.rotation.x, 0.0, blend)
	_leg_r.rotation.x = lerpf(_leg_r.rotation.x, 0.0, blend)
	_knee_l.rotation.x = lerpf(_knee_l.rotation.x, 0.0, blend)
	_knee_r.rotation.x = lerpf(_knee_r.rotation.x, 0.0, blend)
	_hips.position.y = lerpf(_hips.position.y, 0.95, blend)
	_head.rotation.x = sin(_talk_phase * 1.4) * 0.09
	_head.rotation.y = sin(_talk_phase * 0.6) * 0.12
	if _namaste_timer > 0.0:
		_arm_l.rotation.x = lerpf(_arm_l.rotation.x, -1.35, blend)
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, -1.35, blend)
		_arm_l.rotation.z = lerpf(_arm_l.rotation.z, 0.6, blend)
		_arm_r.rotation.z = lerpf(_arm_r.rotation.z, -0.6, blend)
	else:
		var gesture := sin(_talk_phase)
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, -0.9 + gesture * 0.35, blend)
		_arm_l.rotation.x = lerpf(_arm_l.rotation.x, -0.25 + sin(_talk_phase * 0.7) * 0.15, blend)
		_arm_l.rotation.z = lerpf(_arm_l.rotation.z, 0.1, blend)
		_arm_r.rotation.z = lerpf(_arm_r.rotation.z, -0.15, blend)


func _animate_cheer(blend: float) -> void:
	_arm_l.rotation.x = lerpf(_arm_l.rotation.x, -2.7, blend)
	_arm_r.rotation.x = lerpf(_arm_r.rotation.x, -2.7, blend)
	_arm_l.rotation.z = lerpf(_arm_l.rotation.z, 0.5, blend)
	_arm_r.rotation.z = lerpf(_arm_r.rotation.z, -0.5, blend)


func _animate_namaste(blend: float) -> void:
	_arm_l.rotation.x = lerpf(_arm_l.rotation.x, -1.4, blend)
	_arm_r.rotation.x = lerpf(_arm_r.rotation.x, -1.4, blend)
	_arm_l.rotation.z = lerpf(_arm_l.rotation.z, 0.55, blend)
	_arm_r.rotation.z = lerpf(_arm_r.rotation.z, -0.55, blend)


func _spawn_bubble(text: String, leader: bool) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 64
	label.outline_size = 18
	label.pixel_size = 0.0045
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.modulate = Color(1.0, 0.82, 0.4) if leader else Color(0.85, 0.93, 1.0)
	label.outline_modulate = Color(0.05, 0.03, 0.02, 0.9)
	label.position = Vector3(0, 2.2, 0)
	add_child(label)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "position:y", 2.9, 1.8)
	tween.tween_property(label, "modulate:a", 0.0, 1.2).set_delay(0.6)
	tween.set_parallel(false)
	tween.tween_interval(1.9)
	tween.tween_callback(label.queue_free)


# --- Primitive helpers --------------------------------------------------------------

func _limb_root(parent: Node3D, node_name: String, at: Vector3) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = node_name
	pivot.position = at
	parent.add_child(pivot)
	return pivot


func _material(color: Color, roughness: float) -> StandardMaterial3D:
	var key := "%s_%.2f" % [color.to_html(), roughness]
	if _material_cache.has(key):
		return _material_cache[key] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	_material_cache[key] = mat
	return mat


func _box(parent: Node3D, node_name: String, size: Vector3, at: Vector3, mat: Material) -> MeshInstance3D:
	var key := "box_" + str(size)
	if not _mesh_cache.has(key):
		var mesh := BoxMesh.new()
		mesh.size = size
		_mesh_cache[key] = mesh
	return _mesh_instance(parent, node_name, _mesh_cache[key] as Mesh, at, mat, Vector3.ONE)


func _sphere(parent: Node3D, node_name: String, radius: float, at: Vector3, mat: Material, scale := Vector3.ONE) -> MeshInstance3D:
	var key := "sph_%.3f" % radius
	if not _mesh_cache.has(key):
		var mesh := SphereMesh.new()
		mesh.radius = radius
		mesh.height = radius * 2.0
		mesh.radial_segments = 12
		mesh.rings = 6
		_mesh_cache[key] = mesh
	return _mesh_instance(parent, node_name, _mesh_cache[key] as Mesh, at, mat, scale)


func _capsule(parent: Node3D, node_name: String, radius: float, height: float, at: Vector3, mat: Material) -> MeshInstance3D:
	var key := "cap_%.3f_%.3f" % [radius, height]
	if not _mesh_cache.has(key):
		var mesh := CapsuleMesh.new()
		mesh.radius = radius
		mesh.height = height
		mesh.radial_segments = 10
		mesh.rings = 3
		_mesh_cache[key] = mesh
	return _mesh_instance(parent, node_name, _mesh_cache[key] as Mesh, at, mat, Vector3.ONE)


func _cylinder(parent: Node3D, node_name: String, radius: float, height: float, at: Vector3, mat: Material) -> MeshInstance3D:
	var key := "cyl_%.3f_%.3f" % [radius, height]
	if not _mesh_cache.has(key):
		var mesh := CylinderMesh.new()
		mesh.top_radius = radius
		mesh.bottom_radius = radius
		mesh.height = height
		mesh.radial_segments = 8
		_mesh_cache[key] = mesh
	return _mesh_instance(parent, node_name, _mesh_cache[key] as Mesh, at, mat, Vector3.ONE)


func _mesh_instance(parent: Node3D, node_name: String, mesh: Mesh, at: Vector3, mat: Material, scale: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = mat
	instance.position = at
	instance.scale = scale
	parent.add_child(instance)
	return instance
