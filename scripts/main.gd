extends Node
const World := preload("res://scripts/world.gd")
const Athlete := preload("res://scripts/athlete.gd")
const Config := preload("res://scripts/config.gd")
const Updater := preload("res://scripts/updater.gd")
const Sfx := preload("res://scripts/sfx.gd")
const V := preload("res://scripts/version.gd")
const SPOT := Vector3(0, 0.11, 11)
const COLORS := [["Amarelo", Color("e8b81c")], ["Azul", Color("1747a6")], ["Vermelho", Color("b32018")],
	["Branco", Color("e8eaee")], ["Verde", Color("0f7a3c")], ["Preto", Color("15171c")]]
const YELLOW := Color("ffd21f")

var cfg := Config.new()
var world := World.new()
var keeper := Athlete.new()
var kicker := Athlete.new()
var ball := MeshInstance3D.new()
var cam := Camera3D.new()
var up := Updater.new()
var sfx := Sfx.new()
var ui := CanvasLayer.new()
var root := Control.new()

var state := "menu"
var mode := "shootout"
var me: Array = []
var cpu: Array = []
var cpu_turn := false
var swipe: PackedVector2Array = []
var swipe_t := 0.0
var shot := {}
var t := 0.0
var wind := 0.0
var score_label: Label
var msg_label: Label
var hint_label: Label
var upd_label: Label
var upd_button: Button
var intro_t := 0.0
var aim := Vector3(2.4, 1.6, 0)
var aim_power := 0.7
var aim_curve := 0.0
var aim_chip := false
var guide := MeshInstance3D.new()
var guide_mesh := ImmediateMesh.new()
var aim_box: Control
var pause_box: Control
var scroller: ScrollContainer

func _ready() -> void:
	cfg.load_file()
	add_child(world); add_child(keeper); add_child(kicker); add_child(cam); add_child(up); add_child(sfx)
	var s := SphereMesh.new(); s.radius = 0.11; s.height = 0.22; s.radial_segments = 48; s.rings = 24
	var bm := ShaderMaterial.new(); bm.shader = load("res://shaders/ball.gdshader")
	ball.mesh = s; ball.material_override = bm; add_child(ball)
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; gm.vertex_color_use_as_albedo = true
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; gm.no_depth_test = true
	gm.cull_mode = BaseMaterial3D.CULL_DISABLED
	guide.mesh = guide_mesh; guide.material_override = gm; add_child(guide)
	add_child(ui); ui.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _theme()
	up.status.connect(_on_update_status)
	get_viewport().size_changed.connect(_on_resize)
	apply_settings(); reset_kick()
	var args := OS.get_cmdline_user_args()
	if args.has("--shots"): _shots(); return
	if args.has("--selftest"): _selftest(); return
	show_intro()

# ---------- aparência ----------
func _style(bg: Color, radius := 28) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = bg
	s.set_corner_radius_all(radius); s.set_content_margin_all(22)
	return s

func _theme() -> Theme:
	var th := Theme.new(); th.default_font_size = 40
	for type in ["Button", "OptionButton", "CheckButton"]:
		th.set_stylebox("normal", type, _style(Color(0.06,0.13,0.34,0.92)))
		th.set_stylebox("hover", type, _style(Color(0.09,0.18,0.44,0.95)))
		th.set_stylebox("pressed", type, _style(Color(0.13,0.26,0.6,1)))
		th.set_stylebox("focus", type, StyleBoxEmpty.new())
	th.set_stylebox("panel", "PanelContainer", _style(Color(0.035,0.07,0.17,0.95), 40))
	th.set_stylebox("normal", "LineEdit", _style(Color(0.1,0.14,0.26,1), 18))
	return th

