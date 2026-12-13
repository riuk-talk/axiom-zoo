# Dessin du Manoir des Lanternes.
# Priorité aux images de games/lantern-manor/assets/<clé>.png (faites avec ChatGPT) ;
# sinon, dessin vectoriel : un vrai objet par niveau, contour brun foncé, aplat + reflet.
# Repère de dessin des objets : -50..50, centre au milieu.

const Data := preload("res://games/lantern-manor/data.gd")
const ASSETS := "res://games/lantern-manor/assets/"
const INK := Color(0.165, 0.11, 0.078)

static var _tex_cache := {}
static var _ci: CanvasItem
static var _pos := Vector2.ZERO
static var _k := 1.0
static var ghost := false    # silhouettes translucides (objets de pièce pas encore restaurés)


static func texture(key: String) -> Texture2D:
    if _tex_cache.has(key):
        return _tex_cache[key]
    var path := ASSETS + key + ".png"
    var tex: Texture2D = null
    if ResourceLoader.exists(path):
        tex = load(path) as Texture2D
    _tex_cache[key] = tex
    return tex


static func item_key(it: Dictionary) -> String:
    if it["t"] == "g":
        return "gen_" + str(it["c"])
    return "%s_%d" % [it["c"], int(it["lv"])]


static func fit(rect: Rect2, tex_size: Vector2) -> Rect2:
    var k := minf(rect.size.x / tex_size.x, rect.size.y / tex_size.y)
    var s := tex_size * k
    return Rect2(rect.get_center() - s / 2.0, s)


# ---------- outils de dessin (repère courant défini par begin/rot) ----------

static func begin(ci: CanvasItem, center: Vector2, k: float) -> void:
    _ci = ci
    _pos = center
    _k = k
    ci.draw_set_transform(center, 0.0, Vector2(k, k))


static func rot(deg: float, at := Vector2.ZERO) -> void:
    # rotation autour d'un point du repère courant
    var o := _pos + at.rotated(0.0) * _k
    _ci.draw_set_transform(o - at.rotated(deg_to_rad(deg)) * _k, deg_to_rad(deg), Vector2(_k, _k))


static func unrot() -> void:
    _ci.draw_set_transform(_pos, 0.0, Vector2(_k, _k))


static func end() -> void:
    _ci.draw_set_transform_matrix(Transform2D.IDENTITY)


static func col(c) -> Color:
    var cc: Color = Color.html(c) if c is String else c
    if ghost:
        return Color(1, 1, 1, 0.09 * cc.a)
    return cc


static func ink() -> Color:
    return Color(1, 1, 1, 0.32) if ghost else INK


static func P(a: Array) -> PackedVector2Array:
    var pts := PackedVector2Array()
    for i in range(0, a.size(), 2):
        pts.append(Vector2(a[i], a[i + 1]))
    return pts


static func shape(pts: PackedVector2Array, fill, w := 2.5) -> void:
    _ci.draw_colored_polygon(pts, col(fill))
    if w > 0.0:
        var l := pts.duplicate()
        l.append(pts[0])
        _ci.draw_polyline(l, ink(), w, true)


static func poly(a: Array, fill, w := 2.5) -> void:
    shape(P(a), fill, w)


static func rr(x: float, y: float, w: float, h: float, r: float, fill, bw := 2.5) -> void:
    var sb := StyleBoxFlat.new()
    sb.bg_color = col(fill)
    sb.set_corner_radius_all(int(r))
    sb.corner_detail = 6
    sb.anti_aliasing = true
    if bw > 0.0:
        sb.border_color = ink()
        sb.set_border_width_all(int(ceil(bw)))
        sb.border_blend = false
    _ci.draw_style_box(sb, Rect2(x, y, w, h))


static func round_rect(ci: CanvasItem, r: Rect2, radius: float, fill: Color, border := Color(0, 0, 0, 0), bw := 0.0) -> void:
    var sb := StyleBoxFlat.new()
    sb.bg_color = fill
    sb.set_corner_radius_all(int(radius))
    sb.anti_aliasing = true
    if bw > 0.0:
        sb.border_color = border
        sb.set_border_width_all(int(ceil(bw)))
    ci.draw_style_box(sb, r)


static func round_rect_outline(ci: CanvasItem, r: Rect2, radius: float, border: Color, bw: float) -> void:
    round_rect(ci, r, radius, Color(0, 0, 0, 0), border, bw)


static func ellipse(c: Vector2, rx: float, ry: float, rot_rad := 0.0, pivot = null, steps := 32) -> PackedVector2Array:
    var pts := PackedVector2Array()
    var pv: Vector2 = c if pivot == null else pivot
    for i in range(steps):
        var t := TAU * i / steps
        var p := c + Vector2(cos(t) * rx, sin(t) * ry)
        pts.append(pv + (p - pv).rotated(rot_rad))
    return pts


static func ell(x: float, y: float, rx: float, ry: float, fill, w := 2.5, rdeg := 0.0) -> void:
    shape(ellipse(Vector2(x, y), rx, ry, deg_to_rad(rdeg)), fill, w)


static func circ(x: float, y: float, r: float, fill, w := 2.5) -> void:
    _ci.draw_circle(Vector2(x, y), r, col(fill))
    if w > 0.0:
        _ci.draw_arc(Vector2(x, y), r, 0, TAU, 32, ink(), w, true)


static func ln(x1: float, y1: float, x2: float, y2: float, c, w := 2.0) -> void:
    _ci.draw_line(Vector2(x1, y1), Vector2(x2, y2), col(c) if not (c is String and c == "ink") else ink(), w, true)


