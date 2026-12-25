class_name TorpedoPanel
extends BoardPanel
## The torpedo board: every tube, what is in it, and orders to load, make ready or shut.

const STAGES := {"drain": "Draining the tube", "open": "Opening the door", "rig": "Rigging the gear", "haul": "Hauling in", "shut": "Shutting the door"}
const STATES := {"empty": "Empty", "loading": "Loading", "loaded": "Loaded, cap shut", "opening": "Bow cap opening", "ready": "Ready to fire", "fired": "Fired",
	"service": "Drawn back"}

var _body: VBoxContainer


func _init() -> void:
	super()
	id = "torpedo"


func _ready() -> void:
	var paper := PaperPanel.new(44)
	Kit.full_rect(paper)
	paper.offset_left = 340
	paper.offset_right = -340
	paper.offset_top = 140
	paper.offset_bottom = -Subtitles.strip()
	add_child(paper)
	_body = Kit.column(8)
	paper.add_child(Kit.scroll(_body))
	update(Net.snapshot)
	var first := _body.find_child("Order*", true, false)
	if first:
		UI.quiet_focus.call_deferred(first as Control)


func help_page() -> String:
	return "torpedoes"


func update(s: Dictionary) -> void:
	var weapons: Dictionary = s.get("weapons", {})
	var tubes: Array = weapons.get("tubes", [])
	var signature := JSON.stringify([_solution_words(s), Sitrep.why_not_loading(s), tubes.map(func(t: Dictionary) -> String: return _held_up(t, s)), weapons.get("reloads"), tubes.map(func(t: Dictionary) -> Array: return [t.id, t.state, roundi(t.progress * 40.0), snappedf(t.run_depth_m, 0.1)])])
	if signature != _signature:
		_signature = signature
		keep_focus(_fill.bind(weapons, tubes))


func _fill(weapons: Dictionary, tubes: Array) -> void:
	Kit.clear(_body)
	_body.add_child(Kit.label("Torpedo board", "PaperHeading"))
	_body.add_child(Kit.label("%d spare torpedoes. Loading can be heard. The sailors stop it under silent routine." % weapons.get("reloads", 0), "PaperBody", true))
	var solution := _solution_words(Net.snapshot)
	if solution != "":
		_body.add_child(Kit.label(solution, "PaperBody", true))
	if not tubes.is_empty():
		var now: float = tubes[0].run_depth_m
		var set_row := Kit.row(12)
		var words := Kit.label("Running depth, all tubes", "PaperBody")
		words.size_flags_horizontal = SIZE_EXPAND_FILL
		set_row.add_child(words)
		for step: Array in [["Shallower", -0.61], ["", 0.0], ["Deeper", 0.61]]:
			if step[0] == "":
				var value := Kit.label(Units.depth(now), "PaperSubheading")
				value.custom_minimum_size.x = 90
				value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				set_row.add_child(value)
				continue
			var b := Kit.button(step[0], "PaperButton", func() -> void: order("torpedo_depth", {"depth_m": clampf(now + step[1], 2.0, 13.0)}))
			b.name = "OrderDepth" + step[0]
			set_row.add_child(b)
		_body.add_child(set_row)
		_body.add_child(HSeparator.new())
		(_body.get_child(-1) as Control).theme_type_variation = "PaperLine"
	var spares: int = weapons.get("reloads", 0)
	if tubes.any(func(t: Dictionary) -> bool: return t.kind == "internal" and t.state in ["empty", "fired"]):
		var why := "There are no spare torpedoes left to load." if spares < 1 else Sitrep.why_not_loading(Net.snapshot)
		if why != "":
			_body.add_child(Kit.label(why, "TypedStrong", true))
	for t: Dictionary in tubes:
		var line := Kit.row(16)
		var name := Kit.label(t.name, "PaperSubheading")
		name.size_flags_horizontal = SIZE_EXPAND_FILL
		line.add_child(name)
		var words: String = STATES.get(t.state, t.state)
		if t.state == "loading":
			var stage: Variant = t.get("stage")
			words = "%s, %s" % [STAGES.get(stage, "Loading"), Units.duration(t.seconds_left) + " left" if t.get("seconds_left") != null else "%d%%" % roundi(t.progress * 100)]
		elif t.state == "ready":
			words += ", set to %s" % Units.depth(t.run_depth_m)
		var state := Kit.label(words, "PaperBody")
		state.custom_minimum_size.x = 330
		line.add_child(state)
		var act := Button.new()
		act.name = "Order_%d" % t.id
		act.theme_type_variation = "PaperButton"
		act.custom_minimum_size.x = 170
		match t.state:
			"loaded":
				act.text = "Make ready"
				act.pressed.connect(func() -> void: order("tube_ready", {"tube": t.id, "ready": true}))
			"ready":
				act.text = "Shut the cap"
				act.pressed.connect(func() -> void: order("tube_ready", {"tube": t.id, "ready": false}))
			"empty", "fired":
				act.text = "Load" if t.kind == "internal" else "Outside the hull"
				act.disabled = t.kind != "internal" or weapons.get("reloads", 0) <= 0
				act.pressed.connect(func() -> void: order("tube_load", {"tube": t.id}))
			_:
				act.text = {"opening": "Opening", "service": "Not ready"}.get(t.state, "Loading")
				act.disabled = true
		line.add_child(act)
		_body.add_child(line)
		var why := _held_up(t, Net.snapshot)
		if why != "":
			_body.add_child(Kit.label(why, "PaperNote", true))


## Why a tube that is being loaded has stopped, or the step it is at.
static func _held_up(t: Dictionary, s: Dictionary) -> String:
	if t.state != "loading":
		return ""
	var stopped := ControlTable.why_stopped(t, s)
	if stopped == "" and Sitrep.sailors_load(s) and t.get("hands", 0) == 0:
		return ""      # Nobody has to do anything
	return stopped if stopped != "" else HandWork.ELSEWHERE.get(t.get("stage"), "")


## The calculator's answer in words, as far as the host's firing aids allow.
func _solution_words(s: Dictionary) -> String:
	var aids: String = Settings.shared_value("gameplay/firing_aids")
	var solution: Dictionary = s.get("solution", {})
	if aids == "off" or not solution.get("solved", false):
		return ""
	var angle: float = solution.get("director_angle_deg", 0.0)
	var target := "Contact %s" % solution.get("contact", "")
	for c: Dictionary in s.get("contacts", []):
		if c.id == solution.get("contact") and c.get("description", "") != "":
			target += " (%s)" % c.description
	var words := "%s: the firing angle is %s." % [target, Units.relative(angle)]
	if solution.get("torpedo", "mk8_2star") == "mk4":
		words += " It is worked out for the slower Mark IV."
	if solution.get("facing", "bow") == "stern":
		words += " This is for the stern tube."
	if solution.get("time_to_fire_s") != null:
		words += " She reaches it in about %s." % Units.duration(maxf(solution.time_to_fire_s, 0.0))
	if aids == "full":
		var one: float = solution.get("hit_chance", 0.0)
		words += " Estimated chance of a hit: %s for one torpedo, %s that at least one of the salvo hits." % [_percent(one), _percent(solution.get("salvo_chance", one))]
		if solution.get("wary", false):
			words += " She has been seen to be alarmed, so she may turn."
		if solution.get("stale", false):
			words += " These figures are out of date."
	return words


func _percent(chance: float) -> String:
	return "under 5%" if chance < 0.05 else "about %d%%" % (roundi(chance * 20.0) * 5)
