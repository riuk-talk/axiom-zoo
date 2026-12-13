# Dessin du zoo.
# Une image games/zoo/assets/<clé>.png remplace le dessin vectoriel de la même clé :
# objets et enclos = vue isométrique, posés par le bas sur leur emprise ; animaux = de profil.
# Repère : p = centre de l'emprise au sol (écran), k = zoom (1 case = 64k × 32k pixels).

const ASSETS := "res://games/zoo/assets/"
const Data := preload("res://games/zoo/data.gd")
const OUT := Color(0.18, 0.13, 0.1)

static var _cache := {}


static func texture(key: String) -> Texture2D:
    if _cache.has(key):
        return _cache[key]
    var path := ASSETS + key + ".png"
    var t: Texture2D = load(path) if ResourceLoader.exists(path) else null
    _cache[key] = t
    return t


# Pose une image debout sur l'emprise : largeur = emprise, bas de l'image = pointe sud.
static func draw_sprite(ci: CanvasItem, tex: Texture2D, p: Vector2, size: int, k: float, mod := Color.WHITE, widen := 1.0) -> void:
    var w := 64.0 * k * size * widen
    var h := w * tex.get_height() / float(tex.get_width())
    var bottom := p.y + 16.0 * k * size + 2.0 * k
    ci.draw_texture_rect(tex, Rect2(p.x - w / 2.0, bottom - h, w, h), false, mod)


static func diamond(p: Vector2, k: float, size := 1.0) -> PackedVector2Array:
    var hw := 32.0 * k * size
    var hh := 16.0 * k * size
    return PackedVector2Array([p + Vector2(0, -hh), p + Vector2(hw, 0), p + Vector2(0, hh), p + Vector2(-hw, 0)])


static func hash2(c: Vector2i) -> float:
    var h := sin(float(c.x) * 12.9898 + float(c.y) * 78.233) * 43758.5453
    return h - floor(h)


# ---------- sol ----------

static func draw_grass(ci: CanvasItem, p: Vector2, k: float, c: Vector2i, owned: bool) -> void:
    var v := hash2(c)
    var base := Color(0.47, 0.72, 0.36).lerp(Color(0.42, 0.67, 0.3), v)
    if not owned:
        base = base.darkened(0.32)
    ci.draw_colored_polygon(diamond(p, k), base)
    if v > 0.72 and owned:
        for i in range(3):
            var o := Vector2((hash2(c + Vector2i(i, 7)) - 0.5) * 30.0, (hash2(c + Vector2i(7, i)) - 0.5) * 12.0) * k
            ci.draw_line(p + o, p + o + Vector2(-1.5, -4) * k, base.darkened(0.25), 1.2 * k)
            ci.draw_line(p + o, p + o + Vector2(1.5, -4) * k, base.darkened(0.25), 1.2 * k)


# Sol texturé : la texture carrée est projetée sur le losange (coordonnées de grille → UV).
static func textured(ci: CanvasItem, pts: PackedVector2Array, grid: PackedVector2Array, key: String, per: float, mod := Color.WHITE) -> bool:
    var tex := texture(key)
    if tex == null:
        return false
    var uvs := PackedVector2Array()
    for g in grid:
        uvs.append(g / per)
    ci.draw_polygon(pts, PackedColorArray([mod, mod, mod, mod]), uvs, tex)
    return true


static func cell_grid(c: Vector2, n := 1.0) -> PackedVector2Array:
    # coins du losange (haut, droite, bas, gauche) en coordonnées de grille
    return PackedVector2Array([c + Vector2(-0.5, -0.5), c + Vector2(n - 0.5, -0.5), c + Vector2(n - 0.5, n - 0.5), c + Vector2(-0.5, n - 0.5)])


