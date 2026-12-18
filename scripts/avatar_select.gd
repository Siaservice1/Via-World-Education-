extends Control
## Écran de choix de l'avatar.
##
## Affiché à l'ouverture de l'application, et à nouveau quand le joueur appuie
## sur « AVATAR » dans le monde 3D. Le joueur balaie le carrousel, puis valide.

const WORLD_SCENE := "res://scenes/main.tscn"
const SELECT_SCENE := "res://scenes/avatar_select.tscn"

# --- Palette VIA ---------------------------------------------------------------
const BG_TOP := Color(0.015, 0.07, 0.24)
const BG_BOTTOM := Color(0.04, 0.24, 0.66)
const GOLD := Color(0.98, 0.77, 0.17)
const GOLD_LIGHT := Color(1.0, 0.85, 0.40)
const GOLD_DARK := Color(0.85, 0.63, 0.08)
const TEXT_WHITE := Color(0.96, 0.98, 1.0)
const TEXT_MUTED := Color(0.74, 0.82, 0.96)
const TEXT_ON_GOLD := Color(0.03, 0.10, 0.32)

var carousel: AvatarCarousel
var name_label: Label
var tagline_label: Label

var _dots: Array[Panel] = []
var _dot_styles: Array[StyleBoxFlat] = []
var _leaving := false
var _strip_row: HBoxContainer
var _strip_label: Label


func _ready() -> void:
    _build_background()
    _build_content()

    carousel.index_changed.connect(_on_index_changed)
    carousel.avatar_tapped.connect(_on_avatar_tapped)
    carousel.select(GameState.avatar_index, false)

    Social.roster_changed.connect(_refresh_online_strip)
    _play_intro()


# --- Construction de l'interface -------------------------------------------------

func _build_background() -> void:
    var background := TextureRect.new()
    background.texture = GradientFactory.vertical(BG_TOP, BG_BOTTOM)
    _stretch_full(background)
    add_child(background)

    # Lumière douce en haut de l'écran, pour donner de la profondeur
    var light := TextureRect.new()
    light.texture = GradientFactory.radial(
            Color(0.30, 0.55, 1.0, 0.35), Color(0.30, 0.55, 1.0, 0.0),
            Vector2(0.5, 0.30), Vector2(1.0, 0.30))
    _stretch_full(light)
    add_child(light)
    UIKit.add_sparkles(self, 20)


func _build_content() -> void:
    var margin := MarginContainer.new()
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    margin.add_theme_constant_override("margin_left", 28)
    margin.add_theme_constant_override("margin_right", 28)
    margin.add_theme_constant_override("margin_top", 64)
    margin.add_theme_constant_override("margin_bottom", 48)
    add_child(margin)

    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 10)
    margin.add_child(column)

    # En-tête
    column.add_child(_make_label("VIA", 30, GOLD))
    column.add_child(_make_label("Choisis ton avatar", 46, TEXT_WHITE))
    column.add_child(_make_label("Balaie pour découvrir les personnages", 21, TEXT_MUTED))

    # Carrousel (prend toute la place disponible)
    carousel = AvatarCarousel.new()
    carousel.size_flags_vertical = Control.SIZE_EXPAND_FILL
    carousel.custom_minimum_size = Vector2(0, 320)
    column.add_child(carousel)

    # Nom + description de l'avatar central
    name_label = _make_label("", 40, TEXT_WHITE)
    tagline_label = _make_label("", 22, TEXT_MUTED)
    column.add_child(name_label)
    column.add_child(tagline_label)

    column.add_child(_make_dots())

    column.add_child(_make_name_field())
    column.add_child(_make_online_strip())

    # Boutons
    var confirm_text := "VALIDER MON AVATAR" if GameState.has_entered_world else "ENTRER DANS VIA"
    column.add_child(_make_confirm_button(confirm_text))
    if GameState.has_entered_world:
        column.add_child(_make_cancel_button())


