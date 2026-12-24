class_name LoadingScreen
extends Screen
## Real progress, the patrol orders as a typed signal, the chart of the area, and how far each of
## the crew has got.

var info: Dictionary = {}
var _bar: DepthBar
var _label: Label
var _crew: HBoxContainer
var _tip: Label
var _tip_index := 0
var _since_tip := 0.0


func _init() -> void:
	super()
	show_footer = false
	hints = []


func build() -> void:
	var scenario := Library.scenario(info.get("scenario_id", "first_contact"), info.get("date", ""))
	var boat := Library.boat(info.get("boat_id", "t_class"))
	var dark := ColorRect.new()
	dark.color = VTheme.colour("night")
	add_child(Kit.full_rect(dark))
	var chart := ChartPlate.new()
	chart.scenario = scenario
	add_child(Kit.full_rect(chart))
	add_child(wash(0.9))

	var orders := PaperPanel.new(46)
	orders.position = Vector2(118, 96)
	orders.custom_minimum_size = Vector2(700, 0)
	orders.rotation = deg_to_rad(-0.7)
	var page := Kit.column(12)
	page.add_child(Kit.label("Patrol orders", "PaperPlate"))
	page.add_child(Kit.label(scenario.title, "PaperHeading", true))
	page.add_child(Kit.label("%s\n%s" % [boat.display_name, scenario.date_text], "TypedStrong", true))
	page.add_child(Kit.spacer(false, Vector2(0, 4)))
	page.add_child(Kit.label(scenario.orders, "Typed", true))
	orders.add_child(page)
	add_child(orders)

	var low := Kit.column(12)
	low.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	low.offset_left = 118
	low.offset_right = -118
	low.offset_top = -220
	low.offset_bottom = -54
	low.alignment = BoxContainer.ALIGNMENT_END
	_tip = Kit.label("", "", true)
	low.add_child(_tip)
	_bar = DepthBar.new()
	low.add_child(_bar)
	var under := Kit.row(20)
	_label = Kit.label("", "Quiet")
	_label.size_flags_horizontal = SIZE_EXPAND_FILL
	under.add_child(_label)
	_crew = Kit.row(28)
	under.add_child(_crew)
	low.add_child(under)
	add_child(low)
	if not UI.crew.roster_changed.is_connected(_show_crew):
		UI.crew.roster_changed.connect(_show_crew)
	_tip_index = randi()
	_next_tip()
	_show_crew()


func set_progress(ratio: float, label: String) -> void:
	if _bar:
		_bar.target = ratio
		_label.text = label


func finish() -> void:
	if _bar:
		_bar.target = 1.0


func _process(delta: float) -> void:
	_since_tip += delta
	if _since_tip > 9.0:
		_next_tip()


func _next_tip() -> void:
	_since_tip = 0.0
	var tips := Library.tips()
	if tips.is_empty():
		return
	_tip_index = (_tip_index + 1) % tips.size()
	_tip.text = Library.fill_keys(tips[_tip_index])
	Kit.appear(_tip, 0.6)


func _show_crew() -> void:
	Kit.clear(_crew)
	var roster := UI.crew.roster()
	if roster.size() < 2:
		return
	for player: Dictionary in roster:
		var done: float = player.get("load_progress", 0.0)
		var l := Kit.label("%s  %s" % [player.name, "aboard" if done >= 0.95 else "%d%%" % roundi(done * 100)], "Quiet")
		if done >= 0.95:
			l.add_theme_color_override("font_color", VTheme.colour("bone"))
		_crew.add_child(l)


func on_back() -> bool:
	UI.confirm("Give up on this patrol?", "Loading stops and you go back to the main menu.", "Main menu", "Keep loading",
		func() -> void: UI.leave_requested.emit())
	return true


## Progress as an engraved depth scale.
class DepthBar extends Control:
	var target := 0.0
	var shown := 0.0
	func _init() -> void:
		custom_minimum_size = Vector2(0, 26)
	func _process(delta: float) -> void:
		var before := shown
		shown = lerpf(shown, target, 1.0 - exp(-delta * 6.0))
		if absf(before - shown) > 0.00005:
			queue_redraw()
	func _draw() -> void:
		draw_line(Vector2(0, 5), Vector2(size.x, 5), VTheme.colour("line"), 2.0)
		draw_line(Vector2(0, 5), Vector2(size.x * shown, 5), VTheme.colour("bone"), 4.0)
		for i in 41:
			var x := size.x * i / 40.0
			draw_line(Vector2(x, 10), Vector2(x, 22 if i % 5 == 0 else 15), VTheme.colour("bone" if i / 40.0 <= shown else "line"), 1.5)
