extends Control
# La carte isométrique du zoo : dessin, caméra (glisser, pincer, molette), toucher,
# promenade des visiteurs et des animaux. L'état du jeu vit dans zoo.gd (game).

const Art := preload("res://games/zoo/art.gd")
const Data := preload("res://games/zoo/data.gd")

signal tapped(cell: Vector2i)
signal painted(cell: Vector2i)

var game          # zoo.gd
var origin := Vector2.ZERO
var k := 1.0
var t := 0.0

# saisie
var _down := false
var _down_pos := Vector2.ZERO
var _moved := false
var _last_paint := Vector2i(-99, -99)
var _touches := {}
var _pinch_d := 0.0

# aperçu de pose
var ghost_item := ""          # clé d'objet en cours de pose
var ghost_cell := Vector2i(-1, -1)
var ghost_ok := false
var show_parcels := false

var visitors: Array = []
var motion := {}              # "id:i" → {pos, target, wait, face, moving}
var floaters: Array = []
var puffs: Array = []         # {p (cellule), t, c}      # {p (cellule float), text, color, t}
var spawn_t := 0.0


func _ready() -> void:
    clip_contents = true
    mouse_filter = Control.MOUSE_FILTER_STOP
    # les textures de sol se répètent et restent nettes en dézoom
    texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
    texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


# ---------- repères ----------

func cell_center(c: Vector2) -> Vector2:
    return origin + Vector2((c.x - c.y) * 32.0 * k, (c.x + c.y) * 16.0 * k)


func foot_center(cell: Vector2i, size: int) -> Vector2:
    return cell_center(Vector2(cell) + Vector2(size - 1, size - 1) / 2.0)


func cell_at(p: Vector2) -> Vector2i:
    var q := p - origin
    var a := q.x / (32.0 * k)
    var b := q.y / (16.0 * k)
    return Vector2i(roundi((a + b) / 2.0), roundi((b - a) / 2.0))


func center_on(c: Vector2) -> void:
    origin += size / 2.0 - cell_center(c)


func zoom_by(f: float, around: Vector2) -> void:
    var nk := clampf(k * f, 0.55, 2.4)
    origin = around - (around - origin) * (nk / k)
    k = nk


# ---------- saisie ----------

func _input(event: InputEvent) -> void:
    # deux doigts : pincer pour zoomer (le premier doigt arrive aussi en souris émulée)
    if event is InputEventScreenTouch:
        if event.pressed:
            _touches[event.index] = event.position
        else:
            _touches.erase(event.index)
        _pinch_d = _pinch_dist()
    elif event is InputEventScreenDrag and _touches.has(event.index):
        _touches[event.index] = event.position
        if _touches.size() >= 2:
            var d := _pinch_dist()
            if _pinch_d > 0.0 and d > 0.0:
                var keys := _touches.keys()
                zoom_by(d / _pinch_d, (_touches[keys[0]] + _touches[keys[1]]) / 2.0 - global_position)
            _pinch_d = d
            _moved = true


func _pinch_dist() -> float:
    if _touches.size() < 2:
        return 0.0
    var keys := _touches.keys()
    return (_touches[keys[0]] as Vector2).distance_to(_touches[keys[1]])


func _gui_input(event: InputEvent) -> void:
    if event is InputEventMouseButton:
        if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
            zoom_by(1.1, event.position)
            return
        if event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
            zoom_by(1.0 / 1.1, event.position)
            return
        if event.button_index != MOUSE_BUTTON_LEFT:
            return
        if event.pressed:
            _down = true
            _down_pos = event.position
            _moved = false
            _last_paint = Vector2i(-99, -99)
            if ghost_item == "path":
                _paint(event.position)
        else:
            _down = false
            if not _moved and _touches.size() <= 1:
                var c := cell_at(event.position)
                if ghost_item != "" and ghost_item != "path":
                    ghost_cell = c
                emit_signal("tapped", c)
    elif event is InputEventMouseMotion and _down:
        if _touches.size() >= 2:
            return
        if ghost_item == "path":
            _paint(event.position)
            return
        if event.position.distance_to(_down_pos) > 10.0:
            _moved = true
        if _moved:
            origin += event.relative
    elif event is InputEventMagnifyGesture:
        zoom_by(event.factor, event.position)


