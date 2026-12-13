extends Control
# Le Ciel des Lanternes : chaque soir, la couleur de ton humeur devient une lanterne.
# Elle monte, éveille des rêves, puis reste dans ton ciel. Certaines suites de couleurs
# réveillent des esprits ; les règles ne sont jamais affichées, seul le veilleur les murmure.
# Pas de score, pas d'échec, pas de minuteur.

const Data := preload("res://games/sky-lanterns/data.gd")
const UiKit := preload("res://shared/ui/ui_kit.gd")
const Art := preload("res://games/sky-lanterns/art.gd")
const Sfx := preload("res://games/sky-lanterns/sfx.gd")

const SAVE := "user://sky_lanterns.json"
const WORLD_H := 2800.0
const INK := Color(0.93, 0.92, 1.0)
const MUTED := Color(0.72, 0.72, 0.86)
const GOLD := Color(1.0, 0.82, 0.42)
const PANEL := Color(0.36, 0.06, 0.12, 0.97)
const BTN := Color(0.7, 0.14, 0.14)
const COLOR_Y := {"honey": 0.68, "ember": 0.58, "moss": 0.46, "plum": 0.32, "lake": 0.22, "mist": 0.12}
const SLOTS := [Vector2(0.1, 0.62), Vector2(0.25, 0.5), Vector2(0.38, 0.66), Vector2(0.63, 0.6),
    Vector2(0.76, 0.5), Vector2(0.9, 0.64), Vector2(0.17, 0.84), Vector2(0.31, 0.86), Vector2(0.45, 0.82),
    Vector2(0.59, 0.86), Vector2(0.73, 0.84), Vector2(0.87, 0.86), Vector2(0.05, 0.9), Vector2(0.95, 0.9),
    Vector2(0.46, 0.14)]

var S := {}
var sfx: Sfx
var font_title: Font
var font_body: Font

# vues : home, palette, flight
var view := "home"
var t := 0.0
var stars: Array = []
var petals: Array = []
var far: Array = []
var season: Dictionary = {}
var moon_phase := 0.0

# palette
var pick_c := ""
var pick_i := 0.0

# vol
var lp := Vector2.ZERO
var cam := 0.0
var holding := false
var hold_x := 0.0
var touches := 0
var dreams: Array = []
var clouds: Array = []
var woke := 0
var veille := false
var wind_seed := 0.0
var cards: Array = []
var card_t := 0.0

# atterrissage
var land_t := 1.0
var land_from := Vector2.ZERO
var queue: Array = []
var spirit_glow := {}

# interface
var cv: Control
var top_bar: Control
var bottom_bar: Control
var l_title: Label
var b_light: Button
var pal_ui: Control
var l_pick: Label
var b_release: Button
var fly_ui: Control
var l_fly: Label
var card_panel: PanelContainer
var card_title: Label
var card_text: Label
var sheet_layer: Control
var toast_panel: PanelContainer
var toast_label: Label
var toast_tw: Tween


func _ready() -> void:
    texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    set_anchors_preset(Control.PRESET_FULL_RECT)
    font_title = load("res://shared/fonts/Alegreya-ExtraBold.woff2")
    font_body = load("res://shared/fonts/Nunito-ExtraBold.woff2")
    theme = make_theme()
    sfx = Sfx.new()
    add_child(sfx)
    load_game()
    sfx.sound_on = S["settings"]["sound"]
    sfx.set_music(S["settings"]["music"])
    build_ui()
    var rng := RandomNumberGenerator.new()
    rng.seed = 4242
    for i in range(110):
        stars.append({"p": Vector2(rng.randf(), rng.randf()), "r": rng.randf_range(0.6, 1.8), "ph": rng.randf() * TAU})
    season = Data.SEASONS[floori((int(Time.get_datetime_dict_from_system()["month"]) % 12) / 3.0)]
    moon_phase = compute_moon()
    refresh_top()
    set_view("home")
    if not S["intro"]:
        S["intro"] = true
        save_game()
        intro()


func _notification(what: int) -> void:
    if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
        save_game()


# =====================================================================
# Sauvegarde
# =====================================================================

func load_game() -> void:
    S = {"v": 1, "lanterns": [], "dreams": {}, "spirits": [], "intro": false, "ended": false, "hint": 0, "pending": [],
        "settings": {"music": true, "sound": true, "mode": "auto"}}
    if FileAccess.file_exists(SAVE):
        var f := FileAccess.open(SAVE, FileAccess.READ)
        var d: Variant = JSON.parse_string(f.get_as_text())
        if d is Dictionary:
            for k in d:
                S[k] = d[k]


func save_game() -> void:
    var f := FileAccess.open(SAVE, FileAccess.WRITE)
    if f != null:
        f.store_string(JSON.stringify(S))


# =====================================================================
# Temps réel : nuit, lune
# =====================================================================

func night_key(unix: float) -> String:
    # une nuit commence à 6 h : une lanterne lâchée à 2 h appartient à la veille
    return Time.get_date_string_from_unix_time(int(unix) - 6 * 3600)


func compute_moon() -> float:
    var days := (Time.get_unix_time_from_system() - 947182440.0) / 86400.0
    return fposmod(days / 29.530588853, 1.0)


func moon_illum() -> float:
    return 0.5 - 0.5 * cos(TAU * moon_phase)


func moon_name() -> String:
    var p := moon_phase
    if p < 0.03 or p > 0.97:
        return "Nouvelle lune"
    if p < 0.22:
        return "Premier croissant"
    if p < 0.28:
        return "Premier quartier"
    if p < 0.47:
        return "Lune gibbeuse"
    if p < 0.53:
        return "Pleine lune"
    if p < 0.72:
        return "Lune gibbeuse"
    if p < 0.78:
        return "Dernier quartier"
    return "Dernier croissant"


func nights() -> Array:
    var seen := {}
    for l in S["lanterns"]:
        seen[l["night"]] = true
    return seen.keys()


func hour() -> int:
    return int(Time.get_datetime_dict_from_system()["hour"])


