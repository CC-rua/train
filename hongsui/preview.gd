extends Node2D

@onready var actor: CharacterBody2D = $PlayerBody
@onready var street := has_node("Dome")
var foot_x: float
var elapsed := 0.0
var inspecting := false
var changing := false
var highlight := ShaderMaterial.new()
var prompts := true
var lighting := true
var reading := true
var flicker := true
var occlusion := true

static var carried := -1
static var ammo := []
var practice: Node2D
var bar := Label.new()
const Lines = preload("res://dialogue/redwheat.gd")
var dialogue := preload("res://dialogue/dialogue.gd").new()
var heard_ration := false

func near_raymond() -> bool:
    if street: return false
    var dx = actor.position.x - $Raymond.position.x
    return dx >= -55 and dx <= 25

func talk():
    if actor.equipment.busy(): return
    inspecting = false
    update_view()
    actor.enabled = false
    actor.teleport(actor.global_position)
    actor.equipment.set_aim(false)
    actor.equipment.reticle.suppressed = true
    dialogue.start(Lines.OFFICE)
    await dialogue.closed
    actor.equipment.reticle.suppressed = false
    actor.enabled = true

func _ready() -> void:
    add_child(dialogue)
    actor.depth_mode = true
    actor.motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
    actor.equip(carried)
    if street: spawn_dead(660)
    if not ammo.is_empty():
        actor.equipment.rounds = ammo[0]
        actor.equipment.reserve = ammo[1]
    var hud := CanvasLayer.new()
    hud.layer = 2
    add_child(hud)
    hud.add_child(bar)
    bar.position = Vector2(8,8)
    bar.add_theme_font_size_override("font_size",13)
    var panel := StyleBoxFlat.new()
    panel.bg_color = Color("111925df")
    panel.set_content_margin_all(6)
    bar.add_theme_stylebox_override("normal",panel)
    highlight.shader = preload("res://hongsui/interaction.gdshader")
    foot_x = actor.position.x
    update_view()
    $Transition/Curtain.color.a = 1.0
    create_tween().tween_property($Transition/Curtain, "color:a", 0.0, 0.18)

func _process(delta: float) -> void:
    if street and not heard_ration:
        var hatch = $Buildings/ration_hatch
        if absf(actor.position.x-hatch.position.x-hatch.texture.get_width()*0.5)<128:
            heard_ration = true
            dialogue.say(Lines.RATION)
    var weapon = actor.equipment
    var title = "徒手" if weapon.item < 0 else weapon.NAMES[weapon.item]
    var hint = "Shift 奔跑" if weapon.item < 0 else "持械步行"
    if $Exit.overlaps_body(actor): hint = "E 进门" if street else "E 出门"
    elif near_raymond(): hint = dialogue.binding()+" 与雷蒙交谈"
    elif not street and $Map.overlaps_body(actor) and foot_x <= 342: hint = "E 查看地图"
    elif not street and $Desk.overlaps_body(actor) and foot_x > 342: hint = "E 台灯"
    bar.visible = prompts and not dialogue.active
    bar.text = "【%s】 WASD 移动   E 交互   1 短兵   2 长兵   3 枪械   0 收起    %s" % [title,hint]
    elapsed += delta
    var can_hint := bar.visible and actor.visible and not changing and not near_raymond()
    $Entry/guard_door.material = highlight if can_hint and $Exit.overlaps_body($PlayerBody) else null
    if weapon.item >= 4:
        var status = "换弹中" if weapon.action == "reload" else ("空仓" if weapon.rounds[weapon.item]==0 else ("精瞄" if weapon.aiming else "普通"))
        bar.text = "【%s】 %d / %d   %s   左键射击   按住右键瞄准   R 换弹   T 练习靶   0 收起   %s" % [title,weapon.rounds[weapon.item],weapon.reserve[weapon.item],status,hint]
    elif weapon.item >= 0:
        bar.text = "【%s】 左键攻击   1 / 2 / 3 换武器   T 练习靶   0 收起   %s" % [title,hint]
    if street and actor.wounds>0: bar.text += "   伤口 %d"%actor.wounds
    for ob in $Foreground.get_children():
        var distance := absf(foot_x - ob.position.x - ob.texture.get_width() * 0.5)
        var near_exit := not street and absf(foot_x - 72.0) < 52
        var fade := occlusion and (distance < 47 or near_exit)
        ob.modulate.a = move_toward(ob.modulate.a, 0.15 if fade else 1.0, delta * 5.0)
    if not street:
        $Planning/patrol_map.material = highlight if can_hint and foot_x <= 342 and $Map.overlaps_body($PlayerBody) else null
        $Planning/command_desk.material = highlight if can_hint and foot_x > 342 and $Desk.overlaps_body($PlayerBody) else null
        $Heating/Fire.frame = int(elapsed*6) % 4
        $Heating/Embers.modulate.a = 0.84 + 0.10*sin(elapsed*12) + 0.06*sin(elapsed*27)
    if foot_x != actor.position.x:
        inspecting = false
        foot_x = actor.position.x
        update_view()

