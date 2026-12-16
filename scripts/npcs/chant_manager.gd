extends Node
## Call-and-response "Har Har Mahadev" chanting across the pilgrim crowd.
##
## One pilgrim starts, nearby pilgrims answer "Jai Baba Kedar", and distant
## pilgrims occasionally join. Chants fade out naturally (3D label + audio
## that stops) - nothing loops. Autoloaded as `ChantManager`.

signal chant_led(leader: Node3D, line: String)
signal chant_responded(npc: Node3D, line: String)
## Emitted while the player chant session starts/stops or changes text.
signal chant_session_changed(active: bool, text: String)
## Emitted per repeated phrase so HUD subtitles and animation stay in sync.
signal chant_phrase_played(text: String)

const COOLDOWN := 7.0
const RESPONSE_RADIUS := 25.0
const MAX_RESPONDERS := 4
const NPC_COOLDOWN_MS := 15000

## The player's selectable devotional chants (C key, selection with 1/2/3).
const CHANTS: Array[String] = ["हर हर महादेव!", "जय श्री केदार!", "ॐ नमः शिवाय।"]
const CHANT_CUES: Array[String] = ["har_har_mahadev_male", "jai_shri_kedar_male", "om_namah_shivaya_male"]
## Phrase cadence in subtitle-only mode (no recording bundled yet).
const SUBTITLE_PHRASE_TIMES: Array[float] = [3.2, 3.6, 4.2]
const PHRASE_GAP := 0.9
const TEMPLE_BELL_RADIUS := 55.0

var chant_count := 0
var response_count := 0
var is_player_chanting := false
var player_chant_index := 0

var _global_cooldown := 0.0
var _spontaneous_timer := 14.0
var _rng := RandomNumberGenerator.new()
var _cooldowns := {}
var _chant_repeat_timer := 0.0
var _bell_timer := 0.0


func _ready() -> void:
	_rng.randomize()


func _process(delta: float) -> void:
	_global_cooldown = maxf(_global_cooldown - delta, 0.0)
	_spontaneous_timer -= delta
	if is_player_chanting:
		if DialogueManager.is_open:
			stop_player_chant()
			return
		_chant_repeat_timer -= delta
		if _chant_repeat_timer <= 0.0:
			_perform_player_phrase()
		_bell_timer -= delta
		if _bell_timer <= 0.0:
			_bell_timer = _rng.randf_range(9.0, 14.0)
			_ring_soft_bell()
		return
	if _spontaneous_timer <= 0.0:
		_spontaneous_timer = _rng.randf_range(22.0, 45.0)
		_try_spontaneous_chant()


# --- Player chant session (C key) -------------------------------------------------

func current_chant_text() -> String:
	if player_chant_index < 0 or player_chant_index >= CHANTS.size():
		return ""
	return CHANTS[player_chant_index]


func toggle_player_chant() -> void:
	if is_player_chanting:
		stop_player_chant()
	else:
		start_player_chant(player_chant_index)


func start_player_chant(index: int) -> void:
	if DialogueManager.is_open:
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null or not is_instance_valid(player):
		return
	is_player_chanting = true
	player_chant_index = clampi(index, 0, CHANTS.size() - 1)
	_bell_timer = 1.4
	_perform_player_phrase()
	chant_session_changed.emit(true, current_chant_text())
	_invite_pilgrim_response(player)


## Switch (or start) the chant being performed. Audio is cut first via
## DevotionalAudioManager so phrases can never overlap.
func select_chant(index: int) -> void:
	if not is_player_chanting:
		start_player_chant(index)
		return
	if DialogueManager.is_open:
		return
	player_chant_index = clampi(index, 0, CHANTS.size() - 1)
	_perform_player_phrase()
	chant_session_changed.emit(true, current_chant_text())


func stop_player_chant() -> void:
	if not is_player_chanting:
		return
	is_player_chanting = false
	DevotionalAudioManager.stop_player_chant()
	chant_session_changed.emit(false, "")


func _perform_player_phrase() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null or not is_instance_valid(player):
		stop_player_chant()
		return
	var cue: String = CHANT_CUES[player_chant_index]
	DevotionalAudioManager.stop_player_chant()
	var played: bool = DevotionalAudioManager.play_player_chant(cue, player)
	var length: float = DevotionalAudioManager.get_cue_length(cue) if played else 0.0
	if length > 0.0:
		_chant_repeat_timer = clampf(length + PHRASE_GAP, PHRASE_GAP, 10.0)
	else:
		_chant_repeat_timer = SUBTITLE_PHRASE_TIMES[player_chant_index]
	chant_phrase_played.emit(current_chant_text())


func _ring_soft_bell() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null or not is_instance_valid(player):
		return
	var scene := get_tree().current_scene
	if scene == null:
		return
	var temple := scene.get_node_or_null("TerrainPrototype/Surroundings/KedarnathTempleLandmark") as Node3D
	if temple != null and player.global_position.distance_to(temple.global_position) <= TEMPLE_BELL_RADIUS:
		DevotionalAudioManager.play_soft_bell_3d(temple.global_position + Vector3(0.0, 6.0, 6.0), -12.0)


