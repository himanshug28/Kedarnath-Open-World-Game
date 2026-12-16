# Environment Visual Pass - Terrain, Trail, Vegetation, Mountains, Lighting

Goal: turn the bare prototype terrain into a lush, cinematic Himalayan trekking
environment while preserving the player controller and all existing gameplay.

## 1. What was wrong before

- The trail existed only as height flattening, so it was invisible from the camera.
- No vegetation, rocks, water or distant mountains: the landscape read as empty beige.
- The starting village terrace is intentionally flat, which made the spawn view look
  like a blank plane.
- Terrain material was a simple 4-colour blend with no strata, mud, gravel or detail.
- Lighting was generic: low sun energy, warm haze with no aerial perspective tuning.

## 2. What was added / changed

### Trail (physically part of the terrain - no floating strip)
- `terrain_heightfield.gd` now exposes a noise-warped trail distance and weight, so the
  trail width naturally varies (roughly 2-4 m) instead of being a perfect ribbon.
- Trail weight is baked into terrain chunk vertex colours (`terrain_chunk.gd`) and shaded
  in `terrain.gdshader` as dirt/gravel with muddy patches (dark, smoother).
- `trek_details.gd` adds stone steps on grades steeper than 15 percent, 600+ pebbles
  scattered along the trail, and the trail follows the terrain height exactly.

### Vegetation (MultiMesh, procedural, no external assets)
- `vegetation_factory.gd`: pine, deodar, shrub, grass, flower and rock meshes built from
  primitives with vertex colours and a baked wind-sway weight.
- `foliage.gdshader`: shared wind + vertex-colour material.
- `vegetation_scatter.gd`: placements filtered by slope, altitude treeline, trail and
  river distance, moisture and forest-patch noise (natural clumping, no uniform grid feel).
  4 x 4 cells of 128 m, each with its own MultiMesh nodes so visibility ranges give real
  near/far LOD (detailed trees near, simplified trees far, grass only within 55 m).
- Density: pc_high ~8.8k instances / pc_ultra ~11.8k / mobile_low ~2.4k.

### Mountain graphics
- `terrain.gdshader`: multi-layer blend of alpine grass, dry meadow, rock strata, snow and
  trail, with macro/detail/fine procedural noise - no stretched textures because there are
  no textures, only world-space procedural detail.
- `distant_world.gd`: a low-resolution outer terrain skirt (704 m radius, with collision) so
  the horizon never shows a void, three layered snowy peak silhouettes, and a respectful
  Kedarnath temple landmark silhouette at the far end of the trail.
- Atmospheric fog + aerial perspective for blue Himalayan depth.

### Lighting and atmosphere
- Morning sun, warm directional light with 4 PSSM shadow splits, soft angular shadows.
- ACES tonemapping, glow, SSAO, tuned fog, volumetric fog (PC), colour grade
  (contrast/saturation adjustments).
- `graphics_preset_applier.gd` applies the active preset to the environment + sun.

### Environment details
- `river_water.gd`: animated river ribbon along the carved channel with a procedural
  water shader, plus a waterfall sheet and mist particles.
- `trek_details.gd`: signposts along the trail, two prayer-flag lines, a rest area with
  benches and fire ring, and a wooden bridge over the river with ground-reaching supports.

### Graphics presets
`scripts/graphics/graphics_settings.gd` (autoload `GraphicsSettings`):

| Preset | Vegetation | Shadows | SSAO/SSIL/SSR | Volumetric fog |
|---|---|---|---|---|
| mobile_low | 0.20 | 45 m | off | off |
| mobile_medium | 0.35 | 70 m | off | off |
| mobile_high | 0.55 | 100 m | off | off |
| pc_high (default PC) | 0.75 | 160 m | SSAO only | on |
| pc_ultra | 1.00 | 220 m | SSAO + SSIL + SSR | on |

Android auto-selects `mobile_medium`; PC auto-selects `pc_high`.
Override for testing: `godot --path . -- --preset=pc_ultra` (user args are also read).

