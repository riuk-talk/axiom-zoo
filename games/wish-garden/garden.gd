extends Control
# Le Jardin des Vœux : des pièces tombent dans un jardin de temple et rebondissent jusqu'aux coupes.
# Le jardin s'adapte à l'humeur du joueur (calme, jardinier, défi), devinée d'après son rythme
# et l'heure, ou choisie à la main. Il change chaque jour (météo, esprit) et selon la saison.
# Pas d'énergie, pas de minuteur bloquant, pas de pub, pas d'achat, rien n'est envoyé hors du téléphone.

const Data := preload("res://games/wish-garden/data.gd")
const UiKit := preload("res://shared/ui/ui_kit.gd")
const Art := preload("res://games/wish-garden/art.gd")
const Board := preload("res://games/wish-garden/board.gd")
const Sfx := preload("res://games/wish-garden/sfx.gd")
const SAVE := "user://wish_garden.json"

const GOLD := Color(1.0, 0.82, 0.38)
const LACQUER := Color(0.2, 0.06, 0.05, 0.94)
const INK := Color(1.0, 0.95, 0.86)
const MUTED := Color(0.86, 0.76, 0.62)
const LEVELS := [0, 150, 300, 600, 1000, 2000, 3500, 6000, 10000, 16000]

var S: Dictionary = {}
var board
var sfx
var bg: Control
var font_title: Font
var font_body: Font

# journée
var spirit: Dictionary
var weather: Dictionary
var season: Dictionary
var particles: Array = []

# humeur
var energy := 0.5
var mode := "normal"            # calm | normal | challenge (effectif)
var tap_log: Array = []
var eval_t := 0.0
var session_t := 0.0
var offer_cd := 60.0
var calm_k := 0.0               # 0..1, adoucit couleurs et musique

# jeu
var holding := false
var hold_x := 0.0
var hold_t := 0.0
var drops_since_growth := 0
var reels: Array = []
var rain_left := 0
var rain_t := 0.0
var lantern_double := 0
var koi_boost := 0.0
var challenge: Dictionary = {}
var plant_kind := ""

# interface
var l_coins: Label
var l_level: Label
var mood_btn: Button
var reel_box: HBoxContainer
var banner: PanelContainer
var banner_text: Label
var banner_actions: HBoxContainer
var board_host: Control
var drawer: PanelContainer
var drawer_list: HBoxContainer
var sheet_layer: Control
var toast_panel: PanelContainer
var toast_label: Label
var toast_tw: Tween
var garden_btn: Button


# =====================================================================
# État
# =====================================================================

func new_state() -> Dictionary:
    var g: Array = []
    for r in range(Data.ROWS):
        for c in range(Data.COLS):
            var k := ""
            if (r + c) % 3 != 2:
                k = "stone"
            if (r == 2 and c == 2) or (r == 4 and c == 3) or (r == 5 and c == 0):
                k = "bell"
            g.append(k)
    return {"v": 1, "coins": Data.START_COINS, "earned": 0, "garden": g, "jade": {}, "gong": 0,
        "day": "", "stats": {"drops": 0, "wishes": 0, "best_combo": 0, "bells": 0, "challenges": 0},
        "settings": {"music": true, "sound": true, "mood": "auto"}}


func load_game() -> void:
    S = new_state()
    if not FileAccess.file_exists(SAVE):
        return
    var d = JSON.parse_string(FileAccess.open(SAVE, FileAccess.READ).get_as_text())
    if typeof(d) == TYPE_DICTIONARY and d.get("v", 0) == 1:
        for k in d:
            S[k] = d[k]
        for k in ["drops", "wishes", "best_combo", "bells", "challenges"]:
            S["stats"][k] = int(S["stats"].get(k, 0))


func save_game() -> void:
    var f := FileAccess.open(SAVE, FileAccess.WRITE)
    if f != null:
        f.store_string(JSON.stringify(S))


func garden_level() -> int:
    var lv := 1
    for i in range(LEVELS.size()):
        if S["earned"] >= LEVELS[i]:
            lv = i + 1
    return lv


func gain(n: int) -> void:
    S["coins"] += n
    S["earned"] += n
    var before := garden_level()
    if n > 0:
        for kind in Data.PLANT_ORDER:
            var u: int = Data.ELEMENTS[kind]["unlock"]
            if u > 0 and S["earned"] - n < u and S["earned"] >= u:
                toast("Nouvel élément à planter : %s" % Data.ELEMENTS[kind]["name"])
                sfx.play("wish")
    refresh_top()


# =====================================================================
# Journée : météo, esprit, saison
# =====================================================================

