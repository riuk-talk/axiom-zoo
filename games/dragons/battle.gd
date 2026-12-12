extends Node2D
# La Bataille des Petits Dragons : artillerie au tour par tour sur terrain destructible.
# Des dragons serpentins rampent, creusent, tirent avec le vent et finissent en lanterne.

const Data := preload("res://games/dragons/data.gd")
const UiKit := preload("res://shared/ui/ui_kit.gd")
const Terrain := preload("res://games/dragons/terrain.gd")
const Sfx := preload("res://games/dragons/sfx.gd")

const SAVE := "user://dragons.json"
const W := 1800.0
const H := 1500.0
const WATER := 1420.0
const G := 520.0
const SEGS := 8
const SPACING := 6.5
const INK := Color(1.0, 0.97, 0.9)
const GOLD := Color(1.0, 0.82, 0.38)
const PANEL := Color(0.16, 0.08, 0.07, 0.96)
const BTN := Color(0.62, 0.16, 0.12)

var S := {}
var sfx: Sfx
var font_title: Font
var font_body: Font
var terrain: Terrain
var fx: Node2D
var water: Node2D
var cam: Camera2D
var bg: Control
var theme_d: Dictionary = {}

# partie
var phase := "setup"
var teams: Array = []
var dragons: Array = []
var cur_team := -1
var cur: Dictionary = {}
var wind := 0.0
var projectiles: Array = []
var particles: Array = []
var floats: Array = []
var souls: Array = []
var spawn_q: Array = []
var t := 0.0
var shake := 0.0
var retreat_t := 0.0
var dying_t := 0.0
var acted := false
var digging := {}
var gliding := false

# contrôle
var move_dir := 0
var aiming := false
var aim_dir := Vector2.RIGHT
var aim_pow := 0.0
var panning := false
var pan_t := 0.0
var overview := false
var user_zoom := 1.5            # zoom choisi au pincement
var touches := {}               # doigts posés (index -> position écran)
var pinch_d := 0.0
var pinch_mid := Vector2.ZERO
var g_mode := ""                # geste à un doigt : "", "wait", "aim", "pan", "walk", "wheel", "none"
var g_start := Vector2.ZERO
var g_time := 0.0
var g_last_tap := -10.0
var g_moved := false
var aim_armed := false   # une arme a été choisie ce tour : glisser = viser ; sinon glisser = marcher
var b_cancel: Button
var wheel: Control
var wheel_sel := -1
var target_mark := Vector2(-1, -1)

# IA
var ai := {}

# interface
var ui: Control
var top_bar: Control
var bars: Control
var wind_ic: Control
var banner: Label
var hint: Label
var bottom: Control
var b_weapon: Button
var b_use: Button
var sheet_layer: Control
var b_menu: Button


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
    terrain = Terrain.new()
    add_child(terrain)
    fx = Node2D.new()
    fx.draw.connect(_draw_fx)
    add_child(fx)
    water = Node2D.new()
    water.draw.connect(_draw_water)
    add_child(water)
    cam = Camera2D.new()
    cam.zoom = Vector2(1.5, 1.5)
    cam.position = Vector2(W / 2.0, 900)
    add_child(cam)
    cam.make_current()
    build_ui()
    theme_d = Data.THEMES[randi() % Data.THEMES.size()]
    terrain.setup(Vector2(W, H), WATER, theme_d, randi())
    open_setup()


func save_game() -> void:
    var f := FileAccess.open(SAVE, FileAccess.WRITE)
    if f != null:
        f.store_string(JSON.stringify(S))


func load_save() -> void:
    S = {"v": 1, "wins": 0, "losses": 0, "games": 0, "mode": 1, "count": 3, "settings": {"music": true, "sound": true}}
    if FileAccess.file_exists(SAVE):
        var d: Variant = JSON.parse_string(FileAccess.open(SAVE, FileAccess.READ).get_as_text())
        if d is Dictionary:
            for k in d:
                S[k] = d[k]


# =====================================================================
# Mise en place
# =====================================================================

func start_battle(mode_i: int, count: int, theme_i: int) -> void:
    S["mode"] = mode_i
    S["count"] = count
    save_game()
    close_sheet()
    theme_d = Data.THEMES[theme_i if theme_i >= 0 else randi() % Data.THEMES.size()]
    terrain.setup(Vector2(W, H), WATER, theme_d, randi())
    teams.clear()
    dragons.clear()
    projectiles.clear()
    particles.clear()
    souls.clear()
    var ai_lvl: int = Data.MODES[mode_i]["ai"]
    var order: Array = [0, 1, 2, 3]
    order.shuffle()
    var names: Array = Data.NAMES.duplicate()
    names.shuffle()
    for ti in range(2):
        var td: Dictionary = Data.TEAMS[order[ti]]
        var ammo := {}
        for w in Data.WEAPONS:
            ammo[w["id"]] = w["ammo"]
        teams.append({"id": td["id"], "name": td["name"], "c": td["c"], "belly": td["belly"], "ai": (ai_lvl if ti == 1 else -1), "next": 0, "ammo": ammo, "sel": 0})
    var xs: Array = []
    for i in range(count * 2):
        var x := 0.0
        for tries in range(60):
            x = randf_range(90, W - 90)
            var ok := true
            for o in xs:
                if absf(o - x) < 110.0:
                    ok = false
            var sy := terrain.surface_y(x, 60.0)
            if sy > WATER - 40.0:
                ok = false
            if ok:
                break
        xs.append(x)
    for i in range(xs.size()):
        var ti := i % 2
        var x2: float = xs[i]
        var y := terrain.surface_y(x2, 60.0) - 12.0
        var d := {"name": names[i % names.size()], "team": ti, "hp": 100, "p": Vector2(x2, y), "v": Vector2.ZERO, "air": true,
            "face": 1 if x2 < W / 2.0 else -1, "trail": [], "alive": true, "gone": false, "drown": false, "dying": false,
            "say": "", "say_t": 0.0, "hurt_t": 0.0, "walk": 0.0, "shown": 100.0}
        dragons.append(d)
    phase = "intro"
    cur_team = randi() % 2
    S["games"] = int(S["games"]) + 1
    await get_tree().create_timer(1.2).timeout
    next_turn(false)


func team_alive(ti: int) -> int:
    var n := 0
    for d in dragons:
        if d["team"] == ti and d["alive"]:
            n += 1
    return n


func team_hp(ti: int) -> int:
    var n := 0
    for d in dragons:
        if d["team"] == ti and d["alive"]:
            n += int(d["hp"])
    return n


func next_turn(advance := true) -> void:
    aim_armed = false
    # victoire ?
    var alive_teams: Array = []
    for ti in range(teams.size()):
        if team_alive(ti) > 0:
            alive_teams.append(ti)
    if alive_teams.size() <= 1:
        game_over(alive_teams[0] if alive_teams.size() == 1 else -1)
        return
    if advance:
        cur_team = (cur_team + 1) % teams.size()
    while team_alive(cur_team) == 0:
        cur_team = (cur_team + 1) % teams.size()
    var tm: Dictionary = teams[cur_team]
    var mine: Array = dragons.filter(func(d): return d["team"] == cur_team and d["alive"])
    cur = mine[int(tm["next"]) % mine.size()]
    tm["next"] = int(tm["next"]) + 1
    wind = snappedf(randf_range(-1.0, 1.0), 0.1)
    acted = false
    aiming = false
    move_dir = 0
    target_mark = Vector2(-1, -1)
    say(cur, Data.START[randi() % Data.START.size()])
    show_banner("%s · %s" % [cur["name"], tm["name"]], tm["c"])
    sfx.play("turn")
    if int(tm["ai"]) >= 0:
        phase = "ai"
        ai = {"t": 0.9, "step": "think", "lvl": int(tm["ai"]), "walked": false}
    else:
        phase = "play"
    refresh_ui()


func game_over(winner: int) -> void:
    phase = "over"
    var human_won := winner >= 0 and int(teams[winner]["ai"]) < 0
    var vs_ai := false
    for tm in teams:
        if int(tm["ai"]) >= 0:
            vs_ai = true
    if vs_ai:
        if human_won:
            S["wins"] = int(S["wins"]) + 1
        else:
            S["losses"] = int(S["losses"]) + 1
    save_game()
    sfx.play("win" if (human_won or not vs_ai) else "lose")
    refresh_ui()
    var v := make_sheet("Victoire !" if winner >= 0 else "Égalité")
    if winner >= 0:
        var tm: Dictionary = teams[winner]
        add_text(v, "Le %s remporte la bataille avec %d dragon%s encore debout." % [tm["name"], team_alive(winner), "s" if team_alive(winner) > 1 else ""], 22)
    else:
        add_text(v, "Plus personne n'est debout. Les ancêtres applaudissent poliment.", 22)
    if vs_ai:
        add_text(v, "Contre l'ordinateur : %d victoire%s, %d défaite%s." % [S["wins"], "s" if int(S["wins"]) > 1 else "", S["losses"], "s" if int(S["losses"]) > 1 else ""], 18, Color(INK, 0.7))
    var h := HBoxContainer.new()
    h.add_theme_constant_override("separation", 10)
    v.add_child(h)
    var a := button("Revanche", func(): start_battle(int(S["mode"]), int(S["count"]), -1))
    a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    a.custom_minimum_size.y = 64
    h.add_child(a)
    var b := button("Autre partie", open_setup)
    b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    b.custom_minimum_size.y = 64
    h.add_child(b)


# =====================================================================
# Boucle
# =====================================================================

func _process(delta: float) -> void:
    t += delta
    var dt := minf(delta, 1.0 / 30.0)
    step_gesture()
    step_dragons(dt)
    step_projectiles(dt)
    step_particles(dt)
    step_spawns(dt)
    step_dig(dt)
    match phase:
        "ai":
            step_ai(dt)
        "flying":
            if calm():
                if acted and cur["alive"] and int(teams[cur_team]["ai"]) < 0 and not cur.get("noretreat", false):
                    phase = "retreat"
                    retreat_t = 3.0
                    refresh_ui()
                else:
                    phase = "settle"
        "retreat":
            retreat_t -= dt
            hint.text = "Repli : tu peux encore bouger (%d s)" % ceili(retreat_t)
            if retreat_t <= 0.0:
                move_dir = 0
                phase = "settle"
                refresh_ui()
        "settle":
            if calm():
                begin_deaths()
        "dying":
            dying_t -= dt
            if dying_t <= 0.0 and calm():
                for d in dragons:
                    if d["dying"]:
                        d["dying"] = false
                        d["gone"] = true
                next_turn()
    update_camera(dt)
    shake = maxf(0.0, shake - dt * 3.0)
    bg.queue_redraw()
    fx.queue_redraw()
    water.queue_redraw()
    bars.queue_redraw()
    wind_ic.queue_redraw()


