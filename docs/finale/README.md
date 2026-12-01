# Bow trap: pre-battle cutscene

The return across the bridge fades to black, loads the existing story arena behind the fade, and plays `bow_trap`. The fight remains inactive and player controls remain disabled until the cinematic ends. The final 0.15-second crimson-white impact flash removes the overlay directly onto the existing arena.

## Files

```text
assets/finale/
  t_ascetic_welcome.png
  t_ascetic_holding.png
  t_pole_betal.png
  t_ascetic_command.png
  t_ascetic_kneel.png
  t_vikram_strike.png
  t_ascetic_rising.png
data/bow_trap.json
scenes/cutscene/
  CutscenePlayer.tscn           existing reusable player
  BowTrapPreview.tscn          standalone F6 preview
scripts/finale/
  bow_trap_renderer.gd         extends existing story renderer
  bow_trap_layer_builder.gd    extends existing layer builder
  hit_stop.gd
  name_card.gd
  ward_flare.gd
  finale_flow.gd               reveal and boss-intro flow
scripts/cutscene/cutscene_player.gd
scripts/intro/subtitle_player.gd
scripts/level/forest_level.gd  connects story arena entry
tests/bow_trap_smoke.gd
tests/bow_trap_capture.gd
docs/finale/
  README.md
  image_prompts.txt            exact user prompt set
output/bow_trap/               rendered review frames
```

Existing flames, aura, additive eyes, fog, grain, vignette, audio, subtitle, skip ring, camera shake and silhouette shaders are reused. No second cutscene player or combat implementation was added.

## Assets and prompts

Seven individual raster images were generated with the built-in image generation tool using the exact prompt bodies saved in `image_prompts.txt`, prefixed only with: `Use case: illustration-story. Asset type: individual full-frame 2D game cutscene PNG layer. Generate ONLY this one asset, no sheet, no labels.`

The final project copies live in `res://assets/finale/`. They retain their white backgrounds; the existing silhouette shader removes white at runtime. Reused scenery remains in `assets/intro/` and `assets/finale/`. Original generation files remain in the Codex generated-images directory. Image dimensions are read at runtime; generated framing varies slightly from the requested nominal sizes, so individual pose scales and offsets were tuned in JSON after rendering in Godot.

## Preview and tune

Open `scenes/cutscene/BowTrapPreview.tscn` and press F6. Runtime is 32.1 seconds plus brief transition/impact time. Hold a key, mouse button or controller button for 0.6 seconds to skip. In debug builds, 1–3 select shots and F3 toggles anchor markers. Eye positions, lamp positions, ward contact, sigil position, timings, camera pivots, tints, shadows and rims are all in `data/bow_trap.json`.

Layer `show_at`/`hide_at` are seconds within the shot. Layer keyframes use `{t,x,y,scale,rot,ease}`; x/y are screen fractions, rotation is degrees, and ease is `smooth` or `linear`. Layer `fade_in`/`fade_out` accept durations; the older helpers' `enter_fade`/`exit_fade` names also work. `swap_flash: true` inserts a 0.15-second pose flash. Backgrounds use 120% cover overscan; subject layers additionally use per-pose scales and offsets to fit the cinematic safe area.

Set B3's `name_card.enabled` to false to hide the title. Audio entries support play, stop and fade_out. Drone, wind, binding, sword and drum cues use existing project audio. Bell tinkles, ward hum and laughter retain null paths until suitable recordings are supplied. Null audio never blocks playback.

## Signals and handoff

`CutscenePlayer.play("res://data/bow_trap.json")` pauses the tree and restores its prior pause state on completion or stop. The public signals are:

```gdscript
signal cue_emitted(cue_name: String)
signal sequence_handoff(sequence_id: String, data: Dictionary)
signal sequence_finished(sequence_id: String)
```

Listen to `cue_emitted` for `boss_music` if the game's music controller should switch at 11.4 seconds of B3. This cue is emitted exactly once, including on early skip. Listen to `sequence_handoff` for the editable anchors, zoom, ward and lamp state. Required cues arrive first; the overlay is hidden and pause restored before handoff, followed by sequence_finished. The existing forest arena adapter listens through `FinaleFlow.boss_intro_finished` to enable its existing fight.

`FinaleFlow.on_boss_trigger_reached()` is a reusable entry point. Its `begin_boss_fight(data)` remains an empty integration stub as requested. The existing forest adapter handles the actual activation externally. Handoff anchors are metadata available to future arena staging; the current arena keeps its authored spawn positions.

## Verification

Run Godot with `--headless --path <project> --script res://tests/bow_trap_smoke.gd`. It checks asset loading, all three shots, ward/hit-stop timing, title visibility, required cue ordering, skip handling, pause restoration and integration with the story arena. `tests/bow_trap_capture.gd` captures welcome, whisper, ward and title frames with the Compatibility renderer to `output/bow_trap/`.

## Assumptions

- The bridge return gate is the intended start point; the earlier Betal reveal remains separate.
- The existing arena must be loaded before the cinematic ends to permit an immediate impact cut. No combat AI, damage or attack code changes are required.
- Existing sound clips can serve as interim drone, wind, grip, sword and drum sounds. The three remaining audio slots are intentionally silent.
- Four lamps are shown during the cinematic; `lamps_lit: 3` is preserved in the handoff exactly as supplied.
- The default project stretch aspect is keep, with the existing 1920×1080 canvas_items configuration.
