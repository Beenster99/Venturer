class_name Sitrep
extends RefCounted
## What is going on, what is wrong aboard, and the orders that are given most, on one page beside the chart.
## The jobs are faults and shortages in our own boat. What to do about the enemy is never among them.

const SPEEDS := [["stop", "Stop"], ["silent", "Silent"], ["slow", "Slow"], ["half", "Half"], ["full", "Full"]]
const LOW_BATTERY := 0.35
const LOW_AIR := 0.5
const LOW_HP_AIR := 0.45
const HEAVY_T := 4.0
const MOST_JOBS := 5
const WARNED := ["shallow", "shoal_ahead", "noisy", "periscope_exposed"]     ## Warnings that no other line on the page tells of


static func page(s: Dictionary) -> Dictionary:
	return {"going_on": going_on(s), "jobs": jobs(s), "orders": orders(s) if gives_orders() else []}


## The order buttons spare the crew the walk to the station, so only a calm patrol has them. The host's choice holds for all.
static func gives_orders() -> bool:
	return Game.session.get("difficulty", "normal") == "calm"


# --- What is going on ---------------------------------------------------------------------------

static func going_on(s: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	var threat: Dictionary = s.get("threat", {})
	if threat.get("level", "none") != "none" and str(threat.get("summary", "")) != "":
		out.append(_stop(str(threat.summary)))
	for c: Dictionary in _newest(s).slice(0, 3):
		out.append(contact_words(c))
	var running: Array = s.get("weapons", {}).get("running", []).filter(func(t: Dictionary) -> bool: return t.result == "running")
	if not running.is_empty():
		out.append("%s running, fired %s ago." % ["One torpedo" if running.size() == 1 else "%d torpedoes" % running.size(), Units.duration(maxf(s.get("clock", {}).get("time_s", 0.0) - running[0].fired_s, 0.0))])
	var gun: Dictionary = s.get("weapons", {}).get("gun", {})
	if gun.get("manned", false):
		out.append("The gun’s crew is up%s." % (", and firing" if gun.get("firing", false) else ""))
	var canoe := Requests.folboat(s)
	if canoe != "" and s.get("requests", {}).get("folboat", "aboard") != "aboard":
		out.append(canoe)
	if out.is_empty():
		out.append("Nothing is heard or seen.")
	out.append(Recap.steering(s))
	return out


static func _newest(s: Dictionary) -> Array:
	var held: Array = s.get("contacts", []).filter(func(c: Dictionary) -> bool: return c.status not in ["sunk", "lost"])
	held.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.age_s < b.age_s)
	return held


## One line: who she is, where, and how old that is. A range is told only when it is more than a guess.
static func contact_words(c: Dictionary) -> String:
	var out := "%s: %s, bearing %s" % [c.id, c.description if c.get("description", "") != "" else "not identified", Units.bearing(c.bearing_deg)]
	if c.get("range_m") != null and c.get("range_err_m") != null and c.range_err_m < c.range_m * 0.4:
		out += ", about %s" % Units.distance(c.range_m)
	var drift: float = c.get("bearing_rate_dpm", 0.0)
	if c.age_s >= 60.0:
		return out + ", %s ago." % Units.duration(snappedf(c.age_s, 10.0))
	return out + (", bearing steady." if absf(drift) < 0.3 else ", moving %s." % ("right" if drift > 0.0 else "left"))


# --- Jobs aboard --------------------------------------------------------------------------------

