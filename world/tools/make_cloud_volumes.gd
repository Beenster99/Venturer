extends SceneTree
func conv(png: String, n: int, d: int, out: String) -> void:
	var im := Image.load_from_file(png)
	im.convert(Image.FORMAT_R8)
	var levels: Array[Image] = []
	for i in d: levels.append(im.get_region(Rect2i(0, i * n, n, n)))
	var all := levels.duplicate()
	var w := n
	var dd := d
	var cur := levels
	while w > 1 or dd > 1:
		var nd := maxi(dd / 2, 1)
		var next: Array[Image] = []
		for i in nd:
			var a := cur[mini(i * 2, dd - 1)].duplicate() as Image
			var b := cur[mini(i * 2 + 1, dd - 1)].duplicate() as Image
			var nw := maxi(w / 2, 1)
			a.resize(nw, nw, Image.INTERPOLATE_BILINEAR)
			b.resize(nw, nw, Image.INTERPOLATE_BILINEAR)
			var o := Image.create_empty(nw, nw, false, Image.FORMAT_R8)
			for y in nw:
				for x in nw: o.set_pixel(x, y, a.get_pixel(x, y).lerp(b.get_pixel(x, y), 0.5))
			next.append(o)
		all.append_array(next)
		cur = next; w = maxi(w / 2, 1); dd = nd
	var t := ImageTexture3D.new()
	print(t.create(Image.FORMAT_R8, n, n, d, true, all))
	ResourceSaver.save(t, out, ResourceSaver.FLAG_COMPRESS)
func _init() -> void:
	conv("/tmp/shape.png", 128, 64, "res://world/sky/cloud_shape.res")
	conv("/tmp/detail.png", 32, 32, "res://world/sky/cloud_detail.res")
	quit()
