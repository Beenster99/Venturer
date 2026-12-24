class_name PortOfficeScreen
extends Screen
## The boat's papers in port: her condition and torpedoes, refits, the flotilla's other boats, the crew and the log.
## Every refit shows its cost beside its gain. Friends read the same pages; the host gives the orders.

const PAGES := [["boat", "The boat"], ["refits", "Refits"], ["boats", "Flotilla"], ["log", "Crew and log"]]

const OUTSIDE := "mk8_star_e"     ## The only torpedo that goes in the tubes outside the hull

var _open := "boat"
var _tabs: HBoxContainer
var _page: VBoxContainer
var _scroll: ScrollContainer
var _name: LineEdit
var _wishing := false     ## The kinds of work are written out


func _init(page := "boat") -> void:
	super()
	_open = page
	hints = [["ui_accept", "Select"], ["ui_cancel", "Back to the lobby"]]


func build() -> void:
	add_child(wash(0.86, false))
	var sheet := PaperPanel.new(48)
	sheet.anchor_left = 0.5
	sheet.anchor_right = 0.5
	sheet.anchor_bottom = 1.0
	sheet.offset_left = -660
	sheet.offset_right = 660
	sheet.offset_top = 56
	sheet.offset_bottom = -104
	add_child(sheet)
	var frame := Kit.column(12)
	sheet.add_child(frame)
	_tabs = Kit.row(10)
	for page: Array in PAGES:
		var tab := Kit.button(page[1], "PaperButton", _turn_to.bind(page[0]))
		tab.name = "Tab_" + page[0]
		tab.toggle_mode = true
		_tabs.add_child(tab)
	frame.add_child(_tabs)
	_page = Kit.column(10)
	_scroll = Kit.scroll(Kit.fill(Kit.margin(_page, 0, 0, 16, 0)))
	frame.add_child(_scroll)
	_fill()
	if not UI.campaign.changed.is_connected(_fill):
		UI.campaign.changed.connect(_fill)


func first_focus() -> Control:
	return _tabs.get_node("Tab_" + _open)


func _turn_to(page: String) -> void:
	_open = page
	_scroll.scroll_vertical = 0
	UI.sound("page")
	_fill()


func _fill() -> void:
	if not is_inside_tree() or not UI.campaign.running():
		return
	var had := get_viewport().gui_get_focus_owner()
	var had_name := had.name if had and _page.is_ancestor_of(had) else &""
	Kit.clear(_page)
	for tab: Button in _tabs.get_children():
		tab.set_pressed_no_signal(tab.name == "Tab_" + _open)
	var seen := UI.campaign.view()
	match _open:
		"boat": _fill_boat(seen)
		"refits": _fill_refits(seen)
		"boats": _fill_boats(seen)
		"log": _fill_log(seen)
	if had_name != &"":
		var again := _page.find_child(had_name, true, false) as Control
		if again == null or again is BaseButton and (again as BaseButton).disabled:
			again = first_focus()
		UI.quiet_focus(again)


# --- The boat -----------------------------------------------------------------------------------

