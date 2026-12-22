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

func _ready() -> void:
    highlight.shader = preload("res://hongsui/interaction.gdshader")
    foot_x = actor.position.x
    update_view()
    $Transition/Curtain.color.a = 1.0
    create_tween().tween_property($Transition/Curtain, "color:a", 0.0, 0.18)

func _process(delta: float) -> void:
    elapsed += delta
    var can_hint := prompts and actor.visible and not changing
    $Entry/guard_door.material = highlight if can_hint and $Exit.overlaps_body($PlayerBody) else null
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
    if changing or not event.pressed or event.echo: return
    match event.keycode:
        KEY_E, KEY_TAB:
            if event.keycode == KEY_E and not $Exit.overlaps_body($PlayerBody):
                if not street:
                    if $Desk.overlaps_body($PlayerBody) and foot_x>342:
                        reading = not reading
                        apply_lights()
                    elif $Map.overlaps_body($PlayerBody):
                        inspecting = not inspecting
                        update_view()
                return
            var next := "raymond_office" if street else "redwheat_street"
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
        KEY_1, KEY_2, KEY_3, KEY_HOME, KEY_END:
            if street:
                foot_x = 960 if event.keycode == KEY_2 else (1600 if event.keycode in [KEY_END,KEY_3] else 240)
                update_view()


