extends Node2D

@onready var actor: CharacterBody2D = $PlayerBody
@onready var street := has_node("Dome")
@onready var ration := has_node("Landmarks")
@onready var office := has_node("Raymond")
@export_enum("正常发放", "运输延迟", "停发") var ration_state: int = 0
const RATION_ENTRY_X := 1269.0
const RATION_RETURN_X := 208.0
const RATION_LEDGER_X := 730.0
static var ration_return_pending := false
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
var world_map := preload("res://game/ui/world_map/scripts/world_map.gd").new()
var town_map := preload("res://game/ui/town_map/scripts/town_map.gd").new()
var quest_marker := Label.new()
var ambient_was_visible := false
# These are playable trial interaction points, not the final out-of-city outpost map.
const QUEST_POINTS = {
    "north_arrival": [1720.0, "三号岗哨联络点（试制）"],
    "north_search": [1850.0, "搜寻幸存者（试制）"],
    "grain_check": [730.0, "核对配给站货单"],
    "boiler_check": [940.0, "检查供暖管线"]
}

func quest_event_near() -> String:
    if not street and not ration: return ""
    for data in QuestLog.entries():
        var event: String = QuestLog.current_event(data.id)
        if event == "grain_check":
            if ration and absf(actor.position.x-RATION_LEDGER_X)<45: return event
            continue
        if street and event != "north_arrival" and QUEST_POINTS.has(event) and absf(actor.position.x-QUEST_POINTS[event][0]) < 55:
            return event
    return ""

func update_quest_world():
    if (not street and not ration) or dialogue.active or journal.active or world_map.active or town_map.active or changing: 
        quest_marker.hide()
        return
    if street and absf(actor.position.x-QUEST_POINTS.north_arrival[0]) < 65 and QuestLog.report("north_arrival"):
        journal.announce("任务更新：搜寻幸存者")
    var event := quest_event_near()
    if event.is_empty():
        event = QuestLog.current_event(QuestLog.tracked)
        if not QUEST_POINTS.has(event) or (ration and event!="grain_check"):
            quest_marker.hide()
            return
    var marker_x: float = RATION_ENTRY_X if street and event=="grain_check" else QUEST_POINTS[event][0]
    quest_marker.position = Vector2(marker_x-103,143 if ration else 190)
    quest_marker.text = ("["+dialogue.binding()+"] " if event==quest_event_near() else "◆ ") + ("进入配给站核对货单" if street and event=="grain_check" else QUEST_POINTS[event][1])
    quest_marker.show()

func open_journal():
    if changing or dialogue.active or journal.active or world_map.active or town_map.active: return
    journal.open()

func open_world_map():
    if changing or dialogue.active or journal.active or world_map.active or town_map.active: return
    world_map.open()

func update_town_location():
    if not street: return
    var hatch = $Buildings/ration_hatch
    var center: float = hatch.position.x + hatch.texture.get_width()*0.5
    TownGuide.update_street_poi(absf(actor.position.x-center)<128.0 or absf(actor.position.x-RATION_ENTRY_X)<55.0)

func open_town_map():
    if changing or dialogue.active or journal.active or world_map.active or town_map.active: return
    update_town_location()
    town_map.open()

func switch_to_world_map():
    if town_map.active: town_map.close()
    open_world_map()

func switch_to_town_map():
    if world_map.active: world_map.close()
    open_town_map()

func town_map_opened():
    world_map_opened()

func town_map_closed():
    world_map_closed()

func world_map_opened():
    journal_opened()
    journal.tracker.hide()
    journal.shortcut.hide()
    journal.note.hide()

func world_map_closed():
    journal_closed()
    journal.refresh_tracker()
    journal.note.visible = journal.note_time > 0

func journal_opened():
    world_map.shortcut.hide()
    town_map.shortcut.hide()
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
    if has_node("Entry/guard_door"): $Entry/guard_door.material = null
    if office:
        $Planning/patrol_map.material = null
        $Planning/command_desk.material = null

func journal_closed():
    world_map.shortcut.show()
    town_map.shortcut.show()
    actor.enabled = true
    actor.equipment.reticle.suppressed = false
    bar.visible = prompts
    if ambient_was_visible: dialogue.ambient.show()

func near_raymond() -> bool:
    if not office: return false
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
    world_map.shortcut.hide()
    town_map.shortcut.hide()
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
    world_map.shortcut.show()
    town_map.shortcut.show()
    actor.equipment.reticle.suppressed = false
    actor.enabled = true

