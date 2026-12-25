# Audio interface

Autoload `Audio` (`audio/audio.gd`), after `Net` and before `UI`. `audio/boat_sound.tscn` goes in the patrol scene and works by itself from `Net`.

**Everyone**
- `Audio.play("lever", position)` plays any id in `sound_table.gd` at a place in the boat. Without a position it comes from everywhere. Useful ids: `wheel`, `lever`, `switch`, `dial`, `chart`, `pencil`, `step`, `step_ladder`, `hatch`, `spanner`.
- Already made by `boat_sound`, so do not repeat them: telegraph bell, vents and blow levers, pump, compressor and silent running switches, periscope hoist, tubes, klaxon, torpedoes, explosions, asdic, leaks and creaks.

**Doors and compartments**
- Doors and hatches are nodes named `Door_<from>_<to>` anywhere under `Interior`, standing at the doorway, with a property `openness` from 0 (shut) to 1 (open). A pair side by side ends in `_port` and `_starboard`. Below, a joint with no door node is always open; a hatch with no node follows whether the boat is surfaced.
- The lengths of the compartments come from `Interior/Rooms.compartments`, the ends of the boat from `Ctl_tube_door_1` and `Ctl_hand_steering`. Without them the T-class is assumed.
- Opening and shutting sounds come from the change in `openness`. Do not play them.
- Every placed sound, `Audio.play` included, is muffled or carried through doorways by itself. `Audio.carry(position)` gives `{db, muffled, position}` for anything you play yourself.
- With no door nodes at all, sounds behave as in Stage 1.

**ui**
- `Audio.ui(name)`: `hover`, `click`, `back`, `confirm`, `page`, `hint`, `refused`, `warning`. Every `BaseButton` makes `hover` and `click` by itself; set metadata `sound` to `back`, `confirm`, `page` or `none` to change it. A refused command, a sim warning and a change of time multiplier are already covered.
- `Settings` sets the volume of the buses Master, Hydrophone, Engines, Voices, Effects, Music, Interface and Voice. Audio fades only its own buses beneath them. Night mode and output device are handled here.
- Music follows `Events.state_changed`.
- `Audio.film(place, coming_home, seconds)` and `Audio.film_over()` give the harbour films their music and harbour, in three equal shots, and hush the boat between the two calls.

**coop**
- Emit `Events.station_entered(&"hydrophone")` and `station_left`: that puts the headphones on and takes them off.
- Hand jobs: one `Audio.play(kind, position)` for each stroke, a friend's too. Kinds: `tube_drain`, `tube_door_open`, `tube_door_shut`, `tackle_heave`, `torpedo_slide`, `torpedo_home`, `spanner_turn`, `small_tool`, `breech_open`, `shell_ram`, `breech_shut`, `drum_off`, `drum_on`.
- `Audio.hold("extinguisher", key, position)` sounds for as long as it is called, at least every 0.3 s; `Audio.let_go(key)` ends it at once. `key` is whose hand it is.
- The sailors' own work at a tube sounds by itself, when `sailors` is true on that tube, or without that field when `progress` rises while `hands` is nought. The gyro runs in stage `check` for a player too. Event `torpedo_checked {tube, found}` clicks when something was found.
- Each entry of `hydrophone.sounds` may carry `key`, the same for a ship as long as she lives, and `trait`: `even`, `tick`, `whine` or `flutter`. Without a key a ship is followed by her bearing; without a trait she is even.
- For the outside view, call `set_outside(on, under_water)` on `Patrol/BoatSound`.

**Builds**
- Run `audio/fetch_licensed.sh` before importing or exporting. Those sounds may be inside the game but not in the public repository. See `CREDITS.md`.

**Checking**
- `godot --headless res://audio/tests/demo.tscn -- attack|listen|menu out.wav` records a scripted scene through the real mixer.

**The crew's voices**
- Every event with a `text` is spoken by the man whose job it is, if the bank has the words: `CrewVoice.who_says(event, surfaced)` gives `lieutenant`, `hydrophone`, `helm`, `torpedo`, `engines` or `lookout`. Use it to name the speaker in subtitles.
- He is heard from his place, or over the telephone when doors or distance shut him out. Alarms come first; old news is dropped.
- A changed or new line in `sim/` is silent until its words are recorded; the subtitle still shows. `test_the_crew_have_words_for_their_reports` lists the wordings there are. Tell the audio thread of new ones.
- Volume: the `Voices` bus. The bank is `licensed/crew_voices_2.res`, copied by `fetch_licensed.sh`. Without it the crew are silent.
- **Other wordings.** `crew_wordings.json` holds other ways to say each report. They are used once `CrewVoice.subtitles_follow` is true; subtitles must then show `CrewVoice.wording(event, surfaced)`, which is the same on every computer and keeps every fact. Nothing in it may advise.
- When the boat is hunted or silent, reports are given in a hushed voice where he has one.
- **Idle talk** (`crew_chatter.json`) carries no news or advice and gives way to reports. `Audio.overheard(who, text)` announces each line. `who` may also be `stoker` or `cook`.
