extends Control
## Quadro de mira da falta: o gol de frente e ampliado, para acertar o ponto com o dedo.
const Kit := preload("res://scripts/kit.gd")
signal aimed(p: Vector3)
var aim := Vector3.ZERO
var target := Vector3.INF
var keeper_x := INF
var shade := Vector2(1, 0)      # faixa do gol escondida atrás da barreira
var blocked := false
var has_wall := false
var note := Kit.text("", 36, Color.WHITE, "bold")

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP; note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; add_child(note)
	note.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE); note.offset_top = 8; note.offset_bottom = 52
## altura do quadro para uma largura
static func height_for(w: float) -> float: return w / 8.8 * 2.95 + 34.0 + 46.0
func _k() -> float: return size.x / 8.8
func _px(x: float, y: float) -> Vector2: return Vector2(size.x / 2.0 + x * _k(), size.y - 34.0 - y * _k())

func _gui_input(e: InputEvent) -> void:
	if (e is InputEventMouseButton and e.pressed) or (e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT):
		aimed.emit(Vector3(clampf((e.position.x - size.x / 2.0) / _k(), -4.2, 4.2), clampf((size.y - 34.0 - e.position.y) / _k(), 0.15, 3.0), 0)); accept_event()

func _draw() -> void:
	draw_style_box(Kit.box(Color(Kit.BG, 0.90), 40), Rect2(Vector2.ZERO, size))
	draw_rect(Rect2(Vector2(20, size.y - 34), Vector2(size.x - 40, 14)), Color("2f7d32"))
	var a := _px(-3.66, 2.44); var b := _px(3.66, 0)
	draw_rect(Rect2(a, b - a), Color(1, 1, 1, 0.05))
	for i in range(1, 15): draw_line(Vector2(lerpf(a.x, b.x, i / 15.0), a.y), Vector2(lerpf(a.x, b.x, i / 15.0), b.y), Color(1,1,1,0.13), 2.0)
	for i in range(1, 6): draw_line(Vector2(a.x, lerpf(a.y, b.y, i / 6.0)), Vector2(b.x, lerpf(a.y, b.y, i / 6.0)), Color(1,1,1,0.13), 2.0)
	if shade.y > shade.x:
		var l := _px(clampf(shade.x, -3.66, 3.66), 2.44); var r := _px(clampf(shade.y, -3.66, 3.66), 0)
		draw_rect(Rect2(l, r - l), Color(1.0, 0.35, 0.3, 0.16))
	if keeper_x != INF:
		var c := Color("f26a0f"); var f := _px(keeper_x, 0.0)
		draw_line(f - Vector2(0, 0.55 * _k()), f - Vector2(0, 1.35 * _k()), Color(c, 0.75), 0.42 * _k()); draw_circle(f - Vector2(0, 1.68 * _k()), 0.15 * _k(), Color(c, 0.75), true, -1, true)
		draw_line(f + Vector2(-0.14, -0.5) * _k(), f - Vector2(0.16, 0) * _k(), Color(c, 0.75), 0.14 * _k()); draw_line(f + Vector2(0.14, -0.5) * _k(), f + Vector2(0.16, 0) * _k(), Color(c, 0.75), 0.14 * _k())
	draw_polyline([_px(-3.72, 0), _px(-3.72, 2.5), _px(3.72, 2.5), _px(3.72, 0)], Color.WHITE, 9.0, true)
	if target != Vector3.INF: draw_circle(_px(target.x, target.y), 0.47 * _k(), Kit.YELLOW, false, 7.0, true)
	var p := _px(aim.x, aim.y); var col := Color("ff5a4d") if blocked else Color("2ecc8f")
	draw_circle(p, 26, Color(col, 0.35), true, -1, true); draw_circle(p, 26, Color.WHITE, false, 5.0, true); draw_circle(p, 7, Color.WHITE, true, -1, true)
	note.text = "Vai bater na barreira" if blocked else ("Passa da barreira" if has_wall else ""); note.add_theme_color_override("font_color", col)
