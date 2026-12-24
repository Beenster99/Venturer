extends RefCounted
## The connection test page shows whatever the test says, also when parts of it are missing.


func test_a_report_can_be_thin() -> String:
	var page := ConnectionScreen.new()
	UI.add_child(page)
	page._report = {"running": false}
	page.rebuild()
	page.show_report({"running": true, "doing": "Asking"})
	var waits := page._again.disabled and page._copy.disabled and page._doing.text.begins_with("Asking. ")
	page.show_report({"running": false, "hosting": "Good.", "copy": "all", "rows": [{"name": "Router", "state": "odd"}, {}]})
	var shown := not page._again.disabled and not page._copy.disabled and page._results.get_child_count() == 4
	page.free()
	if not waits: return "nothing should be pressed while it runs"
	return "" if shown else "the sentence, the heading and both rows should be there"