func calm() -> bool:
    if not projectiles.is_empty() or not spawn_q.is_empty() or not digging.is_empty():
        return false
    for d in dragons:
        if d["gone"]:
            continue
        if d["air"] and not d["drown"]:
            return false
        if d["drown"] and d["p"].y < WATER + 70.0:
            return false
    return true


func begin_deaths() -> void:
    var any := false
    for d in dragons:
        if d["alive"] and int(d["hp"]) <= 0:
            d["alive"] = false
            d["dying"] = true
            d["die_t"] = 0.0
            if not d["drown"]:
                say(d, Data.DEATH[randi() % Data.DEATH.size()])
            any = true
    if any:
        phase = "dying"
        dying_t = 2.2
    else:
        next_turn()


# =====================================================================
# Dragons
# =====================================================================

func step_dragons(dt: float) -> void:
    for d in dragons:
        if d["gone"]:
            continue
        d["say_t"] = maxf(0.0, float(d["say_t"]) - dt)
        d["hurt_t"] = maxf(0.0, float(d["hurt_t"]) - dt)
        d["shown"] = move_toward(float(d["shown"]), float(d["hp"]), dt * 60.0)
        d["walk"] = maxf(0.0, float(d["walk"]) - dt * 3.0)
        if d.get("dying", false):
            d["die_t"] = float(d["die_t"]) + dt
            if float(d["die_t"]) > 1.1 and not d.get("puffed", false):
                d["puffed"] = true
                if not d["drown"]:
                    puff(d)
                    d["gone"] = true
                    d["dying"] = false
            continue
        if d["drown"]:
            d["p"] += Vector2(0, 40.0 * dt)
            if randf() < dt * 8.0:
                particles.append({"k": "bubble", "p": d["p"] + Vector2(randf_range(-8, 8), -6), "v": Vector2(0, -40), "life": 1.2, "max": 1.2, "s": randf_range(2, 4)})
            continue
        if d["air"]:
            fly(d, dt)
        else:
            if not supported(d["p"]):
                d["air"] = true
                d["v"] = Vector2.ZERO
            elif d == cur and (phase == "play" or phase == "retreat") and move_dir != 0:
                walk(d, move_dir, dt)
        var tr: Array = d["trail"]
        if tr.is_empty() or d["p"].distance_to(tr[0]) > 2.0:
            tr.push_front(d["p"])
            if tr.size() > 40:
                tr.pop_back()


func supported(p: Vector2) -> bool:
    return terrain.solid(p + Vector2(0, 11)) or terrain.solid(p + Vector2(5, 11)) or terrain.solid(p + Vector2(-5, 11))


func walk(d: Dictionary, dir: int, dt: float) -> void:
    d["face"] = dir
    var p: Vector2 = d["p"]
    var nx := p.x + dir * 62.0 * dt
    for k in range(9):
        var c := Vector2(nx, p.y - k)
        if terrain.body_free(c):
            d["p"] = c
            d["walk"] = 1.0
            if randf() < dt * 5.0:
                sfx.play("step", randf_range(0.9, 1.2), -16.0)
            return


func jump(d: Dictionary) -> void:
    if d["air"]:
        return
    d["air"] = true
    d["v"] = Vector2(int(d["face"]) * 175.0, -310.0)
    sfx.play("jump")


func fly(d: Dictionary, dt: float) -> void:
    var v: Vector2 = d["v"]
    var glide: bool = d.get("glide", false)
    v.y += (75.0 if glide else G) * dt
    if glide:
        v.y = minf(v.y, 60.0)
        v.x = move_toward(v.x, signf(v.x) * 210.0, dt * 40.0)
    var steps := maxi(1, ceili(v.length() * dt / 3.0))
    var sdt := dt / steps
    for i in range(steps):
        var p: Vector2 = d["p"]
        var np := p + v * sdt
        if terrain.body_free(np):
            d["p"] = np
            continue
        # collision : sol ?
        if v.y > 0.0 and not terrain.body_free(Vector2(p.x, np.y)):
            var spd := v.length()
            if spd > 470.0 and not glide:
                hurt(d, int((spd - 470.0) / 7.0), true)
            d["air"] = false
            d["glide"] = false
            v = Vector2.ZERO
            for k in range(20):
                if terrain.body_free(d["p"]):
                    break
                d["p"] += Vector2(0, -1)
            break
        if not terrain.body_free(Vector2(np.x, p.y)):
            v.x *= -0.35
            if glide:
                d["glide"] = false
        if not terrain.body_free(Vector2(p.x, np.y)):
            v.y = 0.0 if v.y < 0.0 else v.y * -0.2
    d["v"] = v
    var pp: Vector2 = d["p"]
    if pp.y > WATER + 6.0 or pp.x < -60.0 or pp.x > W + 60.0:
        if pp.x < -60.0 or pp.x > W + 60.0:
            d["p"] = Vector2(clampf(pp.x, -40.0, W + 40.0), WATER + 8.0)
        drown(d)


func drown(d: Dictionary) -> void:
    if d["drown"]:
        return
    d["drown"] = true
    d["air"] = false
    d["hp"] = 0
    d["glide"] = false
    say(d, Data.DROWN[randi() % Data.DROWN.size()])
    sfx.play("splash")
    for i in range(14):
        particles.append({"k": "drop", "p": Vector2(d["p"].x, WATER), "v": Vector2(randf_range(-120, 120), randf_range(-320, -120)), "life": 0.9, "max": 0.9, "s": randf_range(2, 4)})


func hurt(d: Dictionary, dmg: int, silent := false) -> void:
    if dmg <= 0 or not d["alive"] or d["drown"]:
        return
    d["hp"] = maxi(0, int(d["hp"]) - dmg)
    d["hurt_t"] = 0.6
    floats.append({"text": "-%d" % dmg, "p": d["p"] + Vector2(0, -40), "t": 1.6, "c": teams[int(d["team"])]["c"]})
    if not silent or randf() < 0.5:
        say(d, Data.HURT[randi() % Data.HURT.size()])
    sfx.play("squeak", randf_range(1.1, 1.6))


func say(d: Dictionary, text: String) -> void:
    d["say"] = text
    d["say_t"] = 2.2


func puff(d: Dictionary) -> void:
    sfx.play("puff")
    for i in range(18):
        var a := randf() * TAU
        particles.append({"k": "smoke", "p": d["p"], "v": Vector2(cos(a), sin(a)) * randf_range(30, 110), "life": 1.2, "max": 1.2, "s": randf_range(8, 16)})
    souls.append({"p": d["p"], "name": d["name"], "c": teams[int(d["team"])]["c"], "t": 0.0})


# =====================================================================
# Armes
# =====================================================================

func weapon() -> Dictionary:
    return Data.WEAPONS[int(teams[cur_team]["sel"])]


func ammo_of(id: String) -> int:
    return int(teams[cur_team]["ammo"][id])


func fire() -> void:
    if phase != "play" and phase != "ai":
        return
    var w := weapon()
    var id: String = w["id"]
    if ammo_of(id) == 0:
        return
    if ammo_of(id) > 0:
        teams[cur_team]["ammo"][id] = ammo_of(id) - 1
    aiming = false
    acted = true
    move_dir = 0
    cur["noretreat"] = false
    var p: Vector2 = cur["p"]
    var dir := aim_dir.normalized()
    if absf(dir.x) > 0.05:
        cur["face"] = 1 if dir.x > 0.0 else -1
    match id:
        "rocket", "mochi", "lantern", "dimsum", "shuriken":
            var pw := 1.0 if id == "shuriken" else maxf(0.12, aim_pow)
            projectiles.append({"id": id, "w": w, "p": p + dir * 18.0, "v": dir * float(w["speed"]) * pw, "t": 0.0,
                "fuse": float(w.get("fuse", 0.0)), "owner": cur, "rot": 0.0})
            sfx.play("launch" if id != "shuriken" else "whoosh", 1.0 if id != "dimsum" else 0.7)
        "kites":
            for i in range(4):
                spawn_q.append({"at": 0.35 * i + 0.4, "p": Vector2(target_mark.x - 90.0 + i * 60.0, cam.get_screen_center_position().y - 900.0)})
            sfx.play("kite")
        "gong":
            sfx.play("gong")
            particles.append({"k": "ring", "p": p, "v": Vector2.ZERO, "life": 0.6, "max": 0.6, "s": float(w["r"])})
            blast(p, float(w["r"]), int(w["dmg"]), float(w["push"]), false, cur)
            shake = 1.0
        "tail":
            sfx.play("whoosh", 0.7)
            var f := int(cur["face"])
            for d in dragons:
                if d == cur or not d["alive"]:
                    continue
                var rel: Vector2 = d["p"] - p
                if absf(rel.y) < 34.0 and rel.x * f > -6.0 and absf(rel.x) < float(w["r"]):
                    hurt(d, int(w["dmg"]))
                    d["v"] = Vector2(f * float(w["push"]), -float(w["push"]) * 0.55)
                    d["air"] = true
                    sfx.play("boom", 1.6, -6.0)
        "fire":
            digging = {"dir": dir, "left": 190.0, "acc": 0.0}
            sfx.play("fire")
        "glider":
            cur["air"] = true
            cur["glide"] = true
            cur["v"] = Vector2(dir.x * 220.0, minf(dir.y * 220.0, -60.0))
            sfx.play("whoosh")
        "skip":
            say(cur, "Zzz…")
            cur["noretreat"] = true
    phase = "flying"
    refresh_ui()


