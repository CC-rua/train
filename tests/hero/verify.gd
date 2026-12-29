extends SceneTree
# godot --headless --fixed-fps 60 --script res://tests/hero/verify.gd
# A timeout is a failure, including when a scene change never finishes.
func _process(_delta):
    if Engine.get_physics_frames()>1600:
        push_error("Motion checks timed out")
        quit(1)
    return false

var hero
var steps=[]
var failures=[]
func expect(value,label):
    if not value: failures.append(label)
func ticks(n):
    for i in n: await physics_frame
func _initialize():
    test.call_deferred()
func load_room(path):
    change_scene_to_file("res://"+path+".tscn")
    await scene_changed
    hero=current_scene.get_node("PlayerBody")
    # Baseline fixture for the original slope and hysteresis checks.
    hero.walk_step_distance=24.0
    hero.run_step_distance=40.0
    hero.footstep.connect(func(a,f):steps.append(f))
    await ticks(5)
func test():
    check_frames()
    await load_room("game/world/redwheat/scenes/redwheat_street")
    for pair in [[83.06,134.03],[32.0,55.0]]:
        hero.walk_step_distance=pair[0]
        hero.run_step_distance=pair[1]
        hero.teleport(Vector2(100,288))
        for key in ["move_right","sprint"]:
            Input.action_press(key)
            await ticks(40)
            var start_x=hero.position.x
            var initial_phase=hero.phase
            steps.clear()
            await ticks(60)
            var walk = key=="move_right"
            var distance=hero.position.x-start_x
            var expected_speed = pair[0]*3 if walk else pair[1]*4
            var step_length = 52.0 if walk else 104.0
            var contacts = floori(initial_phase*2+distance/step_length)-floori(initial_phase*2)
            print("Speed ",key," ",distance," px/s; footfalls ",steps.size())
            expect(steps.size()==contacts,"footfall cadence")
            expect(absf(distance-expected_speed)<0.05,"travel speed")
        Input.action_release("sprint")
        Input.action_release("move_right")
    await load_room("tests/hero/test")
    steps.clear()
    var sp=hero.sprite
    Input.action_press("sprint")
    await ticks(310)
    expect(sp.animation=="idle" and steps.is_empty(),"idle")
    Input.action_release("sprint")
    Input.action_press("move_left")
    await ticks(40)
    expect(sp.flip_h and sp.animation=="walk","left")
    Input.action_press("move_right")
    await ticks(10)
    expect(sp.flip_h and sp.animation=="idle","cancel")
    Input.action_release("move_left")
    Input.action_press("sprint")
    var height=288.0
    var uphill=[]
    var downhill=[]
    for i in 250:
        await physics_frame
        var x=hero.position.x
        height=minf(height,hero.position.y)
        if x>265 and x<335: uphill.append(hero.speed)
        if x>445 and x<515: downhill.append(hero.speed)
    print("slope ",height," up ",uphill.min(),"/",uphill.max()," down ",downhill.min(),"/",downhill.max()," wall ",hero.position," ",sp.animation)
    for sample in uphill+downhill:
        expect(absf(sample-160)<1,"slope speed")
    expect(height<246 and hero.position.x>617 and sp.animation=="idle","slope_wall")
    Input.action_release("move_right")
    Input.action_release("sprint")
    await load_room("game/world/redwheat/scenes/redwheat_street")
    sp=hero.sprite
    for key in ["move_right","sprint"]:
        Input.action_press(key)
        await ticks(18)
        steps.clear()
        var start=hero.position
        var cycle=104.0 if key=="move_right" else 208.0
        var origin=hero.phase
        var max_error=0.0
        for tick in (200 if key=="move_right" else 150):
            await physics_frame
            var travelled=hero.position.x-start.x
            var visual=(sp.frame/40.0-origin)*cycle
            max_error=maxf(max_error,absf(wrapf(travelled-visual,-cycle/2,cycle/2)))
        print("Maximum distance / pose mismatch: ",max_error)
        expect(max_error<=cycle/40.0+0.01,"stride mismatch")
        print(sp.animation, " travel ",hero.position-start," events ",steps)
        var count = floori(origin*2+(hero.position.x-start.x)*2/cycle)-floori(origin*2)
        expect(steps.size()==count,"footsteps "+key)
        expect(absf(hero.position.x-start.x-(240 if key=="move_right" else 400))<0.1,"speed")
        for j in range(1,steps.size()): expect(steps[j]!=steps[j-1],"duplicate")
    var phase=sp.frame+sp.frame_progress
    hero.update_motion(101)
    expect(sp.animation=="run","run stays")
    hero.update_motion(100)
    expect(sp.animation=="walk" and absf(sp.frame+sp.frame_progress-phase)<0.0001,"phase")
    hero.update_motion(119)
    expect(sp.animation=="walk","walk stays")
    hero.update_motion(120)
    expect(sp.animation=="run","run")
    hero.update_motion(3)
    hero.update_motion(5)
    expect(sp.animation=="idle","idle stays")
    hero.update_motion(6)
    expect(sp.animation=="walk","walk")
    Input.action_release("move_right")
    Input.action_release("sprint")
    await ticks(12)
    expect(sp.animation=="idle" and not sp.flip_h,"stop")
    hero.teleport(Vector2(208,288))
    await ticks(6)
    for room in ["RaymondOffice","RedwheatStreet"]:
        var event=InputEventKey.new()
        event.keycode=KEY_E
        event.pressed=true
        root.push_input(event)
        await scene_changed
        await ticks(6)
        print(current_scene.name," ",current_scene.get_node("PlayerBody").position)
        expect(current_scene.name==room,"room")
    print("FAILURES ",failures)
    quit(0 if failures.is_empty() else 1)



