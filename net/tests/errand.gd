extends "res://net/tests/mender.gd"
## Pretend players who carry out what the staff asks, only through the real controls. The host's copy does the thinking
## (skipper.gd) and passes the orders on through a file, as a captain would by voice.
## job "errand" does everything, "errand_helm" works the control room, "errand_bridge" the bridge, the periscope and the tubes.
## "errand_third" is there for company: he walks about, listens on the hydrophone and agrees to the clock.

const BY_HELM := ["crash_dive", "dive", "surface", "depth", "helm", "telegraph", "silent_running", "propulsion", "end_patrol"]
const BY_BRIDGE := ["pick_up", "folboat_launch", "report_contact", "gun_target", "gun", "signal_lamp", "look"]
const ON_BRIDGE := ["pick_up", "folboat_launch", "gun_target", "gun", "signal_lamp"]
const BORED_S := 600.0

var share := ""                ## the file the orders are passed through
var _skipper: TestSkipper
var _said_lines := 0
var _clock := 0.0              ## the player's own time, in seconds since the patrol began
var _idle_from := 0.0
var _busy_s := 0.0
var _idle := []                ## [from, to, doing] of every long wait
var _astern_until := -100.0
var _rates := {}               ## the player's seconds at each speed of the ship's clock
var _orders := {}
var _read := 0.0
var _step_wait := 0.0
var _not_before := {}
var _stumbles := 0
var _turn := 0
var _told := 5.0
var _held := {}                ## the player's seconds spent slower than wanted, by the reason the clock gives


func play() -> String:
	_player = get_tree().get_first_node_in_group("local_player")
	if _player == null:
		return "there is no player in the boat"
	_stations = _player.stations
	Net.command_refused.connect(_on_refused)
	Net.sim_event.connect(_on_event)
	if Net._world is SimWorld:
		_skipper = TestSkipper.new(Net._world)
	while Net.snapshot.is_empty():
		await get_tree().process_frame
	await _wait(1.0)
	_learn_the_deck()
	_say("aboard")
	if job not in ["errand_helm", "errand_third"]:
		await _prepare()
	var known := {}
	var last_time: Variant = Net.get_options().get("campaign_debrief")  # an earlier patrol's stays until the next is told
	while _failed == "":
		if Net.snapshot.get("boat", {}).is_empty() or not Net.snapshot.boat.alive:
			_failed = "the boat was lost"
			break
		if Net.get_state() != "in_patrol" or Net.get_options().get("campaign_debrief") != last_time:
			break
		for r: Dictionary in Net.snapshot.requests.list:
			for fact: String in r.facts:
				if not known.has(fact):
					known[fact] = true
					_say("noted: " + fact)
			if r.result != null and not known.has(str(r.result)):
				known[str(r.result)] = true
				_say("result: " + str(r.result))
		var from := _clock
		if haste:
			Engine.time_scale = WORK_SPEED
		var did := await _do_something()
		# Being jostled off a control is no reason to give up. The next try may go better.
		if _failed.begins_with("could not walk") or "would not go" in _failed:
			_trouble_with(_failed)
			_stumbles += 1
			if _stumbles < 6:
				_failed = ""
		elif did:
			_stumbles = 0
		if did:
			_busy_s += _clock - from
			if from - _idle_from > BORED_S:
				_idle.append([roundi(_idle_from), roundi(from), _what()])
			_idle_from = _clock
		if haste:
			Engine.time_scale = 2.0 * WAIT_SPEED if _is_idle() else WORK_SPEED
		await _wait(0.4)
	if _clock - _idle_from > BORED_S:
		_idle.append([roundi(_idle_from), roundi(_clock), _what()])
	_let_go_of_everything()
	_say("the player's time %d min, busy %d min, waits over ten minutes %s, by speed %s" % [roundi(_clock / 60.0), roundi(_busy_s / 60.0), _idle,
		_rates.keys().map(func(k: int) -> String: return "%dx %d min" % [k, roundi(_rates[k] / 60.0)])])
	_say("held back: %s" % [_held.keys().map(func(k: String) -> String: return "%s %d min" % [k, roundi(_held[k] / 60.0)])])
	for what: String in _trouble:
		_say("trouble, %d times: %s" % [_trouble[what], what])
	return _failed