func setup_day() -> void:
    var d := Time.get_date_dict_from_system()
    var key := "%04d-%02d-%02d" % [d["year"], d["month"], d["day"]]
    var h := hash(key)
    spirit = Data.SPIRITS[absi(h) % Data.SPIRITS.size()]
    weather = Data.WEATHERS[absi(h / 7) % Data.WEATHERS.size()]
    var m: int = d["month"]
    season = Data.SEASONS[0 if m in [3, 4, 5] else (1 if m in [6, 7, 8] else (2 if m in [9, 10, 11] else 3))]
    board.gravity = 0.65 if spirit["id"] == "crane" else (1.12 if weather["id"] == "rain" else 1.0)
    board.bounce_bonus = 0.12 if spirit["id"] == "dragon" else (-0.08 if weather["id"] == "snow" else 0.0)
    board.wind = 55.0 if weather["id"] == "wind" else 0.0
    if S["day"] != key:
        S["day"] = key
        var first: bool = S["stats"]["drops"] == 0
        await get_tree().process_frame
        popup(season["name"], ("Bienvenue au Jardin des Vœux. Touche le jardin pour lâcher une pièce, ou laisse ton doigt posé pour une pluie de pièces.\n\n" if first else "") + "Aujourd'hui : %s. L'esprit du jour est %s : %s." % [weather["name"], spirit["name"], spirit["rule"]])


# =====================================================================
# Humeur
# =====================================================================

func start_mood() -> void:
    var hr: int = Time.get_time_dict_from_system()["hour"]
    energy = 0.3 if (hr >= 22 or hr < 6) else (0.45 if hr < 9 else 0.55)
    update_mode(false)


func update_mode(announce := true) -> void:
    var pref: String = S["settings"]["mood"]
    var m := pref
    if pref == "auto":
        m = "calm" if energy < 0.38 else "normal"
        if not challenge.is_empty():
            m = "challenge"
    if m != mode:
        mode = m
        if announce:
            toast(Data.MODES[mode]["say"])
    mood_btn.text = "Humeur : " + Data.MODES[mode]["name"] + (" (auto)" if pref == "auto" else "")
    garden_btn.visible = mode != "calm" or pref == "calm"
    if pref == "challenge" and challenge.is_empty():
        start_challenge()


func mood_tick(delta: float) -> void:
    session_t += delta
    eval_t += delta
    offer_cd = maxf(0.0, offer_cd - delta)
    calm_k = move_toward(calm_k, 1.0 if mode == "calm" else 0.0, delta * 0.3)
    if sfx.music != null:
        sfx.music.pitch_scale = 1.0 - 0.08 * calm_k
        sfx.music.volume_db = -10.0 - 4.0 * calm_k
    if eval_t < 15.0:
        return
    eval_t = 0.0
    var now := session_t
    tap_log = tap_log.filter(func(x): return now - x < 40.0)
    if tap_log.size() >= 4:
        var avg: float = (tap_log[tap_log.size() - 1] - tap_log[0]) / float(tap_log.size() - 1)
        if avg > 2.4:
            energy -= 0.05
        elif avg < 1.0:
            energy += 0.05
    if session_t > 1200.0:
        energy -= 0.02
    energy = clampf(energy, 0.0, 1.0)
    update_mode()
    if S["settings"]["mood"] == "auto" and energy > 0.66 and challenge.is_empty() and offer_cd <= 0.0 and drawer == null:
        offer_cd = 150.0
        offer_challenge()


# =====================================================================
# Défis
# =====================================================================

func offer_challenge() -> void:
    show_banner("Tu as l'air en forme. Un petit défi ?", [["Relever", func():
        energy = minf(1.0, energy + 0.12)
        start_challenge()], ["Plus tard", func():
        energy = maxf(0.0, energy - 0.12)
        hide_banner()
        update_mode()]])


func start_challenge() -> void:
    var base: Dictionary = Data.CHALLENGES[randi() % Data.CHALLENGES.size()]
    challenge = base.duplicate()
    challenge["left"] = base["drops"]
    challenge["prog"] = 0
    update_mode()
    sfx.play("chime")
    render_challenge()


func render_challenge() -> void:
    if challenge.is_empty():
        return
    show_banner((challenge["say"] % challenge["n"]) + "\n%d / %d   ·   lancers restants : %d" % [mini(challenge["prog"], challenge["n"]), challenge["n"], challenge["left"]], [["Abandonner", func(): end_challenge(false)]])


func challenge_event(kind: String, value := 1, cup := -1) -> void:
    if challenge.is_empty():
        return
    match challenge["type"]:
        "cup":
            if kind == "cup" and cup == challenge["cup"]:
                challenge["prog"] += 1
        "combo":
            if kind == "combo":
                challenge["prog"] = maxi(challenge["prog"], value)
        "bells":
            if kind == "bell":
                challenge["prog"] += 1
        "wish":
            if kind == "wish":
                challenge["prog"] += 1
    if challenge["prog"] >= challenge["n"]:
        end_challenge(true)
    else:
        render_challenge()


func end_challenge(won: bool) -> void:
    if challenge.is_empty():
        return
    challenge = {}
    hide_banner()
    if won:
        var reward := 60 + randi() % 60
        gain(reward)
        S["stats"]["challenges"] += 1
        energy = minf(1.0, energy + 0.05)
        sfx.play("wish")
        var extra := ""
        if randf() < 0.35:
            extra = "\n" + give_jade()
        popup("Défi réussi !", "+%d pièces.%s" % [reward, extra])
    else:
        energy = maxf(0.0, energy - 0.06)
        gain(10)
        toast("Pas grave. Le chat te laisse 10 pièces pour la route.")
    update_mode()
    save_game()


