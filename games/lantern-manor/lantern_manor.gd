extends Control
# Le Manoir des Lanternes — jeu de fusion narratif.
# Règles : pas d'énergie, pas de minuteur, pas de publicité. Plateau plein : réserve illimitée.
# Portage Godot du prototype web (index.html, conservé comme référence).

const Data := preload("res://games/lantern-manor/data.gd")
const Art := preload("res://games/lantern-manor/art.gd")
const ItemIcon := preload("res://games/lantern-manor/item_icon.gd")
const BoardView := preload("res://games/lantern-manor/board.gd")
const ManorScene := preload("res://games/lantern-manor/manor_scene.gd")
const SAVE := "user://lantern_manor_save.json"

const BG := Color(0.051, 0.133, 0.188)
const BG2 := Color(0.075, 0.188, 0.247)
const PANEL := Color(0.102, 0.235, 0.306)
const LINE := Color(0.169, 0.322, 0.4)
const INK := Color(0.957, 0.925, 0.863)
const MUT := Color(0.663, 0.737, 0.769)
const AMBER := Color(0.949, 0.722, 0.294)
const AMBER2 := Color(1.0, 0.851, 0.541)
const LICHEN := Color(0.561, 0.749, 0.596)

var S: Dictionary = {}
var sel := -1
var armed := false
var dq: Array = []
var dk := 0

var coins_label: Label
var stars_label: Label
var views := {}
var tabs := {}
var board  # BoardView
var orders_box: HBoxContainer
var info_label: Label
var sell_button: Button
var reserve_wrap: VBoxContainer
var reserve_box: HFlowContainer
var gens_box: HBoxContainer
var scene_view  # ManorScene
var wings_box: VBoxContainer
var album_grid: GridContainer
var stats_label: Label
var reset_button: Button
var modal: Control
var d_face  # ItemIcon
var d_who: Label
var d_text: Label
var d_step: Label
var d_next: Button
var toast_panel: PanelContainer
var toast_label: Label
var toast_tween: Tween


# ---------- état ----------

func new_state() -> Dictionary:
    var b: Array = []
    b.resize(Data.N)
    b[24] = {"t": "g", "c": "tool"}
    b[31] = {"t": "g", "c": "garden"}
    b[38] = {"t": "g", "c": "light"}
    var s := {"v": 1, "coins": 30, "stars": 0, "board": b, "reserve": [], "orders": [], "done": [], "album": {},
        "genLv": {"tool": 1, "garden": 1, "light": 1}, "intro": false, "merges": 0, "delivered": 0}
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
    if not (r is Dictionary) or int(r.get("v", 0)) != 1 or not (r.get("board") is Array) or r["board"].size() != Data.N:
        return new_state()
    # JSON rend des nombres à virgule : on remet des entiers.
    var b: Array = []
    for v in r["board"]:
        if v is Dictionary:
            var it := {"t": str(v.get("t", "i")), "c": str(v.get("c", "tool"))}
            if it["t"] == "i":
                it["lv"] = int(v.get("lv", 1))
            b.append(it)
        else:
            b.append(null)
    var reserve: Array = []
    for v in r.get("reserve", []):
        reserve.append({"c": str(v["c"]), "lv": int(v["lv"])})
    var orders: Array = []
    for o in r.get("orders", []):
        var items: Array = []
        for n in o["items"]:
            items.append({"c": str(n["c"]), "lv": int(n["lv"])})
        orders.append({"who": str(o["who"]), "items": items, "coins": int(o["coins"]), "stars": int(o["stars"])})
    var gl := {}
    for c in Data.CHAINS:
        gl[c] = int(r.get("genLv", {}).get(c, 1))
    var s := {"v": 1, "coins": int(r.get("coins", 0)), "stars": int(r.get("stars", 0)), "board": b, "reserve": reserve,
        "orders": orders, "done": Array(r.get("done", [])), "album": r.get("album", {}), "genLv": gl,
        "intro": bool(r.get("intro", false)), "merges": int(r.get("merges", 0)), "delivered": int(r.get("delivered", 0))}
    while s["orders"].size() < 3:
        s["orders"].append(make_order(s))
    return s


func save_game() -> void:
    var f := FileAccess.open(SAVE, FileAccess.WRITE)
    if f != null:
        f.store_string(JSON.stringify(S))


