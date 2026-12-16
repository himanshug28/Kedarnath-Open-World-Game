extends Node
## Headless test for the player devotional chant system (C key):
## toggling starts the Namaste chant session with the first chant, selecting
## options 2/3 switches the text without overlap, moving stops the chant,
## toggling again stops it, and the soft temple bell sound can be generated.
## Voice recordings are not bundled, so this runs in subtitle mode by design.
## Run: godot --headless --path . res://tests/chant_test.tscn

func _ready() -> void:
	var packed := load("res://scenes/world/world.tscn") as PackedScene
	if packed == null:
		_fail("world scene failed to load")
		return
	var world := packed.instantiate()
	add_child(world)
	var player := world.get_node("Player") as CharacterBody3D
	var visual: Node3D = player.get("visual")
	for i in 180:
		await get_tree().physics_frame
	if not player.is_on_floor():
		_fail("player not grounded at test start")
		return

	# Press C once (action press) - chant session must start.
	Input.action_press("chant")
	await get_tree().physics_frame
	Input.action_release("chant")
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not ChantManager.is_player_chanting:
		_fail("chant did not start on C press")
		return
	print("[TEST] chant started: %s" % ChantManager.current_chant_text())
	if ChantManager.current_chant_text() != "हर हर महादेव!":
		_fail("default chant wrong: %s" % ChantManager.current_chant_text())
		return
	if not player.chanting:
		_fail("player chanting flag not set")
		return

	# Namaste pose must engage: both hands brought together at the chest.
	for i in 40:
		await get_tree().physics_frame
	var hand_l := visual.get_node("Hips/Torso/ArmL/Elbow/Hand") as Node3D
	var hand_r := visual.get_node("Hips/Torso/ArmR/Elbow/Hand") as Node3D
	var chest_center: Vector3 = player.global_position + Vector3(0.0, 1.35, 0.0)
	var hand_gap: float = hand_l.global_position.distance_to(hand_r.global_position)
	var hand_lift: float = hand_l.global_position.y - player.global_position.y
	print("[TEST] hands gap %.2f m, left hand height %.2f m" % [hand_gap, hand_lift])
	if hand_gap > 0.30:
		_fail("Namaste hands not together (gap %.2f m)" % hand_gap)
		return
	if hand_l.global_position.distance_to(chest_center) > 0.55:
		_fail("Namaste hands not at chest (dist %.2f m)" % hand_l.global_position.distance_to(chest_center))
		return

	# Switch chants with the selection API (keys 1-3 land here too).
	ChantManager.select_chant(1)
	if ChantManager.current_chant_text() != "जय श्री केदार!":
		_fail("select_chant(1) text wrong: %s" % ChantManager.current_chant_text())
		return
	ChantManager.select_chant(2)
	if ChantManager.current_chant_text() != "ॐ नमः शिवाय।":
		_fail("select_chant(2) text wrong: %s" % ChantManager.current_chant_text())
		return
	if not ChantManager.is_player_chanting:
		_fail("chant stopped during selection switch")
		return
	print("[TEST] chant selection switching works")

	# Moving must stop the chant automatically.
	Input.action_press("move_forward")
	for i in 30:
		await get_tree().physics_frame
	Input.action_release("move_forward")
	if ChantManager.is_player_chanting:
		_fail("chant did not stop when the player moved")
		return
	print("[TEST] movement stopped the chant")

	# C toggles on again (keeping the last selection), C again stops.
	ChantManager.toggle_player_chant()
	await get_tree().physics_frame
	if not ChantManager.is_player_chanting:
		_fail("chant did not restart on toggle")
		return
	if ChantManager.current_chant_text() != "ॐ नमः शिवाय।":
		_fail("restarted chant lost selection: %s" % ChantManager.current_chant_text())
		return
	ChantManager.toggle_player_chant()
	await get_tree().physics_frame
	if ChantManager.is_player_chanting or player.chanting:
		_fail("chant did not stop on second toggle")
		return
	print("[TEST] C toggle start/stop works")

	# Soft temple bell: generated fallback must produce a playable stream.
	var bell_ok: bool = DevotionalAudioManager.play_soft_bell_3d(player.global_position + Vector3(0.0, 3.0, 0.0), -10.0)
	if not bell_ok:
		_fail("soft temple bell failed to play")
		return

	# Let the soft bell finish so no player is alive at exit.
	for i in 240:
		await get_tree().physics_frame
	print("[TEST] PASS: player chant toggle, selection, Namaste pose and bell work")
	get_tree().quit(0)


func _fail(reason: String) -> void:
	push_error("[TEST] FAIL: " + reason)
	get_tree().quit(1)
