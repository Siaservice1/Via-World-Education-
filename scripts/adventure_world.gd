extends Node3D
## Monde d'aventure VIA : hub explorable, lieux à missions, autres joueurs en ligne.

const COMPASS := ["Nord", "Nord-Est", "Est", "Sud-Est", "Sud", "Sud-Ouest", "Ouest", "Nord-Ouest"]
const AVATAR_PICKER_SCENE := "res://scenes/avatar_select.tscn"
const WORLD_RADIUS := 33.0
const MAX_REMOTE := 5
const AVATAR_HEIGHT := 1.85
const NEAR_PLAYER_DISTANCE := 3.4

const LOCATIONS = [
    {"id": "cours", "title": "Académie des savoirs", "subtitle": "Cours et parcours guidés", "pos": Vector3(-11, 0, -12), "color": Color(0.184, 0.502, 0.929), "question": "Pourquoi est-il utile de relire une consigne avant de répondre ?", "answers": ["Pour comprendre exactement ce qui est demandé", "Pour terminer sans réfléchir", "Pour éviter toutes les erreurs automatiquement"], "correct": 0, "fact": "Une consigne bien comprise aide à choisir une méthode et à éviter les contresens."},
    {"id": "exercices", "title": "Forêt des défis", "subtitle": "Exercices et logique", "pos": Vector3(11, 0, -13), "color": Color(0.212, 0.659, 0.475), "question": "Quand un problème semble difficile, quelle est une bonne première étape ?", "answers": ["Abandonner immédiatement", "Identifier les informations utiles", "Choisir une réponse au hasard"], "correct": 1, "fact": "Repérer les données et la question permet de construire une démarche."},
    {"id": "sciences", "title": "Cité des sciences", "subtitle": "Sciences, numérique et technologie", "pos": Vector3(-13, 0, 10), "color": Color(0.545, 0.420, 0.910), "question": "À quoi sert un mot de passe robuste ?", "answers": ["À protéger l'accès à un compte", "À accélérer Internet", "À augmenter la mémoire du téléphone"], "correct": 0, "fact": "Un mot de passe robuste contribue à empêcher les accès non autorisés."},
    {"id": "bibliotheque", "title": "Grande bibliothèque", "subtitle": "Lecture et documentation", "pos": Vector3(12, 0, 10), "color": Color(0.902, 0.635, 0.235), "question": "Quelle source est généralement la plus fiable pour vérifier une information officielle ?", "answers": ["Une publication anonyme", "Un document d'une institution compétente", "Une rumeur partagée"], "correct": 1, "fact": "Il faut vérifier l'auteur, la date, les preuves et l'autorité de la source."},
    {"id": "examens", "title": "Temple des examens", "subtitle": "Préparation et évaluations", "pos": Vector3(0, 0, -25), "color": Color(0.894, 0.420, 0.482), "question": "Pour préparer un examen sur plusieurs semaines, quelle méthode est la plus efficace ?", "answers": ["Réviser régulièrement avec des exercices", "Tout apprendre la veille", "Ne travailler que les sujets faciles"], "correct": 0, "fact": "Des séances réparties et des exercices de rappel favorisent la mémorisation."},
    {"id": "communaute", "title": "Place des rencontres", "subtitle": "Échanges et entraide", "pos": Vector3(0, 0, 24), "color": Color(0.157, 0.663, 0.710), "question": "Dans un travail de groupe, que faut-il faire lorsqu'on n'est pas d'accord ?", "answers": ["Écouter et expliquer son point de vue", "Empêcher les autres de parler", "Quitter le groupe sans prévenir"], "correct": 0, "fact": "L'écoute et l'argumentation permettent de progresser ensemble."},
]

var player: CharacterBody3D
var controls: CanvasLayer
var active_location: Dictionary = {}
var target_location: Dictionary = {}
var near_player_id := -1

# Interface
var prompt_chip: PanelContainer
var prompt_label: Label
var objective_label: Label
var nav_arrow: NavArrow
var name_label: Label
var stars_label: Label
var level_pill: PanelContainer
var xp_bar: ProgressBar
var places_label: Label
var progress_bar: ProgressBar
var hud_avatar_holder: Control
var players_badge: PanelContainer
var dialog_layer: CanvasLayer
var dialog_shade: ColorRect
var dialog_heading: Label
var dialog_text: Label
var feedback_label: Label
var answer_box: VBoxContainer
var close_button: Button

# Monde
var beacons: Array = []
var beams := {}
var remote := {}
var _mats := {}
var _clouds: Array = []
var _time := 0.0
var _context := "-"
var _waiting_id := -1
var _shadow_material: StandardMaterial3D


func _ready() -> void:
    player = get_parent().get_node_or_null("Player")
    controls = get_parent().get_node_or_null("MobileControls")
    _load_target()
    _setup_environment()
    _build_landscape()
    _build_hud()
    _build_dialog()
    if is_instance_valid(player):
        player.global_position = Vector3(0, 0.95, 9)
    _spawn_remote_players()
    Social.roster_changed.connect(_on_roster_changed)
    Social.invite_answered.connect(_on_invite_answered)
    GameState.profile_changed.connect(_refresh_hud)
    if controls and controls.has_method("set_adventure_world"):
        controls.set_adventure_world(self)
    _refresh_hud()
    _update_beams()


func _process(delta: float) -> void:
    _time += delta
    for entry in beacons:
        var node: Node3D = entry["node"]
        node.position.y = float(entry["base_y"]) + sin(_time * 2.0 + float(entry["phase"])) * 0.25
        node.rotation.y += delta * 1.5
    for beam_id in beams:
        var beam: MeshInstance3D = beams[beam_id]
        if beam.visible:
            var beam_material := beam.material_override as StandardMaterial3D
            beam_material.albedo_color.a = 0.20 + 0.08 * sin(_time * 3.0)
    for cloud in _clouds:
        var cloud_node: Node3D = cloud
        cloud_node.position.x += delta * 0.9
        if cloud_node.position.x > 80.0:
            cloud_node.position.x = -80.0
    _update_remote_players(delta)
    _clamp_player()
    _update_navigation_hint()
    _update_interaction_context()


# --- Environnement ----------------------------------------------------------------------------------

