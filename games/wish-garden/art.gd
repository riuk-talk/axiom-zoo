# Dessin du Jardin des Vœux. Une image games/wish-garden/assets/<clé>.png remplace le dessin
# vectoriel de la même clé (el_<élément>, sym_<symbole>, coin, bg_<saison>).

const ASSETS := "res://games/wish-garden/assets/"
const GOLD := Color(1.0, 0.8, 0.3)
const GOLD_D := Color(0.72, 0.5, 0.12)
const INK := Color(0.12, 0.07, 0.05)

static var _cache := {}


static func texture(key: String) -> Texture2D:
    if _cache.has(key):
        return _cache[key]
    var path := ASSETS + key + ".png"
    var t: Texture2D = load(path) if ResourceLoader.exists(path) else null
    _cache[key] = t
    return t


static func _tex(ci: CanvasItem, key: String, c: Vector2, h: float, mod := Color.WHITE) -> bool:
    var t := texture(key)
    if t == null:
        return false
    var w := h * t.get_width() / float(t.get_height())
    ci.draw_texture_rect(t, Rect2(c.x - w / 2.0, c.y - h / 2.0, w, h), false, mod)
    return true


static func ellipse(c: Vector2, rx: float, ry: float, n := 20) -> PackedVector2Array:
    var pts := PackedVector2Array()
    for i in range(n):
        var a := TAU * i / n
        pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
    return pts


# Pièce ronde à trou carré, comme les anciennes sapèques.
static func coin(ci: CanvasItem, p: Vector2, rot: float, r: float, mod := Color.WHITE) -> void:
    ci.draw_circle(p + Vector2(1.5, 2.5), r, Color(0, 0, 0, 0.25 * mod.a))
    if _tex(ci, "coin", p, r * 2.0, mod):
        return
    ci.draw_circle(p, r, GOLD_D * mod)
    ci.draw_circle(p, r * 0.84, GOLD * mod)
    ci.draw_circle(p + Vector2(-r * 0.3, -r * 0.3), r * 0.35, Color(1, 0.95, 0.7, 0.55 * mod.a))
    var hole := PackedVector2Array()
    for i in range(4):
        var a := rot + PI / 4.0 + i * PI / 2.0
        hole.append(p + Vector2(cos(a), sin(a)) * r * 0.36)
    ci.draw_colored_polygon(hole, GOLD_D.darkened(0.35) * mod)


