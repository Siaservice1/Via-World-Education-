extends Control
## Match contre un autre joueur : DUEL (qui marque le plus de points) ou
## DÉFI EN ÉQUIPE (on additionne les points, le partenaire peut souffler un indice).
## 5 questions, 12 secondes chacune. L'adversaire est simulé (voir social.gd).

const QUESTION_COUNT := 5
const TIME_PER_QUESTION := 12.0
const PLAYERS_SCENE := "res://scenes/players.tscn"
const WORLD_SCENE := "res://scenes/main.tscn"

var opp_id := 0
var mode := "duel"
var questions: Array = []
var idx := -1
var my_score := 0
var opp_score := 0
var team_score := 0
var my_correct := 0
var opp_correct := 0
var time_left := 0.0
var answered := false
var running := false
var opp_time := 0.0
var opp_choice := -1
var opp_done := false
var hint_used := false
var hint_choice := -1
var _leaving := false

var main_margin: MarginContainer
var my_score_label: Label
var opp_score_label: Label
var center_label: Label
var team_label: Label
var timer_bar: ProgressBar
var bar_fill: StyleBoxFlat
var question_card: PanelContainer
var question_label: Label
var answer_buttons: Array[Button] = []
var answer_texts: Array[Label] = []
var answer_tags: Array[Label] = []
var opp_status: Label
var hint_button: Button
var feedback_panel: PanelContainer
var feedback_title: Label
var feedback_text: Label
var next_button: Button
var intro: Control


func _ready() -> void:
    Social.suppress_invites = true
    var pending := GameState.pending_match
    opp_id = clampi(int(pending.get("opponent", 0)), 0, Social.count() - 1)
    mode = str(pending.get("mode", "duel"))
    Social.lock(opp_id)
    questions = QuizBank.random_set(QUESTION_COUNT)
    UIKit.add_background(self, 14)
    _build()
    await _play_intro()
    running = true
    _next_question()


func _exit_tree() -> void:
    Social.suppress_invites = false
    Social.release(opp_id)


# --- Construction de l'interface --------------------------------------------------------------

func _build() -> void:
    main_margin = MarginContainer.new()
    main_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    main_margin.add_theme_constant_override("margin_left", 24)
    main_margin.add_theme_constant_override("margin_right", 24)
    main_margin.add_theme_constant_override("margin_top", 48)
    main_margin.add_theme_constant_override("margin_bottom", 24)
    add_child(main_margin)
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 14)
    main_margin.add_child(column)

    # En-tête : moi — question — adversaire
    var header := HBoxContainer.new()
    column.add_child(header)
    header.add_child(_side_box(GameState.avatar_index, GameState.player_name, true))
    var middle := VBoxContainer.new()
    middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    middle.alignment = BoxContainer.ALIGNMENT_CENTER
    header.add_child(middle)
    middle.add_child(UIKit.label("DUEL" if mode == "duel" else "DÉFI EN ÉQUIPE", 21, UIKit.GOLD))
    center_label = UIKit.label("", 28, UIKit.WHITE)
    middle.add_child(center_label)
    team_label = UIKit.label("Équipe : 0", 24, UIKit.GREEN)
    team_label.visible = mode == "coop"
    middle.add_child(team_label)
    header.add_child(_side_box(Social.avatar_of(opp_id), Social.name_of(opp_id), false))

    # Chronomètre
    timer_bar = ProgressBar.new()
    timer_bar.min_value = 0.0
    timer_bar.max_value = TIME_PER_QUESTION
    timer_bar.value = TIME_PER_QUESTION
    timer_bar.show_percentage = false
    timer_bar.custom_minimum_size = Vector2(0, 20)
    var bar_bg := StyleBoxFlat.new()
    bar_bg.bg_color = Color(1, 1, 1, 0.14)
    bar_bg.set_corner_radius_all(10)
    bar_fill = StyleBoxFlat.new()
    bar_fill.bg_color = UIKit.GOLD
    bar_fill.set_corner_radius_all(10)
    timer_bar.add_theme_stylebox_override("background", bar_bg)
    timer_bar.add_theme_stylebox_override("fill", bar_fill)
    column.add_child(timer_bar)

    # Question
    question_card = PanelContainer.new()
    question_card.custom_minimum_size = Vector2(0, 190)
    question_card.add_theme_stylebox_override("panel",
            UIKit.panel_style(Color(1, 1, 1, 0.12), 32, Color(1, 1, 1, 0.22), 2, true, 22))
    column.add_child(question_card)
    question_label = UIKit.label("", 31, UIKit.WHITE)
    question_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    question_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    question_card.add_child(question_label)

    opp_status = UIKit.label("", 20, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER, false)
    column.add_child(opp_status)

    # Réponses
    for i in 3:
        column.add_child(_make_answer_button(i))

    # Indice (défi en équipe)
    hint_button = Button.new()
    hint_button.custom_minimum_size = Vector2(0, 60)
    UIKit.style_button(hint_button, "blue", 21)
    hint_button.pressed.connect(_on_hint)
    hint_button.visible = false
    column.add_child(hint_button)

    # Retour après réponse
    feedback_panel = PanelContainer.new()
    feedback_panel.add_theme_stylebox_override("panel",
            UIKit.panel_style(Color(0.03, 0.10, 0.30, 0.94), 30, UIKit.GOLD, 3, true, 18))
    feedback_panel.visible = false
    column.add_child(feedback_panel)
    var feedback_box := VBoxContainer.new()
    feedback_box.add_theme_constant_override("separation", 8)
    feedback_panel.add_child(feedback_box)
    feedback_title = UIKit.label("", 30, UIKit.GREEN, HORIZONTAL_ALIGNMENT_LEFT)
    feedback_box.add_child(feedback_title)
    feedback_text = UIKit.label("", 20, UIKit.WHITE, HORIZONTAL_ALIGNMENT_LEFT, false)
    feedback_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    feedback_box.add_child(feedback_text)
    next_button = Button.new()
    next_button.custom_minimum_size = Vector2(0, 62)
    UIKit.style_button(next_button, "gold", 24)
    next_button.pressed.connect(_on_next)
    feedback_box.add_child(next_button)

    column.add_child(UIKit.spacer())
    var quit := Button.new()
    quit.text = "Abandonner le match"
    quit.custom_minimum_size = Vector2(0, 44)
    UIKit.style_button(quit, "ghost", 18)
    quit.pressed.connect(func() -> void: _go(PLAYERS_SCENE))
    column.add_child(quit)


