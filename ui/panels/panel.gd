class_name BoardPanel
extends Control
## A table or board a player leans over: the chart, the damage board, the torpedo board. The boat
## stays visible round the edges, and the patrol display stays on top.

var id := ""
var home: Control            ## Where a controller goes when its button has gone
var _signature := ""


func _init() -> void:
	Kit.full_rect(self)
	mouse_filter = MOUSE_FILTER_STOP


func update(_snapshot: Dictionary) -> void:
	pass


func help_page() -> String:
	return "contents"


func order(command: String, args: Dictionary) -> void:
	Net.send_command(command, args)


## Put focus back on the same control after the panel redraws itself.
func keep_focus(refill: Callable) -> void:
	var owner_now := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	var had := owner_now.name if owner_now and is_ancestor_of(owner_now) else &""
	refill.call()
	if had != &"":
		var again := find_child(had, true, false)
		if again == null:     # The button did away with itself, and a controller needs somewhere to go on from
			again = home if home else find_next_valid_focus()
		if again:
			UI.quiet_focus(again as Control)