static func stick(x1: float, y1: float, x2: float, y2: float, w: float, fill) -> void:
    # trait épais avec contour et bouts ronds
    var a := Vector2(x1, y1)
    var b := Vector2(x2, y2)
    _ci.draw_line(a, b, ink(), w + 4.0, true)
    _ci.draw_circle(a, (w + 4.0) / 2.0, ink())
    _ci.draw_circle(b, (w + 4.0) / 2.0, ink())
    _ci.draw_line(a, b, col(fill), w, true)
    _ci.draw_circle(a, w / 2.0, col(fill))
    _ci.draw_circle(b, w / 2.0, col(fill))


static func arc(x: float, y: float, r: float, a0: float, a1: float, c, w := 3.0) -> void:
    _ci.draw_arc(Vector2(x, y), r, deg_to_rad(a0), deg_to_rad(a1), 24, col(c) if not (c is String and c == "ink") else ink(), w, true)


static func glow(x: float, y: float, r: float, c, strength := 0.5) -> void:
    if ghost:
        return
    var cc: Color = Color.html(c) if c is String else c
    for i in range(14):
        var f := 1.0 - i / 14.0
        _ci.draw_circle(Vector2(x, y), r * f * f, Color(cc, strength * 0.07))


static func shine(x: float, y: float, rx: float, ry: float, rdeg := -30.0) -> void:
    if ghost:
        return
    _ci.draw_colored_polygon(ellipse(Vector2(x, y), rx, ry, deg_to_rad(rdeg)), Color(1, 1, 1, 0.45))


static func flame(x: float, y: float, s: float) -> void:
    glow(x, y, s * 2.2, "#ffcf5a", 0.6)
    var o := Vector2(x, y)
    var pts := PackedVector2Array()
    for i in range(20):
        var t := TAU * i / 20.0
        var r := s * (0.55 + 0.45 * pow(maxf(0.0, -sin(t)), 2.0))
        pts.append(o + Vector2(cos(t) * s * 0.55, sin(t) * r))
    shape(pts, "#ffb02e", 1.5)
    var inner := PackedVector2Array()
    for p in pts:
        inner.append(o + (p - o) * 0.5 + Vector2(0, s * 0.18))
    _ci.draw_colored_polygon(inner, col("#fff3b0"))


static func sparkle(x: float, y: float, s: float, c := "#fff6c8") -> void:
    if ghost:
        return
    var cc := Color.html(c)
    _ci.draw_colored_polygon(P([x, y - s, x + s * 0.22, y - s * 0.22, x + s, y, x + s * 0.22, y + s * 0.22, x, y + s, x - s * 0.22, y + s * 0.22, x - s, y, x - s * 0.22, y - s * 0.22]), cc)


# ---------- objets ----------

static func draw_item(ci: CanvasItem, rect: Rect2, it: Dictionary, show_level := true) -> void:
    var tex := texture(item_key(it))
    if tex != null:
        ci.draw_texture_rect(tex, fit(rect, tex.get_size()), false)
    else:
        var k := minf(rect.size.x, rect.size.y) / 100.0
        if it["t"] == "g":
            begin(ci, rect.get_center(), k)
            generator(str(it["c"]))
        else:
            var lv := int(it["lv"])
            begin(ci, rect.get_center(), k * (0.8 + 0.028 * lv))
            if not ghost:
                ci.draw_colored_polygon(ellipse(Vector2(0, 38), 30, 6), Color(0, 0, 0, 0.25))
            object(str(it["c"]), lv)
        end()
    if show_level and it["t"] == "i":
        var font := ThemeDB.fallback_font
        var fs := maxi(10, int(rect.size.y * 0.2))
        var txt := str(int(it["lv"]))
        var pos := rect.end - Vector2(font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + rect.size.x * 0.04, rect.size.y * 0.05)
        ci.draw_string_outline(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(3, fs / 3), Color.html("#3a0808"))
        ci.draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.html("#fff1c9"))


static func object(c: String, lv: int) -> void:
    match c:
        "tool": _tool(lv)
        "garden": _garden(lv)
        "light": _light(lv)
        "textile": _textile(lv)
        "sea": _sea(lv)
        "food": _food(lv)


# Cuisine : dessin de secours (les images de la planche food.png le remplacent).
static func _food(lv: int) -> void:
    ell(0, 14, 34, 12, "#2c5a8a")
    ell(0, 12, 28, 9, "#f4ead2")
    match lv:
        1:
            poly([-14, 10, 14, 10, 0, -16], "#ffffff")
            rr(-8, -2, 16, 12, 2, "#1f3a2a")
        2, 3:
            for x in [-14, 0, 14]:
                circ(x, 2, 7, "#1f3a2a")
                circ(x, 2, 4, "#ffffff", 0)
                circ(x, 2, 1.8, "#e5894e", 0)
        4:
            stick(-18, 18, 18, -22, 2, "#c8955c")
            for i in range(3):
                circ(-8 + i * 8, 6 - i * 8, 6, ["#9bd28a", "#ffffff", "#f2a6c0"][i])
        5:
            ell(0, 2, 20, 14, "#3d7ea6")
            ell(0, -6, 16, 6, "#7bbf4e")
        6:
            ell(0, 0, 22, 12, "#d99a3e")
            poly([18, 0, 30, -10, 30, 10], "#d99a3e")
        7:
            ell(0, 0, 26, 16, "#c0392b")
            ell(0, -6, 20, 7, "#f2d27a")
            circ(-6, -8, 5, "#ffffff")
            circ(-6, -8, 2.5, "#f2b84b", 0)
        _:
            rr(-26, -16, 52, 34, 4, "#9b1b1b")
            rr(-22, -12, 20, 12, 2, "#ffffff", 0)
            rr(2, -12, 20, 12, 2, "#e5894e", 0)
            rr(-22, 2, 44, 12, 2, "#7bbf4e", 0)


