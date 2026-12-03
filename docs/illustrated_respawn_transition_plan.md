# Illustrated Respawn Transition Implementation Plan

**Project** Kathā Reborn / Vikram–Betal  
**Status** Planning only  
**Scope** The transition from pressing Retry on the illustrated failure page to regaining control at the existing recovery point.

## 1. Player experience

Keep the current failure sequence through the book reveal. When the player presses **Retry**, the title and button fade while the camera moves smoothly into the framed illustration on the left page. The death drawing remains visible as the game prepares the actual respawn behind the book.

As the art fills the gameplay area, the current drawing gives way to an ink rendering of the view at the respawn point. The ink then unwinds one band at a time in reverse drawing order, revealing that same view in full color. The last part of the transition dissolves directly into live play. Vikram, the terrain, and the camera framing should stay in the same positions across that handoff.

**Acceptance gate** At normal speed, the sequence feels like entering the game through the page. Frame-by-frame, there is no black flash, camera snap, exposed page edge, or frame where Vikram appears to respawn twice.

## 2. Define the images and their resolution

- **Death image.** Preserve the original moment chosen by the current capture logic, including the last readable airborne frame when appropriate. Store the capture at its native viewport dimensions and keep its framing rectangle as metadata. Show the same crop on the book. The current snapshot helper resizes the crop to 560 × 420. Replace that dependency for this transition so the camera can use native source pixels during the zoom.
- **Respawn image.** Use the actual gameplay frame after the existing reset has placed the character, restored the level state, and settled the destination camera. Sample the full active gameplay render area at its actual pixel size for the current window and stretch settings. The 1920 × 1080 UI design canvas is a layout reference. At a 1280 × 720 gameplay render, the transition image is 1280 × 720. Apply the same rule at 1080p, 4K, and during letterboxing.
- **Respawn ink.** Apply the same brown-ink treatment to the respawn image in the transition shader. Use that very same source and framing for the full-color version. Reuse one native source for both looks and preserve the existing paper, linework, and grain.

Store the active gameplay rectangle, source pixel dimensions, and the source rectangle used by the book. Use those values to map the same point through the picture, transition overlay, and live viewport. Preserve aspect ratio throughout. Beyond the current source edges, keep the page visible during the blend until valid destination pixels cover the gameplay area.

**Acceptance gate** A test pattern and an actual scene prove that world landmarks keep their orientation, aspect ratio, and screen position. The last fully colored transition frame matches the first live frame inside the active game rectangle.

## 3. Drive zoom from the actual picture bounds

1. At the instant Retry is accepted, read the illustration’s current on-screen rectangle and camera transform. This also handles a press during the existing drawing push-in or its pullback.
2. Take control of the current book transform and ease from that pose. If the quill is still drawing, fade out the pen and let the existing ink finish within the opening part of the zoom.
3. Compute the cover zoom from the measured art and gameplay rectangles. Use the greater of gameplay width divided by picture width and gameplay height divided by picture height. Add only enough overscan to hide a clipped edge, starting at 1–2 percent. Pan toward the art center while easing into that scale. Recompute from layout on resize.
4. Match the full-screen transition surface to the transformed art before switching layers. Blend the book edges away as the masked view expands. Keep a single transform for both the art and its mask so the mask stays attached to the paper during the move.
5. Expand the destination sampling region from an aspect-preserving crop in the illustration to the full gameplay rectangle. Finish that framing move before the final live handoff. Keep the real gameplay camera at its destination throughout this visual zoom.

**Acceptance gate** A frame-by-frame capture shows the same illustration position and scale on both sides of the layer change. Early and late Retry presses begin smoothly from the pose already on screen.

## 4. Prepare the real respawn under the book

