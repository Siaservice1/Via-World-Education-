class_name NavArrow
extends Control
## Flèche de navigation : pointe vers la destination choisie (le nord est en haut de l'écran).

var angle := 0.0
var color := Color(0.98, 0.77, 0.17)


func _init() -> void:
    custom_minimum_size = Vector2(56, 56)
    mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_angle(value: float) -> void:
    angle = value
    queue_redraw()


func _draw() -> void:
    var center := size * 0.5
    var radius := minf(size.x, size.y) * 0.42
    draw_circle(center, radius * 1.18, Color(1, 1, 1, 0.14))
    var dir := Vector2(sin(angle), -cos(angle))
    var perp := Vector2(-dir.y, dir.x)
    var tip := center + dir * radius
    var base := center - dir * radius * 0.6
    draw_colored_polygon(PackedVector2Array([
            tip, base + perp * radius * 0.62, center - dir * radius * 0.15, base - perp * radius * 0.62]), color)
