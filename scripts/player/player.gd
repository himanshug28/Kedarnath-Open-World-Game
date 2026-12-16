class_name Player
extends CharacterBody3D
## Third-person Himalayan trekker controller.
## Milestone 2: camera-relative walking/running/sprinting, jumping with
## coyote time + jump buffering, basic wall climbing, stamina and interaction.

signal stamina_changed(current: float, maximum: float)
signal interaction_prompt_changed(prompt: String)
signal message_shown(text: String)
signal state_changed(new_state: State)

enum State { IDLE, WALK, RUN, SPRINT, JUMP, FALL, CLIMB, CHANT }

@export_group("Locomotion")
@export var walk_speed := 3.2
@export var run_speed := 5.4
@export var sprint_speed := 7.4
@export var ground_acceleration := 14.0
@export var ground_deceleration := 18.0
@export var air_acceleration := 4.0
@export var turn_speed := 12.0
@export var jump_velocity := 5.4
@export var gravity_scale := 1.7
@export var coyote_time := 0.12
@export var jump_buffer_time := 0.12

@export_group("Stamina")
@export var max_stamina := 100.0
@export var sprint_drain_per_second := 14.0
@export var climb_drain_per_second := 10.0
@export var stamina_regen_per_second := 16.0
@export var stamina_regen_delay := 0.8

@export_group("Climbing")
@export var climb_speed := 2.0
@export var climbable_group := "climbable"

@export_group("Interaction")
@export var interaction_distance := 3.0
@export var interactable_mask: int = 8  ## Physics layer 4 = "Interactables"

var state: State = State.IDLE
var stamina: float = 100.0
## True while a devotional chant session is active (driven by ChantManager).
var chanting := false
## True after footwear has been removed at the temple entrance. The temple
## interaction script owns the flow; this flag is the single source of truth.
var barefoot := false

var _gravity: float = 9.8
var _coyote := 0.0
var _jump_buffer := 0.0
var _stamina_regen_timer := 0.0
var _climb_normal := Vector3.ZERO
var _current_interactable: Node = null
var _sprinting := false

@onready var visual: Node3D = $TrekkerVisual
@onready var camera_rig: Node3D = $CameraRig
@onready var interact_ray: RayCast3D = $CameraRig/Camera3D/InteractRay


func _ready() -> void:
	add_to_group("player")
	_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	stamina = max_stamina
	interact_ray.target_position = Vector3(0, 0, -interaction_distance)
	interact_ray.collision_mask = interactable_mask
	interact_ray.collide_with_areas = true
	interact_ray.enabled = true
	stamina_changed.emit(stamina, max_stamina)
	ChantManager.chant_session_changed.connect(_on_chant_session_changed)


func _physics_process(delta: float) -> void:
	_update_timers(delta)
	_handle_chant_input()
	if chanting:
		_process_chant(delta)
	elif state == State.CLIMB:
		_process_climb(delta)
	else:
		_process_locomotion(delta)
	_update_stamina(delta)
	_update_state()
	_update_interaction()
	visual.update_animation(delta, _horizontal_speed(), is_on_floor(), state == State.CLIMB, _sprinting, chanting)


# --- Movement -----------------------------------------------------------------

func _process_locomotion(delta: float) -> void:
	var input := _get_move_input()
	var wish_dir := _camera_relative_direction(input)

	if not is_on_floor():
		velocity.y -= _gravity * gravity_scale * delta

	var sprinting := Input.is_action_pressed("sprint") and stamina > 0.0
	_sprinting = false
	var target_speed := walk_speed
	if wish_dir != Vector3.ZERO:
		if sprinting:
			target_speed = sprint_speed
			_sprinting = is_on_floor()
		elif input.length() > 0.6:
			target_speed = run_speed

	var target := wish_dir * target_speed
	var accel := ground_acceleration if is_on_floor() else air_acceleration
	if wish_dir == Vector3.ZERO:
		accel = ground_deceleration if is_on_floor() else air_acceleration * 0.4
	var planar := Vector3(velocity.x, 0.0, velocity.z).move_toward(target, accel * delta)
	velocity.x = planar.x
	velocity.z = planar.z

	if _jump_buffer > 0.0 and (is_on_floor() or _coyote > 0.0):
		velocity.y = jump_velocity
		_jump_buffer = 0.0
		_coyote = 0.0

	move_and_slide()
	_check_climb_start(input)
	_rotate_visual(delta, wish_dir)


# --- Chanting ---------------------------------------------------------------------

func _handle_chant_input() -> void:
	# C key (and the touch Chant button, which presses the same action)
	# toggles the chant session. Blocked while a conversation is open.
	if Input.is_action_just_pressed("chant") and not DialogueManager.is_open:
		ChantManager.toggle_player_chant()


func _on_chant_session_changed(active: bool, _text: String) -> void:
	chanting = active


func _process_chant(delta: float) -> void:
	# Standing still in Namaste. Any move input or jump stops the chant.
	var input := _get_move_input()
	if input.length() > 0.2 or Input.is_action_just_pressed("jump"):
		ChantManager.stop_player_chant()
		chanting = false
		_process_locomotion(delta)
		return
	if not is_on_floor():
		velocity.y -= _gravity * gravity_scale * delta
	else:
		velocity.y = 0.0
	var planar := Vector3(velocity.x, 0.0, velocity.z).move_toward(Vector3.ZERO, ground_deceleration * delta)
	velocity.x = planar.x
	velocity.z = planar.z
	move_and_slide()


