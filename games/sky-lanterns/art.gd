extends RefCounted
# Dessins vectoriels du Ciel des Lanternes. Une image dans assets/ remplace le dessin
# de la même clé : lantern, dream_<rêve>, spirit_<esprit>, bg_sky, village.

const ASSETS := "res://games/sky-lanterns/assets/"
const GOLD := Color(1.0, 0.82, 0.42)
static var _cache := {}


static func texture(key: String) -> Texture2D:
    if _cache.has(key):
        return _cache[key]
    var path := ASSETS + key + ".png"
    var t: Texture2D = load(path) if ResourceLoader.exists(path) else null
    _cache[key] = t
    return t


static func _tex(ci: CanvasItem, key: String, c: Vector2, h: float, mod := Color.WHITE, flip := false) -> bool:
    var t := texture(key)
    if t == null:
        return false
    var w := h * t.get_width() / float(t.get_height())
    if flip:
        ci.draw_set_transform(c, 0.0, Vector2(-1, 1))
        ci.draw_texture_rect(t, Rect2(-w / 2.0, -h / 2.0, w, h), false, mod)
        ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
    else:
        ci.draw_texture_rect(t, Rect2(c.x - w / 2.0, c.y - h / 2.0, w, h), false, mod)
    return true


static func ellipse(c: Vector2, rx: float, ry: float, n := 24) -> PackedVector2Array:
    var pts := PackedVector2Array()
    for i in range(n):
        var a := TAU * i / n
        pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
    return pts


static func glow(ci: CanvasItem, p: Vector2, r: float, c: Color, a := 1.0) -> void:
    for k in range(8):
        var f := 1.0 - k / 8.0
        ci.draw_circle(p, r * (0.2 + f * 1.0), Color(c, 0.09 * a * (1.15 - f)))


# Lanterne de papier : couleur d'humeur, intensité (pâle..vive), scintillement de la flamme.
static func lantern(ci: CanvasItem, p: Vector2, col: Color, s: float, t: float, inten := 1.0, a := 1.0) -> void:
    var flick := 0.9 + 0.1 * sin(t * 9.0 + p.x) + 0.05 * sin(t * 23.0)
    var c := Color(1, 1, 1).lerp(col, 0.45 + 0.55 * inten)
    glow(ci, p, 70.0 * s * flick, c, a * (0.7 + 0.5 * inten))
    if _tex(ci, "lantern", p, 64.0 * s, Color(c.lightened(0.15), a)):
        return
    var w := 22.0 * s
    var h := 28.0 * s
    var body := ellipse(p, w, h, 28)
    ci.draw_colored_polygon(body, Color(c.lerp(Color(1, 1, 0.9), 0.35), a))
    ci.draw_colored_polygon(ellipse(p + Vector2(0, h * 0.1), w * 0.55, h * 0.62, 20), Color(1, 0.98, 0.85, 0.55 * a * flick))
    for k in [-0.55, 0.0, 0.55]:
        var pts := PackedVector2Array()
        for i in range(11):
            var yy := -h + 2.0 * h * i / 10.0
            var xx: float = k * w * sqrt(maxf(0.0, 1.0 - pow(yy / h, 2)))
            pts.append(p + Vector2(xx, yy))
        ci.draw_polyline(pts, Color(c.darkened(0.35), 0.5 * a), 1.2 * s)
    var cap := Color(0.25, 0.12, 0.08, a)
    ci.draw_rect(Rect2(p.x - w * 0.45, p.y - h - 4 * s, w * 0.9, 6 * s), cap)
    ci.draw_rect(Rect2(p.x - w * 0.45, p.y + h - 2 * s, w * 0.9, 6 * s), cap)
    ci.draw_line(p + Vector2(0, h + 4 * s), p + Vector2(0, h + 14 * s), Color(c.darkened(0.2), a), 2.0 * s)


