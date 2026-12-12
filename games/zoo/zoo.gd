extends Control
# AXIOM Zoo : constructeur libre. Enclos par milieu naturel, animaux à soigner,
# boutiques, décor, visiteurs, niveaux et quêtes. Sans énergie, minuteur bloquant ni pub.

const Data := preload("res://games/zoo/data.gd")
const UiKit := preload("res://shared/ui/ui_kit.gd")
const Art := preload("res://games/zoo/art.gd")
const World := preload("res://games/zoo/world.gd")
const Sfx := preload("res://games/zoo/sfx.gd")
const SAVE := "user://axiom_zoo_v2.json"

const INK := Color(0.24, 0.16, 0.09)
const CREAM := Color(0.99, 0.96, 0.88)
const WOOD := Color(0.55, 0.36, 0.2)
const GREEN := Color(0.33, 0.66, 0.3)
const GOLD := Color(1.0, 0.78, 0.25)
const MUTED := Color(0.48, 0.4, 0.32)

var S := {}
var occ := {}             # Vector2i → id d'objet
var paths := {}           # Vector2i → true
var by_id := {}
var moving_id := -1
var mode := "play"        # play | build | adopt | move | sell | expand
var adopt_sp := ""
var stars_cache := 0
var tick := 0.0
var save_t := 0.0

var world: World
var sfx: Sfx
var font_title: Font
var font_body: Font
var l_coins: Label
var l_level: Label
var xp_bar: ProgressBar
var l_stars: Label
var l_visitors: Label
var quest_card: PanelContainer
var q_text: Label
var q_prog: Label
var q_btn: Button
var bottom: HBoxContainer
var drawer: PanelContainer
var drawer_tabs: HBoxContainer
var drawer_list: HBoxContainer
var drawer_cat := "enclosure"
var drag_key := ""          # objet ou animal tiré depuis le tiroir jusqu'à la carte
var drag_animal := false
var drag_done_t := -10.0
var hint: Label
var hint_panel: PanelContainer
var sheet: Control
var toast_panel: PanelContainer
var toast_label: Label
var toast_tw: Tween


class Icon extends Control:
    var key := ""
    var animal := false
    var locked := false
    func _draw() -> void:
        var Ar := preload("res://games/zoo/art.gd")
        var D := preload("res://games/zoo/data.gd")
        var c := size / 2.0 + Vector2(0, size.y * 0.18)
        clip_contents = true
        if animal:
            var sk: float = minf(size.x / 60.0, size.y / 52.0) / maxf(0.8, D.SPECIES[key]["size"])
            Ar.draw_animal(self, key, Vector2(size.x / 2.0, size.y * 0.92), sk, 1.0, 0.0, false, false)
        else:
            var it: Dictionary = D.ITEMS[key]
            var n: int = it["size"]
            var kk: float = size.x / (70.0 * n)
            if it["kind"] == "enclosure":
                Ar.draw_enclosure(self, c, kk, it["biome"], n)
            elif it["kind"] == "path":
                Ar.draw_path(self, c, size.x / 70.0, [true, false, true, false])
            else:
                Ar.draw_item(self, key, c, kk)
        if locked:
            draw_rect(Rect2(Vector2.ZERO, size), Color(0.1, 0.08, 0.06, 0.55))


# ---------- démarrage ----------

func _ready() -> void:
    set_anchors_preset(Control.PRESET_FULL_RECT)
    font_title = load("res://shared/fonts/Alegreya-ExtraBold.woff2")
    font_body = load("res://shared/fonts/Nunito-ExtraBold.woff2")
    theme = make_theme()
    sfx = Sfx.new()
    add_child(sfx)
    load_game()
    rebuild_index()
    world = World.new()
    world.game = self
    world.set_anchors_preset(Control.PRESET_FULL_RECT)
    world.tapped.connect(on_tap)
    world.painted.connect(on_paint)
    add_child(world)
    build_ui()
    sfx.sound_on = S["settings"]["sound"]
    sfx.set_music(S["settings"]["music"])
    var away_gain := apply_absence()
    await get_tree().process_frame
    world.k = 1.15
    world.center_on(Vector2(Data.GATE) + Vector2(2, -6))
    stars_cache = compute_stars()
    refresh()
    if not S.get("intro", false):
        S["intro"] = true
        story_popup(Data.STORY[0][0], Data.STORY[0][1])
    elif away_gain > 0:
        popup("Bon retour !", "Pendant ton absence, les boutiques ont encaissé %d pièces. Touche-les pour les récolter." % away_gain)


func new_state() -> Dictionary:
    var st := {"v": 2, "coins": 1500, "xp": 0, "level": 1, "next_id": 1, "paths": [], "objects": [],
        "parcels": [], "quest": 0, "qsnap": 0, "stats": {"feed": 0, "collect": 0, "babies": 0, "expand": 0},
        "album": {}, "settings": {"music": true, "sound": true}}
    for p in Data.START_PARCELS:
        st["parcels"].append([p.x, p.y])
    # petit départ : l'entrée et trois cases d'allée
    for i in range(3):
        st["paths"].append([Data.GATE.x, Data.GATE.y - i])
    return st


# Retour après une absence : recettes des boutiques (plafonnées), animaux un peu affamés.
func apply_absence() -> int:
    var away := clampi(int(Time.get_unix_time_from_system()) - int(S.get("saved_at", 0)), 0, 4 * 3600)
    if away < 120 or S.get("saved_at", 0) == 0:
        return 0
    var gained := 0
    var st := compute_stars()
    for o in S["objects"]:
        var it: Dictionary = Data.ITEMS[o["item"]]
        if it["kind"] == "shop" and has_road(o):
            var before: int = o.get("stash", 0)
            o["stash"] = mini(it["cap"], before + int(away / 40.0 * it["earn"] * (1.0 + st * 0.5)))
            gained += o["stash"] - before
        if o.has("animals"):
            for a in o["animals"]:
                a["food"] = maxf(0.35, a.get("food", 1.0) - away / 480.0 * 0.4)
    return gained


func load_game() -> void:
    S = new_state()
    if not FileAccess.file_exists(SAVE):
        return
    var f := FileAccess.open(SAVE, FileAccess.READ)
    var d = JSON.parse_string(f.get_as_text())
    if typeof(d) == TYPE_DICTIONARY and d.get("v", 0) == 2:
        for key in d:
            S[key] = d[key]
        for o in S["objects"]:
            o["id"] = int(o["id"])
        migrate_keys()


# Les anciennes clés (zoo « de la côte ») deviennent celles du jardin d'Asie ; rien n'est perdu.
func migrate_keys() -> void:
    var R: Dictionary = Data.RENAME
    var keep: Array = []
    for o in S["objects"]:
        var item: String = R.get(o["item"], o["item"])
        if not Data.ITEMS.has(item):
            continue
        o["item"] = item
        if o.has("animals"):
            var alive: Array = []
            for a in o["animals"]:
                var sp: String = R.get(a["sp"], a["sp"])
                if Data.SPECIES.has(sp):
                    a["sp"] = sp
                    alive.append(a)
            o["animals"] = alive
        keep.append(o)
    S["objects"] = keep
    var album := {}
    for sp in S["album"]:
        var nsp: String = R.get(sp, sp)
        if Data.SPECIES.has(nsp):
            album[nsp] = true
    S["album"] = album


