class_name ControlGuide
extends RefCounted
## Names, uses and handbook pages for every control aboard, and the wording of every warning.

const STATION_PAGES := {"helm": "station-helm", "planes": "station-planes", "ballast": "station-ballast", "hydrophone": "station-hydrophone",
	"periscope": "station-periscope", "fruit_machine": "station-calculator", "chart": "station-chart", "torpedo": "station-torpedo", "damage": "boat-damage", "gun": "gun",
	"engine_room": "station-engines", "motor_room": "station-engines", "after_ends": "station-engines", "stowage": "station-torpedo", "tube_space": "station-torpedo"}

const USE := [["interact", "Use"]]
const WORK := [["interact", "Work"]]
const TURN := [["interact", "Hold"], ["control_increase", "Up"], ["control_decrease", "Down"]]

## control_id: [name, uses, what it does, page]
const CONTROLS := {
	"helm_wheel": ["Steering wheel", TURN, "Turns the rudder by hand", "station-helm"],
	"course_order": ["Course to steer", TURN, "The helmsman steers what you set", "station-helm"],
	"telegraph_port": ["Port telegraph", TURN, "Orders a speed from the motor room", "station-helm"],
	"telegraph_starboard": ["Starboard telegraph", TURN, "Orders a speed from the motor room", "station-helm"],
	"fore_planes": ["Fore planes", TURN, "Tilts the bow up or down", "station-planes"],
	"after_planes": ["After planes", TURN, "Sets the angle of the boat", "station-planes"],
	"depth_order": ["Depth to keep", TURN, "The planesmen hold the depth you set. On the surface, turn it down to dive", "station-planes"],
	"main_vents": ["Main vents", USE, "Open to flood the tanks and dive", "station-ballast"],
	"blow_main": ["Main blow", USE, "Blows the tanks with air to surface. Loud", "station-ballast"],
	"q_tank": ["Q tank", USE, "Extra weight for a fast dive. Flooded by hand, it stays full until somebody blows it", "station-ballast"],
	"trim_pump": ["Trim pump", TURN, "Moves water to balance the boat", "station-ballast"],
	"silent_running": ["Silent routine", USE, "Quiets the boat. The sailors stop loading, and repairs slow", "boat-noise"],
	"periscope": ["Search periscope", USE, "Wide view for searching sea and sky", "station-periscope"],
	"periscope_attack": ["Attack periscope", USE, "Slim head that is harder to spot", "station-periscope"],
	"periscope_train": ["Periscope handles", TURN, "Turns the view", "station-periscope"],
	"periscope_mark": ["Take a reading", USE, "Reads bearing, range and the angle on the bow", "station-periscope"],
	"hydrophone_train": ["Hydrophone wheel", TURN, "Turns the direction you listen in", "station-hydrophone"],
	"hydrophone_sweep": ["Sweep", USE, "Turns the hydrophone by itself, all round", "station-hydrophone"],
	"solution_range": ["Target range", TURN, "How far off she is", "station-calculator"],
	"solution_course": ["Target course", TURN, "Which way she is heading", "station-calculator"],
	"solution_speed": ["Target speed", TURN, "How fast she is going", "station-calculator"],
	"solution_plot": ["Set from the plot", USE, "Copies in the crew’s best estimate", "station-calculator"],
	"solve": ["Work out the angle", USE, "Finds the angle to fire on, for this moment", "station-calculator"],
	"torpedo_depth": ["Torpedo depth", TURN, "How deep the torpedoes run", "station-torpedo"],
	"salvo_size": ["Torpedoes to fire", TURN, "More torpedoes, a better chance of a hit", "station-torpedo"],
	"fire": ["Fire on the angle", USE, "Fires by itself as the target crosses the angle", "station-torpedo"],
	"fire_now": ["Fire now", USE, "Fires at once along the angle", "station-torpedo"],
	"tubes_external": ["External tubes", USE, "Cannot be reloaded at sea", "torpedoes"],
	"propulsion": ["Motors or diesels", TURN, "Diesels need the surface. They also charge the battery", "boat-speed"],
	"compressor": ["Air compressor", USE, "Refills the high-pressure air. Loud", "boat-air"],
	"damage_board": ["Damage board", USE, "Send repair parties and start pumps", "boat-damage"],
	"chart_table": ["Chart table", USE, "Your position, contacts and the sea bed", "station-chart"],
	"battery_group": ["Battery grouper", USE, "Joins the two batteries for speed, or splits them to last longer", "station-engines"],
	"hand_steering": ["Hand steering wheel", TURN, "Turns the rudder without power. Slow and heavy", "station-engines"],
	"steering_change": ["Steering change lever", USE, "Power steering from the control room, or by hand from here", "station-engines"],
	"after_planes_hand": ["After planes by hand", TURN, "Turn it to work the after planes without power. The line above says whether she is rising or sinking", "station-engines"],
	"battery_vent": ["Battery ventilation", USE, "Clears gas from the battery while it charges", "station-engines"],
	"lighting": ["Lighting", TURN, "White, or red so that eyes stay used to the dark", "station-periscope"],
	"handbook": ["Handbook", USE, "", "contents"],
	"folboat": ["Folboat", USE, "Launches the canoe from the casing, with the boat on the surface", "landings"],
	"signal_lamp": ["Signal lamp", USE, "Can be seen from far off, by friends and by anybody else", "marker-light"],
	"gun_pipe": ["Voice pipe to the gun", USE, "Calls the gun’s crew up, then opens fire where the bridge sight points. Turned back, it ceases fire and sends them below", "gun"],
	"heaving_line": ["Heaving line", USE, "Takes the men off a raft or a folboat lying alongside", "rafts"],
	"klaxon_bridge": ["Diving klaxon", USE, "Crash dive: everyone below, vents open, full ahead", "boat-depth"],
	"klaxon": ["Diving klaxon", USE, "Crash dive: everyone below, vents open, full ahead", "boat-depth"],
}


