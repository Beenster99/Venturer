extends Node
## Developer check: on each screen, can the arrow keys or a controller reach every control?
##   godot --headless --path . res://ui/dev/reach.tscn

func _ready() -> void:
	await get_tree().process_frame
	Settings._values["multiplayer/player_name"] = "Harper"
	UI.show_main_menu()
	await _check("main menu", UI._root)
	for page: Dictionary in SettingsSchema.PAGES:
		UI.push(SettingsScreen.new(page.id))
		await _check("settings " + page.id, UI.top())
		UI.pop()
	for make: Callable in [SubmarinesScreen.new, JoinScreen.new]:
		UI.push(make.call())
		await _check(UI.top().get_script().get_global_name(), UI.top())
		UI.pop()
	UI.crew.host({"solo": true})
	UI.push(LobbyScreen.new())
	await _check("lobby", UI.top())
	UI.crew.leave()
	UI.pop()
	UI.open_handbook("judging")
	await _check("handbook", UI.handbook)
	UI.handbook.close()
	get_tree().quit()


func _check(title: String, root: Control) -> void:
	for i in 12: await get_tree().process_frame
	var all: Array[Control] = []
	_collect(root, all)
	var start := get_viewport().gui_get_focus_owner()
	if start == null:
		print("%s: NOTHING HAS FOCUS (%d controls)" % [title, all.size()])
		return
	var seen := {start: true}
	var queue: Array[Control] = [start]
	while not queue.is_empty():
		var at: Control = queue.pop_front()
		for side in 4:
			var next := at.find_valid_focus_neighbor(side)
			if next and not seen.has(next) and next.is_visible_in_tree():
				seen[next] = true
				queue.append(next)
	var lost := all.filter(func(c: Control) -> bool: return not seen.has(c))
	print("%s: %d of %d reached from %s %s" % [title, all.size() - lost.size(), all.size(), start.get_class(), " LOST: " + ", ".join(lost.map(_name)) if not lost.is_empty() else ""])


func _name(c: Control) -> String:
	return "%s “%s”" % [c.get_class(), c.get("text") if c.get("text") != null else c.name]


func _collect(node: Node, into: Array[Control]) -> void:
	if node is Control:
		if not node.visible: return
		if node.focus_mode == Control.FOCUS_ALL and not (node is BaseButton and node.disabled) and not (node is ScrollContainer) and not (node is ScrollBar):
			into.append(node)
	for child in node.get_children():
		_collect(child, into)