static func lantern_small(ci: CanvasItem, p: Vector2, col: Color, s: float, t: float, inten: float) -> void:
    var c := Color(1, 1, 1).lerp(col, 0.45 + 0.55 * inten)
    var tw := 0.8 + 0.2 * sin(t * 2.0 + p.x * 0.07)
    glow(ci, p, 34.0 * s * tw, c, 1.0)
    if _tex(ci, "lantern", p, 26.0 * s, c.lightened(0.15)):
        return
    ci.draw_colored_polygon(ellipse(p, 8.5 * s, 11.0 * s, 14), c.lerp(Color(1, 1, 0.9), 0.3))
    ci.draw_circle(p + Vector2(0, 1), 3.0 * s, Color(1, 0.98, 0.85, 0.8 * tw))


static func moon(ci: CanvasItem, p: Vector2, r: float, phase: float, _sky: Color) -> void:
    # phase 0 = nouvelle lune, 0.5 = pleine lune ; seule la partie éclairée est peinte
    var illum := 0.5 - 0.5 * cos(TAU * phase)
    glow(ci, p, r * 2.6, Color(1, 0.96, 0.85), 0.15 + 0.85 * illum)
    ci.draw_circle(p, r, Color(0.75, 0.78, 0.9, 0.1))
    var side := 1.0 if phase < 0.5 else -1.0
    var k := 1.0 - 2.0 * illum
    var pts := PackedVector2Array()
    for i in range(25):
        var a := -PI / 2.0 + PI * i / 24.0
        pts.append(p + Vector2(side * cos(a) * r, sin(a) * r))
    for i in range(1, 24):
        var a2 := PI / 2.0 - PI * i / 24.0
        pts.append(p + Vector2(side * k * cos(a2) * r, sin(a2) * r))
    if illum > 0.02:
        ci.draw_colored_polygon(pts, Color(1, 0.96, 0.86))
        if illum > 0.4:
            ci.draw_circle(p + Vector2(-r * 0.3, r * 0.2) * (1.0 if side > 0 else -1.0) * Vector2(-1, 1), r * 0.16, Color(0.9, 0.86, 0.76))


static func cloud(ci: CanvasItem, p: Vector2, w: float, c: Color) -> void:
    for k in range(5):
        var q := p + Vector2((k - 2) * w * 0.2, -sin(k * 1.3) * w * 0.06 - (w * 0.06 if k == 2 else 0.0))
        ci.draw_colored_polygon(ellipse(q, w * 0.18, w * 0.1, 16), c)


static func star(ci: CanvasItem, p: Vector2, r: float, a: float) -> void:
    ci.draw_circle(p, r, Color(1, 1, 1, a))
    ci.draw_line(p - Vector2(r * 2.5, 0), p + Vector2(r * 2.5, 0), Color(1, 1, 1, a * 0.4), 1.0)
    ci.draw_line(p - Vector2(0, r * 2.5), p + Vector2(0, r * 2.5), Color(1, 1, 1, a * 0.4), 1.0)