# =====================================================================
# Règles
# =====================================================================

func cup_pay(i: int) -> int:
    var p: int = Data.CUPS[i]["pay"]
    if i == 2 and spirit.get("id", "") == "turtle":
        p *= 2
    return p


func player_drop(x: float) -> void:
    if S["coins"] <= 0:
        S["coins"] += Data.GIFT
        toast("Le chat porte-bonheur glisse %d pièces dans ta bourse." % Data.GIFT)
        sfx.play("wish")
    S["coins"] -= 1
    S["stats"]["drops"] += 1
    board.drop(x)
    sfx.play("drop", randf_range(0.92, 1.08), -4.0)
    refresh_top()
    if not challenge.is_empty():
        challenge["left"] -= 1
        render_challenge()
    # en mode calme, le jardin pousse tout seul
    drops_since_growth += 1
    if mode == "calm" and drops_since_growth >= 25:
        drops_since_growth = 0
        auto_grow()


func auto_grow() -> void:
    var empty: Array = []
    for i in range(S["garden"].size()):
        if S["garden"][i] == "":
            empty.append(i)
    if empty.is_empty():
        return
    var opts: Array = Data.PLANT_ORDER.filter(func(k): return S["earned"] >= Data.ELEMENTS[k]["unlock"])
    var kind: String = opts[randi() % opts.size()]
    var i: int = empty[randi() % empty.size()]
    S["garden"][i] = kind
    board.rebuild()
    board.burst(board.slots[i], Color(0.7, 1.0, 0.6), 14)
    sfx.play("plant")
    toast("Le jardin a poussé tout seul : %s." % Data.ELEMENTS[kind]["name"].to_lower())


func on_hit(c: RigidBody2D, kind: String, i: int, p: Vector2) -> void:
    var hits: int = c.get_meta("hits")
    match kind:
        "bell":
            sfx.play("bell", 0.85 + 0.06 * (i / Data.COLS), -2.0)
            S["stats"]["bells"] += 1
            challenge_event("bell")
            if spirit["id"] == "fox":
                gain(1)
                board.float_text(p, "+1")
        "lantern":
            var lit: Dictionary = c.get_meta("lit")
            if not lit.has(i):
                lit[i] = true
                var n := 2 if lantern_double > 0 else 1
                gain(n)
                board.float_text(p, "+%d" % n)
                sfx.play("lantern", randf_range(0.95, 1.1), -3.0)
                if spirit["id"] == "tanuki" and randf() < 0.25:
                    board.drop(p.x, true)
                    board.float_text(p + Vector2(0, -20), "Tanuki !", Color(0.8, 1, 0.7))
        "gong":
            S["gong"] += 1
            sfx.play("gong", 1.0, -2.0)
            if S["gong"] % 10 == 0:
                start_rain(12)
                toast("Dix coups de gong : pluie d'or !")
        "koi":
            sfx.play("splash", randf_range(0.9, 1.1), -6.0)
        "lotus":
            sfx.play("soft", 1.0, -8.0)
        _:
            if board._hit_cd <= 0.0:
                board._hit_cd = 0.05
                sfx.play("tick", randf_range(0.85, 1.25), -10.0)
    if hits in [6, 10, 15, 20]:
        board.float_text(p + Vector2(0, -24), "Combo %d" % hits, Color(1, 0.7, 0.9))
        board.burst(p, Color(1, 0.8, 0.9), 8)
    if spirit["id"] == "rabbit" and hits > 0 and hits % 8 == 0:
        gain(5)
        board.float_text(p, "+5 lapin")
    if hits > S["stats"]["best_combo"]:
        S["stats"]["best_combo"] = hits
    challenge_event("combo", hits)


func on_cup(i: int, hits: int, p: Vector2) -> void:
    var pay := cup_pay(i)
    gain(pay)
    board.float_text(Vector2(p.x, board.H - board.CUP_H), "+%d" % pay)
    board.burst(Vector2(p.x, board.H - board.CUP_H + 20), GOLD, 6 + pay)
    sfx.play("cup", 0.9 + 0.05 * pay, -3.0)
    challenge_event("cup", 1, i)
    var sym: String = Data.CUPS[i]["sym"]
    if i == 4 and randf() < 0.04:
        toast(give_jade())
    reels.append(sym)
    if reels.size() > 3:
        reels.pop_front()
    render_reels()
    if reels.size() == 3 and reels[0] == reels[1] and reels[1] == reels[2]:
        wish(sym)
        reels.clear()
        await get_tree().create_timer(0.6).timeout
        render_reels()