static func draw_path(ci: CanvasItem, p: Vector2, k: float, links: Array, c := Vector2i.ZERO) -> void:
    # links : [nord-est, sud-est, sud-ouest, nord-ouest] = voisin allée
    var pts := diamond(p, k, 1.0)
    var edge := Color(0.62, 0.5, 0.34)
    if textured(ci, pts, cell_grid(Vector2(c)), "ground_path", 2.0):
        for i in range(4):
            if not links[i]:
                ci.draw_line(pts[i], pts[(i + 1) % 4], Color(0.45, 0.33, 0.2, 0.75), 2.5 * k)
        return
    var stone := Color(0.9, 0.83, 0.68)
    ci.draw_colored_polygon(diamond(p, k, 0.98), stone)
    pts = diamond(p, k, 0.98)
    for i in range(4):
        if not links[i]:
            ci.draw_line(pts[i], pts[(i + 1) % 4], edge, 2.0 * k)
    for i in range(2):
        var o := Vector2((hash2(Vector2i(int(p.x), i)) - 0.5) * 26.0, (hash2(Vector2i(i, int(p.y))) - 0.5) * 10.0) * k
        ci.draw_circle(p + o, 1.6 * k, edge)


static func draw_forest_edge(ci: CanvasItem, p: Vector2, k: float, c: Vector2i) -> void:
    var v := hash2(c * 3)
    if v < 0.45:
        return
    # érables rouges (edge_3) plus rares : une touche de couleur, pas un mur rouge
    var pick := hash2(c * 11)
    var tex := texture("edge_%d" % (1 if pick < 0.5 else (2 if pick < 0.86 else 3)))
    if tex != null:
        var w := 64.0 * k * (1.25 + 0.5 * hash2(c * 5))
        var h := w * tex.get_height() / float(tex.get_width())
        var shade := 0.78 + 0.16 * hash2(c * 7)
        ci.draw_texture_rect(tex, Rect2(p.x - w / 2.0, p.y + 10.0 * k - h, w, h), false, Color(shade, shade, shade))
        return
    var s := 0.7 + v * 0.5
    ci.draw_circle(p + Vector2(0, -14) * k * s, 13.0 * k * s, Color(0.17, 0.36, 0.2))
    ci.draw_circle(p + Vector2(-4, -20) * k * s, 9.0 * k * s, Color(0.22, 0.44, 0.24))


# ---------- enclos ----------

static func draw_enclosure(ci: CanvasItem, p: Vector2, k: float, biome: String, size: int) -> void:
    var tex := texture("enc_" + biome)
    if tex != null:
        draw_sprite(ci, tex, p, size, k, Color.WHITE, 1.04)
        return
    var b: Dictionary = Data.BIOMES[biome]
    var pts := diamond(p, k, size)
    if not textured(ci, pts, cell_grid(Vector2(0.5, 0.5), size), "ground_" + biome, 2.2):
        ci.draw_colored_polygon(pts, b["ground"])
    # décor intérieur : accessoires peints s'ils existent, sinon dessin
    var r := 32.0 * k * size
    _draw_fence(ci, pts, k, size, [3, 0])
    if not _draw_props(ci, p, k, biome, size):
        _draw_inner(ci, p, k, biome, r)
    _draw_fence(ci, pts, k, size, [1, 2])


const PROPS := {
    "jungle": [["prop_banyan", Vector2(-0.45, -0.2), 1.4], ["prop_fern", Vector2(0.05, -0.42), 0.9], ["prop_rock", Vector2(0.42, -0.1), 0.8]],
    "bamboo": [["prop_bamboo", Vector2(-0.5, -0.12), 1.3], ["prop_bamboo", Vector2(0.0, -0.42), 1.2], ["prop_rock", Vector2(0.45, -0.05), 0.7]],
    "lotus": [["prop_pond", Vector2(0.1, -0.02), 1.65], ["prop_reeds", Vector2(-0.5, -0.1), 0.9]],
    "snow": [["prop_onsen", Vector2(-0.1, -0.02), 1.5], ["prop_snow_pine", Vector2(0.42, -0.15), 1.1]],
}


