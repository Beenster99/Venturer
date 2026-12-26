class_name ChartPanel
extends BoardPanel
## The aided chart. It always knows where the boat is; everything about the enemy is drawn only as
## well as the crew knows it. The crew lays its own route, point by point, sees what each leg would
## cost, and may have the helmsman follow it. The game never suggests a route.
## Everyone can open it from anywhere in the boat, and it shows the same as it does at the table.

const MOST_POINTS := 12
const ZOOMS := [2000.0, 4000.0, 8000.0, 16000.0, 32000.0]   ## Metres from the centre to the edge

var _zoom := 2
var _centre := Vector2.ZERO         ## Metres east and north
var _follow := true
var _sheet: Sheet
var _side: VBoxContainer
var _cursor: Variant = null         ## Metres, where the player points
var _drag := false
var _dragged := 0.0
var _points: Array = []             ## The route, in metres. Shared by the whole crew through the simulation.
var _held := -1                     ## The point being dragged
var _held_from := Vector2.ZERO      ## Where it lay, which is how the others know it
var _page := "contacts"             ## What the side of the sheet shows
var _tabs: Dictionary = {}
var _hold_until := 0                ## Our own change stands until the simulation has answered
var _asked := ""                    ## The speed just ordered here, until the simulation has answered
var _asked_until := 0
var _mode := "motor"                ## What the sums assume
var _mode_chosen := false           ## The player is trying another way to travel than the present one
var _plan: RoutePlan
var _picture := "chart"
var _names: Dictionary = {}
var _boat := BoatPicture.new()
var _boat_holder: Control
var _listening := ListeningPicture.new()


func _init(page := "route") -> void:
	super()
	id = "chart"
	_page = page
	_plan = RoutePlan.new(HandbookPages.boat_id())
	_mode = _present_mode(Net.snapshot.get("boat", {}))


func _ready() -> void:
	var paper := PaperPanel.new(0)
	Kit.full_rect(paper)
	paper.offset_left = 96
	paper.offset_right = -96
	paper.offset_top = 140
	paper.offset_bottom = -Subtitles.strip()
	add_child(paper)
	var line := Kit.row(0)
	paper.add_child(line)
	_sheet = Sheet.new()
	_sheet.panel = self
	_sheet.clip_contents = true
	_sheet.focus_mode = FOCUS_ALL
	_sheet.gui_input.connect(_on_chart_input)
	_sheet.mouse_exited.connect(func() -> void: _cursor = null)
	line.add_child(Kit.fill(_make_pictures()))
	_side = Kit.column(8)
	var heads := HFlowContainer.new()
	heads.add_theme_constant_override("h_separation", 10)
	heads.add_theme_constant_override("v_separation", 8)
	var pages := [["situation", "Situation"], ["contacts", "Contact log"], ["route", "Route"], ["requests", "Requests"]]
	if _page == "recap":
		pages.push_front(["recap", "Where we are"])
	for one: Array in pages:
		var tab := Kit.button(one[1], "PaperButton", _turn_to.bind(one[0]))
		tab.name = "Page_" + one[0]
		tab.toggle_mode = true
		_tabs[one[0]] = tab
		heads.add_child(tab)
	var holder := Kit.margin(Kit.column(14, [heads, Kit.scroll(Kit.fill(Kit.margin(_side, 0, 0, 16, 0)))]), 26, 22, 10, 18)
	holder.custom_minimum_size.x = 610
	line.add_child(holder)
	(_tabs["requests"] as Button).visible = not Requests.at_sea(Net.snapshot).is_empty()
	_turn_to(_page)
	home = _sheet
	UI.quiet_focus.call_deferred(_sheet)


## The chart, the boat and the hydrophone's picture take turns on the left of the sheet, with their names above.
func _make_pictures() -> Control:
	var names := Kit.row(10)
	for one: Array in [["chart", "Chart"], ["boat", "The boat"], ["listening", "Listening"]]:
		var tab := Kit.button(one[1], "PaperButton", show_picture.bind(one[0]))
		tab.name = "Picture_" + one[0]
		tab.toggle_mode = true
		names.add_child(tab)
		_names[one[0]] = tab
	_boat.board_wanted.connect(func(board: String) -> void: UI.open_from_map.call_deferred(board))
	_listening.trained.connect(func(bearing: float) -> void: order("hydrophone_train", {"bearing_deg": bearing}))
	_boat_holder = Kit.margin(_boat, 24, 10, 24, 20)
	var stack := Kit.column(0, [Kit.margin(names, 24, 18, 0, 12)])
	for picture: Control in [_sheet, _boat_holder, _listening]:
		stack.add_child(Kit.fill(picture))
	show_picture("chart")
	return stack


func show_picture(which: String) -> void:
	_picture = which
	for one: String in _names:
		(_names[one] as Button).set_pressed_no_signal(one == which)
	_sheet.visible = which == "chart"
	_boat_holder.visible = which == "boat"
	_listening.visible = which == "listening"
	if is_inside_tree():
		_show_now.call_deferred()


func _show_now() -> void:
	_boat.update(Net.snapshot)
	_listening.update(Net.snapshot)


func help_page() -> String:
	return {"boat": "situation", "listening": "station-hydrophone"}.get(_picture, "situation" if _page == "situation" else "station-chart")


func _turn_to(page: String) -> void:
	_page = page
	for one: String in _tabs:
		(_tabs[one] as Button).set_pressed_no_signal(one == page)
	_signature = ""
	update(Net.snapshot)


func span() -> float:
	return ZOOMS[_zoom]


func centre() -> Vector2:
	return _centre


func cursor() -> Variant:
	return _cursor


func points() -> Array:
	return _points


func plan() -> RoutePlan:
	return _plan


func update(s: Dictionary) -> void:
	if _held < 0 and Time.get_ticks_msec() > _hold_until:
		_points = s.get("route", {}).get("points", []).map(func(p: Array) -> Vector2: return Vector2(p[0], p[1]))
	var boat: Dictionary = s.get("boat", {})
	if _follow:
		_centre = Vector2(boat.get("x_m", 0.0), boat.get("y_m", 0.0))
	_sheet.queue_redraw()
	_boat.update(s)
	_listening.update(s)
	_fill_side(s)