func step_spawns(dt: float) -> void:
    for s in spawn_q:
        s["at"] = float(s["at"]) - dt
    var ready: Array = spawn_q.filter(func(s): return s["at"] <= 0.0)
    spawn_q = spawn_q.filter(func(s): return s["at"] > 0.0)
    var kw: Dictionary = Data.WEAPONS[5]
    for s in ready:
        projectiles.append({"id": "kitebomb", "w": {"grav": 0.6, "wind": 0.6, "r": kw["r"], "dmg": kw["dmg"], "push": kw["push"]},
            "p": s["p"], "v": Vector2(0, 220), "t": 0.0, "fuse": 0.0, "owner": {}, "rot": 0.0})


func step_dig(dt: float) -> void:
    if digging.is_empty():
        return
    var dir: Vector2 = digging["dir"]
    var step := 70.0 * dt
    digging["left"] = float(digging["left"]) - step
    digging["acc"] = float(digging["acc"]) + step
    if float(digging["acc"]) >= 7.0:
        digging["acc"] = 0.0
        terrain.carve(cur["p"] + dir * 12.0, 15.0)
        for i in range(2):
            particles.append({"k": "fire", "p": cur["p"] + dir * 16.0, "v": dir.rotated(randf_range(-0.5, 0.5)) * randf_range(60, 140), "life": 0.4, "max": 0.4, "s": randf_range(4, 8)})
    var np: Vector2 = cur["p"] + dir * step
    if terrain.body_free(np, 7.0):
        cur["p"] = np
        cur["walk"] = 1.0
    if float(digging["left"]) <= 0.0 or not cur["alive"]:
        digging = {}
        cur["air"] = not supported(cur["p"])


func step_projectiles(dt: float) -> void:
    var done: Array = []
    for pr in projectiles:
        var w: Dictionary = pr["w"]
        pr["t"] = float(pr["t"]) + dt
        var v: Vector2 = pr["v"]
        v.y += G * float(w.get("grav", 1.0)) * dt
        v.x += wind * float(w.get("wind", 0.0)) * 170.0 * dt
        if pr["id"] == "lantern":
            v = v.limit_length(430.0)
        pr["rot"] = float(pr["rot"]) + dt * (18.0 if pr["id"] == "shuriken" else 4.0)
        var steps := maxi(1, ceili(v.length() * dt / 4.0))
        var sdt := dt / steps
        var boom := false
        for i in range(steps):
            var p: Vector2 = pr["p"]
            var np := p + v * sdt
            var hit_d := false
            for d in dragons:
                if not d["alive"] or d["drown"]:
                    continue
                if d == pr["owner"] and float(pr["t"]) < 0.3:
                    continue
                if np.distance_to(d["p"]) < 13.0:
                    hit_d = true
            if terrain.solid(np) or hit_d:
                if w.has("bounce") and not hit_d:
                    var n := terrain.normal_at(np)
                    v = v.bounce(n) * float(w["bounce"])
                    if v.length() > 60.0:
                        sfx.play("bounce", randf_range(0.9, 1.2), -6.0)
                    if v.length() < 25.0:
                        v = Vector2.ZERO
                    break
                elif w.has("bounce"):
                    v *= -0.3
                    break
                pr["p"] = np
                boom = true
                break
            pr["p"] = np
        pr["v"] = v
        var pp: Vector2 = pr["p"]
        if pr["id"] == "rocket" and randf() < 0.7:
            particles.append({"k": "spark", "p": pp, "v": -v.normalized() * 40.0 + Vector2(randf_range(-20, 20), randf_range(-20, 20)), "life": 0.35, "max": 0.35, "s": 2.5})
        if w.has("fuse") and float(pr["fuse"]) > 0.0:
            pr["fuse"] = float(pr["fuse"]) - dt
            if float(pr["fuse"]) <= 0.0:
                boom = true
        if boom:
            blast(pp, float(w["r"]), int(w["dmg"]), float(w["push"]), true, {})
            done.append(pr)
        elif pp.y > WATER + 10.0 or pp.x < -400.0 or pp.x > W + 400.0 or pp.y < -2500.0:
            if pp.y > WATER:
                sfx.play("splash", 1.4, -6.0)
                for i in range(6):
                    particles.append({"k": "drop", "p": Vector2(pp.x, WATER), "v": Vector2(randf_range(-80, 80), randf_range(-220, -80)), "life": 0.7, "max": 0.7, "s": 2.5})
            if int(teams[cur_team]["ai"]) < 0 and randf() < 0.5 and cur["alive"]:
                say(cur, Data.MISS[randi() % Data.MISS.size()])
            done.append(pr)
    for pr in done:
        projectiles.erase(pr)


func blast(c: Vector2, r: float, dmg: int, push: float, dig: bool, skip: Dictionary) -> void:
    if dig:
        terrain.carve(c, r)
        sfx.play("boom" if r < 70.0 else "bigboom", randf_range(0.9, 1.1))
        shake = maxf(shake, r / 45.0)
        for i in range(int(r * 0.5)):
            var a := randf() * TAU
            particles.append({"k": "fire", "p": c, "v": Vector2(cos(a), sin(a)) * randf_range(60, 240) * r / 45.0, "life": 0.45, "max": 0.45, "s": randf_range(5, 11)})
        for i in range(int(r * 0.35)):
            var a2 := randf() * TAU
            particles.append({"k": "smoke", "p": c + Vector2(cos(a2), sin(a2)) * randf() * r * 0.6, "v": Vector2(randf_range(-30, 30), randf_range(-60, -20)), "life": 1.4, "max": 1.4, "s": randf_range(10, 22) * r / 45.0})
        for i in range(int(r * 0.3)):
            var a3 := randf() * TAU
            particles.append({"k": "dirt", "p": c, "v": Vector2(cos(a3), sin(a3) - 0.6) * randf_range(120, 380), "life": 1.2, "max": 1.2, "s": randf_range(2, 5)})
    for d in dragons:
        if not d["alive"] or d["drown"] or d == skip:
            continue
        var dist: float = d["p"].distance_to(c)
        if dist < r + 14.0:
            var f := clampf(1.0 - dist / (r + 14.0), 0.18, 1.0)
            hurt(d, int(round(dmg * f)))
            var dir: Vector2 = (d["p"] - c)
            dir = dir.normalized() if dir.length() > 0.5 else Vector2.UP
            dir.y -= 0.7
            d["v"] = Vector2(d["v"]) + dir.normalized() * push * f
            d["air"] = true
            d["glide"] = false


# =====================================================================
# Ordinateur
# =====================================================================

func step_ai(dt: float) -> void:
    ai["t"] = float(ai["t"]) - dt
    if float(ai["t"]) > 0.0:
        return
    match String(ai["step"]):
        "think":
            plan_ai()
        "search":
            search_ai()
        "walk":
            if float(ai.get("walk_left", 0.0)) > 0.0:
                ai["walk_left"] = float(ai["walk_left"]) - dt
                move_dir = int(ai["walk_dir"])
            else:
                move_dir = 0
                ai["step"] = "think"
                ai["t"] = 0.4
        "aim":
            var k := clampf(1.0 - float(ai.get("aim_t", 0.0)) / 0.9, 0.0, 1.0)
            ai["aim_t"] = float(ai.get("aim_t", 0.0)) - dt
            aiming = true
            aim_dir = Vector2.RIGHT.rotated(lerp_angle(float(ai["a0"]), float(ai["a"]), k))
            aim_pow = lerpf(0.2, float(ai["pow"]), k)
            if float(ai["aim_t"]) <= 0.0:
                aim_dir = Vector2.RIGHT.rotated(float(ai["a"]))
                aim_pow = float(ai["pow"])
                fire()


func plan_ai() -> void:
    var p: Vector2 = cur["p"]
    var enemies: Array = dragons.filter(func(d): return d["alive"] and d["team"] != cur_team and not d["drown"])
    if enemies.is_empty():
        return
    enemies.sort_custom(func(a, b): return a["p"].distance_to(p) < b["p"].distance_to(p))
    var tgt: Dictionary = enemies[0]
    var tm: Dictionary = teams[cur_team]
    if tgt["p"].distance_to(p) < 46.0 and absf(tgt["p"].y - p.y) < 30.0:
        cur["face"] = 1 if tgt["p"].x > p.x else -1
        tm["sel"] = 7
        fire()
        return
    var options: Array = [0, 2]
    if int(ai["lvl"]) >= 1 and int(tm["ammo"]["lantern"]) > 0 and absf(wind) > 0.5:
        options.append(3)
    var cands: Array = []
    for wi in options:
        var w: Dictionary = Data.WEAPONS[wi]
        for ai_a in range(-178, 180, 6):
            if w["id"] == "shuriken":
                cands.append([wi, deg_to_rad(float(ai_a)), 1.0])
            else:
                for pw in [0.35, 0.44, 0.53, 0.62, 0.71, 0.8, 0.9, 1.0]:
                    cands.append([wi, deg_to_rad(float(ai_a)), pw])
    ai["cands"] = cands
    ai["i"] = 0
    ai["tgt"] = tgt
    ai["best"] = {"score": 1e9}
    ai["step"] = "search"


func search_ai() -> void:
    var cands: Array = ai["cands"]
    var tgt: Dictionary = ai["tgt"]
    var p: Vector2 = cur["p"]
    var best: Dictionary = ai["best"]
    var end := mini(int(ai["i"]) + 45, cands.size())
    for i in range(int(ai["i"]), end):
        var c: Array = cands[i]
        var w: Dictionary = Data.WEAPONS[int(c[0])]
        var hit: Variant = sim(p, Vector2.RIGHT.rotated(float(c[1])), float(w["speed"]) * float(c[2]), float(w["grav"]), float(w["wind"]))
        if hit == null:
            continue
        var hp: Vector2 = hit
        var sc := hp.distance_to(tgt["p"])
        if hp.distance_to(p) < float(w["r"]) + 20.0:
            sc += 1000.0
        for d in dragons:
            if d["alive"] and d["team"] == cur_team and d != cur and hp.distance_to(d["p"]) < float(w["r"]) + 10.0:
                sc += 400.0
        sc = maxf(0.0, sc - float(w["r"]) * 0.6) - float(w["dmg"]) * 0.3
        if sc < float(best["score"]):
            best = {"score": sc, "a": c[1], "pow": c[2], "wi": c[0]}
    ai["best"] = best
    ai["i"] = end
    if end < cands.size():
        return
    var tm: Dictionary = teams[cur_team]
    if float(best["score"]) > 60.0 and not ai["walked"]:
        ai["walked"] = true
        ai["step"] = "walk"
        ai["walk_dir"] = 1 if tgt["p"].x > p.x else -1
        ai["walk_left"] = 1.4
        return
    if not best.has("a"):
        tm["sel"] = 10
        fire()
        return
    var lvl: int = ai["lvl"]
    var noise: float = [9.0, 4.0, 1.2][lvl]
    var pnoise: float = [0.09, 0.045, 0.015][lvl]
    tm["sel"] = int(best["wi"])
    ai["a"] = float(best["a"]) + deg_to_rad(randf_range(-noise, noise))
    ai["pow"] = clampf(float(best["pow"]) + randf_range(-pnoise, pnoise), 0.15, 1.0)
    ai["a0"] = -PI / 2.0
    ai["aim_t"] = 0.9
    ai["step"] = "aim"
    refresh_ui()


