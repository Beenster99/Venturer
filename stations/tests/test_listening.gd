extends RefCounted
## A player who holds the hydrophone still on one ship learns her propellers, and hears her change speed.


func _heard(sounds: Array, sweep := false) -> Dictionary:
	return {"works": true, "auto_sweep": sweep, "bearing_deg": 40.0, "sounds": sounds}


func _ship(key: String, trait_: String, rpm: float, strength: float) -> Dictionary:
	return {"key": key, "kind": "turbine", "trait": trait_, "rpm": rpm, "strength": strength}


func test_he_tells_one_from_another() -> String:
	var watch := ListeningWatch.new()
	var problems := []
	for t in 40:
		watch.hear(_heard([_ship("a", "tick", 200, 0.6), _ship("b", "whine", 300, 0.2)], true), t * 0.5)
	if not watch.known.is_empty():
		problems.append("he learned a ship while the sailor swept")
	for t in range(40, 48):
		watch.hear(_heard([_ship("a", "tick", 200, 0.6), _ship("b", "whine", 300, 0.2)]), t * 0.5)
	if watch.known.size() != 1 or ListeningWatch.mark(watch.known[0]) != "Propellers with a tick" or watch.known[0].rpm > 0.0:
		problems.append("after four seconds he should know her mark and not her turns: %s" % [watch.known])
	for t in range(48, 64):
		watch.hear(_heard([_ship("a", "tick", 200, 0.6), _ship("b", "whine", 300, 0.2)]), t * 0.5)
	if ListeningWatch.turns(watch.entry("a")) != "200 turns a minute":
		problems.append("he counts " + ListeningWatch.turns(watch.entry("a")))
	for t in range(64, 90):
		watch.hear(_heard([_ship("a", "tick", 200, 0.1), _ship("b", "whine", 300, 0.7)]), t * 0.5)
	if ListeningWatch.mark(watch.entry("b")) != "Propellers with a whine" or watch.known.size() != 2:
		problems.append("the second is not told from the first: %s" % [watch.known])
	return "; ".join(problems)


func test_he_hears_her_slow_and_speed_up() -> String:
	var watch := ListeningWatch.new()
	var problems := []
	var rpm := 240.0
	var heard_at := -1.0
	for t in 200:
		if t > 60:
			rpm = move_toward(rpm, 90.0, 2.5)      # as an escort eases down to listen
		watch.hear(_heard([_ship("a", "even", rpm, 0.5)]), t * 0.5)
		if heard_at < 0.0 and t > 60 and watch.entry("a").change < 0:
			heard_at = (t - 60) * 0.5
		if t <= 60 and not watch.entry("a").is_empty() and watch.entry("a").change != 0:
			problems.append("he heard a change that was not there")
	if heard_at < 0.0 or heard_at > 5.0:
		problems.append("he heard her slow after %.1f s" % heard_at)
	for t in range(200, 300):
		watch.hear(_heard([_ship("a", "even", rpm, 0.5)]), t * 0.5)
	if ListeningWatch.turns(watch.entry("a")) != "90 turns a minute":
		problems.append("steady again he says " + ListeningWatch.turns(watch.entry("a")))
	# Away, and back to find her faster.
	for t in range(300, 320):
		watch.hear(_heard([]), t * 0.5)
	if watch.says() != "Nothing here but the sea":
		problems.append("with nothing to hear he says " + watch.says())
	for t in range(320, 330):
		watch.hear(_heard([_ship("a", "even", 260.0, 0.5)]), t * 0.5)
	if watch.entry("a").change != 1:
		problems.append("back on her he does not notice that she is faster")
	return "; ".join(problems)
