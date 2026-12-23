class_name DecisionBoard
extends Control
## The boat's state, what is known about the contact, and the case for and against attacking,
## defending, running and hiding. It never says which to choose; the crew can mark their choice.

const OPTIONS := ["attack", "defend", "run", "hide"]
const TITLES := {"attack": "Attack", "defend": "Defend", "run": "Run", "hide": "Hide"}
const OUTLOOK := {"good": ["Looks good", "good"], "fair": ["Could work", "caution"], "poor": ["Looks poor", "danger"]}

var _chip: PanelContainer
var _chip_text: Label
var _panel: PanelContainer
var _body: VBoxContainer
var _open := false
var _pick := 0
var _signature := ""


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
	line.add_child(Kit.key_cap(Settings.key_name("decision_summary")))
	_chip.add_child(line)
	add_child(_chip)
	_chip.hide()
	_panel = PanelContainer.new()
	_panel.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	_panel.grow_vertical = GROW_DIRECTION_BEGIN
	_panel.offset_left = 120
	_panel.offset_right = -120
	_panel.offset_bottom = -40
	_panel.mouse_filter = MOUSE_FILTER_IGNORE
	_panel.add_theme_stylebox_override("panel", VTheme.box(VTheme.colour("night", 0.93), VTheme.colour("line", 0.6), [1, 1, 1, 1], [30, 22, 30, 22], 2))
	_body = Kit.column(16)
	_panel.add_child(_body)
	add_child(_panel)
	_panel.hide()


func is_open() -> bool:
	return _open


func update(snapshot: Dictionary) -> void:
	var decision: Dictionary = snapshot.get("decision", {})
	var contact := _contact(snapshot)
	var active: bool = decision.get("active", false)
	_chip.visible = active and not _open and Settings.get_value("gameplay/decision_summary") == "contact" and Settings.get_value("gameplay/hint_level") != "off"
	if _chip.visible:
		_chip_text.text = _chip_line(contact, decision)
	if _open:
		var signature := JSON.stringify([decision, contact.get("description"), contact.get("behaviour"), roundi(contact.get("bearing_deg", 0.0) / 2.0),
			roundi(contact.get("range_m", 0.0) / 100.0), roundi(snapshot.get("systems", {}).get("battery", 0.0) * 100.0), roundi(snapshot.get("boat", {}).get("depth_m", 0.0)),
			roundi(snapshot.get("noise", {}).get("level", 0.0) * 20.0), snapshot.get("weapons", {}).get("tubes", []).map(func(t: Dictionary) -> String: return t.state), _pick])
		if signature != _signature:
			_signature = signature
			_fill(snapshot, decision, contact)


func _contact(snapshot: Dictionary) -> Dictionary:
	var wanted: Variant = snapshot.get("decision", {}).get("contact", null)
	for c: Dictionary in snapshot.get("contacts", []):
		if wanted != null and c.id == wanted:
			return c
	return {}


func _chip_line(contact: Dictionary, decision: Dictionary) -> String:
	if decision.get("stance") != null and TITLES.has(decision.stance):
		return "Crew’s choice: %s" % TITLES[decision.stance].to_lower()
	if contact.is_empty():
		return "Attack, defend, run or hide?"
	return "%s, bearing %s. Your choice?" % [_describe(contact), Units.bearing(contact.get("bearing_deg", 0.0))]


func _describe(contact: Dictionary) -> String:
	var words: String = contact.get("description", "")
	return words if words != "" else "Contact " + str(contact.get("id", ""))


func toggle() -> void:
	_open = not _open
	_panel.visible = _open
	_signature = ""
	UI.sound("page")
	if _open:
		update(Net.snapshot)
		Kit.appear(_panel, 0.15)


func _fill(s: Dictionary, decision: Dictionary, contact: Dictionary) -> void:
	Kit.clear(_body)
	_body.add_child(_boat_line(s))
	_body.add_child(HSeparator.new())
	_body.add_child(_contact_line(s, contact))
	if decision.get("active", false):
		_body.add_child(HSeparator.new())
		_body.add_child(_choices(decision))
	# Shrink back to the content, upwards from the bottom edge
	_panel.set_deferred("offset_top", _panel.offset_bottom)


