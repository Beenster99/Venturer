extends RefCounted
## The guns in a player's hands.


func _world(boat: String = "t_class", fit: Dictionary = {}) -> SimWorld:
	var options := {"seed": 5, "boat": boat, "date": "1943-07-10", "strays": false, "requests": []}
	if not fit.is_empty():
		options.campaign = {"fit": fit, "hull": 1.0, "equipment": {}, "leaks": [], "gun_rounds": 100, "torpedoes": {}, "skills": {}}
	var w := SimWorld.create("first_contact", options)
	w.ships.clear()
	w.traffic.clear()
	w.sensors.contacts.clear()
	w.air.setup(w, {})
	w.boat.depth = w.boat.spec().draught_m
	w.boat.depth_order = w.boat.depth
	w.boat.main_ballast = 0.0
	w.boat.main_vents_open = false
	w.boat.telegraph = "stop"
	w.boat.heading = 0.0
	w.boat.heading_order = 0.0
	w.environment.sea_state = 2.0
	w.clock.start_unix += 3600 * 12 - int(w.clock.time_of_day_h() * 3600.0)
	w._sunlight()
	w.command("surface")
	return w


func _seconds(w: SimWorld, count: float) -> void:
	for i in int(count * 5.0):
		w.tick()


func _steamer(w: SimWorld, bearing: float, range_m: float) -> SimShip:
	w._add_ship({"id": "x", "ship": "cargo_steamer", "bearing_deg": bearing, "range_m": range_m})
	var s: SimShip = w.ships[0]
	s.x = w.boat.x + sin(deg_to_rad(bearing)) * range_m
	s.y = w.boat.y + cos(deg_to_rad(bearing)) * range_m
	s.heading = bearing + 90.0
	s.base_course = s.heading
	return s


## The elevation that carries so far, found the way a range dial would give it.
static func _dial(w: SimWorld, range_m: float) -> float:
	var kind := w.gunnery.weapon("deck")
	var low := -3.0
	var high := 20.0
	for i in 30:
		var middle := (low + high) * 0.5
		if SimGunnery.flight(kind, middle).x < range_m:
			low = middle
		else:
			high = middle
	return low


func test_shells_reach_as_far_as_the_books_say() -> String:
	for boat: String in SimData.ids("boats"):
		var kind := SimData.weapon(SimData.boat(boat).gun.id)
		var far := SimGunnery.flight(kind, kind.elevation_deg[1])
		if absf(far.x - kind.range_m) > 20.0 or far.y < 15.0 or far.y > 45.0:
			return "%s: %s" % [kind.id, far]
		if not SimGunnery.flight(kind, 2.0).x > SimGunnery.flight(kind, 1.0).x + 300.0:
			return "%s does not shoot further when raised" % kind.id
	return ""


func test_one_player_at_each_gun() -> String:
	var w := _world()
	w.clock.set_players([1, 2])
	if not w.command("gun_take", {"gun": "deck", "on": true}, 1).ok or w.command("gun_take", {"gun": "deck", "on": true}, 2).ok:
		return "two at one gun, or none"
	if w.command("gun_lay", {"gun": "deck", "train_deg": 10.0, "elevation_deg": 1.0}, 2).ok or w.command("gun_trigger", {"gun": "deck", "on": true}, 1).ok:
		return "a stranger laid the gun, or it fired unloaded"
	w.command("gun_take", {"gun": "light", "on": true}, 1)
	var view: Dictionary = w.snapshot(["weapons"]).weapons.guns
	if view.deck.gunner != null or view.light.gunner != 1:
		return "he is at both guns"
	w.command("gun_take", {"gun": "deck", "on": true}, 2)
	w.clock.set_players([1])
	_seconds(w, 1)
	if w.gunnery.manned("deck"):
		return "someone who has left is still at the gun"
	w.command("dive")
	if w.gunnery.manned("light") or w.command("gun_take", {"gun": "light", "on": true}, 1).ok and not w.boat.surfaced():
		return "he was left on the bridge"
	return ""


## Three strokes load her, and no faster than the sailors do it. With the gun's crew up he only has to point and fire.
func test_loading_alone_and_with_the_crew() -> String:
	var took := []
	for crew: bool in [true, false]:
		var w := _world()
		if crew:
			w.command("gun", {"man": true})
			_seconds(w, 40)
		w.command("gun_take", {"gun": "deck", "on": true})
		_seconds(w, 3)
		if not crew and w.gunnery.guns.deck.load > 0.0:
			return "it loads itself"
		w.gunnery.guns.deck.load = 1.0
		w.command("gun_trigger", {"gun": "deck", "on": true})
		w.command("gun_trigger", {"gun": "deck", "on": false})
		var seconds := 0
		while not w.snapshot(["weapons"]).weapons.guns.deck.loaded and seconds < 60:
			if not crew:
				w.command("gun_load", {"gun": "deck"})
			_seconds(w, 1)
			seconds += 1
		took.append(seconds)
		var before := w.tubes.gun_rounds
		if not w.command("gun_trigger", {"gun": "deck", "on": true}).ok or w.tubes.gun_rounds != before - 1:
			return "it did not fire"
	return "" if took[0] >= 7 and took[0] <= 9 and took[1] >= took[0] - 1 and took[1] <= took[0] + 2 else "seconds to load: %s" % str(took)