# Rêve endormi (silhouette pâle) ou éveillé (coloré, lumineux).
static func dream(ci: CanvasItem, kind: String, p: Vector2, col: Color, awake: float, t: float, s := 1.0) -> void:
    var bob := Vector2(0, sin(t * 1.3 + p.x * 0.01) * 5.0)
    p += bob
    var c := Color(0.8, 0.84, 1.0, 0.62).lerp(Color(col.lightened(0.2), 1.0), awake)
    glow(ci, p, 70.0 * s, col.lerp(Color(0.8, 0.85, 1.0), 1.0 - awake), 0.5 + awake * 0.9)
    if _tex(ci, "dream_" + kind, p, 92.0 * s, c):
        _zz(ci, p, awake, t, s)
        return
    var d := c.darkened(0.25)
    match kind:
        "crane":
            ci.draw_colored_polygon(ellipse(p, 22 * s, 9 * s), c)
            ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-6, -4) * s, p + Vector2(-30, -26) * s, p + Vector2(8, -6) * s]), d)
            ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-2, -4) * s, p + Vector2(20, -30) * s, p + Vector2(10, -4) * s]), c)
            ci.draw_line(p + Vector2(18, -2) * s, p + Vector2(32, -16) * s, c, 3 * s)
            ci.draw_circle(p + Vector2(33, -17) * s, 4 * s, c)
            ci.draw_circle(p + Vector2(34, -20) * s, 2 * s, Color(0.9, 0.2, 0.2, c.a))
        "koi":
            ci.draw_colored_polygon(ellipse(p, 26 * s, 11 * s), c)
            ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-22, 0) * s, p + Vector2(-40, -13) * s, p + Vector2(-36, 0) * s, p + Vector2(-40, 13) * s]), d)
            ci.draw_circle(p + Vector2(4, -2) * s, 6 * s, Color(1, 1, 1, c.a * 0.6))
            ci.draw_circle(p + Vector2(16, -3) * s, 2 * s, Color(0.1, 0.1, 0.2, c.a))
        "house":
            ci.draw_rect(Rect2(p + Vector2(-20, -6) * s, Vector2(40, 26) * s), c)
            ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-30, -4) * s, p + Vector2(0, -30) * s, p + Vector2(30, -4) * s]), d)
            ci.draw_rect(Rect2(p + Vector2(-6, 4) * s, Vector2(12, 12) * s), Color(1, 0.9, 0.5, c.a * (0.4 + awake * 0.6)))
            cloud(ci, p + Vector2(0, 26) * s, 70 * s, Color(1, 1, 1, c.a * 0.5))
        "whale":
            ci.draw_colored_polygon(ellipse(p, 38 * s, 17 * s), c)
            ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-32, -2) * s, p + Vector2(-52, -20) * s, p + Vector2(-46, 0) * s, p + Vector2(-54, 14) * s]), d)
            ci.draw_circle(p + Vector2(22, -4) * s, 2.5 * s, Color(0.1, 0.1, 0.2, c.a))
            ci.draw_arc(p + Vector2(10, 4) * s, 18 * s, 0.2, 1.4, 8, d, 2 * s)
        "cat":
            ci.draw_colored_polygon(ellipse(p + Vector2(0, 8) * s, 20 * s, 14 * s), c)
            ci.draw_circle(p + Vector2(0, -12) * s, 13 * s, c)
            ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-12, -18) * s, p + Vector2(-10, -32) * s, p + Vector2(-2, -22) * s]), c)
            ci.draw_colored_polygon(PackedVector2Array([p + Vector2(12, -18) * s, p + Vector2(10, -32) * s, p + Vector2(2, -22) * s]), c)
            ci.draw_arc(p + Vector2(22, 14) * s, 10 * s, -PI / 2, PI / 2, 8, c, 4 * s)
            if awake > 0.5:
                ci.draw_circle(p + Vector2(-5, -13) * s, 2 * s, Color(0.1, 0.1, 0.2))
                ci.draw_circle(p + Vector2(5, -13) * s, 2 * s, Color(0.1, 0.1, 0.2))
            else:
                ci.draw_line(p + Vector2(-8, -12) * s, p + Vector2(-3, -12) * s, d, 2 * s)
                ci.draw_line(p + Vector2(3, -12) * s, p + Vector2(8, -12) * s, d, 2 * s)
        "teapot":
            ci.draw_colored_polygon(ellipse(p, 22 * s, 17 * s), c)
            ci.draw_line(p + Vector2(18, 0) * s, p + Vector2(34, -14) * s, c, 6 * s)
            ci.draw_arc(p + Vector2(-22, 0) * s, 10 * s, PI / 2, PI * 1.5, 10, c, 4 * s)
            ci.draw_circle(p + Vector2(0, -19) * s, 4 * s, d)
            for k in range(3):
                var y := -26.0 - k * 10.0 - fmod(t * 12.0, 10.0)
                ci.draw_circle(p + Vector2(34 + sin(t + k) * 3, y) * s, (3 - k * 0.6) * s, Color(1, 1, 1, c.a * 0.4))
        "umbrella":
            var pts := PackedVector2Array()
            for i in range(13):
                var a := PI + PI * i / 12.0
                pts.append(p + Vector2(cos(a) * 32, sin(a) * 24) * s)
            ci.draw_colored_polygon(pts, c)
            for i in range(1, 6):
                var a2 := PI + PI * i / 6.0
                ci.draw_line(p, p + Vector2(cos(a2) * 32, sin(a2) * 24) * s, d, 1.5 * s)
            ci.draw_line(p, p + Vector2(0, 30) * s, d, 3 * s)
            ci.draw_arc(p + Vector2(-5, 30) * s, 5 * s, 0, PI, 6, d, 3 * s)
        "boat":
            var hull := PackedVector2Array()
            for i in range(13):
                var a3 := PI * i / 12.0
                hull.append(p + Vector2(cos(a3) * 34, sin(a3) * 12) * s)
            ci.draw_colored_polygon(hull, c)
            ci.draw_line(p, p + Vector2(0, -30) * s, d, 2.5 * s)
            ci.draw_colored_polygon(PackedVector2Array([p + Vector2(2, -28) * s, p + Vector2(22, -6) * s, p + Vector2(2, -6) * s]), Color(1, 1, 1, c.a * 0.8))
        "kite":
            ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -28) * s, p + Vector2(20, -4) * s, p + Vector2(0, 24) * s, p + Vector2(-20, -4) * s]), c)
            ci.draw_line(p + Vector2(0, -28) * s, p + Vector2(0, 24) * s, d, 1.5 * s)
            ci.draw_line(p + Vector2(-20, -4) * s, p + Vector2(20, -4) * s, d, 1.5 * s)
            var tail := PackedVector2Array()
            for i in range(10):
                tail.append(p + Vector2(sin(t * 3.0 + i * 0.8) * 6, 24 + i * 5) * s)
            ci.draw_polyline(tail, d, 1.5 * s)
        "tree":
            ci.draw_rect(Rect2(p + Vector2(-4, 0) * s, Vector2(8, 28) * s), d)
            for q in [Vector2(-14, -6), Vector2(14, -6), Vector2(0, -20), Vector2(0, -2)]:
                ci.draw_circle(p + q * s, 15 * s, c)
    _zz(ci, p, awake, t, s)


