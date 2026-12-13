extends Control
# Le Manoir des Lanternes — jeu de fusion narratif.
# Règles : pas d'énergie, pas de minuteur, pas de publicité, pas d'achat. Réserve illimitée.

const Data := preload("res://games/lantern-manor/data.gd")
const UiKit := preload("res://shared/ui/ui_kit.gd")
const Art := preload("res://games/lantern-manor/art.gd")
const ItemIcon := preload("res://games/lantern-manor/item_icon.gd")
const BoardView := preload("res://games/lantern-manor/board.gd")
const ManorScene := preload("res://games/lantern-manor/manor_scene.gd")
const RoomView := preload("res://games/lantern-manor/room_view.gd")
const Fx := preload("res://games/lantern-manor/fx.gd")
const Sfx := preload("res://games/lantern-manor/sfx.gd")
const Festive := preload("res://games/lantern-manor/festive.gd")
const FETE_RED := Color("#8f1d1d")
const FETE_RED2 := Color("#b8262a")
const FETE_GOLD := Color("#f2c04e")
const FETE_CREAM := Color("#fff1d0")
const SAVE := "user://lantern_manor_save.json"
const VERSION := 2

const BG := Color(0.051, 0.133, 0.188)
const BG2 := Color(0.075, 0.188, 0.247)
const PANEL := Color(0.102, 0.235, 0.306)
const LINE := Color(0.169, 0.322, 0.4)
const INK := Color(0.957, 0.925, 0.863)
const MUT := Color(0.663, 0.737, 0.769)
const AMBER := Color(0.949, 0.722, 0.294)
const AMBER2 := Color(1.0, 0.851, 0.541)
const LICHEN := Color(0.561, 0.749, 0.596)

const TUTO := [
    "Touche la caisse qui brille : elle te donne un objet. Autant de fois que tu veux.",
    "Glisse un objet sur son jumeau (même objet, même niveau) pour les fusionner.",
    "Une commande est prête : touche « Livrer » pour gagner pièces et étoiles.",
    "Tu as des étoiles ! Ouvre l’onglet Manoir pour restaurer la première pièce.",
]

var S: Dictionary = {}
var sel := -1
var armed := false
var dq: Array = []
var dk := 0
var after_story: Callable = Callable()
var current_view := "board"
var current_wing := "hall"
var shown_coins := 0
var shown_stars := 0

var font_title: Font
var font_body: Font
var fx
var sfx
var coins_label: Label
var stars_label: Label
var coins_pill: Control
var stars_pill: Control
var views := {}
var tabs := {}
var board
var orders_box: HBoxContainer
var info_label: Label
var sell_button: Button
var store_button: Button
var reserve_wrap: VBoxContainer
var reserve_box: HFlowContainer
var gens_box: GridContainer
var chips_box: GridContainer
var room_view
var tasks_box: VBoxContainer
var scene_view
var album_grid: GridContainer
var stats_label: Label
var reset_button: Button
var settings_box: VBoxContainer
var modal: Control
var d_face
var d_bust: TextureRect
var d_bust_who := ""
var d_who: Label
var d_text: Label
var d_step: Label
var d_next: Button
var d_tween: Tween
var toast_panel: PanelContainer
var toast_label: Label
var toast_tween: Tween
var flash_rect: ColorRect


# =====================================================================
# État et sauvegarde
# =====================================================================

func new_state() -> Dictionary:
    var b: Array = []
    b.resize(Data.N)
    b[24] = {"t": "g", "c": "tool"}
    b[31] = {"t": "g", "c": "garden"}
    b[38] = {"t": "g", "c": "light"}
    var s := {"v": VERSION, "coins": 40, "stars": 0, "board": b, "reserve": [], "orders": [], "done": [], "album": {},
        "genLv": {"tool": 1, "garden": 1, "light": 1, "textile": 1, "sea": 1, "food": 1}, "chains": Data.START_CHAINS.duplicate(),
        "intro": false, "merges": 0, "delivered": 0, "tuto": 0, "spawned": 0, "bonus": [],
        "settings": {"music": true, "sound": true, "vibe": true}}
    for i in range(3):
        s["orders"].append(make_order(s))
    return s


func load_game() -> Dictionary:
    if not FileAccess.file_exists(SAVE):
        return new_state()
    var f := FileAccess.open(SAVE, FileAccess.READ)
    if f == null:
        return new_state()
    var r = JSON.parse_string(f.get_as_text())
    if not (r is Dictionary) or not (r.get("board") is Array) or r["board"].size() != Data.N:
        return new_state()
    var b: Array = []
    for v in r["board"]:
        if v is Dictionary and Data.CH.has(str(v.get("c", ""))):
            var it := {"t": str(v.get("t", "i")), "c": str(v["c"])}
            if it["t"] == "i":
                it["lv"] = clampi(int(v.get("lv", 1)), 1, Data.MAX)
            b.append(it)
        else:
            b.append(null)
    var reserve: Array = []
    for v in r.get("reserve", []):
        if v is Dictionary and Data.CH.has(str(v.get("c", ""))):
            reserve.append({"c": str(v["c"]), "lv": clampi(int(v.get("lv", 1)), 1, Data.MAX)})
    var orders: Array = []
    for o in r.get("orders", []):
        var items: Array = []
        for n in o.get("items", []):
            items.append({"c": str(n["c"]), "lv": int(n["lv"])})
        if not items.is_empty():
            orders.append({"who": str(o.get("who", "yann")), "items": items, "coins": int(o.get("coins", 5)), "stars": int(o.get("stars", 1))})
    var done: Array = []
    for id in r.get("done", []):
        done.append(str(id))
    var gl := {}
    for c in Data.CHAINS:
        gl[c] = clampi(int(r.get("genLv", {}).get(c, 1)), 1, Data.GEN_MAX)
    var settings := {"music": true, "sound": true, "vibe": true}
    var rs = r.get("settings", {})
    if rs is Dictionary:
        for k in settings:
            settings[k] = bool(rs.get(k, true))
    var s := {"v": VERSION, "coins": int(r.get("coins", 0)), "stars": int(r.get("stars", 0)), "board": b, "reserve": reserve,
        "orders": orders, "done": done, "album": r.get("album", {}), "genLv": gl,
        "chains": Array(r.get("chains", Data.START_CHAINS.duplicate())),
        "intro": bool(r.get("intro", false)), "merges": int(r.get("merges", 0)), "delivered": int(r.get("delivered", 0)),
        "tuto": int(r.get("tuto", 4 if int(r.get("v", 1)) == 1 else 0)), "spawned": int(r.get("spawned", 0)),
        "bonus": Array(r.get("bonus", [])), "settings": settings}
    while s["orders"].size() < 3:
        s["orders"].append(make_order(s))
    return s


func save_game() -> void:
    var f := FileAccess.open(SAVE, FileAccess.WRITE)
    if f != null:
        f.store_string(JSON.stringify(S))


func make_order(s: Dictionary) -> Dictionary:
    var prog: int = s["done"].size()
    # la difficulté monte par paliers de 5 tâches, plafonnée à 7 : pas de mur en fin d'histoire
    var max_lv := mini(7, 3 + prog / 5)
    var min_lv := maxi(1, max_lv - 3)
    var r := randf()
    var count := 1
    if r < 0.12 + prog * 0.01 and prog >= 12:
        count = 3
    elif r < 0.35 + prog * 0.02:
        count = 2
    var chains: Array = s["chains"]
    var items: Array = []
    for i in range(count):
        # la famille la plus récente est un peu plus demandée
        var c: String = chains[randi() % chains.size()] if randf() > 0.25 else chains[chains.size() - 1]
        var lv := min_lv + randi() % (max_lv - min_lv + 1)
        if count == 3:
            lv = maxi(1, lv - 1)
        items.append({"c": c, "lv": lv})
    var total := 0
    var coins := 5
    for n in items:
        total += n["lv"]
        coins += n["lv"] * n["lv"] * 2
    var stars := 1 + (1 if total >= 6 else 0) + (1 if total >= 10 else 0) + (1 if total >= 14 else 0)
    return {"who": Data.CUSTOMERS[randi() % Data.CUSTOMERS.size()], "items": items, "coins": coins, "stars": stars}


