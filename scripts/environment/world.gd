extends Node3D
## World root for the playable scene. Applies a pending spawn position when a
## save was loaded, otherwise asks the terrain for the trailhead spawn.

@onready var player: Node3D = $Player
@onready var terrain: Node3D = $TerrainPrototype/Terrain


func _ready() -> void:
	var spawn: Variant = GameState.consume_pending_spawn()
	if spawn is Vector3:
		player.global_position = spawn
	elif terrain != null and terrain.has_method("get_spawn_position"):
		player.global_position = terrain.get_spawn_position()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	DevotionalAudioManager.start_mountain_ambience(player)