func _fill_boat(seen: Dictionary) -> void:
	if seen.boat == null:
		_page.add_child(Kit.label("No boat", "PaperHeading"))
		_page.add_child(Kit.label("The last one was lost. Take over another from the flotilla.", "Typed", true))
		return
	var boat: Dictionary = seen.boat
	_page.add_child(Kit.label(CampaignKeeper.boat_name(boat.name), "PaperHeading", true))
	_page.add_child(Kit.label("%s, lying at %s. %s" % [Library.boat(boat.class_id).get("class_name", ""), seen.port.name, seen.port.get("note", "")], "PaperNote", true))
	if UI.crew.is_host():
		_name = LineEdit.new()
		_name.name = "Name"
		_name.theme_type_variation = "PaperEdit"
		_name.max_length = 24
		_name.text = _bare(boat.name)
		_name.custom_minimum_size.x = 340
		_name.text_submitted.connect(func(_t: String) -> void: _rename())
		var give := _action("Change her name", _rename, "Rename")
		_page.add_child(Kit.row(12, [Kit.label("HM Submarine", "PaperBody"), _name, give]))
	# Her condition on the left, and the boat herself on the right
	var state := Kit.column(10)
	state.size_flags_horizontal = SIZE_EXPAND_FILL
	state.add_child(_heading("Condition"))
	state.add_child(_fact("Hull", CampaignKeeper.condition_words(boat.hull)))
	var leaks := PackedStringArray()
	for id: String in boat.leaks: leaks.append(id.replace("_", " "))
	state.add_child(_fact("Leaks", _sentence(", ".join(leaks)) if not leaks.is_empty() else "None"))
	var worn: Array = boat.equipment.filter(func(e: Dictionary) -> bool: return e.condition <= 0.97)
	for part: Dictionary in worn:
		state.add_child(_fact(part.name, CampaignKeeper.condition_words(part.condition)))
	if worn.size() < boat.equipment.size():
		state.add_child(_fact("Everything else" if not worn.is_empty() else "Equipment", "Sound"))
	if boat.ready_on != null:
		state.add_child(_fact("In dock until", Units.date(boat.ready_on)))
	elif int(boat.repair_days) > 0:
		state.add_child(_fact("To mend it all", "%s in port. She can sail before then as she is." % CampaignKeeper.days(int(boat.repair_days))))
	var plate := RecognitionPlate.new(boat.class_id)
	plate.custom_minimum_size = Vector2(560, 210)
	_page.add_child(Kit.row(40, [state, plate]))
	_page.add_child(_heading("Torpedoes and shells"))
	_page.add_child(Kit.label("Unless you change them, she is filled before each patrol with the best there is in store.", "PaperNote", true))
	for outside: bool in [false, true]:
		var places := int(boat.torpedo_room.outside if outside else boat.torpedo_room.inside)
		if places < 1:
			continue
		var kinds: Array = [OUTSIDE] if outside else boat.torpedoes.keys() + seen.depot.keys().filter(func(id: String) -> bool: return not boat.torpedoes.has(id))
		kinds = kinds.filter(func(id: String) -> bool: return (id == OUTSIDE) == outside)
		var aboard := 0
		for id: String in kinds: aboard += int(boat.torpedoes.get(id, 0))
		_page.add_child(_fact("In the outside tubes" if outside else "Inside the hull", "%d of %d places filled" % [aboard, places]))
		for id: String in kinds:
			_page.add_child(_torpedo_line(boat, id, int(seen.depot.get(id, 0)), places - aboard))
	var next: Variant = seen.get("next_delivery")
	if next != null and str(next) != "":
		_page.add_child(_fact("Next delivery", Units.date(next)))
	_page.add_child(_fact("Gun", "%d rounds" % int(boat.gun_rounds)))


## How many of one kind she carries, with a way to take one more or one fewer.
func _torpedo_line(boat: Dictionary, id: String, store: int, room: int) -> Control:
	var have := int(boat.torpedoes.get(id, 0))
	var line := _fact(Library.data("weapons", id).get("name", id), "%d aboard, %d in store" % [have, store]) as HBoxContainer
	if UI.crew.is_host():
		for step: Array in [["One fewer", -1, have > 0], ["One more", 1, room > 0 and store > 0]]:
			var change := _action(step[0], func() -> void:
				var load: Dictionary = boat.torpedoes.duplicate()
				load[id] = have + step[1]
				UI.campaign.order("load", {"torpedoes": load}), "Load_%s%d" % [id, step[1]])
			change.disabled = not step[2]
			line.add_child(change)
	return line


## Her own name, without the words every boat has in front.
static func _bare(name: String) -> String:
	return name.trim_prefix("H.M. Submarine ").trim_prefix("H.M.")


func _rename() -> void:
	var given := _name.text.strip_edges()
	if given == "" or given == _bare(UI.campaign.view().boat.name):
		return
	UI.campaign.order("name_boat", {"name": given})


# --- Refits -------------------------------------------------------------------------------------