# =====================================================================
# Boucle
# =====================================================================

func _process(delta: float) -> void:
    t += delta
    if view == "flight":
        step_flight(delta)
    if land_t < 1.0:
        land_t = minf(1.0, land_t + delta / 2.4)
        if land_t >= 1.0:
            after_landing()
    for k in spirit_glow.keys():
        spirit_glow[k] = maxf(0.0, float(spirit_glow[k]) - delta * 0.25)
    step_petals(delta)
    if card_t > 0.0:
        card_t -= delta
        if card_t <= 0.0:
            next_card()
    cv.queue_redraw()


func step_petals(delta: float) -> void:
    if petals.size() < 26 and randf() < delta * 3.0:
        petals.append({"p": Vector2(randf() * size.x, -10), "v": Vector2(randf_range(-12, 12), randf_range(22, 40)), "ph": randf() * TAU})
    for q in petals:
        q["p"] += (q["v"] + Vector2(sin(t + q["ph"]) * 14.0, 0)) * delta
    petals = petals.filter(func(q): return q["p"].y < size.y + 20)
    if far.size() < 7 and randf() < delta * 0.6:
        var cols: Array = Data.COLORS.keys()
        far.append({"p": Vector2(randf_range(30, size.x - 30), size.y - 460), "c": cols[randi() % cols.size()], "v": randf_range(9, 16), "ph": randf() * TAU})
    for q in far:
        q["p"] += Vector2(sin(t * 0.4 + q["ph"]) * 6.0, -q["v"]) * delta
    far = far.filter(func(q): return q["p"].y > 70)


# =====================================================================
# Vues
# =====================================================================

func set_view(v: String) -> void:
    view = v
    top_bar.visible = v != "flight"
    bottom_bar.visible = v == "home"
    b_light.visible = v == "home"
    pal_ui.visible = v == "palette"
    fly_ui.visible = v == "flight"
    if v != "flight":
        card_panel.visible = false
        cards.clear()
    var calm := veille and v == "flight"
    sfx.music.pitch_scale = 0.88 if calm else 1.0
    sfx.music.volume_db = -16.0 if calm else -10.0


func intro() -> void:
    var v := make_sheet("Le Ciel des Lanternes")
    add_text(v, Data.INTRO, 21)
    var b := button("Allumer ma première lanterne", func():
        close_sheet()
        open_palette())
    b.custom_minimum_size.y = 64
    v.add_child(b)


func open_palette() -> void:
    pick_c = ""
    pick_i = 0.0
    l_pick.text = "Glisse le doigt sur la roue"
    b_release.disabled = true
    set_view("palette")


func wheel_center() -> Vector2:
    return Vector2(size.x / 2.0, size.y * 0.42)


func wheel_r() -> float:
    return minf(size.x * 0.36, 260.0)


func pick(p: Vector2) -> void:
    var d := p - wheel_center()
    if d.length() > wheel_r() * 1.15:
        return
    var a := fposmod(atan2(d.x, -d.y), TAU)
    var n := Data.WHEEL.size()
    var idx := int(round(a / (TAU / n))) % n
    var c: String = Data.WHEEL[idx]
    var inten := clampf(d.length() / wheel_r(), 0.2, 1.0)
    if c != pick_c:
        sfx.play("tick", 0.8 + idx * 0.08, -8.0)
    pick_c = c
    pick_i = inten
    l_pick.text = "%s %s" % [Data.COLORS[c]["name"], "pâle" if inten < 0.55 else ("douce" if inten < 0.8 else "vive")]
    b_release.disabled = false


func release() -> void:
    if pick_c == "":
        return
    sfx.play("release")
    var h := hour()
    var tired := 0.0
    if h >= 22 or h < 6:
        tired += 0.45
    elif h >= 20:
        tired += 0.2
    if pick_c in ["mist", "lake"]:
        tired += 0.15
    if pick_i < 0.5:
        tired += 0.2
    var lst: Array = S["lanterns"]
    if not lst.is_empty() and int(lst[-1].get("touch", 1)) == 0:
        tired += 0.1
    var mode: String = S["settings"]["mode"]
    veille = mode == "veille" or (mode == "auto" and tired >= 0.5)
    start_flight()


# =====================================================================
# Vol
# =====================================================================

func start_flight() -> void:
    lp = Vector2(size.x / 2.0, WORLD_H - 170.0)
    touches = 0
    woke = 0
    holding = false
    wind_seed = randf() * TAU
    dreams.clear()
    clouds.clear()
    var kinds: Array = Data.DREAMS.keys()
    var count := 7 + (2 if moon_illum() > 0.93 else 0)
    var cols: Array = Data.COLORS.keys()
    for i in range(count):
        var y := lerpf(WORLD_H - 560.0, 520.0, float(i) / float(count - 1)) + randf_range(-60, 60)
        var c: String = pick_c if randf() < 0.55 else cols[randi() % cols.size()]
        dreams.append({"kind": kinds[randi() % kinds.size()], "c": c, "p": Vector2(randf_range(90, size.x - 90), y), "awake": 0.0, "done": false})
    for i in range(16):
        clouds.append({"p": Vector2(randf() * size.x, randf_range(300, WORLD_H - 300)), "w": randf_range(160, 320), "a": randf_range(0.04, 0.1)})
    l_fly.text = "Mode veille : je guide ta lanterne, tu peux juste regarder." if veille else "Garde le doigt posé pour guider ta lanterne vers les rêves."
    set_view("flight")


