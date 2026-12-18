class_name UIKit
extends RefCounted
## Boîte à outils graphique VIA : couleurs, boutons arrondis, cartes, étincelles, confettis.
## Tout l'habillage visuel de l'application passe par ici : modifier un style ici
## le change partout.

const GOLD := Color(0.98, 0.77, 0.17)
const GOLD_LIGHT := Color(1.0, 0.85, 0.40)
const GOLD_DARK := Color(0.85, 0.63, 0.08)
const WHITE := Color(0.96, 0.98, 1.0)
const MUTED := Color(0.74, 0.82, 0.96)
const ON_GOLD := Color(0.03, 0.10, 0.32)
const NAVY_TOP := Color(0.015, 0.07, 0.24)
const NAVY_BOTTOM := Color(0.04, 0.24, 0.66)
const GREEN := Color(0.25, 0.85, 0.52)
const ORANGE := Color(1.0, 0.62, 0.20)
const RED := Color(0.95, 0.33, 0.38)


# --- Cartes et étiquettes ----------------------------------------------------------------

static func panel_style(bg: Color, radius := 28, border := Color(0, 0, 0, 0),
        border_width := 0, shadow := true, margin := 16) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = bg
    style.set_corner_radius_all(radius)
    if border_width > 0:
        style.border_color = border
        style.set_border_width_all(border_width)
    if shadow:
        style.shadow_color = Color(0.0, 0.03, 0.18, 0.35)
        style.shadow_size = 10
        style.shadow_offset = Vector2(0, 5)
    style.set_content_margin_all(margin)
    return style


static func label(text: String, font_size: int, color := Color(0.96, 0.98, 1.0),
        align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER, shadow := true) -> Label:
    var node := Label.new()
    node.text = text
    node.horizontal_alignment = align
    node.add_theme_font_size_override("font_size", font_size)
    node.add_theme_color_override("font_color", color)
    if shadow:
        node.add_theme_color_override("font_shadow_color", Color(0.0, 0.04, 0.2, 0.5))
        node.add_theme_constant_override("shadow_offset_y", 2)
    node.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return node


## Petite pastille arrondie contenant du texte. Le Label interne s'appelle « Text ».
static func pill(text: String, font_size: int, bg: Color, fg: Color) -> PanelContainer:
    var panel := PanelContainer.new()
    var style := StyleBoxFlat.new()
    style.bg_color = bg
    style.set_corner_radius_all(999)
    style.content_margin_left = 14
    style.content_margin_right = 14
    style.content_margin_top = 3
    style.content_margin_bottom = 3
    panel.add_theme_stylebox_override("panel", style)
    var text_label := label(text, font_size, fg, HORIZONTAL_ALIGNMENT_CENTER, false)
    text_label.name = "Text"
    panel.add_child(text_label)
    panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    return panel


static func set_pill_text(panel: PanelContainer, text: String) -> void:
    var text_label := panel.get_node_or_null("Text") as Label
    if text_label != null:
        text_label.text = text


static func dot(color: Color, px: float) -> Panel:
    var panel := Panel.new()
    var style := StyleBoxFlat.new()
    style.bg_color = color
    style.set_corner_radius_all(int(px))
    panel.add_theme_stylebox_override("panel", style)
    panel.custom_minimum_size = Vector2(px, px)
    panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return panel


static func spacer() -> Control:
    var node := Control.new()
    node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    node.size_flags_vertical = Control.SIZE_EXPAND_FILL
    node.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return node


