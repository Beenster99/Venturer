# Interface

`UI` (autoload, `ui.gd`) owns every screen. `Settings` (autoload, `settings/settings.gd`) owns every option and key.
Pages, labels, limits and help text come from `settings/settings_schema.gd`; keys from `settings/input_catalogue.gd`.

**For other areas**
- `UI.show_control_label({id, name, verb, action, detail})`, `UI.clear_control_label()`
- `UI.open_panel("chart" | "damage" | "torpedo")`, `UI.close_panel()`, signal `UI.panel_closed(id)`
- `UI.set_station_view("periscope" | "outside" | "")`
- `UI.open_handbook(page_id)`, `UI.notice(text, "info" | "caution" | "danger")`
- `Settings.get_value(key)`, `Settings.shared_value(key)` for a choice the host makes for everyone, signal `Settings.changed(key, value)`

**Who acts on each setting**

| Settings | Acted on by |
|---|---|
| `graphics/*` (window, resolution scale, shadows, light, reflections, brightness) | `Settings`, on the viewport and each `Environment` |
| `graphics/automatic` | `GraphicsTuner` (`UI.tuner`): picks a quality for the card, measures the first patrol, only ever steps down, and stops when the player sets quality by hand. Off when drawing in software |
| `graphics/detail`, `graphics/water`, `graphics/fog` | world, boat-art |
| `sound/*` volumes, background mute | `Settings` |
| `sound/output_device`, `sound/night_mode` | `Audio` |
| `gameplay/difficulty`, `crew_help`, `firing_aids`, `max_time_rate` | `Net` and the simulation, from the host's values |
| `gameplay/navigation_aids`, `units`, `hint_level`, `contact_reports` | interface |
| `controls/*` sensitivity, inversion, crouch, lean, interact mode | player, stations |
| `accessibility/*` text, colours, subtitles, sound cues | interface |
| `accessibility/camera_motion`, `head_bob`, `reduce_flashes` | player, world |
| `multiplayer/*` | `Net` |

`dev/shots.tscn` photographs every screen: `godot --path . res://ui/dev/shots.tscn -- out=/tmp/shots only=main,lobby,patrol-*`.

Handbook text is in `help/content/*.txt`; the format is described at the top of `help/handbook_pages.gd`.
Figures are never typed in: they are tokens filled from `data/`.