func _make_name_field() -> LineEdit:
    var field := LineEdit.new()
    field.text = GameState.player_name if GameState.player_name != "Explorateur" else ""
    field.placeholder_text = "Ton pseudo"
    field.max_length = 14
    field.alignment = HORIZONTAL_ALIGNMENT_CENTER
    field.custom_minimum_size = Vector2(440, 66)
    field.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    field.add_theme_font_size_override("font_size", 26)
    field.add_theme_color_override("font_color", TEXT_WHITE)
    field.add_theme_color_override("font_placeholder_color", Color(1, 1, 1, 0.45))
    field.add_theme_color_override("caret_color", GOLD)
    field.add_theme_stylebox_override("normal", UIKit.panel_style(Color(1, 1, 1, 0.10), 33, Color(1, 1, 1, 0.25), 2, false, 14))
    field.add_theme_stylebox_override("focus", UIKit.panel_style(Color(1, 1, 1, 0.16), 33, GOLD, 3, false, 14))
    field.text_changed.connect(func(value: String) -> void: GameState.set_player_name(value))
    field.text_submitted.connect(func(_value: String) -> void: field.release_focus())
    return field


## Bandeau « joueurs en ligne » : touche-le pour ouvrir la liste des joueurs.
func _make_online_strip() -> Button:
    var strip := Button.new()
    strip.custom_minimum_size = Vector2(0, 96)
    strip.focus_mode = Control.FOCUS_NONE
    for state_name in ["normal", "hover", "pressed"]:
        var alpha := 0.12 if state_name == "normal" else 0.2
        strip.add_theme_stylebox_override(state_name, UIKit.panel_style(Color(1, 1, 1, alpha), 40, Color(0.35, 0.9, 0.6, 0.6), 2, true, 10))
    UIKit.add_press_feedback(strip)
    strip.pressed.connect(_open_players)

    var row := HBoxContainer.new()
    row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    row.offset_left = 20
    row.offset_right = -20
    row.add_theme_constant_override("separation", 14)
    strip.add_child(row)
    _strip_row = row
    _refresh_online_strip()
    return strip


func _refresh_online_strip() -> void:
    if _strip_row == null:
        return
    for child in _strip_row.get_children():
        _strip_row.remove_child(child)
        child.queue_free()
    var faces := HBoxContainer.new()
    faces.add_theme_constant_override("separation", -18)
    faces.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    var shown := 0
    for id in Social.sorted_ids(true):
        if shown >= 3:
            break
        faces.add_child(RoundAvatar.new().setup(Social.avatar_of(int(id)), 62, Social.status_of(int(id))))
        shown += 1
    _strip_row.add_child(faces)

    var texts := VBoxContainer.new()
    texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    texts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    texts.add_theme_constant_override("separation", 0)
    var online := Social.online_count()
    texts.add_child(_make_label("%d joueur%s en ligne" % [online, "s" if online > 1 else ""], 25, TEXT_WHITE))
    texts.add_child(_make_label("Défie quelqu'un maintenant !", 18, TEXT_MUTED))
    _strip_row.add_child(texts)
    _strip_row.add_child(_make_label("›", 46, GOLD))
    UIKit.ignore_mouse(_strip_row)


func _open_players() -> void:
    if _leaving:
        return
    _leaving = true
    GameState.set_avatar(carousel.selected_index)
    GameState.return_scene = SELECT_SCENE
    var tween := create_tween()
    tween.tween_property(self, "modulate:a", 0.0, 0.2)
    tween.tween_callback(func() -> void: get_tree().change_scene_to_file(Social.PLAYERS_SCENE))


func _make_label(text: String, font_size: int, color: Color) -> Label:
    var label := Label.new()
    label.text = text
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    label.add_theme_font_size_override("font_size", font_size)
    label.add_theme_color_override("font_color", color)
    label.add_theme_color_override("font_shadow_color", Color(0.0, 0.04, 0.2, 0.45))
    label.add_theme_constant_override("shadow_offset_y", 2)
    return label


