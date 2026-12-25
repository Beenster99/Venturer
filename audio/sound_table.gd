class_name SoundTable
extends RefCounted
## Every one-shot the game can play, and how loud each is. The files themselves are all levelled alike
## (see source/master.py), so the mix lives here and in the loop levels in boat_sound.gd.
## files: numbered takes, never the same one twice running. db: level. pitch: random spread.
## outside: its position is a direction from the listener, and doors do not matter to it.
## bus: where it goes. size: metres at which it plays at full level. limit: most copies at once.

const LIBRARY := "res://audio/library/"
## Sounds whose licence lets the game contain them but not a public repository. Git ignores this folder:
## run audio/fetch_licensed.sh before a build. Without it the game runs, with those sounds missing.
const LICENSED := "res://audio/licensed/"
const DEFAULTS := {"db": -8.0, "pitch": 0.05, "bus": &"HullEffects", "size": 2.5, "limit": 3}
const SOUNDS := {
	# Hull
	"creak_small": {"files": ["creak_small_1", "creak_small_2", "creak_small_3"], "db": -17.0, "pitch": 0.14, "size": 5.0},
	"creak_big": {"files": ["creak_big_1", "creak_big_2", "creak_big_3"], "db": -9.0, "pitch": 0.12, "size": 8.0, "limit": 2},
	"drip": {"files": ["drip_1", "drip_2", "drip_3"], "db": -27.0, "pitch": 0.12, "size": 1.5},
	"rattle": {"files": ["rattle_1", "rattle_2"], "db": -12.0, "pitch": 0.1, "size": 4.0},
	"glass": {"files": ["glass_1"], "db": -13.0, "pitch": 0.12},
	"leak_burst": {"files": ["leak_burst"], "db": -7.0, "size": 4.0},
	"spark": {"files": ["spark"], "db": -13.0, "pitch": 0.12},
	"surface_break": {"files": ["surface_break"], "db": -8.0, "size": 10.0, "limit": 1},
	# Controls
	"wheel": {"files": ["wheel_turn_1", "wheel_turn_2"], "db": -17.0, "pitch": 0.1},
	"lever": {"files": ["lever_heavy"], "db": -12.0},
	"switch": {"files": ["switch_1", "switch_2"], "db": -15.0},
	"dial": {"files": ["dial_ratchet"], "db": -20.0},
	"telegraph": {"files": ["telegraph"], "db": -10.0, "pitch": 0.01, "limit": 2},
	"bell": {"files": ["bell_small"], "db": -13.0, "pitch": 0.01},
	"periscope_stop": {"files": ["lever_heavy"], "db": -13.0, "scale": 0.62},
	"headphones": {"files": ["headphones_on"], "db": -12.0},
	"hatch": {"files": ["hatch_close"], "db": -9.0, "size": 4.0},
	"door_open": {"files": ["door_open_1", "door_open_2"], "db": -9.0, "size": 3.0},
	"door_shut": {"files": ["door_shut_1", "door_shut_2"], "db": -7.0, "size": 4.0},
	"chart": {"files": ["paper_chart"], "db": -19.0},
	"pencil": {"files": ["pencil_mark"], "db": -25.0},
	"spanner": {"files": ["spanner_1", "spanner_2"], "db": -15.0, "pitch": 0.1, "size": 3.0},
	"klaxon": {"files": ["klaxon"], "db": -8.0, "pitch": 0.0, "size": 8.0, "limit": 1},
	"alarm": {"files": ["alarm_bell"], "db": -11.0, "pitch": 0.0, "size": 6.0, "limit": 1},
	"step": {"files": ["step_plate_1", "step_plate_2", "step_plate_3"], "db": -23.0, "pitch": 0.09, "limit": 8},
	"step_ladder": {"files": ["step_ladder"], "db": -20.0, "pitch": 0.09, "limit": 4},
	# A damaged boat
	"step_water": {"files": ["step_water_1", "step_water_2", "step_water_3"], "db": -19.0, "pitch": 0.1, "limit": 8},
	"cough": {"files": ["cough_1", "cough_2", "cough_3", "cough_4"], "db": -14.0, "pitch": 0.06, "limit": 3},
	"extinguisher": {"files": ["extinguisher"], "db": -10.0, "pitch": 0.04, "size": 3.0, "limit": 3},
	"lamp_switch": {"files": ["switch_1"], "db": -22.0, "scale": 1.35, "size": 1.5},
	# Weapons
	"torpedo_fire": {"files": ["torpedo_fire_1", "torpedo_fire_2"], "db": -4.0, "size": 14.0},
	"tube_load": {"files": ["tube_load"], "db": -10.0, "size": 9.0},
	"part_seats": {"files": ["part_seats"], "db": -17.0, "size": 2.5},
	"tube_door": {"files": ["tube_door"], "db": -10.0, "size": 8.0},
	# One stroke of a job done by hand. See source/strokes.py.
	"tube_drain": {"files": ["tube_drain"], "db": -11.0, "size": 4.0},
	"tube_door_open": {"files": ["tube_door_open"], "db": -8.0, "pitch": 0.03, "size": 5.0},
	"tube_door_shut": {"files": ["tube_door_shut"], "db": -7.0, "pitch": 0.03, "size": 6.0},
	"tackle_heave": {"files": ["tackle_heave_1", "tackle_heave_2", "tackle_heave_3", "tackle_heave_4"], "db": -8.0, "size": 5.0},
	"torpedo_slide": {"files": ["torpedo_slide_1", "torpedo_slide_2", "torpedo_slide_3", "torpedo_slide_4"], "db": -8.0, "size": 6.0},
	"torpedo_home": {"files": ["torpedo_home"], "db": -4.0, "pitch": 0.03, "size": 9.0},
	"spanner_turn": {"files": ["spanner_turn_1", "spanner_turn_2", "spanner_turn_3", "spanner_turn_4"], "db": -11.0, "pitch": 0.07},
	"small_tool": {"files": ["small_tool_1", "small_tool_2", "small_tool_3", "small_tool_4"], "db": -12.0, "pitch": 0.08, "size": 2.5},
	"breech_open": {"files": ["breech_open"], "db": -2.0, "pitch": 0.03, "size": 12.0},
	"shell_ram": {"files": ["shell_ram"], "db": -2.0, "pitch": 0.04, "size": 12.0},
	"breech_shut": {"files": ["breech_shut"], "db": -1.0, "pitch": 0.03, "size": 12.0},
	"drum_off": {"files": ["drum_off"], "db": -6.0, "pitch": 0.04, "size": 5.0},
	"drum_on": {"files": ["drum_on"], "db": -5.0, "pitch": 0.04, "size": 5.0},
	"extinguisher_end": {"files": ["extinguisher_end"], "db": -13.0, "pitch": 0.04, "size": 3.0},
	"deck_gun": {"outside": true, "files": ["deck_gun_1", "deck_gun_2", "deck_gun_3"], "db": 0.0, "bus": &"Sea", "pitch": 0.03, "size": 14.0},
	"gun_fire": {"outside": true, "files": ["gun_fire_1"], "db": -6.0, "bus": &"Sea", "pitch": 0.04, "size": 14.0},  # The roar that rolls after it.
	"deck_gun_below": {"outside": true, "files": ["deck_gun_below_1", "deck_gun_below_2"], "db": -7.0, "pitch": 0.04, "size": 14.0},
	"breech": {"outside": true, "files": ["breech"], "db": -8.0, "pitch": 0.04, "size": 5.0},
	"oerlikon_last": {"outside": true, "files": ["oerlikon_last"], "db": -5.0, "bus": &"Sea", "size": 14.0},
	"vickers_last": {"outside": true, "files": ["vickers_last"], "db": -9.0, "bus": &"Sea", "size": 14.0},
	"gun_far": {"outside": true, "files": ["gun_far_1"], "db": -12.0, "bus": &"Sea", "size": 12.0},
	"rifle_far": {"outside": true, "files": ["rifle_far_1", "rifle_far_2", "rifle_far_3"], "db": -17.0, "bus": &"Sea", "size": 12.0, "limit": 2},
	"paddle": {"files": ["paddle_1", "paddle_2", "paddle_3"], "db": -19.0, "bus": &"Sea", "pitch": 0.08, "size": 3.0},
	"shell_ashore": {"outside": true, "files": ["shell_ashore_1", "shell_ashore_2"], "db": -15.0, "bus": &"Sea", "pitch": 0.08, "size": 12.0},
	"explosion_ashore": {"outside": true, "files": ["explosion_ashore"], "db": -7.0, "bus": &"Sea", "size": 14.0},
	"morse_key": {"files": ["morse_key"], "db": -22.0, "size": 2.5, "limit": 1},
	"shell_splash": {"outside": true, "files": ["shell_splash"], "db": -10.0, "bus": &"Sea", "size": 10.0},
	"torpedo_hit": {"outside": true, "files": ["torpedo_hit_1"], "db": -4.0, "pitch": 0.04, "size": 14.0},
	"breaking_up": {"outside": true, "files": ["breaking_up_1"], "db": -12.0, "pitch": 0.08, "size": 14.0, "limit": 1},
	# The enemy above
	"asdic": {"outside": true, "files": ["asdic_hull_1", "asdic_hull_2"], "db": -6.0, "pitch": 0.0, "size": 12.0},
	"charge_splash": {"outside": true, "files": ["charge_splash_1", "charge_splash_2"], "db": -14.0, "pitch": 0.08, "size": 12.0, "limit": 5},
	"charge_near": {"outside": true, "files": ["charge_near_1", "charge_near_2", "charge_near_3"], "db": 0.0, "pitch": 0.07, "size": 16.0, "limit": 4},
	"charge_mid": {"outside": true, "files": ["charge_mid_1", "charge_mid_2"], "db": -4.0, "pitch": 0.08, "size": 16.0, "limit": 4},
	"charge_far": {"outside": true, "files": ["charge_far_1", "charge_far_2"], "db": -9.0, "pitch": 0.1, "size": 16.0, "limit": 4},
	"thunder": {"files": ["thunder_1", "thunder_2"], "db": -12.0, "pitch": 0.1, "bus": &"Sea", "size": 14.0, "limit": 2},
	# Heard on the headphones
	"phones_asdic": {"files": ["hydro_asdic"], "db": -9.0, "pitch": 0.0, "bus": &"Headphones", "limit": 4},
	"phones_explosion": {"files": ["charge_mid_1", "charge_mid_2", "charge_far_1"], "db": -7.0, "pitch": 0.1, "bus": &"Headphones"},
	# Interface
	"ui_hover": {"files": ["ui_hover"], "db": -24.0, "pitch": 0.03, "bus": &"Interface"},
	"ui_click": {"files": ["ui_click"], "db": -13.0, "pitch": 0.02, "bus": &"Interface"},
	"ui_back": {"files": ["ui_back"], "db": -14.0, "pitch": 0.02, "bus": &"Interface"},
	"ui_confirm": {"files": ["ui_confirm"], "db": -12.0, "pitch": 0.0, "bus": &"Interface"},
	"ui_page": {"files": ["page_turn"], "db": -13.0, "pitch": 0.07, "bus": &"Interface"},
	"ui_hint": {"files": ["ui_hint"], "db": -20.0, "pitch": 0.0, "bus": &"Interface", "limit": 1},
	"ui_refused": {"files": ["ui_refused"], "db": -15.0, "pitch": 0.0, "bus": &"Interface", "limit": 1},
	"ui_warning": {"files": ["ui_warning"], "db": -15.0, "pitch": 0.0, "bus": &"Interface", "limit": 1},
}
## Sounds that last as long as a hand is on something: see Audio.hold. loop: file. end: the one-shot that finishes it.
const HELD := {
	"extinguisher": {"loop": "extinguisher_loop", "end": "extinguisher_end", "db": -11.0, "size": 3.0},
}
static var _last := {}


static func entry(id: String) -> Dictionary:
	assert(SOUNDS.has(id), "No sound called " + id)
	var out := DEFAULTS.duplicate()
	out.merge(SOUNDS.get(id, SOUNDS["switch"]), true)
	return out


static func path(file: String) -> String:
	for folder: String in [LIBRARY, LICENSED]:
		if ResourceLoader.exists(folder + file + ".ogg"):
			return folder + file + ".ogg"
	return ""


static func stream(file: String, loop := false) -> AudioStream:
	var where := path(file)
	if where == "":
		return null
	var s := load(where) as AudioStreamOggVorbis
	if loop and s:
		s.loop = true
	return s


## A take other than the one played last.
static func pick(id: String) -> AudioStream:
	var files: Array = entry(id).files
	var i := randi() % files.size()
	if files.size() > 1 and i == _last.get(id, -1):
		i = (i + 1) % files.size()
	_last[id] = i
	return stream(files[i])


static func pitch(id: String) -> float:
	var e := entry(id)
	return e.get("scale", 1.0) * randf_range(1.0 - e.pitch, 1.0 + e.pitch)