static func _tool(lv: int) -> void:
    match lv:
        1:
            stick(-24, 24, 16, -16, 6, "#9aa3ab")
            circ(-6, 6, 2.5, "#9b4a22", 0)
            circ(4, -4, 2, "#9b4a22", 0)
            rot(-45, Vector2(19, -19))
            ell(19, -19, 11, 5, "#a65a2c")
            unrot()
        2:
            poly([-28, 0, 28, 0, 36, -18, -20, -18], "#a8bccb")
            for x in [-16, -8, 0, 8, 16]:
                stick(x, 2, x + 3, -26 + absf(x) * 0.4, 3, "#b7c0c8")
                ell(x + 3, -27 + absf(x) * 0.4, 5, 2.5, "#8e979f", 2)
            rr(-30, -2, 60, 32, 6, "#6f8ba3")
            rr(-24, 6, 48, 14, 3, "#e9d8a6", 2)
            ln(-18, 13, 18, 13, "#6f8ba3", 2)
        3:
            stick(-6, 32, 4, -8, 9, "#b07a45")
            ln(-4, 22, 2, 2, "#d9a46a", 2)
            rot(12, Vector2(4, -14))
            rr(-22, -24, 46, 18, 5, "#8d99a6")
            poly([24, -24, 36, -32, 32, -18, 24, -10], "#7a8592")
            shine(-10, -19, 9, 3, 0)
            unrot()
        4:
            poly([-34, -2, 18, -12, 18, 10, -34, 8], "#c5ced6")
            var teeth: Array = []
            for i in range(14):
                var x := -34.0 + i * 3.8
                teeth.append_array([x, 8.0 - i * 0.12, x + 1.9, 13.0 - i * 0.12])
            _ci.draw_polyline(P(teeth), ink(), 2.0, true)
            shine(-12, 0, 14, 2.5, -10)
            rr(14, -18, 24, 34, 10, "#a0522d")
            rr(20, -10, 12, 16, 6, "#2a1c14", 0)
            circ(-26, 2, 2, "#8a949c", 0)
        5:
            stick(-14, -12, -4, -30, 4, "#f2c14e")
            stick(8, -10, 18, -28, 4, "#9aa3ab")
            rr(-34, -12, 68, 14, 4, "#a93226")
            rr(-32, 0, 64, 30, 5, "#c0392b")
            arc(0, -12, 13, 180, 360, "ink", 8)
            arc(0, -12, 13, 180, 360, "#cfd6dc", 4)
            rr(-6, 8, 12, 8, 2, "#e8c35a", 2)
            shine(-22, 8, 7, 3, 0)
        6:
            rr(-32, 0, 8, 32, 2, "#8b5a2b")
            rr(24, 0, 8, 32, 2, "#8b5a2b")
            rr(-30, 18, 60, 6, 2, "#7a4b22")
            rr(-38, -10, 76, 12, 3, "#c8955c")
            rr(-44, -16, 12, 16, 3, "#8d99a6")
            stick(10, -16, 28, -20, 3, "#b07a45")
            rr(24, -26, 12, 8, 2, "#8d99a6")
            rr(-14, -18, 16, 8, 2, "#d9a46a", 2)
            shine(-20, -6, 10, 2, 0)
        7:
            rr(-34, -4, 68, 36, 5, "#8b5a2b")
            rr(-34, -24, 68, 22, 11, "#9c6633")
            for x in [-24, 18]:
                rr(x, -24, 6, 56, 2, "#d4a017", 2)
            rr(-34, -6, 68, 5, 2, "#d4a017", 2)
            rr(-7, -2, 14, 14, 3, "#e8c35a", 2)
            circ(0, 6, 2, "#2a1c14", 0)
            shine(-14, -18, 10, 3, 0)
        8:
            glow(0, -8, 46, "#ffd76a", 0.9)
            poly([-34, -6, 34, -6, 40, -34, -28, -34], "#c88a1a")
            rr(-34, -6, 68, 36, 5, "#e0a526")
            for x in [-24, 18]:
                rr(x, -6, 6, 36, 2, "#fff0a8", 2)
            stick(-14, -10, -4, -28, 4, "#fff0a8")
            stick(10, -8, 20, -26, 4, "#fff0a8")
            circ(2, -14, 6, "#9de0ff", 2)
            rr(-7, 4, 14, 12, 3, "#fff0a8", 2)
            sparkle(-26, -30, 7)
            sparkle(28, -14, 5)
            sparkle(4, -38, 6)