func _invite_pilgrim_response(player: Node3D) -> void:
	if _global_cooldown > 0.0:
		return
	_global_cooldown = COOLDOWN
	var responders := _pick_responders(player)
	if responders.is_empty():
		return
	get_tree().create_timer(_rng.randf_range(0.8, 1.4)).timeout.connect(_on_group_response.bind(responders, player))


## Called by the dialogue UI when the player chooses the chant option.
func player_chant(leader: Node3D) -> void:
	if leader == null or not is_instance_valid(leader):
		return
	if _global_cooldown > 0.0:
		return
	_lead_chant(leader, true)


func _lead_chant(leader: Node3D, player_initiated: bool) -> void:
	_global_cooldown = COOLDOWN
	_cooldowns[leader] = Time.get_ticks_msec() + NPC_COOLDOWN_MS
	chant_count += 1
	var line := "HAR HAR MAHADEV!"
	leader.chant_pose(line, true)
	DevotionalAudioManager.play_voice_3d("har_har_mahadev_male", leader.global_position)
	chant_led.emit(leader, line)

	var responders := _pick_responders(leader)
	var delay := _rng.randf_range(0.7, 1.2)
	get_tree().create_timer(delay).timeout.connect(_on_group_response.bind(responders, leader))

	if player_initiated:
		var bell_chance := _rng.randf()
		if bell_chance < 0.5:
			DevotionalAudioManager.play_temple_bell(leader.global_position + Vector3(6, 4, 0))


func _pick_responders(leader: Node3D) -> Array:
	var pilgrims := get_tree().get_nodes_in_group("pilgrim")
	var nearby: Array = []
	var leader_position := leader.global_position
	for pilgrim in pilgrims:
		if pilgrim == leader or not is_instance_valid(pilgrim):
			continue
		var npc := pilgrim as Node3D
		if npc == null:
			continue
		var distance := leader_position.distance_to(npc.global_position)
		if distance <= RESPONSE_RADIUS:
			nearby.append({"npc": npc, "distance": distance})
	nearby.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["distance"]) < float(b["distance"]))

	var chosen: Array = []
	for entry in nearby:
		if chosen.size() >= MAX_RESPONDERS:
			break
		var chance := 0.8 if chosen.size() < 2 else 0.4
		if _rng.randf() < chance:
			chosen.append(entry["npc"])
	return chosen


func _on_group_response(responders: Array, leader: Node3D) -> void:
	var index := 0
	for entry in responders:
		var npc := entry as Node3D
		if npc == null or not is_instance_valid(npc):
			continue
		var delay := index * 0.14
		index += 1
		if delay <= 0.0:
			_respond_one(npc)
		else:
			get_tree().create_timer(delay).timeout.connect(_respond_one.bind(npc))
	# A distant pilgrim may answer too, softly.
	if not responders.is_empty() and _rng.randf() < 0.35:
		var distant := _find_distant_pilgrim(leader)
		if distant != null:
			get_tree().create_timer(_rng.randf_range(1.2, 2.0)).timeout.connect(_respond_one.bind(distant))


func _respond_one(npc: Node3D) -> void:
	if npc == null or not is_instance_valid(npc):
		return
	response_count += 1
	var line := "JAI BABA KEDAR!"
	npc.chant_pose(line, false)
	DevotionalAudioManager.play_voice_3d("jai_baba_kedar", npc.global_position, -2.0)
	chant_responded.emit(npc, line)


func _find_distant_pilgrim(leader: Node3D) -> Node3D:
	var pilgrims := get_tree().get_nodes_in_group("pilgrim")
	var leader_position := leader.global_position
	var candidates: Array = []
	for pilgrim in pilgrims:
		if pilgrim == leader or not is_instance_valid(pilgrim):
			continue
		var npc := pilgrim as Node3D
		var distance := leader_position.distance_to(npc.global_position)
		if distance > RESPONSE_RADIUS and distance < 60.0:
			candidates.append(npc)
	if candidates.is_empty():
		return null
	return candidates[_rng.randi() % candidates.size()] as Node3D


func _try_spontaneous_chant() -> void:
	if DialogueManager.is_open or _global_cooldown > 0.0:
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	var pilgrims := get_tree().get_nodes_in_group("pilgrim")
	var candidates: Array = []
	for pilgrim in pilgrims:
		if not is_instance_valid(pilgrim):
			continue
		var npc := pilgrim as Node3D
		if npc == null:
			continue
		if _is_on_cooldown(npc):
			continue
		if player.global_position.distance_to(npc.global_position) < 32.0:
			candidates.append(npc)
	if candidates.is_empty():
		return
	var leader := candidates[_rng.randi() % candidates.size()] as Node3D
	_lead_chant(leader, false)


func _is_on_cooldown(npc: Node3D) -> bool:
	var expires: int = int(_cooldowns.get(npc, 0))
	return expires > Time.get_ticks_msec()
