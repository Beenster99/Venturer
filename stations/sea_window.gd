class_name SeaWindow
extends CanvasLayer
## Shared by the periscope and the outside view: borrows the patrol's sea picture and hands it back switched off.

var sea_view: SubViewport
var showing := false


func _ready() -> void:
	layer = 3  # above the room, below everything the ui area draws
	visible = false
	set_process(false)
	sea_view = get_tree().get_first_node_in_group("sea_view") as SubViewport
	if sea_view == null and get_parent().get_parent() != null:
		sea_view = get_parent().get_parent().get_node_or_null("SeaView") as SubViewport
	if sea_view != null:
		sea_view.render_target_update_mode = SubViewport.UPDATE_DISABLED


func sea() -> Node:
	return sea_view.get_node_or_null("Sea") if sea_view != null else null


func open(view: String) -> void:
	showing = true
	visible = true
	set_process(true)
	_fit()
	if sea_view != null:
		var settings := get_node_or_null("/root/Settings")
		if settings != null:
			settings.call("apply_viewport", sea_view)
		sea_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if sea() != null and sea().has_method("set_view"):
		sea().call("set_view", view if view in ["outside", "bridge"] else "eye")
	get_tree().root.disable_3d = true  # the room can't be seen, so don't spend time on it
	if UI.has_method("set_station_view"):
		UI.call("set_station_view", "" if view == "bridge" else view, {})
	_tell_sound(view == "outside")


func close() -> void:
	if not showing:
		return
	showing = false
	visible = false
	set_process(false)
	if sea_view != null:
		sea_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	get_tree().root.disable_3d = false
	if UI.has_method("set_station_view"):
		UI.call("set_station_view", "", {})
	_tell_sound(false)


func _tell_sound(is_outside: bool) -> void:
	var sound := get_parent().get_parent().get_node_or_null("BoatSound")
	if sound != null and sound.has_method("set_outside"):
		sound.call("set_outside", is_outside, float(Net.snapshot.get("boat", {}).get("depth_m", 0.0)) > 8.0)


func _fit() -> void:
	pass


func _exit_tree() -> void:
	close()
