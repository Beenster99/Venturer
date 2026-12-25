class_name ControlTable
extends RefCounted
## What every usable control does: which order it gives, and which reading shows where it stands.
## The boat's scene says where a control is and how it moves; this says what it means.
##
## kind: "dial" turns through values, "detent" clicks between positions, "toggle" is on or off, "press" does one thing,
## "surface" is somewhere to look or work, "work" is a job done for as long as it is held, and "show" only moves by itself.
## "with" holds the parts of the order that never change, such as which side.

const TELEGRAPH_NAMES := {
	"full_astern": "Full astern", "slow_astern": "Slow astern", "stop": "Stop", "silent": "Silent", "slow": "Slow ahead",
	"half": "Half ahead", "full": "Full ahead"}
const TRIM := ["off", "in", "out", "forward", "aft", "auto"]
const TRIM_NAMES := {"off": "Stopped", "in": "Flooding in", "out": "Pumping out", "forward": "Pumping forward",
	"aft": "Pumping aft", "auto": "Left to the sailors"}
const POWER := ["motor", "diesel", "diesel_charge"]
const POWER_NAMES := {"motor": "Electric motors", "diesel": "Main engines", "diesel_charge": "Main engines, charging"}

const PUMP_ROOMS := {"torpedo_stowage": "torpedo stowage", "accommodation": "messes"}

