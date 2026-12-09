# Illustration d'une aile du manoir (repère 400 × 260).
# Chaque tâche fait apparaître son élément ; tant qu'elle n'est pas faite, l'élément
# est une silhouette translucide (ou un encombrement, pour les tâches de déblaiement).
# La dernière tâche de chaque aile rallume sa lanterne et réchauffe toute la pièce.
# Si assets/room_<aile>_before.png / _after.png existent, ils remplacent le dessin.

const A := preload("res://games/lantern-manor/art.gd")
const W := 400.0
const H := 260.0


static func draw_room(ci: CanvasItem, rect: Rect2, wing: String, done: Dictionary, flash := 0.0) -> void:
    var all_done := true
    var n := 0
    var ids := _ids(wing)
    for id in ids:
        if done.has(id):
            n += 1
        else:
            all_done = false
    var tex := A.texture("room_%s_%s" % [wing, "after" if all_done else "before"])
    if tex != null:
        ci.draw_texture_rect(tex, A.fit(rect, tex.get_size()), false)
        return
    var k := rect.size.x / W
    A.begin(ci, rect.position, k)
    A.ghost = false
    match wing:
        "hall": _hall(done)
        "garden": _garden(done)
        "library": _library(done)
        "tower": _tower(done)
        "boathouse": _boathouse(done)
        "attic": _attic(done)
    # pénombre qui recule avec la restauration, chaleur quand la lanterne est rallumée
    var lit := done.has(ids[ids.size() - 1])
    var dark := 0.42 * (1.0 - float(n) / ids.size())
    if dark > 0.0:
        ci.draw_rect(Rect2(0, 0, W, H), Color(0.02, 0.05, 0.08, dark))
    if lit:
        ci.draw_rect(Rect2(0, 0, W, H), Color(1.0, 0.75, 0.35, 0.08))
    if flash > 0.0:
        ci.draw_rect(Rect2(0, 0, W, H), Color(1.0, 0.9, 0.6, flash * 0.5))
    A.ghost = false
    A.end()


static func _ids(wing: String) -> Array:
    const D := preload("res://games/lantern-manor/data.gd")
    for w in D.WINGS:
        if w["id"] == wing:
            var out: Array = []
            for t in w["tasks"]:
                out.append(t["id"])
            return out
    return []


static func _g(done: Dictionary, id: String) -> void:
    # élément restauré = couleurs ; sinon silhouette
    A.ghost = not done.has(id)


static func _lantern(x: float, y: float, on: bool, s := 1.0) -> void:
    A.ghost = false
    if on:
        A.glow(x, y, 70 * s, "#ffcf5a", 0.9)
    A.ln(x, y - 30 * s, x, y - 16 * s, "ink", 2)
    A.poly([x - 11 * s, y - 10 * s, x, y - 17 * s, x + 11 * s, y - 10 * s], "#5a4416", 2)
    A.rr(x - 9 * s, y - 10 * s, 18 * s, 22 * s, 2, Color(1.0, 0.85, 0.45, 0.9) if on else Color(0.3, 0.33, 0.35), 2)
    if on:
        A.flame(x, y + 1 * s, 5 * s)
    A.rr(x - 11 * s, y + 11 * s, 22 * s, 5 * s, 2, "#5a4416", 2)


static func _floor(top: float, c1: String, c2: String) -> void:
    A.ghost = false
    A._ci.draw_rect(Rect2(0, top, W, H - top), Color.html(c1))
    var y := top + 10.0
    var i := 0
    while y < H:
        A._ci.draw_line(Vector2(0, y), Vector2(W, y), Color.html(c2), 1.5)
        y += 10.0 + i * 2.0
        i += 1