## [{text, grave, order: null or [words, command, args]}], the gravest first.
static func jobs(s: Dictionary) -> Array:
	var out: Array = []
	var boat: Dictionary = s.get("boat", {})
	var systems: Dictionary = s.get("systems", {})
	var damage: Dictionary = s.get("damage", {})
	var surfaced: bool = boat.get("surfaced", false)
	var free: bool = damage.get("teams_free", 0) > 0
	for room: Dictionary in damage.get("compartments", []):
		var name := _the(room.name)
		if room.get("fire", 0.0) > 0.0:
			_job(out, 0, "Fire in %s." % name + _hands(room.teams), _party(room.id, room.teams, free))
		if room.leak_tps > 0.0:
			_job(out, 1, "%s is leaking, %.1f tons in it%s." % [_capital(name), room.water_t, " and being pumped" if room.pump else ""] + _hands(room.teams), _party(room.id, room.teams, free))
		if room.water > 0.004 and not (room.pump and room.leak_tps > 0.0) and (room.leak_tps <= 0.0 or room.teams > 0):
			_job(out, 3, "%.1f tons of water in %s%s." % [room.water_t, name, ", being pumped out" if room.pump else ""],
				null if room.pump else ["Pump it out", "bilge_pump", {"compartment": room.id, "on": true}])
		if not room.get("power", true):
			_job(out, 2, "No power in %s." % name, ["Restore it", "breaker", {"compartment": room.id, "on": true}])
	for e: Dictionary in damage.get("equipment", []):
		if e.condition < BoatSection.NOTHING_WRONG:
			_job(out, 4 if e.works else 2, "%s: %s." % [_capital(e.name), "damaged, but working" if e.works else "out of action"] + _hands(e.teams), _party(e.id, e.teams, free))
	if boat.get("depth_m", 0.0) > boat.get("test_depth_m", INF):
		_job(out, 0, "We are at %s, and she was tested to %s." % [Units.depth(boat.depth_m), Units.depth(boat.test_depth_m)], null)
	if systems.get("battery", 1.0) < LOW_BATTERY and not systems.get("charging", false):
		_job(out, 3, "Battery at %d%%, %s left at this speed.%s" % [roundi(systems.battery * 100.0), Units.hours(systems.get("battery_hours", 0.0)), "" if surfaced else " It charges on the surface."],
			["Charge it", "propulsion", {"mode": "diesel_charge"}] if surfaced else null)
	if systems.get("air_quality", 1.0) < LOW_AIR and not surfaced:
		_job(out, 3, "The air is bad in %s. Only the open hatch freshens it." % Units.hours(systems.get("air_hours", 0.0)), null)
	if systems.get("hp_air", 1.0) < LOW_HP_AIR and not systems.get("compressor", false):
		_job(out, 4, "High-pressure air at %d%%. The compressor fills it, and can be heard." % roundi(systems.hp_air * 100.0), ["Run it", "compressor", {"on": true}])
	if systems.get("battery_gas", 0.0) > 0.35 and not systems.get("battery_fans", false):
		_job(out, 3, "There is gas from the battery.", ["Run the fans", "battery_fans", {"on": true}])
	var trim: float = systems.get("trim_error_t", 0.0)
	if absf(trim) > HEAVY_T and not surfaced:
		_job(out, 4, "She is %d tons too %s.%s" % [roundi(absf(trim)), "heavy" if trim > 0.0 else "light", " The sailors are pumping." if systems.get("trim_auto", false) else ""],
			null if systems.get("trim_auto", false) else ["Let the sailors trim", "trim_pump", {"mode": "auto"}])
	for w: Dictionary in s.get("warnings", []):
		if w.id in WARNED:
			var guide := ControlGuide.warning(w.id, s)
			_job(out, 2, "%s. %s" % [guide.title, guide.detail], ["Lower it", "periscope", {"raise": "none"}] if w.id == "periscope_exposed" else null)
	_loading(s, out)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.grave < b.grave)
	return out


const TOO_STEEP := 8.0      ## Degrees of tilt at which loading waits