static func ignore_mouse(node: Node) -> void:
    if node is Control:
        (node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
    for child in node.get_children():
        ignore_mouse(child)


# --- Boutons ----------------------------------------------------------------------------------

static func style_button(button: Button, kind := "gold", font_size := 24) -> void:
    var base := GOLD
    var light := GOLD_LIGHT
    var dark := GOLD_DARK
    var fg := ON_GOLD
    var border := Color(0, 0, 0, 0)
    var border_width := 0
    match kind:
        "blue":
            base = Color(0.17, 0.44, 0.96)
            light = Color(0.30, 0.55, 1.0)
            dark = Color(0.11, 0.31, 0.76)
            fg = WHITE
        "green":
            base = Color(0.20, 0.74, 0.46)
            light = Color(0.30, 0.84, 0.56)
            dark = Color(0.13, 0.58, 0.35)
            fg = Color(0.02, 0.18, 0.10)
        "red":
            base = Color(0.92, 0.32, 0.38)
            light = Color(1.0, 0.43, 0.48)
            dark = Color(0.74, 0.22, 0.28)
            fg = WHITE
        "glass":
            base = Color(1, 1, 1, 0.12)
            light = Color(1, 1, 1, 0.20)
            dark = Color(1, 1, 1, 0.07)
            fg = WHITE
            border = Color(1, 1, 1, 0.28)
            border_width = 2
        "ghost":
            base = Color(1, 1, 1, 0.0)
            light = Color(1, 1, 1, 0.10)
            dark = Color(1, 1, 1, 0.05)
            fg = MUTED
    button.focus_mode = Control.FOCUS_NONE
    button.add_theme_font_size_override("font_size", font_size)
    for color_name in ["font_color", "font_hover_color", "font_pressed_color",
            "font_focus_color", "font_hover_pressed_color"]:
        button.add_theme_color_override(color_name, fg)
    button.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.38))
    button.add_theme_stylebox_override("normal", _button_box(base, border, border_width))
    button.add_theme_stylebox_override("hover", _button_box(light, border, border_width))
    button.add_theme_stylebox_override("pressed", _button_box(dark, border, border_width))
    button.add_theme_stylebox_override("hover_pressed", _button_box(dark, border, border_width))
    button.add_theme_stylebox_override("disabled", _button_box(Color(1, 1, 1, 0.07), Color(1, 1, 1, 0.12), 2, false))
    add_press_feedback(button)


## Bouton à bascule (ex. COURIR) : doré quand il est activé.
static func style_toggle(button: Button, font_size := 22) -> void:
    style_button(button, "blue", font_size)
    for state_name in ["pressed", "hover_pressed"]:
        button.add_theme_stylebox_override(state_name, _button_box(GOLD, Color(0, 0, 0, 0), 0))
    for color_name in ["font_pressed_color", "font_hover_pressed_color"]:
        button.add_theme_color_override(color_name, ON_GOLD)


static func _button_box(color: Color, border: Color, border_width: int, shadow := true) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = color
    style.set_corner_radius_all(999)
    style.content_margin_left = 22
    style.content_margin_right = 22
    style.content_margin_top = 10
    style.content_margin_bottom = 10
    if border_width > 0:
        style.border_color = border
        style.set_border_width_all(border_width)
    if shadow and color.a > 0.5:
        style.shadow_color = Color(0.0, 0.03, 0.18, 0.38)
        style.shadow_size = 8
        style.shadow_offset = Vector2(0, 4)
    return style


## Léger effet « enfoncé » quand on appuie sur un bouton.
static func add_press_feedback(button: BaseButton) -> void:
    if button.has_meta("press_feedback"):
        return
    button.set_meta("press_feedback", true)
    button.pivot_offset = button.size * 0.5
    button.resized.connect(func() -> void: button.pivot_offset = button.size * 0.5)
    button.button_down.connect(func() -> void: _scale_to(button, 0.94))
    button.button_up.connect(func() -> void: _scale_to(button, 1.0))


static func _scale_to(node: Control, factor: float) -> void:
    if not node.is_inside_tree():
        return
    var tween := node.create_tween()
    tween.tween_property(node, "scale", Vector2(factor, factor), 0.08)