const ALL := {
	# Helm and depth
	"helm_wheel": {"station": "helm", "name": "Wheel", "verb": "Steer", "kind": "dial", "lo": -30.0, "hi": 30.0, "step": 1.0,
		"read": "boat.rudder_deg", "live": true, "order": ["rudder", "angle_deg"], "unit": "rudder"},
	"course_order": {"station": "helm", "name": "Course to steer", "verb": "Set course", "kind": "dial", "lo": 0.0, "hi": 360.0,
		"step": 1.0, "wrap": true, "read": "boat.ordered_heading_deg", "else": "boat.heading_deg", "order": ["helm", "heading_deg"],
		"unit": "bearing"},
	"depth_order": {"station": "helm", "name": "Depth to keep", "verb": "Set depth", "kind": "dial", "lo": 0.0, "hi": 121.92,
		"step": 1.524, "read": "boat.ordered_depth_m", "else": "boat.depth_m", "order": ["depth", "depth_m"], "unit": "depth"},
	"telegraph_port": {"station": "helm", "name": "Engine telegraph", "verb": "Ring", "kind": "detent",
		"options": SimCommands.TELEGRAPH, "names": TELEGRAPH_NAMES, "read": "boat.telegraph", "order": ["telegraph", "order"]},
	"telegraph_starboard": {"like": "telegraph_port"},
	"fore_planes": {"station": "helm", "name": "Fore planes", "verb": "Work planes", "kind": "dial", "lo": -25.0, "hi": 25.0,
		"step": 1.0, "read": "boat.fore_planes_deg", "live": true, "order": ["planes", "fore_deg"], "unit": "planes"},
	"after_planes": {"station": "helm", "name": "After planes", "verb": "Work planes", "kind": "dial", "lo": -25.0, "hi": 25.0,
		"step": 1.0, "read": "boat.after_planes_deg", "live": true, "order": ["planes", "after_deg"], "unit": "planes"},
	"klaxon_bridge": {"station": "", "name": "Klaxon", "verb": "Dive the boat", "kind": "press", "order": ["klaxon"]},
	"signal_lamp": {"station": "", "name": "Signal lamp", "verb": "Switch", "kind": "toggle", "read": "periscope.lamp",
		"order": ["signal_lamp", "on"], "off": "Dark", "on": "Lit, and seen from far off"},
	"heaving_line": {"station": "", "name": "Heaving line", "verb": "Throw it", "kind": "press", "order": ["pick_up"]},
	"folboat": {"station": "", "name": "Folding canoe", "verb": "Send it ashore", "kind": "press", "order": ["folboat_launch"]},
	"gun_pipe": {"station": "", "name": "Deck gun, by voice pipe", "verb": "Order", "kind": "detent", "options": ["below", "manned", "firing"],
		"order": ["gun", "man"]},
	"deck_gun": {"station": "", "name": "Deck gun", "verb": "Work it yourself", "kind": "gun", "gun": "deck"},
	"light_gun": {"station": "", "name": "Light gun", "verb": "Work it yourself", "kind": "gun", "gun": "light"},
	"deck_gun_load": {"station": "", "name": "Deck gun", "verb": "Hold to load", "kind": "work", "gun": "deck"},
	"light_gun_load": {"station": "", "name": "Light gun", "verb": "Hold to change the drum", "kind": "work", "gun": "light"},
	"klaxon": {"station": "helm", "name": "Klaxon", "verb": "Crash dive", "kind": "press", "order": ["crash_dive"]},

	# Ballast and engineering
	"main_vents": {"station": "engineering", "name": "Main vents", "verb": "Work", "kind": "toggle",
		"read": "systems.main_vents_open", "order": ["main_vents", "open"], "off": "Shut", "on": "Open"},
	"blow_main": {"station": "engineering", "name": "Main ballast blow", "verb": "Work", "kind": "toggle",
		"read": "systems.blowing", "order": ["blow_main", "on"], "off": "Shut", "on": "Blowing"},
	"q_tank": {"station": "engineering", "name": "Q tank", "verb": "Work", "kind": "toggle", "read": "systems.q_tank",
		"order": ["q_tank", "flood"], "off": "Blown", "on": "Flooded"},
	"trim_pump": {"station": "engineering", "name": "Trim pump", "verb": "Set", "kind": "detent", "options": TRIM,
		"names": TRIM_NAMES, "read": "systems.trim_pump", "order": ["trim_pump", "mode"]},
	"propulsion": {"station": "engineering", "name": "Main propulsion", "verb": "Change to", "kind": "detent", "options": POWER,
		"names": POWER_NAMES, "read": "boat.propulsion", "order": ["propulsion", "mode"]},
	"compressor": {"station": "engineering", "name": "Air compressor", "verb": "Switch", "kind": "toggle",
		"read": "systems.compressor", "order": ["compressor", "on"], "off": "Stopped", "on": "Running, and loud"},
	"silent_running": {"station": "engineering", "name": "Silent routine", "verb": "Order", "kind": "toggle",
		"read": "systems.silent_running", "order": ["silent_running", "on"], "off": "Normal routine", "on": "Silent routine"},
	"lighting": {"station": "engineering", "name": "Lighting", "verb": "Switch", "kind": "detent", "options": ["white", "red"],
		"names": {"white": "White", "red": "Red, for night eyes", "emergency": "Emergency"}, "read": "systems.lighting",
		"order": ["lighting", "mode"]},
	"damage_board": {"station": "engineering", "name": "Damage board", "verb": "Study", "kind": "surface", "panel": "damage"},

	# Hydrophone and chart
	"hydrophone_train": {"station": "sensors", "name": "Hydrophone", "verb": "Train", "kind": "dial", "lo": 0.0, "hi": 360.0,
		"step": 1.0, "wrap": true, "read": "hydrophone.bearing_deg", "live": true, "order": ["hydrophone_train", "bearing_deg"],
		"unit": "bearing"},
	"hydrophone_sweep": {"station": "sensors", "name": "All-round sweep", "verb": "Switch", "kind": "toggle",
		"read": "hydrophone.auto_sweep", "order": ["hydrophone_sweep", "on"], "off": "By hand", "on": "Sweeping"},
	"chart_table": {"station": "sensors", "name": "Chart", "verb": "Study", "kind": "surface", "panel": "chart"},

	# Periscope and attack
	"periscope": {"station": "attack", "name": "Search periscope", "verb": "Raise or lower", "kind": "toggle",
		"read": "periscope.raised", "is": "search", "order": ["periscope", "raise"], "send": ["none", "search"], "off": "Down", "on": "Up"},
	"periscope_attack": {"station": "attack", "name": "Attack periscope", "verb": "Raise or lower", "kind": "toggle",
		"read": "periscope.raised", "is": "attack", "order": ["periscope", "raise"], "send": ["none", "attack"], "off": "Down", "on": "Up"},
	"periscope_train": {"station": "attack", "name": "Periscope", "verb": "Look through", "kind": "surface", "view": "periscope"},
	"periscope_mark": {"station": "attack", "name": "Bearing mark", "verb": "Mark target", "kind": "press", "order": ["observe"]},
	"periscope_train_attack": {"like": "periscope_train"},
	"periscope_mark_attack": {"like": "periscope_mark"},
	"solution_range": {"station": "attack", "name": "Target range", "verb": "Set", "kind": "dial", "lo": 100.0, "hi": 12000.0,
		"step": 91.44, "read": "solution.inputs.range_m", "order": ["solution_set", "range_m"], "unit": "range"},
	"solution_course": {"station": "attack", "name": "Target course", "verb": "Set", "kind": "dial", "lo": 0.0, "hi": 360.0,
		"step": 5.0, "wrap": true, "read": "solution.inputs.course_deg", "order": ["solution_set", "course_deg"], "unit": "bearing"},
	"solution_speed": {"station": "attack", "name": "Target speed", "verb": "Set", "kind": "dial", "lo": 0.0, "hi": 40.0,
		"step": 0.5, "read": "solution.inputs.speed_kn", "order": ["solution_set", "speed_kn"], "unit": "speed"},
	"solution_plot": {"station": "attack", "name": "Plot repeater", "verb": "Copy the plot", "kind": "press",
		"order": ["solution_from_plot"]},
	"solve": {"station": "attack", "name": "Fruit machine", "verb": "Work out angle", "kind": "press", "order": ["solve"],
		"panel": "torpedo"},
	"torpedo_depth": {"station": "attack", "name": "Torpedo depth", "verb": "Set", "kind": "dial", "lo": 1.2192, "hi": 12.8016,
		"step": 0.6096, "read": "weapons.tubes.0.run_depth_m", "order": ["torpedo_depth", "depth_m"], "unit": "depth"},
	"salvo_size": {"station": "attack", "name": "Salvo", "verb": "Set", "kind": "detent", "options": [1, 2, 3, 4, 5, 6, 8, 10],
		"desk": "salvo", "default": 4},
	"fire": {"station": "attack", "name": "Firing order", "verb": "Fire on the angle", "kind": "press", "order": ["fire_on_angle"]},
	"fire_now": {"station": "attack", "name": "Firing lever", "verb": "Fire now", "kind": "press", "order": ["fire"]},
	"tubes_external": {"station": "attack", "name": "External tubes", "verb": "Make ready", "kind": "toggle", "tubes": "external",
		"off": "Shut", "on": "Ready"},

	# Engine and motor rooms
	"battery_group": {"station": "engineering", "name": "Battery grouping", "verb": "Change over", "kind": "detent", "options": ["down", "up"],
		"names": {"down": "Grouped down, to save the battery", "up": "Grouped up, for full speed"}, "read": "systems.battery_grouping", "order": ["battery_group", "to"]},
	"battery_vent": {"station": "engineering", "name": "Battery fans", "verb": "Switch", "kind": "toggle", "read": "systems.battery_fans",
		"order": ["battery_fans", "on"], "off": "Stopped", "on": "Running, and can be heard under water"},
	"induction": {"station": "engineering", "name": "Air induction valve", "verb": "Turn", "kind": "toggle", "read": "machinery.valves.induction",
		"order": ["engine_valve", "open"], "with": {"valve": "induction"}, "off": "Shut", "on": "Open"},
	"main_breaker": {"station": "engineering", "name": "Main breaker", "verb": "Switch", "kind": "toggle", "power": "motor_room",
		"order": ["breaker", "on"], "with": {"compartment": "motor_room"}, "off": "Off", "on": "On"},

	# After ends
	"hand_steering": {"like": "helm_wheel"},
	"steering_change": {"station": "helm", "name": "Steering gear", "verb": "Change to", "kind": "toggle", "read": "systems.hand_steering",
		"order": ["hand_gear", "on"], "with": {"gear": "steering"}, "off": "Power", "on": "By hand"},
	"after_planes_hand": {"station": "helm", "name": "After planes, hand wheel", "verb": "Work planes", "kind": "dial", "lo": -25.0, "hi": 25.0,
		"step": 1.0, "read": "boat.after_planes_deg", "live": true, "order": ["planes", "after_deg"], "unit": "planes",
		"gear": "after_planes", "by_hand": "systems.hand_planes"},

	"reload_tackle": {"station": "attack", "name": "Loading tackle", "verb": "Hold to haul", "kind": "work", "load": 0},
	"handbook": {"station": "", "name": "Handbook", "verb": "Open", "kind": "surface", "handbook": true},
}