func test_strokes_at_the_guns() -> String:
	var w := _world()
	w.gunnery.guns.deck.load = 0.0
	w.gunnery.in_drum = 0
	for i in 2:
		w.command("gun_load", {"gun": "deck"})
		_seconds(w, 1)
	var view: Dictionary = w.snapshot(["weapons"]).weapons.guns.deck
	if view.strokes != 2 or view.stage != "shut" or view.loaded:
		return "deck: %s" % view
	w.command("gun_load", {"gun": "deck"})
	_seconds(w, 1)
	view = w.snapshot(["weapons"]).weapons.guns.deck
	if not view.loaded or view.strokes != 0 or not w.command("gun_load", {"gun": "deck"}).ok:
		return "deck after three: %s" % view
	w.command("gun_load", {"gun": "light"})
	_seconds(w, 1)
	view = w.snapshot(["weapons"]).weapons.guns.light
	if view.strokes != 1 or view.stage != "on" or view.loaded:
		return "light: %s" % view
	w.command("gun_load", {"gun": "light"})
	_seconds(w, 6)
	view = w.snapshot(["weapons"]).weapons.guns.light
	return "" if view.loaded and view.strokes == 0 and view.load == 0.0 else "light after two: %s" % view


## Somebody steady who starts with the range one part in eight wrong and corrects from the splashes should do about as well as the sailors.
func test_a_steady_player_shoots_about_as_well_as_the_sailors() -> String:
	var hits := {"player": 0, "sailors": 0}
	for turn in 12:
		var far: float = [1200.0, 2000.0, 3000.0][turn % 3]
		for who: String in hits:
			var w := _world()
			w.rng.seed = turn + 100
			var s := _steamer(w, 40.0, far)
			var tally := {"hits": 0, "fall": {}}
			w.event_raised.connect(func(e: Dictionary) -> void:
				if e.type == "gun_hit" and e.by == "us":
					tally.hits += 1
				elif e.type == "shell_fall":
					tally.fall = e)
			w.command("gun", {"man": true})
			_seconds(w, 40)
			if who == "sailors":
				w.command("gun_target", {"contact": w.sensors.id_for("x"), "fire": true})
			else:
				w.command("gun_take", {"gun": "deck", "on": true})
			var guess := far * (1.125 if turn % 2 == 0 else 0.875)
			var hand := RandomNumberGenerator.new()
			hand.seed = turn
			for i in 180:
				s.health = 1.0
				if who == "player":
					if not tally.fall.is_empty():
						guess += {"short": 0.06, "over": -0.06}.get(tally.fall.fall, 0.0) * guess
						tally.fall = {}
					w.command("gun_lay", {"gun": "deck", "train_deg": w.bearing_to(s) - w.boat.heading + hand.randfn(0.0, 0.4), "elevation_deg": _dial(w, guess) + hand.randfn(0.0, 0.05)})
					if w.gunnery.shells.is_empty():
						w.command("gun_trigger", {"gun": "deck", "on": true})
				_seconds(w, 1)
			hits[who] += tally.hits
	var share := float(hits.player) / maxf(1.0, hits.sailors)
	return "" if share > 0.7 and share < 1.9 else "hits: %s" % str(hits)


func test_the_fall_of_shot_is_told_from_what_is_seen() -> String:
	var w := _world()
	var s := _steamer(w, 0.0, 2000.0)
	s.base_speed = 0.0
	s.speed = 0.0
	var falls := []
	w.event_raised.connect(func(e: Dictionary) -> void:
		if e.type == "shell_fall":
			falls.append(e.fall))
	w.command("gun_take", {"gun": "deck", "on": true})
	for shot: Array in [[0.0, 1300.0], [0.0, 3000.0], [9.0, 2000.0]]:
		w.command("gun_lay", {"gun": "deck", "train_deg": shot[0], "elevation_deg": _dial(w, shot[1])})
		_seconds(w, 3)
		w.gunnery.guns.deck.load = 1.0
		w.command("gun_trigger", {"gun": "deck", "on": true})
		_seconds(w, 15)
	return "" if falls == ["short", "over", "wide"] else str(falls)


