extends SceneTree
var failed:=false
var guide: Node
var scene: Node

func _initialize():
	run.call_deferred()

func check(ok,msg):
	if not ok:
		failed=true
		push_error("Town map check: "+msg)

func press(key):
	var e:=InputEventKey.new()
	e.keycode=key
	e.pressed=true
	root.push_input(e,true)
	e.pressed=false
	root.push_input(e,true)

func click(p: Vector2):
	var motion:=InputEventMouseMotion.new()
	motion.position=p
	motion.global_position=p
	root.push_input(motion,true)
	var e:=InputEventMouseButton.new()
	e.position=p
	e.global_position=p
	e.button_index=MOUSE_BUTTON_LEFT
	e.button_mask=MOUSE_BUTTON_MASK_LEFT
	e.pressed=true
	root.push_input(e,true)
	e.button_mask=0
	e.pressed=false
	root.push_input(e,true)

func wait_frames(n:=10):
	for i in n:await process_frame

func capture(name_: String):
	if DisplayServer.get_name()=="headless":return
	await wait_frames(12)
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	im.save_png("res://qa/previews/town_map/"+name_+"_"+str(im.get_width())+".png")

func load_scene(path: String):
	change_scene_to_file(path)
	await scene_changed
	scene=current_scene
	await wait_frames(25)

func select_place(id: String):
	var canvas: Control=scene.town_map.map_canvas
	click(canvas.global_position+canvas.logical_to_local(guide.anchor(id)))

