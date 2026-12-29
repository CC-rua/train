extends CharacterBody2D

signal footstep(action: StringName, contact_frame: int)
const WALK_HZ := 3.0
# Travel per visual footfall, calibrated to heel and toe travel in the sheets.
const WALK_CONTACT := 52.0
const RUN_CONTACT := 104.0
const RUN_HZ := 4.0

@export_group("Movement")
## 行走速度参数，乘 3 得到像素/秒。视觉步距由图集独立决定。
@export_range(3.0, 200.0, 0.01, "suffix:px") var walk_step_distance := 160.0 / WALK_HZ
## 奔跑速度参数，乘 4 得到像素/秒。视觉步距由图集独立决定。
@export_range(3.0, 200.0, 0.01, "suffix:px") var run_step_distance := 380.0 / RUN_HZ
@export_group("")

var walk_speed: float:
	get: return walk_step_distance * WALK_HZ
var run_speed: float:
	get: return run_step_distance * RUN_HZ
@onready var sprite: AnimatedSprite2D = $Sprite
var enabled := true
var drive := 0.0
var speed := 0.0
const SAMPLES := 40
const SHEETS := {&"walk": preload("res://game/characters/hero/art/walk_smooth.png"), &"run": preload("res://game/characters/hero/art/run_smooth.png")}
var phase := 0.0

var equipment = preload("res://game/systems/combat/scripts/equipment.gd").new()
var depth_mode := false
var planar_drive := Vector2.ZERO

func equip(index: int) -> void:
	if equipment.busy():
		equipment.queued = index
		return
	equipment.reset_pose()
	equipment.item = index
	equipment.set_aim(Input.is_action_pressed("aim"))
	if index >= 0:
		planar_drive = planar_drive.limit_length(walk_speed)
		drive = clampf(drive,-walk_speed,walk_speed)
		if sprite.animation == &"run":
			update_motion(walk_speed)
	equipment.sync(sprite,phase)
	equipment.queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if not enabled or not visible or equipment.item < 0: return
	if event.is_action("aim"):
		equipment.set_aim(event.is_pressed())
	elif event.is_action_pressed("attack"):
		equipment.attack(equipment.aim_point())
	elif event.is_action_pressed("reload"):
		equipment.reload_weapon()

func _unhandled_key_input(event: InputEvent) -> void:
	if not enabled or not event.is_pressed() or event.is_echo(): return
	if event.is_action_pressed("holster"):
		equip(-1)
	for slot in 3:
		if event.is_action_pressed("weapon_"+str(slot+1)):
			var first := slot*2
			var count := 4 if slot==2 else 2
			var cur: int = equipment.queued if equipment.queued != -2 else equipment.item
			equip(first+(cur-first+1)%count if cur>=first and cur<first+count else first)

func move_on_ground(delta: float) -> void:
	var input := Input.get_vector("move_left","move_right","move_up","move_down") if enabled else Vector2.ZERO
	var sprint: bool = equipment.item < 0 and Input.is_action_pressed("sprint")
	var limit := run_speed if sprint else walk_speed
	if equipment.aiming:
		limit *= 0.5
		planar_drive = planar_drive.limit_length(limit)
	var target := input * limit
	planar_drive = planar_drive.move_toward(target,delta*(1500 if input.is_zero_approx() else 1100))
	var start := position
	velocity = planar_drive
	velocity.y = (clampf(position.y+velocity.y*delta,264,314)-position.y)/delta
	move_and_slide()
	var motion := position-start
	if absf(motion.x)>0.001:
		sprite.flip_h = motion.x<0
	if absf(motion.y)<0.001: planar_drive.y = 0
	if absf(motion.x)<0.001: planar_drive.x = 0
	update_motion(motion.length()/delta,motion.length())

func _ready() -> void:
	equipment.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	equipment.visible = false
	add_child(equipment)
	# Keep the authored eight keyframes intact for editor previews.
	var frames := sprite.sprite_frames.duplicate() as SpriteFrames
	for gait in SHEETS:
		frames.clear(gait)
		for i in SAMPLES:
			var pose := AtlasTexture.new()
			pose.atlas = SHEETS[gait]
			pose.region = Rect2((i % 8) * 128, (i / 8) * 144, 128, 144)
			pose.filter_clip = true
			frames.add_frame(gait, pose)
		frames.set_animation_speed(gait, 60 if gait == &"walk" else 80)
	sprite.sprite_frames = frames
	sprite.play(&"idle")