static func find(id: String) -> Dictionary:
	if ALL.has(id):
		var entry: Dictionary = ALL[id]
		return ALL[entry.like] if entry.has("like") else entry
	if id.begins_with("tube_") and id.trim_prefix("tube_").is_valid_int():
		var n := int(id.trim_prefix("tube_"))
		return {"station": "attack", "name": "No. %d tube" % n, "verb": "Work", "kind": "toggle", "tube": n, "off": "", "on": "Ready"}
	if id.begins_with("pump_"):
		var room := id.trim_prefix("pump_")
		return {"station": "engineering", "name": "Bilge pump, " + PUMP_ROOMS.get(room, room.replace("_", " ")), "verb": "Switch", "kind": "toggle",
			"pump": SimCommands.OLD_NAMES.get(room, room), "off": "Stopped", "on": "Pumping"}
	for side: String in SimCommands.SHAFTS:
		if id.ends_with("_" + side):
			var found := _machine(id.trim_suffix("_" + side), side)
			if not found.is_empty():
				return found
	return _fitting(id)


## The engines, clutches and motors, one of each on either side.
static func _machine(what: String, side: String) -> Dictionary:
	var at := "machinery." + side
	var called := side.capitalize()
	match what:
		"diesel":
			return {"station": "engineering", "name": called + " diesel", "verb": "Start or stop", "kind": "toggle", "read": at + ".on",
				"order": ["diesel", "on"], "with": {"side": side}, "off": "Stopped", "on": "Running", "engine": side}
		"engine_clutch":
			return {"station": "engineering", "name": called + " engine clutch", "verb": "Work", "kind": "toggle", "read": at + ".clutch",
				"order": ["engine_clutch", "in"], "with": {"side": side}, "off": "Out", "on": "In"}
		"motor":
			return {"station": "engineering", "name": called + " motor", "verb": "Set", "kind": "detent", "options": ["charge", "off", "drive"],
				"names": {"charge": "Charging the battery", "off": "Off", "drive": "Driving the shaft"}, "read": at + ".motor",
				"order": ["main_motor", "mode"], "with": {"side": side}}
		"diesel_throttle":
			return {"station": "", "name": called + " fuel wheel", "kind": "show", "read": at + ".engine_rpm", "full": 460.0}
		"exhaust":
			return {"station": "engineering", "name": called + " exhaust valve", "verb": "Turn", "kind": "toggle", "read": "machinery.valves.exhaust_" + side,
				"order": ["engine_valve", "open"], "with": {"valve": "exhaust_" + side}, "off": "Shut", "on": "Open"}
		"generator_switch":
			return {"station": "", "name": called + " generator switch", "kind": "show", "read": at + ".on", "full": 1.0}
	return {}


## What is found in every compartment, and the doors between them.
static func _fitting(id: String) -> Dictionary:
	if id.begins_with("door_"):
		var hatch := "tower" in id
		return {"station": "", "name": "Hatch" if hatch else "Watertight door", "verb": "Open or shut", "kind": "toggle",
			"read": "damage.doors." + id.trim_prefix("door_"), "is": false, "send": [true, false], "order": ["door", "shut"],
			"with": {"door": id.trim_prefix("door_")}, "off": "Shut", "on": "Open", "ease": 3.2}
	if id.begins_with("tube_door_") or id.begins_with("tube_drain_"):
		var n := int(id.get_slice("_", 2))
		var door := id.begins_with("tube_door_")
		return {"station": "attack", "name": "No. %d tube %s" % [n, "rear door" if door else "drain"], "verb": "Hold to load",
			"kind": "work", "load": n, "stages": ["rig", "haul"] if door else ["drain"], "ease": 3.0}
	if id == "ladder_bridge":
		return {"station": "", "name": "Ladder below", "verb": "Climb down", "kind": "ladder"}
	if id.begins_with("ladder_"):
		return {"station": "", "name": "Ladder", "verb": "Take hold", "kind": "ladder"}
	if id in ["bridge_bearing", "bridge_sight"]:
		return {"station": "", "name": "Bearing sight" if id == "bridge_bearing" else "Torpedo night sight",
			"verb": "Look through", "kind": "glass", "fov": 14.0, "order": ["bridge_sight", "bearing_deg"]}
	if id.begins_with("leak_"):
		return {"station": "", "name": "Flange", "verb": "Hold to tighten", "kind": "work", "leak": id.trim_prefix("leak_").rstrip("0123456789").trim_suffix("_")}
	if id.begins_with("extinguisher_"):
		return {"station": "", "name": "Fire extinguisher", "verb": "Hold to use", "kind": "work", "fire": id.trim_prefix("extinguisher_")}
	if id.begins_with("telephone_"):
		return {"station": "", "name": "Telephone", "verb": "Ask for reports", "kind": "surface", "panel": "damage"}
	return {}


