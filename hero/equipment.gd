extends Node2D

const ART = "res://combat/v2/art/"
const ITEMS = ["short_sword","dagger","saber","pole_hammer","rifle","carbine","pistol","flintlock"]
const NAMES = ["短剑","匕首","刀","长柄锤","步枪","卡宾枪","手枪","燧发枪"]
const GROUP = [0,0,1,1,3,3,2,2]
const POSE = ["01","04","07","10"]
const HAND = [Vector2(80,77),Vector2(76,75),Vector2(84,70),Vector2(81,65)]
const PIVOT = [Vector2(3,9),Vector2(4,9),Vector2(4,11),Vector2(17,11)]
const ANGLE = [-26,-42,24,12]
var item := -1
var gait := -1
var textures := {}

func tex(path: String) -> Texture2D:
	if not textures.has(path):
		textures[path] = load(path+".png")
	return textures[path]

var reticle := preload("res://hero/reticle.gd").new()

func aim_point() -> Vector2:
	return get_canvas_transform().affine_inverse() * reticle.position

func _ready():
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	layer.add_child(reticle)

func sync(actor: AnimatedSprite2D, phase: float) -> void:
	visible = item >= 0
	actor.visible = not visible
	if not busy():
		scale.x = -1 if actor.flip_h else 1
	var next := floori(phase * 8) if actor.animation == &"walk" else -1
	if item >= 4 and not busy():
		if aiming: track(aim_point())
		queue_redraw()
	if next != gait:
		gait = next
		queue_redraw()

func _draw():
	if item < 0: return
	if busy() or aiming:
		draw_action()
		return
	var group: int = GROUP[item]
	var prefix = ART+POSE[group]+"_idle_00"
	var body = prefix+"_body" if gait < 0 else "res://combat/v2/gait/art/%d_%d_body"%[group,gait]
	var origin = Vector2(-64,-132)
	draw_texture(tex(body),origin)
	draw_set_transform(origin+HAND[group],deg_to_rad(ANGLE[group]))
	draw_texture(tex(ART+ITEMS[item]),-PIVOT[group])
	draw_set_transform(Vector2.ZERO)
	draw_texture(tex(prefix+"_grip"),origin)
	draw_fx()

const ACTION = "res://combat/v2/action/"
const ROOT = Vector2(64,132)
const STRIKES = [
	[Vector3(80,77,-26),Vector3(71,74,-13),Vector3(72,72,-9),Vector3(99,67,0),Vector3(111,66,0),Vector3(98,69,-7),Vector3(86,75,-18),Vector3(80,77,-26)],
	[Vector3(76,75,-42),Vector3(75,62,-65),Vector3(81,39,-109),Vector3(90,49,-63),Vector3(97,70,-12),Vector3(91,85,19),Vector3(84,79,-13),Vector3(76,75,-42)]
]
const CAP = [0,0,0,0,6,5,8,1]
const RANGE_X = [Vector2(9,35),Vector2(7,18),Vector2(19,66),Vector2(75,85)]
const BARREL = [Vector2(73,6),Vector2(55,6),Vector2(14,6),Vector2(22,7)]
var rounds := CAP.duplicate()
var reserve := [0,0,0,0,18,18,18,18]
var queued := -2
var action := ""
var frame := 0
var clock := 0.0
var aiming := false
var angle := 0.0
var hit := {}
var effects: Array = []
const SPREAD = [3.0,4.0,5.0,6.0]
var rng := RandomNumberGenerator.new()
var shot_spread := 0.0
var mobile_shot := false
signal impact(target: Node2D, weapon: String)
signal fired(origin: Vector2, direction: Vector2)

func busy() -> bool:
	return action != ""

func spread() -> float:
	if item < 4: return 0.0
	return deg_to_rad(SPREAD[item-4]) * (0.2 if aiming else 1.0) * (1.4 if gait >= 0 else 1.0)

func set_aim(held: bool):
	var active := held and item >= 4
	if active == aiming: return
	aiming = active
	if aiming and not busy(): track(aim_point())
	queue_redraw()

func reset_pose():
	action = ""
	frame = 0
	clock = 0
	hit.clear()
	queue_redraw()

func track(mouse: Vector2):
	var diff := mouse-global_position
	scale.x = -1 if diff.x < 0 else 1
	var shoulder := Vector2(6,-87)
	var aim := Vector2(absf(diff.x),diff.y)-shoulder
	angle = atan2(aim.y,maxf(0.1,aim.x))

func start(name_: String):
	action = name_
	frame = 0
	clock = 0
	queue_redraw()