func _setup_environment() -> void:
    var world_env := get_parent().get_node_or_null("WorldEnvironment") as WorldEnvironment
    if world_env != null and world_env.environment != null:
        var env := world_env.environment
        var sky_material := ProceduralSkyMaterial.new()
        sky_material.sky_top_color = Color(0.25, 0.52, 0.92)
        sky_material.sky_horizon_color = Color(0.80, 0.91, 1.0)
        sky_material.ground_horizon_color = Color(0.80, 0.91, 1.0)
        sky_material.ground_bottom_color = Color(0.55, 0.78, 0.86)
        var sky := Sky.new()
        sky.sky_material = sky_material
        env.background_mode = Environment.BG_SKY
        env.sky = sky
        env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
        env.ambient_light_color = Color(0.92, 0.96, 1.0)
        env.ambient_light_energy = 1.0
        env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
        env.fog_enabled = true
        env.fog_light_color = Color(0.80, 0.91, 1.0)
        env.fog_density = 0.004
        env.glow_enabled = true
        env.glow_intensity = 0.5
        env.glow_bloom = 0.08
    var sun := get_parent().get_node_or_null("Sun") as DirectionalLight3D
    if sun != null:
        sun.light_color = Color(1.0, 0.95, 0.85)
        sun.light_energy = 1.1


# --- Matériaux et formes de base ------------------------------------------------------------------------

func _mat(color: Color, roughness := 0.85) -> StandardMaterial3D:
    var key := "%s_%s" % [color.to_html(true), roughness]
    if _mats.has(key):
        return _mats[key]
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = roughness
    _mats[key] = material
    return material


func _glow_mat(color: Color, energy := 1.6) -> StandardMaterial3D:
    var key := "glow_%s_%s" % [color.to_html(true), energy]
    if _mats.has(key):
        return _mats[key]
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.emission_enabled = true
    material.emission = color
    material.emission_energy_multiplier = energy
    _mats[key] = material
    return material


func _box(parent: Node3D, node_name: String, pos: Vector3, box_size: Vector3, color: Color,
        rot := Vector3.ZERO, material: Material = null) -> MeshInstance3D:
    var mesh := BoxMesh.new()
    mesh.size = box_size
    var node := MeshInstance3D.new()
    node.name = node_name
    node.mesh = mesh
    node.position = pos
    node.rotation_degrees = rot
    node.material_override = material if material != null else _mat(color)
    parent.add_child(node)
    return node


func _cylinder(parent: Node3D, node_name: String, pos: Vector3, radius: float, height: float,
        color: Color, material: Material = null) -> MeshInstance3D:
    var mesh := CylinderMesh.new()
    mesh.top_radius = radius
    mesh.bottom_radius = radius
    mesh.height = height
    mesh.radial_segments = 20
    var node := MeshInstance3D.new()
    node.name = node_name
    node.mesh = mesh
    node.position = pos
    node.material_override = material if material != null else _mat(color)
    parent.add_child(node)
    return node


func _sphere(parent: Node3D, pos: Vector3, radius: float, color: Color,
        squash := Vector3.ONE, material: Material = null) -> MeshInstance3D:
    var mesh := SphereMesh.new()
    mesh.radius = radius
    mesh.height = radius * 2.0
    mesh.radial_segments = 16
    mesh.rings = 8
    var node := MeshInstance3D.new()
    node.mesh = mesh
    node.position = pos
    node.scale = squash
    node.material_override = material if material != null else _mat(color)
    parent.add_child(node)
    return node


func _collider(parent: Node3D, pos: Vector3, shape_size: Vector3) -> void:
    var body := StaticBody3D.new()
    body.position = pos
    var shape := CollisionShape3D.new()
    var box := BoxShape3D.new()
    box.size = shape_size
    shape.shape = box
    body.add_child(shape)
    parent.add_child(body)


func _label3d(parent: Node3D, value: String, pos: Vector3, font_size: int, pixel_size: float,
        color: Color, outline := Color(0.09, 0.22, 0.37)) -> Label3D:
    var label := Label3D.new()
    label.text = value
    label.position = pos
    label.font_size = font_size
    label.pixel_size = pixel_size
    label.modulate = color
    label.outline_size = 10
    label.outline_modulate = outline
    label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    parent.add_child(label)
    return label


func _is_clear_spot(p: Vector3, margin := 9.0) -> bool:
    if absf(p.x) < 4.0 or absf(p.z) < 4.0:
        return false
    if Vector2(p.x, p.z).length() < 11.0:
        return false
    for data in LOCATIONS:
        var location_pos: Vector3 = data["pos"]
        if Vector2(p.x - location_pos.x, p.z - location_pos.z).length() < margin:
            return false
    return true


# --- Décor --------------------------------------------------------------------------------------------------

