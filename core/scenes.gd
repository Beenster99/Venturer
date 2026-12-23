class_name Scenes
## Where each area puts the scene the game loads. A missing file falls back to a plain stand-in,
## so the project always runs. No stand-in may remain in a build the players receive.

const MAIN_MENU := "res://ui/main_menu.tscn"
const LOBBY := "res://ui/lobby.tscn"
const LOADING := "res://ui/loading_screen.tscn"
const HUD := "res://ui/hud.tscn"
const PAUSE := "res://ui/pause_menu.tscn"
const SETTINGS := "res://ui/settings_menu.tscn"
const DEBRIEF := "res://ui/debrief.tscn"
const HANDBOOK := "res://help/handbook.tscn"
const HINTS := "res://help/hints.tscn"
const SEA_WORLD := "res://world/sea_world.tscn"
const HARBOUR := "res://world/harbour.tscn"
const CREW := "res://player/crew.tscn"
const STATIONS := "res://stations/stations.tscn"
const BOAT_SOUND := "res://audio/boat_sound.tscn"
const PATROL := "res://core/patrol.tscn"


static func instance(path: String) -> Node:
	if ResourceLoader.exists(path):
		return (load(path) as PackedScene).instantiate()
	push_warning("Stand-in used for " + path)
	return null
