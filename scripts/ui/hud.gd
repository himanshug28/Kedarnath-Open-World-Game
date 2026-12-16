extends CanvasLayer
## In-game HUD: stamina, interaction prompt, notifications and debug info,
## plus the devotional chant UI (prompt near the temple, chant selection
## panel and the chanting subtitle line).

const TempleTextFont = preload("res://assets/fonts/NotoSansDevanagari-Bold.ttf")
const TEMPLE_PROMPT_RADIUS := 50.0

@onready var prompt_label: Label = $Root/InteractionPrompt
@onready var stamina_bar: ProgressBar = $Root/StaminaBar
@onready var debug_label: Label = $Root/DebugLabel
@onready var notification_label: Label = $Root/Notification

var _player: Node = null
var _notification_time := 0.0
var _debug_timer := 0.0
var _interact_prompt := ""
var _near_temple := false
var _chanting_ui := false
var _chant_panel: PanelContainer = null
var _chant_subtitle: Label = null
var _chant_pulse := 0.0
var _temple: Node3D = null


func _ready() -> void:
	prompt_label.text = ""
	prompt_label.visible = false
	notification_label.modulate.a = 0.0
	prompt_label.add_theme_font_override("font", TempleTextFont)
	_build_chant_ui()
	ChantManager.chant_session_changed.connect(_on_chant_session)
	ChantManager.chant_phrase_played.connect(_on_chant_phrase)
	_player = get_tree().get_first_node_in_group("player")
	if _player != null:
		if _player.has_signal("stamina_changed"):
			_player.stamina_changed.connect(_on_stamina_changed)
		if _player.has_signal("interaction_prompt_changed"):
			_player.interaction_prompt_changed.connect(_on_prompt_changed)
		if _player.has_signal("message_shown"):
			_player.message_shown.connect(_on_message)


func _process(delta: float) -> void:
	if _notification_time > 0.0:
		_notification_time = maxf(_notification_time - delta, 0.0)
		notification_label.modulate.a = clampf(_notification_time * 2.0, 0.0, 1.0)

	if _chanting_ui and _chant_subtitle != null:
		_chant_pulse += delta
		_chant_subtitle.modulate.a = 0.85 + sin(_chant_pulse * 2.2) * 0.15

	_debug_timer -= delta
	if _debug_timer <= 0.0:
		_debug_timer = 0.25
		_update_temple_proximity()
		_refresh_prompt()
		var fps := Engine.get_frames_per_second()
		var state := "-"
		var pos := Vector3.ZERO
		if _player is Node3D:
			pos = (_player as Node3D).global_position
		if _player != null:
			var state_value: Variant = _player.get("state")
			if state_value != null:
				state = str(state_value)
		debug_label.text = "FPS %d  |  State %s  |  Pos %.1f, %.1f, %.1f" % [fps, state, pos.x, pos.y, pos.z]


func _on_stamina_changed(current: float, maximum: float) -> void:
	stamina_bar.max_value = maximum
	stamina_bar.value = current


func _on_prompt_changed(prompt: String) -> void:
	_interact_prompt = prompt
	_refresh_prompt()


func _refresh_prompt() -> void:
	var text := ""
	if _chanting_ui:
		text = "[C] Stop Chanting / बंद करें"
	elif _interact_prompt != "":
		text = _interact_prompt
	elif _near_temple:
		text = "[C] Chant / मंत्र जाप करें"
	prompt_label.text = text
	prompt_label.visible = text != ""


func _update_temple_proximity() -> void:
	_near_temple = false
	var temple := _find_temple()
	if temple == null or _player == null or not (_player is Node3D):
		return
	_near_temple = (_player as Node3D).global_position.distance_to(temple.global_position) <= TEMPLE_PROMPT_RADIUS


func _find_temple() -> Node3D:
	if _temple != null and is_instance_valid(_temple):
		return _temple
	var scene := get_tree().current_scene
	if scene != null:
		_temple = scene.get_node_or_null("TerrainPrototype/Surroundings/KedarnathTempleLandmark") as Node3D
	return _temple


