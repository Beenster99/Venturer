class_name ContactLog
extends Control
## The contact log: every ship the crew holds, how each fact is known, how sure it is and how old,
## with the reports as they came in. It records evidence only. What to do about it is the players' business.
## The chart shows it beside the sea; here are the record itself and the latest contact in the corner of the view.

const REPORTS := ["contact_new", "contact_lost", "contact_regained", "contact_identified", "contact_sunk", "torpedo_fired", "torpedo_hit",
	"torpedo_missed", "torpedo_incoming", "spotted", "leak", "surfaced", "dived", "aircraft_sighted", "aircraft_echo", "aircraft_driven_off",
	"propeller_change", "sighting", "wireless", "weather", "wire_scrape", "picked_up", "request_received", "request_news", "shore_light", "folboat"]
const BEHAVIOUR := {"zigzag": "Contact %s is zigzagging.", "closing": "Contact %s is getting closer.", "opening": "Contact %s is drawing away.",
	"stopped": "Contact %s has stopped or nearly stopped.", "attacking": "Contact %s is running in towards us.", "steady": "Contact %s is holding a steady course."}
const KEPT := 60
const SHOWN := 25

static var entries: Array = []             ## [[clock text, report], ...] newest last. Kept while the display is rebuilt.
static var _behaviour: Dictionary = {}     ## What each contact was last logged as doing

var _chip: PanelContainer
var _chip_text: Label


static func start() -> void:
	entries.clear()
	_behaviour.clear()


func _init() -> void:
	Kit.full_rect(self)
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	_chip = PanelContainer.new()
	_chip.theme_type_variation = "Hud"
	_chip.set_anchors_preset(PRESET_BOTTOM_RIGHT)
	_chip.grow_horizontal = GROW_DIRECTION_BEGIN
	_chip.grow_vertical = GROW_DIRECTION_BEGIN
	_chip.offset_right = -40
	_chip.offset_bottom = -44
	_chip.mouse_filter = MOUSE_FILTER_IGNORE
	var line := Kit.row(12)
	_chip_text = Kit.label("")
	line.add_child(_chip_text)
	line.add_child(Kit.key_cap(Settings.key_name("contact_log")))
	_chip.add_child(line)
	add_child(_chip)
	_chip.hide()


## The notice in the corner about the newest contact.
func chip() -> Control:
	return _chip


## Reports from the crew, as they are made.
func add_event(event: Dictionary) -> void:
	var text: String = event.get("text", "")
	if text != "" and (event.type in REPORTS or (event.type == "order_ack" and event.get("command", "") == "observe")):
		_write(text)


func _write(text: String) -> void:
	entries.append([Units.clock(Net.snapshot.get("clock", {}).get("time_of_day_h", 0.0)), text])
	if entries.size() > KEPT:
		entries.pop_front()


func update(s: Dictionary) -> void:
	var held: Array = s.get("contacts", []).filter(func(c: Dictionary) -> bool: return c.status != "sunk")
	for c: Dictionary in held:
		var doing: String = c.get("behaviour", "unknown")
		if c.status == "tracked" and BEHAVIOUR.has(doing) and _behaviour.get(c.id, "") != doing:
			_behaviour[c.id] = doing
			_write(BEHAVIOUR[doing] % c.id)
	held.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.age_s < b.age_s)
	_chip.visible = not held.is_empty() and held[0].status != "lost" and UI.panel == null and Settings.get_value("gameplay/contact_reports")
	if _chip.visible:
		_chip_text.text = "%s: %s, bearing %s" % [held[0].id, _name(held[0]), Units.bearing(held[0].bearing_deg)]


## The page: the boat, each ship and its facts, and as many reports as asked for, newest first.
static func page(s: Dictionary) -> Dictionary:
	var held: Array = s.get("contacts", []).filter(func(c: Dictionary) -> bool: return c.status != "sunk")
	held.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.age_s < b.age_s)
	return {"boat": _boat_words(s), "contacts": held.map(func(c: Dictionary) -> Array: return [c.id, _name(c), _age(c), _facts(c), SimCommands.CATALOGUE.has("report_contact") and "sight" in c.get("sources", [])]), "reports": entries.size()}


