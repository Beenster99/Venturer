# Sim interface (version 1)

The sim is plain GDScript with no nodes, scenes or rendering. The host owns the only `SimWorld`; clients only ever see
snapshots, scene state and events. Everything that crosses this boundary is a Dictionary, Array, String, bool, int or float.

Nothing is on rails. The sim has no modes, stances or stages, offers no list of choices and never recommends one. Ships go about
their own business and act only on what they have seen, heard or been told by wireless. A patrol goes on until the crew gives
`end_patrol` or the boat is lost, so sinking the target does not end it.

## Host usage

```gdscript
var world := SimWorld.create("first_contact", {"boat": "t_class", "seed": 1234, "difficulty": "normal"})
world.clock.set_players([1, 77, 912])        # peer ids; call again whenever someone joins or leaves
world.event_raised.connect(_on_sim_event)     # e: Dictionary, see Events
func _process(delta): world.advance(delta)    # real seconds; runs fixed 0.2 s ticks x multiplier
var result := world.command("helm", {"heading_deg": 270.0}, peer_id)   # {ok: bool, reason: String}
var snap := world.snapshot()                  # what the crew can know. Send this to everyone (5 Hz is plenty)
var some := world.snapshot(["clock", "boat"]) # only the named sections
var scene := world.scene_state()              # true positions, for drawing the sea. Never show as text in the UI
var save := world.save_state(); SimWorld.from_save(save)   # exact resume, including random numbers
```

`SimWorld.scenario_ids()`, `SimData.boat(id)`, `SimData.ship(id)`, `SimData.weapon(id)` and `SimData.ids(kind)` read `res://data/`.
The handbook should read its figures from those, never repeat them. `SimCommands.CATALOGUE` lists every command with its station,
arguments, limits and help text; build validation and prompts from it.

`SimTerrain.create(scenario_id, seed)` gives the seabed with no world: `depth_m(x, y)`, `kind(x, y)` and `features(rect)`.

## Units and axes

Metres, seconds, degrees, knots, tonnes; every field name carries its unit (`_m`, `_s`, `_deg`, `_kn`, `_t`). Show feet, yards and
nautical miles in the UI through `SimUnits`. Fractions run 0 to 1. `x_m` is east, `y_m` is north. Headings and bearings are true,
clockwise from north; relative bearings end `_rel_deg` (-180 to 180, starboard positive).
`depth_m` is the depth of the keel, positive down. In Godot space: `Vector3(x_m, -depth_m, -y_m)`, `rotation.y = -deg_to_rad(heading)`.
`pitch_deg` positive is bow up, `roll_deg` positive is a list to starboard.

## Snapshot sections

`clock`: `time_s` since start, `date` "1942-05-14", `time_of_day_h`, `multiplier`, `max_multiplier`, `limit_reason`, `steps`,
`votes` {player: wanted multiplier}, `paused`, `pause_votes` [player]. Steps are 1, 5, 15, 30, 60.

`boat`: `class_id`, `name`, `x_m`, `y_m`, `heading_deg`, `turn_rate_dps`, `speed_kn`, `depth_m`, `depth_rate_mps`, `pitch_deg`,
`roll_deg`, `surfaced`, `bottomed`, `at_periscope_depth`, `periscope_depth_m`, `under_keel_m`, `test_depth_m`, `rudder_deg`, `ordered_heading_deg` (null when
steering by rudder), `ordered_depth_m` (null when planes are manual), `fore_planes_deg`, `after_planes_deg`, `telegraph`,
`propulsion` ("motor", "diesel", "diesel_charge"), `rpm`, `alive`, `lost_reason`.

`systems`: `battery`, `battery_hours` (at present load), `fuel`, `hp_air`, `air_quality`, `air_hours` (until it is bad),
`charging`, `compressor`, `main_ballast` (0 empty, 1 flooded), `main_vents_open`, `blowing`, `q_tank` (0..1), `trim_error_t`
(+ heavy), `trim_moment` (-1 bow light .. 1 bow heavy), `trim_pump` ("off","in","out","forward","aft"), `trim_auto`,
`silent_running`, `lighting` ("white","red","emergency").

`noise`: `level` 0..1, `label` ("silent","quiet","noticeable","loud"), `causes` [{`id`,`text`,`share`}] loudest first,
`cavitating`, `layer_depth_m` (null until a depth change has measured it), `below_layer`.

