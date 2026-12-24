extends "res://player/rehearsal.gd"
## A pretend player in a badly damaged boat, working only through the real controls. job "repair" walks the boat to every
## fire and leak and works at it. job "home" brings her up by hand and gets her under way.

const LIMIT_S := 900.0

var _doorways: Array = []      # [z, control]
var _floor := 0


func play() -> String:
	_player = get_tree().get_first_node_in_group("local_player")
	if _player == null:
		return "there is no player in the boat"
	_stations = _player.stations
	Net.command_refused.connect(_on_refused)
	Net.sim_event.connect(_on_event)
	await _wait(1.0)
	if job == "home":
		_learn_the_deck()
		await _bring_her_up()
	else:
		for control: BoatControl in _stations.controls.values():
			if control.id.begins_with("door_") and control.part.global_position.y < 2.0:
				_doorways.append([control.part.global_position.z, control])
		var plan: DeckPlan = _player.get_parent().get_node("WatchBill").plan
		while not plan.ready:
			await _wait(0.5)
		for cell: Vector2i in plan.cells:
			_cells[cell] = true
		_say("aboard, with %.0f square metres of deck to walk on" % (_cells.size() * CELL * CELL))
		await _mend_everything()
	_let_go_of_everything()
	for what: String in _trouble:
		_say("trouble, %d times: %s" % [_trouble[what], what])
	return _failed


## No step leads through a shut door.
func _may_step(from: Vector2i, to: Vector2i) -> bool:
	for way: Array in _doorways:
		if (from.y * CELL - way[0]) * (to.y * CELL - way[0]) <= 0.0 and from.y != to.y and way[1].current() != true:
			return false
	return true


func _mend_everything() -> void:
	var from := _now()
	while _failed == "" and _now() - from < LIMIT_S:
		var worst := _worst()
		if worst.is_empty():
			_say("no fire and no leak left aboard")
			return
		var fitting: String = "extinguisher_" + worst.id if worst.fire > 0.0 else "leak_%s_1" % worst.id
		if not _stations.controls.has(fitting):
			_failed = "%s has nothing to work with" % worst.id
			return
		_say("to the %s: %s, water %.0f%%" % [worst.name.to_lower(), "fire" if worst.fire > 0.0 else "leak", worst.water * 100.0])
		if not await _open_the_way(_stations.controls[fitting].part.global_position.z) or not await _go_to(fitting):
			continue
		_key("interact", 1.0)
		var began := _now()
		while _now() - began < 400.0:
			await _wait(0.5)
			var now := _room(worst.id)
			if _player.mode != LocalPlayer.Mode.HOLD:
				_trouble_with("let go of " + fitting)
				break
			if (now.fire <= 0.0) if worst.fire > 0.0 else (now.leak_tps <= 0.0):
				_say("%s, after %.0f s" % ["the fire is out" if worst.fire > 0.0 else "the leak is stopped", _now() - began])
				break
		_key("interact", 0.0)
		await _wait(0.5)
	if _failed == "":
		_failed = "still not put right after %.0f minutes: %s" % [LIMIT_S / 60.0, _worst()]


func _room(id: String) -> Dictionary:
	for c: Dictionary in Net.snapshot.damage.compartments:
		if c.id == id:
			return c
	return {}


## A fire before a leak, and the nearer first. The conning tower is left to the sailors.
func _worst() -> Dictionary:
	var best := {}
	var least := INF
	for c: Dictionary in Net.snapshot.damage.compartments:
		if c.id == "conning_tower" or (c.fire <= 0.0 and c.leak_tps <= 0.0):
			continue
		var fitting: String = ("extinguisher_%s" if c.fire > 0.0 else "leak_%s_1") % c.id
		var away: float = absf(_stations.controls[fitting].part.global_position.z - _player.global_position.z) if _stations.controls.has(fitting) else 200.0
		away -= 500.0 * float(c.fire > 0.0)
		if away < least:
			least = away
			best = c
	return best


## Opens each shut door between here and there, the nearest first. The sailors shut them again behind him.
func _open_the_way(z: float) -> bool:
	for attempt in 24:
		var here := _player.global_position.z
		var shut: Array = _doorways.filter(func(w: Array) -> bool: return (w[0] - here) * (w[0] - z) < 0.0 and w[1].current() != true)
		if shut.is_empty():
			return true
		shut.sort_custom(func(a: Array, b: Array) -> bool: return absf(a[0] - here) < absf(b[0] - here))
		var door: BoatControl = shut[0][1]
		if not await _go_to(door.id):
			return false
		if door.current() != true:
			await _tap("interact")
		# Through before anybody shuts it.
		var beyond := Vector2i(0, roundi((shut[0][0] + signf(z - here) * 0.9) / CELL))
		var steps := {}
		for i in 20:
			await _wait(0.1)
			if door.current() == true:
				break
		steps = _distances()
		var near: Vector2i = Vector2i.MAX
		for cell: Vector2i in steps:
			if absi(cell.y - beyond.y) < 2 and (near == Vector2i.MAX or absi(cell.x) < absi(near.x)):
				near = cell
		if near == Vector2i.MAX or not await _walk_to(near, steps):
			_trouble_with("%s did not let him through" % door.id)
	return false


func _bring_her_up() -> void:
	await _set_to("depth_order", 0.0)
	_say("ordered up from %.0f m" % Net.snapshot.boat.depth_m)
	if _failed == "" and not Net.snapshot.systems.blowing:
		if not await _switch("blow_main", true):
			_failed = ""  # refused is fine: she may be light enough
	var until := _now() + 900.0
	while _now() < until and not Net.snapshot.boat.surfaced:
		await _wait(1.0)
	if not Net.snapshot.boat.surfaced:
		_failed = "she would not come up: %.0f m" % Net.snapshot.boat.depth_m
		return
	_say("on the surface")
	await _set_to("telegraph_port", (_stations.controls.telegraph_port.entry.options as Array).find("half"))