static func _garden(lv: int) -> void:
    match lv:
        1:
            var pts := PackedVector2Array()
            for i in range(24):
                var t := TAU * i / 24.0
                var r := 14.0 + 7.0 * maxf(0.0, -sin(t))
                pts.append(Vector2(cos(t) * 13.0, sin(t) * r + 4))
            shape(pts, "#9a6a3a")
            ln(0, -12, 0, 14, "#7a4f28", 2)
            shine(-5, -2, 3, 6, 10)
        2:
            ell(0, 24, 28, 10, "#6b4a2f")
            stick(0, 20, 0, -8, 4, "#5ea35f")
            ell(-11, -10, 12, 6, "#78b884", 2.5, 25)
            ell(11, -16, 12, 6, "#8fcf8a", 2.5, -25)
        3:
            for i in range(5):
                var x := -16.0 + i * 8.0
                ln(x * 0.6, 0, x, -30 + absf(x) * 0.3, "#4f8a4f", 3)
                for j in range(4):
                    ell(x - x * 0.1 * j * 0.3, -30 + absf(x) * 0.3 + j * 5, 3.5, 3, "#9b7fd4" if j % 2 == 0 else "#b9a3e3", 1.2)
            poly([-18, 4, 18, 4, 13, 32, -13, 32], "#c96f3b")
            rr(-22, -2, 44, 9, 3, "#d9804a")
            shine(-8, 16, 3, 7, 0)
        4:
            ell(-24, 14, 16, 8, "#4f8a4f", 2.5, 30)
            ell(24, 14, 16, 8, "#4f8a4f", 2.5, -30)
            var cols := ["#7aa8e0", "#9bb8f0", "#b9a3e3", "#8aa0e8"]
            var pos := [[0, -12], [-14, -4], [14, -4], [-8, 8], [8, 8], [0, -24], [-18, -18], [18, -18], [0, 2]]
            for i in range(pos.size()):
                circ(pos[i][0], pos[i][1], 11, cols[i % cols.size()], 2)
            for p in pos:
                circ(p[0] - 2, p[1] - 2, 2.5, "#e8f0ff", 0)
            rr(-6, 18, 12, 14, 3, "#e8d8b0")
        5:
            for i in range(5):
                var x := -28.0 + i * 14.0
                stick(x, 6, x, -8, 2, "#4f8a4f")
                ell(x - 5, -2, 5, 3, "#5ea35f", 1.5, 20)
            var fl := ["#e0565b", "#f2c14e", "#e58aa6", "#e0565b", "#f2c14e"]
            for i in range(5):
                var x := -28.0 + i * 14.0
                circ(x, -12, 7, fl[i], 2)
                circ(x, -12, 2.5, "#fff1b8", 0)
            rr(-38, 4, 76, 24, 4, "#4f7f5a")
            rr(-38, 4, 76, 6, 3, "#5f9a6c", 2)
            shine(-26, 16, 8, 2, 0)
        6:
            ln(-30, 32, -30, -4, "ink", 8)
            ln(30, 32, 30, -4, "ink", 8)
            ln(-30, 32, -30, -4, "#a0703f", 4)
            ln(30, 32, 30, -4, "#a0703f", 4)
            arc(0, -4, 30, 180, 360, "ink", 8)
            arc(0, -4, 30, 180, 360, "#a0703f", 4)
            var spots := [[-30, 10], [-28, -16], [-14, -30], [6, -34], [22, -26], [30, -8], [30, 16]]
            for s in spots:
                ell(s[0] + 6, s[1] + 4, 6, 3, "#4f8a4f", 1.5, 30)
            for s in spots:
                circ(s[0], s[1], 7, "#d63b4a", 2)
                arc(s[0], s[1], 3.5, 0, 270, "#8c1d2a", 1.5)
        7:
            glow(0, 0, 30, "#bfe8ff", 0.5)
            ell(0, 24, 36, 10, "#a6a6a0")
            rr(-36, 16, 72, 12, 6, "#b8b8b0")
            ell(0, 16, 30, 6, "#6fb7e0", 2)
            rr(-5, -10, 10, 26, 3, "#c8c8c0")
            ell(0, -12, 18, 5, "#b8b8b0")
            for d in [-1, 1]:
                arc(d * 12, -12, 12, 180 if d < 0 else 270, 270 if d < 0 else 360, "#9fd8f5", 3)
            circ(0, -20, 4, "#9fd8f5", 0)
            for x in [-30, -18, 20, 32]:
                circ(x, 20, 5, "#e58aa6" if x < 0 else "#b9a3e3", 1.5)
        8:
            glow(0, 0, 46, "#d8ffd0", 0.7)
            rr(-32, 0, 64, 30, 2, Color(0.75, 0.93, 0.9, 0.55))
            poly([-36, 0, 0, -32, 36, 0], Color(0.75, 0.93, 0.9, 0.55))
            for x in [-16, 0, 16]:
                ln(x, 0, x, 30, "ink", 2)
            ln(-18, -16, 18, -16, "ink", 2)
            ln(0, -32, 0, 0, "ink", 2)
            for p in [[-24, 20], [-8, 22], [8, 20], [24, 22]]:
                circ(p[0], p[1], 6, "#5ea35f", 1.5)
            circ(-8, 14, 3, "#e58aa6", 0)
            circ(16, 14, 3, "#f2c14e", 0)
            sparkle(26, -22, 6)
            sparkle(-30, -12, 4)


