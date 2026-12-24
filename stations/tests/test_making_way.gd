extends "res://stations/tests/test_stations.gd"
## A player walks the length of the boat and back: the men in the way step aside for them, and go back to their places after.


func _room() -> Node3D:
	return load("res://assets/boats/%s/interior.tscn" % boat).instantiate()


## Walks there and counts the men the player goes through: [how many, the closest].
func _stroll(men: Array, plan: DeckPlan, way: Array[Vector3]) -> Dictionary:
	var met := {}
	var at := player.global_position
	for corner in way:
		while at.distance_to(corner) > 0.05:
			var going := (corner - at).normalized() * LocalPlayer.WALK_SPEED
			at = at.move_toward(corner, going.length() * 0.05)
			CrewFigure.passers = [[at, going]]
			for man: CrewFigure in men:
				if absf(man.position.z - at.z) < 4.0:
					man._process(0.05)
					met[man] = minf(met.get(man, INF), Vector2(man.position.x - at.x, man.position.z - at.z).length())
	return met


func test_men_step_aside() -> String:
	await _open()
	await _wait(2.0)
	var crew: Node = player.get_parent()
	crew.set_process(false)
	crew._watch.set_process(false)
	crew._tell_who_comes()
	var plan: DeckPlan = crew._watch.plan
	var men: Array = CrewFigure.standing.keys().filter(func(m: CrewFigure) -> bool: return m._path.is_empty() and m.is_here() and m._stance != "sit")
	for man: CrewFigure in men:
		man.set_process(false)
	player.set_physics_process(false)
	var ends := [INF, -INF]
	for cell: Vector2i in plan.cells:
		ends = [minf(ends[0], cell.y * DeckPlan.CELL), maxf(ends[1], cell.y * DeckPlan.CELL)]
	player.global_position = plan.path(Vector3.ZERO, Vector3(0.0, 0.0, ends[0] + 1.0))[-1]
	var way := plan.path(player.global_position, Vector3(0.0, 0.0, ends[1] - 1.0))
	if way.is_empty():
		return "there is no way through the boat"
	var problems := []
	var homes := men.map(func(m: CrewFigure) -> Vector3: return m.position)
	var met := _stroll(men, plan, way)
	var brushed := 0
	var in_way := 0
	for i in men.size():
		var line := INF
		var from: Vector3 = player.global_position
		for corner in way:
			line = minf(line, Geometry2D.get_closest_point_to_segment(Vector2(homes[i].x, homes[i].z), Vector2(from.x, from.z), Vector2(corner.x, corner.z)).distance_to(Vector2(homes[i].x, homes[i].z)))
			from = corner
		if line < 0.40:
			in_way += 1
			print("    %s at %s: %.2f m from the way, passed at %.2f m" % [men[i].body.who, homes[i], line, met.get(men[i], INF)])
			brushed += int(met.get(men[i], INF) < 0.28)
		if met.get(men[i], INF) < minf(line - 0.05, 0.32):
			problems.append("%s stepped into the way at %s, %.2f m" % [men[i].body.who, homes[i], met[men[i]]])
	print("    %d of %d men stood in the way, %d were brushed against" % [in_way, men.size(), brushed])
	if brushed > in_way / 4:
		problems.append("%d of %d men did not make way" % [brushed, in_way])
	CrewFigure.passers = []
	for i in men.size():
		for step in 60:
			men[i]._process(0.05)
		if men[i].position.distance_to(homes[i]) > 0.05:
			problems.append("%s did not go back to his place" % men[i].body.who)
	await _close()
	return "\n".join(problems)


func test_every_control() -> String:
	return ""


func test_walking() -> String:
	return ""


func test_periscope() -> String:
	return ""


func test_poses() -> String:
	return ""