func sim(from: Vector2, dir: Vector2, speed: float, grav: float, wcoef: float) -> Variant:
    var p := from + dir * 18.0
    var v := dir * speed
    var dt := 1.0 / 30.0
    for i in range(160):
        v.y += G * grav * dt
        v.x += wind * wcoef * 170.0 * dt
        var steps := maxi(1, ceili(v.length() * dt / 10.0))
        for k in range(steps):
            p += v * dt / steps
            if terrain.solid(p):
                return p
        for d in dragons:
            if d["alive"] and d != cur and p.distance_to(d["p"]) < 16.0:
                return p
        if p.y > WATER or p.x < -300.0 or p.x > W + 300.0:
            return null
    return null


# =====================================================================
# Caméra
# =====================================================================

func update_camera(dt: float) -> void:
    pan_t = maxf(0.0, pan_t - dt)
    var z := 0.42 if overview else user_zoom
    cam.zoom = cam.zoom.lerp(Vector2(z, z), minf(1.0, dt * 5.0))
    var vs := get_viewport_rect().size / cam.zoom
    var target := cam.position
    if pan_t <= 0.0 and not overview:
        var focus := Vector2.ZERO
        var found := false
        for pr in projectiles:
            focus = pr["p"]
            found = true
        if not found:
            for d in dragons:
                if not d["gone"] and d["air"] and Vector2(d["v"]).length() > 120.0:
                    focus = d["p"]
                    found = true
        if not found and not cur.is_empty():
            focus = cur["p"]
            found = true
        if found:
            target = focus
    if overview or (user_zoom < 0.7 and pan_t <= 0.0):
        target = Vector2(W / 2.0, target.y)
    var bottom_vis := WATER + 50.0 + 250.0 / cam.zoom.y
    target.y = minf(target.y, bottom_vis - vs.y / 2.0)
    if vs.x >= W + 120.0:
        target.x = W / 2.0
    else:
        target.x = clampf(target.x, vs.x / 2.0 - 60.0, W + 60.0 - vs.x / 2.0)
    if pan_t <= 0.0 or overview:
        cam.position = cam.position.lerp(target, minf(1.0, dt * 3.5))
    else:
        cam.position = target
    cam.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake * 8.0


func screen_to_world(sp: Vector2) -> Vector2:
    var vp := get_viewport_rect().size
    return cam.get_screen_center_position() + (sp - vp / 2.0) / cam.zoom


# =====================================================================
# Entrées
# =====================================================================

func human_play() -> bool:
    return phase == "play" and cur_team >= 0 and int(teams[cur_team]["ai"]) < 0 and not cur.is_empty()


func _input(e: InputEvent) -> void:
    # suivi des doigts : deux doigts = zoom (pincement) et déplacement de la vue
    if e is InputEventScreenTouch:
        if e.pressed:
            touches[e.index] = e.position
        else:
            touches.erase(e.index)
        if touches.size() == 2:
            cancel_gesture()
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
                user_zoom = clampf(user_zoom * dd / pinch_d, 0.42, 2.4)
                cam.zoom = Vector2(user_zoom, user_zoom)
            cam.position -= (mid - pinch_mid) / cam.zoom
            overview = false
            pan_t = 3.0
            pinch_d = dd
            pinch_mid = mid


func cancel_gesture() -> void:
    if g_mode == "walk":
        move_dir = 0
    if g_mode == "wheel":
        close_wheel(false)
    aiming = false
    aim_pow = 0.0
    g_mode = "none"


func _unhandled_input(e: InputEvent) -> void:
    if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
        user_zoom = clampf(user_zoom * (1.1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 0.9), 0.42, 2.4)
        return
    if touches.size() >= 2:
        return
    if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
        if e.pressed:
            gesture_down(e.position)
        else:
            gesture_up(e.position)
    elif e is InputEventMouseMotion and g_mode != "":
        gesture_move(e.position, e.relative)


func my_retreat() -> bool:
    return phase == "retreat" and cur_team >= 0 and int(teams[cur_team]["ai"]) < 0 and not cur.is_empty()


func aim_mode() -> String:
    return String(weapon().get("aim", "none")) if cur_team >= 0 else "none"


func gesture_down(sp: Vector2) -> void:
    g_start = sp
    g_time = t
    g_moved = false
    g_mode = "pan"
    if my_retreat():
        g_mode = "wait"   # après le tir : on peut encore s'éloigner
        return
    if not human_play() or overview:
        return
    var cs := (Vector2(cur["p"]) - cam.get_screen_center_position()) * cam.zoom + get_viewport_rect().size / 2.0
    # sur le dragon : appui long = roue des armes, toucher = saut, glisser = viser
    g_mode = "on_dragon" if sp.distance_to(cs) < 70.0 else "wait"


func toast_hint(text: String) -> void:
    hint.text = text


func start_aim() -> void:
    g_mode = "aim"
    aiming = true
    aim_pow = 0.0


func aim_rel(sp: Vector2) -> void:
    # on vise n'importe où : la direction et la force suivent le trajet du doigt depuis où il s'est posé
    var d := sp - g_start
    if d.length() < 4.0:
        return
    aim_dir = d.normalized()
    aim_pow = clampf((d.length() - 45.0) / 200.0, 0.0, 1.0)
    if absf(aim_dir.x) > 0.05:
        cur["face"] = 1 if aim_dir.x > 0.0 else -1


func gesture_move(sp: Vector2, rel: Vector2) -> void:
    var moved := sp.distance_to(g_start)
    if moved > 12.0:
        g_moved = true
    match g_mode:
        "on_dragon", "wait":
            if moved > 16.0:
                if human_play() and aim_armed and aim_mode() in ["drag", "angle"]:
                    start_aim()
                    aim_rel(sp)
                elif human_play() or my_retreat():
                    # sans arme choisie : glisser déplace le dragon dans le sens du doigt
                    g_mode = "walk"
                    move_dir = 1 if sp.x > g_start.x else -1
                else:
                    g_mode = "pan"
        "aim":
            aim_rel(sp)
        "walk":
            if absf(rel.x) > 1.0:
                move_dir = 1 if sp.x > g_start.x else -1
        "wheel":
            update_wheel(sp)
        "pan":
            cam.position -= rel / cam.zoom
            pan_t = 2.5


func gesture_up(sp: Vector2) -> void:
    var quick := t - g_time < 0.3 and sp.distance_to(g_start) < 14.0
    match g_mode:
        "aim":
            if phase == "play":
                if sp.distance_to(g_start) > 45.0 and (aim_mode() == "angle" or aim_pow > 0.05):
                    fire()
                else:
                    toast_hint("Visée annulée : doigt revenu au point de départ.")
            aiming = false
        "on_dragon":
            if quick and (phase == "play" or phase == "retreat"):
                jump(cur)
        "walk":
            move_dir = 0
        "wheel":
            close_wheel(true)
        "wait", "pan":
            if quick and human_play() and aim_armed and aim_mode() == "target":
                target_mark = screen_to_world(sp)
                aim_dir = Vector2.DOWN
                fire()
            elif quick and t - g_last_tap < 0.35:
                # double toucher sur le décor : la vue revient sur le dragon
                user_zoom = 1.5
                overview = false
                pan_t = 0.0
            if quick:
                g_last_tap = t
    g_mode = ""


func step_gesture() -> void:
    # appelé chaque image : appuis longs
    if g_mode == "wait" and t - g_time > 0.35 and not g_moved and (human_play() or my_retreat()) and not aim_armed:
        # doigt posé immobile à côté du dragon : il marche de ce côté
        g_mode = "walk"
        var wp := screen_to_world(g_start)
        move_dir = 1 if wp.x > float(cur["p"].x) else -1
    elif g_mode == "on_dragon" and t - g_time > 0.45 and not g_moved and human_play():
        open_wheel(g_start)
        g_mode = "wheel"
    if g_mode == "walk" and not (phase == "play" or phase == "retreat"):
        move_dir = 0
        g_mode = "none"


func aim_moved() -> bool:
    return g_moved


# ---------------------------------------------------------------------
# Roue des armes (appui long sur le dragon)
# ---------------------------------------------------------------------

func open_wheel(center: Vector2) -> void:
    close_wheel(false)
    wheel = Control.new()
    wheel.set_anchors_preset(Control.PRESET_FULL_RECT)
    wheel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var vp := get_viewport_rect().size
    wheel.set_meta("c", Vector2(clampf(center.x, 170.0, vp.x - 170.0), clampf(center.y, 260.0, vp.y - 380.0)))
    wheel.draw.connect(_draw_wheel)
    ui.add_child(wheel)
    wheel_sel = -1
    sfx.play("click")


func wheel_items() -> Array:
    var out: Array = []
    for i in range(Data.WEAPONS.size()):
        if ammo_of(Data.WEAPONS[i]["id"]) != 0:
            out.append(i)
    return out


func update_wheel(sp: Vector2) -> void:
    if wheel == null:
        return
    var c: Vector2 = wheel.get_meta("c")
    var items := wheel_items()
    var old := wheel_sel
    wheel_sel = -1
    if sp.distance_to(c) > 45.0 and items.size() > 0:
        var a := fposmod((sp - c).angle() + PI / 2.0 + PI / items.size(), TAU)
        wheel_sel = int(items[int(a / TAU * items.size()) % items.size()])
    if wheel_sel != old and wheel_sel >= 0:
        sfx.play("click", 1.3, -10.0)
    wheel.queue_redraw()


