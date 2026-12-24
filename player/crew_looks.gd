class_name CrewLooks
extends RefCounted
## Who the men are: skin, hair, clothes and how each has lived lately. Their shapes come from figures/<name>.glb.

const FOLDER := "res://player/figures/"
const PLAYERS: Array[String] = ["captain", "lieutenant", "signalman"]
## In the control room, in the order the places are filled. No two of these or of WatchBill.WATCHES are the same man.
const SAILORS: Array[String] = ["coxswain", "seaman", "telegraphist", "artificer", "fireman", "leading_seaman"]

const WHITE := "middleage_caucasian_male"
const OLD := "old_caucasian_male"
const YOUNG := "young_caucasian_male"
const FAIR := "young_caucasian_male2"
const JERSEY := "jersey_navy"
const WHITE_JERSEY := "jersey_white"
const SHIRT := "working_dress"

## stubble: 0 shaved this morning, 1 most of a week, more under a full beard. tone: his skin against the picture's.
const LOOKS := {
	"captain": {"skin": WHITE, "suit": WHITE_JERSEY, "strands": "short04", "brows": 4, "eyes": "blue", "hair": Color(0.17, 0.12, 0.085), "tone": Color(0.88, 0.83, 0.80), "stubble": 0.55, "ruddy": 0.35, "sweat": 0.35, "grime": 0.15, "grey": 0.15},
	"lieutenant": {"skin": FAIR, "suit": JERSEY, "strands": "short04", "brows": 2, "eyes": "grey", "hair": Color(0.13, 0.09, 0.06), "tone": Color(0.92, 0.87, 0.84), "stubble": 0.4, "ruddy": 0.2, "sweat": 0.3, "grime": 0.1},
	"signalman": {"skin": YOUNG, "suit": SHIRT, "strands": "short04", "brows": 2, "eyes": "brown", "hair": Color(0.10, 0.07, 0.05), "tone": Color(0.84, 0.77, 0.72), "stubble": 0.3, "ruddy": 0.3, "sweat": 0.35, "grime": 0.2},
	"coxswain": {"skin": OLD, "suit": JERSEY, "strands": "short02", "brows": 1, "eyes": "grey", "hair": Color(0.23, 0.17, 0.12), "tone": Color(0.90, 0.80, 0.76), "stubble": 1.6, "ruddy": 0.65, "sweat": 0.3, "grime": 0.2, "grey": 0.65},
	"seaman": {"skin": YOUNG, "suit": WHITE_JERSEY, "strands": "short02", "brows": 3, "eyes": "blue", "hair": Color(0.36, 0.25, 0.13), "tone": Color(0.97, 0.89, 0.86), "stubble": 0.15, "ruddy": 0.55, "sweat": 0.4, "grime": 0.25},
	"telegraphist": {"skin": FAIR, "suit": SHIRT, "strands": "short01", "brows": 1, "eyes": "brown", "hair": Color(0.045, 0.035, 0.03), "tone": Color(0.86, 0.80, 0.74), "stubble": 0.5, "ruddy": 0.1, "sweat": 0.35, "grime": 0.1},
	"artificer": {"skin": WHITE, "suit": JERSEY, "strands": "", "brows": 5, "eyes": "blue", "hair": Color(0.20, 0.18, 0.16), "tone": Color(0.85, 0.79, 0.76), "stubble": 0.85, "ruddy": 0.3, "sweat": 0.45, "grime": 0.6, "grey": 0.5, "cap": Color(0.022, 0.026, 0.042)},
	"fireman": {"skin": YOUNG, "suit": WHITE_JERSEY, "strands": "short01", "brows": 8, "eyes": "green", "hair": Color(0.30, 0.11, 0.04), "tone": Color(1.0, 0.90, 0.86), "stubble": 1.6, "ruddy": 0.7, "sweat": 0.45, "grime": 0.35},
	"leading_seaman": {"skin": FAIR, "suit": JERSEY, "strands": "short02", "brows": 6, "eyes": "brown", "hair": Color(0.075, 0.05, 0.035), "tone": Color(0.82, 0.74, 0.68), "stubble": 1.6, "ruddy": 0.3, "sweat": 0.35, "grime": 0.3},
	"stoker": {"skin": FAIR, "suit": SHIRT, "strands": "short04", "brows": 3, "eyes": "green", "hair": Color(0.24, 0.12, 0.05), "tone": Color(0.93, 0.84, 0.80), "stubble": 0.45, "ruddy": 0.6, "sweat": 0.95, "grime": 0.9},
	"leading_stoker": {"skin": OLD, "suit": SHIRT, "strands": "", "brows": 4, "eyes": "grey", "hair": Color(0.12, 0.09, 0.07), "tone": Color(0.88, 0.77, 0.72), "stubble": 1.0, "ruddy": 0.7, "sweat": 1.0, "grime": 1.0, "grey": 0.3},
	"electrician": {"skin": WHITE, "suit": JERSEY, "strands": "short04", "brows": 2, "eyes": "brown", "hair": Color(0.16, 0.10, 0.055), "tone": Color(0.90, 0.84, 0.79), "stubble": 1.6, "ruddy": 0.2, "sweat": 0.6, "grime": 0.45},
	"torpedoman": {"skin": WHITE, "suit": SHIRT, "strands": "short02", "brows": 4, "eyes": "brown", "hair": Color(0.09, 0.06, 0.045), "tone": Color(0.87, 0.80, 0.75), "stubble": 1.6, "ruddy": 0.4, "sweat": 0.55, "grime": 0.55, "cap": Color(0.035, 0.045, 0.075)},
	"leading_torpedoman": {"skin": OLD, "suit": SHIRT, "strands": "short04", "brows": 1, "eyes": "blue", "hair": Color(0.27, 0.19, 0.11), "tone": Color(0.93, 0.84, 0.80), "stubble": 0.75, "ruddy": 0.45, "sweat": 0.5, "grime": 0.6, "grey": 0.25, "cap": Color(0.16, 0.12, 0.08)},
	"cook": {"skin": WHITE, "suit": SHIRT, "strands": "short01", "brows": 9, "eyes": "blue", "hair": Color(0.15, 0.10, 0.07), "tone": Color(0.95, 0.84, 0.81), "stubble": 0.35, "ruddy": 0.75, "sweat": 0.8, "grime": 0.15},
	"messenger": {"skin": YOUNG, "suit": WHITE_JERSEY, "strands": "short02", "brows": 10, "eyes": "grey", "hair": Color(0.33, 0.21, 0.10), "tone": Color(0.98, 0.91, 0.88), "stubble": 0.05, "ruddy": 0.5, "sweat": 0.3, "grime": 0.2, "cap": Color(0.11, 0.12, 0.13)},
}

