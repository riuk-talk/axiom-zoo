extends Node2D
# Le plateau : jardin d'éléments (corps statiques), pièces (corps rigides), coupes du bas.
# Toute la règle vit dans garden.gd (game) ; ici, la physique et le dessin.

const Art := preload("res://games/wish-garden/art.gd")
const Data := preload("res://games/wish-garden/data.gd")
const COIN_R := 13.0
const CUP_H := 120.0

var game
var W := 720.0
var H := 900.0
var t := 0.0
var slots: Array = []          # positions des emplacements (index = rang * COLS + colonne)
var bodies := {}               # index → corps physique de l'élément
var glow := {}                 # index → lueur (0..1) après un choc
var coins: Array = []          # RigidBody2D
var sparks: Array = []         # {p, v, t, c}
var floaters: Array = []       # {p, text, t, c}
var cup_flash: Array = [0.0, 0.0, 0.0, 0.0, 0.0]
var selected := -1             # emplacement choisi en mode jardin
var edit := false
var walls: StaticBody2D
var koi_speed := 1.0
var wind := 0.0
var gravity := 1.0
var bounce_bonus := 0.0
var _hit_cd := 0.0


func setup(size: Vector2) -> void:
    W = size.x
    H = size.y
    slots.clear()
    var margin := 52.0
    var dx := (W - 2.0 * margin) / (Data.COLS - 0.5)
    var top := 150.0
    var bottom := H - CUP_H - 70.0
    var dy := (bottom - top) / (Data.ROWS - 1)
    for r in range(Data.ROWS):
        for c in range(Data.COLS):
            var x := margin + c * dx + (dx / 2.0 if r % 2 == 1 else 0.0)
            slots.append(Vector2(x, top + r * dy))
    _build_walls()
    rebuild()


func _mat(b: float) -> PhysicsMaterial:
    var m := PhysicsMaterial.new()
    m.bounce = clampf(b + bounce_bonus, 0.0, 0.95)
    m.friction = 0.15
    return m


func _build_walls() -> void:
    if walls != null:
        walls.queue_free()
    walls = StaticBody2D.new()
    walls.physics_material_override = _mat(0.3)
    add_child(walls)
    var segs := [[Vector2(0, -400), Vector2(0, H)], [Vector2(W, -400), Vector2(W, H)], [Vector2(0, H), Vector2(W, H)]]
    # séparations des coupes
    var n := Data.CUPS.size()
    for i in range(1, n):
        var x := W * i / n
        segs.append([Vector2(x, H - CUP_H + 10), Vector2(x, H)])
    for s in segs:
        var cs := CollisionShape2D.new()
        var sh := SegmentShape2D.new()
        sh.a = s[0]
        sh.b = s[1]
        cs.shape = sh
        walls.add_child(cs)
    # petits chapeaux arrondis sur les séparations, pour que les pièces ne s'y posent pas
    for i in range(1, n):
        var cs := CollisionShape2D.new()
        var sh := CircleShape2D.new()
        sh.radius = 5.0
        cs.shape = sh
        cs.position = Vector2(W * i / n, H - CUP_H + 8)
        walls.add_child(cs)
    # capteurs des coupes
    for i in range(n):
        var a := Area2D.new()
        var cs := CollisionShape2D.new()
        var sh := RectangleShape2D.new()
        sh.size = Vector2(W / n - 6, 40)
        cs.shape = sh
        a.position = Vector2(W * (i + 0.5) / n, H - 24)
        a.add_child(cs)
        a.monitoring = true
        var idx := i
        a.body_entered.connect(func(b): _on_cup(idx, b))
        walls.add_child(a)


