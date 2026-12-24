class_name SimSequels
extends RefCounted
## What comes of a request once the patrol is over, or once its days have passed with nobody going. What the crew did, half
## did or left alone changes what is asked next, and what is true when it gets there. The table is `follows` in
## data/sea/requests.json. Nobody is told that one thing hangs on another beyond what the staff would say themselves.

const LONGEST := 4                ## requests in one story
const PATIENCE := 25              ## days a follow-up waits for its turn before it is forgotten
const NAMES := ["Tamarisk", "Umber", "Stormcock", "Tristram", "Ulva", "Sorrel"]
const CALMER := 0.975             ## how fast a coast forgets, each day


## Other boats of the flotilla, none of them this crew's own.
static func names(c: SimCampaign) -> Array:
	var ours: String = c.boat().get("name", "")
	var found: Array = []
	var classes: Dictionary = SimData.record("campaign", "flotilla").classes
	for id: String in classes:
		if c.date() >= classes[id].from:
			found.append_array(classes[id].names.filter(func(n: String) -> bool: return not ours.contains(n)))
	return found if found.size() >= 2 else NAMES


# --- what happened ----------------------------------------------------------

## In one word, what the patrol made of a request, as the table knows it.
static func how_it_went(w: SimWorld, r: Dictionary) -> String:
	var q := w.requests
	var ours: bool = not q.canoe.is_empty() and q.canoe.request == r.id
	if ours and r.kind == "landing" and r.meets == "enemy":
		return "caught"
	if ours and q.left_behind > 0 or ours and q.canoe.state != "lost":
		return "left"
	var did: bool = r.result != null
	match r.kind:
		"landing":
			return "not_done" if not did else ("done" if r.meets == "friends" else "alone")
		"look":
			return "not_done" if not did else ("empty" if r.told.is_empty() else "seen")
		"rescue":
			return "done" if did and r.points > 10.0 else "not_done"
		"shell":
			return "done" if r.target.health <= 0.0 else ("half" if r.target.health <= 0.55 else "not_done")
		"beacon":
			return "done" if did and r.looked_s > 0.5 * SimErrands.BEACON_S else "not_done"
		"survey":
			if not did:
				return "not_done"
			return "done" if r.get("sounded", false) and r.looked_s >= SimErrands.PHOTOGRAPH_S else ("sounded" if r.get("sounded", false) else "photographed")
		"raid":
			return "done" if r.target.health <= 0.0 else "not_done"
		"ship", "harbour", "line":
			var her := SimPatrolLine.ship(w, r)
			if her != null and her.sunk:
				return "done"
			if her != null and her.health < 0.8:
				return "hurt"
			if r.kind == "harbour" and r.get("gone", false):
				return "gone"
			if r.kind == "ship" and her == null:
				return "not_there"
			return "seen" if r.kind != "ship" and did else "not_done"
	return "done" if did else "not_done"


## The ship a follow-up would be about: the greatest that was made out at anchor, or the one that was asked for.
static func _ship_of(w: SimWorld, r: Dictionary, asked_for: String) -> String:
	if r.kind != "look":
		return asked_for
	var best := ""
	for id: String in r.told:
		var spec := w.ship(id).spec()
		if spec.type in ["merchant", "warship"] and spec.worth > 20.0 and not w.ship(id).sunk and (best == "" or spec.worth > SimData.ship(best).worth):
			best = w.ship(id).spec_id
	return best


static func after_patrol(c: SimCampaign, r: Dictionary, w: SimWorld, at_sea: Dictionary, lost: bool) -> void:
	var stirred: float = 0.5 * float(at_sea.alert_s >= 0.0) + 0.35 * float(at_sea.has("target") and at_sea.target.health < 1.0) + 0.3 * float(w.requests.left_behind > 0)
	if stirred > 0.0:
		c.watched[r.area] = minf(1.0, c.watched.get(r.area, 0.0) + stirred)
	if lost or at_sea.received_s < 0.0:
		return
	var word := how_it_went(w, at_sea)
	if word == "not_done" and r.result == null and r.days[1] > c.day + 3:
		return  # there is time yet, and the request still stands
	r.settled = true
	var about := {"ship": _ship_of(w, at_sea, r.get("ship", ""))}
	if SimErrands.table()[r.kind].get("coast", false) and r.kind != "beacon":
		about.spot = [at_sea.x, at_sea.y]
	elif r.get("more", {}).has("spot"):
		about.spot = r.more.spot
	if at_sea.has("target"):
		about.target = at_sea.target.kind
	_follow(c, r, word, about)


