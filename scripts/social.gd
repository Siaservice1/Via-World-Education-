extends Node
## Service social VIA (Autoload « Social ») : liste des joueurs, statuts en ligne,
## invitations de duel / de jeu à deux, et notification de défi reçu.
##
## ⚠ VERSION HORS-LIGNE : les 12 autres joueurs sont SIMULÉS sur l'appareil
## (ils se connectent, se déconnectent, acceptent ou refusent au hasard).
## Pour passer en multijoueur réel, il suffira de remplacer le contenu de ce
## fichier par des appels à un serveur (comptes VIA, WebSocket…) en gardant les
## mêmes fonctions et les mêmes signaux : aucun autre écran n'aura à changer.

signal roster_changed
signal invite_received(player_id: int, mode: String)
signal invite_answered(player_id: int, mode: String, accepted: bool, reason: String)

const MATCH_SCENE := "res://scenes/match.tscn"
const PLAYERS_SCENE := "res://scenes/players.tscn"

## skill = chance de bien répondre (0 à 1) ; speed = rapidité (0 lent, 1 rapide).
const ROSTER := [
    {"name": "Karim",  "avatar": 0,  "level": 6,  "skill": 0.70, "speed": 0.55},
    {"name": "Mathis", "avatar": 1,  "level": 9,  "skill": 0.82, "speed": 0.40},
    {"name": "Léa",    "avatar": 2,  "level": 7,  "skill": 0.78, "speed": 0.60},
    {"name": "Yanis",  "avatar": 3,  "level": 3,  "skill": 0.50, "speed": 0.70},
    {"name": "Inès",   "avatar": 4,  "level": 11, "skill": 0.88, "speed": 0.65},
    {"name": "Noah",   "avatar": 5,  "level": 4,  "skill": 0.58, "speed": 0.50},
    {"name": "Hugo",   "avatar": 6,  "level": 2,  "skill": 0.45, "speed": 0.45},
    {"name": "Chloé",  "avatar": 7,  "level": 5,  "skill": 0.64, "speed": 0.72},
    {"name": "Omar",   "avatar": 8,  "level": 8,  "skill": 0.80, "speed": 0.52},
    {"name": "Jade",   "avatar": 9,  "level": 3,  "skill": 0.52, "speed": 0.62},
    {"name": "Lucas",  "avatar": 10, "level": 6,  "skill": 0.68, "speed": 0.58},
    {"name": "Amina",  "avatar": 11, "level": 10, "skill": 0.85, "speed": 0.48},
]

var statuses := {}          # id -> "online" | "busy" | "offline"
var minutes_away := {}      # id -> minutes depuis la dernière connexion
var suppress_invites := false

var _rng := RandomNumberGenerator.new()
var _status_timer: Timer
var _invite_timer: Timer
var _toast_hide_timer: Timer
var _toast_root: Control
var _toast_panel: PanelContainer
var _toast_avatar_holder: Control
var _toast_title: Label
var _toast_sub: Label
var _toast_id := -1
var _toast_mode := ""
var _suggested := -1
var _locked_id := -1


func _ready() -> void:
    _rng.randomize()
    for id in ROSTER.size():
        var roll := _rng.randf()
        if roll < 0.58:
            statuses[id] = "online"
        elif roll < 0.70:
            statuses[id] = "busy"
        else:
            statuses[id] = "offline"
        minutes_away[id] = _rng.randi_range(4, 240)
    _keep_enough_online()
    _build_toast()

    _status_timer = Timer.new()
    _status_timer.wait_time = 8.0
    _status_timer.autostart = true
    _status_timer.timeout.connect(_flip_random_status)
    add_child(_status_timer)

    _invite_timer = Timer.new()
    _invite_timer.one_shot = true
    _invite_timer.timeout.connect(_try_incoming_invite)
    add_child(_invite_timer)
    _schedule_invite(_rng.randf_range(30.0, 50.0))

    _toast_hide_timer = Timer.new()
    _toast_hide_timer.one_shot = true
    _toast_hide_timer.timeout.connect(func() -> void: _dismiss_toast())
    add_child(_toast_hide_timer)


# --- Lecture de la liste --------------------------------------------------------------------

func count() -> int:
    return ROSTER.size()


func name_of(id: int) -> String:
    return str(ROSTER[id]["name"])


func level_of(id: int) -> int:
    return int(ROSTER[id]["level"])


func avatar_of(id: int) -> int:
    return int(ROSTER[id]["avatar"])


func skill_of(id: int) -> float:
    return float(ROSTER[id]["skill"])


