extends SceneTree
# Robot joueur du Manoir : compte les gestes nécessaires pour finir l'histoire.
# Temps estimé = gestes × 1,2 s + lignes de dialogue × 4 s.
var g
var n := 0
var acts := 0
var lines := 0
var last_done := 0
var sells := 0
var t0 := 0

func _initialize():
    DirAccess.remove_absolute(ProjectSettings.globalize_path("user://lantern_manor_save.json"))
    change_scene_to_file("res://games/lantern-manor/lantern_manor.tscn")

func est() -> float:
    return (acts * 1.2 + lines * 4.0) / 60.0

func _process(_d):
    n += 1
    if n < 10:
        return false
    g = current_scene
    if g == null or not g.has_method("tap"):
        return false
    if n == 10:
        g.sfx.sound_on = false
    for _i in range(4):
        if not step():
            print("FIN %.0f min estimées | gestes %d | lignes %d | ventes %d | tâches %d | étoiles %d pièces %d" % [est(), acts, lines, sells, g.S["done"].size(), g.S["stars"], g.S["coins"]])
            quit()
            return false
    return false

func step() -> bool:
    if g.modal.visible:
        g.d_text.visible_ratio = 1.0
        g.next_line()
        lines += 1
        return true
    if g.S["done"].size() != last_done:
        last_done = g.S["done"].size()
        print("%5.1f min | tâche %d/%d | gestes %d | étoiles %d | pièces %d | gén %s" % [est(), last_done, g.Data.task_count(), acts, g.S["stars"], g.S["coins"], str(g.S["genLv"])])
    if g.S["done"].size() >= g.Data.task_count():
        return false
    if acts > 40000:
        print("BLOQUÉ")
        return false
    # 1. tâche faisable
    for st in g.task_state():
        if st["unlocked"] and st["next"] != null and g.S["stars"] >= st["next"]["cost"]:
            acts += 2
            g.do_task(st["next"]["id"])
            return true
    # 2. commande livrable
    for i in range(g.S["orders"].size()):
        if g.match_items(g.S["orders"][i]["items"]) != null:
            acts += 1
            g.deliver(i, Vector2.ZERO)
            return true
    # 3. améliorer un générateur
    for c in g.S["chains"]:
        var cost = g.gen_cost(c)
        if cost > 0 and g.S["coins"] >= cost + 30:
            acts += 2
            g.upgrade(c)
            return true
    # 3b. malle de la brocante quand les pièces dorment
    if g.S["coins"] >= 450:
        var free := 0
        for x in g.S["board"]:
            if x == null: free += 1
        if free > 4:
            acts += 1
            g.open_chest()
            return true
    # 4. fusionner : paire utile (niveau ≤ demandé) d'abord
    var need := {}
    for o in g.S["orders"]:
        for it in o["items"]:
            need[it["c"]] = maxi(need.get(it["c"], 0), it["lv"])
    var b: Array = g.S["board"]
    var best := []
    for i in range(b.size()):
        for j in range(i + 1, b.size()):
            if g.same(b[i], b[j]):
                var useful: bool = need.has(b[i]["c"]) and b[i]["lv"] < need[b[i]["c"]]
                var score: int = (100 if useful else 0) - b[i]["lv"]
                if best.is_empty() or score > best[0]:
                    best = [score, i, j]
    if not best.is_empty() and best[0] >= 0:
        acts += 1
        g.move(best[1], best[2])
        return true
    # 5. produire (famille demandée en priorité)
    var empty := 0
    for x in b:
        if x == null: empty += 1
    if empty > 0:
        var gens := []
        for i in range(b.size()):
            if b[i] != null and b[i]["t"] == "g":
                gens.append(i)
        var pick: int = gens[randi() % gens.size()]
        for i in gens:
            if need.has(b[i]["c"]) and randf() < 0.75:
                pick = i
                break
        acts += 1
        g.tap(pick)
        return true
    # 6. plateau plein : fusion inutile, sinon vendre le plus petit objet non demandé
    if not best.is_empty():
        acts += 1
        g.move(best[1], best[2])
        return true
    var low := -1
    for i in range(b.size()):
        if b[i] != null and b[i]["t"] == "i":
            if low < 0 or b[i]["lv"] < b[low]["lv"]:
                low = i
    g.sel = low
    acts += 2
    sells += 1
    g.sell()
    return true
