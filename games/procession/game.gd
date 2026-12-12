extends Node2D
# La Procession des Moines : de petits moines marchent droit devant eux.
# Donne-leur des rôles (gong, bambou, cerf-volant, tailleur, puits, dormeur, tambour)
# pour en amener assez jusqu'à la pagode. Aucun minuteur, aucun échec définitif.

const Data := preload("res://games/procession/data.gd")
const UiKit := preload("res://shared/ui/ui_kit.gd")
const Sfx := preload("res://games/procession/sfx.gd")

const SAVE := "user://procession.json"
const T := 16
const COLS := 30
const WALK := 26.0
const FALL := 110.0
const KITE_FALL := 30.0
const LETHAL := 72.0
const INK := Color(1.0, 0.97, 0.9)
const GOLD := Color(1.0, 0.8, 0.36)
const PANEL := Color(0.16, 0.1, 0.07, 0.96)
const BTN := Color(0.55, 0.28, 0.1)
const ROBE := Color(0.97, 0.56, 0.12)

const SHADER := """
shader_type canvas_item;
uniform vec2 texel;
uniform sampler2D earth_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_tex = false;
uniform sampler2D stone_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_stone = false;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
    vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void fragment() {
    vec4 m = texture(TEXTURE, UV);
    if (m.r < 0.5) discard;
    vec2 wp = UV / texel;
    vec3 col;
    if (m.g > 0.75) {
        vec2 b = wp / vec2(16.0, 8.0);
        b.x += step(1.0, mod(floor(b.y), 2.0)) * 0.5;
        vec2 f = fract(b);
        float mortar = step(f.x, 0.06) + step(f.y, 0.12);
        col = mix(vec3(0.56, 0.55, 0.6), vec3(0.42, 0.42, 0.48), noise(wp * 0.3));
        col *= 1.0 - 0.35 * clamp(mortar, 0.0, 1.0);
        if (use_stone) col = texture(stone_tex, wp / 128.0).rgb;
    } else if (m.g > 0.25) {
        col = vec3(0.45, 0.68, 0.25) * (0.85 + 0.2 * noise(wp * 0.5));
        col *= 1.0 - 0.3 * step(fract(wp.x / 8.0), 0.12);
    } else {
        float n = noise(wp * 0.08) * 0.6 + noise(wp * 0.3) * 0.4;
        col = mix(vec3(0.42, 0.27, 0.16), vec3(0.6, 0.42, 0.25), sin(wp.y * 0.2 + n * 5.0) * 0.3 + 0.5 * n);
        if (use_tex) col = texture(earth_tex, wp / 128.0).rgb * (0.85 + 0.3 * n);
        float air = 0.0;
        for (int k = 1; k <= 4; k++) {
            air = max(air, (1.0 - step(0.5, texture(TEXTURE, UV - vec2(0.0, texel.y * float(k))).r)) * (1.0 - float(k) / 5.0));
        }
        col = mix(col, vec3(0.42, 0.72, 0.3) * (0.85 + 0.3 * noise(wp * 0.7)), clamp(air * 1.6, 0.0, 1.0));
    }
    float edge = 0.0;
    edge = max(edge, 1.0 - step(0.5, texture(TEXTURE, UV + vec2(texel.x, 0.0)).r));
    edge = max(edge, 1.0 - step(0.5, texture(TEXTURE, UV - vec2(texel.x, 0.0)).r));
    edge = max(edge, 1.0 - step(0.5, texture(TEXTURE, UV + vec2(0.0, texel.y)).r));
    col *= 1.0 - 0.35 * edge;
    COLOR = vec4(col, 1.0);
}
"""

var S := {}
var sfx: Sfx
var font_title: Font
var font_body: Font
var cam: Camera2D
var bg: Control
var fx: Node2D
var land: Sprite2D
var img: Image
var tex: ImageTexture
var W := 480
var H := 200

# niveau
var lvl_i := 0
var lvl: Dictionary = {}
var monks: Array = []
var particles: Array = []
var souls: Array = []
var water: Array = []
var fire: Array = []
var gate := Vector2.ZERO
var gate_dir := 1
var exit_p := Vector2.ZERO
var roles := {}
var spawned := 0
var saved := 0
var lost := 0
var spawn_t := 0.0
var rate := 1.8
var freeze_t := 0.0
var running := false
var paused := false
var speed := 1
var sel := ""
var t := 0.0
var acc := 0.0
var hover := {}
var cam_home := Vector2.ZERO
var zoom_home := 1.5
var touches := {}
var pinch_d := 0.0
var pinch_mid := Vector2.ZERO
var g_mode := ""          # "", "tap", "rate", "fast", "pan", "none"
var g_start := Vector2.ZERO
var g_time := 0.0
var g_last_tap := -10.0
var g_speed_before := 1
var drag_role := ""       # rôle tiré depuis la barre vers un moine
var drag_pos := Vector2.ZERO
var drag_layer: Control
var idle := 0.0  # temps sans aucun événement, une fois tout le monde sorti

# interface
var ui: Control
var l_title: Label
var l_count: Label
var role_btns := {}
var l_rate: Label
var b_pause: Button
var b_speed: Button
var sheet_layer: Control
var toast_label: Label
var toast_tw: Tween


func _ready() -> void:
    texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    font_title = load("res://shared/fonts/Alegreya-ExtraBold.woff2")
    font_body = load("res://shared/fonts/Nunito-ExtraBold.woff2")
    sfx = Sfx.new()
    add_child(sfx)
    load_save()
    sfx.sound_on = S["settings"]["sound"]
    sfx.set_music(S["settings"]["music"])
    var bl := CanvasLayer.new()
    bl.layer = -1
    add_child(bl)
    bg = Control.new()
    bg.set_anchors_preset(Control.PRESET_FULL_RECT)
    bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
    bg.draw.connect(_draw_bg)
    bl.add_child(bg)
    land = Sprite2D.new()
    land.centered = false
    land.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    add_child(land)
    fx = Node2D.new()
    fx.draw.connect(_draw_fx)
    add_child(fx)
    cam = Camera2D.new()
    cam.zoom = Vector2(1.5, 1.5)
    add_child(cam)
    cam.make_current()
    build_ui()
    load_level(clampi(int(S.get("last", 0)), 0, Data.LEVELS.size() - 1))
    open_levels()


func save_game() -> void:
    var f := FileAccess.open(SAVE, FileAccess.WRITE)
    if f != null:
        f.store_string(JSON.stringify(S))


func load_save() -> void:
    S = {"v": 1, "best": {}, "last": 0, "settings": {"music": true, "sound": true}}
    if FileAccess.file_exists(SAVE):
        var d: Variant = JSON.parse_string(FileAccess.open(SAVE, FileAccess.READ).get_as_text())
        if d is Dictionary:
            for k in d:
                S[k] = d[k]


static var _tex_cache := {}
static func tex_or_null(key: String) -> Texture2D:
    if not _tex_cache.has(key):
        var path := "res://games/procession/assets/" + key + ".png"
        _tex_cache[key] = load(path) if ResourceLoader.exists(path) else null
    return _tex_cache[key]


func draw_fit(ci: CanvasItem, tx: Texture2D, foot: Vector2, height: float, flip := false, rot := 0.0, mod := Color.WHITE, center := false) -> void:
    # dessine la texture posée sur foot (ou centrée), sa plus grande dimension valant height
    var ts := tx.get_size()
    var k := height / maxf(ts.x, ts.y)
    ci.draw_set_transform(foot, rot, Vector2(-k if flip else k, k))
    ci.draw_texture(tx, Vector2(-ts.x / 2.0, -ts.y / 2.0 if center else -ts.y), mod)
    ci.draw_set_transform(Vector2.ZERO)