const NEXT := {"Shut": "Open", "Open": "Shut", "Stopped": "Start", "Running": "Stop", "Pumping": "Stop", "Down": "Raise", "Up": "Lower",
	"Off": "Switch on", "On": "Switch off", "Loaded": "Open the bow cap", "Ready": "Shut the bow cap", "Dark": "Light", "Lit": "Put out"}
const NEXT_FOR := {
	"hydrophone_sweep": {"By hand": "Start the sweep", "Sweeping": "Stop the sweep"},
	"blow_main": {"Shut": "Blow the tanks", "Blowing": "Stop blowing"}, "q_tank": {"Blown": "Flood", "Flooded": "Blow"},
	"silent_running": {"Normal": "Order silent routine", "Silent": "Go back to normal"},
	"tubes_external": {"Shut": "Open the bow caps", "Ready": "Shut the bow caps"},
	"engine_clutch_port": {"Out": "Put in", "In": "Take out"}, "engine_clutch_starboard": {"Out": "Put in", "In": "Take out"},
	"fire": {"Standing by. Use again to hold fire": "Hold fire"},
	"steering_change": {"Power": "Change to hand", "By hand": "Change to power"}, "after_planes_hand": {"Power": "Change to hand", "By hand": "Change to power"},
	"gun_pipe": {"The gun's crew is below": "Call the gun’s crew", "Closing up": "Open fire when ready", "Closed up": "Open fire", "Firing": "Cease fire, and send them below", "Cannot see": "Cease fire, and send them below"}}


## Fittings that come in numbers, by the start of their id. The longest match has to come first.
const FITTINGS := {
	"tube_door": ["Tube door", WORK, "Open for loading a torpedo by hand", "station-torpedo"],
	"tube_drain": ["Tube drain", WORK, "Empties the sea from a tube after firing", "station-torpedo"],
	"reload_tackle": ["Loading tackle", WORK, "Heaves a spare torpedo up to an empty tube. It can be heard", "station-torpedo"],
	"diesel_throttle": ["Diesel throttle", TURN, "Sets how fast the engine runs", "station-engines"],
	"diesel_": ["Diesel engine", USE, "Starts or stops the engine. It needs the surface", "station-engines"],
	"engine_clutch": ["Engine clutch", USE, "Joins the diesel to its shaft and motor", "station-engines"],
	"induction": ["Air induction", USE, "Lets in air for the diesels. Shut under water", "station-engines"],
	"exhaust_": ["Exhaust valve", USE, "Lets the engine’s smoke out. Shut under water", "station-engines"],
	"motor_": ["Main motor", TURN, "Drives the shaft, or charges the battery", "station-engines"],
	"main_breaker": ["Main breaker", USE, "Puts the electric power on or off", "station-engines"],
	"pump_": ["Bilge pump", USE, "Pumps water out of this compartment. It can be heard", "boat-damage"],
	"door_": ["Watertight door", USE, "Shut, it holds back water, smoke and fire", "boat-damage"],
	"leak_": ["Flange", WORK, "Tighten it if it weeps", "boat-damage"],
	"extinguisher_": ["Fire extinguisher", WORK, "Puts out a fire while it is still small", "boat-fire"],
	"telephone_": ["Telephone", USE, "Reports from every compartment. Opens the damage board", "boat-damage"],
}

