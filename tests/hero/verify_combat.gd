extends SceneTree

func _initialize():
	run.call_deferred()

func ticks(count):
	for n in count: await physics_frame

func hold_aim(down: bool):
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_RIGHT
	ev.position = root.get_mouse_position()
	ev.pressed = down
	Input.parse_input_event(ev)
	Input.flush_buffered_events()

func press(code):
	var ev: InputEvent
	if code == 0:
		ev = InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.position = root.get_mouse_position()
	else:
		ev = InputEventKey.new()
		ev.keycode = code
	ev.pressed = true
	root.push_input(ev)
	ev.pressed = false
	root.push_input(ev)

func run():
	change_scene_to_file("res://game/world/redwheat/scenes/redwheat_street.tscn")
	await scene_changed
	await ticks(20)
	var h = current_scene.get_node("PlayerBody")
	var e = h.equipment
	press(KEY_3)
	await ticks(2)
	assert(not e.aiming)
	var base = e.spread()
	hold_aim(true)
	assert(e.aiming and e.spread()<base)
	press(0)
	assert(e.rounds[4]==5)
	await ticks(18)
	press(KEY_R)
	await ticks(44)
	assert(e.rounds[4]==5)
	await ticks(8)
	assert(e.rounds[4]==6 and e.reserve[4]==17)
	await ticks(24)
	assert(e.aiming)
	hold_aim(false)
	assert(not e.aiming)
	press(KEY_T)
	var target = current_scene.practice
	for id in range(4,8):
		h.equip(id)
		hold_aim(true)
		e.rounds[id]=1
		e.reserve[id]=1
		target.global_position=h.global_position+Vector2(-160,-104)
		var old=target.hits
		e.attack(target.global_position)
		await ticks(19)
		assert(target.hits==old+1 and e.rounds[id]==0)
		e.attack(target.global_position)
		assert(not e.busy())
		e.reload_weapon()
		hold_aim(false)
		e.advance(1.35)
		assert(not e.aiming)
		assert(e.rounds[id]==1 and e.reserve[id]==0)
	for id in 4:
		h.equip(id)
		var group: int = e.GROUP[id]
		var poses: Array = e.STRIKES[group]
		assert(poses.size() == e.STRIKE_TICKS[id].size())
		assert(e.STRIKE_TICKS[id].reduce(func(a,b): return a+b) == (30 if id<2 else 48))
		for layer in ["body","grip"]:
			var atlas = e.tex(e.ACTION+"strike%d_%s" % [group,layer])
			assert(atlas.get_size() == Vector2(128*poses.size(),144))
		target.global_position=h.global_position+([Vector2(51,-66),Vector2(55,-66),Vector2(64,-67),Vector2(96,-65)][id])
		var old=target.hits
		e.attack(target.global_position)
		await ticks(54)
		assert(target.hits==old+1,"melee "+str(id))
	press(KEY_T)
	h.equip(4)
	assert(e.rounds[4]==1 and e.reserve[4]==0)
	press(KEY_E)
	await ticks(28)
	assert(current_scene.name=="RaymondOffice")
	var saved = current_scene.get_node("PlayerBody").equipment
	assert(saved.item==4 and saved.rounds[4]==1 and saved.reserve[4]==0)
	var player = current_scene.get_node("PlayerBody")
	saved.rng.seed = 175
	var shots = []
	saved.fired.connect(func(_origin,dir): shots.append(dir))
	for precise in [false,true]:
		if precise: hold_aim(true)
		var bound = saved.spread()
		var peak = 0.0
		for n in 32:
			saved.rounds[4] = 1
			saved.attack(player.global_position+Vector2(220,-87))
			saved.advance(0.6)
			peak = maxf(peak,absf(shots.back().angle()))
		assert(peak>0.6*bound and peak<=bound)
		print("Peak degrees ",rad_to_deg(peak))
	assert(shots.size()==64)
	saved.rounds[4]=1
	Input.action_press("move_right")
	Input.action_press("sprint")
	await ticks(18)
	var x = player.position.x
	press(0)
	await ticks(10)
	assert(saved.aiming and saved.gait>=0 and saved.action=="fire")
	assert(absf(player.position.x-x-player.walk_speed*0.5*10/60)<0.1)
	hold_aim(false)
	assert(not saved.aiming and saved.action=="fire")
	Input.action_release("sprint")
	await ticks(12)
	assert(not saved.aiming and absf(player.speed-player.walk_speed)<0.1)
	Input.action_release("move_right")
	print("PASS combat")
	quit()

func _process(_delta):
	if Engine.get_physics_frames()>610: quit(1)
	return false