# =====================================================================
# Règles
# =====================================================================

func discover(it: Dictionary) -> void:
    var k := "%s-%d" % [it["c"], it["lv"]]
    if S["album"].has(k):
        return
    S["album"][k] = true
    if it["lv"] > 1:
        S["coins"] += it["lv"] * 3
        toast("Nouvel objet : %s  (+%d ●)" % [Data.item_name(it), it["lv"] * 3])
    # bonus : famille complète
    var c: String = it["c"]
    if not S["bonus"].has(c):
        var all := true
        for lv in range(1, Data.MAX + 1):
            if not S["album"].has("%s-%d" % [c, lv]):
                all = false
        if all:
            S["bonus"].append(c)
            S["stars"] += 3
            sfx.play("star")
            toast("Famille %s complète ! +3 ★" % Data.CH[c]["name"])


func nearest_empty(from: int) -> int:
    var best := -1
    var bd := 1 << 30
    var fx_ := from % Data.COLS
    var fy := from / Data.COLS
    for i in range(Data.N):
        if S["board"][i] != null:
            continue
        var d := absi(i % Data.COLS - fx_) + absi(i / Data.COLS - fy)
        if d < bd:
            bd = d
            best = i
    return best


func spawn(gi: int) -> void:
    var c: String = S["board"][gi]["c"]
    var gl: int = S["genLv"][c]
    var r := randf()
    var lv := 1
    if gl >= 4 and r < 0.08:
        lv = 4
    elif gl >= 3 and r < 0.22:
        lv = 3
    elif gl >= 2 and r < 0.5:
        lv = 2
    var it := {"t": "i", "c": c, "lv": lv}
    discover(it)
    S["spawned"] += 1
    board.pop(gi)
    var e := nearest_empty(gi)
    if e < 0:
        S["reserve"].append({"c": c, "lv": lv})
        toast("Plateau plein : rangé dans la réserve")
        sfx.play("tap")
    else:
        S["board"][e] = it
        board.pop(e)
        sfx.play("spawn", 0.95 + randf() * 0.1)
    if S["tuto"] == 0 and S["spawned"] >= 2:
        S["tuto"] = 1


func same(a, b) -> bool:
    return a != null and b != null and a["t"] == "i" and b["t"] == "i" and a["c"] == b["c"] and a["lv"] == b["lv"] and a["lv"] < Data.MAX


func merge(a: int, b: int) -> void:
    var it := {"t": "i", "c": S["board"][b]["c"], "lv": S["board"][b]["lv"] + 1}
    S["board"][b] = it
    S["board"][a] = null
    S["merges"] += 1
    board.pop(b)
    var at: Vector2 = board.cell_center_global(b)
    fx.burst(at, Color.html(Data.CH[it["c"]]["hue"]), 10 + it["lv"] * 2)
    sfx.play("merge", 0.8 + it["lv"] * 0.08)
    vibrate(18)
    discover(it)
    if it["lv"] == Data.MAX:
        S["coins"] += 40
        toast(Data.item_name(it) + " ! +40 ●")
        fx.burst(at, AMBER2, 30, 380.0)
    if S["tuto"] == 1:
        S["tuto"] = 2


func move(a: int, b: int) -> void:
    if a == b:
        return
    if S["board"][a] == null:
        sel = -1
        return
    if same(S["board"][a], S["board"][b]):
        merge(a, b)
    else:
        var t = S["board"][a]
        S["board"][a] = S["board"][b]
        S["board"][b] = t
        sfx.play("tap")
    sel = -1


func tap(i: int) -> void:
    var it = S["board"][i]
    if it == null:
        sel = -1
        return
    if it["t"] == "g":
        spawn(i)
        sel = -1
        return
    if sel >= 0 and sel != i and same(S["board"][sel], it):
        merge(sel, i)
        sel = -1
        return
    sel = -1 if sel == i else i
    sfx.play("tap")


# Renvoie les emplacements utilisés ([["b", i] ou ["r", i]]), ou null si impossible.
func match_items(items: Array):
    var used := {}
    var picks: Array = []
    for n in items:
        var f := -1
        for i in range(Data.N):
            var v = S["board"][i]
            if v != null and v["t"] == "i" and v["c"] == n["c"] and v["lv"] == n["lv"] and not used.has("b%d" % i):
                f = i
                break
        if f >= 0:
            used["b%d" % f] = true
            picks.append(["b", f])
            continue
        for i in range(S["reserve"].size()):
            var v = S["reserve"][i]
            if v["c"] == n["c"] and v["lv"] == n["lv"] and not used.has("r%d" % i):
                f = i
                break
        if f < 0:
            return null
        used["r%d" % f] = true
        picks.append(["r", f])
    return picks


func deliver(idx: int, from_pos: Vector2) -> void:
    var o: Dictionary = S["orders"][idx]
    var p = match_items(o["items"])
    if p == null:
        sfx.play("error")
        return
    var from_reserve: Array = []
    for x in p:
        if x[0] == "b":
            fx.burst(board.cell_center_global(x[1]), LICHEN, 8)
            S["board"][x[1]] = null
        else:
            from_reserve.append(x[1])
    from_reserve.sort()
    from_reserve.reverse()
    for i in from_reserve:
        S["reserve"].remove_at(i)
    var coins: int = o["coins"]
    var stars: int = o["stars"]
    S["delivered"] += 1
    sel = -1
    sfx.play("deliver")
    vibrate(25)
    fx.celebrate(from_pos, "lion" if S["delivered"] % 2 == 0 else "dragon")
    toast("%s te remercie : +%d ●, +%d ★" % [Data.PEOPLE[o["who"]]["n"], coins, stars])
    # gains comptés tout de suite ; les compteurs affichés rattrapent avec l'animation
    S["coins"] += coins
    S["stars"] += stars
    var coin_target := coins_pill.get_global_rect().get_center()
    var star_target := stars_pill.get_global_rect().get_center()
    var nc := mini(coins, 6)
    var per_coin := ceili(float(coins) / nc)
    fx.fly(from_pos, coin_target, "coin", nc, func():
        shown_coins = mini(S["coins"], shown_coins + per_coin)
        bump(coins_pill)
        render_counters())
    fx.fly(from_pos, star_target, "star", stars, func():
        shown_stars = mini(S["stars"], shown_stars + 1)
        sfx.play("star", 1.0 + shown_stars % 5 * 0.06, -6.0)
        bump(stars_pill)
        render_counters())
    create_tween().tween_callback(func():
        shown_coins = S["coins"]
        shown_stars = S["stars"]
        render_counters()).set_delay(2.2)
    S["orders"][idx] = make_order(S)
    if S["tuto"] == 2:
        S["tuto"] = 3


func gen_cost(c: String) -> int:
    var l: int = S["genLv"][c]
    return Data.GEN_COST[l] if l < Data.GEN_MAX else 0