func make_order(s: Dictionary) -> Dictionary:
    var prog: int = s["done"].size()
    var max_lv := mini(Data.MAX, 3 + prog / 2)
    var min_lv := maxi(1, max_lv - 3)
    var count := 2 if randf() < 0.3 + prog * 0.04 else 1
    var items: Array = []
    for i in range(count):
        items.append({"c": Data.CHAINS[randi() % 3], "lv": min_lv + randi() % (max_lv - min_lv + 1)})
    var total := 0
    var coins := 5
    for n in items:
        total += n["lv"]
        coins += n["lv"] * n["lv"] * 2
    var stars := 1 + (1 if total >= 7 else 0) + (1 if total >= 11 else 0)
    return {"who": ["yann", "lou", "odile"][randi() % 3], "items": items, "coins": coins, "stars": stars}


# ---------- règles ----------

func discover(it: Dictionary) -> void:
    var k := "%s-%d" % [it["c"], it["lv"]]
    if not S["album"].has(k):
        S["album"][k] = true
        if it["lv"] > 1:
            toast("Nouvel objet : " + Data.item_name(it))


func nearest_empty(from: int) -> int:
    var best := -1
    var bd := 1 << 30
    var fx := from % Data.COLS
    var fy := from / Data.COLS
    for i in range(Data.N):
        if S["board"][i] != null:
            continue
        var d := absi(i % Data.COLS - fx) + absi(i / Data.COLS - fy)
        if d < bd:
            bd = d
            best = i
    return best


func spawn(gi: int) -> void:
    var c: String = S["board"][gi]["c"]
    var gl: int = S["genLv"][c]
    var r := randf()
    var lv := 3 if gl >= 3 and r < 0.15 else (2 if gl >= 2 and r < 0.45 else 1)
    var it := {"t": "i", "c": c, "lv": lv}
    discover(it)
    var e := nearest_empty(gi)
    if e < 0:
        S["reserve"].append({"c": c, "lv": lv})
        toast("Plateau plein : rangé dans la réserve")
    else:
        S["board"][e] = it
        board.pop(e)


func same(a, b) -> bool:
    return a != null and b != null and a["t"] == "i" and b["t"] == "i" and a["c"] == b["c"] and a["lv"] == b["lv"] and a["lv"] < Data.MAX


func merge(a: int, b: int) -> void:
    var it := {"t": "i", "c": S["board"][b]["c"], "lv": S["board"][b]["lv"] + 1}
    S["board"][b] = it
    S["board"][a] = null
    S["merges"] += 1
    discover(it)
    board.pop(b)
    if it["lv"] == Data.MAX:
        S["coins"] += 40
        toast(Data.item_name(it) + " ! +40 pièces")


func move(a: int, b: int) -> void:
    if a == b:
        return
    if same(S["board"][a], S["board"][b]):
        merge(a, b)
    else:
        var t = S["board"][a]
        S["board"][a] = S["board"][b]
        S["board"][b] = t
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


func deliver(idx: int) -> void:
    var o: Dictionary = S["orders"][idx]
    var p = match_items(o["items"])
    if p == null:
        return
    var from_reserve: Array = []
    for x in p:
        if x[0] == "b":
            S["board"][x[1]] = null
        else:
            from_reserve.append(x[1])
    from_reserve.sort()
    from_reserve.reverse()
    for i in from_reserve:
        S["reserve"].remove_at(i)
    S["coins"] += o["coins"]
    S["stars"] += o["stars"]
    S["delivered"] += 1
    sel = -1
    toast("%s te remercie : +%d pièces, +%d étoile%s" % [Data.PEOPLE[o["who"]]["n"], o["coins"], o["stars"], "s" if o["stars"] > 1 else ""])
    S["orders"][idx] = make_order(S)


func gen_cost(c: String) -> int:
    return 60 if S["genLv"][c] == 1 else 180


func task_state() -> Array:
    var out: Array = []
    var open := true
    for w in Data.WINGS:
        var all_done := true
        var next = null
        for t in w["tasks"]:
            if not S["done"].has(t["id"]):
                all_done = false
                if next == null:
                    next = t
        out.append({"w": w, "unlocked": open, "all": all_done, "next": next})
        open = open and all_done
    return out