func step_flight(delta: float) -> void:
    var speed := 52.0 if veille else 72.0
    lp.y -= speed * delta
    var wind := sin(lp.y * 0.0035 + wind_seed) * 26.0
    var target := -1.0
    if holding:
        target = hold_x
    elif veille:
        var best := 9999.0
        for d in dreams:
            var dy: float = lp.y - d["p"].y
            if not d["done"] and dy > 40.0 and dy < 700.0 and dy < best:
                best = dy
                target = d["p"].x
    if target >= 0.0:
        lp.x = move_toward(lp.x, target, (170.0 if holding else 90.0) * delta)
    else:
        lp.x += wind * delta
    lp.x = clampf(lp.x, 40.0, size.x - 40.0)
    cam = clampf(lp.y - size.y * 0.62, 0.0, WORLD_H - size.y)
    for d in dreams:
        if d["done"]:
            d["awake"] = minf(1.0, float(d["awake"]) + delta * 1.5)
            continue
        if lp.distance_to(d["p"]) < 72.0:
            wake(d)
    if lp.y < 330.0:
        finish_flight()


func wake(d: Dictionary) -> void:
    d["done"] = true
    woke += 1
    var kind: String = d["kind"]
    var c: String = d["c"]
    var key := kind + ":" + c
    var fresh: bool = not S["dreams"].has(key)
    S["dreams"][key] = true
    sfx.play("dream", 0.85 + Data.WHEEL.find(c) * 0.06)
    var title := "%s · rêve %s%s" % [Data.DREAMS[kind]["name"], Data.COLORS[c]["name"].to_lower(), "  · nouveau" if fresh else ""]
    cards.append([title, Data.DREAMS[kind]["lines"][c], Data.COLORS[c]["c"]])
    if card_t <= 0.0:
        next_card()


func next_card() -> void:
    if cards.is_empty():
        card_panel.visible = false
        return
    var c: Array = cards.pop_front()
    card_title.text = c[0]
    card_title.add_theme_color_override("font_color", Color(c[2]).lightened(0.3))
    card_text.text = c[1]
    card_panel.visible = true
    card_panel.modulate.a = 0.0
    create_tween().tween_property(card_panel, "modulate:a", 1.0, 0.3)
    card_t = 4.2


func finish_flight() -> void:
    var c := pick_c
    var y: float = clampf(float(COLOR_Y[c]) + randf_range(-0.1, 0.1), 0.03, 0.95)
    var x := clampf(lp.x / size.x, 0.06, 0.94)
    var now := Time.get_unix_time_from_system()
    var l := {"c": c, "i": snappedf(pick_i, 0.01), "x": snappedf(x, 0.001), "y": snappedf(y, 0.001),
        "night": night_key(now), "h": hour(), "dreams": woke, "touch": touches, "moon": snappedf(moon_illum(), 0.01)}
    S["lanterns"].append(l)
    holding = false
    land_from = Vector2(lp.x, size.y * 0.62)
    land_t = 0.0
    sfx.play("land")
    set_view("home")
    b_light.visible = false
    bottom_bar.visible = false
    refresh_top()
    save_game()


func after_landing() -> void:
    b_light.visible = view == "home"
    bottom_bar.visible = view == "home"
    var got := check_spirits()
    for id in got:
        queue.append(id)
    show_next_spirit()


func show_next_spirit() -> void:
    if queue.is_empty():
        after_spirits()
        return
    var id: String = queue.pop_front()
    var sp := spirit_by_id(id)
    spirit_glow[id] = 1.0
    sfx.play("spirit")
    var v := make_sheet("Un esprit s'éveille")
    var ic := SpiritIcon.new()
    ic.game = self
    ic.id = id
    ic.custom_minimum_size = Vector2(0, 150)
    v.add_child(ic)
    var nl := label(sp["name"], 28, Color(Data.COLORS[sp["color"]]["c"]).lightened(0.3))
    nl.add_theme_font_override("font", font_title)
    nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    v.add_child(nl)
    add_text(v, sp["story"], 21)
    var b := button("Merci", func():
        close_sheet()
        if id == "maker":
            S["ended"] = true
            save_game()
            popup("Le ciel continue", Data.AFTER_END)
        else:
            show_next_spirit())
    b.custom_minimum_size.y = 60
    v.add_child(b)


func after_spirits() -> void:
    var n: int = S["lanterns"].size()
    if not S["pending"].is_empty():
        toast("Un autre esprit s'agite là-haut. Il descendra avec ta prochaine lanterne.")
    elif n == 1:
        toast("Ta première lanterne brille dans ton ciel. Le veilleur dit qu'une deuxième fait toujours venir quelqu'un…")
    elif veille and (hour() >= 22 or hour() < 6):
        toast("Bonne nuit. Ton ciel t'attendra.")
    elif woke == 0:
        toast("Ta lanterne a monté sans croiser de rêve. Elle brille quand même.")
    else:
        toast("%d rêve%s éveillé%s. Ta lanterne a rejoint ton ciel." % [woke, "s" if woke > 1 else "", "s" if woke > 1 else ""])


# =====================================================================
# Esprits : règles cachées
# =====================================================================

func spirit_by_id(id: String) -> Dictionary:
    for sp in Data.SPIRITS:
        if sp["id"] == id:
            return sp
    return {}


func spirit_index(id: String) -> int:
    for i in range(Data.SPIRITS.size()):
        if Data.SPIRITS[i]["id"] == id:
            return i
    return 0


func check_spirits() -> Array:
    var got: Array = []
    var have: Array = S["spirits"]
    for sp in Data.SPIRITS:
        var id: String = sp["id"]
        if id in have or id == "maker":
            continue
        if rule_met(sp["rule"]) and not id in S["pending"]:
            S["pending"].append(id)
    var pend: Array = S["pending"]
    if not pend.is_empty():
        var first: String = pend.pop_front()
        have.append(first)
        got.append(first)
    if not "maker" in have and have.size() >= Data.SPIRITS.size() - 1:
        have.append("maker")
        got.append("maker")
    return got