func _build_landscape() -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = 2026

    # Mer, plage et île
    var water := _box(self, "Mer", Vector3(0, -0.75, 0), Vector3(400, 0.2, 400), Color(0.27, 0.66, 0.92))
    var water_material := StandardMaterial3D.new()
    water_material.albedo_color = Color(0.27, 0.66, 0.92)
    water_material.roughness = 0.15
    water_material.metallic = 0.2
    water_material.emission_enabled = true
    water_material.emission = Color(0.10, 0.32, 0.55)
    water.material_override = water_material
    _box(self, "Plage", Vector3(0, -0.4, 0), Vector3(76, 0.5, 76), Color("#efe2bd"))
    _box(self, "Ile_VIA", Vector3(0, -0.3, 0), Vector3(72, 0.6, 72), Color("#7fc47f"))
    for i in 12:
        var patch_pos := Vector3(rng.randf_range(-30, 30), 0.015, rng.randf_range(-30, 30))
        _box(self, "Herbe_%d" % i, patch_pos, Vector3(rng.randf_range(4, 9), 0.02, rng.randf_range(4, 9)), Color("#93d293"))

    # Chemins et place centrale
    var path_color := Color("#eadfc4")
    _box(self, "Chemin_nord", Vector3(0, 0.01, -15), Vector3(5, 0.14, 20), path_color)
    _box(self, "Chemin_sud", Vector3(0, 0.01, 15), Vector3(5, 0.14, 20), path_color)
    _box(self, "Chemin_ouest", Vector3(-13, 0.01, 0), Vector3(18, 0.14, 4), path_color)
    _box(self, "Chemin_est", Vector3(13, 0.01, 0), Vector3(18, 0.14, 4), path_color)
    _box(self, "Place_centrale", Vector3(0, 0.03, 0), Vector3(18, 0.12, 18), Color("#f1f3f0"))
    _cylinder(self, "Rosace", Vector3(0, 0.10, 0), 6.2, 0.04, Color("#f3e3a6"))
    _cylinder(self, "Rosace_centre", Vector3(0, 0.11, 0), 4.2, 0.04, Color("#f9f1d0"))
    _build_fountain()

    # Arbres, fleurs, lampadaires, bancs
    for i in 22:
        var angle := TAU * float(i) / 22.0
        _tree(Vector3(cos(angle) * 31.0, 0, sin(angle) * 31.0), i, rng)
    var planted := 0
    var tries := 0
    while planted < 14 and tries < 200:
        tries += 1
        var spot := Vector3(rng.randf_range(-27, 27), 0, rng.randf_range(-27, 27))
        if _is_clear_spot(spot, 9.0):
            _tree(spot, 100 + planted, rng)
            planted += 1
    var flower_colors := [Color("#ff7aa8"), Color("#ffd24d"), Color("#ffffff"), Color("#b98cff"), Color("#ff9a5c")]
    var flowers := 0
    tries = 0
    while flowers < 70 and tries < 400:
        tries += 1
        var spot := Vector3(rng.randf_range(-30, 30), 0.14, rng.randf_range(-30, 30))
        if _is_clear_spot(spot, 7.0):
            _sphere(self, spot, 0.16, flower_colors[flowers % flower_colors.size()])
            flowers += 1
    for p in [Vector3(-7, 0, -7), Vector3(7, 0, -7), Vector3(-7, 0, 7), Vector3(7, 0, 7)]:
        _lamp(p)
    for p in [Vector3(-6.5, 0, 3.6), Vector3(6.5, 0, -3.6)]:
        _bench(p)

    # Portail d'entrée
    _box(self, "Portail_gauche", Vector3(-3, 2, -31), Vector3(0.8, 4, 0.8), Color("#1763c5"))
    _box(self, "Portail_droit", Vector3(3, 2, -31), Vector3(0.8, 4, 0.8), Color("#1763c5"))
    _box(self, "Portail_linteau", Vector3(0, 4.2, -31), Vector3(6.8, 0.8, 0.8), Color("#f5c84c"))
    _label3d(self, "VIA WORLD", Vector3(0, 5.6, -31), 64, 0.014, Color.WHITE)

    # Lieux
    for data in LOCATIONS:
        _build_location(data)

    # Observatoire
    _box(self, "Plateforme_observatoire", Vector3(0, 0.25, 31.5), Vector3(12, 0.5, 5), Color("#d7e4f0"))
    _collider(self, Vector3(0, 0.25, 31.5), Vector3(12, 0.5, 5))
    _box(self, "Panneau_observatoire", Vector3(0, 2.6, 33), Vector3(5, 2.6, 0.3), Color("#1763c5"))
    _label3d(self, "OBSERVATOIRE\nDES IDÉES", Vector3(0, 2.7, 32.7), 48, 0.012, Color.WHITE)

    # Îlots et nuages
    for i in 9:
        var hill_pos := Vector3(-34 + i * 8, 0.2, -42 if i % 2 == 0 else 42)
        _sphere(self, hill_pos, 1.0, Color("#6fbf8a"), Vector3(5.0 + (i % 3) * 2.0, 2.0 + (i % 2), 4.0))
    var cloud_material := StandardMaterial3D.new()
    cloud_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    cloud_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    cloud_material.albedo_color = Color(1, 1, 1, 0.92)
    for i in 8:
        var cloud := Node3D.new()
        cloud.position = Vector3(rng.randf_range(-70, 70), rng.randf_range(24, 36), rng.randf_range(-60, 40))
        add_child(cloud)
        for k in 4:
            var puff := _sphere(cloud, Vector3(k * 2.4 - 3.6, rng.randf_range(-0.4, 0.6), rng.randf_range(-0.8, 0.8)),
                    2.2, Color.WHITE, Vector3(1.4, 0.8, 1.0), cloud_material)
            puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        _clouds.append(cloud)


func _build_fountain() -> void:
    var root := Node3D.new()
    root.name = "Fontaine"
    add_child(root)
    _cylinder(root, "Bassin", Vector3(0, 0.45, 0), 2.5, 0.7, Color("#dbe4ee"))
    var water_surface := _cylinder(root, "Eau", Vector3(0, 0.82, 0), 2.15, 0.05, Color("#6cc8ff"), _glow_mat(Color("#4fb6f5"), 0.8))
    water_surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _cylinder(root, "Pilier", Vector3(0, 1.5, 0), 0.32, 1.9, Color("#dbe4ee"))
    _cylinder(root, "Vasque", Vector3(0, 2.3, 0), 1.0, 0.25, Color("#dbe4ee"))
    _sphere(root, Vector3(0, 2.85, 0), 0.4, Color("#ffe36e"), Vector3.ONE, _glow_mat(Color("#ffe36e"), 2.0))
    _collider(root, Vector3(0, 0.6, 0), Vector3(5.0, 1.2, 5.0))


func _tree(p: Vector3, idx: int, rng: RandomNumberGenerator) -> void:
    var scale_factor := rng.randf_range(0.85, 1.25)
    var root := Node3D.new()
    root.name = "Arbre_%03d" % idx
    root.position = p
    root.scale = Vector3.ONE * scale_factor
    add_child(root)
    _cylinder(root, "Tronc", Vector3(0, 1.0, 0), 0.26, 2.0, Color("#805b3b"))
    var dark := Color("#2f9368") if idx % 2 == 0 else Color("#3aa574")
    _sphere(root, Vector3(0, 2.8, 0), 1.5, dark)
    _sphere(root, Vector3(0.3, 3.9, 0.1), 1.05, dark.lightened(0.12))


func _lamp(p: Vector3) -> void:
    _cylinder(self, "Lampadaire", p + Vector3(0, 1.6, 0), 0.08, 3.2, Color("#475569"))
    _sphere(self, p + Vector3(0, 3.3, 0), 0.34, Color("#ffe9a6"), Vector3.ONE, _glow_mat(Color("#ffe9a6"), 2.2))


