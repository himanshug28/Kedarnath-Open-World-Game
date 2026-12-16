extends Node
## Positional devotional audio for the Yatra.
##
## Real Hindi voice recordings are NOT bundled (no properly licensed
## recordings were available offline). Drop files into
## res://assets/audio/devotional/ using the names in its README and they are
## picked up automatically. Until then the game degrades gracefully to
## on-screen chant subtitles - it never fakes a voice.
##
## Autoloaded as `DevotionalAudioManager`.

const VOICE_DIR := "res://assets/audio/devotional/"
const AMBIENCE_DIR := "res://assets/audio/ambience/"
const EXTENSIONS: Array[String] = [".ogg", ".wav", ".mp3"]

const BUS_MUSIC := "Music"
const BUS_AMBIENCE := "Ambience"
const BUS_VOICE := "Voice"
const BUS_TEMPLE := "TempleBells"
const BUS_SFX := "SFX"

var max_concurrent_voices := 5

var _players: Array[AudioStreamPlayer3D] = []
var _missing_reported := {}
var _ambience_player: AudioStreamPlayer = null
var _chant_player: AudioStreamPlayer3D = null
var _generated_bell: AudioStream = null


func _exit_tree() -> void:
	stop_player_chant()
	_generated_bell = null
	_players.clear()
	_ambience_player = null


func _ready() -> void:
	_ensure_bus(BUS_MUSIC)
	_ensure_bus(BUS_AMBIENCE)
	_ensure_bus(BUS_TEMPLE)
	_ensure_bus(BUS_SFX)
	var voice := _ensure_bus(BUS_VOICE)
	if AudioServer.get_bus_effect_count(voice) == 0:
		var reverb := AudioEffectReverb.new()
		reverb.room_size = 0.55
		reverb.damping = 0.4
		reverb.wet = 0.22
		reverb.dry = 0.85
		AudioServer.add_bus_effect(voice, reverb)


## Play a positional devotional voice cue. Returns false when the recording
## is not available (subtitle-only mode).
func play_voice_3d(cue: String, world_position: Vector3, volume_db := 0.0) -> bool:
	var stream := _find_stream(VOICE_DIR, cue)
	if stream == null:
		_report_missing(cue)
		return false
	var root := get_tree().current_scene
	if root == null:
		return false
	_prune_players()
	if _players.size() >= max_concurrent_voices:
		return false
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.bus = BUS_VOICE
	player.volume_db = volume_db
	player.unit_size = 6.0
	player.max_distance = 45.0
	player.attenuation_filter_cutoff_hz = 9000.0
	root.add_child(player)
	player.global_position = world_position
	player.finished.connect(player.queue_free)
	player.play()
	_players.append(player)
	return true


## Play the player's own chant voice, spatially anchored to the player node
## so it moves with them and nearby pilgrims can hear it faintly. A single
## dedicated player guarantees chant phrases never overlap: starting a new
## phrase (or stopping) always cuts the previous one first. Returns false in
## subtitle-only mode when no recording exists for the cue.
func play_player_chant(cue: String, node: Node3D, volume_db := 0.0) -> bool:
	stop_player_chant()
	var stream := _find_stream(VOICE_DIR, cue)
	if stream == null:
		_report_missing(cue)
		return false
	if node == null or not is_instance_valid(node):
		return false
	_chant_player = AudioStreamPlayer3D.new()
	_chant_player.stream = stream
	_chant_player.bus = BUS_VOICE
	_chant_player.volume_db = volume_db
	_chant_player.unit_size = 5.0
	_chant_player.max_distance = 55.0
	_chant_player.attenuation_filter_cutoff_hz = 9000.0
	node.add_child(_chant_player)
	_chant_player.play()
	return true


func stop_player_chant() -> void:
	if _chant_player != null and is_instance_valid(_chant_player):
		_chant_player.stop()
		_chant_player.queue_free()
	_chant_player = null


func is_player_chant_playing() -> bool:
	return _chant_player != null and is_instance_valid(_chant_player) and _chant_player.playing


## Length in seconds of a voice cue recording (0 when missing).
func get_cue_length(cue: String) -> float:
	var stream := _find_stream(VOICE_DIR, cue)
	return stream.get_length() if stream != null else 0.0


