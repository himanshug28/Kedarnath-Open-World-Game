extends Node3D
## Streams terrain chunks around the player. Prototype area: 512 x 512 m,
## 8 x 8 chunks of 64 m. Terrain3D is not installed in this offline
## environment; this mesh-based streamer is the documented fallback and runs
## on both PC and Android.
##
## The whole 8 x 8 grid is kept resident (the world is only 512 m across) and
## every chunk uses the same 2 m mesh step as the collision heightmap. Keeping
## one resolution everywhere is deliberate: mixed 2 m / 4 m chunks produced
## T-junction cracks between neighbours, and a partial grid left holes in the
## world that the coarse outer skirt showed through.

const CHUNK_SIZE := 64.0
const GRID_SIZE := 8
const HALF_AREA := 256.0
const CHUNKS_PER_FRAME := 3
const MESH_STEP := 2.0

const TerrainChunkScript = preload("res://scripts/environment/terrain_chunk.gd")
const HeightfieldScript = preload("res://scripts/environment/terrain_heightfield.gd")
const TerrainShader = preload("res://shaders/terrain.gdshader")

var _heightfield: HeightfieldScript
var _material: ShaderMaterial
var _chunks := {}
var _queue: Array[Vector2i] = []
var _player: Node3D
var _update_timer := 0.0


func _ready() -> void:
	_heightfield = HeightfieldScript.new()
	_material = ShaderMaterial.new()
	_material.shader = TerrainShader


func _process(delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as Node3D
		if _player == null:
			return
	_update_timer -= delta
	if _update_timer <= 0.0:
		_update_timer = 0.25
		_refresh()
	_process_queue()


func _player_chunk() -> Vector2i:
	var p := _player.global_position
	return Vector2i(
		clampi(floori((p.x + HALF_AREA) / CHUNK_SIZE), 0, GRID_SIZE - 1),
		clampi(floori((p.z + HALF_AREA) / CHUNK_SIZE), 0, GRID_SIZE - 1))


func _refresh() -> void:
	var wanted: Array[Vector2i] = []
	for z in GRID_SIZE:
		for x in GRID_SIZE:
			var coord := Vector2i(x, z)
			if _chunks.has(coord) or _queue.has(coord):
				continue
			wanted.append(coord)
	var center := Vector2(_player_chunk())
	wanted.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return Vector2(a).distance_squared_to(center) < Vector2(b).distance_squared_to(center))
	_queue.append_array(wanted)


func _process_queue() -> void:
	var built := 0
	while built < CHUNKS_PER_FRAME and not _queue.is_empty():
		var coord: Vector2i = _queue.pop_front()
		if _chunks.has(coord):
			continue
		_build_chunk(coord)
		built += 1


func _build_chunk(coord: Vector2i) -> void:
	var chunk := TerrainChunkScript.new()
	chunk.name = "Chunk_%d_%d" % [coord.x, coord.y]
	chunk.setup(_heightfield, coord, CHUNK_SIZE, MESH_STEP, _material, HALF_AREA)
	add_child(chunk)
	_chunks[coord] = chunk


## Terrain height at a world position (also used for placing props and spawns).
func sample_height(x: float, z: float) -> float:
	return _heightfield.get_height(x, z)


func get_spawn_position() -> Vector3:
	return _heightfield.get_spawn_position()


func get_loaded_chunk_count() -> int:
	return _chunks.size()