func _bench(p: Vector3) -> void:
    _box(self, "Banc_assise", p + Vector3(0, 0.5, 0), Vector3(2.2, 0.14, 0.6), Color("#a8794a"))
    _box(self, "Banc_dossier", p + Vector3(0, 0.95, -0.28), Vector3(2.2, 0.45, 0.1), Color("#a8794a"))
    _box(self, "Banc_pied_g", p + Vector3(-0.9, 0.25, 0), Vector3(0.12, 0.5, 0.5), Color("#475569"))
    _box(self, "Banc_pied_d", p + Vector3(0.9, 0.25, 0), Vector3(0.12, 0.5, 0.5), Color("#475569"))


func _build_location(data: Dictionary) -> void:
    var location_id := str(data["id"])
    var color: Color = data["color"]
    var location_pos: Vector3 = data["pos"]
    var root := Node3D.new()
    root.name = "Lieu_" + location_id
    root.position = location_pos
    if location_pos.z > 0.0:
        root.rotation_degrees = Vector3(0, 180, 0)    # la porte regarde toujours la place centrale
    add_child(root)

    _box(root, "Socle", Vector3(0, 0.25, 0), Vector3(10, 0.5, 8), Color("#dbe5ee"))
    _box(root, "Socle_marche", Vector3(0, 0.12, 4.3), Vector3(4, 0.24, 0.9), Color("#cfd9e4"))
    _box(root, "Batiment", Vector3(0, 2.3, 0), Vector3(7, 4.2, 5), color)
    _box(root, "Bandeau", Vector3(0, 4.15, 0), Vector3(7.2, 0.3, 5.2), color.darkened(0.2))
    _box(root, "Facade", Vector3(0, 2.1, 2.56), Vector3(5.8, 2.6, 0.15), Color("#f4f8fc"))
    var roof := MeshInstance3D.new()
    var prism := PrismMesh.new()
    prism.size = Vector3(6.4, 1.9, 8.6)
    roof.mesh = prism
    roof.position = Vector3(0, 5.5, 0)
    roof.rotation_degrees = Vector3(0, 90, 0)
    roof.material_override = _mat(color.darkened(0.45))
    root.add_child(roof)
    _box(root, "Cadre_porte", Vector3(0, 1.25, 2.64), Vector3(1.7, 2.5, 0.1), Color("#17375e"))
    _box(root, "Porte", Vector3(0, 1.1, 2.7), Vector3(1.3, 2.2, 0.2), Color("#f3c75b"))
    _box(root, "Auvent", Vector3(0, 2.75, 3.2), Vector3(2.8, 0.12, 1.3), color.lightened(0.25), Vector3(14, 0, 0))
    var window_glow := _glow_mat(Color("#ffe9a6"), 1.3)
    for side in [-1.0, 1.0]:
        _box(root, "Cadre_fenetre", Vector3(side * 2.1, 2.2, 2.66), Vector3(1.3, 1.3, 0.1), Color("#17375e"))
        _box(root, "Fenetre", Vector3(side * 2.1, 2.2, 2.7), Vector3(1.05, 1.05, 0.1), Color.WHITE, Vector3.ZERO, window_glow)
        for z_offset in [-0.9, 0.9]:
            _box(root, "Fenetre_cote", Vector3(side * 3.53, 2.4, z_offset), Vector3(0.1, 1.0, 0.9), Color.WHITE, Vector3.ZERO, window_glow)
    _decorate_location(root, location_id, color)
    _collider(root, Vector3(0, 2.3, 0), Vector3(7, 4.2, 5))

    _label3d(root, str(data["title"]), Vector3(0, 7.0, 2.7), 52, 0.011, Color.WHITE)
    _label3d(root, str(data["subtitle"]), Vector3(0, 0.9, 4.7), 38, 0.0085, Color("#ffffff"), Color("#17375e"))

    # Zone d'interaction devant la porte
    var area := Area3D.new()
    area.name = "ZoneInteraction"
    area.position = Vector3(0, 1.0, 4.2)
    root.add_child(area)
    var zone := CollisionShape3D.new()
    var zone_shape := SphereShape3D.new()
    zone_shape.radius = 4.6
    zone.shape = zone_shape
    area.add_child(zone)
    area.body_entered.connect(_on_location_entered.bind(data))
    area.body_exited.connect(_on_location_exited.bind(data))

    # Balise flottante (devient verte quand le lieu est validé)
    var beacon := Node3D.new()
    beacon.position = Vector3(0, 8.9, 0)
    root.add_child(beacon)
    var gem_material := StandardMaterial3D.new()
    gem_material.emission_enabled = true
    var gem := MeshInstance3D.new()
    var gem_mesh := BoxMesh.new()
    gem_mesh.size = Vector3(0.7, 0.7, 0.7)
    gem.mesh = gem_mesh
    gem.rotation_degrees = Vector3(45, 0, 45)
    gem.material_override = gem_material
    gem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    beacon.add_child(gem)
    beacons.append({"node": beacon, "base_y": 8.9, "phase": float(beacons.size()) * 1.3, "id": location_id, "mat": gem_material})

    # Faisceau lumineux : visible seulement sur la destination choisie
    var beam_material := StandardMaterial3D.new()
    beam_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    beam_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    beam_material.cull_mode = BaseMaterial3D.CULL_DISABLED
    beam_material.albedo_color = Color(1.0, 0.9, 0.4, 0.22)
    var beam := MeshInstance3D.new()
    var beam_mesh := CylinderMesh.new()
    beam_mesh.top_radius = 0.9
    beam_mesh.bottom_radius = 0.9
    beam_mesh.height = 60.0
    beam_mesh.radial_segments = 16
    beam.mesh = beam_mesh
    beam.position = Vector3(0, 30.0, 0)
    beam.material_override = beam_material
    beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    beam.visible = false
    root.add_child(beam)
    beams[location_id] = beam