## The place each control belongs to, for hints, the training trip and the handbook. Rooms go by their fittings.
const PLACES := {
	"helm": ["helm_wheel", "course_order", "telegraph_port", "telegraph_starboard"],
	"planes": ["fore_planes", "after_planes", "depth_order", "klaxon"],
	"ballast": ["main_vents", "blow_main", "q_tank", "trim_pump", "compressor", "silent_running", "propulsion", "lighting"],
	"hydrophone": ["hydrophone_train", "hydrophone_sweep"],
	"chart": ["chart_table"],
	"periscope": ["periscope", "periscope_attack", "periscope_train", "periscope_mark", "periscope_train_attack", "periscope_mark_attack"],
	"fruit_machine": ["solution_range", "solution_course", "solution_speed", "solution_plot", "solve"],
	"torpedo": ["torpedo_depth", "salvo_size", "fire", "fire_now", "tubes_external", "tube_1", "tube_2", "tube_3", "tube_4", "tube_5", "tube_6"],
	"damage": ["damage_board"],
	"tube_space": ["tube_door_", "tube_drain_"],
	"stowage": ["reload_tackle"],
	"engine_room": ["diesel_", "engine_clutch", "induction", "exhaust_"],
	"motor_room": ["motor_", "main_breaker", "battery_group"],
	"after_ends": ["hand_steering", "steering_change", "after_planes_hand"],
}


static func place_of(control_id: String) -> String:
	for place: String in PLACES:
		for id: String in PLACES[place]:
			if control_id == id or id.ends_with("_") and control_id.begins_with(id):
				return place
	for place: String in ["engine_room", "motor_room", "after_ends"]:
		for id: String in PLACES[place]:
			if control_id.begins_with(id):
				return place
	return ""


## Whether this boat has working controls for a place.
static func is_fitted(tree: SceneTree, place: String) -> bool:
	var stations := tree.get_first_node_in_group("stations")
	if stations == null:
		return false
	for id: String in stations.controls:
		if place_of(id) == place and stations.controls[id].usable():
			return true
	return false


static func info(control_id: String, title: String) -> Dictionary:
	for start: String in FITTINGS:
		if control_id.begins_with(start):
			var f: Array = FITTINGS[start]
			var side := " (port)" if control_id.ends_with("_port") else (" (starboard)" if control_id.ends_with("_starboard") else "")
			return {"name": title if title != "" else f[0] + side, "uses": f[1], "detail": f[2], "page": f[3]}
	if control_id.begins_with("tube_"):
		return {"name": title if title != "" else "Tube " + control_id.trim_prefix("tube_"), "uses": USE, "detail": "Opens the bow cap, ready to fire", "page": "torpedoes"}
	if not CONTROLS.has(control_id):
		control_id = control_id.trim_suffix("_attack")
	if CONTROLS.has(control_id):
		var c: Array = CONTROLS[control_id]
		return {"name": c[0], "uses": c[1], "detail": c[2], "page": c[3]}
	return {"name": title, "uses": USE, "page": ""}


