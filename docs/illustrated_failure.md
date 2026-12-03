# Illustrated failure screen

The game keeps one frame for the illustration while the player watches the death play out. For Pabuji's combat defeat and Marvi's capture, the book captures the authored pose as the animation reaches it. The parchment opens after roughly two seconds of death animation and aftermath. The view pushes toward the left page while the quill draws, then pulls back to the full spread. Retry is available as soon as the book opens. Less menu motion shows the completed page without the opening animation or camera movement. A missing frame still leaves Retry available.

The book holds the illustration and its frame at a 30° counterclockwise tilt. On Retry, the camera pushes in and turns through 15° as the book pulls back and turns the opposite way by the same amount. The illustration briefly blurs with the zoom, changes to the recovered scene at the softest point, and sits upright before the brush reveal. Three brush strokes taper toward their tips as they uncover color in sequence. A broad diagonal sweep completes the reveal. The game stays paused through the matched frame and the HUD fade. With Less menu motion or missing art, the page stays stationary and dissolves into the ready scene.

The book samples a crop from the native death texture. An ordered viewport back-buffer copy samples the recovered world after grading and before the page. The restored camera, ink outlines, and color all use the same gameplay coordinates throughout the reveal.

## Mughal-inspired borders

The portrait uses a fine ring of pointed petals, beads, and swept leaves. The page margins carry separate floral scrolls and rosettes, with open space around the title and Retry. Use antique gold, ochre, brown, and near-black only. Build the silhouettes from curves and dots. Leave the inner edges free of straight rules and rectangular outlines.

Place the portrait ornament in the existing rotating frame and the page ornament on the open parchment. Fade the page ornament before the paper swaps to the live-world sample. The portrait ornament follows the frame fade. Use the same plain parchment texture in the death page and the Retry shader so the old printed lines stay out of the reveal. In reduced motion and failures without a portrait, keep the page ornament visible with the failure message. The opening and victory books share the same floral page corners. The menu, pause book, tutorials, and trials use the ornamented open-book texture.

## Failure and recovery

| Gameplay event | Illustration | Retry |
| --- | --- | --- |
| Cemetery fall during ordinary movement or dash | Current pose or the last readable airborne frame | Return to Vikram’s existing spawn. Keep the current forest and story state. |
| Boss combat defeat | Vikram’s hit pose before the loss animation can replace it | Create a fresh arena with full health and the saved guide page. |
| Fall in the boss arena | Current pose or the last readable airborne frame | Use the same fresh-arena recovery. |
| Hell lava or water | Nachiketa at the visible surface | Restore the current checkpoint, attachment of the camera, and normal sprite material. Preserve guardian progress. |
| Fall below the Hell path | Current pose if available | Restore the same Hell checkpoint. |
| Desert combat defeat | Pabuji’s mounted or on-foot death pose | Restore his starting mount, health, and the bandit encounter. |
| Desert quicksand or failed rescue | Pabuji or the trapped horse if it is in view | Use the same desert rescue reset. |
| Fall below the desert trail | Current readable pose | Restore the desert encounter. |
| Guard capture | Marvi’s caught pose with the guard nearby | Restore her starting position, guards, and movable puzzle objects. Preserve the clue state governed by the original reset. |
| Fall below the palace | Current readable pose | Use the original castle reset. |
| Wrong answer to Betal | Final pose of the authored judgment | **Retry Question** returns to the same story and checkpoint with Betal still carried. |

Scripted repositioning, nonfatal damage, and the tutorial previews continue through their existing code paths. Main Menu remains available through the regular pause book. If recovery fails, Pause Options hands control to that book. Its return-to-menu operation frees any forest held by a tale coordinator.

## Development and verification

- `gameplay/illustrated_failure/enabled` controls the feature. In debug builds, `-- --legacy-failure-flow` exercises the original behavior. `gameplay/illustrated_failure/ink` can switch the failure artwork to the original still image.
- Run `godot --headless --fixed-fps 60 --script res://tests/failure_screen_smoke.gd` for behavior and recovery. Add `-- --stress-adapters` to exercise 120 failures through the actual level adapters in addition to the 105 controller-only repetitions.
- Run `godot --fixed-fps 60 --script res://tests/failure_screen_smoke.gd -- --render-failures` with the Compatibility renderer to check and save the drawing, zoom midpoint, brush progress, and handoff frames in `output/failure_screen/`. Repeat at 30 fps to check the same timing at a lower frame rate.
- Run with `-- --preview-respawn` to save the boss death and Retry sequence as frames, or `-- --profile-respawn` to report native death capture time and peak viewport render time on first and repeated retries.
- Use `--verbose` to log the scene instance, request and attempt IDs, stage, fallback, outcome, and capture time. The capture time covers the native death readback and texture allocation.
- The release preset targets Windows x86-64 with the project’s Compatibility renderer. With Godot 4.7.2 export templates installed, run `godot --headless --export-release "Windows Desktop" output/windows/KathaReborn.exe` after creating `output/windows`. Keep the executable and its PCK together.

## Baseline

The original quicksand confirmation, Hell sink and fade, boss automatic retry, castle capture, and Betal question retry were exercised before integration and checked again with the feature disabled. The existing `castle_puzzle_smoke.gd` fails before reaching its reset checks because its expected clue drop does not occur and it then reads a missing guard property. The failure also occurs with the feature disabled. The new castle checks independently exercise capture and recovery.

## Validation results

- The legacy regression run passed 16 checks. The castle puzzle test retained the pre-existing failure described above.
- The illustrated flow passed the headless suite, including 120 adapter failures and 105 controller-only repetitions. After warm-up, the controller repetition samples stayed within roughly 65 KiB and one live object.
- The Compatibility runs captured the cemetery, boss arena, both Hell fluids, desert combat and quicksand, castle, Betal’s judgment, and an offscreen fall. They also exercised a 4:3 window, reduced motion, a simulated controller disconnect, the capture timeout, and scene removal during capture.
- On the RTX 4060 Laptop GPU at 1280 × 720, ten full-resolution readbacks plus crop and texture creation took about 7–8 ms each in the original illustrated failure flow.
- The Windows release executable booted with the Compatibility renderer. The rendered scenario suite also ran against the exported PCK using the Godot 4.7.2 runner. Packaging includes non-imported story and message JSON files, and the audio mixer recognizes exported import mappings.
- The in-game display settings offer 16:9 resolutions from 960 × 540 to 3840 × 2160 subject to the monitor. Minimum-spec hardware and physical controller validation remain release checks.