func _fill_refits(seen: Dictionary) -> void:
	_page.add_child(Kit.label("Refits", "PaperHeading"))
	if seen.boat == null:
		_page.add_child(Kit.label("There is no boat to work on.", "Typed", true))
		return
	_page.add_child(Kit.label("Dockyard work on %s. She cannot sail while it is being done." % CampaignKeeper.boat_name(seen.boat.name), "PaperNote", true))
	for refit: Dictionary in seen.refits:
		var words := Kit.column(3)
		words.size_flags_horizontal = SIZE_EXPAND_FILL
		words.add_child(Kit.label(refit.name + (", fitted" if refit.fitted else ""), "PaperSubheading", true))
		words.add_child(_fact("Gain", _lines(refit.gains)))
		words.add_child(_fact("Cost", _lines(refit.costs)))
		words.add_child(_fact("In dock", CampaignKeeper.days(int(refit.days))))
		var line := Kit.row(16, [words])
		if refit.fitted:
			if not refit.removable:
				words.add_child(Kit.label("It cannot be taken out again.", "PaperNote", true))
			elif UI.crew.is_host():
				line.add_child(_refit_button(refit, "unfit", "Take it out", seen))
		elif not refit.available:
			words.add_child(Kit.label(refit.reason, "PaperNote", true))
		elif UI.crew.is_host():
			line.add_child(_refit_button(refit, "refit", "Fit it", seen))
		_page.add_child(_ruled(line))


func _refit_button(refit: Dictionary, command: String, text: String, seen: Dictionary) -> Button:
	var b := _action(text, func() -> void: UI.campaign.order(command, {"refit": refit.id}), "Refit_" + refit.id)
	b.custom_minimum_size.x = 170
	b.disabled = seen.boat.ready_on != null
	return b


# --- The flotilla -------------------------------------------------------------------------------

func _fill_boats(seen: Dictionary) -> void:
	_page.add_child(Kit.label("Boats of the flotilla", "PaperHeading"))
	_page.add_child(standing_line(seen.standing))
	if seen.has("volunteered"):
		_add_wish(seen)
	for boat: Dictionary in seen.boats:
		var words := Kit.column(3)
		words.size_flags_horizontal = SIZE_EXPAND_FILL
		var name := CampaignKeeper.boat_name(boat.name)
		words.add_child(Kit.label(name, "PaperSubheading", true))
		words.add_child(Kit.label(Library.boat(boat.class_id).get("class_name", ""), "PaperNote", true))
		words.add_child(Kit.label(boat.summary, "PaperBody", true))
		var state: String = {"ours": "We have her now.", "ready": "She is free for another crew.", "lost": "Lost."}.get(boat.state, "")
		if boat.state == "not_yet": state = boat.reason
		words.add_child(Kit.label(state, "Typed", true))
		var line := Kit.row(16, [words])
		if boat.state == "ready" and UI.crew.is_host():
			var take := _action("Take her over", func() -> void:
				UI.confirm("Take over %s?" % name, "%s goes back to the flotilla." % UI.campaign.her_name() if seen.boat != null else "The crew moves aboard.", "Take her over", "Not yet", func() -> void:
					UI.campaign.order("take_boat", {"boat": boat.id})), "Take_" + boat.id)
			line.add_child(take)
		_page.add_child(_ruled(line))


## What work the crew has told the staff it would like. One line, and a plain list only when somebody wants to change it.
func _add_wish(seen: Dictionary) -> void:
	var now: String = str(seen.volunteered) if seen.volunteered != null else ""
	var line := _fact("Work we have asked for", Requests.TITLES.get(now, now.capitalize()) if now != "" else "Nothing in particular") as HBoxContainer
	if UI.crew.is_host():
		line.add_child(_action("Put the list away" if _wishing else "Change", func() -> void:
			_wishing = not _wishing
			_fill(), "Wish"))
	_page.add_child(line)
	if not _wishing or not UI.crew.is_host():
		return
	var list := Kit.column(0, [Kit.label("The staff notes it, and it may be days before anything comes of it.", "PaperNote", true)])
	var kinds: Array = seen.get("work", []).filter(func(w: Dictionary) -> bool: return w.open and w.here).map(func(w: Dictionary) -> String: return w.id)
	for kind: String in [""] + kinds:
		var one := Kit.button(Requests.TITLES.get(kind, kind.capitalize()) if kind != "" else "Nothing in particular", "PaperItem", _wish_for.bind(kind))
		one.name = "Wish_" + kind
		one.toggle_mode = true
		one.set_pressed_no_signal(kind == now)
		one.size_flags_horizontal = SIZE_SHRINK_BEGIN
		list.add_child(one)
	_page.add_child(Kit.margin(list, 268, 0, 0, 0))


