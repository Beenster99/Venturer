class_name VTheme
extends RefCounted
## The one look used by every screen: painted steel and brass for the boat's own menus, and printed
## paper (Admiralty book, signal form) for anything that is a document. Build with VTheme.build().
##
## Colours are read through VTheme.colour(), so the colour vision and contrast settings reach
## everything, including things drawn by hand.

const FONT_DIR := "res://ui/theme/fonts/"

const COLOURS := {
	"night": Color("0a1215"),       # behind everything
	"steel": Color("142126"),       # panels
	"steel_raised": Color("1f3036"),
	"line": Color("3d5359"),        # hairlines and rests
	"fog": Color("9fb1b0"),         # secondary text
	"bone": Color("e8e4d5"),        # main text on steel
	"brass": Color("cfa95d"),       # the selected thing, and nothing else
	"paper": Color("d9cfb4"),
	"paper_shade": Color("c5b995"),
	"ink": Color("23251f"),
	"ink_soft": Color("5a5747"),
	"ink_red": Color("8e2c22"),     # rubber stamps and links on paper
	"good": Color("8dbb8c"),
	"caution": Color("e0a647"),
	"danger": Color("dc5a43"),
	"info": Color("7fb0bb"),
}
## Replacements that separate by lightness as well as hue.
const COLOUR_MODES := {
	"off": {},
	"protan": {"good": Color("6fb1e6"), "caution": Color("f2d45c"), "danger": Color("d9731c"), "ink_red": Color("1f4e79")},
	"deutan": {"good": Color("6fb1e6"), "caution": Color("f2d45c"), "danger": Color("d9621c"), "ink_red": Color("1f4e79")},
	"tritan": {"good": Color("5fc4c0"), "caution": Color("f3b6c0"), "danger": Color("d8412f"), "info": Color("9fd0cd")},
}

static var _palette: Dictionary = COLOURS
static var _fonts: Dictionary = {}
static var text_scale := 1.0
static var plain := false
static var high_contrast := false


static func colour(id: String, alpha := 1.0) -> Color:
	var c: Color = _palette[id]
	c.a = alpha
	return c


static func size(base: float) -> int:
	return roundi(base * text_scale)


static func font(id: String) -> Font:
	if _fonts.is_empty():
		_build_fonts()
	return _fonts[id]


static func _variation(file: String, weight: int, spacing := 0, width := 0) -> FontVariation:
	var f := FontVariation.new()
	f.base_font = load(FONT_DIR + file)
	var ts := TextServerManager.get_primary_interface()
	var axes := {ts.name_to_tag("wght"): weight}
	if width > 0:
		axes[ts.name_to_tag("wdth")] = width
	f.variation_opentype = axes
	f.spacing_glyph = spacing
	return f


static func _build_fonts() -> void:
	_fonts = {
		"sans": _variation("Cabin.ttf", 450),
		"sans_medium": _variation("Cabin.ttf", 560),
		"sans_bold": _variation("Cabin.ttf", 680),
		"sans_italic": _variation("Cabin-Italic.ttf", 450),
		"sans_narrow": _variation("Cabin.ttf", 560, 0, 80),
		"plate": _variation("Cabin.ttf", 640, 1, 88),      # engraved label plates
		"tally": _variation("Cabin.ttf", 700, 12, 100),    # gold wire on a cap ribbon
	}
	if plain:
		_fonts["book"] = _fonts["sans"]
		_fonts["book_bold"] = _fonts["sans_bold"]
		_fonts["book_italic"] = _fonts["sans_italic"]
		_fonts["type"] = _fonts["sans"]
		_fonts["type_bold"] = _fonts["sans_bold"]
	else:
		_fonts["book"] = _variation("LibreCaslonText.ttf", 400)
		_fonts["book_bold"] = _variation("LibreCaslonText.ttf", 700)
		_fonts["book_italic"] = _variation("LibreCaslonText-Italic.ttf", 400)
		# Old printers' joined st and sp are built into the italic, and look like mistakes on a screen.
		var ts := TextServerManager.get_primary_interface()
		_fonts["book_italic"].opentype_features = {ts.name_to_tag("liga"): 0, ts.name_to_tag("dlig"): 0, ts.name_to_tag("calt"): 0, ts.name_to_tag("clig"): 0}
		_fonts["type"] = load(FONT_DIR + "CourierPrime-Regular.ttf")
		_fonts["type_bold"] = load(FONT_DIR + "CourierPrime-Bold.ttf")


