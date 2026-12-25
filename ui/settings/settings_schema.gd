class_name SettingsSchema
extends RefCounted
## Every setting the game offers, in the order the settings screen shows them.
##
## Rows are plain dictionaries so other areas can read them. Fields:
##   key      "page/name", the id used by Settings.get_value()
##   type     "choice", "slider", "toggle", "text", "device", "bindings", "action", "meter"
##   label    what the row is called
##   help     what it does, shown beside the list
##   default  value on a fresh install
##   options  [[value, label], ...] for "choice"
##   min/max/step/format   for "slider" ("percent", "degrees", "times", "number", "seconds")
##   shared   true when the host sets it for the whole crew
##   needs    [key, value] row is greyed out unless that setting has that value
##   cost     graphics rows only: "low", "medium", "high" effect on frame rate

const PAGES := [
	{"id": "graphics", "title": "Graphics", "summary": "Picture quality, window and frame rate"},
	{"id": "sound", "title": "Sound", "summary": "Volumes, output device and night listening"},
	{"id": "gameplay", "title": "Gameplay", "summary": "Difficulty, aids, units and hints"},
	{"id": "controls", "title": "Controls", "summary": "Keyboard, mouse and controller"},
	{"id": "accessibility", "title": "Accessibility", "summary": "Reading, colour, sound cues and motion"},
	{"id": "multiplayer", "title": "Multiplayer", "summary": "Your name, voice and who can join"},
	{"id": "debug", "title": "Debug", "summary": "Shortcuts for testing"},
]

const QUALITY := [["low", "Low"], ["medium", "Medium"], ["high", "High"], ["ultra", "Ultra"]]
const OFF_QUALITY := [["off", "Off"], ["low", "Low"], ["medium", "Medium"], ["high", "High"]]

## What each quality preset sets. Changing any of these by hand turns the preset to "custom".
const PRESETS := {
	"low": {
		"graphics/upscaling": "fsr1", "graphics/render_scale": 0.77, "graphics/antialiasing": "fxaa",
		"graphics/textures": "low", "graphics/shadows": "low", "graphics/lighting": "off",
		"graphics/reflections": "off", "graphics/fog": "low", "graphics/water": "low",
		"graphics/detail": "low", "graphics/bloom": true,
	},
	"medium": {
		"graphics/upscaling": "fsr2", "graphics/render_scale": 0.77, "graphics/antialiasing": "smaa",
		"graphics/textures": "medium", "graphics/shadows": "medium", "graphics/lighting": "low",
		"graphics/reflections": "low", "graphics/fog": "medium", "graphics/water": "medium",
		"graphics/detail": "medium", "graphics/bloom": true,
	},
	"high": {
		"graphics/upscaling": "off", "graphics/render_scale": 1.0, "graphics/antialiasing": "taa",
		"graphics/textures": "high", "graphics/shadows": "high", "graphics/lighting": "medium",
		"graphics/reflections": "medium", "graphics/fog": "high", "graphics/water": "high",
		"graphics/detail": "high", "graphics/bloom": true,
	},
	"ultra": {
		"graphics/upscaling": "off", "graphics/render_scale": 1.0, "graphics/antialiasing": "msaa4",
		"graphics/textures": "ultra", "graphics/shadows": "ultra", "graphics/lighting": "high",
		"graphics/reflections": "high", "graphics/fog": "ultra", "graphics/water": "ultra",
		"graphics/detail": "ultra", "graphics/bloom": true,
	},
}

