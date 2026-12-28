extends Node2D

@onready var gun = get_parent().get_parent()
var hidden_cursor := false
var suppressed := false

func _ready():
	position = get_viewport().get_mouse_position().round()

func _input(event: InputEvent):
	if event is InputEventMouse:
		position = event.position.round()

func _exit_tree():
	if hidden_cursor: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _process(_delta):
	visible = not suppressed and gun.item >= 4 and gun.is_visible_in_tree()
	if visible and get_window().has_focus() and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
		hidden_cursor = true
	elif hidden_cursor and (not visible or not get_window().has_focus()):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		hidden_cursor = false

	queue_redraw()

func _draw():
	var gap := roundf(3 + 125 * tan(gun.spread()))
	var tint := Color("78ffda") if gun.aiming else Color.WHITE
	if gun.rounds[gun.item] == 0: tint = Color("ff995e")
	for dir in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
		draw_line(dir*(gap-1),dir*(gap+7),Color("111827"),3)
		draw_line(dir*gap,dir*(gap+6),tint,1)
	draw_circle(Vector2.ZERO,2,Color("111827"))
	draw_circle(Vector2.ZERO,1,tint)