static func _zz(ci: CanvasItem, p: Vector2, awake: float, t: float, s: float) -> void:
    if awake > 0.1:
        return
    for k in range(3):
        var ph := fmod(t * 0.5 + k / 3.0, 1.0)
        var q := p + Vector2(30 + ph * 16, -30 - ph * 30) * s
        var a := sin(ph * PI) * 0.7
        var z := 4.0 + k * 1.5
        ci.draw_polyline(PackedVector2Array([q + Vector2(-z, -z), q + Vector2(z, -z), q + Vector2(-z, z), q + Vector2(z, z)]), Color(1, 1, 1, a), 1.5)


# Esprit : orbe lumineux avec une silhouette simple (remplacé par spirit_<id>.png si présent).
static func spirit(ci: CanvasItem, id: String, p: Vector2, col: Color, s: float, t: float) -> void:
    var b := Vector2(0, sin(t * 2.0 + p.x * 0.05) * 4.0 * s)
    p += b
    glow(ci, p, 46.0 * s, col, 0.9)
    if _tex(ci, "spirit_" + id, p, 64.0 * s):
        return
    var c := col.lightened(0.35)
    var e := Color(0.12, 0.08, 0.15)
    ci.draw_circle(p, 18 * s, c)
    match id:
        "fox", "cat", "tanuki":
            ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-15, -8) * s, p + Vector2(-12, -28) * s, p + Vector2(-3, -15) * s]), c)
            ci.draw_colored_polygon(PackedVector2Array([p + Vector2(15, -8) * s, p + Vector2(12, -28) * s, p + Vector2(3, -15) * s]), c)
        "rabbit":
            ci.draw_colored_polygon(ellipse(p + Vector2(-7, -26) * s, 4 * s, 12 * s, 12), c)
            ci.draw_colored_polygon(ellipse(p + Vector2(7, -26) * s, 4 * s, 12 * s, 12), c)
        "owl":
            ci.draw_circle(p + Vector2(-7, -2) * s, 6 * s, Color(1, 1, 1))
            ci.draw_circle(p + Vector2(7, -2) * s, 6 * s, Color(1, 1, 1))
        "crane", "peacock":
            ci.draw_line(p + Vector2(0, -16) * s, p + Vector2(6, -32) * s, c, 3 * s)
            ci.draw_circle(p + Vector2(6, -33) * s, 4 * s, Color(0.95, 0.25, 0.25) if id == "crane" else c)
        "koi", "whale":
            ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-16, 0) * s, p + Vector2(-30, -10) * s, p + Vector2(-30, 10) * s]), c)
        "turtle":
            ci.draw_colored_polygon(ellipse(p + Vector2(0, -4) * s, 20 * s, 12 * s, 16), c.darkened(0.2))
        "butterfly":
            ci.draw_colored_polygon(ellipse(p + Vector2(-16, -6) * s, 12 * s, 16 * s, 14), c)
            ci.draw_colored_polygon(ellipse(p + Vector2(16, -6) * s, 12 * s, 16 * s, 14), c)
        "dragon", "serpent":
            ci.draw_arc(p + Vector2(0, 8) * s, 22 * s, 0.2, PI - 0.2, 12, c, 6 * s)
            ci.draw_line(p + Vector2(-6, -16) * s, p + Vector2(-12, -28) * s, c, 2 * s)
            ci.draw_line(p + Vector2(6, -16) * s, p + Vector2(12, -28) * s, c, 2 * s)
        "maker":
            ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-26, -10) * s, p + Vector2(0, -30) * s, p + Vector2(26, -10) * s]), Color(0.4, 0.28, 0.2))
            lantern(ci, p + Vector2(26, 14) * s, GOLD, 0.35 * s, t)
    if id != "owl":
        ci.draw_circle(p + Vector2(-6, -2) * s, 2.5 * s, e)
        ci.draw_circle(p + Vector2(6, -2) * s, 2.5 * s, e)
    else:
        ci.draw_circle(p + Vector2(-7, -2) * s, 2.5 * s, e)
        ci.draw_circle(p + Vector2(7, -2) * s, 2.5 * s, e)
    ci.draw_arc(p + Vector2(0, 4) * s, 4 * s, 0.3, PI - 0.3, 6, e, 1.5 * s)