`damage`: `hull` 1..0, `hull_stress` 0..1 (depth against safe depth), `compartments` [{`id`,`name`,`water_t`,`water`,`leak_tps`,
`pump`,`teams`}], `equipment` [{`id`,`name`,`compartment`,`condition` 1..0,`works`,`repair`,`teams`}], `teams_total`, `teams_free`.

`weapons`: `tubes` [{`id`,`name`,`kind` "internal"/"external",`facing` "bow"/"stern",`state` "empty","loading","loaded","opening","ready",`progress`,`seconds_left`,
`torpedo`,`run_depth_m`}], `reloads`, `running` [{`id`,`fired_s`,`run_s`,`result`}], `gun` {`manned`,`rounds`,`target`,
`firing`,`ready`}. `result` is "running" until the crew hears an explosion or the time runs out ("hit","missed").

`hydrophone`: `works`, `bearing_deg`, `auto_sweep`, `own_noise` 0..1 (how much the boat masks), `sounds` [{`bearing_deg`,
`strength` 0..1 at the trained bearing, `peak` 0..1 if trained straight at it, `kind`, `rpm`, `blades`, sometimes `voice`}]. `voice` names a ship's own recording ("uboat", "cruiser"). `kind` is
"turbine","diesel","steam_recip","electric","torpedo","asdic_ping","explosion","breaking_up","pump". Audio plays exactly this list.

`periscope`: `raised` null/"search"/"attack", `height` 0..1, `bearing_deg`, `zoom` 1.5 or 6, `eye_height_m` (above sea, negative =
under), `exposed_s`, `usable`, `detect_risk` ("low","fair","high"), `on_contact` (contact id nearest the crosswire, or null).

`contacts`: [{`id` "A", `status` "tracked","fading","lost","sunk", `sources` ["sound","sight"], `first_s`, `last_s`, `age_s`,
`bearing_deg`, `bearing_err_deg`, `range_m`, `range_err_m`, `course_deg`, `course_err_deg`, `speed_kn`, `speed_err_kn`,
`x_m`,`y_m` (estimate), `bearing_rate_dpm`, `identity` 0..1, `description`, `matches` [{`ship_id`,`likelihood`}],
`behaviour` ("unknown","steady","zigzag","closing","opening","stopped","attacking"), `trend` ("louder","steady","fainter")}].
`*_err` is one standard deviation. Estimates can be wrong; that is the game.

`solution`: `contact`, `inputs` {`bearing_deg`,`range_m`,`course_deg`,`speed_kn`}, `age_s`, `solved`, `director_angle_deg` (relative
to the bow: fire when the target crosses it), `target_rel_deg` (last known, dead-reckoned), `time_to_fire_s` (null if it will not
cross), `torpedo_run_m`, `torpedo_run_s`, `track_angle_deg`, `quality` 0..1, `hit_chance` 0..1 for one torpedo, `stale`,
`fire_order` null or {`tubes`,`interval_s`}, `advice`.

`environment`: `daylight` 0..1, `visibility_m`, `sea_state` 0..6, `wind_deg`, `wind_kn`, `moon` 0..1, `cloud` 0..1, `weather`, `chart_depth_m`.

`threat`: `level` ("none","possible","hunted","under_attack"), `hearing_asdic`, `charges_in_water`, `summary`.

`evidence`: `facts` [{`id`,`about`,`text`,`value`}]. Plain measurements and nothing else: no choices, scores, for-and-against or advice.
`about` is a contact id, "boat", "sea" or "enemy". `id` is "identity","bearing","range","speed","age" (contacts); "battery","air","water",
"noise","tubes" (boat); "layer","light" (sea); "asdic","charges","torpedo" (enemy, only after we have heard one). `value` is the figure behind the text.

`warnings`: [{`id`, `since_s`, `value`}] active now. Ids are the `code` values in the events table.

`objective`: `title`, `brief`, `state` ("active","complete","failed"), `items` [{`id`,`text`,`done`}], `outcome` (null while playing;
then {`result`,`title`,`score`,`reasons`,`achievements` [{`text`,`points`}],`stats`,`time_s`}). The score is what the patrol achieved: ships sunk
and damaged, contacts identified, contacts followed closely enough to report, and the boat brought home sound. Time counts for nothing.
`stats` has `fired`, `hits`, `sunk_names`, `detected`, `charges` (depth charges dropped).