func save_game() -> void:
    S["saved_at"] = int(Time.get_unix_time_from_system())
    var f := FileAccess.open(SAVE, FileAccess.WRITE)
    if f != null:
        f.store_string(JSON.stringify(S))


func rebuild_index() -> void:
    occ.clear()
    paths.clear()
    by_id.clear()
    for p in S["paths"]:
        paths[Vector2i(p[0], p[1])] = true
    paths[Data.GATE] = true
    for o in S["objects"]:
        by_id[int(o["id"])] = o
        var n: int = Data.ITEMS[o["item"]]["size"]
        for dy in range(n):
            for dx in range(n):
                occ[Vector2i(o["cell"][0] + dx, o["cell"][1] + dy)] = int(o["id"])


func _notification(what: int) -> void:
    if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
        save_game()


# Minuscule initiale seulement : « éléphant d'Asie », pas « éléphant d'asie ».
static func low(t: String) -> String:
    return t.left(1).to_lower() + t.substr(1)


# ---------- règles ----------

func is_path(c: Vector2i) -> bool:
    return paths.has(c)


func in_map(c: Vector2i) -> bool:
    return c.x >= 0 and c.y >= 0 and c.x < Data.MAP and c.y < Data.MAP


func is_owned(c: Vector2i) -> bool:
    if not in_map(c):
        return false
    var pc := Vector2i(c.x / Data.PARCEL, c.y / Data.PARCEL)
    for p in S["parcels"]:
        if p[0] == pc.x and p[1] == pc.y:
            return true
    return false


func parcel_owned(pc: Vector2i) -> bool:
    return is_owned(pc * Data.PARCEL)


func parcel_buyable(pc: Vector2i) -> bool:
    if pc.x < 0 or pc.y < 0 or pc.x >= Data.MAP / Data.PARCEL or pc.y >= Data.MAP / Data.PARCEL or parcel_owned(pc):
        return false
    for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
        if parcel_owned(pc + d):
            return true
    return false


func parcel_price() -> int:
    return int(round(600.0 * pow(1.7, S["parcels"].size() - Data.START_PARCELS.size()) / 50.0) * 50)


func can_place(item: String, cell: Vector2i, ignore_id := -1) -> bool:
    var n: int = Data.ITEMS[item]["size"]
    for dy in range(n):
        for dx in range(n):
            var c := cell + Vector2i(dx, dy)
            if not is_owned(c) or paths.has(c) or c == Data.GATE + Vector2i(0, 1):
                return false
            if occ.has(c) and occ[c] != ignore_id:
                return false
    return true


func level_of(xp: int) -> int:
    var lv := 1
    for i in range(Data.LEVELS.size()):
        if xp >= Data.LEVELS[i]:
            lv = i + 1
    return lv


func add_xp(n: int) -> void:
    if n <= 0:
        return
    S["xp"] += n
    var lv := level_of(S["xp"])
    if lv > S["level"]:
        S["level"] = lv
        level_up(lv)


func gain(n: int) -> void:
    S["coins"] += n


func spend(n: int) -> bool:
    if S["coins"] < n:
        sfx.play("error")
        toast("Il te manque %d pièces." % (n - S["coins"]))
        return false
    S["coins"] -= n
    return true


func enclosure_used(o: Dictionary) -> float:
    var u := 0.0
    for a in o["animals"]:
        u += Data.SPECIES[a["sp"]]["space"] * (0.5 if a.get("baby", false) else 1.0)
    return u


func enclosure_cap(o: Dictionary) -> int:
    var n: int = Data.ITEMS[o["item"]]["size"]
    return n * n


func appeal_near(o: Dictionary) -> float:
    var n: int = Data.ITEMS[o["item"]]["size"]
    var c := Vector2(o["cell"][0], o["cell"][1]) + Vector2(n - 1, n - 1) / 2.0
    var total := 0.0
    for q in S["objects"]:
        var it: Dictionary = Data.ITEMS[q["item"]]
        if it["appeal"] <= 0:
            continue
        var qn: int = it["size"]
        var qc := Vector2(q["cell"][0], q["cell"][1]) + Vector2(qn - 1, qn - 1) / 2.0
        if c.distance_to(qc) <= n / 2.0 + 3.5:
            total += it["appeal"]
    return total


func happiness(o: Dictionary, a: Dictionary) -> float:
    return clampf(0.6 * a.get("food", 1.0) + 0.4 * minf(1.0, appeal_near(o) / 12.0), 0.0, 1.0)


func species_count() -> int:
    var seen := {}
    for o in S["objects"]:
        if o.has("animals"):
            for a in o["animals"]:
                seen[a["sp"]] = true
    return seen.size()


func count_species(sp: String) -> int:
    var n := 0
    for o in S["objects"]:
        if o.has("animals"):
            for a in o["animals"]:
                if a["sp"] == sp:
                    n += 1
    return n


func count_item(key: String) -> int:
    if key == "path":
        return paths.size() - 1
    var n := 0
    for o in S["objects"]:
        if o["item"] == key or Data.ITEMS[o["item"]]["kind"] == key:
            n += 1
    return n


func zoo_score() -> Dictionary:
    var animals := 0
    var happy := 0.0
    var shops := 0
    var appeal := 0.0
    for o in S["objects"]:
        var it: Dictionary = Data.ITEMS[o["item"]]
        appeal += it["appeal"]
        if it["kind"] == "shop":
            shops += 1
        if it["kind"] == "enclosure":
            for a in o["animals"]:
                animals += 1
                happy += happiness(o, a)
    var avg := happy / maxf(1, animals)
    var score := species_count() * 4.0 + animals * 1.5 + avg * 20.0 * minf(1.0, animals / 3.0) + appeal / 4.0 + shops * 3.0
    return {"score": score, "animals": animals, "happy": avg, "shops": shops, "appeal": appeal}


const STAR_STEPS := [10, 30, 60, 100, 150]


func compute_stars() -> int:
    var score: float = zoo_score()["score"]
    var st := 0
    for th in STAR_STEPS:
        if score >= th:
            st += 1
    return st