func task_state() -> Array:
    var out: Array = []
    var open := true
    for w in Data.WINGS:
        var all_done := true
        var any_done := false
        var next = null
        for t in w["tasks"]:
            if S["done"].has(t["id"]):
                any_done = true
            else:
                all_done = false
                if next == null:
                    next = t
        out.append({"w": w, "unlocked": open or any_done, "all": all_done, "next": next})
        open = open and all_done
    return out


func unlock_chain(c: String) -> void:
    if S["chains"].has(c):
        return
    S["chains"].append(c)
    var e := nearest_empty(31)
    if e >= 0:
        S["board"][e] = {"t": "g", "c": c}
    else:
        # plateau plein : la nouvelle caisse prend la place d'un objet, rangé dans la réserve
        for i in range(Data.N - 1, -1, -1):
            var v = S["board"][i]
            if v != null and v["t"] == "i":
                S["reserve"].append({"c": v["c"], "lv": v["lv"]})
                S["board"][i] = {"t": "g", "c": c}
                break
    sfx.play("unlock")
    toast("Nouvelle caisse : %s (famille %s)" % [Data.CH[c]["gen"], Data.CH[c]["name"]])


# Sauvegarde d'avant une nouvelle famille : on offre la caisse des ailes déjà ouvertes.
func catch_up_unlocks() -> void:
    var changed := false
    for st in task_state():
        var w: Dictionary = st["w"]
        if st["unlocked"] and w.has("unlock") and not S["chains"].has(w["unlock"]):
            unlock_chain(w["unlock"])
            changed = true
    if changed:
        save_game()


func vibrate(ms: int) -> void:
    if S.get("settings", {}).get("vibe", true):
        Input.vibrate_handheld(ms)


# =====================================================================
# Interface
# =====================================================================

func _ready() -> void:
    set_anchors_preset(Control.PRESET_FULL_RECT)
    font_body = load_font("res://shared/fonts/Nunito-Bold.woff2")
    font_title = load_font("res://shared/fonts/Alegreya-ExtraBold.woff2")
    theme = make_theme()
    S = load_game()
    sfx = Sfx.new()
    add_child(sfx)
    sfx.sound_on = S["settings"]["sound"]
    sfx.set_music(S["settings"]["music"])
    current_wing = current_open_wing()
    build_ui()
    catch_up_unlocks()
    show_view("manor" if S["tuto"] >= 4 else "board")
    if not S["intro"]:
        S["intro"] = true
        save_game()
        story(Data.INTRO)


func load_font(path: String) -> Font:
    if not ResourceLoader.exists(path):
        return ThemeDB.fallback_font
    var f: FontFile = load(path)
    f.fallbacks = [ThemeDB.fallback_font]
    return f


func current_open_wing() -> String:
    for st in task_state():
        if st["unlocked"] and not st["all"]:
            return st["w"]["id"]
    return Data.WINGS[Data.WINGS.size() - 1]["id"]


func make_theme() -> Theme:
    var th := Theme.new()
    th.default_font = font_body
    th.default_font_size = 24
    th.set_color("font_color", "Label", INK)
    var btn := StyleBoxFlat.new()
    btn.bg_color = AMBER
    btn.set_corner_radius_all(14)
    btn.content_margin_left = 14
    btn.content_margin_right = 14
    btn.content_margin_top = 10
    btn.content_margin_bottom = 10
    btn.shadow_color = Color(0, 0, 0, 0.25)
    btn.shadow_size = 3
    btn.shadow_offset = Vector2(0, 2)
    var dis := btn.duplicate()
    dis.bg_color = Color(0.2, 0.32, 0.373)
    dis.shadow_size = 0
    var pressed := btn.duplicate()
    pressed.bg_color = AMBER2
    pressed.shadow_size = 0
    th.set_stylebox("normal", "Button", btn)
    th.set_stylebox("hover", "Button", btn)
    th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
    th.set_stylebox("pressed", "Button", pressed)
    th.set_stylebox("disabled", "Button", dis)
    for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
        th.set_color(k, "Button", Color(0.227, 0.137, 0.0))
    th.set_color("font_disabled_color", "Button", Color(0.54, 0.635, 0.67))
    var sk := skin_box("ui_button", 72, [0.32, 0.3, 0.75, 0.36], [22, 10, 52, 14])
    if sk != null:
        var skp := sk.duplicate() as StyleBoxTexture
        skp.modulate_color = Color(0.85, 0.8, 0.72)
        th.set_stylebox("normal", "Button", sk)
        th.set_stylebox("hover", "Button", sk)
        th.set_stylebox("pressed", "Button", skp)
    return th


# Habillage peint : une image de l'atelier réduite à la hauteur h, posée en 9-tranches.
# m = marges de la texture en fraction de la hauteur [gauche, haut, droite, bas].
func skin_box(key: String, h: int, m: Array, pad: Array) -> StyleBoxTexture:
    var t := Art.texture(key)
    if t == null:
        return null
    var img := t.get_image()
    if img.is_compressed():
        img.decompress()
    img.resize(int(img.get_width() * float(h) / img.get_height()), h, Image.INTERPOLATE_LANCZOS)
    var sb := StyleBoxTexture.new()
    sb.texture = ImageTexture.create_from_image(img)
    sb.texture_margin_left = m[0] * h
    sb.texture_margin_top = m[1] * h
    sb.texture_margin_right = m[2] * h
    sb.texture_margin_bottom = m[3] * h
    sb.content_margin_left = pad[0]
    sb.content_margin_top = pad[1]
    sb.content_margin_right = pad[2]
    sb.content_margin_bottom = pad[3]
    return sb


# Cartes de commande façon Nouvel An : laque rouge, filet d'or (image assets/ui_order.png si elle existe).
func fete_card(ready: bool) -> StyleBox:
    var tex := Art.texture("ui_order")
    if tex != null:
        var st := StyleBoxTexture.new()
        st.texture = tex
        # les nuages dorés du haut restent entiers (marge non étirée) et le contenu commence dessous
        var m := tex.get_width() * 0.12
        st.texture_margin_left = m
        st.texture_margin_right = m
        st.texture_margin_top = tex.get_height() * 0.13
        st.texture_margin_bottom = m
        st.content_margin_left = 14
        st.content_margin_right = 14
        st.content_margin_top = 50
        st.content_margin_bottom = 14
        st.modulate_color = Color(1.15, 1.1, 0.9) if ready else Color.WHITE
        return st
    var sb := StyleBoxFlat.new()
    sb.bg_color = FETE_RED2 if ready else FETE_RED
    sb.border_color = FETE_GOLD if ready else FETE_GOLD.darkened(0.3)
    sb.set_border_width_all(3 if ready else 2)
    sb.set_corner_radius_all(16)
    sb.shadow_color = Color(1.0, 0.75, 0.25, 0.55) if ready else Color(0, 0, 0, 0.35)
    sb.shadow_size = 10 if ready else 4
    sb.content_margin_left = 10
    sb.content_margin_right = 10
    sb.content_margin_top = 10
    sb.content_margin_bottom = 10
    return sb


func fete_button(b: Button) -> void:
    var on := StyleBoxFlat.new()
    on.bg_color = FETE_GOLD
    on.border_color = Color("#fff4c2")
    on.set_border_width_all(2)
    on.set_corner_radius_all(14)
    var off := on.duplicate()
    off.bg_color = Color(0.36, 0.08, 0.08)
    off.border_color = FETE_GOLD.darkened(0.45)
    var pr := on.duplicate()
    pr.bg_color = FETE_GOLD.lightened(0.2)
    b.add_theme_stylebox_override("normal", on)
    b.add_theme_stylebox_override("hover", on)
    b.add_theme_stylebox_override("pressed", pr)
    b.add_theme_stylebox_override("disabled", off)
    for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
        b.add_theme_color_override(k, Color("#5a1010"))
    b.add_theme_color_override("font_disabled_color", FETE_GOLD.darkened(0.25))


