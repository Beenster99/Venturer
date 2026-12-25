class_name InputCatalogue
extends RefCounted
## Every input action in the game with its default keys and buttons. Settings registers them, so the
## input map in project.godot stays empty. Defaults are [keyboard or mouse, keyboard or mouse, controller].
##
## Text form of an event: "key:W", "mouse:1", "pad:0", "axis:1-" (axis index and direction).

const GROUPS := [
	{"title": "Moving about", "actions": [
		["move_forward", "Forward", ["key:W", "", "axis:1-"]],
		["move_back", "Back", ["key:S", "", "axis:1+"]],
		["move_left", "Left", ["key:A", "", "axis:0-"]],
		["move_right", "Right", ["key:D", "", "axis:0+"]],
		["crouch", "Crouch", ["key:Ctrl", "key:C", "pad:8"]],
		["hand_lamp", "Hand lamp", ["key:L", "", ""]],
		["lean_left", "Lean left", ["key:Q", "", ""]],
		["lean_right", "Lean right", ["key:R", "", ""]],
	]},
	{"title": "Looking", "actions": [
		["look_up", "Look up", ["", "", "axis:3-"]],
		["look_down", "Look down", ["", "", "axis:3+"]],
		["look_left", "Look left", ["", "", "axis:2-"]],
		["look_right", "Look right", ["", "", "axis:2+"]],
		["zoom", "Zoom, or periscope power", ["key:Z", "mouse:3", "pad:7"]],
		["binoculars", "Raise or lower your binoculars", ["key:B", "", "pad:2"]],
		["outside_view", "Look at the boat from outside", ["key:O", "", "pad:10"]],
	]},
	{"title": "Working the boat", "actions": [
		["interact", "Use a control or station", ["key:E", "mouse:1", "pad:0"]],
		["control_increase", "Turn up or clockwise", ["mouse:4", "key:Up", "pad:11"]],
		["control_decrease", "Turn down or back", ["mouse:5", "key:Down", "pad:12"]],
		["station_exit", "Leave the station", ["key:X", "", "pad:1"]],
	]},
	{"title": "Crew and time", "actions": [
		["push_to_talk", "Push to talk", ["key:V", "", "pad:9"]],
		["mute_voice", "Mute my microphone", ["key:N", "", ""]],
		["crew_list", "Crew list", ["key:P", "", "pad:13"]],
		["time_faster", "Ask for faster time", ["key:Period", "", "axis:5+"]],
		["time_slower", "Slow time down", ["key:Comma", "", "axis:4+"]],
		["accept", "Agree to a request", ["key:Y", "", "pad:14"]],
		["decline", "Refuse a request to join", ["key:F", "", "pad:2"]],
	]},
	{"title": "Help and menus", "actions": [
		["handbook", "Open the handbook", ["key:H", "key:F1", "pad:4"]],
		["station_names", "Show the names of the stations", ["key:T", "", ""]],
		["contact_log", "Situation and chart", ["key:Tab", "", "pad:3"]],
		["menu", "Menu", ["key:Escape", "", "pad:6"]],
	]},
]

## Buttons that two actions may share, because one of them counts only while its own card is on the screen.
const SHARED := {"pad:2": ["binoculars", "decline"]}

const MOUSE_NAMES := {1: "Left mouse", 2: "Right mouse", 3: "Middle mouse", 4: "Wheel up", 5: "Wheel down", 8: "Mouse 4", 9: "Mouse 5"}
const XBOX_NAMES := {0: "A", 1: "B", 2: "X", 3: "Y", 4: "View", 5: "Guide", 6: "Menu", 7: "L3", 8: "R3", 9: "LB", 10: "RB", 11: "D-pad up", 12: "D-pad down", 13: "D-pad left", 14: "D-pad right"}
const PS_NAMES := {0: "Cross", 1: "Circle", 2: "Square", 3: "Triangle", 4: "Create", 5: "PS", 6: "Options", 7: "L3", 8: "R3", 9: "L1", 10: "R1", 11: "D-pad up", 12: "D-pad down", 13: "D-pad left", 14: "D-pad right"}
const AXIS_NAMES := {"0-": "Left stick left", "0+": "Left stick right", "1-": "Left stick up", "1+": "Left stick down",
	"2-": "Right stick left", "2+": "Right stick right", "3-": "Right stick up", "3+": "Right stick down"}