## Empty tubes with torpedoes to put in them, and one that is half loaded, as one job.
static func _loading(s: Dictionary, out: Array) -> void:
	var weapons: Dictionary = s.get("weapons", {})
	var inside: Array = weapons.get("tubes", []).filter(func(t: Dictionary) -> bool: return t.kind == "internal")
	var empty: Array = inside.filter(func(t: Dictionary) -> bool: return t.state == "empty")
	var busy: Array = inside.filter(func(t: Dictionary) -> bool: return t.state == "loading")
	if int(weapons.get("reloads", 0)) < 1:
		empty = []
	var words := PackedStringArray()
	if not empty.is_empty():
		words.append("%s empty, with %d spare torpedoes." % ["One tube is" if empty.size() == 1 else "%d tubes are" % empty.size(), int(weapons.reloads)])
	var order: Variant = null
	var silent: bool = s.get("systems", {}).get("silent_running", false)
	if not busy.is_empty():
		var stopped := ControlTable.why_stopped(busy[0], s)
		if stopped != "":
			words.append("%s is half loaded. %s" % [busy[0].name, stopped])
		elif not empty.is_empty() or not sailors_load(s):      # The sailors finish the last one without being asked
			words.append(("%s is being loaded. %s" % [busy[0].name, HandWork.ELSEWHERE.get(busy[0].get("stage"), "")]).strip_edges())
	elif not empty.is_empty():
		words.append(why_not_loading(s))
		if not silent:
			order = ["Load %s" % str(empty[0].name).to_lower(), "tube_load", {"tube": empty[0].id}]
	if not words.is_empty():
		_job(out, 5, " ".join(words).strip_edges(), order)


## Whether the sailors load by themselves now.
static func sailors_load(s: Dictionary) -> bool:
	return not s.get("systems", {}).get("silent_running", false) and s.get("crew", {}).get("assist", {}).get("tubes", true)


## Why the sailors would not load an empty tube now, and how a player can. "" if they would.
static func why_not_loading(s: Dictionary) -> String:
	const BY_HAND := "One of you can: start at the tube’s drain, right forward."
	if absf(s.get("boat", {}).get("pitch_deg", 0.0)) >= TOO_STEEP:
		return "Nothing can be loaded until the boat is nearly level."
	if s.get("systems", {}).get("silent_running", false):
		return "The sailors do not load in silent routine. %s It is loud." % BY_HAND
	if not sailors_load(s):
		return "The sailors’ help with the tubes is switched off. " + BY_HAND
	return ""


static func _job(out: Array, grave: int, text: String, order: Variant) -> void:
	out.append({"grave": grave, "text": text, "order": order})


static func _party(target: String, teams: int, free: bool) -> Variant:
	return ["Send a party", "repair", {"target": target, "teams": 1}] if teams == 0 and free else null


static func _hands(teams: int) -> String:
	return "" if teams < 1 else (" A party is at it." if teams == 1 else " %d parties are at it." % teams)


# --- The common orders --------------------------------------------------------------------------

