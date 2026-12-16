# Milestone 1 + 2 - Project Setup, Player and Camera

Engine: Godot 4.7.2 stable | Language: GDScript | Project root: repository root (`.`)

---

## 1. What was built

| Area | Status |
|---|---|
| Godot project, folder structure, metadata | Done |
| Forward+ PC renderer + Mobile Android override | Done |
| Main menu (New Game / Continue / Quit) | Done, Continue disabled until a save exists |
| Pause menu (Resume / Save / Main Menu) | Done |
| Versioned JSON save/load | Done (position, checkpoint, progress, play time) |
| Third-person player controller | Done (walk, run, sprint, jump, climb) |
| Over-the-shoulder camera with collision + zoom | Done |
| Stamina system (sprint/climb drain, regeneration) | Done |
| Interaction ray + prompt + signpost | Done |
| HUD (stamina, prompt, notifications, debug) | Done |
| Android touch controls (joystick, drag camera, buttons) | Done |
| Test environment (ground, slope, stairs, climb wall, trees, rocks) | Done |
| Automated tests | `tests/smoke_test.tscn`, `tests/player_movement_test.tscn` |

---

## 2. Key files

```
project.godot                          Project settings, input map, renderer overrides
icon.svg                               Main menu / window icon
README.md
scripts/
  core/game_state.gd                   Autoload: save system + scene changes
  core/touch_bridge.gd                 Autoload: touch UI <-> gameplay bridge
  player/player.gd                     CharacterBody3D controller
  player/trekker_visual.gd             Procedural mannequin + animation (M2 stand-in)
  camera/third_person_camera.gd         Orbit camera with collision/zoom
  environment/world.gd                 World root, applies loaded save spawn
  environment/signpost.gd              Example interactable
  ui/main_menu.gd  ui/pause_menu.gd  ui/hud.gd
  ui/touch_controls.gd  ui/virtual_joystick.gd
  ui/mountain_backdrop.gd              Procedural menu mountains
shaders/test_ground.gdshader
resources/ui/trek_theme.tres
scenes/
  player/player.tscn
  world/world.tscn
  environment/test_environment.tscn
  environment/props/pine_tree.tscn  rock.tscn  signpost.tscn
  ui/main_menu.tscn  hud.tscn  pause_menu.tscn  touch_controls.tscn
tests/
  smoke_test.tscn/.gd   player_movement_test.tscn/.gd   screenshot.tscn/.gd
```

---

## 3. Scene hierarchies

### Player (`scenes/player/player.tscn`)

```
Player (CharacterBody3D)  [scripts/player/player.gd]  group: player
  CollisionShape3D        CapsuleShape3D (r 0.35, h 1.8) at y 0.9
  TrekkerVisual (Node3D)  [scripts/player/trekker_visual.gd]
  CameraRig (Node3D)      [scripts/camera/third_person_camera.gd], top_level = true
    Camera3D              current, fov 70, near 0.08, far 800
      InteractRay (RayCast3D)  target (0,0,-3), mask = layer 4 (Interactables)
```

Inspector highlights: collision layer = Player (2), mask = World (1), `floor_snap_length` 0.3.
Controller exports: walk 3.2 / run 5.4 / sprint 7.4 m/s, jump 5.4, gravity scale 1.7,
coyote time 0.12 s, jump buffer 0.12 s, stamina 100.

### World (`scenes/world/world.tscn`)

```
World (Node3D)                [scripts/environment/world.gd]
  TestEnvironment (instance)  Lighting, ground, props
  Player (instance)           spawn (0, 1.2, 6)
  HUD (CanvasLayer 5)
  TouchControls (CanvasLayer 10)
  PauseMenu (CanvasLayer 20)
```

### Test environment (`scenes/environment/test_environment.tscn`)

```
TestEnvironment
  WorldEnvironment   ProceduralSky (golden hour), ACES tonemap, glow, fog,
                     volumetric fog, SSAO
  Sun (DirectionalLight3D)  rotation (-38, -32, 0), warm light, shadows 120 m
  Ground             StaticBody3D + 180x180 plane + 180 m box collision
                     (shader: shaders/test_ground.gdshader)
  Slope              Walkable 16 degree ramp
  Stairs             5 low steps (capsule can step up each 0.15 m rise)
  ClimbWall          group "climbable" - hold forward to climb
  PineTree1..8       Instanced prop scene
  Rock1..4           Instanced prop scene
  Signpost           Interactable (layer 4)
```

### Touch controls (`scenes/ui/touch_controls.tscn`)