func _ready() -> void:
    TownGuide.enter_scene(scene_file_path)
    add_child(dialogue)
    add_child(journal)
    add_child(world_map)
    add_child(town_map)
    town_map.opened.connect(town_map_opened)
    town_map.closed.connect(town_map_closed)
    town_map.railway_requested.connect(switch_to_world_map)
    world_map.town_requested.connect(switch_to_town_map)
    world_map.opened.connect(world_map_opened)
    world_map.closed.connect(world_map_closed)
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
    if street and ration_return_pending:
        actor.teleport(Vector2(RATION_ENTRY_X,288))
        actor.sprite.flip_h = true
        ration_return_pending = false
    if street: spawn_dead(660)
    if ration:
        actor.sprite.flip_h = false
        set_ration_state(ration_state)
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
    update_town_location()
    update_quest_world()
    var weapon = actor.equipment
    var title = "徒手" if weapon.item < 0 else weapon.NAMES[weapon.item]
    var hint = "Shift 奔跑" if weapon.item < 0 else "持械步行"
    if ration:
        if near_ration_return(): hint = dialogue.binding()+" 返回红穗雪街"
        elif not blocked_ration_exit().is_empty(): hint = blocked_ration_exit()+" · 暂未开放"
        elif absf(actor.position.x-RATION_LEDGER_X)<45: hint = "配给站货单"
    elif street and near_ration_entry():
        hint = dialogue.binding()+" 进入配给站" if ration_link_open() else "配给站入口 · 暂未开放"
    elif $Exit.overlaps_body(actor): hint = "E 进门" if street else "E 出门"
    elif near_raymond(): hint = dialogue.binding()+" 与雷蒙交谈"
    elif office and $Map.overlaps_body(actor) and foot_x <= 342: hint = dialogue.binding()+" 查看铁路大地图"
    elif office and $Desk.overlaps_body(actor) and foot_x > 342: hint = "E 台灯"
    if not quest_event_near().is_empty(): hint = dialogue.binding()+" "+QUEST_POINTS[quest_event_near()][1]
    bar.visible = prompts and not dialogue.active and not journal.active and not world_map.active and not town_map.active
    bar.text = "【%s】 WASD 移动   E 交互   1 短兵   2 长兵   3 枪械   0 收起    %s" % [title,hint]
    elapsed += delta
    var can_hint := bar.visible and actor.visible and not changing and not near_raymond()
    if has_node("Entry/guard_door"):
        $Entry/guard_door.material = highlight if can_hint and $Exit.overlaps_body($PlayerBody) else null
    if street:
        $Buildings/RationEntrance.frame = 1 if (near_ration_entry() and ration_link_open()) else 0
        $Buildings/RationEntrance.material = highlight if can_hint and near_ration_entry() and ration_link_open() else null
    if ration:
        $Entry/SillTop.modulate = Color(1.35,1.25,0.85) if can_hint and near_ration_return() else Color.WHITE
        var gated := blocked_ration_exit() if can_hint else ""
        $Gates/NorthGateSign.visible = gated=="农业穹顶"
        $Gates/EastGateSign.visible = gated=="锅炉厂"
        $Gates/SilosSign.visible = gated=="粮仓"
    if weapon.item >= 4:
        var status = "换弹中" if weapon.action == "reload" else ("空仓" if weapon.rounds[weapon.item]==0 else ("精瞄" if weapon.aiming else "普通"))
        bar.text = "【%s】 %d / %d   %s   左键射击   按住右键瞄准   R 换弹   T 练习靶   0 收起   %s" % [title,weapon.rounds[weapon.item],weapon.reserve[weapon.item],status,hint]
    elif weapon.item >= 0:
        bar.text = "【%s】 左键攻击   1 / 2 / 3 换武器   T 练习靶   0 收起   %s" % [title,hint]
    if street and actor.wounds>0: bar.text += "   伤口 %d"%actor.wounds
    for ob in $Foreground.get_children():
        var distance := absf(foot_x - ob.position.x - ob.texture.get_width() * 0.5)
        var near_exit := office and absf(foot_x - 72.0) < 52
        var fade := occlusion and (distance < 47 or near_exit)
        ob.modulate.a = move_toward(ob.modulate.a, 0.15 if fade else 1.0, delta * 5.0)
    if office:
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
    if ration:
        var left := clampi(roundi(foot_x)-320,0,640)
        $Camera2D.position.x = left+320
        # Source plates are clipped to fixed openings. Shift only within safe overscan.
        $Landmarks/NorthView/Plate.position.x = -100+clampf((left-320)*0.4,-16,16)
        $Landmarks/EastView/Plate.position.x = -107+clampf((left-320)*0.25,-14,14)
    if office:
        $Planning/patrol_map.scale = Vector2.ONE * (1.28 if inspecting else 1.0)
        $Planning/patrol_map.position = Vector2(179,47) if inspecting else Vector2(208,62)
        $Planning/patrol_map.z_index = 3 if inspecting else -19