func _wish_for(kind: String) -> void:
	_wishing = false
	if not UI.campaign.order("volunteer", {"kind": kind}):
		_fill()
	UI.quiet_focus(_page.find_child("Wish", true, false) as Control)


# --- The crew and the log -----------------------------------------------------------------------

func _fill_log(seen: Dictionary) -> void:
	_page.add_child(Kit.label("The boat’s own sailors", "PaperHeading"))
	var crew: Dictionary = seen.crew
	for skill: Array in [["listening", "Listening"], ["lookout", "Lookout"], ["torpedoes", "Torpedoes"], ["engines", "Engines and repairs"], ["handling", "Handling the boat"]]:
		_page.add_child(_fact(skill[1], CampaignKeeper.skill_words(crew.get(skill[0], 0.0))))
	var tired: float = crew.get("tired", 0.0)
	_page.add_child(_fact("Rest", "Rested" if tired < 0.15 else "A little tired" if tired < 0.4 else "Tired" if tired < 0.7 else "Worn out"))
	if seen.get("debugged", false):
		_page.add_child(Kit.label("The debug menu has been used on this campaign.", "PaperNote", true))
	_page.add_child(_heading("Patrols"))
	var log: Array = seen.log.duplicate()
	log.reverse()
	if log.is_empty():
		_page.add_child(Kit.label("The first page is still blank.", "Typed", true))
	for entry: Dictionary in log:
		_page.add_child(_ruled(entry_page(entry)))


## One patrol as it stands in the log.
static func entry_page(entry: Dictionary) -> Control:
	var col := Kit.column(3)
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	col.add_child(Kit.label("%d. %s" % [int(entry.number), entry.area_name], "PaperSubheading", true))
	col.add_child(Kit.label("%s, %s to %s" % [CampaignKeeper.boat_name(entry.boat), Units.date(entry.sailed), Units.date(entry.home)], "PaperNote", true))
	col.add_child(Kit.label(entry.text, "Typed", true))
	var sunk: Array = entry.sunk
	col.add_child(_fact("Sunk", "%s, %s tons" % [", ".join(PackedStringArray(sunk)), Units.thousands(int(entry.tonnage))] if not sunk.is_empty() else "None"))
	if not entry.damaged.is_empty():
		col.add_child(_fact("Damaged", ", ".join(PackedStringArray(entry.damaged))))
	col.add_child(_fact("Torpedoes fired", str(int(entry.torpedoes_fired))))
	col.add_child(_fact("The boat", "Lost" if entry.lost else "Hull %s" % CampaignKeeper.condition_words(entry.hull).to_lower()))
	return col


# --- Pieces -------------------------------------------------------------------------------------

## What the flotilla thinks of the crew, and how far up that is.
static func standing_line(standing: Dictionary) -> Control:
	var text: String = standing.text
	if standing.has("level"): text += ", level %d of %d" % [int(standing.level), int(standing.levels)]
	return _fact("What they think of us", text)


static func _heading(text: String) -> Control:
	return Kit.margin(Kit.label(text, "PaperSubheading"), 0, 14, 0, 0)


static func _fact(name: String, value: String) -> Control:
	var left := Kit.label(name, "PaperNote")
	left.custom_minimum_size.x = 260
	return Kit.row(8, [left, Kit.label(value, "PaperBody", true)])


static func _ruled(content: Control) -> Control:
	var rule := HSeparator.new()
	rule.theme_type_variation = "PaperLine"
	return Kit.column(8, [rule, Kit.margin(content, 0, 4, 0, 8)])


static func _action(text: String, action: Callable, node_name: String) -> Button:
	var b := Kit.button(text, "PaperButton", action)
	b.name = node_name
	b.size_flags_vertical = SIZE_SHRINK_CENTER
	return b


static func _sentence(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1)


## Gains and costs come as a list of short sentences without their stops.
static func _lines(text: Variant) -> String:
	return ". ".join(PackedStringArray(text)) + "." if text is Array else str(text)
