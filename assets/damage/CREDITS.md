# Damage view

Everything in this folder was made for Venturer: the shaders, scripts and models, and the pictures `soot.png`, `wet_streaks.png` and `wet_orm.png`, which a script drew from noise. No outside material is used.

`spots/*.tres` are worked out from the finished rooms. Run this again after a room's pipes or benches have moved:

    godot --headless --path . -s res://assets/damage/tools/find_spots.gd -- t_class u_class v_class s_class
