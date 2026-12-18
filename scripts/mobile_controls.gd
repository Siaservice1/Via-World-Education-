extends CanvasLayer
## Commandes tactiles : joystick, COURIR, SAUTER, INTERAGIR / DÉFIER.
## (Le changement d'avatar est maintenant dans la barre de boutons en haut du monde.)

var player: CharacterBody3D
var joystick_value := Vector2.ZERO
var active_touch := -1
var joystick_center := Vector2(120, 0)
var joystick_radius := 64.0
var jump_queued := false
var run_active := false
var jump_button: Button
var run_button: Button
var base_pad: Panel
var knob: Panel
var interact_button: Button
var interact_text: Label
var adventure_world: Node


func _ready() -> void:
    player = get_parent().get_node_or_null("Player")
    _create_ui()
    get_viewport().size_changed.connect(_layout_ui)
    _layout_ui()


func _create_ui() -> void:
    var root := Control.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(root)

    base_pad = _make_disc(Color(1, 1, 1, 0.16), 160, Color(1, 1, 1, 0.40))
    root.add_child(base_pad)
    knob = _make_disc(Color(0.98, 0.77, 0.17, 0.92), 68, Color(1, 1, 1, 0.85))
    root.add_child(knob)

    jump_button = Button.new()
    jump_button.text = "SAUTER"
    jump_button.custom_minimum_size = Vector2(124, 124)
    jump_button.size = Vector2(124, 124)
    UIKit.style_button(jump_button, "gold", 19)
    jump_button.pressed.connect(func() -> void: jump_queued = true)
    root.add_child(jump_button)

    run_button = Button.new()
    run_button.text = "COURIR"
    run_button.toggle_mode = true
    run_button.custom_minimum_size = Vector2(104, 104)
    run_button.size = Vector2(104, 104)
    UIKit.style_toggle(run_button, 18)
    run_button.toggled.connect(func(enabled: bool) -> void: run_active = enabled)
    root.add_child(run_button)

    interact_button = Button.new()
    interact_button.text = "INTERAGIR"
    interact_button.custom_minimum_size = Vector2(250, 78)
    interact_button.size = Vector2(250, 78)
    UIKit.style_button(interact_button, "gold", 27)
    interact_button.pressed.connect(_interact)
    interact_button.visible = false
    root.add_child(interact_button)
    UIKit.pulse(interact_button, 0.05, 0.6)


func _make_disc(color: Color, diameter: float, border: Color) -> Panel:
    var panel := Panel.new()
    panel.custom_minimum_size = Vector2(diameter, diameter)
    panel.size = Vector2(diameter, diameter)
    var style := StyleBoxFlat.new()
    style.bg_color = color
    style.set_corner_radius_all(int(diameter / 2))
    style.border_color = border
    style.set_border_width_all(3)
    panel.add_theme_stylebox_override("panel", style)
    panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return panel


func _layout_ui() -> void:
    if not is_instance_valid(base_pad):
        return
    var screen := get_viewport().get_visible_rect().size
    joystick_center = Vector2(118, screen.y - 140)
    base_pad.position = joystick_center - base_pad.size * 0.5
    knob.position = joystick_center - knob.size * 0.5 + joystick_value * joystick_radius
    jump_button.position = Vector2(screen.x - 150, screen.y - 200)
    run_button.position = Vector2(screen.x - 276, screen.y - 160)
    interact_button.position = Vector2(screen.x * 0.5 - 125, screen.y - 290)


func _input(event: InputEvent) -> void:
    if event is InputEventScreenTouch:
        if event.pressed and event.position.distance_to(joystick_center) < 110 and active_touch == -1:
            active_touch = event.index
            _update_joystick(event.position)
        elif not event.pressed and event.index == active_touch:
            active_touch = -1
            joystick_value = Vector2.ZERO
            _layout_ui()
    elif event is InputEventScreenDrag and event.index == active_touch:
        _update_joystick(event.position)
    elif event is InputEventMouseButton:
        if event.pressed and event.position.distance_to(joystick_center) < 110:
            active_touch = 999
            _update_joystick(event.position)
        elif not event.pressed and active_touch == 999:
            active_touch = -1
            joystick_value = Vector2.ZERO
            _layout_ui()
    elif event is InputEventMouseMotion and active_touch == 999:
        _update_joystick(event.position)


func _update_joystick(position: Vector2) -> void:
    var delta := position - joystick_center
    if delta.length() > joystick_radius:
        delta = delta.normalized() * joystick_radius
    joystick_value = delta / joystick_radius
    knob.position = joystick_center - knob.size * 0.5 + delta


func _process(_delta: float) -> void:
    if is_instance_valid(player):
        player.set_mobile_input(joystick_value, jump_queued, run_active)
    jump_queued = false


func set_adventure_world(world: Node) -> void:
    adventure_world = world


func show_interact_button(enabled: bool) -> void:
    if is_instance_valid(interact_button):
        interact_button.visible = enabled


func set_interact_label(text: String) -> void:
    if is_instance_valid(interact_button):
        interact_button.text = text


func _interact() -> void:
    if is_instance_valid(adventure_world) and adventure_world.has_method("interact"):
        adventure_world.interact()