# =====================================================================
# Niveau
# =====================================================================

func load_level(i: int) -> void:
    lvl_i = i
    lvl = Data.LEVELS[i]
    S["last"] = i
    var rows: Array = (lvl["map"] as Array).duplicate()
    # le niveau remplit la zone de jeu : ciel ajouté au-dessus, sous-sol prolongé en dessous
    var need_rows := ceili((get_viewport_rect().size.y - 360.0) / cam.zoom.y / T)
    var extra := maxi(0, need_rows - rows.size())
    var top_pad := floori(extra / 3.0)
    var last: String = rows[rows.size() - 1]
    for k in range(top_pad):
        rows.insert(0, ".".repeat(COLS))
    for k in range(extra - top_pad):
        rows.append(last)
    H = rows.size() * T
    W = COLS * T
    img = Image.create(W, H, false, Image.FORMAT_RG8)
    img.fill(Color(0, 0, 0))
    water.clear()
    fire.clear()
    for r in range(rows.size()):
        var line: String = rows[r]
        for c in range(COLS):
            var ch := line[c]
            var rect := Rect2i(c * T, r * T, T, T)
            match ch:
                "#":
                    img.fill_rect(rect, Color(1, 0, 0))
                "=":
                    img.fill_rect(rect, Color(1, 1, 0))
                "~":
                    water.append(Rect2(rect))
                "^":
                    fire.append(Rect2(rect))
                "E", "e":
                    gate = Vector2(c * T + 8, r * T + T)
                    gate_dir = 1 if ch == "E" else -1
                "X":
                    exit_p = Vector2(c * T + 8, (r + 1) * T)
    tex = ImageTexture.create_from_image(img)
    land.texture = tex
    var mat := ShaderMaterial.new()
    var sh := Shader.new()
    sh.code = SHADER
    mat.shader = sh
    mat.set_shader_parameter("texel", Vector2(1.0 / W, 1.0 / H))
    var et := tex_or_null("ground")
    if et != null:
        mat.set_shader_parameter("earth_tex", et)
        mat.set_shader_parameter("use_tex", true)
    var stt := tex_or_null("stone")
    if stt != null:
        mat.set_shader_parameter("stone_tex", stt)
        mat.set_shader_parameter("use_stone", true)
    land.material = mat
    monks.clear()
    particles.clear()
    souls.clear()
    roles = {}
    for r in Data.ROLES:
        roles[r["id"]] = int(lvl["roles"].get(r["id"], 0))
    spawned = 0
    idle = 0.0
    saved = 0
    lost = 0
    spawn_t = 1.0
    rate = float(lvl["rate"])
    freeze_t = 0.0
    running = false
    paused = false
    sel = ""
    for r in Data.ROLES:
        if int(roles[r["id"]]) > 0:
            sel = r["id"]
            break
    # caméra : niveau centré dans la zone de jeu
    var avail_top := 110.0
    var avail_bot := get_viewport_rect().size.y - 250.0
    var mid := (avail_top + avail_bot) / 2.0
    cam.position = Vector2(W / 2.0, H / 2.0 + (get_viewport_rect().size.y / 2.0 - mid) / cam.zoom.y)
    cam_home = cam.position
    zoom_home = cam.zoom.x
    refresh_ui()


func begin() -> void:
    close_sheet()
    running = true
    sfx.play("gate")


func solid(x: float, y: float) -> bool:
    var xi := int(floor(x))
    var yi := int(floor(y))
    if xi < 0 or xi >= W:
        return true
    if yi < 0 or yi >= H:
        return false
    return img.get_pixel(xi, yi).r > 0.5


func stone(x: float, y: float) -> bool:
    var xi := int(floor(x))
    var yi := int(floor(y))
    if xi < 0 or xi >= W or yi < 0 or yi >= H:
        return false
    var px := img.get_pixel(xi, yi)
    return px.r > 0.5 and px.g > 0.75


func paint(rect: Rect2i, c: Color) -> void:
    var r := rect.intersection(Rect2i(0, 0, W, H))
    if r.size.x <= 0 or r.size.y <= 0:
        return
    for y in range(r.position.y, r.end.y):
        for x in range(r.position.x, r.end.x):
            var px := img.get_pixel(x, y)
            if c.r < 0.5:
                if px.g > 0.75 and px.r > 0.5:
                    continue
                img.set_pixel(x, y, Color(0, 0, 0))
            elif px.r < 0.5:
                img.set_pixel(x, y, c)
    tex.update(img)


func carve_circle(c: Vector2, r: float) -> int:
    var n := 0
    for y in range(int(c.y - r), int(c.y + r) + 1):
        for x in range(int(c.x - r), int(c.x + r) + 1):
            if x < 0 or x >= W or y < 0 or y >= H:
                continue
            if Vector2(x, y).distance_to(c) > r:
                continue
            var px := img.get_pixel(x, y)
            if px.r > 0.5 and px.g < 0.75:
                img.set_pixel(x, y, Color(0, 0, 0))
                n += 1
    tex.update(img)
    return n


func circle_has_stone(c: Vector2, r: float) -> bool:
    for y in range(int(c.y - r), int(c.y + r) + 1, 2):
        for x in range(int(c.x - r), int(c.x + r) + 1, 2):
            if Vector2(x, y).distance_to(c) <= r and stone(x, y):
                return true
    return false


# =====================================================================
# Boucle
# =====================================================================

func _process(delta: float) -> void:
    t += delta
    step_gesture()
    if running and not paused:
        acc += minf(delta, 0.1) * (0.35 if drag_role != "" else float(speed))
        while acc >= 1.0 / 60.0:
            acc -= 1.0 / 60.0
            tick(1.0 / 60.0)
    step_particles(delta)
    bg.queue_redraw()
    fx.queue_redraw()


func tick(dt: float) -> void:
    freeze_t = maxf(0.0, freeze_t - dt)
    if spawned < int(lvl["n"]):
        spawn_t -= dt
        if spawn_t <= 0.0:
            spawn_t = rate
            spawned += 1
            monks.append({"p": gate + Vector2(0, -6), "dir": gate_dir, "st": "fall", "t": 0.0, "fy": gate.y - 6.0,
                "kite": false, "sleeper": false, "steps": 0, "ph": randf() * TAU, "id": spawned})
            sfx.play("step", 1.4, -10.0)
    for m in monks:
        step_monk(m, dt)
    monks = monks.filter(func(m): return m["st"] != "gone")
    refresh_counts()
    if spawned >= int(lvl["n"]):
        var active := false
        var busy := false
        for m in monks:
            if not m["st"] in ["gong", "sleep"]:
                active = true
            if not m["st"] in ["gong", "sleep", "walk"]:
                busy = true
        idle = 0.0 if busy else idle + dt
        # plus personne ne peut arriver : un moine qui tourne en rond ne bloque pas la fin
        if not active or idle > 25.0:
            finish()


func step_monk(m: Dictionary, dt: float) -> void:
    m["t"] = float(m["t"]) + dt
    var p: Vector2 = m["p"]
    match String(m["st"]):
        "walk":
            walk(m, dt)
        "fall":
            fall(m, dt)
        "build":
            if float(m["t"]) >= 0.5:
                m["t"] = 0.0
                build_step(m)
        "mine":
            if float(m["t"]) >= 0.26:
                m["t"] = 0.0
                mine_step(m)
        "dig":
            if float(m["t"]) >= 0.3:
                m["t"] = 0.0
                dig_step(m)
        "drum":
            if float(m["t"]) >= 4.0:
                m["st"] = "walk"
        "exit":
            if float(m["t"]) >= 0.8:
                m["st"] = "gone"
                saved += 1
            return
        "dead":
            m["st"] = "gone"
            return
    p = m["p"]
    if m["st"] in ["gong", "sleep", "gone"]:
        return
    for w in water:
        if w.has_point(p + Vector2(0, -2)):
            die(m, "water")
            return
    for f in fire:
        if f.grow(-2).has_point(p + Vector2(0, -3)):
            die(m, "fire")
            return
    if p.y > H + 16:
        die(m, "void")