func _figure(title: String, value: String, note := "", kind := "bone") -> Control:
	var col := Kit.column(0)
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	col.add_child(Kit.label(title, "Small"))
	var v := Kit.label(value, "Subheading")
	v.add_theme_color_override("font_color", VTheme.colour(kind))
	col.add_child(v)
	if note != "":
		col.add_child(Kit.label(note, "Small", true))
	return col


func _boat_line(s: Dictionary) -> Control:
	var boat: Dictionary = s.get("boat", {})
	var systems: Dictionary = s.get("systems", {})
	var noise: Dictionary = s.get("noise", {})
	var battery: float = systems.get("battery", 0.0)
	var air: float = systems.get("air_quality", 1.0)
	var tubes: Array = s.get("weapons", {}).get("tubes", [])
	var ready := tubes.filter(func(t: Dictionary) -> bool: return t.state in ["ready", "loaded"]).size()
	var causes: Array = noise.get("causes", [])
	var charging: bool = systems.get("charging", false)
	var line := Kit.row(24)
	line.add_child(_figure("Battery", "%d%%" % roundi(battery * 100), "Charging" if charging else "%s at this speed" % Units.hours(systems.get("battery_hours", 0.0)), "danger" if battery < 0.2 else ("caution" if battery < 0.4 else "bone")))
	line.add_child(_figure("Air", "%d%%" % roundi(air * 100), "Good for %s" % Units.hours(systems.get("air_hours", 0.0)), "danger" if air < 0.25 else ("caution" if air < 0.5 else "bone")))
	line.add_child(_figure("Depth", "Surfaced" if boat.get("surfaced", false) else Units.depth(boat.get("depth_m", 0.0)), "Tested to %s" % Units.depth(boat.get("test_depth_m", 91.4)), "danger" if boat.get("depth_m", 0.0) > boat.get("test_depth_m", 91.4) else "bone"))
	line.add_child(_figure("Torpedoes", "%d in tubes" % ready, "%d spare" % s.get("weapons", {}).get("reloads", 0), "caution" if ready == 0 else "bone"))
	line.add_child(_figure("Our noise", String(noise.get("label", "")).capitalize(), "Hard to hear from far off" if noise.get("label", "") in ["silent", "quiet"] or causes.is_empty() else String(causes[0].text), {"loud": "danger", "noticeable": "caution"}.get(noise.get("label", ""), "bone")))
	return line


func _contact_line(s: Dictionary, c: Dictionary) -> Control:
	if c.is_empty():
		return Kit.label("No contacts. The hydrophone and the periscope are how you find them.", "Quiet", true)
	var line := Kit.row(24)
	var matches := PackedStringArray()
	for m: Dictionary in c.get("matches", []).slice(0, 2):
		matches.append(HandbookPages.ship_name(m.ship_id))
	line.add_child(_figure("Contact " + str(c.id), _describe(c), "Could be " + " or ".join(matches) if not matches.is_empty() else "Not identified"))
	var heading: float = s.get("boat", {}).get("heading_deg", 0.0)
	line.add_child(_figure("Bearing", Units.bearing(c.bearing_deg), Units.relative(c.bearing_deg - heading).capitalize()))
	var has_range: bool = c.get("range_m") != null and c.get("range_err_m") != null and c.range_err_m < c.range_m
	line.add_child(_figure("Range", _range_words(c) if has_range else "Not known", "Judged from what we have heard and seen" if has_range else "Keep listening, or take a look"))
	var speed_known: bool = c.get("speed_kn") != null and c.get("speed_err_kn", 99.0) < 6.0
	line.add_child(_figure("Speed", "About %d knots" % roundi(c.speed_kn) if speed_known else "Not known", ""))
	line.add_child(_figure("Doing", {"unknown": "Not clear", "steady": "Holding course", "zigzag": "Zigzagging", "closing": "Coming closer", "opening": "Moving away", "stopped": "Stopped, maybe listening", "attacking": "Attacking us"}.get(c.get("behaviour", "unknown"), "Not clear"),
		{"louder": "Getting louder", "fainter": "Getting fainter", "steady": "Steady sound"}.get(c.get("trend", ""), ""), "danger" if c.get("behaviour", "") == "attacking" else "bone"))
	return line