static func _draw_props(ci: CanvasItem, p: Vector2, k: float, biome: String, size: int) -> bool:
    var list: Array = PROPS.get(biome, [])
    var any := false
    for pr in list:
        var tex := texture(pr[0])
        if tex == null:
            continue
        any = true
        var w: float = 64.0 * k * pr[2]
        var h := w * tex.get_height() / float(tex.get_width())
        var at: Vector2 = p + pr[1] * 32.0 * k * size
        var flat: bool = pr[0] in ["prop_pond", "prop_pool", "prop_onsen"]
        var y0 := at.y - h / 2.0 if flat else at.y - h + 4.0 * k
        ci.draw_texture_rect(tex, Rect2(at.x - w / 2.0, y0, w, h), false)
    return any


static func _draw_inner(ci: CanvasItem, p: Vector2, k: float, biome: String, r: float) -> void:
    match biome:
        "lotus":
            var pond := PackedVector2Array()
            for i in range(20):
                var a := TAU * i / 20.0
                pond.append(p + Vector2(cos(a) * r * 0.42 + r * 0.12, sin(a) * r * 0.2 + r * 0.04))
            ci.draw_colored_polygon(pond, Color(0.35, 0.62, 0.82))
            for i in range(5):
                var o := Vector2(-0.45 + i * 0.12, -0.12 + (i % 2) * 0.1) * r
                ci.draw_line(p + o, p + o + Vector2(0, -10) * k, Color(0.3, 0.5, 0.25), 2.0 * k)
        "snow":
            var pool := PackedVector2Array()
            for i in range(18):
                var a := TAU * i / 18.0
                pool.append(p + Vector2(cos(a) * r * 0.3 - r * 0.15, sin(a) * r * 0.15 + r * 0.08))
            ci.draw_colored_polygon(pool, Color(0.3, 0.6, 0.85))
            ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0.2, -0.05) * r, p + Vector2(0.45, -0.25) * r, p + Vector2(0.6, -0.02) * r]), Color(0.97, 0.99, 1.0))
        "bamboo":
            for i in range(6):
                var x := -0.55 + i * 0.2
                var base := p + Vector2(x * r, -0.25 * r + absf(x) * 0.3 * r)
                ci.draw_line(base, base + Vector2(0, -26) * k, Color(0.45, 0.65, 0.25), 3.0 * k)
                ci.draw_circle(base + Vector2(3, -24) * k, 4.0 * k, Color(0.3, 0.55, 0.22))
        _:
            ci.draw_circle(p + Vector2(0.35, -0.12) * r, 6.0 * k, Color(0.6, 0.55, 0.5))
            ci.draw_line(p + Vector2(-0.4, -0.1) * r, p + Vector2(-0.4, -0.1) * r + Vector2(0, -24) * k, Color(0.45, 0.32, 0.2), 3.0 * k)
            ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-0.4, -0.1) * r + Vector2(-16, -24) * k, p + Vector2(-0.4, -0.1) * r + Vector2(16, -24) * k, p + Vector2(-0.4, -0.1) * r + Vector2(0, -32) * k]), Color(0.42, 0.55, 0.25))



# edges : côtés à tracer (0 = haut→droite, 1 = droite→bas, 2 = bas→gauche, 3 = gauche→haut)
static func _draw_fence(ci: CanvasItem, pts: PackedVector2Array, k: float, size: int, edges: Array) -> void:
    var post := Color(0.52, 0.35, 0.2)
    for i in edges:
        var a2: Vector2 = pts[i]
        var b2: Vector2 = pts[(i + 1) % 4]
        var n := size * 3
        for j in range(n + 1):
            var q := a2.lerp(b2, float(j) / n)
            ci.draw_line(q, q + Vector2(0, -9) * k, post, 2.2 * k)
        ci.draw_line(a2 + Vector2(0, -7) * k, b2 + Vector2(0, -7) * k, post.lightened(0.15), 1.6 * k)
        ci.draw_line(a2 + Vector2(0, -3) * k, b2 + Vector2(0, -3) * k, post.lightened(0.15), 1.6 * k)


# ---------- objets debout ----------

