# Continuous cutscene music

All eleven cutscene definitions now use balanced, continuous beds in `assets/audio/mixed/`. These are a repair of the existing music, not the proposed new soundtrack. No new external tracks have been installed. The four previously rejected stock tracks remain unused.

Rebuild with `python tools/smooth_cutscene_scores.py` (ffmpeg and numpy). Both `rescore_cinematic_revision.py` and `score_cutscenes.py` are historical recipes and would restore the rejected arrangements. Current sources and durations are recorded in `data/music_edits.json`.

Each sequence uses one source performance, without switching unrelated excerpts at every shot. Slow level riding and gentle compression reduce unevenness; the render targets -24 dBFS RMS with a -3 dBFS sample ceiling before encoding. Long beds use three-second overlap fades. These are signal-level targets, not a certified LUFS master.

Durations and jump markers include subtitle reading time. Normal shot changes keep the active voice playing regardless of visual drift. Explicit jumps crossfade over 1.2 seconds. Visual hit stop leaves music running. Music enters over 1.5 seconds and the final visual/music fade lasts at least 1.8 seconds. The ending carries its live player into credits without restarting.

Original source assets and their existing attribution remain unchanged. Historical download/license records in LICENSES.md describe unused tracks. Replacement suggestions and intended moods are in REPLACEMENTS.md.