## Pulsation douce pour attirer l'œil (bouton de suggestion, par exemple).
static func pulse(node: Control, amount := 0.04, duration := 0.9) -> void:
    node.pivot_offset = node.size * 0.5
    node.resized.connect(func() -> void: node.pivot_offset = node.size * 0.5)
    var tween := node.create_tween().set_loops()
    tween.tween_property(node, "scale", Vector2(1.0 + amount, 1.0 + amount), duration).set_trans(Tween.TRANS_SINE)
    tween.tween_property(node, "scale", Vector2.ONE, duration).set_trans(Tween.TRANS_SINE)


# --- Décors animés -----------------------------------------------------------------------------

## Fond bleu VIA dégradé + halo lumineux + étincelles flottantes.
static func add_background(host: Control, sparkle_count := 22) -> void:
    var background := TextureRect.new()
    background.texture = GradientFactory.vertical(NAVY_TOP, NAVY_BOTTOM)
    _stretch(background)
    host.add_child(background)
    var glow := TextureRect.new()
    glow.texture = GradientFactory.radial(Color(0.30, 0.55, 1.0, 0.35), Color(0.30, 0.55, 1.0, 0.0),
            Vector2(0.5, 0.28), Vector2(1.0, 0.28))
    _stretch(glow)
    host.add_child(glow)
    add_sparkles(host, sparkle_count)


static func add_sparkles(host: Control, count: int) -> void:
    var layer := Control.new()
    layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    host.add_child(layer)
    var area := host.get_viewport_rect().size
    var rng := RandomNumberGenerator.new()
    rng.randomize()
    for i in count:
        var px := rng.randf_range(3.0, 8.0)
        var spark := dot(Color(1, 1, 1, 0.9) if i % 3 != 0 else Color(1.0, 0.88, 0.5, 0.9), px * 0.5)
        var y := rng.randf_range(0.0, area.y)
        spark.position = Vector2(rng.randf_range(0.0, area.x), y)
        spark.modulate.a = 0.0
        layer.add_child(spark)
        var fade := spark.create_tween().set_loops()
        fade.tween_interval(rng.randf_range(0.0, 2.5))
        fade.tween_property(spark, "modulate:a", rng.randf_range(0.35, 0.9), rng.randf_range(1.2, 2.4))
        fade.tween_property(spark, "modulate:a", 0.0, rng.randf_range(1.2, 2.4))
        var drift := spark.create_tween().set_loops()
        var length := rng.randf_range(24.0, 70.0)
        var duration := rng.randf_range(4.0, 8.0)
        drift.tween_property(spark, "position:y", y - length, duration).set_trans(Tween.TRANS_SINE)
        drift.tween_property(spark, "position:y", y, duration).set_trans(Tween.TRANS_SINE)


static func _stretch(rect: TextureRect) -> void:
    rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
    rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    rect.stretch_mode = TextureRect.STRETCH_SCALE


## Gerbe de confettis dorés / bleus / roses, à `at` (coordonnées de `parent`).
static func confetti(parent: Node, at: Vector2, amount := 70) -> void:
    var particles := CPUParticles2D.new()
    particles.position = at
    particles.amount = amount
    particles.one_shot = true
    particles.explosiveness = 0.95
    particles.lifetime = 1.8
    particles.direction = Vector2(0, -1)
    particles.spread = 75.0
    particles.gravity = Vector2(0, 750)
    particles.initial_velocity_min = 380.0
    particles.initial_velocity_max = 780.0
    particles.angular_velocity_min = -360.0
    particles.angular_velocity_max = 360.0
    particles.scale_amount_min = 5.0
    particles.scale_amount_max = 11.0
    var gradient := Gradient.new()
    gradient.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
    gradient.colors = PackedColorArray([GOLD, Color(1, 1, 1), Color(0.35, 0.62, 1.0), GREEN, Color(1.0, 0.5, 0.7)])
    particles.color_initial_ramp = gradient
    parent.add_child(particles)
    particles.emitting = true
    parent.get_tree().create_timer(3.0).timeout.connect(particles.queue_free)


static func minutes_text(minutes: int) -> String:
    if minutes < 60:
        return "il y a %d min" % minutes
    return "il y a %d h" % int(minutes / 60)