## What the label under the aiming point says. info is what the player's code knows of the control: {id, name, verb, action, detail, next},
## where detail is how it stands now, and next is what holds it up or comes next. No verb means that nothing can be done here now.
## steps is {done, of} while a job takes several strokes.
static func label(info: Dictionary) -> Dictionary:
	var id: String = info.get("id", "")
	var guide := ControlGuide.info(id, info.get("name", ""))
	var state := str(info.get("detail", ""))
	var kind: String = ControlTable.find(id).get("kind", "")
	var uses: Array = [[info.get("action", "interact"), info.get("verb", "Use")]]
	if info.get("verb", "Use") == "":
		uses = []
	elif kind == "detent" or ControlTable.find(id).has("gear"):      # One press moves it on a step, or changes who works it
		uses = [["interact", _next_verb(id, state, "Next setting")], [["control_increase", "control_decrease"], "Turn"]]
	elif kind == "dial":
		uses = [[["control_increase", "control_decrease"], "Turn"], ["interact", "Hold, and move the mouse" if not Settings.using_pad else "Hold"]]
	elif id.begins_with("pump_") and state.begins_with("The room is dry"):
		uses = []
	elif kind == "toggle":
		uses = [["interact", _next_verb(id, state, info.get("verb", "Use"))]]
	var next := str(info.get("next", ""))
	return {"name": info.get("name", ""), "state": state, "uses": uses, "detail": next if next != "" else guide.get("detail", ""), "at_once": next != "", "steps": info.get("steps", {}), "page": guide.page}


## A switch says what pressing it would do from here, not only how it stands.
static func _next_verb(id: String, state: String, fallback: String) -> String:
	for start: String in NEXT_FOR.get(id, {}):
		if state.begins_with(start): return NEXT_FOR[id][start]
	for start: String in NEXT:
		if state.begins_with(start): return NEXT[start]
	return fallback


static func station_page(station: String) -> String:
	return STATION_PAGES.get(station, "contents")


static func time_reason(reason: String) -> String:
	return reason + ("" if reason == "" or reason.ends_with(".") else ".")


## Title, explanation, colour and page for a warning. Explains the cause from what the crew can know.
static func warning(id: String, s: Dictionary) -> Dictionary:
	var boat: Dictionary = s.get("boat", {})
	var systems: Dictionary = s.get("systems", {})
	match id:
		"battery_low":
			var text := "%d%% left, %s at this speed. " % [roundi(systems.get("battery", 0.0) * 100), Units.hours(systems.get("battery_hours", 0.0))]
			return {"title": "Battery low", "detail": text + ("Slow down to stretch it." if boat.get("speed_kn", 0.0) > 3.5 else "It charges only on the surface, with the diesels."), "kind": "caution", "page": "boat-speed"}
		"air_foul":
			return {"title": "Air is foul", "detail": "We need the surface within %s. The hatch lets in fresh air." % Units.hours(systems.get("air_hours", 0.0)), "kind": "danger", "page": "boat-air"}
		"too_deep":
			return {"title": "Below tested depth", "detail": "%s, and tested to %s. Leaks become likely." % [Units.depth(boat.get("depth_m", 0.0)), Units.depth(boat.get("test_depth_m", 91.0))], "kind": "danger", "page": "boat-depth"}
		"shallow":
			return {"title": "Bottom is close", "detail": "%s of water under the keel. Come up, or turn for deeper water." % Units.depth(maxf(boat.get("under_keel_m", 0.0), 0.0)), "kind": "caution", "page": "shallow-water"}
		"shoal_ahead":
			return {"title": "Shoal water ahead", "detail": "The chart shows less water than we need, within a mile on this course.", "kind": "caution", "page": "shallow-water"}
		"noisy":
			var causes: Array = s.get("noise", {}).get("causes", [])
			var cause := String(causes[0].text).trim_suffix(".") + "." if not causes.is_empty() else "Slow down, or stop machinery."
			return {"title": "We are easy to hear", "detail": cause, "kind": "caution", "page": "boat-noise"}
		"trim_heavy":
			return {"title": "Boat is heavy", "detail": "She sinks unless she keeps moving. Pump water out.", "kind": "caution", "page": "station-ballast"}
		"trim_light":
			return {"title": "Boat is light", "detail": "She wants to rise. Let water in.", "kind": "caution", "page": "station-ballast"}
		"hp_air_low":
			return {"title": "High-pressure air is low", "detail": "It is what brings us up. Run the compressor when it is safe to be heard.", "kind": "caution", "page": "boat-air"}
		"periscope_exposed":
			return {"title": "Periscope up too long", "detail": "Lookouts can spot it. Take short looks.", "kind": "caution", "page": "station-periscope"}
		"solution_stale":
			return {"title": "Firing angle is out of date", "detail": "The target has moved on. Take a new reading and work it out again.", "kind": "caution", "page": "firing"}
	return {"title": id.capitalize(), "detail": "", "kind": "caution", "page": "contents"}


