class_name CrewRow
extends PanelContainer
## One shipmate: where they are, their connection and how loud they are to you.


func _init(player: Dictionary) -> void:
	add_theme_stylebox_override("panel", VTheme.box(Color.TRANSPARENT, VTheme.colour("line", 0.5), [0, 1, 0, 0], [0, 12, 0, 12]))
	var line := Kit.row(18)
	add_child(line)
	var words := Kit.column(0)
	words.custom_minimum_size.x = 260
	words.add_child(Kit.label(player.name + ("  (you)" if player.get("is_local", false) else ""), "Strong"))
	var facts := PackedStringArray()
	if player.get("stand_in", false) or not player.get("connected", true):
		facts.append("Lost touch, sailor standing in")
	else:
		facts.append(Library.station_name(player.get("station", "")))
		if Settings.get_value("multiplayer/show_ping") and not player.get("is_local", false):
			facts.append(Library.ping_words(player.get("ping_ms", 0)).to_lower())
	words.add_child(Kit.label(", ".join(facts), "Small"))
	line.add_child(words)
	line.add_child(Kit.spacer())
	if player.get("is_local", false):
		return
	var bar := SliderBar.new()
	bar.setup({"min": 0.0, "max": 1.5, "step": 0.05, "default": 1.0})
	bar.value = Settings.get_player_volume(player.name)
	bar.custom_minimum_size = Vector2(190, 40)
	bar.tooltip_text = "Voice volume"
	bar.moved.connect(func(v: float) -> void: Settings.set_player_volume(player.name, v))
	line.add_child(bar)
	var mute := Button.new()
	mute.theme_type_variation = "Slot"
	Kit.sounds(mute)
	mute.name = "Mute%d" % player.peer_id
	mute.toggle_mode = true
	mute.button_pressed = Settings.get_profile("muted", player.name, false)
	mute.text = "Muted" if mute.button_pressed else "Mute"
	mute.toggled.connect(func(on: bool) -> void:
		Settings.set_profile("muted", player.name, on)
		mute.text = "Muted" if on else "Mute"
		UI.crew.set_muted(player.peer_id, on))
	line.add_child(mute)
	if UI.crew.is_host():
		line.add_child(Kit.button("Remove", "Slot", func() -> void:
			UI.confirm("Remove %s from the patrol?" % player.name, "A sailor takes over their station.", "Remove", "Keep",
				func() -> void: UI.crew.remove(player.peer_id))))
