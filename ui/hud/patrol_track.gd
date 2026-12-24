class_name PatrolTrack
extends RefCounted
## Where our own boat has been, and what happened there, as the navigator would pencil it. Only what the crew knows:
## her own plotted position, and events in the place where she was when they reached her.

const MOST := 600                 ## Points kept. When there are more, every second one goes
const SAVED := 200
const MARKS := 14
const TOGETHER_S := 900.0         ## Things of one sort within this time make one mark
const SHOWN := {"torpedo_fired": "fired", "torpedo_hit": "hit", "contact_sunk": "", "charge_explosion": "charges", "spotted": "spotted", "torpedo_incoming": "",
	"picked_up": "", "aircraft_sighted": "", "wire_scrape": "", "folboat": ""}

static var points := PackedVector3Array()     ## Metres east, metres north, seconds since the patrol began
static var marks: Array = []                  ## [{"at": Vector2, "s", "clock", "kind", "count", "text"}]
static var _step := 60.0


static func start() -> void:
	points.clear()
	marks.clear()
	_step = 60.0


static func follow(s: Dictionary) -> void:
	var boat: Dictionary = s.get("boat", {})
	if not boat.has("x_m"):
		return
	var now := Vector3(boat.x_m, boat.y_m, s.get("clock", {}).get("time_s", 0.0))
	if not points.is_empty() and Vector2(points[-1].x, points[-1].y).distance_to(Vector2(now.x, now.y)) < _step:
		return
	points.append(now)
	if points.size() > MOST:
		points = _thinned(points, 2)
		_step *= 2.0


static func add_event(event: Dictionary) -> void:
	if not SHOWN.has(event.type):
		return
	var boat: Dictionary = Net.snapshot.get("boat", {})
	var clock: Dictionary = Net.snapshot.get("clock", {})
	var kind: String = SHOWN[event.type] if SHOWN[event.type] != "" else event.type
	var now: float = clock.get("time_s", 0.0)
	for i in range(marks.size() - 1, -1, -1):
		if marks[i].kind == kind and now - marks[i].s < TOGETHER_S and event.type != "contact_sunk":
			marks[i].count += 1
			return
	if marks.size() < MARKS:
		marks.append({"at": Vector2(boat.get("x_m", 0.0), boat.get("y_m", 0.0)), "s": now, "clock": Units.clock(clock.get("time_of_day_h", 0.0)), "kind": kind, "count": 1, "text": event.get("text", "")})


## What a mark says in the report.
static func words(mark: Dictionary) -> String:
	var n: int = mark.count
	match mark.kind:
		"fired": return "Fired a torpedo." if n == 1 else "Fired %d torpedoes." % n
		"hit": return "A torpedo hit." if n == 1 else "%d torpedoes hit." % n
		"charges": return "One depth charge." if n == 1 else "%d depth charges." % n
		"spotted": return "The enemy knew we were there."
	return mark.text


static func to_save() -> Dictionary:
	var few := points
	while few.size() > SAVED:
		few = _thinned(few, 2)
	var flat: Array = []
	for p in few:
		flat.append_array([roundi(p.x), roundi(p.y), roundi(p.z)])
	return {"points": flat, "marks": marks.map(func(m: Dictionary) -> Array: return [roundi(m.at.x), roundi(m.at.y), roundi(m.s), m.clock, m.kind, m.count, m.text])}


static func from_save(kept: Dictionary) -> void:
	start()
	var flat: Array = kept.get("points", [])
	for i in range(0, flat.size() - 2, 3):
		points.append(Vector3(flat[i], flat[i + 1], flat[i + 2]))
	for m: Array in kept.get("marks", []):
		if m.size() == 7:
			marks.append({"at": Vector2(m[0], m[1]), "s": float(m[2]), "clock": str(m[3]), "kind": str(m[4]), "count": int(m[5]), "text": str(m[6])})
	if points.size() > 1:
		_step = maxf(_step, Vector2(points[0].x, points[0].y).distance_to(Vector2(points[1].x, points[1].y)))


## The first and the last point always stay.
static func _thinned(from: PackedVector3Array, every: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in from.size():
		if i % every == 0 or i == from.size() - 1:
			out.append(from[i])
	return out
