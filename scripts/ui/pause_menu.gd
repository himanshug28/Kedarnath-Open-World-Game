extends CanvasLayer
## Pause menu: resume, manual save, return to main menu.
## Runs while the game tree is paused (PROCESS_MODE_ALWAYS).

@onready var root: Control = $Root
@onready var resume_button: Button = $Root/Panel/VBox/ResumeButton
@onready var save_button: Button = $Root/Panel/VBox/SaveButton
@onready var menu_button: Button = $Root/Panel/VBox/MainMenuButton
@onready var save_status: Label = $Root/Panel/VBox/SaveStatus


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	root.visible = false
	resume_button.pressed.connect(_resume)
	save_button.pressed.connect(_save)
	menu_button.pressed.connect(_main_menu)
	var panel := $Root/Panel as PanelContainer
	panel.offset_top -= 80.0
	panel.offset_bottom += 80.0
	_add_volume_slider("Master Volume", "Master")
	_add_volume_slider("Voice (Chant)", "Voice")
	_add_volume_slider("Temple Bells", "TempleBells")


func _add_volume_slider(title: String, bus_name: String) -> void:
	var bus_index := AudioServer.get_bus_index(bus_name)
	if bus_index == -1:
		return
	var vbox := get_node("Root/Panel/VBox") as VBoxContainer
	var label := Label.new()
	label.text = title
	vbox.add_child(label)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.01
	slider.custom_minimum_size = Vector2(0.0, 26.0)
	slider.value = clampf(db_to_linear(AudioServer.get_bus_volume_db(bus_index)), 0.0, 1.0)
	slider.value_changed.connect(func(value: float) -> void:
		AudioServer.set_bus_volume_db(bus_index, linear_to_db(maxf(value, 0.0001))))
	vbox.add_child(slider)


func _process(_delta: float) -> void:
	if DialogueManager.is_open:
		return
	if Input.is_action_just_pressed("pause"):
		if root.visible:
			_resume()
		else:
			_open()


func _open() -> void:
	root.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	save_status.text = ""
	resume_button.grab_focus()


func _resume() -> void:
	root.visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _save() -> void:
	var ok := GameState.save_game()
	save_status.text = "Trek saved." if ok else "Save failed - see log."


func _main_menu() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	GameState.change_scene("res://scenes/ui/main_menu.tscn")