func close_wheel(apply: bool) -> void:
    if wheel == null:
        return
    if apply and wheel_sel >= 0 and human_play():
        teams[cur_team]["sel"] = wheel_sel
        aim_armed = true
        sfx.play("click")
        refresh_ui()
    wheel.queue_free()
    wheel = null
    wheel_sel = -1


func _draw_wheel() -> void:
    var c: Vector2 = wheel.get_meta("c")
    var items := wheel_items()
    var n := items.size()
    var rad := 130.0
    wheel.draw_circle(c, rad + 58.0, Color(0.1, 0.05, 0.04, 0.55))
    wheel.draw_circle(c, 40.0, Color(0.1, 0.05, 0.04, 0.8))
    for k in range(n):
        var i: int = items[k]
        var w: Dictionary = Data.WEAPONS[i]
        var a := -PI / 2.0 + TAU * k / n
        var p := c + Vector2(cos(a), sin(a)) * rad
        var on := i == wheel_sel
        wheel.draw_circle(p, 44.0 if on else 36.0, Color(0.85, 0.55, 0.15) if on else Color(0.35, 0.18, 0.1, 0.95))
        var ic := tex("w_" + String(w["id"]))
        if ic != null:
            var s2 := 62.0 if on else 50.0
            wheel.draw_texture_rect(ic, Rect2(p - Vector2(s2, s2) / 2.0, Vector2(s2, s2)), false)
        else:
            wheel.draw_string(font_body, p + Vector2(-30, 6), String(w["name"]).left(6), HORIZONTAL_ALIGNMENT_CENTER, 60, 16, INK)
        var am := ammo_of(w["id"])
        if am > 0:
            wheel.draw_string(font_body, p + Vector2(14, 34), "×%d" % am, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, GOLD)
    var title := "Glisse vers une arme"
    if wheel_sel >= 0:
        title = String(Data.WEAPONS[wheel_sel]["name"])
    wheel.draw_string(font_title, c + Vector2(-200, -rad - 70.0), title, HORIZONTAL_ALIGNMENT_CENTER, 400, 26, GOLD)


func update_aim(wp: Vector2) -> void:
    var d: Vector2 = wp - cur["p"]
    if d.length() < 4.0:
        return
    aim_dir = d.normalized()
    aim_pow = clampf((d.length() - 14.0) / 130.0, 0.0, 1.0)
    if absf(aim_dir.x) > 0.05:
        cur["face"] = 1 if aim_dir.x > 0.0 else -1


# =====================================================================
# Dessin
# =====================================================================

# Images facultatives (res://games/dragons/assets/<clé>.png) : sinon, dessin vectoriel.
var _tex_cache := {}
func tex(key: String) -> Texture2D:
    if not _tex_cache.has(key):
        var path := "res://games/dragons/assets/" + key + ".png"
        _tex_cache[key] = load(path) if ResourceLoader.exists(path) else null
    return _tex_cache[key]


func draw_tex_fit(ci: CanvasItem, tx: Texture2D, c: Vector2, size: float, rot := 0.0, flip := false, mod := Color.WHITE) -> void:
    # dessine la texture centrée en c, son plus grand côté valant size
    var ts := tx.get_size()
    var k := size / maxf(ts.x, ts.y)
    ci.draw_set_transform(c, rot, Vector2(-k if flip else k, k))
    ci.draw_texture(tx, -ts / 2.0, mod)
    ci.draw_set_transform(Vector2.ZERO)


func _draw_bg() -> void:
    var sz := bg.size
    var c1: Color = theme_d.get("sky1", Color(0.4, 0.6, 0.9))
    var c2: Color = theme_d.get("sky2", Color(1, 0.9, 0.8))
    var steps := 24
    for i in range(steps):
        bg.draw_rect(Rect2(0, sz.y * i / steps, sz.x, sz.y / steps + 1), c1.lerp(c2, float(i) / steps))
    var cp := cam.get_screen_center_position() if cam != null else Vector2(W / 2.0, 900)
    var z := cam.zoom.x if cam != null else 1.5
    var horizon := sz.y / 2.0 + (WATER - 260.0 - cp.y) * z
    var bt := tex("bg_" + String(theme_d.get("id", "")))
    if bt != null:
        # image de fond : couvre l'écran, légère parallaxe
        var ts := bt.get_size()
        var k := maxf((sz.x + 160.0) / ts.x, (sz.y + 160.0) / ts.y)
        var dsz := ts * k
        var off := Vector2(-80.0 - (cp.x / W - 0.5) * 120.0, -80.0 - clampf((cp.y - 900.0) / 900.0, -1.0, 1.0) * 60.0)
        bg.draw_texture_rect(bt, Rect2((sz - dsz) / 2.0 + off + Vector2(80, 80), dsz), false)
        # voile : le décor recule, le terrain jouable reste lisible
        bg.draw_rect(Rect2(Vector2.ZERO, sz), Color(c1.lerp(c2, 0.5), 0.42))
        for k2 in range(5):
            var cx2 := fposmod(k2 * 420.0 + t * (8.0 + k2 * 2.0) - cp.x * 0.1, sz.x + 400.0) - 200.0
            var cy2 := 120.0 + k2 * 70.0
            for j in range(4):
                bg.draw_circle(Vector2(cx2 + j * 34.0, cy2 + sin(j * 1.7) * 8.0), 28.0 + (j % 2) * 10.0, Color(1, 1, 1, 0.12))
        return
    # soleil
    bg.draw_circle(Vector2(sz.x * 0.78 - cp.x * 0.02, horizon - 520.0 * z), 60.0 * z + 20.0, Color(1, 0.95, 0.8, 0.5))
    bg.draw_circle(Vector2(sz.x * 0.78 - cp.x * 0.02, horizon - 520.0 * z), 40.0 * z + 14.0, Color(1, 0.97, 0.88, 0.9))
    for layer in range(3):
        var par := 0.12 + layer * 0.14
        var col := c1.lerp(c2, 0.5).darkened(0.15 + layer * 0.12).lerp(Color(0.2, 0.2, 0.3), 0.2 + layer * 0.15)
        var pts := PackedVector2Array([Vector2(0, sz.y)])
        for i in range(25):
            var x := sz.x * i / 24.0
            var wx := (x - sz.x / 2.0) / z + cp.x * par
            var hh := (140.0 + layer * 40.0) * (0.6 + 0.4 * sin(wx * 0.004 + layer * 2.0) + 0.25 * sin(wx * 0.011 + layer))
            pts.append(Vector2(x, minf(horizon - layer * 30.0 * z - hh * z, sz.y - 1.0)))
        pts.append(Vector2(sz.x, sz.y))
        if horizon - layer * 30.0 * z - 60.0 * z < sz.y:
            bg.draw_colored_polygon(pts, col)
        if layer == 1:
            # pagodes lointaines
            for k in range(3):
                var px := fposmod(k * 700.0 - cp.x * par * z, sz.x + 300.0) - 150.0
                var py := horizon - 120.0 * z
                for f in range(4):
                    var ww := (46.0 - f * 8.0) * z
                    var yy := py - f * 30.0 * z
                    bg.draw_colored_polygon(PackedVector2Array([Vector2(px - ww * 1.3, yy), Vector2(px, yy - 18.0 * z), Vector2(px + ww * 1.3, yy)]), col.darkened(0.2))
                    bg.draw_rect(Rect2(px - ww * 0.7, yy, ww * 1.4, 14.0 * z), col.darkened(0.15))
    for k in range(5):
        var cx := fposmod(k * 420.0 + t * (8.0 + k * 2.0) - cp.x * 0.1, sz.x + 400.0) - 200.0
        var cy := 120.0 + k * 70.0
        for j in range(4):
            bg.draw_circle(Vector2(cx + j * 34.0, cy + sin(j * 1.7) * 8.0), 28.0 + (j % 2) * 10.0, Color(1, 1, 1, 0.35))


func _draw_water() -> void:
    var wc: Color = theme_d.get("water", Color(0.2, 0.45, 0.7))
    var x0 := -1200.0
    var x1 := W + 1200.0
    water.draw_rect(Rect2(x0, WATER + 8.0, x1 - x0, 2000.0), Color(wc, 0.85))
    var top := PackedVector2Array()
    var n := 120
    for i in range(n + 1):
        var x := lerpf(x0, x1, float(i) / n)
        top.append(Vector2(x, WATER + sin(x * 0.02 + t * 2.0) * 5.0 + sin(x * 0.047 - t * 1.3) * 3.0))
    for i in range(n):
        var q := PackedVector2Array([top[i], top[i + 1], Vector2(top[i + 1].x, WATER + 9.0), Vector2(top[i].x, WATER + 9.0)])
        water.draw_colored_polygon(q, Color(wc, 0.85))
    water.draw_polyline(top, Color(1, 1, 1, 0.55), 3.0)
    var pts2 := PackedVector2Array()
    for i in range(n + 1):
        var x2 := lerpf(x0, x1, float(i) / n)
        pts2.append(Vector2(x2, WATER + 24.0 + sin(x2 * 0.03 - t * 1.6) * 4.0))
    water.draw_polyline(pts2, Color(1, 1, 1, 0.15), 2.0)


func _draw_fx() -> void:
    for s in souls:
        draw_soul(s)
    for d in dragons:
        if not d["gone"]:
            draw_dragon(d)
    for pr in projectiles:
        draw_projectile(pr)
    for q in particles:
        draw_particle(q)
    if (phase == "play" or phase == "ai") and not cur.is_empty():
        draw_aim()
        var hp: Vector2 = cur["p"] + Vector2(0, -50 + sin(t * 5.0) * 4.0)
        fx.draw_colored_polygon(PackedVector2Array([hp + Vector2(-7, -8), hp + Vector2(7, -8), hp + Vector2(0, 2)]), Color(INK, 0.95))
    for f in floats:
        var a := clampf(float(f["t"]), 0.0, 1.0)
        outlined(f["p"], f["text"], 18, Color(f["c"]).lightened(0.3), a)
    for d in dragons:
        if not d["gone"] and float(d["say_t"]) > 0.0:
            bubble(d)


func outlined(p: Vector2, text: String, fs: int, c: Color, a := 1.0) -> void:
    var w := font_body.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
    var q := p - Vector2(w / 2.0, 0)
    fx.draw_string_outline(font_body, q, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(0.1, 0.05, 0.05, 0.8 * a))
    fx.draw_string(font_body, q, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(c, a))