# --- what follows -----------------------------------------------------------

static func _follow(c: SimCampaign, r: Dictionary, word: String, about: Dictionary) -> void:
	if r.get("step", 0) >= LONGEST - 1:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([c.seed_value, r.id, word, "follows"])
	var luck := rng.randf()
	for f: Dictionary in SimData.record("sea", "requests").follows.get(r.kind, {}).get(word, []):
		if int(f.get("level", SimErrands.table()[f.kind].level)) > c.level() or f.get("needs_ship", false) and about.get("ship", "") == "" or f.get("here", false) and not about.has("spot") or f.why in c.stories:
			continue
		luck -= f.chance
		if luck > 0.0:
			continue
		c.stories.append(f.why)
		if c.stories.size() > 12:
			c.stories.pop_front()
		var more: Dictionary = f.get("give", {}).duplicate(true)
		if f.get("needs_ship", false):
			more.ship = about.ship
		if f.get("here", false):
			more.spot = about.spot
			if f.get("same_target", false):
				more.target = about.target
		var ship: String = about.get("ship", "") if f.get("needs_ship", false) else ""
		var name := SimErrands.the(SimData.ship(ship)) if ship != "" else ""
		var why: String = f.why.replace("{Ship}", SimErrands.capital(name)).replace("{ship}", name).replace("{area}", SimData.scenario(r.area).title)
		c.following.append({"day": c.day + rng.randi_range(int(f.wait[0]), int(f.wait[1])), "kind": f.kind, "area": r.area, "why": why, "ship": ship, "she": ship != "", "more": more, "step": int(r.get("step", 0)) + 1, "after": r.id,
			"level": clampi(int(r.get("level", 1)) + int(rng.randf() < 0.4), int(SimErrands.table()[f.kind].level), maxi(c.level(), int(SimErrands.table()[f.kind].level)))})
		return


static func new_day(c: SimCampaign) -> void:
	for area: String in c.watched.keys():
		c.watched[area] *= CALMER
		if c.watched[area] < 0.05:
			c.watched.erase(area)
	# What nobody went to do has an end of its own.
	for r: Dictionary in c.requests:
		if r.result == null and not r.get("settled", false) and r.days[1] < c.day and not r.aboard and c.state == "in_port":
			r.settled = true
			var about := {"ship": r.get("ship", "")}
			if r.get("more", {}).has("spot"):
				about.spot = r.more.spot
			if r.get("more", {}).has("target"):
				about.target = r.more.target
			_follow(c, r, "left_alone", about)
	if c.state != "in_port":
		return
	var rng := RandomNumberGenerator.new()
	for f: Dictionary in c.following.duplicate():
		if c.day < f.day:
			continue
		var in_the_way := c.requests.any(func(r: Dictionary) -> bool: return r.area == f.area and r.kind == f.kind and r.result == null and r.days[1] >= c.day)
		if in_the_way or SimStaff.stale(c, f.area, f.kind):
			if c.day > f.day + PATIENCE:
				c.following.erase(f)
			continue
		c.following.erase(f)
		if f.ship != "" and not SimSensors.serves(SimData.ship(f.ship), c.theatre_of(f.area), c.date_on(c.day + 20).left(7)):
			continue  # she has left these waters by then
		rng.seed = hash([c.seed_value, c.day, f.after, "sequel"])
		SimStaff.ask_soon(c, f.area, f.kind, rng, {"people": rng.randi_range(1, 3), "level": f.level, "luck": rng.randi() % 1000, "ship": f.ship, "she": f.she, "why": f.why, "more": f.more, "step": f.step, "after": f.after})