func wish(sym: String) -> void:
    var w: Dictionary = Data.WISHES[sym]
    S["stats"]["wishes"] += 1
    sfx.play("wish")
    sfx.play("gong", 0.8)
    if w["coins"] > 0:
        gain(w["coins"])
    var text: String = w["text"]
    match sym:
        "lantern":
            lantern_double = 20
        "koi":
            koi_boost = 60.0
            board.koi_speed = 1.7
        "cat":
            start_rain(w["rain"])
        "jade":
            text += "\n" + give_jade()
    show_wish(text + ("  (+%d)" % w["coins"] if w["coins"] > 0 else ""))
    challenge_event("wish")
    save_game()


func give_jade() -> String:
    var missing: Array = Data.JADE.filter(func(j): return not S["jade"].has(j))
    if missing.is_empty():
        gain(50)
        return "Toutes les statuettes sont à toi : +50 pièces."
    var j: String = missing[randi() % missing.size()]
    S["jade"][j] = true
    if S["jade"].size() == Data.JADE.size():
        gain(500)
        return "Statuette de jade : %s. L'album est complet : +500 pièces !" % j
    return "Statuette de jade : %s (%d / %d)." % [j, S["jade"].size(), Data.JADE.size()]


func start_rain(n: int) -> void:
    rain_left += n
    sfx.play("wish", 1.2)


# =====================================================================
# Jardinage
# =====================================================================

func on_board_press(p: Vector2) -> void:
    if drawer != null:
        garden_tap(p)
        return
    holding = true
    hold_x = p.x
    hold_t = 0.0
    tap_log.append(session_t)
    player_drop(p.x)


func garden_tap(p: Vector2) -> void:
    var i: int = board.slot_at(p)
    if i < 0:
        return
    var cur: String = S["garden"][i]
    if plant_kind != "" and cur == "":
        var cost: int = Data.ELEMENTS[plant_kind]["cost"]
        if S["coins"] < cost:
            sfx.play("error")
            toast("Il te faut %d pièces." % cost)
            return
        S["coins"] -= cost
        S["garden"][i] = plant_kind
        board.rebuild()
        board.burst(board.slots[i], Color(0.7, 1.0, 0.6), 12)
        sfx.play("plant")
        refresh_top()
        save_game()
        return
    if cur != "":
        board.selected = i if board.selected != i else -1
        plant_kind = ""
        sfx.play("tick", 1.3)
        render_drawer()
        return
    if board.selected >= 0 and cur == "":
        S["garden"][i] = S["garden"][board.selected]
        S["garden"][board.selected] = ""
        board.selected = -1
        board.rebuild()
        sfx.play("plant", 1.2)
        save_game()
        render_drawer()


func remove_selected() -> void:
    var i: int = board.selected
    if i < 0:
        return
    var kind: String = S["garden"][i]
    var refund: int = Data.ELEMENTS[kind]["cost"] / 2
    S["garden"][i] = ""
    S["coins"] += refund
    board.selected = -1
    board.rebuild()
    sfx.play("soft")
    refresh_top()
    render_drawer()
    save_game()


# =====================================================================
# Boucle
# =====================================================================

func _ready() -> void:
    texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    set_anchors_preset(Control.PRESET_FULL_RECT)
    font_title = load("res://shared/fonts/Alegreya-ExtraBold.woff2")
    font_body = load("res://shared/fonts/Nunito-ExtraBold.woff2")
    theme = make_theme()
    sfx = Sfx.new()
    add_child(sfx)
    load_game()
    build_ui()
    board.game = self
    sfx.sound_on = S["settings"]["sound"]
    sfx.set_music(S["settings"]["music"])
    await get_tree().process_frame
    board.setup(board_host.size)
    start_mood()
    setup_day()
    refresh_top()
    render_reels()


func _notification(what: int) -> void:
    if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
        save_game()


func _process(delta: float) -> void:
    mood_tick(delta)
    if holding:
        hold_t += delta
        var every := 0.26 if mode == "calm" else 0.34
        if hold_t >= every:
            hold_t = 0.0
            player_drop(hold_x + randf_range(-10, 10))
    if rain_left > 0:
        rain_t += delta
        if rain_t > 0.09:
            rain_t = 0.0
            rain_left -= 1
            board.drop(randf_range(30, board.W - 30), true)
            sfx.play("tick", randf_range(1.3, 1.6), -14.0)
    if koi_boost > 0.0:
        koi_boost -= delta
        if koi_boost <= 0.0:
            board.koi_speed = 1.0
    if not challenge.is_empty() and challenge["left"] <= 0 and board.coins.is_empty() and rain_left == 0:
        end_challenge(challenge["prog"] >= challenge["n"])
    _step_particles(delta)
    bg.queue_redraw()


