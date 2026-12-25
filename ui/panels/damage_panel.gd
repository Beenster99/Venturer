class_name DamagePanel
extends BoardPanel
## The damage board: the whole boat in section. Choose a compartment to see what is wrong in it, and to send
## repair parties, pump it, cut its power or shut its doors.

const NOTHING_WRONG := BoatSection.NOTHING_WRONG

var _body: VBoxContainer
var _room := ""
var _doors: Array = []      ## [[from, to], ...] from the boat's data
var _openings: Array = []   ## The same, for archways with no door


func _init() -> void:
	super()
	id = "damage"
	_doors = Library.boat(HandbookPages.boat_id()).get("doors", [])
	_openings = Library.boat(HandbookPages.boat_id()).get("openings", [])


func _ready() -> void:
	var paper := PaperPanel.new(40)
	Kit.full_rect(paper)
	paper.offset_left = 220
	paper.offset_right = -220
	paper.offset_top = 140
	paper.offset_bottom = -Subtitles.strip()
	add_child(paper)
	_body = Kit.column(10)
	paper.add_child(Kit.scroll(_body))
	_room = _worst(Net.snapshot.get("damage", {}))
	update(Net.snapshot)
	_focus_first.call_deferred()


func _focus_first() -> void:
	var first := _body.find_child("Room_" + _room, true, false)
	if first:
		UI.quiet_focus(first as Control)


func help_page() -> String:
	return "boat-damage"


## The compartment to show first: the one in most trouble, or the control room.
func _worst(damage: Dictionary) -> String:
	var best := "control_room"
	var most := 0.0
	for room: Dictionary in damage.get("compartments", []):
		var trouble: float = room.get("fire", 0.0) * 3.0 + room.water + (0.5 if room.leak_tps > 0.0 else 0.0) + room.get("smoke", 0.0) * 0.3
		for e: Dictionary in damage.get("equipment", []):
			if e.compartment == room.id: trouble += (1.0 - e.condition) * 0.3
		if trouble > most + 0.01:
			most = trouble
			best = room.id
	return best


func update(s: Dictionary) -> void:
	var damage: Dictionary = s.get("damage", {})
	var rooms: Array = damage.get("compartments", [])
	var signature := JSON.stringify([_room, roundi(damage.get("hull", 1.0) * 50), damage.get("teams_free"), damage.get("doors"),
		damage.get("equipment", []).map(func(e: Dictionary) -> Array: return [roundi(e.condition * 20), e.works, e.teams, roundi(e.repair * 20.0)]),
		rooms.map(func(c: Dictionary) -> Array: return [roundi(c.water * 40), c.leak_tps > 0.0, c.pump, c.teams, roundi(c.get("fire", 0.0) * 10), roundi(c.get("smoke", 0.0) * 10), c.get("power", true)])])
	if signature != _signature:
		_signature = signature
		keep_focus(_fill.bind(damage, rooms))


func _fill(damage: Dictionary, rooms: Array) -> void:
	Kit.clear(_body)
	var heading := Kit.label("Damage board", "PaperHeading")
	heading.size_flags_horizontal = SIZE_EXPAND_FILL
	_body.add_child(Kit.row(20, [heading, Kit.label("Hull %d%%. %d of %d repair parties free." % [roundi(damage.get("hull", 1.0) * 100), damage.get("teams_free", 0), damage.get("teams_total", 0)], "PaperBody")]))
	var plan := BoatSection.new(HandbookPages.boat_id())
	plan.rooms = rooms
	plan.equipment = damage.get("equipment", [])
	plan.doors = _doors
	plan.openings = _openings
	plan.shut = damage.get("doors", {})
	plan.chosen = _room
	plan.picked.connect(_choose)
	_body.add_child(plan)
	_body.add_child(Kit.margin(_tabs(rooms), 0, 0, 14, 0))
	var left := Kit.column(8)
	var right := Kit.column(6)
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	right.custom_minimum_size.x = 420
	for room: Dictionary in rooms:
		if room.id == _room:
			_fill_room(left, room, damage, rooms)
	_fill_list(right, damage)
	_body.add_child(Kit.margin(Kit.row(48, [left, right]), 0, 8, 0, 0))


## The compartments by name, in the order they lie from bow to stern.
func _tabs(rooms: Array) -> Control:
	var tabs := HFlowContainer.new()
	tabs.add_theme_constant_override("h_separation", 6)
	tabs.add_theme_constant_override("v_separation", 6)
	for room: Dictionary in rooms:
		var tab := Kit.button(room.name, "PaperButton", _choose.bind(room.id))
		tab.name = "Room_" + room.id
		tab.size_flags_horizontal = SIZE_EXPAND_FILL
		tab.toggle_mode = true
		tab.set_pressed_no_signal(room.id == _room)
		tabs.add_child(tab)
	return tabs


func _choose(id_of_room: String) -> void:
	_room = id_of_room
	update(Net.snapshot)