static func _light(lv: int) -> void:
    match lv:
        1:
            stick(-18, 28, 8, -8, 5, "#e8c88e")
            ell(10, -11, 6, 8, "#c0392b", 2, 35)
            flame(14, -24, 9)
        2:
            rr(-10, -8, 20, 40, 5, "#f4ead2")
            poly([-10, -2, -6, 6, -2, -2], "#ffffff", 0)
            shine(-4, 8, 2, 8, 0)
            ln(0, -8, 0, -14, "ink", 2)
            flame(0, -22, 10)
        3:
            ell(0, 30, 22, 6, "#9aa3ab")
            rr(-4, 4, 8, 26, 2, "#a8b0b8")
            ell(0, 4, 16, 5, "#9aa3ab")
            rr(-7, -22, 14, 26, 3, "#f4ead2")
            ln(0, -22, 0, -27, "ink", 2)
            flame(0, -34, 8)
            shine(-10, 28, 6, 1.5, 0)
        4:
            ell(0, 28, 20, 6, "#b8862b")
            ell(0, 14, 22, 14, "#d4a017")
            arc(24, 14, 8, -90, 90, "ink", 6)
            arc(24, 14, 8, -90, 90, "#d4a017", 3)
            poly([-8, 0, 8, 0, 12, -30, -12, -30], Color(0.85, 0.95, 1.0, 0.45))
            flame(0, -14, 8)
            shine(-8, 10, 6, 3, -20)
        5:
            glow(0, 0, 40, "#ffcf5a", 0.8)
            arc(0, -30, 6, 180, 360, "ink", 5)
            poly([-20, -18, 0, -28, 20, -18], "#8a6a2a")
            rr(-17, -18, 34, 38, 3, Color(1.0, 0.86, 0.5, 0.8))
            for x in [-17, -6, 6, 17]:
                ln(x, -18, x, 20, "#5a4416", 2.5)
            flame(0, 0, 9)
            rr(-21, 18, 42, 10, 3, "#8a6a2a")
        6:
            glow(0, -20, 44, "#ffcf5a", 0.6)
            ell(0, 30, 20, 6, "#b8862b")
            rr(-4, -6, 8, 36, 2, "#d4a017")
            arc(0, -6, 22, 0, 180, "ink", 7)
            arc(0, -6, 22, 0, 180, "#d4a017", 3.5)
            for x in [-22, 0, 22]:
                rr(x - 5, -26, 10, 18, 2, "#f4ead2")
                flame(x, -34, 6)
        7:
            glow(0, 0, 48, "#ffe9a8", 0.7)
            ln(0, -46, 0, -12, "ink", 3)
            ell(0, 0, 34, 9, "#d4a017")
            for x in [-28, -14, 0, 14, 28]:
                poly([x - 3, 10, x + 3, 10, x, 22], "#bfe8ff", 1.5)
            for x in [-26, -9, 9, 26]:
                rr(x - 3, -16, 6, 12, 2, "#f4ead2", 1.5)
                flame(x, -22, 5)
            ell(0, -12, 10, 4, "#d4a017")
            sparkle(-34, 18, 4, "#e8fbff")
            sparkle(30, 22, 3, "#e8fbff")
        8:
            glow(0, 0, 50, "#fff3c4", 1.0)
            for i in range(12):
                var a := TAU * i / 12.0
                ln(cos(a) * 30, sin(a) * 30, cos(a) * 46, sin(a) * 46, "#ffe38a", 3)
            ell(0, 0, 30, 32, "#ffe9a8")
            for r in [24, 18, 12]:
                ell(0, 0, r, r * 1.07, Color(1.0, 0.95 - r * 0.004, 0.75, 1.0), 1.5)
            circ(0, 0, 7, "#ffffff", 1.5)
            sparkle(14, -14, 7, "#ffffff")


static func _textile(lv: int) -> void:
    match lv:
        1:
            ell(0, 20, 16, 5, "#c8955c")
            rr(-11, -16, 22, 36, 3, "#d98aa6")
            for y in range(-12, 18, 5):
                ln(-11, y, 11, y + 2, "#b86a88", 1.5)
            ell(0, -16, 16, 5, "#c8955c")
            arc(22, 0, 12, 140, 300, "#d98aa6", 2)
        2:
            circ(0, 4, 26, "#e59ab6")
            for d in [-14, -4, 6, 16]:
                arc(d - 20, 4, 28, -40, 40, "#c06a8c", 2)
            arc(4, 4, 18, 200, 330, "#f7c5d6", 2)
            stick(-30, -30, 20, 22, 3, "#c5ced6")
            stick(30, -30, -20, 22, 3, "#c5ced6")
            circ(-30, -30, 4, "#e0565b", 1.5)
            circ(30, -30, 4, "#e0565b", 1.5)
        3:
            poly([-4, 0, -32, -18, -32, 14], "#e0565b")
            poly([4, 0, 32, -18, 32, 14], "#e0565b")
            poly([-4, 4, -16, 34, -8, 30, 0, 8], "#c94448")
            poly([4, 4, 16, 34, 8, 30, 0, 8], "#c94448")
            rr(-7, -6, 14, 14, 4, "#f06a6e")
            shine(-22, -6, 6, 2, 30)
        4:
            rr(-34, -26, 68, 52, 16, "#d98aa6")
            rr(-26, -18, 52, 36, 10, "#e8a7be", 0)
            for i in range(6):
                var a := TAU * i / 6.0
                ell(cos(a) * 8, sin(a) * 8, 6, 3.5, "#fff1f5", 1.5, rad_to_deg(a))
            circ(0, 0, 4, "#f2c14e", 1.5)
            for p in [[-32, -24], [32, -24], [-32, 24], [32, 24]]:
                circ(p[0], p[1], 4, "#b86a88", 1.5)
        5:
            for i in range(16):
                var a := TAU * i / 16.0
                circ(cos(a) * 30, sin(a) * 30, 7, "#fbf6ee", 1.5)
            circ(0, 0, 30, "#fbf6ee", 0)
            circ(0, 0, 20, "#f4ecdc", 1.5)
            for i in range(8):
                var a := TAU * i / 8.0
                circ(cos(a) * 13, sin(a) * 13, 2.5, "#d8cbb4", 0)
            circ(0, 0, 5, "#d8cbb4", 1.5)
        6:
            ln(-40, -30, 40, -30, "ink", 7)
            ln(-40, -30, 40, -30, "#b8862b", 3)
            circ(-40, -30, 4, "#d4a017", 2)
            circ(40, -30, 4, "#d4a017", 2)
            poly([-34, -28, -4, -28, -10, 0, -20, 34, -36, 34], "#8a4a9a")
            poly([34, -28, 4, -28, 10, 0, 20, 34, 36, 34], "#8a4a9a")
            for x in [-26, -16, 26, 16]:
                ln(x, -26, x + (2 if x < 0 else -2), 32, "#6c3578", 2)
            rr(-16, -2, 8, 6, 3, "#f2c14e", 1.5)
            rr(8, -2, 8, 6, 3, "#f2c14e", 1.5)
        7:
            var cols := ["#e58aa6", "#7aa8e0", "#f2c14e", "#78b884"]
            for layer in range(3):
                var y := 14.0 - layer * 14.0
                rr(-36 + layer * 2, y - 8, 72 - layer * 4, 16, 6, "#f4ead2")
                for i in range(6):
                    rr(-32 + layer * 2 + i * 11, y - 5, 10, 10, 2, cols[(i + layer) % 4], 1)
        8:
            ln(-40, -34, 40, -34, "ink", 7)
            ln(-40, -34, 40, -34, "#8b5a2b", 3)
            rr(-32, -32, 64, 60, 3, "#8a3a4a")
            rr(-26, -26, 52, 48, 2, "#1d3550", 2)
            circ(18, -16, 5, "#f4ead2", 0)
            poly([-10, 18, -4, -12, 4, -12, 10, 18], "#f4ead2", 1.5)
            poly([-6, -12, 0, -18, 6, -12], "#c94448", 1.5)
            _ci.draw_colored_polygon(P([4, -14, 26, -24, 26, -4]), col(Color(1, 0.9, 0.6, 0.6)))
            rr(-26, 16, 52, 6, 0, "#3d6a4a", 0)
            for x in range(-30, 32, 5):
                ln(x, 28, x, 36, "#d4a017", 2)