static func draw_item(ci: CanvasItem, key: String, p: Vector2, k: float, mod := Color.WHITE) -> void:
    var it: Dictionary = Data.ITEMS[key]
    var size: int = it["size"]
    var tex := texture(key)
    if tex != null:
        draw_sprite(ci, tex, p, size, k, mod)
        return
    var s := k * size
    match key:
        "cherry_tree":
            ci.draw_line(p, p + Vector2(0, -16) * k, Color(0.4, 0.26, 0.2) * mod, 4.0 * k)
            ci.draw_line(p + Vector2(0, -14) * k, p + Vector2(-8, -24) * k, Color(0.4, 0.26, 0.2) * mod, 2.5 * k)
            ci.draw_circle(p + Vector2(0, -26) * k, 13.0 * k, Color(0.98, 0.72, 0.82) * mod)
            ci.draw_circle(p + Vector2(-7, -31) * k, 8.0 * k, Color(1.0, 0.82, 0.88) * mod)
            ci.draw_circle(p + Vector2(7, -22) * k, 6.0 * k, Color(0.95, 0.62, 0.75) * mod)
        "bamboo_grove":
            for i in range(5):
                var bx := -10.0 + i * 5.0
                var top := -30.0 - (i % 3) * 6.0
                ci.draw_line(p + Vector2(bx, 2) * k, p + Vector2(bx, top) * k, Color(0.45, 0.68, 0.28) * mod, 3.0 * k)
                ci.draw_line(p + Vector2(bx, top + 4) * k, p + Vector2(bx + 7, top) * k, Color(0.3, 0.55, 0.22) * mod, 2.0 * k)
        "chrysanthemums":
            ci.draw_circle(p + Vector2(0, -4) * k, 9.0 * k, Color(0.3, 0.55, 0.25) * mod)
            for i in range(7):
                var a := TAU * i / 7.0
                ci.draw_circle(p + Vector2(cos(a) * 6, sin(a) * 3 - 6) * k, 2.4 * k, [Color(0.95, 0.4, 0.5), Color(1, 0.85, 0.3), Color(0.7, 0.5, 0.95)][i % 3] * mod)
        "bonsai":
            ci.draw_rect(Rect2(p + Vector2(-9, -5) * k, Vector2(18, 6) * k), Color(0.45, 0.32, 0.5) * mod)
            ci.draw_line(p + Vector2(0, -5) * k, p + Vector2(-4, -16) * k, Color(0.4, 0.28, 0.2) * mod, 3.0 * k)
            ci.draw_circle(p + Vector2(-6, -18) * k, 7.0 * k, Color(0.2, 0.45, 0.25) * mod)
            ci.draw_circle(p + Vector2(4, -14) * k, 5.0 * k, Color(0.25, 0.52, 0.28) * mod)
        "bamboo_bench":
            ci.draw_line(p + Vector2(-12, -6) * k, p + Vector2(12, -1) * k, Color(0.72, 0.68, 0.36) * mod, 4.0 * k)
            ci.draw_line(p + Vector2(-12, -12) * k, p + Vector2(12, -7) * k, Color(0.72, 0.68, 0.36) * mod, 3.0 * k)
            ci.draw_line(p + Vector2(-10, -5) * k, p + Vector2(-10, 1) * k, Color(0.3, 0.3, 0.3) * mod, 2.0 * k)
            ci.draw_line(p + Vector2(10, -1) * k, p + Vector2(10, 4) * k, Color(0.3, 0.3, 0.3) * mod, 2.0 * k)
        "stone_lantern":
            var st := Color(0.66, 0.66, 0.62) * mod
            ci.draw_rect(Rect2(p + Vector2(-3, -18) * k, Vector2(6, 18) * k), st)
            ci.draw_rect(Rect2(p + Vector2(-8, -28) * k, Vector2(16, 10) * k), st.lightened(0.1))
            ci.draw_rect(Rect2(p + Vector2(-4, -26) * k, Vector2(8, 6) * k), Color(1.0, 0.82, 0.45) * mod)
            ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-13, -28) * k, p + Vector2(13, -28) * k, p + Vector2(0, -38) * k]), st.darkened(0.1))
        "lion_statue":
            ci.draw_rect(Rect2(p + Vector2(-9, -10) * k, Vector2(18, 10) * k), Color(0.7, 0.7, 0.68) * mod)
            ci.draw_circle(p + Vector2(0, -20) * k, 9.0 * k, Color(0.75, 0.75, 0.73) * mod)
            ci.draw_circle(p + Vector2(7, -24) * k, 5.0 * k, Color(0.78, 0.78, 0.76) * mod)
            ci.draw_line(p + Vector2(11, -22) * k, p + Vector2(14, -12) * k, Color(0.7, 0.7, 0.68) * mod, 3.0 * k)
        "koi_pond":
            ci.draw_colored_polygon(diamond(p, k, 1.5), Color(0.6, 0.6, 0.58) * mod)
            ci.draw_colored_polygon(diamond(p, k, 1.2), Color(0.25, 0.55, 0.62) * mod)
            for i in range(3):
                var fx := Vector2(-14 + i * 14, -2 + (i % 2) * 6) * k
                ci.draw_circle(p + fx, 3.5 * k, [Color(1, 0.5, 0.2), Color(1, 1, 1), Color(0.95, 0.3, 0.2)][i] * mod)
            ci.draw_circle(p + Vector2(18, -8) * k, 5.0 * k, Color(0.3, 0.6, 0.3) * mod)
            ci.draw_circle(p + Vector2(18, -10) * k, 2.0 * k, Color(1, 0.75, 0.85) * mod)
        "pagoda":
            var red := Color(0.78, 0.2, 0.16) * mod
            var roof := Color(0.2, 0.32, 0.3) * mod
            for f in range(3):
                var y0 := -f * 22.0
                var w0 := 26.0 - f * 6.0
                ci.draw_rect(Rect2(p + Vector2(-w0 * 0.6, y0 - 16) * k, Vector2(w0 * 1.2, 16) * k), red)
                ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-w0 - 6, y0 - 14) * k, p + Vector2(w0 + 6, y0 - 14) * k, p + Vector2(w0 - 4, y0 - 24) * k, p + Vector2(-w0 + 4, y0 - 24) * k]), roof)
            ci.draw_line(p + Vector2(0, -68) * k, p + Vector2(0, -80) * k, Color(0.9, 0.75, 0.3) * mod, 2.5 * k)
        _:
            if it["kind"] == "shop":
                _draw_shop(ci, key, p, s, mod)


