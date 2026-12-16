# Milestone 3 - Himalayan Prototype Terrain

Goal: create the initial playable 512 x 512 m mountain-valley terrain with a winding trekking
path, rocky slopes, a river channel, forest-capable areas and a starting-village terrace, using
streaming so the full 16 km route never has to be resident in memory.

## Terrain3D note

The Terrain3D addon is **not installed** - this environment has no internet access and no addon
files are present, so it cannot be downloaded or verified here. The user brief explicitly allows a
standard Godot mesh-based fallback if Terrain3D causes platform problems; that fallback is what is
implemented. Terrain3D can be added later in `addons/` and the heightfield/streamer interfaces are
kept deliberately simple so the visual backend can be swapped.

## What was built

| Feature | Implementation |
|---|---|
| 512 x 512 m prototype area | 8 x 8 chunks of 64 m |
| Chunk streaming | Load radius 2 chunks, unload radius 3, 3 chunks built per frame |
| LOD | 2 m mesh resolution near the player, 4 m beyond 120 m |
| Collision | `HeightMapShape3D` per chunk (full 2 m resolution), physics layer 1 |
| Heightfield | Deterministic `FastNoiseLite` + valley shaping + river carve + trail flattening |
| Trekking trail | Winding polyline, flattened to a walkable profile while climbing 62 m over the map |
| River channel | Mandakini-inspired channel carved ~7 m below the valley floor |
| Starting village | Flattened Gaurikund terrace at the trailhead (buildings arrive in Milestone 8) |
| Material | Slope/altitude blend of grass, dry grass, rock and snow (`shaders/terrain.gdshader`) |
| Spawn | Player is placed on the trailhead terrace when a new game starts |

This terrain is **fictional game terrain inspired by the region**, not a geographical
reconstruction of the real Gaurikund-Kedarnath valley. Real elevation data and Terrain3D-based
authoring are future work.

## Files

```
scripts/environment/terrain_heightfield.gd   Height function, trail/river polylines, spawn point
scripts/environment/terrain_chunk.gd         ArrayMesh + HeightMapShape3D chunk builder
scripts/environment/terrain_streamer.gd      Chunk streaming, LOD selection, public API
shaders/terrain.gdshader                     Slope/altitude colour blending
scenes/environment/terrain_prototype.tscn    Terrain + lighting + trailhead signpost
scenes/world/world.tscn                      Now uses TerrainPrototype instead of the test ground
tests/terrain_test.tscn/.gd                  Headless terrain integration test
```

## Public terrain API (used by the world and future systems)

```gdscript
terrain.sample_height(x, z) -> float     # useful for placing props, wildlife, checkpoints
terrain.get_spawn_position() -> Vector3
terrain.get_loaded_chunk_count() -> int
```

## Testing

```powershell
$godot = "$env:LOCALAPPDATA\Programs\Godot\Godot_v4.7.2-stable_win64_console.exe"
& $godot --headless --path . res://tests/terrain_test.tscn
```

Verified result:

```
[TEST] chunks loaded: 15
[TEST] player y 3.50 | terrain 3.50 | on_floor true
[TEST] after walking: y 3.48 | terrain 3.48 | on_floor true
[TEST] PASS: streamed terrain collision works
```

The terrain was also rendered on the RTX 2050 with Forward+ (`exports/screenshot_terrain.png`).

## Expected result in game

Starting a new game drops the player on the Gaurikund terrace. Turning around shows the trail
climbing north through the valley, the river channel to the east, grass slopes turning to rock and
snow-capped walls. Walking forward streams new chunks in and frees chunks behind.

## Common problems and fixes

| Symptom | Cause | Fix |
|---|---|---|
| Player falls through terrain | Collision not yet streamed / wrong mask | Give Godot a few frames; player mask must include layer 1. |
| Terrain appears in the distance but is flat/sharp | LOD mesh step is coarser far away | Expected; increase `LOD_DISTANCE` or lower resolution difference for higher-end PCs. |
| Stutter while walking | Chunk generation budget too high/low | Tune `CHUNKS_PER_FRAME` (higher = faster fill, more CPU per frame). |
| Chunks never load | Player not in group "player" | Player script adds itself in `_ready`; keep the group. |
| HeightMap collision offset | Shape scale changed | HeightMap samples are 1 m apart; the chunk scales the shape by the sample step. |
| Trail impossible to walk | Trail flatten radius changed | Keep the path blend radius >= 2 m and slope below 45 degrees. |

## Android notes

- Chunk meshes use `GI_MODE_DISABLED` (no lightmaps yet) and one shared shader material.
- Mobile renderer ignores volumetric fog; regular fog still applies.
- The streamer is pure GDScript and uses no desktop-only APIs.
- Reduce `LOAD_RADIUS` or raise the LOD distance on low-end phones via the graphics preset system
  when it lands (Milestone 12/13).

## Known limitations

- No textures or vegetation yet (Milestone 4) and no animated river/water (Milestone 6).
- The whole 512 m prototype is a single grid; the 16 km route needs multiple terrain sections -
  the streamer already loads around the player so extending it is a matter of adding grid sections.
- Terrain normals are analytic from the heightfield; a proper AO bake can come later.