func _label(text: String, size := 40, color := Color.WHITE) -> Label:
	var l := Label.new(); l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0,0,0,0.7))
	l.add_theme_constant_override("outline_size", size / 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _button(text: String, cb: Callable) -> Button:
	var b := Button.new(); b.text = text; b.custom_minimum_size = Vector2(0, 110)
	b.pressed.connect(cb); return b

func _clear() -> void:
	for c in root.get_children(): c.queue_free()
	aim_box = null; pause_box = null; scroller = null; guide_mesh.clear_surfaces()
	score_label = null; msg_label = null; hint_label = null; upd_label = null; upd_button = null

func _panel(width := 820.0) -> VBoxContainer:
	var cc := CenterContainer.new(); root.add_child(cc); cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var p := PanelContainer.new(); cc.add_child(p)
	var v := VBoxContainer.new(); v.custom_minimum_size.x = width
	v.add_theme_constant_override("separation", 20); p.add_child(v)
	return v

func _anchored(node: Control, preset: int, top: float, bottom: float) -> void:
	root.add_child(node); node.set_anchors_and_offsets_preset(preset)
	node.offset_top = top; node.offset_bottom = bottom

# ---------- navegação ----------
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST: _back()

## botão/gesto "voltar" do Android: fecha o que está aberto e volta uma tela
func _back() -> void:
	for o in root.find_children("*", "OptionButton", true, false):
		if o.get_popup().visible: o.get_popup().hide(); return
	if pause_box: _close_pause(); return
	match state:
		"intro", "settings", "update", "over": show_menu()
		"menu": _ask("Sair do jogo?", "Sair", func(): get_tree().quit())
		_: _ask("Sair da partida?", "Ir para o menu", show_menu)

func _ask(question: String, yes: String, action: Callable) -> void:
	if pause_box: return
	var cc := CenterContainer.new(); pause_box = cc; root.add_child(cc)
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); cc.mouse_filter = Control.MOUSE_FILTER_STOP
	cc.draw.connect(func(): cc.draw_rect(Rect2(Vector2.ZERO, cc.size), Color(0,0,0,0.65)))
	var p := PanelContainer.new(); cc.add_child(p)
	var v := VBoxContainer.new(); v.custom_minimum_size.x = 640
	v.add_theme_constant_override("separation", 20); p.add_child(v)
	v.add_child(_label(question, 52, YELLOW))
	v.add_child(_button(yes, action))
	v.add_child(_button("Cancelar", _close_pause))

func _close_pause() -> void:
	if pause_box: pause_box.queue_free(); pause_box = null

## barra fixa no topo das telas internas
func _nav_bar() -> void:
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 20)
	_anchored(h, Control.PRESET_TOP_WIDE, 24, 134)
	h.offset_left = 30; h.offset_right = -30
	var back := _button("← Voltar", _back); back.custom_minimum_size.x = 300; h.add_child(back)
	var gap := Control.new(); gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(gap)
	var home := _button("Início", show_menu); home.custom_minimum_size.x = 250; h.add_child(home)

## deixa o arrasto do dedo chegar à rolagem, mesmo começando sobre um item
func _touch_pass(node: Node) -> void:
	if node is Control and node.mouse_filter == Control.MOUSE_FILTER_STOP:
		node.mouse_filter = Control.MOUSE_FILTER_PASS
	if node is OptionButton: node.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	for c in node.get_children(): _touch_pass(c)

# ---------- configurações aplicadas ----------
func apply_settings() -> void:
	var d := cfg.d
	sfx.enabled = d.sound
	Engine.max_fps = d.fps
	var vp := get_viewport()
	vp.scaling_3d_scale = [0.6, 0.8, 1.0][d.quality]
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][d.quality]
	world.sun.shadow_enabled = d.quality > 0
	world.blades.visible = d.quality == 2
	world.rain.emitting = d.rain
	DisplayServer.screen_set_orientation([DisplayServer.SCREEN_SENSOR,
		DisplayServer.SCREEN_PORTRAIT, DisplayServer.SCREEN_LANDSCAPE][d.orientation])
	_dress()
	_frame_camera()

func _dress() -> void:
	var mine: Color = COLORS[cfg.d.home_color][1]
	var theirs: Color = COLORS[cfg.d.away_color][1]
	var shooter := theirs if cpu_turn else mine
	var gk := Color("18a558") if cpu_turn else Color("f26a0f")
	kicker.dress(shooter, Color(0.9,0.9,0.92) if shooter.v < 0.8 else Color(0.05,0.07,0.15), shooter, false, Color(0.55,0.33,0.22), 9 if cpu_turn else 10)
	keeper.dress(gk, Color(0.04,0.04,0.05), gk, true, Color(0.42,0.24,0.15), 1)

func _frame_camera() -> void:
	var size := get_viewport().get_visible_rect().size
	if size.y > size.x:
		cam.keep_aspect = Camera3D.KEEP_WIDTH; cam.fov = 31.0
		cam.position = Vector3(0, 2.25, 18.4); cam.look_at(Vector3(0, 0.75, 4.0))
	else:
		cam.keep_aspect = Camera3D.KEEP_HEIGHT; cam.fov = 29.0
		cam.position = Vector3(0, 2.3, 18.2); cam.look_at(Vector3(0, 0.85, 3.0))

# ---------- telas ----------
func show_intro() -> void:
	_clear(); state = "intro"; intro_t = 0.0
	var title := _label("PÊNALTI PRO", 130, YELLOW)
	_anchored(title, Control.PRESET_TOP_WIDE, 170, 340)
	var skip := _label("Toque para pular", 34)
	_anchored(skip, Control.PRESET_BOTTOM_WIDE, -130, -60)

