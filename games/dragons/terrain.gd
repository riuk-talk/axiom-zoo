extends Sprite2D
# Terrain destructible : un masque (R = matière, G = brûlé) à demi-résolution,
# peint par un shader (terre stratifiée, pierres, herbe au sommet, bords sombres).

const K := 2.0   # unités du monde par pixel du masque

var img: Image
var tex: ImageTexture
var mw := 0
var mh := 0
var world := Vector2.ZERO
var water_y := 0.0

const SHADER := """
shader_type canvas_item;
uniform vec4 c_grass : source_color;
uniform vec4 c_e1 : source_color;
uniform vec4 c_e2 : source_color;
uniform vec4 c_rock : source_color;
uniform vec2 texel;
uniform sampler2D earth_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_tex = false;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
    vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void fragment() {
    vec4 m = texture(TEXTURE, UV);
    float a = smoothstep(0.38, 0.62, m.r);
    if (a < 0.01) discard;
    vec2 wp = UV / texel;
    float n = noise(wp * 0.07) * 0.6 + noise(wp * 0.23) * 0.4;
    float strata = sin(wp.y * 0.16 + n * 5.0) * 0.5 + 0.5;
    vec3 col = mix(c_e1.rgb, c_e2.rgb, strata * 0.65 + n * 0.35);
    float st = noise(wp * 0.13 + 17.0);
    col = mix(col, c_rock.rgb * (0.8 + 0.4 * noise(wp * 1.3)), smoothstep(0.72, 0.8, st) * 0.6);
    if (use_tex) {
        // texture de sol (512 px couvrent 512 unités du monde ; le masque est à demi-résolution)
        col = texture(earth_tex, wp * 2.0 / 512.0).rgb * (0.9 + 0.2 * n);
    }
    float air = 0.0;
    for (int k = 1; k <= 7; k++) {
        float e = 1.0 - smoothstep(0.38, 0.62, texture(TEXTURE, UV - vec2(0.0, texel.y * float(k))).r);
        air = max(air, e * (1.0 - float(k) / 9.0));
    }
    float edge = 0.0;
    edge = max(edge, 1.0 - step(0.5, texture(TEXTURE, UV + vec2(texel.x * 1.5, 0.0)).r));
    edge = max(edge, 1.0 - step(0.5, texture(TEXTURE, UV - vec2(texel.x * 1.5, 0.0)).r));
    edge = max(edge, 1.0 - step(0.5, texture(TEXTURE, UV + vec2(0.0, texel.y * 1.5)).r));
    col = mix(col, col * 0.55, edge * 0.7);
    vec3 g = c_grass.rgb * (0.82 + 0.35 * noise(wp * 0.8));
    col = mix(col, g, clamp(air * 1.8, 0.0, 1.0));
    col *= mix(1.0, 0.35, m.g);
    COLOR = vec4(col, a);
}
"""


func setup(size: Vector2, water: float, theme: Dictionary, seed_v: int) -> void:
    world = size
    water_y = water
    mw = int(size.x / K)
    mh = int(size.y / K)
    img = Image.create(mw, mh, false, Image.FORMAT_RG8)
    img.fill(Color(0, 0, 0))
    generate(theme, seed_v)
    tex = ImageTexture.create_from_image(img)
    texture = tex
    centered = false
    scale = Vector2(K, K)
    texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
    var mat := ShaderMaterial.new()
    var sh := Shader.new()
    sh.code = SHADER
    mat.shader = sh
    mat.set_shader_parameter("c_grass", theme["grass"])
    mat.set_shader_parameter("c_e1", theme["e1"])
    mat.set_shader_parameter("c_e2", theme["e2"])
    mat.set_shader_parameter("c_rock", theme["rock"])
    mat.set_shader_parameter("texel", Vector2(1.0 / mw, 1.0 / mh))
    var path := "res://games/dragons/assets/ground_%s.png" % theme.get("id", "")
    if ResourceLoader.exists(path):
        mat.set_shader_parameter("earth_tex", load(path))
        mat.set_shader_parameter("use_tex", true)
    material = mat