```
TouchControls (CanvasLayer 10) [scripts/ui/touch_controls.gd]
  Root (Control)
    CameraDragArea (Control, full screen, handles drag)
    Joystick (Control, bottom-left 200x200) [virtual_joystick.gd]
    Buttons (Control)
      JumpButton / SprintButton / InteractButton / ChantButton (96x96)
      PauseButton (68x68, top-right)
```

Visible only when the platform reports a touchscreen, is Android/mobile, or the game is run with `--touch`.

---

## 4. Renderer configuration

`project.godot`:

```ini
[rendering]
renderer/rendering_method="forward_plus"          # PC default
renderer/rendering_method.mobile="mobile"         # Android override
textures/vram_compression/import_etc2_astc=true   # Android texture compression
anti_aliasing/quality/msaa_3d=2                   # PC: 4x MSAA
anti_aliasing/quality/msaa_3d.mobile=0
lights_and_shadows/directional_shadow/size=4096
lights_and_shadows/directional_shadow/size.mobile=1024
environment/ssao/quality=2   ... .mobile=0
environment/ssil/quality=1   ... .mobile=0
```

This is the official Godot mechanism for per-platform settings: PC uses Forward+ with high-quality
effects, while an Android export build automatically uses the Mobile renderer with cheaper
equivalents. The same scenes and gameplay scripts run on both. Runtime-switching between renderers
is not supported by Godot and is not attempted.

---

## 5. How to play / verify

1. Open the project in Godot 4.7.2 and press F5. The **main menu** appears with a procedural
   Himalayan backdrop.
2. Click **New Game**. The world loads at the test clearing.
3. Move with WASD, look with the mouse, scroll to zoom, Shift to sprint (stamina bar drains),
   Space to jump, E to read the signpost, Esc to pause. Left-click captures the mouse again.
4. Walk up the stone ramp and the low steps; climb the tall wall by holding W against it.
5. Pause menu: **Save Trek**, quit to menu, then **Continue** re-appears enabled on the menu and
   restores your position.

Android: export with the Mobile renderer (export templates required), install on the OnePlus Nord CE 6,
then use the joystick, drag anywhere else to look, and the RUN / JUMP / USE / CHANT / II buttons.

Expected result: 60 FPS on the RTX 2050 at 1080p in this test scene; touch layout appears on Android.

---

## 6. Tests

```powershell
$godot = "$env:LOCALAPPDATA\Programs\Godot\Godot_v4.7.2-stable_win64_console.exe"
& $godot --headless --path . res://tests/smoke_test.tscn
& $godot --headless --path . res://tests/player_movement_test.tscn
```

Results in this environment:

```
[SMOKE] ALL TESTS PASSED          (10 scenes load, 9 input actions verified)
[TEST] Player moved 2.285 m
[TEST] Jump raised player 0.92 m
[TEST] PASS: third-person movement + jump work
```

A real GPU render was also captured successfully on the RTX 2050 with
`Vulkan 1.3.277 - Forward+` (`tests/screenshot.tscn`).

---

## 7. Common errors and fixes

| Symptom | Cause | Fix |
|---|---|---|
| `Failed to load script ... Parse error` after editing | GDScript syntax error or a Variant typed with `:=` | Read the reported file/line; annotate the type (`var x: Variant = ...`). Warnings marked as errors must be fixed. |
| Player falls through the ground | Collision layer/mask mismatch | Ground must be on layer 1 (World); player mask must include layer 1. |
| Camera clips inside rocks | Rig `collision_mask` wrong | Keep it set to layer 1 (World) and give the camera a margin. |
| Touch buttons do not appear on PC | Touch UI auto-hidden on desktop | Run with `--touch`. |
| Continue button stays disabled | No save file yet | Pause in game -> Save Trek, or start a new game and save. |
| Android build opens in Forward+ | Export uses base renderer setting | Use a project setting override (`.mobile`) as configured; keep the Android preset on Mobile. |
| Slow FPS on Android | Advanced effects active | Mobile renderer already disables MSAA/SSAO/SSIL via project overrides; reduce shadow size/vegetation in the graphics preset system (later milestone). |

---

## 8. Known limitations (honest list)

- The player model is a **procedural primitive mannequin** with procedural animation. The Blender
  trekker model, real animations (walk/run/jump/climb/idle/turn) and trekking gear arrive in
  Milestone 9.
- Terrain is a **flat prototype clearing**, not the Himalayan terrain yet. Terrain3D is not
  installed (addon not present offline); the mesh-based fallback terrain is planned for Milestone 3.
- No audio assets yet: buses/music/ambience and the devotional system come in later milestones.
- Settings screens (graphics/audio/controls) are planned with the graphics preset system; no dead
  buttons were added in their place.
