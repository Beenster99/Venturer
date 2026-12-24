class_name BindingRow
extends HBoxContainer
## One action with its two keyboard or mouse slots and its controller slot.

var action: String
var slots: Array[Button] = []
var _listening := -1


func _init(id: String, title: String) -> void:
	action = id
	add_theme_constant_override("separation", 10)
	var l := Kit.label(title, "", true)
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	add_child(Kit.spacer(false, Vector2(12, 0)))
	add_child(l)
	for i in 3:
		var b := Kit.button("", "Slot", _listen.bind(i))
		b.custom_minimum_size = Vector2(196, 0)
		b.clip_text = true
		Kit.shrink_to_fit(b, 28.0)
		slots.append(b)
		add_child(b)


func _ready() -> void:
	set_process_input(false)
	Settings.bindings_changed.connect(refresh)
	refresh()


func refresh() -> void:
	for i in 3:
		var text := Settings.get_binding(action, i)
		slots[i].text = InputCatalogue.label(text, Settings.pad_is_playstation) if text != "" else "–"
		slots[i].modulate.a = 1.0 if text != "" else 0.6
		(slots[i].get_meta("fit") as Callable).call()


func _listen(slot: int) -> void:
	_listening = slot
	slots[slot].text = "Press a button" if slot == 2 else "Press a key"
	slots[slot].modulate.a = 1.0
	# Skip the press that got us here.
	await get_tree().create_timer(0.12, true, false, true).timeout
	if _listening == slot:
		set_process_input(true)


func _input(event: InputEvent) -> void:
	if _listening < 0 or event is InputEventMouseMotion:
		return
	if event is InputEventKey and event.pressed:
		get_viewport().set_input_as_handled()
		if event.physical_keycode == KEY_ESCAPE:
			if action == "menu" and _listening < 2:
				_finish("key:Escape")
			else:
				_stop()
			return
		if event.physical_keycode == KEY_DELETE:
			_finish("")
			return
	var is_pad := event is InputEventJoypadButton or event is InputEventJoypadMotion
	if is_pad != (_listening == 2) or not (event is InputEventJoypadMotion or event.is_pressed()):
		return
	var text := InputCatalogue.from_event(event)
	if text != "":
		get_viewport().set_input_as_handled()
		_finish(text)


func _finish(text: String) -> void:
	var slot := _listening
	_stop()
	var lost := Settings.set_binding(action, slot, text)
	UI.sound("click")
	if lost != "":
		UI.notice("%s now does this. “%s” no longer uses it." % [InputCatalogue.label(text, Settings.pad_is_playstation), InputCatalogue.title(lost)], "caution")


func _stop() -> void:
	set_process_input(false)
	_listening = -1
	refresh()
