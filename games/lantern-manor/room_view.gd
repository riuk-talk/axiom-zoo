extends Control
# Affiche une aile du manoir.
# Avec les illustrations (assets/room_<aile>_<k>.png, k = tâches faites de 0 à 5),
# la pièce passe d'un état au suivant en fondu, avec étincelles sur la zone restaurée,
# un léger mouvement de caméra et des poussières lumineuses.
# Sans illustration, on retombe sur le dessin vectoriel de room_art.gd.

const RoomArt := preload("res://games/lantern-manor/room_art.gd")
const Art := preload("res://games/lantern-manor/art.gd")
const Data := preload("res://games/lantern-manor/data.gd")

# Centre (en fraction de l'image) de la zone que chaque tâche restaure ; même découpage
# que art/decors/zones.json. Les tâches « lanterne » éclairent toute la pièce.
const SPOTS := {
    "h1": Vector2(0.50, 0.92), "h2": Vector2(0.50, 0.63), "h3": Vector2(0.21, 0.57), "h5": Vector2(0.50, 0.21),
    "g1": Vector2(0.50, 0.81), "g2": Vector2(0.15, 0.71), "g3": Vector2(0.50, 0.56), "g5": Vector2(0.50, 0.21),
    "b1": Vector2(0.72, 0.30), "b2": Vector2(0.72, 0.62), "b3": Vector2(0.23, 0.39), "b4": Vector2(0.50, 0.87),
    "t1": Vector2(0.31, 0.26), "t2": Vector2(0.72, 0.75), "t3": Vector2(0.80, 0.28), "t5": Vector2(0.23, 0.76),
    "c1": Vector2(0.53, 0.34), "c2": Vector2(0.50, 0.71), "c3": Vector2(0.88, 0.40), "c4": Vector2(0.50, 0.93),
    "a1": Vector2(0.53, 0.30), "a2": Vector2(0.51, 0.65), "a3": Vector2(0.14, 0.50), "a4": Vector2(0.86, 0.46),
}

var wing := "hall"
var done := {}
var flash := 0.0
var fade := 1.0          # 0 → 1 : fondu de l'état précédent vers l'état courant
var prev_tex: Texture2D = null
var t := 0.0
var motes: Array = []


func _ready() -> void:
    clip_contents = true
    resized.connect(_fit_height)
    for i in range(18):
        motes.append(Vector3(randf(), randf(), randf_range(0.3, 1.0)))


func _fit_height() -> void:
    var tex := current_texture()
    var ratio := tex.get_height() / float(tex.get_width()) if tex != null else 260.0 / 400.0
    var h := size.x * ratio
    if absf(custom_minimum_size.y - h) > 0.5:
        custom_minimum_size.y = h


func step_count() -> int:
    var n := 0
    for w in Data.WINGS:
        if w["id"] == wing:
            for tk in w["tasks"]:
                if done.has(tk["id"]):
                    n += 1
    return n


func current_texture() -> Texture2D:
    return Art.texture("room_%s_%d" % [wing, step_count()])


func set_state(w: String, d: Dictionary) -> void:
    wing = w
    done = d
    _fit_height()
    queue_redraw()


# Appelé juste après une tâche : fondu depuis l'état d'avant, étincelles sur la zone.
func play_restore(task_id: String, burst: Callable) -> void:
    var n := step_count()
    prev_tex = Art.texture("room_%s_%d" % [wing, n - 1]) if n > 0 else null
    fade = 0.0 if prev_tex != null else 1.0
    flash = 1.0
    var tw := create_tween()
    tw.tween_property(self, "fade", 1.0, 1.4).set_trans(Tween.TRANS_SINE)
    tw.parallel().tween_property(self, "flash", 0.0, 1.6)
    var spot: Vector2 = SPOTS.get(task_id, Vector2(0.5, 0.5))
    if burst.is_valid():
        burst.call(get_global_rect().position + spot * size)


func play_flash() -> void:
    play_restore("", Callable())


func _process(delta: float) -> void:
    if not is_visible_in_tree():
        return
    t += delta
    for i in range(motes.size()):
        var m: Vector3 = motes[i]
        m.y -= delta * 0.012 * m.z
        m.x += sin(t * 0.6 + i) * delta * 0.004
        if m.y < -0.02:
            m = Vector3(randf(), 1.02, randf_range(0.3, 1.0))
        motes[i] = m
    queue_redraw()


func _draw() -> void:
    var r := Rect2(Vector2.ZERO, size)
    var tex := current_texture()
    if tex == null:
        RoomArt.draw_room(self, r, wing, done, flash)
    else:
        # léger mouvement de caméra : la pièce respire
        var z := 1.04 + 0.015 * sin(t * 0.25)
        var pan := Vector2(sin(t * 0.17), cos(t * 0.13)) * size * 0.008
        var dst := Rect2(r.get_center() - r.size * z / 2.0 + pan, r.size * z)
        if prev_tex != null and fade < 1.0:
            draw_texture_rect(prev_tex, dst, false)
            draw_texture_rect(tex, dst, false, Color(1, 1, 1, fade))
        else:
            draw_texture_rect(tex, dst, false)
        if flash > 0.0:
            draw_rect(r, Color(1.0, 0.92, 0.7, flash * 0.28))
        var lit := step_count() >= 5
        for m in motes:
            var p: Vector2 = Vector2(m.x, m.y) * size
            var a: float = (0.25 + 0.35 * m.z) * (1.0 if lit else 0.6)
            var c: Color = Color(1.0, 0.85, 0.5, a) if lit else Color(0.8, 0.9, 1.0, a)
            draw_circle(p, 1.2 + 1.8 * m.z, c)
    var sb := StyleBoxFlat.new()
    sb.bg_color = Color(0, 0, 0, 0)
    sb.border_color = Color(0.62, 0.45, 0.2)
    sb.set_border_width_all(3)
    sb.set_corner_radius_all(10)
    draw_style_box(sb, r)