func show_menu() -> void:
	_clear(); state = "menu"; cpu_turn = false; reset_kick(); _frame_camera()
	var v := _panel(720)
	v.add_child(_label("PÊNALTI PRO", 90, YELLOW))
	v.add_child(_button("Disputa de pênaltis", start.bind("shootout")))
	v.add_child(_button("Treino", start.bind("training")))
	v.add_child(_button("Configurações", show_settings))
	v.add_child(_button("Atualizar o app", show_update))
	v.add_child(_label("Versão " + V.NAME, 28, Color(0.7,0.75,0.85)))

func _option(v: VBoxContainer, title: String, key: String, names: Array, values: Array) -> void:
	var h := HBoxContainer.new(); v.add_child(h)
	var l := _label(title, 36); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT; h.add_child(l)
	var o := OptionButton.new(); o.custom_minimum_size = Vector2(380, 90); h.add_child(o)
	for n in names: o.add_item(n)
	o.selected = maxi(values.find(cfg.d[key]), 0)
	o.get_popup().add_theme_font_size_override("font_size", 40)
	o.item_selected.connect(func(i): cfg.d[key] = values[i]; cfg.save_file(); apply_settings())

func _name_field(v: VBoxContainer, title: String, key: String) -> void:
	v.add_child(_label(title, 32))
	var e := LineEdit.new(); e.text = cfg.d[key]; e.max_length = 18; v.add_child(e)
	e.text_changed.connect(func(s): cfg.d[key] = s; cfg.save_file())

func show_settings() -> void:
	_clear(); state = "settings"
	var sc := ScrollContainer.new(); root.add_child(sc); sc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sc.offset_left = 30; sc.offset_right = -30; sc.offset_top = 160; sc.offset_bottom = -30
	scroller = sc; sc.scroll_deadzone = 24
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var p := PanelContainer.new(); p.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sc.add_child(p)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 16); p.add_child(v)
	v.add_child(_label("Configurações", 56, YELLOW))
	var yes := ["Desligado","Ligado"]; var b := [false,true]
	var cn: Array = COLORS.map(func(c): return c[0]); var ci: Array = range(COLORS.size())
	_option(v, "Goleiro", "difficulty", ["Fácil","Médio","Difícil"], [0,1,2])
	_option(v, "Cobranças", "kicks", ["3","5","10"], [3,5,10])
	_option(v, "Morte súbita", "sudden", yes, b)
	_option(v, "Vento", "wind", yes, b)
	_option(v, "Chuva", "rain", yes, b)
	_option(v, "Controle", "control", ["Mira com seta","Deslize"], [0,1])
	_option(v, "Sensibilidade", "sensitivity", ["Baixa","Normal","Alta"], [0.8,1.0,1.25])
	_option(v, "Chute", "chip", ["Normal","Cavadinha"], b)
	_option(v, "Guia de mira", "aim_help", ["Curta","Completa"], b)
	_option(v, "Tela", "orientation", ["Automática","Retrato","Paisagem"], [0,1,2])
	_option(v, "Gráficos", "quality", ["Leve","Médio","Alto"], [0,1,2])
	_option(v, "Quadros por segundo", "fps", ["30","60","120"], [30,60,120])
	_option(v, "Som", "sound", yes, b)
	_option(v, "Vibração", "vibration", yes, b)
	_option(v, "Sua cor", "home_color", cn, ci)
	_option(v, "Cor do rival", "away_color", cn, ci)
	_name_field(v, "Nome do seu time", "home")
	_name_field(v, "Nome do rival", "away")
	v.add_child(_button("Voltar", show_menu))
	_touch_pass(p); _nav_bar()

func show_update() -> void:
	_clear(); state = "update"
	var v := _panel()
	v.add_child(_label("Atualização", 56, YELLOW))
	upd_label = _label("Versão instalada: " + V.NAME, 36); v.add_child(upd_label)
	upd_button = _button("Atualizar agora", up.install); upd_button.visible = false; v.add_child(upd_button)
	v.add_child(_button("Verificar agora", up.check))
	_nav_bar()

func _on_update_status(text: String, has_update: bool) -> void:
	if upd_label: upd_label.text = text
	if upd_button: upd_button.visible = has_update or up.busy

# ---------- partida ----------
func start(m: String) -> void:
	mode = m; me.clear(); cpu.clear(); cpu_turn = false
	_clear(); _hud(); reset_kick(); sfx.play("whistle")

