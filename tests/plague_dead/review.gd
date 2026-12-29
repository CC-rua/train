extends CanvasLayer

const CLIPS = ["idle","shuffle","notice","scratch","bite","stagger","death"]
@onready var street = $"../Street"
@onready var hero = street.get_node("PlayerBody")
var mob
var wall := false
var zoom := false
var slow := false
var replay := false
var paused := false
var which := 0
var clock := 0.0
var guide := Label.new()
var backdrop := Sprite2D.new()
var camera: Camera2D

func _ready():
	camera = street.get_node("Camera2D")
	mob = get_tree().get_first_node_in_group("plague_dead")
	mob.position.x = 450
	guide.position = Vector2(6,330)
	guide.add_theme_font_size_override("font_size",12)
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("111925ee")
	panel.set_content_margin_all(4)
	guide.add_theme_stylebox_override("normal",panel)
	add_child(guide)
	backdrop.centered = false
	backdrop.texture = preload("res://art_source/world/redwheat/layers/office_wall.png")
	backdrop.position = Vector2(-180,-115)
	backdrop.z_index = -1
	street.add_child(backdrop)
	var floor_art := Sprite2D.new()
	floor_art.texture = preload("res://art_source/world/redwheat/layers/office_floor.png")
	floor_art.centered = false
	floor_art.position.y = 390
	backdrop.add_child(floor_art)
	backdrop.hide()
	begin(true)

func begin(on: bool):
	replay = on
	mob.preview = on
	hero.enabled = not on
	hero.teleport(Vector2(240,288))
	hero.equip(-1)
	mob.position = Vector2(420,288)
	mob.facing = -1
	mob.hunting = false
	mob.health = 3
	mob.rest = 0
	mob.pause = 1.6
	mob.travel = 0
	mob.stride = 0
	mob.get_node("Terrain").disabled = false
	if not mob.is_in_group("combat_targets"): mob.add_to_group("combat_targets")
	zoom = false
	wall = false
	backdrop.hide()
	camera.zoom = Vector2.ONE
	street.foot_x = 240
	street.update_view()
	hero.wounds = 0
	which = 0
	select_clip()
	street.prompts = not on
	for other in get_tree().get_nodes_in_group("plague_dead"):
		if other!=mob: other.queue_free()

func select_clip():
	clock = 0
	mob.play_clip(CLIPS[which])

func _input(event):
	if not event is InputEventKey or not event.pressed or event.echo: return
	match event.keycode:
		KEY_ENTER: begin(not replay)
		KEY_R:
			if not replay: return
			select_clip()
		KEY_B:
			if not replay: return
			wall = not wall
			backdrop.visible = wall
		KEY_Q:
			if replay: slow = not slow
		KEY_Z:
			if not replay: return
			zoom = not zoom
			camera.zoom = Vector2.ONE*(3 if zoom else 1)
		KEY_F:
			if not replay: return
			mob.facing *= -1
			mob.show_frame(mob.index)
		KEY_SPACE:
			if not replay: return
			paused = not paused
		KEY_LEFT,KEY_RIGHT:
			if not replay: return
			which = posmod(which+(1 if event.keycode==KEY_RIGHT else -1),7)
			select_clip()
		KEY_PERIOD:
			if not replay: return
			paused = true
			mob.show_frame((mob.index+1)%mob.DATA[mob.clip].size())
			clock = mob.index/mob.sprite.sprite_frames.get_animation_speed(mob.clip)
		KEY_J:
			for other in get_tree().get_nodes_in_group("plague_dead"):
				other.debug_boxes = not other.debug_boxes
				other.queue_redraw()
		_:
			if not replay: return
	get_viewport().set_input_as_handled()

func _process(dt):
	if not replay:
		guide.text = "Enter 重置并预览    M 增援    J 判定框    病亡者 HP %d    %s_%02d"%[mob.health,mob.clip,mob.index]
		return
	camera.position = Vector2(411,243) if zoom else Vector2(320,180)
	var fps = mob.sprite.sprite_frames.get_animation_speed(mob.clip)
	if not paused:
		clock += dt*(0.25 if slow else 1.0)
		var count = mob.DATA[mob.clip].size()
		if clock >= count/fps+0.5:
			which = (which+1)%7
			select_clip()
		else:
			var f := mini(count-1,floori(clock*fps))
			if mob.index!=f: mob.show_frame(f)
	mob.position.x = 420+mob.facing*minf(clock,1.0)*24 if mob.clip=="shuffle" else 420.0
	guide.text = "%s_%02d   %s   ← → 动作   Q 变速   B 背景   Z 缩放   F 镜像   J 判定   空格暂停   . 单帧   Enter 实战"%[mob.clip,mob.index,"¼×" if slow else "1×"]