func read_png(path):
    var img=Image.new()
    expect(img.load_png_from_buffer(FileAccess.get_file_as_bytes(path))==OK,path)
    return img

func check_frames():
    var frames=load("res://game/characters/hero/data/motion.tres")
    var idle_boots
    for mode in ["idle","walk","run"]:
        var atlas=read_png("res://game/characters/hero/art/"+mode+".png")
        if mode!="idle":
            var smooth=read_png("res://game/characters/hero/art/"+mode+"_smooth.png")
            for sample in 40:
                var pose=smooth.get_region(Rect2i((sample%8)*128,(sample/8)*144,128,144))
                if sample%5==0:
                    expect(pose.get_data()==atlas.get_region(Rect2i((sample/5)*128,0,128,144)).get_data(),mode+" key pose")
                var t=sample%20
                if mode=="run" and t>10: continue
                var heel=t < (3 if mode=="walk" else 2)
                var contact_x=(85.0-2.6*t if mode=="walk" else 86.0-5.2*t)+(-4 if heel else 9)
                var contact=false
                for x in range(roundi(contact_x)-1,roundi(contact_x)+2):
                    if pose.get_pixel(x,131).a>0.5: contact=true
                expect(contact,mode+" missing support "+str(sample))
        var folder="res://art_source/characters/hero/frames/"+mode+"/"
        var pngs=Array(DirAccess.get_files_at(folder)).filter(func(n):return n.ends_with(".png"))
        expect(pngs.size()==8 and atlas.get_size()==Vector2i(1024,144),mode)
        expect(frames.get_frame_count(mode)==8 and frames.get_animation_loop(mode),mode+" loop")
        expect(frames.get_animation_speed(mode)=={"idle":8,"walk":12,"run":16}[mode],mode+" fps")
        var unique=[]
        for i in 8:
            var file=folder+"%s_%02d.png"%[mode,i]
            var img=read_png(file)
            var region=Rect2i(i*128,0,128,144)
            expect(frames.get_frame_texture(mode,i).region==Rect2(region),file+" region")
            expect(atlas.get_region(region).get_data()==img.get_data(),file+" packing")
            expect(not unique.has(img.get_data()),file+" duplicate")
            unique.append(img.get_data())
            var rect=img.get_used_rect()
            expect(rect.position.x>=2 and rect.end.x<=126 and rect.position.y>=2,file+" margins")
            if mode=="run" and i%4==3:
                expect(rect.end.y<132,file+" flight")
            else:
                expect(rect.end.y==132,file+" ground")
            if mode=="idle":
                var boots=img.get_region(Rect2i(0,111,128,21)).get_data()
                if i==0:
                    expect(rect.size.y==113,"height")
                    idle_boots=boots
                expect(boots==idle_boots,file+" planted")
            elif i%4==0:
                var lower=img.get_region(Rect2i(0,95,128,37)).get_used_rect()
                expect(lower.size.x>=(50 if mode=="walk" else 56),mode+" insufficient extension")
