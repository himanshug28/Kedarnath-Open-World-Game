# Pilgrim Conversation & Devotional Chanting System

Adds talkable Yatra pilgrims, Hindi/Hinglish branching conversation, and
call-and-response "Har Har Mahadev" chanting - fully offline, integrated into
the existing project without changing terrain, player, camera or trekking.

## Player flow

1. Walk up to a pilgrim -> the interaction ray hits their `InteractionArea`
   (layer 4) and the HUD shows **"Press E to Talk"**.
2. Press E (or the Android USE button) -> the conversation panel opens, the
   player freezes, the pilgrim stops, turns to face the player and plays a
   talking / Namaste animation.
3. Choose topics (3 rotating options), chant, or say goodbye.
4. Press E or ESC (or the X button) -> the panel closes and the pilgrim
   resumes trekking exactly where they left the trail.

## Dialogue system

- `scripts/npcs/dialogue_manager.gd` (autoload `DialogueManager`): loads the
  dialogue database, picks personalities, avoids repeating the same topics per
  NPC, and emits signals to the UI.
- `resources/dialogue/pilgrim_dialogue.json`: 12 topics plus 6 openings and 3
  farewells, each authored for **male, female and elderly** pilgrims =
  **63 distinct NPC lines**. Chant lines live here too.
- `scripts/ui/dialogue_ui.gd` + `scenes/ui/dialogue_ui.tscn`: immersive panel
  with NPC identity, typewriter text, numbered options, keyboard (1-5) and tap
  support.

## Chanting

- `scripts/npcs/chant_manager.gd` (autoload `ChantManager`):
  - Player-initiated chant: the pilgrim shouts "HAR HAR MAHADEV!".
  - Nearby pilgrims (up to 4 within 25 m) answer "JAI BABA KEDAR!" with a
    short stagger; a distant pilgrim sometimes answers too.
  - Occasional spontaneous chants along the route (22-45 s timer, only near
    the player, never during a conversation).
  - Global and per-NPC cooldowns prevent repetition.
- Each chant shows a fading 3D subtitle bubble above the pilgrim and raises
  their hands (`chant_pose`).

## Audio

Real Hindi devotional recordings are **not bundled** (none could be obtained
with a proper license offline). The audio system is fully wired:

- `scripts/audio/devotional_audio_manager.gd` (autoload
  `DevotionalAudioManager`) creates Music / Ambience / Voice / TempleBells / SFX
  buses, adds a reverb to the Voice bus, and plays `AudioStreamPlayer3D` cues
  with distance attenuation.
- Drop original or licensed recordings into `assets/audio/devotional/` with
  the names listed in its README (`har_har_mahadev_male`, `jai_baba_kedar`,
  `group_chant`, `temple_bell`, ...) and they are picked up automatically.
- Until then, chanting is subtitle-only: one clear log line is printed per
  missing cue; no robotic voice is ever faked.

## Files

```
scripts/npcs/dialogue_manager.gd          Conversation state (autoload)
scripts/npcs/chant_manager.gd             Call-and-response chanting (autoload)
scripts/npcs/pilgrim_interaction_area.gd  Layer-4 ray target on each pilgrim
scripts/audio/devotional_audio_manager.gd Positional audio + bus setup (autoload)
scripts/ui/dialogue_ui.gd                Conversation panel logic
scenes/ui/dialogue_ui.tscn               Conversation panel scene
resources/dialogue/pilgrim_dialogue.json Hindi/Hinglish dialogue database
assets/audio/devotional/README.md        Exact recording filenames expected
assets/audio/ambience/README.md          Ambience filenames expected
tests/dialogue_test.tscn/.gd             Automated conversation/chant test
tests/dialogue_screenshot.tscn/.gd       Renders the open dialogue panel
```

Pilgrims (`scripts/npcs/pilgrim_npc.gd`) gained: `pilgrim` group, interaction
area, `variant_key` (male/female/elder), display name, talk state with
face-player rotation, talking animation, Namaste and chant poses, and 3D
subtitle bubbles. `scripts/player/player.gd` only gained
`interact_ray.collide_with_areas = true`; `scripts/ui/pause_menu.gd` ignores
pause while a conversation is open.

## Testing

```powershell
$godot = "$env:LOCALAPPDATA\Programs\Godot\Godot_v4.7.2-stable_win64_console.exe"
& $godot --headless --path . res://tests/dialogue_test.tscn
& $godot --headless --path . res://tests/smoke_test.tscn
& $godot --headless --path . res://tests/pilgrims_test.tscn
& $godot --headless --path . res://tests/player_movement_test.tscn
& $godot --headless --path . res://tests/terrain_test.tscn
& $godot --headless --path . res://tests/save_test.tscn
```

Verified: 63 dialogue variations, conversation opens/closes, NPC enters and
leaves the talk state, chant triggers group responses, NPC resumes trekking,
audio fallback returns false without crashing, interaction area is on layer 4
with the "Press E to Talk" prompt.

## Known limitations

- No recorded voices are bundled; chanting is subtitle-only until you add
  licensed audio files.
- The conversation UI is mouse/touch/keyboard driven; no voice input.
- Dialogue is Hinglish in Latin script (the Godot default font does not
  include Devanagari glyphs).