func _fill_room(into: Control, room: Dictionary, damage: Dictionary, rooms: Array) -> void:
	into.add_child(Kit.label(room.name, "PaperSubheading"))
	var trouble: bool = room.leak_tps > 0.0 or room.get("fire", 0.0) > 0.0
	var line := _line("Condition", _state(room))
	if room.water > 0.004 or room.pump:
		line.add_child(_order("Stop pump" if room.pump else "Pump out", "Pump", "bilge_pump", {"compartment": room.id, "on": not room.pump}))
	if trouble or room.teams > 0:
		_add_parties(line, room.id, room.teams)
	into.add_child(line)
	if room.has("power"):
		var power := _line("Power", "On" if room.power else "Off. Nothing electrical works here.")
		power.add_child(_order("Cut power" if room.power else "Restore power", "Power", "breaker", {"compartment": room.id, "on": not room.power}))
		into.add_child(power)
	for pair: Array in _doors:
		if room.id in pair:
			var door := "%s_%s" % pair
			var shut: bool = damage.get("doors", {}).get(door, false)
			var other: String = pair[1] if pair[0] == room.id else pair[0]
			var way := _line("Door to the %s" % _name_of(other, rooms).to_lower(), "Shut" if shut else "Open")
			way.add_child(_order("Open" if shut else "Shut", "Door_" + door, "door", {"door": door, "shut": not shut}))
			into.add_child(way)
	for e: Dictionary in damage.get("equipment", []):
		if e.compartment == room.id:
			var item := _line(e.name, "In good order" if e.condition >= NOTHING_WRONG else "%s, %d%% sound" % ["Working" if e.works else "Out of action", roundi(e.condition * 100)])
			if e.condition < NOTHING_WRONG or e.teams > 0:
				_add_parties(item, e.id, e.teams)
			into.add_child(item)


## Everything wrong anywhere, so that nothing is missed while looking at one compartment.
func _fill_list(into: Control, damage: Dictionary) -> void:
	into.add_child(Kit.label("Reports from the boat", "PaperSubheading"))
	var found := troubles(damage)
	for text in found:
		into.add_child(Kit.label(text, "PaperBody", true))
	if found.is_empty():
		into.add_child(Kit.label("All compartments are dry, and everything works.", "PaperBody", true))
	else:
		into.add_child(Kit.label("Repairs and pumps make noise. Repairs are slower under silent routine and in smoke.", "PaperNote", true))


static func troubles(damage: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for room: Dictionary in damage.get("compartments", []):
		var words := PackedStringArray()
		if _state(room) != "Dry": words.append(_state(room))
		if not room.get("power", true): words.append("No power")
		for e: Dictionary in damage.get("equipment", []):
			if e.compartment == room.id and e.condition < NOTHING_WRONG:
				words.append("%s %s" % [e.name, "damaged" if e.works else "out of action"])
		if not words.is_empty():
			out.append("%s: %s." % [room.name, ", ".join(words).to_lower()])
	return out


static func _state(room: Dictionary) -> String:
	var words := PackedStringArray()
	if room.get("fire", 0.0) > 0.0: words.append("on fire" if room.fire > 0.3 else "small fire")
	if room.get("smoke", 0.0) > 0.05: words.append("thick smoke" if room.smoke > 0.5 else "smoke")
	if room.leak_tps > 0.0: words.append("leaking")
	if room.water > 0.004: words.append("%.1f tons of water" % room.water_t)
	if words.is_empty():
		return "Dry"
	var text := ", ".join(words)
	return text[0].to_upper() + text.substr(1)


func _name_of(room_id: String, rooms: Array) -> String:
	for room: Dictionary in rooms:
		if room.id == room_id: return room.name
	return room_id.capitalize()


func _line(title: String, state: String) -> HBoxContainer:
	var line := Kit.row(10)
	line.custom_minimum_size.y = 40
	var name := Kit.label(title, "PaperNote")
	name.custom_minimum_size.x = 270
	var words := Kit.label(state, "PaperBody", true)
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(name)
	line.add_child(words)
	return line


func _order(text: String, id_name: String, command: String, args: Dictionary) -> Button:
	var b := Kit.button(text, "PaperButton", func() -> void: order(command, args))
	b.name = "Order" + id_name
	b.size_flags_vertical = SIZE_SHRINK_CENTER
	return b


func _add_parties(line: Control, target: String, teams: int) -> void:
	var less := _order("Recall", "Less_" + target, "repair", {"target": target, "teams": maxi(teams - 1, 0)})
	less.disabled = teams == 0
	var count := Kit.label("%d %s" % [teams, "party" if teams == 1 else "parties"], "PaperBody")
	count.custom_minimum_size.x = 90
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count.size_flags_vertical = SIZE_SHRINK_CENTER
	var more := _order("Send", "More_" + target, "repair", {"target": target, "teams": mini(teams + 1, 3)})
	more.disabled = teams >= 3 or Net.snapshot.get("damage", {}).get("teams_free", 0) <= 0
	for part: Control in [less, count, more]:
		line.add_child(part)