static func element(ci: CanvasItem, kind: String, p: Vector2, r: float, t: float, glow: float, face := 1.0) -> void:
    if glow > 0.0:
        ci.draw_circle(p, r * (1.8 + glow), Color(1.0, 0.75, 0.3, 0.22 * glow))
    var size := r * float({"bamboo": 5.2, "bell": 3.8, "lantern": 3.8, "lotus": 3.0, "koi": 3.2, "gong": 3.2}.get(kind, 2.6))
    if _tex(ci, "el_" + kind, p + (Vector2(0, -r * 0.9) if kind == "bamboo" else Vector2.ZERO), size):
        return
    match kind:
        "stone":
            ci.draw_colored_polygon(ellipse(p + Vector2(0, 2), r * 1.05, r * 0.95), Color(0.2, 0.24, 0.3))
            ci.draw_colored_polygon(ellipse(p, r, r * 0.9), Color(0.47, 0.53, 0.6))
            ci.draw_colored_polygon(ellipse(p + Vector2(-r * 0.3, -r * 0.35), r * 0.4, r * 0.25), Color(0.7, 0.76, 0.82))
        "bell":
            var b := Color(0.95, 0.72, 0.25).lerp(Color(1, 0.95, 0.6), glow)
            var pts := PackedVector2Array([p + Vector2(-r * 0.55, -r * 0.8), p + Vector2(r * 0.55, -r * 0.8), p + Vector2(r * 1.0, r * 0.7), p + Vector2(-r * 1.0, r * 0.7)])
            ci.draw_colored_polygon(pts, b)
            ci.draw_circle(p + Vector2(0, -r * 0.8), r * 0.55, b)
            ci.draw_rect(Rect2(p + Vector2(-r * 1.05, r * 0.55), Vector2(r * 2.1, r * 0.3)), b.darkened(0.25))
            ci.draw_circle(p + Vector2(0, r * 0.95), r * 0.25, b.darkened(0.4))
            ci.draw_line(p + Vector2(0, -r * 1.35), p + Vector2(0, -r * 1.8), Color(0.75, 0.2, 0.15), 2.0)
        "lantern":
            var red := Color(0.82, 0.16, 0.12).lerp(Color(1.0, 0.55, 0.25), glow)
            ci.draw_colored_polygon(ellipse(p, r * 0.95, r * 1.15), red)
            for i in [-1, 0, 1]:
                ci.draw_line(p + Vector2(i * r * 0.45, -r * 1.05), p + Vector2(i * r * 0.45, r * 1.05), red.darkened(0.25), 1.5)
            ci.draw_rect(Rect2(p + Vector2(-r * 0.55, -r * 1.3), Vector2(r * 1.1, r * 0.3)), GOLD_D)
            ci.draw_rect(Rect2(p + Vector2(-r * 0.55, r * 1.0), Vector2(r * 1.1, r * 0.3)), GOLD_D)
            ci.draw_line(p + Vector2(0, r * 1.3), p + Vector2(0, r * 1.75), GOLD, 2.0)
        "bamboo":
            var g := Color(0.45, 0.7, 0.3)
            ci.draw_rect(Rect2(p + Vector2(-r, -r * 4.0), Vector2(r * 2, r * 5.0)), g)
            for k in range(4):
                var y := -r * 4.0 + k * r * 1.25
                ci.draw_rect(Rect2(p + Vector2(-r * 1.1, y), Vector2(r * 2.2, r * 0.22)), g.darkened(0.3))
            ci.draw_rect(Rect2(p + Vector2(-r * 0.5, -r * 3.8), Vector2(r * 0.35, r * 4.6)), Color(0.7, 0.88, 0.5, 0.6))
            ci.draw_colored_polygon(ellipse(p + Vector2(r * 1.6, -r * 3.0), r * 1.2, r * 0.35), Color(0.35, 0.62, 0.28))
        "lotus":
            ci.draw_colored_polygon(ellipse(p + Vector2(0, r * 0.3), r * 1.1, r * 0.55), Color(0.2, 0.5, 0.35))
            for i in range(5):
                var a := -PI / 2.0 + (i - 2) * 0.5
                ci.draw_colored_polygon(ellipse(p + Vector2(cos(a), sin(a)) * r * 0.45, r * 0.32, r * 0.6), Color(1.0, 0.7, 0.82).lerp(Color.WHITE, glow * 0.5))
            ci.draw_circle(p, r * 0.25, Color(1.0, 0.88, 0.4))
        "koi":
            var o := Color(1.0, 0.5, 0.2)
            ci.draw_set_transform(p, 0.0, Vector2(face, 1.0))
            ci.draw_colored_polygon(ellipse(Vector2.ZERO, r * 1.2, r * 0.6), o)
            ci.draw_colored_polygon(PackedVector2Array([Vector2(-r * 1.0, 0), Vector2(-r * 1.8, -r * 0.6), Vector2(-r * 1.6, 0), Vector2(-r * 1.8, r * 0.6)]), o.darkened(0.1))
            ci.draw_colored_polygon(ellipse(Vector2(r * 0.1, -r * 0.1), r * 0.45, r * 0.3), Color(1, 0.97, 0.92))
            ci.draw_circle(Vector2(r * 0.8, -r * 0.15), r * 0.12, INK)
            ci.draw_set_transform(Vector2.ZERO)
        "gong":
            ci.draw_line(p + Vector2(-r * 1.3, r * 1.2), p + Vector2(-r * 1.3, -r * 1.3), Color(0.45, 0.22, 0.12), 3.0)
            ci.draw_line(p + Vector2(r * 1.3, r * 1.2), p + Vector2(r * 1.3, -r * 1.3), Color(0.45, 0.22, 0.12), 3.0)
            ci.draw_line(p + Vector2(-r * 1.5, -r * 1.3), p + Vector2(r * 1.5, -r * 1.3), Color(0.6, 0.18, 0.12), 4.0)
            ci.draw_circle(p, r, Color(0.7, 0.48, 0.18).lerp(GOLD, glow))
            ci.draw_arc(p, r * 0.7, 0, TAU, 24, Color(0.5, 0.32, 0.1), 2.0)
            ci.draw_circle(p, r * 0.25, Color(0.85, 0.62, 0.25))


