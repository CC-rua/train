extends Node2D

const ART = "res://game/systems/combat/art/poses/"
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

var reticle := preload("res://game/systems/combat/scripts/reticle.gd").new()

func aim_point() -> Vector2:
	return get_canvas_transform().affine_inverse() * reticle.position

func _ready():
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	layer.add_child(reticle)

const WALK := preload("res://game/characters/hero/art/armed_walk.png")
const PARTS := preload("res://game/characters/hero/art/armed_sleeves.png")
const PORTRAIT := preload("res://art_source/characters/hero/frames/idle/idle_00.png")
var stride_frame := -1
var sight := 0.0
var shoulder := Vector2(6,-87)

func sync(actor: AnimatedSprite2D, phase: float) -> void:
	visible = item >= 0
	actor.visible = not visible
	if not visible: return
	if not busy() or (action == "fire" and mobile_shot):
		track(aim_point())
	var walking := actor.animation == &"walk"
	var sample := floori(phase * 40.0)
	if actor.flip_h != (scale.x < 0): sample = posmod(-sample,40)
	stride_frame = sample if walking else -1
	gait = floori(phase*8) if walking else -1
	queue_redraw()

func part(tile: int, at: Vector2, tint := Color.WHITE):
	draw_texture_rect_region(PARTS,Rect2(at,Vector2(48,20)),Rect2(0,tile*20,48,20),tint)

func region(page: Texture2D, y: int, end: int):
	var size := Vector2(128,end-y)
	draw_texture_rect_region(page,Rect2(Vector2(0,y)-ROOT,size),Rect2(Vector2(0,y),size))

func costume(page: Texture2D, high: bool):
	var neck_y := 40 if high else 38
	if stride_frame < 0:
		region(page,neck_y,144)
	else:
		# Use the matching coat and both legs as one exposure, including on backsteps.
		var uv := Vector2((stride_frame%8)*128,floori(stride_frame/8.0)*144)
		draw_texture_rect_region(WALK,Rect2(-ROOT,Vector2(128,144)),Rect2(uv,Vector2(128,144)))
		region(page,neck_y,80)
		var seam := 69 if high else 76
		draw_texture_rect_region(page,Rect2(-64,-52,seam,6),Rect2(0,80,seam,6))
	var neck := Vector2(71,40) if high else Vector2(65,38)
	if high:
		neck.x -= roundf(clampf(-sight*7,0,5))
	var tilt := clampf(sight*0.54,-0.57,0.55)
	var pivot := neck-ROOT
	# Neck tucked behind scarf. Rotate only the original head around the jaw.
	part(6,pivot-Vector2(9,2))
	draw_set_transform(pivot,tilt)
	draw_texture_rect_region(PORTRAIT,Rect2(-17,-20,32,21),Rect2(48,18,32,21))
	draw_set_transform(Vector2.ZERO)

func _draw():
	if item < 0: return
	if busy() or aiming:
		draw_action()
		return
	var group: int = GROUP[item]
	var prefix = ART+POSE[group]+"_idle_00"
	costume(tex(prefix+("_body_grounded" if item >= 4 else "_body")),false)
	draw_set_transform(HAND[group]-ROOT,deg_to_rad(ANGLE[group]))
	draw_texture(tex(ART+ITEMS[item]),-PIVOT[group])
	draw_set_transform(Vector2.ZERO)
	draw_texture(tex(prefix+"_grip"),-ROOT)
	draw_fx()

const ACTION = "res://game/systems/combat/art/actions/"
const ROOT = Vector2(64,132)
# Exposure lengths at 60 Hz. Keep the 30/48 tick attack budgets.
const STRIKE_TICKS = [
	[2,4,5,2,2,3,2,3,4,3],
	[1,3,4,2,2,2,2,4,6,4],
	[3,3,4,8,3,3,6,5,7,6],
	[3,4,5,10,3,2,8,5,4,4],
]
# Hand positions on the new 128 x 144 drawings. Keep sweep and render in sync.
const STRIKES = [
	[Vector3(86,72,-26),Vector3(67,71,-14),Vector3(74,72,-6),Vector3(95,64,3),Vector3(105,58,5),Vector3(111,59,5),Vector3(105,58,4),Vector3(95,64,-3),Vector3(79,68,-16),Vector3(86,72,-26)],
	[Vector3(75,77,-42),Vector3(78,69,-54),Vector3(83,50,-70),Vector3(70,24,-109),Vector3(103,44,-61),Vector3(98,66,-10),Vector3(92,86,19),Vector3(89,87,7),Vector3(78,69,-23),Vector3(75,77,-42)],
]
const CONTACT = [Vector2i(3,5),Vector2i(5,6)]

