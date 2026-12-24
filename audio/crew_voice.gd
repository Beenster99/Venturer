class_name CrewVoice
extends Node3D
## The sailors' spoken reports. Each event's own line is said by the man whose job it is: in his place when he can be
## heard from here, and otherwise over the telephone. One man speaks at a time, the most pressing first, and news that
## has waited too long is dropped. A line the bank has no words for is left to the subtitles.

const DIRECT := &"CrewVoices"
const PHONE := &"Telephone"
const URGENCY := {"alarm": 3, "warning": 2, "notice": 1, "info": 0}
const STALE_S: Array[float] = [3.5, 6.0, 8.0, 10.0]  ## By urgency.
const WAITING := 4
const REPEAT_S := 12.0       ## The same words are not said again within this time.
const GAP_S := 0.35
const DIRECT_LOSS_DB := 9.0  ## Quieter than this through the doors, he uses the telephone.
const LEVEL_DB := -1.0
const PHONE_DB := 0.0
const AFTER := {"torpedo_fired": 0.8, "torpedo_hit": 1.8, "gun_hit": 0.7, "charge_explosion": 1.0, "leak": 0.6, "fire_started": 0.5, "contact_sunk": 1.0, "wireless_sent": 9.5}
## Who reports what. Where it depends on more than the type, see who_says.
const REPORTS := {
	"contact_new": "hydrophone", "contact_lost": "hydrophone", "contact_regained": "hydrophone", "torpedo_hit": "hydrophone", "torpedo_missed": "hydrophone",
	"torpedo_incoming": "hydrophone", "aircraft_echo": "hydrophone", "wire_scrape": "hydrophone", "propeller_change": "hydrophone",
	"depth_reached": "helm", "heading_reached": "helm", "surfaced": "helm", "dived": "helm",
	"torpedo_fired": "torpedo", "tube_ready": "torpedo", "tube_loaded": "torpedo",
	"leak": "engines", "leak_stopped": "engines", "equipment_damaged": "engines", "equipment_repaired": "engines", "fire_started": "engines", "fire_out": "engines",
	"power_lost": "engines", "power_restored": "engines", "engine_started": "engines", "engine_stopped": "engines", "engine_stifled": "engines",
	"battery_grouped": "engines", "battery_explosion": "engines", "valve_flooding": "engines", "hatch_flooding": "engines",
	"aircraft_sighted": "lookout", "aircraft_driven_off": "lookout", "sighting": "lookout", "picked_up": "lookout", "weather": "lookout", "shore_light": "lookout", "shore_explosion": "lookout", "wireless_sent": "hydrophone", "wireless": "hydrophone", "request_received": "hydrophone", "folboat": "lookout",
}
const STATIONS := {"lieutenant": "periscope", "hydrophone": "hydrophone", "helm": "helm"}
const PLACES := {"torpedo": "tube_space", "engines": "engine_room", "lookout": "bridge"}

const WORDINGS := "res://audio/crew_wordings.json"
const GAPS := {"{b}": "(\\d{3})", "{n}": "(\\d+)", "{c}": "([A-Z]\\d*)", "{x}": "(.+?)"}

## True once the subtitles take their text from wording(), so that what is read is what is said.
static var subtitles_follow := false
static var _wordings := {}   ## who: [[RegEx, gaps in order, forms], ...]

var hushed := false          ## They are hunting us, or the boat is keeping silent.
var acoustics: BoatAcoustics
var station: Callable        ## station(id, otherwise) -> Vector3
var speaking := ""           ## Who, or "".
var said: Array[String] = [] ## For tests and tools: the lines spoken so far.
var _bank: VoiceBank
var _mouth: AudioStreamPlayer3D
var _queue: Array[Dictionary] = []
var _urgency := -1
var _rest := 0.0
var _clock := 0.0
var _last := {}              ## text: when it was last said


func _ready() -> void:
	_bank = VoiceBank.shared()
	_mouth = AudioStreamPlayer3D.new()
	_mouth.attenuation_filter_db = 0.0
	_mouth.panning_strength = 0.7
	add_child(_mouth)


static func who_says(event: Dictionary, surfaced: bool) -> String:
	var text: String = event.get("text", "")
	match event.get("type", ""):
		"contact_new" when text.begins_with("Ship in sight"):
			return "lookout" if surfaced else "lieutenant"
		"torpedo_incoming" when text.begins_with("Torpedo track"):
			return "lookout"
		"contact_sunk", "torpedo_hit":
			return "lieutenant" if surfaced else "hydrophone"
		"gun_hit":
			return "lookout" if event.get("by", "us") == "us" else "lieutenant"
		"spotted":
			return "hydrophone" if text.begins_with("Asdic") else "lieutenant"
		"request_news" when text.begins_with("Smoke"):
			return "lookout"
		"order_ack":
			return "engines" if event.get("command", "") == "propulsion" else "lieutenant"
	return REPORTS.get(event.get("type", ""), "lieutenant")


