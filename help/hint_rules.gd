class_name HintRules
extends RefCounted
## Which next step to suggest. Rules read only the snapshot, which is what the crew can know, and the
## most urgent comes first. They suggest how to do a job, never which of the four choices to make.


static func for_state(s: Dictionary, station: StringName) -> Array:
	var out: Array = []
	var boat: Dictionary = s.get("boat", {})
	var systems: Dictionary = s.get("systems", {})
	var contacts: Array = s.get("contacts", []).filter(func(c: Dictionary) -> bool: return c.status in ["tracked", "fading"])
	var decision: Dictionary = s.get("decision", {})
	var solution: Dictionary = s.get("solution", {})
	var scope: Dictionary = s.get("periscope", {})
	var phones: Dictionary = s.get("hydrophone", {})
	var tubes: Array = s.get("weapons", {}).get("tubes", [])
	var threat: String = s.get("threat", {}).get("level", "none")
	var stance: String = str(decision.get("stance")) if decision.get("stance") != null else ""
	var under: bool = not boat.get("surfaced", false)
	if s.get("objective", {}).get("outcome") != null:
		return out

	if threat in ["hunted", "under_attack"]:
		if s.get("charges_in_water", false) or s.get("threat", {}).get("charges_in_water", false):
			out.append(_hint("evade_charges", "Charges are in the water. Speed and a hard turn now help more than quiet does."))
		if not systems.get("silent_running", false) and stance != "defend":
			out.append(_hint("silent", "Order silent routine to make the boat harder to hear."))
	if boat.get("surfaced", false) and not contacts.is_empty() and s.get("environment", {}).get("daylight", 1.0) > 0.3:
		out.append(_hint("dive", "We can be seen up here. Open the main vents to dive, or sound the klaxon to go down fast."))
	if decision.get("active", false) and stance == "":
		out.append(_hint("decide", "Talk it over: attack, defend, run or hide. Press {key:decision_summary} to weigh them up."))

	if stance in ["attack", "defend"]:
		if solution.get("contact") == null:
			out.append(_hint("pick_target", "Choose the target at the torpedo calculator."))
		elif not solution.get("solved", false):
			out.append(_hint("solve", "Set the target’s range, course and speed on the calculator, then work out the angle."))
		elif not tubes.any(func(t: Dictionary) -> bool: return t.state == "ready"):
			out.append(_hint("ready_tubes", "Open the bow caps to make the tubes ready."))
		elif solution.get("fire_order") == null and not solution.get("stale", false):
			out.append(_hint("fire", "All set. “Fire on the angle” lets the torpedoes go by themselves at the right moment."))
	if stance == "run" and boat.get("telegraph", "") in ["stop", "silent", "slow"]:
		out.append(_hint("run_speed", "Order more speed on the telegraphs. It costs battery and it can be heard."))
	if stance == "hide" and under and s.get("noise", {}).get("layer_depth_m") != null and not s.get("noise", {}).get("below_layer", false):
		out.append(_hint("layer", "There is a cold layer at %s. Sounds from below it are harder to hear." % Units.depth(s.noise.layer_depth_m)))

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
			return {"silent_running": "silent", "main_vents": "dive", "dive": "dive", "crash_dive": "dive", "stance": "decide", "solution_target": "pick_target",
				"solve": "solve", "tube_ready": "ready_tubes", "fire_on_angle": "fire", "fire": "fire", "periscope": "raise_scope", "observe": "observe",
				"periscope_depth": "periscope_depth", "hydrophone_sweep": "sweep", "hydrophone_train": "train", "helm": "steer", "depth": "depth",
				"trim_pump": "trim", "time_vote": "time", "telegraph": "run_speed"}.get(e.get("command", ""), "")
		"contact_new":
			return "train"
	return ""


static func _hint(id: String, text: String) -> Dictionary:
	return {"id": id, "text": text}