const ROWS := [
	# --- Graphics -------------------------------------------------------------------------------
	{"section": "Quality", "key": "graphics/automatic", "type": "toggle", "label": "Automatic quality", "default": true,
		"help": "The game picks a quality for your graphics card, then measures how smoothly it runs on your first patrol and lowers it if it has to. Changing the quality yourself turns this off."},
	{"key": "graphics/preset", "type": "choice", "label": "Quality preset", "default": "high",
		"options": [["low", "Low"], ["medium", "Medium"], ["high", "High"], ["ultra", "Ultra"], ["custom", "Custom"]],
		"help": "Sets the picture options below in one go. Changing any of them yourself turns this to Custom."},
	{"key": "graphics/measure", "type": "action", "label": "Measure this computer", "action": "measure_graphics",
		"button": "Measure again",
		"help": "Turns automatic quality on and starts afresh. It measures for a few seconds when you are next in one of the boat’s rooms, and again when you look at the sea."},
	{"key": "graphics/report", "type": "action", "label": "Graphics report", "action": "graphics_report",
		"button": "Show the file",
		"help": "A small text file with your graphics card, these settings and the speeds measured. Send it to us if the game runs badly. It holds no names and no folders."},
	{"section": "Display", "key": "graphics/window_mode", "type": "choice", "label": "Window mode", "default": "borderless",
		"options": [["windowed", "Windowed"], ["borderless", "Borderless full screen"], ["fullscreen", "Exclusive full screen"]],
		"help": "Borderless switches between programs quickly. Exclusive can give slightly steadier frame times."},
	{"key": "graphics/monitor", "type": "choice", "label": "Display", "default": 0, "options": "monitors",
		"help": "Which screen the game opens on."},
	{"key": "graphics/resolution", "type": "choice", "label": "Resolution", "default": "native", "options": "resolutions",
		"help": "In a window this sets the window's size. In full screen the sea and boat are drawn at this size and fitted to your screen, while text stays sharp."},
	{"key": "graphics/vsync", "type": "choice", "label": "Vertical sync", "default": "on",
		"options": [["off", "Off"], ["on", "On"], ["adaptive", "Adaptive"], ["fast", "Fast"]],
		"help": "Stops the picture tearing. Adaptive switches it off when the frame rate drops. Fast keeps controls quick but works the graphics card harder."},
	{"key": "graphics/frame_limit", "type": "choice", "label": "Frame rate limit", "default": 0,
		"options": [[30, "30"], [60, "60"], [90, "90"], [120, "120"], [144, "144"], [165, "165"], [240, "240"], [0, "No limit"]],
		"help": "A limit keeps the computer cooler and quieter. The game's pace suits 60 well."},
	{"key": "graphics/show_fps", "type": "toggle", "label": "Show frame rate", "default": false,
		"help": "Shows frames per second in the top corner."},
	{"section": "Picture", "key": "graphics/fov", "type": "slider", "label": "Field of view", "default": 75, "min": 60, "max": 100, "step": 1, "format": "degrees",
		"help": "How wide you see when walking around the boat. The periscope and binoculars keep their own real fields of view."},
	{"key": "graphics/brightness", "type": "slider", "label": "Brightness", "default": 1.0, "min": 0.6, "max": 1.6, "step": 0.05, "format": "percent",
		"help": "Raise this until the darkest bar in the picture is just visible. Red-lit rooms at night are meant to be dim."},
	{"key": "graphics/contrast", "type": "slider", "label": "Contrast", "default": 1.0, "min": 0.8, "max": 1.3, "step": 0.05, "format": "percent",
		"help": "The difference between light and dark."},
	{"section": "Detail", "key": "graphics/upscaling", "type": "choice", "label": "Upscaling", "default": "off", "cost": "high",
		"options": [["off", "Off"], ["fsr1", "FSR 1 (fast)"], ["fsr2", "FSR 2 (sharper)"]],
		"help": "Draws the scene smaller and rebuilds it at full size, for a large gain in frame rate. FSR 2 also smooths edges, in place of the anti-aliasing option."},
	{"key": "graphics/render_scale", "type": "slider", "label": "Render scale", "default": 1.0, "min": 0.5, "max": 1.0, "step": 0.01, "format": "percent", "cost": "high",
		"help": "The size the scene is drawn at before it is fitted to the screen. Text and menus are not affected."},
	{"key": "graphics/antialiasing", "type": "choice", "label": "Anti-aliasing", "default": "taa", "cost": "medium",
		"options": [["off", "Off"], ["fxaa", "FXAA"], ["smaa", "SMAA"], ["taa", "TAA"], ["msaa2", "MSAA 2x"], ["msaa4", "MSAA 4x"]],
		"help": "Smooths jagged edges, such as rigging against the sky. TAA is the steadiest on fine pipework. MSAA is the sharpest and the slowest."},
	{"key": "graphics/textures", "type": "choice", "label": "Textures", "default": "high", "options": QUALITY, "cost": "low",
		"help": "Sharpness of paint, plating and gauge faces, especially at an angle."},
	{"key": "graphics/shadows", "type": "choice", "label": "Shadows", "default": "high", "options": QUALITY, "cost": "medium",
		"help": "Size and softness of shadows from lamps and the sun."},
	{"key": "graphics/lighting", "type": "choice", "label": "Ambient lighting", "default": "medium", "options": OFF_QUALITY, "cost": "medium",
		"help": "Darkens corners and carries light between nearby surfaces. This adds most to the look of the boat's interior."},
	{"key": "graphics/reflections", "type": "choice", "label": "Reflections", "default": "medium", "options": OFF_QUALITY, "cost": "medium",
		"help": "Reflections on brass, glass and wet surfaces."},
	{"key": "graphics/fog", "type": "choice", "label": "Mist and haze", "default": "high", "options": QUALITY, "cost": "medium",
		"help": "Quality of sea mist, breath-heavy air and light beams. It changes the look only. How far you can see is set by the weather and is the same for everyone."},
	{"key": "graphics/water", "type": "choice", "label": "Sea", "default": "high", "options": QUALITY, "cost": "high",
		"help": "Detail of waves, foam and spray. The size of the waves comes from the weather, whatever you choose here. Applies from the next patrol."},
	{"key": "graphics/detail", "type": "choice", "label": "Model detail", "default": "high", "options": QUALITY, "cost": "low",
		"help": "How far away ships and fittings keep their full detail. Applies from the next patrol."},
	{"key": "graphics/bloom", "type": "toggle", "label": "Glow", "default": true, "cost": "low",
		"help": "A soft glow around lamps, searchlights and gun flashes."},

	# --- Sound ----------------------------------------------------------------------------------
	{"section": "Volume", "key": "sound/master", "type": "slider", "label": "Master", "default": 0.9, "min": 0.0, "max": 1.0, "step": 0.01, "format": "percent",
		"help": "Overall volume."},
	{"key": "sound/hydrophone", "type": "slider", "label": "Hydrophone", "default": 0.9, "min": 0.0, "max": 1.0, "step": 0.01, "format": "percent",
		"help": "What you hear in the operator's headphones. Keep this clear of the others, because it is how you find ships."},
	{"key": "sound/engines", "type": "slider", "label": "Engines and machinery", "default": 0.8, "min": 0.0, "max": 1.0, "step": 0.01, "format": "percent",
		"help": "Diesels, motors, pumps and fans aboard your own boat."},
	{"key": "sound/voices", "type": "slider", "label": "Crew voices", "default": 1.0, "min": 0.0, "max": 1.0, "step": 0.01, "format": "percent",
		"help": "Reports and replies from the sailors aboard. Your friends' voice chat has its own volume under Multiplayer."},
	{"key": "sound/effects", "type": "slider", "label": "Effects", "default": 0.9, "min": 0.0, "max": 1.0, "step": 0.01, "format": "percent",
		"help": "Valves, switches, the hull, torpedoes, gunfire and depth charges."},
	{"key": "sound/music", "type": "slider", "label": "Music", "default": 0.6, "min": 0.0, "max": 1.0, "step": 0.01, "format": "percent",
		"help": "Music in the menus and on passage. It fades out when anyone is listening on the hydrophone."},
	{"key": "sound/interface", "type": "slider", "label": "Menus and hints", "default": 0.7, "min": 0.0, "max": 1.0, "step": 0.01, "format": "percent",
		"help": "Clicks, page turns and hint chimes."},
	{"section": "Listening", "key": "sound/output_device", "type": "device", "label": "Output device", "default": "Default", "options": "output_devices",
		"help": "Headphones are best. Hydrophone bearings are easier to judge in stereo."},
	{"key": "sound/night_mode", "type": "toggle", "label": "Night mode", "default": false,
		"help": "Quietens explosions and lifts faint sounds, for playing late without waking the house."},
	{"key": "sound/background_mute", "type": "toggle", "label": "Mute when in the background", "default": false,
		"help": "Silences the game while you are using another program."},

	# --- Gameplay -------------------------------------------------------------------------------
	{"section": "Set by the host for the whole crew", "key": "gameplay/difficulty", "type": "choice", "label": "Difficulty", "default": "normal", "shared": true,
		"options": [["calm", "Calm"], ["normal", "Standard"], ["hard", "Demanding"]],
		"help": "How sharp the enemy's ears are, how long they keep searching and how much punishment the boat takes. On Calm the situation sheet also has buttons for the common orders. Standard is meant to be fair to a crew who are learning."},
	{"key": "gameplay/navigation_aids", "type": "choice", "label": "Navigation aids", "default": "full", "shared": true,
		"options": [["full", "Full"], ["position", "Position only"]],
		"help": "Full shows your position, arrival times and the battery and fuel each leg will use. Position only leaves the sums to you."},
	{"key": "gameplay/firing_aids", "type": "choice", "label": "Firing aids", "default": "full", "shared": true,
		"options": [["full", "Full"], ["reduced", "Reduced"], ["off", "Off"]],
		"help": "The torpedo board can show the firing angle, how good the figures are and the chance of a hit. Reduced shows only the angle. Off leaves you the dials on the calculator."},
	{"key": "gameplay/crew_help", "type": "choice", "label": "Help from the crew", "default": "balanced", "shared": true,
		"options": [["full", "Do most jobs"], ["balanced", "Cover empty stations"], ["minimal", "Only on orders"]],
		"help": "How much the sailors do without being asked. On Only on orders they leave leaks and pumps to you, and a long hunt is much more dangerous. They always stand in for a player who drops out."},
	{"key": "gameplay/max_time_rate", "type": "choice", "label": "Fastest time multiplier", "default": 60, "shared": true,
		"options": [[5, "5 times"], [15, "15 times"], [30, "30 times"], [60, "60 times"]],
		"help": "The highest speed the crew can agree to on passage. Time always runs normally during an engagement."},
	{"section": "Yours alone", "key": "gameplay/harbour_films", "type": "toggle", "label": "Harbour and passage films", "default": true,
		"help": "Shows the boat leaving harbour, coming home, and her passage across the chart in between. You can skip any of them, and nobody else waits for you."},
	{"key": "gameplay/units", "type": "choice", "label": "Units", "default": "naval",
		"options": [["naval", "Feet and yards"], ["metric", "Metres"]],
		"help": "Units in the handbook, hints and reports. Gauges aboard keep their real wartime markings in feet."},
	{"key": "gameplay/hint_level", "type": "choice", "label": "On-screen hints", "default": "full",
		"options": [["full", "Full"], ["reduced", "Reduced"], ["off", "Off"]],
		"help": "Full suggests the next step in each job. Reduced keeps warnings and control names. Suggestions fade once you have done a job a few times."},
	{"key": "gameplay/control_labels", "type": "toggle", "label": "Name controls as you look at them", "default": true,
		"help": "Shows what a valve, wheel or switch is and the button that works it."},
	{"key": "gameplay/contact_reports", "type": "toggle", "label": "Newest contact on screen", "default": true,
		"help": "Shows the latest bearing in the corner while you hold a contact. The contact log has the rest."},
	{"key": "gameplay/clock_24h", "type": "toggle", "label": "24-hour clock", "default": true,
		"help": "Naval time, such as 0214. Turn it off for 2:14 am."},
	{"key": "gameplay/reset_hints", "type": "action", "label": "Learned hints", "action": "reset_hints", "button": "Show them all again",
		"help": "Brings back suggestions that have faded because you have done the job before."},

	# --- Controls -------------------------------------------------------------------------------
	{"section": "Mouse", "key": "controls/mouse_sensitivity", "type": "slider", "label": "Mouse sensitivity", "default": 1.0, "min": 0.1, "max": 3.0, "step": 0.05, "format": "times",
		"help": "How far you turn when you move the mouse."},
	{"key": "controls/optics_sensitivity", "type": "slider", "label": "Periscope sensitivity", "default": 0.6, "min": 0.1, "max": 2.0, "step": 0.05, "format": "times",
		"help": "Sensitivity while your eye is at the periscope, for both mouse and controller."},
	{"key": "controls/invert_y", "type": "toggle", "label": "Invert mouse up and down", "default": false,
		"help": "Moving the mouse forward looks down."},
	{"section": "Controller", "key": "controls/stick_sensitivity", "type": "slider", "label": "Stick sensitivity", "default": 1.0, "min": 0.2, "max": 3.0, "step": 0.05, "format": "times",
		"help": "How fast you turn with the right stick."},
	{"key": "controls/stick_deadzone", "type": "slider", "label": "Stick dead zone", "default": 0.18, "min": 0.05, "max": 0.5, "step": 0.01, "format": "percent",
		"help": "Raise this if the view drifts when you are not touching the stick."},
	{"key": "controls/invert_y_stick", "type": "toggle", "label": "Invert stick up and down", "default": false,
		"help": "Pushing the stick forward looks down."},
	{"key": "controls/vibration", "type": "slider", "label": "Vibration", "default": 0.7, "min": 0.0, "max": 1.0, "step": 0.05, "format": "percent",
		"help": "Controller vibration from depth charges, gunfire and heavy valves."},
	{"key": "controls/button_labels", "type": "choice", "label": "Button names", "default": "auto",
		"options": [["auto", "Match my controller"], ["xbox", "Xbox"], ["playstation", "PlayStation"], ["keyboard", "Always keyboard"]],
		"help": "Which button names hints and menus show."},
	{"section": "Hold or toggle", "key": "controls/crouch_mode", "type": "choice", "label": "Crouch", "default": "toggle",
		"options": [["hold", "Hold"], ["toggle", "Toggle"]], "help": "Hold the button to stay down, or press once to go down and again to stand."},
	{"key": "controls/lean_mode", "type": "choice", "label": "Lean", "default": "hold",
		"options": [["hold", "Hold"], ["toggle", "Toggle"]], "help": "Leaning lets you see past a shipmate at the next station."},
	{"key": "controls/interact_mode", "type": "choice", "label": "Wheels and valves", "default": "hold",
		"options": [["hold", "Hold and turn"], ["toggle", "Press to take hold, press to let go"]],
		"help": "Choose the second if holding a button for long is uncomfortable."},
	{"key": "controls/zoom_mode", "type": "choice", "label": "Look closer", "default": "hold",
		"options": [["hold", "Hold"], ["toggle", "Toggle"]], "help": "Looking closer while you walk about. The periscope always changes power with one press."},
	{"key": "controls/talk_mode", "type": "choice", "label": "Push to talk", "default": "hold",
		"options": [["hold", "Hold while talking"], ["toggle", "Press to start, press to stop"]], "help": "How the talk button works when the microphone is set to push to talk."},
	{"section": "Bindings", "key": "controls/bindings", "type": "bindings", "label": "Buttons and keys",
		"help": "Choose a box, then press the key or button you want. Escape cancels, and Delete clears it."},

	# --- Accessibility --------------------------------------------------------------------------
	{"section": "Reading", "key": "accessibility/text_size", "type": "slider", "label": "Text size", "default": 1.0, "min": 0.85, "max": 1.5, "step": 0.05, "format": "percent",
		"help": "Size of all text in menus, hints, the handbook and subtitles."},
	{"key": "accessibility/plain_text", "type": "toggle", "label": "Plain lettering", "default": false,
		"help": "Replaces typewriter and book lettering with one clear typeface."},
	{"key": "accessibility/high_contrast", "type": "toggle", "label": "High contrast menus", "default": false,
		"help": "Solid backgrounds, brighter text and a stronger outline on the selected item."},
	{"section": "Subtitles", "key": "accessibility/subtitles", "type": "toggle", "label": "Subtitles", "default": true,
		"help": "Shows what the crew say."},
	{"key": "accessibility/subtitle_size", "type": "slider", "label": "Subtitle size", "default": 1.0, "min": 0.8, "max": 2.0, "step": 0.1, "format": "percent", "needs": ["accessibility/subtitles", true],
		"help": "Size of subtitles, on top of the text size above."},
	{"key": "accessibility/subtitle_background", "type": "slider", "label": "Subtitle background", "default": 0.6, "min": 0.0, "max": 1.0, "step": 0.05, "format": "percent", "needs": ["accessibility/subtitles", true],
		"help": "How dark the panel behind subtitles is."},
	{"key": "accessibility/speaker_names", "type": "toggle", "label": "Speaker names", "default": true, "needs": ["accessibility/subtitles", true],
		"help": "Puts the name of the station before each line."},
	{"key": "accessibility/idle_talk", "type": "toggle", "label": "Talk among the crew", "default": true, "needs": ["accessibility/subtitles", true],
		"help": "Also shows what the sailors say to each other. It never carries news of the patrol."},
	{"section": "Colour and sound", "key": "accessibility/colour_mode", "type": "choice", "label": "Colour vision", "default": "off",
		"options": [["off", "Standard colours"], ["protan", "Red-weak"], ["deutan", "Green-weak"], ["tritan", "Blue-weak"]],
		"help": "Changes warning and status colours, and shifts the whole picture so that hard-to-tell colours separate."},
	{"key": "accessibility/colour_strength", "type": "slider", "label": "Colour shift", "default": 0.6, "min": 0.0, "max": 1.0, "step": 0.05, "format": "percent",
		"needs_not": ["accessibility/colour_mode", "off"],
		"help": "How strongly the picture is shifted. At zero only menus and warnings change."},
	{"key": "accessibility/sound_cues", "type": "toggle", "label": "Show important sounds", "default": false,
		"help": "Marks the direction and type of important sounds at the edge of the screen, such as asdic, splashes and leaks. It shows only what you could hear."},
	{"section": "Motion", "key": "accessibility/camera_motion", "type": "slider", "label": "Boat movement", "default": 1.0, "min": 0.0, "max": 1.0, "step": 0.05, "format": "percent",
		"help": "How much the view tilts with the boat and shakes with explosions. Zero keeps the view steady."},
	{"key": "accessibility/head_bob", "type": "toggle", "label": "Walking movement", "default": true,
		"help": "The view rises and falls slightly as you walk."},
	{"key": "accessibility/reduce_flashes", "type": "toggle", "label": "Reduce flashes", "default": false,
		"help": "Softens gun flashes, explosions and flickering lamps."},

	# --- Multiplayer ----------------------------------------------------------------------------
	{"section": "You", "key": "multiplayer/player_name", "type": "text", "label": "Your name", "default": "", "max_length": 20,
		"help": "What your crew sees. The boat's log uses it too."},
	{"section": "Voice", "key": "multiplayer/voice_chat", "type": "toggle", "label": "Voice chat", "default": true,
		"help": "Talk to your crew without another program. You hear each other wherever you are in the boat."},
	{"key": "multiplayer/voice_mode", "type": "choice", "label": "Microphone", "default": "push_to_talk", "needs": ["multiplayer/voice_chat", true],
		"options": [["push_to_talk", "Push to talk"], ["open", "Open microphone"]],
		"help": "With an open microphone, your voice is sent whenever it is louder than the level below."},
	{"key": "multiplayer/voice_input_device", "type": "device", "label": "Input device", "default": "Default", "options": "input_devices", "needs": ["multiplayer/voice_chat", true],
		"help": "The microphone to use."},
	{"key": "multiplayer/voice_threshold", "type": "slider", "label": "Open microphone level", "default": 0.36, "min": 0.0, "max": 1.0, "step": 0.01, "format": "percent", "needs": ["multiplayer/voice_mode", "open"],
		"help": "Raise this until room noise no longer sends. The bar below shows your microphone now."},
	{"key": "multiplayer/voice_meter", "type": "meter", "label": "Microphone now", "needs": ["multiplayer/voice_chat", true],
		"help": "Speak normally. The bar should pass the mark when you talk and stay below it when you do not."},
	{"key": "multiplayer/voice_volume", "type": "slider", "label": "Voice chat volume", "default": 1.0, "min": 0.0, "max": 1.0, "step": 0.01, "format": "percent", "needs": ["multiplayer/voice_chat", true],
		"help": "Volume of all your crew together. Each player also has their own volume in the crew list."},
	{"section": "When you host", "key": "multiplayer/join_policy", "type": "choice", "label": "Who can join", "default": "code", "shared": true,
		"options": [["code", "Anyone with the code"], ["ask", "Ask me each time"], ["closed", "Nobody new"]],
		"help": "Nobody new still lets someone who dropped out come back."},
	{"key": "multiplayer/host_port", "type": "number", "label": "Port for hosting", "default": 24642, "min": 1024, "max": 65499,
		"help": "Your router sends friends to the game through this port. The game asks the router to open it. If the lobby says that failed, open this port (UDP) in your router’s settings."},
	{"key": "multiplayer/show_ping", "type": "toggle", "label": "Show connection quality", "default": true,
		"help": "Shows each player's delay in the crew list."},

	# --- Debug ----------------------------------------------------------------------------------
	{"section": "Campaign", "key": "debug/highest_level", "type": "toggle", "label": "Highest level", "default": false,
		"help": "For testing. A campaign you host goes straight to the highest standing with the flotilla and a fully trained crew, with every refit and boat that they open. A new campaign starts that way. For one you have already begun, the game asks first when you open it in port, because it cannot be taken back in that save."},
	{"key": "debug/any_date", "type": "toggle", "label": "Every boat and refit from the start", "default": true, "needs": ["debug/highest_level", true],
		"help": "Boats and refits can be had before the date they really arrived. With this off, a campaign that starts in 1940 still has to wait for most of them."},
	{"key": "debug/ask_for", "type": "toggle", "label": "Choose the staff’s requests", "default": false,
		"help": "On the campaign’s chart, the host can have the staff ask for a landing, a reconnaissance and so on for the area shown, at once. That save is then marked as one the debug menu has touched."},
]


static func rows_for(page: String) -> Array:
	var out: Array = []
	for row: Dictionary in ROWS:
		if (row.key as String).begins_with(page + "/"):
			out.append(row)
	return out


static func row(key: String) -> Dictionary:
	for r: Dictionary in ROWS:
		if r.key == key:
			return r
	return {}
