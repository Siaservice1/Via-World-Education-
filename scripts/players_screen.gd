extends Control
## Rubrique « Joueurs » : tous les joueurs, leur niveau, qui est en ligne,
## une suggestion d'adversaire, et les boutons DUEL / À DEUX.

var _tab := "all"                       # "all" | "online"
var _list: VBoxContainer
var _scroll: ScrollContainer
var _suggest_holder: VBoxContainer
var _online_label: Label
var _stats_label: Label
var _tab_buttons := {}
var _overlay: Control
var _overlay_holder: Control
var _overlay_title: Label
var _overlay_text: Label
var _overlay_button: Button
var _waiting_id := -1
var _leaving := false


func _ready() -> void:
    UIKit.add_background(self, 18)
    _build()
    _build_overlay()
    Social.roster_changed.connect(_refresh)
    Social.invite_answered.connect(_on_invite_answered)
    _refresh()
    modulate.a = 0.0
    create_tween().tween_property(self, "modulate:a", 1.0, 0.3)


# --- Construction --------------------------------------------------------------------------

func _build() -> void:
    var margin := MarginContainer.new()
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    margin.add_theme_constant_override("margin_left", 24)
    margin.add_theme_constant_override("margin_right", 24)
    margin.add_theme_constant_override("margin_top", 52)
    margin.add_theme_constant_override("margin_bottom", 24)
    add_child(margin)

    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 14)
    margin.add_child(column)

    # En-tête : retour + mon niveau
    var header := HBoxContainer.new()
    column.add_child(header)
    var back := Button.new()
    back.text = "‹  Retour"
    back.custom_minimum_size = Vector2(170, 58)
    UIKit.style_button(back, "glass", 22)
    back.pressed.connect(_back)
    header.add_child(back)
    header.add_child(UIKit.spacer())
    header.add_child(UIKit.pill("Niv %d  •  %s" % [GameState.level(), GameState.player_name], 20,
            Color(1, 1, 1, 0.14), UIKit.WHITE))

    # Titre
    column.add_child(UIKit.label("Joueurs", 56, UIKit.WHITE, HORIZONTAL_ALIGNMENT_LEFT))
    var online_row := HBoxContainer.new()
    online_row.add_theme_constant_override("separation", 10)
    online_row.add_child(UIKit.dot(UIKit.GREEN, 9))
    _online_label = UIKit.label("", 22, UIKit.MUTED, HORIZONTAL_ALIGNMENT_LEFT, false)
    online_row.add_child(_online_label)
    column.add_child(online_row)
    _stats_label = UIKit.label("", 18, UIKit.MUTED, HORIZONTAL_ALIGNMENT_LEFT, false)
    column.add_child(_stats_label)

    # Suggestion
    _suggest_holder = VBoxContainer.new()
    column.add_child(_suggest_holder)

    # Onglets
    var tabs := HBoxContainer.new()
    tabs.add_theme_constant_override("separation", 10)
    column.add_child(tabs)
    for key in ["all", "online"]:
        var tab_button := Button.new()
        tab_button.custom_minimum_size = Vector2(0, 56)
        tab_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        tab_button.pressed.connect(_set_tab.bind(key))
        tabs.add_child(tab_button)
        _tab_buttons[key] = tab_button

    # Liste défilante
    _scroll = ScrollContainer.new()
    _scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    _scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    column.add_child(_scroll)
    _list = VBoxContainer.new()
    _list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _list.add_theme_constant_override("separation", 12)
    _scroll.add_child(_list)


func _build_overlay() -> void:
    _overlay = Control.new()
    _overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _overlay.visible = false
    add_child(_overlay)
    var shade := ColorRect.new()
    shade.color = Color(0.01, 0.05, 0.18, 0.86)
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _overlay.add_child(shade)
    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _overlay.add_child(center)
    var card := PanelContainer.new()
    card.custom_minimum_size = Vector2(560, 0)
    card.add_theme_stylebox_override("panel", UIKit.panel_style(Color(0.06, 0.16, 0.42), 36, UIKit.GOLD, 3, true, 28))
    center.add_child(card)
    var box := VBoxContainer.new()
    box.add_theme_constant_override("separation", 14)
    card.add_child(box)
    _overlay_holder = CenterContainer.new()
    _overlay_holder.custom_minimum_size = Vector2(0, 170)
    box.add_child(_overlay_holder)
    _overlay_title = UIKit.label("", 32, UIKit.WHITE)
    _overlay_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    box.add_child(_overlay_title)
    _overlay_text = UIKit.label("", 22, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER, false)
    _overlay_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    box.add_child(_overlay_text)
    _overlay_button = Button.new()
    _overlay_button.custom_minimum_size = Vector2(0, 64)
    _overlay_button.pressed.connect(_close_overlay)
    box.add_child(_overlay_button)