func _fill_side(s: Dictionary) -> void:
	if _page == "recap":
		if _signature == "":      # As it was on coming aboard; the other pages keep up with the patrol
			_signature = "recap"
			Kit.clear(_side)
			Recap.write(_side, Recap.page(s))
		return
	(_tabs["requests"] as Button).visible = not Requests.at_sea(s).is_empty()
	if _page == "requests":
		var asked := Requests.page(s)
		var canoe := Requests.folboat(s)
		var now := JSON.stringify([asked, canoe])
		if now != _signature:
			_signature = now
			keep_focus(func() -> void:
				Kit.clear(_side)
				if canoe != "": _side.add_child(Kit.label(canoe, "PaperBody", true))
				Requests.write(_side, asked))
		return
	var told := Sitrep.page(s)
	(_tabs.situation as Button).text = "Situation" if told.jobs.is_empty() or _page == "situation" else "Situation (%d)" % told.jobs.size()
	if _page == "situation":
		var marked := JSON.stringify(told)
		if marked != _signature:
			_signature = marked
			keep_focus(func() -> void:
				Kit.clear(_side)
				Sitrep.write(_side, told, order))
		return
	if _page == "contacts":
		var seen := ContactLog.page(s)
		var shown := JSON.stringify([seen, ContactLog.entries.back() if not ContactLog.entries.is_empty() else []])
		if shown != _signature:
			_signature = shown
			keep_focus(func() -> void:
				Kit.clear(_side)
				ContactLog.write(_side, seen))
		return
	var boat: Dictionary = s.get("boat", {})
	var aids: String = Settings.shared_value("gameplay/navigation_aids")
	var facts: Array = [["Course", Units.bearing(boat.get("heading_deg", 0.0))], ["Speed", _speed_words(boat)],
		["Depth", Units.depth(boat.get("depth_m", 0.0))], ["Water under us", Units.depth(maxf(boat.get("under_keel_m", 0.0), 0.0))]]
	var here := Vector2(boat.get("x_m", 0.0), boat.get("y_m", 0.0))
	facts.append(["Patrol area", "We are in it" if here.length() <= HintRules.PATROL_AREA_M else "%s, bearing %s" % [_miles(here.length() - HintRules.PATROL_AREA_M), Units.bearing(rad_to_deg(atan2(-here.x, -here.y)))]])
	if not _mode_chosen:
		_mode = _present_mode(boat)
	var speed := _planned_kn(boat)
	var trip: Array = []
	if _cursor != null and _points.is_empty():
		var away: Vector2 = _cursor - here
		trip = [["Course to steer", Units.bearing(rad_to_deg(atan2(away.x, away.y)))], ["Distance", _miles(away.length())]]
	var legs: Array = []
	var totals: Array = []
	if not _points.is_empty():
		legs = _leg_rows(s, here, aids == "full")
		if aids == "full":
			totals = _totals(s, here)
	var following: bool = s.get("route", {}).get("following", false)
	var contacts: Array = s.get("contacts", []).filter(func(c: Dictionary) -> bool: return c.status != "sunk")
	var sea: Dictionary = s.get("sea", {})
	if sea.has("barometer_hpa"):
		facts.append(["Barometer", "%d, %s" % [roundi(sea.barometer_hpa), sea.barometer_trend]])
	var signals: Array = sea.get("signals", []).slice(-3)
	signals.reverse()
	var signature := JSON.stringify([signals.map(func(m: Dictionary) -> String: return m.id), facts, trip, legs, totals, following, _telegraph(boat), snappedf(speed, 0.1), _mode, contacts.map(func(c: Dictionary) -> Array: return [c.id, c.description, c.status, roundi(c.bearing_deg)]), Settings.using_pad])
	if signature == _signature:
		return
	_signature = signature
	keep_focus(_write_side.bind(facts, trip, legs, totals, following, contacts, aids == "full", signals))


func _write_side(facts: Array, trip: Array, legs: Array, totals: Array, following: bool, contacts: Array, sums: bool, signals: Array) -> void:
	Kit.clear(_side)
	for fact: Array in facts:
		_side.add_child(_fact(fact[0], fact[1]))
	if not trip.is_empty():
		_side.add_child(Kit.margin(Kit.label("To this point", "PaperSubheading"), 0, 12, 0, 0))
		for fact: Array in trip:
			_side.add_child(_fact(fact[0], fact[1]))
	if not legs.is_empty():
		_write_route(legs, totals, following, sums)
	if contacts.is_empty():
		var traffic: String = Library.scenario(Game.session.get("scenario_id", ""), Game.session.get("date", "")).get("known", {}).get("traffic", "")
		if traffic != "" and legs.is_empty() and signals.is_empty():
			_side.add_child(Kit.margin(Kit.label("What the staff believes", "PaperSubheading"), 0, 12, 0, 0))
			_side.add_child(Kit.label(traffic, "PaperBody", true))
	if not signals.is_empty():
		_side.add_child(Kit.margin(Kit.label("Signals received", "PaperSubheading"), 0, 12, 0, 0))
		for message: Dictionary in signals:
			_side.add_child(Kit.label(message.text, "PaperBody", true))
	_side.add_child(Kit.margin(Kit.label(_how_to(), "PaperNote", true), 0, 14, 0, 0))


func _how_to() -> String:
	var shade := " The shaded areas show where each contact could be." if not Net.snapshot.get("contacts", []).is_empty() else ""
	if Settings.using_pad:
		return "Lay points on the chart to plan a route. Move the cross with the left stick. %s adds a point and %s removes one. The D-pad zooms in and out." % [FooterHints.menu_key("ui_accept"), Settings.key_name("decline")] + shade
	return "Lay points on the chart to plan a route. Click to add a point, drag to move it, right-click to remove it." + (" Drag the sea to move the chart. The wheel zooms." if _points.is_empty() else "") + shade


func _write_route(legs: Array, totals: Array, following: bool, sums: bool) -> void:
	_side.add_child(Kit.margin(Kit.label("Our route", "PaperSubheading"), 0, 12, 0, 0))
	if sums:
		_side.add_child(_stepper("Speed", "PlanSpeed", _order_words(Net.snapshot.get("boat", {})), _order_speed))
		_side.add_child(_stepper("Travel", "PlanDepth", RoutePlan.MODES[_mode], func(step: int) -> void:
			_mode = RoutePlan.MODES.keys()[wrapi(RoutePlan.MODES.keys().find(_mode) + step, 0, 3)]
			_mode_chosen = true))
	var table := GridContainer.new()
	table.columns = legs[0].size()
	table.add_theme_constant_override("h_separation", 14)
	for row: Array in legs:
		for i in row.size():
			var cell := Kit.label(row[i], "PaperNote" if row == legs[0] else "PaperBody")
			cell.size_flags_horizontal = SIZE_EXPAND_FILL
			if i > 0: cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			table.add_child(cell)
	_side.add_child(table)
	for fact: Array in totals:
		_side.add_child(_fact(fact[0], fact[1]))
	var follow := Kit.button("Stop following" if following else "Follow this route", "PaperButton", func() -> void: order("route_follow", {"on": not following}))
	follow.name = "OrderFollow"
	var clear := Kit.button("Clear", "PaperButton", func() -> void:
		_points = []
		_send())
	clear.name = "OrderClear"
	_side.add_child(Kit.margin(Kit.row(10, [follow, clear]), 0, 6, 0, 0))