func _paint(p: Vector2) -> void:
    var c := cell_at(p)
    if c != _last_paint:
        _last_paint = c
        _moved = true
        emit_signal("painted", c)


# ---------- simulation ----------

func _process(delta: float) -> void:
    if not is_visible_in_tree() or game == null:
        return
    t += delta
    _step_visitors(delta)
    _step_animals(delta)
    for f in floaters:
        f["t"] += delta
    floaters = floaters.filter(func(f): return f["t"] < 1.6)
    for pf in puffs:
        pf["t"] += delta
    puffs = puffs.filter(func(pf): return pf["t"] < 0.7)
    queue_redraw()


# Petit nuage d'étincelles quand on pose ou accueille quelque chose.
func puff(cell: Vector2, color := Color(1, 0.97, 0.85)) -> void:
    puffs.append({"p": cell, "t": 0.0, "c": color})


func float_text(cell: Vector2, text: String, color := Color(1, 0.85, 0.3)) -> void:
    floaters.append({"p": cell, "text": text, "color": color, "t": 0.0})


func _step_visitors(delta: float) -> void:
    spawn_t -= delta
    var target: int = game.visitor_target()
    if spawn_t <= 0.0 and visitors.size() < target and game.is_path(Data.GATE):
        spawn_t = randf_range(1.2, 3.0)
        var shirts := [Color(0.9, 0.3, 0.3), Color(0.3, 0.55, 0.9), Color(0.95, 0.75, 0.2), Color(0.4, 0.75, 0.4), Color(0.75, 0.45, 0.85), Color(0.95, 0.55, 0.3)]
        visitors.append({"pos": Vector2(Data.GATE), "from": Data.GATE, "to": Data.GATE, "u": 1.0,
            "life": randi_range(20, 45), "shirt": shirts[randi() % shirts.size()], "face": 1.0, "emote": "", "et": 0.0, "fade": 1.0, "kind": randi() % 8})
        game.on_visitor_arrive()
    for v in visitors:
        v["et"] = maxf(0.0, v["et"] - delta)
        if v["life"] <= 0:
            v["fade"] -= delta * 1.5
            continue
        v["u"] += delta * 1.3
        if v["u"] >= 1.0:
            v["u"] = 0.0
            var here: Vector2i = v["to"]
            v["life"] -= 1
            var opts: Array = []
            for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
                if game.is_path(here + d) and here + d != v["from"]:
                    opts.append(here + d)
            if opts.is_empty() and game.is_path(v["from"]):
                opts.append(v["from"])
            v["from"] = here
            v["to"] = opts[randi() % opts.size()] if not opts.is_empty() else here
            var em: String = game.on_visitor_step(here)
            if em != "" and v["et"] <= 0.0:
                v["emote"] = em
                v["et"] = 1.6
        var a: Vector2 = Vector2(v["from"])
        var b: Vector2 = Vector2(v["to"])
        v["pos"] = a.lerp(b, v["u"])
        var sd := cell_center(b) - cell_center(a)
        if absf(sd.x) > 0.1:
            v["face"] = signf(sd.x)
    visitors = visitors.filter(func(v): return v["fade"] > 0.0)