static var _materials := {}


static func material(part: String, who: String) -> Material:
	var key := part + " " + who
	if not _materials.has(key):
		_materials[key] = _make(part, who)
	return _materials[key]


static func _make(part: String, who: String) -> Material:
	var look: Dictionary = LOOKS[who]
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(who)
	var own := Vector2(dice.randf(), dice.randf())
	match part:
		"skin":
			var tone: Color = look.tone
			return _shaded("skin", {"skin": _texture("skin_%s.jpg" % look.skin), "folds": _texture("skin_%s_normal.png" % look.skin),
				"detail": _texture("skin_detail.png"), "tone": Vector3(tone.r, tone.g, tone.b), "hair": look.hair, "stubble": look.stubble,
				"ruddy": look.ruddy, "sweat": look.sweat, "grime": look.grime, "own": own})
		"fuzz":
			return _shaded("fuzz", {"tufts": _texture("tufts.png"), "hair": look.hair, "grey": look.get("grey", 0.0), "own": own})
		"hair":
			var m := _shaded("hair", {"strands": _texture("hair_%s.png" % look.strands), "hair": look.hair, "grey": look.get("grey", 0.0)})
			m.render_priority = 1  # over the short hair at its edge
			return m
		"brows":
			return _shaded("brows", {"strands": _texture("eyebrow%03d.png" % look.brows), "hair": look.hair})
		"cap_wool":
			return _shaded("wool", {"colour": look.cap})
	var m := StandardMaterial3D.new()
	m.metallic_specular = 0.35
	match part:
		"suit":
			m.albedo_texture = _texture(look.suit + ".jpg")
			m.normal_enabled = true
			m.normal_texture = _texture("jersey_normal.png" if look.suit.begins_with("jersey") else "working_dress_normal.png")
			m.roughness = 0.93
			m.metallic_specular = 0.2
			m.rim_enabled = true
			m.rim = 0.18
			m.rim_tint = 0.8
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"shoes":
			m.albedo_texture = _texture("shoes.jpg")
			m.albedo_color = Color(0.16, 0.14, 0.13)
			m.roughness = 0.5
		"lashes":
			m.albedo_texture = _texture("eyelashes.png")
			m.albedo_color = Color(0.05, 0.04, 0.035)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.roughness = 0.75
			m.metallic_specular = 0.12
		"eyes":
			m.albedo_texture = _texture("eye_%s.jpg" % look.eyes)
			m.albedo_color = Color(0.82, 0.79, 0.77)  # never quite white
			m.roughness = 0.08
			m.metallic_specular = 0.6
		"cap_top":
			m.albedo_color = look.get("cap", Color(0.70, 0.68, 0.62))
			m.roughness = 0.95
		"cap_ribbon":
			m.albedo_texture = _texture("cap_ribbon.png")
			m.roughness = 0.6
		"cap_band":
			m.albedo_color = Color(0.018, 0.02, 0.028)
			m.roughness = 0.95
		"cap_peak":
			m.albedo_color = Color(0.012, 0.012, 0.014)
			m.roughness = 0.22
		"cap_badge":
			m.albedo_color = Color(0.72, 0.53, 0.22)
			m.metallic = 1.0
			m.roughness = 0.38
	return m


static func _shaded(shader: String, values: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(FOLDER + "shaders/%s.gdshader" % shader)
	for name: String in values:
		m.set_shader_parameter(name, values[name])
	return m


static func _texture(file: String) -> Texture2D:
	return load(FOLDER + "textures/" + file)