# ---------- interface ----------

func _ready() -> void:
    set_anchors_preset(Control.PRESET_FULL_RECT)
    theme = make_theme()
    S = load_game()
    build_ui()
    show_view("board")
    if not S["intro"]:
        S["intro"] = true
        save_game()
        story(Data.INTRO)


func make_theme() -> Theme:
    var th := Theme.new()
    th.default_font_size = 24
    th.set_color("font_color", "Label", INK)
    var btn := StyleBoxFlat.new()
    btn.bg_color = AMBER
    btn.set_corner_radius_all(12)
    btn.content_margin_left = 14
    btn.content_margin_right = 14
    btn.content_margin_top = 10
    btn.content_margin_bottom = 10
    var dis := btn.duplicate()
    dis.bg_color = Color(0.2, 0.32, 0.373)
    var pressed := btn.duplicate()
    pressed.bg_color = AMBER2
    th.set_stylebox("normal", "Button", btn)
    th.set_stylebox("hover", "Button", btn)
    th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
    th.set_stylebox("pressed", "Button", pressed)
    th.set_stylebox("disabled", "Button", dis)
    for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
        th.set_color(k, "Button", Color(0.227, 0.137, 0.0))
    th.set_color("font_disabled_color", "Button", Color(0.54, 0.635, 0.67))
    return th


func ghost_style(b: Button, fill := Color(0, 0, 0, 0), font := INK) -> void:
    var sb := StyleBoxFlat.new()
    sb.bg_color = fill
    sb.border_color = LINE
    sb.set_border_width_all(2)
    sb.set_corner_radius_all(12)
    sb.content_margin_left = 12
    sb.content_margin_right = 12
    sb.content_margin_top = 8
    sb.content_margin_bottom = 8
    for st in ["normal", "hover", "pressed", "disabled"]:
        b.add_theme_stylebox_override(st, sb)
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
    return label(text, 30, AMBER2)


func button(text: String, action: Callable) -> Button:
    var b := Button.new()
    b.text = text
    b.custom_minimum_size.y = 56
    b.pressed.connect(action)
    return b


func clear(node: Node) -> void:
    for c in node.get_children():
        c.queue_free()


func build_ui() -> void:
    var bg := ColorRect.new()
    bg.color = BG
    bg.set_anchors_preset(Control.PRESET_FULL_RECT)
    add_child(bg)

    var root := VBoxContainer.new()
    root.set_anchors_preset(Control.PRESET_FULL_RECT)
    root.add_theme_constant_override("separation", 0)
    add_child(root)

    # En-tête : retour au menu, titre, ressources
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
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    title.clip_text = true
    title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    head.add_child(title)
    coins_label = label("", 24)
    stars_label = label("", 24, AMBER)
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

    # Vues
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
        m.add_theme_constant_override("margin_bottom", 20)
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
    for pair in [["board", "Plateau"], ["manor", "Manoir"], ["album", "Album"]]:
        var id: String = pair[0]
        var b := button(pair[1], func(): show_view(id))
        b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        b.custom_minimum_size.y = 64
        nav.add_child(b)
        tabs[id] = b

    build_dialog()
    build_toast()


func build_board_view(col: VBoxContainer) -> void:
    orders_box = HBoxContainer.new()
    orders_box.add_theme_constant_override("separation", 8)
    col.add_child(orders_box)

    board = BoardView.new()
    board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    board.tapped.connect(func(i):
        tap(i)
        save_game()
        render_board())
    board.moved.connect(func(a, b):
        move(a, b)
        save_game()
        render_board())
    col.add_child(board)

    var bar := HBoxContainer.new()
    bar.add_theme_constant_override("separation", 8)
    col.add_child(bar)
    info_label = label("", 21, MUT)
    info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    info_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    info_label.custom_minimum_size.y = 56
    bar.add_child(info_label)
    sell_button = button("Vendre", sell)
    ghost_style(sell_button)
    bar.add_child(sell_button)

    reserve_wrap = VBoxContainer.new()
    reserve_wrap.add_child(heading("Réserve"))
    reserve_box = HFlowContainer.new()
    reserve_box.add_theme_constant_override("h_separation", 8)
    reserve_box.add_theme_constant_override("v_separation", 8)
    reserve_wrap.add_child(reserve_box)
    col.add_child(reserve_wrap)

    col.add_child(heading("Générateurs"))
    gens_box = HBoxContainer.new()
    gens_box.add_theme_constant_override("separation", 8)
    col.add_child(gens_box)
    var note := label("Pas d'énergie, pas de minuteur, pas de publicité. Plateau plein : l'objet va dans la réserve.", 20, MUT)
    note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    col.add_child(note)