func walk(m: Dictionary, dt: float) -> void:
    var p: Vector2 = m["p"]
    var dir := int(m["dir"])
    # porte d'arrivée
    if absf(p.x - exit_p.x) < 5.0 and absf(p.y - exit_p.y) < 6.0:
        m["st"] = "exit"
        m["t"] = 0.0
        sfx.play("saved", randf_range(0.95, 1.1))
        idle = 0.0
        return
    if freeze_t > 0.0:
        return
    var nx := p.x + dir * WALK * dt
    # gongs
    for b in monks:
        if b != m and b["st"] == "gong":
            var bp: Vector2 = b["p"]
            if absf(bp.y - p.y) < 10.0 and signf(bp.x - p.x) == dir and absf(bp.x - nx) < 6.0:
                m["dir"] = -dir
                return
    # dormeur : s'allonge au bord
    if m["sleeper"]:
        var ground_ahead := false
        for d in range(0, 7):
            if solid(p.x + dir * 3.0, p.y + d):
                ground_ahead = true
                break
        if not ground_ahead and not solid(p.x + dir * 3.0, p.y - 2):
            m["st"] = "sleep"
            m["sleeper"] = false
            var x0 := int(p.x) - (2 if dir > 0 else 38)
            paint(Rect2i(x0, int(p.y), 40, 3), Color(1, 0.5, 0))
            sfx.play("sleep")
            return
    if solid(nx, p.y - 1):
        for u in range(1, 7):
            if not solid(nx, p.y - 1 - u) and not solid(nx, p.y - 1 - u - 9):
                m["p"] = Vector2(nx, p.y - u)
                return
        m["dir"] = -dir
        return
    p.x = nx
    if not solid(p.x, p.y):
        for d in range(1, 7):
            if solid(p.x, p.y + d):
                m["p"] = Vector2(p.x, p.y + d - 0.0)
                return
        m["p"] = p
        m["st"] = "fall"
        m["fy"] = p.y
        return
    m["p"] = p


func fall(m: Dictionary, dt: float) -> void:
    var p: Vector2 = m["p"]
    var kite: bool = m["kite"]
    var vy := KITE_FALL if kite else FALL
    var ny := p.y + vy * dt
    if kite:
        var nx := p.x + int(m["dir"]) * 14.0 * dt
        if not solid(nx + int(m["dir"]) * 3.0, p.y - 4):
            p.x = nx
    for y in range(int(p.y), int(ny) + 1):
        if solid(p.x, y):
            var gy := float(y)
            while solid(p.x, gy - 1) and gy > 0:
                gy -= 1.0
            m["p"] = Vector2(p.x, gy)
            if not kite and gy - float(m["fy"]) > LETHAL:
                die(m, "fall")
            else:
                m["st"] = "walk"
                sfx.play("land", randf_range(0.9, 1.1), -12.0)
            return
    m["p"] = Vector2(p.x, ny)


func build_step(m: Dictionary) -> void:
    var p: Vector2 = m["p"]
    var dir := int(m["dir"])
    if int(m["steps"]) >= 12:
        # petite pause en haut des marches : on peut lui redonner du bambou
        if int(m["steps"]) == 12:
            sfx.play("done")
        m["steps"] = int(m["steps"]) + 1
        if int(m["steps"]) >= 15:
            m["st"] = "walk"
        return
    if solid(p.x + dir * 6.0, p.y - 12) or solid(p.x + dir * 6.0, p.y - 6):
        m["st"] = "walk"
        m["dir"] = -dir
        return
    var x0 := int(p.x) - (2 if dir > 0 else 8)
    paint(Rect2i(x0, int(p.y) - 3, 10, 3), Color(1, 0.5, 0))
    m["p"] = Vector2(p.x + dir * 4.0, p.y - 3.0)
    m["steps"] = int(m["steps"]) + 1
    sfx.play("build", 1.0 + int(m["steps"]) * 0.03, -6.0 if int(m["steps"]) < 10 else -2.0)


func mine_step(m: Dictionary) -> void:
    var p: Vector2 = m["p"]
    var dir := int(m["dir"])
    var c := p + Vector2(dir * 5.0, -7.0)
    if circle_has_stone(c + Vector2(dir * 3.0, 2.0), 7.5):
        m["st"] = "walk"
        sfx.play("clank")
        return
    var n := carve_circle(c, 7.5)
    if n < 4:
        m["st"] = "walk"
        return
    sfx.play("dig", randf_range(0.9, 1.1), -6.0)
    dust(c)
    var np := p + Vector2(dir * 3.0, 2.0)
    m["p"] = np
    if not solid(np.x, np.y) and not solid(np.x, np.y + 2):
        m["st"] = "fall"
        m["fy"] = np.y


func dig_step(m: Dictionary) -> void:
    var p: Vector2 = m["p"]
    var r := Rect2i(int(p.x) - 6, int(p.y), 13, 2)
    var any := false
    for x in range(r.position.x, r.end.x):
        for y in range(r.position.y, r.end.y):
            if stone(x, y):
                m["st"] = "walk"
                sfx.play("clank")
                return
            if solid(x, y):
                any = true
    if not any:
        m["st"] = "fall"
        m["fy"] = p.y
        return
    paint(r, Color(0, 0, 0))
    dust(p + Vector2(0, 1))
    sfx.play("dig", randf_range(0.8, 1.0), -8.0)
    m["p"] = p + Vector2(0, 2)


func die(m: Dictionary, why: String) -> void:
    m["st"] = "dead"
    lost += 1
    idle = 0.0
    var p: Vector2 = m["p"]
    match why:
        "water":
            sfx.play("splash")
            for i in range(8):
                particles.append({"k": "drop", "p": p, "v": Vector2(randf_range(-40, 40), randf_range(-110, -50)), "life": 0.7, "max": 0.7})
        "fire":
            sfx.play("puff")
        _:
            sfx.play("puff")
    for i in range(10):
        var a := randf() * TAU
        particles.append({"k": "smoke", "p": p + Vector2(0, -6), "v": Vector2(cos(a), sin(a)) * randf_range(10, 40), "life": 0.9, "max": 0.9})
    souls.append({"p": p + Vector2(0, -8), "t": 0.0})


func dust(c: Vector2) -> void:
    for i in range(3):
        particles.append({"k": "dirt", "p": c, "v": Vector2(randf_range(-40, 40), randf_range(-60, -10)), "life": 0.5, "max": 0.5})


func step_particles(dt: float) -> void:
    var k := dt * (speed if running and not paused else 1)
    for q in particles:
        q["life"] = float(q["life"]) - k
        var v: Vector2 = q["v"]
        if q["k"] != "smoke":
            v.y += 300.0 * k
        q["v"] = v
        q["p"] = Vector2(q["p"]) + v * k
    particles = particles.filter(func(q): return float(q["life"]) > 0.0)
    for s in souls:
        s["t"] = float(s["t"]) + k
    souls = souls.filter(func(s): return float(s["t"]) < 3.0)