func attack(mouse: Vector2):
	if busy() or item < 0: return
	track(mouse)
	mobile_shot = aiming
	shot_spread = spread()
	if item < 4:
		hit.clear()
		start("attack")
	elif rounds[item] == 0:
		return
	elif not aiming:
		start("raise")
	else:
		shoot()

func reload_weapon():
	if busy() or item < 4 or rounds[item] == CAP[item] or reserve[item] == 0: return
	start("reload")

func advance(delta: float):
	if not busy(): return
	clock += delta
	while busy():
		var fps := 16.0
		if action == "reload" or (action == "attack" and item >= 2): fps = 10
		if clock < 1.0/fps: break
		clock -= 1.0/fps
		frame += 1
		var duration: int = {"raise":4,"fire":4,"attack":8,"reload":12}[action]
		if frame == duration:
			if action == "raise":
				var carry := clock
				shoot()
				clock = carry
				continue
			reset_pose()
			if queued != -2:
				var swap := queued
				queued = -2
				get_parent().equip(swap)
			break
		if action == "reload" and frame == 8:
			var amount := mini(CAP[item]-rounds[item],reserve[item])
			rounds[item] += amount
			reserve[item] -= amount
		if action == "attack":
			var first := 3 if item < 2 else 4
			if frame == first or frame == first+1: sweep()
		queue_redraw()

func register(target: Node2D):
	if hit.has(target): return
	hit[target] = true
	impact.emit(target,ITEMS[item])
	if target.has_method("take_damage"): target.take_damage(1)

func circles(target: Node2D) -> Array:
	if target.has_method("hurt_circles"): return target.hurt_circles()
	return [[target.global_position,float(target.get_meta("radius",10))]]

func sweep():
	var group: int = GROUP[item]
	var a: Vector3 = STRIKES[group][frame-1]
	var b: Vector3 = STRIKES[group][frame]
	for target in get_tree().get_nodes_in_group("combat_targets"):
		for circle in circles(target):
			if hit.has(target): break
			var center := to_local(circle[0])
			var radius := float(circle[1]) + (6 if item==3 else 2)
			for step in 25:
				var pose := a.lerp(b,step/24.0)
				var pivot: Vector2 = Vector2(pose.x,pose.y)-ROOT-PIVOT[group].rotated(deg_to_rad(pose.z))
				var dir := Vector2.RIGHT.rotated(deg_to_rad(pose.z))
				var segment: Vector2 = RANGE_X[item]
				var tail := pivot+dir*segment.x
				var tip := pivot+dir*segment.y
				if item == 2: tip += dir.orthogonal()*4
				if Geometry2D.get_closest_point_to_segment(center,tail,tip).distance_to(center) <= radius:
					register(target)
					break

func shoot():
	start("fire")
	rounds[item] -= 1
	hit.clear()
	var barrel: Vector2 = BARREL[item-4]
	var muzzle := to_global(Vector2(6,-87)+Vector2(barrel.x+(18 if item>=6 else 0),0).rotated(angle))
	var dir := Vector2(cos(angle)*scale.x,sin(angle)).rotated(rng.randf_range(-shot_spread,shot_spread))
	var reach := 1100.0
	var closest: Node2D
	for target in get_tree().get_nodes_in_group("combat_targets"):
		for circle in circles(target):
			var contact := Geometry2D.segment_intersects_circle(muzzle,muzzle+dir*reach,circle[0],circle[1])
			if contact >= 0:
				reach *= contact
				closest = target
	if closest: register(closest)
	fired.emit(muzzle,dir)
	effects.append([muzzle,muzzle+dir*reach,0.0,item==7])

func _process(delta):
	if effects.is_empty(): return
	for fx in effects.duplicate():
		fx[2] += delta
		if fx[2] > 0.35: effects.erase(fx)
	queue_redraw()

func draw_fx():
	for fx in effects:
		var start_pos := to_local(fx[0])
		var end := to_local(fx[1])
		var t: float = fx[2]
		if t < 0.0625:
			draw_line(start_pos,end,Color(1,0.78,0.42,0.45),1)
			draw_line(start_pos,start_pos.direction_to(end)*10+start_pos,Color("ffb03c"),5)
			draw_circle(start_pos,3,Color("fff4bc"))
		else:
			for j in 3:
				draw_circle(start_pos+Vector2(3+j*2,-t*(22+j*12)),(4 if fx[3] else 2)+t*6,Color(0.85,0.87,0.89,(0.35-t)*1.3))

