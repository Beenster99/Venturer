extends "res://stations/tests/test_stations.gd"
## Sailors at their places: they move, their hands come to rest on real things, and they notice what happens.


func _room() -> Node3D:
	return load("res://assets/boats/%s/interior.tscn" % boat).instantiate()


func _live(men: Array, seconds: float) -> void:
	for i in int(seconds / 0.05):
		for man: CrewFigure in men:
			man._process(0.05)


func _head(man: CrewFigure) -> float:
	return man.to_local(man.body.eyes()).y


func test_sailors_are_alive() -> String:
	await _open()
	await _wait(2.0)
	var crew: Node = player.get_parent()
	var men: Array = crew._watch.hands + crew._sailors.map(func(post: Array) -> CrewFigure: return post[0])
	men = men.filter(func(m: CrewFigure) -> bool: return m._path.is_empty() and m.is_here())
	var problems := []
	var names := {}
	for man: CrewFigure in crew._watch.hands + crew._sailors.map(func(post: Array) -> CrewFigure: return post[0]):
		if names.has(man.body.who):
			problems.append("there are two of " + man.body.who)
		names[man.body.who] = true
	player.set_physics_process(false)
	player.global_position = Vector3(0.0, 40.0, 0.0)
	var poses := {}
	var resting := 0
	for round_no in 12:
		_live(men, 10.0)
		for i in men.size():
			var man: CrewFigure = men[i]
			poses.get_or_add(i, {})[[man.manner.arms, man.manner.weight, man.manner.focus]] = true
			if not man.body.eyes().is_finite():
				problems.append("man %d has fallen apart" % i)
			for side in 2:
				if man.body.hands[side] == null or man.body._reach[side] < 1.0:
					continue
				resting += 1
				var hand: Vector3 = man.body._frame.global_transform * man.body._joint("hand_l" if side == 0 else "hand_r")
				if hand.distance_to(man.body.hands[side]) > 0.17:
					problems.append("man %d holds something %.2f m from his hand" % [i, hand.distance_to(man.body.hands[side])])
	for i: int in poses:
		if poses[i].size() < 4 and men[i]._grip == null:
			problems.append("man %d hardly moved in two minutes" % i)
	if resting < men.size():
		problems.append("hands rested on something only %d times" % resting)
	# A player walks up to him.
	var host: CrewFigure = men.filter(func(m: CrewFigure) -> bool: return m._stance == "stand" and m._grip == null)[0]
	player.global_position = host.global_transform * Vector3(0.7, 0.0, -0.6)
	_live([host], 0.4)
	if host.manner.focus.distance_to(player.global_position + Vector3.UP * 1.6) > 0.05:
		problems.append("he did not look at a player who came close")
	player.global_position = Vector3(0.0, 40.0, 0.0)
	# A depth charge close by: he ducks and holds on, then stands up again.
	_live([host], 6.0)
	var before := _head(host)
	crew._on_event({"type": "charge_explosion", "shock": 0.8, "bearing_deg": 90.0})
	_live([host], 0.3)
	if before - _head(host) < 0.06:
		problems.append("he did not duck: %.3f" % (before - _head(host)))
	if not host.manner.is_wary():
		problems.append("he was not wary afterwards")
	_live([host], 8.0)
	if absf(before - _head(host)) > 0.06:
		problems.append("he did not straighten up: %.3f" % (before - _head(host)))
	await _close()
	return "; ".join(problems)


func test_every_control() -> String:
	return ""


func test_walking() -> String:
	return ""


func test_periscope() -> String:
	return ""


func test_poses() -> String:
	return ""
