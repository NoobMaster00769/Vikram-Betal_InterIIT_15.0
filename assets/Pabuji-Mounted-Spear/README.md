# Pabuji mounted spear animations

Six transparent sprite strips for slim Pabuji riding the jet-black horse. His spear stays in his near hand and his far hand holds the reins. The two standing attacks use the standing horse pose, and the galloping attacks follow the original horse stride.

| Sheet | Frames | Suggested FPS | Playback |
| --- | ---: | ---: | --- |
| Idle | 5 | 6 | Loop |
| Run | 6 | 12 | Loop |
| StabDownIdle | 8 | 12 | Play once |
| StabForwardIdle | 8 | 12 | Play once |
| StabDownRun | 8 | 12 | Play once |
| StabForwardRun | 8 | 12 | Play once |

Every cell is 64 × 64. In Godot, import each PNG as one row with the listed number of columns and nearest texture filtering. Suggested active attack frames are 5–6 (zero-based indices 4–5). Attack endpoints use the matching spear-ready pose. The galloping attacks end on Run frame index 1. Continue at index 2 to keep the gait in sequence. Idle and Run are the spear-ready alternatives for the two existing animation states.
