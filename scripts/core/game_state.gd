extends Node
## Global game state + versioned save/load for Kedarnath Trek.
## Autoloaded as `GameState`.
##
## Save format: JSON at user://kedarnath_save.json with a `version` field.
## Later milestones extend the payload; older saves stay loadable because
## every field is read with a default.

const SAVE_VERSION := 1
const SAVE_PATH := "user://kedarnath_save.json"

var current_checkpoint: String = "Gaurikund"
var trek_progress: float = 0.0           ## 0..1 along the Gaurikund -> Kedarnath route
var play_time: float = 0.0               ## seconds of active play

var _pending_spawn: Variant = null       ## Vector3 applied by the world when it loads


func _process(delta: float) -> void:
	play_time += delta


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func new_game() -> void:
	current_checkpoint = "Gaurikund"
	trek_progress = 0.0
	play_time = 0.0
	_pending_spawn = null
	change_scene("res://scenes/world/world.tscn")


func continue_game() -> void:
	if not has_save():
		return
	if load_game():
		change_scene("res://scenes/world/world.tscn")


func change_scene(path: String) -> void:
	get_tree().change_scene_to_file(path)


## Returns a Vector3 if a loaded save wants to reposition the player, else null.
func consume_pending_spawn() -> Variant:
	var spawn: Variant = _pending_spawn
	_pending_spawn = null
	return spawn


func save_game() -> bool:
	var data := {
		"version": SAVE_VERSION,
		"checkpoint": current_checkpoint,
		"trek_progress": trek_progress,
		"play_time": play_time,
		"saved_at": Time.get_datetime_string_from_system(),
	}
	var player := get_tree().get_first_node_in_group("player")
	if player is Node3D:
		var pp: Vector3 = (player as Node3D).global_position
		if is_finite(pp.x) and is_finite(pp.y) and is_finite(pp.z):
			data["player"] = {
				"position": [pp.x, pp.y, pp.z],
				"yaw": (player as Node3D).rotation.y,
			}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("Could not open save file for writing: %s" % SAVE_PATH)
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	return true


func load_game() -> bool:
	if not has_save():
		return false
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		push_error("Could not open save file: %s" % SAVE_PATH)
		return false
	# A save is tiny JSON; refuse absurd files instead of loading them whole.
	if file.get_length() > 1048576:
		push_error("Save file is corrupted (unreasonably large).")
		file.close()
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Save file is corrupted (not a dictionary).")
		return false
	var data: Dictionary = parsed
	var version: int = int(data.get("version", 0))
	if version < 0 or version > SAVE_VERSION:
		push_error("Save file comes from a newer game version.")
		return false
	current_checkpoint = str(data.get("checkpoint", "Gaurikund")).substr(0, 64)
	trek_progress = clampf(_finite_float(data.get("trek_progress", 0.0), 0.0), 0.0, 1.0)
	play_time = clampf(_finite_float(data.get("play_time", 0.0), 0.0), 0.0, 100000000.0)
	_pending_spawn = null
	var saved_player: Variant = data.get("player")
	if typeof(saved_player) == TYPE_DICTIONARY:
		var pos: Array = saved_player.get("position", [])
		if pos.size() == 3:
			var px: float = _finite_float(pos[0], NAN)
			var py: float = _finite_float(pos[1], NAN)
			var pz: float = _finite_float(pos[2], NAN)
			# Only accept spawns inside the authored world; anything else
			# (NaN, infinities, forged coordinates) falls back to trailhead.
			if is_finite(px) and is_finite(py) and is_finite(pz) \
					and absf(px) <= 320.0 and absf(pz) <= 320.0 and py >= -100.0 and py <= 400.0:
				_pending_spawn = Vector3(px, py, pz)
	return true


func _finite_float(value: Variant, fallback: float) -> float:
	if typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT:
		var f: float = float(value)
		return f if is_finite(f) else fallback
	return fallback
