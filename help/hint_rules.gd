class_name HintRules
extends RefCounted
## Which next step to suggest. Rules read only the snapshot, which is what the crew can know, and the
## most urgent comes first. They say what is happening and how to work the boat, never what to do about the enemy.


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
		out.append(_hint("log", "Press {key:contact_log} for the contact log: what we know, how sure we are, and how old it is."))

	# Once the crew has begun to set up a shot, help with the steps
	if station in [&"fruit_machine", &"torpedo"] or solution.get("contact") != null:
		if solution.get("contact") == null:
			if not contacts.is_empty():
				out.append(_hint("pick_target", "The torpedo calculator needs a target. Set one of our contacts on it."))
		elif not solution.get("solved", false):
			out.append(_hint("solve", "Set the target’s range, course and speed on the calculator, then work out the angle."))
		elif not tubes.any(func(t: Dictionary) -> bool: return t.state == "ready"):
			out.append(_hint("ready_tubes", "A tube can fire only with its bow cap open."))
		elif solution.get("fire_order") == null and not solution.get("stale", false):
			out.append(_hint("fire", "“Fire on the angle” sends the torpedoes by themselves when she reaches the angle. “Fire now” sends them at once."))

	match station:
		&"periscope":
			if boat.get("at_periscope_depth", false) and scope.get("raised") == null:
				out.append(_hint("raise_scope", "Raise a periscope for a look. Slow to under 5 knots first, so it does not leave a wake."))
			elif scope.get("raised") != null and scope.get("on_contact") != null:
				out.append(_hint("observe", "Put the crosswire on her and take a reading for bearing, range and course."))
			elif under and not boat.get("at_periscope_depth", false):
				out.append(_hint("periscope_depth", "Come up to %s to use the periscope." % Units.depth(Library.boat(boat.get("class_id", "t_class")).get("periscope_depth_m", 12.2))))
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
		&"chart":
			if not contacts.is_empty():
				out.append(_hint("chart", "The shaded areas show where each contact could be. They shrink as we learn more."))
	if contacts.is_empty() and station == &"" and s.get("clock", {}).get("time_s", 0.0) > 6.0:
		if s.get("clock", {}).get("max_multiplier", 1) > 1 and s.get("clock", {}).get("time_s", 0.0) > 120.0:
			out.append(_hint("time", "All quiet. Press {key:time_faster} to ask the crew for faster time. It slows by itself if anything happens."))
		out.append(_hint("find_station", "Look at a station and press {key:interact} to take it. {key:handbook} opens the handbook."))
	return out


## The hint a carried-out order counts towards, or "".
static func learned_by(e: Dictionary) -> String:
	match e.type:
		"order_ack":
			return {"solution_target": "pick_target",
				"solve": "solve", "tube_ready": "ready_tubes", "fire_on_angle": "fire", "fire": "fire", "periscope": "raise_scope", "observe": "observe",
				"periscope_depth": "periscope_depth", "hydrophone_sweep": "sweep", "hydrophone_train": "train", "helm": "steer", "depth": "depth",
				"trim_pump": "trim", "time_vote": "time"}.get(e.get("command", ""), "")
		"contact_new":
			return "train"
	return ""


static func _hint(id: String, text: String) -> Dictionary:
	return {"id": id, "text": text}
