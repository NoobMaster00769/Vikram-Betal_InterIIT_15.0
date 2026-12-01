# Editing jungle collisions

Open `res://Levels/vikram_main_level.tscn` in the local Scene tree:

- `TerrainCollision/Ground_00` through `Ground_39`: saved RectangleShape2D ground sections. Move the CollisionShape2D nodes or resize their Shape resources.
- `TerrainCollision/LeftBoundary` and `RightBoundary`: the outer level walls.
- `RopeBridgeMotion/DeckCollision/Deck_00` through `Deck_12`: saved bridge polygons. Use Godot's polygon editing handles.
- `ShortBridgeMotion/DeckCollision/Deck_00` and `Deck_01`: the short crossing polygons.
- `ArenaBoundaries/LeftBoundary` and `RightBoundary`: saved boss arena walls. Their positions also determine arena placement and camera limits. They are disabled during forest exploration and enabled when the existing fight starts.

The game now reuses these scene nodes rather than rebuilding them from the tiles. Editing the artwork no longer automatically changes collision. Add, delete, disable, move or resize ground shapes as needed. A ground shape with `level_boundary` metadata is excluded from spawn-height and camera-bound calculations; keep that metadata on the two outer walls.

Bridge spring motion deforms a copy of your authored polygons during play. It does not overwrite the scene file or regenerate deleted polygons. The `Deck Points` property on each bridge controls its walking-height/sag profile, while `Max Sag` controls its response. If substantially reshaping a bridge, adjust Deck Points to match its new resting deck. Set Max Sag to zero if you want a rigid bridge.

The existing JungleBossArena and JungleBossTest scenes inherit these colliders from the main jungle scene. Edit the main jungle scene to affect all three.