# Ce qui ferait gagner l'étoile suivante, en clair.
func star_tip() -> String:
    var z := zoo_score()
    if stars_cache >= 5:
        return "Cinq étoiles : le zoo est au sommet. Les visiteurs affluent."
    var nxt: int = STAR_STEPS[stars_cache]
    var prev: int = 0 if stars_cache == 0 else STAR_STEPS[stars_cache - 1]
    var pct := int(clampf((z["score"] - prev) / float(nxt - prev), 0.0, 0.99) * 100.0)
    var advice := "Embellis le zoo : bassin aux carpes koï, lion gardien, pagode."
    if z["animals"] > 0 and z["happy"] < 0.7:
        advice = "Tes animaux pourraient être plus heureux : nourris-les et pose des décorations près de leurs enclos."
    elif species_count() < 4 + stars_cache:
        advice = "Accueille de nouvelles espèces : la variété compte beaucoup."
    elif z["shops"] < 2 + stars_cache:
        advice = "Ouvre une boutique de plus le long des allées."
    return "Étoile suivante : %d %%. %s" % [pct, advice]


func visitor_target() -> int:
    return mini(40, 2 + stars_cache * 4 + species_count() + count_item("shop"))


func on_visitor_arrive() -> void:
    gain(1 + stars_cache)


func on_visitor_step(c: Vector2i) -> String:
    var res := ""
    for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
        if not occ.has(c + d):
            continue
        var o: Dictionary = by_id[occ[c + d]]
        var it: Dictionary = Data.ITEMS[o["item"]]
        if it["kind"] == "shop" and randf() < 0.35:
            o["stash"] = mini(it["cap"], o.get("stash", 0) + it["earn"])
            res = "coin"
        elif it["kind"] == "enclosure" and o["animals"].size() > 0 and randf() < 0.3:
            res = "heart"
    return res


# ---------- boucle ----------

func _process(delta: float) -> void:
    tick += delta
    save_t += delta
    if tick >= 1.0:
        tick -= 1.0
        for o in S["objects"]:
            if o.has("animals"):
                for a in o["animals"]:
                    a["food"] = maxf(0.0, a.get("food", 1.0) - 1.0 / 480.0)
        var ns := compute_stars()
        if ns != stars_cache:
            if ns > stars_cache:
                sfx.play("level")
                toast("Le zoo gagne une étoile : %d ★" % ns)
            stars_cache = ns
        refresh_top()
        refresh_quest()
    if save_t > 20.0:
        save_t = 0.0
        save_game()


# ---------- toucher ----------

func on_tap(c: Vector2i) -> void:
    match mode:
        "build":
            if world.ghost_item == "" or world.ghost_item == "path":
                return
            try_place(world.ghost_item, c)
        "adopt":
            if occ.has(c):
                var o: Dictionary = by_id[occ[c]]
                if Data.ITEMS[o["item"]]["kind"] == "enclosure":
                    adopt(o, adopt_sp)
                    return
            toast("Touche un enclos « %s »." % Data.BIOMES[Data.SPECIES[adopt_sp]["biome"]]["name"])
        "move":
            if moving_id < 0:
                if occ.has(c):
                    moving_id = occ[c]
                    world.ghost_item = by_id[moving_id]["item"]
                    world.ghost_cell = c
                    world.ghost_ok = can_place(world.ghost_item, c, moving_id)
                    sfx.play("tap")
                    set_hint("Touche la nouvelle place de l'objet.")
            else:
                var o2: Dictionary = by_id[moving_id]
                if can_place(o2["item"], c, moving_id):
                    o2["cell"] = [c.x, c.y]
                    for key in world.motion.keys():
                        if key.begins_with("%d:" % moving_id):
                            world.motion.erase(key)
                    moving_id = -1
                    world.ghost_item = ""
                    rebuild_index()
                    sfx.play("place")
                    set_hint("Touche un objet à déplacer.")
                else:
                    world.ghost_cell = c
                    world.ghost_ok = false
                    sfx.play("error")
        "sell":
            if paths.has(c) and c != Data.GATE:
                paths.erase(c)
                S["paths"] = paths.keys().filter(func(p): return p != Data.GATE).map(func(p): return [p.x, p.y])
                sfx.play("tap")
            elif occ.has(c):
                confirm_sell(by_id[occ[c]])
        "expand":
            var pc := Vector2i(c.x / Data.PARCEL, c.y / Data.PARCEL)
            if c.x >= 0 and c.y >= 0 and parcel_buyable(pc):
                buy_parcel(pc)
        _:
            if occ.has(c):
                var o3: Dictionary = by_id[occ[c]]
                var kind: String = Data.ITEMS[o3["item"]]["kind"]
                if kind == "shop":
                    collect(o3)
                elif kind == "enclosure":
                    open_enclosure(o3)
                else:
                    sfx.play("tap")
                    world.float_text(Vector2(c), "+%d attrait" % Data.ITEMS[o3["item"]]["appeal"], Color(0.6, 1.0, 0.6))
    refresh()


func on_paint(c: Vector2i) -> void:
    if mode != "build" or world.ghost_item != "path":
        return
    if paths.has(c) or occ.has(c) or not is_owned(c):
        return
    if not spend(Data.ITEMS["path"]["cost"]):
        return
    paths[c] = true
    S["paths"].append([c.x, c.y])
    add_xp(1)
    sfx.play("tap", randf_range(0.9, 1.15))
    refresh()


func try_place(item: String, c: Vector2i) -> void:
    var it: Dictionary = Data.ITEMS[item]
    # on vise le centre : décale l'angle pour les objets de plusieurs cases
    var cell := c - Vector2i(int(it["size"]) / 2, int(it["size"]) / 2)
    world.ghost_cell = cell
    if not can_place(item, cell):
        world.ghost_ok = false
        sfx.play("error")
        toast("Pas de place ici (terrain à toi, libre, hors allée).")
        return
    if not spend(it["cost"]):
        return
    var o := {"id": S["next_id"], "item": item, "cell": [cell.x, cell.y]}
    if it["kind"] == "enclosure":
        o["animals"] = []
    if it["kind"] == "shop":
        o["stash"] = 0
    S["next_id"] += 1
    S["objects"].append(o)
    rebuild_index()
    world.ghost_ok = true
    world.puff(Vector2(cell) + Vector2(it["size"] - 1, it["size"] - 1) / 2.0)
    add_xp(maxi(3, it["cost"] / 20))
    sfx.play("place")
    world.float_text(Vector2(cell), "-%d" % it["cost"], Color(1, 0.8, 0.5))
    if not has_road(o):
        toast("Pense à relier %s à une allée : les visiteurs ne quittent pas les allées." % low(it["name"]))
    save_game()


func has_road(o: Dictionary) -> bool:
    var n: int = Data.ITEMS[o["item"]]["size"]
    for dy in range(-1, n + 1):
        for dx in range(-1, n + 1):
            if paths.has(Vector2i(o["cell"][0] + dx, o["cell"][1] + dy)):
                return true
    return false


func collect(o: Dictionary) -> void:
    var n: int = o.get("stash", 0)
    if n <= 0:
        sfx.play("tap")
        toast("Pas encore de recette : il faut des visiteurs qui passent devant.")
        return
    o["stash"] = 0
    gain(n)
    S["stats"]["collect"] += n
    add_xp(maxi(1, n / 10))
    sfx.play("coin")
    world.float_text(Vector2(o["cell"][0], o["cell"][1]), "+%d" % n)


