# Venturer: interfaces for every build thread

Published by the lead. This file and `main.bundle` always match. If something here blocks you, message the lead thread with the change you want.

## Start

```
git clone -b main /mnt/project-files/venturer/main.bundle ~/venturer && cd ~/venturer
git config user.name "<area>"; git config user.email noreply@anthropic.com
git update-ref refs/remotes/lead/main main
tools/check.sh                     # import, tests, short headless patrol
tools/get_main.sh                  # later: rebase on the newest main
tools/deliver.sh <area>            # commit first; then message the lead thread
```

- **Engine: Godot 4.7.2 stable**, already installed as `godot` with export templates. Do not use 4.8. Typed GDScript, tabs, Jolt, Forward+.
- See your work: `apt-get update && apt-get install -y mesa-vulkan-drivers`, then `tools/shot.sh out.png 3 --quick`. This is real Forward+ on the CPU, so it is slow. `--smoke` and `--quick` are game arguments after `--`.
- Blender: `pip install bpy==5.2.6` fails on Python 3.13 for some versions; if so use a Blender tarball. Commit scripts beside the `.glb` they make.
- Commit only inside your own folders. Put tests in `<area>/tests/test_*.gd` (see `tools/test.gd`).
- **The bar is a finished game.** Nothing the players can see may be a placeholder in a delivered build. Text is plain, short British English.
- Assets must be made here, or carry a licence that allows redistribution (CC0, CC-BY, OFL, public domain). List each one in `<area>/CREDITS.md` with source and licence.
- Budget for the whole control room on a mid-range PC (GTX 1660, 1080p, 60 fps on High): 1.5 million triangles, 1.5 GB of textures, 8 shadowed lights. Sea view: 800,000 triangles.

## Conventions

- 1 unit = 1 metre. Angles in degrees at every interface. Speeds in m/s, times in seconds, depths in metres below the surface (positive down).
- Bearings and headings are true, 0 = north, clockwise. Positions are `[east, north]`.
- **Sea world:** north = -Z, east = +X, up = +Y, sea level y = 0. The player's boat is always the origin; everything else is placed by offset from it.
- **Boat interior:** never moves. Bow = -Z, starboard = +X, y = 0 at the control room deck plates, x = 0 on the centreline. The periscope well is at x = 0, z = 0.
- Physics layers: 1 boat, 2 player, 3 interact, 4 loose objects.

## Who provides what

| Path | Owner | Contract |
| --- | --- | --- |
| `core/` | lead | `Game`, `Settings`, `Events`, `Data`, `Version`, `Scenes`, `patrol.tscn` |
| `sim/sim.gd` autoload `Sim` | sim | Public members listed below. Rules live in plain classes with no nodes, so they run headless and fast |
| `data/**.json` | sim | Facts and tuning. The handbook reads the same files. Key names end in their unit |
| `net/net.gd` autoload `Net` | coop | Public members in the stub |
| `player/crew.tscn` | coop | Spawns players and visible AI crew, provides the active `Camera3D` |
| `stations/stations.tscn` | coop | Binds controls in the boat to `Sim.order`, drives moving parts, shows the periscope picture |
| `assets/boats/<class>/control_room.tscn` | boat-art | Interior with collision on layer 1 and the nodes below |
| `assets/ships/<id>.tscn` | world-art | One per `data/ships`. Origin at waterline amidships, bow = -Z. `assets/boats/<class>/exterior.tscn` is also world-art |
| `world/sea_world.tscn` | world-art | Methods below. `world/harbour.tscn` is the main menu backdrop |
| `ui/*.tscn`, `help/*.tscn`, autoload `Help` | ui | Paths in `core/scenes.gd`. Each is a `CanvasLayer` or full-rect `Control` |
| `audio/audio.gd` autoload `Audio`, `audio/boat_sound.tscn` | audio | Buses are created in the stub. `boat_sound.tscn` listens to `Events` and places 3D sound in the boat |