func _side_box(avatar: int, display_name: String, is_me: bool) -> VBoxContainer:
    var box := VBoxContainer.new()
    box.custom_minimum_size = Vector2(150, 0)
    box.add_theme_constant_override("separation", 2)
    box.add_child(RoundAvatar.new().setup(avatar, 84, "none", UIKit.GOLD if is_me else Color(0.5, 0.75, 1.0)))
    box.add_child(UIKit.label(display_name, 20, UIKit.WHITE))
    var score := UIKit.label("0", 30, UIKit.GOLD)
    box.add_child(score)
    if is_me:
        my_score_label = score
    else:
        opp_score_label = score
    return box


func _make_answer_button(i: int) -> Button:
    var button := Button.new()
    button.focus_mode = Control.FOCUS_NONE
    button.custom_minimum_size = Vector2(0, 98)
    button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _style_answer(button, "idle")
    UIKit.add_press_feedback(button)

    var badge := Panel.new()
    var badge_style := StyleBoxFlat.new()
    badge_style.bg_color = Color(1, 1, 1, 0.16)
    badge_style.set_corner_radius_all(23)
    badge.add_theme_stylebox_override("panel", badge_style)
    badge.anchor_top = 0.5
    badge.anchor_bottom = 0.5
    badge.offset_left = 18
    badge.offset_right = 64
    badge.offset_top = -23
    badge.offset_bottom = 23
    var letter := UIKit.label(["A", "B", "C"][i], 26, UIKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER, false)
    letter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    badge.add_child(letter)
    button.add_child(badge)

    var text := UIKit.label("", 24, UIKit.WHITE, HORIZONTAL_ALIGNMENT_LEFT, false)
    text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    text.anchor_right = 1.0
    text.anchor_bottom = 1.0
    text.offset_left = 80
    text.offset_right = -150
    button.add_child(text)

    var tag := UIKit.label("", 17, UIKit.GOLD, HORIZONTAL_ALIGNMENT_RIGHT, false)
    tag.anchor_left = 1.0
    tag.anchor_right = 1.0
    tag.anchor_bottom = 1.0
    tag.offset_left = -150
    tag.offset_right = -18
    tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    button.add_child(tag)

    button.pressed.connect(_on_answer.bind(i))
    answer_buttons.append(button)
    answer_texts.append(text)
    answer_tags.append(tag)
    return button


