extends RefCounted
## The men at the deck gun: they come up when it is manned, swing it onto the target, and all go below again.

var tree := Engine.get_main_loop() as SceneTree


func test_the_guns_crew_comes_up_and_goes_below() -> String:
	var gun := Node3D.new()
	tree.root.add_child(gun)
	var crew := GunCrew.new()
	crew._gun = gun
	tree.root.add_child(crew)
	var said := {"boat": {"class_id": "u_class", "heading_deg": 350.0, "depth_m": 3.5}, "contacts": [{"id": "A", "bearing_deg": 30.0}],
		"weapons": {"gun": {"manned": false, "ready": false, "target": "A"}}}
	var problems := []
	crew.step(0.1, said)
	if not crew.is_empty():
		problems.append("men stand at a gun nobody has manned")
	said.weapons.gun.manned = true
	for i in 350:
		crew.step(0.1, said)
	var up := crew._men.filter(func(man: Dictionary) -> bool: return man.up >= 1.0).size()
	if up != GunCrew.HANDS.size():
		problems.append("only %d men are up after 35 seconds" % up)
	if absf(gun.rotation.y + deg_to_rad(40.0)) > 0.02:
		problems.append("the gun points %.0f degrees off the bow, not 40 to starboard" % rad_to_deg(-gun.rotation.y))
	crew.fired(30.0)
	for i in 50:
		crew.step(0.1, said)
	said.weapons.gun.manned = false
	for i in 300:
		crew.step(0.1, said)
	if not crew.is_empty():
		problems.append("%d men are still up 30 seconds after the gun was left" % crew._men.size())
	if absf(gun.rotation.y) > 0.01:
		problems.append("the gun is not back fore and aft")
	crew.queue_free()
	gun.queue_free()
	return "; ".join(problems)
