# Listen & Echo audio sources

The two supplied Swara Sound ZIPs contain 24-bit, 44.1 kHz WAV and Standard MIDI files. Both include a `READ ME - License.txt` allowing use in games and commercial projects, with optional credit and a restriction on redistribution as a sample library. The packs describe their instruments as synthesized. Only game-specific arrangements and voices are included here.

## Melody pack

- One-shots include Sitar, Bansuri, Santoor, Harmonium chords, and Tanpura plucks, with additional meend, phrase, roll, and glissando samples.
- Tanpura includes twelve Pa-tuned drone loops and separate drone stems for each piece.
- Each of the ten loop sets includes a lead, accompaniment, drone, and full mix, plus lead and accompaniment MIDI. The supplied sets are Yaman Evening (80 BPM, D), Bhairav Sunrise (90 BPM, C), Kafi Romance (85 BPM, C♯), Desi Lo-fi (75 BPM, A), Bhimpalasi Afternoon (70 BPM, D), Pahadi Hills (100 BPM, D), Shaadi Celebration (110 BPM, F), Sufi Night (90 BPM, E), Bhajan Morning (70 BPM, G), and Desi Drill (140 BPM, F♯).

## Percussion kit

- Individual strokes include Tabla dayan (Na, Tin, Tun, Ta, Ti, Te), Bayan (Ge and Ke), and combined Dha and Dhin, plus Dhol, Dholak, Manjira, bells, ghungroo, shakers, and wood percussion.
- Tabla loops and matching MIDI include Dadra (80 BPM), Rupak (85 BPM), Bhajani (90 BPM), Teentaal (90 and 100 BPM), and Keherwa (95 and 100 BPM). Six other loop/MIDI pairs cover Dhol and Dholak grooves at 95–120 BPM. The license document includes the percussion MIDI note map.

## In-game arrangements

| Stage | Supplied lead MIDI | Backing stems | Tabla recording |
| --- | --- | --- | --- |
| Raga Yaman | Yaman Evening Bansuri, 80 BPM in D | Yaman Tanpura and Harmonium | Dadra at 80 BPM |
| Raga Kafi | Kafi Romance Sitar, 85 BPM in C♯ | Kafi Tanpura and Harmonium | Rupak at 85 BPM |
| Raga Bhairav | Bhairav Sunrise Santoor, 90 BPM in C | Bhairav Tanpura and Harmonium | Teentaal at 90 BPM |

The backing uses the paired Tanpura and Harmonium stems and the kit’s original stereo Tabla loops. Dadra repeats every 12 beats, Rupak every 14, and Teentaal every 16. Each loop reaches its downbeat at the first playable onset and keeps cycling through the 16-beat melodic reprise. The charted Tabla bols add playable accents to the recorded pattern. The full mixes and recorded lead stems are excluded. The pack provides no dedicated lehra for these pieces, so the raga-matched Harmonium chord stem supplies the accompaniment.

The 24 kHz backing render peak-matches each source before weighting Tanpura at 30%, Harmonium at 23%, and Tabla at 48%. The render keeps the original durations and adds a short ending fade. Playback retains the per-lane gain and headroom used by the minigame.

The chart in `data/nachiketa_rhythm_chart.json` retains selected MIDI pitches, onsets, and durations at source tempo. Phrases are thinned for playability and voiced with the pack’s Bansuri and Sitar one-shots retuned to each selected pitch. The Bhairav set supplies Santoor rather than a Bansuri or Sitar lead, so the chart arranges the Santoor MIDI for the two existing melodic lanes. Each stage has one optional extra Tanpura pluck. The continuous drone is independent of that input.

The final chart slots reuse source notes for tonic resolutions on D, C♯, and C. Each ending uses the last bars of its Tabla loop as a pickup to sam, followed by a single kit bol and a Tanpura release. Dadra and Teentaal’s closing excerpts are placed against the existing chart grid so the final sam fits inside the original duration. The ending is arranged from the supplied loops and samples.
