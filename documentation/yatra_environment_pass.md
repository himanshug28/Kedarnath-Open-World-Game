# Yatra Environment Pass - Matching the Kedarnath Route Reference

Goal: rebuild the environment toward the real Kedarnath trekking route photo:
a wide stone-paved uphill path, lush green meadows, enormous Himalayan walls,
trek infrastructure and Indian Yatra pilgrims - without touching the player
controller, camera, gameplay, UI or save system.

## 1. Stone-paved trekking path

- The trail is carved into the heightfield (wider bench now, ~5-6 m). The
  stone road is one continuous spline-based ribbon mesh
  (`scripts/environment/trail_road.gd`): 917 rows along the smoothed trail
  centreline, split into 8 connected segments (538 m), every vertex a few
  centimetres above the terrain surface - no floating strip, gaps or raised
  blocks.
- `shaders/stone_road.gdshader` draws domain-warped Voronoi flagstones with
  per-stone grey/beige tones, thin dark joints, hairline cracks, weathering
  stains, moss in damp joints, a procedural relief normal and PBR roughness
  using the ribbon's UVs (U across, V along the trail in metres).
- `terrain.gdshader` now only paints the packed dirt/gravel shoulder under and
  beside the road, blending its edges into the meadow. Terrain collision
  (HeightMapShape3D) follows the same heights the player walks on, so the road
  adds no vertical walls; `trek_details.gd` keeps only verge pebbles.

## 2. Green Himalayan landscape

- Terrain palette reworked: bright alpine grass, meadow green, dry grass only on
  exposed ridges; snow line raised from ~82 m to ~118 m so the valley reads green.
- Grass is denser, brighter and excluded from the paved path (starts 4 m out);
  shrubs start 4.5 m out; trees 6 m out.
- Rocks are now embedded into the terrain (`h - 0.4 * scale.y`) so they never
  float, and large mossy boulders were added as a separate MultiMesh category.
- Pine density reduced so meadows dominate like the reference.

## 3. Massive Himalayan mountains

- `distant_world.gd` now builds three continuous mountain walls (near 640 m,
  mid 980 m, far 1380 m radius) with heights 300-1050 m, three vertex rows per
  segment (base, shoulder, jagged top), inward normals, shaded vertex colours
  with snow streaks, plus deep valleys in the ridge profile.
- They dominate the horizon at roughly 30-40 degrees of vertical view angle.
- Fog and aerial perspective tuned (density 0.0009, lighter blue-grey) so layers
  recede naturally instead of disappearing.

## 4. Trek infrastructure (`trek_infrastructure.gd`)

- Utility poles every ~60 m with crossarms and three sagging overhead cables
  (poles, arms and cable segments are MultiMeshes - three draw calls total).
- Three green-roofed stone trekking shelters with benches and sign boards.
- Stone retaining walls on the downhill side of three trail stretches.
- Existing signposts, prayer flags, rest area, bridge, river and waterfall kept.

## 5. Pilgrims (`scripts/npcs/`)

- `pilgrim_npc.gd`: procedurally built Indian Yatra pilgrims - men, women,
  elderly (white hair, beard, hunch, slower), children, with shawls/scarves,
  dhotis/leggings, backpacks, walking sticks and cameras. Procedural walk cycle,
  idle, sitting rest and photo poses.
- `pilgrim_manager.gd`: groups of 1-6, both directions (62% uphill), speed
  variation, natural spacing (they slow down behind each other), and seamless
  wrap-around on the 550 m trail. Density scales with the graphics preset.
- Counts: PC high 44, PC ultra 57, Android medium ~13.

## 6. Lighting

- Brighter daylight sun (energy 2.0, warmer), higher ambient sky energy, lighter
  fog, stronger saturation (1.14) and a procedural cloud layer plane
  (`clouds.gdshader`) for natural cloud cover.

## 7. Technical diagnosis (the problems in the old screenshot)

| Problem | Cause | Fix |
|---|---|---|
| Blue-grey ground | Cold fog/lighting and rock/snow colours dominating | Green meadow palette, raised snow line, warmer brighter light, less blue fog |
| Black river strip | Very dark water albedo + low alpha | Brighter turquoise water colour and foam |
| Floating rocks | Rock centres placed only 0.12 m below terrain | Embedded by 40% of their height |
| Disconnected path | No actual path geometry - only height flattening | Continuous spline road mesh hugging the terrain + gravel shoulder |
| Repetitive low-poly vegetation | Single cone tree, uniform distribution | Forest-patch noise, scale/rotation/colour variation, multiple species, denser grass |

## 8. Performance presets

Renderer remains Forward+ (PC) / Mobile (Android). Presets scale vegetation,
shadow distance, SSAO/SSIL/SSR, volumetric fog, view distance and now NPC
density (`GraphicsSettings.npc_density`). Override with `--preset=pc_ultra`.

## 9. Validation

```powershell
$godot = "$env:LOCALAPPDATA\Programs\Godot\Godot_v4.7.2-stable_win64_console.exe"
& $godot --headless --path . res://tests/smoke_test.tscn
& $godot --headless --path . res://tests/player_movement_test.tscn
& $godot --headless --path . res://tests/terrain_test.tscn
& $godot --headless --path . res://tests/save_test.tscn
& $godot --headless --path . res://tests/pilgrims_test.tscn
```

Results: smoke all scenes; player moves 2.285 m and jumps 0.92 m; player stands
exactly on terrain (3.50 = 3.50) before and after walking; save round-trip; 44
pilgrims spawned and all moving, ground contact verified, trail continuous.

Renders: `exports/screenshot_yatra_final.png`, `exports/screenshot_yatra_mobile.png`.

## Known limitations

- All art is still procedural primitives (no imported models/textures).
- Pilgrim animation is procedural; skinning/real animations come with Blender assets.
- Occlusion culling is not baked; chunk streaming + visibility ranges are used.
- Counts are prototype-scale (44 pilgrims on one 512 m terrain section).
