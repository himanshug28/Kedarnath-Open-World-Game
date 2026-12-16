extends Node3D
## Procedurally built low-poly trekker mannequin with simple procedural
## walk / run / sprint / jump / climb animation.
##
## This is a deliberate stand-in for the final Blender character
## (Milestone 9). It exists so Milestone 2 is actually playable, and it is
## fully replaceable: nothing outside this script depends on its meshes.

const HIP_HEIGHT := 0.98

var _hips: Node3D
var _torso: Node3D
var _head: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _knee_l: Node3D
var _knee_r: Node3D
var _elbow_l: Node3D
var _elbow_r: Node3D
var _chant_time := 0.0
var _shoe_l: MeshInstance3D
var _shoe_r: MeshInstance3D
var _foot_l: MeshInstance3D
var _foot_r: MeshInstance3D
var _footwear_anim := -1.0

var _torso_base_y := 0.0
var _phase := 0.0
var _climb_phase := 0.0
var _amp := 0.0
var _idle_time := 0.0
var _mat_cache := {}


func _ready() -> void:
	_build()


# --- Construction ---------------------------------------------------------------

func _build() -> void:
	var skin := _material(Color(0.62, 0.44, 0.32), 0.65)
	var jacket := _material(Color(0.5, 0.14, 0.08), 0.85)
	var pants := _material(Color(0.11, 0.12, 0.14), 0.9)
	var shoes := _material(Color(0.05, 0.045, 0.04), 0.75)
	var backpack := _material(Color(0.15, 0.2, 0.13), 0.9)
	var beanie := _material(Color(0.72, 0.5, 0.12), 0.95)
	var strap := _material(Color(0.09, 0.1, 0.11), 0.8)

	_hips = Node3D.new()
	_hips.name = "Hips"
	_hips.position.y = HIP_HEIGHT
	add_child(_hips)
	_box(_hips, "Pelvis", Vector3(0.3, 0.18, 0.2), Vector3.ZERO, pants)

	_torso = Node3D.new()
	_torso.name = "Torso"
	_torso.position.y = 0.1
	_hips.add_child(_torso)
	_torso_base_y = _torso.position.y
	_box(_torso, "Chest", Vector3(0.37, 0.42, 0.24), Vector3(0, 0.21, 0), jacket)
	_box(_torso, "JacketHem", Vector3(0.32, 0.1, 0.22), Vector3(0, -0.02, 0), jacket)

	# Head + beanie
	_head = Node3D.new()
	_head.name = "Head"
	_head.position.y = 0.46
	_torso.add_child(_head)
	_capsule(_head, "Neck", 0.055, 0.1, Vector3(0, 0.03, 0), skin)
	_sphere(_head, "Head", 0.115, Vector3(0, 0.13, 0), skin, Vector3(1, 1.15, 1))
	_sphere(_head, "Beanie", 0.125, Vector3(0, 0.2, 0.005), beanie, Vector3(1, 0.72, 1))
	_box(_head, "FaceShadow", Vector3(0.13, 0.03, 0.03), Vector3(0, 0.19, -0.105), strap)

	# Arms
	_arm_l = _limb_root(_torso, "ArmL", Vector3(-0.235, 0.38, 0))
	_arm_r = _limb_root(_torso, "ArmR", Vector3(0.235, 0.38, 0))
	for arm in [_arm_l, _arm_r]:
		_capsule(arm, "UpperArm", 0.06, 0.3, Vector3(0, -0.15, 0), jacket)
		var elbow := Node3D.new()
		elbow.name = "Elbow"
		elbow.position.y = -0.3
		arm.add_child(elbow)
		_capsule(elbow, "Forearm", 0.052, 0.27, Vector3(0, -0.135, 0), jacket)
		_sphere(elbow, "Hand", 0.055, Vector3(0, -0.29, 0), skin)
		if arm == _arm_l:
			_elbow_l = elbow
		else:
			_elbow_r = elbow

	# Backpack + straps
	var pack := Node3D.new()
	pack.name = "Backpack"
	pack.position = Vector3(0, 0.2, 0.17)
	_torso.add_child(pack)
	_box(pack, "PackBody", Vector3(0.3, 0.4, 0.17), Vector3.ZERO, backpack)
	_box(pack, "PackLid", Vector3(0.28, 0.12, 0.18), Vector3(0, 0.22, 0.005), backpack)
	_cylinder(pack, "RolledMat", 0.055, 0.32, Vector3(0, 0.31, 0), beanie, Vector3(0, 0, 90))
	_box(pack, "PocketL", Vector3(0.06, 0.2, 0.12), Vector3(-0.18, -0.04, 0.02), backpack)
	_box(pack, "PocketR", Vector3(0.06, 0.2, 0.12), Vector3(0.18, -0.04, 0.02), backpack)
	for side in [-1, 1]:
		_box(_torso, "Strap%s" % side, Vector3(0.05, 0.34, 0.025), Vector3(0.11 * side, 0.22, -0.125), strap)

	# Legs
	_leg_l = _limb_root(_hips, "LegL", Vector3(-0.1, -0.06, 0))
	_leg_r = _limb_root(_hips, "LegR", Vector3(0.1, -0.06, 0))
	for leg in [_leg_l, _leg_r]:
		_capsule(leg, "Thigh", 0.075, 0.42, Vector3(0, -0.21, 0), pants)
		var knee := Node3D.new()
		knee.name = "Knee"
		knee.position.y = -0.43
		leg.add_child(knee)
		_capsule(knee, "Shin", 0.062, 0.4, Vector3(0, -0.2, 0), pants)
		var shoe := _box(knee, "Shoe", Vector3(0.13, 0.1, 0.27), Vector3(0, -0.42, -0.05), shoes)
		var foot := _box(knee, "BareFoot", Vector3(0.11, 0.055, 0.25), Vector3(0, -0.445, -0.05), skin)
		foot.visible = false
		if leg == _leg_l:
			_knee_l = knee
			_shoe_l = shoe
			_foot_l = foot
		else:
			_knee_r = knee
			_shoe_r = shoe
			_foot_r = foot


