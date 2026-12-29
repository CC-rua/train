extends Node2D

@export var street := false
@export var door_x := 72.0
@onready var actor: Sprite2D = $Raymond
@onready var foot_x := actor.position.x

func _process(delta: float) -> void:
    var direction := Input.get_axis("ui_left", "ui_right")
    if direction:
        foot_x = clampf(foot_x + direction * 145.0 * delta, 22, 618)
        actor.flip_h = direction < 0
        actor.position.x = roundf(foot_x)

func _unhandled_key_input(event: InputEvent) -> void:
    if not event.pressed or event.echo:
        return
    match event.keycode:
        KEY_TAB, KEY_E:
            if event.keycode == KEY_E and absf(foot_x - door_x) > 50:
                return
            var next := "office" if street else "street"
            get_tree().change_scene_to_file("res://tests/world/redwheat/" + next + "_study.tscn")
        KEY_SPACE:
            actor.visible = not actor.visible
        KEY_HOME:
            foot_x = 168 if street else 125
            actor.position.x = foot_x
            actor.flip_h = false
