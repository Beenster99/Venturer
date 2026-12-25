extends Node
## Autoload "Audio": music, interface sounds, night mode and output device. It runs in every state of
## the game. The sounds of a patrol are in boat_sound.tscn.
##
##   Audio.ui("click")                    hover, click, back, confirm, page, hint, refused, warning
##   Audio.play("lever", position)        any sound in sound_table.gd, placed in the boat
##   Audio.carry(position)                how a place in the boat is heard now: {db, muffled, position}
##
## Buttons make their own hover and click sounds. Give one the metadata "sound" ("back", "confirm",
## "page" or "none") for a different one.

signal overheard(who: String, text: String)  ## Talk aboard that carries no news, for subtitles.

const POOL := 40
const THROUGH := {&"HullEngines": &"ThroughEngines", &"HullEffects": &"ThroughEffects"}  ## Behind a shut door.
const MENU_DB := 3.0
const MUSIC_FLOOR_DB := -60.0
const LAYERS: Array[String] = ["tension_1", "tension_2", "tension_3"]
const LAYER_DB: Array[float] = [3.0, 0.0, 1.0]
const FADE_UP := 9.0      ## dB a second
const FADE_DOWN := 3.0
const HOLD_S := 14.0      ## Danger music stays this long after the danger drops.
const KEEP_S := 0.4        ## A held sound outlives its last call by this.
const CALM_GAP := Vector2(170.0, 420.0)  ## Quiet between underway pieces.

var listening := false: set = _set_listening  ## True while this player wears the headphones.
var danger := -1          ## -1 none, 0 uncertain, 1 hunted, 2 under attack.
var acoustics: BoatAcoustics  ## Set by boat_sound during a patrol.
var _flat: Array[AudioStreamPlayer] = []
var _placed: Array[AudioStreamPlayer3D] = []
var _menu: AudioStreamPlayer
var _cue: AudioStreamPlayer
var _tension: AudioStreamPlayer
var _tension_stream: AudioStreamSynchronized
var _layer_now: Array[float] = [MUSIC_FLOOR_DB, MUSIC_FLOOR_DB, MUSIC_FLOOR_DB]
var _menu_target := MUSIC_FLOOR_DB
var _score_bus := -1
var _hold := 0.0
var _calm_wait := 60.0
var _next_calm := 0
var _cue_important := false
var _succeeded := false  ## This patrol has ended well.
var _in_patrol := false
var _film: HarbourFilm
var _held := {}          ## key: {id, player, at, left, fade}. See hold.
var _played := {}        ## id: when it was last played
var _held_cue := ""     ## The end-of-patrol piece, kept until the film of coming home is over.


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_score_bus = AudioServer.get_bus_index(&"Score")
	_menu = _player(SoundTable.stream("menu_theme", true))
	_cue = _player(null)
	_tension_stream = AudioStreamSynchronized.new()
	_tension_stream.stream_count = LAYERS.size()
	for i in LAYERS.size():
		_tension_stream.set_sync_stream(i, SoundTable.stream(LAYERS[i], true))
		_tension_stream.set_sync_stream_volume(i, MUSIC_FLOOR_DB)
	_tension = _player(_tension_stream)
	_film = HarbourFilm.new()
	add_child(_film)
	for key in ["sound/night_mode", "sound/output_device"]:
		_on_setting(key, Settings.get_value(key))
	Settings.changed.connect(_on_setting)
	Events.state_changed.connect(_on_state)
	Net.command_refused.connect(func(_c: String, _r: String) -> void: ui("refused"))
	get_tree().node_added.connect(_on_node_added)


func _player(stream: AudioStream) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.bus = &"Score"
	p.volume_db = MUSIC_FLOOR_DB
	add_child(p)
	return p


func _exit_tree() -> void:
	for p: Node in _flat + _placed + [_menu, _cue, _tension] + _held.values().map(func(h: Dictionary) -> Node: return h.player):
		p.stop()
		p.stream = null


# --- Single sounds ----------------------------------------------------------

func ui(sound: String) -> void:
	if _film.running and sound in ["warning", "hint"]:
		return
	play("ui_" + sound)


