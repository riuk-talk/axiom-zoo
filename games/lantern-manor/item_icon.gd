extends Control
# Petite vignette : un objet (commande, réserve, album) ou le visage d'un personnage.

const Art := preload("res://games/lantern-manor/art.gd")

var item: Dictionary = {}
var face := ""
var mood := ""
var ok := false          # contour vert : l'objet demandé est disponible
var show_level := true
var bg := Color.html("#13303f")


static func make(it: Dictionary, px: float):
    var c = load("res://games/lantern-manor/item_icon.gd").new()
    c.item = it
    c.custom_minimum_size = Vector2(px, px)
    c.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return c


static func make_face(who: String, px: float):
    var c = load("res://games/lantern-manor/item_icon.gd").new()
    c.face = who
    c.custom_minimum_size = Vector2(px, px)
    c.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return c


func _draw() -> void:
    var r := Rect2(Vector2.ZERO, size)
    if face != "":
        Art.draw_face(self, r, face, mood)
        return
    if bg.a > 0.0:
        Art.round_rect(self, r, size.x * 0.22, bg, Color.html("#8fbf98"), 3.0 if ok else 0.0)
    if not item.is_empty():
        Art.draw_item(self, r.grow(-size.x * 0.06), item, show_level)
