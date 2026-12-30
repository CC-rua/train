extends SceneTree
var failed := false
var log_node: Node
var scene: Node

func _initialize():
	run.call_deferred()

func check(ok, msg):
	if not ok:
		failed = true
		push_error("Quest check: "+msg)

func press(code):
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	root.push_input(e,true)
	e.pressed = false
	root.push_input(e,true)

func click(point: Vector2):
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = point
	e.pressed = true
	root.push_input(e,true)
	e.pressed = false
	root.push_input(e,true)

func wait_frames(number := 8):
	for i in number: await process_frame

func capture(name_: String):
	if DisplayServer.get_name()=="headless": return
	await wait_frames(15)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png("res://qa/previews/quest_ui/"+name_+"_"+str(img.get_width())+".png")

func go(path: String):
	change_scene_to_file(path)
	await scene_changed
	scene = current_scene
	await wait_frames(25)

func travel():
	press(KEY_TAB)
	await scene_changed
	scene = current_scene
	await wait_frames(25)

func talk():
	scene.actor.teleport(Vector2(316,288))
	await wait_frames(10)
	press(KEY_E)
	check(scene.dialogue.active,"Raymond dialogue starts")
	for i in 6:
		if scene.dialogue.active: press(KEY_E)
		await process_frame
	check(not scene.dialogue.active,"Raymond dialogue closes")

func run():
	log_node = root.get_node("QuestLog")
	check(log_node.test_mode,"test save isolation")
	await go("res://game/world/redwheat/scenes/redwheat_street.tscn")
	press(KEY_K)
	await wait_frames()
	check(scene.journal.active and paused and not scene.actor.enabled,"open and pause")
	await capture("empty")
	press(KEY_ESCAPE)
	check(not paused and scene.actor.enabled,"escape unpauses")
	await travel()
	await talk()
	check(log_node.offered and log_node.status("north")=="available","offer")
	press(KEY_K)
	await wait_frames()
	await capture("available")
	press(KEY_T)
	check(log_node.status("north")=="active" and log_node.progress("north")==1 and log_node.tracked=="north","accept & track")
	await capture("office_tracked")
	press(KEY_T)
	check(log_node.tracked=="","untrack")
	press(KEY_T)
	press(KEY_DOWN)
	check(log_node.selected=="grain","keyboard selection")
	await capture("ordinary")
	press(KEY_T)
	check(log_node.status("grain")=="active","accept second")
	press(KEY_DOWN)
	check(log_node.selected=="boiler","third")
	await capture("no_map")
	press(KEY_T)
	# Mouse selects north using logical pixel coordinates.
	click(Vector2(140,133))
	await wait_frames()
	check(log_node.selected=="north","mouse selection")
	press(KEY_T)
	check(log_node.tracked=="north","track north")
	var before: Vector2 = scene.actor.position
	Input.action_press("move_right")
	await wait_frames(10)
	Input.action_release("move_right")
	check(scene.actor.position==before and not scene.bar.visible and not scene.actor.equipment.reticle.visible,"modal input lock")
	press(KEY_ESCAPE)
	check(scene.journal.tracker.visible,"tracker after close")
	press(KEY_K)
	check(log_node.selected=="north","remember selection")
	click(Vector2(510,321))
	await wait_frames()
	check(not paused and not scene.journal.active,"mouse close")
	await travel()
	check(log_node.progress("north")==1 and log_node.tracked=="north","scene transition persistence")
	press(KEY_K)
	await capture("snow_tracked")
	press(KEY_ESCAPE)
	check(not log_node.report("north_search"),"cannot skip objectives")
	scene.actor.teleport(Vector2(940,288))
	await wait_frames()
	press(KEY_E)
	check(log_node.status("boiler")=="ready","boiler objective")
	scene.actor.teleport(Vector2(1120,288))
	await wait_frames()
	press(KEY_E)
	check(log_node.status("grain")=="active","window not ledger")
	scene.actor.teleport(Vector2(1269,288))
	await wait_frames()
	press(KEY_E)
	await scene_changed
	scene=current_scene
	await wait_frames(25)
	check(scene.ration,"actual courtyard")
	scene.actor.teleport(Vector2(730,288))
	await wait_frames()
	press(KEY_E)
	check(log_node.status("grain")=="ready","grain objective at real ledger")
	scene.actor.teleport(Vector2(208,288))
	await wait_frames()
	press(KEY_E)
	await scene_changed
	scene=current_scene
	await wait_frames(25)
	check(scene.street,"return to street")
	scene.actor.teleport(Vector2(1720,288))
	await wait_frames()
	check(log_node.progress("north")==2,"north arrival")
	scene.actor.teleport(Vector2(1850,288))
	await wait_frames()
	press(KEY_E)
	check(log_node.status("north")=="ready","north search")
	press(KEY_K)
	await capture("ready")
	press(KEY_ESCAPE)
	await travel()
	await talk()
	check(log_node.status("north")=="closed" and log_node.status("grain")=="closed" and log_node.status("boiler")=="closed","deliver all")
	check(log_node.wallet.coins==150 and log_node.wallet.ration==3,"reward exactly once")
	check(log_node.deliver().is_empty() and log_node.wallet.coins==150,"no duplicate reward")
	var save_path := "user://quest_log_qa_%d.cfg" % Time.get_ticks_usec()
	check(log_node.save_to(save_path)==OK,"save progress to isolated QA file")
	var restored = load("res://game/systems/quest/scripts/quest_log.gd").new()
	restored.restore(save_path)
	check(restored.status("north")=="closed" and restored.wallet.coins==150 and restored.wallet.ration==3 and restored.selected=="north","restore save round trip")
	check(restored.deliver().is_empty(),"restored rewards cannot be repeated")
	restored.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	press(KEY_K)
	await capture("closed")
	# Stress rendering: longer name, three-plus objectives/rewards and no stale map.
	var data: Dictionary = log_node.definition("boiler").duplicate(true)
	data.id = "qa_long"
	data.title = "供暖管线全面检修与维护"
	data.objectives.append(["检查其他阀门","check_other"])
	data.objectives.append(["返回记录处","return"])
	data.rewards.append(["ration",1,"配给券"])
	data.rewards.append(["coins",2,"联邦币"])
	check(scene.journal.get_pages(data)==2,"multi-page detail")
	scene.journal.pages = Control.new()
	scene.journal.place(scene.journal.root_ui,scene.journal.pages,Rect2(0,0,640,360))
	scene.journal.tex(scene.journal.pages,"dispatch",Rect2(241,29,324,273))
	scene.journal.draw_detail(data)
	await capture("long")
	scene.journal.detail_page = 1
	scene.journal.pages = Control.new()
	scene.journal.place(scene.journal.root_ui,scene.journal.pages,Rect2(0,0,640,360))
	scene.journal.tex(scene.journal.pages,"dispatch",Rect2(241,29,324,273))
	scene.journal.draw_detail(data)
	await capture("long_page2")
	press(KEY_ESCAPE)
	print("Quest checks passed: ",not failed)
	quit(int(failed))