func _limb_root(parent: Node3D, node_name: String, at: Vector3) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = node_name
	pivot.position = at
	parent.add_child(pivot)
	return pivot


func _material(color: Color, roughness: float) -> StandardMaterial3D:
	var key := "%s_%.2f" % [color.to_html(), roughness]
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = 0.0
	_mat_cache[key] = mat
	return mat


func _box(parent: Node3D, node_name: String, size: Vector3, at: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _mesh_instance(parent, node_name, mesh, at, mat, Vector3.ONE)


func _sphere(parent: Node3D, node_name: String, radius: float, at: Vector3, mat: Material, scale := Vector3.ONE) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 16
	mesh.rings = 8
	return _mesh_instance(parent, node_name, mesh, at, mat, scale)


func _capsule(parent: Node3D, node_name: String, radius: float, height: float, at: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	mesh.rings = 4
	return _mesh_instance(parent, node_name, mesh, at, mat, Vector3.ONE)


func _cylinder(parent: Node3D, node_name: String, radius: float, height: float, at: Vector3, mat: Material, rot_degrees := Vector3.ZERO) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	var node := _mesh_instance(parent, node_name, mesh, at, mat, Vector3.ONE)
	node.rotation_degrees = rot_degrees
	return node


func _mesh_instance(parent: Node3D, node_name: String, mesh: Mesh, at: Vector3, mat: Material, scale: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = mat
	instance.position = at
	instance.scale = scale
	parent.add_child(instance)
	return instance


# --- Animation -------------------------------------------------------------------

## Called every physics tick by the player.
## `speed` is horizontal m/s; `grounded`, `climbing`, `sprinting` describe
## state; `chanting` requests the folded-hands Namaste pose while grounded.
func update_animation(delta: float, speed: float, grounded: bool, climbing: bool, sprinting: bool, chanting := false) -> void:
	if climbing:
		_animate_climb(delta)
		return
	if not grounded:
		_animate_air(delta)
		return
	if _footwear_anim >= 0.0:
		_animate_footwear(delta)
		return
	if chanting:
		_animate_chant(delta)
		return
	_animate_ground(delta, speed, sprinting)


## Show bare feet instead of shoes (or restore the shoes).
func set_barefoot(bare: bool) -> void:
	if _shoe_l != null:
		_shoe_l.visible = not bare
	if _shoe_r != null:
		_shoe_r.visible = not bare
	if _foot_l != null:
		_foot_l.visible = bare
	if _foot_r != null:
		_foot_r.visible = bare


## Play the bend-down animation used when removing or wearing footwear.
func play_footwear_animation() -> void:
	_footwear_anim = 0.0


func _animate_footwear(delta: float) -> void:
	_footwear_anim += delta / 1.15
	var progress: float = clampf(_footwear_anim, 0.0, 1.0)
	var bend: float = sin(progress * PI)
	var t: float = clampf(delta * 9.0, 0.0, 1.0)
	_hips.position.y = lerpf(_hips.position.y, HIP_HEIGHT - 0.34 * bend, t)
	_torso.rotation.x = lerpf(_torso.rotation.x, -0.78 * bend, t)
	_head.rotation.x = lerpf(_head.rotation.x, -0.35 * bend, t)
	_arm_l.rotation.x = lerpf(_arm_l.rotation.x, 0.55 * bend, t)
	_arm_r.rotation.x = lerpf(_arm_r.rotation.x, 0.55 * bend, t)
	_arm_l.rotation.z = lerpf(_arm_l.rotation.z, 0.15 * bend, t)
	_arm_r.rotation.z = lerpf(_arm_r.rotation.z, -0.15 * bend, t)
	_leg_l.rotation.x = lerpf(_leg_l.rotation.x, -0.55 * bend, t)
	_leg_r.rotation.x = lerpf(_leg_r.rotation.x, -0.55 * bend, t)
	_knee_l.rotation.x = lerpf(_knee_l.rotation.x, 1.05 * bend, t)
	_knee_r.rotation.x = lerpf(_knee_r.rotation.x, 1.05 * bend, t)
	if progress >= 1.0:
		_footwear_anim = -1.0
		_hips.position.y = HIP_HEIGHT


## Namaste pose for chanting: palms together at the chest, elbows bent,
## head and torso gently bowed in a slow peaceful rhythm. The model's front
## is -Z, so positive X rotations raise the arms forward.
func _animate_chant(delta: float) -> void:
	_chant_time += delta
	var t: float = clampf(delta * 7.0, 0.0, 1.0)
	var bow: float = sin(_chant_time * 1.5) * 0.5 + 0.5
	# Pose by target directions in torso space: elbows low and slightly out,
	# forearms rising inward so the palms meet at the chest.
	var down := Vector3(0.0, -1.0, 0.0)
	var upper_l := Basis(Quaternion(down, Vector3(-0.16, -0.90, -0.40).normalized()))
	var fore_l := Basis(Quaternion(down, Vector3(0.65, 0.74, -0.33).normalized()))
	var upper_r := Basis(Quaternion(down, Vector3(0.16, -0.90, -0.40).normalized()))
	var fore_r := Basis(Quaternion(down, Vector3(-0.65, 0.74, -0.33).normalized()))
	_arm_l.basis = _arm_l.basis.slerp(upper_l, t)
	_arm_r.basis = _arm_r.basis.slerp(upper_r, t)
	_elbow_l.basis = _elbow_l.basis.slerp(upper_l.inverse() * fore_l, t)
	_elbow_r.basis = _elbow_r.basis.slerp(upper_r.inverse() * fore_r, t)
	_leg_l.rotation.x = lerpf(_leg_l.rotation.x, 0.0, t)
	_leg_r.rotation.x = lerpf(_leg_r.rotation.x, 0.0, t)
	_knee_l.rotation.x = lerpf(_knee_l.rotation.x, 0.0, t)
	_knee_r.rotation.x = lerpf(_knee_r.rotation.x, 0.0, t)
	_torso.rotation.x = lerpf(_torso.rotation.x, -0.16 - bow * 0.045, t)
	_torso.position.y = lerpf(_torso.position.y, _torso_base_y, t)
	_head.rotation.x = lerpf(_head.rotation.x, -0.20 - bow * 0.035, t)
	_head.rotation.y = lerpf(_head.rotation.y, 0.0, t)
	_idle_time += delta


func _animate_ground(delta: float, speed: float, sprinting: bool) -> void:
	var target_amp := 0.0
	if speed > 0.1:
		target_amp = clampf(speed / 6.0, 0.3, 1.0) * 0.72
		_phase += delta * (2.6 + speed * 1.5)
	_amp = lerpf(_amp, target_amp, clampf(delta * 9.0, 0.0, 1.0))

	var swing := sin(_phase) * _amp
	_leg_l.rotation.x = swing
	_leg_r.rotation.x = -swing
	_knee_l.rotation.x = -maxf(0.0, cos(_phase)) * _amp * 1.3
	_knee_r.rotation.x = -maxf(0.0, cos(_phase + PI)) * _amp * 1.3
	_arm_l.rotation.x = -swing * 0.85
	_arm_r.rotation.x = swing * 0.85
	_arm_l.rotation.z = lerpf(_arm_l.rotation.z, 0.0, clampf(delta * 8.0, 0.0, 1.0))
	_arm_r.rotation.z = lerpf(_arm_r.rotation.z, 0.0, clampf(delta * 8.0, 0.0, 1.0))

	var lean := -0.05 - (0.12 if sprinting else 0.0)
	_torso.rotation.x = lerpf(_torso.rotation.x, lean, clampf(delta * 6.0, 0.0, 1.0))
	_torso.position.y = _torso_base_y + absf(sin(_phase * 2.0)) * 0.025 * _amp
	_idle_time += delta
	_head.rotation.x = sin(_idle_time * 1.2) * 0.03


func _animate_air(delta: float) -> void:
	var t := clampf(delta * 8.0, 0.0, 1.0)
	_leg_l.rotation.x = lerpf(_leg_l.rotation.x, 0.55, t)
	_leg_r.rotation.x = lerpf(_leg_r.rotation.x, -0.25, t)
	_knee_l.rotation.x = lerpf(_knee_l.rotation.x, -1.1, t)
	_knee_r.rotation.x = lerpf(_knee_r.rotation.x, -0.35, t)
	_arm_l.rotation.x = lerpf(_arm_l.rotation.x, -0.9, t)
	_arm_r.rotation.x = lerpf(_arm_r.rotation.x, -0.9, t)
	_arm_l.rotation.z = lerpf(_arm_l.rotation.z, 0.5, t)
	_arm_r.rotation.z = lerpf(_arm_r.rotation.z, -0.5, t)
	_torso.rotation.x = lerpf(_torso.rotation.x, -0.08, t)


func _animate_climb(delta: float) -> void:
	_climb_phase += delta * 4.0
	var s := sin(_climb_phase)
	var t := clampf(delta * 8.0, 0.0, 1.0)
	_arm_l.rotation.x = lerpf(_arm_l.rotation.x, -2.5 + s * 0.4, t)
	_arm_r.rotation.x = lerpf(_arm_r.rotation.x, -2.5 - s * 0.4, t)
	_arm_l.rotation.z = lerpf(_arm_l.rotation.z, 0.15, t)
	_arm_r.rotation.z = lerpf(_arm_r.rotation.z, -0.15, t)
	_leg_l.rotation.x = lerpf(_leg_l.rotation.x, 0.5 + s * 0.3, t)
	_leg_r.rotation.x = lerpf(_leg_r.rotation.x, 0.5 - s * 0.3, t)
	_knee_l.rotation.x = lerpf(_knee_l.rotation.x, -0.9, t)
	_knee_r.rotation.x = lerpf(_knee_r.rotation.x, -0.9, t)
	_torso.rotation.x = lerpf(_torso.rotation.x, 0.15, t)