func update_view() -> void:
    if actor.position.x != foot_x:
        actor.teleport(Vector2(foot_x, 288))
    if street:
        var left := clampi(roundi(foot_x)-320,0,1280)
        $Camera2D.position.x = left+320
        $Sky.position.x = left
        $Ridge.position.x = roundi(left*0.8)
        $Dome.position.x = roundi(left*0.6)
        $Factories.position.x = roundi(left*0.4)
    if not street:
        $Planning/patrol_map.scale = Vector2.ONE * (1.28 if inspecting else 1.0)
        $Planning/patrol_map.position = Vector2(179,47) if inspecting else Vector2(208,62)
        $Planning/patrol_map.z_index = 3 if inspecting else -19

func apply_lights() -> void:
    $Entry/DoorLight.visible = lighting
    if street:
        $Entry/DepotLight.visible = lighting
        $Dome/Sun.visible = lighting
    else:
        $Heating/Fire.visible = flicker
        $Heating/Embers.visible = lighting and flicker
        $Planning/ReadingLight.visible = lighting and reading
        $Planning/desk_lamp.modulate = Color.WHITE if lighting and reading else Color(0.65,0.65,0.72)

func _unhandled_key_input(event: InputEvent) -> void:
    if changing or dialogue.active or not event.pressed or event.echo: return
    if event.keycode == KEY_E and not event.is_action_pressed("interact"): return
    match KEY_E if event.is_action_pressed("interact") else event.keycode:
        KEY_M:
            if street: spawn_dead(clampf(foot_x + (170 if foot_x<1700 else -170),28,1890))
        KEY_J:
            for mob in get_tree().get_nodes_in_group("plague_dead"):
                mob.debug_boxes = not mob.debug_boxes
                mob.queue_redraw()
        KEY_T:
            if is_instance_valid(practice):
                practice.queue_free()
                practice = null
            else:
                practice = preload("res://hero/practice.gd").new()
                add_child(practice)
                practice.global_position = actor.equipment.aim_point()
        KEY_E, KEY_TAB:
            if event.is_action_pressed("interact") and not $Exit.overlaps_body($PlayerBody):
                if not street:
                    if near_raymond():
                        get_viewport().set_input_as_handled()
                        talk()
                    elif $Desk.overlaps_body($PlayerBody) and foot_x>342:
                        reading = not reading
                        apply_lights()
                    elif $Map.overlaps_body($PlayerBody):
                        inspecting = not inspecting
                        update_view()
                return
            var next := "raymond_office" if street else "redwheat_street"
            ammo = [actor.equipment.rounds, actor.equipment.reserve]
            carried = actor.equipment.item
            changing = true
            actor.enabled = false
            await create_tween().tween_property($Transition/Curtain, "color:a", 1.0, 0.18).finished
            get_tree().change_scene_to_file("res://hongsui/"+next+".tscn")
        KEY_SPACE: actor.visible = not actor.visible
        KEY_F: $Foreground.visible = not $Foreground.visible
        KEY_H: prompts = not prompts
        KEY_L:
            lighting = not lighting
            apply_lights()
        KEY_V:
            if street:
                $Supplies/Steam.visible = not $Supplies/Steam.visible
            else:
                flicker = not flicker
                apply_lights()
        KEY_N:
            if street:
                $Weather.visible = not $Weather.visible
            else:
                $Window/Glass.visible = not $Window/Glass.visible
        KEY_O: occlusion = not occlusion
        KEY_HOME, KEY_END:
            if street:
                foot_x = 1600 if event.keycode == KEY_END else 240
                update_view()

func spawn_dead(x: float):
    var mob = preload("res://plague_dead/plague_dead.tscn").instantiate()
    mob.position = Vector2(x,288)
    mob.facing = -1 if x > actor.position.x else 1
    add_child(mob)
    return mob
