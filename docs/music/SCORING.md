# Continuous cutscene music

All eleven cutscene definitions use the approved Kevin MacLeod replacement tracks, rendered as balanced, continuous beds in `assets/audio/mixed/`. The earlier cinematic themes and four rejected stock tracks are no longer referenced by these cutscenes. Runtime track metadata and source links are in each cutscene's `settings.score`.

Rebuild with `python tools/smooth_cutscene_scores.py` (ffmpeg and numpy). Both `rescore_cinematic_revision.py` and `score_cutscenes.py` are historical recipes and would restore the rejected arrangements. Current sources and durations are recorded in `data/music_edits.json`.

Each sequence uses one source performance, without switching unrelated excerpts at every shot. The legacy combined opening makes one three-second crossfade from Ritual to Night of Chaos at the tree. Slow level riding, gentle compression and loudness normalization target -24 LUFS with a -3 dBTP ceiling before encoding. `python tools/check_cutscene_mix.py` measures decoded Ogg loudness, true peaks and full scene coverage. Long beds use three-second overlap fades.

Durations and jump markers include subtitle reading time. Normal shot changes keep the active voice playing regardless of visual drift. Explicit jumps crossfade over 1.2 seconds. Visual hit stop leaves music running. Music enters over 1.5 seconds and ordinary completion fades for at least 1.8 seconds. The trap begins settling before its impact; a 1.2-second music tail survives removal of its visual overlay, including on skip. The ending carries its live player into credits without restarting.

The playable tales, opening montage, outro portraits/captions/narration, and credits follow Nachiketa, Marvi, Pabuji. Montage panels fade over 0.32 seconds without flash/shake stings. The outro uses one At Rest performance instead of squeezing three short song excerpts beneath the portraits.

Original downloads are retained outside export in `output/music_sources/incompetech/`. Provenance, hashes and download URLs are recorded in `replacement_source_manifest.json`. In-game credits name all nine tracks, their composer and CC BY 4.0 license, and identify the edits. See REPLACEMENTS.md for the installed assignments.