func _step_animals(delta: float) -> void:
    for o in game.S["objects"]:
        if Data.ITEMS[o["item"]]["kind"] != "enclosure":
            continue
        var n: int = Data.ITEMS[o["item"]]["size"]
        var base := Vector2(o["cell"][0], o["cell"][1])
        for i in range(o["animals"].size()):
            var key := "%d:%d" % [o["id"], i]
            if not motion.has(key):
                var p0 := base + Vector2(randf_range(0.3, n - 1.3), randf_range(0.3, n - 1.3))
                motion[key] = {"pos": p0, "target": p0, "wait": randf_range(0.0, 3.0), "face": 1.0, "moving": false}
            var m: Dictionary = motion[key]
            m["wait"] -= delta
            var to: Vector2 = m["target"]
            var pos: Vector2 = m["pos"]
            if m["wait"] > 0.0:
                m["moving"] = false
                continue
            if pos.distance_to(to) < 0.05:
                m["target"] = base + Vector2(randf_range(0.0, n - 1.0), randf_range(0.0, n - 1.0))
                m["wait"] = randf_range(1.5, 5.0)
                continue
            var step := (to - pos).normalized() * delta * 0.55
            if step.length() > pos.distance_to(to):
                step = to - pos
            m["pos"] = pos + step
            m["moving"] = true
            var sd := cell_center(m["pos"]) - cell_center(pos)
            if absf(sd.x) > 0.01:
                m["face"] = signf(sd.x)


# ---------- dessin ----------

