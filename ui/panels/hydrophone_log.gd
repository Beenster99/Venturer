class_name HydrophoneLog
extends RefCounted
## What the hydrophone has heard and where it was pointing then. Only the bearing it was trained on is ever written down,
## so the picture fills as somebody searches, and a direction nobody has listened to stays dark.

const BINS := 120                 ## Three degrees each
const ROW_S := 6.0                ## One line of the paper
const ROWS := 100                 ## Ten minutes
const JUMP := 45.0                ## A quicker turn than this is a jump, and what lay between was not heard

static var bins: Array = []       ## bin -> {t, v, kind}
static var rows: Array = []       ## Newest last: {t, heard: PackedFloat32Array with -1 where nobody listened, contacts: {id: bearing}}
static var _was := -1.0


static func start() -> void:
	bins = []
	bins.resize(BINS)
	rows = []
	_was = -1.0


static func follow(s: Dictionary) -> void:
	var sound: Dictionary = s.get("hydrophone", {})
	var now: float = s.get("clock", {}).get("time_s", 0.0)
	if bins.is_empty() or (not rows.is_empty() and now < rows[-1].t):
		start()
	if rows.is_empty() or now >= rows[-1].t + ROW_S:
		var blank := PackedFloat32Array()
		blank.resize(BINS)
		blank.fill(-1.0)
		rows.append({"t": now, "heard": blank, "contacts": {}})
		if rows.size() > ROWS:
			rows.pop_front()
	for c: Dictionary in s.get("contacts", []):
		if c.status not in ["lost", "sunk"] and c.age_s < 60.0:
			rows[-1].contacts[c.id] = c.bearing_deg
	if sound.is_empty() or not sound.get("works", true) or s.get("boat", {}).get("surfaced", false):
		_was = -1.0
		return
	var loudest := 0.0
	var kind := ""
	for one: Dictionary in sound.get("sounds", []):
		if one.strength > loudest:
			loudest = one.strength
			kind = one.kind
	var at: float = sound.bearing_deg
	var turned := wrapf(at - _was, -180.0, 180.0) if _was >= 0.0 else 0.0
	var steps := int(absf(turned) / (360.0 / BINS)) if absf(turned) < JUMP else 0
	for i in steps + 1:
		var bin := bin_of(at - signf(turned) * i * 360.0 / BINS)
		bins[bin] = {"t": now, "v": loudest, "kind": kind}
		rows[-1].heard[bin] = maxf(rows[-1].heard[bin], loudest)
	_was = at


static func bin_of(bearing: float) -> int:
	return int(fposmod(bearing, 360.0) / (360.0 / BINS)) % BINS