func adopt(o: Dictionary, sp: String) -> void:
    var d: Dictionary = Data.SPECIES[sp]
    var it: Dictionary = Data.ITEMS[o["item"]]
    if it["biome"] != d["biome"]:
        sfx.play("error")
        toast("%s vit dans un enclos « %s », pas ici." % [d["name"], Data.BIOMES[d["biome"]]["name"]])
        return
    if enclosure_used(o) + d["space"] > enclosure_cap(o):
        sfx.play("error")
        toast("Enclos plein : construis-en un autre.")
        return
    if not spend(d["cost"]):
        return
    o["animals"].append({"sp": sp, "food": 0.55, "love": 0.0, "baby": false, "grow": 0, "name": pick_name()})
    S["album"][sp] = true
    world.puff(Vector2(o["cell"][0], o["cell"][1]) + Vector2(1.5, 1.5), Color(1, 0.9, 0.6))
    add_xp(maxi(10, d["cost"] / 15))
    sfx.play("baby")
    world.float_text(Vector2(o["cell"][0], o["cell"][1]) + Vector2(1.5, 1.5), d["name"] + " !", Color(0.7, 1.0, 0.7))
    save_game()


func pick_name() -> String:
    var used := {}
    for q in S["objects"]:
        if q.has("animals"):
            for a in q["animals"]:
                used[a.get("name", "")] = true
    var free: Array = Data.NAMES.filter(func(nm): return not used.has(nm))
    return free[randi() % free.size()] if not free.is_empty() else Data.NAMES[randi() % Data.NAMES.size()]


func feed(o: Dictionary) -> void:
    var fed := 0
    for a in o["animals"]:
        if a.get("food", 1.0) < 0.8:
            a["food"] = 1.0
            fed += 1
            if a.get("baby", false):
                a["grow"] = a.get("grow", 0) + 1
                if a["grow"] >= 3:
                    a["baby"] = false
    if fed == 0:
        toast("Ils n'ont pas faim pour l'instant.")
        sfx.play("tap")
        return
    S["stats"]["feed"] += 1
    add_xp(fed * 2)
    sfx.play("feed")
    world.float_text(Vector2(o["cell"][0], o["cell"][1]) + Vector2(1.5, 1.5), "Miam !", Color(0.8, 1.0, 0.6))
    # amour : deux adultes heureux de la même espèce → un petit
    var groups := {}
    for a in o["animals"]:
        if not a.get("baby", false):
            groups[a["sp"]] = groups.get(a["sp"], 0) + 1
    for sp in groups:
        if groups[sp] < 2:
            continue
        var lead: Dictionary = {}
        for a in o["animals"]:
            if a["sp"] == sp and not a.get("baby", false):
                lead = a
                break
        if happiness(o, lead) < 0.65:
            continue
        lead["love"] = lead.get("love", 0.0) + 0.34
        if lead["love"] >= 1.0 and enclosure_used(o) + Data.SPECIES[sp]["space"] * 0.5 <= enclosure_cap(o):
            lead["love"] = 0.0
            o["animals"].append({"sp": sp, "food": 1.0, "love": 0.0, "baby": true, "grow": 0, "name": pick_name()})
            S["stats"]["babies"] += 1
            add_xp(30)
            sfx.play("baby", 1.2)
            popup("Une naissance !", "Un bébé %s est né. Nourris-le trois fois pour qu'il grandisse." % low(Data.SPECIES[sp]["name"]))
    save_game()


func confirm_sell(o: Dictionary) -> void:
    var it: Dictionary = Data.ITEMS[o["item"]]
    if it["kind"] == "enclosure" and o["animals"].size() > 0:
        sfx.play("error")
        toast("Cet enclos a encore des habitants : on ne vend pas leur maison.")
        return
    var refund: int = it["cost"] / 2
    ask("Vendre %s ?" % low(it["name"]), "Tu récupères %d pièces." % refund, func():
        S["objects"].erase(o)
        gain(refund + o.get("stash", 0))
        rebuild_index()
        sfx.play("coin")
        refresh())


func buy_parcel(pc: Vector2i) -> void:
    var price := parcel_price()
    ask("Agrandir le zoo ?", "Cette parcelle de %d × %d cases coûte %d pièces." % [Data.PARCEL, Data.PARCEL, price], func():
        if not spend(price):
            return
        S["parcels"].append([pc.x, pc.y])
        S["stats"]["expand"] += 1
        add_xp(40)
        sfx.play("level")
        set_mode("play")
        save_game()
        refresh())


# ---------- quêtes ----------

func quest() -> Dictionary:
    if S["quest"] < Data.QUESTS.size():
        return Data.QUESTS[S["quest"]]
    # après l'histoire : défis qui tournent et grandissent
    var i: int = S["quest"] - Data.QUESTS.size()
    var base: Dictionary = Data.CHALLENGES[i % Data.CHALLENGES.size()]
    var r := i / Data.CHALLENGES.size()
    var n: int = base["n"] + r if base["type"] == "baby" else base["n"] * (1 + r)
    return {"type": base["type"], "target": "", "n": n, "coins": 300 + 150 * i, "xp": 60 + 20 * i, "say": base["say"] % n}


func quest_counter(q: Dictionary) -> int:
    match q["type"]:
        "feed", "collect", "baby", "expand":
            var key: String = {"feed": "feed", "collect": "collect", "baby": "babies", "expand": "expand"}[q["type"]]
            return S["stats"][key]
    return 0


func quest_progress(q: Dictionary) -> int:
    match q["type"]:
        "build":
            return count_item(q["target"])
        "adopt":
            return count_species(q["target"])
        "level":
            return S["level"]
        "species":
            return species_count()
        "rating":
            return stars_cache
    return quest_counter(q) - int(S["qsnap"])


func claim_quest() -> void:
    var q := quest()
    if q.is_empty() or quest_progress(q) < q["n"]:
        return
    gain(q["coins"])
    add_xp(q["xp"])
    sfx.play("quest")
    world.float_text(Vector2(Data.GATE), "+%d" % q["coins"])
    S["quest"] += 1
    var nq := quest()
    if not nq.is_empty():
        S["qsnap"] = quest_counter(nq)
    save_game()
    if S["quest"] == Data.QUESTS.size():
        story_popup(Data.STORY_END[0], Data.STORY_END[1])
    elif Data.STORY.has(S["quest"]):
        story_popup(Data.STORY[S["quest"]][0], Data.STORY[S["quest"]][1])
    refresh()


# ---------- interface ----------