static func write(body: VBoxContainer, seen: Dictionary) -> void:
	body.add_child(Kit.label(seen.boat, "PaperBody", true))
	if seen.contacts.is_empty():
		body.add_child(Kit.label("Nothing heard or seen.", "PaperBody"))
	for c: Array in seen.contacts:
		body.add_child(_rule())
		var title := Kit.label("%s   %s" % [c[0], c[1]], "PaperSubheading", true)
		title.size_flags_horizontal = SIZE_EXPAND_FILL
		body.add_child(title)
		body.add_child(Kit.label(c[2], "PaperNote"))
		for fact: Array in c[3]:
			var name := Kit.label(fact[0], "PaperNote")
			name.custom_minimum_size.x = 104
			var words := Kit.label(fact[1], "PaperBody", true)
			words.size_flags_horizontal = SIZE_EXPAND_FILL
			body.add_child(Kit.row(8, [name, words]))
		if c[4]:
			var tell := Kit.button("Report her to base", "PaperButton", func() -> void: Net.send_command("report_contact", {"contact": c[0]}))
			tell.name = "Report_" + str(c[0])
			tell.size_flags_horizontal = SIZE_SHRINK_BEGIN
			body.add_child(tell)
	if entries.is_empty():
		return
	body.add_child(_rule())
	for i in range(entries.size() - 1, maxi(entries.size() - 1 - SHOWN, -1), -1):
		body.add_child(line(entries[i]))


static func line(entry: Array) -> Control:
	var at := Kit.label(entry[0], "Typed")
	at.custom_minimum_size.x = 74
	at.size_flags_vertical = SIZE_SHRINK_BEGIN
	var words := Kit.label(entry[1], "Typed", true)
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	return Kit.row(6, [at, words])


static func _rule() -> HSeparator:
	var rule := HSeparator.new()
	rule.theme_type_variation = "PaperLine"
	return rule


static func _name(c: Dictionary) -> String:
	return c.description if c.get("description", "") != "" else "Not identified"


static func _age(c: Dictionary) -> String:
	var sources: Array = c.get("sources", [])
	var how := "Seen" if "sight" in sources else ("Found by radar" if "radar" in sources and not "sound" in sources else "Heard")
	if c.status == "lost":
		return "Lost. %s %s ago" % [how, Units.duration(c.age_s)]
	if c.age_s < 10.0:
		var change: String = {"louder": ", getting louder", "fainter": ", getting fainter"}.get(c.get("trend", ""), "")
		return "%s now%s" % [how, change]
	return "%s %s ago" % [how, Units.duration(snappedf(c.age_s, 10.0))]


## Each fact with its margin of error, so a guess never looks like a measurement.
static func _facts(c: Dictionary) -> Array:
	var out: Array = []
	var drift: float = c.get("bearing_rate_dpm", 0.0)
	var moving := ", steady" if absf(drift) < 0.3 else ", moving %s" % ("right" if drift > 0.0 else "left")
	out.append(["Bearing", "%s, give or take %d°%s" % [Units.bearing(c.bearing_deg), maxi(roundi(c.get("bearing_err_deg", 0.0)), 1), moving]])
	if c.get("range_m") != null and c.get("range_err_m") != null and c.range_err_m < c.range_m:
		out.append(["Range", _between(c.range_m, c.range_err_m)])
	else:
		out.append(["Range", "Not known"])
	if c.get("course_deg") != null and c.get("course_err_deg", 180.0) < 60.0:
		out.append(["Course", "About %s, give or take %d°" % [Units.bearing(c.course_deg), roundi(c.course_err_deg)]])
	else:
		out.append(["Course", "Not known"])
	if c.get("speed_kn") != null and c.get("speed_err_kn", 99.0) < 6.0:
		out.append(["Speed", "About %d knots, give or take %d" % [roundi(c.speed_kn), maxi(roundi(c.speed_err_kn), 1)]])
	else:
		out.append(["Speed", "Not known"])
	var matches := PackedStringArray()
	for m: Dictionary in c.get("matches", []).slice(0, 2):
		var name := HandbookPages.ship_name(m.ship_id).split(", ")
		matches.append(name[0] if name.size() < 2 else "%s (%s)" % [name[0], name[1]])
	if not matches.is_empty():
		out.append(["Could be", " or ".join(matches)])
	return out


static func _between(middle: float, error: float) -> String:
	var low := Units.distance(maxf(middle - error, 100.0))
	var high := Units.distance(middle + error)
	return "About " + high if low == high else "Between %s and %s" % [low.get_slice(" ", 0), high]


static func _boat_words(s: Dictionary) -> String:
	var boat: Dictionary = s.get("boat", {})
	var words := PackedStringArray(["Surfaced." if boat.get("surfaced", false) else "At %s." % Units.depth(boat.get("depth_m", 0.0))])
	for fact: Dictionary in s.get("evidence", {}).get("facts", []):
		if fact.id in ["asdic", "charges"] and fact.value > s.clock.time_s:
			continue  # Before the patrol began
		if fact.id in ["battery", "air", "noise", "tubes", "light", "asdic", "charges", "torpedo"]:
			words.append(fact.text)
	return " ".join(words)
