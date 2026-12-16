extends CanvasLayer
## Immersive conversation panel for pilgrim dialogue.
## Listens to DialogueManager signals and renders NPC lines and player options.

const CHARS_PER_SECOND := 55.0

@onready var root: Control = $Root
@onready var name_label: Label = $Root/Panel/Margin/VBox/Header/NameLabel
@onready var close_button: Button = $Root/Panel/Margin/VBox/Header/CloseButton
@onready var npc_text: Label = $Root/Panel/Margin/VBox/NpcText
@onready var options_box: VBoxContainer = $Root/Panel/Margin/VBox/Options
@onready var hint_label: Label = $Root/Panel/Margin/VBox/Hint

var _option_buttons: Array[Button] = []
var _input_cooldown := 0.0
var _typing := false
var _full_text := ""
var _visible_chars := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	root.visible = false
	close_button.pressed.connect(DialogueManager.close_conversation)
	DialogueManager.conversation_started.connect(_on_conversation_started)
	DialogueManager.conversation_ended.connect(_on_conversation_ended)
	DialogueManager.npc_line_changed.connect(_on_npc_line)
	DialogueManager.options_changed.connect(_on_options_changed)


func _process(delta: float) -> void:
	_input_cooldown = maxf(_input_cooldown - delta, 0.0)
	if _typing:
		_visible_chars += delta * CHARS_PER_SECOND
		npc_text.visible_characters = int(_visible_chars)
		if _visible_chars >= float(_full_text.length()):
			_typing = false
			npc_text.visible_characters = -1


func _unhandled_input(event: InputEvent) -> void:
	if not root.visible or _input_cooldown > 0.0:
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		DialogueManager.close_conversation()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var index: int = (event as InputEventKey).physical_keycode - KEY_1
		if index >= 0 and index < _option_buttons.size():
			get_viewport().set_input_as_handled()
			_option_buttons[index].pressed.emit()


func _on_conversation_started(npc: Node3D) -> void:
	root.visible = true
	_input_cooldown = 0.3
	var display: Variant = npc.get("display_name")
	name_label.text = str(display) if display is String and str(display) != "" else "Pilgrim"


func _on_conversation_ended(_npc: Node3D) -> void:
	root.visible = false
	_typing = false
	_option_buttons.clear()


func _on_npc_line(_speaker: String, text: String) -> void:
	npc_text.text = text
	npc_text.visible_characters = 0
	_full_text = text
	_visible_chars = 0.0
	_typing = true


func _on_options_changed(options: Array[Dictionary]) -> void:
	for child in options_box.get_children():
		child.queue_free()
	_option_buttons.clear()
	var index := 1
	for option in options:
		var button := Button.new()
		button.text = "%d. %s" % [index, str(option.get("label", ""))]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size = Vector2(0, 42)
		button.add_theme_font_size_override("font_size", 18)
		var option_id := str(option.get("id", ""))
		button.pressed.connect(_on_option_pressed.bind(option_id))
		options_box.add_child(button)
		_option_buttons.append(button)
		index += 1
	if not _option_buttons.is_empty():
		_option_buttons[0].grab_focus()


func _on_option_pressed(option_id: String) -> void:
	# Deferred: the button that emitted the signal is freed when options refresh.
	DialogueManager.select_option.call_deferred(option_id)