func body_points(d: Dictionary) -> Array:
    var tr: Array = d["trail"]
    var pts: Array = [d["p"]]
    var f := float(d["face"])
    var acc := 0.0
    var prev: Vector2 = d["p"]
    var k := 1
    for q in tr:
        var qq: Vector2 = q
        var seg := prev.distance_to(qq)
        while seg > 0.001 and acc + seg >= SPACING * k and k <= SEGS:
            var u := (SPACING * k - acc) / seg
            pts.append(prev.lerp(qq, u))
            k += 1
        acc += seg
        prev = qq
        if k > SEGS:
            break
    while pts.size() <= SEGS:
        var last: Vector2 = pts[-1]
        pts.append(last + Vector2(-f * SPACING, 0.6))
    return pts


func draw_dragon(d: Dictionary) -> void:
    var tm: Dictionary = teams[int(d["team"])]
    var c: Color = tm["c"]
    var b: Color = tm["belly"]
    var a := 1.0
    var dying: bool = d.get("dying", false)
    if d["drown"]:
        a = clampf(1.0 - (float(d["p"].y) - WATER) / 70.0, 0.0, 1.0)
    if float(d["hurt_t"]) > 0.0 and fmod(t * 20.0, 2.0) < 1.0:
        c = c.lightened(0.5)
    var pts := body_points(d)
    var f := float(d["face"])
    var wk := float(d["walk"])
    var amp := 0.0 if dying else lerpf(1.0, 3.2, wk)
    var freq := lerpf(3.0, 13.0, wk)
    var tremble := Vector2(randf_range(-1.5, 1.5), 0) if dying else Vector2.ZERO
    var offs: Array = []
    for k in range(pts.size()):
        var dirv: Vector2 = (pts[k - 1] - pts[k]) if k > 0 else Vector2(f, 0)
        var perp := Vector2(-dirv.y, dirv.x).normalized() if dirv.length() > 0.01 else Vector2.UP
        offs.append(pts[k] + perp * sin(t * freq - k * 1.05) * amp * (0.3 + float(k) / SEGS) + tremble)
    var tid := String(tm.get("id", ""))
    var body_t := tex("body_" + tid)
    var head_t := tex("head_" + tid)
    var flash := Color(1.6, 1.6, 1.6, a) if c != Color(tm["c"]) else Color(1, 1, 1, a)
    if body_t != null:
        for k in range(SEGS, 0, -1):
            var qb: Vector2 = offs[k]
            var rb := lerpf(8.6, 3.4, float(k) / SEGS)
            var db: Vector2 = Vector2(offs[k - 1]) - qb
            draw_tex_fit(fx, body_t, qb, rb * 2.6, db.angle() if f > 0 else db.angle() + PI, f < 0, flash)
    # corps : de la queue vers la tête
    for k in range(SEGS, 0, -1):
        if body_t != null:
            break
        var q: Vector2 = offs[k]
        var r := lerpf(8.6, 3.4, float(k) / SEGS)
        fx.draw_circle(q, r + 1.4, Color(c.darkened(0.45), a))
    for k in range(SEGS, 0, -1):
        if body_t != null:
            break
        var q2: Vector2 = offs[k]
        var r2 := lerpf(8.6, 3.4, float(k) / SEGS)
        fx.draw_circle(q2, r2, Color(c, a))
        fx.draw_circle(q2 + Vector2(0, r2 * 0.35), r2 * 0.55, Color(b, a * 0.85))
        if k % 2 == 0 and k < SEGS:
            var sp := q2 + Vector2(0, -r2)
            fx.draw_colored_polygon(PackedVector2Array([sp + Vector2(-3, 1), sp + Vector2(0, -5), sp + Vector2(3, 1)]), Color(GOLD.darkened(0.1), a))
    var tail: Vector2 = offs[SEGS]
    var tdir: Vector2 = (tail - Vector2(offs[SEGS - 1]))
    tdir = tdir.normalized() if tdir.length() > 0.2 else Vector2(-f, 0)
    var flick := sin(t * 6.0) * 0.4
    fx.draw_colored_polygon(PackedVector2Array([tail + tdir.rotated(1.4) * 4.0, tail + tdir.rotated(flick) * 12.0, tail + tdir.rotated(-1.4) * 4.0]), Color(GOLD, a))
    # tête
    var hp: Vector2 = offs[0]
    if head_t != null:
        draw_tex_fit(fx, head_t, hp + Vector2(f * 4.0, -2.0), 38.0, 0.0, f < 0, flash)
        if dying or d["drown"]:
            var ex := hp + Vector2(f * 6.0, -6.0)
            fx.draw_line(ex + Vector2(-3, -3), ex + Vector2(3, 3), Color(0.1, 0.05, 0.05, a), 2.0)
            fx.draw_line(ex + Vector2(-3, 3), ex + Vector2(3, -3), Color(0.1, 0.05, 0.05, a), 2.0)
        if not dying and not d["drown"]:
            outlined(Vector2(hp.x, hp.y - 30.0), d["name"], 11, c.lightened(0.35))
            outlined(Vector2(hp.x, hp.y - 18.0), str(int(round(float(d["shown"])))), 11, INK)
        return
    fx.draw_circle(hp, 11.5, Color(c.darkened(0.45), a))
    fx.draw_circle(hp, 10.2, Color(c, a))
    var sn := hp + Vector2(f * 8.5, 2.5)
    fx.draw_colored_polygon(_ell(sn, 7.5, 5.5), Color(b, a))
    fx.draw_circle(sn + Vector2(f * 4.5, -1.5), 1.2, Color(0.2, 0.1, 0.1, a))
    # cornes
    fx.draw_line(hp + Vector2(-f * 2, -8), hp + Vector2(-f * 8, -18), Color(GOLD, a), 2.6)
    fx.draw_line(hp + Vector2(f * 3, -9), hp + Vector2(-f * 1, -19), Color(GOLD, a), 2.6)
    # moustaches
    for s in [-1.0, 1.0]:
        var wp := PackedVector2Array()
        for i in range(6):
            wp.append(sn + Vector2(f * (3.0 + i * 3.6), s * (1.5 + i * 1.2) + sin(t * 4.0 + i * 0.8 + s) * (1.0 + i * 0.5)))
        fx.draw_polyline(wp, Color(GOLD.lightened(0.2), a * 0.9), 1.4)
    # œil
    var ep := hp + Vector2(f * 2.0, -3.5)
    if dying or d["drown"]:
        fx.draw_line(ep + Vector2(-3, -3), ep + Vector2(3, 3), Color(0.1, 0.05, 0.05, a), 2.0)
        fx.draw_line(ep + Vector2(-3, 3), ep + Vector2(3, -3), Color(0.1, 0.05, 0.05, a), 2.0)
    else:
        fx.draw_circle(ep, 4.4, Color(1, 1, 1, a))
        var look := Vector2(f, 0)
        if d == cur and aiming:
            look = aim_dir
        var blink := fmod(t + float(d["p"].x) * 0.01, 4.0) < 0.12
        if blink:
            fx.draw_line(ep + Vector2(-4, 0), ep + Vector2(4, 0), Color(0.1, 0.05, 0.05, a), 2.0)
        else:
            fx.draw_circle(ep + look * 1.7, 2.2, Color(0.08, 0.04, 0.04, a))
    if float(d["hurt_t"]) > 0.0 or dying:
        fx.draw_colored_polygon(_ell(sn + Vector2(f * 1.5, 4.0), 3.2, 2.4), Color(0.35, 0.05, 0.08, a))
    # nom et vie
    if not dying and not d["drown"]:
        var ny := hp.y - 30.0
        outlined(Vector2(hp.x, ny), d["name"], 11, c.lightened(0.35))
        outlined(Vector2(hp.x, ny + 12.0), str(int(round(float(d["shown"])))), 11, INK)


func _ell(c: Vector2, rx: float, ry: float) -> PackedVector2Array:
    var pts := PackedVector2Array()
    for i in range(16):
        var a := TAU * i / 16.0
        pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
    return pts


func draw_soul(s: Dictionary) -> void:
    var k := float(s["t"])
    var p: Vector2 = s["p"] + Vector2(sin(k * 2.0) * 12.0, -k * 45.0)
    var a := clampf(1.0 - (k - 3.0) / 2.0, 0.0, 1.0)
    for i in range(5):
        fx.draw_circle(p, 26.0 - i * 4.0, Color(1.0, 0.75, 0.35, 0.06 * a))
    var st := tex("soul")
    if st != null:
        draw_tex_fit(fx, st, p, 34.0, 0.0, false, Color(Color(s["c"]).lerp(Color.WHITE, 0.6), a))
    else:
        fx.draw_colored_polygon(_ell(p, 9.0, 12.0), Color(Color(s["c"]).lerp(Color(1, 0.9, 0.7), 0.4), a))
        fx.draw_rect(Rect2(p.x - 5, p.y - 15, 10, 3), Color(0.25, 0.12, 0.08, a))
        fx.draw_rect(Rect2(p.x - 5, p.y + 12, 10, 3), Color(0.25, 0.12, 0.08, a))
    outlined(p + Vector2(0, -24), s["name"], 14, INK, a)