func rule_met(r: Dictionary) -> bool:
    var L: Array = S["lanterns"]
    if L.is_empty():
        return false
    var last: Dictionary = L[-1]
    match String(r["t"]):
        "count":
            return L.size() >= int(r["n"])
        "seq":
            var s: Array = r["s"]
            if L.size() < s.size():
                return false
            for k in range(s.size()):
                if L[L.size() - s.size() + k]["c"] != s[k]:
                    return false
            return true
        "untouched":
            return L.size() >= 3 and int(last["touch"]) == 0
        "dreams":
            return last["c"] == r["c"] and int(last["dreams"]) >= int(r["n"])
        "paleviv":
            if L.size() < 2:
                return false
            var prev: Dictionary = L[-2]
            return prev["c"] == last["c"] and float(prev["i"]) < 0.55 and float(last["i"]) >= 0.8
        "late":
            var h := int(last["h"])
            return h >= 23 or h < 4
        "fullmoon":
            return float(last["moon"]) >= 0.93
        "nights":
            return nights().size() >= int(r["n"])
        "allcolors":
            var seen := {}
            for l in L:
                seen[l["c"]] = true
            return seen.size() >= Data.COLORS.size()
    return false


func hints() -> Array:
    var out: Array = []
    for sp in Data.SPIRITS:
        if not sp["id"] in S["spirits"]:
            out.append(sp)
        if out.size() >= 3:
            break
    return out


# =====================================================================
# Dessin
# =====================================================================

func sky_rect() -> Rect2:
    return Rect2(0, 96, size.x, size.y - 96 - 520)


func lantern_pos(l: Dictionary) -> Vector2:
    var r := sky_rect()
    return Vector2(r.position.x + float(l["x"]) * r.size.x, r.position.y + float(l["y"]) * r.size.y)


func village_rect() -> Rect2:
    return Rect2(0, size.y - 430, size.x, 330)


func _draw_cv() -> void:
    if view == "flight":
        draw_flight()
        return
    draw_home()
    if view == "palette":
        draw_palette()


func draw_sky_bg(top: Color, bottom: Color) -> void:
    var tex := Art.texture("bg_sky")
    if tex != null and view != "flight":
        cv.draw_texture_rect(tex, Rect2(Vector2.ZERO, size), false, Color(1.15, 1.08, 1.12))
    else:
        cv.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]), PackedColorArray([top, top, bottom, bottom]))
    # crépuscule de fête : rose puis orangé vers l'horizon, comme un ciel plein de lanternes
    var w := size.x
    var y0 := size.y * 0.2
    var y1 := size.y * 0.62
    var y2 := size.y
    var c0 := Color(0.95, 0.3, 0.55, 0.0)
    var c1 := Color(0.95, 0.32, 0.5, 0.16)
    var c2 := Color(1.0, 0.55, 0.2, 0.4)
    cv.draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(w, y0), Vector2(w, y1), Vector2(0, y1)]), PackedColorArray([c0, c0, c1, c1]))
    cv.draw_polygon(PackedVector2Array([Vector2(0, y1), Vector2(w, y1), Vector2(w, y2), Vector2(0, y2)]), PackedColorArray([c1, c1, c2, c2]))
    _draw_fest_lanterns()


# Lanternes de fête qui s'envolent en continu (décor), rouges, orangées et dorées.
func _draw_fest_lanterns() -> void:
    var cols := [Color(1.0, 0.3, 0.2), Color(1.0, 0.6, 0.2), Color(1.0, 0.82, 0.35), Color(1.0, 0.42, 0.5)]
    for i in range(22):
        var sp := 14.0 + fmod(i * 7.3, 18.0)
        var x := fmod(i * 97.0 + sin(t * 0.3 + i) * 30.0, size.x)
        var y := size.y - fposmod(t * sp + i * 173.0, size.y + 80.0)
        var c: Color = cols[i % 4]
        var r := 4.0 + fmod(i * 1.7, 5.0)
        Art.glow(cv, Vector2(x, y), r * 4.0, c, 0.7)
        cv.draw_colored_polygon(Art.ellipse(Vector2(x, y), r * 0.8, r, 10), c.lightened(0.2))
        cv.draw_circle(Vector2(x, y + r * 0.2), r * 0.4, Color(1, 0.97, 0.8, 0.9))


func draw_home() -> void:
    draw_sky_bg(Color(0.1, 0.04, 0.2), Color(0.5, 0.14, 0.3))
    for s in stars:
        var p := Vector2(s["p"].x * size.x, s["p"].y * size.y * 0.7)
        Art.star(cv, p, s["r"], 0.25 + 0.45 * (0.5 + 0.5 * sin(t * 1.3 + s["ph"])))
    Art.moon(cv, Vector2(size.x - 100, 170), 34.0, moon_phase, Color(0.03, 0.03, 0.1))
    for q in far:
        var fa: float = clampf((size.y - 460 - q["p"].y) / 120.0, 0.0, 1.0) * clampf((q["p"].y - 70) / 200.0, 0.0, 1.0)
        var fc: Color = Data.COLORS[q["c"]]["c"]
        Art.glow(cv, q["p"], 12.0, fc, 0.6 * fa)
        cv.draw_circle(q["p"], 2.2, Color(fc.lightened(0.4), 0.7 * fa))
    var L: Array = S["lanterns"]
    var n := L.size()
    var shown := n - (1 if land_t < 1.0 else 0)
    # constellations : lanternes d'une même nuit reliées
    for i in range(1, shown):
        var a: Dictionary = L[i - 1]
        var b: Dictionary = L[i]
        var same: bool = a["night"] == b["night"]
        cv.draw_line(lantern_pos(a), lantern_pos(b), Color(GOLD, 0.35 if same else 0.08), 1.6 if same else 1.0, true)
    for i in range(shown):
        var l: Dictionary = L[i]
        Art.lantern_small(cv, lantern_pos(l), Data.COLORS[l["c"]]["c"], 1.25 + (0.45 if i == n - 1 else 0.0), t, float(l["i"]))
    if land_t < 1.0 and n > 0:
        var l2: Dictionary = L[-1]
        var e := ease(land_t, -2.2)
        var p := land_from.lerp(lantern_pos(l2), e) + Vector2(sin(land_t * 9.0) * 20.0 * (1.0 - e), 0)
        Art.lantern(cv, p, Data.COLORS[l2["c"]]["c"], lerpf(1.3, 0.35, e), t, float(l2["i"]))
    # village et esprits
    var vr := village_rect()
    Art.village(cv, vr, t, 1.0)
    var have: Array = S["spirits"]
    for id in have:
        var sp := spirit_by_id(id)
        var slot: Vector2 = SLOTS[spirit_index(id) % SLOTS.size()]
        var p2 := vr.position + slot * vr.size
        var g: float = spirit_glow.get(id, 0.0)
        if g > 0.0:
            Art.glow(cv, p2, 120.0 * g, GOLD, g)
        Art.spirit(cv, id, p2, Data.COLORS[sp["color"]]["c"], 1.0 if id != "maker" else 1.3, t)
    for q in petals:
        var pc: Color = season["petal"]
        cv.draw_colored_polygon(Art.ellipse(q["p"], 4.0, 2.4, 8), Color(pc, 0.6))
    cv.draw_rect(Rect2(0, size.y - 100, size.x, 100), Color(0.45, 0.06, 0.1, 0.92))
    cv.draw_line(Vector2(0, size.y - 100), Vector2(size.x, size.y - 100), GOLD, 2.0)


