class_name DamagePanel
extends BoardPanel
## The damage board: every compartment and every broken thing, with repair parties and pumps to send.

var _body: VBoxContainer


func _init() -> void:
	super()
	id = "damage"


func _ready() -> void:
	var paper := PaperPanel.new(44)
	Kit.full_rect(paper)
	paper.offset_left = 300
	paper.offset_right = -300
	paper.offset_top = 140
	paper.offset_bottom = -110
	add_child(paper)
	_body = Kit.column(10)
	paper.add_child(Kit.scroll(_body))
	update(Net.snapshot)
	_focus_first.call_deferred()


func _focus_first() -> void:
	var first := _body.find_child("Order*", true, false)
	if first:
		UI.quiet_focus(first as Control)


func help_page() -> String:
	return "boat-damage"


func update(s: Dictionary) -> void:
	var damage: Dictionary = s.get("damage", {})
	var rooms: Array = damage.get("compartments", [])
	var broken: Array = damage.get("equipment", []).filter(func(e: Dictionary) -> bool: return e.condition < 0.995)
	var signature := JSON.stringify([roundi(damage.get("hull", 1.0) * 50), damage.get("teams_free"), broken.map(func(e: Dictionary) -> Array: return [e.id, roundi(e.condition * 20), e.works, e.teams, roundi(e.repair * 20.0)]),
		rooms.map(func(c: Dictionary) -> Array: return [roundi(c.water * 40), c.leak_tps > 0.0, c.pump, c.teams])])
	if signature != _signature:
		_signature = signature
		keep_focus(_fill.bind(damage, rooms, broken))


func _fill(damage: Dictionary, rooms: Array, broken: Array) -> void:
	Kit.clear(_body)
	_body.add_child(Kit.label("Damage board", "PaperHeading"))
	_body.add_child(Kit.label("Hull %d%%. %d of %d repair parties free." % [roundi(damage.get("hull", 1.0) * 100), damage.get("teams_free", 0), damage.get("teams_total", 0)], "PaperBody"))
	var plan := Plan.new()
	plan.rooms = rooms
	_body.add_child(plan)
	for room: Dictionary in rooms:
		if room.leak_tps > 0.0 or room.water > 0.004 or room.teams > 0 or room.pump:
			var state := PackedStringArray()
			if room.leak_tps > 0.0: state.append("leaking")
			if room.water > 0.004: state.append("%.1f tons of water" % room.water_t)
			_body.add_child(_line(room.name, ", ".join(state).capitalize() if not state.is_empty() else "Dry", room.id, room.teams, room.leak_tps > 0.0 or room.teams > 0, room.pump, room.water > 0.004 or room.pump))
	for e: Dictionary in broken:
		_body.add_child(_line(e.name, "%s, %d%% sound" % ["Working" if e.works else "Out of action", roundi(e.condition * 100)], e.id, e.teams, true, false, false))
	if broken.is_empty() and not rooms.any(func(c: Dictionary) -> bool: return c.leak_tps > 0.0 or c.water > 0.004):
		_body.add_child(Kit.label("All compartments are dry.", "PaperBody"))
	else:
		_body.add_child(Kit.label("Repairs and pumps make noise. Under silent routine, repairs are slower.", "PaperNote", true))
	# Everything that still works, so the crew can see what they have left
	var sound: Array = Net.snapshot.get("damage", {}).get("equipment", []).filter(func(e: Dictionary) -> bool: return e.condition >= 0.995)
	if not sound.is_empty():
		_body.add_child(Kit.margin(Kit.label("In good order", "PaperSubheading"), 0, 14, 0, 0))
		var grid := GridContainer.new()
		grid.columns = 3
		grid.add_theme_constant_override("h_separation", 24)
		grid.add_theme_constant_override("v_separation", 8)
		for e: Dictionary in sound:
			var name := Kit.label(e.name, "PaperBody")
			name.size_flags_horizontal = SIZE_EXPAND_FILL
			grid.add_child(name)
		_body.add_child(grid)


func _line(title: String, state: String, target: String, teams: int, repairable: bool, pumping: bool, can_pump: bool) -> Control:
	var line := Kit.row(12)
	var words := Kit.column(0)
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.add_child(Kit.label(title, "PaperSubheading"))
	words.add_child(Kit.label(state, "PaperNote"))
	line.add_child(words)
	if can_pump:
		var pump := Kit.button("Stop pump" if pumping else "Pump out", "PaperButton", func() -> void: order("bilge_pump", {"compartment": target, "on": not pumping}))
		pump.name = "OrderPump_" + target
		pump.size_flags_vertical = SIZE_SHRINK_CENTER
		line.add_child(pump)
	if repairable:
		var less := Kit.button("Recall", "PaperButton", func() -> void: order("repair", {"target": target, "teams": maxi(teams - 1, 0)}))
		less.name = "OrderLess_" + target
		less.disabled = teams == 0
		var count := Kit.label("%d %s" % [teams, "party" if teams == 1 else "parties"], "PaperBody")
		count.custom_minimum_size.x = 100
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var more := Kit.button("Send", "PaperButton", func() -> void: order("repair", {"target": target, "teams": mini(teams + 1, 3)}))
		more.name = "OrderMore_" + target
		more.disabled = teams >= 3 or Net.snapshot.get("damage", {}).get("teams_free", 0) <= 0
		for part: Control in [less, count, more]:
			part.size_flags_vertical = SIZE_SHRINK_CENTER
			line.add_child(part)
	return line


## The boat in section, each compartment filled as far as it is flooded.
class Plan extends Control:
	var rooms: Array = []
	func _init() -> void:
		custom_minimum_size.y = 150
		mouse_filter = MOUSE_FILTER_IGNORE
	func _draw() -> void:
		if rooms.is_empty():
			return
		var ink := VTheme.colour("ink")
		var font := VTheme.font("sans_narrow")
		var fs := VTheme.size(16)
		var w := (size.x - 40.0) / rooms.size()
		for i in rooms.size():
			var room: Dictionary = rooms[i]
			# Bow at the left, tapering at both ends
			var end := 1.0 - 0.42 * pow(absf((i + 0.5) / rooms.size() * 2.0 - 1.0), 3.0)
			var h := 92.0 * end
			var box := Rect2(20 + i * w, 58 - h * 0.5, w, h)
			var level: float = clampf(room.water * 1.0, 0.0, 1.0)
			draw_rect(box, Color(ink, 0.05))
			if level > 0.0:
				draw_rect(Rect2(box.position.x, box.end.y - h * maxf(level, 0.04), w, h * maxf(level, 0.04)), Color(VTheme.colour("info").darkened(0.25), 0.8))
			draw_rect(box, VTheme.colour("ink_red") if room.leak_tps > 0.0 else ink, false, 3.0 if room.leak_tps > 0.0 else 1.4)
			var tw := font.get_string_size(room.name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string(font, Vector2(box.get_center().x - tw * 0.5, 132), room.name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
