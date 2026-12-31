class_name SimCommands
extends RefCounted
## Every order the crew can give. CATALOGUE describes them for prompts and validation; run() carries them out.
## Argument kinds: number (min, max), bool, choice (options), text, list. "optional" may be left out.

const TELEGRAPH := ["full_astern", "slow_astern", "stop", "silent", "slow", "half", "full"]
const GUNS := ["deck", "light"]
const SHAFTS := ["port", "starboard"]
const CATALOGUE := {
	"telegraph": {"station": "helm", "help": "Order a speed.", "args": {"order": {"kind": "choice", "options": TELEGRAPH}}},
	"propulsion": {"station": "motor_room", "help": "Choose motors or diesels. Diesels need the surface.", "args": {"mode": {"kind": "choice", "options": ["motor", "diesel", "diesel_charge"]}}},
	"helm": {"station": "helm", "help": "Order a course for the helmsman.", "args": {"heading_deg": {"kind": "number", "min": 0.0, "max": 360.0}}},
	"rudder": {"station": "helm", "help": "Steer by hand.", "args": {"angle_deg": {"kind": "number", "min": -30.0, "max": 30.0}}},
	"depth": {"station": "planes", "help": "Order a depth for the planesmen.", "args": {"depth_m": {"kind": "number", "min": 0.0, "max": 200.0}}},
	"planes": {"station": "planes", "help": "Work the planes by hand. Positive rises.", "args": {"fore_deg": {"kind": "number", "min": -25.0, "max": 25.0, "optional": true}, "after_deg": {"kind": "number", "min": -25.0, "max": 25.0, "optional": true}}},
	"main_vents": {"station": "ballast", "help": "Open the main vents to flood the tanks and dive.", "args": {"open": {"kind": "bool"}}},
	"blow_main": {"station": "ballast", "help": "Blow the main tanks to surface. Uses high-pressure air.", "args": {"on": {"kind": "bool"}}},
	"q_tank": {"station": "ballast", "help": "Flood the Q tank to go down fast. Blow it once she is deep.", "args": {"flood": {"kind": "bool"}}},
	"trim_pump": {"station": "ballast", "help": "Pump water in, out, forward or aft to balance the boat.", "args": {"mode": {"kind": "choice", "options": ["off", "in", "out", "forward", "aft", "auto"]}}},
	"dive": {"station": "command", "help": "Dive to periscope depth.", "args": {}},
	"crash_dive": {"station": "command", "help": "Get under as fast as possible.", "args": {}},
	"surface": {"station": "command", "help": "Bring her up.", "args": {}},
	"periscope_depth": {"station": "command", "help": "Come to periscope depth.", "args": {}},
	"silent_running": {"station": "command", "help": "Quiet the boat. The sailors stop loading, and repairs slow down.", "args": {"on": {"kind": "bool"}}},
	"lighting": {"station": "command", "help": "White light, or red to keep night vision.", "args": {"mode": {"kind": "choice", "options": ["white", "red"]}}},
	"compressor": {"station": "motor_room", "help": "Refill the high-pressure air. It is loud.", "args": {"on": {"kind": "bool"}}},
	"bilge_pump": {"station": "damage", "help": "Pump out a compartment. It can be heard.", "args": {"compartment": {"kind": "text"}, "on": {"kind": "bool"}}},
	"repair": {"station": "damage", "help": "Send repair parties to a leak or broken equipment.", "args": {"target": {"kind": "text"}, "teams": {"kind": "number", "min": 0.0, "max": 3.0}}},
	"lend_hand": {"station": "damage", "help": "Help with a repair, a fire or a tube yourself.", "args": {"target": {"kind": "text"}}},
	"tighten": {"station": "damage", "help": "One stroke on a leaking joint. Some four to twelve of them stop it.", "args": {"compartment": {"kind": "text"}}},
	"hydrophone_train": {"station": "hydrophone", "help": "Turn the hydrophone.", "args": {"bearing_deg": {"kind": "number", "min": 0.0, "max": 360.0}}},
	"hydrophone_sweep": {"station": "hydrophone", "help": "Let the operator sweep all round.", "args": {"on": {"kind": "bool"}}},
	"periscope": {"station": "periscope", "help": "Raise or lower a periscope.", "args": {"raise": {"kind": "choice", "options": ["search", "attack", "none"]}}},
	"periscope_train": {"station": "periscope", "help": "Turn the periscope.", "args": {"bearing_deg": {"kind": "number", "min": 0.0, "max": 360.0}}},
	"bridge_sight": {"station": "bridge", "help": "Point the bridge sight. Take a bearing with it by the same order as at the periscope.", "args": {"bearing_deg": {"kind": "number", "min": 0.0, "max": 360.0}}},
	"look_out": {"station": "bridge", "help": "Search one way through binoculars. You see further there.", "args": {"bearing_deg": {"kind": "number", "min": 0.0, "max": 360.0}}},
	"klaxon": {"station": "bridge", "help": "Sound the diving alarm. Everyone goes below and she dives fast.", "args": {}},
	"signal_lamp": {"station": "bridge", "help": "Show the signal lamp. Anyone may see it.", "args": {"on": {"kind": "bool"}}},
	"periscope_zoom": {"station": "periscope", "help": "Switch between low and high power.", "args": {"high": {"kind": "bool"}}},
	"observe": {"station": "periscope", "help": "Take the bearing, range and angle of the ship on the crosswire, or the bearing of something ashore.", "args": {}},
	"solution_target": {"station": "fruit_machine", "help": "Choose the contact to aim at.", "args": {"contact": {"kind": "text"}}},
	"solution_set": {"station": "fruit_machine", "help": "Set the target's range, course or speed.", "args": {"range_m": {"kind": "number", "min": 100.0, "max": 20000.0, "optional": true}, "course_deg": {"kind": "number", "min": 0.0, "max": 360.0, "optional": true}, "speed_kn": {"kind": "number", "min": 0.0, "max": 40.0, "optional": true}}},
	"solution_from_plot": {"station": "fruit_machine", "help": "Copy the plot's best estimate.", "args": {}},
	"solve": {"station": "fruit_machine", "help": "Work out the angle to fire at.", "args": {}},
	"tube_ready": {"station": "torpedo", "help": "Make a tube ready and open its bow cap.", "args": {"tube": {"kind": "number", "min": 1.0, "max": 12.0}, "ready": {"kind": "bool"}}},
	"torpedo_service": {"station": "torpedo", "help": "One stroke of the work on a torpedo: draw it back, check it, run it home. Moving it is loud.", "args": {"tube": {"kind": "number", "min": 1.0, "max": 12.0}, "stage": {"kind": "choice", "options": ["draw", "check", "home"], "optional": true}}},
	"tube_work": {"station": "torpedo", "help": "One stroke of the work of loading a tube: drain it, open the door, rig the gear, haul the torpedo in, shut the door.", "args": {"tube": {"kind": "number", "min": 1.0, "max": 12.0}, "stage": {"kind": "choice", "options": ["drain", "open", "rig", "haul", "shut"], "optional": true}}},
	"torpedo_depth": {"station": "torpedo", "help": "Set how deep the torpedoes run.", "args": {"depth_m": {"kind": "number", "min": 1.0, "max": 13.0}}},
	"tube_load": {"station": "torpedo", "help": "Load a spare torpedo.", "args": {"tube": {"kind": "number", "min": 1.0, "max": 12.0}}},
	"fire": {"station": "command", "help": "Fire now.", "args": {"tubes": {"kind": "list"}, "interval_s": {"kind": "number", "min": 1.0, "max": 30.0, "optional": true}}},
	"fire_on_angle": {"station": "command", "help": "Fire as the target crosses the angle.", "args": {"tubes": {"kind": "list"}, "interval_s": {"kind": "number", "min": 1.0, "max": 30.0, "optional": true}}},
	"cancel_fire": {"station": "command", "help": "Hold fire.", "args": {}},
	"gun": {"station": "gun", "help": "Send the gun's crew up, or bring them in.", "args": {"man": {"kind": "bool"}}},
	"gun_target": {"station": "gun", "help": "Give the gun a target.", "args": {"contact": {"kind": "text"}, "fire": {"kind": "bool"}}},
	"gun_take": {"station": "gun", "help": "Take the gunner's place yourself, or leave it.", "args": {"gun": {"kind": "choice", "options": GUNS}, "on": {"kind": "bool"}}},
	"gun_lay": {"station": "gun", "help": "Point the gun: from the bow, starboard positive, and up.", "args": {"gun": {"kind": "choice", "options": GUNS}, "train_deg": {"kind": "number", "min": -180.0, "max": 180.0}, "elevation_deg": {"kind": "number", "min": -20.0, "max": 90.0}}},
	"gun_trigger": {"station": "gun", "help": "Fire the deck gun once, or the light gun until you let go.", "args": {"gun": {"kind": "choice", "options": GUNS}, "on": {"kind": "bool"}}},
	"gun_load": {"station": "gun", "help": "One stroke of loading the gun by hand.", "args": {"gun": {"kind": "choice", "options": GUNS}}},
	"route_set": {"station": "any", "help": "Lay a route on the chart.", "args": {"points": {"kind": "list", "least": 0, "most": 24, "pairs": true}}},
	"route_add": {"station": "any", "help": "Add a point at the end of the route.", "args": {"x": {"kind": "number", "min": -1.0e7, "max": 1.0e7}, "y": {"kind": "number", "min": -1.0e7, "max": 1.0e7}}},
	"route_move": {"station": "any", "help": "Move one point of the route.", "args": {"x": {"kind": "number", "min": -1.0e7, "max": 1.0e7}, "y": {"kind": "number", "min": -1.0e7, "max": 1.0e7}, "to_x": {"kind": "number", "min": -1.0e7, "max": 1.0e7}, "to_y": {"kind": "number", "min": -1.0e7, "max": 1.0e7}}},
	"route_remove": {"station": "any", "help": "Rub out one point of the route.", "args": {"x": {"kind": "number", "min": -1.0e7, "max": 1.0e7}, "y": {"kind": "number", "min": -1.0e7, "max": 1.0e7}}},
	"route_follow": {"station": "any", "help": "Have the helmsman steer along the route.", "args": {"on": {"kind": "bool"}}},
	"door": {"station": "any", "help": "Shut or open a watertight door. Shut, it holds back water, smoke and fire.", "args": {"door": {"kind": "text"}, "shut": {"kind": "bool"}}},
	"breaker": {"station": "any", "help": "Put a compartment's electric power on or off.", "args": {"compartment": {"kind": "text"}, "on": {"kind": "bool"}}},
	"diesel": {"station": "engine_room", "help": "Start or stop a diesel. It needs the surface.", "args": {"side": {"kind": "choice", "options": SHAFTS}, "on": {"kind": "bool"}}},
	"engine_clutch": {"station": "engine_room", "help": "Connect a diesel to its shaft and motor.", "args": {"side": {"kind": "choice", "options": SHAFTS}, "in": {"kind": "bool"}}},
	"main_motor": {"station": "motor_room", "help": "Drive the shaft from the battery, or let the diesel turn the motor to charge it.", "args": {"side": {"kind": "choice", "options": SHAFTS}, "mode": {"kind": "choice", "options": ["drive", "charge", "off"]}}},
	"engine_valve": {"station": "engine_room", "help": "Open or shut a valve between the engines and the outside air. With the induction shut they breathe through the bridge hatch.", "args": {"valve": {"kind": "choice", "options": SimMachinery.VALVES}, "open": {"kind": "bool"}}},
	"battery_group": {"station": "motor_room", "help": "Group up for full speed, or down to save the battery.", "args": {"to": {"kind": "choice", "options": ["up", "down"]}}},
	"battery_fans": {"station": "motor_room", "help": "Clear the gas a full charge gives off. The fans can be heard under water.", "args": {"on": {"kind": "bool"}}},
	"radar": {"station": "bridge", "help": "Switch the radar on or off. It works only on the surface, and the enemy may hear it.", "args": {"on": {"kind": "bool"}}},
	"hand_gear": {"station": "after_ends", "help": "Work the steering or after planes by hand. Slow, but it works when the power gear does not.", "args": {"gear": {"kind": "choice", "options": ["steering", "after_planes"]}, "on": {"kind": "bool"}}},
	"pick_up": {"station": "bridge", "help": "Take the men off a raft. Lie alongside with the way off her; it takes some minutes.", "args": {"object": {"kind": "text"}}},
	"folboat_launch": {"station": "bridge", "help": "Get the folding canoe up and send it to the beach. Lie stopped on the surface; it takes some minutes.", "args": {"request": {"kind": "text"}}},
	"report_contact": {"station": "command", "help": "Signal to base where a ship is and how she steers. The aerial needs the surface, and the enemy can take a bearing of it.", "args": {"contact": {"kind": "text"}}},
	"end_patrol": {"station": "command", "help": "Set course for home. The patrol is over once we are clear.", "args": {}},
	"assist": {"station": "any", "help": "Let sailors do a job, or take it over.", "args": {"job": {"kind": "choice", "options": ["helm", "depth", "trim", "hydrophone", "periscope", "plot", "tubes", "repair", "engines", "initiative"]}, "on": {"kind": "bool"}}},
	"time_vote": {"station": "any", "help": "Ask for a faster or slower clock.", "args": {"multiplier": {"kind": "number", "min": 1.0, "max": 60.0}}},
	"pause_vote": {"station": "any", "help": "Ask to pause.", "args": {"on": {"kind": "bool"}}},
}
const OK := {"ok": true, "reason": ""}
const OLD_NAMES := {"torpedo_stowage": "stowage", "accommodation": "messes"}