static func _sea(lv: int) -> void:
    match lv:
        1:
            var pts := PackedVector2Array([Vector2(0, 22)])
            for i in range(13):
                var a := deg_to_rad(200 + i * (140.0 / 12.0))
                pts.append(Vector2(cos(a) * 28, sin(a) * 28 + 10))
            shape(pts, "#f2b8a0")
            for i in range(1, 7):
                var a := deg_to_rad(200 + i * 20.0)
                ln(0, 22, cos(a) * 26, sin(a) * 26 + 10, "#d98a70", 2)
            poly([-8, 20, 8, 20, 6, 28, -6, 28], "#e8a088", 2)
        2:
            var pts := PackedVector2Array()
            for i in range(10):
                var a := -PI / 2 + TAU * i / 10.0
                var r := 32.0 if i % 2 == 0 else 13.0
                pts.append(Vector2(cos(a) * r, sin(a) * r + 2))
            shape(pts, "#e5894e")
            for i in range(5):
                var a := -PI / 2 + TAU * i / 5.0
                for j in range(1, 4):
                    circ(cos(a) * j * 7, sin(a) * j * 7 + 2, 1.6, "#ffd2a8", 0)
        3:
            rot(-25)
            rr(-14, -16, 28, 44, 10, Color(0.45, 0.75, 0.55, 0.75))
            rr(-6, -30, 12, 16, 3, Color(0.45, 0.75, 0.55, 0.75))
            rr(-6, -38, 12, 9, 2, "#b07a45")
            rr(-9, -6, 18, 22, 3, "#f4e3bf", 1.5)
            ln(-5, 0, 5, 0, "#b8a27a", 1.5)
            ln(-5, 5, 5, 5, "#b8a27a", 1.5)
            shine(-8, -4, 2.5, 10, 0)
            unrot()
        4:
            var pts := P([-34, -26, 34, -26, 26, 30, -26, 30])
            shape(pts, Color(0.55, 0.45, 0.32, 0.25))
            for i in range(7):
                var x := -34.0 + i * 11.0
                ln(x, -26, x * 0.76, 30, "#8a6a44", 2)
            for j in range(6):
                var y := -26.0 + j * 11.0
                var w := 34.0 - (y + 26.0) * 0.14
                ln(-w, y, w, y, "#8a6a44", 2)
            circ(-18, -26, 7, "#e0565b")
            circ(6, -26, 7, "#f4ead2")
            circ(28, -24, 6, "#e0565b")
        5:
            circ(0, 2, 32, "#c99a3a")
            circ(0, 2, 26, "#f4ead2", 2)
            for i in range(16):
                var a := TAU * i / 16.0
                var r0 := 20.0 if i % 4 == 0 else 23.0
                ln(cos(a) * r0, sin(a) * r0 + 2, cos(a) * 25, sin(a) * 25 + 2, "#5a4416", 1.5)
            poly([0, -18, 5, 2, 0, 6, -5, 2], "#c0392b", 1.5)
            poly([0, 22, 5, 2, 0, -2, -5, 2], "#2c4a6a", 1.5)
            circ(0, 2, 3, "#d4a017", 1.5)
            arc(0, -30, 5, 180, 360, "ink", 4)
        6:
            rot(-20)
            rr(-38, -7, 22, 14, 3, "#6b3d1f")
            rr(-18, -9, 26, 18, 3, "#d4a017")
            rr(6, -11, 30, 22, 4, "#b8862b")
            ell(36, 0, 4, 11, "#9de0ff")
            ln(-16, -9, -16, 9, "ink", 2)
            ln(8, -11, 8, 11, "ink", 2)
            shine(18, -6, 10, 2, 0)
            unrot()
            ln(-8, 30, 0, 8, "ink", 3)
            ln(8, 30, 0, 8, "ink", 3)
        7:
            ln(0, 36, 0, 22, "ink", 4)
            ell(0, 36, 14, 4, "#8b5a2b")
            poly([-34, 10, 34, 10, 24, 24, -24, 24], "#9c6633")
            ln(-30, 15, 30, 15, "#d4a017", 2)
            ln(0, 10, 0, -38, "ink", 3)
            poly([2, -36, 2, 4, 28, 4], "#fbf6ee")
            poly([-2, -30, -2, 4, -24, 4], "#f4ead2")
            poly([0, -38, 0, -46, 10, -42], "#c0392b", 1.5)
        8:
            glow(0, 0, 48, "#ffd76a", 0.8)
            circ(0, -32, 7, "#00000000", 4)
            rr(-4, -26, 8, 50, 3, "#e0a526")
            rr(-20, -22, 40, 7, 3, "#e0a526")
            arc(0, 4, 26, 20, 160, "ink", 10)
            arc(0, 4, 26, 20, 160, "#e0a526", 5)
            poly([22, 8, 32, 4, 28, 18], "#e0a526")
            poly([-22, 8, -32, 4, -28, 18], "#e0a526")
            arc(8, -10, 14, 200, 330, "#b07a45", 3)
            sparkle(-20, -30, 6)
            sparkle(24, -18, 5)


