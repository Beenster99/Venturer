class_name SeaMap
extends Control
## The seas the boat can be sent to, drawn as an engraved chart. Moves smoothly to whatever it is asked to show.

signal chosen(area_id: String)

const WHOLE := Rect2(-15.0, 31.0, 50.0, 39.0)     ## West, south, width and height, in degrees

const POINT := "point_"          ## What each player has under their finger, kept by Net for the whole crew

const SEA := Color("0d1a20")
const LAND := Color("26302c")

var areas: Array = []            ## [{id, title, lon, lat}]
var picked := ""
var port: Dictionary = {}        ## {name, lon, lat} where the boat lies, if that is to be shown
var pointing: Dictionary = {}    ## Area id to the names of friends looking at it
var covered := 0.0               ## Width at the right that something else lies over

var unnamed: Array = []          ## Towns left out, because something drawn over the map names them
var framed := Rect2()            ## Shows this and nothing else, in map units, if it is not empty

var small := false                ## A little one beside other things: closer in, with fewer names

static var _land: ArrayMesh
static var _shore: ArrayMesh
static var _inner_sea: ArrayMesh      ## Seas closed off by the drawing, such as the Black Sea

var _chart: Dictionary = {}
var _middle := Vector2.ZERO       ## What is in the centre now, in map units
var _zoom := 1.0                  ## Pixels for one map unit
var _to_middle := Vector2.ZERO
var _to_zoom := 1.0
var _pins: Dictionary = {}        ## Area id to its Button


func _init() -> void:
	clip_contents = true
	_chart = Library.chart("europe")


## One area, for looking at and not for choosing.
func show_only(area: Dictionary) -> void:
	for old: Button in _pins.values():
		old.queue_free()
	_pins.clear()
	areas = [] if area.is_empty() else [area]
	_add_pins(false)
	picked = area.get("id", "")
	_aim(true)


func _ready() -> void:
	if _land == null:
		_make_meshes()
	_add_pins(true)
	resized.connect(_aim.bind(true))
	Net.desk_changed.connect(func(key: String, _value: Variant) -> void:
		if key.begins_with(POINT): _see_pointing())
	UI.crew.roster_changed.connect(_see_pointing)
	_see_pointing()
	_aim(true)


func _add_pins(live: bool) -> void:
	for area: Dictionary in areas:
		var pin := Kit.button(area.title, "Slot", func() -> void: chosen.emit(area.id))
		pin.name = "Area_" + area.id
		pin.toggle_mode = true
		add_child(pin)
		_pins[area.id] = pin
		if not live:
			pin.focus_mode = FOCUS_NONE
			pin.mouse_filter = MOUSE_FILTER_IGNORE


func pin(id: String) -> Control:
	return _pins.get(id)


func show_port(at: Dictionary, at_once := false) -> void:
	port = at
	_aim(at_once)


func show_area(id: String, at_once := false) -> void:
	picked = id
	for other: String in _pins:
		(_pins[other] as Button).set_pressed_no_signal(other == id)
	_aim(at_once)
	_point_at(id)


func _exit_tree() -> void:
	_point_at("")


func _point_at(id: String) -> void:
	if UI.crew.state() == "lobby" and not UI.crew.is_alone():
		Net.set_desk(POINT + str(Net.local_peer_id()), id)


## The rest of the crew's fingers on the chart. Those who have left are no longer in the roster.
func _see_pointing() -> void:
	pointing.clear()
	for player: Dictionary in UI.crew.roster():
		var at: Variant = Net.get_desk(POINT + str(player.peer_id), "")
		if not player.get("is_local", false) and at is String and at != "":
			pointing[at] = pointing.get(at, []) + [player.name]
	for area: Dictionary in areas:
		if _pins.has(area.id):
			var plate: Button = _pins[area.id]
			var who := SavesScreen.names_in_words(PackedStringArray(pointing.get(area.id, [])))
			plate.text = area.title if who == "" else "%s  (%s)" % [area.title, who]
			plate.reset_size()
	_lay_pins()
	queue_redraw()


## Longitude and latitude to map units: degrees, stretched to the north as on a sailor's chart.
static func place(lon: float, lat: float) -> Vector2:
	return Vector2(lon, -rad_to_deg(log(tan(PI * 0.25 + deg_to_rad(lat) * 0.5))))