func _process_climb(delta: float) -> void:
	var input := _get_move_input()
	if Input.is_action_just_pressed("jump"):
		_exit_climb(Vector3.UP * jump_velocity * 0.8 + _climb_normal * 2.5)
		return
	if input.y > 0.8 or stamina <= 0.0:
		_exit_climb(_climb_normal * 1.5)
		return

	var right := Vector3.UP.cross(_climb_normal).normalized()
	var move := right * input.x + Vector3.UP * (-input.y)
	velocity = move * climb_speed - _climb_normal * 0.5
	move_and_slide()

	# Stay in climb only while touching a climbable surface.
	var still_climbable := false
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		var collider := collision.get_collider()
		if collider is Node and (collider as Node).is_in_group(climbable_group):
			still_climbable = true
			_climb_normal = collision.get_normal()
			break
	if not still_climbable:
		_exit_climb(_climb_normal * 1.0)


func _check_climb_start(input: Vector2) -> void:
	if input.y > -0.5 or stamina <= 0.0 or not is_on_wall():
		return
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		var collider := collision.get_collider()
		if collider is Node and (collider as Node).is_in_group(climbable_group):
			_climb_normal = collision.get_normal()
			state = State.CLIMB
			state_changed.emit(state)
			velocity = Vector3.ZERO
			return


func _exit_climb(impulse: Vector3) -> void:
	state = State.FALL
	velocity = impulse
	state_changed.emit(state)


func _update_timers(delta: float) -> void:
	if is_on_floor():
		_coyote = coyote_time
	else:
		_coyote = maxf(_coyote - delta, 0.0)
	if Input.is_action_just_pressed("jump"):
		_jump_buffer = jump_buffer_time
	else:
		_jump_buffer = maxf(_jump_buffer - delta, 0.0)


func _update_stamina(delta: float) -> void:
	var draining := false
	if state == State.SPRINT and _horizontal_speed() > 0.5:
		draining = true
		stamina = maxf(stamina - sprint_drain_per_second * delta, 0.0)
	elif state == State.CLIMB:
		draining = true
		stamina = maxf(stamina - climb_drain_per_second * delta, 0.0)

	if draining:
		_stamina_regen_timer = stamina_regen_delay
	else:
		_stamina_regen_timer = maxf(_stamina_regen_timer - delta, 0.0)
		if _stamina_regen_timer <= 0.0:
			stamina = minf(stamina + stamina_regen_per_second * delta, max_stamina)
	stamina_changed.emit(stamina, max_stamina)


func _update_state() -> void:
	if state == State.CLIMB:
		return
	var new_state := state
	var speed := _horizontal_speed()
	if chanting and is_on_floor():
		new_state = State.CHANT
	elif not is_on_floor():
		new_state = State.JUMP if velocity.y > 0.5 else State.FALL
	elif speed < 0.15:
		new_state = State.IDLE
	elif _sprinting:
		new_state = State.SPRINT
	elif speed > walk_speed + 0.4:
		new_state = State.RUN
	else:
		new_state = State.WALK
	if new_state != state:
		state = new_state
		state_changed.emit(state)


func _rotate_visual(delta: float, wish_dir: Vector3) -> void:
	if wish_dir == Vector3.ZERO:
		return
	var target_yaw := atan2(-wish_dir.x, -wish_dir.z)
	visual.rotation.y = lerp_angle(visual.rotation.y, target_yaw, clampf(turn_speed * delta, 0.0, 1.0))


func _get_move_input() -> Vector2:
	var value := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if TouchBridge.move_vector.length() > 0.1:
		value = TouchBridge.move_vector
	return value


func _camera_relative_direction(input: Vector2) -> Vector3:
	var yaw_basis: Basis = camera_rig.get_yaw_basis()
	var dir := yaw_basis * Vector3(input.x, 0.0, input.y)
	dir.y = 0.0
	return dir.normalized() if dir.length() > 0.001 else Vector3.ZERO


func _horizontal_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


# --- Interaction ----------------------------------------------------------------

func _update_interaction() -> void:
	var target: Node = null
	if interact_ray.is_colliding():
		var collider := interact_ray.get_collider()
		if collider is Node and (collider as Node).is_in_group("interactable"):
			target = collider
	if target != _current_interactable:
		_current_interactable = target
		var prompt := ""
		if target != null and target.has_method("get_interact_prompt"):
			prompt = str(target.get_interact_prompt())
		interaction_prompt_changed.emit(prompt)
	if _current_interactable != null and Input.is_action_just_pressed("interact"):
		if _current_interactable.has_method("interact"):
			_current_interactable.interact(self)


## Swap the worn shoes for bare feet (or back) on the character model.
func set_barefoot(value: bool) -> void:
	barefoot = value
	if visual != null and visual.has_method("set_barefoot"):
		visual.set_barefoot(value)


## Drive the HUD interaction prompt from an external system (temple zones).
func show_interaction_prompt(text: String) -> void:
	interaction_prompt_changed.emit(text)


## Show a short message through the HUD (used by signs, NPCs, pickups...).
func notify(text: String) -> void:
	message_shown.emit(text)
