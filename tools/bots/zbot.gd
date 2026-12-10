extends SceneTree
# Robot joueur : suit les quêtes de Nina, en jeu accéléré, et note le temps de chaque étape.
var g
var n := 0
var gt := 0.0          # temps de jeu (s)
var think := 0.0
var log_lines: Array = []
var last_q := -1
var last_lv := 1
var idle := 0.0        # temps passé à attendre des pièces
var feeds_wait := 0.0
const MAX_T := 6.0 * 3600.0

func _initialize():
    DirAccess.remove_absolute(ProjectSettings.globalize_path("user://axiom_zoo_v2.json"))
    change_scene_to_file("res://games/zoo/zoo.tscn")
    Engine.time_scale = 10.0

func say(s):
    var line := "%6.1f min | %s" % [gt / 60.0, s]
    log_lines.append(line)
    print(line)

func _process(d):
    n += 1
    if n < 5:
        return false
    g = current_scene
    if g == null or not g.has_method("quest"):
        return false
    if n == 5:
        g.sfx.sound_on = false
        g.sfx.set_music(false)
    gt += d
    think += d
    if think >= 1.0:
        think = 0.0
        step()
    if gt > MAX_T or g.S["quest"] >= 26:
        say("FIN quête %d/%d niveau %d pièces %d étoiles %d espèces %d visiteurs %d" % [g.S["quest"], g.Data.QUESTS.size(), g.S["level"], g.S["coins"], g.stars_cache, g.species_count(), g.world.visitors.size()])
        quit()
    return false

func step():
    if g.S["quest"] != last_q:
        last_q = g.S["quest"]
        var q = g.quest()
        if not q.is_empty():
            say("quête %d : %s %s %d (pièces %d)" % [last_q + 1, q["type"], q["target"], q["n"], g.S["coins"]])
    if g.S["level"] != last_lv:
        last_lv = g.S["level"]
        say("  niveau %d" % last_lv)
    g.close_sheet()
    # routine : récolter, nourrir
    for o in g.S["objects"]:
        if o.has("stash") and o["stash"] >= 15:
            g.collect(o)
        if o.has("animals"):
            var hungry := false
            for a in o["animals"]:
                if a.get("food", 1.0) < 0.8:
                    hungry = true
            if hungry:
                g.feed(o)
    g.claim_quest()
    var q = g.quest()
    if q.is_empty():
        return
    match q["type"]:
        "build":
            if q["target"] == "path":
                grow_paths(8)
                return
            elif q["target"] == "deco":
                place_deco()
            else:
                place(q["target"])
        "adopt":
            adopt(q["target"])
        "feed", "collect", "level":
            improve()
        "baby":
            improve()
        "expand":
            expand()
        "species":
            new_species()
        "rating":
            improve()

func grow_paths(k):
    g.set_mode("build")
    g.world.ghost_item = "path"
    var done := 0
    var guard := 0
    while done < k and guard < 200 and g.S["coins"] > 50:
        guard += 1
        var added := false
        for y in range(28):
            for x in range(28):
                var c := Vector2i(x, y)
                if not (x % 6 == 4 or y % 5 == 0): continue
                if not g.is_owned(c) or g.is_path(c) or g.occ.has(c): continue
                var adj := false
                for d in [Vector2i(1,0), Vector2i(-1,0), Vector2i(0,1), Vector2i(0,-1)]:
                    if g.is_path(c + d): adj = true
                if adj:
                    g.on_paint(c); done += 1; added = true
                    break
            if added: break
        if not added: break
    g.set_mode("play")

func spot(item) -> Vector2i:
    var sz: int = g.Data.ITEMS[item]["size"]
    var best := Vector2i(-1, -1)
    for y in range(0, 28):
        for x in range(0, 28):
            var c := Vector2i(x, y)
            if not g.can_place(item, c): continue
            var o := {"item": item, "cell": [x, y]}
            if g.has_road(o):
                return c
    return best

func place(item) -> bool:
    var it = g.Data.ITEMS[item]
    if g.S["level"] < it["level"]: return false
    if g.S["coins"] < it["cost"]: return false
    var c := spot(item)
    if c.x < 0:
        grow_paths(6)
        c = spot(item)
        if c.x < 0:
            expand()
            return false
    var sz: int = it["size"]
    g.try_place(item, c + Vector2i(sz / 2, sz / 2))
    return true

func place_deco():
    for k in ["flowers", "tree", "bench"]:
        # près des enclos : une déco à côté du premier enclos libre
        if place_near_enclosure(k): return

func place_near_enclosure(item) -> bool:
    if g.S["coins"] < g.Data.ITEMS[item]["cost"]: return false
    for o in g.S["objects"]:
        if not o.has("animals"): continue
        if g.appeal_near(o) >= 12: continue
        for dy in range(-2, 6):
            for dx in range(-2, 6):
                var c := Vector2i(o["cell"][0] + dx, o["cell"][1] + dy)
                if g.can_place(item, c):
                    g.try_place(item, c)
                    return true
    return place(item)

func enc_for(sp):
    var biome = g.Data.SPECIES[sp]["biome"]
    for o in g.S["objects"]:
        if o.has("animals") and g.Data.ITEMS[o["item"]]["biome"] == biome:
            if g.enclosure_used(o) + g.Data.SPECIES[sp]["space"] <= g.enclosure_cap(o):
                return o
    return null

func adopt(sp):
    var d = g.Data.SPECIES[sp]
    if g.S["level"] < d["level"]:
        improve(); return
    var o = enc_for(sp)
    if o == null:
        place("enc_" + d["biome"]); return
    if g.S["coins"] >= d["cost"]:
        g.adopt(o, sp)

func new_species():
    for sp in g.Data.SPECIES:
        if g.count_species(sp) == 0 and g.S["level"] >= g.Data.SPECIES[sp]["level"]:
            adopt(sp); return
    improve()

func expand():
    for py in range(4):
        for px in range(4):
            var pc := Vector2i(px, py)
            if g.parcel_buyable(pc):
                var price = g.parcel_price()
                if g.S["coins"] >= price:
                    g.S["coins"] -= price
                    g.S["parcels"].append([pc.x, pc.y])
                    g.S["stats"]["expand"] += 1
                    g.add_xp(40)
                    say("  parcelle achetée %d" % price)
                return

func improve():
    # un peu de tout : déco près des enclos, boutique, animal en plus
    if g.count_item("shop") < 2 + g.S["level"] / 3:
        for s in ["cafe", "souvenir", "snack", "icecream"]:
            if g.S["level"] >= g.Data.ITEMS[s]["level"] and g.S["coins"] >= g.Data.ITEMS[s]["cost"] + 200:
                if place(s): return
    for k in ["gazebo", "statue", "fountain", "palm", "lamp", "flowers"]:
        if g.S["level"] >= g.Data.ITEMS[k]["level"] and g.S["coins"] >= g.Data.ITEMS[k]["cost"] + 300:
            if place_near_enclosure(k): return
    # deuxième animal de chaque espèce pour les bébés
    for sp in g.Data.SPECIES:
        if g.count_species(sp) == 1 and g.S["coins"] >= g.Data.SPECIES[sp]["cost"] + 200:
            adopt(sp); return