func to_px(at: Vector2) -> Vector2:
	return _open_middle() + (at - _middle) * _zoom


func _open_middle() -> Vector2:
	return Vector2(size.x - covered, size.y) * 0.5


func _aim(at_once: bool) -> void:
	var a := place(WHOLE.position.x, WHOLE.end.y)
	var b := place(WHOLE.end.x, WHOLE.position.y)
	_to_middle = (a + b) * 0.5
	_to_zoom = minf((size.x - covered) / (b.x - a.x), size.y / (b.y - a.y))
	for area: Dictionary in areas:
		if area.id == picked:
			_to_middle = _to_middle.lerp(place(area.lon, area.lat), 0.96 if small else 0.78)
			_to_zoom *= 4.2 if small else 2.1
	if areas.is_empty() and not port.is_empty():
		_to_middle = _to_middle.lerp(place(port.lon, port.lat), 0.8)
		_to_zoom *= 1.7
	if framed.has_area():
		_to_middle = framed.get_center()
		_to_zoom = minf((size.x - covered) / framed.size.x, size.y / framed.size.y)
	if at_once or Settings.get_value("accessibility/camera_motion") < 0.05:
		_middle = _to_middle
		_zoom = _to_zoom
	_lay_pins()
	queue_redraw()


func _process(delta: float) -> void:
	if _middle.distance_to(_to_middle) * _zoom < 0.4 and absf(_zoom - _to_zoom) < 0.01:
		return
	var step := 1.0 - exp(-delta * 4.5)
	_middle = _middle.lerp(_to_middle, step)
	_zoom = lerpf(_zoom, _to_zoom, step)
	_lay_pins()
	queue_redraw()


func _lay_pins() -> void:
	var away: Array[Button] = []       # Names of places out of view, held at the edge
	for area: Dictionary in areas:
		if _pins.has(area.id):
			var button: Button = _pins[area.id]
			var at := to_px(place(area.lon, area.lat)) + Vector2(30, -button.size.y * 0.5)
			button.position = at.clamp(Vector2(34, 8), (size - button.size - Vector2(covered + 12, 12 if small else 90)).max(Vector2(34, 8)))
			if button.position.distance_to(at) > 1.0:
				away.append(button)
	# Those that would lie over one another stack, up from the bottom edge or down from the top
	away.sort_custom(func(a: Button, b: Button) -> bool: return a.position.x < b.position.x)
	for i in away.size():
		var step := (away[i].size.y + 6.0) * (1.0 if away[i].position.y < size.y * 0.5 else -1.0)
		for tries in i:
			for j in i:
				if away[i].get_rect().grow_individual(28, 0, 0, 0).intersects(away[j].get_rect()):
					away[i].position.y += step


func _make_meshes() -> void:
	var corners := PackedVector2Array()
	var waters := PackedVector2Array()
	var lines := PackedVector2Array()
	var tints := PackedColorArray()
	var edge := _edge()
	var inside := edge.grow(-0.01)
	for coast: Array in _chart.get("land", []):
		var points := PackedVector2Array()
		for p: Array in coast:
			points.append(place(p[0], p[1]))
		# Growing by a hair cleans up points that touch, which would stop the shape being filled
		for piece in Geometry2D.offset_polygon(points, 0.003):
			var into := waters if Geometry2D.is_polygon_clockwise(piece) else corners
			for corner in Geometry2D.triangulate_polygon(piece):
				into.append(piece[corner])
		# The shore, then lines along it that fade out to sea, as engravers drew them
		for ring in 4:
			for shore in (Geometry2D.offset_polygon(points, 0.16 * ring, Geometry2D.JOIN_ROUND) if ring > 0 else [points]):
				for i in shore.size():
					var next := shore[(i + 1) % shore.size()]
					if ring == 0 and _on_edge(shore[i], next) or ring > 0 and not inside.has_point(shore[i]):
						continue
					lines.append(shore[i])
					lines.append(next)
					var tint := Color(1, 1, 1, 0.75 if ring == 0 else 0.34 - 0.08 * ring)
					tints.append(tint)
					tints.append(tint)
	_land = _mesh(Mesh.PRIMITIVE_TRIANGLES, corners, PackedColorArray())
	_inner_sea = _mesh(Mesh.PRIMITIVE_TRIANGLES, waters, PackedColorArray())
	_shore = _mesh(Mesh.PRIMITIVE_LINES, lines, tints)