func _style_answer(button: Button, state: String) -> void:
    var bg := Color(1, 1, 1, 0.10)
    var border := Color(1, 1, 1, 0.25)
    match state:
        "correct":
            bg = Color(0.16, 0.60, 0.36, 0.96)
            border = Color(0.55, 1.0, 0.75)
        "wrong":
            bg = Color(0.80, 0.25, 0.32, 0.96)
            border = Color(1.0, 0.62, 0.64)
        "dim":
            bg = Color(1, 1, 1, 0.05)
            border = Color(1, 1, 1, 0.10)
    var hover_bg := bg.lightened(0.14) if state == "idle" else bg
    button.add_theme_stylebox_override("normal", UIKit.panel_style(bg, 30, border, 2, false, 10))
    button.add_theme_stylebox_override("hover", UIKit.panel_style(hover_bg, 30, border, 2, false, 10))
    button.add_theme_stylebox_override("pressed", UIKit.panel_style(bg.darkened(0.12), 30, border, 2, false, 10))
    button.add_theme_stylebox_override("disabled", UIKit.panel_style(bg, 30, border, 2, false, 10))


# --- Introduction « VS » -----------------------------------------------------------------------

func _play_intro() -> void:
    intro = Control.new()
    intro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(intro)
    var shade := ColorRect.new()
    shade.color = Color(0.02, 0.07, 0.22, 1.0)
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    intro.add_child(shade)
    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    intro.add_child(center)
    var box := VBoxContainer.new()
    box.add_theme_constant_override("separation", 26)
    center.add_child(box)

    var title := UIKit.label("DUEL" if mode == "duel" else "DÉFI EN ÉQUIPE", 52, UIKit.GOLD)
    box.add_child(title)
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 20)
    row.alignment = BoxContainer.ALIGNMENT_CENTER
    box.add_child(row)
    var me := _intro_player(GameState.avatar_index, GameState.player_name, GameState.level())
    var versus := UIKit.label("VS" if mode == "duel" else "+", 72, UIKit.GOLD)
    var other := _intro_player(Social.avatar_of(opp_id), Social.name_of(opp_id), Social.level_of(opp_id))
    row.add_child(me)
    row.add_child(versus)
    row.add_child(other)
    var subtitle_text := "5 questions • 12 secondes chacune • réponds vite !"
    if mode == "coop":
        subtitle_text = "Réussissez ensemble ! Tu peux demander un indice à %s." % Social.name_of(opp_id)
    var subtitle := UIKit.label(subtitle_text, 22, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER, false)
    subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    subtitle.custom_minimum_size = Vector2(560, 0)
    box.add_child(subtitle)

    var order := [title, me, other, versus, subtitle]
    for n in order.size():
        var node: Control = order[n]
        node.modulate.a = 0.0
        create_tween().tween_property(node, "modulate:a", 1.0, 0.35).set_delay(0.12 + 0.28 * n)
    await get_tree().create_timer(2.3).timeout
    var fade := create_tween()
    fade.tween_property(intro, "modulate:a", 0.0, 0.3)
    await fade.finished
    intro.queue_free()


func _intro_player(avatar: int, display_name: String, level: int) -> VBoxContainer:
    var box := VBoxContainer.new()
    box.custom_minimum_size = Vector2(200, 0)
    box.add_theme_constant_override("separation", 6)
    box.add_child(RoundAvatar.new().setup(avatar, 190))
    box.add_child(UIKit.label(display_name, 30, UIKit.WHITE))
    box.add_child(UIKit.label("Niveau %d" % level, 20, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER, false))
    return box


# --- Déroulement des questions -------------------------------------------------------------------

func _next_question() -> void:
    idx += 1
    if idx >= questions.size():
        _finish()
        return
    answered = false
    hint_used = false
    hint_choice = -1
    time_left = TIME_PER_QUESTION
    var q: Dictionary = questions[idx]
    var correct := int(q["c"])

    # Réaction simulée de l'adversaire
    var speed := Social.speed_of(opp_id)
    opp_time = randf_range(3.0, 9.0) * (1.35 - speed)
    opp_done = false
    if randf() < Social.skill_of(opp_id):
        opp_choice = correct
    else:
        opp_choice = _random_wrong(correct)

    center_label.text = "Question %d / %d" % [idx + 1, questions.size()]
    question_label.text = str(q["q"])
    var answers: Array = q["a"]
    for i in answer_buttons.size():
        answer_texts[i].text = str(answers[i])
        answer_tags[i].text = ""
        answer_buttons[i].disabled = false
        answer_buttons[i].scale = Vector2.ONE
        _style_answer(answer_buttons[i], "idle")
    feedback_panel.visible = false
    hint_button.visible = mode == "coop"
    hint_button.disabled = false
    hint_button.text = "DEMANDER UN INDICE À %s" % Social.name_of(opp_id).to_upper()
    opp_status.text = "%s réfléchit…" % Social.name_of(opp_id)
    opp_status.add_theme_color_override("font_color", UIKit.MUTED)
    timer_bar.value = TIME_PER_QUESTION
    bar_fill.bg_color = UIKit.GOLD
    question_card.modulate.a = 0.0
    create_tween().tween_property(question_card, "modulate:a", 1.0, 0.25)


