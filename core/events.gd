extends Node
## Small signal bus for things that cross areas and are not simulation state.
## Simulation events come from Net.sim_event; settings from Settings.changed.

@warning_ignore_start("unused_signal")
signal state_changed(state: StringName, previous: StringName)
## The control under this player's crosshair. control_id is "" when there is none.
signal control_focused(control_id: String, title: String)
signal station_entered(station: StringName)
signal station_left(station: StringName)
## "" opens the page that fits what the player is doing.
signal handbook_requested(page_id: String)
