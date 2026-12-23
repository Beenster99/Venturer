extends CanvasLayer
## STUB by lead, replaced by the ui thread. Members used by core/game.gd are the contract.

signal start_requested(options: Dictionary)
signal leave_requested

func _init() -> void:
	layer = 10

func show_main_menu() -> void: pass
func begin_loading(_info: Dictionary) -> void: pass
func set_loading(_ratio: float, _label: String) -> void: pass
func finish_loading() -> void: pass
func enter_patrol() -> void: pass
func leave_patrol() -> void: pass
## Blocks player movement while a menu or the handbook is open.
func is_blocking() -> bool: return false
