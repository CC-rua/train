extends Node2D
# F6 static frontal preview: B: office/street, Z: 1x/3x.
const NPC := preload("res://game/characters/raymond/scenes/raymond.tscn")
var view_scene: Node
var actor: Node2D
var npc: Node2D
var street := false
var zoomed := false
var preview_camera: Camera2D
var hud: Label

func _ready() -> void:
    hud = Label.new()
    hud.position = Vector2(8, 6)
    hud.add_theme_font_size_override("font_size", 12)
    var layer := CanvasLayer.new()
    layer.layer = 20
    add_child(layer)
    layer.add_child(hud)
    show_scene()

func show_scene() -> void:
    if is_instance_valid(view_scene):
        remove_child(view_scene)
        view_scene.queue_free()
    var path := "res://game/world/redwheat/scenes/redwheat_street.tscn" if street else "res://game/world/redwheat/scenes/raymond_office.tscn"
    var scene := load(path) as PackedScene
    if scene == null:
        push_error("Missing scene: " + path)
        return
    view_scene = scene.instantiate()
    add_child(view_scene)
    # Use the real scene, not a painted approximation. Disable scene controller in preview.
    view_scene.process_mode = Node.PROCESS_MODE_DISABLED
    view_scene.get_node("Transition/Curtain").hide()
    var original_hud := view_scene.get("bar") as Label
    if original_hud != null:
        original_hud.hide()
    actor = view_scene.get_node("PlayerBody")
    actor.set("enabled", false)
    actor.position = Vector2(275, 288) if not street else Vector2(270, 288)
    # If an office NPC is already installed, reuse it instead of duplicating.
    npc = view_scene.get_node_or_null("Raymond")
    if npc == null:
        npc = NPC.instantiate()
        view_scene.add_child(npc)
    npc.position = Vector2(370,288)
    npc.process_mode = Node.PROCESS_MODE_ALWAYS
    preview_camera = Camera2D.new()
    preview_camera.position = Vector2(320,180)
    preview_camera.process_mode = Node.PROCESS_MODE_ALWAYS
    view_scene.add_child(preview_camera)
    preview_camera.make_current()
    apply_zoom()
    update_hud()

func apply_zoom() -> void:
    preview_camera.zoom = Vector2(3,3) if zoomed else Vector2.ONE
    preview_camera.position = Vector2(320,228) if zoomed else Vector2(320,180)

func update_hud() -> void:
    hud.visible = not zoomed
    hud.text = ("Snow street" if street else "Raymond office") + (" | 3x" if zoomed else " | 1x") + " | Front static | B: Background  Z: Zoom"

func _unhandled_key_input(event: InputEvent) -> void:
    if not event is InputEventKey or not event.pressed or event.echo:
        return
    match event.keycode:
        KEY_B:
            street = not street
            show_scene()
        KEY_Z:
            zoomed = not zoomed
            apply_zoom()
            update_hud()