## Play a temple bell at a position (uses the TempleBells bus).
func play_temple_bell(world_position: Vector3, volume_db := -4.0) -> bool:
	var stream := _find_stream(VOICE_DIR, "temple_bell")
	if stream == null:
		_report_missing("temple_bell")
		return false
	var root := get_tree().current_scene
	if root == null:
		return false
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.bus = BUS_TEMPLE
	player.volume_db = volume_db
	player.unit_size = 8.0
	player.max_distance = 60.0
	root.add_child(player)
	player.global_position = world_position
	player.finished.connect(player.queue_free)
	player.play()
	return true


## Play a soft temple bell: the real recording when bundled, otherwise an
## originally synthesised bell tone (decaying harmonic partials - this is a
## bell sound effect generated in code, not a voice).
func play_soft_bell_3d(world_position: Vector3, volume_db := -10.0) -> bool:
	if play_temple_bell(world_position, volume_db + 4.0):
		return true
	var root := get_tree().current_scene
	if root == null:
		return false
	var player := AudioStreamPlayer3D.new()
	player.stream = _generated_bell_stream()
	player.bus = BUS_TEMPLE
	player.volume_db = volume_db
	player.unit_size = 8.0
	player.max_distance = 60.0
	root.add_child(player)
	player.global_position = world_position
	player.finished.connect(player.queue_free)
	player.play()
	return true


func _generated_bell_stream() -> AudioStream:
	if _generated_bell != null:
		return _generated_bell
	var rate := 22050
	var frames := int(rate * 2.8)
	var partials: Array[Vector3] = [
		Vector3(740.0, 1.0, 2.1), Vector3(1493.0, 0.5, 2.9), Vector3(2028.0, 0.38, 3.6),
		Vector3(2785.0, 0.2, 4.4), Vector3(3980.0, 0.09, 5.5),
	]
	var rng := RandomNumberGenerator.new()
	rng.seed = 712367
	var data := PackedByteArray()
	data.resize(frames * 2)
	for i in frames:
		var t: float = float(i) / float(rate)
		var sample: float = 0.0
		for p: Vector3 in partials:
			sample += p.y * sin(TAU * p.x * t) * exp(-p.z * t)
		if t < 0.06:
			sample += rng.randf_range(-1.0, 1.0) * exp(-t * 55.0) * 0.35
		var value: int = int(clampf(sample, -1.0, 1.0) * 32767.0 * 0.55)
		data.encode_s16(i * 2, value)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	_generated_bell = wav
	return wav


## Starts the looping mountain ambience attached to a scene node, if a
## recording exists.
func start_mountain_ambience(parent: Node3D) -> void:
	if _ambience_player != null or parent == null:
		return
	var stream := _find_stream(AMBIENCE_DIR, "mountain_wind")
	if stream == null:
		_report_missing("mountain_wind")
		return
	_ambience_player = AudioStreamPlayer.new()
	_ambience_player.stream = stream
	_ambience_player.bus = BUS_AMBIENCE
	_ambience_player.volume_db = -14.0
	parent.add_child(_ambience_player)
	_ambience_player.play()


func has_cue(cue: String) -> bool:
	return _find_stream(VOICE_DIR, cue) != null


func _find_stream(directory: String, cue: String) -> AudioStream:
	for extension: String in EXTENSIONS:
		var path := directory + cue + extension
		if ResourceLoader.exists(path):
			return load(path) as AudioStream
	return null


func _ensure_bus(bus_name: String) -> int:
	var index := AudioServer.get_bus_index(bus_name)
	if index != -1:
		return index
	index = AudioServer.bus_count
	AudioServer.add_bus(index)
	AudioServer.set_bus_name(index, bus_name)
	AudioServer.set_bus_send(index, "Master")
	return index


func _prune_players() -> void:
	var alive: Array[AudioStreamPlayer3D] = []
	for player in _players:
		if is_instance_valid(player) and player.playing:
			alive.append(player)
	_players = alive


func _report_missing(cue: String) -> void:
	if _missing_reported.has(cue):
		return
	_missing_reported[cue] = true
	print("[AUDIO] Devotional recording '%s' not found - subtitle only. Add it to %s (see README)." % [cue, VOICE_DIR])