func _step_particles(delta: float) -> void:
    var w: String = weather.get("id", "clear")
    var want: int = {"rain": 60, "snow": 40, "fireflies": 18, "clear": 10, "mist": 6, "wind": 14}.get(w, 10)
    while particles.size() < want:
        particles.append({"p": Vector2(randf() * size.x, randf() * size.y), "s": randf()})
    for q in particles:
        var v := Vector2.ZERO
        match w:
            "rain":
                v = Vector2(-40, 700)
            "snow":
                v = Vector2(sin(session_t + q["s"] * 10.0) * 20.0, 50)
            "fireflies":
                v = Vector2(sin(session_t * 0.7 + q["s"] * 20.0), cos(session_t * 0.9 + q["s"] * 13.0)) * 18.0
            "wind":
                v = Vector2(160, 30)
            _:
                v = Vector2(10, 35)   # pétales ou feuilles de la saison
        q["p"] += v * delta * (0.5 + q["s"])
        if q["p"].y > size.y + 10:
            q["p"] = Vector2(randf() * size.x, -10)
        if q["p"].x > size.x + 10:
            q["p"].x = -10
        if q["p"].x < -10:
            q["p"].x = size.x + 10


func _draw_bg() -> void:
    Art.background(bg, bg.size, season if not season.is_empty() else Data.SEASONS[0], calm_k, session_t)
    var w: String = weather.get("id", "clear")
    var leaf: Color = (season if not season.is_empty() else Data.SEASONS[0])["leaf"]
    for q in particles:
        match w:
            "rain":
                bg.draw_line(q["p"], q["p"] + Vector2(-3, 14), Color(0.7, 0.8, 1.0, 0.35), 1.2)
            "snow":
                bg.draw_circle(q["p"], 2.0 + q["s"] * 2.0, Color(1, 1, 1, 0.75))
            "fireflies":
                var a := 0.4 + 0.6 * sin(session_t * 3.0 + q["s"] * 30.0)
                bg.draw_circle(q["p"], 6.0, Color(1, 0.95, 0.4, 0.12 * a))
                bg.draw_circle(q["p"], 2.0, Color(1, 0.95, 0.5, a))
            _:
                bg.draw_colored_polygon(Art.ellipse(q["p"], 4.0, 2.2, 8), Color(leaf, 0.7))
    if w == "mist":
        for k in range(4):
            var y := bg.size.y * (0.45 + k * 0.13) + sin(session_t * 0.2 + k) * 12.0
            bg.draw_rect(Rect2(0, y, bg.size.x, 60), Color(0.8, 0.82, 0.9, 0.06))


# =====================================================================
# Interface
# =====================================================================

func make_theme() -> Theme:
    var th := Theme.new()
    th.default_font = font_body
    th.default_font_size = 22
    th.set_color("font_color", "Label", INK)
    var b := lacquer_box(Color(0.62, 0.14, 0.1), 16)
    b.content_margin_left = 14
    b.content_margin_right = 14
    b.content_margin_top = 8
    b.content_margin_bottom = 8
    var pr := b.duplicate()
    pr.bg_color = Color(0.5, 0.1, 0.08)
    var dis := b.duplicate()
    dis.bg_color = Color(0.3, 0.22, 0.2)
    dis.border_color = Color(0.5, 0.42, 0.3)
    for st in ["normal", "hover"]:
        th.set_stylebox(st, "Button", b)
    th.set_stylebox("pressed", "Button", pr)
    th.set_stylebox("disabled", "Button", dis)
    th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
    for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
        th.set_color(k, "Button", Color(1, 0.93, 0.78))
    th.set_color("font_disabled_color", "Button", Color(0.7, 0.62, 0.55))
    UiKit.skin_theme(th)
    return th


func lacquer_box(fill := LACQUER, radius := 16) -> StyleBoxFlat:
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


func button(text: String, action: Callable) -> Button:
    var b := Button.new()
    b.text = text
    b.pressed.connect(func():
        sfx.play("tick", 1.4, -6.0)
        action.call())
    var ik: String = {"Menu": "menu", "Niveaux": "levels", "Rejouer": "restart", "−": "minus", "+": "plus"}.get(text, "")
    if ik != "":
        UiKit.iconize(b, ik)
    return b