static func room(state: Dictionary, id: String) -> Dictionary:
	for c: Dictionary in state.get("damage", {}).get("compartments", []):
		if c.id == id:
			return c
	return {}


## The tube a loading job is about. The tackle serves whichever is being loaded, or else the first empty one.
static func tube_to_load(entry: Dictionary, state: Dictionary) -> Dictionary:
	if entry.load > 0:
		return tube(state, entry.load)
	var empty := {}
	for t: Dictionary in state.get("weapons", {}).get("tubes", []):
		if t.kind != "internal":
			continue
		if t.state == "loading":
			return t
		if empty.is_empty() and t.state in ["empty", "fired"]:
			empty = t
	return empty


## Called when a job is taken in hand and once a second while it is held.
static func work(entry: Dictionary, state: Dictionary, begun: bool) -> void:
	var target := ""
	if entry.has("gun"):
		if state.get("weapons", {}).get("guns", {}).get(entry.gun, {}).get("load", 0.0) < 1.0:
			Net.send_command("gun_load", {"gun": entry.gun})
		return
	if entry.has("load"):
		var t := tube_to_load(entry, state)
		if t.get("state", "") in ["empty", "fired"] and begun:
			Net.send_command("tube_load", {"tube": t.id})
		elif t.get("state", "") == "loading":
			target = "tube_%d" % t.id
		elif can_check(entry, t) and not begun:      # a touch does nothing: he has to mean it
			Net.send_command("torpedo_service", {"tube": t.id})
	elif entry.has("leak") and room(state, entry.leak).get("leak_tps", 0.0) > 0.0:
		target = entry.leak
	elif entry.has("fire") and room(state, entry.fire).get("fire", 0.0) > 0.0:
		target = entry.fire
	if target != "":
		Net.send_command("lend_hand", {"target": target})


## Whether a man at this rear door can draw the torpedo back to look it over, or is at it.
static func can_check(entry: Dictionary, t: Dictionary) -> bool:
	return entry.load > 0 and "haul" in entry.get("stages", []) and t.get("kind") == "internal" and t.has("checked") \
		and (t.state == "service" or t.state == "loaded" and not t.checked)


static func verb(entry: Dictionary, state: Dictionary) -> String:
	if entry.has("tube") or entry.has("load"):
		return loading_help(entry, state).get("verb", entry.verb)
	return entry.verb


## The longer line under a control's name where its state decides what helps: the next step, or what is in the way. Often empty.
static func next_step(entry: Dictionary, state: Dictionary) -> String:
	return loading_help(entry, state).get("next", "") if entry.has("tube") or entry.has("load") else ""


## What to do at a tube, its lever or the tackle: {verb, next}. An empty verb means that nothing can be done here now.
static func loading_help(entry: Dictionary, state: Dictionary) -> Dictionary:
	var lever := entry.has("tube")
	var t := tube(state, entry.tube) if lever else tube_to_load(entry, state)
	match t.get("state", ""):
		"empty", "fired":
			var stop := _why_empty(t, state)
			if stop != "":
				return {"verb": "", "next": stop}
			var minutes := _loading_minutes(state)
			if reading(state, "systems.silent_running") == true:
				if lever:
					return {"verb": "Get it ready to load", "next": "The sailors do not load in silent routine. End it, or go forward and work at the tube’s rear door."}
				return {"verb": "Hold to load", "next": "The sailors do not load in silent routine. By hand it takes about %d minutes, and it is loud." % minutes.alone}
			if lever:
				return {"verb": "Load it", "next": "The sailors take about %d minutes. Help at its rear door makes it faster." % minutes.sailors}
			return {"verb": "Hold to load", "next": "The sailors take about %d minutes, or %d if you keep holding. It can be heard." % [minutes.sailors, minutes.helped]}
		"loading":
			var stop := why_stopped(t, state)
			if lever:
				return {"verb": "", "next": stop if stop != "" else "About %s left. Help at its rear door makes it faster." % _minutes_left(t)}
			if stop != "":
				return {"verb": "Hold to load" if reading(state, "systems.silent_running") == true and not _tilted(state) else "", "next": stop}
			return {"verb": "Hold to load", "next": "About %s left%s." % [_minutes_left(t), "" if t.get("hands", 0) > 0 else ". It goes faster if you keep holding"]}
		"service":
			if lever:
				return {"verb": "", "next": "Its torpedo is drawn back for a check. Run it home at the rear door."}
			return {"verb": "Hold to work on it" if can_check(entry, t) else "", "next": "She is not level enough to move a torpedo." if _tilted(state) else ""}
		"ready", "opening":
			return {} if lever else {"verb": ""}
		"loaded":
			if lever:
				return {}
			return {"verb": "Hold to draw it back and check it" if can_check(entry, t) else ""}
	return {} if lever else {"verb": ""}


## Why no torpedo can go into this empty tube now, or "".
static func _why_empty(t: Dictionary, state: Dictionary) -> String:
	if t.kind != "internal":
		return "It lies outside the hull, and cannot be loaded at sea."
	if state.get("weapons", {}).get("reloads", 0) < 1:
		return "There are no spare torpedoes left."
	for other: Dictionary in state.weapons.tubes:
		if other.state == "loading":
			var held := why_stopped(other, state)
			return "One tube is loaded at a time, and No. %d comes first. %s" % [other.id, held if held != "" else "It needs about %s more." % _minutes_left(other)]
		if other.state == "service":
			return "The gear is in use. Run No. %d’s torpedo home first, at its rear door." % other.id
	return "She is tilted too far. Bring her within 8 degrees of level to load." if _tilted(state) else ""