func _decorate_location(root: Node3D, location_id: String, color: Color) -> void:
    match location_id:
        "cours":
            for side in [-1.0, 1.0]:
                _cylinder(root, "Colonne", Vector3(side * 2.9, 2.2, 3.0), 0.28, 3.8, Color("#f4f8fc"))
        "exercices":
            var block_colors := [Color("#ffd24d"), Color("#ff7aa8"), Color("#7ad1ff")]
            for i in 3:
                _box(root, "Bloc_jeu", Vector3(-3.6 + i * 0.95, 0.85, 5.0), Vector3(0.8, 0.8, 0.8), block_colors[i], Vector3(0, 12 * i, 0))
        "sciences":
            _cylinder(root, "Antenne", Vector3(2.4, 6.2, -0.8), 0.07, 2.8, Color("#dbe4ee"))
            _sphere(root, Vector3(2.4, 7.7, -0.8), 0.28, Color("#8bd3ff"), Vector3.ONE, _glow_mat(Color("#8bd3ff"), 2.0))
        "bibliotheque":
            var book_colors := [Color("#e46b7b"), Color("#2f80ed"), Color("#36a879")]
            for i in 3:
                _box(root, "Livre", Vector3(-3.5, 0.65 + i * 0.28, 5.0), Vector3(1.3 - i * 0.15, 0.26, 0.9), book_colors[i], Vector3(0, 8 * i, 0))
        "examens":
            for side in [-1.0, 1.0]:
                _cylinder(root, "Mat", Vector3(side * 3.9, 2.8, 3.4), 0.06, 4.6, Color("#dbe4ee"))
                _box(root, "Drapeau", Vector3(side * 3.9 + side * -0.55, 4.6, 3.4), Vector3(1.0, 0.6, 0.05), Color("#ffd24d"))
        "communaute":
            _cylinder(root, "Table_ronde", Vector3(-3.6, 0.8, 5.2), 1.0, 0.12, Color("#f4f8fc"))
            _cylinder(root, "Pied_table", Vector3(-3.6, 0.45, 5.2), 0.14, 0.7, Color("#475569"))


# --- Autres joueurs ----------------------------------------------------------------------------------------------

func _get_shadow_material() -> StandardMaterial3D:
    if _shadow_material == null:
        _shadow_material = StandardMaterial3D.new()
        _shadow_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        _shadow_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        _shadow_material.cull_mode = BaseMaterial3D.CULL_DISABLED
        _shadow_material.albedo_texture = GradientFactory.radial(Color(0, 0, 0, 0.5), Color(0, 0, 0, 0.0))
    return _shadow_material


func _spawn_remote_players() -> void:
    for id in Social.online_ids():
        if remote.size() >= MAX_REMOTE:
            break
        _add_remote(int(id))


func _random_plaza_point() -> Vector3:
    for attempt in 12:
        var p := Vector3(randf_range(-8.0, 8.0), 0.0, randf_range(-8.0, 8.0))
        if Vector2(p.x, p.z).length() > 3.6:
            return p
    return Vector3(6, 0, 6)


func _add_remote(id: int) -> void:
    var texture := AvatarCatalog.load_texture(Social.avatar_of(id))
    if texture == null:
        return
    var root := Node3D.new()
    root.name = "Joueur_%d" % id
    root.position = _random_plaza_point()
    add_child(root)

    var body := Node3D.new()
    root.add_child(body)
    var sprite := Sprite3D.new()
    sprite.texture = texture
    sprite.pixel_size = AVATAR_HEIGHT / float(texture.get_height())
    sprite.position = Vector3(0, AVATAR_HEIGHT * 0.5, 0)
    sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
    sprite.shaded = false
    sprite.double_sided = true
    sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
    sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    body.add_child(sprite)

    var shadow := MeshInstance3D.new()
    var shadow_mesh := PlaneMesh.new()
    shadow_mesh.size = Vector2(1.1, 1.1)
    shadow.mesh = shadow_mesh
    shadow.material_override = _get_shadow_material()
    shadow.position = Vector3(0, 0.12, 0)
    shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    root.add_child(shadow)

    _label3d(root, "%s  •  Niv %d" % [Social.name_of(id), Social.level_of(id)],
            Vector3(0, AVATAR_HEIGHT + 0.4, 0), 44, 0.0075, Color("#9dffc4"))
    remote[id] = {
        "root": root, "body": body, "target": _random_plaza_point(),
        "speed": randf_range(1.1, 1.9), "wait": randf_range(0.0, 3.0), "phase": randf() * TAU,
    }


func _remove_remote(id: int) -> void:
    if not remote.has(id):
        return
    var data: Dictionary = remote[id]
    remote.erase(id)
    var root: Node3D = data["root"]
    var tween := root.create_tween()
    tween.tween_property(root, "scale", Vector3(0.01, 0.01, 0.01), 0.4)
    tween.tween_callback(root.queue_free)


func _update_remote_players(delta: float) -> void:
    for id in remote:
        var data: Dictionary = remote[id]
        var root: Node3D = data["root"]
        var body: Node3D = data["body"]
        var moving := false
        if float(data["wait"]) > 0.0:
            data["wait"] = float(data["wait"]) - delta
        else:
            var target: Vector3 = data["target"]
            var to_target := target - root.position
            to_target.y = 0.0
            if to_target.length() < 0.3:
                data["wait"] = randf_range(2.0, 6.0)
                data["target"] = _random_plaza_point()
            else:
                root.position += to_target.normalized() * float(data["speed"]) * delta
                moving = true
        data["phase"] = float(data["phase"]) + delta
        if moving:
            body.position.y = absf(sin(float(data["phase"]) * 9.0)) * 0.06
        else:
            body.position.y = 0.0
            body.scale = Vector3(1.0, 1.0 + sin(float(data["phase"]) * 2.2) * 0.012, 1.0)

    near_player_id = -1
    if is_instance_valid(player):
        var best := NEAR_PLAYER_DISTANCE
        for id in remote:
            var data: Dictionary = remote[id]
            var root: Node3D = data["root"]
            var gap := Vector2(player.global_position.x - root.global_position.x,
                    player.global_position.z - root.global_position.z).length()
            if gap < best:
                best = gap
                near_player_id = int(id)


func _on_roster_changed() -> void:
    for id in remote.keys():
        if Social.status_of(int(id)) != "online":
            _remove_remote(int(id))
    if remote.size() < MAX_REMOTE:
        for id in Social.online_ids():
            if not remote.has(int(id)):
                _add_remote(int(id))
                break
    _refresh_hud()


# --- Interface (HUD) --------------------------------------------------------------------------------------------------

func _chip_style() -> StyleBoxFlat:
    return UIKit.panel_style(Color(0.03, 0.12, 0.34, 0.74), 26, Color(1, 1, 1, 0.16), 2, false, 12)