## What the coastline data covers, in map units.
func _edge() -> Rect2:
	var b: Array = _chart.bounds
	var corner := place(b[0], b[3])
	return Rect2(corner, place(b[2], b[1]) - corner)


## The data is cut off along its edge. That cut is not a shore.
func _on_edge(a: Vector2, b: Vector2) -> bool:
	var edge := _edge()
	return absf(a.y - b.y) < 0.001 and absf(a.y - edge.end.y) < 0.05 or absf(a.x - b.x) < 0.001 and absf(a.x - edge.end.x) < 0.05


static func _mesh(kind: Mesh.PrimitiveType, points: PackedVector2Array, tints: PackedColorArray) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	if not tints.is_empty():
		arrays[Mesh.ARRAY_COLOR] = tints
	var mesh := ArrayMesh.new()
	if not points.is_empty():
		mesh.add_surface_from_arrays(kind, arrays)
	return mesh


func _draw() -> void:
	var ink := VTheme.colour("info", 0.6)
	draw_rect(Rect2(Vector2.ZERO, size), SEA)
	for lon in range(-40, 60, 5):
		var x := to_px(place(lon, 50)).x
		draw_line(Vector2(x, 0), Vector2(x, size.y), Color(ink, 0.13), 1.0)
	for lat in range(25, 80, 5):
		var y := to_px(place(0, lat)).y
		draw_line(Vector2(0, y), Vector2(size.x, y), Color(ink, 0.13), 1.0)
	draw_set_transform(_open_middle() - _middle * _zoom, 0.0, Vector2(_zoom, _zoom))
	draw_mesh(_land, null, Transform2D.IDENTITY, LAND)
	draw_mesh(_inner_sea, null, Transform2D.IDENTITY, SEA)
	draw_mesh(_shore, null, Transform2D.IDENTITY, Color(ink, 1.0))
	draw_set_transform(Vector2.ZERO)
	# Africa and Asia go on beyond the data
	var end := to_px(_edge().end)
	draw_rect(Rect2(0, end.y - 1, size.x, maxf(size.y - end.y + 1, 0)), LAND)
	draw_rect(Rect2(end.x - 1, 0, maxf(size.x - end.x + 1, 0), size.y), LAND)
	var italic := VTheme.font("book_italic")
	for sea: Array in _chart.get("seas", []):
		if small: break
		draw_string(italic, to_px(place(sea[0], sea[1])), sea[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(ink, 0.6))
	for town: Array in _chart.get("places", []):
		if small or town[2] == port.get("name", "") or town[2] in unnamed:
			continue
		var at := to_px(place(town[0], town[1]))
		draw_circle(at, 2.5, ink)
		draw_string(italic, at + Vector2(8, 5), town[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, VTheme.colour("bone", 0.6))
	if not port.is_empty():
		var at := to_px(place(port.lon, port.lat))
		draw_rect(Rect2(at - Vector2(7, 7), Vector2(14, 14)), VTheme.colour("bone"))
		var wide := italic.get_string_size(port.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		draw_string(italic, at + Vector2(-16 - wide, 8), port.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, VTheme.colour("bone"))
	for area: Dictionary in areas:
		var at := to_px(place(area.lon, area.lat))
		var here: bool = area.id == picked
		var pin: Button = _pins.get(area.id)
		if pin and pin.position.distance_to(at + Vector2(30, -pin.size.y * 0.5)) > 1.0:
			# Out of view: a pointer beside the name shows which way it lies
			var from := pin.position + Vector2(-16, pin.size.y * 0.5)
			var way := (at - from).normalized()
			draw_colored_polygon([from + way * 10, from - way * 7 + way.orthogonal() * 7, from - way * 7 - way.orthogonal() * 7], VTheme.colour("brass", 0.9))
			continue
		draw_circle(at, 17.0, VTheme.colour("brass", 0.16 if here else 0.06))
		draw_arc(at, 17.0, 0, TAU, 40, VTheme.colour("brass", 1.0 if here else 0.6), 3.0 if here else 1.6, true)