# --- Rafraîchissement ----------------------------------------------------------------------

func _refresh() -> void:
    var online := Social.online_count()
    _online_label.text = "%d joueur%s en ligne maintenant" % [online, "s" if online > 1 else ""]
    _stats_label.text = "Tes duels : %d victoire%s  •  %d défaite%s" % [
            GameState.duel_wins, "s" if GameState.duel_wins > 1 else "",
            GameState.duel_losses, "s" if GameState.duel_losses > 1 else ""]
    _update_tabs(online)
    _refresh_suggestion()
    var keep_scroll := _scroll.scroll_vertical
    for child in _list.get_children():
        child.queue_free()
    var ids := Social.sorted_ids(_tab == "online")
    for id in ids:
        _list.add_child(_make_card(int(id)))
    await get_tree().process_frame
    if is_instance_valid(_scroll):
        _scroll.scroll_vertical = keep_scroll


func _update_tabs(online: int) -> void:
    var labels := {"all": "TOUS (%d)" % Social.count(), "online": "EN LIGNE (%d)" % online}
    for key in _tab_buttons:
        var tab_button: Button = _tab_buttons[key]
        tab_button.text = labels[key]
        UIKit.style_button(tab_button, "gold" if key == _tab else "glass", 21)


func _set_tab(key: String) -> void:
    _tab = key
    _refresh()


func _refresh_suggestion() -> void:
    for child in _suggest_holder.get_children():
        child.queue_free()
    var id := Social.current_suggestion()
    if id == -1:
        return
    var panel := PanelContainer.new()
    panel.add_theme_stylebox_override("panel",
            UIKit.panel_style(Color(0.98, 0.77, 0.17, 0.16), 32, UIKit.GOLD, 3, true, 14))
    _suggest_holder.add_child(panel)
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 16)
    panel.add_child(row)
    row.add_child(RoundAvatar.new().setup(Social.avatar_of(id), 104, "online"))

    var text_column := VBoxContainer.new()
    text_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    text_column.add_theme_constant_override("separation", 4)
    row.add_child(text_column)
    text_column.add_child(UIKit.label("SUGGESTION DU MOMENT", 15, UIKit.GOLD, HORIZONTAL_ALIGNMENT_LEFT, false))
    text_column.add_child(UIKit.label("%s est en ligne" % Social.name_of(id), 28, UIKit.WHITE, HORIZONTAL_ALIGNMENT_LEFT))
    var closeness := "de ton niveau" if absi(Social.level_of(id) - GameState.level()) <= 1 else "niveau %d" % Social.level_of(id)
    text_column.add_child(UIKit.label("Joueur %s. Un duel ?" % closeness, 19, UIKit.MUTED, HORIZONTAL_ALIGNMENT_LEFT, false))
    var button := Button.new()
    button.text = "LANCER UN DUEL"
    button.custom_minimum_size = Vector2(0, 60)
    UIKit.style_button(button, "gold", 22)
    button.pressed.connect(_challenge.bind(id, "duel"))
    text_column.add_child(button)
    UIKit.pulse(button)