## One line on how things stand, for whoever reads the test's output.
func _log() -> String:
	var s := Net.snapshot
	var away := -1.0
	for r: Dictionary in s.requests.list:
		if r.place != null:
			away = Vector2(r.place.x_m - s.boat.x_m, r.place.y_m - s.boat.y_m).length()
	var sinking := ""
	if s.boat.ordered_depth_m != null and s.boat.depth_m > maxf(s.boat.ordered_depth_m, 12.0) + 8.0:
		sinking = " TOO DEEP: ordered %.0f m, Q tank %.1f, %.1f t heavy, %.1f t of water aboard, air %.2f, %s" % [s.boat.ordered_depth_m, s.systems.q_tank, s.systems.trim_error_t,
			s.damage.compartments.reduce(func(sum: float, c: Dictionary) -> float: return sum + c.water_t, 0.0), s.boat.get("hp_air", s.systems.get("hp_air", -1.0)), Net._stand_in_stations]
	if s.boat.speed_kn < 0.3 and s.boat.telegraph != "stop":
		sinking += " NOT MOVING: telegraph %s, %s, aground %s, %.1f m under the keel, vents %s, battery %.2f, %s" % [s.boat.telegraph, s.boat.propulsion, s.boat.get("aground", "?"),
			s.boat.get("under_keel_m", -1.0), s.systems.main_vents_open, s.systems.battery, s.get("machinery", {})]
	return "%.2f h, %dx of %d, %s, %.0f m from it, %.0f m deep, %.1f kn, threat %s, contacts %s, wants %s%s" % [s.clock.time_of_day_h, s.clock.multiplier, _orders.rate, _what(), away, s.boat.depth_m,
		s.boat.speed_kn, s.threat.level, s.contacts.filter(func(c: Dictionary) -> bool: return c.status == "tracked").map(func(c: Dictionary) -> int: return int(c.range_m)),
		_orders.wants.keys().filter(func(n: String) -> bool: return not _is_so(n, _orders.wants[n])), sinking]


## Nothing to carry out, and time running as fast as it will: the test need not sit through it.
func _is_idle() -> bool:
	return not _orders.get("attacking", false) and int(Net.snapshot.get("clock", {}).get("multiplier", 1)) >= mini(int(_orders.get("rate", 1)), int(Net.snapshot.get("clock", {}).get("max_multiplier", 1)))


func _what() -> String:
	return _orders.get("stage", "")


func _process(delta: float) -> void:
	if _stations == null or Net.snapshot.is_empty() or Net.get_state() != "in_patrol":
		return
	_clock += delta
	var rate := int(Net.snapshot.clock.multiplier)
	_rates[rate] = _rates.get(rate, 0.0) + delta
	if rate < int(_orders.get("rate", 1)):
		var why := str(Net.snapshot.clock.limit_reason)
		_held[why] = _held.get(why, 0.0) + delta
	if _skipper != null:
		_skipper.think()
		for i in range(_said_lines, _skipper.crew.log_lines.size()):
			_say("skipper: " + str(_skipper.crew.log_lines[i]))
		_said_lines = _skipper.crew.log_lines.size()
		_get_her_off()
		_orders = {"wants": {}, "attacking": _skipper.crew.attacking, "rate": _pace_wanted(), "stage": _skipper.crew.stage + ", " + _skipper.crew.aim}
		for name: String in _skipper.wants:
			_orders.wants[name] = _skipper.wants[name].args
		if _clock < _astern_until:
			_orders.wants["telegraph"] = {"order": "slow_astern"}
			_orders.rate = 1
	if _skipper != null and _clock >= _told:
		_told = _clock + 60.0
		_say(_log())
	_read -= delta
	if _read > 0.0 or share == "":
		return
	_read = 0.25 * Engine.time_scale
	if _skipper != null:
		var file := FileAccess.open(share + ".new", FileAccess.WRITE)
		file.store_string(JSON.stringify(_orders))
		file.close()
		DirAccess.rename_absolute(share + ".new", share)
	elif FileAccess.file_exists(share):
		var found: Variant = JSON.parse_string(FileAccess.get_file_as_string(share))
		if found is Dictionary:
			_orders = found


## She lies on the shoal and does not move for all that is ordered: a few minutes astern.
func _get_her_off() -> void:
	var b: Dictionary = Net.snapshot.boat
	if _clock > _astern_until + 60.0 and float(b.get("under_keel_m", 9.0)) < 0.3 and absf(b.speed_kn) < 0.2 and b.telegraph not in ["stop", "slow_astern"]:
		_astern_until = _clock + 200.0
		_say("aground, going astern")


