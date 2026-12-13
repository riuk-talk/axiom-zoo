extends Control
# Décor de fête (Nouvel An asiatique) au-dessus des commandes : guirlande de lanternes qui se balancent.
# Une image assets/fete_lantern.png remplace la lanterne dessinée.

const Art := preload("res://games/lantern-manor/art.gd")

var t := 0.0
var count := 7


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    custom_minimum_size.y = 58


func _process(delta: float) -> void:
    t += delta
    queue_redraw()


func _draw() -> void:
    var w := size.x
    # cordon en chaînette
    var pts := PackedVector2Array()
    for i in range(33):
        var x := w * i / 32.0
        var u := fmod(x / (w / (count - 1)), 1.0)
        pts.append(Vector2(x, 6 + 10 * sin(u * PI)))
    draw_polyline(pts, Color("#e7b54a"), 2.0, true)
    var tex := Art.texture("fete_lantern")
    for i in range(count):
        var x := (i + 0.5) * w / count
        var u := fmod(x / (w / (count - 1)), 1.0)
        var top := Vector2(x, 6 + 10 * sin(u * PI))
        var sway := sin(t * 1.6 + i * 1.3) * 0.12
        var gold := i % 2 == 1
        draw_set_transform(top, sway, Vector2.ONE)
        if tex != null:
            var h := 44.0 if not gold else 36.0
            var ww := h * tex.get_width() / float(tex.get_height())
            draw_texture_rect(tex, Rect2(-ww / 2.0, 2, ww, h), false, Color(1, 0.9, 0.55) if gold else Color.WHITE)
        else:
            lantern(Vector2.ZERO, 0.8 if gold else 1.0, Color("#f2b84b") if gold else Color("#d8322b"))
        draw_set_transform(Vector2.ZERO)


func lantern(p: Vector2, k: float, body: Color) -> void:
    var gold := Color("#f5cf6a")
    draw_line(p, p + Vector2(0, 6) * k, gold, 2.0)
    draw_rect(Rect2(p + Vector2(-7, 6) * k, Vector2(14, 4) * k), gold)
    var c := p + Vector2(0, 21) * k
    draw_circle(c + Vector2(0, 2) * k, 15.0 * k, Color(1.0, 0.75, 0.3, 0.18))
    var pts := PackedVector2Array()
    for i in range(24):
        var a := TAU * i / 24.0
        pts.append(c + Vector2(cos(a) * 13.0, sin(a) * 11.0) * k)
    draw_colored_polygon(pts, body)
    for dx in [-6.0, 0.0, 6.0]:
        draw_line(c + Vector2(dx, -10) * k, c + Vector2(dx * 1.3, 0) * k, body.darkened(0.25), 1.2)
        draw_line(c + Vector2(dx * 1.3, 0) * k, c + Vector2(dx, 10) * k, body.darkened(0.25), 1.2)
    draw_circle(c + Vector2(-4, -3) * k, 3.0 * k, Color(1, 1, 1, 0.35))
    draw_rect(Rect2(p + Vector2(-6, 31) * k, Vector2(12, 3) * k), gold)
    draw_line(p + Vector2(0, 34) * k, p + Vector2(0, 44) * k, body, 3.0 * k)
