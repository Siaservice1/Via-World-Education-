class_name AvatarCarousel
extends Control
## Carrousel horizontal d'avatars, à balayer au doigt (ou à la souris).
##
## - L'avatar au centre est l'avatar sélectionné.
## - On balaie pour passer au suivant ; un petit « coup de doigt » suffit.
## - Un tap sur un avatar voisin le ramène au centre ; un tap sur l'avatar
##   central émet `avatar_tapped` (= validation).

signal index_changed(index: int)
signal avatar_tapped(index: int)

# --- Réglages d'apparence et de sensation -----------------------------------
const SIDE_SCALE := 0.62          # taille des avatars voisins (1.0 = taille du central)
const SIDE_BRIGHTNESS := 0.5      # luminosité des avatars voisins
const SPACING_RATIO := 0.42       # écart entre avatars, en part de la largeur
const FOLLOW_SPEED := 12.0        # vivacité du glissement (plus grand = plus rapide)
const TAP_MAX_MOVE := 14.0        # au-delà de ce déplacement (px), c'est un balayage
const FLICK_INERTIA := 0.16       # durée (s) de « lancer » après le relâchement
const EDGE_RESISTANCE := 0.35     # résistance élastique aux deux extrémités
const GROUND_MARGIN := 44.0       # espace sous les pieds, pour le socle

## Numéro de l'avatar actuellement au centre.
var selected_index := -1

var _cards: Array[TextureRect] = []
var _aspects: Array[float] = []   # largeur / hauteur de chaque image
var _glow: TextureRect
var _stage: TextureRect

var _scroll := 0.0                # position actuelle (en nombre d'avatars)
var _target := 0.0                # position visée
var _dragging := false
var _press_x := 0.0
var _scroll_at_press := 0.0
var _moved := 0.0
var _velocity := 0.0
var _last_x := 0.0
var _last_msec := 0


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_STOP
    _build_backdrop()
    _build_cards()


# --- API publique ------------------------------------------------------------

## Amène l'avatar `index` au centre (avec animation, sauf si `animate` est faux).
func select(index: int, animate := true) -> void:
    _target = float(clampi(index, 0, AvatarCatalog.count() - 1))
    if not animate:
        _scroll = _target
    _sync_selected()


## Avance (+1) ou recule (-1) d'un avatar.
func step(direction: int) -> void:
    select(roundi(_target) + direction)


# --- Construction ------------------------------------------------------------

func _build_backdrop() -> void:
    # Halo lumineux derrière l'avatar central
    _glow = _make_radial_rect(Color(0.55, 0.75, 1.0, 0.40), Color(0.55, 0.75, 1.0, 0.0))
    add_child(_glow)
    # Socle sombre sous ses pieds
    _stage = _make_radial_rect(Color(0.0, 0.03, 0.15, 0.70), Color(0.0, 0.03, 0.15, 0.0))
    add_child(_stage)


func _make_radial_rect(inner: Color, outer: Color) -> TextureRect:
    var rect := TextureRect.new()
    rect.texture = GradientFactory.radial(inner, outer)
    rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    rect.stretch_mode = TextureRect.STRETCH_SCALE
    rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return rect


func _build_cards() -> void:
    for i in AvatarCatalog.count():
        var texture := AvatarCatalog.load_texture(i)
        var aspect := 0.45
        if texture:
            aspect = float(texture.get_width()) / float(texture.get_height())

        var card := TextureRect.new()
        card.name = "Avatar%02d" % (i + 1)
        card.texture = texture
        card.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        card.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
        card.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(card)

        _cards.append(card)
        _aspects.append(aspect)


# --- Animation et mise en page (à chaque image) -------------------------------

func _process(delta: float) -> void:
    if not _dragging:
        _scroll = lerpf(_scroll, _target, 1.0 - exp(-FOLLOW_SPEED * delta))
        if absf(_scroll - _target) < 0.0005:
            _scroll = _target
    _sync_selected()
    _layout()


