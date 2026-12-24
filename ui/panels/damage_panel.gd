class_name DamagePanel
extends BoardPanel
## The damage board: the whole boat in section. Choose a compartment to see what is wrong in it, and to send
## repair parties, pump it, cut its power or shut its doors.

const NOTHING_WRONG := 0.995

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
	paper.offset_bottom = -110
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
	var plan := Plan.new()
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


## The boat in section, bow at the left. Water fills each compartment as far as it is flooded.
class Plan extends Control:
	signal picked(room_id: String)

	const TOWER := "conning_tower"

	var rooms: Array = []
	var equipment: Array = []
	var doors: Array = []
	var openings: Array = []
	var shut: Dictionary = {}
	var chosen := ""

	func _init() -> void:
		custom_minimum_size.y = 190
		mouse_default_cursor_shape = CURSOR_POINTING_HAND

	## Each compartment's place, with the conning tower standing on the control room.
	func boxes() -> Dictionary:
		var out := {}
		var hull := rooms.filter(func(r: Dictionary) -> bool: return r.id != TOWER)
		var w := (size.x - 40.0) / maxi(hull.size(), 1)
		for i in hull.size():
			var taper := 1.0 - 0.42 * pow(absf((i + 0.5) / hull.size() * 2.0 - 1.0), 3.0)
			var h := 104.0 * taper
			out[hull[i].id] = Rect2(20 + i * w, 122 - h * 0.5, w, h)
		if out.has("control_room"):
			var under: Rect2 = out.control_room
			out[TOWER] = Rect2(under.get_center().x - w * 0.2, under.position.y - 56, w * 0.4, 56)
		return out

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var places := boxes()
			for id: String in places:
				if (places[id] as Rect2).has_point(event.position):
					picked.emit(id)

	func _draw() -> void:
		var ink := VTheme.colour("ink")
		var red := VTheme.colour("ink_red")
		var water := Color(VTheme.colour("info").darkened(0.25), 0.8)
		var places := boxes()
		for room: Dictionary in rooms:
			if not places.has(room.id):
				continue
			var box: Rect2 = places[room.id]
			draw_rect(box, Color(ink, 0.16 if room.id == chosen else 0.05))
			if not room.get("power", true):
				_hatch(box, Color(ink, 0.35), 14.0)
			if room.water > 0.0:
				var h := box.size.y * clampf(room.water, 0.04, 1.0)
				draw_rect(Rect2(box.position.x, box.end.y - h, box.size.x, h), water)
			if room.get("smoke", 0.0) > 0.05:
				draw_rect(Rect2(box.position, Vector2(box.size.x, box.size.y * clampf(room.smoke, 0.15, 1.0))), Color(ink, 0.38))
			if room.get("fire", 0.0) > 0.0:
				_flames(box, red, room.fire)
			draw_rect(box, red if room.leak_tps > 0.0 or room.get("fire", 0.0) > 0.0 else ink, false, 3.0 if room.leak_tps > 0.0 else 1.4)
			_marks(box, room, ink, red)
		for pair: Array in doors + openings:
			if places.has(pair[0]) and places.has(pair[1]):
				_door(places[pair[0]], places[pair[1]], shut.get("%s_%s" % pair, false), ink)

	## A shut door is a solid bar. An open one is a gap in the bulkhead.
	func _door(a: Rect2, b: Rect2, is_shut: bool, ink: Color) -> void:
		var upright := absf(a.get_center().x - b.get_center().x) > 4.0
		var at := Vector2(maxf(a.position.x, b.position.x), 128) if upright else Vector2(a.get_center().x, maxf(a.position.y, b.position.y))
		var half := Vector2(0, 17) if upright else Vector2(17, 0)
		if is_shut:
			draw_line(at - half, at + half, ink, 8.0)
		else:
			draw_line(at - half, at + half, VTheme.colour("paper"), 5.0)

	## One dot for each thing in the compartment that is damaged, solid when it has stopped working, and a cross for each repair party.
	func _marks(box: Rect2, room: Dictionary, ink: Color, red: Color) -> void:
		var x := box.position.x + 14.0
		for e: Dictionary in equipment:
			if e.compartment == room.id and e.condition < NOTHING_WRONG:
				draw_circle(Vector2(x, box.position.y + 14), 5.5, red, not e.works, -1.0 if not e.works else 2.0, true)
				x += 17.0
		var parties: int = room.teams
		for e: Dictionary in equipment:
			if e.compartment == room.id: parties += e.teams
		for i in parties:
			var at := Vector2(box.end.x - 15 - i * 18, box.position.y + 14)
			draw_line(at - Vector2(5, 0), at + Vector2(5, 0), ink, 3.0)
			draw_line(at - Vector2(0, 5), at + Vector2(0, 5), ink, 3.0)

	func _hatch(box: Rect2, colour: Color, gap: float) -> void:
		var x := box.position.x - box.size.y
		while x < box.end.x:
			var a := Vector2(x, box.end.y)
			var b := Vector2(x + box.size.y, box.position.y)
			if a.x < box.position.x: a = Vector2(box.position.x, box.end.y - (box.position.x - a.x))
			if b.x > box.end.x: b = Vector2(box.end.x, box.position.y + (b.x - box.end.x))
			draw_line(a, b, colour, 1.2, true)
			x += gap

	func _flames(box: Rect2, red: Color, strength: float) -> void:
		var count := maxi(2, roundi(strength * box.size.x / 22.0))
		var w := box.size.x / count
		for i in count:
			var h := box.size.y * lerpf(0.25, 0.75, strength) * (0.75 + 0.25 * sin(i * 2.4))
			var left := box.position.x + i * w
			draw_colored_polygon([Vector2(left + w * 0.1, box.end.y), Vector2(left + w * 0.35, box.end.y - h * 0.5), Vector2(left + w * 0.5, box.end.y - h),
				Vector2(left + w * 0.72, box.end.y - h * 0.45), Vector2(left + w * 0.9, box.end.y)], Color(red, 0.75))
