extends RefCounted


## A hint once covered the periscope from top to bottom, because its height was measured before its width was known.
func test_hint_is_no_taller_than_its_words() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var prompt := HintPrompt.new()
	tree.root.add_child(prompt)
	var wrong := ""
	for text: String in ["Raise a periscope for a look. Slow to under 5 knots first, so it does not leave a wake.", "Short.", "Lay points on the chart to plan a route. It shows when we would arrive, and what each leg takes from the battery."]:
		prompt._fill(text)
		prompt.show()
		for i in 4:
			await tree.process_frame
		if prompt.size.y > 160.0: wrong = "%d high for: %s" % [prompt.size.y, text]
	prompt.free()
	return wrong