func generate(theme: Dictionary, seed_v: int) -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = seed_v
    var wl := water_y / K
    var p1 := rng.randf() * TAU
    var p2 := rng.randf() * TAU
    var p3 := rng.randf() * TAU
    # deux ou trois îles séparées par des chenaux
    var gaps: Array = []
    var ng := rng.randi_range(1, 2)
    for i in range(ng):
        gaps.append(Vector2(mw * (i + 1) / (ng + 1.0) + rng.randf_range(-40, 40), rng.randf_range(22, 40)))
    var steps: bool = theme.get("steps", false)
    for x in range(mw):
        var fx := float(x) / mw
        var h := mh * 0.66 + sin(fx * 7.0 + p1) * 42.0 + sin(fx * 15.0 + p2) * 18.0 + sin(fx * 31.0 + p3) * 6.0
        h -= sin(fx * PI) * 45.0
        if steps:
            h = round(h / 16.0) * 16.0
        for g in gaps:
            var d: float = absf(x - g.x)
            if d < g.y:
                h = lerpf(h, wl + 30.0, smoothstep(g.y, g.y * 0.4, d))
        var edge := minf(fx, 1.0 - fx)
        if edge < 0.06:
            h = lerpf(wl + 30.0, h, smoothstep(0.0, 0.06, edge))
        var top := int(clampf(h, 40.0, mh))
        if top < mh:
            img.fill_rect(Rect2i(x, top, 1, mh - top), Color(1, 0, 0))
    # grottes
    for i in range(rng.randi_range(5, 9)):
        var c := Vector2(rng.randf_range(60, mw - 60), rng.randf_range(mh * 0.45, wl - 30))
        _ellipse(c, rng.randf_range(16, 34), rng.randf_range(10, 22), false)
    # îlots flottants
    for i in range(rng.randi_range(2, 4)):
        var c2 := Vector2(rng.randf_range(80, mw - 80), rng.randf_range(mh * 0.36, mh * 0.5))
        _ellipse(c2, rng.randf_range(30, 60), rng.randf_range(10, 16), true)
        _ellipse(c2 + Vector2(0, 10), rng.randf_range(18, 30), rng.randf_range(10, 18), true)


func _ellipse(c: Vector2, rx: float, ry: float, fill: bool) -> void:
    for y in range(int(c.y - ry), int(c.y + ry) + 1):
        if y < 0 or y >= mh:
            continue
        var dy := (y - c.y) / ry
        var w := rx * sqrt(maxf(0.0, 1.0 - dy * dy))
        var x0 := clampi(int(c.x - w), 0, mw - 1)
        var x1 := clampi(int(c.x + w), 0, mw - 1)
        if x1 >= x0:
            img.fill_rect(Rect2i(x0, y, x1 - x0 + 1, 1), Color(1, 0, 0) if fill else Color(0, 0, 0))


func solid(p: Vector2) -> bool:
    var x := int(p.x / K)
    var y := int(p.y / K)
    if x < 0 or x >= mw:
        return false
    if y < 0:
        return false
    if y >= mh:
        return true
    return img.get_pixel(x, y).r > 0.5


func body_free(p: Vector2, r := 8.0) -> bool:
    for i in range(8):
        var a := TAU * i / 8.0
        if solid(p + Vector2(cos(a), sin(a)) * r):
            return false
    return not solid(p)


func normal_at(p: Vector2) -> Vector2:
    var n := Vector2.ZERO
    for i in range(12):
        var a := TAU * i / 12.0
        var d := Vector2(cos(a), sin(a))
        if solid(p + d * 10.0):
            n -= d
    return n.normalized() if n.length() > 0.01 else Vector2.UP


func carve(c: Vector2, r: float) -> void:
    var mc := c / K
    var mr := r / K
    var rim := mr + 3.0
    for y in range(int(mc.y - rim), int(mc.y + rim) + 1):
        if y < 0 or y >= mh:
            continue
        for x in range(int(mc.x - rim), int(mc.x + rim) + 1):
            if x < 0 or x >= mw:
                continue
            var d := Vector2(x, y).distance_to(mc)
            if d <= mr:
                img.set_pixel(x, y, Color(0, 0, 0))
            elif d <= rim:
                var px := img.get_pixel(x, y)
                if px.r > 0.5:
                    img.set_pixel(x, y, Color(1, maxf(px.g, 1.0 - (d - mr) / 3.0), 0))
    tex.update(img)


func surface_y(x: float, from_y := 0.0) -> float:
    var y := from_y
    while y < world.y:
        if solid(Vector2(x, y)):
            return y
        y += 4.0
    return world.y