static func no(reason: String) -> Dictionary:
	return {"ok": false, "reason": reason}


## Checks an order against the catalogue. Returns "" when it is well formed.
static func problem(name: String, args: Dictionary) -> String:
	if not CATALOGUE.has(name):
		return "There is no such order."
	var wanted: Dictionary = CATALOGUE[name].args
	for key in args:
		if not wanted.has(key):
			return "That order does not take \"%s\"." % key
	for key in wanted:
		var rule: Dictionary = wanted[key]
		if not args.has(key):
			if rule.get("optional", false):
				continue
			return "That order needs \"%s\"." % key
		var value: Variant = args[key]
		var good := false
		match rule.kind:
			"number": good = (value is float or value is int) and is_finite(value) and value >= rule.min and value <= rule.max
			"bool": good = value is bool
			"choice": good = value is String and value in rule.options
			"text": good = value is String and value.length() < 40
			"list": good = value is Array and value.size() >= rule.get("least", 1) and value.size() <= rule.get("most", 12) \
				and (not rule.get("pairs", false) or value.size() % 2 == 0) and value.all(func(v: Variant) -> bool: return (v is int or v is float) and is_finite(v) and absf(v) < 1.0e7)
		if not good:
			return "\"%s\" is outside what that order allows." % key
	return ""


