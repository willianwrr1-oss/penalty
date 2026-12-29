extends Control
## Meio campo visto de cima: toque para escolher de onde sai a falta.
const Kit := preload("res://scripts/kit.gd")
signal moved(p: Vector2)
const HALF := 27.0
const DEPTH := 37.0
var point := Vector2(0, 21)

func _init(p: Vector2) -> void:
	point = nearest(p); mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(0, 420); size_flags_vertical = Control.SIZE_EXPAND_FILL; size_flags_horizontal = Control.SIZE_EXPAND_FILL
	resized.connect(queue_redraw)

## fora da área, até 35 m, e com espaço para a câmera atrás da bola
static func allowed(p: Vector2) -> bool:
	var dist := p.length()
	if absf(p.x) < 20.7 and p.y < 17.0: return false
	return p.y > 5.0 and dist <= 35.0 and absf(p.x) / dist * (dist + 11.4) <= 26.6

static func nearest(p: Vector2) -> Vector2:
	if allowed(p): return p
	var home := Vector2(signf(p.x) * minf(absf(p.x), 6.0), 21.0)
	for i in range(1, 101):
		var q := p.lerp(home, i / 100.0)
		if allowed(q): return q
	return home

func _scale() -> float: return minf(size.x / (HALF * 2.0), size.y / DEPTH)
func _px(p: Vector2) -> Vector2: return Vector2(size.x / 2.0 + p.x * _scale(), (size.y - DEPTH * _scale()) / 2.0 + (p.y + 1.6) * _scale())
func _meters(q: Vector2) -> Vector2: return Vector2((q.x - size.x / 2.0) / _scale(), (q.y - (size.y - DEPTH * _scale()) / 2.0) / _scale() - 1.6)

func _gui_input(e: InputEvent) -> void:
	if (e is InputEventMouseButton and e.pressed) or (e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT):
		point = nearest(_meters(e.position)); moved.emit(point); queue_redraw(); accept_event()

func _draw() -> void:
	var k := _scale(); var a := _px(Vector2(-HALF, -1.6)); var full := Rect2(a, Vector2(HALF * 2.0, DEPTH) * k)
	draw_style_box(Kit.box(Color("2f7d32"), 30), full)
	for i in 4: draw_rect(Rect2(_px(Vector2(-HALF, i * 9.0)), Vector2(HALF * 2.0, 4.5) * k), Color(1,1,1,0.05))
	# onde não dá para bater fica escuro
	for x in range(-27, 27):
		var from := -1
		for z in range(0, 36):
			var ok := allowed(Vector2(x + 0.5, z + 0.5))
			if not ok and from < 0: from = z
			if (ok or z == 35) and from >= 0:
				var c1 := _px(Vector2(x, from)).round(); var c2 := _px(Vector2(x + 1, z if ok else z + 1)).round()   # sem emendas entre as faixas
				draw_rect(Rect2(c1, c2 - c1), Color(0.02,0.05,0.12,0.45)); from = -1
	var white := Color(1,1,1,0.85); var w := 4.0
	draw_line(_px(Vector2(-HALF, 0)), _px(Vector2(HALF, 0)), white, w)
	draw_rect(Rect2(_px(Vector2(-20.16, 0)), Vector2(40.32, 16.5) * k), white, false, w)
	draw_rect(Rect2(_px(Vector2(-9.16, 0)), Vector2(18.32, 5.5) * k), white, false, w)
	draw_circle(_px(Vector2(0, 11)), 6, white); draw_arc(_px(Vector2(0, 11)), 9.15 * k, 0.645, PI - 0.645, 40, white, w, true)
	draw_rect(Rect2(_px(Vector2(-3.66, -1.5)), Vector2(7.32, 1.5) * k), Color(1,1,1,0.35)); draw_rect(Rect2(_px(Vector2(-3.66, -1.5)), Vector2(7.32, 1.5) * k), Color.WHITE, false, 6.0)
	var b := _px(point)
	draw_dashed_line(b, _px(Vector2.ZERO), Kit.YELLOW, 5.0, 18.0)
	draw_circle(b, 40, Color(Kit.YELLOW, 0.28), true, -1, true); draw_circle(b, 20, Color.WHITE, true, -1, true); draw_circle(b, 20, Kit.INK, false, 5.0, true)