static func box(bg: Color, border := Color.TRANSPARENT, widths := [0, 0, 0, 0], pad := [0, 0, 0, 0], radius := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.border_width_left = widths[0]
	s.border_width_top = widths[1]
	s.border_width_right = widths[2]
	s.border_width_bottom = widths[3]
	s.content_margin_left = pad[0]
	s.content_margin_top = pad[1]
	s.content_margin_right = pad[2]
	s.content_margin_bottom = pad[3]
	s.set_corner_radius_all(radius)
	return s


## Read the reading settings and make a fresh Theme.
static func build() -> Theme:
	text_scale = Settings.get_value("accessibility/text_size")
	plain = Settings.get_value("accessibility/plain_text")
	high_contrast = Settings.get_value("accessibility/high_contrast")
	_palette = COLOURS.duplicate()
	_palette.merge(COLOUR_MODES[Settings.get_value("accessibility/colour_mode")], true)
	if high_contrast:
		_palette.merge({"night": Color.BLACK, "steel": Color("050a0c"), "steel_raised": Color("16262c"), "line": Color("8aa3a8"),
			"fog": Color("d3dedd"), "bone": Color.WHITE, "brass": Color("ffd57a"), "paper": Color("f4eedd"), "ink": Color.BLACK, "ink_soft": Color("2b2a22")}, true)
	_build_fonts()

	var t := Theme.new()
	t.default_font = font("sans")
	t.default_font_size = size(22)

	# Labels
	t.set_color("font_color", "Label", colour("bone"))
	t.set_constant("line_spacing", "Label", 4)
	_label(t, "Display", "sans_medium", 58, "bone")
	_label(t, "Heading", "sans_medium", 38, "bone")
	_label(t, "Subheading", "sans_medium", 26, "bone")
	_label(t, "Strong", "sans_bold", 22, "bone")
	_label(t, "Quiet", "sans", 20, "fog")
	_label(t, "Small", "sans", 18, "fog")
	_label(t, "Plate", "plate", 18, "fog")
	_label(t, "Readout", "sans_narrow", 34, "bone")
	_label(t, "PaperHeading", "book", 38, "ink")
	_label(t, "PaperSubheading", "book_bold", 23, "ink")
	_label(t, "PaperBody", "book", 20, "ink")
	_label(t, "PaperNote", "book_italic", 18, "ink_soft")
	_label(t, "PaperPlate", "plate", 17, "ink_soft")
	_label(t, "PaperReadout", "book", 30, "ink")
	_label(t, "Typed", "type", 21, "ink")
	_label(t, "TypedStrong", "type_bold", 21, "ink")

	# Panels
	var solid := 1.0 if high_contrast else 0.86
	t.set_stylebox("panel", "PanelContainer", box(colour("steel", solid), colour("line", 0.55), [1, 1, 1, 1], [28, 24, 28, 24], 2))
	t.set_type_variation("Bare", "PanelContainer")
	t.set_stylebox("panel", "Bare", StyleBoxEmpty.new())
	t.set_type_variation("Hud", "PanelContainer")
	t.set_stylebox("panel", "Hud", box(colour("night", 1.0 if high_contrast else 0.72), colour("line", 0.0 if not high_contrast else 1.0), [1, 1, 1, 1], [18, 12, 18, 12], 2))
	t.set_type_variation("KeyCap", "PanelContainer")
	t.set_stylebox("panel", "KeyCap", box(colour("bone"), colour("line"), [0, 0, 0, 3], [9, 1, 9, 1], 4))
	_label(t, "KeyCapText", "sans_bold", 18, "night")

	# Buttons
	for type: String in ["Button", "OptionButton", "LineEdit"]:
		t.set_color("font_color", type, colour("bone"))
		t.set_color("font_hover_color", type, colour("bone"))
		t.set_color("font_focus_color", type, colour("bone"))
		t.set_color("font_pressed_color", type, colour("bone"))
		t.set_color("font_hover_pressed_color", type, colour("bone"))
		t.set_color("font_disabled_color", type, colour("fog", 0.45))
	var ring := 3 if high_contrast else 2
	var rest := box(colour("steel_raised"), colour("line"), [1, 1, 1, 1], [22, 10, 22, 10], 2)
	var hover := box(colour("steel_raised").lightened(0.07), colour("fog"), [1, 1, 1, 1], [22, 10, 22, 10], 2)
	var focus := box(Color.TRANSPARENT, colour("brass"), [ring, ring, ring, ring], [0, 0, 0, 0], 2)
	focus.set_expand_margin_all(2)
	_button(t, "Button", rest, hover, focus)
	t.set_font("font", "Button", font("sans_medium"))
	t.set_type_variation("Primary", "Button")
	_button(t, "Primary", box(colour("brass"), colour("brass"), [1, 1, 1, 1], [30, 12, 30, 12], 2),
		box(colour("brass").lightened(0.15), colour("bone"), [1, 1, 1, 1], [30, 12, 30, 12], 2), box(Color.TRANSPARENT, colour("bone"), [ring, ring, ring, ring], [0, 0, 0, 0], 2))
	for state: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(state, "Primary", colour("night"))
	t.set_stylebox("disabled", "Primary", box(colour("steel_raised"), colour("line"), [1, 1, 1, 1], [30, 12, 30, 12], 2))
	t.set_font("font", "Primary", font("sans_bold"))
	t.set_font_size("font_size", "Primary", size(24))

	# Large words in the main and in-game menus: the brass bar marks the one you are on
	t.set_type_variation("MenuItem", "Button")
	var bar := box(colour("night", 0.55), colour("brass"), [5, 0, 0, 0], [30, 6, 40, 6])
	var no_bar := box(Color.TRANSPARENT, Color.TRANSPARENT, [5, 0, 0, 0], [30, 6, 40, 6])
	_button(t, "MenuItem", no_bar, bar, bar)
	t.set_stylebox("disabled", "MenuItem", no_bar)
	t.set_font("font", "MenuItem", font("sans_medium"))
	t.set_font_size("font_size", "MenuItem", mini(size(35), 37))   # Ten lines have to fit on the main menu
	t.set_color("font_color", "MenuItem", colour("bone", 0.78))

	# Page names down the side of settings and the handbook
	t.set_type_variation("Tab", "Button")
	_button(t, "Tab", box(Color.TRANSPARENT, Color.TRANSPARENT, [4, 0, 0, 0], [22, 11, 22, 11]),
		box(colour("steel_raised", 0.6), colour("line"), [4, 0, 0, 0], [22, 11, 22, 11]), focus)
	t.set_stylebox("pressed", "Tab", box(colour("steel_raised"), colour("brass"), [4, 0, 0, 0], [22, 11, 22, 11]))
	t.set_stylebox("hover_pressed", "Tab", box(colour("steel_raised"), colour("brass"), [4, 0, 0, 0], [22, 11, 22, 11]))
	t.set_font_size("font_size", "Tab", size(25))
	t.set_color("font_color", "Tab", colour("fog"))

	# A settings row, and the small boxes inside one
	t.set_type_variation("Row", "Button")
	_button(t, "Row", box(Color.TRANSPARENT, colour("line", 0.35), [0, 0, 0, 1], [18, 8, 18, 8]),
		box(colour("steel_raised", 0.55), colour("line"), [0, 0, 0, 1], [18, 8, 18, 8]), box(colour("steel_raised", 0.8), colour("brass"), [4, 0, 0, 0], [18, 8, 18, 8]))
	t.set_type_variation("Slot", "Button")
	_button(t, "Slot", box(colour("night", 0.6), colour("line"), [1, 1, 1, 1], [12, 6, 12, 6], 2),
		box(colour("steel_raised"), colour("fog"), [1, 1, 1, 1], [12, 6, 12, 6], 2), focus)
	t.set_font_size("font_size", "Slot", size(20))
	t.set_type_variation("Arrow", "Button")
	_button(t, "Arrow", box(Color.TRANSPARENT, Color.TRANSPARENT, [0, 0, 0, 0], [12, 4, 12, 4]),
		box(colour("steel_raised"), Color.TRANSPARENT, [0, 0, 0, 0], [12, 4, 12, 4], 2), focus)

	# Words on paper that can be pressed
	t.set_type_variation("PaperItem", "Button")
	_button(t, "PaperItem", box(Color.TRANSPARENT, Color.TRANSPARENT, [3, 0, 0, 0], [12, 5, 10, 5]),
		box(colour("ink", 0.07), colour("ink_soft"), [3, 0, 0, 0], [12, 5, 10, 5]), box(colour("ink", 0.07), colour("ink_red"), [3, 0, 0, 0], [12, 5, 10, 5]))
	t.set_stylebox("pressed", "PaperItem", box(colour("ink", 0.12), colour("ink_red"), [3, 0, 0, 0], [12, 5, 10, 5]))
	t.set_stylebox("hover_pressed", "PaperItem", box(colour("ink", 0.12), colour("ink_red"), [3, 0, 0, 0], [12, 5, 10, 5]))
	for state: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(state, "PaperItem", colour("ink"))
	t.set_color("font_disabled_color", "PaperItem", colour("ink_soft", 0.6))
	t.set_font("font", "PaperItem", font("book"))
	t.set_font_size("font_size", "PaperItem", size(20))
	t.set_type_variation("PaperButton", "PaperItem")
	_button(t, "PaperButton", box(Color.TRANSPARENT, colour("ink_soft"), [1, 1, 1, 1], [16, 6, 16, 6], 2),
		box(colour("ink", 0.08), colour("ink"), [1, 1, 1, 1], [16, 6, 16, 6], 2), box(Color.TRANSPARENT, colour("ink_red"), [ring, ring, ring, ring], [0, 0, 0, 0], 2))
	# The one that is chosen is printed the other way about, so nobody has to judge a shade
	for state: String in ["pressed", "hover_pressed"]:
		t.set_stylebox(state, "PaperButton", box(colour("ink", 0.88), colour("ink"), [1, 1, 1, 1], [16, 6, 16, 6], 2))
	for state: String in ["font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(state, "PaperButton", colour("paper"))
	t.set_font("font", "PaperButton", font("sans_medium"))
	t.set_font_size("font_size", "PaperButton", size(19))

	# Text entry
	t.set_stylebox("normal", "LineEdit", box(colour("night", 0.7), colour("line"), [1, 1, 1, 1], [16, 8, 16, 8], 2))
	t.set_stylebox("focus", "LineEdit", focus)
	t.set_color("caret_color", "LineEdit", colour("brass"))
	t.set_color("font_placeholder_color", "LineEdit", colour("fog", 0.6))
	t.set_color("selection_color", "LineEdit", colour("brass", 0.35))
	t.set_type_variation("PaperEdit", "LineEdit")
	t.set_stylebox("normal", "PaperEdit", box(colour("ink", 0.05), colour("ink_soft"), [0, 0, 0, 1], [10, 6, 10, 6]))
	t.set_stylebox("focus", "PaperEdit", box(Color.TRANSPARENT, colour("ink_red"), [0, 0, 0, 2], [10, 6, 10, 6]))
	t.set_color("font_color", "PaperEdit", colour("ink"))
	t.set_color("font_placeholder_color", "PaperEdit", colour("ink_soft"))
	t.set_color("caret_color", "PaperEdit", colour("ink_red"))
	t.set_font("font", "PaperEdit", font("book"))
	t.set_font_size("font_size", "PaperEdit", size(20))

	# Book text
	for part: Array in [["normal_font", "book"], ["bold_font", "book_bold"], ["italics_font", "book_italic"], ["mono_font", "type"]]:
		t.set_font(part[0], "RichTextLabel", font(part[1]))
	for part: String in ["normal_font_size", "bold_font_size", "italics_font_size", "mono_font_size"]:
		t.set_font_size(part, "RichTextLabel", size(20))
	t.set_color("default_color", "RichTextLabel", colour("ink"))
	t.set_constant("line_separation", "RichTextLabel", 7)
	t.set_stylebox("focus", "RichTextLabel", StyleBoxEmpty.new())
	t.set_type_variation("Speech", "RichTextLabel")
	for part: Array in [["normal_font", "sans_medium"], ["bold_font", "sans_bold"], ["italics_font", "sans_italic"]]:
		t.set_font(part[0], "Speech", font(part[1]))
	t.set_color("default_color", "Speech", colour("bone"))

	# Scrolling, sliders, bars
	t.set_stylebox("scroll", "VScrollBar", box(colour("line", 0.18), Color.TRANSPARENT, [0, 0, 0, 0], [4, 0, 4, 0], 4))
	for state: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
		t.set_stylebox(state, "VScrollBar", box(colour("fog", 0.45 if state == "grabber" else 0.8), Color.TRANSPARENT, [0, 0, 0, 0], [4, 0, 4, 0], 4))
	t.set_stylebox("scroll_focus", "VScrollBar", StyleBoxEmpty.new())
	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	t.set_stylebox("focus", "ScrollContainer", StyleBoxEmpty.new())
	t.set_stylebox("background", "ProgressBar", box(colour("bone", 0.14)))
	t.set_stylebox("fill", "ProgressBar", box(colour("bone")))
	t.set_stylebox("separator", "HSeparator", _hairline(colour("line", 0.7)))
	t.set_type_variation("PaperLine", "HSeparator")
	t.set_stylebox("separator", "PaperLine", _hairline(colour("ink_soft", 0.6)))
	t.set_stylebox("panel", "TooltipPanel", box(colour("night"), colour("line"), [1, 1, 1, 1], [12, 8, 12, 8], 2))
	return t


static func _hairline(c: Color) -> StyleBoxLine:
	var s := StyleBoxLine.new()
	s.color = c
	return s


static func _label(t: Theme, id: String, font_id: String, base: float, colour_id: String) -> void:
	t.set_type_variation(id, "Label")
	t.set_font("font", id, font(font_id))
	t.set_font_size("font_size", id, size(base))
	t.set_color("font_color", id, colour(colour_id))


static func _button(t: Theme, id: String, rest: StyleBox, hover: StyleBox, focus: StyleBox) -> void:
	t.set_stylebox("normal", id, rest)
	t.set_stylebox("hover", id, hover)
	t.set_stylebox("pressed", id, hover)
	t.set_stylebox("hover_pressed", id, hover)
	t.set_stylebox("focus", id, focus)
	t.set_stylebox("disabled", id, rest)