func build_ui() -> void:
    bg = Control.new()
    bg.set_anchors_preset(Control.PRESET_FULL_RECT)
    bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
    bg.draw.connect(_draw_bg)
    add_child(bg)
    var safe := MarginContainer.new()
    safe.set_anchors_preset(Control.PRESET_FULL_RECT)
    safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
    for side in ["left", "right"]:
        safe.add_theme_constant_override("margin_" + side, 0)
    safe.add_theme_constant_override("margin_top", 8)
    safe.add_theme_constant_override("margin_bottom", 10)
    add_child(safe)
    var col := VBoxContainer.new()
    col.mouse_filter = Control.MOUSE_FILTER_IGNORE
    col.add_theme_constant_override("separation", 6)
    safe.add_child(col)
    # barre du haut
    var top := HBoxContainer.new()
    top.add_theme_constant_override("separation", 8)
    var tm := MarginContainer.new()
    for side in ["left", "right"]:
        tm.add_theme_constant_override("margin_" + side, 10)
    tm.add_child(top)
    col.add_child(tm)
    top.add_child(button("Menu", func():
        save_game()
        App.go_menu()))
    var cp := PanelContainer.new()
    cp.add_theme_stylebox_override("panel", lacquer_box(Color(0.12, 0.05, 0.05, 0.85), 20))
    var ch := HBoxContainer.new()
    cp.add_child(ch)
    var cicon := CoinIcon.new()
    cicon.custom_minimum_size = Vector2(26, 26)
    ch.add_child(cicon)
    l_coins = label("", 24, GOLD)
    ch.add_child(l_coins)
    top.add_child(cp)
    l_level = label("", 18, MUTED)
    l_level.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    l_level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    top.add_child(l_level)
    mood_btn = button("Humeur", open_mood)
    mood_btn.add_theme_font_size_override("font_size", 17)
    top.add_child(mood_btn)
    # rouleaux de la machine à vœux
    var rm := CenterContainer.new()
    col.add_child(rm)
    var rp := PanelContainer.new()
    rp.add_theme_stylebox_override("panel", lacquer_box(Color(0.1, 0.04, 0.04, 0.9), 14))
    rm.add_child(rp)
    reel_box = HBoxContainer.new()
    reel_box.add_theme_constant_override("separation", 8)
    rp.add_child(reel_box)
    # bandeau (défis, propositions)
    banner = PanelContainer.new()
    banner.add_theme_stylebox_override("panel", lacquer_box(Color(0.14, 0.2, 0.12, 0.92), 14))
    banner.visible = false
    var bm := MarginContainer.new()
    for side in ["left", "right"]:
        bm.add_theme_constant_override("margin_" + side, 10)
    bm.add_child(banner)
    col.add_child(bm)
    var bh := HBoxContainer.new()
    banner.add_child(bh)
    banner_text = label("", 18)
    banner_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    banner_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    bh.add_child(banner_text)
    banner_actions = HBoxContainer.new()
    bh.add_child(banner_actions)
    # plateau
    board_host = Control.new()
    board_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
    board_host.mouse_filter = Control.MOUSE_FILTER_STOP
    board_host.gui_input.connect(_board_input)
    col.add_child(board_host)
    board = Board.new()
    board_host.add_child(board)
    # barre du bas
    var bot := HBoxContainer.new()
    bot.add_theme_constant_override("separation", 8)
    var botm := MarginContainer.new()
    for side in ["left", "right"]:
        botm.add_theme_constant_override("margin_" + side, 10)
    botm.add_child(bot)
    col.add_child(botm)
    garden_btn = button("Jardiner", toggle_drawer)
    garden_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    garden_btn.custom_minimum_size.y = 60
    bot.add_child(garden_btn)
    var album := button("Album", open_album)
    album.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    bot.add_child(album)
    var sett := button("Réglages", open_mood)
    sett.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    bot.add_child(sett)
    # couches au-dessus
    sheet_layer = Control.new()
    sheet_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
    sheet_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(sheet_layer)
    toast_panel = PanelContainer.new()
    toast_panel.add_theme_stylebox_override("panel", lacquer_box(Color(0.1, 0.04, 0.04, 0.95), 14))
    toast_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
    toast_panel.offset_top = -100
    toast_panel.offset_bottom = -100
    toast_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
    toast_panel.offset_left = -320
    toast_panel.offset_right = 320
    toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    toast_panel.modulate.a = 0.0
    toast_label = label("", 19)
    toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    toast_panel.add_child(toast_label)
    add_child(toast_panel)


func _board_input(e: InputEvent) -> void:
    if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
        if e.pressed:
            on_board_press(e.position)
        else:
            holding = false
    elif e is InputEventMouseMotion and holding:
        hold_x = e.position.x


func refresh_top() -> void:
    if l_coins == null:
        return
    l_coins.text = str(int(S["coins"]))
    l_level.text = "Jardin niv. %d" % garden_level()


func render_reels() -> void:
    for c in reel_box.get_children():
        c.queue_free()
    for k in range(3):
        var r := ReelIcon.new()
        r.sym = reels[k] if k < reels.size() else ""
        r.custom_minimum_size = Vector2(70, 58)
        reel_box.add_child(r)


func show_banner(text: String, actions: Array) -> void:
    banner.visible = true
    banner_text.text = text
    for c in banner_actions.get_children():
        c.queue_free()
    for a in actions:
        var b := button(a[0], a[1])
        b.add_theme_font_size_override("font_size", 18)
        banner_actions.add_child(b)


func hide_banner() -> void:
    banner.visible = false