## The heading row, then one row for each leg.
func _leg_rows(s: Dictionary, here: Vector2, sums: bool) -> Array:
	var systems: Dictionary = s.get("systems", {})
	var out: Array = [["Leg", "Course", "Distance", "Arrive", "Battery" if _mode == "motor" else "Fuel"] if sums else ["Leg", "Course", "Distance"]]
	var n := 0
	var knots := _planned_kn(s.get("boat", {}))
	for leg: Dictionary in _plan.legs(here, _points, "", _mode, systems.get("battery", 1.0), systems.get("air_quality", 1.0), knots):
		n += 1
		var row: Array = [str(n), Units.bearing(leg.course_deg), _miles(leg.metres)]
		if sums and knots < LEAST_WAY_KN:
			row.append_array(["–", "–"])
		elif sums:
			row.append(Units.clock(s.get("clock", {}).get("time_of_day_h", 0.0) + leg.hours))
			row.append(_share(leg.battery if _mode == "motor" else leg.fuel))
		out.append(row)
	return out


func _totals(s: Dictionary, here: Vector2) -> Array:
	var systems: Dictionary = s.get("systems", {})
	var least := RoutePlan.shallowest(_sheet.terrain(), here, _points)
	var water: Array = ["Least water on the way", Units.depth(least) if least > 0.0 else "None. It crosses land"]
	var knots := _planned_kn(s.get("boat", {}))
	if knots < LEAST_WAY_KN:
		return [["Whole route", "No time to give while she is ordered to stop" if knots > -LEAST_WAY_KN else "No time to give while she goes astern"], water]
	var last: Dictionary = _plan.legs(here, _points, "", _mode, systems.get("battery", 1.0), systems.get("air_quality", 1.0), knots).back()
	var out: Array = [["Whole route", Units.duration(last.hours * 3600.0)],
		["Battery at the end", "%d%%" % roundi(last.battery_left * 100.0) if last.battery_left > 0.0 else "Runs out on the way"]]
	if _mode == "motor":
		out.append(["Air at the end", "%d%%" % roundi(last.air_left * 100.0) if last.air_left > 0.0 else "Runs out on the way"])
	out.append(water)
	return out


# --- Her speed ----------------------------------------------------------------------------------
# There is one speed: what the telegraph stands at. The arrows here ring it, like the levers at the helm.

const LEAST_WAY_KN := 0.1
const STEADY_KN := 0.3             ## Closer than this to what was ordered, she has got there


static func _present_mode(boat: Dictionary) -> String:
	if not boat.get("surfaced", false):
		return "motor"
	return boat.propulsion if boat.get("propulsion", "") in ["diesel", "diesel_charge"] else "diesel"


func _telegraph(boat: Dictionary) -> String:
	var now: String = boat.get("telegraph", "stop")
	if _asked == now or Time.get_ticks_msec() >= _asked_until:
		_asked = ""      # Answered. From here on anybody may ring something else
	return now if _asked == "" else _asked


## One press, one step. It stops at the ends, so that nobody rings from full ahead to stop by going on one too far.
func _order_speed(step: int) -> void:
	var now := _telegraph(Net.snapshot.get("boat", {}))
	var next: String = RoutePlan.SPEEDS[clampi(RoutePlan.SPEEDS.find(now) + step, 0, RoutePlan.SPEEDS.size() - 1)]
	if next == now:
		return
	_asked = next
	_asked_until = Time.get_ticks_msec() + 700
	order("telegraph", {"order": next})


## The speed the telegraph means, as she is now if the sums are for the way she travels now.
func _planned_kn(boat: Dictionary) -> float:
	var asked := _telegraph(boat)
	if asked == boat.get("telegraph", "stop") and _mode == _present_mode(boat) and boat.has("ordered_speed_kn"):
		return boat.ordered_speed_kn
	return _plan.speed(asked, _mode)


func _order_words(boat: Dictionary) -> String:
	var asked := _telegraph(boat)
	return ControlTable.TELEGRAPH_NAMES[asked] + ("" if asked == "stop" else ", " + Units.speed(absf(_planned_kn(boat))))


## What she makes now, and what she is on her way to.
func _speed_words(boat: Dictionary) -> String:
	var now: float = boat.get("speed_kn", 0.0)
	var wanted: float = boat.get("ordered_speed_kn", _plan.speed(boat.get("telegraph", "stop"), _present_mode(boat)))
	var words := Units.speed(absf(now)) + (" astern" if now < -STEADY_KN else "")
	if absf(wanted - now) < STEADY_KN or boat.get("aground", false) or boat.get("bottomed", false):
		return words
	if absf(wanted) < LEAST_WAY_KN:
		return words + ", slowing to a stop"
	if wanted * now < 0.0 and absf(now) >= STEADY_KN:
		return words + (", going astern" if wanted < 0.0 else ", going ahead")
	return "%s, %s to %s" % [words, "slowing" if absf(wanted) < absf(now) else "gathering way", Units.speed(absf(wanted))]


static func _share(share: float) -> String:
	return "%d%%" % roundi(share * 100.0) if share >= 0.01 else ("%.1f%%" % (share * 100.0) if share >= 0.001 else "under 0.1%")


static func _miles(metres: float) -> String:
	return Units.distance(metres) if metres < 9000.0 else "%.1f miles" % (metres / 1852.0)


func _stepper(title: String, id_name: String, value: String, change: Callable) -> Control:
	var name := Kit.label(title, "PaperNote")
	name.size_flags_horizontal = SIZE_EXPAND_FILL
	var words := Kit.label(value, "PaperBody")
	words.custom_minimum_size.x = 210
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var ends: Array = []
	for step: int in [-1, 1]:
		var b := Kit.button("‹" if step < 0 else "›", "PaperButton", func() -> void:
			change.call(step)
			_fill_side(Net.snapshot))
		b.name = "%s%d" % [id_name, step + 1]
		ends.append(b)
	return Kit.row(6, [name, ends[0], words, ends[1]])