func draw_palette() -> void:
    cv.draw_rect(Rect2(Vector2.ZERO, size), Color(0.12, 0.02, 0.06, 0.82))
    var c0 := wheel_center()
    var R := wheel_r()
    var n := Data.WHEEL.size()
    var seg := TAU / n
    var rings := 10
    for i in range(n):
        var col: Color = Data.COLORS[Data.WHEEL[i]]["c"]
        var a0 := i * seg - seg / 2.0 - PI / 2.0
        for k in range(rings):
            var r0 := R * k / rings
            var r1 := R * (k + 1) / rings
            var f := (k + 0.5) / rings
            var cc := Color(1, 1, 1).lerp(col, 0.15 + 0.85 * f)
            var pts := PackedVector2Array()
            for j in range(9):
                var a := a0 + seg * j / 8.0
                pts.append(c0 + Vector2(cos(a), sin(a)) * r1)
            for j in range(8, -1, -1):
                var a := a0 + seg * j / 8.0
                pts.append(c0 + Vector2(cos(a), sin(a)) * r0)
            cv.draw_colored_polygon(pts, Color(cc, 0.92))
    cv.draw_arc(c0, R + 3, 0, TAU, 64, Color(GOLD, 0.6), 3.0, true)
    for i in range(n):
        var a := i * seg - PI / 2.0
        var lp2 := c0 + Vector2(cos(a), sin(a)) * (R + 30)
        var nm: String = Data.COLORS[Data.WHEEL[i]]["name"]
        var fs := 20
        var w := font_body.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
        cv.draw_string(font_body, lp2 + Vector2(-w / 2.0, 7), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, MUTED)
    if pick_c != "":
        var idx := Data.WHEEL.find(pick_c)
        var a2 := idx * seg - PI / 2.0
        var mp := c0 + Vector2(cos(a2), sin(a2)) * R * pick_i
        cv.draw_circle(mp, 14, Color(1, 1, 1, 0.9))
        cv.draw_circle(mp, 10, Color(1, 1, 1).lerp(Data.COLORS[pick_c]["c"], 0.15 + 0.85 * pick_i))
        Art.lantern(cv, Vector2(size.x / 2.0, size.y * 0.815), Data.COLORS[pick_c]["c"], 1.25, t, pick_i)


func draw_flight() -> void:
    var k := 1.0 - lp.y / WORLD_H
    var top := Color(0.12, 0.05, 0.22)
    var bot := Color(0.55, 0.16, 0.32).lerp(top, k * 0.6)
    draw_sky_bg(top.lerp(Color(0.0, 0.0, 0.03), k), bot)
    for s in stars:
        var sp := Vector2(s["p"].x * size.x, fposmod(s["p"].y * size.y * 1.6 - cam * 0.15, size.y))
        Art.star(cv, sp, s["r"], (0.15 + 0.6 * k) * (0.5 + 0.5 * sin(t * 1.3 + s["ph"])))
    Art.moon(cv, Vector2(size.x - 110, 160 + (cam - (WORLD_H - size.y)) * -0.05), 30.0, moon_phase, top)
    for c in clouds:
        var p: Vector2 = c["p"] - Vector2(0, cam)
        if p.y > -100 and p.y < size.y + 100:
            Art.cloud(cv, p + Vector2(sin(t * 0.1 + p.y) * 20.0, 0), c["w"], Color(0.8, 0.8, 1.0, c["a"]))
    var vr := Rect2(0, WORLD_H - 340 - cam, size.x, 340)
    if vr.position.y < size.y:
        Art.village(cv, vr, t, 1.0)
    for d in dreams:
        var p2: Vector2 = d["p"] - Vector2(0, cam)
        if p2.y > -120 and p2.y < size.y + 120:
            Art.dream(cv, d["kind"], p2, Data.COLORS[d["c"]]["c"], d["awake"], t, 1.35)
    var lc: Color = Data.COLORS[pick_c]["c"] if pick_c != "" else GOLD
    var p3 := lp - Vector2(0, cam)
    Art.lantern(cv, p3 + Vector2(0, sin(t * 2.0) * 4.0), lc, 1.0, t, pick_i)
    if holding:
        cv.draw_circle(Vector2(hold_x, p3.y + 90), 18, Color(1, 1, 1, 0.12))
    if veille:
        cv.draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0.02, 0.25))
    # hauteur
    var hx := size.x - 16
    cv.draw_line(Vector2(hx, 140), Vector2(hx, size.y - 140), Color(1, 1, 1, 0.12), 3.0)
    cv.draw_circle(Vector2(hx, lerpf(size.y - 140, 140, k)), 6, Color(lc, 0.9))


# =====================================================================
# Entrées
# =====================================================================