Renderer choice remains static per platform (Forward+ PC / Mobile Android); only the
above settings change at runtime.

## 3. Files touched in this pass

```
scripts/environment/terrain_heightfield.gd    trail weight/distance, normals, moisture, trail points
scripts/environment/terrain_chunk.gd           vertex colour baking (trail/moisture/macro)
shaders/terrain.gdshader                       multi-layer terrain material
scripts/environment/vegetation_factory.gd     NEW procedural vegetation meshes
shaders/foliage.gdshader                       NEW wind/vertex-colour material
shaders/rock_moss.gdshader                     NEW mossy rock material
scripts/environment/vegetation_scatter.gd     NEW MultiMesh scatter + LOD
scripts/environment/distant_world.gd          NEW outer skirt, distant peaks, temple landmark
shaders/mountain_stream.gdshader               NEW animated water
scripts/environment/river_water.gd             NEW river ribbon + waterfall + mist
scripts/environment/trek_details.gd            NEW steps, pebbles, signs, flags, rest area, bridge
scripts/graphics/graphics_settings.gd          NEW preset autoload
scripts/graphics/graphics_preset_applier.gd    NEW applies preset to environment
scenes/environment/terrain_prototype.tscn      wired all systems, new lighting
scenes/world/world.tscn                        unchanged gameplay wiring
scenes/player/player.tscn                      camera far plane 4000 m for distant peaks
project.godot                                 GraphicsSettings autoload
scripts/ui/touch_controls.gd                   --touch from user args
```

## 4. Testing

```powershell
$godot = "$env:LOCALAPPDATA\Programs\Godot\Godot_v4.7.2-stable_win64_console.exe"
& $godot --headless --path . res://tests/smoke_test.tscn
& $godot --headless --path . res://tests/player_movement_test.tscn
& $godot --headless --path . res://tests/terrain_test.tscn
& $godot --headless --path . res://tests/save_test.tscn
```

All four pass. Verified numbers: vegetation 8,838 instances / 97 MultiMesh nodes
(pc_high); 11,852 / 98 (pc_ultra); 2,381 / 88 (mobile_low); 7 stone steps; player rests
exactly on the terrain (3.50 = 3.50) and keeps colliding while walking.

Rendered on the RTX 2050 (Forward+, Vulkan 1.3.277):
`exports/screenshot_ultra.png`, `exports/screenshot_env_v2.png`, `exports/screenshot_mobile_low.png`.

## 5. Expected result

From the trailhead you see a dirt/gravel trail winding into green pine and deodar
forest, grass and shrubs along the path edges, mossy rocks, snowy peak silhouettes
under a hazy blue sky, and the river glinting in the valley, with a warm morning sun
and soft shadows.

## 6. Common problems and fixes

| Symptom | Cause | Fix |
|---|---|---|
| Scene loads but vegetation missing | `GraphicsSettings` autoload missing | Check `project.godot` autoloads; run smoke test. |
| `--preset` ignored | Passed before `--` on some builds | Settings reads both engine and user args now. |
| Distant peaks invisible | Fog too dense / camera far too small | Keep `fog_density` <= 0.002 and camera `far` >= 3000. |
| Trail looks flat / no dirt | Vertex colours not baked | Ensure chunks are rebuilt (`terrain_chunk.gd` bakes COLOR); delete `.godot` import cache if stale. |
| Bridge floating | Bank heights changed | Supports sample terrain height at build time; rerun if the heightfield changes. |
| Slow startup | Vegetation scatter runs in `_ready` | Use the mobile preset on Android / raise LOD distances on PC. |

## 7. Known limitations

- No imported texture or model assets yet; everything is procedural primitives.
- Trees/rocks use per-cell visibility-range LOD, not true per-instance LOD or impostors.
- Occlusion culling is not baked; chunk streaming + visibility ranges do the culling.
- Water has no reflections yet (planned for the water milestone).
- Audio and the devotional system remain for their own milestones.
