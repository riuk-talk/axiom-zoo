# Dessin des objets du Manoir.
# Si games/lantern-manor/assets/<clé>.png existe (images générées par le workflow),
# il remplace le dessin vectoriel ; sinon on dessine la version procédurale,
# portée depuis les SVG du prototype web (repère -50..50).

const Data := preload("res://games/lantern-manor/data.gd")
const ASSETS := "res://games/lantern-manor/assets/"

static var _tex_cache := {}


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


static func draw_item(ci: CanvasItem, rect: Rect2, it: Dictionary, show_level := true) -> void:
    var tex := texture(item_key(it))
    if tex != null:
        ci.draw_texture_rect(tex, fit(rect, tex.get_size()), false)
    else:
        var k := minf(rect.size.x, rect.size.y) / 100.0
        ci.draw_set_transform(rect.get_center(), 0.0, Vector2(k, k))
        if it["t"] == "g":
            _generator(ci, str(it["c"]))
        else:
            var lv := int(it["lv"])
            var s := 24.0 + lv * 2.2
            ci.draw_colored_polygon(ellipse(Vector2(0, 40), s * 0.8, 5), Color(0, 0, 0, 0.3))
            glyph(ci, str(it["c"]), lv, s, Vector2.ZERO)
        ci.draw_set_transform_matrix(Transform2D.IDENTITY)
    if show_level and it["t"] == "i":
        var font := ThemeDB.fallback_font
        var fs := maxi(10, int(rect.size.y * 0.2))
        var txt := str(int(it["lv"]))
        var pos := rect.end - Vector2(font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + rect.size.x * 0.06, rect.size.y * 0.06)
        ci.draw_string_outline(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(2, fs / 4), Color.html("#0a1b26"))
        ci.draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.html("#f4ecdc"))


static func draw_face(ci: CanvasItem, rect: Rect2, who: String) -> void:
    var tex := texture("char_" + who)
    var p: Dictionary = Data.PEOPLE[who]
    var r := minf(rect.size.x, rect.size.y) / 2.0
    ci.draw_circle(rect.get_center(), r, Color.html(p["c"]))
    if tex != null:
        ci.draw_texture_rect(tex, fit(rect, tex.get_size()), false)
        return
    var font := ThemeDB.fallback_font
    var fs := int(r * 1.1)
    var letter := str(p["n"]).substr(0, 1)
    var w := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
    ci.draw_string(font, rect.get_center() + Vector2(-w / 2.0, fs * 0.36), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)


# --- primitives ---

static func ellipse(c: Vector2, rx: float, ry: float, rot := 0.0, pivot = null, steps := 28) -> PackedVector2Array:
    var pts := PackedVector2Array()
    var pv: Vector2 = c if pivot == null else pivot
    for i in range(steps):
        var t := TAU * i / steps
        var p := c + Vector2(cos(t) * rx, sin(t) * ry)
        pts.append(pv + (p - pv).rotated(rot))
    return pts


static func cubic(pts: PackedVector2Array, p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, steps := 12) -> void:
    for i in range(1, steps + 1):
        var t := float(i) / steps
        var u := 1.0 - t
        pts.append(p0 * u * u * u + p1 * 3 * u * u * t + p2 * 3 * u * t * t + p3 * t * t * t)


static func closed(ci: CanvasItem, pts: PackedVector2Array, fill: Color, stroke: Color, width: float) -> void:
    ci.draw_colored_polygon(pts, fill)
    var line := pts.duplicate()
    line.append(pts[0])
    ci.draw_polyline(line, stroke, width, true)


static func round_rect(ci: CanvasItem, r: Rect2, radius: float, fill: Color, border := Color(0, 0, 0, 0), bw := 0.0) -> void:
    var sb := StyleBoxFlat.new()
    sb.bg_color = fill
    sb.set_corner_radius_all(int(radius))
    if bw > 0.0:
        sb.border_color = border
        sb.set_border_width_all(int(ceil(bw)))
    sb.anti_aliasing = true
    ci.draw_style_box(sb, r)


# --- objets ---

