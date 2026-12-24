# Venturer: interfaces for every build thread

The lead merges everything into `main` at https://github.com/Beenster99/Venturer, which is the source control for the whole game. If something here blocks you, message the lead thread with the change you want.

## The rule above all others: nothing is on rails

The person's core design rule. Players make freeform decisions by weighing the information they have, and change strategy whenever they like: shadow a ship to learn more, find the risk too high, slip away.

- The game never presents "attack, defend, run, hide" as options, tiles, votes or a declared stance, and no rule reads one. What the crew does with the boat is the decision.
- The situation summary gives facts and uncertainties only. It never advises or offers something to press.
- No scenario forces a sequence, spawns something because the player did a step, or ends because one path was finished. Ships follow their own business and react to what they could really sense.
- A patrol ends when the boat is lost or the crew chooses to finish it. Letting a target go is a legitimate result.
- AI crew carry out their jobs from orders and the state of the boat, never from a declared strategy.

## Start

```
git clone https://github.com/Beenster99/Venturer ~/venturer && cd ~/venturer
git config user.name "<area>"; git config user.email noreply@anthropic.com
bash audio/fetch_licensed.sh        # licensed sounds that may not be in a public repository
tools/check.sh                     # import, tests, short headless patrol
tools/get_main.sh                  # later: rebase on the newest main
tools/deliver.sh <area>            # commit first; pushes branch area/<area>; then message the lead thread
```

- A session started before the repository was added must first attach it: `add_repo` with owner `Beenster99`, repo `Venturer`, access `push`.
- **The repository is public.** Commit only our own work and assets whose licence allows redistribution. Reference photographs, plans and copied documents stay in the project's shared folder. Never commit names, addresses, keys or room codes.
- Only the lead pushes to `main`. No single file over 95 MB.
- **Engine: Godot 4.7.2 stable**, already installed as `godot` with export templates. Do not use 4.8. Typed GDScript, tabs, Jolt, Forward+.
- See your work: `apt-get update && apt-get install -y mesa-vulkan-drivers`, then `tools/shot.sh out.png 3 --quick`. This is real Forward+ on the CPU, so it is slow. `--smoke` and `--quick` are game arguments after `--`.
- Blender: `pip install bpy` works here. Commit scripts beside the `.glb` they make.
- Commit only inside your own folders. Do not run the editor on `project.godot`; ask the lead for changes to it. Put tests in `<area>/tests/test_*.gd` (see `tools/test.gd`).
- **The bar is a finished game.** Nothing the players can see may be a placeholder in a delivered build. Text is plain, short British English.
- Assets must be made here, or carry a licence that allows redistribution (CC0, CC-BY, OFL, public domain). List each one in `<area>/CREDITS.md` with source and licence.
- Budget for the whole control room on a mid-range PC (GTX 1660, 1080p, 60 fps on High): 1.5 million triangles, 1.5 GB of textures, 8 shadowed lights. Sea view: 800,000 triangles.

## Conventions

- 1 unit = 1 metre. Everything else follows [sim/INTERFACE.md](sim/INTERFACE.md): degrees, knots, metres, unit suffixes on names.
- **Sea world:** north = -Z, east = +X, up = +Y, sea level y = 0. Subtract the player's boat position from everything, so the boat stays at the origin and precision holds on long patrols.
- **Boat interior:** never moves. Bow = -Z, starboard = +X, y = 0 at the control room deck plates, x = 0 on the centreline. The search periscope is at x = 0, z = 0. Every later compartment uses the same origin.
- Physics layers: 1 room, 2 players, 3 usable controls, 4 loose objects.

## Who provides what

