extends Node
## Opens one scene and takes a picture of it. args: scene, file, frames, seconds to run ahead
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var s: Node = load(a[0]).instantiate()
	add_child(s)
	if a.size() > 3:
		s._process(float(a[3]))
	for i in int(a[2]):
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(a[1])
	get_tree().quit()
