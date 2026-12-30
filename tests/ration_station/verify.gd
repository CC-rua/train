extends SceneTree
var failed:=false
var scene: Node
var guide: Node
var quests: Node
var rail: Node
const STREET := "res://game/world/redwheat/scenes/redwheat_street.tscn"
const HALL := "res://game/world/redwheat/scenes/ration_courtyard.tscn"
func _initialize():
	run.call_deferred()
func check(ok,msg):
	if not ok:
		failed=true
		push_error("Ration check: "+msg)
func press(code,echo:=false):
	var e:=InputEventKey.new()
	e.keycode=code
	e.pressed=true
	e.echo=echo
	root.push_input(e,true)
	e.pressed=false
	e.echo=false
	root.push_input(e,true)
func frames(n:=12):
	for i in n: await process_frame
func capture(n: String):
	if DisplayServer.get_name()=="headless": return
	await frames(16)
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	im.save_png("res://qa/previews/ration_station/"+n+"_"+str(im.get_width())+".png")
func relocate(p: Vector2):
	scene.actor.teleport(p)
	await frames()
func run():
	guide=root.get_node("TownGuide")
	quests=root.get_node("QuestLog")
	rail=root.get_node("RailMap")
	quests.offer()
	quests.accept("grain")
	rail.set_candidate("north_torch","east_bypass")
	guide.set_target("ration")
	change_scene_to_file(STREET)
	await scene_changed
	scene=current_scene
	await frames(25)
	check(scene.street and guide.current()=="street","start on street")
	await relocate(Vector2(1120,288))
	check(scene.get_node("Buildings/RationEntrance").frame==0,"door closed from window")
	press(KEY_E)
	check(scene.street and quests.status("grain")=="active","old street objective retired")
	check(guide.current()=="street" and guide.describe_location().contains("入口"),"near window not arrived")
	press(KEY_M)
	await frames()
	check(guide.route()==["street","ration"] and scene.town_map.route_status.text.contains("剩余"),"live guide requires door")
	press(KEY_ESCAPE)
	await relocate(Vector2(1244,288))
	press(KEY_E)
	check(not scene.changing,"outside exact threshold")
	await relocate(Vector2(1269,288))
	check(scene.get_node("Buildings/RationEntrance").frame==1,"dual frame entrance")
	await capture("runtime_street_entry")
	press(KEY_E)
	await scene_changed
	scene=current_scene
	await frames(25)
	check(scene.ration and scene.scene_file_path==HALL,"real door changes scene")
	check(scene.actor.position.distance_to(Vector2(240,288))<1 and not scene.actor.sprite.flip_h,"correct entry spawn and facing")
	check(guide.current()=="ration" and guide.route()==["ration"],"actual entry updates pin")
	check(guide.neighbors("ration")==["street"],"only street actual exit")
	check(guide.neighbors("ration",true).size()==4,"planned exits retained")
	check(quests.status("grain")=="active","arrival doesn't complete quest")
	await capture("runtime_west_entry")
	press(KEY_M)
	await frames()
	check(scene.town_map.active and paused and not scene.actor.enabled and scene.town_map.route_status.text=="已到达","M real arrival")
	await capture("runtime_map")
	press(KEY_G)
	await frames()
	check(scene.world_map.active and rail.candidate_plan().km==227,"rail candidate preserved")
	press(KEY_M)
	await frames()
	press(KEY_ESCAPE)
	press(KEY_K)
	check(scene.journal.active,"K works in courtyard")
	press(KEY_ESCAPE)
	await relocate(Vector2(640,288))
	check(scene.get_node("Camera2D").position.x==640,"center view camera")
	press(KEY_H)
	await capture("runtime_main")
	quests.toggle_track("grain")
	scene.world_map.shortcut.hide()
	scene.town_map.shortcut.hide()
	scene.journal.shortcut.hide()
	scene.journal.tracker.hide()
	await capture("runtime_main_clean")
	quests.toggle_track("grain")
	scene.world_map.shortcut.show()
	scene.town_map.shortcut.show()
	scene.journal.shortcut.show()
	press(KEY_H)
	check(scene.get_node("Stock").get_child_count()==10,"9 bread rows plus sacks")
	scene.set_ration_state(1)
	check(not scene.get_node("Stock/Bread1").visible and scene.get_node("Stock/Bread4").visible and not scene.get_node("Loading/Cargo1").visible,"delay state")
	await capture("runtime_delayed")
	scene.set_ration_state(2)
	check(not scene.get_node("Staff").visible and not scene.get_node("Stock/Bread7").visible and scene.get_node("Furnishings/Shelf1").visible,"closed state")
	await capture("runtime_suspended")
	scene.set_ration_state(0)
	check(scene.get_node("Stock/Bread1").visible and scene.get_node("Staff").visible and scene.get_node("Loading/Cargo1").visible,"normal state")
	await relocate(Vector2(410,279))
	press(KEY_E)
	check(not scene.changing and scene.blocked_ration_exit()=="农业穹顶","north blocked")
	await relocate(Vector2(830,297))
	press(KEY_E)
	check(not scene.changing and scene.blocked_ration_exit()=="粮仓","south blocked")
	await relocate(Vector2(900,288))
	press(KEY_E)
	check(not scene.changing and scene.blocked_ration_exit()=="锅炉厂","east blocked")
	await relocate(Vector2(1120,288))
	scene.journal.note.hide()
	check(scene.get_node("Camera2D").position.x==960,"right camera clamp")
	await capture("runtime_east_loading")
	# Real movement against independent collision at both ends.
	Input.action_press("move_right")
	await create_timer(1.0).timeout
	Input.action_release("move_right")
	await frames()
	check(scene.actor.position.x<=1260 and scene.actor.position.x>1120,"east boundary collision")
	await relocate(Vector2(40,288))
	Input.action_press("move_left")
	await create_timer(0.6).timeout
	Input.action_release("move_left")
	await frames()
	check(scene.actor.position.x>=20 and scene.get_node("Camera2D").position.x==320,"west boundary collision")
	await relocate(Vector2(730,288))
	press(KEY_E)
	check(quests.status("grain")=="ready","real ledger objective")
	press(KEY_E)
	check(quests.status("grain")=="ready" and quests.wallet.coins==0,"no repeat reward")
	await relocate(Vector2(208,288))
	press(KEY_E,true)
	check(not scene.changing,"echo does not transition")
	press(KEY_E)
	await scene_changed
	scene=current_scene
	await frames(25)
	check(scene.street and guide.current()=="street" and scene.actor.position.distance_to(Vector2(1269,288))<1,"real return spawn")
	check(quests.status("grain")=="ready","quest state retained")
	press(KEY_M)
	await frames()
	check(guide.current()=="street" and guide.route()==["street","ration"],"return restores street pin")
	press(KEY_ESCAPE)
	print("Ration courtyard checks passed: ",not failed)
	quit(int(failed))