func make_theme() -> Theme:
    var th := Theme.new()
    th.default_font = font_body
    th.default_font_size = 22
    th.set_color("font_color", "Label", INK)
    var b: StyleBox = flat_button(GREEN)
    var pr_flat := flat_button(GREEN.darkened(0.12))
    pr_flat.border_width_bottom = 2
    var pr: StyleBox = pr_flat
    var dis_flat := flat_button(Color(0.7, 0.68, 0.62))
    dis_flat.border_color = Color(0.55, 0.52, 0.48)
    var dis: StyleBox = dis_flat
    var painted := skin_box("ui_btn_green", 56, [0.42, 0.36, 0.42, 0.42], [12, 6, 12, 10])
    if painted != null:
        var painted_pr: StyleBoxTexture = painted.duplicate()
        painted_pr.modulate_color = Color(0.86, 0.9, 0.86)
        var painted_dis: StyleBoxTexture = painted.duplicate()
        painted_dis.modulate_color = Color(0.62, 0.62, 0.6)
        b = painted
        pr = painted_pr
        dis = painted_dis
    th.set_stylebox("normal", "Button", b)
    th.set_stylebox("hover", "Button", b)
    th.set_stylebox("pressed", "Button", pr)
    th.set_stylebox("disabled", "Button", dis)
    th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
    for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
        th.set_color(key, "Button", Color.WHITE)
    th.set_color("font_disabled_color", "Button", Color(0.95, 0.93, 0.9))
    th.set_color("font_outline_color", "Button", Color(0, 0, 0, 0.25))
    th.set_constant("outline_size", "Button", 4)
    return th


func card_box(fill := CREAM, radius := 18) -> StyleBoxFlat:
    var sb := StyleBoxFlat.new()
    sb.bg_color = fill
    sb.border_color = WOOD
    sb.set_border_width_all(3)
    sb.set_corner_radius_all(radius)
    sb.set_content_margin_all(10)
    sb.shadow_color = Color(0, 0, 0, 0.22)
    sb.shadow_size = 6
    sb.shadow_offset = Vector2(0, 3)
    return sb


func label(text: String, size := 22, color := INK) -> Label:
    var l := Label.new()
    l.text = text
    l.add_theme_font_size_override("font_size", size)
    l.add_theme_color_override("font_color", color)
    return l


func button(text: String, action: Callable, color := GREEN) -> Button:
    var b := Button.new()
    b.text = text
    b.pressed.connect(func():
        sfx.play("tap")
        action.call())
    if color != GREEN:
        var wood := skin_box("ui_btn_wood", 56, [0.42, 0.36, 0.42, 0.42], [12, 6, 12, 10]) if color == WOOD else null
        for st in ["normal", "hover", "pressed"]:
            var sb: StyleBox
            if wood != null:
                sb = wood.duplicate()
                if st == "pressed":
                    sb.modulate_color = Color(0.85, 0.85, 0.85)
            else:
                sb = flat_button(color if st != "pressed" else color.darkened(0.12))
            b.add_theme_stylebox_override(st, sb)
    var ik: String = {"Menu": "menu", "Niveaux": "levels", "Rejouer": "restart", "−": "minus", "+": "plus"}.get(text, "")
    if ik != "":
        UiKit.iconize(b, ik)
    return b


func flat_button(color: Color) -> StyleBoxFlat:
    var sb := StyleBoxFlat.new()
    sb.bg_color = color
    sb.set_corner_radius_all(16)
    sb.border_color = color.darkened(0.35)
    sb.border_width_bottom = 5
    sb.set_content_margin_all(10)
    sb.content_margin_left = 16
    sb.content_margin_right = 16
    return sb


# Cadre peint étiré en 9 parties (coins gardés, centre étiré). m = marges en fraction de la hauteur.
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


# Panneau parchemin peint (cartes de quête, tiroir, fiches) ; repli : carte plate.
func paper_box(fill := CREAM, radius := 18) -> StyleBox:
    var sb := skin_box("ui_panel", 120, [0.24, 0.24, 0.24, 0.24], [18, 14, 18, 14])
    return sb if sb != null else card_box(fill, radius)


func pill(parent: Node, icon_color: Color, icon := "") -> Label:
    var p := PanelContainer.new()
    var sb := card_box(Color(0.99, 0.96, 0.88, 0.95), 22)
    sb.content_margin_top = 4
    sb.content_margin_bottom = 4
    p.add_theme_stylebox_override("panel", sb)
    parent.add_child(p)
    var h := HBoxContainer.new()
    h.add_theme_constant_override("separation", 6)
    p.add_child(h)
    var tex := Art.texture(icon) if icon != "" else null
    if tex != null:
        var ic := TextureRect.new()
        ic.texture = tex
        ic.custom_minimum_size = Vector2(28, 28)
        ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
        ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
        h.add_child(ic)
    else:
        var dot := ColorRect.new()
        dot.custom_minimum_size = Vector2(16, 16)
        dot.color = icon_color
        dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
        h.add_child(dot)
    var l := label("", 22)
    h.add_child(l)
    return l


