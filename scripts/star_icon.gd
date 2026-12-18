class_name StarIcon
extends Control
## Petite étoile dessinée (évite de dépendre des emojis, absents de certaines polices).

var color := Color(0.98, 0.77, 0.17)
var filled := true


func setup(px: float, star_color := Color(0.98, 0.77, 0.17), is_filled := true) -> StarIcon:
    custom_minimum_size = Vector2(px, px)
    color = star_color
    filled = is_filled
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    queue_redraw()
    return self


func _draw() -> void:
    var center := size * 0.5
    var outer := minf(size.x, size.y) * 0.5
    var inner := outer * 0.45
    var points := PackedVector2Array()
    for i in 10:
        var radius := outer if i % 2 == 0 else inner
        var angle := -PI * 0.5 + TAU * float(i) / 10.0
        points.append(center + Vector2(cos(angle), sin(angle)) * radius)
    if filled:
        draw_colored_polygon(points, color)
    else:
        points.append(points[0])
        draw_polyline(points, Color(color.r, color.g, color.b, 0.45), 2.5, true)
