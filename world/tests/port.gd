extends Node
## Pictures of a harbour film. args: place class out|home out_dir second second ...

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var port := Port.new()
	add_child(port)
	port.begin(a[0], a[1], a[2] == "home")
	for i in range(4, a.size()):
		port.show_at(float(a[i]))
		for k in 6:
			await RenderingServer.frame_post_draw
			port._time = float(a[i])
		get_viewport().get_texture().get_image().save_png(a[3].path_join("port_%s_%s_%s.png" % [a[0], a[2], a[i]]))
	get_tree().quit()
