class_name Scenes
## Scenes the patrol is assembled from. A missing file falls back to a plain stand-in so the
## project always runs. tools/build_windows.sh refuses to make a release while any is missing.

const PATROL := "res://core/patrol.tscn"
const SEA_WORLD := "res://world/sea_world.tscn"
const CREW := "res://player/crew.tscn"
const STATIONS := "res://stations/stations.tscn"
const BOAT_SOUND := "res://audio/boat_sound.tscn"
const DAMAGE := "res://assets/damage/damage_view.tscn"


static func instance(path: String) -> Node:
	if ResourceLoader.exists(path):
		return (load(path) as PackedScene).instantiate()
	push_warning("Stand-in used for " + path)
	return null
