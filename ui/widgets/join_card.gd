class_name JoinCard
extends PanelContainer
## Asks the host whether to let a newcomer in. It never takes the mouse or stops play:
## hold a key to answer, or click when a menu is open. Net takes it down after a minute.

const HOLD_S := 0.6

var id := 0
var _held := {"accept": 0.0, "decline": 0.0}


func _init(request_id := 0, player_name := "") -> void:
	id = request_id
	add_to_group("join_cards")
	set_anchors_preset(PRESET_TOP_RIGHT)
	grow_horizontal = GROW_DIRECTION_BEGIN
	offset_right = -40
	offset_top = 150
	custom_minimum_size.x = 440
	var col := Kit.column(12)
	add_child(col)
	col.add_child(Kit.label("%s wants to join" % player_name, "Subheading", true))
	var buttons := Kit.row(12)
	for part: Array in [["accept", "Let in", true], ["decline", "Turn away", false]]:
		var action: String = part[0]
		var yes: bool = part[2]
		var button := Kit.button(part[1], "Primary" if yes else "", func() -> void: _answer(yes))
		button.focus_mode = FOCUS_NONE
		buttons.add_child(Kit.key_cap(Settings.key_name(action)))
		buttons.add_child(button)
	col.add_child(buttons)
	col.add_child(Kit.label("Hold the key to answer.", "Quiet"))


func _ready() -> void:
	Kit.appear(self)
	UI.sound("hint")


func _process(delta: float) -> void:
	# The oldest request is answered first, and typing a name never answers one
	var first := get_tree().get_first_node_in_group("join_cards") == self
	visible = first
	var typing := get_viewport().gui_get_focus_owner() is LineEdit
	for action: String in _held:
		_held[action] = _held[action] + delta if first and not typing and Input.is_action_pressed(action) else 0.0
		if _held[action] >= HOLD_S:
			_answer(action == "accept")
			return


## On a controller the button that turns somebody away also raises the binoculars. While the card asks, it only answers the card.
func _input(event: InputEvent) -> void:
	if visible and event is InputEventJoypadButton and event.is_action_pressed("decline"):
		get_viewport().set_input_as_handled()


func _answer(yes: bool) -> void:
	set_process(false)
	Net.answer_join(id, yes)
	close()


func close() -> void:
	remove_from_group("join_cards")
	queue_free()