static func generator(c: String) -> void:
    match c:
        "tool":
            stick(16, -18, 26, -34, 4, "#b07a45")
            rr(20, -40, 16, 8, 2, "#8d99a6")
            rr(-34, -20, 68, 54, 4, "#b07a45")
            for y in [-6, 8, 22]:
                ln(-34, y, 34, y, "ink", 2)
            ln(-30, -18, 30, 32, "#8b5a2b", 4)
            for p in [[-28, -14], [28, -14], [-28, 28], [28, 28]]:
                circ(p[0], p[1], 2, "#5a3a20", 0)
        "garden":
            for p in [[-14, -26, "#e0565b"], [0, -30, "#f2c14e"], [14, -24, "#78b884"]]:
                rot((p[0]) * 0.6, Vector2(p[0], p[1]))
                rr(p[0] - 8, p[1] - 10, 16, 22, 2, p[2], 2)
                unrot()
            arc(0, -14, 30, 200, 340, "ink", 7)
            arc(0, -14, 30, 200, 340, "#c8955c", 3)
            poly([-36, -12, 36, -12, 28, 32, -28, 32], "#c8955c")
            for i in range(5):
                ln(-30 + i * 15, -12, -24 + i * 12, 32, "#9c6633", 2)
            for y in [0, 12, 24]:
                ln(-34, y, 34, y, "#9c6633", 2)
        "light":
            rr(-34, -10, 68, 40, 4, "#2c5a8a")
            rr(-26, -24, 60, 24, 3, "#f4ead2")
            for i in range(6):
                stick(-18 + i * 8, -26, -18 + i * 8, -10, 3, "#e8c88e")
                circ(-18 + i * 8, -28, 3.5, "#c0392b", 1.5)
            rr(-26, 0, 52, 20, 3, "#f2c14e", 2)
            circ(0, 10, 6, "#c0392b", 1.5)
        "textile":
            ell(0, 6, 36, 12, "#c8955c")
            rr(-36, 6, 72, 26, 10, "#c8955c")
            for x in range(-28, 32, 9):
                ln(x, 10, x, 30, "#9c6633", 2)
            circ(-14, -2, 9, "#e59ab6")
            circ(6, -6, 9, "#7aa8e0")
            ell(20, 0, 8, 10, "#c8955c")
            rr(14, -4, 12, 10, 2, "#e0565b", 1.5)
            stick(-28, -14, -6, -2, 2, "#c5ced6")
        "sea":
            rr(-34, -18, 68, 50, 8, "#5a8aa8")
            for x in range(-26, 30, 10):
                ln(x, -18, x, 32, "#2c4a6a", 2)
            for y in [-4, 10, 24]:
                ln(-34, y, 34, y, "#2c4a6a", 2)
            arc(0, -18, 20, 180, 360, "ink", 6)
            arc(0, -18, 20, 180, 360, "#b07a45", 3)
            circ(-10, -24, 7, "#f2b8a0", 1.5)
            circ(10, -22, 6, "#e5894e", 1.5)
        "food":
            for k in range(3):
                ell(0, 26 - k * 18, 34, 10, "#d8b07a")
                rr(-34, 10 - k * 18, 68, 16, 3, "#c8955c")
                ln(-34, 18 - k * 18, 34, 18 - k * 18, "#9c6633", 2)
            ell(0, -26, 30, 8, "#e8c88e")
            circ(0, -30, 4, "#9c6633", 0)
    # pastille « + » : touche pour obtenir un objet
    circ(32, -34, 12, "#f2b84b", 2)
    ln(32, -40, 32, -28, "#3a2300", 3.5)
    ln(26, -34, 38, -34, "#3a2300", 3.5)


# ---------- personnages ----------