func show_wish(text: String) -> void:
    var l := label(text, 26, GOLD)
    l.add_theme_font_override("font", font_title)
    l.add_theme_color_override("font_outline_color", Color(0.2, 0.05, 0.02))
    l.add_theme_constant_override("outline_size", 8)
    l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    l.set_anchors_preset(Control.PRESET_CENTER)
    l.offset_left = -320
    l.offset_right = 320
    l.offset_top = -60
    l.offset_bottom = 60
    l.mouse_filter = Control.MOUSE_FILTER_IGNORE
    l.pivot_offset = Vector2(320, 60)
    l.scale = Vector2(0.4, 0.4)
    add_child(l)
    move_child(l, sheet_layer.get_index())
    var tw := create_tween()
    tw.tween_property(l, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
    tw.tween_interval(2.2)
    tw.tween_property(l, "modulate:a", 0.0, 0.5)
    tw.tween_callback(l.queue_free)


func toast(t: String) -> void:
    toast_label.text = t
    if toast_tw != null:
        toast_tw.kill()
    toast_tw = create_tween()
    toast_tw.tween_property(toast_panel, "modulate:a", 1.0, 0.2)
    toast_tw.tween_interval(2.6)
    toast_tw.tween_property(toast_panel, "modulate:a", 0.0, 0.4)


# ---------- tiroir du jardin ----------

func toggle_drawer() -> void:
    if drawer != null:
        drawer.queue_free()
        drawer = null
        board.edit = false
        board.selected = -1
        plant_kind = ""
        return
    board.edit = true
    drawer = PanelContainer.new()
    drawer.add_theme_stylebox_override("panel", lacquer_box())
    drawer.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
    drawer.offset_top = -330
    drawer.offset_bottom = -84
    drawer.offset_left = 8
    drawer.offset_right = -8
    sheet_layer.add_child(drawer)
    render_drawer()


func render_drawer() -> void:
    if drawer == null:
        return
    for c in drawer.get_children():
        c.queue_free()
    var v := VBoxContainer.new()
    drawer.add_child(v)
    var hint := "Choisis un élément puis touche un cercle vide. Touche un élément du jardin pour le déplacer."
    if board.selected >= 0:
        hint = "%s choisi : touche un cercle vide pour le déplacer." % Data.ELEMENTS[S["garden"][board.selected]]["name"]
    var hl := label(hint, 17, MUTED)
    hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    v.add_child(hl)
    var sc := ScrollContainer.new()
    sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    sc.custom_minimum_size.y = 170
    v.add_child(sc)
    drawer_list = HBoxContainer.new()
    drawer_list.add_theme_constant_override("separation", 8)
    sc.add_child(drawer_list)
    for kind in Data.PLANT_ORDER:
        var el: Dictionary = Data.ELEMENTS[kind]
        var locked: bool = S["earned"] < el["unlock"]
        var b := Button.new()
        b.custom_minimum_size = Vector2(118, 160)
        var sb := lacquer_box(Color(0.32, 0.1, 0.07) if plant_kind != kind else Color(0.2, 0.4, 0.15), 12)
        for st in ["normal", "hover", "pressed", "disabled"]:
            b.add_theme_stylebox_override(st, sb)
        var bv := VBoxContainer.new()
        bv.set_anchors_preset(Control.PRESET_FULL_RECT)
        bv.mouse_filter = Control.MOUSE_FILTER_IGNORE
        b.add_child(bv)
        var ic := ElementIcon.new()
        ic.kind = kind
        ic.locked = locked
        ic.custom_minimum_size = Vector2(110, 84)
        ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
        bv.add_child(ic)
        var nl := label(el["name"], 16)
        nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
        bv.add_child(nl)
        var cl := label(("%d ●" % el["cost"]) if not locked else ("à %d gagnées" % el["unlock"]), 15, GOLD if not locked else MUTED)
        cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        cl.mouse_filter = Control.MOUSE_FILTER_IGNORE
        bv.add_child(cl)
        var k2: String = kind
        b.pressed.connect(func():
            if S["earned"] < Data.ELEMENTS[k2]["unlock"]:
                sfx.play("error")
                toast("Débloqué quand le jardin aura gagné %d pièces." % Data.ELEMENTS[k2]["unlock"])
                return
            plant_kind = k2 if plant_kind != k2 else ""
            board.selected = -1
            sfx.play("tick", 1.3)
            toast(Data.ELEMENTS[k2]["say"])
            render_drawer())
        drawer_list.add_child(b)
    var row := HBoxContainer.new()
    v.add_child(row)
    if board.selected >= 0:
        var rb := button("Retirer (rend %d ●)" % (Data.ELEMENTS[S["garden"][board.selected]]["cost"] / 2), remove_selected)
        row.add_child(rb)
    var sp := Control.new()
    sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row.add_child(sp)
    row.add_child(button("Terminé", toggle_drawer))


# ---------- feuilles ----------

func close_sheet() -> void:
    for c in sheet_layer.get_children():
        if c != drawer:
            c.queue_free()
    sheet_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE


func make_sheet(title: String) -> VBoxContainer:
    close_sheet()
    var dim := ColorRect.new()
    dim.color = Color(0, 0, 0, 0.5)
    dim.set_anchors_preset(Control.PRESET_FULL_RECT)
    dim.gui_input.connect(func(e):
        if e is InputEventMouseButton and e.pressed:
            close_sheet())
    sheet_layer.add_child(dim)
    var panel := PanelContainer.new()
    panel.add_theme_stylebox_override("panel", UiKit.panel_or(lacquer_box(LACQUER, 22)))
    panel.set_anchors_preset(Control.PRESET_CENTER)
    panel.offset_left = -330
    panel.offset_right = 330
    panel.offset_top = 0
    panel.offset_bottom = 0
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
    var h := HBoxContainer.new()
    v.add_child(h)
    var tl := label(title, 30, GOLD)
    tl.add_theme_font_override("font", font_title)
    tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    h.add_child(tl)
    h.add_child(button("Fermer", close_sheet))
    return v


func popup(title: String, text: String) -> void:
    var v := make_sheet(title)
    var l := label(text, 21)
    l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    v.add_child(l)
    var ok := button("Allons-y", close_sheet)
    ok.custom_minimum_size.y = 64
    v.add_child(ok)


func open_mood() -> void:
    var v := make_sheet("Humeur et réglages")
    var info := label("En automatique, le jardin devine ton humeur d'après ton rythme et l'heure, et s'adapte : calme (rien à penser), jardinier (tu guides les pièces), défi (un objectif court). Rien ne sort du téléphone.", 18, MUTED)
    info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    v.add_child(info)
    var grid := GridContainer.new()
    grid.columns = 2
    grid.add_theme_constant_override("h_separation", 8)
    grid.add_theme_constant_override("v_separation", 8)
    v.add_child(grid)
    for pair in [["auto", "Automatique"], ["calm", "Calme"], ["normal", "Jardinier"], ["challenge", "Défi"]]:
        var key: String = pair[0]
        var b := button(pair[1] + ("  ✓" if S["settings"]["mood"] == key else ""), func():
            S["settings"]["mood"] = key
            if key != "challenge" and not challenge.is_empty():
                challenge = {}
                hide_banner()
            if key == "calm":
                energy = 0.2
            elif key == "auto":
                energy = 0.5
            update_mode()
            save_game()
            open_mood())
        b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        b.custom_minimum_size.y = 60
        grid.add_child(b)
    for pair in [["music", "Musique"], ["sound", "Sons"]]:
        var key: String = pair[0]
        var cb := CheckButton.new()
        cb.text = pair[1]
        cb.button_pressed = S["settings"][key]
        cb.toggled.connect(func(on):
            S["settings"][key] = on
            sfx.sound_on = S["settings"]["sound"]
            if key == "music":
                sfx.set_music(on)
            save_game())
        v.add_child(cb)
    v.add_child(label("Aujourd'hui : %s · esprit : %s" % [weather.get("name", ""), spirit.get("name", "")], 17, MUTED))


func open_album() -> void:
    var v := make_sheet("Album de jade")
    v.add_child(label("%d / %d statuettes   ·   %d vœux exaucés   ·   record : %d rebonds" % [S["jade"].size(), Data.JADE.size(), S["stats"]["wishes"], S["stats"]["best_combo"]], 18, MUTED))
    var grid := GridContainer.new()
    grid.columns = 4
    grid.add_theme_constant_override("h_separation", 8)
    grid.add_theme_constant_override("v_separation", 8)
    v.add_child(grid)
    for j in Data.JADE:
        var has: bool = S["jade"].has(j)
        var p := PanelContainer.new()
        p.custom_minimum_size = Vector2(146, 90)
        p.add_theme_stylebox_override("panel", lacquer_box(Color(0.12, 0.3, 0.2) if has else Color(0.15, 0.08, 0.07), 12))
        var l := label(j if has else "?", 20, Color(0.75, 1.0, 0.85) if has else MUTED)
        l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        p.add_child(l)
        grid.add_child(p)
    var how := label("Les statuettes tombent parfois dans la coupe de jade, avec les vœux de jade et les défis réussis. L'album complet rapporte 500 pièces.", 17, MUTED)
    how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    v.add_child(how)


# ---------- petites icônes dessinées ----------

class CoinIcon extends Control:
    func _draw() -> void:
        Art.coin(self, size / 2.0, 0.0, minf(size.x, size.y) / 2.0 - 1.0)


class ReelIcon extends Control:
    var sym := ""
    func _draw() -> void:
        draw_rect(Rect2(Vector2.ZERO, size), Color(0.98, 0.93, 0.82))
        draw_rect(Rect2(Vector2.ZERO, size), Color(0.75, 0.55, 0.2), false, 3.0)
        if sym != "":
            Art.symbol(self, sym, size / 2.0, 20.0)
        else:
            draw_string(ThemeDB.fallback_font, Vector2(0, size.y / 2.0 + 10), "?", HORIZONTAL_ALIGNMENT_CENTER, size.x, 28, Color(0.6, 0.45, 0.3))


class ElementIcon extends Control:
    var kind := ""
    var locked := false
    func _draw() -> void:
        var r: float = Data.ELEMENTS[kind]["r"]
        var p := size / 2.0 + (Vector2(0, 26) if kind == "bamboo" else Vector2.ZERO)
        Art.element(self, kind, p, r * (0.9 if kind == "bamboo" else 1.4), 0.0, 0.0)
        if locked:
            draw_rect(Rect2(Vector2.ZERO, size), Color(0.1, 0.05, 0.05, 0.6))
