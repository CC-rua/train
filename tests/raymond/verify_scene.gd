extends SceneTree
func _initialize() -> void:
    call_deferred("check")
func key(code: int) -> InputEventKey:
    var e := InputEventKey.new()
    e.keycode = code
    e.pressed = true
    return e
func capture(file: String) -> void:
    if DisplayServer.get_name() == "headless":
        return
    await RenderingServer.frame_post_draw
    var im := root.get_texture().get_image()
    im.save_png("res://qa/previews/raymond/" + file)
func check() -> void:
    var packed := load("res://tests/raymond/idle_test.tscn") as PackedScene
    var scene := packed.instantiate()
    root.add_child(scene)
    await process_frame
    await process_frame
    assert(scene.npc.position.y == scene.actor.position.y)
    var sprite := scene.npc.get_node("Idle") as Sprite2D
    assert(sprite != null and sprite.texture.resource_path.ends_with("raymond_front_v2.png"))
    print("OFFICE: " + str(scene.npc.position) + " | hero " + str(scene.actor.position))
    await capture("godot_office_front_v2_1x.png")
    scene._unhandled_key_input(key(KEY_Z))
    assert(scene.preview_camera.zoom == Vector2(3,3))
    await process_frame
    await capture("godot_office_front_v2_3x.png")
    scene._unhandled_key_input(key(KEY_Z))
    scene._unhandled_key_input(key(KEY_B))
    await process_frame
    assert(scene.street and scene.npc.position.y == scene.actor.position.y)
    print("STREET: " + str(scene.npc.position) + " | hero " + str(scene.actor.position))
    await capture("godot_street_front_v2_1x.png")
    scene._unhandled_key_input(key(KEY_Z))
    await process_frame
    await capture("godot_street_front_v2_3x.png")
    print("Scene QA passed: both backgrounds, shared ground line, 1x/3x, static front.")
    quit()
