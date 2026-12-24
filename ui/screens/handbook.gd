class_name Handbook
extends Control
## The handbook: an open book over the game. Sections, search and bookmarks on the left leaf, the
## page on the right. It opens on the page that fits what the player is doing.

const LEFT_LEAF := 556.0        ## As far as the fold in the paper

var _left: VBoxContainer
var _right: VBoxContainer
var _scroll: ScrollContainer
var _search: LineEdit
var _tools: HBoxContainer
var _page := "contents"
var _trail: Array[String] = []
var _open_section := "start"
var _hints: FooterHints
var _book: PaperPanel


func _init() -> void:
	Kit.full_rect(self)
	mouse_filter = MOUSE_FILTER_STOP


func rebuild() -> void:
	if get_child_count() == 0:
		return
	Kit.clear(self)
	_build()
	if visible:
		_show(_page)


func _build() -> void:
	var dark := ColorRect.new()
	dark.color = Color(0.01, 0.02, 0.025, 0.74)
	add_child(Kit.full_rect(dark))
	_book = PaperPanel.new(0, 0.335)
	Kit.full_rect(_book)
	_book.offset_left = 130
	_book.offset_right = -130
	_book.offset_top = 44
	_book.offset_bottom = -92
	add_child(_book)
	var leaves := Kit.row(0)
	_book.add_child(leaves)

	var left := Kit.column(8)
	_search = LineEdit.new()
	_search.theme_type_variation = "PaperEdit"
	_search.placeholder_text = "Search the handbook"
	_search.clear_button_enabled = true
	_search.text_changed.connect(func(_t: String) -> void: _fill_left())
	_search.text_submitted.connect(func(_t: String) -> void: _focus_first_result())
	left.add_child(Kit.label("Submarine handbook", "PaperSubheading", true))
	left.add_child(_search)
	_left = Kit.column(1)
	left.add_child(Kit.scroll(Kit.margin(_left, 0, 6, 12, 10)))
	var left_leaf := Kit.margin(left, 40, 36, 34, 30)
	left_leaf.custom_minimum_size.x = LEFT_LEAF
	leaves.add_child(left_leaf)

	var right := Kit.column(10)
	_tools = Kit.row(10)
	right.add_child(_tools)
	_right = Kit.column(16)
	_scroll = Kit.scroll(Kit.margin(_right, 0, 0, 26, 40))
	right.add_child(_scroll)
	var right_leaf := Kit.margin(right, 56, 30, 26, 26)
	right_leaf.size_flags_horizontal = SIZE_EXPAND_FILL
	leaves.add_child(right_leaf)

	_hints = FooterHints.new()
	_hints.entries = [["ui_accept", "Open"], ["search", "Search"], ["bookmark", "Bookmark"], ["ui_cancel", "Back"]]
	add_child(_hints)


func open(page_id: String) -> void:
	if get_child_count() == 0:
		_build()
	if not HandbookPages.has(page_id):
		page_id = "contents"
	_trail.clear()
	_search.text = ""
	show()
	UI.sound("page")
	Kit.appear(self, 0.15)
	_show(page_id)
	_focus_page_item.call_deferred()


func close() -> void:
	if visible:
		hide()
		UI.sound("back")
		UI.handbook_closed()


func back_or_close() -> void:
	if not _trail.is_empty():
		UI.sound("page")
		_show(_trail.pop_back())
		_focus_page_item()
	else:
		close()


func go(page_id: String) -> void:
	if page_id == _page or not HandbookPages.has(page_id):
		return
	_trail.append(_page)
	UI.sound("page")
	_show(page_id)


func current_page() -> String:
	return _page


# --- Left leaf ----------------------------------------------------------------------------------