static func run(w: SimWorld, name: String, args: Dictionary, player: int) -> Dictionary:
	var wrong := problem(name, args)
	if wrong != "":
		return no(wrong)
	if not w.outcome.is_empty() and name not in ["pause_vote", "time_vote"]:
		return no("The engagement is over.")
	for key in ["compartment", "target"]:
		if OLD_NAMES.has(args.get(key)):
			args = args.merged({key: OLD_NAMES[args[key]]}, true)
	var b := w.boat
	var s := w.sensors
	var f := w.fire_control
	match name:
		"telegraph":
			b.telegraph = args.order
			if args.order == "full" and b.silent:
				b.silent = false
		"propulsion":
			if args.mode != "motor":
				if not b.surfaced():
					return no("The diesels need air. Surface first.")
				if not b.works("diesels"):
					return no("The main engines are out of action.")
			b.propulsion = args.mode
			w.assist.engines = true
		"helm":
			var course := SimUnits.wrap360(args.heading_deg)
			w.route.following = false
			if not b.auto_helm or absf(SimUnits.wrap180(course - b.heading_order)) > 0.5:
				b.heading_reported = false
			b.auto_helm = true
			b.heading_order = course
		"rudder":
			b.auto_helm = false
			b.rudder_order = args.angle_deg
			w.route.following = false
		"depth":
			return _depth(w, args.depth_m)
		"planes":
			b.auto_depth = false
			b.fore_order = args.get("fore_deg", b.fore_order)
			b.after_order = args.get("after_deg", b.after_order)
		"main_vents":
			b.main_vents_open = args.open
			b.saving_s = 0.0
			if args.open:
				b.rising = false
				b.blowing = false
				b.propulsion = "motor"
				# The tanks fill to take her under, so the sailors at the planes no longer hold her up.
				if b.auto_depth and b.depth_order < b.spec().awash_depth_m:
					b.depth_order = b.spec().periscope_depth_m
					b.depth_reported = false
			elif b.auto_depth and b.surfaced() and b.main_ballast < 0.9:
				b.depth_order = b.spec().draught_m  # she stays up, however low she lies
		"blow_main":
			if args.on:
				if b.main_vents_open:
					return no("Shut the main vents first.")
				if b.hp_air < 0.02 or not b.works("hp_air"):
					return no("There is no high-pressure air to blow with.")
			b.blowing = args.on
			b.saving_s = 0.0
		"q_tank":
			if args.flood:
				b.q_flood = true
				b.q_by_hand = true
			else:
				b.blow_q()
		"trim_pump":
			if not b.works("ballast_pump"):
				return no("The ballast pump is out of action.")
			b.trim_auto = args.mode == "auto"
			w.assist.trim = b.trim_auto
			b.trim_pump = "off" if b.trim_auto else args.mode
		"dive", "crash_dive":
			if not b.surfaced() and not b.rising:
				return no("We are already under.")
			_go_under(w, name == "crash_dive")
		"surface":
			var can_blow := b.hp_air >= 0.02 and b.works("hp_air")
			if not can_blow and w.machinery.thrust(b.powered("motors")) * b.condition("motors") < 0.1:
				return no("There is no high-pressure air to blow with, and no power to drive her up.")
			b.main_vents_open = false
			b.rising = true
			b.blowing = can_blow and (b.weight_excess() > 6.0 or b.bottomed)
			b.q_flood = false
			b.auto_depth = true
			b.depth_order = b.spec().draught_m
			s.scope_wanted = ""
			if b.telegraph in ["stop", "silent"]:
				b.telegraph = "slow"
			w.raise("order_ack", "notice", "Surface!", {"command": name})
		"periscope_depth":
			if b.surfaced():
				_go_under(w, false)
			else:
				return _depth(w, b.spec().periscope_depth_m)
		"silent_running":
			var already: bool = b.silent
			b.silent = args.on
			if args.on and not already:
				b.compressor = false
				if b.telegraph in ["half", "full", "slow"]:
					b.telegraph = "silent"
				w.raise("order_ack", "notice", "Silent running.", {"command": name})
		"lighting":
			w.lighting = args.mode
		"compressor":
			b.compressor = args.on
		"bilge_pump":
			if not b.compartments.has(args.compartment):
				return no("There is no such compartment.")
			b.compartments[args.compartment].pump = args.on
			if not args.on:
				w.rooms.called_off(args.compartment + " pump")
		"repair":
			return _repair(w, args.target, int(args.teams))
		"lend_hand":
			if args.target.begins_with("tube_") and args.target != "tube_space":
				var id := int(args.target.trim_prefix("tube_"))
				if w.tubes.tube(id).get("state", "") != "loading":
					return no("That tube is not being loaded.")
				return w.tubes.work(w, id, "", player)
			var thing: Dictionary = b.equipment.get(args.target, b.compartments.get(args.target, {}))
			if thing.is_empty():
				return no("There is nothing there to repair.")
			if thing.get("leak", 0.0) > 0.0 and thing.fire <= 0.0:
				return b.tighten(w, args.target, player)
			thing.hand = 1.0
		"tighten":
			return b.tighten(w, args.compartment, player)
		"hydrophone_train":
			s.sweep = false
			s.trained_s = w.clock.time_s()
			w.assist.hydrophone = false
			s.hydrophone_wanted = SimUnits.wrap360(args.bearing_deg)
		"hydrophone_sweep":
			s.sweep = args.on
			w.assist.hydrophone = args.on
		"periscope":
			if args["raise"] == "none":
				s.scope_wanted = ""
			else:
				if not b.works(args["raise"] + "_periscope"):
					return no("That periscope is out of action.")
				if b.surfaced():
					return no("We are on the surface. Use the bridge.")
				if b.depth > b.spec().periscope_depth_m + 6.0:
					return no("We are too deep for the periscope.")
				if s.scope == "" or s.scope_height <= 0.0:
					s.scope = args["raise"]
				s.scope_wanted = args["raise"]
		"periscope_train":
			w.assist.periscope = false
			s.scope_wanted_bearing = SimUnits.wrap360(args.bearing_deg)
		"bridge_sight", "look_out", "klaxon", "signal_lamp":
			if not b.surfaced():
				return no("We are under water.")
			match name:
				"bridge_sight":
					s.scope_bearing = SimUnits.wrap360(args.bearing_deg)
					s.scope_wanted_bearing = s.scope_bearing
				"look_out":
					s.watchers[str(player)] = {"bearing": SimUnits.wrap360(args.bearing_deg), "until_s": w.clock.time_s() + 2.5}
				"klaxon":
					w.raise("klaxon", "alarm", "", {})
					_go_under(w, true)
				"signal_lamp":
					s.lamp = args.on
		"periscope_zoom":
			s.high_power = args.high
		"observe":
			var on_wire := s.on_crosswire(w) if b.surfaced() or s.scope != "" else null
			if on_wire == null or absf(SimUnits.wrap180(w.bearing_to(on_wire) - s.scope_bearing)) > 4.0:
				if not w.shore.take_bearing(w).is_empty():
					return OK
			var c := s.observe(w)
			if c.is_empty():
				return no("There is no ship on the crosswire.")
			if f.target == "":
				f.set_target(w, c.id)
			w.raise("order_ack", "info", "Bearing %03d. Range %d yards. Course about %03d." % [roundi(c.bearing) % 360, roundi(SimUnits.yards(s.range_to(w, c)) / 100.0) * 100, roundi(c.course) % 360], {"command": name})
		"solution_target":
			if s.contact(args.contact).is_empty():
				return no("There is no contact by that letter.")
			f.set_target(w, args.contact)
		"solution_set":
			if f.target == "":
				return no("Choose a target first.")
			f.set_inputs(w, args.get("range_m", f.range_m), args.get("course_deg", f.course), args.get("speed_kn", f.speed))
			w.assist.plot = false
		"solution_from_plot":
			w.assist.plot = true
			if not f.from_plot(w):
				return no("Choose a target first.")
		"solve":
			if not f.solve(w):
				return no("Choose a target and set her range, course and speed first.")
		"tube_ready":
			var t := w.tubes.tube(int(args.tube))
			if t.is_empty():
				return no("There is no such tube.")
			if args.ready:
				if t.state == "ready" or t.state == "opening":
					return OK
				if t.state != "loaded":
					return no("Its torpedo is out for a check. Run it home first." if t.state == "service" else "That tube is empty.")
				t.state = "opening"
				t.progress = 0.0
			elif t.state in ["ready", "opening"]:
				t.state = "loaded"
				t.progress = 1.0
		"torpedo_service":
			return w.tubes.service(w, int(args.tube), args.get("stage", ""), player)
		"tube_work":
			return w.tubes.work(w, int(args.tube), args.get("stage", ""), player)
		"torpedo_depth":
			w.tubes.run_depth = args.depth_m
		"tube_load":
			return load_tube(w, int(args.tube))
		"fire", "fire_on_angle":
			return _fire(w, args, name == "fire_on_angle")
		"cancel_fire":
			f.order = {}
		"gun":
			if args.man and not b.surfaced():
				return no("Surface before manning the gun.")
			if args.man and not b.works("gun"):
				return no("The gun is out of action.")
			w.tubes.gun_manned = args.man
			w.tubes.gun_firing = w.tubes.gun_firing and args.man
		"gun_target":
			if s.contact(args.contact).is_empty() and SimErrands.gun_target(w, args.contact).is_empty():
				return no("There is no contact by that letter." if w.requests.request(args.contact).is_empty() else "Nobody has it in sight yet.")
			w.tubes.gun_target = args.contact
			w.tubes.gun_firing = args.fire
		"gun_take":
			return w.gunnery.take(w, args.gun, args.on, player)
		"gun_lay":
			return w.gunnery.lay(args.gun, args.train_deg, args.elevation_deg, player)
		"gun_trigger":
			return w.gunnery.pull(w, args.gun, args.on, player)
		"gun_load":
			return w.gunnery.load_by_hand(w, args.gun, player)
		"route_set":
			w.route.set_points(args.points)
		"route_add":
			if w.route.points.size() >= SimRoute.MOST:
				return no("The route is full.")
			w.route.points.append([float(args.x), float(args.y)])
		"route_move":
			var moved := w.route.point_at(args.x, args.y)
			if moved < 0:
				return no("Somebody has moved that point.")
			w.route.points[moved] = [float(args.to_x), float(args.to_y)]
		"route_remove":
			var gone := w.route.point_at(args.x, args.y)
			if gone < 0:
				return no("Somebody has moved that point.")
			w.route.remove(gone)
		"route_follow":
			if args.on and w.route.points.is_empty():
				return no("There is no route on the chart.")
			w.route.following = args.on
		"door":
			if args.door == SimRooms.HATCH:
				if not args.shut and (not b.surfaced() or b.main_vents_open):
					return no("Not while we are under." if not b.surfaced() else "She is about to dive.")
				w.rooms.move_hatch(w, args.shut)
				return OK
			if not w.rooms.doors.has(args.door):
				return no("There is no such door.")
			w.rooms.move_door(w, args.door, args.shut)
			w.rooms.doors[args.door].by_sailors = false
		"breaker":
			if not b.compartments.has(args.compartment):
				return no("There is no such compartment.")
			if not args.on:
				w.rooms.cut_power(w, args.compartment)
			elif not w.rooms.can_have_power(b, args.compartment):
				return no("The breaker will not hold.")
			elif not b.compartments[args.compartment].power:
				w.rooms.restore_power(w, args.compartment)
		"diesel":
			if args.on:
				if not b.surfaced():
					return no("The diesels need air. Surface first.")
				if not b.works("diesels") or b.fuel <= 0.0:
					return no("The main engines are out of action.")
				w.machinery.start_diesel(args.side)
			else:
				w.machinery.stop_diesel(w, args.side)
			w.assist.engines = false
		"engine_clutch":
			if w.machinery.electric:
				return no("She has no engine clutches. Her diesels only make current.")
			w.machinery.side(args.side).clutch = args["in"]
			w.assist.engines = false
		"main_motor":
			w.machinery.side(args.side).motor = args.mode
			w.assist.engines = false
		"engine_valve":
			if args.open and (not b.surfaced() or b.main_vents_open):
				return no("Not while we are under." if not b.surfaced() else "She is about to dive.")
			if args.valve == "induction":
				w.machinery.by_tower = not args.open
			w.machinery.set_valve(w, args.valve, args.open)
		"battery_group":
			if not b.powered("motors"):
				return no("There is no power on the switchboard.")
			w.battery.group(w, args.to)
		"battery_fans":
			w.battery.fans = args.on
		"radar":
			if not b.spec().has("radar"):
				return no("She has no radar.")
			if args.on and not b.surfaced():
				return no("Surface first. The aerial must be out of the water.")
			s.radar = args.on
		"hand_gear":
			if args.gear == "steering":
				b.hand_steering = args.on
			else:
				b.hand_planes = args.on
		"folboat_launch":
			var not_now := w.requests.launch(w, args.request)
			if not_now != "":
				return no(not_now)
			return OK
		"pick_up":
			var why := w.flotsam.pick_up(w, args.object)
			if why != "":
				return no(why)
		"report_contact":
			var trouble := w.wireless.report(w, args.contact)
			if trouble != "":
				return no(trouble)
		"end_patrol":
			return w.head_home()
		"assist":
			w.assist[args.job] = args.on
			if args.job == "initiative" and not args.on:
				w.rooms.untended.clear()
				b.saving_s = minf(b.saving_s, 0.0)  # if they are blowing already they finish catching her
			if args.job == "helm":
				if args.on and not b.auto_helm:
					b.heading_order = b.heading
				b.auto_helm = args.on
			elif args.job == "depth":
				if args.on and not b.auto_depth:
					b.depth_order = b.depth
				b.auto_depth = args.on
			elif args.job == "trim":
				b.trim_auto = args.on
				b.trim_pump = "off"
			elif args.job == "hydrophone":
				s.sweep = args.on
		"time_vote":
			if int(args.multiplier) > w.clock.max_multiplier:
				return no(w.clock.limit_reason + ".")
			var before := w.clock.multiplier
			if not w.clock.vote(player, int(args.multiplier)):
				return no("That speed is not on offer.")
			if w.clock.multiplier != before:
				w.raise("time_changed", "info", "", {"multiplier": w.clock.multiplier, "reason": "The crew agreed"})
		"pause_vote":
			w.clock.vote_pause(player, args.on)
	return OK


