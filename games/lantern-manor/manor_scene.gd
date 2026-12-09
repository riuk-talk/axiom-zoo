extends Control
# Vue d'ensemble du domaine : chaque tâche faite allume une fenêtre ; chaque aile finie, sa lanterne.
# Repère 400 × 230.

const Art := preload("res://games/lantern-manor/art.gd")

var done := {}

const STARS := [[30, 20], [90, 40], [150, 15], [220, 30], [260, 12], [300, 50], [370, 25], [60, 60], [120, 70]]
const AMBER := Color(0.949, 0.722, 0.294)
const OFF := Color(0.141, 0.204, 0.235)


func _ready() -> void:
    resized.connect(func():
        var h := size.x * 230.0 / 400.0
        if absf(custom_minimum_size.y - h) > 0.5:
            custom_minimum_size.y = h)


func on(id: String) -> bool:
    return done.has(id)


func win(x: float, y: float, w: float, h: float, id: String) -> void:
    if on(id):
        draw_rect(Rect2(x - 2, y - 2, w + 4, h + 4), Color(AMBER, 0.35))
    draw_rect(Rect2(x, y, w, h), AMBER if on(id) else OFF)


func dot(c: Vector2, rad: float, id: String) -> void:
    if on(id):
        for i in range(4):
            draw_circle(c, rad * (3.0 - i * 0.5), Color(AMBER, 0.08))
    draw_circle(c, rad, AMBER if on(id) else OFF)


func _draw() -> void:
    var k := size.x / 400.0
    draw_set_transform(Vector2.ZERO, 0, Vector2(k, k))
    var top := Color.html("#0b1c2b")
    var bot := Color.html("#2a4d66")
    draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(400, 0), Vector2(400, 230), Vector2(0, 230)]), PackedColorArray([top, top, bot, bot]))
    for s in STARS:
        draw_circle(Vector2(s[0], s[1]), 1.3, Color(1, 1, 1, 0.7))
    draw_circle(Vector2(60, 34), 12, Color(0.98, 0.95, 0.85, 0.9))
    draw_circle(Vector2(65, 30), 11, top.lerp(bot, 0.1))
    if on("t4"):
        var beam := Color.html("#ffe9a8")
        draw_polygon(PackedVector2Array([Vector2(343, 49), Vector2(0, 10), Vector2(0, 70)]), PackedColorArray([Color(beam, 0.45), Color(beam, 0.0), Color(beam, 0.0)]))
    draw_rect(Rect2(0, 168, 400, 62), Color.html("#0e3047"))
    for y in [178, 192, 206]:
        draw_dashed_line(Vector2(0, y), Vector2(400, y), Color.html("#1d4c69"), 2, 14)
    if on("a5"):
        draw_circle(Vector2(240, 178), 2.5, Color(1, 0.95, 0.7))
    # falaise
    var cliff := PackedVector2Array([Vector2(0, 150)])
    for i in range(1, 13):
        var t := i / 12.0
        cliff.append(Vector2(0, 150) * (1 - t) * (1 - t) + Vector2(120, 128) * 2 * (1 - t) * t + Vector2(250, 140) * t * t)
    cliff.append_array([Vector2(330, 110), Vector2(360, 112), Vector2(400, 150), Vector2(400, 200), Vector2(0, 200)])
    draw_colored_polygon(cliff, Color.html("#1c2a24"))
    # manoir : rez-de-chaussée = hall, étage = bibliothèque, toit = grenier
    draw_rect(Rect2(110, 70, 130, 76), Color.html("#3b4148"))
    draw_colored_polygon(PackedVector2Array([Vector2(102, 72), Vector2(175, 32), Vector2(248, 72)]), Color.html("#262b30"))
    draw_rect(Rect2(165, 118, 20, 28), Color.html("#1c2024"))
    var hall := ["h1", "h2", "h3", "h5", "h4"]
    var hx := [118, 138, 192, 212, 228]
    for i in range(5):
        win(hx[i], 122, 10, 12, hall[i])
    var lib := ["b1", "b2", "b3", "b4", "b5"]
    for i in range(5):
        win(118 + i * 24, 84, 10, 14, lib[i])
    var att := ["a1", "a2", "a3", "a4", "a5"]
    for i in range(5):
        dot(Vector2(155 + i * 10, 58), 3, att[i])
    # jardin
    var gar := ["g1", "g2", "g3", "g5", "g4"]
    for i in range(5):
        draw_colored_polygon(Art.ellipse(Vector2(14 + i * 18, 146), 10, 8), Color.html("#5f9a6c") if on(gar[i]) else Color.html("#2c3b33"))
    dot(Vector2(98, 132), 3.5, "g4")
    # abri du canot, au pied de la falaise
    draw_rect(Rect2(262, 152, 40, 20), Color.html("#4a3a2c"))
    draw_colored_polygon(PackedVector2Array([Vector2(258, 152), Vector2(282, 140), Vector2(306, 152)]), Color.html("#2e241c"))
    var boat := ["c1", "c2", "c3", "c4", "c5"]
    for i in range(5):
        win(266 + i * 7, 158, 4, 6, boat[i])
    # phare
    draw_colored_polygon(PackedVector2Array([Vector2(330, 112), Vector2(336, 52), Vector2(350, 52), Vector2(356, 112)]), Color.html("#d9d3c7"))
    draw_rect(Rect2(334, 70, 18, 7), Color.html("#b2473c"))
    draw_rect(Rect2(335, 92, 16, 7), Color.html("#b2473c"))
    var tw := ["t1", "t2", "t3", "t5"]
    for i in range(4):
        win(341, 80 + i * 7, 5, 4, tw[i])
    draw_rect(Rect2(333, 44, 20, 10), Color.html("#222222"))
    dot(Vector2(343, 49), 5, "t4")
    draw_colored_polygon(PackedVector2Array([Vector2(331, 44), Vector2(343, 34), Vector2(355, 44)]), Color.html("#222222"))
    draw_set_transform_matrix(Transform2D.IDENTITY)