## How fast sensible players would let the clock run.
func _pace_wanted() -> int:
	var s := Net.snapshot
	var nearest := INF
	for c: Dictionary in s.contacts:
		if c.status in ["tracked", "fading"]:
			nearest = minf(nearest, c.range_m)
	if s.threat.level in ["hunted", "under_attack"]:
		return 5
	if _skipper.crew.attacking:
		return 1 if nearest < 4000.0 else 5
	if s.requests.folboat == "getting ready" or s.weapons.gun.manned or _skipper.wants.has("pick_up") or _skipper.wants.has("report_contact"):
		return 5
	for o: Dictionary in s.sea.objects:
		if o.kind == "raft" and s.boat.surfaced and s.requests.list.any(func(r: Dictionary) -> bool: return r.kind == "rescue" and r.result == null):
			return 1 if o.range_m < 700.0 else 5      # she must be laid alongside with the way off her
	if nearest < 6000.0:
		return 15
	for r: Dictionary in s.requests.list:
		if r.place != null and r.result == null and Vector2(r.place.x_m - s.boat.x_m, r.place.y_m - s.boat.y_m).length() < 6000.0:
			return 60 if _skipper.crew.stage == "waiting" or s.boat.telegraph == "stop" else 15
	return 60


func _do_something() -> bool:
	if await _see_to_the_clock():
		return true
	if _orders.is_empty():
		return false
	var wants: Dictionary = _orders.get("wants", {})
	if job == "errand_third":
		return await _keep_company()
	if _orders.get("attacking", false):
		_captain.look(Net.snapshot)
		var target := _captain.quarry()
		if not target.is_empty():
			var before := _clock
			if job != "errand_bridge" and not wants.has("crash_dive"):
				if not await _below():
					return true
				await _steer_for(target)
			if job != "errand_helm":
				if not await _below():
					return true
				await _attack(target)
			if _fired > 0:
				_salvo.erase("caps")
			return _clock - before > 0.5
	for name: String in (BY_BRIDGE if job == "errand_bridge" else BY_HELM if job == "errand_helm" else BY_HELM + BY_BRIDGE):
		if wants.has(name) and _clock >= _not_before.get(name, 0.0) and not _is_so(name, wants[name]):
			await _carry_out(name, wants[name])
			_not_before[name] = _clock + 2.0
			return true
	return false


## Whether the boat is already doing it.
func _is_so(name: String, args: Dictionary) -> bool:
	var s := Net.snapshot
	var b: Dictionary = s.boat
	var going_down: bool = b.ordered_depth_m != null and b.ordered_depth_m > 6.0
	match name:
		"helm":
			return b.ordered_heading_deg != null and absf(wrapf(args.heading_deg - b.ordered_heading_deg, -180.0, 180.0)) < 8.0
		"telegraph":
			return b.telegraph == args.order
		"depth":
			return b.ordered_depth_m != null and absf(b.ordered_depth_m - args.depth_m) < 2.5
		"surface":
			return b.surfaced or not going_down
		"dive", "crash_dive":
			return not b.surfaced or going_down
		"propulsion":
			return b.propulsion == args.mode or (args.mode == "diesel" and (b.propulsion.begins_with("diesel") or not b.surfaced))
		"silent_running":
			return s.systems.silent_running == args.on
		"signal_lamp":
			return bool(s.periscope.lamp) == args.on or not b.surfaced
		"gun":
			return s.weapons.gun.manned == args.man or not b.surfaced
		"gun_target":
			return s.weapons.gun.firing and s.weapons.gun.target == args.contact
		"folboat_launch":
			return s.requests.folboat != "aboard" or not b.surfaced
		"pick_up":
			return ControlTable.raft(s).get("picking_up", 0.0) > 0.0 or not b.surfaced
	return false