func ghost_style(b: Button, fill := Color(0, 0, 0, 0), font := INK) -> void:
    var sb := StyleBoxFlat.new()
    sb.bg_color = fill
    sb.border_color = LINE
    sb.set_border_width_all(2)
    sb.set_corner_radius_all(14)
    sb.content_margin_left = 12
    sb.content_margin_right = 12
    sb.content_margin_top = 8
    sb.content_margin_bottom = 8
    var pr := sb.duplicate()
    pr.bg_color = fill.lightened(0.15) if fill.a > 0 else Color(1, 1, 1, 0.08)
    for st in ["normal", "hover", "disabled"]:
        b.add_theme_stylebox_override(st, sb)
    b.add_theme_stylebox_override("pressed", pr)
    for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
        b.add_theme_color_override(k, font)


func panel_box(fill := PANEL, radius := 14) -> StyleBoxFlat:
    var sb := StyleBoxFlat.new()
    sb.bg_color = fill
    sb.border_color = LINE
    sb.set_border_width_all(1)
    sb.set_corner_radius_all(radius)
    sb.set_content_margin_all(10)
    return sb


func label(text: String, size := 24, color := INK) -> Label:
    var l := Label.new()
    l.text = text
    l.add_theme_font_size_override("font_size", size)
    l.add_theme_color_override("font_color", color)
    return l


func heading(text: String) -> Label:
    var l := label(text, 32, AMBER2)
    l.add_theme_font_override("font", font_title)
    return l


func button(text: String, action: Callable) -> Button:
    var b := Button.new()
    b.text = text
    b.custom_minimum_size.y = 56
    b.pressed.connect(action)
    var ik: String = {"Menu": "menu", "Niveaux": "levels", "Rejouer": "restart", "−": "minus", "+": "plus"}.get(text, "")
    if ik != "":
        UiKit.iconize(b, ik)
    return b


func clear(node: Node) -> void:
    for c in node.get_children():
        node.remove_child(c)
        c.queue_free()


func bump(node: Control) -> void:
    node.pivot_offset = node.size / 2.0
    var tw := create_tween()
    tw.tween_property(node, "scale", Vector2(1.18, 1.18), 0.07)
    tw.tween_property(node, "scale", Vector2.ONE, 0.12)


func build_ui() -> void:
    var bg := ColorRect.new()
    bg.color = BG
    bg.set_anchors_preset(Control.PRESET_FULL_RECT)
    add_child(bg)
    var bg_tex := Art.texture("ui_bg")
    if bg_tex != null:
        var tr := TextureRect.new()
        tr.texture = bg_tex
        tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
        tr.set_anchors_preset(Control.PRESET_FULL_RECT)
        tr.modulate = Color(0.75, 0.75, 0.8)
        tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(tr)

    var root := VBoxContainer.new()
    root.set_anchors_preset(Control.PRESET_FULL_RECT)
    root.add_theme_constant_override("separation", 0)
    add_child(root)

    # En-tête
    var head_m := MarginContainer.new()
    for side in ["left", "right"]:
        head_m.add_theme_constant_override("margin_" + side, 14)
    head_m.add_theme_constant_override("margin_top", 14)
    head_m.add_theme_constant_override("margin_bottom", 8)
    root.add_child(head_m)
    var head := HBoxContainer.new()
    head.add_theme_constant_override("separation", 10)
    head_m.add_child(head)
    var menu_b := button("Menu", func():
        save_game()
        App.go_menu())
    ghost_style(menu_b)
    head.add_child(menu_b)
    var title := label("Le Manoir des Lanternes", 30, AMBER2)
    title.add_theme_font_override("font", font_title)
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    title.clip_text = true
    title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    head.add_child(title)
    coins_label = label("", 24)
    stars_label = label("", 24, AMBER)
    var pills: Array = []
    for l in [coins_label, stars_label]:
        var p := PanelContainer.new()
        var sb := panel_box(BG2, 99)
        sb.content_margin_left = 14
        sb.content_margin_right = 14
        sb.content_margin_top = 4
        sb.content_margin_bottom = 4
        p.add_theme_stylebox_override("panel", sb)
        p.add_child(l)
        head.add_child(p)
        pills.append(p)
    coins_pill = pills[0]
    stars_pill = pills[1]

    # Vues défilantes
    var holder := Control.new()
    holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
    root.add_child(holder)
    for v in ["board", "manor", "album"]:
        var sc := ScrollContainer.new()
        sc.set_anchors_preset(Control.PRESET_FULL_RECT)
        sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
        holder.add_child(sc)
        var m := MarginContainer.new()
        m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        for side in ["left", "right"]:
            m.add_theme_constant_override("margin_" + side, 14)
        m.add_theme_constant_override("margin_bottom", 24)
        sc.add_child(m)
        var col := VBoxContainer.new()
        col.add_theme_constant_override("separation", 12)
        m.add_child(col)
        views[v] = {"scroll": sc, "col": col}

    build_board_view(views["board"]["col"])
    build_manor_view(views["manor"]["col"])
    build_album_view(views["album"]["col"])

    # Onglets
    var nav_p := PanelContainer.new()
    var nsb := StyleBoxFlat.new()
    nsb.bg_color = Color(0.039, 0.106, 0.149)
    nsb.border_color = LINE
    nsb.border_width_top = 1
    nsb.set_content_margin_all(10)
    nav_p.add_theme_stylebox_override("panel", nsb)
    root.add_child(nav_p)
    var nav := HBoxContainer.new()
    nav.add_theme_constant_override("separation", 8)
    nav_p.add_child(nav)
    for pair in [["manor", "Manoir"], ["board", "Plateau"], ["album", "Album"]]:
        var id: String = pair[0]
        var b := button(pair[1], func():
            sfx.play("tap")
            show_view(id))
        b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        b.custom_minimum_size.y = 66
        nav.add_child(b)
        tabs[id] = b

    flash_rect = ColorRect.new()
    flash_rect.color = Color(1.0, 0.95, 0.8, 0.0)
    flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
    flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(flash_rect)
    build_dialog()
    build_toast()
    fx = Fx.new()
    add_child(fx)


