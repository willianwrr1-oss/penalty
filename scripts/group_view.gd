extends Control
## Classificação de um grupo. Completa (com jogos, vitórias, derrotas e saldo; empates só em campeonatos antigos) ou resumida.
const Kit := preload("res://scripts/kit.gd")
const Cup := preload("res://scripts/cup.gd")
var cup: Cup
var g := 0
var full := true
var home := ""
var mine: Color
var rows: Array = []
var moved: Array = []      # posições ganhas (+) ou perdidas (-) na última rodada

func _init(c: Cup, group: int, whole: bool, name: String, color: Color) -> void:
	cup = c; g = group; full = whole; home = name; mine = color; mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL; custom_minimum_size = Vector2(0, 640 if full else 580)
	rows = cup.table(g); var before: Array = cup.table(g, maxi(int(cup.d.gday) - 1, 0)).map(func(t): return t.id)
	for i in 8: moved.append(before.find(rows[i].id) - i if cup.d.gday > 1 else 0)
	resized.connect(_fill)

func _head() -> float: return 84.0 if full else 66.0
func _row() -> float: return minf((size.y - _head() - 14.0) / 8.0, 112.0)

func _put(t: String, x: float, w: float, y: float, fs: int, col: Color, kind := "head", align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	var l := Kit.text(t, fs, col, kind); l.horizontal_alignment = align; l.clip_text = true; l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if align == HORIZONTAL_ALIGNMENT_LEFT: Kit.fit(l, 24 if full else 20); l.custom_minimum_size.y = 0
	add_child(l); l.size = Vector2(w, _row()); l.position = Vector2(x, y)

func _fill() -> void:
	for c in get_children(): remove_child(c); c.queue_free()
	var w := size.x; var fs := int(clampf(_row() * 0.48, 26, 46)); var cols: Array = [["P","pts"],["J","j"],["V","v"],["D","d"],["SG","sg"]] if full else [["P","pts"],["SG","sg"]]
	if full and rows.any(func(t): return t.e > 0): cols.insert(3, ["E", "e"])
	var cw := 68.0 if full else 58.0; var right := w - 18.0 - cw * cols.size()
	_put("Grupo " + Cup.LETTERS[g], 26, 260, (_head() - _row()) / 2.0, 44 if full else 38, Kit.YELLOW, "title", HORIZONTAL_ALIGNMENT_LEFT)
	for k in cols.size(): _put(cols[k][0], right + cw * k, cw, (_head() - _row()) / 2.0, 32 if full else 28, Kit.MUTED, "bold")
	for i in 8:
		var t: Dictionary = rows[i]; var y := _head() + _row() * i; var me: bool = t.id == 0
		var col := Kit.YELLOW if me else (Color.WHITE if i < 2 else Color("b9c5df"))
		_put(str(i + 1), 22, 34, y, fs, Color("2ecc8f") if i < 2 else Kit.MUTED)
		var x := 112.0 if full else 84.0
		_put(home if me else cup.name_of(t.id), x, right - x - 6.0, y, fs - (0 if full else 2), col, "bold", HORIZONTAL_ALIGNMENT_LEFT)
		for k in cols.size():
			var v: int = t.gp - t.gc if cols[k][1] == "sg" else t[cols[k][1]]
			_put(("+%d" % v) if cols[k][1] == "sg" and v > 0 else str(v), right + cw * k, cw, y, fs, col if k == 0 else Color(col, 0.75))
	queue_redraw()

func _draw() -> void:
	draw_style_box(Kit.box(Kit.CARD, 44), Rect2(Vector2.ZERO, size))
	for i in 8:
		var y := _head() + _row() * i; var id: int = rows[i].id
		if id == 0: draw_rect(Rect2(8, y + 2, size.x - 16, _row() - 4), Color(Kit.YELLOW, 0.10))
		if i < 2: draw_rect(Rect2(8, y + 5, 6, _row() - 10), Color("2ecc8f"))   # zona de classificação
		if i > 0: draw_line(Vector2(22, y), Vector2(size.x - 22, y), Color("2ecc8f", 0.7) if i == 2 else Kit.LINE, 3.0)
		var x := 88.0 if full else 64.0; var c := Rect2(x, y + _row() * 0.26, 11, _row() * 0.48)
		draw_rect(c, mine if id == 0 else Color(Cup.COLORS[id])); draw_rect(c, Color(1,1,1,0.35), false, 1.0)
		if full and moved[i] != 0:
			var p := Vector2(70, y + _row() / 2.0); var up: float = -7.0 if moved[i] > 0 else 7.0
			draw_colored_polygon([p + Vector2(-8, -up), p + Vector2(8, -up), p + Vector2(0, up)], Color("2ecc8f") if moved[i] > 0 else Color("ff6b5e"))