func finish() -> void:
    running = false
    var ok := saved >= int(lvl["need"])
    var key := str(lvl_i)
    var best := int(S["best"].get(key, -1))
    if saved > best:
        S["best"][key] = saved
    save_game()
    sfx.play("win" if ok else "lose")
    var v := make_sheet("Bravo !" if ok else "Presque…")
    add_text(v, "%d moine%s sur %d sont arrivés à la pagode (objectif : %d)." % [saved, "s" if saved > 1 else "", int(lvl["n"]), int(lvl["need"])], 22)
    if not ok:
        add_text(v, "Rien n'est perdu : recommence autant de fois que tu veux.", 18, Color(INK, 0.75))
    var h := HBoxContainer.new()
    h.add_theme_constant_override("separation", 10)
    v.add_child(h)
    var a := button("Recommencer", func(): restart())
    a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    a.custom_minimum_size.y = 64
    h.add_child(a)
    if lvl_i + 1 < Data.LEVELS.size():
        var b := button("Niveau suivant", func():
            load_level(lvl_i + 1)
            show_tip())
        b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        b.custom_minimum_size.y = 64
        h.add_child(b)
    else:
        add_text(v, "C'était le dernier niveau. Les moines te saluent bien bas.", 18, GOLD)
    var c := button("Choisir un niveau", open_levels)
    c.custom_minimum_size.y = 56
    v.add_child(c)


func restart() -> void:
    load_level(lvl_i)
    begin()


# =====================================================================
# Rôles
# =====================================================================

func assign(m: Dictionary, role: String) -> bool:
    if int(roles.get(role, 0)) <= 0:
        return false
    var st: String = m["st"]
    match role:
        "kite":
            if m["kite"] or st in ["gong", "sleep", "exit", "dead"]:
                return false
            m["kite"] = true
        "sleep":
            if m["sleeper"] or not st in ["walk", "fall"]:
                return false
            m["sleeper"] = true
        "gong":
            if st != "walk":
                return false
            m["st"] = "gong"
        "drum":
            if st != "walk":
                return false
            m["st"] = "drum"
            m["t"] = 0.0
            freeze_t = 4.0
            sfx.play("drum")
        "build":
            if st != "walk" and not (st == "build" and int(m["steps"]) >= 12):
                return false
            m["st"] = "build"
            m["t"] = 0.4
            m["steps"] = 0
        "mine":
            if st != "walk":
                return false
            m["st"] = "mine"
            m["t"] = 0.3
        "dig":
            if st != "walk":
                return false
            m["st"] = "dig"
            m["t"] = 0.2
    roles[role] = int(roles[role]) - 1
    idle = 0.0
    if role == "gong":
        sfx.play("gong")
    elif role != "drum":
        sfx.play("assign")
    refresh_ui()
    return true


func monk_at(wp: Vector2) -> Dictionary:
    var best := 24.0
    var hit := {}
    for m in monks:
        if m["st"] in ["dead", "exit", "gone"]:
            continue
        var d: float = (Vector2(m["p"]) + Vector2(0, -7)).distance_to(wp)
        if d < best:
            best = d
            hit = m
    return hit


func screen_to_world(sp: Vector2) -> Vector2:
    var vp := get_viewport_rect().size
    return cam.get_screen_center_position() + (sp - vp / 2.0) / cam.zoom


func _input(e: InputEvent) -> void:
    # deux doigts : zoom et déplacement de la vue
    if e is InputEventScreenTouch:
        if e.pressed:
            touches[e.index] = e.position
        else:
            touches.erase(e.index)
        if touches.size() == 2:
            end_gesture()
            g_mode = "none"
            var ps: Array = touches.values()
            pinch_d = Vector2(ps[0]).distance_to(ps[1])
            pinch_mid = (Vector2(ps[0]) + Vector2(ps[1])) / 2.0
    elif e is InputEventScreenDrag and touches.has(e.index):
        touches[e.index] = e.position
        if touches.size() >= 2:
            var ps2: Array = touches.values()
            var dd := Vector2(ps2[0]).distance_to(ps2[1])
            var mid := (Vector2(ps2[0]) + Vector2(ps2[1])) / 2.0
            if pinch_d > 10.0:
                var z := clampf(cam.zoom.x * dd / pinch_d, zoom_home * 0.8, zoom_home * 2.6)
                cam.zoom = Vector2(z, z)
            cam.position -= (mid - pinch_mid) / cam.zoom
            pinch_d = dd
            pinch_mid = mid


func gate_screen() -> Vector2:
    return (gate + Vector2(0, -14) - cam.get_screen_center_position()) * cam.zoom + get_viewport_rect().size / 2.0


func _unhandled_input(e: InputEvent) -> void:
    if touches.size() >= 2:
        return
    if e is InputEventMouseButton and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and e.pressed:
        var z := clampf(cam.zoom.x * (1.1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 0.9), zoom_home * 0.8, zoom_home * 2.6)
        cam.zoom = Vector2(z, z)
        return
    if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
        if e.pressed:
            g_start = e.position
            g_time = t
            g_mode = "rate" if e.position.distance_to(gate_screen()) < 55.0 else "tap"
        else:
            var quick: bool = e.position.distance_to(g_start) < 16.0
            if g_mode == "tap" and quick:
                tap_at(e.position)
            elif g_mode == "rate":
                if quick:
                    toast("Glisse vers le haut ou le bas sur la porte pour régler le débit.")
                save_game()
            end_gesture()
            g_mode = ""
    elif e is InputEventMouseMotion and g_mode != "":
        match g_mode:
            "tap":
                if e.position.distance_to(g_start) > 16.0:
                    g_mode = "pan"
            "pan":
                cam.position -= e.relative / cam.zoom
            "rate":
                rate = clampf(rate + e.relative.y * 0.01, 0.6, 3.4)
                refresh_ui()
    elif e is InputEventMouseMotion:
        hover = monk_at(screen_to_world(e.position))


func tap_at(sp: Vector2) -> void:
    var m := monk_at(screen_to_world(sp))
    if not m.is_empty() and running:
        if sel == "" or not assign(m, sel):
            sfx.play("nope", 1.0, -6.0)
        return
    if t - g_last_tap < 0.35:
        # double toucher : la vue revient au niveau entier
        cam.zoom = Vector2(zoom_home, zoom_home)
        cam.position = cam_home
    g_last_tap = t


func end_gesture() -> void:
    if g_mode == "fast":
        speed = g_speed_before
        refresh_ui()


func step_gesture() -> void:
    # appui long sur le décor : la procession accélère tant que le doigt reste posé
    if g_mode == "tap" and t - g_time > 0.35 and running:
        g_mode = "fast"
        g_speed_before = speed
        speed = 3
        refresh_ui()


# --- glisser un rôle depuis la barre jusqu'à un moine ---