func build_board_view(col: VBoxContainer) -> void:
    var garland := Festive.new()
    garland.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    col.add_child(garland)
    orders_box = HBoxContainer.new()
    orders_box.add_theme_constant_override("separation", 8)
    col.add_child(orders_box)

    board = BoardView.new()
    board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    board.tapped.connect(func(i):
        tap(i)
        after_action())
    board.moved.connect(func(a, b):
        move(a, b)
        after_action())
    # glisser un objet hors du plateau, sur « Ranger » ou « Vendre »
    board.drag_began.connect(func(i):
        var it = S["board"][i]
        if it != null and it["t"] == "i":
            store_button.visible = true
            sell_button.visible = true
            sell_button.text = "Vendre +%d" % (it["lv"] * 2)
            info_label.text = "Lâche-le sur Ranger ou Vendre, ou sur une autre case.")
    board.dropped_out.connect(func(i, gp):
        var target := ""
        if store_button.visible and store_button.get_global_rect().grow(12).has_point(gp):
            target = "store"
        elif sell_button.visible and sell_button.get_global_rect().grow(12).has_point(gp):
            target = "sell"
        if target != "":
            sel = i
            if target == "store":
                store_selected()
            else:
                sell()
        else:
            after_action())
    col.add_child(board)

    var bar := HBoxContainer.new()
    bar.add_theme_constant_override("separation", 8)
    col.add_child(bar)
    info_label = label("", 21, MUT)
    info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    info_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    info_label.custom_minimum_size.y = 60
    bar.add_child(info_label)
    store_button = button("Ranger", store_selected)
    ghost_style(store_button)
    bar.add_child(store_button)
    sell_button = button("Vendre", sell)
    ghost_style(sell_button)
    bar.add_child(sell_button)

    reserve_wrap = VBoxContainer.new()
    reserve_wrap.add_child(heading("Réserve"))
    var rnote := label("Touche un objet pour le remettre sur le plateau.", 19, MUT)
    reserve_wrap.add_child(rnote)
    reserve_box = HFlowContainer.new()
    reserve_box.add_theme_constant_override("h_separation", 8)
    reserve_box.add_theme_constant_override("v_separation", 8)
    reserve_wrap.add_child(reserve_box)
    col.add_child(reserve_wrap)

    col.add_child(heading("Caisses"))
    gens_box = GridContainer.new()
    gens_box.columns = 3
    gens_box.add_theme_constant_override("h_separation", 8)
    gens_box.add_theme_constant_override("v_separation", 8)
    col.add_child(gens_box)
    var chest := button("Malle de la brocante  ·  %d ●" % CHEST_COST, open_chest)
    chest.custom_minimum_size.y = 64
    col.add_child(chest)
    var note := label("Pas d'énergie, pas de minuteur, pas de publicité. Plateau plein : l'objet va dans la réserve.", 19, MUT)
    note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    col.add_child(note)


func build_manor_view(col: VBoxContainer) -> void:
    chips_box = GridContainer.new()
    chips_box.columns = 3
    chips_box.add_theme_constant_override("h_separation", 8)
    chips_box.add_theme_constant_override("v_separation", 8)
    col.add_child(chips_box)
    room_view = RoomView.new()
    room_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    col.add_child(room_view)
    tasks_box = VBoxContainer.new()
    tasks_box.add_theme_constant_override("separation", 6)
    col.add_child(tasks_box)
    scene_view = ManorScene.new()
    scene_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    # la vue d'ensemble vectorielle ne sert que tant que les pièces ne sont pas illustrées
    if Art.texture("room_hall_0") == null:
        col.add_child(heading("Le domaine"))
        col.add_child(scene_view)


func build_album_view(col: VBoxContainer) -> void:
    col.add_child(heading("Album des objets"))
    var n := label("Complète une famille de 8 objets : +3 ★.", 19, MUT)
    col.add_child(n)
    album_grid = GridContainer.new()
    album_grid.columns = 4
    album_grid.add_theme_constant_override("h_separation", 8)
    album_grid.add_theme_constant_override("v_separation", 8)
    col.add_child(album_grid)
    col.add_child(heading("Réglages"))
    settings_box = VBoxContainer.new()
    col.add_child(settings_box)
    for pair in [["music", "Musique"], ["sound", "Sons"], ["vibe", "Vibrations"]]:
        var key: String = pair[0]
        var cb := CheckButton.new()
        cb.text = pair[1]
        cb.button_pressed = S["settings"][key]
        cb.add_theme_font_size_override("font_size", 24)
        cb.toggled.connect(func(on):
            S["settings"][key] = on
            sfx.sound_on = S["settings"]["sound"]
            if key == "music":
                sfx.set_music(on)
            save_game())
        settings_box.add_child(cb)
    col.add_child(heading("Partie"))
    var bar := HBoxContainer.new()
    col.add_child(bar)
    stats_label = label("", 21, MUT)
    stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    stats_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    bar.add_child(stats_label)
    reset_button = button("Recommencer", reset_game)
    ghost_style(reset_button)
    bar.add_child(reset_button)
    var credits := label("Polices Alegreya et Nunito (SIL Open Font License). Sons et musique synthétisés pour le jeu.", 17, MUT)
    credits.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    col.add_child(credits)


func build_dialog() -> void:
    modal = ColorRect.new()
    modal.color = Color(0.016, 0.047, 0.07, 0.72)
    modal.set_anchors_preset(Control.PRESET_FULL_RECT)
    modal.mouse_filter = Control.MOUSE_FILTER_STOP
    modal.visible = false
    modal.gui_input.connect(func(e):
        if e is InputEventMouseButton and e.pressed:
            next_line())
    add_child(modal)
    d_bust = TextureRect.new()
    d_bust.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    d_bust.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    d_bust.mouse_filter = Control.MOUSE_FILTER_IGNORE
    d_bust.anchor_left = 0.0
    d_bust.anchor_right = 0.62
    d_bust.anchor_top = 0.2
    d_bust.anchor_bottom = 0.86
    modal.add_child(d_bust)
    var dlg := PanelContainer.new()
    var sb := panel_box(BG2, 20)
    sb.set_content_margin_all(22)
    sb.border_color = AMBER.darkened(0.3)
    sb.set_border_width_all(2)
    var paper := skin_box("ui_panel", 360, [0.13, 0.13, 0.13, 0.13], [56, 50, 56, 50])
    dlg.add_theme_stylebox_override("panel", paper if paper != null else sb)
    dlg.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
    dlg.offset_left = 14
    dlg.offset_right = -14
    dlg.offset_bottom = -110
    dlg.grow_vertical = Control.GROW_DIRECTION_BEGIN
    modal.add_child(dlg)
    var col := VBoxContainer.new()
    col.add_theme_constant_override("separation", 12)
    dlg.add_child(col)
    var who := HBoxContainer.new()
    who.add_theme_constant_override("separation", 14)
    col.add_child(who)
    d_face = ItemIcon.make_face("maelle", 110)
    who.add_child(d_face)
    var dark := paper != null
    d_who = label("", 30, Color(0.45, 0.22, 0.05) if dark else AMBER2)
    d_who.add_theme_font_override("font", font_title)
    d_who.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    who.add_child(d_who)
    d_text = label("", 28, Color(0.2, 0.12, 0.06) if dark else INK)
    d_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    d_text.custom_minimum_size.y = 120
    col.add_child(d_text)
    var row := HBoxContainer.new()
    col.add_child(row)
    d_step = label("", 20, Color(0.42, 0.33, 0.24) if dark else MUT)
    d_step.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    d_step.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    row.add_child(d_step)
    d_next = button("Suite", next_line)
    d_next.custom_minimum_size.x = 170
    row.add_child(d_next)


func build_toast() -> void:
    toast_panel = PanelContainer.new()
    var sb := panel_box(Color(0.031, 0.086, 0.125), 14)
    sb.border_color = AMBER
    sb.set_content_margin_all(12)
    toast_panel.add_theme_stylebox_override("panel", sb)
    toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    toast_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
    toast_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
    toast_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
    toast_panel.offset_bottom = -112
    toast_panel.modulate.a = 0.0
    add_child(toast_panel)
    toast_label = label("", 22, INK)
    toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    toast_panel.add_child(toast_label)


func toast(t: String) -> void:
    toast_label.text = t
    var maxw := size.x - 80.0
    toast_label.autowrap_mode = TextServer.AUTOWRAP_OFF
    toast_label.custom_minimum_size.x = 0
    var w := font_body.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 30.0
    if w > maxw:
        toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        toast_label.custom_minimum_size.x = maxw - 24.0
    toast_panel.reset_size()
    toast_panel.offset_left = -toast_panel.size.x / 2.0
    toast_panel.offset_right = toast_panel.size.x / 2.0
    if toast_tween != null:
        toast_tween.kill()
    toast_panel.modulate.a = 1.0
    toast_tween = create_tween()
    toast_tween.tween_interval(2.0)
    toast_tween.tween_property(toast_panel, "modulate:a", 0.0, 0.3)


