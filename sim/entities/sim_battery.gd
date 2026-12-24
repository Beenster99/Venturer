class_name SimBattery
extends SimObject
## The battery's two chores: how its halves are joined, and the gas it gives off.
##
## Grouped down (halves in parallel) it is thrifty, and gives only moderate speed. Grouped up (in series) it gives
## full speed and wastes current at slow speeds. Changing over stops the motors for some seconds and can be heard, so a
## crew that expects to need speed may group up beforehand. Sailors otherwise follow the telegraph.
##
## Charging the last part gives off hydrogen. The fans clear it, but can be heard under water. Gas left under the
## messes is harmless until something sets it off.

const DOWN_SHARE := 0.62      ## of full speed under water, grouped down
const WASTE := 1.18           ## current used grouped up at a speed that does not need it
const REGROUP_S := 8.0
const GASSING_FROM := 0.8     ## share of full charge
const EXPLOSIVE := 0.35

var grouping := "down"
var regroup_s := 0.0         ## seconds until the motors can turn again
var fans := false
var gas := 0.0               ## 0 to 1; dangerous above EXPLOSIVE
var telegraph_seen := ""         ## last seen order, so that sailors act on a change and leave a player's setting alone
var was_charging := false
var was_silent := false


func top_knots(boat: SimBoat) -> float:
	return boat.spec().speeds.submerged.full * (1.0 if grouping == "up" else DOWN_SHARE)


func group(w: SimWorld, to: String) -> void:
	if to != grouping:
		grouping = to
		regroup_s = REGROUP_S / w.skill("handling", 0.25)
		w.boat.transient_db = maxf(w.boat.transient_db, 4.0)
		w.raise("battery_grouped", "info", "Grouped %s." % to, {"grouping": to})


## What the motors draw compared with the best they could do at this speed.
func waste(boat: SimBoat) -> float:
	return WASTE if grouping == "up" and absf(boat.speed) < boat.spec().speeds.submerged.full * DOWN_SHARE * 0.9 else 1.0


func step_second(w: SimWorld) -> void:
	var boat := w.boat
	regroup_s = maxf(0.0, regroup_s - 1.0)
	var charging: bool = boat.surfaced() and w.machinery.charge_share() > 0.0
	if boat.telegraph != telegraph_seen:
		group(w, "up" if absf(boat.spec().speeds.submerged.get(boat.telegraph, 0.0)) > boat.spec().speeds.submerged.full * DOWN_SHARE else "down")
	if charging and not was_charging:
		fans = true
	elif boat.silent and not was_silent:
		fans = false
	elif fans and not charging and gas < 0.03:
		fans = false
	telegraph_seen = boat.telegraph
	was_charging = charging
	was_silent = boat.silent
	if charging and boat.battery > GASSING_FROM:
		gas += 0.04 / 60.0 * w.machinery.charge_share() * inverse_lerp(GASSING_FROM, 0.95, minf(boat.battery, 0.95))
	var clears_in := 600.0 if fans and boat.powered("motors") else (3600.0 if boat.surfaced() else 10800.0)
	gas = clampf(gas - gas / clears_in, 0.0, 1.0)
	if boat.compartments.messes.fire > 0.1 or boat.compartments.wardroom.fire > 0.3:
		spark(w, 1.0 / 60.0)


## Something that could set the gas off, with this chance if the space were full of it.
func spark(w: SimWorld, chance: float) -> void:
	if gas < EXPLOSIVE or w.rng.randf() >= chance * gas:
		return
	var size := gas
	gas = 0.0
	w.raise("battery_explosion", "alarm", "Battery gas has exploded under the messes!", {"compartment": "messes"})
	w.boat.hull = maxf(0.05, w.boat.hull - 0.08 * size)
	w.boat.transient_db = 14.0
	w.boat.wear(w, "battery", 0.45 * size)
	w.rooms.ignite(w, "messes", 0.3 * size)
	w.rooms.cut_power(w, "messes")
