class_name HandWork
extends RefCounted
## Jobs done by hand in strokes: one press is one heave, and every heave moves something. This says for any fitting which
## stroke is wanted now, how many there are, or where the next step is done. Nobody has to hold a key and wait.

const STROKE_S := 0.75          ## a key that is held keeps the strokes coming at this pace
## Stage: [from, to (shares of the whole job), strokes]
const LOADING := {"drain": [0.0, 0.15, 1], "open": [0.15, 0.20, 1], "rig": [0.20, 0.50, 5], "haul": [0.50, 0.90, 5], "shut": [0.90, 1.0, 1]}
const SERVICE := {"draw": [0.0, 0.30, 3], "check": [0.30, 0.70, 3], "home": [0.70, 1.0, 3]}
## Loading: where each stage is done, what the stroke is called, and what to say about it from somewhere else.
const PLACE := {"drain": "drain", "open": "door", "rig": "tackle", "haul": "door", "shut": "door"}
const STROKE := {"drain": "Open the drain", "open": "Open the door", "rig": "Heave the spare up", "haul": "Heave it home", "shut": "Shut the door"}
const HINT := {
	"drain": "Step 1 of 5. The sea has to run out of the tube first.",
	"open": "Step 2 of 5. The tube is dry.",
	"rig": "Step 3 of 5. Each heave can be heard.",
	"haul": "Step 4 of 5. Each heave can be heard.",
	"shut": "Step 5 of 5. Then she is loaded."}
const ELSEWHERE := {
	"drain": "Step 1 of 5: open its drain, the small brass wheel beside the door.",
	"open": "Step 2 of 5: open its rear door.",
	"rig": "Step 3 of 5: heave a spare up with the loading tackle, a few steps aft in the stowage.",
	"haul": "Step 4 of 5: heave the torpedo home, at the tube.",
	"shut": "Step 5 of 5: shut its rear door."}
const LOOKED := ["Look over the gyro", "Look over the depth gear", "Look over the pistol"]
const DECK_GUN := ["Open the breech", "Ram a shell home", "Shut the breech"]
const LIGHT_GUN := ["Take the empty drum off", "Put a full drum on"]
const LEVEL_DEG := 8.0          ## steeper than this no torpedo can be moved


## What a man can do here now: {verb, next, stage, steps: {done, of}, order: [command, arguments], held}.
## No verb means nothing to do at this place; next then says why, or where to go. held is for a job that goes on while the key is down.
static func now(entry: Dictionary, state: Dictionary) -> Dictionary:
	if entry.has("tube"):
		return _lever(ControlTable.tube(state, entry.tube), state)
	if entry.has("load"):
		return _tube(entry, ControlTable.tube_to_load(entry, state), state)
	if entry.has("leak"):
		if ControlTable.room(state, entry.leak).get("leak_tps", 0.0) <= 0.0:
			return {"verb": ""}
		var left: int = ControlTable.room(state, entry.leak).get("strokes_left", 0)
		return {"verb": "Heave on the spanner", "next": "Tight in about %d %s." % [left, "heave" if left == 1 else "heaves"] if left > 0 else "", "stage": "leak", "order": ["tighten", {"compartment": entry.leak}]}
	if entry.has("fire"):
		if ControlTable.room(state, entry.fire).get("fire", 0.0) <= 0.0:
			return {"verb": ""}
		return {"verb": "Hold to put the fire out", "stage": "fire", "held": true, "order": ["lend_hand", {"target": entry.fire}]}
	if entry.has("gun") and entry.kind == "work":
		return _gun(entry, state)
	return {}


static func _gun(entry: Dictionary, state: Dictionary) -> Dictionary:
	var gun: Dictionary = state.get("weapons", {}).get("guns", {}).get(entry.gun, {})
	var words: Array = DECK_GUN if entry.gun == "deck" else LIGHT_GUN
	if entry.gun == "deck" and gun.get("load", 0.0) >= 1.0:
		return {"verb": "", "next": "She is loaded."}
	if gun.has("stage") and gun.stage == null:
		return {"verb": "", "next": "She is not ready for the next round yet." if entry.gun == "deck" else "The drum is still full."}
	var done: int = clampi(int(gun.get("strokes", 0)), 0, words.size() - 1)
	return {"verb": words[done], "stage": "gun", "steps": {"done": done, "of": words.size()}, "order": ["gun_load", {"gun": entry.gun}]}


## The lever in the control room only gives the order.
static func _lever(t: Dictionary, state: Dictionary) -> Dictionary:
	match t.get("state", ""):
		"empty", "fired":
			var stop := _why_empty(t, state)
			if stop != "":
				return {"verb": "", "next": stop}
			if _is_silent(state):
				return {"verb": "", "next": "The sailors do not load in silent routine. End it, or load it yourself: start at its drain, right forward."}
			return {"verb": "Load it", "next": "The sailors take about %d minutes. It is much faster if one of you does it, right forward." % sailors_minutes(state)}
		"loading":
			var stop := why_stopped(t, state)
			return {"verb": "", "next": stop if stop != "" else ELSEWHERE.get(t.get("stage"), "") + " Or leave it to the sailors, about %s more." % minutes_left(t)}
		"service":
			return {"verb": "", "next": "Its torpedo is drawn back for a check. Run it home at the rear door."}
	return {}


