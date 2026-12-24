extends RefCounted
## Light room by room: a compartment without power goes dark and is left with what runs from a battery, glass bursts
## under close charges, and the setting that softens flashes is kept to.

const BOATS := ["t_class", "u_class", "v_class", "s_class"]
const ROOMS := ["tube_space", "stowage", "messes", "wardroom", "control_room", "engine_room", "motor_room", "after_ends"]


func test_a_room_without_power_goes_dark_and_only_that_room() -> String:
	return await _each(func(boat: BoatInterior) -> String:
		boat.set_damage(_damage({"messes": {"power": false}}))
		for i in 80:
			boat._process(0.1)
		var here := _light_in(boat, "messes")
		var there := _light_in(boat, "engine_room")
		if here.white > 0.0: return "the ordinary lamps still burn without power"
		if here.hand <= 0.0: return "no hand lamp in the dark"
		if here.red <= 0.0: return "no emergency red"
		if there.white <= 0.0 or there.hand > 0.0: return "the engine room lost its light too"
		boat.set_damage(_damage({}))
		for i in 80:
			boat._process(0.1)
		here = _light_in(boat, "messes")
		return "" if here.white > 0.0 and here.hand == 0.0 else "the light did not come back")


func test_every_compartment_has_a_hand_lamp() -> String:
	return await _each(func(boat: BoatInterior) -> String:
		var without := ROOMS.filter(func(id: String) -> bool: return not boat._lamps.any(func(l: Dictionary) -> bool: return l.kind == "hand" and l.room == id))
		return "" if without.is_empty() else "none in " + ", ".join(without))


func test_close_charges_burst_some_glass_and_never_all() -> String:
	return await _each(func(boat: BoatInterior) -> String:
		if boat._light.burst(boat._lamps, {"id": 1, "t": 10.0, "shock": 0.3}) > 0: return "a distant charge burst glass"
		var gone := 0
		for i in 40:
			gone += boat._light.burst(boat._lamps, {"id": 2 + i, "t": 10.0, "shock": 1.0})
		if gone == 0: return "forty close charges broke nothing"
		for id: String in ROOMS:
			var ordinary := boat._lamps.filter(func(l: Dictionary) -> bool: return l.room == id and l.kind in ["white", "shade"])
			if ordinary.size() > 0 and ordinary.all(func(l: Dictionary) -> bool: return l.get("broken", false)): return "no lamp left in the " + id
		if boat._light.mend(100.0): return "new glass during the attack"
		if not boat._light.mend(2000.0): return "nobody fitted new glass"
		return "" if boat._lamps.all(func(l: Dictionary) -> bool: return not l.get("broken", false)) else "some stay broken")


func test_everyone_sees_the_same_lamps_burst() -> String:
	var seen: Array = []
	for i in 2:
		var boat := await _aboard("t_class")
		boat._light.burst(boat._lamps, {"id": 77, "t": 10.0, "shock": 1.0})
		seen.append(boat._lamps.map(func(l: Dictionary) -> bool: return l.get("broken", false)))
		boat.free()
	return "" if seen[0] == seen[1] and seen[0].has(true) else "two crews saw different lamps burst"


func test_lamps_dip_once_when_flashes_are_reduced() -> String:
	var boat := await _aboard("t_class")
	var turns := {}
	for calm: bool in [true, false]:
		boat._calm = calm
		boat.set_damage(_damage({"engine_room": {"fire": 0.6}}))
		boat.shake(1.0)
		var lamp: Dictionary = boat._lamps.filter(func(l: Dictionary) -> bool: return l.kind == "white" and l.room == "engine_room")[0]
		var last: float = lamp.light.light_energy
		var rising := false
		turns[calm] = 0
		for i in 240:
			boat._process(1.0 / 60.0)
			var now: float = lamp.light.light_energy
			if absf(now - last) > 0.0001 and (now > last) != rising:
				rising = now > last
				turns[calm] += 1
			last = now
	boat.free()
	return "" if turns[true] <= 2 and turns[false] > 6 else "changes of direction: calm %d, full %d" % [turns[true], turns[false]]


func _damage(changes: Dictionary) -> Dictionary:
	return {"compartments": ROOMS.map(func(id: String) -> Dictionary:
		return {"id": id, "power": true, "fire": 0.0, "water": 0.0}.merged(changes.get(id, {}), true))}


func _light_in(boat: BoatInterior, room: String) -> Dictionary:
	var sum := {"white": 0.0, "chart": 0.0, "shade": 0.0, "dial": 0.0, "red": 0.0, "hand": 0.0}
	for lamp in boat._lamps:
		if lamp.room == room and lamp.light.visible:
			sum[lamp.kind] += lamp.light.light_energy
	return sum


func _aboard(id: String) -> BoatInterior:
	var tree := Engine.get_main_loop() as SceneTree
	var boat: BoatInterior = load("res://assets/boats/%s/interior.tscn" % id).instantiate()
	tree.root.add_child(boat)
	await tree.physics_frame
	return boat


func _each(check: Callable) -> String:
	var problems := PackedStringArray()
	for id: String in BOATS:
		var boat := await _aboard(id)
		var said: String = check.call(boat)
		boat.free()
		if said != "":
			problems.append(id + ": " + said)
	return "; ".join(problems)
