class_name HintRules
extends RefCounted
## Which next step to suggest. Rules read only the snapshot, which is what the crew can know, and the
## most urgent comes first. They say what is happening and how to work the boat, never what to do about the enemy.


## The water our orders name lies round the middle of the chart, and the shipping lanes cross it there.
const PATROL_AREA_M := 20000.0


## Looking through glass or along a gun, a player is only told about that. Everything else waits until they step back.
const IN_VIEW := {"periscope": ["observe", "search"], "sight": [], "binoculars": [], "gun_deck": [], "gun_light": []}


## What may be shown in the view the player has, "" being the boat around them.
static func for_view(s: Dictionary, station: StringName, view: String) -> Array:
	return for_state(s, station).filter(func(hint: Dictionary) -> bool: return not IN_VIEW.has(view) or hint.id in IN_VIEW[view])


static func for_state(s: Dictionary, station: StringName) -> Array:
	var out: Array = []
	var boat: Dictionary = s.get("boat", {})
	var systems: Dictionary = s.get("systems", {})
	var contacts: Array = s.get("contacts", []).filter(func(c: Dictionary) -> bool: return c.status in ["tracked", "fading"])
	var solution: Dictionary = s.get("solution", {})
	var scope: Dictionary = s.get("periscope", {})
	var phones: Dictionary = s.get("hydrophone", {})
	var tubes: Array = s.get("weapons", {}).get("tubes", [])
	var threat: Dictionary = s.get("threat", {})
	var under: bool = not boat.get("surfaced", false)
	if s.get("objective", {}).get("outcome") != null:
		return out

	if s.get("evidence", {}).get("facts", []).any(func(f: Dictionary) -> bool: return f.id == "torpedo"):
		out.append(_hint("torpedo", "A torpedo is running near us. It runs shallow and in a straight line, and end-on we are a narrow target."))
	elif threat.get("charges_in_water", false):
		out.append(_hint("charges", "Charges are sinking towards us. The deeper we are, the longer they take."))
	elif threat.get("level", "none") in ["hunted", "under_attack"]:
		out.append(_hint("noise", "They are searching for us. The noise gauge shows how easily we can be heard."))
	if not contacts.is_empty():
		out.append(_hint("log", "Press {key:contact_log} for the chart, the state of the boat and the jobs waiting aboard, wherever you are in the boat."))

	# What is wrong in the boat, and how to deal with it
	var rooms: Array = s.get("damage", {}).get("compartments", [])
	for room: Dictionary in rooms:
		if room.get("fire", 0.0) > 0.0:
			out.append(_hint("fire_aboard", "Fire in the %s. The damage board sends repair parties, and a shut door keeps fire and smoke in." % room.name.to_lower()))
			break
	for room: Dictionary in rooms:
		if not room.get("power", true):
			out.append(_hint("power", "The %s has no power, so nothing electrical works there. Restore it at the damage board." % room.name.to_lower()))
			break
	if s.get("damage", {}).get("equipment", []).any(func(e: Dictionary) -> bool: return e.id in ["steering", "after_planes"] and not e.works):
		out.append(_hint("hand_gear", "The power gear aft has failed. The rudder and after planes can be worked by hand from the after ends."))
	if not under and systems.get("battery", 1.0) < 0.6 and not systems.get("charging", false):
		out.append(_hint("charge", "The battery is at %d%%. The diesels can charge it while we are on the surface." % roundi(systems.battery * 100.0)))

	# A raft, and what taking men off it needs
	for thing: Dictionary in s.get("sea", {}).get("objects", []):
		if thing.kind == "raft" and thing.get("picking_up", 0.0) > 0.0:
			out.append(_hint("hauling", "The casing party is getting them aboard. Moving off or diving breaks it off."))
		elif thing.kind == "raft" and not under and thing.range_m < 1500.0:
			out.append(_hint("raft", "To take men off a raft, stop on the surface beside it. It takes some minutes, and from the bridge the casing party does the rest."))
	if s.get("sea", {}).get("objects", []).any(func(o: Dictionary) -> bool: return o.kind == "mine" and o.range_m < 2500.0):
		out.append(_hint("mine", "A drifting mine floats at the surface. A boat deeper than about 25 feet passes under it."))

	# Once the crew has begun to set up a shot, help with the steps
	if station in [&"fruit_machine", &"torpedo"] or solution.get("contact") != null:
		if solution.get("contact") == null:
			if not contacts.is_empty():
				out.append(_hint("pick_target", "The torpedo calculator needs a target. Taking a reading of a ship through the periscope puts her on it."))
		elif not solution.get("solved", false):
			out.append(_hint("solve", "Contact %s is on the calculator. Copy her range, course and speed from the plot or set them yourself, then work out the angle." % solution.contact))
		elif not tubes.any(func(t: Dictionary) -> bool: return t.state == "ready"):
			out.append(_hint("ready_tubes", "A tube has to be made ready, with its bow cap open, before it can fire."))
		elif solution.get("fire_order") == null and not solution.get("stale", false):
			out.append(_hint("fire", "“Fire on the angle” sends the torpedoes by themselves when she reaches the angle. “Fire now” sends them at once."))

	match station:
		&"periscope":
			if boat.get("at_periscope_depth", false) and scope.get("raised") == null:
				out.append(_hint("raise_scope", "Raise a periscope for a look. Slow to under 5 knots first, so it does not leave a wake."))
			elif scope.get("raised") != null:
				out.append(_hint("eyepiece", "The periscope is up. Look at its handles and press {key:interact} to look through it."))
			elif under and not boat.get("at_periscope_depth", false):
				out.append(_hint("periscope_depth", "Come up to %s to use the periscope." % Units.depth(Library.boat(boat.get("class_id", "t_class")).get("periscope_depth_m", 12.2))))
		&"eyepiece":
			if scope.get("on_contact") != null:
				out.append(_hint("observe", "Put the crosswire on her and press {key:interact} to take a reading: her bearing, range and course."))
			else:
				out.append(_hint("search", "The ring shows the true bearing you are looking along. The contact log gives the bearing of each sound."))
		&"open_bridge":
			out.append(_hint("binoculars", "{key:binoculars} raises your binoculars, and lowers them again."))
		&"hydrophone":
			if phones.get("own_noise", 0.0) > 0.5:
				out.append(_hint("quiet_to_listen", "Our own noise is drowning them out. Ask for a slower speed."))
			elif phones.get("sounds", []).is_empty():
				out.append(_hint("sweep", "Turn slowly all the way round. Stop where a sound is loudest."))
			else:
				out.append(_hint("train", "Turn {key:control_increase} and {key:control_decrease} until the beat is loudest. That is the ship’s bearing."))
		&"helm":
			out.append(_hint("steer", "Set a course and the helmsman will steer it, or take the wheel yourself."))
		&"planes":
			if s.get("noise", {}).get("layer_depth_m") != null:
				out.append(_hint("layer", "We found a cold layer at %s. Sound bends where the water changes." % Units.depth(s.noise.layer_depth_m)))
			out.append(_hint("depth", "Set a depth and the planesmen will hold it, or work the planes yourself."))
		&"ballast":
			if absf(systems.get("trim_error_t", 0.0)) > 3.0:
				out.append(_hint("trim", "The boat is %s. Pump water %s until she holds depth at slow speed." % (["heavy", "out"] if systems.trim_error_t > 0 else ["light", "in"])))
	if Vector2(boat.get("x_m", 0.0), boat.get("y_m", 0.0)).length() > PATROL_AREA_M and contacts.is_empty():
		out.append(_hint("area", "We have left the patrol area. The chart shows where it lies."))
	if contacts.is_empty() and station == &"" and s.get("clock", {}).get("time_s", 0.0) > 6.0:
		if s.get("clock", {}).get("max_multiplier", 1) > 1 and s.get("clock", {}).get("time_s", 0.0) > 120.0:
			out.append(_hint("time", "All quiet. Press {key:time_faster} to ask the crew for faster time. It slows by itself if anything happens."))
		out.append(_hint("find_station", "The names show what each station is. Look at one and press {key:interact} to work it. {key:station_names} shows the names again, and {key:handbook} opens the handbook."))
	return out


## The hint a carried-out order counts towards, or "".
static func learned_by(e: Dictionary) -> String:
	match e.type:
		"order_ack":
			return {"solution_target": "pick_target",
				"solve": "solve", "tube_ready": "ready_tubes", "fire_on_angle": "fire", "fire": "fire", "periscope": "raise_scope", "observe": "observe",
				"periscope_depth": "periscope_depth", "hydrophone_sweep": "sweep", "hydrophone_train": "train", "helm": "steer", "depth": "depth", "breaker": "power", "hand_gear": "hand_gear", "propulsion": "charge",
				"trim_pump": "trim", "time_vote": "time"}.get(e.get("command", ""), "")
		"contact_new":
			return "train"
	return ""


static func _hint(id: String, text: String) -> Dictionary:
	return {"id": id, "text": text}
