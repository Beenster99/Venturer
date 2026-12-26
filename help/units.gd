class_name Units
extends RefCounted
## Turns the simulation's metres, seconds and degrees into what this player reads.


static func naval() -> bool:
	return Settings.get_value("gameplay/units") == "naval"


static func depth(m: float) -> String:
	if not naval():
		return "%d m" % roundi(m)
	var feet := m * 3.28084
	return "%d ft" % (roundi(feet / 5.0) * 5 if feet > 95.0 else roundi(feet))


## Ranges are rounded as far as anyone could honestly judge them.
static func distance(m: float) -> String:
	var v := m * 1.09361 if naval() else m
	var to := 500.0 if v > 5000.0 else (100.0 if v > 500.0 else 10.0)
	return "%s %s" % [thousands(roundi(v / to) * int(to)), "yd" if naval() else "m"]


static func length(m: float) -> String:
	return "%d ft" % roundi(m * 3.28084) if naval() else "%d m" % roundi(m)


static func speed(kn: float) -> String:
	var words := ("%.1f knots" % kn).replace(".0 ", " ")
	return "1 knot" if words == "1 knots" else words


static func bearing(deg: float) -> String:
	return "%03d°" % posmod(roundi(deg), 360)


## Naval relative bearing: red to port, green to starboard.
static func relative(deg: float) -> String:
	var rel := wrapf(deg, -180.0, 180.0)
	if absf(rel) < 3.0: return "ahead"
	if absf(rel) > 177.0: return "astern"
	return "%s %d" % ["red" if rel < 0 else "green", roundi(absf(rel))]


static func duration(seconds: float) -> String:
	var s := maxi(roundi(seconds), 0)
	if s < 90: return "%d s" % s
	if s < 5400: return "%d min" % roundi(s / 60.0)
	return hours(s / 3600.0) if s < 36000 else "%d h" % roundi(s / 3600.0)


static func hours(h: float) -> String:
	if h > 72.0: return "days"
	if h >= 10.0: return "%d h" % roundi(h)
	if h >= 1.5: return ("%.1f" % h).trim_suffix(".0") + " h"
	return "%d min" % roundi(h * 60.0)


static func clock(hour: float) -> String:
	var minutes := posmod(int(hour * 60.0), 1440)
	var h := floori(minutes / 60.0)
	if Settings.get_value("gameplay/clock_24h"):
		return "%02d%02d" % [h, minutes % 60]
	return "%d:%02d %s" % [12 if h % 12 == 0 else h % 12, minutes % 60, "am" if h < 12 else "pm"]


const MONTHS := ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]


static func date(iso: String) -> String:
	var parts := iso.split("-")
	if parts.size() != 3: return iso
	return "%d %s %s" % [int(parts[2]), MONTHS[int(parts[1]) - 1], parts[0]]


static func month(iso: String) -> String:
	return "%s %s" % [MONTHS[int(iso.get_slice("-", 1)) - 1], iso.get_slice("-", 0)]


static func thousands(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(-3)
	return ("-" if n < 0 else "") + s + out
