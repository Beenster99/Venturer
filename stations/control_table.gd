class_name ControlTable
extends RefCounted
## What every usable control does: which order it gives, and which reading shows where it stands.
## The boat's scene says where a control is and how it moves; this says what it means.
##
## kind: "dial" turns through values, "detent" clicks between positions, "toggle" is on or off, "press" does one thing,
## "surface" is somewhere to look or work.

const TELEGRAPH_NAMES := {
	"full_astern": "Full astern", "slow_astern": "Slow astern", "stop": "Stop", "silent": "Silent", "slow": "Slow ahead",
	"half": "Half ahead", "full": "Full ahead"}
const TRIM := ["off", "in", "out", "forward", "aft", "auto"]
const TRIM_NAMES := {"off": "Stopped", "in": "Flooding in", "out": "Pumping out", "forward": "Pumping forward",
	"aft": "Pumping aft", "auto": "Left to the sailors"}
const POWER := ["motor", "diesel", "diesel_charge"]
const POWER_NAMES := {"motor": "Electric motors", "diesel": "Main engines", "diesel_charge": "Main engines, charging"}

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
		return {"station": "engineering", "name": "Bilge pump", "verb": "Switch", "kind": "toggle", "pump": id.trim_prefix("pump_"),
			"off": "Stopped", "on": "Pumping"}
	return {}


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
	return float(found) if found is float or found is int else entry.get("lo", 0.0)


## A position from 0 to 1 for the moving part.
static func ratio(entry: Dictionary, v: Variant) -> float:
	match entry.kind:
		"toggle":
			return 1.0 if v else 0.0
		"detent":
			return float(v) / maxf(1.0, entry.options.size() - 1)
		"dial":
			return clampf(inverse_lerp(entry.lo, entry.hi, v), 0.0, 1.0)
	return 0.0


## The reading as the crew would say it.
static func words(entry: Dictionary, v: Variant, state: Dictionary, metric := false) -> String:
	if entry.has("tube"):
		var t := tube(state, entry.tube)
		match t.get("state", ""):
			"empty": return "Empty. Load a torpedo"
			"loading": return "Loading, %d%%" % roundi(t.progress * 100.0)
			"opening": return "Opening the bow cap, %d%%" % roundi(t.progress * 100.0)
			"loaded": return "Loaded, bow cap shut"
			"ready": return "Ready to fire"
			"fired": return "Fired"
		return ""
	match entry.kind:
		"toggle":
			return entry.on if v else entry.off
		"detent":
			var option: Variant = entry.options[clampi(v, 0, entry.options.size() - 1)]
			return entry.names[option] if entry.has("names") else str(option)
		"dial":
			match entry.get("unit", ""):
				"bearing": return "%03d°" % (roundi(v) % 360)
				"depth": return "%.0f m" % v if metric else "%.0f feet" % SimUnits.feet(v)
				"range": return "%.0f m" % v if metric else "%.0f yards" % SimUnits.yards(v)
				"speed": return "%.1f knots" % v
				"rudder": return "Amidships" if absf(v) < 0.6 else "%.0f° %s" % [absf(v), "starboard" if v > 0.0 else "port"]
				"planes": return "Level" if absf(v) < 0.6 else "%.0f° %s" % [absf(v), "rise" if v > 0.0 else "dive"]
			return "%.1f" % v
	if entry.has("order") and entry.order[0] in ["fire", "fire_on_angle"]:
		var n := salvo(state).size()
		if entry.order[0] == "fire_on_angle" and state.get("solution", {}).get("fire_order") != null:
			return "Standing by. Use again to hold fire"
		return "No tubes ready" if n == 0 else "%d %s ready" % [n, "torpedo" if n == 1 else "torpedoes"]
	return ""


## The tubes the next salvo would use.
static func salvo(state: Dictionary) -> Array:
	var out := []
	var size: int = Net.get_desk("salvo", 4)
	for t: Dictionary in state.get("weapons", {}).get("tubes", []):
		if t.state == "ready" and out.size() < size:
			out.append(t.id)
	return out


## Takes the bearing, range and angle of the ship on the crosswire. The ship you mark is the ship you aim at.
static func mark(state: Dictionary) -> void:
	Net.send_command("observe")
	var ship: Variant = state.get("periscope", {}).get("on_contact")
	var solution: Dictionary = state.get("solution", {})
	if ship != null and ship != solution.get("contact") and solution.get("fire_order") == null:
		Net.send_command("solution_target", {"contact": ship})


## Carries out a control's new value. v is ignored for a press.
static func give(entry: Dictionary, v: Variant, state: Dictionary) -> void:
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
				Net.command_refused.emit(order, "No tubes are ready. Open a bow cap first.")
				return
			Net.send_command(order, {"tubes": tubes, "interval_s": 5.0})
		elif order == "observe":
			mark(state)
		else:
			Net.send_command(order)
	elif entry.has("send"):
		Net.send_command(entry.order[0], {entry.order[1]: entry.send[1 if v else 0]})
	elif entry.kind == "detent":
		Net.send_command(entry.order[0], {entry.order[1]: entry.options[v]})
	else:
		Net.send_command(entry.order[0], {entry.order[1]: v})
