class_name AreaScreen
extends Screen
## Where to patrol, and when. The host chooses; everyone in the crew can look. It shows what is known about
## each area, and never sets a task there.

const SEAS := ["Calm", "Calm", "Smooth", "Slight", "Moderate", "Rough", "Very rough", "High", "Very high"]   ## The Douglas sea scale, 0 to 8

var _areas: Array = []
var _id := ""
var _month := 0
var _map: SeaMap
var _page: VBoxContainer
var _go: Button


func _init() -> void:
	super()
	hints = [["ui_accept", "Select"], ["ui_cancel", "Back to the lobby"]]


func build() -> void:
	_areas = Library.areas()
	var now := UI.crew.options()
	if _id == "":
		_id = now.get("scenario_id", "first_contact")
		var months: PackedStringArray = _area().get("months", PackedStringArray())
		var date: String = now.get("date", Library.data("scenarios", _id).get("date", ""))
		for i in months.size():
			if months[i].left(7) == date.left(7): _month = i
	var dark := ColorRect.new()
	dark.color = VTheme.colour("night")
	add_child(Kit.full_rect(dark))
	_map = SeaMap.new()
	_map.areas = _areas
	Kit.full_rect(_map)
	_map.covered = 820.0
	_map.chosen.connect(_choose)
	add_child(_map)
	var sheet := PaperPanel.new(40)
	sheet.set_anchors_preset(PRESET_RIGHT_WIDE)
	sheet.offset_left = -820
	sheet.offset_right = -40
	sheet.offset_top = 40
	sheet.offset_bottom = -40
	add_child(sheet)
	_page = Kit.column(8)
	sheet.add_child(Kit.scroll(Kit.fill(Kit.margin(_page, 0, 0, 14, 0))))
	_map.show_area(_id, true)
	_fill()


func first_focus() -> Control:
	return _map.pin(_id)


func _area() -> Dictionary:
	for area: Dictionary in _areas:
		if area.id == _id: return area
	return {}


func _date() -> String:
	var months: PackedStringArray = _area().get("months", PackedStringArray())
	return months[clampi(_month, 0, months.size() - 1)] if not months.is_empty() else ""


func _choose(id: String) -> void:
	var before := _date()
	_id = id
	# Keep the season the crew was looking at, as far as this area allows
	_month = 0
	var months: PackedStringArray = _area().months
	for i in months.size():
		if months[i] <= before or months[i].left(7) == before.left(7): _month = i
	_map.show_area(id)
	UI.sound("page")
	_fill()


func _step_month(step: int) -> void:
	_month = wrapi(_month + step, 0, _area().months.size())
	var had := get_viewport().gui_get_focus_owner()
	var name_had := had.name if had else &""
	_fill()
	var again := _page.find_child(name_had, true, false) if name_had != &"" else null
	if again: UI.quiet_focus(again as Control)


func _fill() -> void:
	Kit.clear(_page)
	var area := _area()
	if area.is_empty():
		return
	var date := _date()
	var words := Library.scenario(_id, date)
	_page.add_child(Kit.label({"mediterranean": "Mediterranean", "norway": "Norway"}.get(area.theatre, ""), "PaperPlate"))
	_page.add_child(Kit.label(words.title, "PaperHeading"))
	_page.add_child(Kit.label(words.summary, "PaperBody", true))

	var when := Kit.label("When", "PaperSubheading")
	when.size_flags_horizontal = SIZE_EXPAND_FILL
	var month := Kit.label(Units.month(date), "PaperBody")
	month.custom_minimum_size.x = 220
	month.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var line := Kit.row(8, [when])
	if area.months.size() > 1:
		var back := Kit.button("‹", "PaperButton", _step_month.bind(-1))
		back.name = "MonthBack"
		var on := Kit.button("›", "PaperButton", _step_month.bind(1))
		on.name = "MonthOn"
		for part: Control in [back, month, on]: line.add_child(part)
	else:
		line.add_child(month)
	_page.add_child(Kit.margin(line, 0, 14, 0, 0))
	for fact: Array in _conditions(area, date):
		var name := Kit.label(fact[0], "PaperNote")
		name.custom_minimum_size.x = 190
		var value := Kit.label(fact[1], "PaperBody", true)
		value.size_flags_horizontal = SIZE_EXPAND_FILL
		_page.add_child(Kit.row(8, [name, value]))

	_page.add_child(Kit.margin(Kit.label("What has been reported", "PaperSubheading"), 0, 14, 0, 0))
	for report: Dictionary in words.intelligence:
		var told := Kit.label("%s, %s. %s" % [report.source, Units.date(_days_before(date, report.days)).get_slice(" 19", 0), report.sure], "PaperNote", true)
		_page.add_child(told)
		_page.add_child(Kit.margin(Kit.label(report.text, "Typed", true), 0, 0, 0, 6))
	if UI.crew.is_host():
		_go = Kit.button("Patrol here", "PaperButton", _take)
		_go.name = "Take"
		_go.size_flags_horizontal = SIZE_SHRINK_END
		_go.custom_minimum_size.x = 220
		_page.add_child(Kit.margin(_go, 0, 10, 0, 0))
	else:
		_page.add_child(Kit.label("The host chooses where to go.", "PaperNote"))