func _fill_left() -> void:
	Kit.clear(_left)
	var wanted := _search.text.strip_edges()
	if wanted != "":
		var found := HandbookPages.search(wanted).slice(0, 14)
		_left.add_child(Kit.label("%d pages" % found.size() if found.size() != 1 else "1 page", "PaperNote") if not found.is_empty() else Kit.label("Nothing under that. Try a shorter word, such as “noise” or “range”.", "PaperNote", true))
		for id: String in found:
			_left.add_child(_entry(id))
			var bit := HandbookPages.excerpt(id, wanted)
			if bit != "":
				_left.add_child(Kit.margin(Kit.label(bit, "PaperNote", true), 16, 0, 4, 8))
		return
	var marked := HandbookPages.all().duplicate()
	var marks := Array(marked).filter(func(id: String) -> bool: return Settings.get_profile("bookmarks", id, false))
	if not marks.is_empty():
		_left.add_child(Kit.label("Bookmarks", "PaperPlate"))
		for id: String in marks:
			_left.add_child(_entry(id))
		_left.add_child(Kit.spacer(false, Vector2(0, 10)))
	for section: Array in HandbookPages.SECTIONS:
		var pages := HandbookPages.in_section(section[0])
		if pages.is_empty():
			continue
		var head := Kit.button(section[1], "PaperItem", func() -> void:
			_open_section = "" if _open_section == section[0] else section[0]
			_fill_left()
			_focus_named("Section_" + section[0]))
		head.name = "Section_" + section[0]
		head.alignment = HORIZONTAL_ALIGNMENT_LEFT
		head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		head.size_flags_horizontal = SIZE_EXPAND_FILL
		head.add_theme_font_override("font", VTheme.font("book_bold"))
		_left.add_child(head)
		if _open_section == section[0]:
			for id: String in pages:
				_left.add_child(Kit.margin(_entry(id), 20, 0, 0, 0))


func _entry(id: String) -> Button:
	var b := Kit.button(HandbookPages.title(id), "PaperItem", func() -> void:
		go(id)
		_focus_named("Page_" + id))
	b.name = "Page_" + id
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.toggle_mode = true
	b.set_pressed_no_signal(id == _page)
	return b


func _focus_named(node_name: String) -> void:
	await get_tree().process_frame
	var node := _left.find_child(node_name, true, false)
	if node:
		UI.quiet_focus(node)


func _focus_page_item() -> void:
	await get_tree().process_frame
	var node := _left.find_child("Page_" + _page, true, false)
	if node == null:
		node = _left.find_child("Section_*", true, false)
	if node:
		UI.quiet_focus(node)


func _focus_first_result() -> void:
	var node := _left.find_child("Page_*", true, false)
	if node:
		UI.quiet_focus(node)


# --- Right leaf ---------------------------------------------------------------------------------

func _show(id: String) -> void:
	_page = id
	var page := HandbookPages.get_page(id)
	if page.section != "":
		_open_section = page.section
	_fill_left()
	_fill_tools()
	Kit.clear(_right)
	_scroll.scroll_vertical = 0
	if id == "contents":
		_fill_contents()
		return
	_right.add_child(Kit.label(page.title, "PaperHeading", true))
	for block: String in page.blocks:
		_add_block(block)


func _fill_tools() -> void:
	Kit.clear(_tools)
	var section := HandbookPages.get_page(_page).section as String
	var name := ""
	for s: Array in HandbookPages.SECTIONS:
		if s[0] == section:
			name = s[1]
	var where := Kit.label(name, "PaperNote")
	where.size_flags_horizontal = SIZE_EXPAND_FILL
	where.size_flags_vertical = SIZE_SHRINK_CENTER
	_tools.add_child(where)
	if _page == "contents":
		_tools.custom_minimum_size.y = VTheme.size(19) + 20
		return
	if not UI.crew.is_alone() and UI.crew.state() in ["lobby", "in_patrol"]:
		_tools.add_child(Kit.button("Show the crew", "PaperButton", func() -> void:
			UI.crew.share_page(_page)
			UI.notice("The crew can open this page now.")))
	var marked: bool = Settings.get_profile("bookmarks", _page, false)
	_tools.add_child(Kit.button("Remove bookmark" if marked else "Bookmark", "PaperButton", _toggle_bookmark))
	_tools.add_child(Kit.button("Close", "PaperButton", close))