func _random_wrong(correct: int) -> int:
    var wrong: Array = []
    for i in 3:
        if i != correct:
            wrong.append(i)
    return int(wrong[randi() % wrong.size()])


func _process(delta: float) -> void:
    if not running or answered:
        return
    time_left -= delta
    timer_bar.value = maxf(time_left, 0.0)
    if time_left < 4.0:
        bar_fill.bg_color = UIKit.RED
    var elapsed := TIME_PER_QUESTION - time_left
    if not opp_done and elapsed >= opp_time:
        opp_done = true
        opp_status.text = "%s a répondu" % Social.name_of(opp_id)
        opp_status.add_theme_color_override("font_color", UIKit.GREEN)
    if time_left <= 0.0:
        _on_answer(-1)


func _on_hint() -> void:
    if answered or hint_used:
        return
    hint_used = true
    hint_button.disabled = true
    var correct := int(questions[idx]["c"])
    if randf() < Social.skill_of(opp_id):
        hint_choice = correct
    else:
        hint_choice = _random_wrong(correct)
    opp_choice = hint_choice        # le partenaire répond comme il te l'a soufflé
    answer_tags[hint_choice].text = "%s pense ça" % Social.name_of(opp_id)
    opp_status.text = "%s te souffle une idée (elle peut se tromper)" % Social.name_of(opp_id)
    opp_status.add_theme_color_override("font_color", UIKit.GOLD)


func _on_answer(choice: int) -> void:
    if answered or not running:
        return
    answered = true
    var correct := int(questions[idx]["c"])
    var is_right := choice == correct
    var remaining := maxf(time_left, 0.0)

    var gain := 0
    if is_right:
        gain = 100 + int(50.0 * remaining / TIME_PER_QUESTION)
        if hint_used:
            gain = maxi(gain - 40, 60)
        my_correct += 1
    var opp_right := opp_choice == correct
    var opp_gain := 0
    if opp_right:
        opp_gain = 100 + int(50.0 * maxf(TIME_PER_QUESTION - opp_time, 0.0) / TIME_PER_QUESTION)
        opp_correct += 1
    var synergy := 0
    if mode == "duel":
        my_score += gain
        opp_score += opp_gain
    else:
        if is_right and opp_right:
            synergy = 50
        team_score += gain + opp_gain + synergy

    # Habillage de la correction
    for i in answer_buttons.size():
        answer_buttons[i].disabled = true
        if i == correct:
            _style_answer(answer_buttons[i], "correct")
        elif i == choice:
            _style_answer(answer_buttons[i], "wrong")
        else:
            _style_answer(answer_buttons[i], "dim")
        if i == opp_choice:
            answer_tags[i].text = Social.name_of(opp_id)
        elif i != hint_choice:
            answer_tags[i].text = ""
    if is_right:
        _pop(answer_buttons[correct])
        UIKit.confetti(self, answer_buttons[correct].global_position + answer_buttons[correct].size * 0.5, 26)

    _update_scores()
    _show_feedback(choice, is_right, gain, opp_right, opp_gain, synergy)


func _update_scores() -> void:
    if mode == "duel":
        my_score_label.text = str(my_score)
        opp_score_label.text = str(opp_score)
        _pop(my_score_label)
    else:
        my_score_label.text = "%d bonne%s" % [my_correct, "s" if my_correct > 1 else ""]
        opp_score_label.text = "%d bonne%s" % [opp_correct, "s" if opp_correct > 1 else ""]
        team_label.text = "Équipe : %d" % team_score
        _pop(team_label)


