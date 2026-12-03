# Cinematic startup: Kathā Reborn

## Purpose

Introduce the title as a story waiting inside a book. The closed cover, turning
pages, and interactive menu form one uninterrupted shot in the existing night
forest. Use the shipped title, fonts, music, and menu parchment palette.

## Sequence and motion specification

| Time | State | Picture and sound |
| --- | --- | --- |
| 0–0.9 s | Arrival | Fade from near black into the forest; thin gold ornament appears. Start the existing menu score once, using its normal fade. |
| 0.7–3.9 s | Title | Large warm-gold “Kathā Reborn”, with the existing “Tales beyond the night” tagline. A slow, small push-in; no bounce or flash. |
| 2.1–5.7 s | Experience | Matching outline headphone and controller icons. “For the best experience, use headphones and a controller.” A smaller line confirms keyboard and mouse are supported. |
| 5.7–7.3 s | Closed book | After the device recommendation dissolves, an engraved burgundy-and-gold cover emerges in the same forest. Hold the closed book before opening. |
| 7.3–9.1 s | Opening | Open from the back: the cover lifts from the left-hand stack and rotates right about its spine. Its reverse becomes an illustrated right-hand page. Soft paper sweep. |
| 9.2–11.35 s | Page turns | Sixteen thin illustrated leaves fly from left to right toward the first page. Launch a leaf every 95 ms, with several airborne together; most take 360–410 ms and the final leaf takes 720 ms. Quiet, overlapping paper flutter. |
| 7.5–11.15 s | Settle | Gently center and enlarge the book to the authored menu coordinates while its pages fly. Keep the background and soundtrack alive throughout. |
| 11.35–12.1 s | Interactive menu | The last leaf already carries the real menu's artwork and text. Swap to its identical interactive copy and fade in the surrounding heading/frame. Give focus to the first action after the reveal and input release. |

Timing constants live at the top of `startup_splash.gd`. Use smoothstep
opacity envelopes; every animated property has an explicit final value.

## Implementation approach

1. Preserve `MainMenu.tscn` as the reusable menu/pause book and return destination.
2. Add a startup scene inheriting that menu, with the cinematic enabled only there.
3. Prepare the real menu behind the splash, with its ordinary opening animation
   suppressed. Reveal the same instance; do not change scenes at the handoff.
4. Reuse the exact open-book texture and authored 1920 × 1080 geometry. Build a
   subdivided page mesh with continuous vertex deformation so startup does not
   step between the existing four opening sprites.
5. Draw a code-native SVG leather cover and matching device icons. Render the
   cover title with the project's font into a one-shot viewport so lettering
   rotates with the cover.
6. Drive the complete cinematic from one elapsed-time state machine. Skip
   cancels that timeline and eases straight to the final open-book state.
7. Keep the existing persistent music player; use local paper audio players that
   are removed with the splash. Preserve existing menu and pause behavior.
8. Give all 32 story sides a distinct primary illustration from the existing
   Vikram, Pabuji, Marvi, and threshold artwork. Define the catalogue in
   `book_story_pages.gd`, compose each plate with pen hatching and marginal
   marks, and number the pages continuously backwards toward the menu.
9. Render the final Journey spread into two one-shot viewports. Only the top
   parchment leaf flies; the thicker bound page stack stays on the book.
10. Retain the hidden printed book after startup for the Begin action. Printed
    controls have no focus or live menu-marker references.

## Begin the tale: closing sequence

The Begin action reverses the page portion of the same continuous timeline:

| Time after click | State | Motion |
| --- | --- | --- |
| 0–0.35 s | Departure | Match the live menu with its printed spread and dissolve the surrounding header and controls. Keep the forest visible. |
| 0.12–2.28 s | Forward riffle | Run the 16 illustrated leaves in the opposite direction, beginning at the menu and travelling toward the back cover. Several leaves remain airborne together. |
| 2.28–3.55 s | Cover closing | Ease the book back to its centered closed pose, close its cover, and play the quiet closing paper cue. |
| 3.55–3.7 s | Closed hold | Keep the engraved cover visible before fading. |
| 3.7–4.35 s | Fade and handoff | Fade the complete scene to black, fade out the menu score, and enter the existing opening cinematic under an opaque frame cover. |

Repeated Begin input is blocked while the sequence runs. The ordinary direct
main-menu destination can construct the book when no startup cache exists.
Reduced motion uses a 650 ms fade with no riffle or rotation. If loading the
opening cinematic fails, restore the original menu and its focus.

## Accessibility and controls

- Enter, Space, Escape, left click, controller confirm, or controller Start skip.
- No visible Skip Intro button, per the updated design. Unadvertised input
  shortcuts remain available without adding an overlay control.
- Consume startup input while the menu is busy. Wait for held skip inputs to be
  released before activating the menu, preventing click-through or auto-start.
- Use the active controller's existing ownership policy. Release a held-input
  gate safely if its controller disconnects or the application loses focus.
- Honor the saved reduced-motion preference: retain readable title/device cards,
  use short fades, and reveal the open menu without camera movement or curling.
- Keep text readable at 1280 × 720 and preserve aspect ratio on resize.

## Performance and verification

- A small subdivided mesh per turning sheet; animate shader uniforms instead of
  allocating geometry each frame. No generated video, external downloads, or
  exported game build.
- Render the cover and 34 page viewports once (32 unique story sides and two
  menu sides). Retain the hidden prints for Begin, and reuse the persistent
  menu audio. No repeating six-image loop remains.
- Run focused headless checks for natural completion, skip during different
  phases, repeated skip, input release gating, reduced motion, final alignment,
  scene removal, and direct-menu/pause regressions.
- Preview in the Godot Compatibility renderer and inspect title, device card,
  closed cover, mid-opening, page curls, and final menu frames. Check logs.

## Delivery checks

- [x] Startup scene is the project main scene.
- [x] Title, device recommendation, closed book, cover opening, and page curls appear.
- [x] Continuous music and quiet paper cues.
- [x] Final book matches the existing menu without a second opening.
- [x] Keyboard, mouse, and controller skip cannot activate the menu underneath.
- [x] Reduced motion and the authored-menu regression pass.
- [x] Existing pause-menu regression passes.
- [x] Godot Compatibility-rendered frames inspected; no exported build created.
- [x] All 32 rendered illustration areas checked for duplicates: 32 distinct images.
- [x] Begin riffles, closes, holds, fades, and reaches the real opening cinematic.
- [x] Repeated Begin input, cached focus marks, and reduced-motion Begin pass.

Verification artifacts are kept in the ignored `output/splash/` directory.
Run `tests/startup_splash_smoke.gd` headlessly for behavior and
`tests/startup_splash_capture.gd` with the Compatibility renderer for frame proof.
Run `tests/book_departure_smoke.gd` for the real Begin action and intro handoff.
`output/splash/unique_pages_contact.png` shows the 32 printed illustrations.
The existing menu and pause suites pass their checks; they also report shutdown
object/resource-leak diagnostics in this checkout. Startup frame captures report
no script or shader errors.
