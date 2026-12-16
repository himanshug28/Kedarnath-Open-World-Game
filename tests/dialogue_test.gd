extends Node
## Headless test for pilgrim conversation, chanting and audio fallback.
## Run: godot --headless --path . res://tests/dialogue_test.tscn

func _ready() -> void:
	var packed := load("res://scenes/world/world.tscn") as PackedScene
	if packed == null:
		_fail("world scene failed to load")
		return
	var world := packed.instantiate()
	add_child(world)
	for i in 60:
		await get_tree().physics_frame

	var manager: Node = world.get_node("TerrainPrototype/Pilgrims")
	var npcs: Array = manager.get_npcs()
	if npcs.size() < 4:
		_fail("not enough pilgrims (%d)" % npcs.size())
		return
	var npc := npcs[0] as Node3D
	if npc == null:
		_fail("pilgrim node invalid")
		return

	# The interaction ray must be able to reach the pilgrim's Area3D.
	var player := world.get_node("Player")
	var interact_ray := player.get_node("CameraRig/Camera3D/InteractRay") as RayCast3D
	if interact_ray == null or not interact_ray.collide_with_areas:
		_fail("player interaction ray does not collide with areas")
		return
	var area := npc.get_node_or_null("InteractionArea") as Area3D
	if area == null or area.collision_layer != 8:
		_fail("pilgrim interaction area missing or on the wrong layer")
		return
	if str(area.get_interact_prompt()) != "Press E to Talk":
		_fail("unexpected interaction prompt: '%s'" % str(area.get_interact_prompt()))
		return

	var count: int = DialogueManager.count_response_variations()
	if count < 30:
		_fail("expected at least 30 dialogue variations, found %d" % count)
		return

	DialogueManager.open_conversation(npc)
	await get_tree().process_frame
	if not DialogueManager.is_open:
		_fail("conversation did not open")
		return
	if not npc.is_talking():
		_fail("npc did not enter the talk state")
		return
	var options: Array = DialogueManager.get_current_options()
	if options.size() < 5:
		_fail("expected 3 topics + chant + goodbye, got %d options" % options.size())
		return

	var first_id: String = str((options[0] as Dictionary).get("id", ""))
	DialogueManager.select_option(first_id)
	await get_tree().process_frame

	var chant_before: int = ChantManager.chant_count
	DialogueManager.select_option("chant")
	await get_tree().create_timer(1.6).timeout
	if ChantManager.chant_count <= chant_before:
		_fail("chant was not triggered")
		return

	DialogueManager.close_conversation()
	await get_tree().process_frame
	if DialogueManager.is_open:
		_fail("conversation did not close")
		return
	if npc.is_talking():
		_fail("npc still in talk state after closing")
		return

	var start_t: float = float(npc.get("t"))
	for i in 45:
		await get_tree().physics_frame
	var end_t: float = float(npc.get("t"))
	if absf(end_t - start_t) < 0.00001:
		_fail("npc did not resume trekking after the conversation")
		return

	var played: bool = DevotionalAudioManager.play_voice_3d("har_har_mahadev_male", npc.global_position)
	if played:
		_fail("audio reported playing although no recordings are bundled")
		return

	print("[TEST] dialogue variations: %d, chant events: %d, responses: %d" % [count, ChantManager.chant_count, ChantManager.response_count])
	print("[TEST] PASS: pilgrim conversation, chanting and audio fallback work")
	get_tree().quit(0)


func _fail(reason: String) -> void:
	push_error("[TEST] FAIL: " + reason)
	get_tree().quit(1)