func _draw() -> void:
    if game == null:
        return
    draw_rect(Rect2(Vector2.ZERO, size), Color(0.16, 0.32, 0.2))
    var rect := Rect2(-Vector2(80, 120) * k, size + Vector2(160, 200) * k)
    # sol : une seule texture d'herbe pour toute la carte, assombrie hors du terrain acheté
    var mn := float(Data.MAP)
    var map_pts := PackedVector2Array([cell_center(Vector2(-0.5, -0.5)), cell_center(Vector2(mn - 0.5, -0.5)), cell_center(Vector2(mn - 0.5, mn - 0.5)), cell_center(Vector2(-0.5, mn - 0.5))])
    var grass_tex := Art.textured(self, map_pts, Art.cell_grid(Vector2.ZERO, mn), "ground_grass", 3.0)
    if grass_tex:
        for py in range(Data.MAP / Data.PARCEL):
            for px in range(Data.MAP / Data.PARCEL):
                var c0 := Vector2(px, py) * Data.PARCEL
                if not game.is_owned(Vector2i(c0)):
                    var g := Art.cell_grid(c0, Data.PARCEL)
                    var pp := PackedVector2Array()
                    for q in g:
                        pp.append(cell_center(q))
                    draw_colored_polygon(pp, Color(0.05, 0.16, 0.06, 0.45))
    for y in range(Data.MAP):
        for x in range(Data.MAP):
            var c := Vector2i(x, y)
            var p := cell_center(Vector2(c))
            if not rect.has_point(p):
                continue
            if not grass_tex:
                Art.draw_grass(self, p, k, c, game.is_owned(c))
            if c.x == Data.GATE.x and c.y > Data.GATE.y:
                # route d'accès qui sort de la carte, vers l'entrée
                Art.draw_path(self, p, k, [true, false, true, false], c)
            if game.is_path(c):
                Art.draw_path(self, p, k, [game.is_path(c + Vector2i(0, -1)), game.is_path(c + Vector2i(1, 0)), game.is_path(c + Vector2i(0, 1)), game.is_path(c + Vector2i(-1, 0))], c)
    # objets triés par profondeur
    var items: Array = []
    for o in game.S["objects"]:
        var it: Dictionary = Data.ITEMS[o["item"]]
        var cell := Vector2i(o["cell"][0], o["cell"][1])
        var n: int = it["size"]
        var p := foot_center(cell, n)
        if not rect.grow(64.0 * k * n).has_point(p):
            continue
        if it["kind"] == "enclosure":
            items.append([float(cell.x + cell.y) - 0.5, "enc", o, p])
            for i in range(o["animals"].size()):
                var m = motion.get("%d:%d" % [o["id"], i])
                if m != null:
                    items.append([m["pos"].x + m["pos"].y + 0.5, "animal", [o["animals"][i], m], cell_center(m["pos"])])
        else:
            items.append([float(cell.x + cell.y + 2 * (n - 1)) + 0.2, "obj", o, p])
    for y in range(Data.MAP):
        for x in range(Data.MAP):
            var c := Vector2i(x, y)
            if not game.is_owned(c) and not _clearing(c):
                var p := cell_center(Vector2(c))
                if rect.has_point(p):
                    items.append([float(x + y), "edge", c, p])
    items.append([float(Data.GATE.x + Data.GATE.y) + 1.5, "gate", null, cell_center(Vector2(Data.GATE) + Vector2(0.5, 0.5))])
    for v in visitors:
        items.append([v["pos"].x + v["pos"].y + 0.3, "visitor", v, cell_center(v["pos"])])
    items.sort_custom(func(a, b): return a[0] < b[0])
    for e in items:
        match e[1]:
            "enc":
                Art.draw_enclosure(self, e[3], k, Data.ITEMS[e[2]["item"]]["biome"], Data.ITEMS[e[2]["item"]]["size"])
            "obj":
                var o: Dictionary = e[2]
                var mod := Color(1, 1, 1, 0.45) if game.moving_id == o["id"] else Color.WHITE
                Art.draw_item(self, o["item"], e[3], k, mod)
                if o.get("stash", 0) >= 10:
                    _coin_bubble(e[3] + Vector2(0, -60 if Data.ITEMS[o["item"]]["size"] > 1 else -48) * k, o["stash"])
            "animal":
                var a: Dictionary = e[2][0]
                var m: Dictionary = e[2][1]
                Art.draw_animal(self, a["sp"], e[3], k * 0.9, m["face"], t, a.get("baby", false), m["moving"])
                if a.get("food", 1.0) < 0.3:
                    draw_string(get_theme_default_font(), e[3] + Vector2(-6, -44) * k, "!", HORIZONTAL_ALIGNMENT_LEFT, -1, int(18 * k), Color(1, 0.4, 0.3))
            "edge":
                Art.draw_forest_edge(self, e[3], k, e[2])
            "gate":
                Art.draw_gate(self, e[3], k)
            "visitor":
                var v: Dictionary = e[2]
                var col: Color = v["shirt"]
                col.a = clampf(v["fade"], 0.0, 1.0)
                Art.draw_visitor(self, e[3], k, col, t + float(v["life"]), v["face"], v.get("kind", 0))
                if v["et"] > 0.0:
                    _emote(e[3] + Vector2(0, -34) * k, v["emote"], v["et"])
    if show_parcels:
        _draw_parcels()
    # aperçu de pose
    if ghost_item != "" and ghost_item != "path" and ghost_cell.x >= 0:
        var it2: Dictionary = Data.ITEMS[ghost_item]
        var n2: int = it2["size"]
        var fp := foot_center(ghost_cell, n2)
        draw_colored_polygon(Art.diamond(fp, k, n2), Color(0.3, 0.95, 0.4, 0.35) if ghost_ok else Color(1, 0.3, 0.3, 0.4))
        if it2["kind"] == "enclosure":
            Art.draw_enclosure(self, fp, k, it2["biome"], n2)
        else:
            Art.draw_item(self, ghost_item, fp, k, Color(1, 1, 1, 0.75))
    for pf in puffs:
        var u: float = pf["t"] / 0.7
        var c0 := cell_center(pf["p"])
        var pc: Color = pf["c"]
        pc.a = 1.0 - u
        for i in range(10):
            var ang := TAU * i / 10.0 + 0.3
            var r := (14.0 + 46.0 * u) * k
            draw_circle(c0 + Vector2(cos(ang) * r, sin(ang) * r * 0.5 - 10.0 * k), (5.0 - 3.5 * u) * k, pc)
    for f in floaters:
        var fp2 := cell_center(f["p"]) + Vector2(0, -50 * k - f["t"] * 40.0)
        var col2: Color = f["color"]
        col2.a = clampf(1.6 - f["t"], 0.0, 1.0)
        var font := get_theme_default_font()
        draw_string_outline(font, fp2 - Vector2(30, 0), f["text"], HORIZONTAL_ALIGNMENT_CENTER, 60, 24, 6, Color(0.15, 0.1, 0.05, col2.a))
        draw_string(font, fp2 - Vector2(30, 0), f["text"], HORIZONTAL_ALIGNMENT_CENTER, 60, 24, col2)