# Recrée les corps des éléments d'après l'état du jardin.
func rebuild() -> void:
    for b in bodies.values():
        b.queue_free()
    bodies.clear()
    var g: Array = game.S["garden"]
    for i in range(mini(g.size(), slots.size())):
        var kind: String = g[i]
        if kind == "":
            continue
        var el: Dictionary = Data.ELEMENTS[kind]
        var body: PhysicsBody2D
        if el.get("moves", false):
            body = AnimatableBody2D.new()
            body.sync_to_physics = false
        else:
            body = StaticBody2D.new()
        body.physics_material_override = _mat(el["bounce"])
        body.position = slots[i]
        body.set_meta("slot", i)
        var cs := CollisionShape2D.new()
        if el.get("tall", false):
            var cap := CapsuleShape2D.new()
            cap.radius = el["r"]
            cap.height = el["r"] * 5.0
            cs.shape = cap
            cs.position = Vector2(0, -el["r"] * 1.5)
        else:
            var sh := CircleShape2D.new()
            sh.radius = el["r"]
            cs.shape = sh
        body.add_child(cs)
        add_child(body)
        bodies[i] = body


func drop(x: float, free := false) -> void:
    var c := RigidBody2D.new()
    c.position = Vector2(clampf(x, COIN_R + 4, W - COIN_R - 4) + randf_range(-3, 3), 40)
    c.physics_material_override = _mat(0.3)
    c.gravity_scale = gravity
    c.contact_monitor = true
    c.max_contacts_reported = 3
    c.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
    c.angular_velocity = randf_range(-4, 4)
    c.linear_velocity = Vector2(randf_range(-20, 20), 0)
    var cs := CollisionShape2D.new()
    var sh := CircleShape2D.new()
    sh.radius = COIN_R
    cs.shape = sh
    c.add_child(cs)
    c.set_meta("hits", 0)
    c.set_meta("age", 0.0)
    c.set_meta("free", free)
    c.set_meta("lit", {})
    c.body_entered.connect(func(b): _on_hit(c, b))
    add_child(c)
    coins.append(c)


func _on_hit(c: RigidBody2D, b: Node) -> void:
    if not is_instance_valid(c) or not b.has_meta("slot"):
        return
    var i: int = b.get_meta("slot")
    var kind: String = game.S["garden"][i]
    c.set_meta("hits", int(c.get_meta("hits")) + 1)
    glow[i] = 1.0
    game.on_hit(c, kind, i, slots[i])


func _on_cup(i: int, b: Node) -> void:
    if not (b is RigidBody2D) or not coins.has(b):
        return
    cup_flash[i] = 1.0
    var hits: int = b.get_meta("hits")
    var p: Vector2 = b.position
    coins.erase(b)
    b.queue_free()
    game.on_cup(i, hits, p)


func burst(p: Vector2, color: Color, n := 10, speed := 160.0) -> void:
    for k in range(n):
        var a := randf() * TAU
        sparks.append({"p": p, "v": Vector2(cos(a), sin(a)) * randf_range(speed * 0.4, speed), "t": 0.0, "c": color})


func float_text(p: Vector2, text: String, color := Color(1, 0.86, 0.4)) -> void:
    floaters.append({"p": p, "text": text, "t": 0.0, "c": color})


func slot_at(p: Vector2) -> int:
    var best := -1
    var bd := 46.0
    for i in range(slots.size()):
        var d: float = p.distance_to(slots[i])
        if d < bd:
            bd = d
            best = i
    return best


func _physics_process(delta: float) -> void:
    # koïs qui nagent
    for i in bodies:
        var b = bodies[i]
        if b is AnimatableBody2D:
            var base: Vector2 = slots[i]
            var ph := float(i) * 1.3
            b.position = base + Vector2(sin(t * 1.4 * koi_speed + ph) * 34.0, 0)
    for c in coins:
        if is_instance_valid(c) and wind != 0.0:
            c.apply_central_force(Vector2(wind, 0))