func build_ui() -> void:
    var safe := MarginContainer.new()
    safe.set_anchors_preset(Control.PRESET_FULL_RECT)
    safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
    for side in ["left", "right"]:
        safe.add_theme_constant_override("margin_" + side, 10)
    safe.add_theme_constant_override("margin_top", 12)
    safe.add_theme_constant_override("margin_bottom", 12)
    add_child(safe)
    var col := VBoxContainer.new()
    col.mouse_filter = Control.MOUSE_FILTER_IGNORE
    col.add_theme_constant_override("separation", 8)
    safe.add_child(col)
    # barre du haut
    var top := HBoxContainer.new()
    top.add_theme_constant_override("separation", 8)
    col.add_child(top)
    var menu := button("Menu", func():
        save_game()
        App.go_menu(), WOOD)
    top.add_child(menu)
    l_coins = pill(top, GOLD, "icon_coin")
    var lvbox := PanelContainer.new()
    lvbox.add_theme_stylebox_override("panel", card_box(Color(0.99, 0.96, 0.88, 0.95), 22))
    lvbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    top.add_child(lvbox)
    var lvh := HBoxContainer.new()
    lvbox.add_child(lvh)
    l_level = label("", 20)
    lvh.add_child(l_level)
    xp_bar = ProgressBar.new()
    xp_bar.show_percentage = false
    xp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    xp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    xp_bar.custom_minimum_size.y = 14
    var bg := StyleBoxFlat.new()
    bg.bg_color = Color(0.85, 0.8, 0.7)
    bg.set_corner_radius_all(7)
    var fg := StyleBoxFlat.new()
    fg.bg_color = Color(0.4, 0.7, 0.95)
    fg.set_corner_radius_all(7)
    xp_bar.add_theme_stylebox_override("background", bg)
    xp_bar.add_theme_stylebox_override("fill", fg)
    lvh.add_child(xp_bar)
    var row2 := HBoxContainer.new()
    row2.add_theme_constant_override("separation", 8)
    col.add_child(row2)
    l_stars = pill(row2, Color(1.0, 0.6, 0.2), "icon_star")
    l_visitors = pill(row2, Color(0.4, 0.6, 0.95), "icon_visitor")
    # quête
    quest_card = PanelContainer.new()
    quest_card.add_theme_stylebox_override("panel", paper_box())
    quest_card.custom_minimum_size.x = 0
    col.add_child(quest_card)
    var qh := HBoxContainer.new()
    qh.add_theme_constant_override("separation", 10)
    quest_card.add_child(qh)
    var face := TextureRect.new()
    face.custom_minimum_size = Vector2(72, 72)
    face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    face.texture = Art.texture("mei")
    if face.texture == null:
        var fc := ColorRect.new()
        fc.custom_minimum_size = Vector2(64, 64)
        fc.color = Color(0.95, 0.7, 0.45)
        qh.add_child(fc)
    else:
        qh.add_child(face)
    var qv := VBoxContainer.new()
    qv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    qv.add_theme_constant_override("separation", 2)
    qh.add_child(qv)
    q_text = label("", 19)
    q_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    qv.add_child(q_text)
    q_prog = label("", 18, MUTED)
    qv.add_child(q_prog)
    q_btn = button("Récompense", claim_quest, Color(0.95, 0.62, 0.2))
    q_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    qh.add_child(q_btn)
    var spacer := Control.new()
    spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
    spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
    col.add_child(spacer)
    # bulle d'aide du mode en cours
    hint_panel = PanelContainer.new()
    var hsb := card_box(Color(0.2, 0.15, 0.1, 0.85), 14)
    hsb.border_color = GOLD
    hint_panel.add_theme_stylebox_override("panel", hsb)
    hint_panel.visible = false
    col.add_child(hint_panel)
    var hh := HBoxContainer.new()
    hint_panel.add_child(hh)
    hint = label("", 19, CREAM)
    hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    hh.add_child(hint)
    hh.add_child(button("Terminé", func(): set_mode("play"), Color(0.85, 0.35, 0.3)))
    # tiroir de construction
    drawer = PanelContainer.new()
    drawer.add_theme_stylebox_override("panel", paper_box())
    drawer.visible = false
    col.add_child(drawer)
    var dv := VBoxContainer.new()
    drawer.add_child(dv)
    drawer_tabs = HBoxContainer.new()
    drawer_tabs.add_theme_constant_override("separation", 6)
    dv.add_child(drawer_tabs)
    var sc := ScrollContainer.new()
    sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    sc.custom_minimum_size.y = 196
    dv.add_child(sc)
    drawer_list = HBoxContainer.new()
    drawer_list.add_theme_constant_override("separation", 8)
    sc.add_child(drawer_list)
    # barre du bas
    bottom = HBoxContainer.new()
    bottom.add_theme_constant_override("separation", 8)
    col.add_child(bottom)
    for pair in [["Construire", func(): set_mode("build")], ["Agrandir", func(): set_mode("expand")], ["Déplacer", func(): set_mode("move")], ["Vendre", func(): set_mode("sell")], ["Zoo", open_zoo_sheet]]:
        var bb := button(pair[0], pair[1], GREEN if pair[0] == "Construire" else WOOD)
        bb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        bb.custom_minimum_size.y = 70
        bb.add_theme_font_size_override("font_size", 19 if pair[0] != "Construire" else 21)
        bb.clip_text = true
        bottom.add_child(bb)
    # toast
    toast_panel = PanelContainer.new()
    toast_panel.add_theme_stylebox_override("panel", card_box(Color(0.2, 0.15, 0.1, 0.92), 14))
    toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    toast_panel.set_anchors_preset(Control.PRESET_CENTER)
    toast_panel.modulate.a = 0.0
    add_child(toast_panel)
    toast_label = label("", 21, CREAM)
    toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    toast_label.custom_minimum_size.x = 440
    toast_panel.add_child(toast_label)


func set_mode(m: String) -> void:
    mode = m
    moving_id = -1
    world.ghost_item = ""
    world.ghost_cell = Vector2i(-1, -1)
    world.show_parcels = m == "expand"
    drawer.visible = m == "build" or m == "adopt"
    bottom.visible = m == "play"
    quest_card.visible = m == "play"
    match m:
        "build", "adopt":
            render_drawer()
            set_hint("Choisis un objet, puis touche la carte.")
        "move":
            set_hint("Touche un objet à déplacer.")
        "sell":
            set_hint("Touche un objet ou une allée à retirer.")
        "expand":
            set_hint("Touche une parcelle dorée pour l'acheter.")
        _:
            hint_panel.visible = false
    refresh()


func set_hint(t: String) -> void:
    hint.text = t
    hint_panel.visible = true


func render_drawer() -> void:
    for c in drawer_tabs.get_children():
        c.queue_free()
    for c in drawer_list.get_children():
        c.queue_free()
    for cat in Data.CATEGORIES:
        var id: String = cat["id"]
        var tb := button(cat["name"], func():
            drawer_cat = id
            mode = "adopt" if id == "animal" else "build"
            world.ghost_item = ""
            render_drawer(), GREEN if drawer_cat == id else Color(0.72, 0.6, 0.45))
        tb.add_theme_font_size_override("font_size", 17)
        tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        drawer_tabs.add_child(tb)
    if drawer_cat == "animal":
        for sp in Data.SPECIES:
            var d: Dictionary = Data.SPECIES[sp]
            drawer_list.add_child(item_card(sp, d["name"], d["cost"], d["level"], true, Data.BIOMES[d["biome"]]["name"]))
    else:
        for key in Data.ITEMS:
            var it: Dictionary = Data.ITEMS[key]
            if it["kind"] != drawer_cat:
                continue
            drawer_list.add_child(item_card(key, it["name"], it["cost"], it["level"], false, ""))


func item_card(key: String, title: String, cost: int, level: int, animal: bool, sub: String) -> Control:
    var b := Button.new()
    b.custom_minimum_size = Vector2(150, 186)
    var selected := (world.ghost_item == key) or (mode == "adopt" and adopt_sp == key)
    var sb := card_box(Color(1, 0.98, 0.92) if not selected else Color(0.85, 0.96, 0.8), 16)
    if selected:
        sb.border_color = GREEN
        sb.set_border_width_all(5)
    for st in ["normal", "hover", "pressed", "disabled"]:
        b.add_theme_stylebox_override(st, sb)
    var locked: bool = S["level"] < level
    var v := VBoxContainer.new()
    v.set_anchors_preset(Control.PRESET_FULL_RECT)
    v.offset_left = 6
    v.offset_right = -6
    v.offset_top = 6
    v.offset_bottom = -6
    v.mouse_filter = Control.MOUSE_FILTER_IGNORE
    v.add_theme_constant_override("separation", 0)
    b.add_child(v)
    var ic := Icon.new()
    ic.key = key
    ic.animal = animal
    ic.locked = locked
    ic.custom_minimum_size = Vector2(130, 96)
    ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
    v.add_child(ic)
    var n := label(title, 16)
    n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    n.mouse_filter = Control.MOUSE_FILTER_IGNORE
    v.add_child(n)
    var p := label(("Niveau %d" % level) if locked else ("%d pièces" % cost), 16, Color(0.8, 0.3, 0.2) if locked else Color(0.62, 0.45, 0.05))
    p.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    p.mouse_filter = Control.MOUSE_FILTER_IGNORE
    v.add_child(p)
    b.gui_input.connect(func(ev: InputEvent): card_drag(ev, key, animal, locked, title))
    b.pressed.connect(func():
        if Time.get_ticks_msec() / 1000.0 - drag_done_t < 0.3:
            return
        if locked:
            sfx.play("error")
            toast("Débloqué au niveau %d." % level)
            return
        sfx.play("tap")
        if animal:
            mode = "adopt"
            adopt_sp = key
            set_hint("Touche un enclos « %s » pour accueillir : %s." % [sub, low(title)])
        else:
            mode = "build"
            world.ghost_item = key
            world.ghost_cell = Vector2i(-1, -1)
            set_hint("Glisse le doigt pour tracer l'allée." if key == "path" else "Touche la carte pour poser : %s (ou tire la vignette vers le haut jusqu'à sa place)." % low(title))
        render_drawer())
    return b