func _hud() -> void:
	score_label = _label("", 40); _anchored(score_label, Control.PRESET_TOP_WIDE, 70, 250)
	msg_label = _label("", 110, YELLOW); _anchored(msg_label, Control.PRESET_TOP_WIDE, 300, 450)
	hint_label = _label("Deslize em direção ao gol. Rápido = forte. Arco = curva.", 30)
	_anchored(hint_label, Control.PRESET_BOTTOM_WIDE, -170, -40)
	var b := _button("← Menu", _back); root.add_child(b); b.position = Vector2(24, 24)
	b.custom_minimum_size = Vector2(150, 80)
	_score()

func _score() -> void:
	if not score_label: return
	var dots := func(a: Array): return " ".join(a.map(func(g): return "●" if g else "✕"))
	if mode == "training":
		score_label.text = "Treino\n%d gols em %d chutes" % [me.count(true), me.size()]
	else:
		score_label.text = "%s  %d x %d  %s\n%s\n%s" % [cfg.d.home, me.count(true), cpu.count(true), cfg.d.away, dots.call(me), dots.call(cpu)]
	if cfg.d.wind: score_label.text += "\nVento %s %.1f" % ["→" if wind > 0 else "←", absf(wind*10.0)]

func reset_kick() -> void:
	state = "aim" if score_label else state
	shot = {}; t = 0.0; swipe.clear()
	ball.position = SPOT; ball.rotation = Vector3.ZERO
	wind = randf_range(-0.6, 0.6) if cfg.d.wind else 0.0
	keeper.position = Vector3(0,0,0.15); keeper.pivot.rotation = Vector3.ZERO; keeper.pivot.position = Vector3(0,1,0)
	keeper.pose("ready")
	kicker.position = Vector3(-1.05, 0, 13.0); kicker.rotation.y = PI - 0.5
	kicker.pose("idle")
	_dress()
	if msg_label: msg_label.text = ""
	_score()
	if cpu_turn and state == "aim":
		state = "wait"
		if hint_label: hint_label.text = "Cobrança do rival"
		get_tree().create_timer(1.1).timeout.connect(_cpu_kick)
	elif hint_label:
		hint_label.text = "Deslize em direção ao gol. Rápido = forte. Arco = curva."
	_aim_ui()

func _cpu_kick() -> void:
	if state != "wait": return
	if pause_box:
		get_tree().create_timer(0.5).timeout.connect(_cpu_kick); return
	var x := randf_range(1.2, 3.4) * (1 if randf() < 0.5 else -1)
	if randf() < 0.08: x *= 1.25
	kick(Vector3(x, randf_range(0.2, 2.1), 0), randf_range(0.55, 0.85), randf_range(-0.35, 0.35), false)

func _flight(target: Vector3, power: float, chip: bool) -> Dictionary:
	if power > 0.9: target.y += (power - 0.9) * 12.0
	var dur := 1.25 if chip else lerpf(0.95, 0.42, power)
	return {"target": target, "dur": dur, "arc": 1.6 if chip else 0.5 * 9.8 * dur * dur / 4.0}

# ---------- mira com seta ----------
func _on_resize() -> void:
	_frame_camera(); _aim_ui()

func _slider(box: Container, title: String, lo: float, hi: float, value: float, cb: Callable) -> void:
	var h := HBoxContainer.new(); box.add_child(h)
	var l := _label(title, 32); l.custom_minimum_size.x = 150; h.add_child(l)
	var s := HSlider.new(); s.min_value = lo; s.max_value = hi; s.step = 0.05; s.value = value
	s.custom_minimum_size = Vector2(300, 80); s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.value_changed.connect(cb); h.add_child(s)

func _aim_ui() -> void:
	if aim_box: aim_box.queue_free(); aim_box = null
	guide_mesh.clear_surfaces()
	if state != "aim" or cpu_turn or cfg.d.control != 0 or not score_label: return
	var size := get_viewport().get_visible_rect().size
	var p := PanelContainer.new(); aim_box = p; root.add_child(p)
	var v := VBoxContainer.new(); p.add_child(v)
	_slider(v, "Efeito", -1.4, 1.4, aim_curve, func(x): aim_curve = x; _draw_aim())
	_slider(v, "Força", 0.2, 1.0, aim_power, func(x): aim_power = x; _draw_aim())
	var h := HBoxContainer.new(); v.add_child(h)
	var chip := CheckButton.new(); chip.text = "Cavadinha"; chip.button_pressed = aim_chip; h.add_child(chip)
	chip.toggled.connect(func(x): aim_chip = x; _draw_aim())
	var go := _button("CHUTAR", _shoot_aim); go.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(go)
	if size.y > size.x:
		p.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		p.offset_left = 30; p.offset_right = -30; p.offset_top = -420; p.offset_bottom = -40
	else:
		p.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		p.offset_left = -690; p.offset_right = -30; p.offset_top = -400; p.offset_bottom = -30
	hint_label.text = ""
	_draw_aim()