func show_view(id: String) -> void:
    current_view = id
    for k in views:
        views[k]["scroll"].visible = k == id
        views[k]["scroll"].scroll_vertical = 0
        var b: Button = tabs[k]
        var sb: StyleBoxFlat
        if k == id:
            sb = panel_box(PANEL, 14)
        else:
            sb = StyleBoxFlat.new()
            sb.bg_color = Color(0, 0, 0, 0)
        for st in ["normal", "hover", "pressed"]:
            b.add_theme_stylebox_override(st, sb)
        for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
            b.add_theme_color_override(c, AMBER2 if k == id else MUT)
    sel = -1
    if id == "manor" and S["tuto"] == 3:
        current_wing = current_open_wing()
    render_all()


func after_action() -> void:
    save_game()
    render_board()


# =====================================================================
# Rendu
# =====================================================================

func render_counters() -> void:
    coins_label.text = "● %d" % shown_coins
    stars_label.text = "★ %d" % shown_stars


func render_top() -> void:
    if not fx.flyers.is_empty():
        shown_coins = mini(shown_coins, S["coins"])
        shown_stars = mini(shown_stars, S["stars"])
    else:
        shown_coins = S["coins"]
        shown_stars = S["stars"]
    render_counters()
    # pastille sur l'onglet Manoir quand une tâche est payable
    var payable := false
    for st in task_state():
        if st["unlocked"] and st["next"] != null and S["stars"] >= st["next"]["cost"]:
            payable = true
    tabs["manor"].text = "Manoir ●" if payable and current_view != "manor" else "Manoir"


func render_all() -> void:
    render_board()
    render_manor()
    render_album()


func render_board() -> void:
    var want := {}
    for o in S["orders"]:
        for n in o["items"]:
            for i in range(Data.N):
                var v = S["board"][i]
                if v != null and v["t"] == "i" and v["c"] == n["c"] and v["lv"] == n["lv"]:
                    want[i] = true
    if sel >= 0 and S["board"][sel] == null:
        sel = -1
    board.board = S["board"]
    board.selected = sel
    board.wanted = want
    board.hint_index = 24 if S["tuto"] == 0 else -1
    board.queue_redraw()

    clear(orders_box)
    for k in range(S["orders"].size()):
        var o: Dictionary = S["orders"][k]
        var person: Dictionary = Data.PEOPLE[o["who"]]
        var card := PanelContainer.new()
        var ready: bool = match_items(o["items"]) != null
        card.add_theme_stylebox_override("panel", fete_card(ready))
        card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        orders_box.add_child(card)
        var c := VBoxContainer.new()
        c.add_theme_constant_override("separation", 6)
        card.add_child(c)
        var who := HBoxContainer.new()
        who.alignment = BoxContainer.ALIGNMENT_CENTER
        who.add_theme_constant_override("separation", 6)
        var face = ItemIcon.make_face(o["who"], 40)
        face.mood = "j" if ready else ""
        who.add_child(face)
        who.add_child(label(person["n"], 20, FETE_GOLD))
        c.add_child(who)
        var need := HBoxContainer.new()
        need.alignment = BoxContainer.ALIGNMENT_CENTER
        need.add_theme_constant_override("separation", 4)
        var sz := 64 if o["items"].size() == 1 else (56 if o["items"].size() == 2 else 44)
        for n in o["items"]:
            var icon = ItemIcon.make({"t": "i", "c": n["c"], "lv": n["lv"]}, sz)
            icon.ok = match_items([n]) != null
            icon.bg = Color("#fff1d0")
            icon.mouse_filter = Control.MOUSE_FILTER_STOP
            var nn: Dictionary = n
            icon.gui_input.connect(func(e):
                if e is InputEventMouseButton and e.pressed:
                    explain_need(nn))
            need.add_child(icon)
        c.add_child(need)
        var rew := label("+%d ● · +%d ★" % [o["coins"], o["stars"]], 19, FETE_CREAM)
        rew.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        c.add_child(rew)
        var idx := k
        var b := Button.new()
        b.text = "Livrer !" if ready else "Livrer"
        b.custom_minimum_size.y = 48
        b.disabled = not ready
        fete_button(b)
        b.pressed.connect(func():
            deliver(idx, b.get_global_rect().get_center())
            save_game()
            render_all())
        c.add_child(b)

    var it = S["board"][sel] if sel >= 0 else null
    if it != null:
        info_label.text = "%s — niveau %d/%d, famille %s.%s" % [Data.item_name(it), it["lv"], Data.MAX, Data.CH[it["c"]]["name"],
            " Fusionne-le avec un objet identique." if it["lv"] < Data.MAX else " Niveau maximum !"]
        sell_button.visible = true
        store_button.visible = true
        sell_button.text = "Vendre +%d" % (it["lv"] * 2)
    else:
        info_label.text = TUTO[S["tuto"]] if S["tuto"] < TUTO.size() else "Touche une caisse pour obtenir un objet. Glisse deux objets identiques l'un sur l'autre pour les fusionner."
        sell_button.visible = false
        store_button.visible = false

    reserve_wrap.visible = not S["reserve"].is_empty()
    clear(reserve_box)
    var groups := {}
    var order: Array = []
    for r in S["reserve"]:
        var key := "%s-%d" % [r["c"], r["lv"]]
        if not groups.has(key):
            groups[key] = 0
            order.append(r)
        groups[key] += 1
    for r in order:
        var key := "%s-%d" % [r["c"], r["lv"]]
        var b := Button.new()
        ghost_style(b, BG2)
        var hb := HBoxContainer.new()
        hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
        hb.add_child(ItemIcon.make({"t": "i", "c": r["c"], "lv": r["lv"]}, 52))
        hb.add_child(label("×%d" % groups[key], 22))
        b.add_child(hb)
        b.custom_minimum_size = Vector2(116, 64)
        hb.position = Vector2(6, 6)
        var rc: String = r["c"]
        var rl: int = r["lv"]
        b.pressed.connect(func(): from_reserve(rc, rl))
        reserve_box.add_child(b)

    clear(gens_box)
    for c in S["chains"]:
        var l: int = S["genLv"][c]
        var t := "%s · niv. %d\n%s" % [Data.CH[c]["name"], l, "Niveau max" if l >= Data.GEN_MAX else "Améliorer : %d ●" % gen_cost(c)]
        var chain: String = c
        var b := button(t, func(): upgrade(chain))
        ghost_style(b, PANEL)
        b.add_theme_font_size_override("font_size", 18)
        b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        b.custom_minimum_size.y = 76
        b.disabled = l >= Data.GEN_MAX or S["coins"] < gen_cost(c)
        b.add_theme_color_override("font_disabled_color", MUT)
        gens_box.add_child(b)
    render_top()


func explain_need(n: Dictionary) -> void:
    var hl := {}
    for i in range(Data.N):
        var v = S["board"][i]
        if v != null and v["c"] == n["c"] and (v["t"] == "g" or v["lv"] == n["lv"]):
            hl[i] = true
    board.highlight = hl
    sfx.play("tap")
    var how := "" if n["lv"] == 1 else " Fusionne deux « %s »." % Data.NAMES[n["c"]][n["lv"] - 2]
    info_label.text = "Il faut : %s (niveau %d), de la %s.%s" % [Data.item_name(n), n["lv"], Data.CH[n["c"]]["gen"].to_lower(), how]
    get_tree().create_timer(3.0).timeout.connect(func():
        if is_instance_valid(board):
            board.highlight = {})


