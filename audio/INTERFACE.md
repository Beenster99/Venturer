# Audio interface

Autoload `Audio` (`audio/audio.gd`), after `Net` and before `UI`. `audio/boat_sound.tscn` goes in the patrol scene and works by itself from `Net`.

**Everyone**
- `Audio.play("lever", position)` plays any id in `sound_table.gd` at a place in the boat. Without a position it comes from everywhere. Useful ids: `wheel`, `lever`, `switch`, `dial`, `chart`, `pencil`, `step`, `step_ladder`, `hatch`, `spanner`.
- Already made by `boat_sound`, so do not repeat them: telegraph bell, vents and blow levers, pump, compressor and silent running switches, periscope hoist, tubes, klaxon, torpedoes, explosions, asdic, leaks and creaks.

**ui**
- `Audio.ui(name)`: `hover`, `click`, `back`, `confirm`, `page`, `hint`, `refused`, `warning`. Every `BaseButton` makes `hover` and `click` by itself; set metadata `sound` to `back`, `confirm`, `page` or `none` to change it. A refused command, a sim warning and a change of time multiplier are already covered.
- `Settings` sets the volume of the buses Master, Hydrophone, Engines, Voices, Effects, Music, Interface and Voice. Audio fades only its own buses beneath them. Night mode and output device are handled here.
- Music follows `Events.state_changed`.

**coop**
- Emit `Events.station_entered(&"hydrophone")` and `station_left`: that puts the headphones on and takes them off.
- For the outside view, call `set_outside(on, under_water)` on `Patrol/BoatSound`.

**Builds**
- Run `audio/fetch_licensed.sh` before importing or exporting. Those sounds may be inside the game but not in the public repository. See `CREDITS.md`.

**Checking**
- `godot --headless res://audio/tests/demo.tscn -- attack|listen|menu out.wav` records a scripted scene through the real mixer.