func _show_feedback(choice: int, is_right: bool, gain: int, opp_right: bool, opp_gain: int, synergy: int) -> void:
    var opp_name := Social.name_of(opp_id)
    if is_right:
        feedback_title.text = "Bonne réponse !  +%d" % gain
        feedback_title.add_theme_color_override("font_color", UIKit.GREEN)
    elif choice == -1:
        feedback_title.text = "Temps écoulé !"
        feedback_title.add_theme_color_override("font_color", UIKit.ORANGE)
    else:
        feedback_title.text = "Raté…"
        feedback_title.add_theme_color_override("font_color", UIKit.RED)
    var lines := str(questions[idx]["fact"])
    if opp_right:
        lines += "\n%s a eu bon  (+%d)" % [opp_name, opp_gain]
    else:
        lines += "\n%s s'est trompé(e)." % opp_name
    if synergy > 0:
        lines += "\nSynergie d'équipe : +%d !" % synergy
    feedback_text.text = lines
    next_button.text = "VOIR LE RÉSULTAT" if idx >= questions.size() - 1 else "QUESTION SUIVANTE"
    hint_button.visible = false
    feedback_panel.visible = true
    feedback_panel.modulate.a = 0.0
    create_tween().tween_property(feedback_panel, "modulate:a", 1.0, 0.25)


func _on_next() -> void:
    feedback_panel.visible = false
    _next_question()


func _pop(node: Control) -> void:
    node.pivot_offset = node.size * 0.5
    var tween := create_tween()
    tween.tween_property(node, "scale", Vector2(1.08, 1.08), 0.12)
    tween.tween_property(node, "scale", Vector2.ONE, 0.14)


# --- Résultats ------------------------------------------------------------------------------------