func draw_projectile(pr: Dictionary) -> void:
    var p: Vector2 = pr["p"]
    var v: Vector2 = pr["v"]
    var pid := String(pr["id"])
    var pt := tex("p_" + pid)
    if pt != null:
        if pid == "lantern":
            for i in range(5):
                fx.draw_circle(p, 30.0 - i * 5.0, Color(1.0, 0.6, 0.2, 0.07))
        var sizes := {"rocket": 34.0, "mochi": 22.0, "dimsum": 34.0, "shuriken": 24.0, "lantern": 30.0, "kitebomb": 32.0}
        var rot := 0.0
        if pid == "rocket":
            rot = v.angle()
        elif pid == "shuriken":
            rot = float(pr["rot"])
        elif pid == "kitebomb":
            rot = sin(t * 6.0 + p.x) * 0.3
        draw_tex_fit(fx, pt, p, float(sizes.get(pid, 28.0)), rot)
        if pr.has("fuse") and pid in ["mochi", "dimsum"]:
            outlined(p + Vector2(0, -20), str(ceili(float(pr["fuse"]))), 17, INK)
        return
    match String(pr["id"]):
        "rocket":
            fx.draw_set_transform(p, v.angle())
            fx.draw_rect(Rect2(-10, -4, 20, 8), Color(0.88, 0.15, 0.12))
            fx.draw_rect(Rect2(-3, -4, 4, 8), GOLD)
            fx.draw_colored_polygon(PackedVector2Array([Vector2(10, -4), Vector2(16, 0), Vector2(10, 4)]), GOLD)
            fx.draw_set_transform(Vector2.ZERO)
        "mochi":
            fx.draw_circle(p, 9.0, Color(0.98, 0.96, 0.92))
            fx.draw_circle(p + Vector2(-2, -2), 4.0, Color(1.0, 0.75, 0.82))
            outlined(p + Vector2(0, -16), str(ceili(float(pr["fuse"]))), 16, INK)
        "dimsum":
            fx.draw_circle(p, 15.0, Color(0.6, 0.42, 0.2))
            fx.draw_circle(p, 12.0, Color(0.78, 0.6, 0.32))
            fx.draw_line(p + Vector2(-12, -3), p + Vector2(12, -3), Color(0.5, 0.34, 0.16), 2.0)
            fx.draw_line(p + Vector2(-11, 4), p + Vector2(11, 4), Color(0.5, 0.34, 0.16), 2.0)
            outlined(p + Vector2(0, -22), str(ceili(float(pr["fuse"]))), 18, INK)
        "shuriken":
            fx.draw_set_transform(p, float(pr["rot"]))
            var st := PackedVector2Array()
            for i in range(8):
                var a := TAU * i / 8.0
                st.append(Vector2(cos(a), sin(a)) * (10.0 if i % 2 == 0 else 3.5))
            fx.draw_colored_polygon(st, Color(0.75, 0.78, 0.85))
            fx.draw_set_transform(Vector2.ZERO)
        "lantern":
            for i in range(5):
                fx.draw_circle(p, 30.0 - i * 5.0, Color(1.0, 0.6, 0.2, 0.07))
            fx.draw_colored_polygon(_ell(p, 10.0, 13.0), Color(0.95, 0.25, 0.15))
            fx.draw_colored_polygon(_ell(p, 5.0, 8.0), Color(1.0, 0.85, 0.4, 0.8))
        "kitebomb":
            fx.draw_set_transform(p, sin(t * 6.0 + p.x) * 0.3)
            fx.draw_colored_polygon(PackedVector2Array([Vector2(0, -14), Vector2(10, 0), Vector2(0, 14), Vector2(-10, 0)]), Color(0.95, 0.3, 0.3))
            fx.draw_line(Vector2(0, -14), Vector2(0, 14), GOLD, 1.5)
            fx.draw_set_transform(Vector2.ZERO)


func draw_particle(q: Dictionary) -> void:
    var k := float(q["life"]) / float(q["max"])
    var p: Vector2 = q["p"]
    var s := float(q["s"])
    match String(q["k"]):
        "fire":
            fx.draw_circle(p, s * k, Color(1.0, 0.45 + 0.4 * k, 0.1, k))
        "smoke":
            fx.draw_circle(p, s * (1.6 - k * 0.6), Color(0.35, 0.33, 0.32, 0.45 * k))
        "dirt":
            fx.draw_rect(Rect2(p - Vector2(s, s) / 2.0, Vector2(s, s)), Color(Color(theme_d["e2"]), k))
        "spark":
            fx.draw_circle(p, s * k, Color(1, 0.85, 0.3, k))
        "bubble":
            fx.draw_arc(p, s, 0, TAU, 10, Color(1, 1, 1, 0.7 * k), 1.2)
        "drop":
            fx.draw_circle(p, s, Color(0.85, 0.95, 1.0, 0.8 * k))
        "ring":
            fx.draw_arc(p, s * (1.0 - k) + 10.0, 0, TAU, 40, Color(GOLD, k), 5.0 * k + 1.0)


func draw_aim() -> void:
    var w := weapon()
    var mode: String = w.get("aim", "none")
    var p: Vector2 = cur["p"]
    if mode == "target":
        return
    if mode == "none":
        return
    if not aiming:
        fx.draw_arc(p, 40.0, 0, TAU, 48, Color(1, 1, 1, 0.12 + 0.06 * sin(t * 3.0)), 2.0)
        return
    var pw := 1.0 if mode == "angle" else aim_pow
    if aim_pow <= 0.0:
        outlined(p + Vector2(0, 36), "relâche ici = annuler", 13, INK)
        return
    var col := Color(1, 1, 1).lerp(Color(1.0, 0.35, 0.2), pw)
    for i in range(10):
        var dd := 22.0 + i * (5.0 + pw * 8.0)
        fx.draw_circle(p + aim_dir * dd, 3.6 - i * 0.18, Color(col, 0.9 - i * 0.06))
    var tip := p + aim_dir * (30.0 + pw * 80.0)
    fx.draw_circle(tip, 9.0, Color(col, 0.35))
    fx.draw_arc(tip, 9.0, 0, TAU, 16, col, 2.0)
    if mode == "drag":
        outlined(p + Vector2(0, 36), "%d %%" % int(round(pw * 100.0)), 13, col)


func bubble(d: Dictionary) -> void:
    var text: String = d["say"]
    var fs := 12
    var w := font_body.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 16.0
    var a := clampf(float(d["say_t"]) * 2.0, 0.0, 1.0)
    var p: Vector2 = d["p"] + Vector2(0, -64)
    var r := Rect2(p.x - w / 2.0, p.y - 19, w, 23)
    var sb := StyleBoxFlat.new()
    sb.bg_color = Color(1, 0.98, 0.92, 0.95 * a)
    sb.set_corner_radius_all(12)
    sb.border_color = Color(0.2, 0.1, 0.08, 0.6 * a)
    sb.set_border_width_all(2)
    fx.draw_style_box(sb, r)
    fx.draw_colored_polygon(PackedVector2Array([Vector2(p.x - 6, p.y + 5), Vector2(p.x + 6, p.y + 5), Vector2(p.x, p.y + 14)]), Color(1, 0.98, 0.92, 0.95 * a))
    fx.draw_string(font_body, Vector2(r.position.x + 8, p.y - 3), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.2, 0.1, 0.08, a))


func step_particles(dt: float) -> void:
    for q in particles:
        q["life"] = float(q["life"]) - dt
        var v: Vector2 = q["v"]
        match String(q["k"]):
            "dirt", "drop":
                v.y += G * dt
            "smoke":
                v *= 0.96
            "bubble":
                v.x = sin(t * 5.0 + float(q["s"])) * 10.0
        q["v"] = v
        q["p"] = Vector2(q["p"]) + v * dt
    particles = particles.filter(func(q): return float(q["life"]) > 0.0)
    for f in floats:
        f["t"] = float(f["t"]) - dt
        f["p"] = Vector2(f["p"]) + Vector2(0, -30.0 * dt)
    floats = floats.filter(func(f): return float(f["t"]) > 0.0)
    for s in souls:
        s["t"] = float(s["t"]) + dt
    souls = souls.filter(func(s): return float(s["t"]) < 5.0)


# =====================================================================
# Interface
# =====================================================================

func make_theme() -> Theme:
    var th := Theme.new()
    th.default_font = font_body
    th.default_font_size = 22
    th.set_color("font_color", "Label", INK)
    var b := box(BTN, 16)
    b.content_margin_left = 12
    b.content_margin_right = 12
    b.content_margin_top = 8
    b.content_margin_bottom = 8
    var pr := b.duplicate()
    pr.bg_color = BTN.darkened(0.3)
    var dis := b.duplicate()
    dis.bg_color = Color(0.3, 0.22, 0.2)
    for st in ["normal", "hover"]:
        th.set_stylebox(st, "Button", b)
    th.set_stylebox("pressed", "Button", pr)
    th.set_stylebox("disabled", "Button", dis)
    th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
    for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
        th.set_color(k, "Button", Color(1, 0.95, 0.85))
    th.set_color("font_disabled_color", "Button", Color(0.7, 0.62, 0.55))
    UiKit.skin_theme(th)
    return th


func box(fill := PANEL, radius := 16) -> StyleBoxFlat:
    var sb := StyleBoxFlat.new()
    sb.bg_color = fill
    sb.border_color = GOLD
    sb.set_border_width_all(2)
    sb.set_corner_radius_all(radius)
    sb.set_content_margin_all(10)
    sb.shadow_color = Color(0, 0, 0, 0.35)
    sb.shadow_size = 6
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
    b_menu = button("Menu", func():
        save_game()
        App.go_menu())
    top.add_child(b_menu)
    bars = Control.new()
    bars.custom_minimum_size = Vector2(0, 52)
    bars.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
    bars.draw.connect(_draw_bars)
    top.add_child(bars)
    wind_ic = Control.new()
    wind_ic.custom_minimum_size = Vector2(150, 52)
    wind_ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
    wind_ic.draw.connect(_draw_wind)
    top.add_child(wind_ic)
    ui.add_child(tm)
    top_bar = tm

    banner = label("", 30, GOLD)
    banner.add_theme_font_override("font", font_title)
    banner.add_theme_color_override("font_outline_color", Color(0.15, 0.05, 0.03))
    banner.add_theme_constant_override("outline_size", 8)
    banner.set_anchors_preset(Control.PRESET_TOP_WIDE)
    banner.offset_top = 80
    banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
    banner.modulate.a = 0.0
    ui.add_child(banner)

    var bm := MarginContainer.new()
    bm.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
    bm.offset_top = -200
    for side in ["left", "right", "bottom"]:
        bm.add_theme_constant_override("margin_" + side, 10)
    bm.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var col := VBoxContainer.new()
    col.add_theme_constant_override("separation", 8)
    col.mouse_filter = Control.MOUSE_FILTER_IGNORE
    bm.add_child(col)
    var hrow := HBoxContainer.new()
    hrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
    col.add_child(hrow)
    var hp := PanelContainer.new()
    hp.add_theme_stylebox_override("panel", box(Color(0.1, 0.05, 0.04, 0.75), 12))
    hp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    hp.mouse_filter = Control.MOUSE_FILTER_IGNORE
    hint = label("", 17, INK)
    hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    hp.add_child(hint)
    hrow.add_child(hp)
    b_use = button("Utiliser !", fire)
    b_use.custom_minimum_size = Vector2(170, 0)
    b_use.add_theme_font_size_override("font_size", 24)
    hrow.add_child(b_use)
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 8)
    col.add_child(row)
    var bl := hold_button("◀", -1)
    row.add_child(bl)
    var br := hold_button("▶", 1)
    row.add_child(br)
    b_cancel = button("✕", func():
        aim_armed = false
        refresh_ui())
    b_cancel.custom_minimum_size = Vector2(70, 70)
    b_cancel.visible = false
    var bj := button("Saut", func():
        if (phase == "play" or phase == "retreat") and not cur.is_empty():
            jump(cur))
    bj.custom_minimum_size = Vector2(90, 70)
    row.add_child(bj)
    b_weapon = button("Arme", open_weapons)
    b_weapon.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    b_weapon.custom_minimum_size.y = 70
    b_weapon.clip_text = true
    row.add_child(b_weapon)
    row.add_child(b_cancel)
    ui.add_child(bm)
    bottom = bm

    sheet_layer = Control.new()
    sheet_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
    sheet_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
    ui.add_child(sheet_layer)