## Why a tube that is half loaded gets no further, or "".
static func why_stopped(t: Dictionary, state: Dictionary) -> String:
	if _tilted(state):
		return "She is tilted too far. Loading goes on once she is within 8 degrees of level."
	for gear: Dictionary in state.get("damage", {}).get("equipment", []):
		if gear.id == "tubes" and gear.get("condition", 1.0) < 0.05:
			return "The tubes are damaged. Loading goes on once they are mended."
	if reading(state, "systems.silent_running") == true and t.get("hands", 0) == 0:
		return "The sailors stopped for silent routine. End it, or load by hand at the rear door. That is loud."
	return ""


static func _tilted(state: Dictionary) -> bool:
	return absf(state.get("boat", {}).get("pitch_deg", 0.0)) >= 8.0


static func _minutes_left(t: Dictionary) -> String:
	var minutes := maxi(1, roundi(t.get("seconds_left", 0.0) / 60.0))
	return "1 minute" if minutes == 1 else "%d minutes" % minutes


static func _loading_minutes(state: Dictionary) -> Dictionary:
	var whole: float = SimData.boat(state.get("boat", {}).get("class_id", "t_class")).reload_time_s / 60.0
	return {"sailors": roundi(whole), "helped": roundi(whole / 1.6), "alone": roundi(whole / SimWeapons.ALONE)}


static func _checked_words(t: Dictionary) -> String:
	var had: String = {"gyro": "The gyro was sticking: cured", "depth": "The depth gear was sticking: cured", "pistol": "The pistol was bad: cured"}.get(t.get("found", ""), "Runs true")
	return "Checked. " + had


static func _service_words(t: Dictionary) -> String:
	var doing: String = {"draw": "drawing back. Loud", "check": "checking. Quiet", "home": "running home. Loud"}.get(t.get("stage"), "drawn back")
	if t.get("hands", 0) == 0:
		doing = "drawn back, and nobody at it"
	return "No. %d: %s, %d%%%s" % [t.id, doing, roundi(t.progress * 100.0), ". " + _checked_words(t).trim_prefix("Checked. ") if t.checked else ""]


static func _spares(left: int) -> String:
	return "No spares left" if left < 1 else "%d %s left" % [left, "spare" if left == 1 else "spares"]


static func _work_words(entry: Dictionary, state: Dictionary) -> String:
	if entry.has("load"):
		var t := tube_to_load(entry, state)
		match t.get("state", ""):
			"empty", "fired":
				var left: int = state.get("weapons", {}).get("reloads", 0)
				return "No. %d is empty. %s" % [t.id, _spares(left)]
			"loading":
				var doing: String = {"drain": "draining", "rig": "rigging the tackle", "haul": "hauling the torpedo in",
					"shut": "shutting the rear door"}.get(t.get("stage"), "loading")
				if reading(state, "systems.silent_running") == true:
					doing = "loading. Loud" if t.get("hands", 0) > 0 else "half loaded, and nobody at it"
				return "No. %d: %s, %d%%" % [t.id, doing, roundi(t.progress * 100.0)]
			"service":
				return _service_words(t)
			"":
				return "Nothing to load"
		return _checked_words(t) if t.get("checked", false) else "Loaded"
	var c := room(state, entry.get("leak", entry.get("fire", "")))
	if entry.has("leak"):
		return "Leaking" if c.get("leak_tps", 0.0) > 0.0 else "Tight"
	return "Fire here" if c.get("fire", 0.0) > 0.0 else "Full"


## Follows a dotted path such as "weapons.tubes.0.run_depth_m". Null when any part is missing.
static func reading(state: Dictionary, path: String) -> Variant:
	var at: Variant = state
	for part in path.split("."):
		if at is Dictionary and at.has(part):
			at = at[part]
		elif at is Array and part.is_valid_int() and int(part) < at.size():
			at = at[int(part)]
		else:
			return null
	return at


static func tube(state: Dictionary, id: int) -> Dictionary:
	for t: Dictionary in state.get("weapons", {}).get("tubes", []):
		if t.id == id:
			return t
	return {}


## Where the control stands now, in its own terms: a number, a position in its options, or true or false.
static func value(entry: Dictionary, state: Dictionary) -> Variant:
	if entry.has("tube"):
		return tube(state, entry.tube).get("state", "") in ["opening", "ready"]
	if entry.has("tubes"):
		for t: Dictionary in state.get("weapons", {}).get("tubes", []):
			if t.kind == entry.tubes and t.state == "ready":
				return true
		return false
	if entry.has("pump"):
		for c: Dictionary in state.get("damage", {}).get("compartments", []):
			if c.id == entry.pump:
				return c.pump
		return false
	if entry.has("power"):
		return room(state, entry.power).get("power", true)
	if entry.has("stages"):
		var t := tube(state, entry.load)
		return 1.0 if t.get("stage") in entry.stages or t.get("state") == "service" and "haul" in entry.stages else 0.0
	if entry.has("leak"):
		return 0.0 if room(state, entry.leak).get("leak_tps", 0.0) > 0.0 else 1.0
	if entry.get("order", [""])[0] == "gun":
		var gun: Dictionary = state.get("weapons", {}).get("gun", {})
		return 0 if not gun.get("manned", false) else (2 if gun.firing else 1)
	if entry.has("desk"):
		return entry.options.find(Net.get_desk(entry.desk, entry.default))
	if not entry.has("read"):
		return false
	var found: Variant = reading(state, entry.read)
	if found == null and entry.has("else"):
		found = reading(state, entry["else"])
	match entry.kind:
		"toggle":
			if entry.has("is"):
				return found == entry["is"]
			return found > 0.5 if found is float or found is int else found == true
		"detent":
			if entry.order[0] == "trim_pump" and state.get("systems", {}).get("trim_auto", false):
				found = "auto"
			return maxi(entry.options.find(found), 0)
	return float(found) if found is float or found is int or found is bool else entry.get("lo", 0.0)