func role_gui_input(e: InputEvent, id: String) -> void:
    if e is InputEventMouseMotion and (e.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
        if drag_role == "" and int(roles.get(id, 0)) > 0 and e.position.y < -18.0:
            drag_role = id
            sel = id
            refresh_ui()
        if drag_role != "":
            drag_pos = e.global_position
            hover = monk_at_wide(screen_to_world(drag_pos + Vector2(0, -50)))
            drag_layer.queue_redraw()
    elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed and drag_role != "":
        var m := monk_at_wide(screen_to_world(e.global_position + Vector2(0, -50)))
        if m.is_empty() or not running or not assign(m, drag_role):
            sfx.play("nope", 1.0, -6.0)
        drag_role = ""
        hover = {}
        drag_layer.queue_redraw()


func monk_at_wide(wp: Vector2) -> Dictionary:
    var best := 34.0
    var hit := {}
    for m in monks:
        if m["st"] in ["dead", "exit", "gone"]:
            continue
        var d: float = (Vector2(m["p"]) + Vector2(0, -7)).distance_to(wp)
        if d < best:
            best = d
            hit = m
    return hit


func _draw_drag() -> void:
    if drag_role == "":
        return
    # l'icône flotte au-dessus du doigt pour qu'on voie le moine visé
    var c := drag_pos + Vector2(0, -50)
    drag_layer.draw_circle(c, 34.0, Color(0.16, 0.1, 0.07, 0.85))
    drag_layer.draw_arc(c, 34.0, 0, TAU, 32, GOLD, 3.0)
    var tr := tex_or_null("role_" + drag_role)
    if tr != null:
        drag_layer.draw_texture_rect(tr, Rect2(c - Vector2(26, 26), Vector2(52, 52)), false)
    else:
        drag_layer.draw_string(font_body, c + Vector2(-30, 6), drag_role.capitalize(), HORIZONTAL_ALIGNMENT_CENTER, 60, 14, INK)


# =====================================================================
# Dessin
# =====================================================================

func _draw_bg() -> void:
    var sz := bg.size
    var top := Color(0.35, 0.42, 0.72)
    var bot := Color(1.0, 0.72, 0.5)
    var steps := 24
    for i in range(steps):
        bg.draw_rect(Rect2(0, sz.y * i / steps, sz.x, sz.y / steps + 1), top.lerp(bot, float(i) / steps))
    var tb := tex_or_null("bg")
    if tb != null:
        var ts := tb.get_size()
        var k := maxf(sz.x / ts.x, sz.y / ts.y)
        bg.draw_texture_rect(tb, Rect2((sz - ts * k) / 2.0, ts * k), false)
        # voile : le décor recule derrière le terrain et la vraie pagode
        bg.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.62, 0.55, 0.75, 0.38))
        return
    bg.draw_circle(Vector2(sz.x * 0.25, sz.y * 0.3), 70, Color(1, 0.9, 0.7, 0.5))
    bg.draw_circle(Vector2(sz.x * 0.25, sz.y * 0.3), 48, Color(1, 0.95, 0.82))
    for layer in range(3):
        var col := Color(0.5, 0.42, 0.6).darkened(layer * 0.18)
        var pts := PackedVector2Array([Vector2(0, sz.y)])
        for i in range(25):
            var x := sz.x * i / 24.0
            var hh := (160.0 + layer * 60.0) * (0.6 + 0.4 * sin(x * 0.006 + layer * 2.0) + 0.2 * sin(x * 0.019 + layer))
            pts.append(Vector2(x, minf(sz.y * (0.55 + layer * 0.12) - hh, sz.y - 1)))
        pts.append(Vector2(sz.x, sz.y))
        bg.draw_colored_polygon(pts, col)
    for k in range(4):
        var cx := fposmod(k * 260.0 + t * (6.0 + k * 2.0), sz.x + 300.0) - 150.0
        for j in range(4):
            bg.draw_circle(Vector2(cx + j * 30.0, 140.0 + k * 60.0 + sin(j * 1.7) * 7.0), 24.0 + (j % 2) * 8.0, Color(1, 1, 1, 0.3))


func _draw_fx() -> void:
    # eau et braises
    for w in water:
        var r: Rect2 = w
        fx.draw_rect(r, Color(0.2, 0.5, 0.8, 0.85))
        var y := r.position.y + 2.0 + sin(t * 2.0 + r.position.x * 0.1) * 1.5
        fx.draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), Color(1, 1, 1, 0.5), 1.5)
    for f in fire:
        var fr: Rect2 = f
        fx.draw_rect(Rect2(fr.position.x + 2, fr.end.y - 5, fr.size.x - 4, 5), Color(0.25, 0.15, 0.12))
        for k in range(3):
            var fxp := fr.position.x + 4 + k * 4.0
            var hh := 7.0 + 3.0 * sin(t * 12.0 + k * 2.0)
            fx.draw_colored_polygon(PackedVector2Array([Vector2(fxp - 3, fr.end.y - 5), Vector2(fxp, fr.end.y - 5 - hh), Vector2(fxp + 3, fr.end.y - 5)]), Color(1.0, 0.5 + 0.2 * k, 0.1, 0.9))
    draw_gate()
    draw_exit()
    for m in monks:
        draw_monk(m)
    for q in particles:
        var k := float(q["life"]) / float(q["max"])
        var p: Vector2 = q["p"]
        match String(q["k"]):
            "smoke":
                fx.draw_circle(p, 4.0 * (1.5 - k), Color(0.9, 0.9, 0.9, 0.6 * k))
            "dirt":
                fx.draw_rect(Rect2(p, Vector2(2, 2)), Color(0.5, 0.35, 0.2, k))
            "drop":
                fx.draw_circle(p, 1.5, Color(0.8, 0.9, 1.0, k))
    for s in souls:
        var st := float(s["t"])
        var sp: Vector2 = s["p"] + Vector2(sin(st * 3.0) * 4.0, -st * 22.0)
        var a := clampf(1.0 - st / 3.0, 0.0, 1.0)
        fx.draw_circle(sp, 7.0, Color(1, 0.75, 0.35, 0.15 * a))
        fx.draw_colored_polygon(_ell(sp, 3.0, 4.0), Color(1.0, 0.45, 0.25, a))
    if not hover.is_empty() and hover["st"] != "gone":
        var hp: Vector2 = hover["p"]
        fx.draw_rect(Rect2(hp.x - 8, hp.y - 19, 16, 20), Color(1, 1, 0.6, 0.8), false, 1.0)


func _ell(c: Vector2, rx: float, ry: float) -> PackedVector2Array:
    var pts := PackedVector2Array()
    for i in range(14):
        var a := TAU * i / 14.0
        pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
    return pts


func draw_gate() -> void:
    var tg := tex_or_null("gate")
    var p := gate
    if tg != null:
        draw_fit(fx, tg, p + Vector2(0, 4), 42.0)
        return
    var red := Color(0.78, 0.16, 0.12)
    fx.draw_rect(Rect2(p.x - 14, p.y - 26, 3, 14), red)
    fx.draw_rect(Rect2(p.x + 11, p.y - 26, 3, 14), red)
    fx.draw_rect(Rect2(p.x - 18, p.y - 30, 36, 4), red)
    fx.draw_rect(Rect2(p.x - 15, p.y - 24, 30, 2), red)
    fx.draw_rect(Rect2(p.x - 11, p.y - 24, 22, 12), Color(0.15, 0.08, 0.06, 0.8))


func draw_exit() -> void:
    var p := exit_p
    var te := tex_or_null("pagoda")
    var glow := 0.5 + 0.5 * sin(t * 3.0)
    fx.draw_circle(p + Vector2(0, -12), 22.0, Color(1, 0.8, 0.4, 0.12 + 0.08 * glow))
    if te != null:
        fx.draw_circle(p + Vector2(0, -20), 30.0, Color(1, 0.85, 0.45, 0.18 + 0.1 * glow))
        draw_fit(fx, te, p + Vector2(0, 2), 54.0)
        return
    var wood := Color(0.55, 0.15, 0.1)
    var roof := Color(0.2, 0.25, 0.3)
    fx.draw_rect(Rect2(p.x - 10, p.y - 14, 20, 14), wood)
    fx.draw_rect(Rect2(p.x - 4, p.y - 10, 8, 10), Color(1, 0.8, 0.4, 0.6 + 0.4 * glow))
    for k in range(3):
        var y := p.y - 14 - k * 9
        var w := 16.0 - k * 3.0
        fx.draw_colored_polygon(PackedVector2Array([Vector2(p.x - w, y), Vector2(p.x - w * 0.6, y - 5), Vector2(p.x + w * 0.6, y - 5), Vector2(p.x + w, y)]), roof)
        if k < 2:
            fx.draw_rect(Rect2(p.x - w * 0.5, y - 9, w, 4), wood)
    fx.draw_line(Vector2(p.x, p.y - 41), Vector2(p.x, p.y - 47), GOLD, 1.5)