static func glyph(ci: CanvasItem, c: String, lv: int, s: float, o: Vector2) -> void:
    var k: Dictionary = Data.CH[c]
    var hue := Color.html(k["hue"])
    var ink := Color.html(k["ink"])
    var hi := Color.html(k["hi"])
    if c == "tool":
        var t := lv + 4
        var pts := PackedVector2Array()
        for i in range(t * 4):
            var a := i * TAU / (t * 4)
            var r := s if i % 4 < 2 else s * 0.78
            pts.append(o + Vector2(cos(a), sin(a)) * r)
        closed(ci, pts, hue, ink, 2.5)
        ci.draw_circle(o, s * 0.34, ink)
        ci.draw_circle(o, s * 0.16, hi)
        if lv >= 6:
            var rr := s * 0.55
            var n := maxi(6, int(TAU * rr / 7.0))
            for j in range(n):
                var a0 := TAU * j / n
                ci.draw_arc(o, rr, a0, a0 + TAU / n * 3.0 / 7.0, 4, hi, 2.0, true)
    elif c == "garden":
        var p := lv + 2
        if lv >= 4:
            for i in range(2):
                var cx := s * 0.55 if i == 1 else -s * 0.55
                var rot := deg_to_rad(-30.0 if i == 1 else 30.0)
                ci.draw_colored_polygon(ellipse(o + Vector2(cx, s * 0.55), s * 0.42, s * 0.2, rot), Color.html("#3f7d4c"))
        var petal := hue if lv % 2 == 1 else Color.html("#b9a3e3")
        for i in range(p):
            var pts := ellipse(o + Vector2(0, -s * 0.52), s * 0.3, s * 0.5, deg_to_rad(360.0 / p * i), o)
            closed(ci, pts, petal, ink, 2.0)
        ci.draw_circle(o, s * 0.3, Color.html("#f2c14e"))
        ci.draw_arc(o, s * 0.3, 0, TAU, 24, Color.html("#8a5a00"), 2.0, true)
    else:
        var rays := lv * 2
        for i in range(rays):
            var a := i * TAU / rays
            var d := Vector2(cos(a), sin(a))
            ci.draw_line(o + d * s * 0.62, o + d * s, hue, 3.0, true)
        var flame := PackedVector2Array([o + Vector2(0, -s * 0.62)])
        cubic(flame, o + Vector2(0, -s * 0.62), o + Vector2(s * 0.45, -s * 0.1), o + Vector2(s * 0.42, s * 0.5), o + Vector2(0, s * 0.5))
        cubic(flame, o + Vector2(0, s * 0.5), o + Vector2(-s * 0.42, s * 0.5), o + Vector2(-s * 0.45, -s * 0.1), o + Vector2(0, -s * 0.62))
        flame.remove_at(flame.size() - 1)
        closed(ci, flame, hue, ink, 2.5)
        var core := PackedVector2Array([o + Vector2(0, -s * 0.15)])
        cubic(core, o + Vector2(0, -s * 0.15), o + Vector2(s * 0.2, s * 0.1), o + Vector2(s * 0.18, s * 0.36), o + Vector2(0, s * 0.36))
        cubic(core, o + Vector2(0, s * 0.36), o + Vector2(-s * 0.18, s * 0.36), o + Vector2(-s * 0.2, s * 0.1), o + Vector2(0, -s * 0.15))
        core.remove_at(core.size() - 1)
        ci.draw_colored_polygon(core, hi)


static func _generator(ci: CanvasItem, c: String) -> void:
    var k: Dictionary = Data.CH[c]
    round_rect(ci, Rect2(-40, -36, 80, 76), 14, Color.html(k["ink"]))
    round_rect(ci, Rect2(-36, -40, 72, 72), 12, Color.html("#6b4a2f"), Color.html("#3a2614"), 3)
    ci.draw_line(Vector2(-36, -14), Vector2(36, -14), Color.html("#3a2614"), 3)
    glyph(ci, c, 1, 18, Vector2(0, 8))
    ci.draw_circle(Vector2(30, -32), 11, Color.html("#f2b84b"))
    ci.draw_arc(Vector2(30, -32), 11, 0, TAU, 24, Color.html("#3a2300"), 2, true)
    ci.draw_line(Vector2(30, -38), Vector2(30, -26), Color.html("#3a2300"), 3)
    ci.draw_line(Vector2(24, -32), Vector2(36, -32), Color.html("#3a2300"), 3)