func speed_of(id: int) -> float:
    return float(ROSTER[id]["speed"])


func status_of(id: int) -> String:
    return str(statuses.get(id, "offline"))


func is_available(id: int) -> bool:
    return status_of(id) == "online"


func status_text(id: int) -> String:
    match status_of(id):
        "online":
            return "En ligne"
        "busy":
            return "En partie"
    return "Vu " + UIKit.minutes_text(int(minutes_away.get(id, 30)))


## Joueurs connectés (disponibles ou déjà en partie).
func online_count() -> int:
    var total := 0
    for id in ROSTER.size():
        if status_of(id) != "offline":
            total += 1
    return total


func online_ids() -> Array:
    var result: Array = []
    for id in ROSTER.size():
        if status_of(id) == "online":
            result.append(id)
    return result


## Tous les joueurs : connectés d'abord, puis par niveau décroissant.
func sorted_ids(only_online := false) -> Array:
    var result: Array = []
    for id in ROSTER.size():
        if only_online and status_of(id) == "offline":
            continue
        result.append(id)
    result.sort_custom(func(a: int, b: int) -> bool:
        var rank_a := _rank(a)
        var rank_b := _rank(b)
        if rank_a != rank_b:
            return rank_a < rank_b
        return level_of(a) > level_of(b))
    return result


func _rank(id: int) -> int:
    match status_of(id):
        "online":
            return 0
        "busy":
            return 1
    return 2


## Adversaire conseillé : un joueur disponible, de niveau proche du tien.
func current_suggestion() -> int:
    if _suggested != -1 and is_available(_suggested):
        return _suggested
    var mine := GameState.level()
    var pool := online_ids()
    if pool.is_empty():
        _suggested = -1
        return -1
    pool.sort_custom(func(a: int, b: int) -> bool:
        return absi(level_of(a) - mine) < absi(level_of(b) - mine))
    var top := mini(3, pool.size())
    _suggested = int(pool[_rng.randi() % top])
    return _suggested


# --- Invitations sortantes ------------------------------------------------------------------

func send_invite(id: int, mode: String) -> void:
    var delay := _rng.randf_range(1.4, 2.8)
    get_tree().create_timer(delay).timeout.connect(_resolve_invite.bind(id, mode))


func _resolve_invite(id: int, mode: String) -> void:
    var accepted := false
    var reason := ""
    match status_of(id):
        "offline":
            reason = "vient de se déconnecter"
        "busy":
            reason = "est déjà en partie"
        _:
            if _rng.randf() < 0.88:
                accepted = true
            else:
                reason = "préfère jouer un peu plus tard"
    invite_answered.emit(id, mode, accepted, reason)


## Lance l'écran de match contre le joueur `id` ("duel" ou "coop").
func start_match(id: int, mode: String) -> void:
    GameState.pending_match = {"opponent": id, "mode": mode}
    _locked_id = id
    statuses[id] = "busy"
    _hide_toast_now()
    get_tree().change_scene_to_file(MATCH_SCENE)


## Marque l'adversaire comme « en partie avec toi » pendant le match.
func lock(id: int) -> void:
    _locked_id = id
    statuses[id] = "busy"
    roster_changed.emit()


## Appelé à la fin du match : l'adversaire redevient disponible.
func release(id: int) -> void:
    if _locked_id == id:
        _locked_id = -1
    if statuses.get(id, "offline") == "busy":
        statuses[id] = "online"
    roster_changed.emit()


# --- Évolution des statuts (simulation) -----------------------------------------------------

func _flip_random_status() -> void:
    var id := _rng.randi() % ROSTER.size()
    if id == _locked_id:
        return
    var current := status_of(id)
    var roll := _rng.randf()
    match current:
        "online":
            if roll < 0.30:
                statuses[id] = "busy"
            elif roll < 0.55:
                statuses[id] = "offline"
                minutes_away[id] = 1
        "busy":
            statuses[id] = "online"
        _:
            if roll < 0.7:
                statuses[id] = "online"
            else:
                minutes_away[id] = int(minutes_away.get(id, 10)) + 8
    _keep_enough_online()
    roster_changed.emit()


func _keep_enough_online() -> void:
    var guard := 0
    while online_count() < 4 and guard < 20:
        guard += 1
        var id := _rng.randi() % ROSTER.size()
        if id != _locked_id and status_of(id) == "offline":
            statuses[id] = "online"


# --- Défi reçu : notification en haut de l'écran ------------------------------------------------