# Symboles des coupes et des rouleaux.
static func symbol(ci: CanvasItem, sym: String, p: Vector2, s: float) -> void:
    if _tex(ci, "sym_" + sym, p, s * 2.2):
        return
    match sym:
        "lantern":
            element(ci, "lantern", p, s * 0.75, 0.0, 0.0)
        "koi":
            element(ci, "koi", p, s * 0.7, 0.0, 0.0)
        "cat":
            var w := Color(1.0, 0.97, 0.9)
            ci.draw_circle(p + Vector2(0, s * 0.35), s * 0.75, w)
            ci.draw_circle(p + Vector2(0, -s * 0.35), s * 0.6, w)
            ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-s * 0.55, -s * 0.55), p + Vector2(-s * 0.4, -s * 1.05), p + Vector2(-s * 0.15, -s * 0.8)]), w)
            ci.draw_colored_polygon(PackedVector2Array([p + Vector2(s * 0.55, -s * 0.55), p + Vector2(s * 0.4, -s * 1.05), p + Vector2(s * 0.15, -s * 0.8)]), w)
            ci.draw_circle(p + Vector2(-s * 0.22, -s * 0.4), s * 0.07, INK)
            ci.draw_circle(p + Vector2(s * 0.22, -s * 0.4), s * 0.07, INK)
            ci.draw_arc(p + Vector2(0, -s * 0.25), s * 0.12, 0.2, PI - 0.2, 8, INK, 1.5)
            ci.draw_line(p + Vector2(s * 0.6, s * 0.1), p + Vector2(s * 0.75, -s * 0.5), w, s * 0.25)
            ci.draw_circle(p + Vector2(0, s * 0.15), s * 0.22, Color(0.85, 0.2, 0.15))
            coin(ci, p + Vector2(0, s * 0.5), 0.0, s * 0.3)
        "ingot":
            var pts := PackedVector2Array([p + Vector2(-s * 0.95, -s * 0.1), p + Vector2(-s * 0.5, -s * 0.5), p + Vector2(0, -s * 0.15), p + Vector2(s * 0.5, -s * 0.5), p + Vector2(s * 0.95, -s * 0.1), p + Vector2(s * 0.6, s * 0.45), p + Vector2(-s * 0.6, s * 0.45)])
            ci.draw_colored_polygon(pts, GOLD)
            ci.draw_colored_polygon(ellipse(p + Vector2(0, -s * 0.15), s * 0.35, s * 0.18), Color(1, 0.93, 0.6))
            ci.draw_polyline(pts + PackedVector2Array([pts[0]]), GOLD_D, 2.0)
        "jade":
            ci.draw_colored_polygon(ellipse(p, s * 0.8, s * 0.8), Color(0.3, 0.7, 0.5))
            ci.draw_circle(p, s * 0.3, Color(0.08, 0.12, 0.1, 0.7))
            ci.draw_arc(p, s * 0.6, 0, TAU, 24, Color(0.6, 0.95, 0.75), 2.0)