## A position from 0 to 1 for the moving part.
static func ratio(entry: Dictionary, v: Variant) -> float:
	match entry.kind:
		"toggle":
			return 1.0 if v else 0.0
		"detent":
			return float(v) / maxf(1.0, entry.options.size() - 1)
		"dial":
			return clampf(inverse_lerp(entry.lo, entry.hi, v), 0.0, 1.0)
		"show", "work":
			return clampf(float(v) / entry.get("full", 1.0), 0.0, 1.0)
	return 0.0


## The nearest raft the crew has seen, or our own canoe coming back, or nothing.
static func raft(state: Dictionary) -> Dictionary:
	var nearest := {}
	for o: Dictionary in state.get("sea", {}).get("objects", []):
		if o.kind in ["raft", "folboat"] and (nearest.is_empty() or o.range_m < nearest.range_m):
			nearest = o
	return nearest


const BY_CANOE := ["landing", "fetch", "survey", "raid"]


## The ships and the targets ashore that can be seen: [{id, name, bearing_deg, range_m}].
static func _all_marks(state: Dictionary) -> Array:
	var boat: Dictionary = state.get("boat", {})
	var seen := []
	for c: Dictionary in state.get("contacts", []):
		if c.status == "tracked" and "sight" in c.get("sources", []):
			seen.append({"id": c.id, "name": c.description if c.get("description", "") != "" else "contact %s" % c.id,
				"bearing_deg": c.bearing_deg, "range_m": c.range_m})
	for r: Dictionary in state.get("requests", {}).get("list", []):
		var there: Variant = r.get("target")
		if there != null and there.seen and there.state != "destroyed" and r.get("place") != null and boat.has("x_m"):
			var way := Vector2(r.place.x_m - boat.x_m, r.place.y_m - boat.y_m)
			seen.append({"id": r.id, "name": there.name, "bearing_deg": SimUnits.bearing(way.x, way.y), "range_m": way.length()})
	return seen


## What the gun's crew would fire at: of all that can be seen, the one nearest to where the bridge sight points.
static func gun_mark(state: Dictionary) -> Dictionary:
	var sight: float = state.get("periscope", {}).get("bearing_deg", 0.0)
	var best := {}
	var least := INF
	for one: Dictionary in _all_marks(state):
		var off := absf(SimUnits.wrap180(one.bearing_deg - sight))
		if off < least:
			least = off
			best = one
	return best


static func _gun_words(v: int, state: Dictionary, metric: bool) -> String:
	var gun: Dictionary = state.get("weapons", {}).get("gun", {})
	var left := "%d %s left" % [gun.get("rounds", 0), "round" if gun.get("rounds", 0) == 1 else "rounds"]
	if v == 0:
		return "The gun's crew is below. %s" % left if state.get("boat", {}).get("surfaced", false) else "The gun is under water"
	if not gun.get("ready", false):
		return "Closing up at the gun"
	var mark := gun_mark(state)
	if v == 2 and gun.get("firing", false):
		mark = {}
		for one: Dictionary in _all_marks(state):
			if one.id == gun.get("target"):
				mark = one
		return "Firing at the %s. %s" % [mark.name, left] if not mark.is_empty() else "Cannot see what to fire at. %s" % left
	if mark.is_empty():
		return "Closed up. Nothing in sight to fire at. %s" % left
	return "Closed up. On the %s, bearing %03d, %s. %s" % [mark.name, roundi(mark.bearing_deg) % 360,
		"%.0f m" % mark.range_m if metric else "%.0f yards" % SimUnits.yards(mark.range_m), left]


## A beach that has only been photographed still wants its soundings, by night.
static func _wants_canoe(r: Dictionary) -> bool:
	return r.kind in BY_CANOE and (r.get("result") == null or r.kind == "survey" and not "sounded" in str(r.result))


## The errand the canoe would go on: the one whose people are aboard, otherwise the nearest that is not yet done.
static func errand(state: Dictionary) -> Dictionary:
	var asked: Dictionary = state.get("requests", {})
	var party: Variant = asked.get("party")
	var boat: Dictionary = state.get("boat", {})
	var best := {}
	var least := INF
	for r: Dictionary in asked.get("list", []):
		if not _wants_canoe(r):
			continue
		if party != null and party.request == r.id and r.kind == "landing":
			return r
		var away := INF
		if r.get("place") != null and boat.has("x_m"):
			away = Vector2(r.place.x_m - boat.x_m, r.place.y_m - boat.y_m).length()
		if best.is_empty() or away < least:
			least = away
			best = r
	return best


## What a player needs to know before he takes a gun, or helps at one.
static func _own_gun_words(gun: Dictionary) -> String:
	if gun.is_empty():
		return ""
	var left := "%d rounds left" % gun.rounds
	if not gun.works:
		return "Out of action"
	if SimData.weapon(gun.weapon).has("drum"):
		return "%s. %d in the drum, %s" % [gun.name, gun.in_drum, left]
	return "%s. %s, %s" % [gun.name, "Loaded" if gun.loaded else ("Loading, %d%%" % roundi(gun.load * 100.0) if gun.load > 0.0 else "Empty"), left]


