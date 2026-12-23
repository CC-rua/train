extends Node2D

var hits := 0
var flash := 0.0

func _ready():
	add_to_group("combat_targets")
	set_meta("radius",16)
	z_index = 4

func take_damage(amount: int):
	hits += amount
	flash = 0.18
	queue_redraw()

func _process(delta):
	if flash > 0:
		flash -= delta
		queue_redraw()

func _draw():
	for i in 4:
		draw_circle(Vector2.ZERO,16-i*4,Color("ffba48") if flash>0 else Color("a2382d" if i%2 else "f4e1bc"))
	draw_rect(Rect2(-22,-37,44,17),Color("111925"))
	draw_string(ThemeDB.fallback_font,Vector2(-22,-24),"× %d"%hits,HORIZONTAL_ALIGNMENT_CENTER,44,12)
