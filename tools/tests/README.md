# Scripted playthrough tests

Each script is loaded into a running scene by `tools/debug_cli.gd` and drives the player.
Run them headless at a fixed frame rate so timers are deterministic:

```bash
godot --headless --fixed-fps 60 --path . res://levels/dock.tscn --quit-after 900 -- --run=res://tools/tests/dock_test.gd --log-scenes
godot --headless --fixed-fps 60 --path . res://levels/boat.tscn --quit-after 4200 -- --run=res://tools/tests/boat_test.gd --log-scenes
godot --headless --fixed-fps 60 --path . res://levels/dream.tscn --quit-after 1500 -- --pulse=attack_light --log-scenes
godot --headless --fixed-fps 60 --path . res://levels/tutorial_island.tscn --quit-after 5000 -- --run=res://tools/tests/fight_test.gd
```

| Test | Passes when |
|---|---|
| Dock | Output ends with `scene: Boat` (can't board before talking to Maren) |
| Boat | Output ends with `scene: Dream` (sword, training, potion, storm) |
| Dream | Output ends with `scene: TutorialIsland` |
| Island fight | Output shows `kills=3` |