func _shoot_aim() -> void:
	if state == "aim" and not cpu_turn: kick(aim, aim_power, aim_curve, aim_chip)

func _draw_aim() -> void:
	_draw_guide(aim, aim_power, aim_curve, aim_chip)

## seta da trajetória prevista (sem o vento, que o jogador precisa compensar)
func _draw_guide(target: Vector3, power: float, curve: float, chip: bool) -> void:
	guide_mesh.clear_surfaces()
	var f := _flight(target, power, chip)
	var path := func(s: float) -> Vector3:
		var q: Vector3 = SPOT.lerp(f.target, s)
		q.y += f.arc * 4.0 * s * (1.0 - s)
		q.x += curve * sin(PI * s)
		return q
	var last := 0.95 if cfg.d.aim_help else 0.45
	var col := YELLOW.lerp(Color("ff3b1f"), clampf((power - 0.65) / 0.35, 0.0, 1.0))
	guide_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 40
	for i in n:
		var a: Vector3 = path.call(last * i / n); var b: Vector3 = path.call(last * (i + 1) / n)
		var sa := (b - a).cross(cam.position - a).normalized()
		var wa := lerpf(0.04, 0.085, float(i) / n)
		var alpha := lerpf(0.35, 0.95, float(i) / n)
		for q in [a - sa*wa, a + sa*wa, b + sa*wa, a - sa*wa, b + sa*wa, b - sa*wa]:
			guide_mesh.surface_set_color(Color(col, alpha)); guide_mesh.surface_add_vertex(q)
	var tip: Vector3 = path.call(last)
	var dir: Vector3 = (tip - path.call(last - 0.03)).normalized()
	var side := dir.cross(cam.position - tip).normalized()
	for q in [tip + dir*0.34, tip + side*0.22, tip - side*0.22]:
		guide_mesh.surface_set_color(col); guide_mesh.surface_add_vertex(q)
	if cfg.d.aim_help:
		var c: Vector3 = f.target
		for i in 32:
			var a0 := TAU*i/32.0; var a1 := TAU*(i+1)/32.0
			var d0 := Vector3(cos(a0), sin(a0), 0); var d1 := Vector3(cos(a1), sin(a1), 0)
			for q in [c+d0*0.2, c+d0*0.27, c+d1*0.27, c+d0*0.2, c+d1*0.27, c+d1*0.2]:
				guide_mesh.surface_set_color(Color.WHITE); guide_mesh.surface_add_vertex(q)
	guide_mesh.surface_end()

func _goal_point(screen: Vector2) -> Vector3:
	var from := cam.project_ray_origin(screen); var ray := cam.project_ray_normal(screen)
	if ray.z >= -0.01: return aim
	var hit := from + ray * (-from.z / ray.z)
	return Vector3(clampf(hit.x,-4.2,4.2), clampf(hit.y,0.15,3.0), 0)

## alvo no plano do gol, força 0..1, curva em metros
func kick(target: Vector3, power: float, curve: float, chip: bool) -> void:
	var f := _flight(target, power, chip)
	target = f.target
	var err := 0.05 + maxf(power - 0.6, 0.0) * 0.55
	target.x += randf_range(-err, err); target.y = maxf(target.y + randf_range(-err, err)*0.6, 0.11)
	var dur: float = f.dur
	var arc: float = f.arc
	guide_mesh.clear_surfaces()
	if aim_box: aim_box.visible = false
	shot = {"target": target, "dur": dur, "curve": curve, "arc": arc, "power": power,
		"saved": false, "done": false, "result": "", "vel": Vector3.ZERO, "keeper": _keeper_plan(target, dur, chip)}
	state = "run"; t = 0.0
	if hint_label: hint_label.text = ""

func _keeper_plan(target: Vector3, dur: float, chip: bool) -> Dictionary:
	var lvl: int = 1 if cpu_turn else cfg.d.difficulty
	var read: bool = randf() < [0.3, 0.5, 0.72][lvl]
	if chip: read = randf() < 0.25
	var g := Vector2(target.x, target.y)
	if not read: g = Vector2(randf_range(-3.0, 3.0), randf_range(0.2, 2.0))
	var side := signf(g.x) if absf(g.x) > 0.7 else 0.0
	return {"goal": Vector2(clampf(g.x, -3.0, 3.0), clampf(g.y, 0.1, 2.2)), "side": side,
		"delay": [0.2, 0.12, 0.04][lvl], "reach": [0.34, 0.42, 0.5][lvl], "time": clampf(dur, 0.42, 0.7)}