static func _draw_shop(ci: CanvasItem, key: String, p: Vector2, s: float, mod: Color) -> void:
    var cols := {"bubble_tea": Color(0.95, 0.6, 0.72), "dumplings": Color(0.85, 0.25, 0.2), "lantern_shop": Color(0.95, 0.55, 0.15), "tea_house": Color(0.22, 0.4, 0.34)}
    var c: Color = cols.get(key, Color(0.8, 0.5, 0.3))
    var hw := 24.0 * s
    var h := 26.0 * s
    var wall := Color(0.98, 0.94, 0.86) * mod
    ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-hw, -2 * s), p + Vector2(0, 10 * s), p + Vector2(0, 10 * s - h), p + Vector2(-hw, -2 * s - h)]), wall.darkened(0.08))
    ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, 10 * s), p + Vector2(hw, -2 * s), p + Vector2(hw, -2 * s - h), p + Vector2(0, 10 * s - h)]), wall)
    var top := p + Vector2(0, -h - 2 * s)
    ci.draw_colored_polygon(PackedVector2Array([top + Vector2(-hw - 4 * s, 0), top + Vector2(0, 14 * s), top + Vector2(hw + 4 * s, 0), top + Vector2(0, -14 * s)]), c * mod)
    for i in range(4):
        var t := (i + 0.5) / 4.0
        ci.draw_line(top + Vector2(-hw - 4 * s, 0).lerp(Vector2(0, 14 * s), t), top + Vector2(0, -14 * s).lerp(Vector2(hw + 4 * s, 0), t), Color(1, 1, 1, 0.7) * mod, 3.0 * s)
    ci.draw_rect(Rect2(p + Vector2(4, -14) * s, Vector2(14, 10) * s), c.darkened(0.3) * mod)