# Village endormi au bas de l'écran : toits courbés, fenêtres allumées.
static func village(ci: CanvasItem, r: Rect2, t: float, lit: float) -> void:
    if _tex(ci, "village", r.get_center(), r.size.y, Color(1, 1, 1)):
        return
    var base := r.position.y + r.size.y
    var far := Color(0.07, 0.07, 0.16)
    var near := Color(0.04, 0.035, 0.09)
    # collines
    var hills := PackedVector2Array([Vector2(r.position.x, base)])
    for i in range(13):
        var x := r.position.x + r.size.x * i / 12.0
        hills.append(Vector2(x, r.position.y + r.size.y * 0.35 + sin(i * 1.7) * 18.0))
    hills.append(Vector2(r.end.x, base))
    ci.draw_colored_polygon(hills, far)
    var xs := [0.04, 0.2, 0.36, 0.55, 0.72, 0.88]
    for i in range(xs.size()):
        var cx: float = r.position.x + r.size.x * xs[i]
        var w := 92.0 + (i % 3) * 14.0
        var top := r.position.y + r.size.y * (0.5 + (i % 2) * 0.08)
        ci.draw_rect(Rect2(cx - w * 0.38, top + 18, w * 0.76, base - top - 18), near)
        var roof := PackedVector2Array([Vector2(cx - w * 0.6, top + 24), Vector2(cx - w * 0.45, top + 14), Vector2(cx, top - 8), Vector2(cx + w * 0.45, top + 14), Vector2(cx + w * 0.6, top + 24)])
        ci.draw_colored_polygon(roof, near)
        for k in range(2):
            var wx := cx - w * 0.2 + k * w * 0.3
            var on := 0.5 + 0.5 * sin(t * 0.4 + i * 2.3 + k)
            ci.draw_rect(Rect2(wx, top + 40, 14, 18), Color(1.0, 0.78, 0.4, (0.3 + 0.55 * on) * lit))
    # pagode
    var px := r.position.x + r.size.x * 0.46
    for k in range(3):
        var y := r.position.y + r.size.y * 0.18 + k * 34.0
        var ww := 50.0 + k * 16.0
        ci.draw_colored_polygon(PackedVector2Array([Vector2(px - ww, y + 22), Vector2(px, y), Vector2(px + ww, y + 22)]), near)
        ci.draw_rect(Rect2(px - ww * 0.55, y + 20, ww * 1.1, 16), near)
        ci.draw_rect(Rect2(px - 5, y + 23, 10, 10), Color(1.0, 0.7, 0.35, 0.8 * lit))