static func _hall(d: Dictionary) -> void:
    A._ci.draw_rect(Rect2(0, 0, W, H), Color.html("#4a3b33"))
    for x in range(0, 400, 50):
        A._ci.draw_rect(Rect2(x + 4, 120, 42, 64), Color.html("#3f322b"))
    A._ci.draw_rect(Rect2(0, 112, W, 6), Color.html("#5e4a3d"))
    _floor(184, "#5a4330" if not d.has("h3") else "#8a5a32", "#4a3626" if not d.has("h3") else "#a06a3c")
    if d.has("h3"):
        for x in [80, 200, 320]:
            A._ci.draw_colored_polygon(A.P([x - 30, 260, x - 10, 186, x + 10, 186, x - 10, 260]), Color(1, 1, 1, 0.08))
    # h1 : porte d'entrée (encombrée tant que non dégagée)
    _g(d, "h1")
    A.rr(170, 70, 60, 114, 28, "#6b3d1f")
    A.ln(200, 76, 200, 184, "ink", 2)
    A.circ(192, 130, 3, "#d4a017", 1.5)
    A.circ(208, 130, 3, "#d4a017", 1.5)
    A.ghost = false
    if not d.has("h1"):
        for p in [[160, 176, 40, -18], [190, 170, 60, 12], [215, 180, 50, -8], [175, 160, 50, 25]]:
            A.rot(p[3], Vector2(p[0], p[1]))
            A.rr(p[0] - p[2] / 2.0, p[1] - 5, p[2], 10, 2, "#7a5a3a", 2)
            A.unrot()
    # h2 : escalier
    _g(d, "h2")
    for i in range(7):
        A.rr(290 + i * 12, 172 - i * 18, 110 - i * 12, 14, 2, "#8b5a2b")
    A.ln(290, 150, 380, 30, "ink", 5)
    A.ln(290, 150, 380, 30, "#a0703f", 2.5)
    for i in range(6):
        A.ln(296 + i * 15, 168 - i * 20, 296 + i * 15, 142 - i * 20, "#a0703f", 2)
    # h5 : grand portrait
    _g(d, "h5")
    A.rr(40, 30, 64, 82, 3, "#d4a017")
    A.rr(48, 38, 48, 66, 2, "#2c3e50", 1.5)
    A.circ(72, 62, 10, "#f1c7a3", 1.5)
    A.poly([58, 104, 62, 78, 82, 78, 86, 104], "#9b7fd4", 1.5)
    A.circ(72, 54, 9, "#7a4a2a", 0)
    A.ghost = not d.has("h5")
    A.rr(116, 36, 40, 54, 2, Color(0.25, 0.2, 0.18, 0.6), 1)
    # h4 : lanterne du hall
    _lantern(200, 40, d.has("h4"), 1.2)


static func _garden(d: Dictionary) -> void:
    var top := Color.html("#16304a")
    var bot := Color.html("#3d6a7a")
    A._ci.draw_polygon(A.P([0, 0, W, 0, W, 150, 0, 150]), PackedColorArray([top, top, bot, bot]))
    A._ci.draw_rect(Rect2(0, 96, W, 60), Color.html("#5d5a52"))
    for y in [106, 122, 138]:
        for x in range(0 if y % 32 == 10 else 14, 400, 28):
            A._ci.draw_rect(Rect2(x, y, 26, 14), Color.html("#6b675e"))
    A._ci.draw_rect(Rect2(0, 150, W, 110), Color.html("#3d6a3f"))
    # g5 : serre
    _g(d, "g5")
    A.rr(20, 70, 90, 80, 2, Color(0.75, 0.93, 0.9, 0.45))
    A.poly([14, 72, 65, 38, 116, 72], Color(0.75, 0.93, 0.9, 0.45))
    for x in [42, 65, 88]:
        A.ln(x, 70, x, 150, "ink", 2)
    # g3 : fontaine
    _g(d, "g3")
    A.ell(200, 196, 56, 16, "#a6a6a0")
    A.rr(144, 186, 112, 20, 10, "#b8b8b0")
    A.ell(200, 186, 48, 9, "#6fb7e0", 2)
    A.rr(193, 140, 14, 46, 3, "#c8c8c0")
    A.ell(200, 140, 26, 7, "#b8b8b0")
    if d.has("g3"):
        A.arc(186, 140, 16, 180, 270, "#9fd8f5", 3)
        A.arc(214, 140, 16, 270, 360, "#9fd8f5", 3)
    # g2 : lavande
    _g(d, "g2")
    for row in range(2):
        for i in range(6):
            var x := 270.0 + i * 20.0 - row * 8.0
            var y := 210.0 + row * 26.0
            A.ell(x, y, 9, 13, "#9b7fd4", 1.5)
    for i in range(6):
        A.ell(30 + i * 16, 220, 7, 11, "#9b7fd4", 1.5)
    # g1 : ronces (présentes tant que non arrachées)
    A.ghost = false
    if not d.has("g1"):
        for i in range(14):
            var x := 10.0 + i * 29.0
            A.arc(x, 236, 22, 190, 350, "#3a2a1a", 4)
            A.arc(x + 12, 228, 16, 200, 340, "#4a3a22", 3)
    # g4 : lanterne sur poteau
    A.ghost = false
    A.ln(350, 150, 350, 70, "ink", 6)
    A.ln(350, 150, 350, 70, "#4a4a4a", 3)
    _lantern(350, 66, d.has("g4"), 1.0)


