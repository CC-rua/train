extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	change_scene_to_file("res://tests/plague_dead/test.tscn")
	await scene_changed
	await physics_frame
	var review = current_scene.get_node("Review")
	review.begin(false)
	var mob = review.mob
	var hero = review.hero
	mob.set_physics_process(false)
	hero.set_physics_process(false)
	await physics_frame
	for name_ in mob.DATA:
		assert(mob.DATA[name_].size()==mob.sprite.sprite_frames.get_frame_count(name_))
	for side in [-1,1]:
		mob.facing=side
		for test in [["bite",0,1],["bite",29,1],["scratch",46,1],["scratch",72,0],["scratch",-38,0]]:
			hero.position=mob.position+Vector2(side*test[1],0)
			var before = hero.wounds
			mob.play_clip(test[0])
			mob.animate(1.2)
			assert(hero.wounds==before+test[2],str(test))
		for move in ["bite","scratch"]:
			for at in [0.2,0.51,0.73]:
				hero.position=mob.position+Vector2(side*25,0)
				mob.play_clip(move)
				mob.animate(at)
				mob.health=4
				mob.take_damage(1)
				mob.animate(0.21)
				mob.take_damage(1)
				assert(mob.index==2 and mob.clip=="stagger" and not mob.active())
				mob.play_clip(move)
				mob.animate(at)
				var wounds = hero.wounds
				mob.take_damage(3)
				mob.animate(2)
				mob.take_damage(1)
				assert(mob.index==9 and mob.clip=="death" and hero.wounds==wounds)
				mob.health=3
				mob.add_to_group("combat_targets")
	mob.get_node("Terrain").set_deferred("disabled",false)
	mob.position=Vector2(450,288)
	mob.facing=-1
	hero.position=Vector2(210,288)
	mob.play_clip("idle")
	await physics_frame
	for speed in [12,22]:
		var start = mob.position.x
		var distance := 0.0
		while distance < 119.999:
			var amount := minf(speed/60.0,120-distance)
			assert(mob.walk(amount))
			distance += amount
		assert(absf(absf(start-mob.position.x)-120)<0.05)
		mob.facing *= -1
	var wall=StaticBody2D.new()
	var box=CollisionShape2D.new()
	box.shape=RectangleShape2D.new()
	box.shape.size=Vector2(4,130)
	wall.add_child(box)
	wall.position=Vector2(430,250)
	current_scene.add_child(wall)
	hero.position=Vector2(410,288)
	await physics_frame
	await physics_frame
	assert(not mob.sees())
	mob.play_clip("idle")
	mob.hunting=false
	mob.hear(hero.position)
	assert(mob.clip=="notice")
	var heard = mob.memory
	hero.position.x -= 20
	mob.animate(0.8)
	for i in 180: mob._physics_process(1.0/60)
	assert(mob.memory==heard and mob.position.x>439 and mob.clip=="idle")
	var locked = mob.stride
	for i in 60: mob._physics_process(1.0/60)
	assert(mob.stride==locked and not mob.hunting)
	mob.position.x=450
	hero.position.x=410
	mob.facing=-1
	mob.play_clip("scratch")
	var count = hero.wounds
	mob.animate(0.75)
	assert(hero.wounds==count)
	wall.queue_free()
	await physics_frame
	await physics_frame
	assert(mob.sees())
	mob.hunting=false
	mob.rest=0
	mob.play_clip("idle")
	mob._physics_process(0.02)
	assert(mob.clip=="notice")
	mob.animate(0.8)
	mob._physics_process(0.02)
	assert(mob.clip=="scratch")
	hero.position.x-=80
	mob.animate(1)
	assert(hero.wounds==count and mob.rest>=0.8)
	hero.position=Vector2(280,288)
	hero.equip(4)
	var gun=hero.equipment
	gun.aiming=true
	gun.rng.seed=4
	for i in 3:
		gun.attack(mob.global_position+mob.point(2))
		gun.advance(0.3)
	assert(mob.health==0 and mob.clip=="death")
	print("PASS plague_dead")
	quit()

func _process(_dt):
	if Engine.get_physics_frames()>300: quit(1)
	return false