func build_manor_view(col: VBoxContainer) -> void:
    scene_view = ManorScene.new()
    scene_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    col.add_child(scene_view)
    wings_box = VBoxContainer.new()
    wings_box.add_theme_constant_override("separation", 10)
    col.add_child(wings_box)


func build_album_view(col: VBoxContainer) -> void:
    col.add_child(heading("Album des objets"))
    album_grid = GridContainer.new()
    album_grid.columns = 4
    album_grid.add_theme_constant_override("h_separation", 8)
    album_grid.add_theme_constant_override("v_separation", 8)
    col.add_child(album_grid)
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


func build_dialog() -> void:
    modal = ColorRect.new()
    modal.color = Color(0.016, 0.047, 0.07, 0.7)
    modal.set_anchors_preset(Control.PRESET_FULL_RECT)
    modal.mouse_filter = Control.MOUSE_FILTER_STOP
    modal.visible = false
    add_child(modal)
    var dlg := PanelContainer.new()
    var sb := panel_box(BG2, 18)
    sb.set_content_margin_all(20)
    dlg.add_theme_stylebox_override("panel", sb)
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
    who.add_theme_constant_override("separation", 10)
    col.add_child(who)
    d_face = ItemIcon.make_face("maelle", 64)
    who.add_child(d_face)
    d_who = label("", 26, AMBER2)
    d_who.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    who.add_child(d_who)
    d_text = label("", 27, INK)
    d_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    d_text.custom_minimum_size.y = 100
    col.add_child(d_text)
    var row := HBoxContainer.new()
    col.add_child(row)
    d_step = label("", 20, MUT)
    d_step.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    d_step.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    row.add_child(d_step)
    d_next = button("Suite", next_line)
    d_next.custom_minimum_size.x = 160
    row.add_child(d_next)


func build_toast() -> void:
    toast_panel = PanelContainer.new()
    var sb := panel_box(Color(0.031, 0.086, 0.125), 12)
    sb.border_color = AMBER
    sb.set_content_margin_all(12)
    toast_panel.add_theme_stylebox_override("panel", sb)
    toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    toast_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
    toast_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
    toast_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
    toast_panel.offset_bottom = -110
    toast_panel.modulate.a = 0.0
    add_child(toast_panel)
    toast_label = label("", 22, INK)
    toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    toast_panel.add_child(toast_label)


func toast(t: String) -> void:
    toast_label.text = t
    toast_panel.reset_size()
    toast_panel.offset_left = -toast_panel.size.x / 2.0
    toast_panel.offset_right = toast_panel.size.x / 2.0
    if toast_tween != null:
        toast_tween.kill()
    toast_panel.modulate.a = 1.0
    toast_tween = create_tween()
    toast_tween.tween_interval(1.8)
    toast_tween.tween_property(toast_panel, "modulate:a", 0.0, 0.25)


func show_view(id: String) -> void:
    for k in views:
        views[k]["scroll"].visible = k == id
        views[k]["scroll"].scroll_vertical = 0
        var b: Button = tabs[k]
        if k == id:
            b.remove_theme_stylebox_override("normal")
            b.remove_theme_color_override("font_color")
            var sb := panel_box(PANEL, 12)
            for st in ["normal", "hover", "pressed"]:
                b.add_theme_stylebox_override(st, sb)
            for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
                b.add_theme_color_override(c, AMBER2)
        else:
            var sb := StyleBoxFlat.new()
            sb.bg_color = Color(0, 0, 0, 0)
            for st in ["normal", "hover", "pressed"]:
                b.add_theme_stylebox_override(st, sb)
            for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
                b.add_theme_color_override(c, MUT)
    sel = -1
    render_all()


# ---------- rendu ----------

