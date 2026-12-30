extends SceneTree
var failed := false
var rail: Node
var scene: Node

func _initialize():
	run.call_deferred()

func check(ok, message):
	if not ok:
		failed=true
		push_error("World map check: "+message)

func press(code):
	var e:=InputEventKey.new()
	e.keycode=code
	e.pressed=true
	root.push_input(e,true)
	e.pressed=false
	root.push_input(e,true)

func mouse(point: Vector2, button_index: int, down: bool):
	var e:=InputEventMouseButton.new()
	e.button_index=button_index
	e.position=point
	e.global_position=point
	e.pressed=down
	if button_index==MOUSE_BUTTON_LEFT and down: e.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(e,true)

func click(point: Vector2):
	var motion:=InputEventMouseMotion.new()
	motion.position=point
	motion.global_position=point
	root.push_input(motion,true)
	mouse(point,MOUSE_BUTTON_LEFT,true)
	mouse(point,MOUSE_BUTTON_LEFT,false)

func wait_frames(n:=8):
	for i in n: await process_frame

func capture(name_: String):
	if DisplayServer.get_name()=="headless":return
	await wait_frames(12)
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	img.save_png("res://qa/previews/world_map/"+name_+"_"+str(img.get_width())+".png")

func go(path: String):
	change_scene_to_file(path)
	await scene_changed
	scene=current_scene
	await wait_frames(25)

func map_point(item: Dictionary) -> Vector2:
	var canvas: Control=scene.world_map.map_canvas
	return canvas.global_position+canvas.map_to_local(rail.point(item))

func run():
	rail=root.get_node("RailMap")
	check(rail.cities.size()==9 and rail.routes.size()==9,"all design data")
	check(rail.landmarks.size()==1 and rail.landmarks[0].id=="outpost_03","third outpost")
	var direct: Dictionary=rail.find_plan("redwheat","north_torch")
	var bypass: Dictionary=rail.find_plan("redwheat","north_torch","east_bypass")
	check(direct.km==93 and direct.days==2 and direct.routes==["r0"],"north exact")
	check(bypass.km==227 and bypass.days==5 and bypass.routes==["r1","r2"],"bypass exact")
	var mine: Dictionary=rail.find_plan("redwheat","blackstone")
	check(mine.km==176 and mine.days==null,"branch unknown duration")
	for c in rail.cities:
		if c.id!="redwheat":check(not rail.find_plan("redwheat",c.id).is_empty(),"reachable "+c.id)
	check(rail.find_plan("redwheat","none").is_empty(),"invalid target")
	check(not rail.set_candidate("redwheat"),"no self destination")
	await go("res://game/world/redwheat/scenes/redwheat_street.tscn")
	press(KEY_G)
	await wait_frames()
	check(scene.world_map.active and paused and not scene.actor.enabled and not scene.bar.visible,"G opens on street & pauses")
	for c in rail.cities:
		scene.world_map.select_city(c.id)
		await wait_frames(2)
		check(scene.world_map.detail_label.get_visible_line_count()>=scene.world_map.detail_label.get_line_count(),"description fits "+c.id)
	scene.world_map.select_city("redwheat")
	check(not scene.journal.shortcut.visible,"hide journal shortcut")
	await capture("overview")
	var start: Vector2=scene.actor.position
	Input.action_press("move_right")
	await wait_frames()
	Input.action_release("move_right")
	press(KEY_K)
	press(KEY_TAB)
	check(scene.actor.position==start and not scene.journal.active and current_scene==scene,"modal input lock")
	click(map_point(rail.city("north_torch")))
	await wait_frames()
	check(scene.world_map.selected_id=="north_torch" and scene.world_map.current_plan.km==93,"mouse city selection")
	await capture("north_direct")
	click(Vector2(582,265))
	await wait_frames()
	check(scene.world_map.current_plan.km==227 and scene.world_map.route_mode=="east_bypass","alternate route click")
	await capture("north_bypass")
	click(Vector2(530,290))
	check(rail.candidate_destination_id=="north_torch" and rail.candidate_plan().km==227,"candidate route stored")
	check(rail.current_city_id=="redwheat","mark does not travel")
	await capture("candidate")
	click(Vector2(603,313))
	check(rail.candidate_destination_id.is_empty() and not scene.world_map.candidate_button.disabled,"clear resets mark button")
	click(Vector2(530,290))
	var canvas: Control=scene.world_map.map_canvas
	var cursor: Vector2=map_point(rail.city("north_torch"))
	mouse(cursor,MOUSE_BUTTON_WHEEL_UP,true)
	mouse(cursor,MOUSE_BUTTON_WHEEL_UP,true)
	await wait_frames()
	check(canvas.zoom>1.0,"wheel zoom")
	var before: Vector2=canvas.offset
	var drag_at: Vector2=canvas.global_position+Vector2(180,150)
	mouse(drag_at,MOUSE_BUTTON_LEFT,true)
	var move:=InputEventMouseMotion.new()
	move.position=drag_at+Vector2(24,18)
	move.relative=Vector2(24,18)
	move.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(move,true)
	mouse(move.position,MOUSE_BUTTON_LEFT,false)
	await wait_frames()
	check(canvas.offset!=before,"drag pans")
	await capture("zoomed")
	var reset_pos: Vector2=scene.world_map.reset_button.get_global_rect().get_center()
	click(reset_pos)

	await wait_frames()
	check(is_equal_approx(canvas.zoom,1.0),"reset view")

	var landmark: Dictionary=rail.landmarks[0]
	click(map_point(landmark))
	check(scene.world_map.selected_kind=="landmark" and scene.world_map.candidate_button.disabled,"outpost detail")
	var edge: Dictionary=rail.route("r4")
	var p: Array=edge.points[24]
	click(canvas.global_position+canvas.map_to_local(Vector2(p[0],p[1])))
	await wait_frames()
	check(scene.world_map.selected_kind=="route" and scene.world_map.selected_id=="r4","route hit test")
	await capture("rail_detail")
	press(KEY_ESCAPE)
	check(not paused and not scene.world_map.active and scene.actor.enabled and scene.journal.shortcut.visible,"Esc restores inputs")
	press(KEY_K)
	check(scene.journal.active and not scene.world_map.shortcut.visible,"journal independent")
	press(KEY_G)
	check(not scene.world_map.active,"no modal nesting")
	press(KEY_ESCAPE)
	check(scene.world_map.shortcut.visible,"shortcut restored")
	press(KEY_TAB)
	await scene_changed
	scene=current_scene
	await wait_frames(25)
	check(not scene.street and rail.candidate_destination_id=="north_torch" and rail.candidate_plan().km==227,"scene transition preserves candidate")
	scene.actor.teleport(Vector2(284,288))
	await wait_frames(12)
	press(KEY_E)
	await wait_frames()
	check(scene.world_map.active and not scene.dialogue.active,"office wall map interaction")
	await capture("office")
	press(KEY_G)
	check(not scene.world_map.active and not paused,"G closes")
	print("World map checks passed: ",not failed)
	quit(int(failed))
