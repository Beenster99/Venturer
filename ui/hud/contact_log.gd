class_name ContactLog
extends Control
## The contact log: every ship the crew holds, how each fact is known, how sure it is and how old,
## with the reports as they came in. It records evidence only. What to do about it is the players' business.

const REPORTS := ["contact_new", "contact_lost", "contact_regained", "contact_identified", "contact_sunk", "torpedo_fired", "torpedo_hit",
	"torpedo_missed", "torpedo_incoming", "spotted", "leak", "surfaced", "dived", "aircraft_sighted", "aircraft_echo", "aircraft_driven_off"]
const BEHAVIOUR := {"zigzag": "Contact %s is zigzagging.", "closing": "Contact %s is getting closer.", "opening": "Contact %s is drawing away.",
	"stopped": "Contact %s has stopped or nearly stopped.", "attacking": "Contact %s is running in towards us.", "steady": "Contact %s is holding a steady course."}
const KEPT := 60

static var entries: Array = []             ## [[clock text, report], ...] newest last. Kept while the display is rebuilt.
static var _behaviour: Dictionary = {}     ## What each contact was last logged as doing

var _chip: PanelContainer
var _chip_text: Label
var _paper: PaperPanel
var _body: VBoxContainer
var _open := false
var _signature := ""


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
	_paper = PaperPanel.new(36)
	_paper.set_anchors_preset(PRESET_RIGHT_WIDE)
	_paper.offset_left = -820
	_paper.offset_right = -40
	_paper.offset_top = 140
	_paper.offset_bottom = -132  # Leaves the subtitles clear
	_paper.mouse_filter = MOUSE_FILTER_IGNORE
	_body = Kit.column(8)
	_body.clip_contents = true
	_paper.add_child(_body)
	add_child(_paper)
	_paper.hide()


func is_open() -> bool:
	return _open


func toggle() -> void:
	_open = not _open
	_paper.visible = _open
	_signature = ""
	UI.sound("page")
	if _open:
		update(Net.snapshot)
		Kit.appear(_paper, 0.15)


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
	_chip.visible = not held.is_empty() and held[0].status != "lost" and not _open and UI.panel == null and Settings.get_value("gameplay/contact_reports")
	if _chip.visible:
		_chip_text.text = "%s: %s, bearing %s" % [held[0].id, _name(held[0]).to_lower(), Units.bearing(held[0].bearing_deg)]
	if _open:
		var lines := held.slice(0, 3).map(func(c: Dictionary) -> Array: return [c.id, _name(c), _age(c), _facts(c)])
		var signature := JSON.stringify([lines, _boat_words(s), entries.size()])
		if signature != _signature:
			_signature = signature
			_fill(lines, _boat_words(s))


func _fill(contacts: Array, boat: String) -> void:
	Kit.clear(_body)
	_body.add_child(Kit.label("Contact log", "PaperHeading"))
	_body.add_child(Kit.label(boat, "PaperBody", true))
	if contacts.is_empty():
		_body.add_child(Kit.label("Nothing heard or seen.", "PaperBody"))
	for c: Array in contacts:
		_body.add_child(_rule())
		var title := Kit.label("%s   %s" % [c[0], c[1]], "PaperSubheading")
		title.size_flags_horizontal = SIZE_EXPAND_FILL
		_body.add_child(Kit.row(12, [title, Kit.label(c[2], "PaperNote")]))
		for fact: Array in c[3]:
			var name := Kit.label(fact[0], "PaperNote")
			name.custom_minimum_size.x = 120
			var words := Kit.label(fact[1], "PaperBody", true)
			words.size_flags_horizontal = SIZE_EXPAND_FILL
			_body.add_child(Kit.row(8, [name, words]))
	_body.add_child(_rule())
	var room := 13 if contacts.size() < 2 else (6 if contacts.size() == 2 else 1)
	for i in range(entries.size() - 1, maxi(entries.size() - 1 - room, -1), -1):
		var at := Kit.label(entries[i][0], "Typed")
		at.custom_minimum_size.x = 90
		var words := Kit.label(entries[i][1], "Typed", true)
		words.size_flags_horizontal = SIZE_EXPAND_FILL
		_body.add_child(Kit.row(6, [at, words]))


func _rule() -> HSeparator:
	var rule := HSeparator.new()
	rule.theme_type_variation = "PaperLine"
	return rule


func _name(c: Dictionary) -> String:
	return c.description if c.get("description", "") != "" else "Not identified"


func _age(c: Dictionary) -> String:
	var sources: Array = c.get("sources", [])
	var how := "Seen" if "sight" in sources else ("Found by radar" if "radar" in sources and not "sound" in sources else "Heard")
	if c.status == "lost":
		return "Lost. %s %s ago" % [how, Units.duration(c.age_s)]
	if c.age_s < 10.0:
		var change: String = {"louder": ", getting louder", "fainter": ", getting fainter"}.get(c.get("trend", ""), "")
		return "%s now%s" % [how, change]
	return "%s %s ago" % [how, Units.duration(snappedf(c.age_s, 10.0))]


## Each fact with its margin of error, so a guess never looks like a measurement.
func _facts(c: Dictionary) -> Array:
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


func _between(middle: float, error: float) -> String:
	var low := Units.distance(maxf(middle - error, 100.0))
	var high := Units.distance(middle + error)
	return "About " + high if low == high else "Between %s and %s" % [low.get_slice(" ", 0), high]


func _boat_words(s: Dictionary) -> String:
	var boat: Dictionary = s.get("boat", {})
	var words := PackedStringArray(["Surfaced." if boat.get("surfaced", false) else "At %s." % Units.depth(boat.get("depth_m", 0.0))])
	for fact: Dictionary in s.get("evidence", {}).get("facts", []):
		if fact.id in ["asdic", "charges"] and fact.value > s.clock.time_s:
			continue  # Before the patrol began
		if fact.id in ["battery", "air", "noise", "tubes", "light", "asdic", "charges", "torpedo"]:
			words.append(fact.text)
	return " ".join(words)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or UI.is_blocking() or event.is_echo():
		return
	if event.is_action_pressed("contact_log") or (_open and UI.panel == null and event.is_action_pressed("menu")):
		toggle()
		get_viewport().set_input_as_handled()
