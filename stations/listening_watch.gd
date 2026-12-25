class_name ListeningWatch
extends RefCounted
## What a player at the hydrophone has made out by keeping it still on one sound: what marks her propellers, how fast they
## turn, and whether they are speeding up or slowing. It is only ever his own knowledge. The others know what he tells them.

const KNOW_S := 3.0            ## of holding still, until he would know her propellers again
const COUNT_S := 8.0           ## until he has counted them
const FAINT := 0.06
const FORGET_S := 1500.0
const MOST := 4
const SAID_S := 25.0           ## how long a change of speed stays on the slate
const MARKS := {"even": "Even propellers", "tick": "Propellers with a tick", "whine": "Propellers with a whine", "flutter": "Propellers that flutter"}
const ODD := {"torpedo": "Torpedo!", "breaking_up": "A ship breaking up", "pump": "Pumps"}

var known: Array[Dictionary] = []      ## oldest first: {key, kind, trait, rpm (-1 until counted), change, change_s, bearing, heard_s}
var on := ""                            ## the sound the set is held on, or ""
var held_s := 0.0
var _slow := 0.0                        # her turns as they were a little while ago
var _last_s := -1.0


## hydrophone: that part of the snapshot. now: the boat's clock.
func hear(hydrophone: Dictionary, now: float) -> void:
	var dt := clampf(now - _last_s, 0.0, 5.0) if _last_s >= 0.0 else 0.0
	_last_s = now
	known = known.filter(func(k: Dictionary) -> bool: return now - k.heard_s < FORGET_S)
	var best := {}
	if hydrophone.get("works", true) and not hydrophone.get("auto_sweep", false):
		for s: Dictionary in hydrophone.get("sounds", []):
			if s.kind not in ["asdic_ping", "explosion"] and s.strength > maxf(FAINT, best.get("strength", 0.0)):
				best = s
	if best.is_empty():
		on = ""
		held_s = 0.0
		return
	var key := str(best.get("key", best.kind))
	if key != on:
		on = key
		held_s = 0.0
		_slow = best.rpm
	held_s += dt
	if held_s < KNOW_S:
		return
	var one := entry(key)
	if one.is_empty():
		one = {"key": key, "rpm": -1.0, "change": 0, "change_s": -INF}
		known.append(one)
		if known.size() > MOST:
			known.pop_front()
	one.merge({"kind": best.kind, "trait": best.get("trait", "even"), "bearing": hydrophone.get("bearing_deg", 0.0), "heard_s": now}, true)
	if ODD.has(best.kind):
		return
	if one.rpm < 0.0:
		if held_s < COUNT_S:
			return
		_slow = best.rpm
	elif held_s <= KNOW_S + dt:      # back on one he had counted before
		_slow = one.rpm
	one.rpm = best.rpm
	_slow = lerpf(_slow, best.rpm, 1.0 - exp(-dt / 7.0))
	var off: float = best.rpm - _slow
	if absf(off) > maxf(3.0, _slow * 0.05):
		one.change = signi(roundi(off))
		one.change_s = now
	elif now - one.change_s > SAID_S:
		one.change = 0


func entry(key: String) -> Dictionary:
	for k in known:
		if k.key == key:
			return k
	return {}


## One line for a ship on the slate.
static func mark(k: Dictionary) -> String:
	return ODD.get(k.kind, MARKS.get(k.trait, MARKS.even))


static func turns(k: Dictionary) -> String:
	if ODD.has(k.kind):
		return ""
	if k.rpm < 0.0:
		return "Counting her turns"
	if k.rpm < 8.0:
		return "Stopped"
	return "%d turns a minute%s" % [roundi(k.rpm / 5.0) * 5, {1: ", speeding up", -1: ", slowing"}.get(k.change, "")]


func says() -> String:
	if on == "":
		return "Nothing here but the sea"
	return "Stay on one sound to count her turns" if held_s < KNOW_S else ""
