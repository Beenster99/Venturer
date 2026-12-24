class_name BridgeView
extends SeaWindow
## The open bridge. The weather, the sea and the bridge itself are drawn in the sea world, which moves with the
## boat; the player walks about in the interior's still frame, on a hidden copy of the same bridge.

const SCENE := "res://assets/boats/%s/bridge.tscn"
var head_out_m := 6.05       ## with the eye above this, the player is out in the open

var deck: Node3D             ## the hidden copy, solid and with controls that can be pointed at
var _drawn: Node3D
@onready var _picture: TextureRect = $Picture


func _ready() -> void:
	super()
	get_viewport().size_changed.connect(_fit)


## Called while the boat is being boarded. Returns the copy to look for controls in, or null if this boat has none yet.
func lay_out() -> Node3D:
	var path := SCENE % Game.session.get("boat_id", "t_class")
	if not ResourceLoader.exists(path):
		return null
	deck = (load(path) as PackedScene).instantiate()
	deck.name = "BridgeDeck"
	deck.visible = false
	HeavingLine.hang(deck)
	CanoeBag.stow(deck)
	GunPipe.fit(deck)
	HatchMouth.fit(deck)
	return deck


## The drawn copy, once the sea world has a boat to put it on. Its hatch and sights then move with the hidden ones.
func fit(controls: Dictionary) -> void:
	if _drawn != null or deck == null or sea() == null or not sea().has_method("on_deck") or sea().on_deck() == null:
		return
	_drawn = (load(deck.scene_file_path) as PackedScene).instantiate()
	HeavingLine.hang(_drawn)
	CanoeBag.stow(_drawn)
	GunPipe.fit(_drawn)
	HatchMouth.fit(_drawn)
	sea().fit_bridge(_drawn)
	for node: Node3D in _drawn.find_children("*", "Node3D", true, false):
		var id := str(node.get_meta("control_id", ""))
		if controls.has(id):
			controls[id].add_part(node)


## The canoe's bag is gone from the bridge while the canoe is being got ready, and until it is back.
func show_canoe(stowed: bool) -> void:
	var bag := _drawn.get_node_or_null("CanoeBag") as Node3D if _drawn != null else null
	if bag != null:
		bag.visible = stowed


## Where friends on the bridge are drawn, or null.
func people() -> Node3D:
	return sea().on_deck() if sea() != null and sea().has_method("on_deck") else null


func look(eye: Transform3D, fov: float) -> void:
	if _drawn == null:
		return
	if not showing:
		open("bridge")
	sea().set_bridge(eye, fov)


func _fit() -> void:
	if sea_view != null:
		sea_view.size = get_tree().root.size
		_picture.texture = sea_view.get_texture()
