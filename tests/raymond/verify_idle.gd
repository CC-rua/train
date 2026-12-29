extends SceneTree
func _initialize() -> void:
    call_deferred("check")
func check() -> void:
    var npc := (load("res://game/characters/raymond/scenes/raymond.tscn") as PackedScene).instantiate()
    root.add_child(npc)
    var s := npc.get_node("Idle") as Sprite2D
    assert(s != null)
    assert(s.texture.get_size() == Vector2(128,144))
    assert(s.texture.resource_path == "res://game/characters/raymond/art/raymond_front_v2.png")
    var initial := s.transform
    var texture := s.texture
    assert(s.position == Vector2(0,-60))
    await create_timer(2.1).timeout
    assert(s.transform == initial and s.texture == texture)
    assert(npc.find_children("*","AnimatedSprite2D",true,false).is_empty())
    print("Raymond front static: 128x144 texture, fixed anchor, no animation.")
    quit()
