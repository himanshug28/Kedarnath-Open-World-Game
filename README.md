# Kedarnath Dham

An independent third-person devotional trekking game prototype made with Godot 4.7.2 and GDScript. The experience follows a fictionalized Gaurikund-to-Kedarnath journey through Himalayan terrain, with a temple visit, pilgrims, dialogue, and devotional chants.

> **Independent fan-made project:** This project is not official, endorsed, sponsored, or affiliated with Kedarnath Temple authorities or the temple administration.

## Status

The playable project includes the trek environment, player controller, temple interactions, pilgrims, menus, save system, devotional dialogue, and Android touch controls. Export presets are configured for Windows and Android, but **exported Windows and Android builds are still pending verification**. Android compatibility has not been verified on a real device.

## Features

- Third-person movement, camera, sprinting, jumping, climbing, and interaction.
- Streamed Himalayan terrain, a stone pilgrimage trail, river and waterfall, vegetation, shelters, and prayer flags.
- A procedural Kedarnath-inspired temple precinct with footwear, doors, entry, darshan, and parikrama interactions.
- Procedurally animated pilgrims, Hindi dialogue, chant options, and subtitle fallback when recordings are missing.
- Main and pause menus, versioned save/load, graphics presets, and Android touch controls.
- Devanagari UI and sign text rendered with Noto Sans Devanagari; its SIL Open Font License is in [`assets/fonts/OFL.txt`](assets/fonts/OFL.txt).

## Screenshots

<img width="1592" height="890" alt="Screenshot 2026-12-16 193143" src="https://github.com/user-attachments/assets/a0447bb3-05f1-4c10-b81e-d3ba614bbadc" />
<img width="1600" height="892" alt="Screenshot 2026-12-16 193322" src="https://github.com/user-attachments/assets/ec109f81-a8e1-483c-8646-7ba68dfc3056" />


## Requirements

- Godot **4.7.2 stable**.
- A Windows PC with a Vulkan-capable graphics device for the desktop renderer.
- Android export requires the matching Godot export templates and Android SDK/JDK setup. A real-device test is still pending.

## Install and run

1. Clone or download this repository.
2. Open the project root's `project.godot` file in Godot 4.7.2.
3. Press **F5** to run the main menu, or run from a terminal in the project root:

   ```sh
   godot --path .
   ```

To preview the touch-control layout on desktop, run:

```sh
godot --path . --touch
```

## Controls

| Action | Windows | Android |
|---|---|---|
| Move | WASD | Virtual joystick |
| Camera | Mouse movement / wheel | Drag on the screen |
| Sprint | Shift | Hold RUN |
| Jump | Space | JUMP |
| Interact | E | USE |
| Chant | C | CHANT |
| Pause | Esc | Pause button |

## Tests

The project includes headless suites for scene loading, movement, terrain, trail continuity, temple interactions, chanting, save/load, pilgrims, and dialogue. From PowerShell at the project root:

```powershell
$tests = @('smoke_test','player_movement_test','terrain_test','trail_test','temple_test','chant_test','save_test','pilgrims_test','dialogue_test')
foreach ($test in $tests) {
  godot --headless --path . --scene "res://tests/$test.tscn"
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}
```

## Save data

The game stores its versioned save at `user://kedarnath_save.json` in Godot's per-user application data directory. Saving is available from the pause menu.

## Known limitations

- Windows and Android exports have not yet been verified. Android compatibility must not be claimed until an Android build has been tested on a real device.
- No licensed devotional voice recordings are bundled. Missing recordings fall back to subtitles; see [`assets/audio/devotional/README.md`](assets/audio/devotional/README.md) before adding recordings.
- The game is an offline, single-player prototype. It has no cloud saves, online services, wildlife, or mission systems.
- The project-wide code and asset license has not been selected. The Noto font's OFL license covers that font only, not the game code or other assets.