| Path | Owner | Contract |
| --- | --- | --- |
| `project.godot`, `core/`, `tools/` | lead | `Game`, `Events`, `Version`, `Scenes`, `patrol.tscn`, `boot.tscn` |
| `sim/`, `data/` | sim | [sim/INTERFACE.md](sim/INTERFACE.md): the only definition of state, events and commands. Do not invent parallel ones |
| `net/net_session.gd`, autoload `Net` | coop | Holds the host's `SimWorld`. The members in the stub are the contract; more may be added |
| `player/crew.tscn` | coop | Players, visible stand-in crew, the active `Camera3D` |
| `stations/stations.tscn` | coop | Binds controls to `Net.send_command`, moves the moving parts and needles, shows the periscope picture |
| `ui/settings/settings.gd`, autoload `Settings` | ui | `get_value("graphics/fov")`, `changed(key, value)`, `apply_viewport(viewport)`. Registers every input action. Ask ui for new actions |
| `ui/ui.gd`, autoload `UI` | ui | Owns every screen, HUD, handbook and hint. Members in the stub are called by `core/game.gd` |
| `assets/boats/<class>/control_room.tscn` | boat-art | Interior with collision on layer 1 and the nodes below |
| `assets/ships/<ship_id>.tscn`, `assets/boats/<class>/exterior.tscn` | world-art | Origin at the waterline amidships, bow = -Z |
| `world/sea_world.tscn`, `world/harbour.tscn` | world-art | Methods below. Harbour is the main menu backdrop, with its own slow camera |
| `audio/bus_layout.tres`, `audio/boat_sound.tscn` | audio | Buses Master, Hydrophone, Engines, Voices, Effects, Music, Interface, Voice (voice chat). `boat_sound.tscn` reads `Net` |

Autoload order: Settings, Events, Version, Net, Audio, UI, Game. [audio/INTERFACE.md](audio/INTERFACE.md) lists what each area may call. Ask the lead for another one.

## Flow

1. Menu: `UI` calls `Net.host_game(solo)` or `Net.join_game(code)`.
2. Start: `UI.start_requested(options)`, host only. Options: `scenario_id, boat_id, seed, difficulty`. `Game` calls `Net.start_patrol(session)`.
3. `Net.patrol_starting(session)` fires on every machine. `Game` loads, calling `UI.begin_loading`, `UI.set_loading`, then `Net.report_loaded()`.
4. When all have loaded, `Net` creates and starts the world on the host and fires `Net.patrol_ready` everywhere. `Game` calls `UI.finish_loading()` and `UI.enter_patrol()`.
5. The sim's `ended` event: `UI` shows the report, then emits `UI.leave_requested`. `Game` frees the patrol and calls `UI.show_main_menu()`.

While `UI.is_blocking()`, players do not move or use controls. `Events` carries the few signals that are neither sim state nor settings, such as `control_focused(control_id, title)` for prompts.

`Net.snapshot` is `SimWorld.snapshot()`: what the crew can know. `Net.scene` is `scene_state()`: the truth, for drawing and spatial sound only. **Never show anything from `Net.scene` as text, a marker or a hint.** Both arrive at about 10 Hz, so smooth what you draw.

## Boat interior nodes

- **Stations:** `Marker3D` named `Stn_<id>` at deck height where a person stands or sits, -Z facing the work, metadata `eye_height` (1.62 standing, 1.15 seated). Ids: `helm`, `planes`, `ballast`, `hydrophone`, `periscope`, `fruit_machine`, `chart`, `torpedo`.
- **People:** `Marker3D` named `Spawn_1`..`Spawn_3`, and `Crew_1`..`Crew_6` with metadata `pose` ("stand", "sit", "lean").
- **Controls:** a `Node3D` whose own pivot is its axis, with metadata `control_id`, `title`, `axis` (Vector3, local), and `min_deg` and `max_deg`, or `slide_m`. One child `Area3D` on layer 3 covers what the player points at. The driver sets the rotation from the rest pose, for a value 0..1.
- **Gauges:** the needle, with metadata `gauge` (a dotted snapshot path such as `boat.depth_m`), `axis`, `min_deg`, `max_deg`, `min_value`, `max_value`.
- `control_id`: `helm_wheel`, `telegraph_port`, `telegraph_starboard`, `fore_planes`, `after_planes`, `main_vents`, `blow_main`, `q_tank`, `trim_pump`, `silent_running`, `periscope`, `periscope_train`, `hydrophone_train`, `solution_range`, `solution_course`, `solution_speed`, `solve`, `tube_1`..`tube_6`, `tubes_external`, `fire`, `chart_table`, `handbook`, `klaxon`, `course_order`, `depth_order`, `periscope_attack`, `hydrophone_sweep`, `periscope_mark`, `solution_plot`, `torpedo_depth`, `salvo_size`, `fire_now`, `propulsion`, `compressor`, `damage_board`.
- A `Marker3D` named `eyepiece` on each periscope.
- Gauges to include: depth (shallow and deep), heading, rudder, both planes, trim, speed, battery, air, hydrophone bearing, periscope bearing, director angle, clock hour and minute.
- `Light3D` nodes in group `lamps_white` or `lamps_red`. The scene root offers `set_lighting("white" | "red" | "emergency")`, matching `systems.lighting`.

## Interior lighting