func _finish() -> void:
    running = false
    var result := "coop"
    var xp_gain := 0
    var title := ""
    var title_color := UIKit.GOLD
    var stars_earned := 0
    var quote := ""
    var opp_name := Social.name_of(opp_id)
    if mode == "duel":
        if my_score > opp_score:
            result = "win"
            xp_gain = 60 + 5 * my_correct
            title = "VICTOIRE !"
            quote = "« Bien joué ! On se fait une revanche ? »"
        elif my_score == opp_score:
            result = "draw"
            xp_gain = 35 + 5 * my_correct
            title = "ÉGALITÉ !"
            title_color = UIKit.WHITE
            quote = "« Quel suspense ! On refait ça ? »"
        else:
            result = "lose"
            xp_gain = 25 + 5 * my_correct
            title = "BELLE PARTIE !"
            title_color = UIKit.MUTED
            quote = "« Bravo, tu progresses vite ! Revanche ? »"
    else:
        if team_score >= 1000:
            stars_earned = 3
        elif team_score >= 700:
            stars_earned = 2
        elif team_score >= 400:
            stars_earned = 1
        xp_gain = 50 + 10 * my_correct
        title = "DÉFI RÉUSSI !" if stars_earned >= 1 else "ON Y ARRIVERA !"
        quote = "« On forme une super équipe ! »" if stars_earned >= 2 else "« On fera mieux la prochaine fois ensemble ! »"
    var outcome := GameState.record_match(mode, result, xp_gain)

    main_margin.queue_free()
    var margin := MarginContainer.new()
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    margin.add_theme_constant_override("margin_left", 28)
    margin.add_theme_constant_override("margin_right", 28)
    margin.add_theme_constant_override("margin_top", 70)
    margin.add_theme_constant_override("margin_bottom", 36)
    add_child(margin)
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 18)
    column.alignment = BoxContainer.ALIGNMENT_CENTER
    margin.add_child(column)

    column.add_child(UIKit.label(title, 62, title_color))
    if mode == "coop":
        var stars_row := HBoxContainer.new()
        stars_row.alignment = BoxContainer.ALIGNMENT_CENTER
        stars_row.add_theme_constant_override("separation", 12)
        for i in 3:
            stars_row.add_child(StarIcon.new().setup(72, UIKit.GOLD, i < stars_earned))
        column.add_child(stars_row)

    var versus := HBoxContainer.new()
    versus.alignment = BoxContainer.ALIGNMENT_CENTER
    versus.add_theme_constant_override("separation", 24)
    column.add_child(versus)
    var my_text := str(my_score) if mode == "duel" else "%d bonnes" % my_correct
    var opp_text := str(opp_score) if mode == "duel" else "%d bonnes" % opp_correct
    versus.add_child(_result_player(GameState.avatar_index, GameState.player_name, my_text))
    versus.add_child(UIKit.label("VS" if mode == "duel" else "+", 40, UIKit.GOLD))
    versus.add_child(_result_player(Social.avatar_of(opp_id), opp_name, opp_text))
    if mode == "coop":
        column.add_child(UIKit.label("Score d'équipe : %d" % team_score, 32, UIKit.GREEN))

    var quote_label := UIKit.label("%s  %s" % [opp_name, quote], 21, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER, false)
    quote_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(quote_label)

    # XP et niveau
    var xp_panel := PanelContainer.new()
    xp_panel.add_theme_stylebox_override("panel", UIKit.panel_style(Color(1, 1, 1, 0.10), 30, Color(1, 1, 1, 0.2), 2, false, 18))
    column.add_child(xp_panel)
    var xp_box := VBoxContainer.new()
    xp_box.add_theme_constant_override("separation", 8)
    xp_panel.add_child(xp_box)
    xp_box.add_child(UIKit.label("+%d XP" % xp_gain, 40, UIKit.GOLD))
    var level_bar := ProgressBar.new()
    level_bar.min_value = 0.0
    level_bar.max_value = 1.0
    level_bar.step = 0.001
    level_bar.show_percentage = false
    level_bar.custom_minimum_size = Vector2(0, 18)
    var lb_bg := StyleBoxFlat.new()
    lb_bg.bg_color = Color(1, 1, 1, 0.14)
    lb_bg.set_corner_radius_all(9)
    var lb_fill := StyleBoxFlat.new()
    lb_fill.bg_color = UIKit.GOLD
    lb_fill.set_corner_radius_all(9)
    level_bar.add_theme_stylebox_override("background", lb_bg)
    level_bar.add_theme_stylebox_override("fill", lb_fill)
    level_bar.value = 0.0
    xp_box.add_child(level_bar)
    xp_box.add_child(UIKit.label("Niveau %d  •  encore %d XP pour le suivant" % [GameState.level(), GameState.xp_to_next_level()], 19, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER, false))
    create_tween().tween_property(level_bar, "value", GameState.level_progress(), 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

    if bool(outcome["leveled"]):
        var banner := UIKit.pill("NIVEAU SUPÉRIEUR !  Niveau %d" % int(outcome["level"]), 26, UIKit.GOLD, UIKit.ON_GOLD)
        banner.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
        column.add_child(banner)

    # Boutons
    var again := Button.new()
    again.text = "REVANCHE" if mode == "duel" else "REJOUER ENSEMBLE"
    again.custom_minimum_size = Vector2(0, 74)
    UIKit.style_button(again, "gold", 28)
    again.pressed.connect(func() -> void:
        if not _leaving:
            _leaving = true
            Social.start_match(opp_id, mode))
    column.add_child(again)
    var players := Button.new()
    players.text = "VOIR LES JOUEURS"
    players.custom_minimum_size = Vector2(0, 62)
    UIKit.style_button(players, "blue", 23)
    players.pressed.connect(func() -> void: _go(PLAYERS_SCENE))
    column.add_child(players)
    var world := Button.new()
    world.text = "Retour au monde VIA"
    world.custom_minimum_size = Vector2(0, 50)
    UIKit.style_button(world, "ghost", 21)
    world.pressed.connect(func() -> void: _go(WORLD_SCENE))
    column.add_child(world)

    var celebrate := result == "win" or stars_earned >= 1 or bool(outcome["leveled"])
    if celebrate:
        UIKit.confetti(self, get_viewport_rect().size * Vector2(0.5, 0.35), 90)
        get_tree().create_timer(0.5).timeout.connect(func() -> void:
            UIKit.confetti(self, get_viewport_rect().size * Vector2(0.2, 0.45), 50)
            UIKit.confetti(self, get_viewport_rect().size * Vector2(0.8, 0.45), 50))


func _result_player(avatar: int, display_name: String, score_text: String) -> VBoxContainer:
    var box := VBoxContainer.new()
    box.custom_minimum_size = Vector2(200, 0)
    box.add_theme_constant_override("separation", 4)
    box.add_child(RoundAvatar.new().setup(avatar, 150))
    box.add_child(UIKit.label(display_name, 26, UIKit.WHITE))
    box.add_child(UIKit.label(score_text, 34, UIKit.GOLD))
    return box


func _go(scene_path: String) -> void:
    if _leaving:
        return
    _leaving = true
    GameState.return_scene = GameState.WORLD_SCENE
    var tween := create_tween()
    tween.tween_property(self, "modulate:a", 0.0, 0.2)
    tween.tween_callback(func() -> void: get_tree().change_scene_to_file(scene_path))
