extends Node
## Conversation state for pilgrim NPCs.
##
## Loads Hindi / Hinglish dialogue from
## res://resources/dialogue/pilgrim_dialogue.json and drives the dialogue UI.
## Autoloaded as `DialogueManager`.

signal conversation_started(npc: Node3D)
signal conversation_ended(npc: Node3D)
signal npc_line_changed(speaker: String, text: String)
signal options_changed(options: Array[Dictionary])

const DATA_PATH := "res://resources/dialogue/pilgrim_dialogue.json"
const TOPIC_OPTIONS := 3

var is_open := false
var current_npc: Node3D = null

var _data := {}
var _used_topics := {}
var _rng := RandomNumberGenerator.new()
var _player: Node = null
var _current_options: Array[Dictionary] = []


func _ready() -> void:
	_rng.randomize()
	_load_data()


func open_conversation(npc: Node3D) -> void:
	if is_open or npc == null:
		return
	if not npc.has_method("start_talk"):
		return
	is_open = true
	current_npc = npc
	_player = get_tree().get_first_node_in_group("player")
	if _player != null:
		_player.set_physics_process(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	npc.start_talk(_player)
	conversation_started.emit(npc)
	_npc_line(_pick_opening(npc))
	_refresh_options()


func close_conversation() -> void:
	if not is_open:
		return
	var npc := current_npc
	is_open = false
	current_npc = null
	if npc != null and is_instance_valid(npc) and npc.has_method("end_talk"):
		npc.end_talk()
	if _player != null and is_instance_valid(_player):
		_player.set_physics_process(true)
		if not OS.has_feature("mobile") and not DisplayServer.is_touchscreen_available():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	conversation_ended.emit(npc)


func select_option(option_id: String) -> void:
	if not is_open:
		return
	if option_id == "chant":
		var chant: Dictionary = _data.get("chant", {})
		_npc_line(str(chant.get("npc_reply", "HAR HAR MAHADEV!")))
		ChantManager.player_chant(current_npc)
		return
	if option_id == "goodbye":
		close_conversation()
		return
	if option_id.begins_with("topic:"):
		var topic := _find_topic(option_id.substr(6))
		if topic.is_empty():
			return
		var responses: Variant = topic.get("responses", {})
		_npc_line(_variant_text(responses, _variant_key(current_npc)))
		_refresh_options()


func get_current_options() -> Array[Dictionary]:
	return _current_options


## Total number of distinct authored NPC lines (used by the automated test).
func count_response_variations() -> int:
	var total := 0
	var topics: Array = _data.get("topics", [])
	for entry in topics:
		var topic: Dictionary = entry
		var responses: Variant = topic.get("responses", {})
		if responses is Dictionary:
			var variants: Dictionary = responses
			for value: Variant in variants.values():
				if value is String and str(value) != "":
					total += 1
	var openings: Array = _data.get("openings", [])
	for entry in openings:
		if entry is Dictionary:
			total += (entry as Dictionary).size()
	var farewells: Array = _data.get("farewells", [])
	for entry in farewells:
		if entry is Dictionary:
			total += (entry as Dictionary).size()
	return total


# --- Internals ----------------------------------------------------------------------

func _load_data() -> void:
	if not FileAccess.file_exists(DATA_PATH):
		push_error("Dialogue data missing: " + DATA_PATH)
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Dialogue data is not valid JSON: " + DATA_PATH)
		return
	_data = parsed


func _variant_key(npc: Node3D) -> String:
	if npc == null:
		return "male"
	var variant: Variant = npc.get("variant_key")
	if variant is String and str(variant) != "":
		return str(variant)
	return "male"


func _variant_text(entry: Variant, key: String) -> String:
	if entry is String:
		return str(entry)
	if entry is Dictionary:
		var variants: Dictionary = entry
		if variants.has(key):
			return str(variants[key])
		if variants.has("male"):
			return str(variants["male"])
		for value: Variant in variants.values():
			if value is String:
				return str(value)
	return "..."


func _pick_opening(npc: Node3D) -> String:
	var openings: Array = _data.get("openings", [])
	if openings.is_empty():
		return "Har Har Mahadev!"
	var entry: Variant = openings[_rng.randi() % openings.size()]
	return _variant_text(entry, _variant_key(npc))


func _pick_topics(npc: Node3D, count: int) -> Array[Dictionary]:
	var all: Array = _data.get("topics", [])
	var used: Array = _used_topics.get(npc.get_instance_id(), [])
	var pool: Array[Dictionary] = []
	for entry in all:
		var topic: Dictionary = entry
		if used.has(str(topic.get("id", ""))):
			continue
		pool.append(topic)
	if pool.size() < count:
		used.clear()
		pool.clear()
		for entry in all:
			pool.append(entry)
	var chosen: Array[Dictionary] = []
	for i in count:
		if pool.is_empty():
			break
		var index := _rng.randi() % pool.size()
		chosen.append(pool[index])
		pool.remove_at(index)
	for topic in chosen:
		used.append(str(topic.get("id", "")))
	_used_topics[npc.get_instance_id()] = used
	return chosen


func _refresh_options() -> void:
	if not is_open or current_npc == null:
		return
	_current_options.clear()
	var topics := _pick_topics(current_npc, TOPIC_OPTIONS)
	for topic in topics:
		_current_options.append({
			"id": "topic:" + str(topic.get("id", "")),
			"label": str(topic.get("player", "")),
		})
	var chant: Dictionary = _data.get("chant", {})
	_current_options.append({
		"id": "chant",
		"label": str(chant.get("player", "Chant Har Har Mahadev")),
	})
	_current_options.append({"id": "goodbye", "label": "Goodbye."})
	options_changed.emit(_current_options)


func _find_topic(topic_id: String) -> Dictionary:
	var topics: Array = _data.get("topics", [])
	for entry in topics:
		var topic: Dictionary = entry
		if str(topic.get("id", "")) == topic_id:
			return topic
	return {}


func _npc_line(text: String) -> void:
	var speaker := "Pilgrim"
	if current_npc != null:
		var name_value: Variant = current_npc.get("display_name")
		if name_value is String and str(name_value) != "":
			speaker = str(name_value)
	npc_line_changed.emit(speaker, text)
