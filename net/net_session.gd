extends Node
## STUB by lead, replaced by the coop thread. Solo play with a clock that ticks and nothing else.
## The host's SimWorld lives here. Every other area reads Net.snapshot and Net.scene.

signal state_changed(state: String)
signal roster_changed
signal snapshot_changed
signal sim_event(event: Dictionary)
signal join_failed(reason: String)
signal command_refused(command: String, reason: String)
signal patrol_starting(session: Dictionary)  ## On every machine: load now.
signal patrol_ready                           ## Every machine has loaded.

var snapshot: Dictionary = {}  ## SimWorld.snapshot(), as received.
var scene: Dictionary = {}     ## SimWorld.scene_state(), for drawing and spatial sound only.
var roster: Dictionary = {}
var room_code := ""
var state := "offline"
var _running := false

func host_game(_solo: bool = false) -> void:
	roster = {1: {"name": "Sailor", "station": "", "ready": true}}
	state = "hosting"
	state_changed.emit(state)
	roster_changed.emit()

func join_game(_code: String) -> void: join_failed.emit("Not available yet.")

func leave() -> void:
	_running = false
	snapshot = {}
	state = "offline"
	state_changed.emit(state)

func is_host() -> bool: return true
func claim_station(_id: String) -> void: pass
func set_ready(_on: bool) -> void: pass
func start_patrol(session: Dictionary) -> void: patrol_starting.emit(session)

func report_loaded() -> void:
	snapshot = {"clock": {"time_s": 0.0}}
	_running = true
	patrol_ready.emit.call_deferred()

func send_command(_command: String, _args: Dictionary = {}) -> void: pass

func _process(delta: float) -> void:
	if _running:
		snapshot.clock.time_s += delta
		snapshot_changed.emit()
