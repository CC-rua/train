extends CharacterBody2D

signal cue(event: String, point: Vector2)
signal hit_requested(victim: Node2D, attack: String)
signal died

const DATA = preload("res://game/characters/plague_dead/data/anchors.gd").FRAMES
@export var health := 3
@export var wander_speed := 12.0
@export var chase_speed := 22.0
@export var sight := 150.0
@export var hearing := 40.0
@export var cooldown := 0.8
@export var plane_depth := 27.0
@export var facing := -1
@export var debug_boxes := false
@onready var sprite: AnimatedSprite2D = $Sprite
var player
var clip := "idle"
var index := 0
var time := 0.0
var stride := 0.0
var rest := 0.0
var memory := Vector2.ZERO
var hunting := false
var lost := 0.0
var search := 0.0
var pause := 0.0
var travel := 0.0
var turn := false
var struck := false
var preview := false

var instance := 0
var overlay := Node2D.new()

func _ready():
	add_child(overlay)
	overlay.draw.connect(_draw_boxes)
	add_to_group("combat_targets")
	add_to_group("plague_dead")
	player = get_parent().get_node_or_null("PlayerBody")
	if player:
		add_collision_exception_with(player)
		player.footstep.connect(_step)
		player.equipment.fired.connect(_shot)
		hit_requested.connect(_wound)
	pause = randi_range(1,3)*1.6
	play_clip("idle")
	show_frame(randi_range(0,7))

func _wound(victim, attack):
	if victim.has_method("receive_wound"): victim.receive_wound(attack)

func _step(_kind,_foot):
	hear(player.global_position)

func _shot(_point,_direction):
	hear(player.global_position)

func hear(point: Vector2):
	if preview or health <= 0 or not clip in ["idle","shuffle"]: return
	if global_position.distance_to(point) > hearing: return
	if not hunting: notice(point)
	elif not sees(): memory = point

func notice(point: Vector2):
	hunting = true
	lost = 0
	search = 0
	memory = point
	facing = 1 if point.x >= global_position.x else -1
	play_clip("notice")

func ray(a: Vector2,b: Vector2) -> Dictionary:
	var q := PhysicsRayQueryParameters2D.create(a,b,collision_mask)
	q.exclude = [get_rid(),player.get_rid()] if player else [get_rid()]
	return get_world_2d().direct_space_state.intersect_ray(q)

func clear_to(p: Vector2) -> bool:
	return ray(global_position+Vector2(0,-51),p+Vector2(0,-51)).is_empty()

func sees() -> bool:
	if not is_instance_valid(player) or not player.visible or not player.enabled: return false
	var d: Vector2 = player.global_position-global_position
	return d.x*facing >= 0 and d.length() <= sight and absf(d.y)<=54 and clear_to(player.global_position)

func point(part: int, at := -1) -> Vector2:
	var row: Array = DATA[clip][index if at<0 else at]
	return Vector2((row[part]-96)*facing,row[part+1]-132)

func hurt_circles() -> Array:
	if health<=0: return []
	var result := []
	for part in [0,2,4]:
		result.append([global_position+point(part),10.0 if part==0 else 12.0])
	result.append([global_position+point(2).lerp(point(4),0.5),11.0])
	for j in [10,12]:
		var foot := point(j)
		for t in [0.3,0.6,0.88]:
			result.append([global_position+point(4).lerp(foot,t),7.0])
	return result

func active() -> bool:
	return (clip=="scratch" and index in [4,5]) or (clip=="bite" and index in [5,6])

func contact():
	if not active() or struck or preview or not player or not player.enabled or not player.visible: return
	var delta_pos: Vector2 = player.global_position-global_position
	if delta_pos.x*facing<0 or not clear_to(player.global_position): return
	var part := 6 if clip=="scratch" else 8
	var a := point(part,index-1)
	var b := point(part)
	# The back of the open jaw passes the target first at point-blank range.
	if clip=="bite" and index==5: a.x -= 6*facing
	var shape = player.get_node("Footprint")
	var size: Vector2 = shape.shape.size + Vector2(12,10)
	var zone := Rect2(shape.global_position-global_position-size/2,size)
	for i in range(ceili(a.distance_to(b))+1):
		if zone.has_point(a.move_toward(b,i)):
			struck = true
			hit_requested.emit(player,clip)
			return

