extends CanvasLayer
## On-screen controls for Android: virtual joystick, camera drag area and
## action buttons (jump, sprint, interact, chant, pause).
##
## Hidden on desktop unless the game is launched with the `--touch` flag,
## which is useful for testing the layout with a mouse in the editor/PC.

@onready var root: Control = $Root
@onready var joystick: Control = $Root/Joystick
@onready var camera_area: Control = $Root/CameraDragArea
@onready var jump_button: Button = $Root/Buttons/JumpButton
@onready var sprint_button: Button = $Root/Buttons/SprintButton
@onready var interact_button: Button = $Root/Buttons/InteractButton
@onready var chant_button: Button = $Root/Buttons/ChantButton
@onready var pause_button: Button = $Root/Buttons/PauseButton

var _camera_touch := -1
var _mouse_dragging := false


func _ready() -> void:
	var is_mobile := OS.has_feature("mobile")
	var args := OS.get_cmdline_args()
	args.append_array(OS.get_cmdline_user_args())
	var force_touch: bool = is_mobile or DisplayServer.is_touchscreen_available() or ("--touch" in args)
	root.visible = force_touch
	if not force_touch:
		return
	joystick.use_mouse_for_testing = not is_mobile
	joystick.vector_changed.connect(_on_joystick)
	camera_area.gui_input.connect(_on_camera_input)
	_bind_hold(jump_button, "jump")
	_bind_hold(sprint_button, "sprint")
	_bind_hold(interact_button, "interact")
	_bind_hold(chant_button, "chant")
	_bind_hold(pause_button, "pause")


func _bind_hold(button: Button, action: String) -> void:
	button.button_down.connect(func() -> void: Input.action_press(action))
	button.button_up.connect(func() -> void: Input.action_release(action))


func _on_joystick(value: Vector2) -> void:
	TouchBridge.move_vector = value


func _on_camera_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _camera_touch == -1:
			_camera_touch = event.index
		elif not event.pressed and event.index == _camera_touch:
			_camera_touch = -1
		camera_area.accept_event()
	elif event is InputEventScreenDrag and event.index == _camera_touch:
		TouchBridge.push_camera_delta(event.relative)
		camera_area.accept_event()
	elif not OS.has_feature("mobile"):
		# Desktop testing with --touch: drag with the left mouse button.
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			_mouse_dragging = event.pressed
			camera_area.accept_event()
		elif event is InputEventMouseMotion and _mouse_dragging:
			TouchBridge.push_camera_delta(event.relative)
			camera_area.accept_event()