func draw_monk(m: Dictionary) -> void:
    var st: String = m["st"]
    if st == "gone" or st == "dead":
        return
    var p: Vector2 = m["p"]
    var d := float(m["dir"])
    var a := 1.0
    var sc := 1.0
    if st == "exit":
        a = 1.0 - float(m["t"]) / 0.8
        sc = 1.0 - float(m["t"]) * 0.5
    var robe := Color(ROBE, a)
    var skin := Color(0.98, 0.8, 0.62, a)
    var dark := Color(0.3, 0.15, 0.08, a)
    if st == "sleep" and tex_or_null("monk_sleep") != null:
        draw_fit(fx, tex_or_null("monk_sleep"), p + Vector2(d * 10.0, 1.0), 24.0, d < 0)
        return
    if st == "sleep":
        fx.draw_colored_polygon(_ell(p + Vector2(d * 10.0, -3.0), 9.0, 3.0), robe)
        fx.draw_circle(p + Vector2(d * 21.0, -4.0), 3.0, skin)
        var z := fmod(t, 2.0)
        fx.draw_string(font_body, p + Vector2(d * 18.0 + z * 4.0, -10.0 - z * 6.0), "z", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(1, 1, 1, 1.0 - z / 2.0))
        return
    var walking := st == "walk" and freeze_t <= 0.0
    var ph := t * 10.0 + float(m["ph"])
    var bob := absf(sin(ph)) * 0.8 if walking else 0.0
    var q := p + Vector2(0, -bob)
    if draw_monk_sprite(m, q, d, ph, walking, Color(1, 1, 1, a), sc):
        return
    # jambes
    if st == "fall" and not m["kite"]:
        fx.draw_line(q + Vector2(-2, -2), q + Vector2(-3, 0), dark, 1.5)
        fx.draw_line(q + Vector2(2, -2), q + Vector2(3, 0), dark, 1.5)
    else:
        var sw := sin(ph) * 2.0 if walking else 0.0
        fx.draw_line(q + Vector2(-1.5, -2), q + Vector2(-1.5 + sw, 0), dark, 1.6)
        fx.draw_line(q + Vector2(1.5, -2), q + Vector2(1.5 - sw, 0), dark, 1.6)
    var h := 11.0 * sc
    fx.draw_colored_polygon(PackedVector2Array([q + Vector2(-4.5 * sc, -1.5), q + Vector2(4.5 * sc, -1.5), q + Vector2(3 * sc, -h), q + Vector2(-3 * sc, -h)]), robe)
    fx.draw_line(q + Vector2(-3 * sc, -h + 1), q + Vector2(3.5 * sc, -4), Color(0.75, 0.15, 0.1, a), 1.5)
    var hp := q + Vector2(0, -h - 2.6 * sc)
    fx.draw_circle(hp, 3.3 * sc, skin)
    fx.draw_circle(hp + Vector2(d * 1.5, -0.3), 0.6, dark)
    # rôles
    var hand := q + Vector2(d * 4.0, -7.0)
    match st:
        "fall":
            fx.draw_line(q + Vector2(-3, -9), q + Vector2(-5, -15), skin, 1.4)
            fx.draw_line(q + Vector2(3, -9), q + Vector2(5, -15), skin, 1.4)
        "gong":
            var gp := q + Vector2(d * 9.0, -9.0)
            fx.draw_line(gp + Vector2(-5, -6), gp + Vector2(5, -6), Color(0.4, 0.2, 0.1), 1.5)
            fx.draw_circle(gp, 5.0, GOLD.darkened(0.1))
            fx.draw_circle(gp, 2.5, GOLD.lightened(0.2))
            var sw2 := sin(t * 6.0) * 0.6
            fx.draw_line(hand, hand + Vector2(d * 4.0, -3.0).rotated(sw2), Color(0.4, 0.2, 0.1), 1.5)
            if fmod(t * 6.0, TAU) < 0.6:
                fx.draw_arc(gp, 8.0, 0, TAU, 16, Color(1, 0.9, 0.5, 0.6), 1.0)
        "build":
            fx.draw_line(hand + Vector2(-d * 6.0, 2.0), hand + Vector2(d * 4.0, -2.0), Color(0.45, 0.68, 0.25), 2.0)
        "mine":
            var ang := -0.6 + sin(float(m["t"]) / 0.38 * PI) * 1.4
            var tip := hand + Vector2(d * 7.0, 0).rotated(ang * d)
            fx.draw_line(hand, tip, Color(0.4, 0.25, 0.12), 1.5)
            fx.draw_line(tip + Vector2(0, -3).rotated(ang * d), tip + Vector2(0, 3).rotated(ang * d), Color(0.7, 0.72, 0.75), 1.8)
        "dig":
            var dy := sin(float(m["t"]) / 0.3 * PI) * 3.0
            fx.draw_line(q + Vector2(d * 3, -9 + dy), q + Vector2(d * 3, 2 + dy), Color(0.4, 0.25, 0.12), 1.5)
            fx.draw_rect(Rect2(q.x + d * 3 - 2, q.y + dy, 4, 3), Color(0.7, 0.72, 0.75))
        "drum":
            fx.draw_rect(Rect2(q.x + d * 4 - 4, q.y - 8, 8, 7), Color(0.75, 0.2, 0.12))
            fx.draw_line(Vector2(q.x + d * 4 - 4, q.y - 8), Vector2(q.x + d * 4 + 4, q.y - 8), Color(0.95, 0.9, 0.8), 1.5)
            var up := 2.0 * absf(sin(t * 14.0))
            fx.draw_line(q + Vector2(-2, -8), q + Vector2(d * 2, -10 - up), skin, 1.3)
    if m["kite"]:
        var kp := q + Vector2(-d * 6.0, -24.0 if st == "fall" else -20.0) + Vector2(sin(t * 3.0) * 2.0, 0)
        fx.draw_line(hand, kp, Color(1, 1, 1, 0.5 * a), 0.8)
        fx.draw_colored_polygon(PackedVector2Array([kp + Vector2(0, -6), kp + Vector2(4, 0), kp + Vector2(0, 6), kp + Vector2(-4, 0)]), Color(0.9, 0.25, 0.3, a))
    if m["sleeper"]:
        fx.draw_string(font_body, hp + Vector2(-3, -6), "z", HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color(1, 1, 1, 0.8))


func draw_monk_sprite(m: Dictionary, q: Vector2, d: float, ph: float, walking: bool, mod: Color, sc: float) -> bool:
    # images facultatives : monk_walk1/monk_walk2, monk_fall, monk_kite, monk_<rôle>
    var st: String = m["st"]
    var key := "monk_" + st
    var rot := 0.0
    match st:
        "walk", "exit":
            key = "monk_walk2" if walking and sin(ph) < 0.0 and tex_or_null("monk_walk2") != null else "monk_walk1"
        "fall":
            key = "monk_kite" if m["kite"] else "monk_fall"
        "mine", "dig", "build":
            rot = sin(t * 9.0) * 0.08 * d
        "drum":
            q.y -= absf(sin(t * 14.0)) * 1.2
    var tx := tex_or_null(key)
    if tx == null:
        return false
    var h := 26.0 * sc
    if key == "monk_kite":
        h = 34.0
    draw_fit(fx, tx, q + Vector2(0, 1), h, d < 0, rot, mod)
    if m["kite"] and key != "monk_kite":
        var kt := tex_or_null("kite")
        var kp := q + Vector2(-d * 7.0, -26.0) + Vector2(sin(t * 3.0) * 2.0, 0)
        fx.draw_line(q + Vector2(d * 3.0, -10.0), kp, Color(1, 1, 1, 0.5 * mod.a), 0.8)
        if kt != null:
            draw_fit(fx, kt, kp, 14.0, false, sin(t * 3.0) * 0.2, mod, true)
        else:
            fx.draw_colored_polygon(PackedVector2Array([kp + Vector2(0, -6), kp + Vector2(4, 0), kp + Vector2(0, 6), kp + Vector2(-4, 0)]), Color(0.9, 0.25, 0.3, mod.a))
    if m["sleeper"]:
        fx.draw_string(font_body, q + Vector2(-3, -26), "z", HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color(1, 1, 1, 0.8))
    return true