func in_contact() -> bool:
	var window: Vector2i = CONTACT[GROUP[item]]
	return frame >= window.x and frame <= window.y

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
	var local := Vector2(absf(diff.x),diff.y)
	var eye := local-Vector2(10,-101)
	sight = atan2(eye.y,maxf(0.1,eye.x))
	# Move the stock clear of the cheek for steep elevations.
	var delta := local-Vector2(6,-87)
	shoulder = Vector2(6+roundf((4 if delta.y < 0 else 7)*absf(delta.normalized().y)), -87)
	var aim := local-shoulder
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
		var exposure := 0.1 if action == "reload" else 0.0625
		if action == "attack": exposure = STRIKE_TICKS[item][frame] / 60.0
		if clock + 0.0000001 < exposure: break
		clock = maxf(0.0,clock-exposure)
		frame += 1
		var duration: int = {"raise":4,"fire":4,"attack":10,"reload":12}[action]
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
			if in_contact(): sweep()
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
	var muzzle := to_global(shoulder+Vector2(barrel.x+(30 if item>=6 else 0),0).rotated(angle))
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

# Keep both fists on the haft. A small rotation about their midpoint
# lets the tip lead or trail without pulling either hand off the sprite.
func strike_transform(group: int) -> Transform2D:
	var poses: Array = STRIKES[group]
	var pose: Vector3 = poses[frame]
	var t := clampf(clock*60.0/STRIKE_TICKS[item][frame],0,1)
	var previous: Vector3 = poses[maxi(frame-1,0)]
	var next: Vector3 = poses[mini(frame+1,poses.size()-1)]
	var limit := 10.0 if group == 1 else 6.0
	var lead := clampf((previous.z-pose.z)*0.5,-limit,limit)
	var trail := clampf((next.z-pose.z)*0.5,-limit,limit)
	var offset: float
	if in_contact():
		# Contact starts on the exact pose used by sweep().
		offset = trail * t * t
	elif frame == (2 if group == 0 else 3):
		# Reach the top of the windup before reversing direction.
		offset = lerpf(lead,0.0,ease(t*2,0.5)) if t<0.5 else trail*pow(t*2-1,2)
	else:
		offset = lerpf(lead,trail,smoothstep(0,1,t))
	var angle_rad := deg_to_rad(pose.z)
	var grip := Vector2(pose.x,pose.y)-ROOT
	var center := Vector2(5,0).rotated(angle_rad) if group==1 else Vector2.ZERO
	return Transform2D(angle_rad+deg_to_rad(offset),grip+center-center.rotated(deg_to_rad(offset)))

func draw_action():
	if action == "attack":
		var group: int = GROUP[item]
		var path := ACTION+"strike"+str(group)
		var dst := Rect2(-ROOT,Vector2(128,144))
		var src := Rect2(frame*128,0,128,144)
		draw_texture_rect_region(tex(path+"_body"),dst,src)
		draw_set_transform_matrix(strike_transform(group))
		draw_texture(tex(ART+ITEMS[item]),-PIVOT[group])
		draw_set_transform(Vector2.ZERO)
		draw_texture_rect_region(tex(path+"_grip"),dst,src)
	else:
		draw_gun()
	draw_fx()


func cuff(start_pos: Vector2, end_pos: Vector2, far := false):
	# The reload sleeve pieces nest at the elbow, with the cuff at the wrist.
	var delta := end_pos-start_pos
	draw_set_transform(end_pos-ROOT,delta.angle())
	part(5,Vector2(-22,-5),Color("b6bdca") if far else Color.WHITE)
	draw_set_transform(Vector2.ZERO)

