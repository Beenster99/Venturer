extends Node
## STUB by lead: enough moving values for other areas to build against. Owned by the sim thread.
## Host runs the simulation; clients only receive `view`. The public members below are the contract.

const TIME_SCALES: Array[int] = [1, 2, 5, 10, 30, 60]
var view: Dictionary = {}
var running := false


func start(session: Dictionary) -> void:
	view = JSON.parse_string(FileAccess.get_file_as_string("res://core/example_view.json"))
	view.t = 0.0
	view.boat.class_id = session.boat
	running = true


func stop() -> void:
	running = false
	view = {}


func pause(on: bool) -> void:
	running = not on


## Called by anyone, on any machine. Net carries it to the host, which calls execute().
func order(order_name: String, args: Dictionary = {}) -> void:
	Net.send_order(order_name, args)


## Host only. Returns "" when accepted, otherwise a short reason to show the player.
func execute(order_name: String, args: Dictionary, _peer_id: int) -> String:
	match order_name:
		"helm.course": view.boat.course_ordered = fposmod(args.deg, 360.0)
		"helm.telegraph": view.boat.telegraph = int(args.step)
		"dive.depth": view.boat.depth_ordered = args.m
		"scope.raise": view.boat.periscope = 1.0 if args.up else 0.0
		"time.request": view.time_scale = args.scale
	return ""


## Clients: Net calls this with each snapshot from the host.
func apply_snapshot(snapshot: Dictionary) -> void:
	view = snapshot
	Events.view_updated.emit(view)


func next_scale(direction: int) -> int:
	var i := TIME_SCALES.find(int(view.get("time_scale", 1)))
	return TIME_SCALES[clampi(i + direction, 0, TIME_SCALES.size() - 1)]


func _physics_process(delta: float) -> void:
	if not running:
		return
	var dt := delta * float(view.time_scale)
	view.t += dt
	var b: Dictionary = view.boat
	b.heading = fposmod(b.heading + clampf(angle_difference(deg_to_rad(b.heading), deg_to_rad(b.course_ordered)), -0.02, 0.02) * 30.0 * dt, 360.0)
	b.depth = move_toward(b.depth, b.depth_ordered, 0.3 * dt)
	b.speed = move_toward(b.speed, b.telegraph * 1.2, 0.05 * dt)
	Events.view_updated.emit(view)
