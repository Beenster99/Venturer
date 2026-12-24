# The teaser

`teaser.tscn` films the game itself, one picture at a time, at exactly 24 a second however slow the computer is.

    godot --path . --fixed-fps 24 --resolution 960x402 res://tools/teaser/teaser.tscn -- <folder> <shots> [--size=3840x1608] [--stills]

- Sea shots: passing, diving, periscope, torpedo, hit, hunter, charges, raider, moonlight.
- Shots aboard, in a real patrol with the crew at their posts: control, listening, firing, shaken, burning, flooding.
- `--stills` keeps one picture in twelve on High, for choosing camera places.