func _take() -> void:
	var choice := {"scenario_id": _id, "date": _date()}
	var boats := LobbyScreen.boats_for(_date())
	if not UI.crew.options().get("boat_id", "t_class") in boats:
		choice.boat_id = boats[0]
	UI.crew.set_options(choice)
	UI.sound("stamp")
	UI.pop()


## The same figures the simulation will draw this patrol's weather from.
func _conditions(area: Dictionary, date: String) -> Array:
	var month := int(date.get_slice("-", 1))
	var climate: Dictionary = SimWorld.climate(_id, month)
	var low: String = SEAS[clampi(roundi(climate.sea_state[0]), 0, 8)]
	var high: String = SEAS[clampi(roundi(climate.sea_state[1]), 0, 8)]
	var out: Array = [["Weather", _either(climate.weather)], ["Sea", low if low == high else "%s to %s" % [low, high.to_lower()]],
		["Visibility", "%s to %s" % [_miles(climate.visibility_m[0]), _miles(climate.visibility_m[1])]], ["Daylight", daylight_words(area.lat, date)],
		["Depth of water", "About %s, less towards the coast" % Units.depth(climate.water_depth_m)]]
	var layer: Variant = climate.get("layer_depth_m")
	out.append(["Colder layer", "Usually between %s and %s" % [Units.depth(layer[0]), Units.depth(layer[1])] if layer is Array else "None at this time of year"])
	return out


## "Overcast, rain or snow". The list names the likeliest more than once.
static func _either(words: Array) -> String:
	var kinds := PackedStringArray()
	for word: String in words:
		if not word in kinds: kinds.append(word)
	var out := kinds[0] if kinds.size() == 1 else ", ".join(kinds.slice(0, -1)) + " or " + kinds[-1]
	return out.left(1).to_upper() + out.substr(1)


static func _miles(metres: float) -> String:
	return "%d miles" % maxi(roundi(metres / 1852.0), 1) if metres > 2700.0 else "1 mile"


static func _days_before(date: String, days: int) -> String:
	return Time.get_date_string_from_unix_time(Time.get_unix_time_from_datetime_string(date) - days * 86400)


## Hours between sunrise and sunset, from the latitude and the day of the year.
static func daylight_h(lat: float, date: String) -> float:
	var year_start := Time.get_unix_time_from_datetime_string(date.left(4) + "-01-01")
	var day := (Time.get_unix_time_from_datetime_string(date) - year_start) / 86400.0
	var tilt := deg_to_rad(-23.44) * cos(TAU * (day + 10.0) / 365.25)
	var phi := deg_to_rad(lat)
	var cosine := (sin(deg_to_rad(-0.833)) - sin(phi) * sin(tilt)) / (cos(phi) * cos(tilt))
	return rad_to_deg(acos(clampf(cosine, -1.0, 1.0))) * 2.0 / 15.0


static func daylight_words(lat: float, date: String) -> String:
	var hours := daylight_h(lat, date)
	if hours > 23.9: return "All day and all night"
	if hours < 0.1: return "None. Only twilight at noon"
	return "About %d hours, and %d of night" % [roundi(hours), 24 - roundi(hours)]
