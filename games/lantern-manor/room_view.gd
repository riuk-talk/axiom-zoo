extends Control
# Affiche l'illustration d'une aile ; « flash » anime la restauration d'un élément.

const RoomArt := preload("res://games/lantern-manor/room_art.gd")

var wing := "hall"
var done := {}
var flash := 0.0


func _ready() -> void:
    resized.connect(func():
        var h := size.x * 260.0 / 400.0
        if absf(custom_minimum_size.y - h) > 0.5:
            custom_minimum_size.y = h)


func play_flash() -> void:
    flash = 1.0
    var tw := create_tween()
    tw.tween_property(self, "flash", 0.0, 1.2)
    tw.parallel().tween_method(func(_v): queue_redraw(), 0.0, 1.0, 1.2)


func _draw() -> void:
    var sb := StyleBoxFlat.new()
    RoomArt.draw_room(self, Rect2(Vector2.ZERO, size), wing, done, flash)
    sb.bg_color = Color(0, 0, 0, 0)
    sb.border_color = Color(0.169, 0.322, 0.4)
    sb.set_border_width_all(2)
    sb.set_corner_radius_all(4)
    draw_style_box(sb, Rect2(Vector2.ZERO, size))
