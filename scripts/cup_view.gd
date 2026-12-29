extends Control
## Desenha a chave: um lado de cada vez, com a final no meio.
const Kit := preload("res://scripts/kit.gd")
const Cup := preload("res://scripts/cup.gd")
var cup: Cup
var mine: Color
var tag := "EU"

func _init(c: Cup, color: Color, name: String) -> void:
	cup = c; mine = color; mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag = Cup.short(name)
	custom_minimum_size = Vector2(0, 620); size_flags_vertical = Control.SIZE_EXPAND_FILL; size_flags_horizontal = Control.SIZE_EXPAND_FILL
	resized.connect(_names)

## centro da casa do time i na fase r
func _at(r: int, i: int) -> Vector2:
	var w := size.x / 7.0; var top := 30.0; var h := size.y - 60.0
	if r == 4: return Vector2(size.x / 2.0, top + h * 0.12)
	if r == 3: return Vector2(size.x / 2.0, top + h * (0.44 if i == 0 else 0.60))
	var per := 8 >> r; var left := i < per; var k := i if left else i - per
	return Vector2(w * (r + 0.5) if left else size.x - w * (r + 0.5), top + h * (k + 0.5) / per)

func _cell(r: int) -> Vector2:
	return Vector2(size.x / 7.0 - 14.0, minf((size.y - 60.0) / 8.0 - 12.0, 74.0)) * (1.0 if r < 3 else (1.22 if r == 3 else 1.3))

func _out(r: int, i: int) -> bool:
	return r < 4 and cup.d.tree[r + 1][i >> 1] >= 0 and cup.d.tree[r + 1][i >> 1] != cup.d.tree[r][i]

## os nomes são textos comuns por cima do desenho
func _names() -> void:
	for c in get_children(): remove_child(c); c.queue_free()
	if cup.d.tree.is_empty(): return
	for r in 5:
		for i in 16 >> r:
			var id: int = cup.d.tree[r][i]
			if id < 0: continue
			var s := _cell(r); var col := Color(Kit.YELLOW if id == 0 else Color.WHITE, 0.38 if _out(r, i) else 1.0)
			var goals: Array = cup.d.scores[r][i >> 1] if r < 4 else []
			var name: String = tag if id == 0 else cup.tag_of(id)
			if goals.is_empty(): _text(name, _at(r, i) + Vector2(12, 0), Vector2(s.x - 24, s.y), int(s.y * 0.54), col, "head")
			else: # sigla à esquerda, gols à direita
				_text(name, _at(r, i) + Vector2(-s.x * 0.06, 0), Vector2(s.x * 0.62, s.y), int(minf(s.y * 0.50, s.x * 0.27)), col, "head")
				_text(str(int(goals[i % 2])), _at(r, i) + Vector2(s.x * 0.36, 0), Vector2(s.x * 0.24, s.y), int(minf(s.y * 0.58, s.x * 0.32)), Color(Kit.YELLOW, col.a), "title")
	_text("CAMPEÃO" if cup.champion() >= 0 else "FINAL", _at(4, 0) - Vector2(0, _cell(4).y * 0.5 + 28), Vector2(300, 50), 42, Kit.YELLOW, "title")
	queue_redraw()

func _text(t: String, at: Vector2, area: Vector2, fs: int, col: Color, kind: String) -> void:
	var l := Kit.text(t, fs, col, kind); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; add_child(l)
	l.size = Vector2(area.x, maxf(area.y, l.get_minimum_size().y)); l.position = at - l.size / 2.0

func _draw() -> void:
	if cup.d.tree.is_empty(): return
	var cell := _cell(0)
	for r in 3:
		for i in 16 >> r:
			var a := _at(r, i); var b := _at(r + 1, i >> 1); var way := signf(b.x - a.x)
			var done: bool = cup.d.tree[r + 1][i >> 1] == cup.d.tree[r][i]
			var col := Color(Kit.YELLOW, 0.9) if done and cup.d.tree[r][i] == 0 else (Color("5470ad") if done else Kit.LINE)
			if r == 2: # semifinal liga na final por cima ou por baixo
				draw_polyline([a + Vector2(way * cell.x / 2, 0), Vector2(a.x + way * (cell.x / 2 + 8), a.y), Vector2(a.x + way * (cell.x / 2 + 8), b.y), Vector2(b.x - way * cell.x * 0.62, b.y)], col, 4.0)
			else:
				var mid := (a.x + b.x) / 2.0
				draw_polyline([a + Vector2(way * cell.x / 2, 0), Vector2(mid, a.y), Vector2(mid, b.y), b - Vector2(way * cell.x / 2, 0)], col, 4.0)
	for r in 5:
		for i in 16 >> r:
			var id: int = cup.d.tree[r][i]; var c := _at(r, i); var s := _cell(r)
			var rect := Rect2(c - s / 2.0, s)
			var st := Kit.box(Kit.CARD if id >= 0 else Color(Kit.CARD, 0.45), 16)
			if id == 0: st.border_color = Kit.YELLOW; st.set_border_width_all(4)
			draw_style_box(st, rect)
			if id < 0: continue
			var fade := 0.38 if _out(r, i) else 1.0
			var chip := Rect2(rect.position + Vector2(11, s.y * 0.22), Vector2(12, s.y * 0.56))
			draw_rect(chip, Color(mine if id == 0 else Color(Cup.COLORS[id]), fade)); draw_rect(chip, Color(1,1,1,0.35 * fade), false, 1.0)