static func _library(d: Dictionary) -> void:
    A._ci.draw_rect(Rect2(0, 0, W, H), Color.html("#24403a"))
    _floor(200, "#4a3626", "#3a2a1e")
    # b1 : fenêtre aux volets ouverts
    _g(d, "b1")
    A.rr(170, 30, 60, 100, 26, "#9fd0e8" if d.has("b1") else "#2a3a44")
    A.ln(200, 34, 200, 130, "ink", 2)
    A.ln(172, 80, 228, 80, "ink", 2)
    A.rr(138, 30, 30, 100, 3, "#5f8a6c")
    A.rr(232, 30, 30, 100, 3, "#5f8a6c")
    A.ghost = false
    if not d.has("b1"):
        for y in [50, 80, 110]:
            A.rr(166, y, 68, 10, 2, "#6b4a2f", 2)
    # b3 : étagères pleines de livres
    _g(d, "b3")
    for side in [0, 1]:
        var x0 := 14.0 if side == 0 else 280.0
        A.rr(x0, 20, 106, 180, 3, "#6b3d1f")
        var cols := ["#c0392b", "#2c5a8a", "#d4a017", "#5ea35f", "#8a4a9a", "#e5894e"]
        for shelf in range(4):
            var y := 28.0 + shelf * 44.0
            A.rr(x0 + 4, y + 36, 98, 5, 1, "#8b5a2b", 1)
            for b in range(9):
                A.rr(x0 + 8 + b * 10.5, y + 6 + (b % 3) * 3, 9, 30 - (b % 3) * 3, 1, cols[(b + shelf) % 6], 1)
    # b2 : fauteuil
    _g(d, "b2")
    A.rr(140, 160, 56, 50, 14, "#8a3a4a")
    A.rr(132, 176, 16, 36, 6, "#7a2e3e")
    A.rr(188, 176, 16, 36, 6, "#7a2e3e")
    A.rr(146, 186, 44, 16, 5, "#a04a5c")
    A.circ(168, 176, 6, "#e59ab6", 1.5)
    # b4 : bureau et journal
    _g(d, "b4")
    A.rr(220, 180, 70, 10, 2, "#8b5a2b")
    A.rr(226, 190, 8, 30, 1, "#6b3d1f")
    A.rr(276, 190, 8, 30, 1, "#6b3d1f")
    A.poly([236, 178, 255, 172, 274, 178, 255, 182], "#f4ead2", 1.5)
    # b5 : lanterne + vitrail
    _lantern(200, 156, d.has("b5"), 0.9)
    if d.has("b5"):
        A._ci.draw_colored_polygon(A.P([190, 130, 210, 130, 300, 260, 100, 260]), Color(1.0, 0.8, 0.5, 0.10))


