class_name Requests
extends RefCounted
## What others have asked of the boat, as it reached her: the signal, the place, and what is known since.
## A request is shown like any other signal. Nothing here says whether to act on it, and none is ever marked as failed.

const TITLES := {"landing": "People to put ashore", "fetch": "People to bring off", "look": "A place to look at", "uboat": "A U-boat expected",
	"rescue": "Men adrift", "ship": "A certain ship", "shell": "Something ashore for the gun", "beacon": "A light for others", "survey": "A beach to survey",
	"raid": "Men to blow something up", "report": "News of a great ship", "harbour": "A great ship at anchor",
	"line": "Lie in wait with other boats"}
const PLACES := {"landing": "Beach", "fetch": "Beach", "look": "To look at", "uboat": "U-boat expected",
	"rescue": "Men adrift", "ship": "Expected", "shell": "Target ashore", "beacon": "Show a light", "survey": "Beach to survey", "raid": "Landing place", "report": "Great ship", "harbour": "Anchorage", "line": "Her way past"}
const PAGES := {"landing": "landings", "fetch": "landings", "look": "reconnaissance", "uboat": "uboat-hunt",
	"rescue": "rafts", "ship": "judging", "shell": "shore-targets", "beacon": "marker-light", "survey": "reconnaissance", "raid": "landings", "report": "great-ships", "harbour": "great-ships", "line": "patrol-line"}
const BY_CANOE := ["landing", "fetch", "survey", "raid"]


## Every kind the rules know, so that a new one turns up by itself.
static func kinds() -> Array:
	return SimRequests.KINDS


static func at_sea(s: Dictionary) -> Array:
	return s.get("requests", {}).get("list", [])


## Nothing is left to do about it. A beach is both photographed and sounded, and the first of these leaves the other to do.
static func is_over(request: Dictionary) -> bool:
	var result: String = str(request.result) if request.get("result") != null else ""
	return result != "" and not (request.kind == "survey" and result.contains("photographed") != result.contains("sounded"))


const FOLBOAT := {"aboard": "The folboat is stowed below.", "getting ready": "The folboat is being put together on the casing.", "away": "The folboat is away."}


## Where the canoe is, when there is anything on hand that needs one.
static func folboat(s: Dictionary) -> String:
	if not at_sea(s).any(func(r: Dictionary) -> bool: return r.kind in BY_CANOE and not is_over(r)):
		return ""
	return FOLBOAT.get(s.requests.get("folboat", ""), "")


## The words for the side of the chart: [title, when, text, facts, result] for each, newest first.
static func page(s: Dictionary) -> Array:
	var clock: Dictionary = s.get("clock", {})
	var out: Array = []
	for request: Dictionary in at_sea(s):
		var came := "Received %s" % Units.clock(clock.get("time_of_day_h", 0.0) - (clock.get("time_s", 0.0) - float(request.get("received_s", 0.0))) / 3600.0) if float(request.get("received_s", 0.0)) > 0.0 else "Received before sailing"
		var facts: Array = Array(request.get("facts", [])).duplicate()
		if s.requests.get("party") != null and s.requests.party.get("request", "") == request.id:
			var people := int(s.requests.party.get("people", 0))
			facts.push_front("They are aboard: %s." % ("1 person" if people == 1 else "%d people" % people))
		var target: Variant = request.get("target")
		if target is Dictionary:
			facts.append(target_words(target))
		out.append([TITLES.get(request.kind, "Request"), came, request.text, facts, request.get("result"), PAGES.get(request.kind, "requests")])
	out.reverse()
	return out


static func write(body: VBoxContainer, seen: Array) -> void:
	for one: Array in seen:
		var lines := Kit.column(4, [Kit.label(one[0], "PaperSubheading", true), Kit.label(one[1], "PaperNote", true), Kit.label(one[2], "Typed", true)])
		for fact: String in one[3]:
			lines.add_child(Kit.label(fact, "PaperBody", true))
		if one[4] != null and str(one[4]) != "":
			lines.add_child(Kit.label(str(one[4]), "TypedStrong", true))
		var more := Kit.button("In the handbook", "PaperItem", func() -> void: UI.open_handbook(one[5]))
		more.name = "Read_%d" % body.get_child_count()
		more.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		lines.add_child(more)
		body.add_child(Kit.margin(lines, 0, 0, 0, 12))


## What the chart writes beside the place.
static func name_on_chart(request: Dictionary) -> String:
	var name: String = PLACES.get(request.kind, "Request")
	return name if request.get("letter") == null else "%s, letter %s" % [name, request.letter]


## A building or a ship that a request names, as far as the crew has seen it.
static func target_words(target: Dictionary) -> String:
	if target.get("state") == null:
		return "Nobody aboard has seen the %s yet." % target.name
	return "The %s is %s." % [target.name, {"hit": "damaged"}.get(target.state, target.state)]


## Our other boats that a request speaks of: [{name, x_m, y_m}]. These are the places they were told to keep, not where they are.
static func friends(s: Dictionary) -> Array:
	var out: Array = []
	for request: Dictionary in at_sea(s):
		out.append_array(request.get("friends", []))
	return out


# --- In port ------------------------------------------------------------------------------------

## The requests about one area, or about all of them, for the chart room. Only landings have anybody to take aboard.
static func in_port(seen: Dictionary, area := "") -> Array:
	return seen.get("requests", []).filter(func(r: Dictionary) -> bool: return area == "" or r.area == area)


static func follows_words(earlier: Dictionary) -> String:
	if earlier.is_empty(): return "Follows from an earlier request."      # It has gone from the list since
	return "Follows from “%s”, %s." % [TITLES.get(earlier.kind, "an earlier request"), Units.date(earlier.dated)]


static func port_entry(request: Dictionary, with_area: bool, host: bool) -> Control:
	var head := "%s, %s" % [request.source, Units.date(request.dated)]
	if with_area:
		head = "%s. %s" % [CampaignKeeper.area_name(UI.campaign.view(), request.area), head]
	var lines := Kit.column(2, [Kit.label(TITLES.get(request.kind, "Request"), "PaperBody", true), Kit.label(head, "PaperNote", true), Kit.label(request.text, "Typed", true)])
	if request.get("after") != null:
		var earlier: Array = UI.campaign.view().get("requests", []).filter(func(r: Dictionary) -> bool: return r.id == request.after)
		lines.add_child(Kit.label(follows_words({} if earlier.is_empty() else earlier[0]), "PaperNote", true))
	if request.get("passed", false):
		lines.add_child(Kit.label("Those dates have passed.", "PaperNote", true))
	if request.get("result") != null and str(request.result) != "":
		lines.add_child(Kit.label(str(request.result), "TypedStrong", true))
	elif request.get("aboard", false):
		lines.add_child(Kit.label("They are aboard.", "TypedStrong", true))
	var near: bool = UI.campaign.view().get("areas", []).any(func(a: Dictionary) -> bool: return a.id == request.area and a.theatre == UI.campaign.view().theatre)
	if host and near and request.get("passengers", request.kind == "landing") and not request.get("passed", false) and request.get("result") == null:
		var aboard: bool = request.get("aboard", false)
		var move := Kit.button("Send them back ashore" if aboard else "Take them aboard", "PaperButton", func() -> void:
			UI.campaign.order("disembark" if aboard else "embark", {} if aboard else {"request": request.id}))
		move.name = "Board_" + str(request.id).validate_node_name()
		move.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		lines.add_child(Kit.margin(move, 0, 6, 0, 0))
	return Kit.margin(lines, 0, 0, 0, 10)
