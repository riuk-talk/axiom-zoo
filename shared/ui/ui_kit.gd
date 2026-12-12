extends RefCounted
# Interface commune à tous les jeux : boutons et panneaux en laque rouge et or,
# icônes rondes. Chaque image manquante laisse le style dessiné du jeu.

const DIR := "res://shared/ui/assets/"
static var _cache := {}


static func tex(key: String) -> Texture2D:
    if not _cache.has(key):
        var path := DIR + key + ".png"
        _cache[key] = load(path) if ResourceLoader.exists(path) else null
    return _cache[key]


static func box(key: String, margin: float, pad_x: float, pad_y: float) -> StyleBoxTexture:
    var t := tex(key)
    if t == null:
        return null
    var sb := StyleBoxTexture.new()
    sb.texture = t
    sb.set_texture_margin_all(margin)
    sb.content_margin_left = pad_x
    sb.content_margin_right = pad_x
    sb.content_margin_top = pad_y
    sb.content_margin_bottom = pad_y
    return sb


# Boutons du thème (normal, survol, appuyé, désactivé).
static func skin_theme(th: Theme) -> void:
    var states := {"normal": "ui_button", "hover": "ui_button", "pressed": "ui_button_pressed",
        "hover_pressed": "ui_button_pressed", "disabled": "ui_button_off"}
    for st in states:
        var sb := box(states[st], 24.0, 16.0, 8.0)
        if sb != null:
            th.set_stylebox(st, "Button", sb)
    if tex("ui_button") != null:
        th.set_color("font_color", "Button", Color(1.0, 0.94, 0.8))
        th.set_color("font_hover_color", "Button", Color(1.0, 0.94, 0.8))
        th.set_color("font_pressed_color", "Button", Color(1.0, 0.85, 0.5))
        th.set_color("font_hover_pressed_color", "Button", Color(1.0, 0.85, 0.5))
        th.set_color("font_disabled_color", "Button", Color(0.85, 0.8, 0.75, 0.7))
        th.set_color("font_outline_color", "Button", Color(0.25, 0.05, 0.03))
        th.set_constant("outline_size", "Button", 4)


# Panneau des fenêtres ; null si l'image manque (le jeu garde le sien).
static func panel() -> StyleBoxTexture:
    return box("ui_panel", 28.0, 22.0, 20.0)


static func panel_or(fallback: StyleBox) -> StyleBox:
    var p := panel()
    return p if p != null else fallback


# Transforme un bouton en icône ronde (l'icône porte déjà sa pastille).
static func iconize(b: Button, key: String, side := 68.0) -> void:
    var t := tex("ic_" + key)
    if t == null:
        return
    b.text = ""
    b.icon = t
    b.expand_icon = true
    b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
    b.custom_minimum_size = Vector2(side, side)
    b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    var empty := StyleBoxEmpty.new()
    for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
        b.add_theme_stylebox_override(st, empty)
    b.add_theme_color_override("icon_pressed_color", Color(0.8, 0.7, 0.6))