static func action_ids() -> PackedStringArray:
	var out := PackedStringArray()
	for group: Dictionary in GROUPS:
		for action: Array in group.actions:
			out.append(action[0])
	return out


static func title(id: String) -> String:
	for group: Dictionary in GROUPS:
		for action: Array in group.actions:
			if action[0] == id:
				return action[1]
	return id.capitalize()


static func defaults() -> Dictionary:
	var out := {}
	for group: Dictionary in GROUPS:
		for action: Array in group.actions:
			out[action[0]] = (action[2] as Array).duplicate()
	return out


static func to_event(text: String) -> InputEvent:
	var parts := text.split(":", true, 1)
	if parts.size() < 2 or parts[1] == "":
		return null
	match parts[0]:
		"key":
			var key := InputEventKey.new()
			key.physical_keycode = OS.find_keycode_from_string(parts[1])
			return key if key.physical_keycode != KEY_NONE else null
		"mouse":
			var mouse := InputEventMouseButton.new()
			mouse.button_index = int(parts[1]) as MouseButton
			return mouse
		"pad":
			var pad := InputEventJoypadButton.new()
			pad.button_index = int(parts[1]) as JoyButton
			pad.device = -1
			return pad
		"axis":
			var axis := InputEventJoypadMotion.new()
			axis.axis = int(parts[1].left(-1)) as JoyAxis
			axis.axis_value = -1.0 if parts[1].ends_with("-") else 1.0
			axis.device = -1
			return axis
	return null


static func from_event(event: InputEvent) -> String:
	if event is InputEventKey:
		var code: int = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		return "key:" + OS.get_keycode_string(code)
	if event is InputEventMouseButton:
		return "mouse:%d" % event.button_index
	if event is InputEventJoypadButton:
		return "pad:%d" % event.button_index
	if event is InputEventJoypadMotion and absf(event.axis_value) > 0.6:
		return "axis:%d%s" % [event.axis, "-" if event.axis_value < 0.0 else "+"]
	return ""


## What to print on a key cap for this event.
static func label(text: String, playstation := false) -> String:
	var parts := text.split(":", true, 1)
	if parts.size() < 2:
		return ""
	match parts[0]:
		"key":
			var code := OS.find_keycode_from_string(parts[1])
			# Show the letter printed on the player's own keyboard, not the US position.
			if DisplayServer.get_name() != "headless":
				var local := DisplayServer.keyboard_get_label_from_physical(code)
				# Some systems answer the same for both of these, and one of the two must then be wrong
				var unsure := code in [KEY_COMMA, KEY_PERIOD] and DisplayServer.keyboard_get_label_from_physical(KEY_COMMA) == DisplayServer.keyboard_get_label_from_physical(KEY_PERIOD)
				if local != KEY_NONE and not unsure:
					code = local
			return {"Period": "Full stop", "Comma": "Comma", "Escape": "Esc", "Slash": "/", "Semicolon": ";"}.get(OS.get_keycode_string(code), OS.get_keycode_string(code))
		"mouse":
			return MOUSE_NAMES.get(int(parts[1]), "Mouse " + parts[1])
		"pad":
			return (PS_NAMES if playstation else XBOX_NAMES).get(int(parts[1]), "Button " + parts[1])
		"axis":
			if parts[1] == "4+": return "L2" if playstation else "LT"
			if parts[1] == "5+": return "R2" if playstation else "RT"
			return AXIS_NAMES.get(parts[1], "Axis " + parts[1])
	return ""