func render_manor() -> void:
    var done := {}
    for id in S["done"]:
        done[id] = true
    scene_view.done = done
    scene_view.queue_redraw()
    var states := task_state()
    clear(chips_box)
    for st in states:
        var w: Dictionary = st["w"]
        var wid: String = w["id"]
        var n_done := 0
        for t in w["tasks"]:
            if done.has(t["id"]):
                n_done += 1
        var b := Button.new()
        b.text = (w["name"] + " ★" if st["all"] else w["name"]) if st["unlocked"] else "Fermé"
        b.add_theme_font_size_override("font_size", 18)
        b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        b.custom_minimum_size.y = 52
        b.clip_text = true
        b.disabled = not st["unlocked"]
        ghost_style(b, PANEL if wid == current_wing else Color(0, 0, 0, 0), AMBER2 if wid == current_wing else INK)
        b.pressed.connect(func():
            current_wing = wid
            sfx.play("tap")
            render_manor())
        chips_box.add_child(b)
    room_view.set_state(current_wing, done)
    render_room_card(states)
    clear(tasks_box)
    for st in states:
        var w: Dictionary = st["w"]
        if w["id"] != current_wing:
            continue
        var h := HBoxContainer.new()
        tasks_box.add_child(h)
        var wn := heading(w["name"])
        wn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        h.add_child(wn)
        var n_done := 0
        for t in w["tasks"]:
            if done.has(t["id"]):
                n_done += 1
        var sl := label("Lanterne rallumée" if st["all"] else "%d/%d" % [n_done, w["tasks"].size()], 20, LICHEN if st["all"] else MUT)
        sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
        h.add_child(sl)
        for t in w["tasks"]:
            var row := PanelContainer.new()
            var rsb := panel_box(PANEL, 12)
            rsb.set_content_margin_all(10)
            row.add_theme_stylebox_override("panel", rsb)
            tasks_box.add_child(row)
            var hb := HBoxContainer.new()
            hb.add_theme_constant_override("separation", 10)
            row.add_child(hb)
            var is_done := done.has(t["id"])
            var tn := label(t["name"], 23, LICHEN if is_done else INK)
            tn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
            tn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
            hb.add_child(tn)
            if is_done:
                var tid: String = t["id"]
                var again := button("Revoir", func(): replay(tid))
                ghost_style(again)
                again.custom_minimum_size.x = 110
                hb.add_child(again)
            else:
                var tid: String = t["id"]
                var b := button("%d ★" % t["cost"], func(): do_task(tid))
                b.custom_minimum_size.x = 110
                b.disabled = not (st["unlocked"] and st["next"] != null and st["next"]["id"] == t["id"] and S["stars"] >= t["cost"])
                hb.add_child(b)
    if S["done"].size() == Data.task_count():
        var nv: int = S.get("village", 0)
        tasks_box.add_child(heading("Les lanternes du village"))
        var vt := "%d / %d maisons rallumées. Les commandes continuent de rapporter des étoiles." % [mini(nv, Data.VILLAGE.size()), Data.VILLAGE.size()]
        if nv >= Data.VILLAGE.size():
            vt = "Tout le village brille. Chaque nouvelle lanterne fait venir un bateau de plus au port."
        var note := label(vt, 20, LICHEN)
        note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        tasks_box.add_child(note)
        var vb := button("Rallumer une maison  ·  %d ★" % village_cost(), village_light)
        vb.disabled = S["stars"] < village_cost()
        vb.custom_minimum_size.y = 60
        tasks_box.add_child(vb)
    render_top()


func village_cost() -> int:
    return 8 + 2 * mini(S.get("village", 0), 6)


func village_light() -> void:
    var cost := village_cost()
    if S["stars"] < cost:
        sfx.play("error")
        return
    S["stars"] -= cost
    var nv: int = S.get("village", 0)
    S["village"] = nv + 1
    S["coins"] += 60
    shown_stars = S["stars"]
    shown_coins = S["coins"]
    sfx.play("lantern")
    lantern_moment()
    save_game()
    var line: Array = Data.VILLAGE[nv] if nv < Data.VILLAGE.size() else ["yann", "Encore un bateau qui rentre au port. Le phare n’a jamais été aussi occupé.", "j"]
    story([line], func(): render_all())


# Carte posée sur la pièce : la prochaine tâche, à faire d'un geste sans quitter le décor.
func render_room_card(states: Array) -> void:
    clear(room_view)
    for st in states:
        if st["w"]["id"] != current_wing:
            continue
        var card := PanelContainer.new()
        var sb := panel_box(Color(0.03, 0.07, 0.1, 0.82), 16)
        sb.border_color = AMBER.darkened(0.35)
        sb.set_content_margin_all(12)
        card.add_theme_stylebox_override("panel", sb)
        card.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
        card.offset_left = 12
        card.offset_right = -12
        card.offset_bottom = -12
        card.grow_vertical = Control.GROW_DIRECTION_BEGIN
        room_view.add_child(card)
        var hb := HBoxContainer.new()
        hb.add_theme_constant_override("separation", 10)
        card.add_child(hb)
        var col := VBoxContainer.new()
        col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        col.add_theme_constant_override("separation", 0)
        hb.add_child(col)
        col.add_child(label(st["w"]["name"], 18, MUT))
        var nxt = st["next"]
        if st["all"] or nxt == null:
            col.add_child(label("Lanterne rallumée", 24, LICHEN))
            return
        var tn := label(nxt["name"], 24, AMBER2)
        tn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        col.add_child(tn)
        var tid: String = nxt["id"]
        var b := button("%d ★" % nxt["cost"], func(): do_task(tid))
        b.custom_minimum_size = Vector2(130, 64)
        b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
        b.disabled = not st["unlocked"] or S["stars"] < nxt["cost"]
        hb.add_child(b)
        if b.disabled and st["unlocked"]:
            col.add_child(label("Il te manque %d ★ : fusionne sur le plateau." % (nxt["cost"] - S["stars"]), 17, MUT))


func render_album() -> void:
    clear(album_grid)
    for c in Data.CHAINS:
        for i in range(Data.MAX):
            var has: bool = S["album"].has("%s-%d" % [c, i + 1])
            var card := PanelContainer.new()
            var sb := panel_box(PANEL, 12)
            sb.set_content_margin_all(6)
            if S["bonus"].has(c):
                sb.border_color = AMBER.darkened(0.2)
            card.add_theme_stylebox_override("panel", sb)
            card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
            var col := VBoxContainer.new()
            card.add_child(col)
            var icon = ItemIcon.make({"t": "i", "c": c, "lv": i + 1}, 110)
            icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
            if not has:
                icon.modulate = Color(0, 0, 0, 0.35)
                icon.show_level = false
            col.add_child(icon)
            var l := label(Data.NAMES[c][i] if has else "?", 17, INK if has else MUT)
            l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
            l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
            col.add_child(l)
            album_grid.add_child(card)
    stats_label.text = "%d/%d objets · %d fusions · %d commandes · %d/%d tâches." % [S["album"].size(), Data.CHAINS.size() * Data.MAX,
        S["merges"], S["delivered"], S["done"].size(), Data.task_count()]
    render_top()


# =====================================================================
# Actions
# =====================================================================

func sell() -> void:
    if sel < 0:
        return
    var it = S["board"][sel]
    if it == null or it["t"] != "i":
        return
    S["coins"] += it["lv"] * 2
    fx.burst(board.cell_center_global(sel), AMBER, 8)
    S["board"][sel] = null
    sel = -1
    sfx.play("deliver", 1.3, -6.0)
    after_action()