func _build_hud() -> void:
    var layer := CanvasLayer.new()
    layer.name = "AdventureHUD"
    add_child(layer)
    var root := Control.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(root)
    var margin := MarginContainer.new()
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
    margin.add_theme_constant_override("margin_left", 16)
    margin.add_theme_constant_override("margin_right", 16)
    margin.add_theme_constant_override("margin_top", 22)
    root.add_child(margin)
    var column := VBoxContainer.new()
    column.mouse_filter = Control.MOUSE_FILTER_IGNORE
    column.add_theme_constant_override("separation", 10)
    margin.add_child(column)

    # Carte de profil
    var card := PanelContainer.new()
    card.add_theme_stylebox_override("panel", UIKit.panel_style(Color(0.03, 0.12, 0.34, 0.84), 34, Color(1, 1, 1, 0.20), 2, true, 14))
    column.add_child(card)
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 14)
    card.add_child(row)
    hud_avatar_holder = Control.new()
    hud_avatar_holder.custom_minimum_size = Vector2(92, 92)
    hud_avatar_holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    hud_avatar_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
    row.add_child(hud_avatar_holder)
    var info := VBoxContainer.new()
    info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    info.add_theme_constant_override("separation", 5)
    row.add_child(info)

    var top_row := HBoxContainer.new()
    top_row.add_theme_constant_override("separation", 6)
    info.add_child(top_row)
    name_label = UIKit.label("", 26, UIKit.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
    name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    top_row.add_child(name_label)
    top_row.add_child(StarIcon.new().setup(26))
    stars_label = UIKit.label("0", 25, UIKit.GOLD)
    top_row.add_child(stars_label)

    var level_row := HBoxContainer.new()
    level_row.add_theme_constant_override("separation", 10)
    info.add_child(level_row)
    level_pill = UIKit.pill("Niv 1", 18, UIKit.GOLD, UIKit.ON_GOLD)
    level_row.add_child(level_pill)
    xp_bar = _make_bar(14, UIKit.GOLD)
    xp_bar.max_value = 1.0
    xp_bar.step = 0.001
    xp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    xp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    level_row.add_child(xp_bar)

    places_label = UIKit.label("", 17, UIKit.MUTED, HORIZONTAL_ALIGNMENT_LEFT, false)
    info.add_child(places_label)
    progress_bar = _make_bar(8, UIKit.GREEN)
    progress_bar.max_value = LOCATIONS.size()
    info.add_child(progress_bar)

    # Boutons
    var buttons := HBoxContainer.new()
    buttons.add_theme_constant_override("separation", 8)
    column.add_child(buttons)
    buttons.add_child(_hud_button("CARTE", "glass", _show_map))
    var players_button := _hud_button("JOUEURS", "blue", _open_players)
    buttons.add_child(players_button)
    players_badge = UIKit.pill("0", 16, UIKit.GREEN, Color(0.02, 0.18, 0.10))
    players_badge.anchor_left = 1.0
    players_badge.anchor_right = 1.0
    players_badge.anchor_top = 0.0
    players_badge.anchor_bottom = 0.0
    players_badge.offset_left = -34
    players_badge.offset_right = 6
    players_badge.offset_top = -12
    players_badge.offset_bottom = 18
    players_badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
    players_button.add_child(players_badge)
    buttons.add_child(_hud_button("GUIDE", "glass", _show_guide))
    buttons.add_child(_hud_button("AVATAR", "glass", _open_avatar_picker))

    # Objectif (avec flèche)
    var objective := PanelContainer.new()
    objective.add_theme_stylebox_override("panel", _chip_style())
    column.add_child(objective)
    var objective_row := HBoxContainer.new()
    objective_row.add_theme_constant_override("separation", 12)
    objective.add_child(objective_row)
    nav_arrow = NavArrow.new()
    objective_row.add_child(nav_arrow)
    var objective_column := VBoxContainer.new()
    objective_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    objective_column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    objective_row.add_child(objective_column)
    objective_column.add_child(UIKit.label("OBJECTIF", 14, UIKit.GOLD, HORIZONTAL_ALIGNMENT_LEFT, false))
    objective_label = UIKit.label("", 19, UIKit.WHITE, HORIZONTAL_ALIGNMENT_LEFT, false)
    objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    objective_column.add_child(objective_label)

    # Message contextuel
    prompt_chip = PanelContainer.new()
    prompt_chip.add_theme_stylebox_override("panel", _chip_style())
    prompt_chip.visible = false
    column.add_child(prompt_chip)
    prompt_label = UIKit.label("", 19, UIKit.WHITE, HORIZONTAL_ALIGNMENT_CENTER, false)
    prompt_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    prompt_chip.add_child(prompt_label)
    for node in [card, objective, prompt_chip]:
        (node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE


func _make_bar(height: int, fill_color: Color) -> ProgressBar:
    var bar := ProgressBar.new()
    bar.min_value = 0.0
    bar.show_percentage = false
    bar.custom_minimum_size = Vector2(0, height)
    var background := StyleBoxFlat.new()
    background.bg_color = Color(1, 1, 1, 0.16)
    background.set_corner_radius_all(height)
    var fill := StyleBoxFlat.new()
    fill.bg_color = fill_color
    fill.set_corner_radius_all(height)
    bar.add_theme_stylebox_override("background", background)
    bar.add_theme_stylebox_override("fill", fill)
    return bar


func _hud_button(text: String, kind: String, callback: Callable) -> Button:
    var button := Button.new()
    button.text = text
    button.custom_minimum_size = Vector2(0, 60)
    button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    UIKit.style_button(button, kind, 19)
    button.pressed.connect(callback)
    return button


func _set_prompt(text: String) -> void:
    prompt_label.text = text
    prompt_chip.visible = text != ""


func _refresh_hud() -> void:
    if not is_instance_valid(name_label):
        return
    name_label.text = GameState.player_name
    stars_label.text = str(GameState.stars)
    UIKit.set_pill_text(level_pill, "Niv %d" % GameState.level())
    xp_bar.value = GameState.level_progress()
    places_label.text = "Lieux validés : %d / %d   •   encore %d XP" % [
            GameState.completed.size(), LOCATIONS.size(), GameState.xp_to_next_level()]
    progress_bar.value = GameState.completed.size()
    if hud_avatar_holder.get_child_count() == 0:
        hud_avatar_holder.add_child(RoundAvatar.new().setup(GameState.avatar_index, 92))
    UIKit.set_pill_text(players_badge, str(Social.online_count()))
    for entry in beacons:
        var gem_material: StandardMaterial3D = entry["mat"]
        var done := GameState.completed.has(str(entry["id"]))
        var gem_color := Color("#5be28a") if done else Color("#ffe36e")
        gem_material.albedo_color = gem_color
        gem_material.emission = gem_color
        gem_material.emission_energy_multiplier = 1.8


func _update_beams() -> void:
    var target := str(target_location.get("id", ""))
    for beam_id in beams:
        var beam: MeshInstance3D = beams[beam_id]
        beam.visible = beam_id == target


func _update_navigation_hint() -> void:
    if not is_instance_valid(player) or not is_instance_valid(objective_label):
        return
    if target_location.is_empty():
        objective_label.text = "Exploration libre. Ouvre la CARTE pour choisir une destination."
        nav_arrow.visible = false
        return
    nav_arrow.visible = true
    var destination: Vector3 = target_location["pos"]
    var offset := destination - player.global_position
    var distance := Vector2(offset.x, offset.z).length()
    var heading := atan2(offset.x, -offset.z)
    nav_arrow.set_angle(heading)
    var sector := posmod(roundi(heading / (PI / 4.0)), 8)
    if distance < 6.0:
        objective_label.text = "Tu y es ! %s : appuie sur INTERAGIR." % str(target_location["title"])
    else:
        objective_label.text = "%s  •  cap %s  •  %d m" % [str(target_location["title"]), COMPASS[sector], int(distance)]


func _update_interaction_context() -> void:
    var next_context := ""
    if not active_location.is_empty():
        next_context = "loc:" + str(active_location["id"])
    elif near_player_id != -1:
        next_context = "pl:%d" % near_player_id
    if next_context == _context:
        return
    _context = next_context
    if next_context.begins_with("loc:"):
        _set_interact(true, "INTERAGIR")
        _set_prompt("Lieu découvert : %s. Appuie sur INTERAGIR." % str(active_location["title"]))
    elif next_context.begins_with("pl:"):
        _set_interact(true, "DÉFIER")
        _set_prompt("%s (niveau %d) est juste là. Appuie sur DÉFIER !" % [
                Social.name_of(near_player_id), Social.level_of(near_player_id)])
    else:
        _set_interact(false, "INTERAGIR")
        _set_prompt("")


func _set_interact(visible_flag: bool, label_text: String) -> void:
    if controls and controls.has_method("set_interact_label"):
        controls.set_interact_label(label_text)
    if controls and controls.has_method("show_interact_button"):
        controls.show_interact_button(visible_flag)


func _clamp_player() -> void:
    if not is_instance_valid(player):
        return
    var p := player.global_position
    var flat := Vector2(p.x, p.z)
    if flat.length() > WORLD_RADIUS:
        flat = flat.normalized() * WORLD_RADIUS
        player.global_position = Vector3(flat.x, p.y, flat.y)


# --- Fenêtre de dialogue ------------------------------------------------------------------------------------------------

func _build_dialog() -> void:
    dialog_layer = CanvasLayer.new()
    dialog_layer.layer = 5
    add_child(dialog_layer)
    dialog_shade = ColorRect.new()
    dialog_shade.color = Color(0.01, 0.06, 0.18, 0.80)
    dialog_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    dialog_layer.add_child(dialog_shade)
    var panel := PanelContainer.new()
    panel.anchor_left = 0.05
    panel.anchor_top = 0.12
    panel.anchor_right = 0.95
    panel.anchor_bottom = 0.88
    panel.add_theme_stylebox_override("panel", UIKit.panel_style(Color(0.05, 0.14, 0.38, 0.98), 38, UIKit.GOLD, 3, true, 22))
    dialog_shade.add_child(panel)
    var scroll := ScrollContainer.new()
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    panel.add_child(scroll)
    var box := VBoxContainer.new()
    box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    box.add_theme_constant_override("separation", 14)
    scroll.add_child(box)
    dialog_heading = UIKit.label("MISSION VIA", 30, UIKit.GOLD)
    box.add_child(dialog_heading)
    dialog_text = UIKit.label("", 22, UIKit.WHITE, HORIZONTAL_ALIGNMENT_LEFT, false)
    dialog_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    dialog_text.custom_minimum_size = Vector2(0, 90)
    box.add_child(dialog_text)
    answer_box = VBoxContainer.new()
    answer_box.add_theme_constant_override("separation", 10)
    box.add_child(answer_box)
    feedback_label = UIKit.label("", 20, UIKit.GREEN, HORIZONTAL_ALIGNMENT_LEFT, false)
    feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    box.add_child(feedback_label)
    close_button = Button.new()
    close_button.custom_minimum_size = Vector2(0, 64)
    UIKit.style_button(close_button, "gold", 22)
    close_button.pressed.connect(_close_dialog)
    box.add_child(close_button)
    dialog_layer.visible = false


func _open_dialog(heading: String, body: String, feedback := "") -> void:
    dialog_layer.visible = true
    dialog_heading.text = heading
    dialog_text.text = body
    feedback_label.text = feedback
    feedback_label.add_theme_color_override("font_color", UIKit.GREEN)
    close_button.text = "RETOURNER À L'AVENTURE"
    _clear_answers()
    dialog_shade.modulate.a = 0.0
    create_tween().tween_property(dialog_shade, "modulate:a", 1.0, 0.18)


func _clear_answers() -> void:
    for child in answer_box.get_children():
        answer_box.remove_child(child)
        child.queue_free()


## Bouton large dont le texte passe à la ligne si besoin.
func _choice_button(text: String, kind := "glass", min_height := 66) -> Button:
    var button := Button.new()
    button.custom_minimum_size = Vector2(0, min_height)
    button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    UIKit.style_button(button, kind, 21)
    var text_color := UIKit.ON_GOLD if kind == "gold" or kind == "green" else UIKit.WHITE
    var text_label := UIKit.label(text, 21, text_color, HORIZONTAL_ALIGNMENT_CENTER, false)
    text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    text_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    text_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    text_label.offset_left = 18
    text_label.offset_right = -18
    button.add_child(text_label)
    return button


func _close_dialog() -> void:
    dialog_layer.visible = false
    _waiting_id = -1


# --- Lieux et missions ---------------------------------------------------------------------------------------------------------

func _load_target() -> void:
    for data in LOCATIONS:
        if str(data["id"]) == GameState.target_id:
            target_location = data
            break


func _on_location_entered(body: Node3D, data: Dictionary) -> void:
    if body == player:
        active_location = data


func _on_location_exited(body: Node3D, data: Dictionary) -> void:
    if body != player:
        return
    if str(active_location.get("id", "")) == str(data["id"]):
        active_location = {}


func interact() -> void:
    if not active_location.is_empty():
        _open_location(active_location)
    elif near_player_id != -1:
        _open_player_card(near_player_id)
    else:
        _show_map()


func _open_location(data: Dictionary) -> void:
    var done := GameState.completed.has(str(data["id"]))
    _open_dialog(str(data["title"]).to_upper(), "%s\n\n%s" % [str(data["subtitle"]), str(data["question"])],
            "Déjà validé : tu peux rejouer pour réviser." if done else "Défi découvert : choisis une réponse.")
    var answers: Array = data["answers"]
    for i in answers.size():
        var button := _choice_button(str(answers[i]))
        button.pressed.connect(_answer.bind(data, i, button))
        answer_box.add_child(button)


func _answer(data: Dictionary, index: int, button: Button) -> void:
    if index == int(data["correct"]):
        var result := GameState.award_location(str(data["id"]))
        var message := "Bonne réponse !\n" + str(data["fact"])
        if bool(result["first"]):
            message += "\n\n+%d XP et 1 étoile gagnée !" % GameState.LOCATION_XP
        if bool(result["leveled"]):
            message += "\nNIVEAU SUPÉRIEUR : tu passes niveau %d !" % GameState.level()
        feedback_label.text = message
        feedback_label.add_theme_color_override("font_color", UIKit.GREEN)
        for child in answer_box.get_children():
            (child as Button).disabled = true
        UIKit.style_button(button, "green", 21)
        button.disabled = false
        button.mouse_filter = Control.MOUSE_FILTER_IGNORE
        close_button.text = "CONTINUER L'AVENTURE"
        UIKit.confetti(dialog_shade, get_viewport().get_visible_rect().size * Vector2(0.5, 0.4), 80)
    else:
        feedback_label.text = "Pas tout à fait. Relis la question et cherche la réponse qui explique le mieux la situation. Tu peux réessayer !"
        feedback_label.add_theme_color_override("font_color", UIKit.ORANGE)
        button.disabled = true
    _refresh_hud()


func _show_guide() -> void:
    _open_dialog("GUIDE DE L'EXPLORATEUR",
            "1. Utilise le joystick pour marcher.\n2. Active COURIR pour avancer plus vite.\n3. Appuie sur SAUTER pour franchir les petits obstacles.\n4. Ouvre CARTE pour choisir une destination : une flèche et un faisceau lumineux te guident.\n5. Approche-toi d'un bâtiment puis appuie sur INTERAGIR pour relever sa mission.\n6. Rencontre les autres joueurs sur la place : appuie sur DÉFIER, ou ouvre JOUEURS pour voir qui est en ligne.\n7. Gagne de l'XP pour monter de niveau. Lis les explications : le but est d'apprendre !",
            "Progression : %d lieux validés sur %d." % [GameState.completed.size(), LOCATIONS.size()])


func _show_map() -> void:
    _open_dialog("CARTE DE VIA WORLD",
            "Choisis une destination. Une flèche et un faisceau lumineux t'indiqueront la direction.",
            "Progression : %d/%d lieux validés  •  %d étoiles" % [GameState.completed.size(), LOCATIONS.size(), GameState.stars])
    for data in LOCATIONS:
        var done := GameState.completed.has(str(data["id"]))
        var kind := "green" if done else "glass"
        var prefix := "Validé  •  " if done else ""
        var button := _choice_button("%s%s  —  %s" % [prefix, str(data["title"]), str(data["subtitle"])], kind, 64)
        button.pressed.connect(_select_destination.bind(data))
        answer_box.add_child(button)
    var free_button := _choice_button("Continuer en exploration libre", "ghost", 56)
    free_button.pressed.connect(_clear_destination)
    answer_box.add_child(free_button)


func _select_destination(data: Dictionary) -> void:
    target_location = data
    GameState.set_target(str(data["id"]))
    _update_beams()
    _close_dialog()


func _clear_destination() -> void:
    target_location = {}
    GameState.set_target("")
    _update_beams()
    _close_dialog()


# --- Rencontres avec les autres joueurs ------------------------------------------------------------------------------------------

func _open_player_card(id: int) -> void:
    _open_dialog(Social.name_of(id).to_upper(),
            "Niveau %d  •  %s\n\nPropose-lui un défi : un duel de 5 questions, ou un défi en équipe." % [
                    Social.level_of(id), Social.status_text(id)])
    var duel := _choice_button("LANCER UN DUEL", "gold", 66)
    duel.pressed.connect(_invite_from_card.bind(id, "duel"))
    answer_box.add_child(duel)
    var coop := _choice_button("JOUER ENSEMBLE", "blue", 66)
    coop.pressed.connect(_invite_from_card.bind(id, "coop"))
    answer_box.add_child(coop)
    var everyone := _choice_button("Voir tous les joueurs", "glass", 56)
    everyone.pressed.connect(_open_players)
    answer_box.add_child(everyone)


func _invite_from_card(id: int, mode: String) -> void:
    if _waiting_id != -1:
        return
    _waiting_id = id
    feedback_label.text = "Invitation envoyée à %s… en attente de sa réponse." % Social.name_of(id)
    feedback_label.add_theme_color_override("font_color", UIKit.GOLD)
    for child in answer_box.get_children():
        (child as Button).disabled = true
    Social.send_invite(id, mode)


func _on_invite_answered(id: int, mode: String, accepted: bool, reason: String) -> void:
    if id != _waiting_id or not dialog_layer.visible:
        return
    if accepted:
        feedback_label.text = "%s a accepté ! C'est parti…" % Social.name_of(id)
        feedback_label.add_theme_color_override("font_color", UIKit.GREEN)
        get_tree().create_timer(0.9).timeout.connect(func() -> void:
            if _waiting_id == id:
                Social.start_match(id, mode))
    else:
        _waiting_id = -1
        feedback_label.text = "%s %s." % [Social.name_of(id), reason]
        feedback_label.add_theme_color_override("font_color", UIKit.ORANGE)
        for child in answer_box.get_children():
            (child as Button).disabled = false


func _open_players() -> void:
    GameState.return_scene = GameState.WORLD_SCENE
    get_tree().change_scene_to_file(Social.PLAYERS_SCENE)


func _open_avatar_picker() -> void:
    get_tree().change_scene_to_file(AVATAR_PICKER_SCENE)