func hold_button(text: String, dir: int) -> Button:
    var b := Button.new()
    b.text = text
    b.custom_minimum_size = Vector2(80, 70)
    b.add_theme_font_size_override("font_size", 26)
    b.button_down.connect(func():
        if phase == "play" or phase == "retreat":
            move_dir = dir)
    b.button_up.connect(func(): move_dir = 0)
    return b


func refresh_ui() -> void:
    var human := cur_team >= 0 and teams.size() > 0 and int(teams[cur_team]["ai"]) < 0
    bottom.visible = phase in ["play", "retreat", "flying", "settle", "dying", "ai"]
    var can := phase == "play" and human
    b_weapon.disabled = not can
    if cur_team >= 0 and teams.size() > 0:
        var w := weapon()
        var am := ammo_of(w["id"])
        b_weapon.text = "%s%s" % [w["name"], "" if am < 0 else " (%d)" % am]
        var mode: String = w.get("aim", "none")
        b_use.visible = can and mode == "none"
        b_cancel.visible = can and aim_armed and mode != "none"
        if can and not aim_armed and mode != "none":
            b_weapon.text = "Choisir une arme"
        match phase:
            "play":
                if not human:
                    hint.text = "L'ordinateur réfléchit…"
                elif not aim_armed and mode != "none":
                    hint.text = "Glisse pour te déplacer. Toucher ton dragon : saut. Appui long sur lui : choisir une arme."
                elif mode == "drag":
                    hint.text = "Glisse n'importe où vers ta cible (plus long = plus fort), relâche pour tirer. Reviens au point de départ pour annuler. ✕ : te déplacer."
                elif mode == "angle":
                    hint.text = "Glisse n'importe où dans la direction voulue, relâche pour lancer. Reviens au point de départ pour annuler. ✕ : te déplacer."
                elif mode == "target":
                    hint.text = "Touche l'endroit où les cerfs-volants doivent tomber. ✕ : te déplacer."
                else:
                    hint.text = w["desc"]
            "ai":
                hint.text = "%s réfléchit…" % cur.get("name", "")
            "flying", "settle", "dying":
                hint.text = ""
    else:
        b_use.visible = false


func show_banner(text: String, c: Color) -> void:
    banner.text = text
    banner.add_theme_color_override("font_color", c.lightened(0.35))
    var tw := create_tween()
    tw.tween_property(banner, "modulate:a", 1.0, 0.25)
    tw.tween_interval(1.6)
    tw.tween_property(banner, "modulate:a", 0.0, 0.5)


func _draw_bars() -> void:
    if teams.is_empty():
        return
    var maxhp := 100.0 * int(S["count"])
    for ti in range(teams.size()):
        var tm: Dictionary = teams[ti]
        var y := 6.0 + ti * 24.0
        var w := (bars.size.x - 6.0) * clampf(team_hp(ti) / maxhp, 0.0, 1.0)
        bars.draw_rect(Rect2(0, y, bars.size.x, 18), Color(0, 0, 0, 0.35))
        bars.draw_rect(Rect2(0, y, w, 18), tm["c"])
        if ti == cur_team:
            bars.draw_rect(Rect2(0, y, bars.size.x, 18), Color(1, 1, 1, 0.5 + 0.3 * sin(t * 4.0)), false, 2.0)
        bars.draw_string(font_body, Vector2(6, y + 15), "%s · %d" % [tm["name"], team_hp(ti)], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, INK)


func _draw_wind() -> void:
    var sz := wind_ic.size
    var sb := box(Color(0.1, 0.05, 0.04, 0.7), 12)
    wind_ic.draw_style_box(sb, Rect2(Vector2.ZERO, sz))
    var c := sz / 2.0 + Vector2(0, 6)
    wind_ic.draw_string(font_body, Vector2(10, 18), "Vent", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(INK, 0.8))
    var len := absf(wind) * 55.0
    var dir := signf(wind) if wind != 0.0 else 1.0
    if len < 3.0:
        wind_ic.draw_string(font_body, Vector2(c.x - 22, c.y + 8), "calme", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, INK)
        return
    var a := c - Vector2(dir * len, 0)
    var b := c + Vector2(dir * len, 0)
    var col := Color(0.7, 0.9, 1.0).lerp(Color(1.0, 0.4, 0.3), absf(wind))
    wind_ic.draw_line(a, b, col, 5.0)
    wind_ic.draw_colored_polygon(PackedVector2Array([b + Vector2(dir * 10, 0), b + Vector2(-dir * 4, -8), b + Vector2(-dir * 4, 8)]), col)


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


func open_setup() -> void:
    phase = "setup"
    refresh_ui()
    var v := make_sheet("La Bataille des Petits Dragons")
    add_text(v, "Deux clans de petits dragons, une île qui part en miettes. À ton tour : rampe, vise avec le vent, tire. Le dernier clan debout gagne.", 19, Color(INK, 0.85))
    add_text(v, "Adversaire", 20, GOLD)
    var g := GridContainer.new()
    g.columns = 2
    g.add_theme_constant_override("h_separation", 8)
    g.add_theme_constant_override("v_separation", 8)
    v.add_child(g)
    var sel := {"mode": int(S["mode"]), "count": int(S["count"]), "theme": -1}
    var mode_btns: Array = []
    for i in range(Data.MODES.size()):
        var b := Button.new()
        b.text = String(Data.MODES[i]["name"]).replace("Contre l'ordinateur — ", "Ordi : ")
        b.toggle_mode = true
        b.button_pressed = i == sel["mode"]
        b.custom_minimum_size = Vector2(300, 60)
        b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        mode_btns.append(b)
        b.pressed.connect(func():
            sel["mode"] = i
            for k in range(mode_btns.size()):
                mode_btns[k].button_pressed = k == i)
        g.add_child(b)
    add_text(v, "Dragons par clan", 20, GOLD)
    var h := HBoxContainer.new()
    h.add_theme_constant_override("separation", 8)
    v.add_child(h)
    var cnt_btns: Array = []
    for n in [2, 3, 4]:
        var b2 := Button.new()
        b2.text = str(n)
        b2.toggle_mode = true
        b2.button_pressed = n == sel["count"]
        b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        b2.custom_minimum_size.y = 60
        cnt_btns.append(b2)
        b2.pressed.connect(func():
            sel["count"] = n
            for b3 in cnt_btns:
                b3.button_pressed = b3.text == str(n))
        h.add_child(b2)
    add_text(v, "Champ de bataille", 20, GOLD)
    var g2 := GridContainer.new()
    g2.columns = 2
    g2.add_theme_constant_override("h_separation", 8)
    g2.add_theme_constant_override("v_separation", 8)
    v.add_child(g2)
    var th_btns: Array = []
    var names: Array = ["Au hasard"]
    for th in Data.THEMES:
        names.append(th["name"])
    for i in range(names.size()):
        var b4 := Button.new()
        b4.text = names[i]
        b4.toggle_mode = true
        b4.button_pressed = i == 0
        b4.custom_minimum_size = Vector2(300, 54)
        b4.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        b4.add_theme_font_size_override("font_size", 18)
        th_btns.append(b4)
        b4.pressed.connect(func():
            sel["theme"] = i - 1
            for k in range(th_btns.size()):
                th_btns[k].button_pressed = k == i)
        g2.add_child(b4)
    var go := button("Combattre !", func(): start_battle(int(sel["mode"]), int(sel["count"]), int(sel["theme"])))
    go.custom_minimum_size.y = 72
    go.add_theme_font_override("font", font_title)
    go.add_theme_font_size_override("font_size", 32)
    v.add_child(go)
    var hs := HBoxContainer.new()
    hs.add_theme_constant_override("separation", 8)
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


func open_weapons() -> void:
    if phase != "play":
        return
    var v := make_sheet("Arsenal")
    var g := GridContainer.new()
    g.columns = 2
    g.add_theme_constant_override("h_separation", 8)
    g.add_theme_constant_override("v_separation", 8)
    v.add_child(g)
    var tm: Dictionary = teams[cur_team]
    for i in range(Data.WEAPONS.size()):
        var w: Dictionary = Data.WEAPONS[i]
        var am := int(tm["ammo"][w["id"]])
        var b := Button.new()
        b.text = "%s\n%s" % [w["name"], "∞" if am < 0 else "× %d" % am]
        b.custom_minimum_size = Vector2(300, 78)
        b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        b.add_theme_font_size_override("font_size", 18)
        b.disabled = am == 0
        var wi := tex("w_" + String(w["id"]))
        if wi != null:
            b.icon = wi
            b.expand_icon = true
            b.add_theme_constant_override("icon_max_width", 56)
            b.alignment = HORIZONTAL_ALIGNMENT_LEFT
        if i == int(tm["sel"]):
            var sb := box(Color(0.75, 0.5, 0.12), 16)
            b.add_theme_stylebox_override("normal", sb)
        b.pressed.connect(func():
            sfx.play("click")
            tm["sel"] = i
            aim_armed = true
            close_sheet()
            refresh_ui())
        g.add_child(b)
    var c := button("Fermer", close_sheet)
    c.custom_minimum_size.y = 60
    v.add_child(c)