func _make_card(id: int) -> PanelContainer:
    var state := Social.status_of(id)
    var border := Color(1, 1, 1, 0.14)
    if state == "online":
        border = Color(0.35, 0.9, 0.6, 0.55)
    var panel := PanelContainer.new()
    panel.add_theme_stylebox_override("panel", UIKit.panel_style(Color(1, 1, 1, 0.09), 30, border, 2, false, 14))
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 14)
    panel.add_child(row)
    row.add_child(RoundAvatar.new().setup(Social.avatar_of(id), 92, state, UIKit.GOLD if state == "online" else Color(1, 1, 1, 0.35)))

    var info := VBoxContainer.new()
    info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    info.add_theme_constant_override("separation", 4)
    row.add_child(info)
    var name_row := HBoxContainer.new()
    name_row.add_theme_constant_override("separation", 10)
    name_row.add_child(UIKit.label(Social.name_of(id), 27, UIKit.WHITE, HORIZONTAL_ALIGNMENT_LEFT))
    name_row.add_child(UIKit.pill("Niv %d" % Social.level_of(id), 16, UIKit.GOLD, UIKit.ON_GOLD))
    info.add_child(name_row)
    var status_color := UIKit.MUTED
    if state == "online":
        status_color = UIKit.GREEN
    elif state == "busy":
        status_color = UIKit.ORANGE
    info.add_child(UIKit.label(Social.status_text(id), 19, status_color, HORIZONTAL_ALIGNMENT_LEFT, false))

    var can_play := state == "online"
    var duel := Button.new()
    duel.text = "DUEL"
    duel.custom_minimum_size = Vector2(112, 62)
    duel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    duel.disabled = not can_play
    UIKit.style_button(duel, "gold", 20)
    duel.pressed.connect(_challenge.bind(id, "duel"))
    row.add_child(duel)
    var together := Button.new()
    together.text = "À DEUX"
    together.custom_minimum_size = Vector2(112, 62)
    together.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    together.disabled = not can_play
    UIKit.style_button(together, "blue", 20)
    together.pressed.connect(_challenge.bind(id, "coop"))
    row.add_child(together)
    return panel


# --- Invitation ------------------------------------------------------------------------------

func _challenge(id: int, mode: String) -> void:
    if _waiting_id != -1:
        return
    _waiting_id = id
    for child in _overlay_holder.get_children():
        child.queue_free()
    var avatar := RoundAvatar.new().setup(Social.avatar_of(id), 150, "online")
    _overlay_holder.add_child(avatar)
    _overlay_title.text = "Invitation envoyée à %s" % Social.name_of(id)
    if mode == "duel":
        _overlay_text.text = "Duel de 5 questions. En attente de sa réponse…"
    else:
        _overlay_text.text = "Défi en équipe de 5 questions. En attente de sa réponse…"
    _overlay_button.text = "ANNULER"
    UIKit.style_button(_overlay_button, "glass", 24)
    _overlay_button.visible = true
    _overlay.visible = true
    _overlay.modulate.a = 0.0
    create_tween().tween_property(_overlay, "modulate:a", 1.0, 0.2)
    var pulse := _overlay_text.create_tween().set_loops()
    pulse.tween_property(_overlay_text, "modulate:a", 0.45, 0.7)
    pulse.tween_property(_overlay_text, "modulate:a", 1.0, 0.7)
    Social.send_invite(id, mode)


func _on_invite_answered(id: int, mode: String, accepted: bool, reason: String) -> void:
    if id != _waiting_id or not _overlay.visible:
        return
    _overlay_text.modulate.a = 1.0
    if accepted:
        _overlay_title.text = "%s a accepté !" % Social.name_of(id)
        _overlay_text.text = "C'est parti…"
        _overlay_button.visible = false
        UIKit.confetti(_overlay, size * Vector2(0.5, 0.45), 50)
        get_tree().create_timer(1.0).timeout.connect(func() -> void:
            if _waiting_id == id and not _leaving:
                _leaving = true
                Social.start_match(id, mode))
    else:
        _overlay_title.text = "Pas cette fois…"
        _overlay_text.text = "%s %s." % [Social.name_of(id), reason]
        _overlay_button.text = "OK"
        UIKit.style_button(_overlay_button, "gold", 24)


func _close_overlay() -> void:
    _waiting_id = -1
    _overlay.visible = false


func _back() -> void:
    if _leaving:
        return
    _leaving = true
    var target := GameState.return_scene
    var tween := create_tween()
    tween.tween_property(self, "modulate:a", 0.0, 0.2)
    tween.tween_callback(func() -> void: get_tree().change_scene_to_file(target))