func _cv_input(e: InputEvent) -> void:
    if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
        if e.pressed:
            press(e.position)
        else:
            holding = false
    elif e is InputEventMouseMotion:
        if view == "flight" and holding:
            hold_x = e.position.x
        elif view == "palette" and (e.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
            pick(e.position)


func press(p: Vector2) -> void:
    match view:
        "flight":
            holding = true
            hold_x = p.x
            touches += 1
        "palette":
            pick(p)
        "home":
            if land_t < 1.0:
                return
            tap_home(p)


func tap_home(p: Vector2) -> void:
    var vr := village_rect()
    for id in S["spirits"]:
        var sp := spirit_by_id(id)
        var slot: Vector2 = SLOTS[spirit_index(id) % SLOTS.size()]
        if p.distance_to(vr.position + slot * vr.size) < 44.0:
            sfx.play("soft")
            popup(sp["name"], sp["story"])
            return
    var best := 34.0
    var hit := {}
    for l in S["lanterns"]:
        var dd := p.distance_to(lantern_pos(l))
        if dd < best:
            best = dd
            hit = l
    if not hit.is_empty():
        sfx.play("tick", 1.2, -6.0)
        var c: String = hit["c"]
        var i := float(hit["i"])
        var dt: Dictionary = Time.get_datetime_dict_from_datetime_string(String(hit["night"]), false)
        var months := ["janv.", "févr.", "mars", "avril", "mai", "juin", "juil.", "août", "sept.", "oct.", "nov.", "déc."]
        toast("Nuit du %d %s · %s %s · %d rêve%s" % [dt["day"], months[int(dt["month"]) - 1], Data.COLORS[c]["name"],
            "pâle" if i < 0.55 else ("douce" if i < 0.8 else "vive"), int(hit["dreams"]), "s" if int(hit["dreams"]) > 1 else ""])


# =====================================================================
# Interface
# =====================================================================

func make_theme() -> Theme:
    var th := Theme.new()
    th.default_font = font_body
    th.default_font_size = 22
    th.set_color("font_color", "Label", INK)
    var b := box(BTN, 18)
    b.content_margin_left = 16
    b.content_margin_right = 16
    b.content_margin_top = 9
    b.content_margin_bottom = 9
    var pr := b.duplicate()
    pr.bg_color = BTN.darkened(0.25)
    var dis := b.duplicate()
    dis.bg_color = Color(0.14, 0.13, 0.2)
    dis.border_color = Color(0.4, 0.38, 0.5)
    for st in ["normal", "hover"]:
        th.set_stylebox(st, "Button", b)
    th.set_stylebox("pressed", "Button", pr)
    th.set_stylebox("disabled", "Button", dis)
    th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
    for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
        th.set_color(k, "Button", Color(1, 0.95, 0.85))
    th.set_color("font_disabled_color", "Button", Color(0.55, 0.55, 0.65))
    UiKit.skin_theme(th)
    return th


func box(fill := PANEL, radius := 16) -> StyleBoxFlat:
    var sb := StyleBoxFlat.new()
    sb.bg_color = fill
    sb.border_color = Color(GOLD, 0.75)
    sb.set_border_width_all(2)
    sb.set_corner_radius_all(radius)
    sb.set_content_margin_all(10)
    sb.shadow_color = Color(0, 0, 0, 0.4)
    sb.shadow_size = 8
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
        sfx.play("tick", 1.4, -8.0)
        action.call())
    var ik: String = {"Menu": "menu", "Niveaux": "levels", "Rejouer": "restart", "−": "minus", "+": "plus"}.get(text, "")
    if ik != "":
        UiKit.iconize(b, ik)
    return b


