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
The clock drops to 1 once when a contact is new or back after 15 minutes, comes inside 3 km, or turns towards us; the crew may then agree to go faster again. `max_multiplier` is 15 with a contact on the plot, 5 with one inside 9 km, and 1 only with a warship inside
4 km, weapons in the water, aircraft in sight, or while we are hunted. A boat lying low (well below periscope depth and quiet) may go to 15 with a contact between 4 and 9 km when she is not hunted, and to 5 in spite of a warship near by or a recent hunt, once 90 seconds have passed with no ping, charge or attack; the next one brings back real time. A contact nobody has heard or seen for 3 minutes does not count.

`boat`: `class_id`, `name`, `x_m`, `y_m`, `heading_deg`, `turn_rate_dps`, `speed_kn`, `ordered_speed_kn` (what the telegraph's order comes to as she is now, once she has settled), `depth_m`, `depth_rate_mps`, `pitch_deg`,
`roll_deg`, `surfaced`, `bottomed`, `aground` (held by a shoal, until she moves again), `at_periscope_depth`, `periscope_depth_m`, `under_keel_m`, `test_depth_m`, `rudder_deg`, `ordered_heading_deg` (null when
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
A tube's `state` may also be "service": its torpedo is out for a check, with `stage` "draw" (to 0.3), "check" (to 0.7) and "home". `checked` tells that a player has looked this torpedo over,
and `found` what was wrong with it then: "", "gyro", "depth" or "pistol". Of a fault nobody has found, nothing is said.
Each of `running` also has `from_x_m`, `from_y_m`, `course_deg` (as aimed), `speed_kn`, `range_m`, and `x_m`, `y_m`: where it is by the stopwatch, or was when it was heard to hit.
Only our own are listed, for 15 minutes from firing. A torpedo that strays or stops is plotted as if it had not. These seven are missing for torpedoes in a patrol saved by an older version.

`hydrophone`: `works`, `bearing_deg`, `auto_sweep`, `own_noise` 0..1 (how much the boat masks), `sounds` [{`bearing_deg`,
`strength` 0..1 at the trained bearing, `peak` 0..1 if trained straight at it, `kind`, `rpm` (her true turns at this moment), `blades`, `key`, `trait`, sometimes `voice`}]. `key` stays the same for one ship or torpedo and means nothing else (a ship's asdic has her key with "p" after it).
`trait` is what is wrong with her screws: "even", "tick" (a chipped blade), "whine" (gearbox), "flutter" (bent shaft). Escorts that hunt together differ. `voice` names a ship's own recording ("uboat", "cruiser"). `kind` is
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

`sea`: `objects` [{`id`,`kind` ("raft","mine","wreckage"),`bearing_deg`,`range_m`,`text`,`alongside`,`picking_up` 0..1}] that the crew has seen in the last half hour, `mines_reported` [{`points` [[x_m, y_m]],`text`}],
`signals` [{`id`,`t`,`text`,`place` null or {`x_m`,`y_m`,`error_m`,`seen_s`,`course_deg`,`speed_kn`}}], `barometer_hpa`, `barometer_trend` ("falling","steady","rising"),
`marks` [{`id`,`kind`,`lines` [{`x_m`,`y_m`,`bearing_deg`}],`place` null or {`x_m`,`y_m`},`error_m` null or metres}]: things ashore that somebody has taken a bearing on. See "On the coast".

`requests`: `list` [{`id`,`kind` (thirteen, see "Requests"),`text`,`received_s`,`place` null or {`x_m`,`y_m`,`error_m`},`letter` null or "R",`facts` [sentences],`result` null or a sentence,`level` 1..5,`window` null or {`from_s`,`to_s`} patrol time,
`friends` [{`name`,`x_m`,`y_m`}] where our other boats lie (only for "line"),
`target` null or {`kind`,`name`,`seen`,`state` null until seen, then "whole","hit","on fire","destroyed"}}],
`party` null or {`request`,`people`} aboard and waiting to be landed, `folboat` ("aboard","getting ready","away"), `ready` 0..1. See "Requests".

`crew`: `assist` {`helm`,`depth`,`trim`,`hydrophone`,`periscope`,`plot`,`tubes`,`repair`,`engines`,`initiative`: bool}. True means sailors do that job.

## Scene state (true, for drawing and spatial sound)

`t`, `scenario_id`, `seed`, `boat` {pose, `class_id`, `telegraph`, `speed_kn`, planes, `rudder_deg`, `periscope`, `periscope_height`, `periscope_bearing_deg`, `blowing`,
`main_vents_open`}, `ships` [{`id`,`ship_id`,`seen`,`x_m`,`y_m`,`depth_m`,`heading_deg`,`speed_kn`,`roll_deg`,`pitch_deg`,`list_deg`,
`sinking` 0..1,`sunk`,`burning`,`smoke`,`searchlight_deg` or null,`gun_flash_s`}], `torpedoes` [{`id`,`x_m`,`y_m`,`depth_m`,
`heading_deg`,`wake`}] (ours and the enemy's), `charges` [{`id`,`x_m`,`y_m`,`depth_m`}] (negative depth is still in the air), `environment` (as the snapshot, plus the sun), `sun_elevation_deg`, `sun_azimuth_deg`.
Ships also have `model`, `lit` (lamps along her whole side: hospital and neutral ships at night) and `guns_out` (a trap whose covers are down). `objects` [{`id`,`kind`,`x_m`,`y_m`,`heading_deg`,`people`,`seen`}] float on the
surface; `mines` [{`x_m`,`y_m`,`depth_m`}] are moored ones within 500 m, given only so that they can be drawn close to under water.
`seen` is true only while a crew member can see that ship. Interpolate between two states; ships and ids are stable for the whole engagement.

## Events

`event_raised(e)` with `e = {id, type, t, severity ("info","notice","warning","alarm"), text, ...}`. `text` is a finished British
naval-style line for subtitles and the log. Types and extra fields:

| type | extra |
|---|---|
| `torpedo_checked` | `tube`, `found`; no text, whoever is there has to say it |
| `propeller_change` | `contact`, `bearing_deg`, `change` "faster" or "slower": a sailor counts her turns, and is sure some 15 to 30 seconds after she changes. Not raised while a player listens: sweep off, and `hydrophone_train` within the last 60 seconds. Speeding up also marks her `wary` until somebody looks at her |
| `contact_new`, `contact_lost`, `contact_regained`, `contact_identified`, `contact_sunk` | `contact`, `bearing_deg` |
| `order_ack` | `command` |
| `depth_reached`, `heading_reached`, `surfaced`, `dived`, `bottomed` | |
| `torpedo_fired` | `tube`, `torpedo` |
| `torpedo_incoming` | `bearing_deg` (an enemy torpedo has been heard, or its track seen) |
| `torpedo_hit`, `torpedo_missed` | `torpedo`, `range_m`, `bearing_deg` |
| `tube_ready`, `tube_loaded` | `tube` |
| `gun_fired`, `gun_hit`, `shell_splash` | `bearing_deg`, `range_m`, `by` "us"/"enemy" |
| `gun_fired` by a player | also `gun` "deck", `train_deg`, `elevation_deg`; `range_m` is what that elevation reaches |
| `shell_fall` | `gun`, `bearing_deg`, `range_m`, `flight_s`, `hit`, `seen`, `fall`: "hit","short","over","wide" of the nearest ship or shore target to the line of fire, or "" with nothing near it or the splash not seen |
| `light_gun` | `gun` "light", `firing`: raised when a burst begins and ends, `train_deg`, `elevation_deg` |
| `aircraft_shot_down` | `bearing_deg`, `range_m` |
| `asdic_ping` | `bearing_deg`, `strength` |
| `charge_splash` | `bearing_deg`, `strength` |
| `charge_explosion` | `bearing_deg`, `distance_m`, `above_m`, `shock` 0..1 (camera shake, loose objects, lamps) |
| `hull_creak` | `strength` |
| `leak`, `equipment_damaged`, `equipment_repaired`, `leak_stopped` | `compartment`, `equipment` |
| `warning` | `code`: `battery_low`,`air_foul`,`too_deep`,`shallow`,`noisy`,`trim_heavy`,`trim_light`,`hp_air_low`,`periscope_exposed`,`solution_stale` |
| `sighting` | `kind` "raft","wreckage","mine" (with `object`), "folboat" (ours, coming back), "flare" (somebody ashore has seen us; no object), "fishing" (a fishing boat has seen us) "trap" (with `contact`) or "landmark" (sailors on the bridge by day, once for each; `landmark` is its kind); `bearing_deg`, `range_m` |
| `wireless` | `signal` (id in `sea.signals`) |
| `weather` | `weather` (only when somebody can see it) |
| `request_received`, `request_news` | `request`: a signal that asks for something; something established or finished about one |
| `shore_bearing` | `mark` (id in `sea.marks`), `kind`, `bearing_deg`, `lines`; no text, whoever took it has to say it |
| `shore_light` | `request`, `bearing_deg`, `letter`: what the light on the beach is flashing, which may not be the letter agreed |
| `folboat` | `request`, `state` "away","lost","aboard" |
| `bottomed` | `depth_m`: she struck the bottom with way on her, which hurts but does not break her |
| `shore_explosion` | `request`, `bearing_deg`, `range_m`: the saboteurs' charges |
| `shore_shell` | `request`, `bearing_deg`, `range_m`, `hit`: where one of our shells fell ashore |
| `wireless_sent` | `contact` |
| `wire_scrape` | (a mine's mooring wire against the hull) |
| `picked_up` | `object`, `people`, `who` ("airmen","sailors","nobody") |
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
| `main_vents` | `open`. Opening them takes her to periscope depth if she was being held on the surface; shut half way, she lies low until `dive` or `surface` | ballast |
| `blow_main` | `on` | ballast |
| `q_tank` | `flood` (after `crash_dive` the sailors blow it on passing 20 m; flooded by this order it is ours to blow) | ballast |
| `trim_pump` | `mode`: "off","in","out","forward","aft","auto" | ballast |
| `dive`, `crash_dive`, `surface`, `periscope_depth` | | command (drills that set several controls) |
| `silent_running` | `on` | command |
| `lighting` | `mode`: "white","red" | command |
| `compressor` | `on` | motor_room |
| `bilge_pump` | `compartment`, `on` | damage |
| `repair` | `target` (equipment or compartment id), `teams` 0..3 | damage |
| `tighten` | `compartment`: one stroke on its leak | damage |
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
| `torpedo_service` | `tube`, `stage` "draw","check","home": one stroke. Internal and loaded tubes only, one at a time | torpedo |
| `tube_load` | `tube` | torpedo |
| `tube_work` | `tube`, `stage` "drain","open","rig","haul","shut": one stroke of loading it | torpedo |
| `fire` | `tubes`, `interval_s` | command |
| `fire_on_angle` | `tubes`, `interval_s` (fires itself as the target crosses) | command |
| `cancel_fire` | | command |
| `gun` | `man`: bool | gun |
| `gun_target` | `contact`, `fire`: bool | gun |
| `gun_take` | `gun` "deck"/"light", `on`: bool | gun |
| `gun_lay` | `gun`, `train_deg` (from the bow, starboard positive), `elevation_deg` | gun |
| `gun_trigger` | `gun`, `on`: bool | gun |
| `gun_load` | `gun`: one stroke of loading it | gun |
| `pick_up` | `object` (a raft lying alongside, `sea.objects[].alongside`, with the boat on the surface at 2.5 knots or less; takes 150 s, and moving off or diving breaks it off) | bridge |
| `folboat_launch` | `request` (a landing, fetch, survey or raid; on the surface, at 1.5 knots or less, within 5,000 m, sea state 4 or less, 5 with the wind off the land; takes 240 s) | bridge |
| `report_contact` | `contact`: signal base where she is; surfaced, she must have been seen, five minutes between signals, and the enemy may take a bearing | command |
| `end_patrol` | (set course for home; a ship already going down counts as sunk; refused with a reason while hunted, with weapons in the water, or with a warship close) | command |
| `assist` | `job`, `on` | any |
| `time_vote` | `multiplier` | any |
| `pause_vote` | `on` | any |

`assist` jobs: `helm`, `depth`, `trim`, `hydrophone`, `periscope`, `plot`, `tubes`, `repair`, `engines`, `initiative`. Turning a control by hand takes that job from the
sailors; `assist` with `on` true gives it back.

Compartment ids (T-class, bow to stern): `tube_space`, `stowage`, `messes`, `wardroom`, `control_room`, `conning_tower`, `engine_room`,
`motor_room`, `after_ends`. Equipment ids: `tubes`, `fore_planes`, `after_planes`, `steering`, `motors`, `diesels`, `battery`,
`ballast_pump`, `hp_air`, `hydrophone`, `search_periscope`, `attack_periscope`, `gyro`, `lighting`, `gun`.

Additions may arrive without a version change. Renames and removals will not, without a message to every thread.

## Ships in data/ships

`type` is "escort" (hunts), "merchant", "warship" (large, protected by escorts) or "submarine" (runs on the surface, dives when alarmed, may hunt us). `nationality`, `hunt`, `sensors` and `weapons`
describe how each one fights. `commonness` is how often a crew would expect to meet one; it shapes `matches`.
In the scene state a ship's `depth_m` is how far she is below her normal waterline: 0 on the surface, about 8.5 for a U-boat at periscope depth.
A hit by an enemy torpedo arrives as `charge_explosion` with `shock` 1.0. Fields listed under `estimated` are tuned for play or not yet sourced; the handbook should not present them as record.

## Stage 2: the whole boat

Fields are added to existing sections; nothing is renamed except two compartments (`torpedo_stowage` is now `stowage`; `accommodation` is now
`messes` and `wardroom`). Commands still accept the old two ids.

`route` (section): `points` [[x_m, y_m]] still ahead, `following`. `SimBoat.speed_for`, `battery_drain(knots)` and `fuel_drain(knots)` (shares per
hour) give the cost of a leg.

`damage.compartments` gain `fire` 0..1, `smoke` 0..1, `power` (bool), `light` 0..1. `damage.doors` {id: shut}, ids "<from>_<to>" as the
interior's `Door_<from>_<to>`; `doors` in data/boats lists each pair, and `openings` the pairs with no door between them. Water, smoke and fire pass through open doors, and a shut door holds them. Smoke slows all work there
and clears slowly, or quickly on the surface with a diesel running. A compartment without power has no working electrical equipment.

`machinery` (section): `port` and `starboard`, each {`on` (starting or running), `diesel` ("stopped","starting","running"), `clutch` (bool, engine to motor), `motor` ("drive","charge","off"),
`turning` (bool), `rpm` (shaft), `engine_rpm` (diesel)}, `drive`, `sailors` (bool, `assist.engines`), `charge_per_h` (battery share per hour now, 0 when not charging), `hours_to_full` (null when not charging).
`systems.charging` and `boat.propulsion` follow from what the machinery is really doing.

Each of `weapons.tubes` gains `stage` (null, or while loading "drain","open","rig","haul","shut"), `strokes` and `strokes_of` (done and needed in this stage), `draining`, `hands` (players who made a stroke in the last 1.5 s) and `sailors` (true while the sailors themselves are moving the work on).
`systems` gains `hand_steering` and `hand_planes`.

| command | args | station |
|---|---|---|
| `route_set` | `points`: flat list x, y, x, y in metres, up to 24 numbers; empty clears | any |
| `route_add` | `x`, `y` in metres: one point at the end, 12 at most | any |
| `route_move` | `x`, `y`, `to_x`, `to_y`: the point nearest `x`, `y`, within 60 m | any |
| `route_remove` | `x`, `y`: likewise. These three change one point only, so several players can work on the route at once | any |
| `route_follow` | `on` (a `helm` or `rudder` order turns it off and keeps the route; speed and depth are never changed) | any |
| `door` | `door` id, `shut` | any |
| `breaker` | `compartment`, `on` (restores or cuts its power) | any |
| `diesel` | `side`: "port","starboard", `on` | engine_room |
| `engine_clutch` | `side`, `in` | engine_room |
| `main_motor` | `side`, `mode`: "drive","charge","off" | motor_room |
| `hand_gear` | `gear`: "steering","after_planes", `on` (slow, but works when the power gear does not) | after_ends |

- `propulsion` remains the order from the control room: sailors then work both sides. Touching `diesel`, `engine_clutch` or `main_motor` turns `assist.engines` off;
  `assist` with job `engines` gives it back.
- To drive on a diesel: engine running, clutch in, motor "off" or "charge". To charge: the same with the motor on "charge". On the battery: clutch out, motor "drive".
- `repair` with a compartment id sends hands to its fire first, then its leak. `lend_hand` takes any equipment or compartment id, or `tube_<n>` to help load a tube; resend it each second (it lapses after 2.5).
  With a fire it is an extinguisher: a usual fire is out in about 8 s, the worst in 15. On a leak or a tube being loaded it is the same as one stroke, for older callers.
- Strokes: `tube_work`, `torpedo_service`, `tighten` and `gun_load` each do one heave that moves something. A player has one every 0.6 s, over all of them; players at the same job all count.
  A stroke too soon, or for the stage or job just finished, is accepted and does nothing. One for a later stage is refused.
- `tighten`: a usual leak takes 4 to 8 strokes, the worst 12. `damage.compartments[].strokes_left` says how many are left.
- `tube_work` {`tube`,`stage`} loads a tube, and begins it if the tube is empty: "drain" 1 (then `draining` is true and it runs out by itself in 5 s, up to `progress` 0.15), "open" 1 (0.2), "rig" 5 (0.5), "haul" 5 (0.9), "shut" 1.
  Refused with a tilt of 8 degrees or more. Loud for 3 s after each stroke except "drain". Sailors go on at their own slow pace, except in silent running, and the strokes add to it. All of it is kept in a save.
  With `assist.tubes` off a tube loads only while a player lends a hand; with it on, a helping player makes it faster.
- Sailors with `assist.repair` on also reset breakers and shut the doors round a fire or a flood.
  What nobody has seen to for 40 seconds they see to themselves: a repair party to the worst leak or fire, the bilge pump where water stands (in silent running only once there are 5 t aboard), and after 80 seconds
  motors, planes, steering, ballast pump or air bottles that are out of action. `repair` with 0 teams, or `bilge_pump` off, calls them off that job for five minutes. With `assist.repair` or `assist.initiative` off they do none of it.
- With `assist.depth` and `assist.initiative` on and nobody acting, sailors blow the main tanks when she has been falling past her test depth for 15 seconds, and flood them again once she is back at the depth ordered. Any order to the main vents or the main blow takes it out of their hands.

**Difficulty.** On "calm" escorts judge our place about a third worse, give up sooner, and charges do two thirds of the harm; on "hard" they judge it about a quarter better and stay longer. `sim/crew/run_hunts.gd` measures how often a boat is lost in one hunt.

| `engine_valve` | `valve`: "induction","exhaust_port","exhaust_starboard", `open` | engine_room |
| `battery_group` | `to`: "up","down" | motor_room |
| `battery_fans` | `on` | motor_room |

**Valves.** `machinery.valves` {`induction`,`exhaust_port`,`exhaust_starboard`: true when open}, `machinery.by_tower`. Sailors open them with the engines and, while `assist.engines` is on, shut them one by one before the main vents
open, so diving from diesels takes about 6 s longer than from motors. A crew that expects to dive in a hurry can stop the engines first, or shut the induction and let the engines breathe through the bridge hatch (it
and the doors down to the engine room must be open; the draught also clears smoke quickly). With no air or a shut exhaust the engine chokes (event `engine_stifled`). With `assist.engines` off the vents do not wait:
a valve open under water floods the engine room (event `valve_flooding`) until somebody, or after 8 s a sailor, shuts it.

**Grouping.** `systems.battery_grouping` "up" or "down". Grouped down gives at most 62% of full speed under water; grouped up gives all of it but wastes a sixth of the current at slower speeds. Changing over stops the motors for 8 s
(`systems.motors_ready` false) and makes a noise. Sailors change it when the telegraph moves to or from "full" and otherwise leave a player's setting alone, so a crew that may need to sprint can group up early. Warning `grouped_down`.

**Gas.** Charging above about 80% gives off hydrogen: `systems.battery_gas` 0..1, `systems.battery_fans`. Above 0.35 (warning `battery_gas`) a near miss or a fire in the messes can set it off (event `battery_explosion`). The fans clear it in some minutes,
but under water they can be heard (noise cause `battery_fans`). Sailors run them while charging and stop them for silent running. Stopping the charge early, or diving with gas left, is the crew's choice.

New events: `valve_moved` {`valve`,`open`}, `battery_grouped` {`grouping`}, `waypoint_reached` {`last`}, `fire_started`, `fire_out`, `power_lost`, `power_restored` {`compartment`}, `door_moved` {`door`,`shut`}, `engine_started`, `engine_stopped` {`side`},
`tube_stage` {`tube`,`stage`}.

`surface` now drives her up on the planes, blows with stored air only near the top, and leaves the rest to the low-pressure blower (`systems.blower`, noise cause "blower"),
so it costs a tenth of the air or less and still works with none. A boat that is badly heavy blows at once, and `blow_main` still blows at any depth.

The hatch to the bridge is the door `conning_tower_bridge`. It opens only on the surface with the main vents shut. When she dives a sailor pulls it shut
if `assist.repair` is on; otherwise somebody must, or the tower floods (event `hatch_flooding`), and the control room after it unless `control_room_conning_tower` is shut.

On the bridge: `bridge_sight` {`bearing_deg`} then `observe` marks the ship nearest the sight; `look_out` {`bearing_deg`}, resent each second, searches 20 degrees either side with binoculars (ships and aircraft are seen
sooner and further); `klaxon` sounds the alarm (event `klaxon`) and crash-dives; `signal_lamp` {`on`} can be seen a long way off by anybody (`periscope.lamp`).

`hit_chance` is for one torpedo and `solution.salvo_chance` that at least one of a salvo hits (the tubes on order, or all that are ready, 5 s apart). They share one aim, so they mostly hit or miss
together. Both are for the moment she crosses the angle, and count how good the copied bearing was and how long nobody has looked at her. Both fall when she is seen or heard to be alarmed (`contacts[].wary`, `solution.wary`). `sim/crew/run_shots.gd` compares them with what the torpedoes do.

## What else is at sea

No two patrols are meant to be alike. `SimWorld.create(area, {"strays": false})` leaves all of this out, for tests that need an empty, steady sea.

- **Those to let go.** `protected` in data/ships ("hospital","neutral","fishing") has a negative `worth`. Nothing prevents an attack; the score and the standing of the flotilla suffer for it. A hospital ship never reports us. A fishing boat may, some
  minutes later, and nobody aboard can know whether she will.
- **First looks.** Below `identity` 0.85 a contact's `description` ends "by the look of her" and can be wrong; so can `matches`. Two good looks from fairly close settle it, and `contact_identified` comes again with `corrected: true` if the crew was
  mistaken. By ear the crew can tell an engine and a size, not a flag. A submarine trap (`disguise`) passes for a coaster until she shows her guns.
- **Captains.** Each ship's officer has his own patience, nerve, eyes and way of taking fright. Some hunters stop their engines and wait in silence after seeming to give up. One who has heard nothing for five minutes has lost us, and every time that happens she gives the hunt less time; seeing us or a torpedo makes her as keen as ever.
- **Weather.** `environment` changes slowly during a patrol, with squalls and fog banks now and then. The barometer usually moves half an hour or more before the sky does.
- **Wireless.** Base sends to boats no deeper than about periscope depth; a deep boat gets it late. About three signals in ten are mistaken. Nothing marks which. Show `place` as a report with its time and error, never as a contact.
- **Mines.** Real rows on wires at one depth each, from 4 to 40 m. `mines_reported` is what the chart shows: some fields are not on it, some marks are misplaced, and some have nothing under them. Under a mine the boat only scrapes its wire.
- **Busy and quiet days.** The same area can be crowded or nearly empty.

## Requests

What the staff would like done if the crew cares to. A request is a signal somebody sent. It is never accepted, refused or failed, ignoring one costs nothing, and it can be done half, differently or not at all.
Show the text, the facts and the result as they stand, and no advice.

- **landing**: put the `party` aboard ashore by night. **fetch**: bring people off. Friends on the beach flash `letter` for five minutes in every fifteen, all night. Sometimes nobody is there, and sometimes the enemy is,
  with the wrong letter or, now and then, the right one. `folboat_launch` sends the folding canoe in at about 3 knots; it stays ten minutes and paddles back to where it was launched, or to the boat if it can see her (about 700 m on a
  dark night, 3,000 m with `signal_lamp`). It is in `sea.objects` as `kind` "folboat", and `pick_up` takes it back aboard. It waits an hour and a half for a boat that has gone. How it went is only known when it is back.
- **look**: an anchorage nobody has a photograph of. The ships there are real, with `anchored` in the scene, and can be attacked. What is made out goes into `facts`.
- **uboat**: one expected on passage. About three in four are really coming.
- **rescue**: airmen in a dinghy somewhere near `place`. It is a raft in `sea.objects`, taken aboard with `pick_up`. They burn a red flare (`sighting`, kind "flare", `red` true) when a boat is near.
- **ship**: one particular ship on passage, mostly escorted. She may not come.
- **shell**: a building ashore, given in `target`. Once `target.seen`, `gun_target` {`contact`: the request's `id`, `fire`} lays the gun on it. A coastal battery may answer.
- **beacon**: lie within 900 m of `place` on the surface with `signal_lamp` on during `window`. Every minute counts, and a late or short light is worth something. The lamp is shaded there and shows less far.
- **survey**: the beach through the periscope by daylight, from within 3,700 m for two minutes, and the folboat by night for soundings. Either half counts alone.
- **raid**: the folboat lands two men who need 75 minutes ashore. Their charges go off when they are on the way back, and then every ship near comes to look.
- **report**: a great warship may pass. `report_contact` tells base. What the crew does afterwards is its own affair.
- **harbour**: a great ship at anchor, or two loaded merchantmen where there are no great ships, mostly with a guard outside. Asdic finds a boat less well in shallow water, and least of all when she lies on the bottom. An alarmed warship gets under way after 20 minutes.
- **line**: three boats across the way of one great ship (a large merchantman where there are no great ones), about 34 km apart, ours in the middle. `friends` gives the other two. The first may see her, miss her, hit her or only think it did, and says so
  by `wireless` ("Signal from Umber. ..."), sometimes with a poor position or course, sometimes about the wrong ship. She may come through the middle or 7 to 11 km further out. If she never sailed, base says so some hours later (for **ship** and **report** too, mostly). `report_contact` tells the others as well: the last boat then does much better, and
  part of what it does is ours. A ship that others hit or sank is never counted as our sinking.
- **harbour**: a great ship may raise steam and leave of her own accord. Smoke over the anchorage comes half an hour before (a fact, if somebody is looking by day), and some time afterwards a `wireless` signal says where she was seen.
- **ship**: from level 3 another ship just like her may be on the coast, alone. The text says so.
- What is asked depends on the crew's level, 1 to 5, in `data/sea/requests.json`: look, landing, rescue and uboat from 1; fetch, ship and shell from 2; beacon and survey from 3; raid and report from 4; line and harbour from 5. Earlier kinds go on
  being asked. With `level` come guarded coasts, more escorts, shorter windows in the calendar, and more points; from level 4 one area can have two requests at once.
- Nobody is sent to land where there are fewer than four hours of darkness. A sentry ashore may see a boat on the surface close in, and then fires a flare and tells every ship.
- A patrol outside a campaign has a request of its own about half the time. `SimWorld.create(area, {"requests": []})` leaves them out.
- `scene_state()`: `shore_lights` [{`id`,`x_m`,`y_m`,`letter`,`since_s`}] lit now, `anchorage` null or {`x_m`,`y_m`}, ships have `anchored`, and the folboat in `objects` has `speed_kn`. `shore_targets` [{`id`,`kind` ("viaduct","store","wireless","factory","bridge"),`x_m`,`y_m`,`heading_deg` towards the sea,`health` 1..0}].

For testing, in port: `debug_level` {`level` 0..1, `any_date` optional} sets standing and every skill, rests the crew, and with `any_date` opens boats and refits before their time. `debug_request` {`kind`, `area` optional} has the staff
ask for that at once. Both mark the campaign `debugged`. `standing` also has `level` 1..`levels` and `next_at` (the standing the next level needs, null at the top). For a single patrol, `SimWorld.create(area, {"requests": [{"id": "Q1", "kind": kind, "level": 1..5}]})`.

In port `campaign.snapshot().requests` is [{`id`,`kind`,`area`,`dated`,`source`,`text`,`window` [from, to],`passed`,`aboard`,`people`,`result`,`level`,`passengers`,`after`}], newest first. `after` is null or the `id` of the earlier request this one came out of (that one may be off the list by now). Command `embark` {`request`} takes the people for a request with `passengers` aboard and `disembark`
puts them back ashore; the other kinds need no order. The debrief has `requests` [{`id`,`result`}]. Event `request_received` {`request`,`area`}.

**One thing leads to another.** How a request ended, or that nobody went, decides what may be asked next (`follows` in `data/sea/requests.json`): the agents landed want to come home from the same beach, a ship that was hit lies at anchor for repairs and is lame when she sails, men left ashore wait to
be fetched. Such a request begins with a sentence that says so, and has `after`. A campaign keeps one coast for each area, so the beach is the same one. A coast we have stirred up is guarded better for a month or two, and the text says that it is on the alert.

**What comes when.** `levels` in the same file has a line for each level on what is new in it, for the handbook. The work a new level opens is asked for in the first weeks. No kind is asked twice running in a theatre, nor straight after a patrol that did it, unless the crew asks for it: `volunteer` {`kind`} (or "" to take it back) tells the staff what
work the crew would like, and it comes within some days if there is any. `snapshot().volunteered` is that kind or "", and `snapshot().work` is [{`id`,`name`,`level`,`open` (this crew would be given it),`here` (it exists in this theatre at this date)}] for all kinds.

## Classes of submarine

`data/boats`: `t_class`, `s_class` (from 1942), `u_class`, `v_class` (from 1943). All have the same nine compartments. In the S class the bulkhead is between messes and wardroom, and the wardroom is
open to the control room: read `doors` and `openings`, never assume them.

`engines.drive` "electric" (U and V): the diesels only make current. `machinery.drive` is "electric" or "direct". An electric boat has no clutches (`engine_clutch` is refused and `clutch` is always false); one engine
can turn both shafts; and without her motors she does not move even on the surface. Her `main_motor` modes on the surface: "drive" turns the shaft, "charge" turns it with what is left while that side's engine charges the battery, "off" stops it.

A tube's `facing` is "bow" or "stern" (S class No. 7). Working out the angle picks the end by where the target lies: `solution.facing`. With "stern" the `director_angle_deg` is still measured from the bow, so it is near 180.
`fire_on_angle` refuses tubes at the other end. `solution.salvo_chance` counts only tubes at that end. U and V have no external tubes.

## Campaign

Nothing here is a mission: no required result, no order, no list of things to do.
The crew decides where to go, in which boat and when, from what it is told, and some of that is wrong.

`SimCampaign` runs on the host between patrols, as `SimWorld` does during one.

```
var campaign := SimCampaign.create({"seed": 7, "difficulty": "normal", "date": "1940-07-01", "theatre": "mediterranean", "boat": "t_class"})   # the last three are optional; "boat" is a class
campaign.command("sail", {"area": "north_of_crete"})        -> {"ok": bool, "reason": String}, as in SimWorld
var world := SimWorld.create(campaign.patrol.area, campaign.patrol_options())   # after "sail"
campaign.come_home(world)                                   # when world.outcome is not empty; returns the debrief
campaign.save_state() / SimCampaign.from_save(state)        # null when it cannot be read; save it beside the patrol's own save
signal event_raised(event)                                  # as in SimWorld; `t` is the day number
```

`campaign.snapshot()`:

| field | |
|---|---|
| `date`, `day` | "1941-03-02", and whole days since the campaign began |
| `state` | "in_port", "at_sea" or "over" (the war in Europe has ended, 8 May 1945) |
| `theatre`, `port` | where the boat lies: "norway" or "mediterranean"; `port` {`name`,`lon`,`lat`,`note`}. The Norway port changes with the year |
| `theatres` | [{`id`,`name`,`port`,`move_days`}] both open from the first day. `move_days` is 0 where we are |
| `areas` | [{`id` (scenario id),`name`,`theatre`,`lon`,`lat`,`passage_days`,`open`,`closed_reason`,`dark_h` (hours of darkness now),`known`}] `known` {`traffic`,`escorts`,`aircraft`,`water`}: a sentence each, what the staff believes this month. `open` is false only when no enemy traffic exists there at that date |
| `reports` | [{`id`,`area`,`dated`,`age_days`,`source`,`grade`,`kind` ("convoy","warship","submarine"),`text`,`window` [from, to] dates,`passed`,`checked`}] newest first. `grade` is the staff's opinion "A1" (reliable, confirmed) to "D4"; it is honest but can be mistaken: about seven reports in ten are right, nearly all of grade A and under half of grade D. `checked`: null, "borne_out", "not_seen" once we have been there. Never show more certainty than the text has |
| `boat` | {`id`,`class_id`,`name`,`hull`,`equipment`: [{`id`,`name`,`condition`}],`leaks`: compartment ids,`torpedoes`: {weapon id: count},`torpedo_room` {`inside`,`outside`} (places; `outside` takes only mk8_star_e),`gun_rounds`,`refits`: ids,`repair_days` (to put everything right),`ready_on` (date or null while in dock)} |
| `boats` | every boat of the flotilla: [{`id`,`class_id`,`name`,`state`: "ours","ready","not_yet","lost",`reason` (why not yet),`from` (date the class arrives),`standing_needed`,`summary`,`refits`,`hull`,`repair_days`}] |
| `refits` | for the boat we have: [{`id`,`name`,`fitted`,`available`,`reason`,`days`,`gains`,`costs`,`removable`,`from`}]. Each has a cost as well as a gain; show both alike |
| `crew` | {`listening`,`lookout`,`torpedoes`,`engines`,`handling`} 0..1 experience of the sailors, `patrols`, `tired` 0..1 |
| `depot` | {weapon id: torpedoes in store here}, `next_delivery` date |
| `standing` | {`value`, `text`}: how the flotilla thinks of the crew. It opens boats and refits and is never spent |
| `patrol` | null in port; at sea {`area`,`sailed`,`arrives`} |
| `log` | [{`number`,`area`,`area_name`,`sailed`,`home`,`boat`,`class_id`,`sunk`: [names],`damaged`,`tonnage`,`torpedoes_fired`,`hull`,`text`,`lost`}] newest last |

| command | args | |
|---|---|---|
| `sail` | `area` | leaves now, whatever state the boat is in. Passage takes `passage_days` |
| `wait` | `days` 1 to 60, `until_news` (optional: stop when a report for this theatre comes in) | time passes: repairs go on, torpedoes and reports arrive, the crew rests |
| `move` | `theatre` | takes the boat to the other theatre; `move_days` pass |
| `take_boat` | `boat` | hand ours over and take another that is "ready" |
| `refit`, `unfit` | `refit` | she goes into dock; `ready_on` is set, and `wait` gets us there. `sail` is refused until then |
| `load` | `torpedoes`: {weapon id: count} | everything she is to carry. Without this order she is filled with the best there is before each patrol; the choice lasts for one patrol. Mark IV torpedoes (`mk4`) are slower, so their angle differs: `solution.torpedo` names the one the angle is for |
| `name_boat` | `name` | |

`debrief` from `come_home`: the new `log` entry plus `date`, `standing_change`, `crew_change`, `damage` (as in `boat`), `reports_checked`: [{`id`,`checked`}], and `lost` with `text`. If the boat was lost the
crew is picked up, much of its experience is gone, `boat` is null and it takes another with `take_boat`: the campaign never ends by losing.

After `sail` the date is already the day of arrival. While `state` is "at_sea" every order is refused. Save the campaign after `sail` and again after `come_home`; `SimWorld.save_state()` holds the patrol itself.

New option for `SimWorld.create`: `campaign` (a Dictionary only `patrol_options()` fills), which carries hull, equipment, torpedoes, refits, crew and what sails that day into the patrol.
At sea: `systems.radar` is null without the refit, else {`on`,`works`}; command `radar` {`on`} (surface only); contacts it finds have "radar" in `sources` and a bearing good to about 7 degrees. Events `aircraft_echo` {`range_m`}
(radar has one, direction unknown) and `aircraft_driven_off` {`bearing_deg`}. `scene_state().boat.refits` lists the refits for drawing. `weapons.reload_types` lists the spare torpedoes, next to be loaded first.
Some escorts carry radar themselves (`radar_from` in data/ships) and find a surfaced boat in the dark.

New events: `day_passed`, `report_received` {`report`}, `boat_ready`, `boat_available` {`boat`}, `repairs_done`, `delivery`, `enemy_change` {`text`} (something new the staff has learned about the enemy), `war_over`.

## Traffic

A scenario's `traffic` lists other sailings: `first_h`, `every_h` and `ships` (as in `ships`; `chance` 0..1 makes one optional). They cross the
patrol area on their own timetable, coming in from beyond the horizon, so new ships may join `scene_state().ships` at any time.

Two escorts of one ship take a bow each; a third covers her rear.

## Patrol areas, dates and seasons

Every file in `data/scenarios` is a playable area, with `area` {`lon`,`lat`,`theatre`: "mediterranean","norway","home"} and `dates` [first, last], the span in which
its ships really served there. `SimWorld.create(id, {"date": "1942-12-05"})` sets the day. `years` lists periods {`from`,`to`,`known`,`brief`,`skill`,`sailings`,`patrols`,`aircraft`}; `SimTraffic.period(data, date)` finds the one for a date and `SimWorld.create` uses it by itself, so a single patrol on any date meets the enemy of that year. `climate` gives the sea and sky for a few months and the rest lie between:
`SimWorld.climate(scenario_id, month)` -> {`weather`: list of words it may be ("clear","fair","overcast","rain","snow","heavy snow"), `sea_state` [low, high], `visibility_m` [low, high],
`cloud` [low, high], `layer_depth_m` [low, high] or null, `water_depth_m`}. A patrol draws its own values from these ranges, and rain or snow then cuts the visibility to 0.6 of what was drawn.
The moon follows the real calendar.

`training: true` marks the exercise area: keep it off the map. Its ship has `practice`: she sees nothing, minds nothing and cannot be harmed. `torpedo_hit` still reports hits.

A seabed may have a `coast` {`distance_m`,`bearing_deg`,`snow_line_m`,`skerries`,`fjords`}; the last two run from 0 (a clean shore) to 1 (Norway). `SimTerrain.depth_m` is 0 on land, `land_m(x, y)` is the height above the sea, `has_coast()` says whether there is any,
and `CoastShape` (`sim/core/coast_shape.gd`) is the shape itself. Ships steer clear of it. The boat runs aground on it: event `aground`, repeated each minute while she is held with a speed ahead ordered, and an astern order gets her off.
New warning `shoal_ahead`: the chart shows water too shallow for our depth within about 1,700 m on this course.

## Patrol aircraft

A scenario's `aircraft` {`type`,`weapon`,`bombs`,`speed_kn`,`first_h`,`every_h`} sends them over by day in clear weather (Norway only so far). They attack a surfaced boat they have seen, or a periscope
left up in calm water, report her by wireless, circle for some minutes and go. They keep their bombs if she went under more than a minute before they arrive. Event `aircraft_sighted` {`bearing_deg`,`range_m`};
snapshot section `aircraft`: those in sight now, [{`id`,`type`,`bearing_deg`,`range_m`,`elevation_deg`}]; `scene_state().aircraft` for drawing. Under water nobody hears them. The clock drops to real time while one is in sight.

## Saving

`save_state()` carries `format`. `from_save` returns null for a save it cannot read; say so to the player. Saves of released versions are kept in `sim/tests/saves` and must go on opening; each release adds its own.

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

```
godot --headless --script res://sim/crew/run_campaign.gd -- seed=1 theatre=norway date=1942-03-01 boat=t_class patrols=8
```

plays a campaign with a crew that reads the reports, mends its boat and goes where it likes.

The situations in `sim/tests/situations` exist only for these tests and are not part of the game.

`SimDayCrew` stands in for two or three players for a whole day. Each does one job at a time, in one place, and walks between compartments. The report says how busy each was and how long urgent jobs waited.

```
godot --headless --script res://sim/crew/run_day.gd -- crew=2 seed=1 scenario=north_of_crete hours=24 mishaps=6
```

`run_requests.gd` has a crew try what the staff asks, `run_soak.gd` gives any order at any time for hours on end and looks for anything impossible, and `run_cost.gd` measures one step of the rules.

## The guns in a player's hands

Every boat has a deck gun and a light gun on the bridge: a Vickers gas-operated gun ("vickers_k"), or the Oerlikon once that refit is fitted. `gun` and `gun_target` still have the sailors
work the deck gun by themselves. When a player takes it (`gun_take`) they stop aiming and firing, and go on loading for him if they are up (`gun` {`man`: true}).
Alone he may load for himself with `gun_load`, one order to a stroke; any player may help. The deck gun takes 3 ("breech", "shell", "shut"), and is never ready sooner after a shot than the sailors would have it, so
the strokes may be done while `load` still rises. The light gun takes 2 ("off", "on") and stops firing meanwhile; it changes its own drum when it is empty, only slower. `strokes` counts those done, 0 again once loaded; `stage` is the next one or null.

`weapons.guns` {`deck`,`light`}, each {`weapon`,`name`,`gunner` (player or null),`crewed`,`works`,`loaded`,`load` 0..1,`firing`,`train_deg`,`elevation_deg`,`rounds` (all that is left),
`in_drum`,`range_m`,`elevation_limits_deg` [low, high],`train_limit_deg`}. For the light gun `range_m` is how far it does harm.

- One player at a gun and one gun to a player. Diving, a player leaving the game or a wrecked deck gun ends it. `gun_lay` need only be sent when it changes.
- The gun follows at its own rate. Elevation is from the horizon; the roll is taken out for him. A tenth of a degree is about 85 m of range.
- Shells fly and fall. One hits if it meets a hull or a building on its way down. The scatter is a little over a tenth of a degree, and more in a sea.
- Bullets need a lead: aim where she will be. Even near misses spoil a pilot's aim. A plane that is hurt goes home (`aircraft_driven_off`) or comes down (`aircraft_shot_down`);
  `scene_state().aircraft` has `smoking` and `falling`. On ships the light gun keeps a gun's crew down, and does harm only to small ones.
- With no player at the light gun, sailors man it against an aircraft in sight within 4 km (`crewed`), follow it at the gun's own rates, and fire bursts of 2 seconds once it is in reach, with the same `light_gun` event and `firing`. A player who takes the gun simply gets it. The clock stays at real time while a player's gun is firing.

## Looking after the torpedoes

- About one torpedo in six has a hidden fault: a sticky gyro (it strays), a bad depth gear, or a poor pistol. Taken together they hit and fail as the books say.
- `torpedo_service` {`tube`,`stage`} is one stroke: "draw" 3, "check" 3 (gyro, depth gear, pistol; `looked` 0 to 3 counts them), "home" 3. It moves only by strokes. A fault is found and cured on its own stroke
  (`torpedo_checked` at once with `found`; with `found` "" after the third if there was none), and the torpedo runs truer than a new one from then on.
- "draw" and "home" are as loud as loading a tube for 3 s after each stroke (noise cause `torpedo_service`). "check" is silent, and so is a torpedo left lying. It is allowed in silent running.
- A torpedo that has been checked is refused another check, so a player who goes on too long does not draw it out again.
- Until it is home the tube can't be made ready and nothing can be loaded. After 2 minutes untouched, and with nobody hunting us, sailors run it home.
- In quiet hours the sailors look over one torpedo every 6 hours. That cures a fault and says nothing.

## On the coast

- Two to four things stand on a coast and are on no chart: `kind` "battery", "signal_station", "lighthouse" or "watch_tower". They depend on the land alone, so in a campaign they are found where they were last time. About two coasts in three have a battery.
  The battery that a **shell** request may meet is there as well. `strays: false` leaves out all but that one.
- `scene_state().landmarks` [{`key`,`kind`,`x`,`y` (metres, as `x_m` and `y_m`),`heading_deg` towards the sea,`gun_flash_s` patrol time of a battery's last shot, as for ships, -99 before the first}], for drawing only. Nothing in the snapshot gives a landmark away before a bearing is taken.
- `observe` with no ship within 4 degrees of the crosswire and a landmark within 1.5 takes a bearing instead, 0.7 degrees out as a rule (1.1 in low power), and raises `shore_bearing`. It must be in sight: near enough for the light, above the horizon, and with no island in the way.
  A bearing from within 300 m of an earlier one replaces that one. At most 12 are kept.
- Two lines that cross give `place`. `error_m` is one standard deviation of the whole distance, so a thin angle gives a large one, and the place can still be further out than that. It is null while the lines do not cross.
- A battery that sees us on the surface sends up a flare (`sighting`, kind "flare") and opens fire two and a half minutes later: 7,000 m by day and about 3,100 m by night. The first shot never hits, and it can't fire at what fog or an island hides. It gives over when we dive or draw off, and needs 45 s again if we come up within its reach. Its flash can be seen, and a bearing taken on it, for 20 seconds.
- Nobody is sent to a beach within 5,000 m of a battery, unless the request itself speaks of guns. A battery fixed to within 300 m is worth one point at the debrief, and no request ever needs it.