## [[title, [[words, command, args, is so now, possible]]]]. The same orders as at the stations, for whoever holds the chart.
static func orders(s: Dictionary) -> Array:
	var boat: Dictionary = s.get("boat", {})
	var systems: Dictionary = s.get("systems", {})
	var surfaced: bool = boat.get("surfaced", false)
	var heading: float = boat.get("ordered_heading_deg") if boat.get("ordered_heading_deg") != null else boat.get("heading_deg", 0.0)
	var speeds: Array = SPEEDS.map(func(one: Array) -> Array: return [one[1], "telegraph", {"order": one[0]}, boat.get("telegraph", "") == one[0], true])
	var courses: Array = []
	for turn: Array in [["30° port", -30.0], ["10° port", -10.0], ["10° starboard", 10.0], ["30° starboard", 30.0]]:
		courses.append([turn[0], "helm", {"heading_deg": fposmod(heading + turn[1], 360.0)}, false, true])
	var depths: Array = []
	if surfaced:
		depths = [["Dive to periscope depth", "dive", {}, false, true], ["Crash dive", "crash_dive", {}, false, true]]
	else:
		var wanted: Variant = boat.get("ordered_depth_m")
		depths.append(["Surface", "surface", {}, false, true])
		depths.append(["Periscope depth", "periscope_depth", {}, wanted != null and absf(wanted - boat.get("periscope_depth_m", 12.0)) < 0.6, true])
		for metres: float in [24.4, 45.7, 70.1]:
			if metres <= boat.get("test_depth_m", 91.0):
				depths.append([Units.depth(metres), "depth", {"depth_m": metres}, wanted != null and absf(wanted - metres) < 0.6, true])
	var quiet: bool = systems.get("silent_running", false)
	var red: bool = systems.get("lighting", "white") == "red"
	var charging: bool = systems.get("charging", false)
	var routine: Array = [["Silent routine", "silent_running", {"on": not quiet}, quiet, true],
		["Automatic trim", "trim_pump", {"mode": "off" if systems.get("trim_auto", false) else "auto"}, systems.get("trim_auto", false), true],
		["Red light", "lighting", {"mode": "white" if red else "red"}, red, true],
		["Charge", "propulsion", {"mode": "diesel" if charging else "diesel_charge"}, charging, surfaced]]
	var sound: Dictionary = s.get("hydrophone", {})
	var scope: Variant = s.get("periscope", {}).get("raised")
	var watch: Array = [["Hydrophone sweep", "hydrophone_sweep", {"on": not sound.get("auto_sweep", false)}, sound.get("auto_sweep", false), sound.get("works", true)],
		["Lower the periscope", "periscope", {"raise": "none"}, false, scope != null]]
	return [["Speed", speeds], ["Course", courses], ["Depth", depths], ["Routine", routine], ["Watch", watch]]


# --- Written out --------------------------------------------------------------------------------

static func write(body: VBoxContainer, seen: Dictionary, give: Callable) -> void:
	_heading(body, "What is going on", 0)
	for text: String in seen.going_on:
		body.add_child(Kit.label(text, "PaperBody", true))
	_heading(body, "Jobs aboard", 10)
	if seen.jobs.is_empty():
		body.add_child(Kit.label("All is well. Nothing is waiting to be done.", "PaperBody", true))
	for i in mini(seen.jobs.size(), MOST_JOBS):
		var job: Dictionary = seen.jobs[i]
		var words := Kit.label(job.text, "PaperBody", true)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if job.grave < 2:
			words.add_theme_color_override("font_color", VTheme.colour("ink_red"))
		var line := Kit.row(10, [words])
		if job.order != null:
			line.add_child(_button(job.order[0], "Job_%s_%s" % [job.order[1], str(job.order[2].values()[0])], give.bind(job.order[1], job.order[2])))
		body.add_child(line)
	if seen.jobs.size() > MOST_JOBS:
		body.add_child(Kit.label("And %d more, on the damage board." % (seen.jobs.size() - MOST_JOBS), "PaperNote", true))
	if seen.orders.is_empty():
		return
	_heading(body, "Orders", 10)
	for group: Array in seen.orders:
		var title := Kit.label(group[0], "PaperNote")
		title.custom_minimum_size = Vector2(72, 32)
		title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		title.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		var flow := HFlowContainer.new()
		flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		flow.add_theme_constant_override("h_separation", 6)
		flow.add_theme_constant_override("v_separation", 6)
		for one: Array in group[1]:
			var b := _button(one[0], "Give_" + one[0], give.bind(one[1], one[2]))
			b.toggle_mode = true
			b.set_pressed_no_signal(one[3])
			b.disabled = not one[4]
			flow.add_child(b)
		body.add_child(Kit.row(8, [title, flow]))


static func _heading(body: VBoxContainer, text: String, above: int) -> void:
	body.add_child(Kit.margin(Kit.label(text, "PaperSubheading"), 0, above, 0, 0))


static func _button(text: String, node_name: String, action: Callable) -> Button:
	var b := Kit.button(text, "PaperButton", action)
	b.name = node_name.validate_node_name()
	b.add_theme_font_size_override("font_size", VTheme.size(16))
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b


static func _the(name: String) -> String:
	return "the " + name.to_lower()


static func _capital(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1)


static func _stop(text: String) -> String:
	return text if text.ends_with(".") else text + "."