# Pas d'arbres sur l'entrée ni sur la route d'accès.
func _clearing(c: Vector2i) -> bool:
    var d := c - Data.GATE
    if absi(d.x) <= 1 and d.y >= -1:
        return true   # route d'accès
    # arbres qui, à l'écran, passeraient devant le portail
    return absi(d.x - d.y) <= 4 and d.x + d.y >= -2 and d.x + d.y <= 7


func _coin_bubble(p: Vector2, n: int) -> void:
    var bob := sin(t * 3.0) * 3.0
    var c := p + Vector2(0, bob)
    draw_circle(c, 15.0, Color(1, 1, 1, 0.95))
    draw_circle(c, 11.0, Color(1.0, 0.78, 0.2))
    draw_circle(c, 8.0, Color(1.0, 0.88, 0.4))
    draw_string(get_theme_default_font(), c + Vector2(-20, 32), str(n), HORIZONTAL_ALIGNMENT_CENTER, 40, 16, Color(1, 1, 1))


func _emote(p: Vector2, e: String, et: float) -> void:
    var a := clampf(et, 0.0, 1.0)
    draw_circle(p, 10.0 * k, Color(1, 1, 1, 0.9 * a))
    var col := Color(0.95, 0.3, 0.4, a) if e == "heart" else Color(1.0, 0.75, 0.2, a)
    if e == "heart":
        draw_circle(p + Vector2(-2.5, -1) * k, 3.2 * k, col)
        draw_circle(p + Vector2(2.5, -1) * k, 3.2 * k, col)
        draw_colored_polygon(PackedVector2Array([p + Vector2(-5.5, 0) * k, p + Vector2(5.5, 0) * k, p + Vector2(0, 6) * k]), col)
    else:
        draw_circle(p, 5.0 * k, col)


func _draw_parcels() -> void:
    var font := get_theme_default_font()
    for py in range(Data.MAP / Data.PARCEL):
        for px in range(Data.MAP / Data.PARCEL):
            var pc := Vector2i(px, py)
            if not game.parcel_buyable(pc):
                continue
            var c0 := Vector2(pc * Data.PARCEL)
            var n := float(Data.PARCEL)
            var pts := PackedVector2Array([cell_center(c0 + Vector2(-0.5, -0.5)), cell_center(c0 + Vector2(n - 0.5, -0.5)), cell_center(c0 + Vector2(n - 0.5, n - 0.5)), cell_center(c0 + Vector2(-0.5, n - 0.5))])
            draw_colored_polygon(pts, Color(1.0, 0.85, 0.3, 0.22 + 0.08 * sin(t * 4.0)))
            pts.append(pts[0])
            draw_polyline(pts, Color(1.0, 0.85, 0.3), 3.0)
            var mid := cell_center(c0 + Vector2(n / 2.0 - 0.5, n / 2.0 - 0.5))
            draw_string_outline(font, mid - Vector2(60, 0), "%d" % game.parcel_price(), HORIZONTAL_ALIGNMENT_CENTER, 120, 28, 7, Color(0.2, 0.12, 0.05))
            draw_string(font, mid - Vector2(60, 0), "%d" % game.parcel_price(), HORIZONTAL_ALIGNMENT_CENTER, 120, 28, Color(1, 0.9, 0.5))