func _make_dots() -> HBoxContainer:
    var row := HBoxContainer.new()
    row.alignment = BoxContainer.ALIGNMENT_CENTER
    row.add_theme_constant_override("separation", 8)
    row.custom_minimum_size = Vector2(0, 24)
    for i in AvatarCatalog.count():
        var style := StyleBoxFlat.new()
        style.set_corner_radius_all(5)
        var dot := Panel.new()
        dot.custom_minimum_size = Vector2(10, 10)
        dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
        dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
        dot.add_theme_stylebox_override("panel", style)
        row.add_child(dot)
        _dots.append(dot)
        _dot_styles.append(style)
    return row


func _make_confirm_button(text: String) -> Button:
    var button := Button.new()
    button.text = text
    button.focus_mode = Control.FOCUS_NONE
    button.custom_minimum_size = Vector2(440, 74)
    button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    button.add_theme_font_size_override("font_size", 28)
    for color_name in ["font_color", "font_hover_color", "font_pressed_color"]:
        button.add_theme_color_override(color_name, TEXT_ON_GOLD)
    button.add_theme_stylebox_override("normal", _pill_style(GOLD))
    button.add_theme_stylebox_override("hover", _pill_style(GOLD_LIGHT))
    button.add_theme_stylebox_override("pressed", _pill_style(GOLD_DARK))
    button.pressed.connect(_confirm)
    return button


func _make_cancel_button() -> Button:
    var button := Button.new()
    button.text = "Annuler"
    button.flat = true
    button.focus_mode = Control.FOCUS_NONE
    button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    button.add_theme_font_size_override("font_size", 22)
    for color_name in ["font_color", "font_hover_color", "font_pressed_color"]:
        button.add_theme_color_override(color_name, TEXT_MUTED)
    button.pressed.connect(_cancel)
    return button


func _pill_style(color: Color) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = color
    style.set_corner_radius_all(39)
    style.shadow_color = Color(0.0, 0.03, 0.18, 0.40)
    style.shadow_size = 10
    style.shadow_offset = Vector2(0, 5)
    return style


func _stretch_full(control: Control) -> void:
    control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    control.mouse_filter = Control.MOUSE_FILTER_IGNORE
    if control is TextureRect:
        (control as TextureRect).expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        (control as TextureRect).stretch_mode = TextureRect.STRETCH_SCALE


# --- Réactions ----------------------------------------------------------------------

func _on_index_changed(index: int) -> void:
    name_label.text = AvatarCatalog.display_name(index)
    tagline_label.text = AvatarCatalog.tagline(index)
    _fade_in(name_label)
    _fade_in(tagline_label)
    _update_dots(index)


func _on_avatar_tapped(_index: int) -> void:
    _confirm()


func _update_dots(active: int) -> void:
    for i in _dots.size():
        var is_active := i == active
        _dot_styles[i].bg_color = GOLD if is_active else Color(1.0, 1.0, 1.0, 0.35)
        var width := 30.0 if is_active else 10.0
        create_tween().tween_property(_dots[i], "custom_minimum_size:x", width, 0.18)


func _fade_in(label: Label) -> void:
    label.modulate.a = 0.0
    create_tween().tween_property(label, "modulate:a", 1.0, 0.2)


func _play_intro() -> void:
    modulate.a = 0.0
    create_tween().tween_property(self, "modulate:a", 1.0, 0.35)


# --- Validation et navigation ---------------------------------------------------------

func _confirm() -> void:
    if _leaving:
        return
    GameState.set_avatar(carousel.selected_index)
    _go_to_world()


func _cancel() -> void:
    if _leaving:
        return
    _go_to_world()


func _go_to_world() -> void:
    _leaving = true
    GameState.has_entered_world = true
    var tween := create_tween()
    tween.tween_property(self, "modulate:a", 0.0, 0.25)
    tween.tween_callback(_load_world)


func _load_world() -> void:
    get_tree().change_scene_to_file(WORLD_SCENE)


# --- Clavier (essais sur ordinateur) ----------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
    if event.is_action_pressed("ui_left"):
        carousel.step(-1)
    elif event.is_action_pressed("ui_right"):
        carousel.step(1)
    elif event.is_action_pressed("ui_accept"):
        _confirm()