func _layout() -> void:
    var ground_y := size.y - GROUND_MARGIN
    var card_h := maxf(ground_y - 8.0, 10.0)
    var spacing := _spacing()
    var center_x := size.x * 0.5

    # Halo et socle, centrés derrière l'avatar du milieu
    var glow_size := minf(size.x * 1.05, card_h * 1.2)
    _glow.size = Vector2(glow_size, glow_size)
    _glow.position = Vector2(center_x - glow_size * 0.5, ground_y - card_h * 0.5 - glow_size * 0.5)
    var stage_width := card_h * 0.46 * 1.9
    _stage.size = Vector2(stage_width, 54.0)
    _stage.position = Vector2(center_x - stage_width * 0.5, ground_y - 27.0)

    # Les avatars : plus on s'éloigne du centre, plus ils sont petits, sombres et transparents.
    # Tous « posent les pieds » sur la même ligne de sol (pivot en bas au centre).
    for i in _cards.size():
        var card := _cards[i]
        var d := float(i) - _scroll
        var distance := absf(d)
        if distance > 2.5:
            card.visible = false
            continue
        card.visible = true

        var near := minf(distance, 1.0)
        var card_scale := lerpf(1.0, SIDE_SCALE, near)
        var shade := lerpf(1.0, SIDE_BRIGHTNESS, near)
        var alpha := 1.0 - clampf((distance - 1.3) / 1.2, 0.0, 1.0)

        card.size = Vector2(card_h * _aspects[i], card_h)
        card.pivot_offset = Vector2(card.size.x * 0.5, card.size.y)
        card.scale = Vector2(card_scale, card_scale)
        card.position = Vector2(center_x + d * spacing - card.size.x * 0.5, ground_y - card.size.y)
        card.modulate = Color(shade, shade, shade, alpha)
        card.z_index = 20 - roundi(distance * 5.0)


func _spacing() -> float:
    return maxf(minf(size.x * SPACING_RATIO, size.y * 0.55), 1.0)


func _sync_selected() -> void:
    var nearest := clampi(roundi(_scroll), 0, AvatarCatalog.count() - 1)
    if nearest != selected_index:
        selected_index = nearest
        index_changed.emit(nearest)


# --- Saisie : doigt ou souris --------------------------------------------------

func _gui_input(event: InputEvent) -> void:
    if event is InputEventMouseButton:
        var click := event as InputEventMouseButton
        if click.button_index == MOUSE_BUTTON_LEFT:
            if click.pressed:
                _begin_drag(click.position.x)
            elif _dragging:
                _end_drag(click.position.x)
        elif click.pressed and click.button_index == MOUSE_BUTTON_WHEEL_DOWN:
            step(1)
        elif click.pressed and click.button_index == MOUSE_BUTTON_WHEEL_UP:
            step(-1)
    elif event is InputEventMouseMotion and _dragging:
        _drag_to((event as InputEventMouseMotion).position.x)


func _begin_drag(x: float) -> void:
    _dragging = true
    _press_x = x
    _last_x = x
    _last_msec = Time.get_ticks_msec()
    _scroll_at_press = _scroll
    _moved = 0.0
    _velocity = 0.0


func _drag_to(x: float) -> void:
    var now := Time.get_ticks_msec()
    var dt := maxf(float(now - _last_msec) / 1000.0, 0.001)
    var speed := clampf((x - _last_x) / dt, -4000.0, 4000.0)
    _velocity = lerpf(_velocity, speed, 0.35)
    _last_x = x
    _last_msec = now
    _moved = maxf(_moved, absf(x - _press_x))
    _scroll = _with_edge_resistance(_scroll_at_press - (x - _press_x) / _spacing())
    _target = _scroll


func _end_drag(x: float) -> void:
    _dragging = false
    if _moved < TAP_MAX_MOVE:
        _tap_at(x)
        return
    # Si le doigt s'est arrêté avant de se lever, il n'y a pas d'élan
    if Time.get_ticks_msec() - _last_msec > 90:
        _velocity = 0.0
    # On projette la position d'arrivée en tenant compte de l'élan, puis on « aimante »
    var projected := _scroll - _velocity / _spacing() * FLICK_INERTIA
    var start := roundi(_scroll_at_press)
    select(clampi(roundi(projected), start - 3, start + 3))


func _tap_at(x: float) -> void:
    var tapped := roundi(_scroll + (x - size.x * 0.5) / _spacing())
    tapped = clampi(tapped, 0, AvatarCatalog.count() - 1)
    if tapped == selected_index:
        avatar_tapped.emit(tapped)
    else:
        select(tapped)


func _with_edge_resistance(value: float) -> float:
    var last := float(AvatarCatalog.count() - 1)
    if value < 0.0:
        return value * EDGE_RESISTANCE
    if value > last:
        return last + (value - last) * EDGE_RESISTANCE
    return value
