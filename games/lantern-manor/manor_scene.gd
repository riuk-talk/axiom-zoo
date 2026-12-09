extends Control
# Vue du manoir et du phare sur la falaise ; les fenêtres s'allument avec les tâches faites.
# Dessin porté du SVG du prototype (repère 400 × 230).

const Art := preload("res://games/lantern-manor/art.gd")

var done := {}

const STARS := [[30, 20], [90, 40], [150, 15], [220, 30], [260, 12], [300, 50], [370, 25], [60, 60]]
const AMBER := Color(0.949, 0.722, 0.294)
const OFF := Color(0.141, 0.204, 0.235)


func _ready() -> void:
    resized.connect(func():
        var h := size.x * 230.0 / 400.0
        if absf(custom_minimum_size.y - h) > 0.5:
            custom_minimum_size.y = h)


func on(id: String) -> bool:
    return done.has(id)


func win_rect(r: Rect2, id: String) -> void:
    if on(id):
        draw_rect(r.grow(2), Color(AMBER, 0.35))
    draw_rect(r, AMBER if on(id) else OFF)


func win_circle(c: Vector2, rad: float, id: String) -> void:
    if on(id):
        draw_circle(c, rad + 2.5, Color(AMBER, 0.35))
    draw_circle(c, rad, AMBER if on(id) else OFF)


func _draw() -> void:
    var k := size.x / 400.0
    draw_set_transform(Vector2.ZERO, 0, Vector2(k, k))
    var top := Color.html("#0b1c2b")
    var bot := Color.html("#2a4d66")
    draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(400, 0), Vector2(400, 230), Vector2(0, 230)]), PackedColorArray([top, top, bot, bot]))
    for s in STARS:
        draw_circle(Vector2(s[0], s[1]), 1.3, Color(1, 1, 1, 0.7))
    if on("t4"):
        var beam := Color.html("#ffe9a8")
        draw_polygon(PackedVector2Array([Vector2(338, 62), Vector2(400, 40), Vector2(400, 100)]), PackedColorArray([Color(beam, 0.55), Color(beam, 0.0), Color(beam, 0.0)]))
    draw_rect(Rect2(0, 170, 400, 60), Color.html("#0e3047"))
    for y in [178, 192]:
        draw_dashed_line(Vector2(0, y), Vector2(400, y), Color.html("#1d4c69"), 2, 14)
    var cliff := PackedVector2Array([Vector2(0, 150)])
    for i in range(1, 13):
        var t := i / 12.0
        cliff.append(Vector2(0, 150) * (1 - t) * (1 - t) + Vector2(120, 128) * 2 * (1 - t) * t + Vector2(250, 140) * t * t)
    cliff.append_array([Vector2(330, 110), Vector2(360, 112), Vector2(400, 150), Vector2(400, 200), Vector2(0, 200)])
    draw_colored_polygon(cliff, Color.html("#1c2a24"))
    draw_rect(Rect2(110, 88, 130, 58), Color.html("#3b4148"))
    draw_colored_polygon(PackedVector2Array([Vector2(102, 90), Vector2(175, 50), Vector2(248, 90)]), Color.html("#262b30"))
    draw_rect(Rect2(164, 114, 22, 32), Color.html("#1c2024"))
    for w in [["h1", 124], ["h2", 144], ["h3", 194], ["h4", 214]]:
        win_rect(Rect2(w[1], 98, 14, 14), w[0])
    win_circle(Vector2(175, 72), 7, "h4")
    var ids := ["g1", "g2", "g3", "g4"]
    for i in range(4):
        draw_colored_polygon(Art.ellipse(Vector2(22 + i * 22, 146), 12, 9), Color.html("#5f9a6c") if on(ids[i]) else Color.html("#2c3b33"))
    draw_rect(Rect2(55, 126, 14, 12), Color.html("#5a6168"))
    win_circle(Vector2(62, 122), 4, "g4")
    draw_colored_polygon(PackedVector2Array([Vector2(330, 112), Vector2(336, 52), Vector2(350, 52), Vector2(356, 112)]), Color.html("#d9d3c7"))
    draw_rect(Rect2(334, 70, 18, 7), Color.html("#b2473c"))
    draw_rect(Rect2(335, 92, 16, 7), Color.html("#b2473c"))
    var tids := ["t1", "t2", "t3"]
    for i in range(3):
        win_rect(Rect2(340, 80 + i * 10, 6, 5), tids[i])
    draw_rect(Rect2(333, 44, 20, 10), Color.html("#222222"))
    win_circle(Vector2(343, 49), 5, "t4")
    draw_colored_polygon(PackedVector2Array([Vector2(331, 44), Vector2(343, 34), Vector2(355, 44)]), Color.html("#222222"))
    draw_set_transform_matrix(Transform2D.IDENTITY)