func _toggle_bookmark() -> void:
	if _page == "contents":
		return
	Settings.set_profile("bookmarks", _page, not Settings.get_profile("bookmarks", _page, false))
	_fill_left()
	_fill_tools()


func _fill_contents() -> void:
	_right.add_child(Kit.label("Submarine handbook", "PaperHeading"))
	_right.add_child(_text("For the crew of %s. Every figure here is taken from your own boat and from the ships at sea, so you can plan by it." % (UI.campaign.her_name() if UI.campaign.running() and UI.campaign.has_boat() else Library.boat(HandbookPages.boat_id()).display_name)))
	_right.add_child(_text("Press {key:handbook} at any time to open the page that fits what you are doing."))
	_right.add_child(HandbookFigure.new("profile"))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 40)
	grid.add_theme_constant_override("v_separation", 14)
	for item: Array in [["first-patrol", "How a patrol goes, from first contact to getting clear"], ["judging", "What the evidence can tell you, and what it cannot"],
			["boat-noise", "What gives you away, and how to be quiet"], ["recognition", "Telling ships apart by sight and by sound"],
			["firing", "Setting up a torpedo shot"], ["hunt", "How escorts hunt, and how to lose them"]]:
		if HandbookPages.has(item[0]):
			var cell := Kit.column(0)
			cell.size_flags_horizontal = SIZE_EXPAND_FILL
			var link := Kit.button(HandbookPages.title(item[0]), "PaperItem", go.bind(item[0]))
			link.alignment = HORIZONTAL_ALIGNMENT_LEFT
			link.add_theme_font_override("font", VTheme.font("book_bold"))
			cell.add_child(link)
			cell.add_child(Kit.margin(Kit.label(item[1], "PaperNote", true), 16, 0, 0, 0))
			grid.add_child(cell)
	_right.add_child(grid)


func _text(raw: String) -> RichTextLabel:
	var t := RichTextLabel.new()
	t.bbcode_enabled = true
	t.fit_content = true
	t.scroll_active = false
	t.text = HandbookPages.markup(raw.replace("\n", " "))
	t.meta_clicked.connect(func(meta: Variant) -> void: go(str(meta)))
	t.mouse_filter = MOUSE_FILTER_PASS
	return t


func _add_block(block: String) -> void:
	if block.begins_with("# "):
		var lines := block.split("\n", true, 1)
		_right.add_child(Kit.margin(Kit.label(lines[0].substr(2), "PaperSubheading", true), 0, 12, 0, 0))
		if lines.size() > 1:
			_add_block(lines[1])
	elif block.begins_with("!figure "):
		var parts := block.substr(8).split(" : ", true, 1)
		var name := parts[0].strip_edges()
		if name.begins_with("ship:"):
			if RecognitionPlate.has_picture(name.substr(5)):
				_right.add_child(RecognitionPlate.new(name.substr(5)))
		elif name.begins_with("picture:"):
			_add_picture(name.substr(8), parts[1] if parts.size() > 1 else "")
		else:
			_right.add_child(HandbookFigure.new(name))
			if parts.size() > 1:
				var caption := _text("*%s*" % parts[1])
				caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				_right.add_child(caption)
	elif block.begins_with("!facts "):
		_add_table(HandbookPages.facts(block.substr(7).strip_edges()), true)
	elif block.begins_with("|"):
		var rows: Array = []
		for line in HandbookPages.markup(block).split("\n"):
			rows.append(Array(line.strip_edges().trim_prefix("|").trim_suffix("|").split("|")).map(func(c: String) -> String: return c.strip_edges()))
		_add_table(rows, false)
	elif block.begins_with("- ") or block.begins_with("1. "):
		var list := Kit.column(8)
		var number := 1
		for line in block.split("\n"):
			var bullet := line.begins_with("- ")
			var mark := Kit.label("•" if bullet else "%d." % number, "PaperBody")
			mark.custom_minimum_size.x = 26
			mark.size_flags_vertical = SIZE_SHRINK_BEGIN
			var words := _text(line.substr(2) if bullet else line.substr(line.find(". ") + 2))
			words.size_flags_horizontal = SIZE_EXPAND_FILL
			list.add_child(Kit.row(6, [mark, words]))
			number += 1
		_right.add_child(list)
	elif block.begins_with("> "):
		var note := PanelContainer.new()
		note.add_theme_stylebox_override("panel", VTheme.box(VTheme.colour("ink", 0.06), VTheme.colour("ink_soft", 0.7), [1, 1, 1, 1], [22, 16, 22, 16]))
		note.add_child(_text(block.replace("\n> ", " ").substr(2)))
		_right.add_child(note)
	elif block.begins_with("~ "):
		var see := HFlowContainer.new()
		see.add_theme_constant_override("h_separation", 8)
		see.add_theme_constant_override("v_separation", 8)
		var l := Kit.label("See also", "PaperNote")
		l.size_flags_vertical = SIZE_SHRINK_CENTER
		see.add_child(l)
		for id in block.substr(2).split(" ", false):
			if HandbookPages.has(id):
				see.add_child(Kit.button(HandbookPages.title(id), "PaperButton", go.bind(id)))
		if see.get_child_count() > 1:
			_right.add_child(Kit.margin(see, 0, 14, 0, 0))
	else:
		_right.add_child(_text(block))


