extends Node
## Headless test for the pilgrim crowd: spawns the world, checks that pilgrims
## exist, move along the trail, stay on the ground, and that the trail profile
## is continuous. Run: godot --headless --path . res://tests/pilgrims_test.tscn

func _ready() -> void:
	var packed := load("res://scenes/world/world.tscn") as PackedScene
	if packed == null:
		_fail("world scene failed to load")
		return
	var world := packed.instantiate()
	add_child(world)
	var manager: Node = world.get_node("TerrainPrototype/Pilgrims")
	if manager == null:
		_fail("pilgrim manager missing")
		return

	for i in 90:
		await get_tree().physics_frame

	var npcs: Array = manager.get_npcs()
	if npcs.size() < 4:
		_fail("too few pilgrims spawned (%d)" % npcs.size())
		return

	var start_ts: Array[float] = []
	for npc in npcs:
		start_ts.append(float((npc as Node3D).get("t")))
	for i in 120:
		await get_tree().physics_frame
	var moved := 0
	for i in npcs.size():
		var npc := npcs[i] as Node3D
		if absf(float(npc.get("t")) - start_ts[i]) > 0.00001:
			moved += 1
	if moved < npcs.size() / 2:
		_fail("most pilgrims did not move (%d of %d)" % [moved, npcs.size()])
		return

	var sample := npcs[0] as Node3D
	var ground: float = manager.sample_ground(sample.global_position.x, sample.global_position.z)
	if absf(sample.global_position.y - ground) > 0.6:
		_fail("pilgrim floats above ground (%.2f vs %.2f)" % [sample.global_position.y, ground])
		return

	# Trail continuity: consecutive 1% samples must not jump vertically.
	var prev: Vector3 = manager.sample_position(0.0, 0.0)
	for i in range(1, 101):
		var p: Vector3 = manager.sample_position(float(i) / 100.0, 0.0)
		if absf(p.y - prev.y) > 4.0:
			_fail("trail discontinuity at t=%.2f (%.2f -> %.2f)" % [float(i) / 100.0, prev.y, p.y])
			return
		prev = p

	print("[TEST] pilgrims: %d spawned, %d moving, ground contact ok, trail continuous" % [npcs.size(), moved])
	print("[TEST] PASS: pilgrim crowd works")
	get_tree().quit(0)


func _fail(reason: String) -> void:
	push_error("[TEST] FAIL: " + reason)
	get_tree().quit(1)