func _schedule_invite(seconds: float) -> void:
    _invite_timer.start(seconds)


func _try_incoming_invite() -> void:
    if suppress_invites or _toast_id != -1:
        _schedule_invite(15.0)
        return
    var candidates := online_ids()
    if candidates.is_empty():
        _schedule_invite(20.0)
        return
    var id := int(candidates[_rng.randi() % candidates.size()])
    var mode := "duel" if _rng.randf() < 0.65 else "coop"
    _show_toast(id, mode)
    invite_received.emit(id, mode)


func _build_toast() -> void:
    var layer := CanvasLayer.new()
    layer.layer = 50
    add_child(layer)
    _toast_root = Control.new()
    _toast_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _toast_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _toast_root.visible = false
    layer.add_child(_toast_root)

    _toast_panel = PanelContainer.new()
    _toast_panel.add_theme_stylebox_override("panel",
            UIKit.panel_style(Color(0.05, 0.14, 0.40, 0.97), 32, UIKit.GOLD, 3, true, 16))
    _toast_panel.anchor_left = 0.0
    _toast_panel.anchor_right = 1.0
    _toast_panel.anchor_top = 0.0
    _toast_panel.anchor_bottom = 0.0
    _toast_panel.offset_left = 16
    _toast_panel.offset_right = -16
    _toast_panel.offset_top = -260
    _toast_panel.offset_bottom = -120
    _toast_root.add_child(_toast_panel)

    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 14)
    _toast_panel.add_child(row)

    _toast_avatar_holder = Control.new()
    _toast_avatar_holder.custom_minimum_size = Vector2(96, 96)
    _toast_avatar_holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    _toast_avatar_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
    row.add_child(_toast_avatar_holder)

    var column := VBoxContainer.new()
    column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    column.add_theme_constant_override("separation", 6)
    row.add_child(column)

    _toast_title = UIKit.label("", 25, UIKit.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
    _toast_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(_toast_title)
    _toast_sub = UIKit.label("", 18, UIKit.MUTED, HORIZONTAL_ALIGNMENT_LEFT, false)
    column.add_child(_toast_sub)

    var buttons := HBoxContainer.new()
    buttons.add_theme_constant_override("separation", 10)
    column.add_child(buttons)
    var accept := Button.new()
    accept.text = "ACCEPTER"
    accept.custom_minimum_size = Vector2(170, 54)
    UIKit.style_button(accept, "gold", 21)
    accept.pressed.connect(_on_toast_accept)
    buttons.add_child(accept)
    var later := Button.new()
    later.text = "PLUS TARD"
    later.custom_minimum_size = Vector2(150, 54)
    UIKit.style_button(later, "glass", 19)
    later.pressed.connect(func() -> void: _dismiss_toast())
    buttons.add_child(later)


func _show_toast(id: int, mode: String) -> void:
    _toast_id = id
    _toast_mode = mode
    for child in _toast_avatar_holder.get_children():
        child.queue_free()
    _toast_avatar_holder.add_child(RoundAvatar.new().setup(avatar_of(id), 96, "online"))
    if mode == "duel":
        _toast_title.text = "%s te défie en duel !" % name_of(id)
    else:
        _toast_title.text = "%s te propose de jouer ensemble" % name_of(id)
    _toast_sub.text = "Niveau %d  •  réponds vite !" % level_of(id)
    _toast_root.visible = true
    _toast_panel.offset_top = -260
    _toast_panel.offset_bottom = -120
    var tween := create_tween().set_parallel(true)
    tween.tween_property(_toast_panel, "offset_top", 36.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
    tween.tween_property(_toast_panel, "offset_bottom", 176.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
    _toast_hide_timer.start(14.0)


func _on_toast_accept() -> void:
    var id := _toast_id
    var mode := _toast_mode
    if id == -1:
        return
    start_match(id, mode)


func _dismiss_toast() -> void:
    if _toast_id == -1:
        return
    _toast_id = -1
    _toast_hide_timer.stop()
    var tween := create_tween().set_parallel(true)
    tween.tween_property(_toast_panel, "offset_top", -260.0, 0.3)
    tween.tween_property(_toast_panel, "offset_bottom", -120.0, 0.3)
    tween.chain().tween_callback(func() -> void: _toast_root.visible = false)
    _schedule_invite(_rng.randf_range(50.0, 90.0))


func _hide_toast_now() -> void:
    _toast_id = -1
    _toast_hide_timer.stop()
    _toast_root.visible = false
    _schedule_invite(_rng.randf_range(50.0, 90.0))
