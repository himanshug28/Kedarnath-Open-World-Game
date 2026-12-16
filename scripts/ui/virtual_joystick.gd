extends Control
## Analog virtual joystick for Android. Emits a normalized Vector2
## (x right, y down - same convention as Input.get_vector).
## Works with multi-touch; optionally drivable by the mouse for desktop testing.

signal vector_changed(value: Vector2)

@export var radius := 90.0
@export var knob_radius := 34.0
@export var dead_zone := 0.15
@export var use_mouse_for_testing := false

var _touch_index := -1
var _mouse_active := false
var _center := Vector2.ZERO
var _knob := Vector2.ZERO
var _value := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(_recenter)
	_recenter()


func _recenter() -> void:
	_center = size * 0.5
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _touch_index == -1:
			_touch_index = event.index
			_set_from_position(event.position)
			accept_event()
		elif not event.pressed and event.index == _touch_index:
			_touch_index = -1
			_release()
			accept_event()
	elif event is InputEventScreenDrag and event.index == _touch_index:
		_set_from_position(event.position)
		accept_event()
	elif use_mouse_for_testing:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			_mouse_active = event.pressed
			if event.pressed:
				_set_from_position(event.position)
			else:
				_release()
			accept_event()
		elif event is InputEventMouseMotion and _mouse_active:
			_set_from_position(event.position)
			accept_event()


func _set_from_position(position: Vector2) -> void:
	var clamped := (position - _center).limit_length(radius)
	_knob = clamped
	var value := clamped / radius
	var length := value.length()
	if length < dead_zone:
		value = Vector2.ZERO
	else:
		value = value.normalized() * ((length - dead_zone) / (1.0 - dead_zone))
	_value = value
	vector_changed.emit(_value)
	queue_redraw()


func _release() -> void:
	_knob = Vector2.ZERO
	_value = Vector2.ZERO
	vector_changed.emit(_value)
	queue_redraw()


func _draw() -> void:
	draw_circle(_center, radius, Color(0.04, 0.06, 0.08, 0.30))
	draw_arc(_center, radius, 0.0, TAU, 64, Color(1.0, 1.0, 1.0, 0.30), 2.0, true)
	draw_circle(_center + _knob, knob_radius, Color(0.88, 0.91, 0.95, 0.35))
	draw_arc(_center + _knob, knob_radius, 0.0, TAU, 48, Color(1.0, 1.0, 1.0, 0.65), 2.0, true)
