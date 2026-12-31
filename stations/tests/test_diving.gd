extends RefCounted
## "Why won't my sub dive, it keeps saying surface": every way of working the depth dial, with a hand that pauses at each notch.

var tree := Engine.get_main_loop() as SceneTree
var dial: BoatControl
var vents: BoatControl
var said: Array[String] = []


func _open(boat: String) -> void:
	var game := tree.root.get_node("Game")
	Net.host_game(true)
	Net.patrol_starting.disconnect(game.load_patrol)
	Net.start_patrol({"seed": 4, "boat_id": boat})
	Net.patrol_starting.connect(game.load_patrol)
	Net.report_loaded()
	await tree.process_frame
	await tree.process_frame
	Net._world.ships.clear()
	dial = _control("depth_order")
	vents = _control("main_vents")


func _control(id: String) -> BoatControl:
	var node := Node3D.new()
	node.set_meta("control_id", id)
	tree.root.add_child(node)
	var control := BoatControl.new()
	control.setup(node)
	node.add_child(control)
	return control


func _close() -> void:
	dial.part.queue_free()
	vents.part.queue_free()
	Net.leave()
	await tree.process_frame


func _wait(seconds: float) -> void:
	await tree.create_timer(seconds).timeout


func _pass(minutes: float) -> void:
	for i in int(minutes * 60.0 / SimClock.TICK):
		Net._world.tick()
	await _wait(1.6)  # the hand is off the dial, and the picture of the boat is a new one


func _on_the_surface() -> void:
	Net._world.command("surface", {})
	await _pass(5.0)
	said.clear()


## Notch by notch, as somebody does who watches the figures. Stops where the dial first stands at or past the depth.
func _turn_slowly(to_m: float) -> void:
	var way := signf(to_m - float(dial.current()))
	for i in 100:
		if (to_m - float(dial.current())) * way <= 0.01:
			break
		dial.turn(way)
		await _wait(0.6)
	dial.let_go()


func _heard(event: Dictionary) -> void:
	said.append(str(event.get("text", "")))


func _in(boat: String) -> Array:
	var wrong := []
	await _open(boat)
	Net.sim_event.connect(_heard)
	var b: SimBoat = Net._world.boat
	var scope: float = b.spec().periscope_depth_m

	await _on_the_surface()
	if "dive" not in dial.words(true).to_lower():
		wrong.append("on the surface the dial says only: " + dial.words(true))
	dial.turn(1.0)
	await _wait(0.8)
	if b.main_vents_open or not said.is_empty():
		wrong.append("one notch on the surface ordered something: %s" % [said])
	await _wait(1.5)

	await _turn_slowly(scope)
	await _pass(4.0)
	if absf(b.depth - scope) > 1.5 or "Surface!" in said:
		wrong.append("the dial turned slowly down: %.1f m, %s" % [b.depth, said])

	await _on_the_surface()
	vents.tap()  # as the handbook has it: the vents, then the depth
	await _wait(0.3)
	await _turn_slowly(scope)
	await _pass(4.0)
	if absf(b.depth - scope) > 1.5 or "Surface!" in said:
		wrong.append("the vents, then the dial: %.1f m, %s" % [b.depth, said])

	await _on_the_surface()
	dial.turn(1.0)  # a hand on its way down when somebody else gives the order
	Net.send_command("dive")
	await _wait(0.8)
	if not b.main_vents_open or "Surface!" in said:
		wrong.append("a hand on the dial called off a dive: %s" % [said])

	await _on_the_surface()
	dial.turn(20.0)
	dial.let_go()
	await _pass(5.0)
	if absf(b.depth - b.depth_order) > 2.0 or b.depth < 28.0:
		wrong.append("the dial spun to 30 m: %.1f m, %s" % [b.depth, said])

	await _turn_slowly(scope)
	said.clear()
	dial.turn(-100.0)
	dial.let_go()
	await _pass(6.0)
	if not b.surfaced() or "Surface!" not in said:
		wrong.append("the dial turned right up did not surface her: %.1f m, %s" % [b.depth, said])
	Net.sim_event.disconnect(_heard)
	await _close()
	return wrong


func _all(boat: String) -> String:
	return "; ".join(await _in(boat))


func test_t_class() -> String: return await _all("t_class")
func test_s_class() -> String: return await _all("s_class")
func test_u_class() -> String: return await _all("u_class")
func test_v_class() -> String: return await _all("v_class")