## One point changed. Only that point is sent, so two people can work on the route at once.
func _send_change(command: String, args: Dictionary) -> void:
	if not SimCommands.CATALOGUE.has(command):
		_send()
		return
	_hold_until = Time.get_ticks_msec() + 700
	order(command, args)
	_sheet.queue_redraw()
	_fill_side(Net.snapshot)


## The whole route anew.
func _send() -> void:
	var flat: Array = []
	for p: Vector2 in _points:
		flat.append_array([p.x, p.y])
	_hold_until = Time.get_ticks_msec() + 700
	order("route_set", {"points": flat})
	_sheet.queue_redraw()
	_fill_side(Net.snapshot)


func _add_point(at: Vector2) -> void:
	if _points.size() >= MOST_POINTS:
		UI.notice("The route is full. Remove a point first.")
		return
	_points = _points + [at]
	UI.sound("tick")
	if _page != "route": _turn_to("route")
	_send_change("route_add", {"x": at.x, "y": at.y})


func _remove_point(index: int) -> void:
	if index < 0:
		return
	var gone: Vector2 = _points[index]
	_points = _points.duplicate()
	_points.remove_at(index)
	UI.sound("back")
	_send_change("route_remove", {"x": gone.x, "y": gone.y})


## The route point under this place on the chart, or -1.
func _point_at(sea: Vector2) -> int:
	var best := -1
	var reach := 22.0 / _sheet.scale_px()
	for i in _points.size():
		if sea.distance_to(_points[i]) < reach:
			reach = sea.distance_to(_points[i])
			best = i
	return best


func _fact(title: String, value: String) -> Control:
	var name := Kit.label(title, "PaperNote")
	name.size_flags_horizontal = SIZE_EXPAND_FILL
	var v := Kit.label(value, "PaperBody")
	return Kit.row(8, [name, v])


func _zoom_by(step: int) -> void:
	var next := clampi(_zoom + step, 0, ZOOMS.size() - 1)
	if next != _zoom:
		_zoom = next
		UI.sound("tick")
		_sheet.queue_redraw()


func _on_chart_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_cursor = _sheet.to_sea(event.position)
		if _held >= 0:
			_points[_held] = _cursor
		elif _drag:
			_dragged += event.relative.length()
			if _dragged > 8.0:
				_follow = false
				_centre -= Vector2(event.relative.x, -event.relative.y) / _sheet.scale_px()
		_sheet.queue_redraw()
	elif event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				if event.pressed:
					_held = _point_at(_sheet.to_sea(event.position))
					_drag = _held < 0
					if _held >= 0: _held_from = _points[_held]
					_dragged = 0.0
				elif _held >= 0:
					var put: Vector2 = _points[_held]
					_held = -1
					if put.distance_to(_held_from) > 1.0:
						_send_change("route_move", {"x": _held_from.x, "y": _held_from.y, "to_x": put.x, "to_y": put.y})
				elif _drag:
					_drag = false
					if _dragged <= 8.0:
						_add_point(_sheet.to_sea(event.position))
			MOUSE_BUTTON_RIGHT:
				if event.pressed: _remove_point(_point_at(_sheet.to_sea(event.position)))
			MOUSE_BUTTON_WHEEL_UP:
				if event.pressed: _zoom_by(-1)
			MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed: _zoom_by(1)
	elif event.is_action_pressed("ui_accept") and _cursor != null:
		_add_point(_cursor)
	elif event.is_action_pressed("decline"):
		_remove_point(_point_at(_cursor) if _cursor != null and _point_at(_cursor) >= 0 else _points.size() - 1)
	elif event.is_action_pressed("control_increase"):
		_zoom_by(-1)
	elif event.is_action_pressed("control_decrease"):
		_zoom_by(1)
	elif event is InputEventJoypadMotion:
		pass  # The stick moves the cross, so it must not move the focus as well
	else:
		return
	_sheet.accept_event()


func _process(delta: float) -> void:
	if not _sheet.has_focus():
		return
	var push := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	if push.length() > 0.2:
		var at: Vector2 = _cursor if _cursor != null else _centre
		_cursor = at + Vector2(push.x, -push.y) * span() * delta
		_sheet.queue_redraw()