func draw_action():
	if action == "attack":
		var group: int = GROUP[item]
		var pose: Vector3 = STRIKES[group][frame]
		var path := ACTION+str(group)
		var dst := Rect2(-ROOT,Vector2(128,144))
		var src := Rect2(frame*128,0,128,144)
		draw_texture_rect_region(tex(path+"_body"),dst,src)
		draw_set_transform(Vector2(pose.x,pose.y)-ROOT,deg_to_rad(pose.z))
		draw_texture(tex(ART+ITEMS[item]),-PIVOT[group])
		draw_set_transform(Vector2.ZERO)
		draw_texture_rect_region(tex(path+"_grip"),dst,src)
	else:
		draw_gun()
	draw_fx()


func sleeve(shoulder: Vector2, hand: Vector2, far: bool):
	var axis := hand-shoulder
	var bend := Vector2(-axis.y,axis.x).normalized()
	if bend.y < 0: bend = -bend
	var elbow := (shoulder+hand)*0.5+bend*sqrt(maxf(4,19*19-axis.length_squared()/4))
	var wrist := hand.move_toward(elbow,4)
	var path := PackedVector2Array([shoulder,elbow,wrist])
	draw_polyline(path,Color("101522"),10)
	draw_polyline(path,Color("232939" if far else "364154"),7)
	draw_polyline(PackedVector2Array([shoulder-Vector2.UP,elbow,wrist]),Color("465168"),2)
	draw_circle(wrist,3,Color("596071"))

func glove(pos: Vector2):
	draw_circle(pos,4,Color("171623"))
	draw_circle(pos,3,Color("604744"))
	for n in [-2,0,2]:
		draw_line(pos+Vector2(0,n),pos+Vector2(2,n),Color("ae8066"))

func draw_gun():
	var group: int = GROUP[item]
	var long_weapon := group == 3
	var aim_angle := angle
	var push := 0.0
	if action == "fire":
		push = [0,3,1,0][frame]
		aim_angle -= deg_to_rad(push*(1 if long_weapon else 2.7))
	var barrel: Vector2 = BARREL[item-4]
	var pivot: Vector2 = PIVOT[group]
	var offset := Vector2(0 if long_weapon else 18,-barrel.y)+pivot
	var main := Vector2(70-push,45)+offset.rotated(aim_angle)
	var torso := 7
	if action == "raise" or action == "reload":
		var weight: float = frame/4.0 if action=="raise" else 1.0-clampf(frame/2.0,0,1)
		if action=="reload" and not aiming: weight=0
		main = HAND[group].lerp(main,weight)
		aim_angle = lerpf(deg_to_rad(ANGLE[group]),aim_angle,weight)
		if weight<0.5: torso=6
		if action=="reload":
			var tuck := clampf(minf(frame,11-frame)/2.0,0,1)
			main = main.lerp(Vector2(81,65) if long_weapon else Vector2(83,64),tuck)
			aim_angle = lerpf(aim_angle,deg_to_rad(-12),tuck)
			if frame>=2 and frame<=8: torso=8
	var other := main+Vector2(18,-1).rotated(aim_angle) if long_weapon else Vector2(75,62)
	if action=="reload":
		var port := main+Vector2(6 if long_weapon else 0,5).rotated(aim_angle)
		var path := [other,Vector2(85,72),Vector2(75,77),Vector2(62,75),Vector2(57,74),Vector2(71,79),port+Vector2(0,6),port,port-Vector2(0,1),port+Vector2(7,6),other,other]
		other = path[frame]
	var shoulder := Vector2(67-push,54)
	sleeve(shoulder+Vector2(7,0)-ROOT,other-ROOT,true)
	if gait >= 0 and (aiming or (action == "fire" and mobile_shot)):
		var step := gait if get_parent().sprite.flip_h == (scale.x < 0) else posmod(-gait,8)
		var legs := tex("res://combat/v2/gait/art/%d_%d_body"%[group,step])
		draw_texture_rect_region(tex(ACTION+"7"),Rect2(-ROOT,Vector2(128,86)),Rect2(0,0,128,86))
		draw_texture_rect_region(legs,Rect2(-64,-46,128,58),Rect2(0,86,128,58))
	else:
		draw_texture(tex(ACTION+str(torso)),-ROOT)
	sleeve(shoulder-ROOT,main-ROOT,false)
	draw_set_transform(main-ROOT,aim_angle)
	draw_texture(tex(ART+ITEMS[item]),-pivot)
	draw_set_transform(Vector2.ZERO)
	if action=="reload" and frame>=4 and frame<8:
		draw_rect(Rect2(other-ROOT-Vector2(2,6),Vector2(4,8)),Color("c39a66" if item==7 else "8895a6"))
	glove(other-ROOT)
	glove(main-ROOT)