# ---------- glisser une carte du tiroir jusqu'à la carte du zoo ----------

func card_drag(ev: InputEvent, key: String, animal: bool, locked: bool, title: String) -> void:
    if key == "path" or locked:
        return
    if ev is InputEventMouseMotion and (ev.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
        if drag_key == "" and ev.position.y < -24.0:
            drag_key = key
            drag_animal = animal
            if animal:
                mode = "adopt"
                adopt_sp = key
                set_hint("Lâche %s sur un enclos adapté." % low(title))
            else:
                mode = "build"
                world.ghost_item = key
                set_hint("Lâche %s là où tu veux le poser." % low(title))
            sfx.play("tap")
        if drag_key != "":
            var c := drag_cell(ev.global_position)
            if not drag_animal:
                var it: Dictionary = Data.ITEMS[key]
                var cell := c - Vector2i(int(it["size"]) / 2, int(it["size"]) / 2)
                world.ghost_cell = cell
                world.ghost_ok = can_place(key, cell)
            world.queue_redraw()
    elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed and drag_key != "":
        var over_drawer := drawer != null and drawer.visible and drawer.get_global_rect().has_point(ev.global_position)
        if not over_drawer:
            on_tap(drag_cell(ev.global_position))
        drag_key = ""
        drag_done_t = Time.get_ticks_msec() / 1000.0
        render_drawer()


func drag_cell(gp: Vector2) -> Vector2i:
    # le doigt cache l'objet : on vise un peu au-dessus
    return world.cell_at(world.get_global_transform().affine_inverse() * (gp + Vector2(0, -60)))


func refresh() -> void:
    refresh_top()
    refresh_quest()


func refresh_top() -> void:
    if l_coins == null:
        return
    l_coins.text = "%d" % S["coins"]
    var lv: int = S["level"]
    l_level.text = "Niv. %d  " % lv
    var lo: int = Data.LEVELS[lv - 1]
    var hi: int = Data.LEVELS[mini(lv, Data.LEVELS.size() - 1)]
    xp_bar.max_value = maxi(1, hi - lo)
    xp_bar.value = clampi(S["xp"] - lo, 0, hi - lo) if hi > lo else xp_bar.max_value
    l_stars.text = "★".repeat(stars_cache) + "☆".repeat(5 - stars_cache)
    l_visitors.text = "%d visiteurs" % world.visitors.size()


func refresh_quest() -> void:
    if q_text == null:
        return
    var q := quest()
    if q.is_empty():
        q_text.text = "Toutes les missions de Mei sont faites. Le zoo est à toi : agrandis, décore, collectionne."
        q_prog.text = ""
        q_btn.visible = false
        return
    q_text.text = q["say"]
    var p := mini(quest_progress(q), q["n"])
    q_prog.text = "%d / %d   ·   +%d pièces, +%d XP" % [p, q["n"], q["coins"], q["xp"]]
    q_btn.visible = p >= q["n"]


func toast(t: String) -> void:
    toast_label.text = t
    toast_panel.reset_size()
    toast_panel.position = Vector2((size.x - toast_panel.size.x) / 2.0, size.y * 0.42)
    if toast_tw != null:
        toast_tw.kill()
    toast_panel.modulate.a = 1.0
    toast_tw = create_tween()
    toast_tw.tween_interval(2.2)
    toast_tw.tween_property(toast_panel, "modulate:a", 0.0, 0.4)


# ---------- fenêtres ----------

func close_sheet() -> void:
    if sheet != null:
        sheet.queue_free()
        sheet = null


func make_sheet(title: String) -> VBoxContainer:
    close_sheet()
    var dim := ColorRect.new()
    dim.color = Color(0, 0, 0, 0.45)
    dim.set_anchors_preset(Control.PRESET_FULL_RECT)
    dim.gui_input.connect(func(e):
        if e is InputEventMouseButton and e.pressed:
            close_sheet())
    add_child(dim)
    sheet = dim
    var panel := PanelContainer.new()
    panel.add_theme_stylebox_override("panel", paper_box(CREAM, 24))
    panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
    panel.offset_left = 10
    panel.offset_right = -10
    panel.offset_bottom = -12
    panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
    panel.mouse_filter = Control.MOUSE_FILTER_STOP
    dim.add_child(panel)
    var v := VBoxContainer.new()
    v.add_theme_constant_override("separation", 10)
    panel.add_child(v)
    var h := HBoxContainer.new()
    v.add_child(h)
    var tl := label(title, 30)
    tl.add_theme_font_override("font", font_title)
    tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    h.add_child(tl)
    h.add_child(button("Fermer", close_sheet, WOOD))
    return v


func open_enclosure(o: Dictionary) -> void:
    sfx.play("tap")
    var it: Dictionary = Data.ITEMS[o["item"]]
    var v := make_sheet(it["name"])
    var ap := appeal_near(o)
    v.add_child(label("Place : %d / %d   ·   Décor autour : %s" % [int(ceil(enclosure_used(o))), enclosure_cap(o), "superbe" if ap >= 12 else ("correct" if ap >= 6 else "à embellir")], 19, MUTED))
    if o["animals"].is_empty():
        v.add_child(label("Personne ici pour l'instant.", 21))
    else:
        var fact := label("Le savais-tu ? " + Data.FACTS[o["animals"][randi() % o["animals"].size()]["sp"]], 17, Color(0.35, 0.45, 0.3))
        fact.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        v.add_child(fact)
    var grid := GridContainer.new()
    grid.columns = 2
    grid.add_theme_constant_override("h_separation", 10)
    v.add_child(grid)
    for a in o["animals"]:
        var row := HBoxContainer.new()
        row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        grid.add_child(row)
        var ic := Icon.new()
        ic.key = a["sp"]
        ic.animal = true
        ic.custom_minimum_size = Vector2(70, 70)
        row.add_child(ic)
        var col := VBoxContainer.new()
        col.add_theme_constant_override("separation", 0)
        row.add_child(col)
        var nm: String = (a.get("name", "") + " · " if a.get("name", "") != "" else "") + low(Data.SPECIES[a["sp"]]["name"]) + (" (bébé)" if a.get("baby", false) else "")
        col.add_child(label(nm, 18))
        var h := happiness(o, a)
        col.add_child(label("♥".repeat(int(round(h * 5))) + "♡".repeat(5 - int(round(h * 5))), 18, Color(0.85, 0.3, 0.4)))
        col.add_child(label("Faim : " + ("rassasié" if a.get("food", 1.0) > 0.7 else ("un creux" if a.get("food", 1.0) > 0.3 else "affamé !")), 16, MUTED))
    var actions := HBoxContainer.new()
    actions.add_theme_constant_override("separation", 8)
    v.add_child(actions)
    if not o["animals"].is_empty():
        var fb := button("Nourrir", func():
            feed(o)
            open_enclosure(o))
        fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        fb.custom_minimum_size.y = 64
        actions.add_child(fb)
    v.add_child(label("Accueillir", 22))
    var sc := ScrollContainer.new()
    sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    sc.custom_minimum_size.y = 190
    v.add_child(sc)
    var list := HBoxContainer.new()
    list.add_theme_constant_override("separation", 8)
    sc.add_child(list)
    for sp in Data.SPECIES:
        var d: Dictionary = Data.SPECIES[sp]
        if d["biome"] != it["biome"]:
            continue
        var card := item_card(sp, d["name"], d["cost"], d["level"], true, "")
        for c in card.pressed.get_connections():
            card.pressed.disconnect(c["callable"])
        var lv: int = d["level"]
        card.pressed.connect(func():
            if S["level"] < lv:
                sfx.play("error")
                toast("Débloqué au niveau %d." % lv)
                return
            adopt(o, sp)
            refresh()
            open_enclosure(o))
        list.add_child(card)


func open_zoo_sheet() -> void:
    var v := make_sheet("Mon zoo")
    v.add_child(label("%s   ·   %d espèces   ·   %d visiteurs" % ["★".repeat(stars_cache) + "☆".repeat(5 - stars_cache), species_count(), world.visitors.size()], 20, MUTED))
    var grid := GridContainer.new()
    grid.columns = 4
    grid.add_theme_constant_override("h_separation", 6)
    grid.add_theme_constant_override("v_separation", 6)
    v.add_child(grid)
    var tip := label(star_tip(), 18, Color(0.35, 0.45, 0.3))
    tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    v.add_child(tip)
    for sp in Data.SPECIES:
        var cb2 := Button.new()
        cb2.flat = true
        cb2.custom_minimum_size = Vector2(150, 108)
        for st in ["normal", "hover", "pressed", "focus"]:
            cb2.add_theme_stylebox_override(st, StyleBoxEmpty.new())
        var known: bool = S["album"].has(sp)
        var spk: String = sp
        cb2.pressed.connect(func():
            if known:
                popup(Data.SPECIES[spk]["name"], Data.FACTS[spk])
            else:
                toast("Pas encore accueilli : niveau %d." % Data.SPECIES[spk]["level"]))
        grid.add_child(cb2)
        var cell := VBoxContainer.new()
        cell.add_theme_constant_override("separation", 0)
        cell.set_anchors_preset(Control.PRESET_FULL_RECT)
        cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
        cb2.add_child(cell)
        var ic := Icon.new()
        ic.key = sp
        ic.animal = true
        ic.locked = not S["album"].has(sp)
        ic.custom_minimum_size = Vector2(150, 84)
        ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
        cell.add_child(ic)
        var l := label(Data.SPECIES[sp]["name"] if S["album"].has(sp) else "?", 16, INK if S["album"].has(sp) else MUTED)
        l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        cell.add_child(l)
    var opts := HBoxContainer.new()
    v.add_child(opts)
    for pair in [["music", "Musique"], ["sound", "Sons"]]:
        var key: String = pair[0]
        var cb := CheckButton.new()
        cb.text = pair[1]
        cb.button_pressed = S["settings"][key]
        cb.add_theme_color_override("font_color", INK)
        cb.add_theme_color_override("font_pressed_color", INK)
        cb.add_theme_color_override("font_hover_color", INK)
        cb.toggled.connect(func(on):
            S["settings"][key] = on
            sfx.sound_on = S["settings"]["sound"]
            if key == "music":
                sfx.set_music(on)
            save_game())
        opts.add_child(cb)
    var sp2 := Control.new()
    sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    opts.add_child(sp2)
    opts.add_child(button("Recommencer", func():
        ask("Tout recommencer ?", "Le zoo actuel sera effacé.", func():
            S = new_state()
            rebuild_index()
            world.visitors.clear()
            world.motion.clear()
            save_game()
            refresh()), Color(0.75, 0.3, 0.25)))


func ask(title: String, text: String, yes: Callable) -> void:
    var v := make_sheet(title)
    var l := label(text, 21)
    l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    v.add_child(l)
    var h := HBoxContainer.new()
    h.add_theme_constant_override("separation", 10)
    v.add_child(h)
    var no := button("Annuler", close_sheet, WOOD)
    no.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    h.add_child(no)
    var ok := button("Oui", func():
        close_sheet()
        yes.call())
    ok.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    h.add_child(ok)


func popup(title: String, text: String) -> void:
    var v := make_sheet(title)
    var l := label(text, 21)
    l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    v.add_child(l)
    var ok := button("Super !", close_sheet)
    ok.custom_minimum_size.y = 64
    v.add_child(ok)


# Moment d'histoire : Mei parle, avec son portrait.
func story_popup(title: String, text: String) -> void:
    var v := make_sheet(title)
    var h := HBoxContainer.new()
    h.add_theme_constant_override("separation", 12)
    v.add_child(h)
    var face := TextureRect.new()
    face.texture = Art.texture("mei")
    face.custom_minimum_size = Vector2(120, 150)
    face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    h.add_child(face)
    var l := label("« " + text + " »", 20)
    l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    h.add_child(l)
    var ok := button("Continuer", close_sheet)
    ok.custom_minimum_size.y = 64
    v.add_child(ok)
    sfx.play("quest")


func level_up(lv: int) -> void:
    sfx.play("level")
    var news: Array = []
    for sp in Data.SPECIES:
        if Data.SPECIES[sp]["level"] == lv:
            news.append(Data.SPECIES[sp]["name"])
    for key in Data.ITEMS:
        if Data.ITEMS[key]["level"] == lv:
            news.append(Data.ITEMS[key]["name"])
    popup("Niveau %d !" % lv, ("Nouveau : " + ", ".join(news) + ".") if not news.is_empty() else "Ton zoo grandit.")