## Flow

`Game.state`: BOOT > MENU > LOBBY > LOADING > PATROL > DEBRIEF. Listen to `Events.state_changed`.

- Menu: `Net.host_solo()` or `Net.host_online()` or `Net.join(code)`, then `Game.go_to_lobby()`.
- Lobby (host): `Game.start_patrol({"scenario": "first_contact", "boat": "t_class"})`. Net runs `Game.load_patrol(session)` on every machine.
- `Events.loading_progress(ratio, label)` is real progress. `Net.everyone_ready()` returns once all machines have loaded.
- Overlays: `Events.menu_requested.emit(&"settings" | &"pause" | &"handbook")`. They free themselves to close. While `Game.overlay_open()`, players do not move.
- Handbook: `Events.handbook_requested.emit(page_id)`, "" means the page for the current context.

## The simulation

The host runs it. **Everyone reads `Sim.view`**, a Dictionary replaced by each snapshot and announced by `Events.view_updated`. Host updates at 20 Hz or better, network snapshots at 10 Hz: smooth anything you draw. `core/example_view.json` is a complete example and is the format. In short:

- `view.boat`: `pos, heading, course_ordered, rudder, speed, telegraph (-3..4), depth, depth_ordered, pitch, roll, trim, ballast (0..1), propulsion ("motors"|"diesels"), battery, battery_hours, fuel, air, hull, flooding, noise (all 0..1 except hours), noise_parts, silent, periscope (0 down..1 up), scope_bearing, hydrophone_bearing (both relative to the bow), surfaced, damage[{id, title, compartment, severity, progress}]`
- `view.contacts[]`: what the crew **believes**, with `_sd` uncertainties. `range` is -1 when unknown. Never show anything more certain than this.
- `view.visible[]`: true positions of what an eye at the periscope or bridge could see now, for drawing only. Never print these numbers.
- `view.weapons`, `view.solution` (null when none), `view.odds`, `view.objective`, `view.env`, `view.stations` (station to peer id, 0 = AI crew).
- `view.phase`: "quiet", "approach", "attack", "evading", "escaped", "ended". `view.outcome`: "", "success", "partial", "lost".
- `view.posture`: "", "attack", "defend", "run", "hide". `posture_votes`: peer id to choice.

`Sim` members: `view`, `running`, `start(session)`, `stop()`, `pause(on)`, `order(name, args)`, `execute(name, args, peer_id) -> String`, `apply_snapshot(snapshot)`, `next_scale(direction)`.

### Orders: `Sim.order(name, args)`

Anyone may call it on any machine. A refusal comes back as `Net.order_refused(name, reason)`, with a reason fit to show.

| Order | Args |
| --- | --- |
| `helm.course`, `helm.rudder` | `{deg}` (rudder -35..35, cancels the course) |
| `helm.telegraph` | `{step}` -3..4: full astern .. stop .. dead slow, slow, half, full |
| `helm.propulsion` | `{mode: "motors" or "diesels"}` |
| `dive.depth` | `{m}` |
| `dive.vents`, `dive.blow`, `dive.pump` | `{open}`, `{on}`, `{rate: -1..1}` |
| `boat.silent` | `{on}` |
| `scope.raise`, `scope.turn` | `{up}`, `{deg}` relative to the bow |
| `scope.mark` | `{kind: "bearing", "range" or "angle", value}` a reading from the periscope |
| `scope.identify` | `{contact_id, class_id}` |
| `listen.turn` | `{deg}` relative to the bow |
| `listen.ping` | `{}` ASDIC: true range, but it gives you away |
| `attack.target`, `attack.set` | `{contact_id}`, `{field: "speed", "range", "course" or "angle_on_bow", value}` |
| `attack.solve` | `{}` sets the torpedo calculator from the latest readings |
| `tubes.ready`, `tubes.fire` | `{tube, open}`, `{tubes: [..], spread_deg}` |
| `tubes.reload` | `{tube}` |
| `gun.crew` | `{on}` |
| `repair.assign` | `{damage_id, on}` |
| `posture.vote` | `{choice}` |
| `time.request` | `{scale}` all players must ask for faster; anyone slows at once |