static func _depth(w: SimWorld, metres: float) -> Dictionary:
	var b := w.boat
	if metres < b.spec().awash_depth_m:
		if b.surfaced():
			return no("We are already on the surface.")
		return no("Order \"surface\" to come up.")
	if b.main_ballast < 0.9 and not b.main_vents_open:
		return no("Open the main vents to dive first.")
	if metres > b.spec().collapse_depth_m:
		return no("She would never survive that depth.")
	if b.rising:
		b.rising = false
		b.blowing = false
		b.main_vents_open = true
	if not b.auto_depth or absf(metres - b.depth_order) > 0.5:
		b.depth_reported = false
	b.auto_depth = true
	w.assist.depth = true
	b.depth_order = metres
	if metres > b.spec().periscope_depth_m + 6.0:
		w.sensors.scope_wanted = ""
	return OK


static func _go_under(w: SimWorld, fast: bool) -> void:
	var b := w.boat
	b.propulsion = "motor"
	b.blowing = false
	b.rising = false
	b.compressor = false
	b.main_vents_open = true
	b.telegraph = "full" if fast else "half"
	b.q_flood = fast
	b.q_by_hand = false
	b.auto_depth = true
	b.depth_reported = false
	b.depth_order = b.spec().periscope_depth_m + (18.0 if fast else 0.0)
	w.tubes.gun_manned = false
	w.tubes.gun_firing = false
	w.gunnery.clear_away(w)
	w.raise("order_ack", "alarm" if fast else "notice", "Dive! Dive! Dive!" if fast else "Diving stations.", {"command": "crash_dive" if fast else "dive"})


