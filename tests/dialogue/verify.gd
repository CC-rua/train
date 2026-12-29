extends SceneTree
var failed := false
func _initialize():
	run.call_deferred()

func check(ok, msg):
	if not ok:
		failed = true
		push_error(msg)

func press(code=KEY_E):
	var event
	if code:
		event = InputEventKey.new()
		event.keycode = code
	else:
		event = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	root.push_input(event,true)
	event.pressed = false
	root.push_input(event,true)

func capture(file):
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://qa/previews/dialogue/"+file+".png")

func run():
	change_scene_to_file("res://game/world/redwheat/scenes/redwheat_street.tscn")
	await scene_changed
	current_scene.prompts = false
	current_scene.actor.teleport(Vector2(1200,288))
	for i in 22: await process_frame
	check(current_scene.dialogue.ambient.visible,"ration")
	await capture("street")
	change_scene_to_file("res://game/world/redwheat/scenes/raymond_office.tscn")
	await scene_changed
	var scene = current_scene
	var ui = scene.dialogue
	var hero = scene.actor
	hero.teleport(Vector2(316,288))
	for i in 20: await process_frame
	ui.say({"text":"ambient"})
	ui.say({"text":"queued"})
	press()
	check(ui.active and not ui.prompt.visible and not ui.ambient.visible and ui.queue.is_empty(),"open")
	press(KEY_3)
	check(not hero.enabled and hero.equipment.item==-1,"weapon lock")
	press(0)
	for i in 12: await process_frame
	check(ui.prompt.visible and not scene.bar.visible,"reveal")
	await capture("raymond")
	press()
	press()
	await process_frame
	check(ui.speaker.text=="列车长" and not ui.divider.visible,"hero")
	await capture("protagonist")
	press()
	press()
	press(0)
	check(not ui.active and hero.enabled and not ui.ambient.visible,"close")
	hero.equip(4)
	var ammo_before = hero.equipment.rounds[4]
	press()
	await process_frame
	await process_frame
	check(ui.active and not hero.equipment.reticle.visible,"hide reticle")
	for i in 6: press(0)
	await process_frame
	await process_frame
	check(not ui.active and hero.equipment.reticle.visible and not hero.equipment.busy() and hero.equipment.rounds[4]==ammo_before,"click through")
	hero.equip(-1)
	var data = scene.Lines.OFFICE[0].duplicate()
	data.expression = "stern"
	data.text = "北线的巡逻车今天没有回来，岗哨也没放信号弹。\n你出城以后，先去看看那里的炉子还烧不烧。\n如果有人还在等车，就把他们一起带回来。\n第四行。"
	var alt = InputEventKey.new()
	alt.keycode = KEY_ENTER
	InputMap.action_erase_events("interact")
	InputMap.action_add_event("interact",alt)
	ui.start([data])
	press(KEY_ENTER)
	for i in 10: await process_frame
	check(ui.pages.size()==1 and ui.portrait.texture!=null and ui.cap.size.x>22,"layout")
	await capture("stress")
	press(KEY_ENTER)
	check(ui.body[0].text=="第四行。","pagination")
	press(KEY_ENTER)
	press(KEY_ENTER)
	print("Dialogue checks passed: ", not failed)
	quit(int(failed))