# ---------- animaux et visiteurs ----------

# p = point au sol sous l'animal ; face = 1 vers la droite, -1 vers la gauche ; t = temps (marche)
static func draw_animal(ci: CanvasItem, sp: String, p: Vector2, k: float, face: float, t: float, baby: bool, moving: bool) -> void:
    var d: Dictionary = Data.SPECIES[sp]
    var s: float = k * d["size"] * (0.6 if baby else 1.0)
    ci.draw_set_transform(p, 0.0, Vector2(face, 1.0))
    var tex := texture("animal_" + sp)
    var bob := sin(t * 10.0) * 1.2 * s if moving else 0.0
    if tex == null:
        _shadow(ci, s)
    if tex != null:
        var h := 40.0 * s
        var w := h * tex.get_width() / float(tex.get_height())
        ci.draw_texture_rect(tex, Rect2(-w / 2.0, -h + bob, w, h), false)
        ci.draw_set_transform(Vector2.ZERO)
        return
    var body: Color = d["body"]
    var mark: Color = d["mark"]
    var leg := sin(t * 10.0) * 3.0 * s if moving else 0.0
    match sp:
        "peacock":
            for i in range(7):
                var a := PI * (1.05 + i * 0.15)
                var tip := Vector2(-6 * s, -16 * s + bob) + Vector2(cos(a), sin(a)) * 20.0 * s
                ci.draw_line(Vector2(-6 * s, -14 * s + bob), tip, mark, 4.0 * s)
                ci.draw_circle(tip, 3.0 * s, Color(0.95, 0.8, 0.2))
                ci.draw_circle(tip, 1.4 * s, body)
            ci.draw_line(Vector2(-2 * s, 0), Vector2(-1 * s, -8 * s), Color(0.5, 0.45, 0.4), 1.5 * s)
            ci.draw_line(Vector2(3 * s, 0), Vector2(2 * s + leg, -8 * s), Color(0.5, 0.45, 0.4), 1.5 * s)
            ci.draw_circle(Vector2(0, -13 * s + bob), 7.0 * s, body)
            ci.draw_line(Vector2(3 * s, -16 * s + bob), Vector2(6 * s, -26 * s + bob), body, 3.5 * s)
            ci.draw_circle(Vector2(7 * s, -27 * s + bob), 3.5 * s, body)
            ci.draw_line(Vector2(7 * s, -30 * s + bob), Vector2(7 * s, -34 * s + bob), mark, 1.2 * s)
            ci.draw_circle(Vector2(8 * s, -28 * s + bob), 0.9 * s, Color.WHITE)
        "crane":
            ci.draw_line(Vector2(0, 0), Vector2(0, -16 * s), mark, 1.5 * s)
            ci.draw_line(Vector2(2 * s, -8 * s), Vector2(-2 * s + leg, -16 * s), mark, 1.5 * s)
            ci.draw_circle(Vector2(0, -20 * s + bob), 7.0 * s, body)
            ci.draw_line(Vector2(4 * s, -22 * s + bob), Vector2(6 * s, -36 * s + bob), body, 3.0 * s)
            ci.draw_circle(Vector2(7 * s, -37 * s + bob), 3.5 * s, body)
            ci.draw_line(Vector2(9 * s, -37 * s + bob), Vector2(12 * s, -33 * s + bob), Color(0.5, 0.45, 0.3), 2.0 * s)
            ci.draw_circle(Vector2(7 * s, -40 * s + bob), 1.8 * s, Color(0.85, 0.12, 0.12))
            ci.draw_line(Vector2(5 * s, -26 * s + bob), Vector2(6 * s, -33 * s + bob), mark, 2.0 * s)
            ci.draw_arc(Vector2(-4 * s, -19 * s + bob), 6.0 * s, PI * 0.6, PI * 1.3, 8, mark, 2.5 * s)
        _:
            var long := false
            for lx in [-7.0, 7.0]:
                ci.draw_line(Vector2(lx * s, -8 * s), Vector2(lx * s + (leg if lx < 0 else -leg), 0), body.darkened(0.2), 3.0 * s)
            ci.draw_set_transform(p + Vector2(0, bob), 0.0, Vector2(face, 1.0))
            var body_pts := PackedVector2Array()
            for i in range(16):
                var a := TAU * i / 16.0
                body_pts.append(Vector2(cos(a) * 12.0 * s, sin(a) * 7.0 * s - 13.0 * s))
            ci.draw_colored_polygon(body_pts, body)
            var head := Vector2(13, -20) * s
            if long:
                ci.draw_line(Vector2(8, -16) * s, Vector2(14, -38) * s, body, 5.0 * s)
                head = Vector2(16, -40) * s
            ci.draw_circle(head, 6.0 * s, body)
            ci.draw_circle(head + Vector2(3, -1) * s, 1.2 * s, Color(0.1, 0.08, 0.06))
            match sp:
                "tiger":
                    for i in range(4):
                        ci.draw_line(Vector2(-8 + i * 5, -19) * s, Vector2(-6 + i * 5, -10) * s, mark, 1.8 * s)
                    ci.draw_line(head + Vector2(-3, -4) * s, head + Vector2(-1, -1) * s, mark, 1.2 * s)
                "snow_leopard", "red_panda":
                    for i in range(4):
                        ci.draw_circle(Vector2(-7 + i * 5, -14 + (i % 2) * 3) * s, 2.0 * s, mark)
                    ci.draw_arc(Vector2(-14, -10) * s, 6.0 * s, PI * 0.4, PI * 1.5, 10, body, 3.0 * s)
                "elephant":
                    ci.draw_circle(head + Vector2(-4, 0) * s, 6.0 * s, mark)
                    ci.draw_line(head + Vector2(5, 1) * s, head + Vector2(7, 14) * s, body, 3.5 * s)
                "yak", "buffalo":
                    ci.draw_arc(head + Vector2(-1, -5) * s, 5.0 * s, PI * 1.0, PI * 1.9, 8, mark, 2.0 * s)
                    if sp == "yak":
                        for i in range(5):
                            ci.draw_line(Vector2(-10 + i * 5, -9) * s, Vector2(-10 + i * 5, -4) * s, body.darkened(0.25), 2.0 * s)
                "panda":
                    if sp == "panda":
                        ci.draw_circle(head + Vector2(-3, -5) * s, 2.5 * s, mark)
                        ci.draw_circle(head + Vector2(3, -1) * s, 2.0 * s, mark)
                        for lx in [-7.0, 7.0]:
                            ci.draw_line(Vector2(lx * s, -9 * s), Vector2(lx * s, -1 * s), mark, 3.5 * s)
                    ci.draw_circle(head + Vector2(-3, -5) * s, 2.0 * s, mark)
                "gibbon", "macaque":
                    ci.draw_circle(head + Vector2(1, 1) * s, 3.5 * s, mark)
                    ci.draw_arc(Vector2(-12, -14) * s, 6.0 * s, PI * 0.5, PI * 1.6, 10, body, 2.0 * s)
                "otter":
                    ci.draw_circle(head + Vector2(3, 1) * s, 2.5 * s, mark)
    ci.draw_set_transform(Vector2.ZERO)


