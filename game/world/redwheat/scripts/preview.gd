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
const Lines = preload("res://game/ui/dialogue/scripts/redwheat.gd")
var dialogue := preload("res://game/ui/dialogue/scripts/dialogue.gd").new()
var heard_ration := false
var journal := preload("res://game/ui/quest/scripts/journal.gd").new()
var quest_marker := Label.new()
var ambient_was_visible := false
# These are playable trial interaction points, not the final out-of-city outpost map.
const QUEST_POINTS = {
    "north_arrival": [1720.0, "三号岗哨联络点（试制）"],
    "north_search": [1850.0, "搜寻幸存者（试制）"],
    "grain_check": [1120.0, "核对配给站货单"],
    "boiler_check": [940.0, "检查供暖管线"]
}

func quest_event_near() -> String:
    if not street: return ""
    for data in QuestLog.entries():
        var event: String = QuestLog.current_event(data.id)
        if event != "north_arrival" and QUEST_POINTS.has(event) and absf(actor.position.x-QUEST_POINTS[event][0]) < 55:
            return event
    return ""

func update_quest_world():
    if not street or dialogue.active or journal.active or changing: 
        quest_marker.hide()
        return
    if absf(actor.position.x-QUEST_POINTS.north_arrival[0]) < 65 and QuestLog.report("north_arrival"):
        journal.announce("任务更新：搜寻幸存者")
    var event := quest_event_near()
    if event.is_empty():
        event = QuestLog.current_event(QuestLog.tracked)
        if not QUEST_POINTS.has(event):
            quest_marker.hide()
            return
    quest_marker.position = Vector2(QUEST_POINTS[event][0]-103,190)
    quest_marker.text = ("["+dialogue.binding()+"] " if event==quest_event_near() else "◆ ") + QUEST_POINTS[event][1]
    quest_marker.show()

func open_journal():
    if changing or dialogue.active or journal.active: return
    journal.open()

func journal_opened():
    actor.enabled = false
    actor.teleport(actor.global_position)
    actor.equipment.reticle.suppressed = true
    actor.equipment.reticle.hide()
    if actor.equipment.reticle.hidden_cursor:
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
        actor.equipment.reticle.hidden_cursor = false
    bar.hide()
    quest_marker.hide()
    ambient_was_visible = dialogue.ambient.visible
    dialogue.ambient.hide()
    $Entry/guard_door.material = null
    if not street:
        $Planning/patrol_map.material = null
        $Planning/command_desk.material = null

func journal_closed():
    actor.enabled = true
    actor.equipment.reticle.suppressed = false
    bar.visible = prompts
    if ambient_was_visible: dialogue.ambient.show()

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
    journal.tracker.hide()
    journal.shortcut.hide()
    journal.note.hide()
    var ready_titles := []
    for data in QuestLog.entries():
        if QuestLog.status(data.id) == "ready": ready_titles.append(data.title)
    if ready_titles.is_empty():
        dialogue.start(Lines.OFFICE)
    else:
        dialogue.start([{"speaker_id":"raymond","display_name":"雷蒙","title":"红穗城驻防军团长","expression":"neutral","text":"报告我收到了。"+ "、".join(ready_titles)+"，结案。报酬记入你的档案。"}])
    await dialogue.closed
    if not QuestLog.offered:
        QuestLog.offer()
        journal.announce("有新委托：按 "+journal.binding("quest_journal")+" 打开任务档案")
    elif not ready_titles.is_empty():
        var delivered := QuestLog.deliver()
        if not delivered.is_empty(): journal.announce("已结案："+ "、".join(delivered))
    journal.refresh_tracker()
    actor.equipment.reticle.suppressed = false
    actor.enabled = true

func _ready() -> void:
    add_child(dialogue)
    add_child(journal)
    journal.opened.connect(journal_opened)
    journal.closed.connect(journal_closed)
    quest_marker.z_index = 25
    quest_marker.size = Vector2(206,23)
    quest_marker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    quest_marker.add_theme_font_size_override("font_size",13)
    quest_marker.add_theme_color_override("font_color",Color("E5BB72"))
    quest_marker.add_theme_color_override("font_outline_color",Color("151820"))
    quest_marker.add_theme_constant_override("outline_size",4)
    add_child(quest_marker)
    quest_marker.hide()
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
    highlight.shader = preload("res://game/world/redwheat/shaders/interaction.gdshader")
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
    update_quest_world()
    var weapon = actor.equipment
    var title = "徒手" if weapon.item < 0 else weapon.NAMES[weapon.item]
    var hint = "Shift 奔跑" if weapon.item < 0 else "持械步行"
    if $Exit.overlaps_body(actor): hint = "E 进门" if street else "E 出门"
    elif near_raymond(): hint = dialogue.binding()+" 与雷蒙交谈"
    elif not street and $Map.overlaps_body(actor) and foot_x <= 342: hint = "E 查看地图"
    elif not street and $Desk.overlaps_body(actor) and foot_x > 342: hint = "E 台灯"
    if not quest_event_near().is_empty(): hint = dialogue.binding()+" "+QUEST_POINTS[quest_event_near()][1]
    bar.visible = prompts and not dialogue.active and not journal.active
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
    if changing or dialogue.active or journal.active or not event.pressed or event.echo: return
    if event.is_action_pressed("quest_journal"):
        get_viewport().set_input_as_handled()
        open_journal()
        return
    if event.is_action_pressed("interact") and not quest_event_near().is_empty():
        var objective := quest_event_near()
        get_viewport().set_input_as_handled()
        if QuestLog.report(objective):
            journal.announce("目标完成：返回雷蒙处交付")
        return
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
                practice = preload("res://game/systems/combat/scripts/practice.gd").new()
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
            get_tree().change_scene_to_file("res://game/world/redwheat/scenes/"+next+".tscn")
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
    var mob = preload("res://game/characters/plague_dead/scenes/plague_dead.tscn").instantiate()
    mob.position = Vector2(x,288)
    mob.facing = -1 if x > actor.position.x else 1
    add_child(mob)
    return mob
