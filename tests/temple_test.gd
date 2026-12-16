extends Node
## Headless test for the Kedarnath Temple landmark:
## the modelled temple (gable, shikhara tiers, finial, doors, porch) must be
## present, proportioned far above the player, facing the trail approach, and
## its collision must catch a downward ray at the courtyard/steps.
## Run: godot --headless --path . res://tests/temple_test.tscn

func _ready() -> void:
	var packed := load("res://scenes/world/world.tscn") as PackedScene
	if packed == null:
		_fail("world scene failed to load")
		return
	var world := packed.instantiate()
	add_child(world)
	for i in 60:
		await get_tree().physics_frame

	var temple := world.get_node_or_null("TerrainPrototype/Surroundings/KedarnathTempleLandmark") as Node3D
	if temple == null:
		_fail("KedarnathTempleLandmark node missing")
		return

	# Key modelled parts from the reference architecture must exist.
	for part in ["FrontGable", "BackGable", "RoofSlabLeft", "RoofSlabRight",
			"ShikharaTier1", "ShikharaTier4", "FinialSpire",
			"PorchPillar", "ChamberRedBand", "CourtyardPaving",
			"NandiPedestal", "NandiPedestalTop",
			"DoorPivotL", "DoorPivotR", "InteriorFloor", "KedarnathJiApex",
			"DeityPedestalTop", "SanctumLight", "PlacedFootwear"]:
		if temple.get_node_or_null(part) == null:
			_fail("temple part missing: " + part)
			return
	for pivot_name in ["DoorPivotL", "DoorPivotR"]:
		if temple.get_node_or_null(pivot_name + "/DoorLeaf") == null:
			_fail("door leaf missing under " + pivot_name)
			return
	# The old red bench/table object must be completely gone.
	for removed in ["BenchPlatform", "BenchTop"]:
		if temple.get_node_or_null(removed) != null:
			_fail("removed bench object still present: " + removed)
			return
	var nandi := temple.get_node_or_null("NandiStatue") as Node3D
	if nandi == null:
		_fail("NandiStatue missing")
		return
	for part2 in ["NandiBody", "NandiHead", "NandiHump", "NandiNecklace", "NandiTilak"]:
		if nandi.get_node_or_null(part2) == null:
			_fail("Nandi part missing: " + part2)
			return
	# Nandi sits on the courtyard axis in front of the entrance, facing the
	# temple door (-Z local direction): pedestal centred on x=0, ahead of
	# the facade and behind the gate, with walkable gaps either side.
	var nandi_local: Vector3 = temple.global_transform.affine_inverse() * nandi.global_position
	print("[TEST] Nandi local pos %s" % str(nandi_local))
	if absf(nandi_local.x) > 0.05 or nandi_local.z < 10.0 or nandi_local.z > 15.0:
		_fail("Nandi not centred in front of the entrance (local %s)" % str(nandi_local))
		return
	var nandi_front: Vector3 = nandi.global_transform.basis * Vector3(0.0, 0.0, -1.0)
	var to_door := temple.global_transform * Vector3(0.0, 0.0, 7.0) - nandi.global_position
	to_door.y = 0.0
	if nandi_front.normalized().dot(to_door.normalized()) < 0.95:
		_fail("Nandi does not face the temple entrance")
		return

	# Floral entrance decoration: exact Devanagari sign plus marigold garlands.
	var floral := temple.get_node_or_null("FloralDecoration") as Node3D
	if floral == null:
		_fail("FloralDecoration group missing")
		return
	var sign := floral.get_node_or_null("TempleArchText") as Label3D
	if sign == null:
		_fail("TempleArchText label missing")
		return
	print("[TEST] entrance sign text: %s" % sign.text)
	if sign.text != "जय श्री केदार":
		_fail("entrance sign text altered: %s" % sign.text)
		return
	var flower_total := 0
	for flower_node in floral.get_children():
		var mmi := flower_node as MultiMeshInstance3D
		if mmi != null and mmi.multimesh != null:
			flower_total += mmi.multimesh.instance_count
	print("[TEST] marigold flower instances: %d" % flower_total)
	if flower_total < 250:
		_fail("floral decoration too sparse (%d flowers)" % flower_total)
		return

	var mesh_count := 0
	for child in temple.get_children():
		if child is MeshInstance3D:
			mesh_count += 1
	print("[TEST] temple mesh parts: %d" % mesh_count)
	if mesh_count < 150:
		_fail("temple is too sparse (%d mesh parts, expected a modelled building)" % mesh_count)
		return

	# Overall height: finial tip should be roughly 20 m above the plinth base,
	# i.e. about 10x the player height - temple scale, not a tower prop.
	var finial := temple.get_node("FinialTip") as Node3D
	var finial_top: float = finial.global_position.y
	var base_y: float = temple.global_position.y
	print("[TEST] finial height above temple base: %.1f m" % (finial_top - base_y))
	if finial_top - base_y < 18.0 or finial_top - base_y > 26.0:
		_fail("temple height out of range: %.1f m" % (finial_top - base_y))
		return

	# Front (+Z local) must face back toward the trail approach point.
	var pilgrims := world.get_node("TerrainPrototype/Pilgrims")
	var approach: Vector3 = pilgrims.sample_position(0.97, 0.0)
	var front_dir: Vector3 = temple.global_transform.basis * Vector3.FORWARD * -1.0
	var to_trail := approach - temple.global_position
	to_trail.y = 0.0
	to_trail = to_trail.normalized()
	var facing: float = front_dir.normalized().dot(to_trail)
	print("[TEST] temple front facing toward trail: %.2f" % facing)
	if facing < 0.7:
		_fail("temple entrance does not face the trail approach")
		return

	# Collision body present with the main mass shapes.
	var body := temple.get_node_or_null("TempleCollision") as StaticBody3D
	if body == null:
		_fail("TempleCollision body missing")
		return
	if body.collision_layer != 1 or body.get_child_count() < 10:
		_fail("temple collision incomplete (%d shapes)" % body.get_child_count())
		return

	# A downward ray through the gate steps must hit the temple collision.
	var player := world.get_node("Player") as CharacterBody3D
	var space := player.get_world_3d().direct_space_state
	var gate_pos: Vector3 = temple.global_transform * Vector3(0.0, 0.0, 18.0)
	var query := PhysicsRayQueryParameters3D.create(
		gate_pos + Vector3(0.0, 30.0, 0.0), gate_pos + Vector3(0.0, -30.0, 0.0), 1)
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		_fail("no collision at temple gate steps")
		return
	var collider: Object = hit["collider"]
	if collider != body:
		_fail("gate ray hit unexpected collider: %s" % str(collider))
		return
	var hit_pos: Vector3 = hit["position"]
	print("[TEST] gate step collision at y %.2f (temple base %.2f)" % [hit_pos.y, base_y])

	# A downward ray through the Nandi must hit the temple collision (the
	# statue is solid and sits on its pedestal, not floating).
	var nandi_pos: Vector3 = temple.global_transform * Vector3(0.0, 0.0, 13.2)
	var query2 := PhysicsRayQueryParameters3D.create(
		nandi_pos + Vector3(0.0, 30.0, 0.0), nandi_pos + Vector3(0.0, -30.0, 0.0), 1)
	var hit2 := space.intersect_ray(query2)
	if hit2.is_empty():
		_fail("no collision at Nandi statue")
		return
	var collider2: Object = hit2["collider"]
	if collider2 != body:
		_fail("Nandi ray hit unexpected collider: %s" % str(collider2))
		return
	var hit2_pos: Vector3 = hit2["position"]
	print("[TEST] Nandi collision top at y %.2f (pedestal top ~%.2f)" % [hit2_pos.y, base_y + 1.93])
	if hit2_pos.y < base_y + 2.5:
		_fail("Nandi collision too low - statue mass missing above pedestal")
		return

	# --- Darshan sequence: footwear off -> doors open -> Z entry -> exit -> wear.
	var tx: Transform3D = temple.global_transform
	var visual_node: Node3D = player.get("visual")

	# 1) At the footwear spot (beside the bottom gate step, outside the
	# railing), E removes the shoes (bend animation, then swap).
	var terrain_node := world.get_node("TerrainPrototype/Terrain")
	for i in 600:
		if int(terrain_node.get_loaded_chunk_count()) >= 64:
			break
		await get_tree().physics_frame
	var spot_world: Vector3 = tx * Vector3(-2.6, 0.0, 19.8)
	spot_world.y = float(terrain_node.sample_height(spot_world.x, spot_world.z)) + 0.3
	player.global_position = spot_world
	player.velocity = Vector3.ZERO
	for i in 45:
		await get_tree().physics_frame
	Input.action_press("interact")
	await get_tree().physics_frame
	Input.action_release("interact")
	var bare_ok := false
	for i in 900:
		await get_tree().physics_frame
		if player.barefoot:
			bare_ok = true
			break
	if not bare_ok:
		_fail("footwear removal did not make the player barefoot")
		return
	var placed := temple.get_node("PlacedFootwear") as Node3D
	if not placed.visible:
		_fail("placed footwear not visible after removal")
		return
	var shoe_node := visual_node.get_node("Hips/LegL/Knee/Shoe") as MeshInstance3D
	if shoe_node.visible:
		_fail("shoe still visible on barefoot player")
		return
	print("[TEST] footwear removed, shoes placed outside")

	# 2) At the doors, E opens them smoothly.
	player.global_position = tx * Vector3(0.0, 1.4, 9.3)
	player.velocity = Vector3.ZERO
	for i in 45:
		await get_tree().physics_frame
	Input.action_press("interact")
	await get_tree().physics_frame
	Input.action_release("interact")
	var doors_ok := false
	for i in 900:
		await get_tree().physics_frame
		if float(temple.get("_door_amount")) > 0.95:
			doors_ok = true
			break
	if not doors_ok:
		_fail("temple doors did not open")
		return
	print("[TEST] temple doors opened")

	# 3) Z walks the player into the Garbhagriha darshan spot (no teleport:
	# physics is disabled during the tween and re-enabled at the end).
	Input.action_press("enter_garbhagriha")
	await get_tree().physics_frame
	Input.action_release("enter_garbhagriha")
	var entered := false
	for i in 2400:
		await get_tree().physics_frame
		if not bool(temple.get("_tween_active")) and i > 30:
			entered = true
			break
	if not entered:
		_fail("Garbhagriha entry tween never finished")
		return
	var local: Vector3 = tx.affine_inverse() * player.global_position
	print("[TEST] darshan spot local pos %s" % str(local))
	if local.z > -1.2 or local.z < -3.2 or absf(local.x) > 0.6:
		_fail("player not at darshan spot inside Garbhagriha: %s" % str(local))
		return
	if not player.barefoot:
		_fail("player footwear restored inside temple")
		return
	if not player.is_on_floor():
		_fail("player physics not restored after entry tween")
		return

	# 4) Z again exits back to the porch.
	Input.action_press("enter_garbhagriha")
	await get_tree().physics_frame
	Input.action_release("enter_garbhagriha")
	var exited := false
	for i in 2400:
		await get_tree().physics_frame
		if not bool(temple.get("_tween_active")) and i > 30:
			exited = true
			break
	if not exited:
		_fail("Garbhagriha exit tween never finished")
		return
	local = tx.affine_inverse() * player.global_position
	print("[TEST] exited to porch local pos %s" % str(local))
	if local.z < 8.5:
		_fail("player did not exit to the porch: %s" % str(local))
		return

	# 5) At the footwear spot, E wears the shoes again.
	spot_world.y = float(terrain_node.sample_height(spot_world.x, spot_world.z)) + 0.3
	player.global_position = spot_world
	player.velocity = Vector3.ZERO
	for i in 45:
		await get_tree().physics_frame
	Input.action_press("interact")
	await get_tree().physics_frame
	Input.action_release("interact")
	var worn_ok := false
	for i in 900:
		await get_tree().physics_frame
		if not player.barefoot:
			worn_ok = true
			break
	if not worn_ok:
		_fail("footwear was not worn again at the spot")
		return
	if placed.visible:
		_fail("placed footwear still visible after wearing")
		return
	if not shoe_node.visible:
		_fail("shoe not restored on player after wearing")
		return
	print("[TEST] footwear worn again, sequence complete")

	# 6) NPC rule: a pilgrim reaching the spot threshold must stop, remove
	# footwear (bare feet, shoes left at the spot) and continue barefoot.
	var manager_node := world.get_node("TerrainPrototype/Pilgrims")
	var spot_t: float = float(manager_node.get("footwear_t"))
	var test_npc: Node = null
	for candidate in manager_node.get_npcs():
		if float(candidate.get("direction")) > 0.0 and not bool(candidate.get("barefoot")):
			test_npc = candidate
			break
	if test_npc == null:
		_fail("no eligible pilgrim for footwear test")
		return
	test_npc.call("set_barefoot", false)
	var npc_bare_ok := false
	for i in 3000:
		await get_tree().physics_frame
		if bool(test_npc.get("barefoot")):
			npc_bare_ok = true
			break
		if int(test_npc.get("state")) != 4:
			test_npc.set("state", 0)
			test_npc.set("t", spot_t - 0.002)
	if not npc_bare_ok:
		_fail("pilgrim did not remove footwear at the designated spot")
		return
	var placed_pairs: Array = manager_node.get("_placed_pairs")
	print("[TEST] pilgrim barefoot at spot, placed pairs: %d, footwear_t %.3f" % [placed_pairs.size(), spot_t])
	if placed_pairs.is_empty():
		_fail("pilgrim left no footwear at the designated spot")
		return
	var npc_shoe := test_npc.get_node("Body/Hips/LegL/Knee/Shoe") as MeshInstance3D
	if npc_shoe.visible:
		_fail("pilgrim shoe still visible after removal at spot")
		return

	# 7) Full NPC route: mandapa entry -> darshan (Namaste, facing deity,
	# respecting the sanctum railing) -> exit -> clockwise parikrama ->
	# trail resumes southbound. No teleporting: route_active throughout.
	var saw_darshan := false
	var saw_namaste := false
	var min_deity_dist := 1.0e9
	var route_done := false
	for i in 40000:
		await get_tree().physics_frame
		var phase: int = int(test_npc.get("route_phase"))
		if phase == 4:
			saw_darshan = true
			if float(test_npc.get("_namaste_timer")) > 0.0:
				saw_namaste = true
		if i % 120 == 0:
			var lp: Vector3 = tx.affine_inverse() * test_npc.global_position
			var ddx: float = lp.x - 0.0
			var ddz: float = lp.z - (-3.9)
			min_deity_dist = minf(min_deity_dist, sqrt(ddx * ddx + ddz * ddz))
			if i % 1200 == 0:
				print("[TEST] route f%d phase %d local %s" % [i, phase, str(lp)])
		if not bool(test_npc.get("route_active")) and float(test_npc.get("direction")) < 0.0 and i > 60:
			route_done = true
			break
	if not saw_darshan:
		_fail("pilgrim never reached darshan phase")
		return
	if not saw_namaste:
		_fail("pilgrim never performed Namaste at darshan")
		return
	if min_deity_dist < 1.35:
		_fail("pilgrim breached the sanctum railing (min deity dist %.2f m)" % min_deity_dist)
		return
	if not route_done:
		_fail("pilgrim route (entry/darshan/exit/parikrama) never completed")
		return
	print("[TEST] pilgrim route complete: darshan + Namaste, min deity dist %.2f m" % min_deity_dist)

	print("[TEST] PASS: modelled Kedarnath Temple with collision at correct scale and facing")
	get_tree().quit(0)


func _fail(reason: String) -> void:
	push_error("[TEST] FAIL: " + reason)
	get_tree().quit(1)
