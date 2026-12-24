class_name TrainingCard
extends Control
## On the training trip only. Explains the station the player is at and offers a few things to try there,
## ticked off as they are done. Stations can be visited in any order, or not at all.

static var done: Dictionary = {}      ## "helm/0" -> true. Kept while the display is rebuilt.

var _book: Dictionary = {}
var _sheet: PaperPanel
var _body: VBoxContainer
var _strip: PanelContainer            ## The same help in one line, for the chart, the boards and the periscope
var _strip_text: Label
var _shown := ""


static func start() -> void:
	done.clear()


func _init() -> void:
	Kit.full_rect(self)
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	_book = Library.training()
	_sheet = PaperPanel.new(28)
	_sheet.set_anchors_preset(PRESET_TOP_RIGHT)
	_sheet.grow_horizontal = GROW_DIRECTION_BEGIN
	_sheet.offset_right = -40
	_sheet.offset_top = 48      # Under the frame counter
	_sheet.custom_minimum_size.x = 500
	_sheet.mouse_filter = MOUSE_FILTER_IGNORE
	_body = Kit.column(8)
	_sheet.add_child(_body)
	add_child(_sheet)
	_strip = PanelContainer.new()
	_strip.theme_type_variation = "Hud"
	_strip.set_anchors_preset(PRESET_CENTER_TOP)
	_strip.grow_horizontal = GROW_DIRECTION_BOTH
	_strip.offset_top = 97
	_strip.mouse_filter = MOUSE_FILTER_IGNORE
	_strip_text = Kit.label("", "Small")
	_strip_text.add_theme_font_size_override("font_size", mini(VTheme.size(19), 23))   # It has to stay clear of the sheet below it
	_strip.add_child(_strip_text)
	add_child(_strip)
	Net.command_result.connect(_on_order)
	Net.sim_event.connect(func(event: Dictionary) -> void: _mark("event:" + str(event.type)))
	Events.control_focused.connect(func(id: String, _title: String) -> void: _mark("look:" + id))


## The stations that this boat has controls for.
func stations() -> Array:
	return _book.order.filter(func(id: String) -> bool: return ControlGuide.is_fitted(get_tree(), id))


func update(snapshot: Dictionary, station: StringName, view: String) -> void:
	if snapshot.get("boat", {}).get("depth_m", 0.0) > 18.0:
		_mark("deeper:18")
	if not snapshot.get("contacts", []).is_empty():
		_mark("contact")
	if done.has("periscope/0") and snapshot.get("periscope", {}).get("raised") == null:
		_mark("lowered")
	if view != "":
		_mark("view:" + view)
	if UI.panel:
		_mark("panel:" + UI.panel.id)
	var place := String(station)
	if view == "periscope":
		place = "periscope"
	elif UI.panel:
		place = {"torpedo": "torpedo", "damage": "damage", "chart": "chart"}.get(UI.panel.id, place)
	var small: bool = view != "" or UI.panel != null
	var signature := "%s %s %s %d" % [place, small, done.hash(), stations().size()]
	if signature == _shown:
		return
	_shown = signature
	_place_strip(view)
	_sheet.visible = not small
	var next := _next(place)
	_strip.visible = small and next != ""
	_strip_text.text = next
	if not small:
		_fill(place)


## In the periscope the clock and the bearing scale fill the middle, so the line stands beside the glass.
func _place_strip(view: String) -> void:
	var beside := view == "periscope"
	_strip.set_anchors_preset(PRESET_TOP_RIGHT if beside else PRESET_CENTER_TOP)
	_strip.grow_horizontal = GROW_DIRECTION_BEGIN if beside else GROW_DIRECTION_BOTH
	_strip.offset_left = -40.0 if beside else 0.0
	_strip.offset_right = _strip.offset_left
	_strip.offset_top = 48.0 if beside else 97.0
	_strip.offset_bottom = _strip.offset_top
	_strip_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if beside else TextServer.AUTOWRAP_OFF
	_strip_text.custom_minimum_size.x = 380.0 if beside else 0.0
	_strip.reset_size()


func _next(place: String) -> String:
	var steps: Array = _book.get(place, {}).get("try", []) if _book.get(place) is Dictionary else []
	for i in steps.size():
		if not done.has("%s/%d" % [place, i]):
			return Library.fill_figures(steps[i].text)
	return ""


func _fill(place: String) -> void:
	Kit.clear(_body)
	if not _book.get(place) is Dictionary:
		_body.add_child(Kit.label("Training trip", "PaperSubheading"))
		_body.add_child(Kit.label("Walk to any station, in any order, and its work is explained here. No enemy is about today.", "PaperBody", true))
		for id: String in stations():
			var seen: int = range(_book[id]["try"].size()).filter(func(i: int) -> bool: return done.has("%s/%d" % [id, i])).size()
			_body.add_child(_line(Library.station_name(id), seen == _book[id]["try"].size()))
		_body.add_child(Kit.label("%s opens the menu, where you can end the trip." % Settings.key_name("menu"), "PaperNote", true))
	else:
		_body.add_child(Kit.label(Library.station_name(place), "PaperSubheading"))
		_body.add_child(Kit.label(Library.fill_figures(_book[place].about), "PaperBody", true))
		for i: int in _book[place]["try"].size():
			_body.add_child(_line(Library.fill_figures(_book[place]["try"][i].text), done.has("%s/%d" % [place, i])))
		_body.add_child(Kit.label("%s opens the handbook at this station." % Settings.key_name("handbook"), "PaperNote", true))
	_sheet.reset_size.call_deferred()


func _line(text: String, ticked: bool) -> Control:
	var box := TickBox.new()
	box.ticked = ticked
	var words := Kit.label(text, "PaperBody", true)
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	if ticked:
		words.modulate.a = 0.6
	return Kit.row(12, [box, words])


func _on_order(order: String, ok: bool, _reason: String) -> void:
	if ok:
		_mark("order:" + order)


## Ticks off whatever this counts towards, wherever the player is.
func _mark(what: String) -> void:
	for id: String in _book.order:
		for i: int in _book[id]["try"].size():
			var key := "%s/%d" % [id, i]
			if not done.has(key) and (_book[id]["try"][i].done as Array).any(func(wanted: String) -> bool: return what == wanted or wanted.begins_with("look:") and what.begins_with(wanted)):
				done[key] = true
				UI.sound("tick")


class TickBox extends Control:
	var ticked := false

	func _init() -> void:
		custom_minimum_size = Vector2(22, 26)
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var ink := VTheme.colour("ink")
		draw_rect(Rect2(2, 6, 17, 17), Color(ink, 0.7), false, 1.6)
		if ticked:
			draw_polyline(PackedVector2Array([Vector2(4, 14), Vector2(9, 21), Vector2(22, 2)]), VTheme.colour("ink_red"), 3.0, true)