func handling_pose():
	var long_gun: bool = GROUP[item] == 3
	var group: int = GROUP[item]
	var main: Vector2 = HAND[group]
	var rotation_deg: float = ANGLE[group]
	var elbow := Vector2(61,69)
	var loading := action=="reload"
	if loading:
		var tuck := clampf(minf(frame,11-frame)/2.0,0,1)
		main = main.lerp(Vector2(81,65) if long_gun else Vector2(83,64),tuck)
		rotation_deg = lerpf(rotation_deg,-12,tuck)
		elbow += Vector2(1,-1)*tuck
	else:
		main = [main,Vector2(82,62),Vector2(85,56),Vector2(87,51)][frame]
		if not long_gun:
			main = [main,Vector2(91,63),Vector2(96,56),Vector2(102,50)][frame]
		rotation_deg *= 1.0-frame/3.0
		elbow = [elbow,Vector2(64,67),Vector2(66,64),Vector2(69,61)][frame]
	var rot := deg_to_rad(rotation_deg)
	var other := main+Vector2(18,-1).rotated(rot) if long_gun else Vector2(76,61)
	if not loading and not long_gun:
		elbow = [elbow,Vector2(74,66),Vector2(79,62),Vector2(84,56)][frame]
	var rear := Vector2(84,72)
	if loading:
		var port := main+Vector2(6 if long_gun else 0,5).rotated(rot)
		other = [other,Vector2(90,73),Vector2(83,78),Vector2(69,79),Vector2(57,74),Vector2(71,79),port+Vector2(0,6),port,port-Vector2(0,1),port+Vector2(7,6),other,other][frame]
		rear = [rear,Vector2(77,69),Vector2(70,68),Vector2(78,64),Vector2(73,65),Vector2(81,66),Vector2(78,62),Vector2(77,60),Vector2(77,60),Vector2(79,63),rear,rear][frame]
	cuff(Vector2(71,53),rear,true)
	cuff(rear,other,true)
	if loading and frame in range(2,9):
		draw_texture(tex(ACTION+"8_grounded"),-ROOT)
	else:
		costume(tex(ACTION+"6_grounded"),false)
	cuff(Vector2(62,51),elbow)
	cuff(elbow,main)
	draw_set_transform(main-ROOT,rot)
	draw_texture(tex(ART+ITEMS[item]),-PIVOT[group])
	draw_set_transform(Vector2.ZERO)
	if loading and frame in range(4,8):
		draw_rect(Rect2(other-ROOT-Vector2(2,6),Vector2(4,8)),Color("c39a66" if item==7 else "8895a6"))
	part(4,other-ROOT-Vector2(4,3))
	part(3,main-ROOT-Vector2(4,4))

func draw_gun():
	if action=="raise" or action=="reload":
		handling_pose()
		return
	var rifle: bool = GROUP[item]==3
	var push := 0.0
	if action=="fire": push = [0,3,1,0][frame]
	var rot := angle-deg_to_rad(push*(1 if rifle else 2.7))
	var origin := shoulder-Vector2(push,0)
	var barrel: Vector2 = BARREL[item-4]
	var weapon := Vector2(0 if rifle else 30,-barrel.y)
	var grip: Vector2 = weapon+PIVOT[GROUP[item]]
	# Whole, painted silhouettes. The firing grip never changes its elbow bend.
	if rifle:
		draw_set_transform(origin,rot)
		part(1,Vector2(-2,2))
		draw_set_transform(Vector2.ZERO)
	else:
		cuff(Vector2(73,52),Vector2(78,71),true)
	costume(tex(ACTION+"7_grounded"),true)
	part(7,Vector2(-3+roundf(5*maxf(0,-sin(rot))),-86))
	draw_set_transform(origin,rot)
	draw_texture(tex(ART+ITEMS[item]),weapon)
	if rifle:
		part(4,grip+Vector2(14,-4))
		part(0,grip-Vector2(26,2))
	else:
		part(2,grip-Vector2(40,5))
	part(3,grip-Vector2(4,4))
	draw_set_transform(Vector2.ZERO)