## Plays a sound. With a position it comes from that place in the boat; without, from everywhere.
func play(id: String, at: Variant = null, db := 0.0, pitch := 1.0) -> Node:
	_played[id] = Time.get_ticks_msec() / 1000.0
	var e := SoundTable.entry(id)
	var take := SoundTable.pick(id)
	if take == null:
		return null
	var player: Node = _free_player(at is Vector3, id, e.limit)
	if player == null:
		return null
	player.stream = take
	player.bus = e.bus
	player.volume_db = e.db + db
	if at is Vector3:
		if e.get("outside", false):
			at = at + (acoustics.ear if acoustics else Vector3.ZERO)
		else:
			var heard := carry(at)
			at = heard.position
			player.volume_db += heard.db
			if heard.muffled:
				player.bus = THROUGH.get(e.bus, e.bus)
	player.pitch_scale = maxf(0.05, SoundTable.pitch(id) * pitch)
	player.set_meta("id", id)
	if at is Vector3:
		player.unit_size = e.size
		player.position = at
	player.play()
	return player


## A sound that lasts while something is held, one for each key (whose hand it is). Call it again and again, at least
## every 0.3 s: it stops by itself soon after the last call, or at once with let_go.
func hold(id: String, key: Variant, at: Vector3) -> void:
	var h: Dictionary = _held.get(key, {})
	if not h.is_empty() and h.id != id:
		let_go(key)
		h = {}
	if h.is_empty():
		var e: Dictionary = SoundTable.HELD[id]
		var stream := SoundTable.stream(e.loop, true)
		if stream == null:
			return
		var p := AudioStreamPlayer3D.new()
		p.stream = stream
		p.unit_size = e.size
		p.attenuation_filter_db = 0.0
		p.panning_strength = 0.8
		add_child(p)
		h = {"id": id, "player": p, "at": at, "left": KEEP_S, "fade": 0.0}
		_held[key] = h
		_place_held(h)
		p.play(randf() * stream.get_length())
	h.at = at
	h.left = KEEP_S


func let_go(key: Variant) -> void:
	if not _held.has(key):
		return
	var h: Dictionary = _held[key]
	_held.erase(key)
	play(SoundTable.HELD[h.id].end, h.at)
	h.player.queue_free()


func _place_held(h: Dictionary) -> void:
	var e: Dictionary = SoundTable.HELD[h.id]
	var heard := carry(h.at)
	h.player.position = heard.position
	h.player.volume_db = e.db + heard.db + linear_to_db(clampf(h.fade, 0.01, 1.0))
	h.player.bus = THROUGH[&"HullEffects"] if heard.muffled else &"HullEffects"


func _hold_on(delta: float) -> void:
	for key: Variant in _held.keys():
		var h: Dictionary = _held[key]
		h.left -= delta
		if h.left <= 0.0:
			let_go(key)
			continue
		h.fade = move_toward(h.fade, 1.0, delta / 0.06)
		_place_held(h)


## Seconds since this sound was last played, so that nobody plays it twice for the same thing.
func since(id: String) -> float:
	return Time.get_ticks_msec() / 1000.0 - _played.get(id, -INF)


func carry(at: Vector3) -> Dictionary:
	return acoustics.hear(at) if acoustics else {"db": 0.0, "muffled": false, "position": at}


## A free player, or null when enough copies of this sound are already playing.
func _free_player(placed: bool, id: String, limit: int) -> Node:
	var pool: Array = _placed if placed else _flat
	var copies := 0
	var free: Node = null
	for p: Node in pool:
		if not p.playing:
			free = p
		elif p.get_meta("id", "") == id:
			copies += 1
	if copies >= limit:
		return null
	if free == null and pool.size() < POOL:
		if placed:
			var p3 := AudioStreamPlayer3D.new()
			p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
			p3.attenuation_filter_db = 0.0
			p3.max_db = 3.0
			p3.panning_strength = 0.8
			free = p3
		else:
			free = AudioStreamPlayer.new()
		pool.append(free)
		add_child(free)
	return free


func stop_effects() -> void:
	for p: Node in _flat + _placed:
		if p.bus != &"Interface":
			p.stop()


func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		var button := node as BaseButton
		button.mouse_entered.connect(_button_hover.bind(button))
		button.focus_entered.connect(_button_hover.bind(button))
		button.pressed.connect(_button_pressed.bind(button))


func _button_hover(button: BaseButton) -> void:
	if not button.disabled and button.get_meta("sound", "") != "none":
		ui("hover")


func _button_pressed(button: BaseButton) -> void:
	var sound: String = button.get_meta("sound", "click")
	if sound != "none":
		ui(sound)


# --- Settings ---------------------------------------------------------------