func _process(delta: float) -> void:
    t += delta
    _hit_cd = maxf(0.0, _hit_cd - delta)
    for k in glow.keys():
        glow[k] = maxf(0.0, glow[k] - delta * 2.5)
    for i in range(cup_flash.size()):
        cup_flash[i] = maxf(0.0, cup_flash[i] - delta * 1.5)
    # pièces perdues ou coincées
    for c in coins.duplicate():
        if not is_instance_valid(c):
            coins.erase(c)
            continue
        var age: float = c.get_meta("age") + delta
        c.set_meta("age", age)
        if c.position.y > H + 60 or c.position.x < -60 or c.position.x > W + 60:
            coins.erase(c)
            c.queue_free()
        elif age > 12.0 and c.linear_velocity.length() < 8.0:
            c.apply_central_impulse(Vector2(randf_range(-80, 80), -60))
            c.set_meta("age", 6.0)
    for s in sparks:
        s["t"] += delta
        s["p"] += s["v"] * delta
        s["v"] *= 0.94
        s["v"].y += 260.0 * delta
    sparks = sparks.filter(func(s): return s["t"] < 0.8)
    for f in floaters:
        f["t"] += delta
    floaters = floaters.filter(func(f): return f["t"] < 1.4)
    queue_redraw()


func _draw() -> void:
    if game == null:
        return
    var g: Array = game.S["garden"]
    # emplacements vides (visibles en mode jardin)
    for i in range(slots.size()):
        if g[i] == "" and edit:
            draw_arc(slots[i], 16.0, 0, TAU, 20, Color(1, 0.9, 0.6, 0.35), 2.0)
    # éléments
    for i in range(slots.size()):
        var kind: String = g[i]
        if kind == "":
            continue
        var p: Vector2 = slots[i]
        var face := 1.0
        if bodies.has(i):
            p = bodies[i].position
            if bodies[i] is AnimatableBody2D:
                face = 1.0 if cos(t * 1.4 * koi_speed + float(i) * 1.3) > 0.0 else -1.0
        Art.element(self, kind, p, Data.ELEMENTS[kind]["r"], t, glow.get(i, 0.0), face)
        if edit and i == selected:
            draw_arc(p, 26.0, 0, TAU, 28, Color(0.5, 1.0, 0.6), 3.0)
    # coupes
    var n := Data.CUPS.size()
    for i in range(n):
        var x0 := W * i / n
        var cw := W / n
        var rect := Rect2(x0 + 4, H - CUP_H + 14, cw - 8, CUP_H - 18)
        var base := Color(0.35, 0.08, 0.06).lerp(Color(0.9, 0.55, 0.15), cup_flash[i])
        draw_rect(rect, base)
        draw_rect(Rect2(rect.position, Vector2(rect.size.x, 6)), Color(0.85, 0.62, 0.2))
        draw_rect(rect, Color(0.85, 0.62, 0.2), false, 2.0)
        var cup: Dictionary = Data.CUPS[i]
        Art.symbol(self, cup["sym"], Vector2(x0 + cw / 2.0, H - CUP_H + 56), 20.0)
        var pay: int = game.cup_pay(i)
        draw_string(ThemeDB.fallback_font, Vector2(x0, H - 16), "×%d" % pay, HORIZONTAL_ALIGNMENT_CENTER, cw, 22, Color(1, 0.9, 0.6))
    # pièces
    for c in coins:
        if is_instance_valid(c):
            Art.coin(self, c.position, c.rotation, COIN_R, Color(1, 1, 1) if not c.get_meta("free") else Color(1, 1, 0.85))
    for s in sparks:
        var col: Color = s["c"]
        col.a = 1.0 - s["t"] / 0.8
        draw_circle(s["p"], 3.0 * (1.0 - s["t"] / 0.8) + 1.0, col)
    var font := ThemeDB.fallback_font
    for f in floaters:
        var fp: Vector2 = f["p"] + Vector2(-60, -30.0 * f["t"])
        var col2: Color = f["c"]
        col2.a = clampf(1.4 - f["t"], 0.0, 1.0)
        draw_string_outline(font, fp, f["text"], HORIZONTAL_ALIGNMENT_CENTER, 120, 24, 6, Color(0.1, 0.05, 0.02, col2.a))
        draw_string(font, fp, f["text"], HORIZONTAL_ALIGNMENT_CENTER, 120, 24, col2)