## Machine guns frighten; the Oerlikon can kill. Nobody shoots down everything.
func test_aircraft_that_come_in_are_met_by_the_light_gun() -> String:
	var ends := {}
	for fit: Dictionary in [{}, {"name": "Test", "refits": ["oerlikon"]}]:
		var name := "vickers" if fit.is_empty() else "oerlikon"
		ends[name] = {"down": 0, "driven": 0, "bombed": 0}
		for turn in 24:
			var w := _world("t_class", fit)
			w.rng.seed = turn + 1
			w.air.setup(w, {"type": "hudson", "speed_kn": 150, "bombs": 1, "weapon": "sc250", "first_h": 900, "every_h": 900})
			var way := float(turn * 15)
			w.air.planes.append({"id": "a", "type": "hudson", "x": w.boat.x + sin(deg_to_rad(way)) * 4000.0, "y": w.boat.y + cos(deg_to_rad(way)) * 4000.0, "height": 45.0,
				"heading": SimUnits.wrap360(way + 180.0), "speed": 150.0, "state": "attack", "goal_x": w.boat.x, "goal_y": w.boat.y, "saw_s": w.clock.time_s(), "seen_s": -INF, "told": true, "bombs": 1, "until_s": 0.0})
			var told := []
			w.event_raised.connect(func(e: Dictionary) -> void: told.append(e.type))
			w.command("gun_take", {"gun": "light", "on": true})
			var hand := RandomNumberGenerator.new()
			hand.seed = turn
			for i in 60 * 5:
				if not w.air.planes.is_empty():
					var p: Dictionary = w.air.planes[0]
					var to := w.gunnery.lead(w, Vector3(p.x, p.y, p.height), SimGunnery.plane_way(p))
					w.command("gun_lay", {"gun": "light", "train_deg": SimUnits.wrap180(SimUnits.bearing(to.x, to.y) - w.boat.heading + hand.randfn(0.0, 1.5)),
						"elevation_deg": clampf(rad_to_deg(asin(to.z / to.length())) + hand.randfn(0.0, 1.0), -20.0, 90.0)})
					w.command("gun_trigger", {"gun": "light", "on": to.length() < 700.0})
				w.tick()
			ends[name].down += int("aircraft_shot_down" in told)
			ends[name].driven += int("aircraft_driven_off" in told)
			ends[name].bombed += int(w.ordnance.charges_dropped > 0)
	if ends.oerlikon.driven < 6 or ends.oerlikon.down > 14 or ends.oerlikon.bombed < 3 or ends.vickers.driven > 6 or ends.vickers.bombed < 16:
		return str(ends)
	return ""


func test_guns_are_saved_and_older_saves_get_them() -> String:
	var w := _world()
	w.command("gun_take", {"gun": "deck", "on": true})
	w.gunnery.guns.deck.load = 1.0
	w.command("gun_lay", {"gun": "deck", "train_deg": 60.0, "elevation_deg": 4.0})
	_seconds(w, 12)
	w.command("gun_trigger", {"gun": "deck", "on": true})
	var save := w.save_state()
	var again := SimWorld.from_save(save)
	if again.gunnery.shells.size() != 1 or absf(again.gunnery.guns.deck.train - 60.0) > 0.1:
		return "the shell was lost"
	_seconds(again, 20)
	if not again.gunnery.shells.is_empty():
		return "it never came down"
	save.parts.erase("gunnery")
	var old := SimWorld.from_save(save)
	return "" if old.snapshot(["weapons"]).weapons.guns.light.in_drum == 96 else "no guns after an older save"


func test_sailors_work_the_light_gun_until_a_player_wants_it() -> String:
	for fit: Dictionary in [{}, {"name": "Test", "refits": ["oerlikon"]}]:
		var w := _world("t_class", fit)
		w.air.setup(w, {"type": "hudson", "speed_kn": 150, "bombs": 1, "weapon": "sc250", "first_h": 900, "every_h": 900})
		w.air.planes.append({"id": "a", "type": "hudson", "x": w.boat.x + 3500.0, "y": w.boat.y, "height": 45.0, "heading": 270.0, "speed": 150.0, "state": "attack",
			"goal_x": w.boat.x, "goal_y": w.boat.y, "saw_s": w.clock.time_s(), "seen_s": w.clock.time_s(), "told": true, "bombs": 1, "until_s": 0.0})
		var bursts := []
		w.event_raised.connect(func(e: Dictionary) -> void:
			if e.type == "light_gun":
				bursts.append([e.firing, w.clock.time_s(), w.distance_to_point(w.air.planes[0].x, w.air.planes[0].y)]))
		_seconds(w, 5)
		var view: Dictionary = w.snapshot(["weapons"]).weapons.guns.light
		if not view.crewed or view.gunner != null or absf(view.train_deg - 90.0) > 6.0 or not bursts.is_empty():
			return "not laid on her: %s, %s" % [view, bursts]
		var before: int = view.rounds
		var i := 0
		while bursts.size() < 3 and i < 300:
			w.tick()
			i += 1
		if bursts.size() < 3 or not bursts[0][0] or bursts[1][0] or bursts[1][1] - bursts[0][1] > 2.3 or bursts[0][2] > view.range_m * 1.35:
			return "bursts: %s" % str(bursts)
		if w.snapshot(["weapons"]).weapons.guns.light.rounds >= before:
			return "no ammunition was used"
		if not w.command("gun_take", {"gun": "light", "on": true}).ok:
			return "they would not let go"
		view = w.snapshot(["weapons"]).weapons.guns.light
		if view.crewed or view.firing or view.gunner != 1:
			return "after a player took it: %s" % view
		w.command("gun_take", {"gun": "light", "on": false})
		w.command("dive")
		_seconds(w, 1)
		if w.snapshot(["weapons"]).weapons.guns.light.crewed:
			return "somebody was left at the gun"
	return ""