### Sim events: `Events.sim_event(event)`

`{type, t, ...}` on every machine, in order: `contact_new {id}`, `contact_lost {id}`, `contact_identified {id, class_id}`, `ping {strength}`, `escort_alerted {id}`, `escort_lost_us {id}`, `depth_charges_dropped {count, distance}`, `explosion {distance, bearing, strength}`, `torpedo_fired {tube}`, `torpedo_hit {id}`, `torpedo_missed {}`, `ship_sunk {id}`, `damage {id, compartment, severity}`, `repaired {id}`, `depth_warning {}`, `hull_creak {strength}`, `surfaced {}`, `dived {}`, `scope {up}`, `posture {choice}`, `time_scale {scale, reason}`, `crew_report {text, station}`, `patrol_ended {outcome}`.

## Boat interior nodes

Three stations, matching three players: **helm** (wheel, telegraph, planes, depth, trim), **listen** (hydrophones, ASDIC, chart), **attack** (periscope, torpedo calculator, tubes). The periscope may be used by anyone.

- `Marker3D` named `Stn_helm`, `Stn_listen`, `Stn_attack`, `Stn_periscope`, `Stn_chart`: at deck height, where a person stands or sits, -Z facing the work. Metadata `eye_height` (1.62 standing, 1.15 seated).
- `Marker3D` named `Spawn_1`..`Spawn_3` and `Crew_1`..`Crew_6` for AI sailors, with metadata `pose`: "stand", "sit", "lean".
- **Controls:** a `Node3D` whose own pivot is its axis, with metadata `control_id`, `axis` (Vector3, local), `min_deg`, `max_deg`, and `title`; or `slide_m` instead of degrees. One child `Area3D` on layer 3 covers what the player points at. Whoever drives it calls `rotation = axis * deg_to_rad(lerp(min_deg, max_deg, v))` from its rest pose.
- **Gauges:** the needle node, same metadata but `gauge_id`, plus `min_value`, `max_value` in interface units.
- `control_id`: `helm_wheel`, `telegraph_port`, `telegraph_starboard`, `planes_fore`, `planes_aft`, `vents`, `blow`, `trim_pump`, `silent_order`, `periscope_hoist`, `periscope_train`, `hydrophone_train`, `asdic_key`, `calculator_bearing`, `calculator_range`, `calculator_speed`, `calculator_angle`, `tube_1`..`tube_6`, `tube_ext`, `fire`, `chart_table`, `handbook`, `alarm`.
- `gauge_id`: `depth_shallow` (0..30), `depth_deep` (0..150), `heading`, `rudder`, `planes_fore`, `planes_aft`, `trim`, `speed`, `battery`, `air`, `hydrophone_bearing`, `periscope_bearing`, `director_angle`, `clock_hour`, `clock_minute`.
- `Light3D` nodes in group `lamps_white` or `lamps_red`. A node named `Lighting` may offer `set_mode("white" | "red" | "emergency")`.

## Sea world methods

`apply_view(view: Dictionary)` each update; `set_eye(bearing_true: float, elevation: float, height_m: float, fov: float)` for the periscope (height below 0 is under water); `set_quality(level: String)`; `play_event(event: Dictionary)`. It holds its own `Camera3D`, `WorldEnvironment` and sun. It is drawn in `Patrol/SeaView` (a SubViewport), which stations enables only while someone looks.

## Real vessels

`cargo_ship` is a stand-in id. Reference picks a real Italian merchant ship; sim, world-art and ui then use its id. The first patrol: one Orsa-class torpedo boat, one merchant, off Sicily in April 1942, with a T-class boat modelled on HMS Tribune under a fictional name.