func build_ui() -> void:
    cv = Control.new()
    cv.set_anchors_preset(Control.PRESET_FULL_RECT)
    cv.draw.connect(_draw_cv)
    cv.gui_input.connect(_cv_input)
    add_child(cv)

    var tm := MarginContainer.new()
    tm.set_anchors_preset(Control.PRESET_TOP_WIDE)
    for side in ["left", "right", "top"]:
        tm.add_theme_constant_override("margin_" + side, 12)
    tm.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var top := HBoxContainer.new()
    top.add_theme_constant_override("separation", 10)
    top.mouse_filter = Control.MOUSE_FILTER_IGNORE
    tm.add_child(top)
    top.add_child(button("Menu", func():
        save_game()
        App.go_menu()))
    l_title = label("", 21, MUTED)
    l_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    l_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    l_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    top.add_child(l_title)
    var spacer := Control.new()
    spacer.custom_minimum_size.x = 80
    spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
    top.add_child(spacer)
    add_child(tm)
    top_bar = tm

    b_light = button("Allumer une lanterne", open_palette)
    b_light.add_theme_font_override("font", font_title)
    b_light.add_theme_font_size_override("font_size", 30)
    b_light.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
    b_light.offset_left = -220
    b_light.offset_right = 220
    b_light.offset_top = -520
    b_light.offset_bottom = -446
    var lb := box(Color(0.55, 0.3, 0.1), 36)
    lb.border_color = GOLD
    lb.shadow_color = Color(1.0, 0.7, 0.3, 0.35)
    lb.shadow_size = 18
    b_light.add_theme_stylebox_override("normal", lb)
    b_light.add_theme_stylebox_override("hover", lb)
    add_child(b_light)

    var bm := MarginContainer.new()
    bm.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
    bm.offset_top = -96
    for side in ["left", "right", "bottom"]:
        bm.add_theme_constant_override("margin_" + side, 12)
    var bot := HBoxContainer.new()
    bot.add_theme_constant_override("separation", 8)
    bm.add_child(bot)
    for it in [["Rêves", open_dreams], ["Esprits", open_spirits], ["Veilleur", open_hint], ["Réglages", open_settings]]:
        var b := button(it[0], it[1])
        b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        b.custom_minimum_size.y = 64
        bot.add_child(b)
    add_child(bm)
    bottom_bar = bm

    # palette
    pal_ui = Control.new()
    pal_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
    pal_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(pal_ui)
    var q := label("Quelle couleur, ce soir ?", 36, GOLD)
    q.add_theme_font_override("font", font_title)
    q.set_anchors_preset(Control.PRESET_TOP_WIDE)
    q.offset_top = 70
    q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    pal_ui.add_child(q)
    var sub := label("Au centre, pâle. Au bord, vive. Personne ne te demande pourquoi.", 19, MUTED)
    sub.set_anchors_preset(Control.PRESET_TOP_WIDE)
    sub.offset_top = 124
    sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    pal_ui.add_child(sub)
    l_pick = label("", 26, INK)
    l_pick.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
    l_pick.offset_left = -300
    l_pick.offset_right = 300
    l_pick.offset_top = -405
    l_pick.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    pal_ui.add_child(l_pick)
    var ph := HBoxContainer.new()
    ph.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
    ph.offset_left = -320
    ph.offset_right = 320
    ph.offset_top = -130
    ph.offset_bottom = -60
    ph.add_theme_constant_override("separation", 12)
    pal_ui.add_child(ph)
    var bc := button("Plus tard", func(): set_view("home"))
    bc.custom_minimum_size.x = 180
    ph.add_child(bc)
    b_release = button("Lâcher la lanterne", release)
    b_release.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    b_release.add_theme_font_size_override("font_size", 26)
    ph.add_child(b_release)

    # vol
    fly_ui = Control.new()
    fly_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
    fly_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(fly_ui)
    l_fly = label("", 18, MUTED)
    l_fly.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
    l_fly.offset_top = -70
    l_fly.offset_left = 20
    l_fly.offset_right = -20
    l_fly.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    l_fly.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    fly_ui.add_child(l_fly)
    card_panel = PanelContainer.new()
    card_panel.add_theme_stylebox_override("panel", box(Color(0.32, 0.05, 0.1, 0.9), 18))
    card_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
    card_panel.offset_left = -320
    card_panel.offset_right = 320
    card_panel.offset_top = 40
    card_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
    card_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var cvb := VBoxContainer.new()
    cvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
    card_panel.add_child(cvb)
    card_title = label("", 19, GOLD)
    cvb.add_child(card_title)
    card_text = label("", 23, INK)
    card_text.add_theme_font_override("font", font_title)
    card_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    card_text.custom_minimum_size.x = 600
    cvb.add_child(card_text)
    card_panel.visible = false
    fly_ui.add_child(card_panel)

    sheet_layer = Control.new()
    sheet_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
    sheet_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(sheet_layer)
    toast_panel = PanelContainer.new()
    toast_panel.add_theme_stylebox_override("panel", box(Color(0.32, 0.05, 0.1, 0.95), 16))
    toast_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
    toast_panel.offset_left = -320
    toast_panel.offset_right = 320
    toast_panel.offset_top = -112
    toast_panel.offset_bottom = -112
    toast_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
    toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    toast_panel.modulate.a = 0.0
    toast_label = label("", 19)
    toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    toast_label.custom_minimum_size.x = 600
    toast_panel.add_child(toast_label)
    add_child(toast_panel)


func refresh_top() -> void:
    var n: int = S["lanterns"].size()
    l_title.text = "%s · %d lanterne%s" % [moon_name(), n, "s" if n > 1 else ""]


func toast(text: String) -> void:
    toast_label.text = text
    if toast_tw != null:
        toast_tw.kill()
    toast_tw = create_tween()
    toast_tw.tween_property(toast_panel, "modulate:a", 1.0, 0.25)
    toast_tw.tween_interval(3.6)
    toast_tw.tween_property(toast_panel, "modulate:a", 0.0, 0.5)


func close_sheet() -> void:
    for c in sheet_layer.get_children():
        c.queue_free()


func make_sheet(title: String) -> VBoxContainer:
    close_sheet()
    sfx.play("page")
    var dim := ColorRect.new()
    dim.color = Color(0, 0, 0.03, 0.6)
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
    v.add_theme_constant_override("separation", 14)
    m.add_child(v)
    var h := HBoxContainer.new()
    v.add_child(h)
    var tl := label(title, 30, GOLD)
    tl.add_theme_font_override("font", font_title)
    tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    h.add_child(tl)
    return v


func close_button(v: Control, text := "Fermer") -> void:
    var b := button(text, close_sheet)
    b.custom_minimum_size.y = 60
    v.add_child(b)


func popup(title: String, text: String) -> void:
    var v := make_sheet(title)
    add_text(v, text)
    close_button(v, "D'accord")


func open_dreams() -> void:
    var v := make_sheet("Carnet des rêves")
    var total := Data.DREAMS.size() * Data.COLORS.size()
    add_text(v, "%d / %d rêves éveillés. Chaque rêve change selon la couleur de la lanterne qui le frôle." % [S["dreams"].size(), total], 18, MUTED)
    var sc := ScrollContainer.new()
    sc.custom_minimum_size = Vector2(620, minf(820.0, size.y - 330.0))
    sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    v.add_child(sc)
    var list := VBoxContainer.new()
    list.add_theme_constant_override("separation", 6)
    list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    sc.add_child(list)
    for kind in Data.DREAMS:
        var dk: Dictionary = Data.DREAMS[kind]
        var row := HBoxContainer.new()
        var ic := DreamIcon.new()
        ic.game = self
        ic.kind = kind
        ic.custom_minimum_size = Vector2(70, 60)
        row.add_child(ic)
        var nl := label(dk["name"], 24, GOLD)
        nl.add_theme_font_override("font", font_title)
        nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        row.add_child(nl)
        var dots := ColorDots.new()
        dots.game = self
        dots.kind = kind
        dots.custom_minimum_size = Vector2(170, 40)
        row.add_child(dots)
        list.add_child(row)
        for c in Data.WHEEL:
            if S["dreams"].has(kind + ":" + c):
                var ll := label("• " + String(dk["lines"][c]), 18, Color(Data.COLORS[c]["c"]).lerp(INK, 0.45))
                ll.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
                ll.custom_minimum_size.x = 580
                list.add_child(ll)
    close_button(v)


