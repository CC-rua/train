extends SceneTree

func _initialize():
	run.call_deferred()

func key(code, down=true):
	var event = InputEventKey.new()
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func ticks(count):
	for n in count: await physics_frame

func run():
	change_scene_to_file("res://game/world/redwheat/scenes/redwheat_street.tscn")
	await scene_changed
	await ticks(20)
	var h = current_scene.get_node("PlayerBody")
	for pair in [[KEY_1,0],[KEY_1,1],[KEY_2,2],[KEY_2,3],[KEY_3,4],[KEY_3,5],[KEY_3,6],[KEY_3,7],[KEY_3,4]]:
		key(pair[0])
		key(pair[0],false)
		await ticks(3)
		assert(h.equipment.item==pair[1] and h.equipment.visible and not h.sprite.visible)
		assert(h.position.x==240)
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/controls.png")
	key(KEY_E)
	key(KEY_E,false)
	await ticks(30)
	assert(current_scene.name=="RaymondOffice")
	h=current_scene.get_node("PlayerBody")
	assert(h.equipment.item==4)
	key(KEY_W)
	await ticks(18)
	assert(h.position.y<288)
	key(KEY_W,false)
	key(KEY_S)
	await ticks(28)
	assert(h.position.y>288)
	key(KEY_S,false)
	key(KEY_D)
	key(KEY_SHIFT)
	await ticks(24)
	assert(h.speed<h.walk_speed+1 and h.sprite.animation=="walk")
	key(KEY_0)
	key(KEY_0,false)
	await ticks(20)
	assert(h.sprite.animation=="run" and h.sprite.visible)
	key(KEY_2)
	key(KEY_2,false)
	await ticks(3)
	assert(h.sprite.animation=="walk" and h.speed<h.walk_speed+1)
	key(KEY_D,false)
	key(KEY_A)
	await ticks(28)
	var weapon = h.equipment
	for id in [0,2,4,6]:
		h.equip(id)
		for side in [-1,1]:
			for height in [-220,-40]:
				weapon.reticle.position = weapon.get_canvas_transform()*(h.global_position+Vector2(150*side,height))
				weapon.sync(h.sprite,0.25)
				assert(weapon.scale.x==side)
				assert(signf(weapon.sight)==signf(height+101))
				assert(weapon.stride_frame==(10 if side<0 else 30))
				if id>=4:
					weapon.set_aim(true)
					weapon.sync(h.sprite,0.25)
					assert(weapon.stride_frame==(10 if side<0 else 30))
					weapon.set_aim(false)
	print("PASS controls")
	quit()

func _process(_delta):
	if Engine.get_physics_frames()>320: quit(1)
	return false
