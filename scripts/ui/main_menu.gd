extends Control
## Main menu: New Game / Continue / Quit. Continue is disabled when no save exists.

@onready var continue_button: Button = $Root/MenuPanel/ContinueButton
@onready var new_game_button: Button = $Root/MenuPanel/NewGameButton
@onready var quit_button: Button = $Root/MenuPanel/QuitButton


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	continue_button.disabled = not GameState.has_save()
	new_game_button.pressed.connect(_on_new_game)
	continue_button.pressed.connect(_on_continue)
	quit_button.pressed.connect(_on_quit)
	quit_button.visible = not OS.has_feature("mobile")
	if continue_button.disabled:
		new_game_button.grab_focus()
	else:
		continue_button.grab_focus()


func _on_new_game() -> void:
	GameState.new_game()


func _on_continue() -> void:
	GameState.continue_game()


func _on_quit() -> void:
	get_tree().quit()