func _path(s: float) -> Vector3:
	var p := SPOT.lerp(shot.target, s)
	p.y += shot.arc * 4.0 * s * (1.0 - s)
	p.x += shot.curve * sin(PI * s) + wind * s * s
	return p

func _move_keeper(time: float) -> void:
	var k: Dictionary = shot.keeper
	var u := clampf((time - k.delay) / k.time, 0.0, 1.0)
	if u <= 0.0: return
	var e := 1.0 - pow(1.0 - u, 2.2)
	var g: Vector2 = k.goal
	if k.side == 0.0:
		keeper.pose("dive" if g.y > 1.6 else "ready", 14)
		keeper.pivot.position = Vector3(g.x*e, 1.0 + maxf(g.y-1.6, 0.0)*e - (0.3*e if g.y < 0.8 else 0.0), 0)
		return
	keeper.pose("dive", 16)
	var high := clampf(g.y / 2.2, 0.0, 1.0)
	var ang := deg_to_rad(lerpf(88.0, 48.0, high)) * e
	var py := lerpf(0.4, 1.35, high)
	keeper.pivot.rotation.z = -k.side * ang
	keeper.pivot.position = Vector3(k.side * maxf(absf(g.x) - 1.1, 0.3) * e, lerpf(1.0, py, e) + 0.25*sin(PI*u), 0)

func _keeper_hit(p: Vector3) -> bool:
	var xf := keeper.pivot.global_transform
	var a := xf * Vector3(0, -0.45, 0); var b := xf * Vector3(0, 1.25, 0)
	var q := Geometry3D.get_closest_point_to_segment(Vector3(p.x,p.y,0), Vector3(a.x,a.y,0), Vector3(b.x,b.y,0))
	return Vector2(p.x-q.x, p.y-q.y).length() < shot.keeper.reach

func _frame_hit(p: Vector3) -> bool:
	var post := absf(absf(p.x) - 3.72) < 0.17 and p.y < 2.62
	var bar := absf(p.y - 2.5) < 0.17 and absf(p.x) < 3.85
	return post or bar

func _finish(result: String, goal: bool) -> void:
	shot.done = true; shot.result = result
	if cpu_turn: cpu.append(goal)
	else: me.append(goal)
	if msg_label: msg_label.text = result
	sfx.play("goal" if goal else ("post" if result == "NA TRAVE!" else "save"))
	if cfg.d.vibration: Input.vibrate_handheld(220 if goal else 80)
	_score()

func winner() -> int:
	var n: int = cfg.d.kicks
	var a := me.count(true); var b := cpu.count(true)
	if me.size() <= n and cpu.size() <= n:
		if a > b + (n - cpu.size()): return 1
		if b > a + (n - me.size()): return -1
		if me.size() == n and cpu.size() == n:
			if a != b: return signi(a - b)
			return 2 if not cfg.d.sudden else 0
		return 0
	if me.size() == cpu.size() and a != b: return signi(a - b)
	return 0

func _next() -> void:
	if state != "result": return
	if mode == "shootout":
		var w := winner()
		if w != 0:
			state = "over"; _clear()
			var v := _panel(760)
			v.add_child(_label({1:"VITÓRIA!", -1:"DERROTA", 2:"EMPATE"}[w], 90, YELLOW))
			v.add_child(_label("%s %d x %d %s" % [cfg.d.home, me.count(true), cpu.count(true), cfg.d.away], 44))
			v.add_child(_button("Jogar de novo", start.bind("shootout")))
			v.add_child(_button("Menu", show_menu))
			return
		cpu_turn = not cpu_turn
	state = "aim"; reset_kick()

