extends CharacterBody2D

signal footstep(action: StringName, contact_frame: int)
const WALK_HZ := 3.0
const RUN_HZ := 4.0

@export_group("Movement")
## 一脚落地到另一脚落地的行走距离，单位为像素。每秒走 3 步。
@export_range(3.0, 200.0, 0.01, "suffix:px") var walk_step_distance := 160.0 / WALK_HZ
## 一脚落地到另一脚落地的奔跑距离，单位为像素。每秒跑 4 步。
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
const SHEETS := {&"walk": preload("res://hero/walk_smooth.png"), &"run": preload("res://hero/run_smooth.png")}
var phase := 0.0

func _ready() -> void:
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
	global_position = point
	velocity = Vector2.ZERO
	drive = 0
	update_motion(0.0)
	reset_physics_interpolation()

func _physics_process(delta: float) -> void:
	var axis := Input.get_axis("move_left", "move_right") if enabled else 0.0
	var target := axis * (run_speed if Input.is_action_pressed("sprint") else walk_speed)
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

func update_motion(v: float, distance := 0.0) -> void:
	speed = v
	var old := sprite.animation
	var state: StringName = &"walk"
	# Keep the original 120/100 hysteresis at the default speeds.
	var enter_run := lerpf(walk_speed, run_speed, 48.0 / 88.0)
	var leave_run := lerpf(walk_speed, run_speed, 28.0 / 88.0)
	if v <= 3 or (old == &"idle" and v < 6):
		state = &"idle"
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
	var step_length := run_step_distance if state == &"run" else walk_step_distance
	phase += distance / (2.0 * step_length)
	for half_cycle in range(previous + 1, floori(phase * 2.0) + 1):
		footstep.emit(state, 4 if half_cycle % 2 else 0)
	phase = fposmod(phase, 1.0)
	var sample := phase * SAMPLES
	sprite.set_frame_and_progress(floori(sample), sample - floorf(sample))