func open_spirits() -> void:
    var v := make_sheet("Esprits du ciel")
    var have: Array = S["spirits"]
    add_text(v, "%d / %d esprits réveillés. Touche un esprit pour son souvenir." % [have.size(), Data.SPIRITS.size()], 18, MUTED)
    var g := GridContainer.new()
    g.columns = 3
    g.add_theme_constant_override("h_separation", 8)
    g.add_theme_constant_override("v_separation", 8)
    v.add_child(g)
    for sp in Data.SPIRITS:
        var id: String = sp["id"]
        var b := Button.new()
        b.custom_minimum_size = Vector2(200, 128)
        b.clip_text = true
        if id in have:
            var ic := SpiritIcon.new()
            ic.game = self
            ic.id = id
            ic.scale_k = 0.8
            ic.set_anchors_preset(Control.PRESET_FULL_RECT)
            ic.offset_bottom = -30
            ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
            b.add_child(ic)
            var nl := label(sp["name"], 15, INK)
            nl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
            nl.offset_top = -30
            nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
            nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
            b.add_child(nl)
            b.pressed.connect(func(): popup(sp["name"], sp["story"]))
        else:
            b.text = "?"
            b.add_theme_font_size_override("font_size", 40)
            b.pressed.connect(func(): toast("Cet esprit dort encore. Le veilleur en sait peut-être quelque chose."))
        g.add_child(b)
    close_button(v)


func open_hint() -> void:
    var hs := hints()
    var v := make_sheet("Le veilleur")
    if hs.is_empty():
        add_text(v, "Le veilleur s'est endormi en souriant. Il n'a plus de secret à murmurer.")
        close_button(v)
        return
    sfx.play("hint")
    var k: int = int(S["hint"]) % hs.size()
    add_text(v, "Le vieil homme lève sa lanterne et murmure :", 19, MUTED)
    var l := add_text(v, "« %s »" % hs[k]["hint"], 25, GOLD)
    l.add_theme_font_override("font", font_title)
    var h := HBoxContainer.new()
    h.add_theme_constant_override("separation", 10)
    v.add_child(h)
    if hs.size() > 1:
        var b := button("Un autre murmure", func():
            S["hint"] = int(S["hint"]) + 1
            open_hint())
        b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        b.custom_minimum_size.y = 60
        h.add_child(b)
    var c := button("Merci", close_sheet)
    c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    c.custom_minimum_size.y = 60
    h.add_child(c)


func open_settings() -> void:
    var v := make_sheet("Réglages")
    add_text(v, "En automatique, le jeu passe en mode veille quand il te sent fatigué (heure tardive, couleur pâle, lanterne laissée seule) : la lanterne se guide seule et tout ralentit.", 18, MUTED)
    var g := GridContainer.new()
    g.columns = 3
    g.add_theme_constant_override("h_separation", 8)
    v.add_child(g)
    for it in [["auto", "Automatique"], ["veille", "Veille"], ["eveil", "Éveillé"]]:
        var id: String = it[0]
        var b := button(it[1] + (" ✓" if S["settings"]["mode"] == id else ""), func():
            S["settings"]["mode"] = id
            save_game()
            open_settings())
        b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        b.custom_minimum_size = Vector2(196, 60)
        g.add_child(b)
    for it in [["music", "Musique"], ["sound", "Sons"]]:
        var key: String = it[0]
        var cb := CheckButton.new()
        cb.text = it[1]
        cb.button_pressed = S["settings"][key]
        cb.toggled.connect(func(on: bool):
            S["settings"][key] = on
            if key == "music":
                sfx.set_music(on)
            else:
                sfx.sound_on = on
            save_game())
        v.add_child(cb)
    add_text(v, "Aujourd'hui : %s · %s · nuit n° %d" % [moon_name(), season["name"], nights().size() + (0 if night_key(Time.get_unix_time_from_system()) in nights() else 1)], 17, MUTED)
    var h := HBoxContainer.new()
    h.add_theme_constant_override("separation", 10)
    v.add_child(h)
    var ri := button("Revoir l'histoire", func():
        close_sheet()
        popup("Le Ciel des Lanternes", Data.INTRO))
    ri.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    ri.custom_minimum_size.y = 60
    h.add_child(ri)
    var c := button("Fermer", close_sheet)
    c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    c.custom_minimum_size.y = 60
    h.add_child(c)


class SpiritIcon extends Control:
    const Art := preload("res://games/sky-lanterns/art.gd")
    const Data := preload("res://games/sky-lanterns/data.gd")
    var game
    var id := ""
    var scale_k := 1.4

    func _process(_d: float) -> void:
        queue_redraw()

    func _draw() -> void:
        var sp: Dictionary = game.spirit_by_id(id)
        Art.spirit(self, id, size / 2.0 + Vector2(0, 8), Data.COLORS[sp["color"]]["c"], scale_k, game.t)


class DreamIcon extends Control:
    const Art := preload("res://games/sky-lanterns/art.gd")
    const Data := preload("res://games/sky-lanterns/data.gd")
    var game
    var kind := ""

    func _draw() -> void:
        var any := false
        for c in Data.WHEEL:
            if game.S["dreams"].has(kind + ":" + c):
                any = true
        Art.dream(self, kind, size / 2.0 + Vector2(0, 4), Color(0.9, 0.85, 1.0), 1.0 if any else 0.0, 0.0, 0.5)


class ColorDots extends Control:
    const Art := preload("res://games/sky-lanterns/art.gd")
    const Data := preload("res://games/sky-lanterns/data.gd")
    var game
    var kind := ""

    func _draw() -> void:
        var n: int = Data.WHEEL.size()
        for i in range(n):
            var c: String = Data.WHEEL[i]
            var col: Color = Data.COLORS[c]["c"]
            var p := Vector2(14 + i * 28, size.y / 2.0)
            if game.S["dreams"].has(kind + ":" + c):
                draw_circle(p, 10, col)
            else:
                draw_arc(p, 9, 0, TAU, 16, Color(col, 0.5), 2.0)