func _process(dt: float) -> void:
	if pause_box: return
	if state == "intro":
		intro_t += dt
		var k := smoothstep(0.0, 1.0, minf(intro_t / 4.0, 1.0))
		cam.position = Vector3(lerpf(7.0, 0.0, k), lerpf(0.6, 2.25, k), lerpf(13.0, 18.4, k))
		cam.look_at(Vector3(0, lerpf(0.6, 0.55, k), lerpf(9.0, 4.0, k)))
		if intro_t > 4.4: show_menu()
		return
	if shot.is_empty(): return
	t += dt
	if state == "run":
		var u := t / 0.75
		var mark := SPOT + Vector3(-0.28, -0.11, 0.55)
		kicker.position = Vector3(-1.05, 0, 13.0).lerp(mark, minf(u, 1.0))
		kicker.pose("run_a" if int(u*4.0) % 2 == 0 else "run_b", 16)
		if u > 0.75: kicker.pose("back", 18)
		if u >= 1.0:
			state = "fly"; t = 0.0; kicker.pose("kick", 28); sfx.play("kick")
		return
	_move_keeper(t)
	if state == "fly":
		var s: float = t / shot.dur
		var p := _path(minf(s, 1.0))
		ball.position = p; ball.rotate_x(-dt * 22.0); ball.rotate_y(dt * shot.curve * 9.0)
		if not shot.saved and p.z < 0.75 and p.z > 0.0 and _keeper_hit(p):
			shot.saved = true
			shot.vel = Vector3(signf(p.x - keeper.pivot.global_position.x)*3.0, 2.0, 5.0)
			_finish("DEFENDEU!", false); state = "result"; t = 0.0
		elif s >= 1.0:
			var inside := absf(p.x) < 3.55 and p.y < 2.33
			if _frame_hit(p):
				shot.vel = Vector3(p.x*0.8, 1.5, 6.0); _finish("NA TRAVE!", false)
			elif inside:
				shot.vel = Vector3(p.x*0.3, 0.0, -5.0); _finish("GOOOL!", true); world.shake(p)
			else:
				shot.vel = (p - _path(0.97)) / (0.03*shot.dur); _finish("PRA FORA!", false)
			state = "result"; t = 0.0
	elif state == "result":
		var v: Vector3 = shot.vel
		v.y -= 9.8 * dt
		ball.position += v * dt
		if shot.result == "GOOOL!" and ball.position.z < -1.5: v.z = 0.0; v.x *= 0.9; ball.position.z = -1.5
		if ball.position.y < 0.11: ball.position.y = 0.11; v.y = absf(v.y)*0.45; v.x *= 0.85; v.z *= 0.85
		shot.vel = v
		if t > 2.2: _next()

func _unhandled_input(e: InputEvent) -> void:
	if state == "intro" and e is InputEventMouseButton and e.pressed:
		show_menu(); return
	if state != "aim" or cpu_turn or pause_box: return
	if cfg.d.control == 0:
		var press: bool = e is InputEventMouseButton and e.pressed
		var drag: bool = e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT
		if press or drag:
			aim = _goal_point(e.position); _draw_aim()
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			swipe = PackedVector2Array([e.position]); swipe_t = Time.get_ticks_msec()
		elif swipe.size() > 1:
			_release(e.position)
	elif e is InputEventMouseMotion and not swipe.is_empty():
		swipe.append(e.position)
		var s := _swipe_shot(e.position)
		if not s.is_empty(): _draw_guide(s.target, s.power, s.curve, cfg.d.chip)

func _swipe_shot(end: Vector2) -> Dictionary:
	var a := swipe[0]; var h := get_viewport().get_visible_rect().size.y
	if a.y - end.y < h * 0.06: return {}
	var secs := maxf((Time.get_ticks_msec() - swipe_t) / 1000.0, 0.05)
	var speed: float = a.distance_to(end) / h / secs * cfg.d.sensitivity
	var bend := 0.0
	var dir := (end - a).normalized()
	for p in swipe:
		var off := dir.cross(p - a)
		if absf(off) > absf(bend): bend = off
	return {"target": _goal_point(end), "power": clampf(remap(speed, 0.3, 2.6, 0.2, 1.0), 0.2, 1.0),
		"curve": clampf(-bend / h * 9.0, -1.4, 1.4)}

func _release(end: Vector2) -> void:
	var s := _swipe_shot(end)
	swipe.clear(); guide_mesh.clear_surfaces()
	if not s.is_empty(): kick(s.target, s.power, s.curve, cfg.d.chip)

# ---------- verificação e imagens ----------
func _selftest() -> void:
	mode = "shootout"; _hud()
	var tally := {}
	for i in 60:
		cpu_turn = false; state = "aim"; reset_kick()
		kick(Vector3(randf_range(-4,4), randf_range(0.2,2.7), 0), randf_range(0.3,1.0), randf_range(-1,1), i % 7 == 0)
		var guard := 0
		while not shot.done and guard < 600:
			_process(1.0/60.0); keeper._process(1.0/60.0); guard += 1
		tally[shot.result] = tally.get(shot.result, 0) + 1
	print("RESULTADOS ", tally)
	cfg.d.control = 0; cpu_turn = false; state = "aim"; reset_kick(); assert(aim_box != null)
	_shoot_aim(); assert(state == "run")
	cfg.d.kicks = 5
	me = [true,true,true]; cpu = [false,false,false]; assert(winner() == 1)
	me = [true,true,true,true,true]; cpu = [true,true,true,true,true]; assert(winner() == 0)
	await _test_navigation()
	print("SELFTEST OK")
	get_tree().quit()