func render_top() -> void:
    coins_label.text = "● %d" % S["coins"]
    stars_label.text = "★ %d" % S["stars"]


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
    board.queue_redraw()

    clear(orders_box)
    for k in range(S["orders"].size()):
        var o: Dictionary = S["orders"][k]
        var person: Dictionary = Data.PEOPLE[o["who"]]
        var card := PanelContainer.new()
        card.add_theme_stylebox_override("panel", panel_box())
        card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        card.size_flags_stretch_ratio = 1.0
        orders_box.add_child(card)
        var c := VBoxContainer.new()
        c.add_theme_constant_override("separation", 6)
        card.add_child(c)
        var who := HBoxContainer.new()
        who.alignment = BoxContainer.ALIGNMENT_CENTER
        who.add_child(ItemIcon.make_face(o["who"], 34))
        who.add_child(label(person["n"], 20, MUT))
        c.add_child(who)
        var need := HBoxContainer.new()
        need.alignment = BoxContainer.ALIGNMENT_CENTER
        need.add_theme_constant_override("separation", 4)
        for n in o["items"]:
            var icon = ItemIcon.make({"t": "i", "c": n["c"], "lv": n["lv"]}, 60 if o["items"].size() > 1 else 68)
            icon.ok = match_items([n]) != null
            icon.tooltip_text = Data.item_name(n)
            need.add_child(icon)
        c.add_child(need)
        var rew := label("+%d ● · +%d ★" % [o["coins"], o["stars"]], 19, MUT)
        rew.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        c.add_child(rew)
        var idx := k
        var b := button("Livrer", func():
            deliver(idx)
            save_game()
            render_all())
        b.custom_minimum_size.y = 48
        b.disabled = match_items(o["items"]) == null
        c.add_child(b)

    var it = S["board"][sel] if sel >= 0 else null
    if it != null:
        info_label.text = "%s — niveau %d/%d, famille %s.%s" % [Data.item_name(it), it["lv"], Data.MAX, Data.CH[it["c"]]["name"], " Fusionne-le avec un objet identique." if it["lv"] < Data.MAX else ""]
        sell_button.visible = true
        sell_button.text = "Vendre (+%d)" % (it["lv"] * 2)
    else:
        info_label.text = "Touche une caisse pour obtenir un objet. Glisse deux objets identiques l'un sur l'autre pour les fusionner."
        sell_button.visible = false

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
        b.custom_minimum_size = Vector2(112, 64)
        hb.position = Vector2(6, 6)
        var rc: String = r["c"]
        var rl: int = r["lv"]
        b.pressed.connect(func(): from_reserve(rc, rl))
        reserve_box.add_child(b)

    clear(gens_box)
    for c in Data.CHAINS:
        var l: int = S["genLv"][c]
        var t := "%s niv. %d\n%s" % [Data.CH[c]["name"], l, "Niveau max" if l >= 3 else "Améliorer : %d ●" % gen_cost(c)]
        var chain: String = c
        var b := button(t, func(): upgrade(chain))
        ghost_style(b, PANEL)
        b.add_theme_font_size_override("font_size", 19)
        b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        b.custom_minimum_size.y = 80
        b.disabled = l >= 3 or S["coins"] < gen_cost(c)
        if b.disabled:
            b.add_theme_color_override("font_disabled_color", MUT)
        gens_box.add_child(b)
    render_top()