func teleport(point: Vector2) -> void:
	planar_drive = Vector2.ZERO
	global_position = point
	velocity = Vector2.ZERO
	drive = 0
	update_motion(0.0)
	reset_physics_interpolation()

func _physics_process(delta: float) -> void:
	if enabled and equipment.item >= 0:
		equipment.set_aim(visible and Input.is_action_pressed("aim"))
		equipment.advance(delta)
	if equipment.busy() and not (equipment.mobile_shot and equipment.action == "fire"):
		drive = 0
		planar_drive = Vector2.ZERO
		velocity = Vector2.ZERO
		update_motion(0)
		equipment.sync(sprite,phase)
		return
	if depth_mode:
		move_on_ground(delta)
		equipment.sync(sprite,phase)
		return
	var axis := Input.get_axis("move_left", "move_right") if enabled else 0.0
	var target := axis * (run_speed if equipment.item < 0 and Input.is_action_pressed("sprint") else walk_speed)
	if equipment.aiming:
		target *= 0.5
		drive = clampf(drive,-walk_speed*0.5,walk_speed*0.5)
	drive = move_toward(drive, target, (1500.0 if axis == 0 else 1100.0) * delta)
	var start := global_position
	var normal := get_floor_normal() if is_on_floor() else Vector2.UP
	var along := Vector2(-normal.y, normal.x)
	# floor_constant_speed handles the tangent projection in move_and_slide.
	velocity = Vector2(drive, 0)
	if not is_on_floor():
		velocity.y = maxf(velocity.y, 30.0)
	move_and_slide()
	var displacement := global_position - start
	var moved := absf(displacement.dot(along)) if absf(displacement.x) > 0.001 else 0.0
	if moved > 0.001:
		sprite.flip_h = displacement.x < 0
	update_motion(moved / delta, moved)
	equipment.sync(sprite,phase)

func update_motion(v: float, distance := 0.0) -> void:
	speed = v
	var old := sprite.animation
	var state: StringName = &"walk"
	# Keep the original 120/100 hysteresis at the default speeds.
	var enter_run := lerpf(walk_speed, run_speed, 48.0 / 88.0)
	var leave_run := lerpf(walk_speed, run_speed, 28.0 / 88.0)
	if v <= 3 or (old == &"idle" and v < 6):
		state = &"idle"
	elif equipment.item >= 0:
		state = &"walk"
	elif run_speed <= walk_speed:
		if Input.is_action_pressed("sprint"):
			state = &"run"
	elif v >= enter_run or (old == &"run" and v > leave_run):
		state = &"run"
	if state == &"idle":
		phase = 0.0
		if old != state:
			sprite.play(state)
			sprite.set_frame_and_progress(0, 0)
		return

	# Locomotion uses distance only. A second clock would introduce foot slide.
	if old != state:
		sprite.pause()
		sprite.animation = state
		if old == &"idle":
			footstep.emit(state, 0)
	var previous := floori(phase * 2.0)
	var step_length := RUN_CONTACT if state == &"run" else WALK_CONTACT
	phase += distance / (2.0 * step_length)
	for half_cycle in range(previous + 1, floori(phase * 2.0) + 1):
		footstep.emit(state, 4 if half_cycle % 2 else 0)
	phase = fposmod(phase, 1.0)
	var sample := phase * SAMPLES
	sprite.set_frame_and_progress(floori(sample), sample - floorf(sample))

signal infection_check_requested(attack: String)
var wounds := 0

func receive_wound(attack: String):
	if not enabled or not visible: return
	wounds += 1
	infection_check_requested.emit(attack)
	var pulse := create_tween()
	pulse.tween_property(self,"modulate",Color("ff7366"),0.04)
	pulse.tween_property(self,"modulate",Color.WHITE,0.18)