func show_frame(n: int):
	index = n
	sprite.flip_h = facing<0
	sprite.animation = clip
	sprite.frame = n
	queue_redraw()
	if clip=="notice" and n==3: cue.emit("notice_voice",global_position+point(8))
	if clip=="death" and n in [3,9]: cue.emit("knee" if n==3 else "settle",global_position+Vector2(15*facing,0) if n==3 else global_position)
	if clip=="shuffle" and n in [0,2,3,4]:
		cue.emit("step" if n in [0,4] else "drag",global_position+point(10 if n==0 else 12))
	contact()

func play_clip(name_: String):
	instance += 1
	clip = name_
	time = 0
	struck = false
	show_frame(0)

func take_damage(amount: int):
	if health<=0 or preview or amount<=0: return
	health = maxi(0,health-amount)
	if health==0:
		hunting = false
		remove_from_group("combat_targets")
		$Terrain.set_deferred("disabled",true)
		play_clip("death")
		cue.emit("interrupt",global_position)
		died.emit()
	elif clip!="stagger":
		play_clip("stagger")
		cue.emit("interrupt",global_position)

func animate(dt: float):
	if clip=="shuffle" or (clip=="death" and index==9): return
	var frames := sprite.sprite_frames
	var step := 1.0/frames.get_animation_speed(clip)
	time += dt
	while time+0.000001>=step:
		time -= step
		if index+1<frames.get_frame_count(clip):
			var token := instance
			show_frame(index+1)
			if instance!=token or (clip=="death" and index==9): break
		elif clip=="idle": show_frame(0)
		else:
			if clip in ["scratch","bite"]: rest = cooldown
			if clip=="stagger": rest = maxf(rest,0.35)
			play_clip("idle")
			break

func walk(distance: float) -> bool:
	var ahead := global_position+Vector2(facing*(9+distance),0)
	var floor_hit := ray(ahead-Vector2(0,14),ahead+Vector2(0,plane_depth+6))
	if floor_hit.is_empty() or floor_hit.normal.y > -0.6: return false
	var motion := Vector2(distance*facing,0)
	if plane_depth==0:
		motion = motion.slide(floor_hit.normal).normalized()*distance
	var before := global_position
	move_and_collide(motion)
	var moved := before.distance_to(global_position)
	if moved < 0.0001: return false
	if clip!="shuffle":
		clip = "shuffle"
		instance += 1
		show_frame(floori(stride/3))
	var crossed := floori((stride+moved)/3)-floori(stride/3)
	stride = fposmod(stride+moved,24)
	for j in crossed: show_frame((index+1)%8)
	return true

func stop():
	if clip!="idle": play_clip("idle")

func _physics_process(dt: float):
	if preview: return
	rest = maxf(0,rest-dt)
	if not clip in ["idle","shuffle"]:
		contact()
		animate(dt)
		return
	if clip=="idle": animate(dt)
	var seen := sees()
	if seen and not hunting:
		notice(player.global_position)
		return
	if hunting:
		if seen:
			memory = player.global_position
			lost = 0
			search = 0
		else: lost += dt
		var dx := memory.x-global_position.x
		var gap := absf(dx)
		if seen and gap<=46 and absf(memory.y-global_position.y)<=26:
			stop()
			if rest<=0: play_clip("bite" if gap<=29 else "scratch")
			return
		if gap>1:
			if dx*facing<0:
				stop()
				facing *= -1
				sprite.flip_h = facing<0
				return
			if walk(minf(gap,chase_speed*dt)): return
		stop()
		if not seen and lost>=1.5:
			search += dt
			if search>=2:
				hunting = false
				pause = 1.6
				turn = true
		return
	if pause>0:
		pause -= dt
		return
	if travel<=0:
		if turn: facing *= -1
		turn = false
		travel = 12*randi_range(2,5)
	var amount := minf(travel,wander_speed*dt)
	turn = not walk(amount)
	travel -= amount
	if turn or travel<0.001:
		travel = 0
		stop()
		pause = 1.6*randi_range(1,3)
		turn = turn or randf()<0.5

func _draw():
	overlay.queue_redraw()

func _draw_boxes():
	if not debug_boxes: return
	for c in hurt_circles(): overlay.draw_circle(c[0]-global_position,c[1],Color("66ddff80"),false,1)
	overlay.draw_line(Vector2(-10,0),Vector2(10,0),Color.YELLOW)
	if active():
		var p := point(6 if clip=="scratch" else 8)
		overlay.draw_rect(Rect2(p-Vector2(6,5),Vector2(12,10)),Color("ff4735aa"))