1. Lock Retry immediately and reserve the outcome for the active request. Start the zoom while the book remains opaque enough to hide the reset.
2. Invoke the existing recovery adapter once. Keep the presentation controller alive throughout the reset, including when the boss arena replaces its scene.
3. Require a ready signal or explicit result for the destination scene, character, and camera. Reset camera smoothing and force the new camera transform before allowing the reveal. Keep physics, gameplay actions, and conflicting modals suspended.
4. Wait for a rendered frame from the ready destination while the player still sees the book. Prototype a full-viewport `BackBufferCopy` after the world and its grading, before the book and transition layers. Sample that buffer in the transition shader. This lets the overlay see the prepared gameplay under the opaque book while the gameplay camera stays locked. Check draw order explicitly because other scene shaders can already read the screen. [Godot screen-reading shaders](https://docs.godotengine.org/en/stable/tutorials/shaders/screen-reading_shaders.html)
5. If the ordered GPU copy fails the render or profiling gate, use one independent, native-resolution destination snapshot from a clean render path. A CPU readback must wait for `RenderingServer.frame_post_draw` and prove that the captured frame contains the destination world and no transition UI. Simply reading the root viewport after the book is drawn would capture the book. [Godot Viewport documentation](https://docs.godotengine.org/en/stable/classes/class_viewport.html#class-viewport-method-get-texture)

Reuse the transition’s active gameplay rectangle for composition and the final handoff. Keep prompts and HUD hidden until the color reveal is ending. Restore them in a brief fade once their actual recovered state is available.

| Recovery path | Destination to prepare |
| --- | --- |
| Cemetery fall | Vikram at the original spawn, with the forest camera snapped to its retry framing. |
| Boss defeat or fall | The replacement arena instance with the new actor, correct guide page, and active camera. |
| Hell hazard or fall | Nachiketa at the saved checkpoint, with the camera reattached and guardian progress preserved. |
| Desert combat, quicksand, failed rescue, or fall | Pabuji at the existing rescue start, after health, mount, encounter, and camera reset. |
| Castle capture or fall | Marvi at the castle restart, after the guard and puzzle reset. |
| Betal’s judgment | Vikram at the question checkpoint. Reveal the recovered scene, then give the same question its focus. |

**Acceptance gate** Each adapter prepares its normal destination exactly once. The user sees that destination only after the scene and camera report ready.

## 5. Replace the death drawing and reverse the ink

Use three visual states in this order.

1. **Death ink on paper.** Preserve the current image and paper during the first part of the zoom. Continue from the existing reveal progress when Retry is pressed early.
2. **Respawn ink on paper.** As the illustration reaches the screen edges, softly replace death ink with respawn ink inside the art mask. Allow a narrow moving blend edge so the change reads as one image giving way to the next. Complete this swap before beginning the full-color reveal so the player never briefly sees the death location in color.
3. **Respawn in color.** Use the existing alternating horizontal band path. Drive its active threshold backward, from fully drawn to fully cleared. The final band drawn is the first to clear, and the active band travels in the opposite direction from the original quill. Where ink has cleared, show the full-color respawn pixel at the identical source coordinate. Fade paper, ink grain, and edge treatment out through the same mask. Feather the moving edge by a few output pixels so bands avoid hard popping at different resolutions.

Keep the gradient and hatching calculations in the shared ink shader. Add a respawn composition mode or extract shared shader code only where the regular reveal and reverse reveal need identical output. The effect should use elapsed time, so a skipped frame advances smoothly through the timeline.

**Acceptance gate** A paused debug view at 25, 50, and 75 percent shows the mask walking in reverse. Lines, player silhouette, and camera framing match between ink and color on both sides of the moving edge.

## 6. Tune the timing and release control

| Phase | Starting value | Completion condition |
| --- | --- | --- |
| Move into the illustration | 0.45–0.55 seconds | The picture covers the active game rectangle. Recovery can run beneath this move. |
| Blend death ink into respawn ink | 0.20–0.30 seconds | Only the prepared destination is visible. Blend during the end of the zoom where possible. |
| Clear ink in reverse | 0.65–0.85 seconds | Every band is full color and paper contributes zero opacity. |
| Dissolve overlay into live scene | 0.12–0.18 seconds | The underlying camera and characters match the composite as the overlay leaves. |

Start with a single timeline and tune it in real play at both 30 and 60 fps. If recovery takes longer than the zoom, hold the framed ink image with the existing Retry lock. Begin the destination blend once the destination is genuinely ready. Use reduced motion to retain readiness and a short stationary color dissolve while omitting zoom and band motion.

After the reveal reaches full color, give the live scene a matched frame beneath the remaining overlay. Restore HUD presentation, then drop the overlay and release the controller-owned pause and input lock. Ensure the activation that selected Retry cannot activate a question answer, trigger a jump, or cause an attack at spawn. Betal’s question receives focus only after the handoff is ready.

**Acceptance gate** There is no visible teleport, extra black frame, doubled character silhouette, or gameplay input carried through from the Retry press.

## 7. Handle interruptions and resource limits

| Condition | Planned behavior |
| --- | --- |
| Original death art missing | Prepare the real respawn behind the current text page, then use a short stationary dissolve. |
| Destination image or shader unavailable | Keep the page or cover until the existing adapter reports ready, then dissolve the cover directly into the ready live scene. |
| Resize, aspect change, or minimize | Recalculate the cover transform from the new active gameplay area. If source and destination mappings are stale near handoff, complete on the stationary dissolve once a valid live frame is available. |
| Repeated Retry or pause input | Keep one active choice and block other modals until the handoff finishes. |
| Expected boss replacement | Bind readiness to the new scene instance and ignore callbacks from the old arena. |
| Unexpected scene removal | Cancel the transition and clear its callbacks, image references, and owned pause. |
| Recovery timeout or error | Keep the existing recovery-error route. A visual failure never invokes the reset again. |

Retain one native death source and at most one full-size destination source for the active transition. Release the death source after the ink swap and the destination source after handoff. Favor the GPU path when it meets frame budgets, and measure readback, texture allocation, first-use shader cost, and handoff time in the Compatibility renderer. A 3840 × 2160 RGBA8 image alone takes about 32 MiB before extra buffers or copies.

## 8. Implementation order and test gates

1. **Capture and alignment proof.** Use two full-resolution stills from the cemetery, one at failure and one at spawn. Prove the picture can zoom to screen cover and hand off to a pixel-aligned gameplay image at 720p and 1080p. Save frames before the switch, at each quarter of the mask, and after handoff.
2. **Reverse ink proof.** Verify the destination ink swap and reverse stroke order using the stills. Test dark forest, bright desert, particles, and fine geometry. Approve the visual sequence without any change to level recovery.
3. **Cemetery vertical slice.** Replace the current instant recovery cover with the transition stages in the failure controller. Use the existing cemetery adapter and test both walking and dash falls, early Retry, held input, resize, reduced motion, unavailable capture, and a slow ready signal.
4. **Remaining recovery paths.** Add the boss replacement case next, then Hell, desert, castle, and Betal. Verify that the new transition restores the same state documented in the original illustrated failure implementation.
5. **Export and regression.** Run the headless behavior suite, rendered transition checks, repeated retries, and a Windows export check. Compare first-use and repeated frame times. Review clips at normal speed and handoff frames side by side at different resolutions and aspect ratios. Include a slower target machine before calling the cinematic release-ready.

The primary integration points are `scripts/ui/failure_controller.gd` for the lifecycle, `scripts/ui/failure_page.gd` for the art transform, `scripts/ui/failure_snapshot.gd` for native frame geometry, `scripts/ui/failure_reveal.gd` and `shaders/failure_ink.gdshader` for band timing, and `tests/failure_screen_smoke.gd` for regression coverage.