static func _tower(d: Dictionary) -> void:
    var top := Color.html("#0b1c2b")
    var bot := Color.html("#1f3e58")
    A._ci.draw_polygon(A.P([0, 0, W, 0, W, H, 0, H]), PackedColorArray([top, top, bot, bot]))
    for s in [[40, 30], [90, 60], [330, 40], [370, 90], [20, 100]]:
        A._ci.draw_circle(Vector2(s[0], s[1]), 1.4, Color(1, 1, 1, 0.7))
    # t1 : vitres de la lanterne
    _g(d, "t1")
    for i in range(5):
        A.rr(40 + i * 66, 30, 60, 130, 2, Color(0.6, 0.85, 1.0, 0.25) if d.has("t1") else Color(0.3, 0.35, 0.4, 0.4))
    A.ghost = false
    if not d.has("t1"):
        for i in [1, 3]:
            A.ln(50 + i * 66, 40, 90 + i * 66, 120, "#9fb8c8", 2)
            A.ln(80 + i * 66, 50, 60 + i * 66, 140, "#9fb8c8", 2)
    A._ci.draw_rect(Rect2(0, 160, W, 100), Color.html("#3b4148"))
    A._ci.draw_rect(Rect2(0, 160, W, 8), Color.html("#2a2f34"))
    # t2 : mécanisme
    _g(d, "t2")
    for g in [[90, 210, 26], [130, 200, 16], [300, 214, 22]]:
        var pts: Array = []
        for i in range(24):
            var a := TAU * i / 24.0
            var r: float = g[2] * (1.0 if i % 2 == 0 else 0.82)
            pts.append_array([g[0] + cos(a) * r, g[1] + sin(a) * r])
        A.poly(pts, "#b8862b", 2)
        A.circ(g[0], g[1], g[2] * 0.3, "#5a4416", 1.5)
    # t5 : horloge
    _g(d, "t5")
    A.circ(350, 210, 24, "#f4ead2")
    A.ln(350, 210, 350, 194, "ink", 3)
    A.ln(350, 210, 362, 214, "ink", 2.5)
    for i in range(12):
        var a := TAU * i / 12.0
        A.circ(350 + cos(a) * 19, 210 + sin(a) * 19, 1.5, "#2a1c14", 0)
    # t3 : lentille
    _g(d, "t3")
    A.ell(200, 112, 46, 54, "#ffe9a8")
    for r in [36, 26, 16]:
        A.ell(200, 112, r, r * 1.15, Color(1.0, 0.93, 0.7), 1.5)
    A.rr(180, 166, 40, 30, 3, "#5a6168")
    # t4 : phare rallumé
    A.ghost = false
    if d.has("t4"):
        A.glow(200, 112, 90, "#fff3c4", 0.55)
        A._ci.draw_colored_polygon(A.P([200, 100, 400, 40, 400, 170]), Color(1.0, 0.95, 0.7, 0.22))
        A._ci.draw_colored_polygon(A.P([200, 100, 0, 50, 0, 160]), Color(1.0, 0.95, 0.7, 0.14))
        A.circ(200, 112, 12, "#ffffff", 0)


static func _boathouse(d: Dictionary) -> void:
    A._ci.draw_rect(Rect2(0, 0, W, H), Color.html("#3a2e24"))
    for x in range(0, 400, 24):
        A._ci.draw_line(Vector2(x, 0), Vector2(x, 170), Color.html("#2e241c"), 2)
    A._ci.draw_rect(Rect2(0, 170, W, 90), Color.html("#1d4c69"))
    for y in [186, 206, 230]:
        A._ci.draw_line(Vector2(0, y), Vector2(W, y), Color.html("#2d6a8a"), 2)
    A._ci.draw_rect(Rect2(0, 164, 120, 12), Color.html("#6b4a2f"))
    A._ci.draw_rect(Rect2(280, 164, 120, 12), Color.html("#6b4a2f"))
    # c1 : grande porte coulissante ouverte sur la mer
    _g(d, "c1")
    A.rr(130, 30, 140, 140, 2, "#3d6a7a" if d.has("c1") else "#5a4330")
    if d.has("c1"):
        A._ci.draw_circle(Vector2(230, 70), 12, Color(1, 0.95, 0.8, 0.9))
    A.ghost = false
    if not d.has("c1"):
        for x in range(134, 270, 16):
            A.ln(x, 34, x, 168, "#4a3626", 3)
        A.rr(140, 90, 120, 10, 2, "#7a5a3a", 2)
    # c2 : barque
    _g(d, "c2")
    A.poly([130, 196, 270, 196, 250, 226, 150, 226], "#9c6633")
    A.ln(136, 204, 264, 204, "#d4a017", 2)
    A.rr(185, 186, 30, 10, 2, "#7a4b22", 1.5)
    # c3 : filets
    _g(d, "c3")
    A.poly([20, 40, 100, 40, 90, 150, 30, 150], Color(0.55, 0.45, 0.32, 0.35))
    for i in range(6):
        A.ln(20 + i * 16, 40, 30 + i * 12, 150, "#8a6a44", 1.5)
    for j in range(6):
        A.ln(22 - j * 0.4, 40 + j * 22, 98 - j * 1.6, 40 + j * 22, "#8a6a44", 1.5)
    A.circ(40, 40, 6, "#e0565b", 1.5)
    A.circ(80, 40, 6, "#f4ead2", 1.5)
    # c4 : boîte aux lettres pleine
    _g(d, "c4")
    A.rr(300, 90, 50, 40, 6, "#2c5a8a")
    A.rr(306, 104, 38, 6, 2, "#1d3550", 1)
    A.ln(325, 130, 325, 164, "ink", 4)
    A.rr(306, 80, 22, 14, 1, "#f4ead2", 1.5)
    A.rr(320, 76, 22, 14, 1, "#f4e3bf", 1.5)
    # c5 : lanterne de l'abri
    _lantern(370, 46, d.has("c5"), 1.0)