func _add_picture(name: String, caption: String) -> void:
	var path := "res://help/pictures/%s" % name
	if not ResourceLoader.exists(path):
		return
	var picture := TextureRect.new()
	picture.texture = load(path)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size.y = 430
	picture.mouse_filter = MOUSE_FILTER_IGNORE
	_right.add_child(picture)
	if caption != "":
		var words := _text("*%s*" % caption)
		words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_right.add_child(words)


func _add_table(rows: Array, facts: bool) -> void:
	if rows.is_empty():
		return
	var grid := GridContainer.new()
	grid.columns = rows[0].size()
	grid.add_theme_constant_override("h_separation", 0)
	grid.add_theme_constant_override("v_separation", 0)
	for r: int in rows.size():
		for c: int in rows[r].size():
			var head: bool = (r == 0 and not facts) or (c == 0 and facts)
			var cell := PanelContainer.new()
			cell.size_flags_horizontal = SIZE_EXPAND_FILL
			cell.size_flags_stretch_ratio = 0.42 if facts and c == 0 else 1.0
			cell.add_theme_stylebox_override("panel", VTheme.box(Color.TRANSPARENT, VTheme.colour("ink_soft", 0.45), [0, 0, 0, 2 if head and not facts else 1], [6, 7, 16, 7]))
			var words := _text(str(rows[r][c]) if not head else "**%s**" % rows[r][c])
			cell.add_child(words)
			grid.add_child(cell)
	_right.add_child(grid)


# --- Keys ---------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not visible:
		return
	var push := Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)
	if absf(push) > 0.2:
		_scroll.scroll_vertical += int(push * 1400.0 * delta)


func _input(event: InputEvent) -> void:
	if not visible or not event.is_pressed() or UI.has_dialog():
		return
	var typing := _search.has_focus()
	var used := true
	if event is InputEventKey and event.physical_keycode == KEY_PAGEDOWN:
		_scroll.scroll_vertical += int(_scroll.size.y * 0.8)
	elif event is InputEventKey and event.physical_keycode == KEY_PAGEUP:
		_scroll.scroll_vertical -= int(_scroll.size.y * 0.8)
	elif typing:
		if event.is_action_pressed("ui_cancel"):
			_search.text = ""
			_fill_left()
			_focus_page_item()
		elif event.is_action_pressed("ui_down") and event is InputEventKey:
			_focus_first_result()
		else:
			used = false
	elif event is InputEventKey and event.physical_keycode == KEY_SLASH or event is InputEventJoypadButton and event.button_index == JOY_BUTTON_Y:
		UI.quiet_focus(_search)
	elif event is InputEventKey and event.physical_keycode == KEY_B or event is InputEventJoypadButton and event.button_index == JOY_BUTTON_RIGHT_STICK:
		_toggle_bookmark()
	else:
		used = false
	if used:
		get_viewport().set_input_as_handled()
