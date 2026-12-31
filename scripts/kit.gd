extends RefCounted
## Peças visuais do menu: cores, fontes, ícones, linhas, chaves e botões.
const BG := Color("0a1224")
const CARD := Color("152447")
const LINE := Color("22345e")
const PRESS := Color("1e3263")
const MUTED := Color("a9b8da")
const YELLOW := Color("ffd21f")
const INK := Color("0b1633")
const GREEN := Color("1d9e75")

static func font(kind: String) -> Font:
	return load({"title": "res://assets/fonts/BarlowCondensed-ExtraBold.ttf", "head": "res://assets/fonts/BarlowCondensed-Bold.ttf",
		"bold": "res://assets/fonts/Barlow-SemiBold.ttf"}.get(kind, "res://assets/fonts/Barlow-Medium.ttf"))

static func box(color: Color, radius := 0, pad_x := 0, pad_y := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = color; s.set_corner_radius_all(radius)
	s.corner_detail = 10; s.content_margin_left = pad_x; s.content_margin_right = pad_x
	s.content_margin_top = pad_y; s.content_margin_bottom = pad_y
	return s

static func text(t: String, size := 46, color := Color.WHITE, kind := "body") -> Label:
	var l := Label.new(); l.text = t; l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", font(kind)); l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

## diminui a letra até o texto caber na largura; abaixo do mínimo, corta com reticências
static func fit(l: Label, smallest := 28) -> Label:
	var full := l.get_theme_font_size("font_size"); var f := l.get_theme_font("font")
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; l.clip_text = true
	l.custom_minimum_size.y = maxf(l.custom_minimum_size.y, f.get_height(full))
	l.resized.connect(func():
		var w := f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, full).x
		var fs := full if w <= l.size.x else maxi(smallest, int(full * (l.size.x - 2.0) / w))
		if fs != l.get_theme_font_size("font_size"): l.add_theme_font_size_override("font_size", fs))
	return l

static func icon(name: String, size := 62, color := Color("8fb0ff")) -> TextureRect:
	var r := TextureRect.new(); r.texture = load("res://assets/ui/%s.svg" % name)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(size, size); r.modulate = color; r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

static func skin(b: Button, normal: Color, pressed: Color, radius := 0) -> void:
	b.add_theme_stylebox_override("normal", box(normal, radius, 40, 0))
	b.add_theme_stylebox_override("hover", box(normal, radius, 40, 0))
	b.add_theme_stylebox_override("pressed", box(pressed, radius, 40, 0))
	b.add_theme_stylebox_override("hover_pressed", box(pressed, radius, 40, 0))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

## botão amarelo (ação principal) ou azul (secundária)
static func action(t: String, cb: Callable, primary := true) -> Button:
	var b := Button.new(); b.text = t; b.custom_minimum_size.y = 148
	b.add_theme_font_override("font", font("bold")); b.add_theme_font_size_override("font_size", 50)
	skin(b, YELLOW if primary else CARD, Color("e0b400") if primary else PRESS, 42)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, INK if primary else Color.WHITE)
	b.pressed.connect(cb); return b

static func icon_button(name: String, cb: Callable) -> Button:
	var b := Button.new(); b.custom_minimum_size = Vector2(128, 128)
	skin(b, CARD, PRESS, 38); b.pressed.connect(cb)
	var i := icon(name, 62, Color.WHITE); b.add_child(i); i.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	i.offset_left = -31; i.offset_right = 31; i.offset_top = -31; i.offset_bottom = 31
	return b

static func gap(h := 0.0, expand := false) -> Control:
	var c := Control.new(); c.custom_minimum_size.y = h; c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if expand: c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c

static func stack(sep := 0) -> VBoxContainer:
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", sep)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE; v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return v

## cartão com título opcional; devolve a pilha onde entram as linhas
static func group(parent: Container, title := "") -> VBoxContainer:
	var outer := stack(20); parent.add_child(outer)
	if title != "":
		var m := MarginContainer.new(); m.add_theme_constant_override("margin_left", 16)
		m.add_child(text(title, 38, MUTED, "bold")); outer.add_child(m)
	var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", box(CARD, 52)); outer.add_child(p)
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	var v := stack(0); p.add_child(v)
	return v

## linha tocável com ícone e título; o que vier depois entra à direita
static func row(parent: VBoxContainer, id: String, icon_name: String, title: String, cb: Callable) -> HBoxContainer:
	if parent.get_child_count() > 0:
		var line := ColorRect.new(); line.color = LINE; line.custom_minimum_size.y = 3
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE; parent.add_child(line)
	var b := Button.new(); b.name = id; b.custom_minimum_size.y = 156; b.mouse_filter = Control.MOUSE_FILTER_PASS
	skin(b, Color(CARD, 0.0), PRESS, 50); b.pressed.connect(cb); parent.add_child(b)
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 34); h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h); h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); h.offset_left = 44; h.offset_right = -44
	if icon_name != "": h.add_child(icon(icon_name))
	var l := text(title); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; h.add_child(l)
	return h

class Toggle extends Control:
	var on := false
	var k := 0.0
	func _init(v: bool) -> void:
		on = v; k = 1.0 if v else 0.0
		custom_minimum_size = Vector2(136, 80); mouse_filter = Control.MOUSE_FILTER_IGNORE
	func flip(v: bool) -> void:
		on = v
		create_tween().tween_method(func(x): k = x; queue_redraw(), k, 1.0 if v else 0.0, 0.16)
	func _draw() -> void:
		var c := Color("33446e").lerp(Color("1d9e75"), k); var y := size.y / 2.0
		draw_circle(Vector2(40, y), 40, c, true, -1, true); draw_circle(Vector2(96, y), 40, c, true, -1, true)
		draw_rect(Rect2(40, y - 40, 56, 80), c)
		draw_circle(Vector2(lerpf(40, 96, k), y), 32, Color.WHITE, true, -1, true)

class Dots extends Control:
	## histórico das cobranças: verde gol, vermelho perdido, vazio a cobrar
	var marks: Array = []
	var total := 5
	func _init(m: Array, n: int) -> void:
		total = n; marks = m.slice(-n) if m.size() > n else m
		custom_minimum_size = Vector2(n * 34, 40); mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		for i in total:
			var p := Vector2(17 + i * 34, size.y / 2.0)
			if i < marks.size(): draw_circle(p, 12, Color("2ecc8f") if marks[i] else Color("ff5a4d"), true, -1, true)
			else: draw_circle(p, 10, Color(1,1,1,0.4), false, 3, true)