static func draw_face(ci: CanvasItem, rect: Rect2, who: String, mood := "") -> void:
    var tex := texture("char_" + who + ("_" + mood if mood != "" else ""))
    if tex == null:
        tex = texture("char_" + who)
    var p: Dictionary = Data.PEOPLE[who]
    var r := minf(rect.size.x, rect.size.y) / 2.0
    ci.draw_circle(rect.get_center(), r, Color.html(p["c"]).darkened(0.25))
    if tex != null:
        ci.draw_texture_rect(tex, fit(rect, tex.get_size()), false)
        return
    begin(ci, rect.get_center(), r / 50.0)
    _portrait(who, mood)
    end()


static func _eyes(mood: String, y: float, dx: float, lids := false) -> void:
    for s in [-1, 1]:
        var x: float = s * dx
        if mood == "j":
            arc(x, y + 2, 5, 200, 340, "ink", 3)
        elif mood == "s":
            circ(x, y, 4.5, "#ffffff", 2)
            circ(x, y, 2.2, "#2a1c14", 0)
        else:
            circ(x, y, 3.2, "#2a1c14", 0)
            if not ghost:
                _ci.draw_circle(Vector2(x + 1, y - 1), 1.0, Color.WHITE)
        # sourcils
        if mood == "t":
            ln(x + 6 * s, y - 8, x - 4 * s, y - 11, "ink", 2.5)
        elif mood == "s":
            arc(x, y - 6, 6, 210, 330, "ink", 2.5)
        else:
            ln(x - 5, y - 9, x + 5, y - 9, "ink", 2.5)
        if lids:
            arc(x, y, 6, 200, 340, "ink", 1.5)


static func _mouth(mood: String, y: float) -> void:
    match mood:
        "j":
            poly([-8, y, 8, y, 5, y + 6, 0, y + 8, -5, y + 6], "#8c2f39", 2)
        "s":
            ell(0, y + 3, 4, 5, "#8c2f39", 2)
        "t":
            arc(0, y + 7, 7, 210, 330, "ink", 2.5)
        _:
            arc(0, y - 3, 7, 30, 150, "ink", 2.5)


static func _cheeks(y: float, dx: float) -> void:
    if ghost:
        return
    _ci.draw_circle(Vector2(-dx, y), 5, Color(0.95, 0.45, 0.45, 0.35))
    _ci.draw_circle(Vector2(dx, y), 5, Color(0.95, 0.45, 0.45, 0.35))


static func _portrait(who: String, mood: String) -> void:
    var skin := "#f1c7a3"
    match who:
        "maelle":
            circ(0, -14, 15, "#7a4a2a")                  # chignon
            poly([-34, 52, -30, 26, 0, 18, 30, 26, 34, 52], "#f2c14e")   # ciré jaune
            ln(0, 20, 0, 50, "ink", 2)
            ell(0, 6, 22, 25, skin)
            poly([-23, 2, -20, -16, 0, -22, 20, -16, 23, 2, 14, -8, 0, -12, -12, -6], "#7a4a2a", 2)
            _eyes(mood, 6, 9)
            _cheeks(15, 13)
            _mouth(mood, 18)
        "yann":
            poly([-36, 52, -32, 26, 0, 18, 32, 26, 36, 52], "#2c3e66")
            for y in [32, 40, 48]:
                ln(-28, y, 28, y, "#3d5285", 2)
            ell(0, 4, 21, 24, skin)
            poly([-21, 4, -16, 26, 0, 34, 16, 26, 21, 4, 10, 14, -10, 14], "#f0f0ea", 2)
            rr(-24, -24, 48, 14, 5, "#2c3e66")
            rr(-28, -14, 56, 6, 3, "#1f2d4d")
            _eyes(mood, 0, 9)
            _mouth(mood, 13)
        "lou":
            poly([-30, 52, -26, 28, 0, 22, 26, 28, 30, 52], "#5a8ac0")
            rr(-14, 30, 28, 22, 3, "#4a78ad", 2)
            circ(-22, -6, 9, "#3a2416")
            circ(22, -6, 9, "#3a2416")
            ell(0, 8, 20, 21, skin)
            poly([-20, 2, -16, -12, 0, -16, 16, -12, 20, 2, 8, -6, -6, -4], "#3a2416", 2)
            _eyes(mood, 8, 8)
            _cheeks(15, 12)
            _mouth(mood, 17)
        "odile":
            poly([-36, 52, -32, 26, 0, 20, 32, 26, 36, 52], "#8a6fb0")
            poly([-30, 30, 0, 44, 30, 30, 20, 24, 0, 30, -20, 24], "#a58bc9", 2)
            circ(0, -18, 12, "#d8d8d8")
            ell(0, 6, 21, 24, skin)
            poly([-22, 4, -18, -14, 0, -20, 18, -14, 22, 4, 14, -6, 0, -10, -12, -6], "#d8d8d8", 2)
            _eyes(mood, 6, 9)
            circ(-9, 6, 7, "#00000000", 2)
            circ(9, 6, 7, "#00000000", 2)
            ln(-2, 6, 2, 6, "ink", 2)
            _cheeks(16, 14)
            _mouth(mood, 18)
        "gwen":
            rot(-8)
            rr(-28, -34, 56, 68, 4, "#f4ead2")
            for y in range(-22, 26, 8):
                ln(-20, y, 20, y, "#b8a27a", 2)
            circ(14, 24, 6, "#9b7fd4", 1.5)
            unrot()
        "ewen":
            rr(-34, -22, 68, 46, 4, "#f4ead2")
            poly([-34, -22, 0, 4, 34, -22], "#e8dcc0")
            circ(0, 2, 7, "#c0392b", 2)
            rr(16, -18, 12, 14, 1, "#5fa8c9", 1.5)