func _on_setting(key: String, value: Variant) -> void:
	match key:
		"sound/night_mode":
			AudioServer.set_bus_effect_enabled(0, 0, value == true)
		"sound/output_device":
			var wanted := str(value)
			AudioServer.output_device = wanted if wanted in AudioServer.get_output_device_list() else "Default"


# --- Music ------------------------------------------------------------------

func _on_state(state: StringName, _previous: StringName) -> void:
	_in_patrol = state == &"PATROL"
	if state != &"PATROL":
		_held_cue = ""
		_succeeded = false
		_film.finish()
	match state:
		&"MENU":
			listening = false
			set_danger(-1)
			_hold = 0.0
			_menu_target = MENU_DB
			if not _menu.playing:
				_menu.volume_db = -30.0
				_menu.play()
		&"LOADING":
			_menu_target = MENU_DB - 7.0
		&"PATROL":
			_menu_target = MUSIC_FLOOR_DB
			_calm_wait = 75.0


func set_danger(level: int) -> void:
	if level >= danger:
		_hold = HOLD_S
	danger = level


## A harbour film has begun. place: "malta" or "lerwick". The boat is hushed until film_over().
func film(place: String, coming_home: bool, seconds: float) -> void:
	if _film.running:
		return
	# Held even if it has already played out: the harbour can take a while to appear.
	if coming_home and _succeeded:
		_held_cue = "success"
	_cue.stop()
	_film.begin(place, coming_home, seconds)


func film_over() -> void:
	if not _film.running:
		return
	_film.finish()
	if _held_cue != "":
		cue(_held_cue)
		_held_cue = ""


## A short piece for one moment: "contact", "hit", "evaded", "success", "loss".
func cue(id: String) -> void:
	_succeeded = _succeeded or id == "success"
	if _film.running:
		if id == "success":  # The end of the patrol may be heard just after the film has begun.
			_held_cue = id
		return
	_cue_important = true
	_cue.stream = SoundTable.stream("cue_" + id)
	_cue.volume_db = 3.0
	_cue.play()


func _set_listening(on: bool) -> void:
	listening = on


func _process(delta: float) -> void:
	_hold_on(delta)
	var menu_rate := 8.0 if _menu_target > _menu.volume_db else (45.0 if _film.running else 14.0)
	_menu.volume_db = move_toward(_menu.volume_db, _menu_target, delta * menu_rate)
	if _menu.playing and _menu.volume_db <= MUSIC_FLOOR_DB + 0.1:
		_menu.stop()
	_process_tension(delta)
	_process_calm(delta)
	# Music steps well back while this player is listening for ships.
	var duck := -17.0 if listening and not _film.running else 0.0
	AudioServer.set_bus_volume_db(_score_bus, move_toward(AudioServer.get_bus_volume_db(_score_bus), duck, delta * 14.0))


func _process_tension(delta: float) -> void:
	_hold = maxf(0.0, _hold - delta)
	var any := false
	for i in LAYERS.size():
		var target := LAYER_DB[i] if i <= danger and not _film.running else MUSIC_FLOOR_DB
		if _cue_important and _cue.playing:
			target -= 8.0
		var now := _layer_now[i]
		if target > now:
			# Come in from just audible, not from nothing.
			now = move_toward(maxf(now, -34.0), target, delta * FADE_UP)
		elif _hold <= 0.0 or target > MUSIC_FLOOR_DB:
			now = move_toward(now, target, delta * FADE_DOWN)
			if now < -40.0:
				now = MUSIC_FLOOR_DB
		_layer_now[i] = now
		_tension_stream.set_sync_stream_volume(i, now)
		any = any or now > MUSIC_FLOOR_DB
	if any and not _tension.playing:
		_tension.volume_db = 0.0
		_tension.play()
	elif not any and _tension.playing:
		_tension.stop()


func _process_calm(delta: float) -> void:
	if _cue.playing:
		if not _cue_important and (danger >= 0 or not _in_patrol):
			_cue.volume_db -= delta * 9.0
			if _cue.volume_db < -45.0:
				_cue.stop()
		return
	_cue_important = false
	if not _in_patrol or danger >= 0 or _tension.playing or _film.running:
		_calm_wait = maxf(_calm_wait, 45.0)
		return
	_calm_wait -= delta
	if _calm_wait <= 0.0:
		_calm_wait = randf_range(CALM_GAP.x, CALM_GAP.y)
		_next_calm = 1 - _next_calm
		_cue.stream = SoundTable.stream("underway_%d" % (_next_calm + 1))
		_cue.volume_db = 1.0
		_cue.play()
