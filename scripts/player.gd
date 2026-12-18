extends CharacterBody3D
## Joueur 3D : se déplace au joystick ou au clavier.
## Son apparence est l'avatar choisi par le joueur (GameState.avatar_index).

@export var walk_speed: float = 3.5
@export var run_speed: float = 5.5
@export var jump_velocity: float = 5.0
@export var gravity: float = 15.0

const AVATAR_HEIGHT := 1.85    # taille du personnage dans le monde (en mètres)
const FEET_OFFSET := -0.95     # bas de la capsule de collision, par rapport au joueur
const GROUND_Y := 0.0          # hauteur du sol
const SHADOW_SIZE := 1.1       # diamètre de l'ombre sous les pieds

var move_input := Vector2.ZERO
var jump_requested := false
var run_requested := false
var camera_rig: Node3D
var camera_offset := Vector3(0, 3.0, 7.0)

var avatar_root: Node3D        # pivot placé aux pieds : sert aux animations
var avatar_sprite: Sprite3D
var ground_shadow: MeshInstance3D
var anim_time := 0.0


func _ready() -> void:
    camera_rig = get_parent().get_node_or_null("CameraRig")
    _build_avatar()
    _build_ground_shadow()
    _update_ground_shadow()


# --- Construction de l'apparence ---------------------------------------------------

func _build_avatar() -> void:
    var texture := AvatarCatalog.load_texture(GameState.avatar_index)
    if texture == null:
        return

    avatar_root = Node3D.new()
    avatar_root.name = "Avatar"
    avatar_root.position = Vector3(0, FEET_OFFSET, 0)
    add_child(avatar_root)

    # L'avatar est une image qui reste toujours tournée vers la caméra
    avatar_sprite = Sprite3D.new()
    avatar_sprite.name = "Sprite"
    avatar_sprite.texture = texture
    avatar_sprite.pixel_size = AVATAR_HEIGHT / float(texture.get_height())
    avatar_sprite.position = Vector3(0, AVATAR_HEIGHT * 0.5, 0)
    avatar_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
    avatar_sprite.shaded = false
    avatar_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    avatar_sprite.double_sided = true
    avatar_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
    avatar_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    avatar_root.add_child(avatar_sprite)


func _build_ground_shadow() -> void:
    var material := StandardMaterial3D.new()
    material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    material.cull_mode = BaseMaterial3D.CULL_DISABLED
    material.albedo_texture = GradientFactory.radial(Color(0, 0, 0, 0.55), Color(0, 0, 0, 0.0))

    var mesh := PlaneMesh.new()
    mesh.size = Vector2(SHADOW_SIZE, SHADOW_SIZE)

    ground_shadow = MeshInstance3D.new()
    ground_shadow.name = "OmbreSol"
    ground_shadow.mesh = mesh
    ground_shadow.material_override = material
    ground_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    ground_shadow.top_level = true    # reste posée au sol, même pendant un saut
    add_child(ground_shadow)


# --- Mouvement -----------------------------------------------------------------------

func _physics_process(delta: float) -> void:
    var keyboard := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
    var input_vec := move_input if move_input.length() > 0.05 else keyboard
    if input_vec.length() > 1.0:
        input_vec = input_vec.normalized()
    var direction := Vector3(input_vec.x, 0, input_vec.y)
    var moving := direction.length() > 0.08
    var sprint := run_requested or Input.is_key_pressed(KEY_SHIFT)
    var speed := run_speed if sprint else walk_speed
    velocity.x = direction.x * speed
    velocity.z = direction.z * speed
    if not is_on_floor():
        velocity.y -= gravity * delta
    elif jump_requested or Input.is_key_pressed(KEY_SPACE):
        velocity.y = jump_velocity
    jump_requested = false
    move_and_slide()

    _animate_avatar(delta, moving, sprint)
    _update_ground_shadow()
    _follow_with_camera(delta)


func _follow_with_camera(delta: float) -> void:
    if not camera_rig:
        return
    var target := global_position + camera_offset
    camera_rig.global_position = camera_rig.global_position.lerp(target, min(delta * 5.0, 1.0))
    camera_rig.look_at(global_position + Vector3(0, 1.0, 0), Vector3.UP)


# --- Animation de l'avatar -------------------------------------------------------------
# L'avatar est une image : on lui donne vie avec de petits rebonds et étirements.

func _animate_avatar(delta: float, moving: bool, sprinting: bool) -> void:
    if not avatar_root:
        return
    anim_time += delta
    var bounce := 0.0     # hauteur du rebond (m)
    var stretch := 0.0    # étirement vertical (+ = plus grand)
    if not is_on_floor():
        stretch = 0.05
    elif moving:
        var rhythm := 14.0 if sprinting else 10.0
        bounce = absf(sin(anim_time * rhythm)) * (0.09 if sprinting else 0.06)
    else:
        stretch = sin(anim_time * 2.2) * 0.012    # respiration au repos
    avatar_root.position.y = FEET_OFFSET + bounce
    avatar_root.scale = Vector3(1.0, 1.0 + stretch, 1.0)


func _update_ground_shadow() -> void:
    if not ground_shadow:
        return
    var height := maxf(global_position.y + FEET_OFFSET - GROUND_Y, 0.0)
    var shrink := 1.0 - clampf(height / 3.0, 0.0, 0.5)
    ground_shadow.global_position = Vector3(global_position.x, GROUND_Y + 0.02, global_position.z)
    ground_shadow.scale = Vector3(shrink, 1.0, shrink)


func set_mobile_input(vector: Vector2, jumping: bool, running: bool) -> void:
    move_input = vector
    jump_requested = jump_requested or jumping
    run_requested = running