static func _canoe_words(state: Dictionary) -> String:
	var asked: Dictionary = state.get("requests", {})
	match asked.get("folboat", "aboard"):
		"getting ready":
			return "Getting it up and over the side, %d%%. Hold her still" % roundi(asked.get("ready", 0.0) * 100.0)
		"away":
			return "Away"
	match errand(state).get("kind", ""):
		"landing":
			return "Stowed. For the landing"
		"fetch":
			return "Stowed. For the people ashore"
		"survey":
			return "Stowed. For a look at the beach"
		"raid":
			return "Stowed. For the raid"
	return "Stowed. No errand ashore"


## The reading as the crew would say it.
static func words(entry: Dictionary, v: Variant, state: Dictionary, metric := false) -> String:
	if entry.has("tube"):
		var t := tube(state, entry.tube)
		match t.get("state", ""):
			"empty", "fired": return "Empty. " + _spares(state.get("weapons", {}).get("reloads", 0))
			"loading": return "Loading, %d%%" % roundi(t.progress * 100.0)
			"opening": return "Opening the bow cap, %d%%" % roundi(t.progress * 100.0)
			"loaded": return "Loaded, bow cap shut"
			"ready": return "Ready to fire"
			"service": return "Drawn back for a check"
		return ""
	if entry.has("pump"):
		return _pump_words(entry, v, state)
	if entry.has("gun"):
		return _own_gun_words(state.get("weapons", {}).get("guns", {}).get(entry.gun, {}))
	match entry.kind:
		"toggle":
			if entry.has("engine") and reading(state, "machinery.%s.diesel" % entry.engine) == "starting":
				return "Starting"
			return entry.on if v else entry.off
		"work":
			return _work_words(entry, state)
		"ladder":
			return "Forward climbs, back goes down"
		"glass":
			return "Bearing and a closer look"
		"detent":
			if entry.get("order", [""])[0] == "gun":
				return _gun_words(v, state, metric)
			var option: Variant = entry.options[clampi(v, 0, entry.options.size() - 1)]
			var says: String = entry.names[option] if entry.has("names") else str(option)
			if entry.get("order", [""])[0] == "telegraph" and str(option) not in ["stop", "silent"]:
				says += _on_the_bottom(state)
			return says
		"dial":
			match entry.get("unit", ""):
				"bearing": return "%03d°" % (roundi(v) % 360)
				"depth": return ("%.0f m" % v if metric else "%.0f feet" % SimUnits.feet(v)) + _on_the_bottom(state)
				"range": return "%.0f m" % v if metric else "%.0f yards" % SimUnits.yards(v)
				"speed": return "%.1f knots" % v
				"rudder": return "Amidships" if absf(v) < 0.6 else "%.0f° %s" % [absf(v), "starboard" if v > 0.0 else "port"]
				"planes": return _planes_words(entry, v, state, metric)
			return "%.1f" % v
	if entry.has("order") and entry.order[0] in ["fire", "fire_on_angle"]:
		var n := salvo(state).size()
		if entry.order[0] == "fire_on_angle" and state.get("solution", {}).get("fire_order") != null:
			return "Standing by. Use again to hold fire"
		return "No tubes ready" if n == 0 else "%d %s ready" % [n, "torpedo" if n == 1 else "torpedoes"]
	if entry.has("order") and entry.order[0] == "pick_up":
		var found := raft(state)
		if found.is_empty():
			return "No raft in sight"
		if found.kind == "folboat":
			if found.get("picking_up", 0.0) > 0.0:
				return "Getting the canoe aboard, %d%%. Hold her still" % roundi(found.picking_up * 100.0)
			return "Our canoe is alongside" if found.alongside else "Our canoe is too far off, bearing %03d" % (roundi(found.bearing_deg) % 360)
		if found.get("picking_up", 0.0) > 0.0:
			return "Hauling them in, %d%%. Hold her still" % roundi(found.picking_up * 100.0)
		return "The raft is alongside" if found.alongside else "The raft is too far off, bearing %03d" % (roundi(found.bearing_deg) % 360)
	if entry.has("order") and entry.order[0] == "folboat_launch":
		return _canoe_words(state)
	return ""


## Why the engines do not move her: she cannot steam through mud.
static func _on_the_bottom(state: Dictionary) -> String:
	var boat: Dictionary = state.get("boat", {})
	if not boat.get("bottomed", false) or boat.get("surfaced", false):
		return ""
	var ordered: Variant = boat.get("ordered_depth_m")      # null when nobody has given a depth
	return ". She is on the bottom and lifting" if ordered != null and ordered < boat.get("depth_m", 0.0) - 2.0 else ". She is on the bottom. Order her shallower, or surface"


## The planes' angle, and what the boat is making of it.
static func _planes_words(entry: Dictionary, v: float, state: Dictionary, metric: bool) -> String:
	var boat: Dictionary = state.get("boat", {})
	var angle := "Level" if absf(v) < 0.6 else "%.0f° to %s" % [absf(v), "rise" if v > 0.0 else "dive"]
	if entry.has("gear"):
		angle = ("By hand" if reading(state, entry.by_hand) else "Power gear") + ". " + angle
	if boat.get("surfaced", false):
		return angle + ". On the surface"
	var depth: float = boat.get("depth_m", 0.0)
	var rate: float = boat.get("depth_rate_mps", 0.0) * 60.0
	var going := "steady at"
	if absf(rate) > 2.0:
		var fast := "%.0f %s a minute" % ([absf(rate), "m"] if metric else [SimUnits.feet(absf(rate)), "feet"])
		going = ("sinking %s, now" if rate > 0.0 else "rising %s, now") % fast
	return "%s. The boat is %s %s" % [angle, going, "%.0f m" % depth if metric else "%.0f feet" % SimUnits.feet(depth)]


