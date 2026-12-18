class_name RoundAvatar
extends Control
## Portrait rond d'un avatar (visage recadré), avec anneau coloré et pastille de statut.

var avatar_index := 0
var status := "none"          # none | online | busy | offline
var ring_color := Color(0.98, 0.77, 0.17)
var diameter := 96.0
var _texture: Texture2D


func setup(index: int, size_px: float, new_status := "none", ring := Color(0.98, 0.77, 0.17)) -> RoundAvatar:
    avatar_index = index
    diameter = size_px
    status = new_status
    ring_color = ring
    _texture = AvatarCatalog.load_texture(index)
    custom_minimum_size = Vector2(size_px, size_px)
    size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    size_flags_vertical = Control.SIZE_SHRINK_CENTER
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    queue_redraw()
    return self


func _draw() -> void:
    var center := Vector2(diameter, diameter) * 0.5
    var radius := diameter * 0.5 - 4.0
    draw_circle(center, radius, Color(0.10, 0.22, 0.55))
    if _texture != null:
        var tw := float(_texture.get_width())
        var th := float(_texture.get_height())
        var span_u := 0.62                          # largeur de la zone visage
        var span_v := span_u * tw / th              # hauteur correspondante
        var points := PackedVector2Array()
        var uvs := PackedVector2Array()
        for i in 40:
            var angle := TAU * float(i) / 40.0
            var dir := Vector2(cos(angle), sin(angle))
            points.append(center + dir * radius)
            uvs.append(Vector2(0.5 + dir.x * span_u * 0.5, span_v * 0.5 + dir.y * span_v * 0.5))
        draw_colored_polygon(points, Color.WHITE, uvs, _texture)
    draw_arc(center, radius, 0.0, TAU, 48, ring_color, 4.0, true)
    if status != "none":
        var dot_center := center + Vector2(radius, radius) * 0.74
        var dot_radius := diameter * 0.115
        var dot_color := Color(0.62, 0.68, 0.78)
        if status == "online":
            dot_color = Color(0.25, 0.88, 0.52)
        elif status == "busy":
            dot_color = Color(1.0, 0.62, 0.20)
        draw_circle(dot_center, dot_radius + 3.5, Color(0.03, 0.12, 0.34))
        draw_circle(dot_center, dot_radius, dot_color)
