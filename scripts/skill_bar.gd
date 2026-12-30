extends Control
## Barra de habilidade de 0 a 20; a parte clara é o que cresceu desde o início.
const Kit := preload("res://scripts/kit.gd")
var value := 0.0
var start := 0.0
func _init(v: float, s: float, h := 26.0) -> void:
	value = v; start = s; custom_minimum_size = Vector2(60, h); mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL; size_flags_vertical = Control.SIZE_SHRINK_CENTER
func _draw() -> void:
	var r := size.y / 2.0
	draw_style_box(Kit.box(Color("0c1730"), int(r)), Rect2(Vector2.ZERO, size))
	if value > 0.0: draw_style_box(Kit.box(Kit.YELLOW if start <= 0.0 else Color("2ecc8f"), int(r)), Rect2(0, 0, maxf(size.x * value / 20.0, size.y), size.y))
	if start > 0.0: draw_style_box(Kit.box(Color("5470ad"), int(r)), Rect2(0, 0, maxf(size.x * start / 20.0, size.y), size.y))