static func is_dry(entry: Dictionary, state: Dictionary) -> bool:
	return room(state, entry.pump).get("water_t", 0.0) <= 0.0


static func _pump_words(entry: Dictionary, on: Variant, state: Dictionary) -> String:
	if is_dry(entry, state):
		return "The room is dry"
	return "%s. %.1f tons of water" % [entry.on if on else entry.off, room(state, entry.pump).water_t]


## Which way the next salvo goes. The angle is worked out for the end the target lies off; with no target, forward if it can.
static func firing_end(state: Dictionary) -> String:
	var solution: Dictionary = state.get("solution", {})
	if solution.get("contact") != null:
		return solution.get("facing", "bow")
	var ready: Array = state.get("weapons", {}).get("tubes", []).filter(func(t: Dictionary) -> bool: return t.state == "ready")
	return "stern" if not ready.is_empty() and ready.all(func(t: Dictionary) -> bool: return t.get("facing", "bow") == "stern") else "bow"


## The tubes the next salvo would use, all at one end of the boat.
static func salvo(state: Dictionary) -> Array:
	var out := []
	var size: int = Net.get_desk("salvo", 4)
	var end := firing_end(state)
	for t: Dictionary in state.get("weapons", {}).get("tubes", []):
		if t.state == "ready" and t.get("facing", "bow") == end and out.size() < size:
			out.append(t.id)
	return out


## Takes the bearing, range and angle of the ship on the crosswire. The ship you mark is the ship you aim at.
static func mark(state: Dictionary) -> void:
	Net.send_command("observe")
	var ship: Variant = state.get("periscope", {}).get("on_contact")
	var solution: Dictionary = state.get("solution", {})
	if ship != null and ship != solution.get("contact") and solution.get("fire_order") == null:
		Net.send_command("solution_target", {"contact": ship})


## What he who takes a bearing on something ashore is told.
static func shore_bearing_words(event: Dictionary) -> String:
	var what: String = {"battery": "gun battery", "signal_station": "signal station", "lighthouse": "lighthouse", "watch_tower": "watch tower"}.get(event.get("kind", ""), "mark ashore")
	return "Bearing %03d on the %s. %s" % [roundi(event.get("bearing_deg", 0.0)) % 360, what,
		"Take another from well along the coast, and they cross where it stands" if event.get("lines", 1) < 2 else "The chart shows where your lines cross, and how surely"]


## Carries out a control's new value. v is ignored for a press.
static func give(entry: Dictionary, v: Variant, state: Dictionary) -> void:
	if entry.has("gear") and not reading(state, entry.by_hand):
		Net.send_command("hand_gear", {"gear": entry.gear, "on": true})
	if entry.has("tube"):
		var t := tube(state, entry.tube)
		if t.get("state", "") in ["empty", "fired"]:
			Net.send_command("tube_load", {"tube": entry.tube})
		else:
			Net.send_command("tube_ready", {"tube": entry.tube, "ready": v})
	elif entry.has("tubes"):
		for t: Dictionary in state.get("weapons", {}).get("tubes", []):
			if t.kind == entry.tubes and t.state in ["loaded", "ready"]:
				Net.send_command("tube_ready", {"tube": t.id, "ready": v})
	elif entry.has("pump"):
		Net.send_command("bilge_pump", {"compartment": entry.pump, "on": v})
	elif entry.has("desk"):
		Net.set_desk(entry.desk, entry.options[v])
	elif entry.kind == "press":
		var order: String = entry.order[0]
		if order in ["fire", "fire_on_angle"]:
			if order == "fire_on_angle" and state.get("solution", {}).get("fire_order") != null:
				Net.send_command("cancel_fire")
				return
			var tubes := salvo(state)
			if tubes.is_empty():
				Net.command_refused.emit(order, "The target lies astern, and no stern tube is ready." if firing_end(state) == "stern" else "No bow tubes are ready. Open a bow cap first.")
				return
			Net.send_command(order, {"tubes": tubes, "interval_s": 5.0})
		elif order == "pick_up":
			var found := raft(state)
			if found.is_empty():
				Net.command_refused.emit(order, "There is no raft in sight to throw it to.")
			else:
				Net.send_command(order, {"object": found.id})
		elif order == "folboat_launch":
			var wanted := errand(state)
			if wanted.is_empty():
				Net.command_refused.emit(order, "There is no errand ashore for it.")
			else:
				Net.send_command(order, {"request": wanted.id})
		elif order == "observe":
			mark(state)
		else:
			Net.send_command(order)
	elif entry.get("order", [""])[0] == "gun":
		var on := gun_mark(state) if v == 2 else {}
		if v == 2 and on.is_empty():
			Net.command_refused.emit("gun_target", "There is nothing in sight to fire at.")
		if state.get("weapons", {}).get("gun", {}).get("manned", false) != (v > 0):
			Net.send_command("gun", {"man": v > 0})
		if not on.is_empty():
			Net.send_command("gun_target", {"contact": on.id, "fire": true})
		elif v == 1 and state.get("weapons", {}).get("gun", {}).get("firing", false):
			Net.send_command("gun_target", {"contact": state.weapons.gun.target, "fire": false})
	elif entry.has("order") and entry.order[0] == "depth" and v < SimData.boat(state.get("boat", {}).get("class_id", "t_class")).awash_depth_m:
		Net.send_command("surface")  # the dial turned right up means the same
	else:
		var args: Dictionary = entry.get("with", {}).duplicate()
		args[entry.order[1]] = entry.send[1 if v else 0] if entry.has("send") else (entry.options[v] if entry.kind == "detent" else v)
		Net.send_command(entry.order[0], args)