# --- Chant UI -------------------------------------------------------------------

func _build_chant_ui() -> void:
	var root := $Root as Control
	_chant_subtitle = Label.new()
	_chant_subtitle.name = "ChantSubtitle"
	_chant_subtitle.anchor_left = 0.5
	_chant_subtitle.anchor_right = 0.5
	_chant_subtitle.anchor_top = 1.0
	_chant_subtitle.anchor_bottom = 1.0
	_chant_subtitle.offset_left = -460.0
	_chant_subtitle.offset_right = 460.0
	_chant_subtitle.offset_top = -478.0
	_chant_subtitle.offset_bottom = -428.0
	_chant_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chant_subtitle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_chant_subtitle.add_theme_font_override("font", TempleTextFont)
	_chant_subtitle.add_theme_font_size_override("font_size", 36)
	_chant_subtitle.add_theme_color_override("font_color", Color(1.0, 0.93, 0.78, 1.0))
	_chant_subtitle.add_theme_color_override("font_outline_color", Color(0.25, 0.05, 0.01, 0.9))
	_chant_subtitle.add_theme_constant_override("outline_size", 8)
	_chant_subtitle.visible = false
	root.add_child(_chant_subtitle)

	_chant_panel = PanelContainer.new()
	_chant_panel.name = "ChantPanel"
	_chant_panel.anchor_left = 0.5
	_chant_panel.anchor_right = 0.5
	_chant_panel.anchor_top = 1.0
	_chant_panel.anchor_bottom = 1.0
	_chant_panel.offset_left = -230.0
	_chant_panel.offset_right = 230.0
	_chant_panel.offset_top = -352.0
	_chant_panel.offset_bottom = -196.0
	_chant_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_chant_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.06, 0.03, 0.82)
	style.border_color = Color(0.90, 0.55, 0.15, 0.95)
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(12.0)
	_chant_panel.add_theme_stylebox_override("panel", style)
	_chant_panel.visible = false
	root.add_child(_chant_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 7)
	_chant_panel.add_child(vbox)

	var title := Label.new()
	title.text = "मंत्र जाप करें"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", TempleTextFont)
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.55, 1.0))
	vbox.add_child(title)

	for i in ChantManager.CHANTS.size():
		var button := Button.new()
		button.text = "%d. %s" % [i + 1, ChantManager.CHANTS[i]]
		button.custom_minimum_size = Vector2(0.0, 40.0)
		button.add_theme_font_override("font", TempleTextFont)
		button.add_theme_font_size_override("font_size", 21)
		button.pressed.connect(_on_chant_option.bind(i))
		vbox.add_child(button)

	var hint := Label.new()
	hint.text = "[1-3] Select  |  [C] Stop"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color(0.9, 0.85, 0.75, 0.9))
	vbox.add_child(hint)


func _on_chant_option(index: int) -> void:
	ChantManager.select_chant(index)


func _on_chant_session(active: bool, text: String) -> void:
	_chanting_ui = active
	if _chant_panel != null:
		_chant_panel.visible = active
	if _chant_subtitle != null:
		_chant_subtitle.visible = active
		if active and text != "":
			_chant_subtitle.text = text
	_refresh_prompt()


func _on_chant_phrase(text: String) -> void:
	if _chant_subtitle == null:
		return
	_chant_subtitle.text = text
	_chant_subtitle.visible = _chanting_ui
	_chant_pulse = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if not _chanting_ui or get_tree().paused or DialogueManager.is_open:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		var index: int = key.physical_keycode - KEY_1
		if index >= 0 and index < ChantManager.CHANTS.size():
			get_viewport().set_input_as_handled()
			ChantManager.select_chant(index)


func _on_message(text: String) -> void:
	notification_label.text = text
	notification_label.modulate.a = 1.0
	_notification_time = 3.5