static func _tube(entry: Dictionary, t: Dictionary, state: Dictionary) -> Dictionary:
	var place: String = entry.get("part", "tackle")
	match t.get("state", ""):
		"empty", "fired":
			var stop := _why_empty(t, state)
			if stop != "":
				return {"verb": "", "next": stop}
			if place != "drain":
				return {"verb": "", "next": ELSEWHERE.drain if place == "door" else "No. %d is empty. Start at its drain, right forward." % t.id}
			return _stroke("tube_work", t, "drain", LOADING, STROKE.drain, HINT.drain)
		"loading":
			var stage := str(t.get("stage"))
			if _is_tilted(state) or _is_broken(state):
				return {"verb": "", "next": why_stopped(t, state)}
			if stage == "drain" and t.get("draining", false):
				return {"verb": "", "next": "The water is running out. " + ("Its door comes next." if place == "door" else "The rear door comes next.")}
			if PLACE.get(stage, "") != place:
				return {"verb": "", "next": ELSEWHERE.get(stage, "")}
			return _stroke("tube_work", t, stage, LOADING, STROKE[stage], HINT[stage])
		"service":
			if place != "door":
				return {"verb": "", "next": "Its torpedo is drawn back for a check."}
			if _is_tilted(state):
				return {"verb": "", "next": "She is not level enough to move a torpedo."}
			var stage := str(t.get("stage"))
			var looked: int = clampi(int(t.get("looked", 0)), 0, 2)
			return _stroke("torpedo_service", t, stage, SERVICE, {"draw": "Heave it back", "home": "Heave it home"}.get(stage, LOOKED[looked]),
				{"draw": "Each heave can be heard.", "check": "This makes no noise."}.get(stage, "Then she is ready again."))
		"loaded":
			if place == "door" and can_check(entry, t):
				if _is_tilted(state):
					return {"verb": "", "next": "She is not level enough to move a torpedo."}
				return _stroke("torpedo_service", t, "draw", SERVICE, "Draw it back and check it", "One in a few has a fault. A check finds and cures it.", 0)
	return {"verb": ""}


static func _stroke(order: String, t: Dictionary, stage: String, stages: Dictionary, verb: String, next: String, done := -1) -> Dictionary:
	if not stages.has(stage):
		return {"verb": ""}
	var s: Array = stages[stage]
	if done < 0:
		done = clampi(int(t.get("strokes", 0)), 0, s[2] - 1) if t.state != "empty" else 0
	var out := {"verb": verb, "next": next, "stage": stage, "order": [order, {"tube": t.id, "stage": stage}]}
	if s[2] > 1:
		out.steps = {"done": done, "of": s[2]}
	return out


## Whether a man at this rear door can draw the torpedo back to look it over, or is at it.
static func can_check(entry: Dictionary, t: Dictionary) -> bool:
	return entry.get("part", "") == "door" and t.get("kind") == "internal" and t.has("checked") \
		and (t.state == "service" or t.state == "loaded" and not t.checked)


## Why no torpedo can go into this empty tube now, or "".
static func _why_empty(t: Dictionary, state: Dictionary) -> String:
	if t.kind != "internal":
		return "It lies outside the hull, and cannot be loaded at sea."
	if state.get("weapons", {}).get("reloads", 0) < 1:
		return "There are no spare torpedoes left."
	for other: Dictionary in state.weapons.tubes:
		if other.state == "loading":
			var held := why_stopped(other, state)
			return "One tube is loaded at a time, and No. %d comes first. %s" % [other.id, held if held != "" else ELSEWHERE.get(other.get("stage"), "")]
		if other.state == "service":
			return "The gear is in use. Run No. %d’s torpedo home first, at its rear door." % other.id
	if _is_broken(state):
		return "The tubes are damaged. They have to be mended first."
	return "She is tilted too far. Bring her within 8 degrees of level to load." if _is_tilted(state) else ""


## Why a tube that is half loaded gets no further by itself, or "".
static func why_stopped(t: Dictionary, state: Dictionary) -> String:
	if _is_tilted(state):
		return "She is tilted too far. Loading goes on once she is within 8 degrees of level."
	if _is_broken(state):
		return "The tubes are damaged. Loading goes on once they are mended."
	if _is_silent(state) and t.get("hands", 0) == 0:
		return "The sailors stopped for silent routine. End it, or go on by hand. " + ELSEWHERE.get(t.get("stage"), "")
	return ""


static func _is_tilted(state: Dictionary) -> bool:
	return absf(state.get("boat", {}).get("pitch_deg", 0.0)) >= LEVEL_DEG


static func _is_silent(state: Dictionary) -> bool:
	return ControlTable.reading(state, "systems.silent_running") == true


static func _is_broken(state: Dictionary) -> bool:
	for gear: Dictionary in state.get("damage", {}).get("equipment", []):
		if gear.id == "tubes":
			return gear.get("condition", 1.0) < 0.05
	return false


static func minutes_left(t: Dictionary) -> String:
	var minutes := maxi(1, roundi(t.get("seconds_left", 0.0) / 60.0))
	return "1 minute" if minutes == 1 else "%d minutes" % minutes


static func sailors_minutes(state: Dictionary) -> int:
	return roundi(SimData.boat(state.get("boat", {}).get("class_id", "t_class")).reload_time_s / 60.0)
