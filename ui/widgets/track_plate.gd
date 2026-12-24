class_name TrackPlate
extends Control
## The whole patrol on one small chart: the coast, the boat's track with the hours along it, and numbered marks where
## something happened. The page beside it says what each number was.

const LEAST_M := 3000.0          ## A patrol that went nowhere still shows some sea round her

var _middle := Vector2.ZERO
var _reach := LEAST_M            ## Metres from the middle to the nearer edge
var _job := -1
var _made: Dictionary = {}
var _sea: ImageTexture


func _init() -> void:
	clip_contents = true
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	resized.connect(_survey)
	_survey()


func _exit_tree() -> void:
	if _job >= 0:
		WorkerThreadPool.wait_for_task_completion(_job)
		_job = -1


func _survey() -> void:
	if size.x < 10.0 or size.y < 10.0 or _job >= 0:
		return
	var box := Rect2(Vector2.ZERO, Vector2.ZERO) if PatrolTrack.points.is_empty() else Rect2(Vector2(PatrolTrack.points[0].x, PatrolTrack.points[0].y), Vector2.ZERO)
	for p in PatrolTrack.points:
		box = box.expand(Vector2(p.x, p.y))
	_middle = box.get_center()
	var side := minf(size.x, size.y)
	_reach = maxf(maxf(box.size.x / size.x, box.size.y / size.y) * side * 0.5 * 1.35, LEAST_M)
	var half := size / _scale() * 0.5
	var area := Rect2(_middle - half, half * 2.0)
	var ground := SimTerrain.create(Game.session.get("scenario_id", "first_contact"), int(Game.session.get("seed", 0)))
	var n := Vector2i(240, maxi(2, int(240.0 * size.y / size.x)))
	var deep: float = Library.boat(HandbookPages.boat_id()).test_depth_m
	var blue := VTheme.colour("info").darkened(0.2)
	var land := VTheme.colour("ink_soft").lerp(VTheme.colour("brass"), 0.35)
	_job = WorkerThreadPool.add_task(func() -> void: _made = ChartPanel.Sheet._survey(ground, area, n, deep, blue, land))
	queue_redraw()


func _process(_delta: float) -> void:
	if _job >= 0 and WorkerThreadPool.is_task_completed(_job):
		WorkerThreadPool.wait_for_task_completion(_job)
		_job = -1
		_sea = ImageTexture.create_from_image(_made.image)
		queue_redraw()


func _scale() -> float:
	return minf(size.x, size.y) * 0.5 / _reach


func _to_px(sea: Vector2) -> Vector2:
	var d := (sea - _middle) * _scale()
	return size * 0.5 + Vector2(d.x, -d.y)