Graphics quality is the person's top priority, and the submarine's lighting should be strongly atmospheric.

- `control_room.tscn` holds the interior's `WorldEnvironment` (group `game_environment`), so boat-art controls the whole look: AgX tone mapping, near-black ambient, SSAO, SSIL, screen reflections, light volumetric haze and restrained glow.
- Light comes from things in the room: caged lamps, dial lights, the chart lamp, the periscope eyepiece, the hatch. Pools of warm light and real darkness between them, never an even fill.
- Bounce light: a `VoxelGI` covering the room, because lighting changes between white, red and emergency. Bake it into the scene if it bakes here; otherwise call `bake()` while loading.
- Wet paint, brass and glass need roughness variation and reflection probes to catch the lamps.
- The attack lit in red, and lamps that flicker and swing under depth charges, are the pictures to aim for. Always check that dials stay readable.

## Sea world methods

`apply_scene(scene_state: Dictionary)`; `play_event(event: Dictionary)`; `set_eye(bearing_deg: float, elevation_deg: float, height_m: float, fov_deg: float)`, height above the sea, negative under water. It holds its own `Camera3D`, `WorldEnvironment` and sun, and is drawn in `Patrol/SeaView`, a SubViewport with its own world. Stations enables that viewport only while someone looks, sizes it, and calls `Settings.apply_viewport` on it.

### Weather, time of day and the outside view

The surface must look superb in every weather and at every hour, and under water must be gloomy, with a varied seabed.

- `scene_state().environment` with the sun and moon drives the whole look: calm to gale, clear to fog and rain, dawn, noon, dusk, moonlight and black night. Nothing is chosen at random by the renderer, so every player sees the same sea.
- **Seabed:** `sim/terrain.gd`, class `SimTerrain`, is the only source. It is made from the scenario and seed with no nodes: `depth_m(x_m, y_m) -> float`, `kind(x_m, y_m) -> String` ("mud", "sand", "rock", "weed") and `features(rect: Rect2) -> Array` of `{id, kind, x_m, y_m, heading_deg, size_m}` for wrecks, boulders and ridges. The sim uses it for grounding and echoes, and world-art builds the visible seabed from the same calls.
- **Outside camera:** `set_view("eye" | "outside")` and `set_outside(yaw_deg, pitch_deg, distance_m)`, orbiting the boat above or below water. Action `outside_view`, provided by ui. Stations shows it full screen from the same SeaView.
- **It must never give anything away.** Each ship in `scene_state().ships` carries `seen`, true only while a crew member could see it. The outside view draws ships only while `seen` is true. Torpedoes of ours, splashes and explosions are always drawn.

## Real vessels

German forces are the main opponents, with Italian escorts beside them in the Mediterranean. Large German warships are special targets. Every vessel is a real one, chosen by reference and given a `ship_id` by sim, which world-art and ui then use.

- **Stage 1:** Mediterranean, 1942. One Orsa-class torpedo boat escorting one German supply ship.
- **Stage 3:** adds a Type VIIC U-boat.
- **Stage 5:** Norway and the Mediterranean, with German escorts, aircraft and large warships.

The T-class boat is modelled on HMS Tribune under a fictional name.

## Stage 2: the whole T-class (agreed frame, refine through the owner named)

- `assets/boats/t_class/interior.tscn` (boat-art) puts every compartment together in one frame: origin unchanged, bow −Z. The scenes follow the real watertight bulkheads and share their names with the snapshot's pumps and flooding: `torpedo_stowage` (with the tube space through the frame 25 doors), `accommodation` (messes and wardroom), `control_room`, `engine_room` (with the motor room), `after_ends`, then `conning_tower` and `bridge`. Deliver them one at a time; a compartment not finished is behind a shut door, never a blockout.
- Doors are nodes named `Door_<from>_<to>` that a player can walk through, open and shut. Only the player's own compartment and those seen through open doors are drawn; each has its own baked light. Budget: under 4 million triangles a frame, shadows included.
- Controls follow the same `use_` naming and `sim/INTERFACE.md` commands as the control room. New ones: reload gear and tube doors (stowage and tube space), diesels and clutches (engine room), motors and switchboard (motor room), hand steering and after planes (after ends), leaks and valves to mend (every compartment).
- Flooding, fire, smoke, light and power are per compartment in the snapshot, under these same names.
- Work must be shareable: two players can always run the boat, with sailors on routine jobs. Nothing requires three people at once.
- The rule at the top still governs: jobs come from the state of the boat, never from a script.