static func _shadow(ci: CanvasItem, s: float) -> void:
    var pts := PackedVector2Array()
    for i in range(12):
        var a := TAU * i / 12.0
        pts.append(Vector2(cos(a) * 11.0 * s, sin(a) * 4.0 * s))
    ci.draw_colored_polygon(pts, Color(0, 0, 0, 0.18))


static func draw_visitor(ci: CanvasItem, p: Vector2, k: float, shirt: Color, t: float, face: float, kind := -1) -> void:
    var bob := absf(sin(t * 9.0)) * 1.5 * k
    var tex := texture("visitor_%d" % kind) if kind >= 0 else null
    if tex != null:
        var h := 30.0 * k
        var w := h * tex.get_width() / float(tex.get_height())
        ci.draw_colored_polygon(_ellipse(p, 7.0 * k, 2.6 * k), Color(0, 0, 0, 0.18 * shirt.a))
        ci.draw_set_transform(p, sin(t * 9.0) * 0.05, Vector2(face, 1.0))
        ci.draw_texture_rect(tex, Rect2(-w / 2.0, -h - bob, w, h), false, Color(1, 1, 1, shirt.a))
        ci.draw_set_transform(Vector2.ZERO)
        return
    var leg := sin(t * 9.0) * 3.0 * k
    ci.draw_line(p + Vector2(-2 * k, -7 * k), p + Vector2(-2 * k + leg, 0), Color(0.25, 0.25, 0.35), 2.2 * k)
    ci.draw_line(p + Vector2(2 * k, -7 * k), p + Vector2(2 * k - leg, 0), Color(0.25, 0.25, 0.35), 2.2 * k)
    ci.draw_rect(Rect2(p + Vector2(-4, -16) * k - Vector2(0, bob), Vector2(8, 10) * k), shirt)
    ci.draw_circle(p + Vector2(0, -20) * k - Vector2(0, bob), 4.0 * k, Color(0.96, 0.8, 0.66))
    ci.draw_arc(p + Vector2(0, -21) * k - Vector2(0, bob), 4.0 * k, PI, TAU, 8, Color(0.35, 0.22, 0.12), 2.0 * k)


