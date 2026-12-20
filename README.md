# Aver (Witness)

A dark-fantasy action RPG. You play a nobody who sails for a plague-struck island
during a royal embargo, and witnesses the past through a native relic.
See [`docs/GDD.md`](docs/GDD.md) for the full design.

This repo holds a **playable greybox of the prologue**, built in **Godot 4.5**.

## Running it

1. Install [Godot 4.5](https://godotengine.org/download) (standard build, no .NET needed).
2. Open Godot, click **Import**, and pick this folder's `project.godot`.
3. Press **F5**.

Or from a terminal:

```bash
godot --path .
```

## Controls

| Action | Keyboard / mouse | Gamepad |
|---|---|---|
| Move | WASD | Left stick |
| Camera | Mouse / arrow keys | Right stick |
| Run | Shift | L3 |
| Light / heavy attack | Left / right click (or J / K) | X / Y |
| Roll | Space | B |
| Interact | E | A |
| Drink potion | Q | D-pad up |
| Consult the Relic | R | LB |
| Pause | Esc | Start |

Click the game window to capture the mouse.

## What's in the slice

1. **Dock:** a starving port at dusk. Read the embargo notice, talk to locals, and hear
   Captain Maren's pitch: the island is "weak", so raid it.
2. **The crossing:** take a sword and train on a straw sack. This teaches light and heavy
   attacks, rolling, and **diminishing returns**: after 3 identical moves in a row, each
   repeat is weaker and slower (the damage numbers show it). Pick up and drink a potion,
   then the storm hits.
3. **The dream:** wake with rotting flesh. Brushing it away only spreads it. The main
   island burns on the horizon.
4. **Tutorial Island:** wake on the shore, unharmed. Find the Prince's abandoned survey
   camp, follow the pillar of light to a native shrine, and take the **Relic**. It plays a
   silhouette echo of the Prince's crew and a hooded figure carrying a vial. After that,
   **R** sends a wisp in the general direction of your goal (there is no minimap). Fight
   infected crewmen for **Essence**, which refills Healing Potions, and row to the main
   island.

## Project layout

```
autoload/game.gd       Global state, input map, scene transitions, pause
ui/hud.gd              All UI, built in code (health, dialogue, hints, fades)
actors/player.gd       Movement, camera, combat + diminishing returns, Relic
actors/infected.gd     Stage 1–2 plague enemies
actors/npc.gd          Talkable characters
actors/dummy.gd        Training sack
world/build.gd         Greybox helpers (boxes, trees, water, fire, echoes...)
world/*.gd             Interactables, pickups, essence orbs
levels/*.gd            One script per level; geometry is built in _ready()
tools/debug_cli.gd     Screenshot and scripted-test hooks (see below)
```

Levels build their placeholder geometry in code, so the slice is quick to change. As real
art arrives, replace parts of a level with authored `.tscn` scenes one piece at a time.
Input actions are registered in code. Any action you define in **Project Settings → Input
Map** takes precedence.

## Developer hooks

Arguments after `--` are read by `tools/debug_cli.gd`:

```bash
# Screenshot the boat scene after 200 frames
godot --path . res://levels/boat.tscn -- --shot=/tmp/boat.png --frames=200

# Run the dream headless with simulated clicks and log scene changes
godot --headless --fixed-fps 60 --path . res://levels/dream.tscn --quit-after 2400 -- --pulse=attack_light --log-scenes
```

Other flags: `--pos=x,y,z`, `--yaw=deg`, `--pitch=deg`, `--give=sword,relic`, and
`--run=path/to/test.gd`, which loads a script and adds it as a node, for scripted
playthroughs.

## Not done yet

- Audio (ocean, storm, relic hum, combat sounds)
- Art: everything is placeholder shapes
- Archery and magic skill trees, armor, weapon upgrades, fast travel
- Save/load
- The main island and its bosses
