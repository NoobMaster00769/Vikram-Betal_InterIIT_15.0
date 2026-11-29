# The Listening Page

Standalone Nachiketa rhythm minigame. Open `NachiketaRhythm.tscn` in Godot and run
the current scene (F6). The main menu and level flow are unchanged.

Explore the six sounds, select **Listen to phrase**, watch the demonstration,
then echo it after the three-beat count-in. Every sounded note must match its
instrument and timing; the final phrase includes a silent beat. Unlimited retries.

| Instrument | Notes | Keys |
| --- | --- | --- |
| Bansuri | Sa, Re | A, S |
| Sitar | Ga, Pa | D, J |
| Tabla | Dhin, Na (percussion syllables) | K, L |

Mouse or keyboard focus + Enter also works. R replays after a result, Esc leaves.
Gentle timing allows ±320 ms; precise timing allows ±200 ms. The three phrases
have 4, 6 and 8 beats at 76, 84 and 90 BPM. Notes remain visible while playing.

## Integration later

Instantiate the scene as a full-rect Control. Connect `completed(accuracy: float)`
and `exit_requested`. Completion emits once after all three phrases are restored;
accuracy is a fraction (1.0 for a fully matched session). The host decides what
to do with the scene after either signal. Without an exit listener, Leave returns
to the existing main menu. No level or menu references this minigame yet.

The scene uses the existing paper book texture, fonts, and global audio preferences.
It fits a centered 1920×1080 canvas to the available viewport.

Audio files are original, deterministic synthesized instrument-inspired cues,
not acoustic recordings or a traditional raga. Replace the matching WAV files
under `assets/minigames/echoes/audio/` to use recordings without changing timing.
Regenerate them with `python scripts/minigames/generate_echo_audio.py`.

Headless verification: `Godot --headless --path . --script res://tests/rhythm_smoke.gd`.
This covers demonstration/input locking, count-in, misses, wrong instrument,
keyboard matching, all phrases, rest handling, completion, replay and host exit.

Art generation prompts and provenance are in `assets/minigames/echoes/ART.md`.