static func _attic(d: Dictionary) -> void:
    A._ci.draw_rect(Rect2(0, 0, W, H), Color.html("#2e241c"))
    A._ci.draw_colored_polygon(A.P([0, 0, 200, 0, 0, 160]), Color.html("#3e3026"))
    A._ci.draw_colored_polygon(A.P([400, 0, 200, 0, 400, 160]), Color.html("#3e3026"))
    for x in [40, 120, 280, 360]:
        A._ci.draw_line(Vector2(x, 0), Vector2(200 + (x - 200) * 1.6, 160), Color.html("#5a4330"), 6)
    _floor(190, "#5a4330", "#4a3626")
    # a1 : lucarne
    _g(d, "a1")
    A.rr(170, 20, 60, 60, 30, "#1d3550" if d.has("a1") else "#2a2a2a")
    if d.has("a1"):
        A._ci.draw_circle(Vector2(214, 40), 5, Color(1, 1, 1, 0.9))
        A._ci.draw_circle(Vector2(190, 60), 2, Color(1, 0.9, 0.5, 0.9))
    A.ln(200, 22, 200, 80, "ink", 2)
    A.ln(172, 50, 228, 50, "ink", 2)
    # a2 : malle ouverte et portrait
    _g(d, "a2")
    A.poly([60, 186, 140, 186, 146, 160, 66, 160], "#7a4b22")
    A.rr(56, 186, 90, 40, 4, "#8b5a2b")
    A.rr(56, 196, 90, 5, 1, "#d4a017", 1)
    A.rr(80, 150, 34, 42, 2, "#d4a017")
    A.circ(97, 166, 7, "#f1c7a3", 1)
    A.poly([88, 188, 90, 176, 104, 176, 106, 188], "#2c3e66", 1)
    # a3 : robe de bal sur mannequin
    _g(d, "a3")
    A.ln(300, 226, 300, 120, "ink", 3)
    A.rr(292, 222, 16, 6, 2, "#5a4330", 1)
    A.poly([290, 110, 310, 110, 314, 140, 330, 210, 270, 210, 286, 140], "#9b7fd4")
    A.poly([286, 140, 314, 140, 312, 150, 288, 150], "#b9a3e3", 1.5)
    A.circ(300, 104, 7, "#c8955c", 1.5)
    # a4 : la dernière lettre
    _g(d, "a4")
    A.rr(180, 200, 50, 8, 2, "#8b5a2b")
    A.rot(-8, Vector2(205, 194))
    A.rr(190, 186, 30, 20, 1, "#f4ead2", 1.5)
    A.unrot()
    A.circ(214, 198, 3, "#c0392b", 1)
    # a5 : toutes les lanternes
    var on := d.has("a5")
    for p in [[60, 60], [140, 100], [260, 100], [340, 60], [200, 140]]:
        _lantern(p[0], p[1], on, 0.75)
