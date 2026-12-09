extends Control
# Plateau de fusion 7 × 8 : dessin des cases, toucher, glisser-déposer.

signal tapped(index: int)
signal moved(from: int, to: int)

const Art := preload("res://games/lantern-manor/art.gd")
const Data := preload("res://games/lantern-manor/data.gd")
const PAD := 6.0
const GAP := 4.0

var board: Array = []
var selected := -1
var wanted := {}
var pop_index := -1
var pop_t := 1.0
var hint_index := -1      # case à toucher (tutoriel)
var highlight := {}       # cases mises en avant (objet demandé par une commande)
var clock := 0.0

var _from := -1
var _start := Vector2.ZERO
var _pos := Vector2.ZERO
var _moved := false


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_STOP
    resized.connect(_fit_height)


func _fit_height() -> void:
    var h := PAD * 2 + Data.ROWS * cell_size() + GAP * (Data.ROWS - 1)
    if absf(custom_minimum_size.y - h) > 0.5:
        custom_minimum_size.y = h


func cell_size() -> float:
    return maxf(10.0, (size.x - PAD * 2 - GAP * (Data.COLS - 1)) / Data.COLS)


func cell_rect(i: int) -> Rect2:
    var cs := cell_size()
    return Rect2(PAD + (i % Data.COLS) * (cs + GAP), PAD + (i / Data.COLS) * (cs + GAP), cs, cs)


func index_at(p: Vector2) -> int:
    for i in range(Data.N):
        if cell_rect(i).has_point(p):
            return i
    return -1


func pop(i: int) -> void:
    pop_index = i
    pop_t = 0.0


func cell_center_global(i: int) -> Vector2:
    return get_global_transform() * cell_rect(i).get_center()


func _process(delta: float) -> void:
    clock += delta
    if pop_t < 1.0:
        pop_t = minf(1.0, pop_t + delta / 0.28)
        queue_redraw()
    elif hint_index >= 0 or not highlight.is_empty():
        queue_redraw()


func _pop_scale() -> float:
    if pop_t < 0.7:
        return lerpf(0.5, 1.15, pop_t / 0.7)
    return lerpf(1.15, 1.0, (pop_t - 0.7) / 0.3)


func _draw() -> void:
    Art.round_rect(self, Rect2(Vector2.ZERO, size), 16, Color.html("#0a1b26"), Color.html("#2b5266"), 1)
    var lifting := _from >= 0 and _moved
    for i in range(Data.N):
        var r := cell_rect(i)
        var it = board[i] if i < board.size() else null
        var col := Color.html("#163646") if i % 2 == 0 else Color.html("#143241")
        if it != null and it["t"] == "g":
            col = Color.html("#2a4a3a")
        if i == selected:
            Art.round_rect(self, r, 10, Color.html("#2d5a6e"), Color.html("#f2b84b"), 2)
        else:
            Art.round_rect(self, r, 10, col)
        if it == null or (lifting and i == _from):
            continue
        var ir := r.grow(-r.size.x * 0.04)
        if i == pop_index and pop_t < 1.0:
            var k := _pop_scale()
            ir = Rect2(ir.get_center() - ir.size * k / 2.0, ir.size * k)
        if highlight.has(i) or i == hint_index:
            var pulse := 0.5 + 0.5 * sin(clock * 6.0)
            Art.round_rect_outline(self, r.grow(1), 10, Color(1.0, 0.85, 0.4, 0.5 + 0.5 * pulse), 3.0 + pulse * 2.0)
        Art.draw_item(self, ir, it)
        if wanted.has(i):
            draw_circle(r.position + Vector2(r.size.x - 8, 8), 5.5, Color.html("#0a1b26"))
            draw_circle(r.position + Vector2(r.size.x - 8, 8), 4.5, Color.html("#8fbf98"))
    if lifting and board[_from] != null:
        var s := cell_size() * 1.15
        Art.draw_item(self, Rect2(_pos - Vector2(s, s) / 2.0, Vector2(s, s)), board[_from])


func _gui_input(event: InputEvent) -> void:
    var press := false
    var release := false
    var motion := false
    if event is InputEventScreenTouch:
        if event.index != 0:
            return
        press = event.pressed
        release = not event.pressed
    elif event is InputEventScreenDrag:
        if event.index != 0:
            return
        motion = true
    elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
        press = event.pressed
        release = not event.pressed
    elif event is InputEventMouseMotion:
        motion = true
    else:
        return
    var p: Vector2 = event.position
    if press:
        var i := index_at(p)
        _from = -1
        if i >= 0 and i < board.size() and board[i] != null:
            _from = i
            _start = p
            _pos = p
            _moved = false
        elif i >= 0 and selected >= 0:
            moved.emit(selected, i)  # toucher une case vide : y déplacer l'objet sélectionné
        accept_event()
    elif motion and _from >= 0:
        _pos = p
        if not _moved and p.distance_to(_start) > 8.0:
            _moved = true
        if _moved:
            queue_redraw()
        accept_event()
    elif release and _from >= 0:
        var from := _from
        var was_moved := _moved
        _from = -1
        _moved = false
        if not was_moved:
            tapped.emit(from)
        else:
            var to := index_at(p)
            if to >= 0:
                moved.emit(from, to)
        queue_redraw()
        accept_event()
