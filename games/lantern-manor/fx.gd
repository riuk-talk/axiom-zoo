extends Control
# Couche d'effets au-dessus de tout : étincelles, anneaux, pièces et étoiles qui volent vers les compteurs.

const Art := preload("res://games/lantern-manor/art.gd")

var parts: Array = []    # {p, v, life, max, col, size, star}
var rings: Array = []    # {p, t, col}
var flyers: Array = []   # {from, to, t, delay, kind, done}
var parades: Array = []  # {y, t, kind} : lion ou dragon de fête qui traverse l'écran
var crackers: Array = [] # {p, t} : pétards qui claquent


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    set_anchors_preset(Control.PRESET_FULL_RECT)


func burst(at: Vector2, col: Color, n := 14, speed := 260.0) -> void:
    for i in range(n):
        var a := randf() * TAU
        var s := speed * (0.4 + randf() * 0.8)
        var life := 0.45 + randf() * 0.35
        parts.append({"p": at, "v": Vector2(cos(a), sin(a)) * s, "life": life, "max": life,
            "col": col.lerp(Color.WHITE, randf() * 0.5), "size": 4.0 + randf() * 5.0, "star": randf() < 0.4})
    rings.append({"p": at, "t": 0.0, "col": col})


# Fête du Nouvel An : pétards rouges et or, confettis, et un lion ou un dragon qui traverse.
func celebrate(at: Vector2, kind: String) -> void:
    for i in range(6):
        crackers.append({"p": at + Vector2(randf_range(-90, 90), randf_range(-50, 30)), "t": -i * 0.09})
    for i in range(26):
        var a := -PI / 2 + randf_range(-1.2, 1.2)
        var sp := randf_range(260, 520)
        var life := 0.9 + randf() * 0.6
        parts.append({"p": at, "v": Vector2(cos(a), sin(a)) * sp, "life": life, "max": life,
            "col": [Color("#d8322b"), Color("#f5cf6a"), Color("#ff8a3d"), Color("#ffffff")][i % 4], "size": 4.0 + randf() * 4.0, "star": i % 3 == 0})
    parades.append({"y": at.y + 40.0, "t": 0.0, "kind": kind})


func fly(from: Vector2, to: Vector2, kind: String, count: int, on_each: Callable) -> void:
    for i in range(mini(count, 8)):
        flyers.append({"from": from + Vector2(randf_range(-24, 24), randf_range(-16, 16)), "to": to,
            "t": 0.0, "delay": i * 0.07, "kind": kind, "cb": on_each})


func _process(delta: float) -> void:
    if parts.is_empty() and rings.is_empty() and flyers.is_empty() and parades.is_empty() and crackers.is_empty():
        return
    for pr in parades:
        pr["t"] += delta / 1.8
    parades = parades.filter(func(pr): return pr["t"] < 1.0)
    for c in crackers:
        var was: float = c["t"]
        c["t"] += delta / 0.45
        if was < 0.0 and c["t"] >= 0.0:
            burst(c["p"], Color("#f5cf6a") if randf() < 0.5 else Color("#d8322b"), 9, 220.0)
    crackers = crackers.filter(func(c): return c["t"] < 1.0)
    for p in parts:
        p["life"] -= delta
        p["v"] *= 0.92
        p["v"].y += 300.0 * delta
        p["p"] += p["v"] * delta
    parts = parts.filter(func(p): return p["life"] > 0.0)
    for r in rings:
        r["t"] += delta / 0.4
    rings = rings.filter(func(r): return r["t"] < 1.0)
    for f in flyers:
        if f["delay"] > 0.0:
            f["delay"] -= delta
            continue
        f["t"] += delta / 0.6
        if f["t"] >= 1.0 and not f.has("arrived"):
            f["arrived"] = true
            f["cb"].call()
    flyers = flyers.filter(func(f): return not f.has("arrived"))
    queue_redraw()