static func _repair(w: SimWorld, target: String, teams: int) -> Dictionary:
	var thing: Dictionary = w.boat.equipment.get(target, w.boat.compartments.get(target, {}))
	if thing.is_empty():
		return no("There is nothing there to repair.")
	if w.boat.teams_busy() - thing.teams + teams > int(w.boat.spec().repair_teams):
		return no("Every repair party is busy.")
	thing.teams = teams
	if teams == 0:
		w.rooms.called_off(target)
	return OK


static func load_tube(w: SimWorld, id: int) -> Dictionary:
	var t := w.tubes.tube(id)
	if t.is_empty():
		return no("There is no such tube.")
	if w.tubes.tube_spec(id).kind == "external":
		return no("External tubes cannot be loaded at sea.")
	if t.state != "empty":
		return no("That tube is not empty.")
	if w.tubes.reloads <= 0:
		return no("There are no spare torpedoes left.")
	if w.tubes.loading != 0:
		return no("The hands are already loading a tube.")
	if w.tubes.in_service() != 0:
		return no("The gear is in use. A torpedo is out for a check.")
	w.tubes.put_in(t, w.tubes.stock.pop_front())
	w.tubes.reloads = w.tubes.stock.size()
	w.tubes.loading = id
	t.state = "loading"
	t.progress = 0.0
	return OK


static func _fire(w: SimWorld, args: Dictionary, on_angle: bool) -> Dictionary:
	var ready := w.tubes.ready_tubes()
	var chosen: Array = []
	for id in args.tubes:
		if not int(id) in ready:
			return no("Tube %d is not ready." % int(id))
		if not int(id) in chosen:
			chosen.append(int(id))
	if w.boat.depth > w.boat.spec().periscope_depth_m + 12.0:
		return no("We are too deep to fire.")
	if on_angle:
		if not w.fire_control.solved:
			return no("Work out the angle first.")
		if w.fire_control.time_to_fire(w) < 0.0:
			return no("She will not cross our sights. Turn towards her track.")
		var end := "stern" if w.fire_control.astern else "bow"
		if chosen.any(func(id: int) -> bool: return w.tubes.tube_spec(id).facing != end):
			return no("The angle is worked out for the %s tubes." % end if end == "bow" else "The angle is worked out for the stern tube.")
	w.fire_control.order_fire(w, chosen, args.get("interval_s", 6.0), on_angle)
	return OK