func _touch(pos: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT; e.pressed = pressed; e.position = pos; e.global_position = pos
	get_viewport().push_input(e, true)

func _test_navigation() -> void:
	Input.emulate_touch_from_mouse = true
	show_menu(); show_settings()
	for i in 3: await get_tree().process_frame
	var before: String = str(cfg.d)
	# arrasta para cima começando sobre uma lista de opções
	var option: Control = scroller.find_children("*", "OptionButton", true, false)[3]
	var at := option.get_global_rect().get_center()
	_touch(at, true)
	for i in 12:
		var e := InputEventMouseMotion.new()
		e.button_mask = MOUSE_BUTTON_MASK_LEFT; e.relative = Vector2(0, -30)
		e.position = at + Vector2(0, -30 * (i + 1)); e.global_position = e.position
		get_viewport().push_input(e, true)
		await get_tree().process_frame
	_touch(at + Vector2(0, -360), false)
	print("ROLAGEM ", scroller.scroll_vertical, " opções abertas: ", option.get_popup().visible)
	assert(scroller.scroll_vertical > 100 and not option.get_popup().visible and str(cfg.d) == before)
	_back(); assert(state == "menu" and pause_box == null)
	show_update(); _back(); assert(state == "menu")
	_back(); assert(pause_box != null); _back(); assert(pause_box == null and state == "menu")
	start("shootout"); _back(); assert(pause_box != null and state == "aim"); _back(); assert(state == "aim")
	notification(NOTIFICATION_WM_GO_BACK_REQUEST); assert(pause_box != null)
	show_menu()
	print("NAVEGACAO OK")

func _save(path: String) -> void:
	for i in 4: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)

func _shots() -> void:
	var dir := OS.get_environment("SHOTS")
	var kind := OS.get_environment("KIND")
	mode = "shootout"; _hud(); state = "aim"; reset_kick()
	keeper.snap(); kicker.snap()
	cfg.d.control = 0; aim = Vector3(2.9, 2.0, 0); aim_curve = -1.0; _aim_ui()
	await _save(dir + "/" + kind + "_mira.png")
	if aim_box: aim_box.queue_free(); aim_box = null
	guide_mesh.clear_surfaces()
	me = [true, true]; cpu = [true, false]; _score()
	shot = {"target": Vector3(3.0, 2.0, 0), "dur": 0.6, "curve": -0.5, "arc": 0.4, "saved": false,
		"keeper": {"goal": Vector2(2.3, 1.4), "side": 1.0, "delay": 0.0, "reach": 0.4, "time": 0.6}}
	_move_keeper(0.55); keeper.snap()
	ball.position = _path(0.93); world.shake(ball.position)
	kicker.position = SPOT + Vector3(-0.28,-0.11,0.55); kicker.pose("kick"); kicker.snap()
	msg_label.text = ""; hint_label.text = ""; state = "shot"; shot = {}
	await _save(dir + "/" + kind + "_voo.png")
	ui.visible = false
	cam.keep_aspect = Camera3D.KEEP_HEIGHT; cam.fov = 40.0
	cam.position = Vector3(1.5, 0.55, 13.6); cam.look_at(Vector3(0.1, 0.85, 7.0))
	kicker.position = Vector3(-0.55, 0, 11.7); kicker.pose("back"); kicker.snap()
	ball.position = SPOT
	if kind == "retrato":
		cam.fov = 52.0; cam.position = Vector3(0.9, 0.7, 14.6); cam.look_at(Vector3(-0.2, 1.0, 9.0))
	await _save(dir + "/" + kind + "_close.png")
	kicker.rotation.y = 0.35; kicker.position = Vector3(0, 0, 11.6); kicker.pose("idle"); kicker.snap()
	ball.position = Vector3(0.5, 0.11, 12.0)
	cam.keep_aspect = Camera3D.KEEP_HEIGHT; cam.fov = 34.0
	cam.position = Vector3(0, 1.45, 14.9); cam.look_at(Vector3(0, 1.0, 11.6))
	await _save(dir + "/" + kind + "_jogador.png")
	ui.visible = true; show_menu(); _frame_camera()
	await _save(dir + "/" + kind + "_menu.png")
	show_settings()
	await _save(dir + "/" + kind + "_config.png")
	show_menu(); _back()
	await _save(dir + "/" + kind + "_sair.png")
	get_tree().quit()