# Fond : ciel de nuit selon la saison, lune, montagnes, pavillon, guirlande de lanternes.
static func background(ci: CanvasItem, size: Vector2, season: Dictionary, calm: float, t: float) -> void:
    var sky: Color = season["sky"]
    var top := sky.darkened(0.35 + calm * 0.2)
    var bottom := sky.lerp(Color(0.35, 0.2, 0.3), 0.35).darkened(calm * 0.25)
    var tex := texture("bg_" + str(season["id"]))
    if tex != null:
        ci.draw_texture_rect(tex, Rect2(Vector2.ZERO, size), false, Color(1.3, 1.12, 1.0).darkened(calm * 0.15))
        # soir de fête : lueur rouge et or qui monte du bas, comme des milliers de lanternes
        var steps := 20
        for i in range(steps):
            var f := float(i) / steps
            var y0 := size.y * (0.35 + 0.65 * f)
            ci.draw_rect(Rect2(0, y0, size.x, size.y * 0.65 / steps + 1), Color(1.0, 0.35, 0.15, 0.06 + 0.42 * f * f))
        for i in range(14):
            var lx := fmod(i * 137.0 + t * (6.0 + i % 3), size.x + 40.0) - 20.0
            var ly := size.y * (0.08 + fmod(i * 0.173, 0.5)) - fmod(t * (4.0 + i % 4), 80.0)
            ci.draw_circle(Vector2(lx, ly), 14.0, Color(1.0, 0.6, 0.25, 0.18))
            ci.draw_circle(Vector2(lx, ly), 5.5, Color(1.0, 0.85, 0.45, 0.85))
    else:
        var steps := 24
        for i in range(steps):
            var y0 := size.y * i / steps
            ci.draw_rect(Rect2(0, y0, size.x, size.y / steps + 1), top.lerp(bottom, float(i) / steps))
        # lune
        ci.draw_circle(Vector2(size.x * 0.78, size.y * 0.12), 46.0, Color(1, 0.95, 0.8, 0.12))
        ci.draw_circle(Vector2(size.x * 0.78, size.y * 0.12), 30.0, Color(1, 0.96, 0.84))
        # étoiles
        for i in range(40):
            var sx := fmod(i * 97.3, size.x)
            var sy := fmod(i * 53.7, size.y * 0.45)
            var tw := 0.5 + 0.5 * sin(t * 1.5 + i)
            ci.draw_circle(Vector2(sx, sy), 1.2, Color(1, 1, 1, 0.25 + 0.4 * tw))
        # montagnes dans la brume
        for layer in range(3):
            var pts := PackedVector2Array()
            var base := size.y * (0.55 + layer * 0.12)
            pts.append(Vector2(0, size.y))
            for k in range(9):
                var x := size.x * k / 8.0
                pts.append(Vector2(x, base - 60.0 * abs(sin(k * 1.7 + layer * 2.1)) - 20.0))
            pts.append(Vector2(size.x, size.y))
            ci.draw_colored_polygon(pts, sky.lerp(Color(0.05, 0.05, 0.1), 0.4 + layer * 0.15).darkened(0.1 * layer))
        # pavillon
        var px := size.x * 0.16
        var py := size.y * 0.56
        ci.draw_rect(Rect2(px - 30, py - 40, 60, 40), Color(0.05, 0.04, 0.06))
        ci.draw_colored_polygon(PackedVector2Array([Vector2(px - 55, py - 38), Vector2(px + 55, py - 38), Vector2(px + 30, py - 62), Vector2(px - 30, py - 62)]), Color(0.05, 0.04, 0.06))
        ci.draw_rect(Rect2(px - 8, py - 30, 16, 14), Color(1, 0.7, 0.3, 0.8))
    # guirlande de lanternes en haut
    for i in range(7):
        var x := size.x * (i + 0.5) / 7.0
        var y := 18.0 + 10.0 * sin(float(i) / 6.0 * PI)
        ci.draw_circle(Vector2(x, y), 16.0, Color(1, 0.55, 0.2, 0.18))
        ci.draw_colored_polygon(ellipse(Vector2(x, y), 8, 10), Color(0.85, 0.2, 0.12))
    ci.draw_polyline(PackedVector2Array([Vector2(0, 10), Vector2(size.x * 0.5, 26), Vector2(size.x, 10)]), Color(0.3, 0.15, 0.1), 1.5)