# =====================================================================
# Interface
# =====================================================================

func make_theme() -> Theme:
    var th := Theme.new()
    th.default_font = font_body
    th.default_font_size = 22
    th.set_color("font_color", "Label", INK)
    var b := box(BTN, 14)
    b.content_margin_left = 10
    b.content_margin_right = 10
    b.content_margin_top = 6
    b.content_margin_bottom = 6
    var pr := b.duplicate()
    pr.bg_color = BTN.darkened(0.3)
    var dis := b.duplicate()
    dis.bg_color = Color(0.3, 0.24, 0.2)
    dis.border_color = Color(0.5, 0.42, 0.3)
    for st in ["normal", "hover"]:
        th.set_stylebox(st, "Button", b)
    th.set_stylebox("pressed", "Button", pr)
    th.set_stylebox("disabled", "Button", dis)
    th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
    for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
        th.set_color(k, "Button", Color(1, 0.95, 0.85))
    th.set_color("font_disabled_color", "Button", Color(0.65, 0.58, 0.5))
    UiKit.skin_theme(th)
    return th


func box(fill := PANEL, radius := 14) -> StyleBoxFlat:
    var sb := StyleBoxFlat.new()
    sb.bg_color = fill
    sb.border_color = GOLD
    sb.set_border_width_all(2)
    sb.set_corner_radius_all(radius)
    sb.set_content_margin_all(8)
    sb.shadow_color = Color(0, 0, 0, 0.35)
    sb.shadow_size = 5
    return sb


func label(text: String, sz := 22, color := INK) -> Label:
    var l := Label.new()
    l.text = text
    l.add_theme_font_size_override("font_size", sz)
    l.add_theme_color_override("font_color", color)
    return l


func add_text(v: Control, text: String, sz := 21, color := INK) -> Label:
    var l := label(text, sz, color)
    l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    l.custom_minimum_size.x = 600
    v.add_child(l)
    return l


func button(text: String, action: Callable) -> Button:
    var b := Button.new()
    b.text = text
    b.pressed.connect(func():
        sfx.play("click")
        action.call())
    var ik: String = {"Menu": "menu", "Niveaux": "levels", "Rejouer": "restart", "−": "minus", "+": "plus"}.get(text, "")
    if ik != "":
        UiKit.iconize(b, ik)
    return b


func build_ui() -> void:
    var layer := CanvasLayer.new()
    layer.layer = 1
    add_child(layer)
    ui = Control.new()
    ui.set_anchors_preset(Control.PRESET_FULL_RECT)
    ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
    ui.theme = make_theme()
    layer.add_child(ui)

    var tm := MarginContainer.new()
    tm.set_anchors_preset(Control.PRESET_TOP_WIDE)
    for side in ["left", "right", "top"]:
        tm.add_theme_constant_override("margin_" + side, 10)
    tm.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var top := HBoxContainer.new()
    top.add_theme_constant_override("separation", 10)
    top.mouse_filter = Control.MOUSE_FILTER_IGNORE
    tm.add_child(top)
    top.add_child(button("Menu", func():
        save_game()
        App.go_menu()))
    var tv := VBoxContainer.new()
    tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
    top.add_child(tv)
    l_title = label("", 22, GOLD)
    l_title.add_theme_font_override("font", font_title)
    l_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    tv.add_child(l_title)
    l_count = label("", 17, INK)
    l_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    tv.add_child(l_count)
    top.add_child(button("Niveaux", open_levels))
    ui.add_child(tm)

    toast_label = label("", 18, INK)
    toast_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
    toast_label.offset_top = 96
    toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    toast_label.add_theme_color_override("font_outline_color", Color(0.15, 0.06, 0.03))
    toast_label.add_theme_constant_override("outline_size", 6)
    toast_label.modulate.a = 0.0
    toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    ui.add_child(toast_label)

    var bm := MarginContainer.new()
    bm.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
    bm.offset_top = -236
    for side in ["left", "right", "bottom"]:
        bm.add_theme_constant_override("margin_" + side, 8)
    var col := VBoxContainer.new()
    col.add_theme_constant_override("separation", 8)
    bm.add_child(col)
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 5)
    col.add_child(row)
    for r in Data.ROLES:
        var id: String = r["id"]
        var b := Button.new()
        b.custom_minimum_size = Vector2(94, 120)
        b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        b.toggle_mode = true
        var ic := RoleIcon.new()
        ic.game = self
        ic.id = id
        ic.set_anchors_preset(Control.PRESET_FULL_RECT)
        ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
        b.add_child(ic)
        b.gui_input.connect(func(ev: InputEvent): role_gui_input(ev, id))
        b.pressed.connect(func():
            if drag_role != "":
                return
            sfx.play("click")
            if int(roles[id]) > 0:
                sel = id
                toast(r["name"] + " : " + r["desc"])
            refresh_ui())
        row.add_child(b)
        role_btns[id] = b
    var row2 := HBoxContainer.new()
    row2.add_theme_constant_override("separation", 6)
    col.add_child(row2)
    var bmin := button("−", func():
        rate = minf(3.4, rate + 0.2)
        refresh_ui())
    bmin.custom_minimum_size = Vector2(64, 76)
    bmin.add_theme_font_size_override("font_size", 30)
    row2.add_child(bmin)
    l_rate = label("", 16, INK)
    l_rate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    l_rate.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    l_rate.custom_minimum_size = Vector2(110, 76)
    row2.add_child(l_rate)
    var bplus := button("+", func():
        rate = maxf(0.6, rate - 0.2)
        refresh_ui())
    bplus.custom_minimum_size = Vector2(64, 76)
    bplus.add_theme_font_size_override("font_size", 30)
    row2.add_child(bplus)
    b_pause = button("Pause", func():
        paused = not paused
        refresh_ui())
    b_pause.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    b_pause.custom_minimum_size.y = 76
    row2.add_child(b_pause)
    b_speed = button("×1", func():
        speed = 3 if speed == 1 else 1
        refresh_ui())
    b_speed.custom_minimum_size = Vector2(84, 76)
    row2.add_child(b_speed)
    UiKit.iconize(b_pause, "pause", 76.0)
    b_pause.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    UiKit.iconize(b_speed, "fast", 76.0)
    var br := button("Rejouer", restart)
    br.custom_minimum_size = Vector2(120, 76)
    row2.add_child(br)
    ui.add_child(bm)

    drag_layer = Control.new()
    drag_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
    drag_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
    drag_layer.draw.connect(_draw_drag)
    ui.add_child(drag_layer)
    sheet_layer = Control.new()
    sheet_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
    sheet_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
    ui.add_child(sheet_layer)


func refresh_ui() -> void:
    if l_title == null:
        return
    l_title.text = "%d · %s" % [lvl_i + 1, lvl.get("name", "")]
    for id in role_btns:
        var b: Button = role_btns[id]
        b.button_pressed = id == sel
        b.disabled = int(roles.get(id, 0)) <= 0
        b.get_child(0).queue_redraw()
    l_rate.text = "Débit\n1 toutes les %.1f s" % rate
    if b_pause.icon != null:
        b_pause.icon = UiKit.tex("ic_play" if paused else "ic_pause")
        b_speed.modulate = Color(1.3, 1.15, 0.6) if speed > 1 else Color.WHITE
    else:
        b_pause.text = "Reprendre" if paused else "Pause"
        b_speed.text = "×%d" % speed
    refresh_counts()