## The drawing itself.
class Sheet extends Control:
	var panel: ChartPanel
	var _terrain: SimTerrain
	var _sea: ImageTexture
	var _sea_key := ""
	var _sea_rect := Rect2()
	var _job := -1                         ## The survey being worked out, as a worker task
	var _made: Dictionary = {}
	const MARK_REACH_M := 14000.0
	const MARK_NAMES := {"battery": "Battery", "coastal_battery": "Battery", "signal_station": "Signal station", "lighthouse": "Lighthouse", "watch_tower": "Watch tower"}
	var _shore := PackedVector2Array()     ## The shoreline as pairs of points, metres east and north

	func scale_px() -> float:
		return minf(size.x, size.y) * 0.5 / panel.span()

	func to_px(sea: Vector2) -> Vector2:
		var d := (sea - panel.centre()) * scale_px()
		return size * 0.5 + Vector2(d.x, -d.y)

	func to_sea(px: Vector2) -> Vector2:
		var d := (px - size * 0.5) / scale_px()
		return panel.centre() + Vector2(d.x, -d.y)

	## The sea bed from the same terrain the rules use, redrawn when the view has moved far enough.
	func terrain() -> SimTerrain:
		if _terrain == null:
			_terrain = SimTerrain.create(Game.session.get("scenario_id", "first_contact"), int(Game.session.get("seed", 0)))
		return _terrain

	## Working out a coast takes a fifth of a second, so it is done off to one side while the old picture stays up.
	func _shade_sea() -> void:
		var reach := size / scale_px()
		var step := panel.span() * 0.25
		var home := (panel.centre() / step).round() * step
		var key := "%s|%s|%s" % [home, reach, VTheme.colour("paper")]
		if key == _sea_key or _job >= 0:
			return
		_sea_key = key
		var ground := terrain()
		var area := Rect2(home - reach * 0.7, reach * 1.4)
		# Rocks and inlets are small, so a chart with a coast is sampled more finely
		var wide := 320 if ground.has_coast() else 150
		var n := Vector2i(wide, maxi(2, int(wide * reach.y / reach.x)))
		var deep: float = Library.boat(HandbookPages.boat_id()).test_depth_m
		var blue := VTheme.colour("info").darkened(0.2)
		var land := VTheme.colour("ink_soft").lerp(VTheme.colour("brass"), 0.35)
		_job = WorkerThreadPool.add_task(func() -> void: _made = _survey(ground, area, n, deep, blue, land))
		set_process(true)

	func _process(_delta: float) -> void:
		if _job >= 0 and WorkerThreadPool.is_task_completed(_job):
			WorkerThreadPool.wait_for_task_completion(_job)
			_job = -1
			_sea = ImageTexture.create_from_image(_made.image)
			_shore = _made.shore
			_sea_rect = _made.area
			queue_redraw()

	func _exit_tree() -> void:
		if _job >= 0:
			WorkerThreadPool.wait_for_task_completion(_job)
			_job = -1

	static func _survey(ground: SimTerrain, area: Rect2, n: Vector2i, deep: float, blue: Color, land: Color) -> Dictionary:
		var image := Image.create(n.x, n.y, false, Image.FORMAT_RGBA8)
		var levels := PackedFloat32Array()     ## Above the sea is positive
		levels.resize(n.x * n.y)
		for y in n.y:
			for x in n.x:
				var at := Vector2(area.position.x + area.size.x * (x + 0.5) / n.x, area.end.y - area.size.y * (y + 0.5) / n.y)
				var depth := ground.depth_m(at.x, at.y)
				if ground.has_coast() and depth <= 0.0:
					var high := ground.land_m(at.x, at.y)
					levels[y * n.x + x] = maxf(high, 0.1)
					image.set_pixel(x, y, Color(land, 0.42 if high < 150.0 else (0.52 if high < 500.0 else 0.62)))
					continue
				levels[y * n.x + x] = -depth
				# Printed charts tint shoal water, where a submarine cannot hide.
				image.set_pixel(x, y, Color(blue, 0.62 if depth < 30.0 else (0.40 if depth < 60.0 else (0.20 if depth < deep else 0.0))))
		return {"image": image, "area": area, "shore": _trace(levels, n, area) if ground.has_coast() else PackedVector2Array()}

	## The line where the ground meets the sea, found square by square between the sampled points.
	static func _trace(levels: PackedFloat32Array, n: Vector2i, area: Rect2) -> PackedVector2Array:
		var out := PackedVector2Array()
		var cell := Vector2(area.size.x / n.x, area.size.y / n.y)
		var origin := Vector2(area.position.x + cell.x * 0.5, area.end.y - cell.y * 0.5)
		for y in n.y - 1:
			for x in n.x - 1:
				var i := y * n.x + x
				var ring := [levels[i], levels[i + 1], levels[i + n.x + 1], levels[i + n.x]]
				var spots := [Vector2(x, y), Vector2(x + 1, y), Vector2(x + 1, y + 1), Vector2(x, y + 1)]
				var cuts: Array[Vector2] = []
				for side in 4:
					var one: float = ring[side]
					var two: float = ring[(side + 1) % 4]
					if (one > 0.0) != (two > 0.0):
						# Land climbs steeply and the sea bed gently, so only the last few metres count
						var share := clampf(inverse_lerp(clampf(one, -8.0, 8.0), clampf(two, -8.0, 8.0), 0.0), 0.05, 0.95)
						var at: Vector2 = (spots[side] as Vector2).lerp(spots[(side + 1) % 4], share)
						cuts.append(origin + Vector2(at.x * cell.x, -at.y * cell.y))
				for pair in floori(cuts.size() / 2.0):
					out.append(cuts[pair * 2])
					out.append(cuts[pair * 2 + 1])
		return out

	func _draw() -> void:
		if size.x < 10.0:
			return
		var ink := VTheme.colour("ink")
		var soft := VTheme.colour("ink_soft")
		var red := VTheme.colour("ink_red")
		var font := VTheme.font("sans_medium")
		var book := VTheme.font("book_italic")
		var fs := VTheme.size(17)
		_shade_sea()
		var a := to_px(Vector2(_sea_rect.position.x, _sea_rect.end.y))
		if _sea:
			draw_texture_rect(_sea, Rect2(a, _sea_rect.size * scale_px()), false)
		if not _shore.is_empty():
			draw_set_transform(size * 0.5 - Vector2(panel.centre().x, -panel.centre().y) * scale_px(), 0.0, Vector2(scale_px(), -scale_px()))
			draw_multiline(_shore, Color(ink, 0.75), 1.6 / scale_px())
			draw_set_transform(Vector2.ZERO)
		# Soundings on a grid that keeps its place as the chart moves
		var gap := panel.span() / 3.0
		var from := (to_sea(Vector2(0, size.y)) / gap).floor()
		var to := (to_sea(Vector2(size.x, 0)) / gap).ceil()
		for gx in range(int(from.x), int(to.x) + 1):
			draw_line(to_px(Vector2(gx * gap, from.y * gap)), to_px(Vector2(gx * gap, to.y * gap)), Color(soft, 0.13), 1.0)
			for gy in range(int(from.y), int(to.y) + 1):
				if gx == int(from.x):
					draw_line(to_px(Vector2(from.x * gap, gy * gap)), to_px(Vector2(to.x * gap, gy * gap)), Color(soft, 0.13), 1.0)
				var at := Vector2(gx + 0.5, gy + 0.5) * gap
				if _terrain.depth_m(at.x, at.y) > 0.0:
					draw_string(book, to_px(at), Units.depth(_terrain.depth_m(at.x, at.y)).get_slice(" ", 0), HORIZONTAL_ALIGNMENT_LEFT, -1, fs - 2, Color(soft, 0.65))
		var s: Dictionary = Net.snapshot
		var boat: Dictionary = s.get("boat", {})
		var here := Vector2(boat.get("x_m", 0.0), boat.get("y_m", 0.0))
		_draw_patrol_area(soft, book, fs)
		_draw_reports(s, here, red, ink, book, font, fs)
		_draw_marks(s, ink, book, fs)
		TrackPlate.line_on(self, to_px, Color(ink, 0.6), fs - 2, panel.span() <= 8000.0)
		_draw_route(here, s.get("route", {}).get("following", false), red, font, fs)
		_draw_torpedoes(s, red, ink, book, fs)
		for c: Dictionary in s.get("contacts", []):
			_draw_contact(c, here, red if c.get("behaviour", "") == "attacking" else ink, font, fs)
		# Our boat: position, course and where she will be
		var p := to_px(here)
		var heading := deg_to_rad(boat.get("heading_deg", 0.0))
		var dir := Vector2(sin(heading), -cos(heading))
		var ahead := here + Vector2(sin(heading), cos(heading)) * float(boat.get("speed_kn", 0.0)) * 0.514444 * 600.0
		draw_dashed_line(p, to_px(ahead), ink, 1.6, 6.0)
		var side := dir.orthogonal()
		draw_colored_polygon([p + dir * 18, p + dir * 7 + side * 5, p - dir * 15 + side * 4, p - dir * 18, p - dir * 15 - side * 4, p + dir * 7 - side * 5], ink)
		if boat.get("ordered_heading_deg") != null and absf(wrapf(boat.ordered_heading_deg - boat.heading_deg, -180, 180)) > 2.0:
			var want := deg_to_rad(boat.ordered_heading_deg)
			draw_line(p, p + Vector2(sin(want), -cos(want)) * 90.0, Color(red, 0.8), 2.0, true)
		if panel.cursor() != null:
			var q := to_px(panel.cursor())
			draw_dashed_line(p if panel.points().is_empty() else to_px(panel.points().back()), q, Color(red, 0.4), 1.2, 5.0)
			draw_line(q - Vector2(9, 0), q + Vector2(9, 0), red, 1.6)
			draw_line(q - Vector2(0, 9), q + Vector2(0, 9), red, 1.6)
		_draw_scale(ink, font, fs)

	## The water our orders name.
	func _draw_patrol_area(ink: Color, book: Font, fs: int) -> void:
		var middle := to_px(Vector2.ZERO)
		var radius := HintRules.PATROL_AREA_M * scale_px()
		var steps := 72
		for i in steps:
			draw_arc(middle, radius, TAU * i / steps, TAU * (i + 0.55) / steps, 6, Color(ink, 0.6), 1.6, true)
		draw_string(book, middle + Vector2(-60, -radius + fs * 1.5), "Patrol area", HORIZONTAL_ALIGNMENT_CENTER, 120, fs, Color(ink, 0.9))

	## Bearings somebody has taken of things ashore, in thin pencil from where the boat was at the time.
	## Where they cross there is a small drawing of the thing, in a broken ring as wide as the doubt.
	func _draw_marks(s: Dictionary, ink: Color, book: Font, fs: int) -> void:
		for mark: Dictionary in s.get("sea", {}).get("marks", []):
			for line: Array in mark_lines(mark):
				var from := to_px(line[0])
				var to := to_px(line[1])
				draw_circle(from, 2.6, Color(ink, 0.55), true, -1, true)
				draw_line(from, to, Color(ink, 0.4), 1.1, true)
			var name: String = MARK_NAMES.get(mark.kind, str(mark.kind).replace("_", " ").capitalize())
			if mark.get("place") == null:
				if mark.get("lines", []).is_empty():
					continue
				# One bearing gives no distance, so the name stands along the line and not at its end
				var line: Array = mark_lines(mark)[-1]
				var start := to_px(line[0])
				_pencil(book, start + (to_px(line[1]) - start).limit_length(size.y * 0.15) + Vector2(8, -6), name, Color(ink, 0.6), fs - 1)
				continue
			var at := to_px(Vector2(mark.place.x_m, mark.place.y_m))
			var ring := maxf(float(mark.get("error_m", 0.0)) * scale_px(), 13.0)
			for i in 24:
				draw_arc(at, ring, TAU * i / 24.0, TAU * (i + 0.5) / 24.0, 5, Color(ink, 0.55), 1.3, true)
			_draw_mark_sign(at, mark.kind, Color(ink, 0.7))
			_pencil(book, at + Vector2(minf(ring, 60.0) * 0.72 + 6.0, -minf(ring, 60.0) * 0.72 - 2.0), name, Color(ink, 0.75), fs - 1)

	## Each bearing as [from, to] in metres. Without a place it runs on as far as anything could be seen, and with one a little past it.
	static func mark_lines(mark: Dictionary) -> Array:
		return mark.get("lines", []).map(func(one: Dictionary) -> Array:
			var from := Vector2(one.x_m, one.y_m)
			var reach := MARK_REACH_M
			if mark.get("place") != null:
				reach = from.distance_to(Vector2(mark.place.x_m, mark.place.y_m)) * 1.08 + float(mark.get("error_m", 0.0))
			var bearing := deg_to_rad(one.bearing_deg)
			return [from, from + Vector2(sin(bearing), cos(bearing)) * reach])

	func _draw_mark_sign(at: Vector2, kind: String, tint: Color) -> void:
		match kind:
			"battery", "coastal_battery":      # Three guns behind a wall
				draw_line(at + Vector2(-8, 4), at + Vector2(8, 4), tint, 1.8, true)
				for x: float in [-6.0, 0.0, 6.0]:
					draw_line(at + Vector2(x, 4), at + Vector2(x, -5), tint, 1.6, true)
			"lighthouse":
				draw_circle(at, 2.6, tint, true, -1, true)
				for i in 8:
					draw_line(at + Vector2.from_angle(TAU * i / 8.0) * 5.0, at + Vector2.from_angle(TAU * i / 8.0) * 9.0, tint, 1.4, true)
			"signal_station":                 # A mast with a yard
				draw_line(at + Vector2(0, 8), at + Vector2(0, -8), tint, 1.6, true)
				draw_line(at + Vector2(-6, -4), at + Vector2(6, -4), tint, 1.4, true)
			_:                                # A tower
				draw_polyline([at + Vector2(-5, 7), at + Vector2(-3, -5), at + Vector2(3, -5), at + Vector2(5, 7), at + Vector2(-5, 7)], tint, 1.5, true)

	func _pencil(book: Font, at: Vector2, words: String, tint: Color, fs: int) -> void:
		draw_string_outline(book, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(VTheme.colour("paper"), 0.8))
		draw_string(book, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, tint)

	## Our own torpedoes, from where they left the boat to where they should be by now, and faintly how far they can still run.
	## The course and speed are the ones that were set, so this is what the crew reckons and not what it can see.
	func _draw_torpedoes(s: Dictionary, red: Color, ink: Color, book: Font, fs: int) -> void:
		var now: float = s.get("clock", {}).get("time_s", 0.0)
		for salvo: Array in salvoes(s.get("weapons", {}).get("running", [])):
			for t: Dictionary in salvo:
				var from := to_px(Vector2(t.from_x_m, t.from_y_m))
				var at := to_px(Vector2(t.x_m, t.y_m))
				var running: bool = t.result == "running"
				var course := deg_to_rad(t.course_deg)
				var dir := Vector2(sin(course), -cos(course))
				var tint := red if running else Color(ink, 0.5)
				draw_line(from, at, tint, 2.2 if running else 1.4, true)
				if running:
					var left := maxf(float(t.range_m) - Vector2(t.x_m - t.from_x_m, t.y_m - t.from_y_m).length(), 0.0) * scale_px()
					if left > 12.0:
						draw_dashed_line(at + dir * 10.0, at + dir * left, Color(red, 0.35), 1.2, 7.0)
					var side := dir.orthogonal()
					draw_colored_polygon([at + dir * 11.0, at - dir * 5.0 + side * 4.5, at - dir * 5.0 - side * 4.5], red)
				elif t.result == "hit":
					for i in 8:
						var ray := Vector2.from_angle(TAU * i / 8.0)
						draw_line(at + ray * 4.0, at + ray * (13.0 if i % 2 == 0 else 9.0), red, 2.0, true)
				else:
					draw_line(at - dir.orthogonal() * 6.0, at + dir.orthogonal() * 6.0, tint, 1.8, true)
			var first: Dictionary = salvo[0]
			var told := salvo_words(salvo, now)
			var by := to_px(Vector2(first.x_m, first.y_m)) + Vector2(16, 20)
			draw_string_outline(book, by, told, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 7, Color(VTheme.colour("paper"), 0.85))
			draw_string(book, by, told, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, red if first.result == "running" else Color(ink, 0.75))

	## Torpedoes fired close together and with the same end share one line of words.
	static func salvoes(running: Array) -> Array:
		var out: Array = []
		for t: Dictionary in running:
			if t.get("x_m") == null or t.get("from_x_m") == null:
				continue
			var mates := out.filter(func(salvo: Array) -> bool: return salvo[0].result == t.result and absf(salvo[-1].fired_s - t.fired_s) < 45.0)
			if mates.is_empty():
				out.append([t])
			else:
				mates[0].append(t)
		return out

	static func salvo_words(salvo: Array, now: float) -> String:
		var many := "Torpedo" if salvo.size() == 1 else "%d torpedoes" % salvo.size()
		match salvo[0].result:
			"running": return "%s, %s" % [many, Units.duration(maxf(now - salvo[0].fired_s, 0.0))]
			"hit": return "Hit" if salvo.size() == 1 else "%d hits" % salvo.size()
		return many + ", nothing heard"

	## Where another of our boats was told to be: a hollow boat with her name. Off the sheet, she is written at its edge with the distance.
	func _draw_friend(friend: Dictionary, here: Vector2, ink: Color, book: Font, fs: int) -> void:
		var sea := Vector2(friend.x_m, friend.y_m)
		var true_at := to_px(sea)
		var inside := Rect2(Vector2.ZERO, size).grow(-46.0)
		var name := str(friend.name)
		var at := true_at
		if inside.has_point(true_at):
			draw_polyline([at + Vector2(-16, 0), at + Vector2(-6, -5), at + Vector2(8, -5), at + Vector2(16, 0), at + Vector2(8, 5), at + Vector2(-6, 5), at + Vector2(-16, 0)], ink, 1.6, true)
		else:
			var out := true_at - size * 0.5
			var reach := inside.size * 0.5
			at = size * 0.5 + out * minf(reach.x / maxf(absf(out.x), 0.001), reach.y / maxf(absf(out.y), 0.001))
			var dir := out.normalized()
			var side := dir.orthogonal() * 7.0
			draw_polyline([at - side, at + dir * 14.0, at + side], ink, 2.0, true)
			name += ", %s" % Units.distance(here.distance_to(sea))
		var wide := book.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var words := Vector2(clampf(at.x - wide * 0.5, 12.0, maxf(12.0, size.x - wide - 12.0)), at.y + (26.0 if at.y < size.y * 0.5 else -16.0))
		draw_string_outline(book, words, name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 7, Color(VTheme.colour("paper"), 0.85))
		draw_string(book, words, name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)


	## What others have told us, and what drifts about: pencilled in with a broken line, because any of it may be wrong or old.
	func _draw_reports(s: Dictionary, here: Vector2, red: Color, ink: Color, book: Font, font: Font, fs: int) -> void:
		var sea: Dictionary = s.get("sea", {})
		var now: float = s.get("clock", {}).get("time_s", 0.0)
		for field: Dictionary in sea.get("mines_reported", []):
			var corners := PackedVector2Array()
			for p: Array in field.points:
				corners.append(to_px(Vector2(p[0], p[1])))
			if corners.size() < 3 or not Rect2(Vector2.ZERO, size).grow(400.0).intersects(_around(corners)):
				continue
			draw_colored_polygon(corners, Color(red, 0.07))
			for i in corners.size():
				draw_dashed_line(corners[i], corners[(i + 1) % corners.size()], Color(red, 0.75), 1.8, 10.0)
			var middle := _around(corners).get_center()
			var wide := maxf(corners[0].distance_to(corners[1]), 210.0)
			draw_multiline_string(book, middle - Vector2(wide * 0.5, 4), field.text, HORIZONTAL_ALIGNMENT_CENTER, wide, fs, 3, Color(red, 0.95))
		for message: Dictionary in sea.get("signals", []):
			var age: float = now - (message.place.seen_s if message.get("place") != null else 0.0)
			if message.get("place") == null or age > 6.0 * 3600.0:
				continue
			var at := to_px(Vector2(message.place.x_m, message.place.y_m))
			var faint := clampf(1.0 - age / (8.0 * 3600.0), 0.3, 0.85)
			draw_arc(at, maxf(message.place.error_m * scale_px(), 9.0), 0, TAU, 40, Color(ink, faint * 0.55), 1.5, true)
			draw_line(at - Vector2(6, 6), at + Vector2(6, 6), Color(ink, faint), 1.8, true)
			draw_line(at - Vector2(6, -6), at + Vector2(6, -6), Color(ink, faint), 1.8, true)
			var words_at := Vector2(12, 18)
			if message.place.get("course_deg") != null:
				var t := deg_to_rad(message.place.course_deg)
				if cos(t) < 0.0: words_at.y = -10.0      # Clear of the line
				draw_line(at, at + Vector2(sin(t), -cos(t)) * 34.0, Color(ink, faint), 1.8, true)
			draw_string(book, at + words_at, "Reported, %s ago" % Units.duration(snappedf(age, 300.0)), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(ink, faint))
		# A place somebody has asked about: a square, so that it is never taken for a ship, in a ring as wide as the doubt
		for request: Dictionary in Requests.at_sea(s):
			if request.get("place") == null:
				continue
			var at := to_px(Vector2(request.place.x_m, request.place.y_m))
			var done := Requests.is_over(request)
			var tint := Color(ink, 0.45 if done else 0.95)
			var ring: float = request.place.get("error_m", 0.0) * scale_px()
			if ring > 14.0:
				for i in 24:
					draw_arc(at, ring, TAU * i / 24.0, TAU * (i + 0.5) / 24.0, 5, Color(tint, 0.6), 1.5, true)
			draw_rect(Rect2(at - Vector2(7, 7), Vector2(14, 14)), tint, false, 2.0, true)
			draw_string_outline(book, at + Vector2(14, -8), Requests.name_on_chart(request), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 7, Color(VTheme.colour("paper"), 0.85))
			draw_string(book, at + Vector2(14, -8), Requests.name_on_chart(request), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, tint)
		for friend: Dictionary in Requests.friends(s):
			_draw_friend(friend, here, ink, book, fs)
		for thing: Dictionary in sea.get("objects", []):
			var bearing := deg_to_rad(thing.bearing_deg)
			var at := to_px(here + Vector2(sin(bearing), cos(bearing)) * float(thing.range_m))
			var tint := red if thing.kind == "mine" else ink
			draw_circle(at, 4.0, tint, false, 1.8, true)
			draw_string(font, at + Vector2(9, 6), str(thing.kind).capitalize(), HORIZONTAL_ALIGNMENT_LEFT, -1, fs - 1, tint)

	static func _around(points: PackedVector2Array) -> Rect2:
		var box := Rect2(points[0], Vector2.ZERO)
		for p in points:
			box = box.expand(p)
		return box

	## Our own route in red pencil. The leg in hand is solid once the helmsman follows it.
	func _draw_route(here: Vector2, following: bool, red: Color, font: Font, fs: int) -> void:
		var from := to_px(here)
		var n := 0
		for point: Vector2 in panel.points():
			n += 1
			var to := to_px(point)
			if n == 1 and following:
				draw_line(from, to, red, 2.4, true)
			else:
				draw_dashed_line(from, to, Color(red, 0.85), 2.0, 9.0)
			draw_circle(to, 8.0, VTheme.colour("paper"), true, -1, true)
			draw_circle(to, 8.0, red, false, 2.2, true)
			draw_string(font, to + Vector2(13, 6), str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, fs + 2, red)
			from = to

	## An unknown range is a line of bearing. As range is learned it becomes a patch she must be in.
	func _draw_contact(c: Dictionary, here: Vector2, ink: Color, font: Font, fs: int) -> void:
		if c.status == "sunk":
			return
		var faded := 0.35 if c.status == "lost" else 1.0
		var bearing := deg_to_rad(c.bearing_deg)
		var spread := deg_to_rad(clampf(float(c.get("bearing_err_deg", 5.0)) * 1.5, 1.0, 40.0))
		var known: bool = c.get("range_m") != null and c.get("range_err_m") != null and c.range_err_m < c.range_m * 0.9
		var near := maxf(c.range_m - c.range_err_m * 1.5, 150.0) if known else 300.0
		var far: float = c.range_m + c.range_err_m * 1.5 if known else maxf(panel.span() * 1.2, 6000.0)
		var patch := PackedVector2Array()
		for i in 13:
			var t := bearing - spread + spread * 2.0 * i / 12.0
			patch.append(to_px(here + Vector2(sin(t), cos(t)) * far))
		for i in 13:
			var t := bearing + spread - spread * 2.0 * i / 12.0
			patch.append(to_px(here + Vector2(sin(t), cos(t)) * near))
		draw_colored_polygon(patch, Color(ink, 0.13 * faded))
		patch.append(patch[0])
		draw_polyline(patch, Color(ink, 0.55 * faded), 1.3, true)
		# The letter sits on the ship, or where her bearing leaves the sheet
		var way := Vector2(sin(bearing), -cos(bearing))
		var from := to_px(here)
		var tag: Vector2 = from + way * (far if not known else c.range_m) * scale_px()
		var sheet := Rect2(Vector2(24, 30), size - Vector2(90, 54))
		var on_sheet := sheet.has_point(tag)
		if not on_sheet and sheet.has_point(from):
			var reach := 1e6
			if absf(way.x) > 0.001: reach = minf(reach, ((sheet.end.x if way.x > 0 else sheet.position.x) - from.x) / way.x)
			if absf(way.y) > 0.001: reach = minf(reach, ((sheet.end.y if way.y > 0 else sheet.position.y) - from.y) / way.y)
			tag = from + way * reach
		if known and on_sheet:
			draw_circle(tag, 4.0, Color(ink, faded), true, -1, true)
			if c.get("course_deg") != null and c.get("course_err_deg", 180.0) < 45.0:
				var t := deg_to_rad(c.course_deg)
				var run := maxf(float(c.get("speed_kn", 5.0)), 2.0) * 0.514444 * 600.0 * scale_px()
				draw_line(tag, tag + Vector2(sin(t), -cos(t)) * clampf(run, 26.0, 260.0), Color(ink, faded), 2.0, true)
		draw_string(font, tag + Vector2(10, -8), str(c.id), HORIZONTAL_ALIGNMENT_LEFT, -1, fs + 4, Color(ink, faded))

	func _draw_scale(ink: Color, font: Font, fs: int) -> void:
		var unit := 0.9144 if Units.naval() else 1.0
		var length := 500.0
		while length * 2.0 * unit * scale_px() < size.x * 0.26:
			length *= 2.0
		var from := Vector2(34, size.y - 34)
		var w := length * unit * scale_px()
		draw_line(from, from + Vector2(w, 0), ink, 2.0)
		for i in 3:
			draw_line(from + Vector2(w * i * 0.5, -6), from + Vector2(w * i * 0.5, 6), ink, 2.0)
		draw_string(font, from + Vector2(0, -14), "%s %s" % [Units.thousands(int(length)), "yards" if Units.naval() else "metres"], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
		var n := Vector2(size.x - 44, 70)
		draw_line(n, n + Vector2(0, -34), ink, 2.0, true)
		draw_colored_polygon([n + Vector2(0, -44), n + Vector2(-6, -28), n + Vector2(6, -28)], ink)
		draw_string(font, n + Vector2(-6, 20), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, fs + 2, ink)