func store_selected() -> void:
    if sel < 0:
        return
    var it = S["board"][sel]
    if it == null or it["t"] != "i":
        return
    S["reserve"].append({"c": it["c"], "lv": it["lv"]})
    S["board"][sel] = null
    sel = -1
    sfx.play("tap")
    after_action()


func from_reserve(c: String, lv: int) -> void:
    var e := nearest_empty(24)
    if e < 0:
        toast("Libère une case d’abord")
        sfx.play("error")
        return
    for k in range(S["reserve"].size()):
        if S["reserve"][k]["c"] == c and S["reserve"][k]["lv"] == lv:
            S["reserve"].remove_at(k)
            break
    S["board"][e] = {"t": "i", "c": c, "lv": lv}
    board.pop(e)
    sfx.play("spawn")
    after_action()


const CHEST_COST := 150


# Les pièces ont toujours un usage : une malle donne un objet surprise de niveau 3 à 5.
func open_chest() -> void:
    if S["coins"] < CHEST_COST:
        sfx.play("error")
        toast("Il faut %d ● pour la malle." % CHEST_COST)
        return
    var e := nearest_empty(24)
    if e < 0:
        sfx.play("error")
        toast("Libère une case d’abord")
        return
    S["coins"] -= CHEST_COST
    var chains: Array = S["chains"]
    var r := randf()
    var lv := 3 if r < 0.55 else (4 if r < 0.88 else 5)
    var it := {"t": "i", "c": chains[randi() % chains.size()], "lv": lv}
    S["board"][e] = it
    discover(it)
    board.pop(e)
    fx.burst(board.cell_center_global(e), AMBER2, 24, 300.0)
    sfx.play("unlock")
    toast("La malle contenait : %s" % Data.item_name(it))
    shown_coins = S["coins"]
    render_counters()
    after_action()


func upgrade(c: String) -> void:
    if S["genLv"][c] >= Data.GEN_MAX or S["coins"] < gen_cost(c):
        return
    S["coins"] -= gen_cost(c)
    S["genLv"][c] += 1
    sfx.play("unlock")
    toast("%s niveau %d : objets de niveau supérieur plus fréquents" % [Data.CH[c]["gen"], S["genLv"][c]])
    after_action()


func do_task(id: String) -> void:
    for st in task_state():
        var t = st["next"]
        if t == null or t["id"] != id or not st["unlocked"]:
            continue
        if S["stars"] < t["cost"]:
            sfx.play("error")
            return
        var w: Dictionary = st["w"]
        S["stars"] -= t["cost"]
        S["done"].append(id)
        for i in range(S["orders"].size()):
            if match_items(S["orders"][i]["items"]) == null:
                S["orders"][i] = make_order(S)
        if S["tuto"] == 3:
            S["tuto"] = 4
        var wing_done := true
        for tt in w["tasks"]:
            if not S["done"].has(tt["id"]):
                wing_done = false
        save_game()
        render_all()
        room_view.play_restore(id, func(p): fx.burst(p, AMBER2, 30, 320.0))
        vibrate(30)
        if wing_done:
            sfx.play("lantern")
            lantern_moment()
        else:
            sfx.play("task")
        var lines: Array = t["story"]
        story(lines, func(): after_task(w, wing_done))
        return


func after_task(w: Dictionary, wing_done: bool) -> void:
    if not wing_done:
        return
    var idx := Data.WINGS.find(w)
    if idx >= 0 and idx + 1 < Data.WINGS.size():
        var nxt: Dictionary = Data.WINGS[idx + 1]
        current_wing = nxt["id"]
        if nxt.has("unlock"):
            unlock_chain(nxt["unlock"])
        else:
            toast("Nouvelle aile ouverte : " + nxt["name"])
            sfx.play("unlock")
        save_game()
        render_all()


func lantern_moment() -> void:
    flash_rect.color.a = 0.0
    var tw := create_tween()
    tw.tween_property(flash_rect, "color:a", 0.3, 0.3)
    tw.tween_property(flash_rect, "color:a", 0.0, 1.2)
    toast("Une lanterne se rallume !")


func replay(id: String) -> void:
    for w in Data.WINGS:
        for t in w["tasks"]:
            if t["id"] == id:
                story(t["story"])
                return


func reset_game() -> void:
    if not armed:
        armed = true
        reset_button.text = "Confirmer : tout effacer"
        get_tree().create_timer(4.0).timeout.connect(func():
            armed = false
            if is_instance_valid(reset_button):
                reset_button.text = "Recommencer")
        return
    armed = false
    reset_button.text = "Recommencer"
    var keep: Dictionary = S["settings"]
    S = new_state()
    S["settings"] = keep
    S["intro"] = true
    sel = -1
    current_wing = "hall"
    save_game()
    show_view("board")
    story(Data.INTRO)


# =====================================================================
# Dialogues
# =====================================================================

func story(lines: Array, then := Callable()) -> void:
    dq = lines
    dk = 0
    after_story = then
    d_bust_who = ""
    d_bust.visible = false
    modal.visible = true
    modal.modulate.a = 0.0
    create_tween().tween_property(modal, "modulate:a", 1.0, 0.2)
    show_line()


func show_line() -> void:
    var line: Array = dq[dk]
    var who: String = line[0]
    d_face.face = who
    d_face.mood = line[2] if line.size() > 2 else ""
    d_face.queue_redraw()
    show_bust(who, d_face.mood)
    d_who.text = Data.PEOPLE[who]["n"]
    d_text.text = line[1]
    d_text.visible_ratio = 0.0
    if d_tween != null:
        d_tween.kill()
    d_tween = create_tween()
    d_tween.tween_property(d_text, "visible_ratio", 1.0, clampf(line[1].length() * 0.022, 0.3, 2.2))
    d_step.text = "%d / %d" % [dk + 1, dq.size()]
    d_next.text = "Fermer" if dk == dq.size() - 1 else "Suite"
    sfx.play("page", 1.0, -4.0)


func show_bust(who: String, mood: String) -> void:
    var tex: Texture2D = null
    if mood != "":
        tex = Art.texture("bust_%s_%s" % [who, mood])
    if tex == null:
        tex = Art.texture("bust_" + who)
    d_face.visible = tex == null
    if tex == null:
        d_bust.visible = false
        d_bust_who = ""
        return
    var was_visible := d_bust.visible
    d_bust.visible = true
    d_bust.texture = tex
    # Hana à gauche, ses interlocuteurs à droite
    var left := who == "maelle"
    d_bust.anchor_left = 0.0 if left else 0.38
    d_bust.anchor_right = 0.62 if left else 1.0
    if who != d_bust_who or not was_visible:
        d_bust_who = who
        d_bust.modulate.a = 0.0
        var dx := -60.0 if left else 60.0
        d_bust.offset_left = dx
        d_bust.offset_right = dx
        var tw := create_tween().set_parallel()
        tw.tween_property(d_bust, "modulate:a", 1.0, 0.25)
        tw.tween_property(d_bust, "offset_left", 0.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
        tw.tween_property(d_bust, "offset_right", 0.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
    else:
        # même personne, autre émotion : petit sursaut
        d_bust.pivot_offset = d_bust.size * Vector2(0.5, 1.0)
        d_bust.scale = Vector2(1.03, 0.97)
        create_tween().tween_property(d_bust, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK)


func next_line() -> void:
    if not modal.visible:
        return
    if d_text.visible_ratio < 1.0:
        if d_tween != null:
            d_tween.kill()
        d_text.visible_ratio = 1.0
        return
    dk += 1
    if dk >= dq.size():
        modal.visible = false
        var cb := after_story
        after_story = Callable()
        if cb.is_valid():
            cb.call()
        render_all()
    else:
        show_line()
