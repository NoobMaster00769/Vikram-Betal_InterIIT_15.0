# Boss defeat and credits

Winning the existing final boss fight now hides the combat HUD and fades to black over 0.65 seconds. The shared CutscenePlayer plays `boss_defeat`, followed by `credits`. When credits finish, FinaleFlow emits `game_complete`; the forest adapter returns to the main menu. The old victory banner is suppressed. Player defeat behavior and combat rules are unchanged.

## Files

```text
assets/finale/
  d_ascetic_collapse.png
  d_robe_heap.png
  d_vikram_weary.png
  d_pole_empty.png
  d_betal_free.png
  d_betal_fly.png
  d_dawn_sky.png
data/
  boss_defeat.json
  credits.json
scenes/cutscene/
  BossDefeatPreview.tscn
  CreditsPreview.tscn
scripts/finale/
  ending_renderer.gd
  ending_layer_builder.gd
  crack_overlay.gd
  ash_particles.gd
  finale_flow.gd                 extended existing flow
scripts/cutscene/cutscene_player.gd
scripts/intro/flame.gd
scripts/intro/subtitle_player.gd
scripts/level/forest_level.gd    victory fade and menu adapter
scripts/level/jungle_boss_fight.gd  presentation signal; no combat changes
shaders/silhouette_cutout.gdshader
tests/
  ending_smoke.gd
  ending_playthrough.gd
  ending_capture.gd
  jungle_boss_smoke.gd           updated victory expectations
docs/finale/
  ENDING.md
  ending_image_prompts.txt
  ending_instructions.txt
  ending_source_bundle.txt      complete source, labeled with paths
output/ending/
  backfire.png
  release.png
  tales.png
  home.png
  credits.png
```

## Preview

Open `scenes/cutscene/BossDefeatPreview.tscn` and press F6 for the four ending shots. Open `CreditsPreview.tscn` and press F6 for the credit roll. These standalone previews stop at their final frame; the real victory flow chains both sequences and returns to the menu.

Hold any key, mouse button or controller button for 0.6 seconds to skip a sequence. Release before holding again to skip the next sequence. In debug builds, 1-4 select ending shots and F3 shows anchor markers.

## Data and placement

All shot durations, layer paths, placements, colors, effects, dialogue, music cue slots and credit blocks live in the JSON files. The ending runs for 43 seconds plus transition time; credits run for 48 seconds plus their final fade.

`anchor_mode` supports `native`, `content_center` and `content_bottom_center`. Non-white bounds are scanned once per texture path and cached for the sequence. `fit` limits the visible content width and height. With content placement, keyframe x/y are absolute normalized anchors; with native placement they are normalized offsets. Keyframes also support scale, rotation and alpha. Native sky/far layers use 120% center overscan, native mid layers use 120% bottom-center overscan, and native subject/foreground layers use 110% bottom-center overscan. Explicit content fit determines the size of content-anchored figures. The JSON's ground anchors use 0.91 to keep feet above the lower cinematic bar, and the pole was inset slightly to stay inside the camera push.

`dissolve` animates every silhouette copy, including its rim and shadow. `fracture` provides the five-flicker sigil effect; cracks, ash, reversed energy, lamp extinguishing, slash streaks and teal sparks are data-driven. Existing aura, flames, eyes, sparkles, fog, subtitles, audio, grain, vignette, hit stop and skip UI are reused. No new cutscene engine or addon was created.

## API and integration

```gdscript
cutscene_player.play("res://data/boss_defeat.json", {"outcome": "victory"})
```

The optional start-data dictionary is copied onto the ending renderer for an integration to inspect. It does not override the authored sequence. `sequence_finished`, `cue_emitted` and `sequence_handoff` remain available on the existing player. Required cues are emitted once before completion even on early skip. In this ending, `music_victory` is required; credits similarly emit `credits_complete`.

`FinaleFlow.on_boss_defeated()` chains defeat to credits, then emits `game_complete`. The existing forest scene handles its menu destination separately. The fight emits a single `boss_defeated` presentation signal when it has already resolved victory. No damage, health, phase AI, arena or attack rules were added or changed.

## Images and sound

The seven final raster assets are saved in `res://assets/finale/`. They were generated with the built-in image generation tool using the exact supplied prompt bodies saved in `ending_image_prompts.txt`, prefixed with: `Use case: illustration-story. Asset type: single full-frame PNG game cutscene layer. Generate ONLY this asset, no sheet or labels.` White backgrounds are preserved for runtime cutout rendering.

The empty-pole image received one built-in image edit: remove the generated three-pronged ornament and replace it with a small plain round cap, preserving the crossbar, cords, bells, stones, composition and black-on-white silhouette. The final selected edit is the project asset; original generated files remain in the Codex generated-images folder. Runtime dimensions are read from each texture.

Existing drone, wind and sword sounds are reused. The approved Indian music is now implemented through settings.score. New bespoke sound-effect slots remain null-safe placeholders. See ../music/SCORING.md and ../music/LICENSES.md for musical timing, attribution and provenance. No contributor names were provided; credits contain the title, three tales, Godot acknowledgement, music attribution and thanks. Add contributor credit blocks directly to `credits.json`.

## Verification

- `tests/ending_smoke.gd`: assets, bounds and fit, absolute placement, dissolve, hit stop, Unicode glyphs, cue order, credits scrolling, skip, pause restoration, actual victory integration and menu return.
- `tests/ending_playthrough.gd`: the entire victory, four-shot cutscene and credits play without skipping and return to an unpaused menu.
- `tests/jungle_boss_smoke.gd`: existing combat regression suite, with victory presentation expectations updated.
- `tests/bow_trap_smoke.gd`: pre-battle cutscene regression checks.
- `tests/ending_capture.gd`: rendered review frames from the Compatibility renderer.

Run tests with `Godot.exe --headless --path <project> --script res://tests/ending_smoke.gd`. `--fixed-fps 60` accelerates deterministic full-playthrough checks.

## Assumptions

The supplied instruction file ends midway through B3, after the words `Subtitles (betal): at 0.6 s`. The remaining B3 dialogue, B4 timing/dialogue/staging, title card and complete credits content/timing were authored to complete the summary at the top of that file. These inferred additions are entirely editable in JSON. B4 has Betal fly back to his tree and float among its branches. The real game returns to the existing main menu after credits; the flow's game_complete signal remains reusable. No contributor names, licensed music or new voice recordings were invented.
