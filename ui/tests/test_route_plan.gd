extends RefCounted


func test_costs_add_up() -> String:
	var plan := RoutePlan.new("t_class")
	var mile := RoutePlan.MILE
	var legs := plan.legs(Vector2.ZERO, [Vector2(0, 3.2 * mile), Vector2(3.2 * mile, 3.2 * mile)], "slow", "motor", 0.9, 1.0)
	if legs.size() != 2: return "expected two legs"
	if absf(legs[0].course_deg) > 0.01 or absf(legs[1].course_deg - 90.0) > 0.01: return "wrong courses %s" % [legs]
	if absf(legs[1].hours - 2.0) > 0.01: return "two legs of 3.2 miles at 3.2 knots should take two hours"
	if absf(0.9 - legs[0].battery - legs[1].battery - legs[1].battery_left) > 0.001: return "battery does not add up"
	if legs[1].battery <= 0.0 or legs[1].fuel != 0.0: return "a dived leg takes battery and no fuel"
	return ""


func test_surfaced_leg_charges_and_burns_fuel() -> String:
	var legs := RoutePlan.new("t_class").legs(Vector2.ZERO, [Vector2(0, 20000)], "half", "diesel", 0.4, 0.5)
	if legs[0].battery_left <= 0.4 or legs[0].fuel <= 0.0: return "a surfaced leg should charge the battery and burn fuel"
	return ""


## The sums must agree with what the simulation then does to the boat.
func test_matches_the_simulation() -> String:
	var plan := RoutePlan.new("t_class")
	var boat := SimBoat.new()
	boat.setup("t_class")
	var leg: Dictionary = plan.legs(Vector2.ZERO, [Vector2(0, 5.5 * RoutePlan.MILE)], "half", "motor", 1.0, 1.0)[0]
	if absf(leg.battery - boat.battery_drain(5.5)) > 0.001: return "an hour at half ahead should take an hour's drain"
	return ""


func test_mouse_lays_moves_and_removes_points() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var chart := ChartPanel.new()
	tree.root.add_child(chart)
	chart._sheet.size = Vector2(800, 600)
	var wrong := ""
	_click(chart, Vector2(300, 200), MOUSE_BUTTON_LEFT)
	_click(chart, Vector2(500, 200), MOUSE_BUTTON_LEFT)
	if chart.points().size() != 2: wrong = "two clicks should lay two points"
	# Pick the first one up and put it down elsewhere
	_press(chart, Vector2(300, 200), MOUSE_BUTTON_LEFT, true)
	var move := InputEventMouseMotion.new()
	move.position = Vector2(350, 400)
	chart._on_chart_input(move)
	_press(chart, Vector2(350, 400), MOUSE_BUTTON_LEFT, false)
	if wrong == "" and (chart.points().size() != 2 or chart.points()[0].distance_to(chart._sheet.to_sea(Vector2(350, 400))) > 1.0):
		wrong = "dragging should move the point, not add one"
	_click(chart, Vector2(350, 400), MOUSE_BUTTON_RIGHT)
	if wrong == "" and chart.points().size() != 1: wrong = "a right click should remove the point"
	chart.queue_free()
	return wrong


## Two players may change the route at the same moment, so each change names its own point and nothing else.
func test_each_change_is_sent_alone() -> String:
	var chart := Listening.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(chart)
	chart._sheet.size = Vector2(800, 600)
	_click(chart, Vector2(300, 200), MOUSE_BUTTON_LEFT)
	_click(chart, Vector2(500, 200), MOUSE_BUTTON_LEFT)
	_press(chart, Vector2(300, 200), MOUSE_BUTTON_LEFT, true)
	var move := InputEventMouseMotion.new()
	move.position = Vector2(350, 400)
	chart._on_chart_input(move)
	_press(chart, Vector2(350, 400), MOUSE_BUTTON_LEFT, false)
	_click(chart, Vector2(500, 200), MOUSE_BUTTON_RIGHT)
	var from: Vector2 = chart._sheet.to_sea(Vector2(300, 200))
	chart.queue_free()
	var names := chart.sent.map(func(one: Array) -> String: return one[0])
	if names != ["route_add", "route_add", "route_move", "route_remove"]: return "sent %s" % [names]
	if Vector2(chart.sent[2][1].x, chart.sent[2][1].y).distance_to(from) > 1.0: return "a move should say where the point lay"
	return ""


class Listening extends ChartPanel:
	var sent: Array = []
	func order(command: String, args: Dictionary) -> void:
		sent.append([command, args])


func _click(chart: ChartPanel, at: Vector2, button: MouseButton) -> void:
	_press(chart, at, button, true)
	_press(chart, at, button, false)


func _press(chart: ChartPanel, at: Vector2, button: MouseButton, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.button_index = button
	event.pressed = down
	chart._on_chart_input(event)


## The Speed arrows ring the telegraph, and the page shows what stands there, also when it is opened again.
func test_speed_is_the_telegraph() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var kept: Dictionary = Net.snapshot
	var boat := {"telegraph": "half", "speed_kn": 5.5, "ordered_speed_kn": 5.5, "surfaced": false, "propulsion": "motor", "class_id": "t_class"}
	Net.snapshot = {"boat": boat, "systems": {}, "clock": {"time_of_day_h": 12.0}}
	var chart := Listening.new()
	tree.root.add_child(chart)
	var wrong := ""
	if chart._order_words(boat) != "Half ahead, 5.5 knots": wrong = "it opens with " + chart._order_words(boat)
	chart._order_speed(-1)
	chart._order_speed(-1)
	if chart.sent != [["telegraph", {"order": "slow"}], ["telegraph", {"order": "silent"}]]: wrong = "sent %s" % [chart.sent]
	boat.merge({"telegraph": "silent", "ordered_speed_kn": 2.0, "speed_kn": 4.0}, true)
	if wrong == "" and chart._speed_words(boat) != "4 knots, slowing to 2 knots": wrong = chart._speed_words(boat)
	# Damage makes her slower than the table says, and the arrival follows
	boat.merge({"ordered_speed_kn": 1.0, "speed_kn": 1.0}, true)
	if wrong == "" and (chart._speed_words(boat) != "1 knot" or chart._planned_kn(boat) != 1.0): wrong = "damaged: %s, %s" % [chart._speed_words(boat), chart._planned_kn(boat)]
	chart._points = [Vector2(0.0, 1852.0)]
	if wrong == "" and chart._leg_rows(Net.snapshot, Vector2.ZERO, true)[1][3] != Units.clock(13.0): wrong = "a mile at one knot takes an hour: %s" % [chart._leg_rows(Net.snapshot, Vector2.ZERO, true)]
	for order: String in ["stop", "slow_astern"]:
		boat.merge({"telegraph": order, "ordered_speed_kn": 0.0 if order == "stop" else -2.5}, true)
		if wrong == "" and chart._leg_rows(Net.snapshot, Vector2.ZERO, true)[1][3] != "–": wrong = "an arrival on " + order
	Net.snapshot = kept
	chart.queue_free()
	return wrong