func _range_words(c: Dictionary) -> String:
	var low := Units.distance(maxf(c.range_m - c.range_err_m, 100.0))
	var high := Units.distance(c.range_m + c.range_err_m)
	return "About " + high if low == high else "%s to %s" % [low.get_slice(" ", 0), high]


func _choices(decision: Dictionary) -> Control:
	var line := Kit.row(16)
	for i in OPTIONS.size():
		var id: String = OPTIONS[i]
		var option: Dictionary = decision.get("options", {}).get(id, {})
		var chosen: bool = decision.get("stance") == id
		var card := PanelContainer.new()
		card.mouse_filter = MOUSE_FILTER_IGNORE
		card.size_flags_horizontal = SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", VTheme.box(VTheme.colour("steel_raised", 0.9 if i == _pick else 0.45), VTheme.colour("brass" if i == _pick else "line", 1.0 if i == _pick else 0.5), [2, 2, 2, 2], [18, 14, 18, 14], 2))
		var col := Kit.column(6)
		var head := Kit.row(10)
		head.add_child(Kit.key_cap(str(i + 1)))
		var title := Kit.label(TITLES[id], "Subheading")
		title.size_flags_horizontal = SIZE_EXPAND_FILL
		head.add_child(title)
		if chosen:
			var mark := Kit.label("Chosen", "Strong")
			mark.add_theme_color_override("font_color", VTheme.colour("brass"))
			head.add_child(mark)
		col.add_child(head)
		if OUTLOOK.has(option.get("outlook", "")):
			var outlook := Kit.label(OUTLOOK[option.outlook][0], "Strong")
			outlook.add_theme_color_override("font_color", VTheme.colour(OUTLOOK[option.outlook][1]))
			col.add_child(outlook)
		for text: String in option.get("for", []).slice(0, 3):
			col.add_child(_point("+", text, "good"))
		for text: String in option.get("against", []).slice(0, 3):
			col.add_child(_point("–", text, "caution"))
		card.add_child(col)
		line.add_child(card)
	return line


func _point(sign: String, text: String, kind: String) -> Control:
	var mark := Kit.label(sign, "Strong")
	mark.add_theme_color_override("font_color", VTheme.colour(kind))
	mark.custom_minimum_size.x = 14
	mark.size_flags_vertical = SIZE_SHRINK_BEGIN
	var words := Kit.label(text, "Quiet", true)
	words.add_theme_color_override("font_color", VTheme.colour("bone", 0.92))
	return Kit.row(8, [mark, words])


func _choose(index: int) -> void:
	if Net.snapshot.get("decision", {}).get("active", false):
		_pick = index
		UI.sound("stamp")
		Net.send_command("stance", {"choice": OPTIONS[index]})


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or UI.is_blocking() or event.is_echo():
		return
	if event.is_action_pressed("decision_summary"):
		toggle()
	elif not _open or not event.is_pressed():
		return
	elif event is InputEventKey and event.physical_keycode >= KEY_1 and event.physical_keycode <= KEY_4:
		_choose(event.physical_keycode - KEY_1)
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
		_pick = posmod(_pick + (1 if event.is_action_pressed("ui_right") else -1), 4)
		update(Net.snapshot)
	elif event.is_action_pressed("ui_accept"):
		_choose(_pick)
	elif event.is_action_pressed("menu") or event.is_action_pressed("ui_cancel"):
		toggle()
	else:
		return
	get_viewport().set_input_as_handled()
