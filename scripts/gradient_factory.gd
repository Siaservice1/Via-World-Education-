class_name GradientFactory
extends RefCounted
## Petites fabriques de dégradés réutilisables (fond d'écran, halo lumineux, ombre au sol).


## Dégradé vertical : `top` en haut, `bottom` en bas.
static func vertical(top: Color, bottom: Color) -> GradientTexture2D:
    var texture := _make(top, bottom)
    texture.fill = GradientTexture2D.FILL_LINEAR
    texture.fill_from = Vector2(0.5, 0.0)
    texture.fill_to = Vector2(0.5, 1.0)
    texture.width = 8
    texture.height = 512
    return texture


## Dégradé circulaire : `inner` au centre, `outer` sur le bord.
## `center` et `edge` sont exprimés de 0 à 1 dans l'image.
static func radial(inner: Color, outer: Color,
        center := Vector2(0.5, 0.5), edge := Vector2(1.0, 0.5)) -> GradientTexture2D:
    var texture := _make(inner, outer)
    texture.fill = GradientTexture2D.FILL_RADIAL
    texture.fill_from = center
    texture.fill_to = edge
    texture.width = 256
    texture.height = 256
    return texture


static func _make(from: Color, to: Color) -> GradientTexture2D:
    var gradient := Gradient.new()
    gradient.offsets = PackedFloat32Array([0.0, 1.0])
    gradient.colors = PackedColorArray([from, to])
    var texture := GradientTexture2D.new()
    texture.gradient = gradient
    return texture