func render_manor() -> void:
    var done := {}
    for id in S["done"]:
        done[id] = true
    scene_view.done = done
    scene_view.queue_redraw()
    clear(wings_box)
    for st in task_state():
        var w: Dictionary = st["w"]
        var card := PanelContainer.new()
        var sb := panel_box(PANEL, 16)
        sb.set_content_margin_all(14)
        card.add_theme_stylebox_override("panel", sb)
        if not st["unlocked"]:
            card.modulate.a = 0.5
        wings_box.add_child(card)
        var col := VBoxContainer.new()
        col.add_theme_constant_override("separation", 6)
        card.add_child(col)
        var room := Art.texture("room_%s_%s" % [w["id"], "after" if st["all"] else "before"])
        if room != null:
            var tr := TextureRect.new()
            tr.texture = room
            tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
            tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
            tr.custom_minimum_size.y = 220
            col.add_child(tr)
        var h := HBoxContainer.new()
        col.add_child(h)
        var wn := label(w["name"], 28, AMBER2)
        wn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        h.add_child(wn)
        var n_done := 0
        for t in w["tasks"]:
            if done.has(t["id"]):
                n_done += 1
        var status := ("Lanterne rallumée" if st["all"] else "%d/4" % n_done) if st["unlocked"] else "Termine l’aile précédente"
        var sl := label(status, 19, MUT)
        sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
        h.add_child(sl)
        for t in w["tasks"]:
            var row := HBoxContainer.new()
            row.add_theme_constant_override("separation", 10)
            col.add_child(row)
            var is_done := done.has(t["id"])
            var tn := label(t["name"], 23, LICHEN if is_done else INK)
            tn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
            tn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
            row.add_child(tn)
            if is_done:
                row.add_child(label("Fait", 20, MUT))
            else:
                var tid: String = t["id"]
                var b := button("%d ★" % t["cost"], func(): do_task(tid))
                b.custom_minimum_size.x = 110
                b.disabled = not (st["unlocked"] and st["next"] != null and st["next"]["id"] == t["id"] and S["stars"] >= t["cost"])
                row.add_child(b)
    if S["done"].size() == 12:
        var note := label("Chapitre 1 terminé. Le plateau reste ouvert : continue à fusionner sans limite.", 20, MUT)
        note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        wings_box.add_child(note)
    render_top()


func render_album() -> void:
    clear(album_grid)
    for c in Data.CHAINS:
        for i in range(Data.MAX):
            var has: bool = S["album"].has("%s-%d" % [c, i + 1])
            var card := PanelContainer.new()
            var sb := panel_box(PANEL, 12)
            sb.set_content_margin_all(6)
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
            var l := label(Data.NAMES[c][i] if has else "?", 18, INK if has else MUT)
            l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
            l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
            col.add_child(l)
            album_grid.add_child(card)
    stats_label.text = "%d/24 objets découverts · %d fusions · %d commandes livrées." % [S["album"].size(), S["merges"], S["delivered"]]
    render_top()


# ---------- actions ----------

func sell() -> void:
    if sel < 0:
        return
    var it = S["board"][sel]
    if it == null or it["t"] != "i":
        return
    S["coins"] += it["lv"] * 2
    S["board"][sel] = null
    sel = -1
    save_game()
    render_board()


func from_reserve(c: String, lv: int) -> void:
    var e := nearest_empty(24)
    if e < 0:
        toast("Libère une case d’abord")
        return
    for k in range(S["reserve"].size()):
        if S["reserve"][k]["c"] == c and S["reserve"][k]["lv"] == lv:
            S["reserve"].remove_at(k)
            break
    S["board"][e] = {"t": "i", "c": c, "lv": lv}
    board.pop(e)
    save_game()
    render_board()


func upgrade(c: String) -> void:
    if S["genLv"][c] >= 3 or S["coins"] < gen_cost(c):
        return
    S["coins"] -= gen_cost(c)
    S["genLv"][c] += 1
    toast(Data.CH[c]["name"] + " : objets de niveau supérieur plus fréquents")
    save_game()
    render_board()


func do_task(id: String) -> void:
    for st in task_state():
        var t = st["next"]
        if t != null and t["id"] == id and st["unlocked"]:
            if S["stars"] < t["cost"]:
                return
            S["stars"] -= t["cost"]
            S["done"].append(id)
            for i in range(3):
                if match_items(S["orders"][i]["items"]) == null:
                    S["orders"][i] = make_order(S)
            save_game()
            render_all()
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
    S = new_state()
    S["intro"] = true
    sel = -1
    save_game()
    render_all()
    story(Data.INTRO)


# ---------- dialogues ----------

func story(lines: Array) -> void:
    dq = lines
    dk = 0
    modal.visible = true
    show_line()


func show_line() -> void:
    var line: Array = dq[dk]
    var who: String = line[0]
    d_face.face = who
    d_face.queue_redraw()
    d_who.text = Data.PEOPLE[who]["n"]
    d_text.text = line[1]
    d_step.text = "%d / %d" % [dk + 1, dq.size()]
    d_next.text = "Fermer" if dk == dq.size() - 1 else "Suite"


func next_line() -> void:
    dk += 1
    if dk >= dq.size():
        modal.visible = false
    else:
        show_line()