static func _ellipse(c: Vector2, rx: float, ry: float) -> PackedVector2Array:
    var pts := PackedVector2Array()
    for i in range(12):
        var a := TAU * i / 12.0
        pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
    return pts


static func draw_gate(ci: CanvasItem, p: Vector2, k: float) -> void:
    var sign := texture("gate_sign")
    if sign != null:
        var w := 64.0 * k * 2.3
        var h := w * sign.get_height() / float(sign.get_width())
        var bottom := p.y + 34.0 * k
        ci.draw_texture_rect(sign, Rect2(p.x - w / 2.0, bottom - h, w, h), false)
        var font := ThemeDB.fallback_font
        var fs := int(15.0 * k)
        var ty := bottom - h * 0.5
        ci.draw_string_outline(font, Vector2(p.x - w * 0.3, ty), "AXIOM Zoo", HORIZONTAL_ALIGNMENT_CENTER, w * 0.6, fs, int(4 * k), Color(1, 0.96, 0.85))
        ci.draw_string(font, Vector2(p.x - w * 0.3, ty), "AXIOM Zoo", HORIZONTAL_ALIGNMENT_CENTER, w * 0.6, fs, Color(0.42, 0.24, 0.12))
        return
    var tex := texture("gate")
    if tex != null:
        draw_sprite(ci, tex, p, 2, k)
        return
    # torii vermillon
    var red := Color(0.84, 0.22, 0.14)
    for x in [-30, 30]:
        var y0 := 15 if x < 0 else -15
        ci.draw_line(p + Vector2(x, y0) * k, p + Vector2(x, y0 - 50) * k, red, 6.0 * k)
        ci.draw_line(p + Vector2(x, y0) * k, p + Vector2(x, y0 - 4) * k, Color(0.15, 0.12, 0.1), 7.0 * k)
    ci.draw_line(p + Vector2(-34, -24) * k, p + Vector2(34, -54) * k, red, 5.0 * k)
    ci.draw_line(p + Vector2(-42, -36) * k, p + Vector2(42, -72) * k, Color(0.15, 0.12, 0.1), 7.0 * k)
    ci.draw_line(p + Vector2(-40, -32) * k, p + Vector2(40, -68) * k, red, 6.0 * k)