func run():
	guide=root.get_node("TownGuide")
	check(guide.places.size()==9 and guide.edges.size()==9,"exact source topology")
	check(guide.find_route("street","office")==["street","office"],"live street office")
	check(guide.find_route("street","ration")==["street","ration"],"live street door")
	check(guide.find_route("street","yard").is_empty(),"no unbuilt routing")
	check(guide.find_route("street","manor",true).is_empty(),"estate gated")
	check(guide.find_route("street","yard",true)==["street","ration","silos","yard"],"planning tie order")
	guide.set_blocked("street_ration",true,true)
	check(guide.find_route("street","yard",true)==["street","housing","silos","yard"],"planning detour")
	check(guide.find_route("street","ration")==["street","ration"],"simulation not live")
	guide.set_blocked("street_ration",false,true)
	guide.enter_scene("res://unrecognized.tscn")
	check(guide.current()=="" and guide.describe_location()=="位置待确认","unknown not street")
	await load_scene("res://game/world/redwheat/scenes/redwheat_street.tscn")
	check(guide.scene_id=="street" and guide.current()=="street","actual street entry")
	var rail: Node=root.get_node("RailMap")
	rail.set_candidate("north_torch","east_bypass")
	press(KEY_M)
	await wait_frames()
	check(scene.town_map.active and paused and not scene.actor.enabled and not scene.bar.visible,"M opens and pauses")
	check(scene.town_map.adjacent_ids==["office","ration"],"only actual adjacent")
	await capture("street_live")
	var before: Vector2=scene.actor.position
	Input.action_press("move_right")
	press(KEY_K)
	await wait_frames()
	Input.action_release("move_right")
	check(scene.actor.position==before and not scene.journal.active,"modal input blocked")
	select_place("yard")
	await wait_frames()
	check(guide.target()=="yard" and guide.route().is_empty() and guide.current()=="street","planned site cannot route")
	await capture("yard_unavailable")
	select_place("manor")
	await wait_frames()
	check(guide.target()=="manor" and scene.town_map.route_reason.text=="需庄园通行许可","estate locked")
	await capture("estate_locked")
	click(Vector2(550,319))
	await wait_frames()
	check(scene.town_map.planning,"planning mode")
	select_place("yard")
	await wait_frames()
	check(guide.route(true)==["street","ration","silos","yard"] and guide.target()=="manor","planning isolated")
	await capture("yard_planning")
	click(Vector2(594,319))
	await wait_frames()
	check(guide.route(true)==["street","housing","silos","yard"],"road block preview")
	await capture("road_interrupted")
	click(Vector2(594,319))
	click(Vector2(520,319))
	await wait_frames()
	check(not scene.town_map.planning and guide.target()=="manor","restore live selection")
	select_place("office")
	await wait_frames()
	check(guide.target()=="office" and guide.route()==["street","office"] and guide.current()=="street","destination only")
	await capture("office_route")
	var canvas: Control=scene.town_map.map_canvas
	var wheel:=InputEventMouseButton.new()
	wheel.position=Vector2(240,180)
	wheel.global_position=wheel.position
	wheel.button_index=MOUSE_BUTTON_WHEEL_UP
	wheel.pressed=true
	root.push_input(wheel,true)
	await wait_frames()
	check(canvas.zoom>1.0,"wheel zoom")
	press(KEY_HOME)
	check(is_equal_approx(canvas.zoom,1.0),"reset town view")
	# Cross between both map layers without releasing the live player or modifying rail planning.
	click(Vector2(594,13))
	await wait_frames()
	check(scene.world_map.active and not scene.town_map.active and paused,"rail tab switch")
	check(rail.candidate_plan().km==227,"rail destination unchanged")
	click(Vector2(320,18))
	await wait_frames()
	check(scene.town_map.active and not scene.world_map.active and paused and guide.target()=="office","city tab preserves selection")
	press(KEY_G)
	await wait_frames()
	press(KEY_M)
	await wait_frames()
	check(scene.town_map.active and not scene.world_map.active and guide.target()=="office","map shortcut switching")
	press(KEY_ESCAPE)
	await wait_frames()
	check(not paused and scene.actor.enabled and scene.journal.shortcut.visible and scene.world_map.shortcut.visible and scene.town_map.shortcut.visible,"close restores input")
	# Use the real existing E door, not the debug Tab scene jump.
	scene.actor.teleport(Vector2(208,288))
	await wait_frames(12)
	check(scene.get_node("Exit").overlaps_body(scene.actor),"street actual door")
	press(KEY_E)
	await scene_changed
	scene=current_scene
	await wait_frames(25)
	check(not scene.street and guide.scene_id=="office" and guide.current()=="office","office entered")
	press(KEY_M)
	await wait_frames()
	check(scene.town_map.route_status.text=="已到达" and guide.route()==["office"],"arrival clears route")
	await capture("office_arrived")
	press(KEY_ESCAPE)
	scene.actor.teleport(Vector2(72,288))
	await wait_frames(12)
	check(scene.get_node("Exit").overlaps_body(scene.actor),"office actual door")
	press(KEY_E)
	await scene_changed
	scene=current_scene
	await wait_frames(25)
	check(scene.street and guide.current()=="street","return door updates pin")
	press(KEY_M)
	select_place("ration")
	await wait_frames()
	check(guide.current()=="street" and guide.route()==["street","ration"],"ration is real door")
	press(KEY_ESCAPE)
	var hatch=scene.get_node("Buildings/ration_hatch")
	scene.actor.teleport(Vector2(hatch.position.x+hatch.texture.get_width()*0.5,288))
	await wait_frames(12)
	check(guide.scene_id=="street" and guide.current()=="street" and guide.describe_location().contains("入口"),"window proximity is not arrival")
	scene.actor.teleport(Vector2(1269,288))
	await wait_frames(12)
	press(KEY_E)
	await scene_changed
	scene=current_scene
	await wait_frames(25)
	check(guide.scene_id=="ration" and guide.current()=="ration","real door arrival")
	press(KEY_M)
	await wait_frames()
	check(scene.town_map.route_status.text=="已到达" and scene.town_map.location_label.text.contains("配给站"),"courtyard arrival")
	await capture("ration_arrived")
	click(Vector2(550,319))
	await wait_frames()
	check(scene.town_map.planning and scene.town_map.adjacent_ids.size()==4,"four planning neighbors")
	var scroll:=InputEventMouseButton.new()
	scroll.button_index=MOUSE_BUTTON_WHEEL_DOWN
	scroll.position=Vector2(552,225)
	scroll.global_position=scroll.position
	scroll.pressed=true
	root.push_input(scroll,true)
	await wait_frames()
	check(scene.town_map.adjacent_offset==1 and scene.town_map.rows[2].text.contains("粮仓"),"local adjacent list scroll")
	click(Vector2(520,319))
	await wait_frames()
	check(not scene.town_map.planning,"return live after scroll")
	press(KEY_ESCAPE)
	press(KEY_K)
	check(scene.journal.active and not scene.town_map.active,"K remains journal")
	press(KEY_M)
	check(not scene.town_map.active,"no journal overlap")
	press(KEY_ESCAPE)
	print("Town map checks passed: ",not failed)
	quit(int(failed))
