# Pabuji mounted animations

Every bandit skin comes with all six coats. The three skins are Short-Hair, Tied-Hair and Shaved. The coats are Jet-Black, Deep-Brown, Dark-Grey, Dark-Wheat, Charcoal-Grey and Espresso-Brown.

- **Bandits/<skin>/<coat>/** contains the nine composited mounted animations for each of the 18 pairings. Pick the skin and horse independently, then use the sheets in that folder.
- **Horses/<coat>/** contains the six standalone horse motions in each coat.
- **Pabuji/Mounted/** contains Pabuji's nine mounted animations on his jet-black horse.
- The Short-Hair, Tied-Hair, Shaved and Pabuji folders still contain their original Mounted and Horse paths.

The mounted attacks use the gallop motion. In mounted death, the rider falls behind the saddle and lands on the ground while the horse stays standing. All sprites face right.

| Strip | Frames | Suggested FPS | Loop |
| --- | ---: | ---: | --- |
| Idle | 5 | 6 | Yes |
| Run (gallop) | 6 | 12 | Yes |
| Stop | 6 | 12 | No |
| Raise (rear) | 10 | 12 | No |
| MountOn | 6 | 10 | No |
| MountOff | 6 | 10 | No |
| SlashDown | 8 | 12 | No |
| SlashForward | 8 | 12 | No |
| Death | 8 | 12 | No |

In Godot 4, add the mounted sheets to an AnimatedSprite2D SpriteFrames resource using **Add frames from a sprite sheet**. Set Vertical to 1 and Horizontal to the frame count above. Each transparent cell is 64 × 64, with the original stock alignment and no gutters. Set the sprite's texture filter to Nearest. Use Flip H to face left.

The suggested hit frames for both slashes are frames 4 and 5 (zero-based indices 3 and 4). Death should hold its final frame. Frame-Mapping.json records timing and stock atlas indices where applicable. Bandit-Horse-Matrix.png shows all 18 pairings. Animation-Preview.gif shows the four default rider and horse pairs in motion.
