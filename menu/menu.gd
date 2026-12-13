extends Control
# Menu d'accueil : une carte par jeu déclaré dans menu/games.gd.

const Games := preload("res://menu/games.gd")
const UiKit := preload("res://shared/ui/ui_kit.gd")
const Garland := preload("res://games/lantern-manor/festive.gd")
const GOLD := Color("#f2c04e")

var title_font: Font


func _ready() -> void:
    set_anchors_preset(Control.PRESET_FULL_RECT)
    var th := Theme.new()
    if ResourceLoader.exists("res://shared/fonts/Nunito-Bold.woff2"):
        th.default_font = load("res://shared/fonts/Nunito-Bold.woff2")
    theme = th
    title_font = load("res://shared/fonts/Alegreya-ExtraBold.woff2") if ResourceLoader.exists("res://shared/fonts/Alegreya-ExtraBold.woff2") else null
    var bg := FestiveBg.new()
    bg.set_anchors_preset(Control.PRESET_FULL_RECT)
    add_child(bg)
    var garland := Garland.new()
    garland.set_anchors_preset(Control.PRESET_TOP_WIDE)
    garland.offset_bottom = 58
    add_child(garland)

    var margin := MarginContainer.new()
    margin.set_anchors_preset(Control.PRESET_FULL_RECT)
    for side in ["left", "right", "top", "bottom"]:
        margin.add_theme_constant_override("margin_" + side, 28 if side != "top" else 70)
    add_child(margin)

    var scroll := ScrollContainer.new()
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    margin.add_child(scroll)
    var col := VBoxContainer.new()
    col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    col.add_theme_constant_override("separation", 22)
    scroll.add_child(col)

    var title := Label.new()
    title.text = "AXIOM — Jeux"
    title.add_theme_font_size_override("font_size", 52)
    if title_font:
        title.add_theme_font_override("font", title_font)
    title.add_theme_color_override("font_color", GOLD)
    title.add_theme_color_override("font_outline_color", Color("#4a0a0a"))
    title.add_theme_constant_override("outline_size", 10)
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    col.add_child(title)

    var rules := Label.new()
    rules.text = "Pas d'énergie, pas de minuteur, pas de publicité. Joue autant que tu veux."
    rules.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    rules.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    rules.add_theme_font_size_override("font_size", 22)
    rules.add_theme_color_override("font_color", Color("#ffe3b8"))
    col.add_child(rules)

    for game in Games.GAMES:
        col.add_child(make_card(game))

func make_card(game: Dictionary) -> Control:
    var b := Button.new()
    b.custom_minimum_size = Vector2(0, 220)
    b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    # carte en laque rouge, filet d'or, liseré de la couleur du jeu
    var box := StyleBoxFlat.new()
    box.bg_color = Color("#c41f1f")
    box.border_color = GOLD
    box.set_border_width_all(3)
    box.set_corner_radius_all(22)
    box.shadow_color = Color(0, 0, 0, 0.4)
    box.shadow_size = 8
    box.shadow_offset = Vector2(0, 4)
    var hover := box.duplicate()
    hover.bg_color = Color("#e0372a")
    hover.border_color = Color("#fff0b0")
    b.add_theme_stylebox_override("normal", box)
    b.add_theme_stylebox_override("hover", hover)
    b.add_theme_stylebox_override("pressed", hover)
    b.add_theme_stylebox_override("focus", hover)

    var thumb_path: String = game.get("thumb", "")
    var has_thumb := thumb_path != "" and ResourceLoader.exists(thumb_path)
    if has_thumb:
        var disc := ThumbDisc.new()
        disc.tex = load(thumb_path)
        disc.ring = game["color"]
        disc.set_anchors_preset(Control.PRESET_CENTER_LEFT)
        disc.offset_left = 18
        disc.offset_right = 18 + 136
        disc.offset_top = -68
        disc.offset_bottom = 68
        disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
        b.add_child(disc)
    var inner := VBoxContainer.new()
    inner.set_anchors_preset(Control.PRESET_FULL_RECT)
    inner.offset_left = 26 + (150 if has_thumb else 0)
    inner.offset_right = -26
    inner.offset_top = 22
    inner.offset_bottom = -22
    inner.alignment = BoxContainer.ALIGNMENT_CENTER
    inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
    b.add_child(inner)
    var nm := Label.new()
    nm.text = game["title"]
    nm.add_theme_font_size_override("font_size", 34)
    nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    if title_font:
        nm.add_theme_font_override("font", title_font)
    nm.add_theme_color_override("font_color", game["color"].lerp(GOLD, 0.35).lightened(0.15))
    nm.add_theme_color_override("font_outline_color", Color("#3a0606"))
    nm.add_theme_constant_override("outline_size", 8)
    inner.add_child(nm)
    var pitch := Label.new()
    pitch.text = game["pitch"]
    pitch.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    pitch.add_theme_font_size_override("font_size", 20)
    pitch.add_theme_color_override("font_color", Color(0.96, 0.93, 0.86))
    inner.add_child(pitch)

    var path: String = game["scene"]
    b.pressed.connect(func(): App.open_game(path))
    return b


# Fond de fête : dégradé rouge laqué et pièces d'or en filigrane.
class FestiveBg extends Control:
    func _draw() -> void:
        var steps := 32
        for i in range(steps):
            var y0 := size.y * i / steps
            draw_rect(Rect2(0, y0, size.x, size.y / steps + 1), Color("#e0402a").lerp(Color("#a8121a"), float(i) / steps))
        # halos de lanternes
        for i in range(9):
            var q := Vector2(fmod(i * 233.0 + 60.0, size.x), fmod(i * 401.0 + 120.0, size.y))
            for k in range(6):
                draw_circle(q, 140.0 - k * 22.0, Color(1.0, 0.78, 0.3, 0.035))
        for i in range(26):
            var p := Vector2(fmod(i * 173.0, size.x), fmod(i * 311.0, size.y))
            var r := 18.0 + fmod(i * 7.0, 22.0)
            draw_arc(p, r, 0, TAU, 32, Color(1.0, 0.85, 0.4, 0.16), 3.0, true)
            draw_rect(Rect2(p - Vector2(r, r) * 0.3, Vector2(r, r) * 0.6), Color(1.0, 0.85, 0.4, 0.12), false, 2.0)


# Vignette ronde du jeu, cerclée d'or.
class ThumbDisc extends Control:
    var tex: Texture2D
    var ring := Color.WHITE
    func _draw() -> void:
        var c := size / 2.0
        var r := minf(size.x, size.y) / 2.0
        draw_circle(c, r, Color("#f2c04e"))
        draw_circle(c, r - 4, ring.darkened(0.55))
        draw_circle(c, r - 8, Color("#fff1d0"))
        if tex != null:
            var k := (r * 1.55) / maxf(tex.get_width(), tex.get_height())
            var sz := tex.get_size() * k
            draw_texture_rect(tex, Rect2(c - sz / 2.0, sz), false)