func refresh_counts() -> void:
    if l_count == null or lvl.is_empty():
        return
    var out := spawned - saved - lost
    l_count.text = "Dehors %d · Sauvés %d / %d (objectif %d) · Envolés %d" % [out, saved, int(lvl["n"]), int(lvl["need"]), lost]


func toast(text: String) -> void:
    toast_label.text = text
    if toast_tw != null:
        toast_tw.kill()
    toast_tw = create_tween()
    toast_tw.tween_property(toast_label, "modulate:a", 1.0, 0.2)
    toast_tw.tween_interval(2.4)
    toast_tw.tween_property(toast_label, "modulate:a", 0.0, 0.4)


func close_sheet() -> void:
    for c in sheet_layer.get_children():
        c.queue_free()


func make_sheet(title: String) -> VBoxContainer:
    close_sheet()
    var dim := ColorRect.new()
    dim.color = Color(0, 0, 0, 0.5)
    dim.set_anchors_preset(Control.PRESET_FULL_RECT)
    sheet_layer.add_child(dim)
    var panel := PanelContainer.new()
    panel.add_theme_stylebox_override("panel", UiKit.panel_or(box(PANEL, 22)))
    panel.set_anchors_preset(Control.PRESET_CENTER)
    panel.offset_left = -330
    panel.offset_right = 330
    panel.grow_vertical = Control.GROW_DIRECTION_BOTH
    panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
    sheet_layer.add_child(panel)
    var m := MarginContainer.new()
    for side in ["left", "right", "top", "bottom"]:
        m.add_theme_constant_override("margin_" + side, 10)
    panel.add_child(m)
    var v := VBoxContainer.new()
    v.add_theme_constant_override("separation", 12)
    m.add_child(v)
    var tl := label(title, 32, GOLD)
    tl.add_theme_font_override("font", font_title)
    v.add_child(tl)
    return v


func show_tip() -> void:
    var v := make_sheet("%d · %s" % [lvl_i + 1, lvl["name"]])
    add_text(v, lvl["tip"], 21)
    add_text(v, "%d moines sortiront. Il en faut %d à la pagode." % [int(lvl["n"]), int(lvl["need"])], 18, Color(INK, 0.75))
    if lvl_i <= 1:
        add_text(v, "Gestes : tire une icône de rôle vers le haut jusqu'à un moine (le temps ralentit pendant que tu vises). Doigt posé sur le décor : tout accélère. Glisse sur la porte : plus ou moins de moines. Deux doigts : zoom ; double toucher : vue entière.", 17, GOLD)
    var b := button("C'est parti", begin)
    b.custom_minimum_size.y = 64
    v.add_child(b)


func open_levels() -> void:
    running = false
    var v := make_sheet("La Procession des Moines")
    add_text(v, "Les moines marchent droit devant eux, sans réfléchir. Donne-leur un rôle en touchant un bouton puis un moine, et guide-les jusqu'à la pagode.", 18, Color(INK, 0.85))
    var g := GridContainer.new()
    g.columns = 2
    g.add_theme_constant_override("h_separation", 8)
    g.add_theme_constant_override("v_separation", 8)
    v.add_child(g)
    for i in range(Data.LEVELS.size()):
        var L: Dictionary = Data.LEVELS[i]
        var best := int(S["best"].get(str(i), -1))
        var mark := "" if best < 0 else ("  ✓" if best >= int(L["need"]) else "  …")
        var b := button("%d · %s%s" % [i + 1, L["name"], mark], func():
            load_level(i)
            show_tip())
        b.custom_minimum_size = Vector2(300, 62)
        b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        b.add_theme_font_size_override("font_size", 18)
        g.add_child(b)
    var hs := HBoxContainer.new()
    v.add_child(hs)
    for it in [["music", "Musique"], ["sound", "Sons"]]:
        var key: String = it[0]
        var cb := CheckButton.new()
        cb.text = it[1]
        cb.button_pressed = S["settings"][key]
        cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        cb.toggled.connect(func(on: bool):
            S["settings"][key] = on
            if key == "music":
                sfx.set_music(on)
            else:
                sfx.sound_on = on
            save_game())
        hs.add_child(cb)


class RoleIcon extends Control:
    const Data := preload("res://games/procession/data.gd")
    var game
    var id := ""

    func _draw() -> void:
        var n: int = game.roles.get(id, 0)
        var c := size / 2.0 + Vector2(0, -12)
        var col := Color(1, 0.95, 0.85) if n > 0 else Color(0.7, 0.62, 0.55)
        var tr: Texture2D = game.tex_or_null("role_" + id)
        if tr != null:
            draw_texture_rect(tr, Rect2(c - Vector2(26, 26), Vector2(52, 52)), false, Color(1, 1, 1, 1.0 if n > 0 else 0.4))
        else:
            match id:
                "gong":
                    draw_circle(c, 15, Color(1, 0.8, 0.36, 0.9 if n > 0 else 0.3))
                    draw_circle(c, 7, Color(1, 0.92, 0.6, 0.9 if n > 0 else 0.3))
                "build":
                    for k in range(4):
                        draw_rect(Rect2(c.x - 18 + k * 9, c.y + 10 - k * 7, 10, 5), Color(0.45, 0.7, 0.25, 1.0 if n > 0 else 0.35))
                "kite":
                    draw_colored_polygon(PackedVector2Array([c + Vector2(0, -16), c + Vector2(11, 0), c + Vector2(0, 16), c + Vector2(-11, 0)]), Color(0.9, 0.3, 0.35, 1.0 if n > 0 else 0.35))
                "mine":
                    draw_line(c + Vector2(-12, 12), c + Vector2(10, -10), col, 3)
                    draw_arc(c + Vector2(10, -10), 10, PI * 0.6, PI * 1.6, 8, Color(0.75, 0.78, 0.82, 1.0 if n > 0 else 0.35), 3)
                "dig":
                    draw_line(c + Vector2(0, -16), c + Vector2(0, 8), col, 3)
                    draw_rect(Rect2(c.x - 7, c.y + 6, 14, 10), Color(0.75, 0.78, 0.82, 1.0 if n > 0 else 0.35))
                "sleep":
                    draw_colored_polygon(PackedVector2Array([c + Vector2(-18, 4), c + Vector2(14, 4), c + Vector2(14, 10), c + Vector2(-18, 10)]), Color(0.97, 0.56, 0.12, 1.0 if n > 0 else 0.35))
                    draw_string(game.font_body, c + Vector2(4, -4), "z z", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col)
                "drum":
                    draw_rect(Rect2(c.x - 14, c.y - 10, 28, 22), Color(0.8, 0.22, 0.14, 1.0 if n > 0 else 0.35))
                    draw_rect(Rect2(c.x - 14, c.y - 12, 28, 4), Color(0.95, 0.9, 0.8, 1.0 if n > 0 else 0.35))
        var nm := ""
        for r in Data.ROLES:
            if r["id"] == id:
                nm = r["name"]
        var f: Font = game.font_body
        var w := f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
        draw_string(f, Vector2(size.x / 2.0 - w / 2.0, size.y - 30), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col)
        var ns := str(n)
        var w2 := f.get_string_size(ns, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
        draw_string(f, Vector2(size.x / 2.0 - w2 / 2.0, size.y - 8), ns, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 0.8, 0.36) if n > 0 else col)