func _draw_parade(pr: Dictionary) -> void:
    var t: float = pr["t"]
    var w := size.x
    var x := lerpf(-160.0, w + 160.0, t)
    var y: float = pr["y"] + sin(t * 18.0) * 10.0
    var tex := Art.texture("fete_" + pr["kind"])
    if tex != null:
        var h := 110.0 if pr["kind"] == "dragon" else 150.0
        var ww := h * tex.get_width() / float(tex.get_height())
        draw_set_transform(Vector2(x, y), sin(t * 22.0) * 0.08, Vector2.ONE)
        draw_texture_rect(tex, Rect2(-ww / 2.0, -h / 2.0, ww, h), false)
        draw_set_transform(Vector2.ZERO)
        return
    # dragon de secours : un corps ondulant d'anneaux rouges et or, tête en avant
    var n := 12 if pr["kind"] == "dragon" else 3
    for i in range(n, -1, -1):
        var q := Vector2(x - i * 22.0, y + sin(t * 14.0 - i * 0.7) * 18.0)
        var r := 22.0 - i * 0.8 if i > 0 else 30.0
        draw_circle(q, r + 3, Color("#7a1010"))
        draw_circle(q, r, Color("#d8322b") if i % 2 == 0 else Color("#f5cf6a"))
        if i == 0:
            draw_circle(q + Vector2(10, -10), 6, Color.WHITE)
            draw_circle(q + Vector2(12, -10), 3, Color.BLACK)
            draw_line(q + Vector2(14, 8), q + Vector2(36, 14), Color("#f5cf6a"), 3.0)
            draw_line(q + Vector2(-6, -24), q + Vector2(-16, -42), Color("#f5cf6a"), 3.0)


func _draw() -> void:
    for pr in parades:
        _draw_parade(pr)
    for r in rings:
        var t: float = r["t"]
        draw_arc(r["p"], 20.0 + 70.0 * t, 0, TAU, 40, Color(r["col"], 1.0 - t), 6.0 * (1.0 - t) + 1.0, true)
    for p in parts:
        var a: float = p["life"] / p["max"]
        var c: Color = Color(p["col"], a)
        var s: float = p["size"] * (0.5 + a * 0.5)
        if p["star"]:
            var q: Vector2 = p["p"]
            draw_colored_polygon(PackedVector2Array([q + Vector2(0, -s * 1.6), q + Vector2(s * 0.4, -s * 0.4), q + Vector2(s * 1.6, 0), q + Vector2(s * 0.4, s * 0.4),
                q + Vector2(0, s * 1.6), q + Vector2(-s * 0.4, s * 0.4), q + Vector2(-s * 1.6, 0), q + Vector2(-s * 0.4, -s * 0.4)]), c)
        else:
            draw_circle(p["p"], s, c)
    for f in flyers:
        if f["delay"] > 0.0:
            continue
        var t: float = ease(f["t"], 0.5)
        var mid: Vector2 = (f["from"] + f["to"]) / 2.0 + Vector2(0, -120)
        var q: Vector2 = f["from"].lerp(mid, t).lerp(mid.lerp(f["to"], t), t)
        var s := 14.0 + 6.0 * sin(t * PI)
        if f["kind"] == "star":
            var pts := PackedVector2Array()
            for i in range(10):
                var a := -PI / 2 + TAU * i / 10.0
                pts.append(q + Vector2(cos(a), sin(a)) * (s if i % 2 == 0 else s * 0.45))
            draw_colored_polygon(pts, Color("#f2b84b"))
            pts.append(pts[0])
            draw_polyline(pts, Color("#8a5a00"), 2.0, true)
        else:
            draw_circle(q, s * 0.8, Color("#8a5a20"))
            draw_circle(q, s * 0.65, Color("#e39a52"))
            draw_circle(q + Vector2(-3, -3), s * 0.2, Color(1, 1, 1, 0.6))