func _draw() -> void:
	var ink := VTheme.colour("ink")
	var red := VTheme.colour("ink_red")
	var font := VTheme.font("sans_medium")
	var fs := VTheme.size(16)
	if _sea:
		draw_texture_rect(_sea, Rect2(Vector2.ZERO, size), false)
		if not _made.shore.is_empty():
			draw_set_transform(size * 0.5 - Vector2(_middle.x, -_middle.y) * _scale(), 0.0, Vector2(_scale(), -_scale()))
			draw_multiline(_made.shore, Color(ink, 0.75), 1.6 / _scale())
			draw_set_transform(Vector2.ZERO)
	var gap := _reach * 0.5
	for i in range(-6, 7):
		var at := _to_px((_middle / gap).round() * gap + Vector2(i, i) * gap)
		draw_line(Vector2(at.x, 0), Vector2(at.x, size.y), Color(ink, 0.09), 1.0)
		draw_line(Vector2(0, at.y), Vector2(size.x, at.y), Color(ink, 0.09), 1.0)
	draw_rect(Rect2(Vector2.ONE, size - Vector2.ONE * 2.0), Color(ink, 0.6), false, 1.6)
	line_on(self, _to_px, ink, fs, true)
	if not PatrolTrack.points.is_empty():
		var first := _to_px(Vector2(PatrolTrack.points[0].x, PatrolTrack.points[0].y))
		draw_circle(first, 5.0, ink, false, 2.0, true)
	var taken: Array[Rect2] = []
	for mark: Dictionary in PatrolTrack.marks:
		taken.append(Rect2(_to_px(mark.at) - Vector2.ONE * 4, Vector2.ONE * 8))
	for i in PatrolTrack.marks.size():
		var at := _to_px(PatrolTrack.marks[i].at)
		var tag := at + Vector2(26, -26)
		for turn in 12:          # Marks made close together stand round the place, not on each other
			if not taken.any(func(r: Rect2) -> bool: return r.intersects(Rect2(tag - Vector2.ONE * 14, Vector2.ONE * 28))) and Rect2(Vector2.ZERO, size).grow(-16).has_point(tag):
				break
			tag = at + Vector2(26, -26).rotated(TAU * (turn + 1) / 8.0) * (1.0 if turn < 7 else 2.0)
		taken.append(Rect2(tag - Vector2.ONE * 14, Vector2.ONE * 28))
		draw_line(at, tag, Color(red, 0.7), 1.4, true)
		draw_circle(at, 3.0, red, true, -1, true)
		draw_circle(tag, 13.0, VTheme.colour("paper"), true, -1, true)
		draw_circle(tag, 13.0, red, false, 1.8, true)
		var wide := font.get_string_size(str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		draw_string(font, tag + Vector2(-wide * 0.5, 6), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, red)
	_draw_scale(ink, font, fs)


## The track so far, with a short stroke across it at each full hour. The chart draws it the same way.
static func line_on(sheet: Control, to_px: Callable, ink: Color, fs: int, named: bool) -> void:
	var points := PatrolTrack.points
	if points.size() < 2:
		return
	var line := PackedVector2Array()
	for p in points:
		line.append(to_px.call(Vector2(p.x, p.y)))
	sheet.draw_polyline(line, Color(ink, 0.8), 1.8, true)
	var clock: Dictionary = Net.snapshot.get("clock", {})
	var began: float = clock.get("time_of_day_h", 0.0) - clock.get("time_s", 0.0) / 3600.0
	var hours := (points[-1].z - points[0].z) / 3600.0
	var every := 1 if hours < 9.0 else (3 if hours < 30.0 else 12)
	var last_tag := Vector2.INF
	for i in range(1, points.size()):
		var from := began + points[i - 1].z / 3600.0
		var to := began + points[i].z / 3600.0
		var hour := ceilf(from / every) * every
		if hour >= to or to - from < 0.0001:
			continue
		var at := line[i - 1].lerp(line[i], (hour - from) / (to - from))
		var across := (line[i] - line[i - 1]).normalized().orthogonal()
		sheet.draw_line(at - across * 6.0, at + across * 6.0, ink, 1.6, true)
		if named and at.distance_to(last_tag) > fs * 4.0:
			last_tag = at
			sheet.draw_string(VTheme.font("book_italic"), at + Vector2(9, fs * 0.9 + 4), Units.clock(hour), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(ink, 0.85))


func _draw_scale(ink: Color, font: Font, fs: int) -> void:
	var mile := 1852.0
	var miles := 0.5
	while miles * 2.0 * mile * _scale() < size.x * 0.3:
		miles *= 2.0
	var from := Vector2(18, size.y - 18)
	var to := from + Vector2(miles * mile * _scale(), 0)
	draw_line(from, to, ink, 2.0)
	draw_line(from, from - Vector2(0, 7), ink, 2.0)
	draw_line(to, to - Vector2(0, 7), ink, 2.0)
	draw_string(font, from + Vector2(0, -12), "Half a mile" if miles < 1.0 else "1 mile" if miles < 2.0 else "%d miles" % int(miles), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
