class_name TimeStrip
extends PanelContainer
## Ship's time, date and the time multiplier. Speeding up is asked for and agreed; slowing is instant.

var _clock: Label
var _date: Label
var _dial: Dial
var _note: Label
var _request: HBoxContainer
var _state: Dictionary = {}
var _signature := ""


func _init() -> void:
	theme_type_variation = "Hud"
	set_anchors_preset(PRESET_CENTER_TOP)
	grow_horizontal = GROW_DIRECTION_BOTH
	offset_top = 26
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	var col := Kit.column(6)
	var line := Kit.row(22)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	_clock = Kit.label("", "Readout")
	_date = Kit.label("", "Quiet")
	_dial = Dial.new()
	for part: Control in [_clock, _date, _dial]:
		line.add_child(part)
	col.add_child(line)
	_note = Kit.label("", "Small")
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_note)
	_request = Kit.row(10)
	_request.alignment = BoxContainer.ALIGNMENT_CENTER
	_request.hide()
	col.add_child(_request)
	add_child(col)


func update(snapshot: Dictionary) -> void:
	_state = snapshot.get("clock", {})
	_clock.text = Units.clock(_state.get("time_of_day_h", 0.0))
	_date.text = Units.date(_state.get("date", ""))
	_dial.steps = _state.get("steps", [1, 5, 15, 30, 60])
	_dial.rate = roundi(_state.get("multiplier", 1))
	_dial.ceiling = roundi(minf(_state.get("max_multiplier", 60), Settings.shared_value("gameplay/max_time_rate")))
	_dial.wanted = _best_request()
	_dial.queue_redraw()
	if _state.get("paused", false):
		_note.text = "Patrol paused. The menu has “Carry on”."
	else:
		_note.text = (("Up to %d×. " % _dial.ceiling if _dial.ceiling > 1 else "Real time only. ") + _reason()).strip_edges() if _dial.ceiling < 60 else ""
	_note.visible = _note.text != ""
	_update_request()


func _reason() -> String:
	var why: Variant = _state.get("limit_reason", "")
	return ControlGuide.time_reason(str(why) if why != null else "")


func _votes() -> Dictionary:
	return _state.votes if _state.get("votes") is Dictionary else {}


func _vote_of(peer: int) -> int:
	return int(_votes().get(peer, _votes().get(str(peer), 0)))


## The highest speed anyone is asking for above the present one.
func _best_request() -> int:
	var best := 0
	for id: Variant in _votes():
		if int(_votes()[id]) > _dial.rate:
			best = maxi(best, int(_votes()[id]))
	return best


## Who wants to pause, while the patrol still runs.
func _wanting_a_pause() -> Array:
	var votes: Variant = _state.get("pause_votes", [])
	if _state.get("paused", false) or not votes is Array:
		return []
	return UI.crew.roster().filter(func(p: Dictionary) -> bool: return p.peer_id in votes)


func _asked_to_pause() -> bool:
	var wanting := _wanting_a_pause()
	return not wanting.is_empty() and not wanting.any(func(p: Dictionary) -> bool: return p.get("is_local", false))


func has_request() -> bool:
	return _asked_to_pause() or _wants_speed()


func _wants_speed() -> bool:
	return _dial.wanted > 0 and _vote_of(UI.crew.me().get("peer_id", 1)) < _dial.wanted


func _update_request() -> void:
	var asked := PackedStringArray()
	var waiting := PackedStringArray()
	if _dial.wanted > 0:
		for player: Dictionary in UI.crew.roster():
			if player.get("connected", true):
				(asked if _vote_of(player.peer_id) >= _dial.wanted else waiting).append(player.name)
	var pausing := ", ".join(_wanting_a_pause().map(func(p: Dictionary) -> String: return p.name))
	var signature := "%d|%s|%s|%s|%s" % [_dial.wanted, ",".join(asked), ",".join(waiting), pausing, Settings.using_pad]
	if signature == _signature:
		return
	_signature = signature
	Kit.clear(_request)
	_request.visible = _asked_to_pause() or _dial.wanted > 0 and not waiting.is_empty()
	reset_size.call_deferred()
	if not _request.visible:
		return
	if _asked_to_pause():
		_request.add_child(Kit.label("%s would like to pause" % pausing))
		_request.add_child(Kit.key_cap(Settings.key_name("accept")))
		_request.add_child(Kit.label("Agree"))
		UI.sound("hint")
	elif _wants_speed():
		_request.add_child(Kit.label("%s would like %d times speed" % [" and ".join(asked), _dial.wanted]))
		_request.add_child(Kit.key_cap(Settings.key_name("accept")))
		_request.add_child(Kit.label("Agree"))
		UI.sound("hint")
	else:
		_request.add_child(Kit.label("Asked for %d times speed. Waiting for %s." % [_dial.wanted, " and ".join(waiting)]))


## Step up asks the crew. Step down happens at once.
func ask(direction: int) -> void:
	var steps: Array = _dial.steps
	var from := maxi(_dial.rate, _dial.wanted if not _wants_speed() else 0)
	var at := 0
	for i in steps.size():
		if int(steps[i]) <= from:
			at = i
	var next := int(steps[clampi(at + direction, 0, steps.size() - 1)])
	if direction > 0 and next > _dial.ceiling:
		var why := _reason()
		UI.notice(why if why != "" else "Time cannot go any faster at the moment.", "caution")
	elif next != from:
		UI.sound("tick")
		UI.crew.request_rate(next)


func agree() -> void:
	UI.sound("tick")
	if _asked_to_pause():
		UI.crew.pause_vote(true)
	elif not UI.crew.vote().is_empty():
		UI.crew.answer_vote(true)
	else:
		UI.crew.request_rate(_dial.wanted)


## The multiplier as an engine-room telegraph: a pointer over marked steps.
class Dial extends Control:
	var steps: Array = [1, 5, 15, 30, 60]
	var rate := 1
	var ceiling := 60
	var wanted := 0
	var _shown := 0.0
	func _init() -> void:
		custom_minimum_size = Vector2(260, 46)
		mouse_filter = MOUSE_FILTER_IGNORE
	func _x(i: float) -> float:
		return 20.0 + i * (size.x - 40.0) / maxf(steps.size() - 1, 1)
	func _process(delta: float) -> void:
		var at := 0
		for i in steps.size():
			if int(steps[i]) <= rate:
				at = i
		if not is_equal_approx(_shown, at):
			_shown = move_toward(_shown, at, delta * 6.0)
			queue_redraw()
	func _draw() -> void:
		var font := VTheme.font("sans_narrow")
		var y := size.y - 10.0
		draw_line(Vector2(_x(0), y), Vector2(_x(steps.size() - 1), y), VTheme.colour("line"), 2.0)
		for i in steps.size():
			var step := int(steps[i])
			var c := VTheme.colour("bone" if step == rate else "fog", 1.0 if step <= ceiling else 0.35)
			var words := "%d×" % step
			var font_size := VTheme.size(21)
			var w := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			draw_string(font, Vector2(_x(i) - w * 0.5, y - 12), words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, c)
			draw_line(Vector2(_x(i), y - 4), Vector2(_x(i), y + 4), c, 2.0)
			if step == wanted:
				draw_arc(Vector2(_x(i), y), 8.0, 0, TAU, 24, VTheme.colour("brass"), 2.0, true)
		draw_circle(Vector2(_x(_shown), y), 5.5, VTheme.colour("brass"), true, -1.0, true)