func _carry_out(name: String, args: Dictionary) -> void:
	if name in ON_BRIDGE:
		if not await _aloft():
			return
	elif name != "report_contact" and not await _below():
		return
	match name:
		"helm":
			await _set_to("course_order", roundf(args.heading_deg))
		"telegraph":
			await _set_to("telegraph_port", SimCommands.TELEGRAPH.find(args.order))
		"depth":
			await _set_to("depth_order", args.depth_m)
			_say("depth ordered: %.0f m" % args.depth_m)
		"surface":
			await _set_to("depth_order", 0.0)
			_say("ordered up")
		"dive", "crash_dive":
			await _press("klaxon")
			_say("dived")
		"propulsion":
			await _set_to("propulsion", _stations.controls.propulsion.entry.options.find(args.mode))
		"silent_running":
			await _switch("silent_running", args.on)
		"end_patrol":
			Net.send_command("end_patrol")
			await _wait(1.0)
		"signal_lamp":
			await _switch("signal_lamp", args.on)
			_say("lamp %s" % ("lit" if args.on else "out"))
		"gun":
			await _set_to("gun_pipe", 1.0 if args.man else 0.0)
			_say("gun: " + _stations.controls.gun_pipe.words(true))
		"gun_target":
			await _lay_the_gun(args.contact)
		"folboat_launch":
			await _press("folboat")
			_say("canoe: " + _stations.controls.folboat.words(true))
		"pick_up":
			await _press("heaving_line")
			_say("line: " + _stations.controls.heaving_line.words(true))
		"report_contact":
			await _report(args.contact)
		"look":
			await _look_ashore(args.bearing_deg)


func _lay_the_gun(id: String) -> void:
	for mark: Dictionary in ControlTable._all_marks(Net.snapshot):
		if mark.id == id and ControlTable.gun_mark(Net.snapshot).get("id", "") != id:
			if not await _press("bridge_sight"):
				return
			for i in 200:
				var off := wrapf(mark.bearing_deg - Net.snapshot.boat.heading_deg + rad_to_deg(_player.yaw), -180.0, 180.0)
				_look(off * 3.0, 0.0, 75.0)
				await get_tree().process_frame
				if absf(off) < 1.0:
					break
			_look(0.0, 0.0, 75.0)
			await _wait(1.0)
			await _tap("station_exit")
	await _set_to("gun_pipe", 2.0)
	_say("gun: " + _stations.controls.gun_pipe.words(true))


## The button beside her name in the contact log.
func _report(contact: String) -> void:
	await _tap("contact_log")
	await _wait(1.0)
	var button := get_tree().root.find_child("Report_" + contact, true, false) as Button
	if button == null:
		_trouble_with("the log has no button to report %s" % contact)
	else:
		button.pressed.emit()
		_say("reporting contact %s" % contact)
	await _wait(1.0)
	await _tap("contact_log")
	await _wait(5.0)


## The search periscope up, slowly over the shore to either side of where the chart puts the place, marking whatever is seen.
func _look_ashore(bearing: float) -> void:
	if absf(Net.snapshot.boat.depth_m - Net.snapshot.boat.periscope_depth_m) > 1.5:
		await _wait(2.0)
		return
	if not await _switch("periscope", true):
		return
	for i in 40:
		if Net.snapshot.periscope.usable:
			break
		await _wait(0.5)
	if not await _press("periscope_train") or _player.mode != LocalPlayer.Mode.PERISCOPE:
		return
	var view: Node = _stations.periscope
	var from := _clock
	while _clock - from < 25.0:
		var goal := bearing + sin((_clock - from) * TAU / 25.0) * 14.0
		_look(wrapf(goal - view.bearing, -180.0, 180.0) * minf(4.0, _gain()), 0.0, 75.0 * view._field / 40.0)
		if Net.snapshot.periscope.on_contact != null and Engine.get_process_frames() % 60 == 0:
			await _tap("interact")
		await get_tree().process_frame
	_look(0.0, 0.0, 75.0)
	await _tap("station_exit")
	await _wait(0.2)
	await _switch("periscope", false)


## Something small every minute, in a different part of the boat each time.
func _keep_company() -> bool:
	if _clock < _not_before.get("company", 0.0):
		return false
	_not_before["company"] = _clock + 60.0
	_turn += 1
	match _turn % 3:
		0:
			await _set_to("hydrophone_train", float(_turn * 47 % 360))
		1:
			await _switch("hydrophone_sweep", _turn % 2 == 0)
		2:
			await _press("chart_table")
			await _wait(3.0)
			await _tap("station_exit")
	return true


# ---------------------------------------------------------------- The clock