`crew`: `assist` {`helm`,`depth`,`trim`,`hydrophone`,`periscope`,`plot`,`tubes`,`repair`: bool}. True means sailors do that job.

## Scene state (true, for drawing and spatial sound)

`t`, `scenario_id`, `seed`, `boat` {pose, `class_id`, `telegraph`, `speed_kn`, planes, `rudder_deg`, `periscope`, `periscope_height`, `periscope_bearing_deg`, `blowing`,
`main_vents_open`}, `ships` [{`id`,`ship_id`,`seen`,`x_m`,`y_m`,`depth_m`,`heading_deg`,`speed_kn`,`roll_deg`,`pitch_deg`,`list_deg`,
`sinking` 0..1,`sunk`,`burning`,`smoke`,`searchlight_deg` or null,`gun_flash_s`}], `torpedoes` [{`id`,`x_m`,`y_m`,`depth_m`,
`heading_deg`,`wake`}] (ours and the enemy's), `charges` [{`id`,`x_m`,`y_m`,`depth_m`}] (negative depth is still in the air), `environment` (as the snapshot, plus the sun), `sun_elevation_deg`, `sun_azimuth_deg`.
`seen` is true only while a crew member can see that ship. Interpolate between two states; ships and ids are stable for the whole engagement.

## Events

`event_raised(e)` with `e = {id, type, t, severity ("info","notice","warning","alarm"), text, ...}`. `text` is a finished British
naval-style line for subtitles and the log. Types and extra fields:

| type | extra |
|---|---|
| `contact_new`, `contact_lost`, `contact_regained`, `contact_identified`, `contact_sunk` | `contact`, `bearing_deg` |
| `order_ack` | `command` |
| `depth_reached`, `heading_reached`, `surfaced`, `dived`, `bottomed` | |
| `torpedo_fired` | `tube`, `torpedo` |
| `torpedo_incoming` | `bearing_deg` (an enemy torpedo has been heard, or its track seen) |
| `torpedo_hit`, `torpedo_missed` | `torpedo`, `range_m`, `bearing_deg` |
| `tube_ready`, `tube_loaded` | `tube` |
| `gun_fired`, `gun_hit`, `shell_splash` | `bearing_deg`, `range_m`, `by` "us"/"enemy" |
| `asdic_ping` | `bearing_deg`, `strength` |
| `charge_splash` | `bearing_deg`, `strength` |
| `charge_explosion` | `bearing_deg`, `distance_m`, `above_m`, `shock` 0..1 (camera shake, loose objects, lamps) |
| `hull_creak` | `strength` |
| `leak`, `equipment_damaged`, `equipment_repaired`, `leak_stopped` | `compartment`, `equipment` |
| `warning` | `code`: `battery_low`,`air_foul`,`too_deep`,`shallow`,`noisy`,`trim_heavy`,`trim_light`,`hp_air_low`,`periscope_exposed`,`solution_stale` |
| `spotted` | (we have good reason to think the enemy knows) |
| `time_changed` | `multiplier`, `reason` |
| `objective_done`, `ended` | `item` / `outcome` |

## Commands

`world.command(name, args, player)`. A refused command returns `ok = false` and a `reason` fit to show the player.

| command | args | station |
|---|---|---|
| `telegraph` | `order`: "full_astern","slow_astern","stop","silent","slow","half","full" | helm |
| `propulsion` | `mode`: "motor","diesel","diesel_charge" | motor_room |
| `helm` | `heading_deg` (sailor steers) | helm |
| `rudder` | `angle_deg` -30..30 (by hand) | helm |
| `depth` | `depth_m` (sailors work the planes) | planes |
| `planes` | `fore_deg`, `after_deg` -25..25 (by hand) | planes |
| `main_vents` | `open` | ballast |
| `blow_main` | `on` | ballast |
| `q_tank` | `flood` | ballast |
| `trim_pump` | `mode`: "off","in","out","forward","aft","auto" | ballast |
| `dive`, `crash_dive`, `surface`, `periscope_depth` | | command (drills that set several controls) |
| `silent_running` | `on` | command |
| `lighting` | `mode`: "white","red" | command |
| `compressor` | `on` | motor_room |
| `bilge_pump` | `compartment`, `on` | damage |
| `repair` | `target` (equipment or compartment id), `teams` 0..3 | damage |
| `lend_hand` | `target` (a player is working on it now; resend each second) | damage |
| `hydrophone_train` | `bearing_deg` | hydrophone |
| `hydrophone_sweep` | `on` | hydrophone |
| `periscope` | `raise`: "search","attack","none" | periscope |
| `periscope_train` | `bearing_deg` | periscope |
| `periscope_zoom` | `high` | periscope |
| `observe` | (marks the ship on the crosswire: bearing, range, angle) | periscope |
| `solution_target` | `contact` | fruit_machine |
| `solution_set` | any of `range_m`,`course_deg`,`speed_kn` | fruit_machine |
| `solution_from_plot` | | fruit_machine |
| `solve` | | fruit_machine |
| `tube_ready` | `tube`, `ready` (opens the bow cap) | torpedo |
| `torpedo_depth` | `depth_m` | torpedo |
| `tube_load` | `tube` | torpedo |
| `fire` | `tubes`, `interval_s` | command |
| `fire_on_angle` | `tubes`, `interval_s` (fires itself as the target crosses) | command |
| `cancel_fire` | | command |
| `gun` | `man`: bool | gun |
| `gun_target` | `contact`, `fire`: bool | gun |
| `end_patrol` | (set course for home; refused with a reason while hunted, with weapons in the water, or with a warship close) | command |
| `assist` | `job`, `on` | any |
| `time_vote` | `multiplier` | any |
| `pause_vote` | `on` | any |

`assist` jobs: `helm`, `depth`, `trim`, `hydrophone`, `periscope`, `plot`, `tubes`, `repair`. Turning a control by hand takes that job from the
sailors; `assist` with `on` true gives it back.

Compartment ids (T-class, bow to stern): `tube_space`, `torpedo_stowage`, `accommodation`, `control_room`, `engine_room`,
`motor_room`, `after_ends`. Equipment ids: `tubes`, `fore_planes`, `after_planes`, `steering`, `motors`, `diesels`, `battery`,
`ballast_pump`, `hp_air`, `hydrophone`, `search_periscope`, `attack_periscope`, `gyro`, `lighting`, `gun`.

Additions may arrive without a version change. Renames and removals will not, without a message to every thread.

## Ships in data/ships

`type` is "escort" (hunts), "merchant", "warship" (large, protected by escorts) or "submarine" (runs on the surface, dives when alarmed, may hunt us). `nationality`, `hunt`, `sensors` and `weapons`
describe how each one fights. `commonness` is how often a crew would expect to meet one; it shapes `matches`.
In the scene state a ship's `depth_m` is how far she is below her normal waterline: 0 on the surface, about 8.5 for a U-boat at periscope depth.
A hit by an enemy torpedo arrives as `charge_explosion` with `shock` 1.0. Fields listed under `estimated` are tuned for play or not yet sourced; the handbook should not present them as record.

## Traffic

A scenario's `traffic` lists other sailings: `first_h`, `every_h` and `ships` (as in `ships`; `chance` 0..1 makes one optional). They cross the
patrol area on their own timetable, coming in from beyond the horizon, so new ships may join `scene_state().ships` at any time.

## Sailors at empty stations

`var hand := SimStandIn.new(world, ["helm", "sensors", "attack", "engineering"])`, then `hand.step()` every tick or second. The host runs
one for the stations nobody is at. It does routine only: sweeps the hydrophone, marks and solves for the target the crew chose, mends,
pumps and catches a boat that is sinking out of control. It never picks a target, a course or a depth, and never fires. Tubes are
reloaded by the sailors whenever `assist.tubes` is on.

## Simulated crews

`SimTestCrew` plays whole patrols to test the rules. Its leanings ("attack", "defend", "run", "hide", "adaptive") are labels for how a
test crew behaves; nothing in the sim reads them.

```
godot --headless --script res://sim/crew/run_engagements.gd -- runs=8 only=first_contact policies=attack,hide boat=u_class threads=1
```

The situations in `sim/tests/situations` exist only for these tests and are not part of the game.
