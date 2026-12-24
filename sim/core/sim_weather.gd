class_name SimWeather
extends SimObject
## The weather of one patrol. It keeps within what the month brings but never stands still: it freshens, clears,
## rains, and now and then a squall or a fog bank goes over. The glass moves some time before the sky does.

const TURNS_S := [1500.0, 3600.0]     ## how long a change takes to come on
const WARNING_S := [1500.0, 4200.0]   ## how long the glass moves first
const DROPS := ["heavy snow", "snow", "rain"]

var climate := {}            ## the month's ranges, or empty where the weather is to stay as it is
var from := {}               ## {sea_state, visibility_m, cloud} at the start of the change
var to := {}
var word_next := ""
var starts_s := INF
var ends_s := INF
var glass := 1015.0
var glass_to := 1015.0
var glass_before := 1015.0   ## what it has stood at over the last hour or two, for the tendency
var patch := {}              ## a squall or fog bank going over: {kind, from_s, to_s}
var settled := {}            ## the weather under the patch


func setup(w: SimWorld, months: Dictionary) -> void:
	climate = months.duplicate(true)
	settled = _now(w)
	glass = _pressure(w.environment.weather, w.environment.sea_state)
	glass_to = glass
	glass_before = glass
	if not climate.is_empty():
		_plan(w, w.rng.randf_range(0.0, 5400.0))


func _now(w: SimWorld) -> Dictionary:
	return {"sea_state": w.environment.sea_state, "visibility_m": w.environment.visibility_m, "cloud": w.environment.cloud}


## Low when it blows and rains, high when it is clear and calm.
func _pressure(word: String, sea: float) -> float:
	var wet := 9.0 if "heavy" in word else (6.0 if "rain" in word or "snow" in word else (2.0 if "overcast" in word else -4.0))
	return 1021.0 - wet - sea * 3.2


func _plan(w: SimWorld, wait_s: float) -> void:
	var rng := w.rng
	from = settled.duplicate()
	word_next = climate.weather[rng.randi() % climate.weather.size()]
	# Mostly it goes on much as it was, a little better or worse; it seldom turns right round.
	var bold := rng.randf_range(0.35, 1.0)
	to = {}
	for key: String in ["sea_state", "visibility_m", "cloud"]:
		to[key] = lerpf(from[key], w._pick(climate[key]), bold)
	if _wet(word_next):
		to.visibility_m = minf(to.visibility_m, w._pick(climate.visibility_m) * 0.6)
		to.cloud = maxf(to.cloud, 0.85)
		to.sea_state += 0.3
	elif _wet(w.environment.weather):
		to.visibility_m = w._pick(climate.visibility_m)
	var t := w.clock.time_s()
	starts_s = t + wait_s + rng.randf_range(WARNING_S[0], WARNING_S[1])
	ends_s = starts_s + rng.randf_range(TURNS_S[0], TURNS_S[1])
	glass_to = _pressure(word_next, to.sea_state) + rng.randfn(0.0, 1.2)


func _wet(word: String) -> bool:
	return DROPS.any(func(d: String) -> bool: return d in word)


func step_second(w: SimWorld) -> void:
	if climate.is_empty() or w.tick_second % 5 != 0:
		return
	var t := w.clock.time_s()
	glass = move_toward(glass, glass_to, 5.0 * 4.0 / 3600.0)
	glass_before = lerpf(glass_before, glass, 5.0 / 5400.0)
	if t >= starts_s:
		var part := smoothstep(starts_s, ends_s, t)
		for key: String in to:
			settled[key] = lerpf(from[key], to[key], part)
		if part >= 0.35 and word_next != "" and word_next != w.environment.weather and patch.is_empty():
			_turn(w, word_next)
		if t >= ends_s:
			_plan(w, w.rng.randf_range(1800.0, 9000.0))
	_patches(w, t)
	var show := settled.duplicate()
	if not patch.is_empty():
		var over := smoothstep(patch.from_s, patch.from_s + 420.0, t) * (1.0 - smoothstep(patch.to_s - 420.0, patch.to_s, t))
		if patch.kind == "fog":
			show.visibility_m = lerpf(show.visibility_m, 900.0, over)
		else:
			show.visibility_m = lerpf(show.visibility_m, 2200.0, over)
			show.sea_state += 0.7 * over
			show.cloud = lerpf(show.cloud, 1.0, over)
	for key: String in show:
		w.environment[key] = show[key]
	w.environment.wind_kn = 2.0 + show.sea_state * 5.0


## A squall in broken weather, or fog over a quiet sea towards dawn.
func _patches(w: SimWorld, t: float) -> void:
	if not patch.is_empty():
		if t >= patch.to_s:
			if patch.kind == "squall":
				_turn(w, patch.word)
			else:
				_say(w, "The fog is thinning.")
			patch = {}
		return
	var hour := w.clock.time_of_day_h()
	var chance := 0.0
	var kind := "squall"
	if settled.sea_state < 1.9 and hour > 2.0 and hour < 9.0:
		kind = "fog"
		chance = 0.22
	elif settled.sea_state > 2.4 and settled.cloud > 0.45:
		chance = 0.16
	if w.rng.randf() < chance * 5.0 / 3600.0:
		var lasts := w.rng.randf_range(3600.0, 8000.0) if kind == "fog" else w.rng.randf_range(1300.0, 2600.0)
		patch = {"kind": kind, "from_s": t, "to_s": t + lasts, "word": w.environment.weather}
		if kind == "fog":
			_say(w, "Fog coming down.")
		else:
			w.environment.weather = "snow squall" if w.theatre == "norway" and w.month().right(2) in ["11", "12", "01", "02", "03"] else "rain squall"
			_say(w, "There's a squall coming over.")


func _turn(w: SimWorld, word: String) -> void:
	var before: String = w.environment.weather
	w.environment.weather = word
	if _wet(word) and not _wet(before):
		_say(w, "It's coming on to snow." if "snow" in word else "It's coming on to rain.")
	elif _wet(before) and not _wet(word):
		_say(w, "It's clearing.")


## Only somebody with his head out, or an eye at the periscope, can tell.
func _say(w: SimWorld, text: String) -> void:
	if w.boat.surfaced() or w.sensors.eye_height > 0.15:
		w.raise("weather", "info", text, {"weather": w.environment.weather})


func tendency() -> String:
	return "falling" if glass < glass_before - 0.7 else ("rising" if glass > glass_before + 0.7 else "steady")