func apply_lights() -> void:
    if ration:
        for lamp in $Lamps.get_children():
            if lamp.name.begins_with("Glow"): lamp.visible = lighting
        return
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
    if changing or dialogue.active or journal.active or world_map.active or town_map.active or not event.pressed or event.echo: return
    if event.is_action_pressed("town_map"):
        get_viewport().set_input_as_handled()
        open_town_map()
        return
    if event.is_action_pressed("world_map"):
        get_viewport().set_input_as_handled()
        open_world_map()
        return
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
    if event.is_action_pressed("interact"):
        if street and near_ration_entry():
            get_viewport().set_input_as_handled()
            if ration_link_open(): await change_area("ration_courtyard")
            return
        if ration:
            get_viewport().set_input_as_handled()
            if near_ration_return() and ration_link_open():
                ration_return_pending = true
                await change_area("redwheat_street")
            elif not blocked_ration_exit().is_empty(): journal.announce(blocked_ration_exit()+"暂未开放")
            return
    if event.keycode == KEY_E and not event.is_action_pressed("interact"): return
    match KEY_E if event.is_action_pressed("interact") else event.keycode:
        KEY_P:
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
            if ration: return
            if event.is_action_pressed("interact") and not $Exit.overlaps_body($PlayerBody):
                if office:
                    if near_raymond():
                        get_viewport().set_input_as_handled()
                        talk()
                    elif $Desk.overlaps_body($PlayerBody) and foot_x>342:
                        reading = not reading
                        apply_lights()
                    elif $Map.overlaps_body($PlayerBody):
                        get_viewport().set_input_as_handled()
                        open_world_map()
                return
            var next := "raymond_office" if street else "redwheat_street"
            await change_area(next)
        KEY_SPACE: actor.visible = not actor.visible
        KEY_F: $Foreground.visible = not $Foreground.visible
        KEY_H: prompts = not prompts
        KEY_L:
            lighting = not lighting
            apply_lights()
        KEY_V:
            if street:
                $Supplies/Steam.visible = not $Supplies/Steam.visible
            elif office:
                flicker = not flicker
                apply_lights()
        KEY_N:
            if street:
                $Weather.visible = not $Weather.visible
            elif office:
                $Window/Glass.visible = not $Window/Glass.visible
        KEY_O: occlusion = not occlusion
        KEY_HOME, KEY_END:
            if street or ration:
                foot_x = (1200 if ration else 1600) if event.keycode == KEY_END else 240
                update_view()

func near_ration_entry() -> bool:
    return street and absf(actor.position.x-RATION_ENTRY_X)<=24.0

func near_ration_return() -> bool:
    return ration and absf(actor.position.x-RATION_RETURN_X)<=28.0 and actor.position.y>=282.0

func ration_link_open() -> bool:
    return TownGuide.edge_open(TownGuide.edge_between("street","ration"))

func blocked_ration_exit() -> String:
    if not ration: return ""
    var x := actor.position.x
    var y := actor.position.y
    if absf(x-410.0)<36 and y<282: return "农业穹顶"
    if absf(x-900.0)<40: return "锅炉厂"
    if absf(x-830.0)<43 and y>=292: return "粮仓"
    return ""

func change_area(next: String):
    if changing: return
    ammo = [actor.equipment.rounds, actor.equipment.reserve]
    carried = actor.equipment.item
    changing = true
    actor.enabled = false
    actor.teleport(actor.global_position)
    if street and next=="ration_courtyard":
        $Buildings/RationEntrance.frame = 1
        await get_tree().create_timer(0.12).timeout
    await create_tween().tween_property($Transition/Curtain, "color:a", 1.0, 0.18).finished
    var error := get_tree().change_scene_to_file("res://game/world/redwheat/scenes/"+next+".tscn")
    if error!=OK:
        ration_return_pending = false
        changing=false
        actor.enabled=true
        create_tween().tween_property($Transition/Curtain,"color:a",0.0,0.18)

# Visual states are authored combinations, independent from future inventory and trade.
func set_ration_state(value: int):
    ration_state = clampi(value,0,2)
    if not ration: return
    for n in $Stock.get_children():
        if n.name.begins_with("Bread"):
            var number := int(str(n.name).trim_prefix("Bread"))
            n.visible = ration_state==0 or (ration_state==1 and number in [4,5,7,8,9])
        else: n.visible = ration_state!=2
    $Staff.visible = ration_state!=2
    $Counter/Punch1.visible = ration_state!=2
    $Counter/Balance1.visible = ration_state!=2
    $Counter/Ledger1.visible = true # the records remain accessible even during a suspension
    $Loading/Cargo1.visible = ration_state==0

func spawn_dead(x: float):
    var mob = preload("res://game/characters/plague_dead/scenes/plague_dead.tscn").instantiate()
    mob.position = Vector2(x,288)
    mob.facing = -1 if x > actor.position.x else 1
    add_child(mob)
    return mob
