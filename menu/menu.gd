extends Control
# Menu d'accueil : une carte par jeu déclaré dans menu/games.gd.

const Games := preload("res://menu/games.gd")
const UiKit := preload("res://shared/ui/ui_kit.gd")

var title_font: Font


func _ready() -> void:
    set_anchors_preset(Control.PRESET_FULL_RECT)
    var th := Theme.new()
    if ResourceLoader.exists("res://shared/fonts/Nunito-Bold.woff2"):
        th.default_font = load("res://shared/fonts/Nunito-Bold.woff2")
    theme = th
    title_font = load("res://shared/fonts/Alegreya-ExtraBold.woff2") if ResourceLoader.exists("res://shared/fonts/Alegreya-ExtraBold.woff2") else null
    var bg := ColorRect.new()
    bg.color = Color(0.12, 0.05, 0.04) if UiKit.panel() != null else Color(0.06, 0.11, 0.15)
    bg.set_anchors_preset(Control.PRESET_FULL_RECT)
    add_child(bg)

    var margin := MarginContainer.new()
    margin.set_anchors_preset(Control.PRESET_FULL_RECT)
    for side in ["left", "right", "top", "bottom"]:
        margin.add_theme_constant_override("margin_" + side, 28)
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
    title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.54))
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    col.add_child(title)

    var rules := Label.new()
    rules.text = "Pas d'énergie, pas de minuteur, pas de publicité. Joue autant que tu veux."
    rules.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    rules.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    rules.add_theme_font_size_override("font_size", 22)
    rules.add_theme_color_override("font_color", Color(0.66, 0.74, 0.77))
    col.add_child(rules)

    for game in Games.GAMES:
        col.add_child(make_card(game))

func make_card(game: Dictionary) -> Control:
    var b := Button.new()
    b.custom_minimum_size = Vector2(0, 190)
    b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var box: Variant = StyleBoxFlat.new()
    box.bg_color = Color(0.10, 0.24, 0.31)
    box.border_color = game["color"]
    box.set_border_width_all(4)
    box.set_corner_radius_all(22)
    var hover: Variant = box.duplicate()
    hover.bg_color = Color(0.14, 0.30, 0.38)
    var pk := UiKit.panel()
    if pk != null:
        # carte en laque ; le titre garde la couleur du jeu
        pk.content_margin_left = 0
        box = pk
        hover = pk.duplicate()
        hover.modulate_color = Color(1.25, 1.15, 1.05)
    b.add_theme_stylebox_override("normal", box)
    b.add_theme_stylebox_override("hover", hover)
    b.add_theme_stylebox_override("pressed", hover)
    b.add_theme_stylebox_override("focus", hover)

    var inner := VBoxContainer.new()
    inner.set_anchors_preset(Control.PRESET_FULL_RECT)
    inner.offset_left = 26
    inner.offset_right = -26
    inner.offset_top = 22
    inner.offset_bottom = -22
    inner.alignment = BoxContainer.ALIGNMENT_CENTER
    inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
    b.add_child(inner)
    var nm := Label.new()
    nm.text = game["title"]
    nm.add_theme_font_size_override("font_size", 36)
    if title_font:
        nm.add_theme_font_override("font", title_font)
    nm.add_theme_color_override("font_color", game["color"])
    inner.add_child(nm)
    var pitch := Label.new()
    pitch.text = game["pitch"]
    pitch.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    pitch.add_theme_font_size_override("font_size", 22)
    pitch.add_theme_color_override("font_color", Color(0.96, 0.93, 0.86))
    inner.add_child(pitch)

    var path: String = game["scene"]
    b.pressed.connect(func(): App.open_game(path))
    return b