func _see_to_the_clock() -> bool:
	var clock: Dictionary = Net.snapshot.clock
	var wanted := int(_orders.get("rate", 1))
	if job in ["errand_bridge", "errand_third"]:
		if UI.hud.time_strip.has_request() and _clock >= _not_before.get("clock", 0.0):
			await _tap("accept")
			_not_before["clock"] = _clock + 1.0
		return false
	if _clock < _not_before.get("clock", 0.0):
		return false
	var now := int(clock.multiplier)
	if now > wanted:
		await _tap("time_slower")
	elif now < mini(wanted, int(clock.max_multiplier)):
		await _tap("time_faster")
	else:
		return false
	_not_before["clock"] = _clock + 1.2
	return false


# ---------------------------------------------------------------- The ladder

func _is_aloft() -> bool:
	return _player.global_position.y > _stations.bridge_deck - 0.4 and not _player._climbing


func _aloft() -> bool:
	if _is_aloft():
		return true
	if not Net.snapshot.boat.surfaced:
		return false
	if not _player._climbing:
		if _deck > 1.0:
			_deck = 0.0
			_learn_again()
		if not await _press("ladder_control_room"):
			return false
	if not await _climb("move_forward", func() -> bool: return _is_aloft()):
		return false
	_deck = _stations.bridge_deck
	await _wait(0.5)
	_learn_again()
	return true


func _below() -> bool:
	if _player.global_position.y < 0.5 and not _player._climbing:
		if _deck > 1.0:
			_deck = 0.0
			_learn_again()
		return true
	if not _player._climbing and not await _press("ladder_bridge"):
		return false
	if not await _climb("move_back", func() -> bool: return _player.global_position.y < 0.5 and not _player._climbing):
		return false
	_deck = 0.0
	_learn_again()
	return true


func _trouble_with(what: String) -> void:
	super(what)
	if _trouble[what] < 3:
		_say("trouble: %s; standing at %s in %s, looking %.0f/%.0f, mode %d, crouched %s" % [what, _player.position.snapped(Vector3.ONE * 0.01), _player.get("room"), rad_to_deg(_player.yaw), rad_to_deg(_player.pitch), _player.mode, _player.get("crouching")])


func _learn_again() -> void:
	_cells.clear()
	_learn_the_deck()


func _climb(key: String, done: Callable) -> bool:
	var from := _clock
	while _clock - from < 25.0:
		_key(key, 1.0)
		await get_tree().process_frame
		if done.call():
			_key(key, 0.0)
			return true
	_key(key, 0.0)
	_trouble_with("the ladder led nowhere: at %.1f m, lower hatch %s, upper hatch %s, %s, mode %d, %s" % [_player.global_position.y,
		_player._hatch_open("control_room_conning_tower"), _player._hatch_open("conning_tower_bridge"),
		"holding on" if _player._climbing else "standing", _player.mode, "busy" if _player._busy() else "free"])
	await _wait(3.0)
	return false


func _on_event(e: Dictionary) -> void:
	super(e)
	if e.type == "torpedo_fired" and Net._world != null:
		_say(_aim_and_truth())


## At each shot: what the fire control believes of the target, and what is so. Only the host knows the second.
func _aim_and_truth() -> String:
	var w: SimWorld = Net._world
	var told := w.snapshot(["solution", "contacts"])
	for c: Dictionary in told.contacts:
		if c.id != told.solution.get("contact"):
			continue
		var real: SimShip = null
		for ship: SimShip in w.ships:
			if real == null or absf(SimUnits.wrap180(w.bearing_to(ship) - c.bearing_deg)) < absf(SimUnits.wrap180(w.bearing_to(real) - c.bearing_deg)):
				real = ship
		if real == null:
			break
		var shallowest := INF
		for step in 40:
			shallowest = minf(shallowest, w.chart_depth(lerpf(w.boat.x, real.x, step / 40.0), lerpf(w.boat.y, real.y, step / 40.0)))
		return "aim: %s believed %d m, %.1f kn on %03d, chance %s; truly %s, %d m, %.1f kn on %03d, bearing %.1f off; shallowest water between %.1f m; %s" % [c.id, c.range_m, c.get("speed_kn", 0.0), roundi(c.get("course_deg", 0.0)),
			told.solution.get("hit_chance"), real.spec().id, w.distance_to_point(real.x, real.y), real.speed, roundi(real.heading), SimUnits.wrap180(c.bearing_deg - w.bearing_to(real)), shallowest,
			w.ordnance.torpedoes.map(func(t: Dictionary) -> String: return "%03d at %.1f m" % [roundi(t.heading), t.set_depth])]
	return "aim: at no contact, solution %s" % told.solution
