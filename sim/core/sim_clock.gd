class_name SimClock
extends SimObject
## The one clock everyone shares. Going faster needs the whole crew; anyone can slow down at once.

const TICK := 0.2
const STEPS: Array[int] = [1, 5, 15, 30, 60]

var tick_count := 0
var multiplier := 1
var max_multiplier := 60
var limit_reason := ""
var players: Array = [1]
var votes := {}
var pause_votes := {}
var paused := false
var backlog_s := 0.0
var start_unix := 0


func time_s() -> float:
	return tick_count * TICK


func set_players(ids: Array) -> void:
	players = ids.duplicate()
	for book: Dictionary in [votes, pause_votes]:
		for id in book.keys():
			if not id in players:
				book.erase(id)
	_count_pause()
	_count_votes()


func vote(player: int, wanted: int) -> bool:
	if not wanted in STEPS:
		return false
	votes[player] = wanted
	if wanted < multiplier:
		multiplier = wanted
		for id in votes:
			votes[id] = mini(votes[id], wanted)
	_count_votes()
	return true


func vote_pause(player: int, on: bool) -> void:
	if on:
		pause_votes[player] = true
	else:
		pause_votes.clear()
	_count_pause()


## Returns true if the crew's speed had to be cut.
func limit(maximum: int, reason: String) -> bool:
	max_multiplier = maximum
	limit_reason = reason
	# A wish for more than is allowed becomes a wish for as much as is allowed, so the others are asked for something they can agree to.
	for id: Variant in votes.keys():
		if votes[id] > maximum:
			if maximum > 1:
				votes[id] = maximum
			else:
				votes.erase(id)
	if multiplier > maximum:
		drop(maximum)
		return true
	return false


## Slows down and clears the votes, so speeding up again is a fresh decision.
func drop(to: int = 1) -> void:
	multiplier = mini(multiplier, to)
	votes.clear()


func ticks_due(real_delta: float) -> int:
	if paused:
		return 0
	backlog_s += minf(real_delta, 0.25) * multiplier
	var due := int(backlog_s / TICK)
	backlog_s -= due * TICK
	return due


func date_time() -> Dictionary:
	return Time.get_datetime_dict_from_unix_time(start_unix + int(time_s()))


func time_of_day_h() -> float:
	return fposmod((start_unix % 86400) + time_s(), 86400.0) / 3600.0


func snapshot() -> Dictionary:
	var d := date_time()
	return {"time_s": time_s(), "date": "%04d-%02d-%02d" % [d.year, d.month, d.day], "time_of_day_h": time_of_day_h(),
		"multiplier": multiplier, "max_multiplier": max_multiplier, "limit_reason": limit_reason, "steps": STEPS.duplicate(),
		"votes": votes.duplicate(), "paused": paused, "pause_votes": pause_votes.keys()}


func _count_votes() -> void:
	if players.is_empty():
		return
	var agreed := 60
	for id in players:
		if not votes.has(id):
			return
		agreed = mini(agreed, votes[id])
	multiplier = mini(agreed, max_multiplier)


func _count_pause() -> void:
	paused = not players.is_empty() and players.all(func(id: Variant) -> bool: return pause_votes.has(id))
