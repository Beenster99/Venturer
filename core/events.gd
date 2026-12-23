extends Node
## Global signal bus. Add signals only through the lead thread.

@warning_ignore_start("unused_signal")
## Game flow
signal state_changed(state: StringName, previous: StringName)
signal loading_progress(ratio: float, label: String)
signal peer_loading(peer_id: int, ratio: float)
## Something happened in the simulation. See INTERFACES.md, "Sim events".
signal sim_event(event: Dictionary)
## A new view snapshot is in Sim.view (host and clients).
signal view_updated(view: Dictionary)
## Player focus: control_id under the crosshair, or "" when none.
signal control_focused(control_id: String)
signal station_entered(station: StringName)
signal station_left(station: StringName)
## UI requests
signal handbook_requested(page_id: String)
signal hint_requested(hint_id: String, args: Dictionary)
signal menu_requested(menu: StringName)
signal toast(text: String, level: StringName)
## Settings
signal setting_changed(key: String, value: Variant)