## What he says for this event: the sim's own words, or another way of saying the same. The same event is worded the same
## for everybody.
static func wording(event: Dictionary, surfaced: bool) -> String:
	var text: String = event.get("text", "")
	var bank := VoiceBank.shared()
	if bank == null or text == "":
		return text
	if _wordings.is_empty():
		_read_wordings()
	var who := who_says(event, surfaced)
	for entry: Array in _wordings.get(who, []):
		var found: RegExMatch = entry[0].search(text)
		if found == null:
			continue
		var choice: int = absi(hash("%s %s" % [event.get("id", 0), text])) % (entry[2].size() + 1)
		if choice == 0:
			return text
		var form: String = entry[2][choice - 1]
		for i in entry[1].size():
			var gap: String = entry[1][i]
			var at := form.find(gap)
			var word: String = found.strings[i + 1]
			if at >= 7 and form.substr(at - 7, 7) == "in the ":
				word = word.left(1).to_lower() + word.substr(1)
			form = form.left(at) + word + form.substr(at + gap.length())
		return form if not bank.compose(who, form).is_empty() else text
	return text


static func _read_wordings() -> void:
	var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(WORDINGS))
	for who: String in all:
		if all[who] is not Dictionary:
			continue
		_wordings[who] = []
		for template: String in all[who]:
			var pattern := template
			for mark in ".?()":
				pattern = pattern.replace(mark, "\\" + mark)
			var gaps: Array[String] = []
			for found in RegEx.create_from_string("\\{\\w\\}").search_all(template):
				gaps.append(found.get_string())
			for gap: String in GAPS:
				pattern = pattern.replace(gap, GAPS[gap])
			_wordings[who].append([RegEx.create_from_string("^" + pattern + "$"), gaps, all[who][template]])


## "Signal from Umber." out of a whole signal, or nothing when the text is not one.
static func opening(text: String) -> String:
	return text.get_slice(". ", 0) + "." if text.begins_with("Signal from ") else ""


func report(event: Dictionary, surfaced: bool) -> void:
	var text: String = event.get("text", "")
	if _bank == null or text == "" or _clock - _last.get(text, -INF) < REPEAT_S:
		return
	var who := who_says(event, surfaced)
	var line := wording(event, surfaced) if subtitles_follow else text
	if _bank.compose(who, line).is_empty():
		line = opening(line)  # A long signal is for reading. He only says whom it is from.
		if line == "" or _bank.compose(who, line).is_empty():
			return
	_last[text] = _clock
	var urgency: int = URGENCY.get(event.get("severity", "info"), 0)
	var from: float = _clock + AFTER.get(event.type, 0.0)
	_queue.append({"who": who, "text": line, "urgency": urgency, "from": from, "until": from + STALE_S[urgency]})
	_queue.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.urgency > b.urgency if a.urgency != b.urgency else a.from < b.from)
	if _queue.size() > WAITING:
		_queue.pop_back()


func busy() -> bool:
	return speaking != "" or not _queue.is_empty()


func hush() -> void:
	_queue.clear()
	_mouth.stop()


func _process(delta: float) -> void:
	_clock += delta
	_queue = _queue.filter(func(l: Dictionary) -> bool: return _clock <= l.until)
	if _mouth.playing:
		# An alarm does not wait for a man reading out a depth.
		if not (_urgency < 2 and _queue.any(func(l: Dictionary) -> bool: return l.urgency == 3 and l.from <= _clock)):
			return
		_mouth.stop()
		_rest = 0.0
	elif speaking != "":
		speaking = ""
		_rest = GAP_S
	_rest -= delta
	if _rest > 0.0:
		return
	for l in _queue:
		if l.from <= _clock:
			_queue.erase(l)
			_say(l)
			return


func _say(l: Dictionary) -> void:
	var at := place(l.who)
	var heard := acoustics.hear(at) if acoustics else {"db": 0.0, "muffled": false, "position": at}
	var direct: bool = not heard.muffled and heard.db > -DIRECT_LOSS_DB
	_mouth.stream = _bank.speak(l.who, l.text, hushed)
	_mouth.bus = DIRECT if direct else PHONE
	_mouth.unit_size = 5.0 if direct else 3.0
	_mouth.volume_db = LEVEL_DB + heard.db if direct else LEVEL_DB + PHONE_DB
	if direct:
		_mouth.position = heard.position
	else:
		# In the control room it comes from the telephone on the bulkhead. Elsewhere there is one within arm's reach.
		var ear: Vector3 = acoustics.ear if acoustics else Vector3(0, 1.6, 0)
		_mouth.position = ear + Vector3(-0.7, 0.0, 0.7)
	_mouth.play()
	speaking = l.who
	_urgency = l.urgency
	said.append(l.text)


func place(who: String) -> Vector3:
	if PLACES.has(who):
		return acoustics.middle(PLACES[who]) + Vector3(0.0, 0.7, 0.0) if acoustics else Vector3(0, 1.5, 3.0)
	var at: Vector3 = station.call(STATIONS[who], Vector3(0.6, 1.5, 0.4)) if station.is_valid() else Vector3(0.6, 1.5, 0.4)
	return Vector3(at.x, 1.55, at.z)
