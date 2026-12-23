class_name SimTestCrew
extends SimStandIn
## A whole simulated crew that has settled on one response and sees it through, firing included.
## Used to check that no response is always right. Not used in play.

var policy := "hide"
var fired_at := -1.0
var salvoes := 0
var salvo_from := 0
var left_at := -1.0


func _init(for_world: SimWorld, chosen: String) -> void:
	super(for_world)
	policy = chosen
	stance = chosen
	world.command("stance", {"choice": chosen}, player)


func step() -> void:
	var due := world.clock.time_s() >= _next_s
	super()
	if policy == "defend" and stance == "run" and _now - left_at > 420.0:
		stance = "hide"
	if due and world.outcome.is_empty() and stance in ["attack", "defend"]:
		_consider_firing()


func _consider_firing() -> void:
	var f: Dictionary = _s.solution
	var ready: Array = []
	for t in _s.weapons.tubes:
		if t.state == "ready":
			ready.append(t.id)
	if world.stats.fired > salvo_from and f.fire_order == null:
		salvo_from = world.stats.fired
		salvoes += 1
		fired_at = _now
	if policy == "attack" and world.fire_control.target != "" and _firing >= 0.0 and salvoes == 0:
		var prey := _prey()
		if not prey.is_empty() and absf(SimUnits.wrap180(prey.course_deg - prey.bearing_deg)) < 60.0 and prey.range_m > 1500.0:
			_leave()  # she has gone by
			return
	if salvoes > 0 and (policy == "attack" or world.tubes.loaded_tubes().size() < 2 or "escort" in world.stats.sunk):
		_leave()
		return
	if f.fire_order != null or ready.is_empty() or f.contact == null:
		return
	var close := 1100.0 if policy == "defend" else 1900.0
	var soon: bool = f.time_to_fire_s != null and f.time_to_fire_s < 60.0
	var good: bool = soon and f.hit_chance > (0.16 if policy == "defend" else 0.28) and f.torpedo_run_m < close
	if not good or (fired_at > 0.0 and _now - fired_at < 45.0):
		return
	world.command("solve", {}, player)
	var salvo := 2 if policy == "defend" else 4
	world.command("fire_on_angle", {"tubes": ready.slice(0, salvo), "interval_s": 3.0 if policy == "defend" else 8.0}, player)


func _leave() -> void:
	stance = "run" if policy == "defend" else "hide"
	left_at = _now
	world.command("periscope", {"raise": "none"}, player)
