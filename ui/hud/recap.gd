class_name Recap
extends RefCounted
## Where the patrol stands, for a crew that comes back to it after a week, or a friend who joins at sea.
## It repeats what the boat's instruments, boards and log already say. What to do next is not its business.

const LEAST_AT_SEA_S := 600.0
const LAST_REPORTS := 6


static func page(s: Dictionary) -> Dictionary:
	var clock: Dictionary = s.get("clock", {})
	var words := Library.scenario(Game.session.get("scenario_id", "first_contact"), Game.session.get("date", ""))
	return {"time": "%s, %s. %s at sea." % [Units.date(clock.get("date", words.date)), Units.clock(clock.get("time_of_day_h", 0.0)), Units.duration(clock.get("time_s", 0.0))],
		"orders": words.summary, "boat": ContactLog.page(s).boat, "steering": steering(s), "damage": damage(s),
		"contacts": ContactLog.page(s).contacts.map(func(c: Array) -> Array: return [c[0], c[1], c[2], c[3][0][1], c[3][1][1]]),
		"requests": Requests.page(s).filter(func(r: Array) -> bool: return r[4] == null).map(func(r: Array) -> String: return "%s. %s" % [r[0], r[2]]),
		"reports": ContactLog.entries.slice(-LAST_REPORTS)}


static func write(body: VBoxContainer, seen: Dictionary) -> void:
	body.add_child(Kit.label(seen.time, "PaperNote", true))
	_part(body, "Our orders", [seen.orders])
	_part(body, "The boat", [seen.boat, seen.steering])
	_part(body, "Damage", seen.damage)
	var held := PackedStringArray()
	for c: Array in seen.contacts:
		held.append("%s: %s. %s. Bearing %s. Range: %s." % [c[0], c[1], c[2], c[3], c[4].to_lower()])
	_part(body, "Contacts", held if not held.is_empty() else PackedStringArray(["Nothing is heard or seen."]))
	if not seen.requests.is_empty():
		_part(body, "Requests", seen.requests)
	if seen.reports.is_empty():
		return
	body.add_child(Kit.margin(Kit.label("Last reports", "PaperSubheading"), 0, 10, 0, 0))
	for entry: Array in seen.reports:
		body.add_child(ContactLog.line(entry))


static func _part(body: VBoxContainer, title: String, lines: Array) -> void:
	body.add_child(Kit.margin(Kit.label(title, "PaperSubheading"), 0, 10, 0, 0))
	for text: String in lines:
		body.add_child(Kit.label(text, "PaperBody", true))


## What the helmsman and the planesmen were last told.
static func steering(s: Dictionary) -> String:
	var boat: Dictionary = s.get("boat", {})
	var out := PackedStringArray()
	var route: Dictionary = s.get("route", {})
	if route.get("following", false):
		out.append("following the route on the chart")
	elif boat.get("ordered_heading_deg") != null:
		out.append("steering %s" % Units.bearing(boat.ordered_heading_deg))
	if boat.get("ordered_depth_m") != null and not boat.get("surfaced", false):
		out.append("ordered to %s" % Units.depth(boat.ordered_depth_m))
	out.append("making %s" % Units.speed(snappedf(boat.get("speed_kn", 0.0), 0.5)))
	var text := ", ".join(out)
	if not route.get("following", false) and not route.get("points", []).is_empty():
		text += ". A route is laid on the chart, and nobody is following it"
	return text[0].to_upper() + text.substr(1) + "."


static func damage(s: Dictionary) -> PackedStringArray:
	var state: Dictionary = s.get("damage", {})
	var out := PackedStringArray()
	if state.get("hull", 1.0) < 0.995:
		out.append("The hull is at %d%%." % roundi(state.hull * 100.0))
	out.append_array(DamagePanel.troubles(state))
	return out if not out.is_empty() else PackedStringArray(["All compartments are dry, and everything works."])
