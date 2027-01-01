extends Node
const World := preload("res://scripts/world.gd")
const Athlete := preload("res://scripts/athlete.gd")
const Config := preload("res://scripts/config.gd")
const Updater := preload("res://scripts/updater.gd")
const Sfx := preload("res://scripts/sfx.gd")
const V := preload("res://scripts/version.gd")
const Kit := preload("res://scripts/kit.gd")
const Boot := preload("res://scripts/boot.gd")
const Net := preload("res://scripts/net.gd")
const Ranking := preload("res://scripts/ranking.gd")
const Wall := preload("res://scripts/wall.gd")
const Cup := preload("res://scripts/cup.gd")
const CupView := preload("res://scripts/cup_view.gd")
const Trophy := preload("res://scripts/trophy.gd")
const Challenges := preload("res://scripts/challenges.gd")
const PitchMap := preload("res://scripts/pitch_map.gd")
const LAID := 0.205         # altura do quadril do goleiro deitado de lado no gramado
const NAME_MAX := 28      # letras no nome dos times
const Trophies := preload("res://scripts/trophies.gd")
const GroupView := preload("res://scripts/group_view.gd")
const SkillBar := preload("res://scripts/skill_bar.gd")
const GoalPad := preload("res://scripts/goal_pad.gd")
const PLACES := ["Canto esquerdo","Canto direito","Cantos alternados","De frente","De longe","Ponto marcado"]
const CORNER := Vector3(18.0, 0.11, 17.4)   # canto da área, do lado de fora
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
var aim_lift := 0.55      # altura do chute de falta
var spot := SPOT          # onde a bola está parada
var heading := 0.0        # direção da bola para o gol
var wall := Wall.new()
var guide := MeshInstance3D.new()
var guide_mesh := ImmediateMesh.new()
var aim_box: Control
var pause_box: Control
var scroller: ScrollContainer
var keeper_t := 0.0
var cam_look := Vector3.ZERO
var cam_now := Vector3.ZERO
var cam_fov := 30.0
var target_ring := MeshInstance3D.new()
var target_pos := Vector3.ZERO
var hits := 0
var backdrop: ColorRect
var window: Control
var sheet: Control
var board: VBoxContainer
var wide := false
var boot := Boot.new()
var env: Environment
var rank := Ranking.new()
var points := 0        # pontos somados na partida ou série
var streak := 0
var rank_mode := "shootout"
var last_place := {"shootout": 0, "training": 0, "freekick": 0}
var cup := Cup.new()
var trophy := Trophy.new()
var deeds := Challenges.new()
var gear_tab := "ball"
var pad: GoalPad
var habits: Array = []    # últimas cobranças do jogador, que o goleiro memoriza
var group_tab := -1       # -1 mostra os oito grupos
var stats_from := ""      # "challenges" quando as estatísticas foram abertas pelos desafios
var is_day := false       # horário e tempo em uso, já sorteados quando a opção é Aleatório
var sky_now := 0
var outed := false        # goleiro já reagiu ao costume nesta cobrança
var demo := {}      # bola de demonstração da tela Rede do gol

func _ready() -> void:
	cfg.load_file(); rank.load_file(); cup.load_file(); deeds.load_file(); deeds.catch_up(cup.d.titles)
	boot.open(V.NAME)
	var test_args := OS.get_cmdline_user_args()
	if test_args.has("--shots") or test_args.has("--selftest"): boot.reset()
	world.simple_pitch = not boot.has("pitch")
	Athlete.lite = not boot.has("athletes"); Athlete.hair = boot.has("hair")
	keeper.firm = 1.0; keeper.fingers = -0.45   # goleiro com punho firme e dedos abertos
	add_child(world); add_child(keeper); add_child(kicker); add_child(wall); add_child(trophy); add_child(cam); add_child(up); add_child(sfx)
	var s := SphereMesh.new(); s.radius = 0.11; s.height = 0.22; s.radial_segments = 48; s.rings = 24
	var bm := ShaderMaterial.new(); bm.shader = load("res://shaders/ball.gdshader")
	ball.mesh = s; ball.material_override = bm; add_child(ball)
	var tm := TorusMesh.new(); tm.inner_radius = 0.40; tm.outer_radius = 0.47
	var tmat := StandardMaterial3D.new(); tmat.albedo_color = YELLOW
	tmat.emission_enabled = true; tmat.emission = YELLOW; tmat.emission_energy_multiplier = 1.4
	target_ring.mesh = tm; target_ring.material_override = tmat; target_ring.rotation.x = PI / 2
	target_ring.visible = false; add_child(target_ring)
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
	_start_up()

## abre em etapas: a tela aparece na hora e cada parte pesada entra num quadro próprio
func _start_up() -> void:
	_clear(); state = "loading"
	var bg := ColorRect.new(); bg.color = Kit.BG; root.add_child(bg); bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var cc := CenterContainer.new(); root.add_child(cc); cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var v := Kit.stack(10); cc.add_child(v)
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 26); v.add_child(h)
	h.add_child(Kit.text("PÊNALTI", 130, Color.WHITE, "title")); h.add_child(Kit.text("PRO", 130, YELLOW, "title"))
	var info := Kit.text("Carregando", 42, Kit.MUTED); info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(info)
	world.visible = false; keeper.visible = false; kicker.visible = false; ball.visible = false
	for c in world.crowd: c.visible = false
	var glow := env.glow_enabled; env.glow_enabled = false
	var msaa := get_viewport().msaa_3d; get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	await _drawn()
	var steps := [["pitch", "Preparando o gramado", func(): world.visible = true; ball.visible = true],
		["crowd", "Enchendo a arquibancada", func():
			for c in world.crowd: c.visible = true],
		["athletes", "Chamando os jogadores", func(): kicker.visible = true; keeper.visible = true; _show_hair(false)],
		["hair", "Últimos ajustes", func(): _show_hair(true)],
		["effects", "Acendendo os refletores", func(): env.glow_enabled = glow; get_viewport().msaa_3d = msaa]]
	for s in steps:
		if s[0] in ["crowd", "effects"] and not boot.has(s[0]): continue
		boot.mark(s[0]); info.text = s[1]; await _drawn()
		s[2].call(); await _drawn()
	boot.mark("menu")
	show_intro()
	# só considera a abertura bem-sucedida depois de alguns segundos rodando
	await get_tree().create_timer(9.0).timeout
	boot.mark("ok")

func _drawn() -> void:
	for i in 2: await RenderingServer.frame_post_draw

func _show_hair(on: bool) -> void:
	for a in [keeper, kicker] + wall.rows: a.show_hair(on)

# ---------- aparência ----------
func _style(bg: Color, radius := 28) -> StyleBoxFlat:
	return Kit.box(bg, radius, 32, 22)

func _theme() -> Theme:
	var th := Theme.new(); th.default_font_size = 42; th.default_font = Kit.font("body")
	for type in ["Button", "CheckButton"]:
		th.set_stylebox("normal", type, _style(Color(Kit.CARD, 0.94), 36))
		th.set_stylebox("hover", type, _style(Color(Kit.CARD, 0.94), 36))
		th.set_stylebox("pressed", type, _style(Kit.PRESS, 36))
		th.set_stylebox("focus", type, StyleBoxEmpty.new())
		th.set_font("font", type, Kit.font("bold"))
	th.set_stylebox("panel", "PanelContainer", _style(Color(Kit.BG, 0.94), 52))
	th.set_stylebox("normal", "LineEdit", _style(Kit.CARD, 30))
	th.set_stylebox("focus", "LineEdit", StyleBoxEmpty.new())
	th.set_stylebox("scroll", "VScrollBar", Kit.box(Color(1,1,1,0.05), 5, 5, 0))
	th.set_stylebox("grabber", "VScrollBar", Kit.box(Color(1,1,1,0.28), 5, 5, 0))
	th.set_stylebox("slider", "HSlider", Kit.box(Kit.LINE, 7, 0, 7))
	th.set_stylebox("grabber_area", "HSlider", Kit.box(YELLOW, 7, 0, 7))
	th.set_stylebox("grabber_area_highlight", "HSlider", Kit.box(YELLOW, 7, 0, 7))
	var g := GradientTexture2D.new(); g.width = 60; g.height = 60; g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5); g.fill_to = Vector2(1.0, 0.5)
	g.gradient = Gradient.new(); g.gradient.offsets = PackedFloat32Array([0.0, 0.93, 1.0])
	g.gradient.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1,1,1,0)])
	for n in ["grabber", "grabber_highlight"]: th.set_icon(n, "HSlider", g)
	return th

func _label(text: String, size := 40, color := Color.WHITE) -> Label:
	var l := Label.new(); l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0,0,0,0.7))
	l.add_theme_constant_override("outline_size", size / 6)
	if size >= 50: l.add_theme_font_override("font", Kit.font("title"))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _button(text: String, cb: Callable, primary := false) -> Button:
	return Kit.action(text, cb, primary)

func _clear() -> void:
	for c in root.get_children(): c.queue_free()
	pad = null; aim_box = null; pause_box = null; scroller = null; backdrop = null; window = null; sheet = null; board = null; guide_mesh.clear_surfaces()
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
	# sair ou trocar de app não é travamento
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST] and boot.stage != "ok" and is_inside_tree(): boot.mark("ok")

## botão/gesto "voltar" do Android: fecha o que está aberto e volta uma tela
func _back() -> void:
	if state == "loading": return
	if sheet: _close_sheet(); return
	if pause_box: _close_pause(); return
	match state:
		"net", "about": show_settings()
		"map": show_freekick()
		"gear": show_challenges()
		"champion", "cup_over", "results", "names", "groups", "skills": show_cup()
		"stats":
			if stats_from == "": show_cup()
			else: show_challenges()
		"new_cup":
			if cup.d.tree.is_empty() and cup.d.groups.is_empty(): show_menu()
			else: show_cup()
		"intro", "settings", "update", "over", "training", "freekick", "teams", "ranking", "cup", "challenges": show_menu()
		"menu": _ask("Sair do jogo?", "Sair", func(): get_tree().quit())
		_:
			# treino com cobranças suficientes pode ser encerrado valendo ranking
			if _series() and me.size() >= Ranking.MIN_KICKS and state in ["aim", "result"]:
				_ask("Encerrar a série?", "Ver pontuação", _end_training)
			elif mode == "cup": _ask("Sair? Você continua depois, de onde parou.", "Sair", show_cup)
			else: _ask("Sair da partida?", "Ir para o menu", show_menu)

func _ask(question: String, yes: String, action: Callable) -> void:
	if pause_box: return
	var cc := CenterContainer.new(); pause_box = cc; root.add_child(cc)
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); cc.mouse_filter = Control.MOUSE_FILTER_STOP
	cc.draw.connect(func(): cc.draw_rect(Rect2(Vector2.ZERO, cc.size), Color(0,0,0,0.65)))
	var p := PanelContainer.new(); cc.add_child(p)
	var v := VBoxContainer.new(); v.custom_minimum_size.x = 640
	v.add_theme_constant_override("separation", 20); p.add_child(v)
	v.add_child(_label(question, 72))
	v.add_child(_button(yes, action, true))
	v.add_child(_button("Cancelar", _close_pause))

func _close_pause() -> void:
	if pause_box: pause_box.queue_free(); pause_box = null

# ---------- configurações aplicadas ----------
func apply_settings() -> void:
	var d := cfg.d
	sfx.enabled = d.sound
	Engine.max_fps = d.fps
	var vp := get_viewport()
	vp.scaling_3d_scale = [0.6, 0.8, 1.0][d.quality]
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][d.quality] if boot.has("effects") else Viewport.MSAA_DISABLED
	world.net.setup(d, COLORS[d.home_color][1])
	env = world.env; env.glow_enabled = boot.has("effects") and d.quality > 0
	for c in world.crowd: c.visible = boot.has("crowd")
	world.sun.shadow_enabled = d.quality > 0
	world.blades.visible = d.quality == 2
	if d.day < 2: is_day = d.day == 1
	if d.weather < 3: sky_now = d.weather
	world.climate(is_day, sky_now); sfx.raining(sky_now == 1)
	DisplayServer.screen_set_orientation([DisplayServer.SCREEN_SENSOR,
		DisplayServer.SCREEN_PORTRAIT, DisplayServer.SCREEN_LANDSCAPE][d.orientation])
	_dress()
	_frame_camera()

func _dress() -> void:
	var mine: Color = COLORS[cfg.d.home_color][1]
	var theirs := _their_color()
	var shooter := theirs if cpu_turn else mine
	var gk := Color("18a558") if cpu_turn else Color("f26a0f")
	kicker.dress(shooter, Color(0.9,0.9,0.92) if shooter.v < 0.8 else Color(0.05,0.07,0.15), shooter, false, Color(0.55,0.33,0.22), 9 if cpu_turn else 10,
		Color(0.95,0.95,0.97) if cpu_turn else Color(Challenges.BOOTS[_gear("boot")].color), 0 if cpu_turn else _gear("kit"))
	var look: Dictionary = Challenges.BALLS[0 if cpu_turn else _gear("ball")]; var bm: ShaderMaterial = ball.material_override
	var orange: bool = sky_now == 2 and look.name == "Clássica"   # na neve, a bola clássica é laranja
	bm.set_shader_parameter("ink", Color(look.ink)); bm.set_shader_parameter("base", Color("ff7a1a") if orange else Color(look.base)); bm.set_shader_parameter("style", look.get("style", 0))
	bm.set_shader_parameter("metal", look.get("metal", 0.0)); bm.set_shader_parameter("glow", look.get("glow", 0.0))
	if state == "teams":
		keeper.dress(theirs, Color(0.9,0.9,0.92) if theirs.v < 0.8 else Color(0.05,0.07,0.15), theirs, false, Color(0.62,0.40,0.28), 9)
		return
	wall.dress(theirs, Color(0.9,0.9,0.92) if theirs.v < 0.8 else Color(0.05,0.07,0.15))
	keeper.dress(gk, Color(0.04,0.04,0.05), gk, true, Color(0.42,0.24,0.15), 1)

## item em uso; se por algum motivo não estiver liberado, volta ao padrão
func _gear(kind: String) -> int:
	var i: int = cfg.d["gear_" + kind]
	return i if i >= 0 and i < Challenges.KINDS[kind][1].size() and deeds.has_item(kind, i) else 0

## bola que não entrou: bate nas placas, na torcida ou por fora da rede
func _outside(from: Vector3, v: Vector3) -> Vector3:
	var o: Dictionary = world.outside(from, ball, v)
	if o.hit == "board" and not shot.has("board"): shot.board = true; sfx.play("board")
	return o.vel

func _their_name() -> String: return cup.rival_name() if mode == "cup" and cup.d.active else cfg.d.away
func _their_color() -> Color:
	if mode != "cup" or not cup.d.active: return COLORS[cfg.d.away_color][1]
	var c := cup.rival_color(); var mine: Color = COLORS[cfg.d.home_color][1]
	# cores parecidas: o rival entra com o uniforme reserva
	if Vector3(c.r - mine.r, c.g - mine.g, c.b - mine.b).length() < 0.38: return Color("e8eaee") if mine.get_luminance() < 0.5 else Color("8a1f2b")
	return c

func _follow_ball(dt: float) -> void:
	var look := cam_look
	if state == "fly" or state == "result":
		look = cam_look.lerp(Vector3(ball.position.x, maxf(ball.position.y, 0.5), 0), 0.30)
	var zoom := 0.90
	if spot != SPOT: # falta: fecha no gol enquanto a bola viaja
		look = Vector3(0, 1.0, 0).lerp(ball.position, 0.12); zoom = 0.52 * minf(36.4 / (_distance() + 11.4), 1.15)
	if shot.has("goal"): # chega perto da rede para ver o balanço
		look = Vector3(0, 1.15, -1.0).lerp(ball.position, 0.30); zoom = 0.62 if spot == SPOT else 0.36 * minf(36.4 / (_distance() + 11.4), 1.15)
	cam_now = cam_now.lerp(look, 1.0 - exp(-4.0 * dt))
	cam.fov = lerpf(cam.fov, cam_fov * zoom, 1.0 - exp(-2.5 * dt))
	cam.look_at(cam_now)

func _set_view(pos: Vector3, look: Vector3, fov: float) -> void:
	cam.position = pos; cam_look = look; cam_now = look; cam_fov = fov
	cam.fov = fov; cam.look_at(look)

func _frame_camera() -> void:
	if window: _frame_window(); return
	if state in ["champion", "cup_over"] and trophy.visible: _frame_trophy(); return
	var size := get_viewport().get_visible_rect().size
	if spot != SPOT:
		# atrás da bola, um pouco para o lado, com gol, barreira e batedor no quadro
		var b := Basis(Vector3.UP, heading); var tall := size.y > size.x
		cam.keep_aspect = Camera3D.KEEP_WIDTH if tall else Camera3D.KEEP_HEIGHT
		var from := Vector3(spot.x, 0, spot.z) + b * (Vector3(-0.5, 3.1, 11.4) if tall else Vector3(0.5, 2.7, 10.4))
		_set_view(from, Vector3(0, 0.9 if tall else -0.9, 0) + b * Vector3(-0.9 if tall else 0.6, 0, 6.0), 31.0 if tall else 26.0)
		return
	if size.y > size.x:
		cam.keep_aspect = Camera3D.KEEP_WIDTH; _set_view(Vector3(0.35, 2.3, 19.6), Vector3(-0.1, 0.85, 4.0), 32.0)
	else:
		cam.keep_aspect = Camera3D.KEEP_HEIGHT; _set_view(Vector3(1.6, 2.25, 19.1), Vector3(0.1, 0.95, 3.0), 27.0)

# ---------- telas ----------
func show_intro() -> void:
	_clear(); state = "intro"; intro_t = 0.0
	var title := _label("PÊNALTI PRO", 130, YELLOW)
	_anchored(title, Control.PRESET_TOP_WIDE, 170, 340)
	var skip := _label("Toque para pular", 34)
	_anchored(skip, Control.PRESET_BOTTOM_WIDE, -130, -60)

## base das telas: fundo escuro, margem e colunas conforme a posição do aparelho
func _screen(st: String, title := "") -> VBoxContainer:
	_clear(); state = st; wide = _is_wide()
	target_ring.visible = false
	backdrop = ColorRect.new(); backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/backdrop.gdshader"); backdrop.material = m
	var mg := MarginContainer.new(); root.add_child(mg); mg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right"]: mg.add_theme_constant_override("margin_" + side, 90 if wide else 54)
	mg.add_theme_constant_override("margin_top", 34 if wide else 56); mg.add_theme_constant_override("margin_bottom", 34 if wide else 56)
	var v := Kit.stack(30 if wide else 40); mg.add_child(v)
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 36); v.add_child(h)
	if title != "":
		h.add_child(Kit.icon_button("back", _back))
		h.add_child(Kit.text(title, 84, Color.WHITE, "title"))
	else:
		h.add_child(Kit.text("PÊNALTI", 84, Color.WHITE, "title")); h.add_theme_constant_override("separation", 18)
		h.add_child(Kit.text("PRO", 84, YELLOW, "title")); h.add_child(Kit.gap(0, true))
		h.add_child(Kit.icon_button("gear", show_settings))
	return v

func _is_wide() -> bool:
	var s := get_viewport().get_visible_rect().size
	return s.x > s.y

## área transparente do fundo por onde se vê o estádio
func _window(parent: Container, shade: float) -> Control:
	window = Control.new(); window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	window.size_flags_horizontal = Control.SIZE_EXPAND_FILL; window.size_flags_vertical = Control.SIZE_EXPAND_FILL
	window.custom_minimum_size = Vector2(0, 420); parent.add_child(window)
	backdrop.material.set_shader_parameter("shade", shade)
	window.item_rect_changed.connect(_frame_window); window.ready.connect(_frame_window)
	_frame_window.call_deferred()
	return window

func _frame_window() -> void:
	if not window or not backdrop: return
	var r := window.get_global_rect(); var full := get_viewport().get_visible_rect().size
	if r.size.x < 10.0: return
	backdrop.material.set_shader_parameter("size", full)
	backdrop.material.set_shader_parameter("hole", Vector4(r.position.x, r.position.y, r.size.x, r.size.y))
	var teams := state == "teams"; var net := state == "net"
	var look := Vector3(0.0, 0.93, 11.6) if teams else Vector3(-0.35, 1.05, 0)
	var pos := Vector3(0, 1.25, 17.2) if teams else Vector3(1.9, 2.1, 19.4)
	if net: look = Vector3(0.9, 1.15, -1.0); pos = Vector3(9.2, 2.0, 3.6)
	if state == "gear":
		look = {"ball": Vector3(0, 0.11, 12.0), "boot": Vector3(0, 0.13, 11.6), "kit": Vector3(0, 1.16, 11.6)}[gear_tab]
		pos = look + {"ball": Vector3(0, 0.16, 2.0), "boot": Vector3(0, 0.42, 2.2), "kit": Vector3(0, 0.2, 5.0)}[gear_tab]
	# enquadra o assunto dentro da janela, qualquer que seja a posição dela na tela
	var need := Vector2(2.5, 2.25) if teams else (Vector2(5.6, 3.6) if net else Vector2(9.4, 6.4))
	if state == "gear": need = {"ball": Vector2(0.42, 0.36), "boot": Vector2(0.95, 0.62), "kit": Vector2(1.3, 1.45)}[gear_tab]
	var per_px := maxf(need.x / r.size.x, need.y / r.size.y)
	var dist := pos.distance_to(look); var tan_v := per_px * full.y * 0.5 / dist
	var c := r.get_center() if teams or net or state == "gear" else r.position + r.size * Vector2(0.5, 0.29 if wide else 0.36)
	var ndc := Vector2(c.x / full.x * 2.0 - 1.0, 1.0 - c.y / full.y * 2.0)
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	_set_view(pos, look, clampf(rad_to_deg(2.0 * atan(tan_v)), 5.0, 110.0))
	cam.rotate_object_local(Vector3.RIGHT, -atan(ndc.y * tan_v))
	cam.rotate_object_local(Vector3.UP, atan(ndc.x * tan_v * full.x / full.y))

func show_menu() -> void:
	sfx.mood(0.0)
	mode = "shootout"; _clear(); state = "menu"; cpu_turn = false; reset_kick()
	var v := _screen("menu")
	var body: BoxContainer = HBoxContainer.new() if wide else VBoxContainer.new()
	body.add_theme_constant_override("separation", 40); body.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(body)
	var hero := _window(body, 1.0); hero.size_flags_stretch_ratio = 1.35
	var hv := Kit.stack(14); hero.add_child(hv); hv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hv.offset_left = 52; hv.offset_right = -52; hv.offset_bottom = -50; hv.alignment = BoxContainer.ALIGNMENT_END
	hv.add_child(Kit.text("Disputa de pênaltis", 104, Color.WHITE, "title"))
	var sub := Kit.text("%s x %s, %d cobranças" % [cfg.d.home, cfg.d.away, cfg.d.kicks], 42, Color("ced7ea"))
	Kit.fit(sub, 26); hv.add_child(sub); hv.add_child(Kit.gap(12))
	hv.add_child(_button("Jogar", start.bind("shootout"), true))
	var side := Kit.stack(30); body.add_child(side)
	for line in [[["cup", "Campeonato", show_cup], ["star", "Desafios", show_challenges]], [["target", "Só bater\npênaltis", show_training], ["falta", "Cobrança\nde falta", show_freekick]]]:
		var pair := HBoxContainer.new(); pair.add_theme_constant_override("separation", 30); side.add_child(pair)
		if wide: pair.size_flags_vertical = Control.SIZE_EXPAND_FILL
		for o in line: pair.add_child(_tile(o[0], o[1], o[2]))
	var g := Kit.group(side)
	var tm := Kit.row(g, "teams", "shirt", "Times e cores", show_teams); tm.get_child(0).modulate = YELLOW
	tm.add_child(Kit.icon("chev", 44, Color("6f82ad")))
	var top := Kit.row(g, "ranking", "cup", "Top 10", show_ranking); top.get_child(0).modulate = YELLOW
	var best: int = 0
	for k in rank.lists:
		if not rank.lists[k].is_empty(): best = maxi(best, int(rank.lists[k][0].points))
	top.add_child(Kit.text("Recorde: %d" % best if best > 0 else "Sem pontuações", 38, Kit.MUTED))
	var r := Kit.row(g, "update", "down", "Atualizar o app", show_update)
	r.get_child(0).modulate = YELLOW; r.get_parent().custom_minimum_size.y = 156
	for c in g.get_children():
		if c is Button: c.custom_minimum_size.y = 126 if wide else 140
	r.add_child(Kit.text("Versão " + V.NAME if boot.skip.is_empty() else "Modo protegido", 38, Kit.MUTED if boot.skip.is_empty() else YELLOW))

func _tile(icon: String, title: String, cb: Callable) -> Button:
	var b := Button.new(); b.custom_minimum_size.y = 200 if wide else 236; b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Kit.skin(b, Kit.CARD, Kit.PRESS, 58); b.pressed.connect(cb)
	var v := Kit.stack(0); b.add_child(v); v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 44; v.offset_top = 20 if wide else 32; v.offset_right = -24; v.offset_bottom = -20 if wide else -26
	var i := Kit.icon(icon, 58 if wide else 68, YELLOW); i.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; v.add_child(i)
	var s := Kit.gap(); s.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(s)
	var tl := Kit.text(title, 42 if wide else 46, Color.WHITE, "bold"); tl.add_theme_constant_override("line_spacing", -8); v.add_child(tl)
	return b

func _scroll(parent: Container) -> BoxContainer:
	var sc := ScrollContainer.new(); scroller = sc; sc.scroll_deadzone = 24
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL; sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(sc)
	var b: BoxContainer = HBoxContainer.new() if wide else VBoxContainer.new()
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_theme_constant_override("separation", 44); sc.add_child(b)
	return b

func _save_value(key: String, value) -> void:
	cfg.d[key] = value; cfg.save_file(); apply_settings()
	if state == "net": _demo_start()

func _switch(g: VBoxContainer, icon: String, title: String, key: String) -> void:
	var tg := Kit.Toggle.new(cfg.d[key])
	Kit.row(g, key, icon, title, func(): tg.flip(not cfg.d[key]); _save_value(key, not cfg.d[key])).add_child(tg)

func _choice(g: VBoxContainer, icon: String, title: String, key: String, names: Array, values: Array) -> void:
	var l := Kit.text(names[maxi(values.find(cfg.d[key]), 0)], 46, Kit.MUTED)
	var pick := func(i: int): l.text = names[i]; _save_value(key, values[i])
	var h := Kit.row(g, key, icon, title, func(): _open_sheet(title, names, values.find(cfg.d[key]), pick))
	h.add_child(l); h.add_child(Kit.icon("chev", 44, Color("6f82ad")))

## painel que sobe do rodapé
func _sheet_base(title: String) -> VBoxContainer:
	_close_sheet()
	var s := Control.new(); sheet = s; root.add_child(s); s.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := Button.new(); s.add_child(dim); dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Kit.skin(dim, Color(0,0,0,0.6), Color(0,0,0,0.6)); dim.pressed.connect(_close_sheet)
	var p := PanelContainer.new(); s.add_child(p)
	var st := Kit.box(Kit.BG, 60, 48, 44); st.border_color = Kit.LINE; st.set_border_width_all(3)
	p.add_theme_stylebox_override("panel", st)
	p.anchor_left = 0.5; p.anchor_right = 0.5; p.anchor_top = 1.0; p.anchor_bottom = 1.0
	var w := minf(get_viewport().get_visible_rect().size.x - 60.0, 1020.0)
	p.offset_left = -w/2; p.offset_right = w/2; p.offset_bottom = -30; p.offset_top = -30
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var v := Kit.stack(26); p.add_child(v); v.add_child(Kit.text(title, 66, Color.WHITE, "title"))
	s.modulate.a = 0.0; s.create_tween().tween_property(s, "modulate:a", 1.0, 0.12)
	return v

func _open_sheet(title: String, names: Array, current: int, pick: Callable) -> void:
	var g := Kit.group(_sheet_base(title))
	var high := minf(132.0, (get_viewport().get_visible_rect().size.y - 300.0) / names.size())
	for i in names.size():
		var h := Kit.row(g, "op%d" % i, "", names[i], func(): _close_sheet(); pick.call(i))
		h.get_parent().custom_minimum_size.y = high
		if i == current: h.add_child(Kit.icon("check", 62, YELLOW))

func _close_sheet() -> void:
	if sheet: sheet.queue_free(); sheet = null

func show_settings() -> void:
	var b := _scroll(_screen("settings", "Configurações"))
	var one := Kit.stack(44); b.add_child(one)
	var two := one
	if wide: two = Kit.stack(44); b.add_child(two)
	var g := Kit.group(one, "Jogo")
	_choice(g, "glove", "Goleiro", "difficulty", ["Fácil","Médio","Difícil"], [0,1,2])
	_switch(g, "brain", "Goleiro aprende seu canto", "gk_learn")
	_choice(g, "cup", "Cobranças", "kicks", ["3","5","10"], [3,5,10])
	_switch(g, "target", "Morte súbita", "sudden")
	g = Kit.group(one, "Estádio")
	Kit.row(g, "net", "net", "Rede do gol", show_net).add_child(Kit.icon("chev", 44, Color("6f82ad")))
	_choice(g, "sun", "Horário", "day", ["Noite","Dia","Aleatório"], [0,1,2]); _choice(g, "rain", "Tempo", "weather", ["Limpo","Chuva","Neve","Aleatório"], [0,1,2,3])
	_switch(g, "wind", "Vento", "wind")
	g = Kit.group(two, "Controle")
	_choice(g, "hand", "Jeito de chutar", "control", ["Mira com seta","Deslize"], [0,1])
	_choice(g, "route", "Guia de mira", "aim_help", ["Curta","Completa"], [false,true])
	_choice(g, "bolt", "Sensibilidade do deslize", "sensitivity", ["Baixa","Normal","Alta"], [0.8,1.0,1.25])
	_switch(g, "ball", "Cavadinha no deslize", "chip")
	g = Kit.group(two, "Aparelho")
	_choice(g, "screen", "Tela", "orientation", ["Automática","Retrato","Paisagem"], [0,1,2])
	_choice(g, "image", "Gráficos", "quality", ["Leve","Médio","Alto"], [0,1,2])
	_choice(g, "film", "Quadros por segundo", "fps", ["30","60","120"], [30,60,120])
	_switch(g, "sound", "Som", "sound"); _switch(g, "vibra", "Vibração", "vibration")
	g = Kit.group(two, "Aplicativo")
	Kit.row(g, "about", "info", "Sobre o aplicativo", show_about).add_child(Kit.icon("chev", 44, Color("6f82ad")))

## versão, desenvolvedor, contato e proteção de dados, no mesmo formato dos outros aplicativos do Willian
func show_about() -> void:
	var v := _screen("about", "Sobre o aplicativo"); var b := _scroll(v); var one := Kit.stack(36); b.add_child(one); var two := one
	if wide: two = Kit.stack(36); b.add_child(two)
	var head := Kit.stack(8); one.add_child(head); head.add_child(Kit.text("Pênalti Pro", 76, YELLOW, "title"))
	head.add_child(_para("Jogo de cobrança de pênaltis e faltas, com campeonato, desafios e estatísticas."))
	_facts(Kit.group(one, "Aplicativo"), [["Versão", V.NAME], ["Última atualização", V.DATE], ["Compatibilidade", "Android 9 ou superior"]])
	_facts(Kit.group(one, "Desenvolvedor"), [["Desenvolvido por", V.DEV], ["Contato", V.CONTACT]])
	var mail := _button("Enviar e-mail", func(): if OS.shell_open("mailto:%s?subject=%s" % [V.CONTACT, ("Pênalti Pro " + V.NAME).uri_encode()]) != OK: _ask("Nenhum aplicativo de e-mail encontrado. Copiar o endereço?", "Copiar", func(): DisplayServer.clipboard_set(V.CONTACT); _close_pause())); mail.name = "mail"; one.add_child(mail)
	for p in [["Novidades desta versão", V.NOTES], ["Proteção de dados", "O jogo não coleta nem envia dados pessoais. A internet é usada apenas para procurar e baixar atualizações no GitHub. Campeonatos, nomes de times, estatísticas e configurações ficam somente neste aparelho."]]:
		var box := Kit.stack(14); two.add_child(box); box.add_child(Kit.text(p[0], 38, Kit.MUTED, "bold")); box.add_child(_para(p[1]))
	_drag_through(b)

func _para(t: String) -> Label:
	var l := Kit.text(t, 42, Color("dde5f5")); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; return l
func _facts(g: VBoxContainer, lines: Array) -> void:
	for l in lines:
		var h := Kit.row(g, "f", "", l[0], func(): pass); h.get_parent().custom_minimum_size.y = 116; (h.get_child(0) as Label).add_theme_font_size_override("font_size", 42)
		var val := Kit.text(l[1], 42, Color.WHITE, "bold"); val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; val.size_flags_horizontal = Control.SIZE_EXPAND_FILL; val.size_flags_stretch_ratio = 1.4; h.add_child(Kit.fit(val, 28))

## modo em que só o jogador bate
func show_training() -> void:
	var v := _screen("training", "Só bater pênaltis")
	var b := _scroll(v); var one := Kit.stack(44); b.add_child(one)
	one.add_child(Kit.text("Você cobra todas. O rival não bate.", 42, Kit.MUTED))
	var g := Kit.group(one)
	_switch(g, "glove", "Goleiro no gol", "tr_keeper")
	_choice(g, "bolt", "Nível do goleiro", "difficulty", ["Fácil","Médio","Difícil"], [0,1,2])
	_choice(g, "ball", "Cobranças", "tr_kicks", ["Livre","5","10","20"], [0,5,10,20])
	_switch(g, "target", "Alvos no gol", "tr_targets")
	v.add_child(_button("Começar", start.bind("training"), true))

func show_teams() -> void:
	mode = "shootout"; _clear(); cpu_turn = false; reset_kick()
	var v := _screen("teams", "Times e cores")
	var body: BoxContainer = HBoxContainer.new() if wide else VBoxContainer.new()
	body.add_theme_constant_override("separation", 40); body.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(body)
	_window(body, 0.0)
	var side := Kit.stack(40); body.add_child(side)
	for t2 in [["Seu time", "home", "home_color"], ["Rival", "away", "away_color"]]:
		var g := Kit.group(side, t2[0]); var key: String = t2[1]
		var l := Kit.text(cfg.d[key], 46, Kit.MUTED)
		var h := Kit.row(g, key, "edit", "Nome", func(): _edit_name(key, l))
		Kit.fit(l, 28); l.custom_minimum_size.x = 560
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; h.add_child(l)
		g.add_child(_swatches(t2[2]))
	# os dois uniformes posam de frente
	kicker.position = Vector3(-0.55, 0, 11.6); kicker.rotation.y = 0.18
	keeper.position = Vector3(0.55, 0, 11.6); keeper.pivot.rotation = Vector3(0, -0.18, 0); keeper.play("pose", 0.0, 0.9, true); kicker.play("pose", 0.0, 1.0, true)
	ball.position = Vector3(0, 0.11, 12.0); _dress()

func _swatches(key: String) -> Control:
	var m := MarginContainer.new(); m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for s in ["left","right"]: m.add_theme_constant_override("margin_" + s, 40)
	m.add_theme_constant_override("margin_bottom", 34); m.add_theme_constant_override("margin_top", 6)
	var h := HBoxContainer.new(); h.name = key; h.add_theme_constant_override("separation", 14); m.add_child(h)
	for i in COLORS.size():
		var b := Button.new(); b.custom_minimum_size.y = 112; b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.tooltip_text = COLORS[i][0]; b.focus_mode = Control.FOCUS_NONE; h.add_child(b)
		b.pressed.connect(func(): _save_value(key, i); _paint_swatches(h, i))
	_paint_swatches(h, cfg.d[key])
	return m

func _paint_swatches(h: HBoxContainer, current: int) -> void:
	for i in h.get_child_count():
		for st in ["normal","hover","pressed","hover_pressed"]:
			var s := Kit.box(COLORS[i][1], 30); s.border_color = Color.WHITE if i == current else Kit.LINE
			s.set_border_width_all(9 if i == current else 3); h.get_child(i).add_theme_stylebox_override(st, s)

func _edit_name(key: String, shown: Label) -> void:
	_name_sheet("Nome do time" if key == "home" else "Nome do rival", cfg.d[key], func(n: String): cfg.d[key] = n; cfg.save_file(); shown.text = n; shown.resized.emit(), NAME_MAX,
		func(n: String): return Cup.plain(n) == Cup.plain(cfg.d["away" if key == "home" else "home"]) or (key == "home" and cup.taken(n, 0, n)))

func _name_sheet(title: String, current: String, done: Callable, most := NAME_MAX, used := Callable()) -> void:
	var v := _sheet_base(title)
	# no topo da tela, para o teclado não cobrir
	var p: Control = v.get_parent(); p.anchor_top = 0.0; p.anchor_bottom = 0.0
	p.offset_top = 60; p.offset_bottom = 60; p.grow_vertical = Control.GROW_DIRECTION_END
	var e := LineEdit.new(); e.text = current; e.max_length = most; e.custom_minimum_size.y = 130
	e.add_theme_font_size_override("font_size", 46); e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var line := HBoxContainer.new(); line.add_theme_constant_override("separation", 20); v.add_child(line); line.add_child(e)
	var wipe := _button("Limpar", func():
		e.clear(); e.grab_focus()
		if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD): DisplayServer.virtual_keyboard_show("", Rect2(), DisplayServer.KEYBOARD_TYPE_DEFAULT, e.max_length, 0))
	wipe.name = "wipe"; wipe.custom_minimum_size = Vector2(210, 130); wipe.add_theme_font_size_override("font_size", 40); wipe.focus_mode = Control.FOCUS_NONE; line.add_child(wipe)
	var warn := Kit.text("", 40, Color("ff8a7d"), "bold"); warn.name = "warn"; warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; warn.visible = false; v.add_child(warn)
	e.text_changed.connect(func(_t): warn.visible = false)
	var ok := func():
		var n := " ".join(e.text.split(" ", false))
		if n != "" and used.is_valid() and used.call(n): # avisa e continua editando
			warn.text = "Já existe um time chamado \"%s\". Escolha outro nome." % n; warn.visible = true
			e.caret_column = e.text.length(); e.grab_focus(); e.edit.call_deferred(); return
		if n != "": done.call(n)
		_close_sheet()
	e.text_submitted.connect(func(_s): ok.call()); v.add_child(_button("Salvar", ok, true))
	# o cursor vai para o fim ANTES do foco: o teclado do Android só recebe o texto à esquerda dele.
	# Na ordem inversa recebia texto vazio e a tecla de apagar não tinha o que apagar.
	e.caret_column = e.text.length(); e.grab_focus()

## modelo, formato, cor e balanço da rede, com a bola entrando a cada troca
func show_net() -> void:
	mode = "shootout"; _clear(); cpu_turn = false; reset_kick()
	var v := _screen("net", "Rede do gol")
	keeper.visible = false; kicker.visible = false
	var body: BoxContainer = HBoxContainer.new() if wide else VBoxContainer.new()
	body.add_theme_constant_override("separation", 40); body.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(body)
	_window(body, 0.0)
	var side := Kit.stack(36); body.add_child(side)
	var g := Kit.group(side)
	for o in [["image", "Modelo", "net_pattern", Net.PATTERNS.map(func(x): return x[0])], ["net", "Formato", "net_shape", Net.SHAPES.map(func(x): return x[0])],
		["shirt", "Cor", "net_color", Net.COLORS], ["wind", "Balanço", "net_sway", Net.SWAYS.map(func(x): return x[0])],
		["bolt", "Intensidade", "net_force", Net.POWERS.map(func(x): return x[0])]]:
		_choice(g, o[0], o[1], o[2], o[3], range(o[3].size()))
	if wide: # cinco linhas e o botão precisam caber na altura
		for c in g.get_children():
			if c is Button: c.custom_minimum_size.y = 122
	side.add_child(_button("Ver de novo", _demo_start, true))
	_demo_start()

func _demo_start() -> void:
	var goal := Vector3(randf_range(-2.0, 0.2), randf_range(0.9, 1.7), 0)
	ball.position = Vector3(goal.x * 0.5, 0.4, 7.0)
	demo = {"t": 0.0, "vel": (goal - ball.position).normalized() * 17.0}

func _demo(dt: float) -> void:
	if demo.is_empty(): return
	demo.t += dt
	if demo.t < 0.5: return
	var v: Vector3 = demo.vel; var inside := ball.position.z < 0.0
	if inside: v.y -= 9.8 * dt
	ball.position += v * dt; ball.rotate_x(-dt * 14.0 if not demo.has("caught") else 0.0)
	if inside:
		var before := demo.has("caught")
		v = world.net.catch_ball(ball, v, demo)
		if not before and demo.has("caught"): sfx.play("net")
	if ball.position.y < 0.11: ball.position.y = 0.11; v.y = absf(v.y) * 0.4; v.x *= 0.9; v.z *= 0.9
	demo.vel = v
	if demo.t > 6.0: _demo_start()

func show_update() -> void:
	var v := _screen("update", "Atualizar o app")
	var b := _scroll(v); var one := Kit.stack(44); b.add_child(one)
	var g := Kit.group(one)
	Kit.row(g, "version", "down", "Versão instalada", func(): pass).add_child(Kit.text(V.NAME, 46, Kit.MUTED))
	one.add_child(Kit.text("Novidades desta versão", 38, Kit.MUTED, "bold"))
	var n := Kit.text(V.NOTES, 44, Color("dde5f5")); n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; one.add_child(n)
	if not boot.skip.is_empty():
		one.add_child(Kit.text("Modo protegido", 38, YELLOW, "bold"))
		var w := Kit.text("O jogo fechou ao abrir e desligou: %s. Envie esta tela ao desenvolvedor." % boot.summary(), 44, Color("dde5f5"))
		w.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; one.add_child(w)
		one.add_child(_button("Tentar com tudo ligado", func(): boot.reset(); _ask("Feche e abra o jogo de novo.", "Fechar agora", func(): get_tree().quit())))
	upd_label = Kit.text("", 44, YELLOW, "bold"); upd_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(upd_label)
	upd_button = _button("Atualizar agora", up.install, true); upd_button.visible = false; v.add_child(upd_button)
	v.add_child(_button("Verificar agora", up.check))

## falta nos cantos da área, com barreira
func show_freekick() -> void:
	var v := _screen("freekick", "Cobrança de falta")
	var b := _scroll(v); var one := Kit.stack(44); b.add_child(one)
	var tip := Kit.text("Escolha de onde bater. Contorne a barreira com Efeito ou passe por cima com Altura.", 42, Kit.MUTED)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; one.add_child(tip)
	var g := Kit.group(one, "Falta")
	_choice(g, "falta", "Posição", "fk_side", PLACES, [0,1,2,3,4,5])
	var mk := Kit.row(g, "map", "pin", "Marcar no campo", show_map)
	mk.add_child(Kit.text("%d m" % roundi(Vector2(cfg.d.fk_x, cfg.d.fk_z).length()), 46, Kit.MUTED)); mk.add_child(Kit.icon("chev", 44, Color("6f82ad")))
	_choice(g, "wall", "Barreira", "fk_wall", ["Sem barreira","2 jogadores","3 jogadores","4 jogadores","5 jogadores"], [0,2,3,4,5])
	_switch(g, "bolt", "Barreira pula", "fk_jump")
	var two := one
	if wide: two = Kit.stack(44); b.add_child(two)
	g = Kit.group(two, "Série")
	_switch(g, "glove", "Goleiro no gol", "fk_keeper")
	_choice(g, "bolt", "Nível do goleiro", "difficulty", ["Fácil","Médio","Difícil"], [0,1,2])
	_choice(g, "ball", "Cobranças", "fk_kicks", ["Livre","5","10","20"], [0,5,10,20])
	_switch(g, "target", "Alvos no gol", "fk_targets")
	v.add_child(_button("Começar", start.bind("freekick"), true))

## marca com o dedo o ponto da falta
func show_map() -> void:
	var v := _screen("map", "Marque o ponto da falta")
	var map := PitchMap.new(Vector2(cfg.d.fk_x, cfg.d.fk_z)); v.add_child(map)
	var info := Kit.text("", 46, Color.WHITE, "bold"); info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(info)
	var tell := func(p: Vector2):
		cfg.d.fk_x = p.x; cfg.d.fk_z = p.y; cfg.d.fk_side = 5
		info.text = "%d metros do gol, %s" % [roundi(p.length()), "de frente" if absf(p.x) < 3.0 else ("pela esquerda" if p.x < 0.0 else "pela direita")]
	tell.call(map.point); map.moved.connect(tell); cfg.save_file()
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 24); v.add_child(h)
	for o in [["Usar este ponto", func(): cfg.save_file(); show_freekick(), false], ["Bater daqui", func(): cfg.save_file(); start("freekick"), true]]:
		var b := _button(o[0], o[1], o[2]); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(b)

func _foul_spot() -> Vector3:
	var turn := -1.0 if me.size() % 2 == 0 else 1.0
	match int(cfg.d.fk_side):
		0: return Vector3(-CORNER.x, CORNER.y, CORNER.z)
		1: return CORNER
		3: return Vector3(0, CORNER.y, 21.5)
		4: return Vector3(turn * 6.5, CORNER.y, 30.0)
		5:
			var p := PitchMap.nearest(Vector2(cfg.d.fk_x, cfg.d.fk_z)); return Vector3(p.x, CORNER.y, p.y)
	return Vector3(turn * CORNER.x, CORNER.y, CORNER.z)

func _distance() -> float: return Vector2(spot.x, spot.z).length()

# ---------- campeonato ----------
func show_cup() -> void:
	if cup.d.tree.is_empty() and cup.d.groups.is_empty(): show_new_cup(); return
	mode = "shootout"; _clear(); cpu_turn = false; reset_kick(); mode = "cup"
	var v := _screen("cup", "Campeonato")
	var body: BoxContainer = HBoxContainer.new() if wide else VBoxContainer.new()
	body.add_theme_constant_override("separation", 40); body.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(body)
	var mine: Color = COLORS[cfg.d.home_color][1]; var grouped: bool = cup.d.stage == "groups"
	var view: Control = GroupView.new(cup, cup.my_group(), true, cfg.d.home, mine) if grouped else CupView.new(cup, mine, cfg.d.home)
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL; view.size_flags_stretch_ratio = 1.5; body.add_child(view)
	var side := Kit.stack(20); side.alignment = BoxContainer.ALIGNMENT_END; body.add_child(side)
	if wide: side.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var title := ""; var lines: Array = []
	if cup.d.active:
		title = "Rodada %d de %d" % [cup.d.gday + 1, Cup.DAYS] if grouped else cup.round_name()
		lines = ["%s x %s" % [cfg.d.home, cup.rival_name()], "Goleiro: %s. Força do rival: %d, sua: %d" % [cup.level_name(), roundi(cup.total(cup.rival())), roundi(cup.total(0))]]
	elif cup.champion() == 0: title = "Você é o campeão!"; lines = ["A taça é do %s" % cfg.d.home]
	else: title = "Fim da linha"; lines = ["Você caiu: %s" % str(cup.d.last).to_lower(), "Campeão: %s" % cup.name_of(cup.champion())]
	lines.append(("Vale a taça: %s" % _cup_name(Trophies.model_of(cup.d.titles + 1))) if cup.d.active else "Suas taças: %d" % cup.d.titles)
	side.add_child(Kit.text(title, 74, YELLOW, "title"))
	for l in lines:
		var tx := Kit.text(l, 42, Color("dde5f5")); Kit.fit(tx, 26); side.add_child(tx)
	var more := GridContainer.new(); more.columns = 2; side.add_child(more)
	for k in ["h_separation", "v_separation"]: more.add_theme_constant_override(k, 20)
	var options: Array = [["Resultados", show_results]] if not grouped else []
	if cup.d.format == "groups": options.append(["Todos os grupos", func(): group_tab = -1; show_groups()])
	options.append(["Habilidades (%d)" % cup.d.points if cup.d.points > 0 else "Habilidades", show_skills]); options.append(["Estatísticas", show_stats]); options.append(["Nomes dos times", show_names])
	if cup.d.active: options.append(["Novo campeonato", func(): _ask("Abandonar este campeonato?", "Começar outro", show_new_cup)])
	for o in options:
		var mb := _button(o[0], o[1]); mb.custom_minimum_size.y = 108; mb.add_theme_font_size_override("font_size", 38); mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL; more.add_child(mb)
		if o[0].begins_with("Habilidades ("): mb.add_theme_color_override("font_color", YELLOW)
	var live: Dictionary = cup.d.live
	if cup.d.active: side.add_child(_button("Jogar" if live.is_empty() else "Continuar partida (%d x %d)" % [live.me.count(true), live.cpu.count(true)], start.bind("cup"), true))
	else: side.add_child(_button("Novo campeonato", show_new_cup, true))

## escolha do formato
func show_new_cup() -> void:
	var v := _screen("new_cup", "Novo campeonato"); mode = "cup"
	var body: BoxContainer = HBoxContainer.new() if wide else VBoxContainer.new()
	body.add_theme_constant_override("separation", 40); body.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(body)
	for o in [["cup", "Mata-mata", "16 times, direto das oitavas à final. São 4 vitórias até a taça.", "Sortear a chave", func(): cup.new_cup(); show_cup()],
		["shirt", "Grupos e mata-mata", "64 times em 8 grupos de 8. São 7 rodadas, e os 2 primeiros de cada grupo vão para as oitavas.", "Sortear os grupos", func(): cup.new_groups(); show_cup()]]:
		var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", Kit.box(Kit.CARD, 60, 54, 46)); p.size_flags_horizontal = Control.SIZE_EXPAND_FILL; p.size_flags_vertical = Control.SIZE_EXPAND_FILL; body.add_child(p)
		var c := Kit.stack(22); c.alignment = BoxContainer.ALIGNMENT_CENTER; p.add_child(c)
		var ic := Kit.icon(o[0], 150, YELLOW); ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; c.add_child(ic)
		for q in [[o[1], 80, Color.WHITE, "title"], [o[2], 42, Color("ced7ea"), "body"]]:
			var l := Kit.text(q[0], q[1], q[2], q[3]); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; c.add_child(l)
		c.add_child(Kit.gap(10)); c.add_child(_button(o[3], o[4], true))

## classificação de todos os grupos, ou de um deles com os jogos de cada rodada
func show_groups() -> void:
	var v := _screen("groups", "Fase de grupos"); var mine: Color = COLORS[cfg.d.home_color][1]
	var tabs := HBoxContainer.new(); tabs.add_theme_constant_override("separation", 10); v.add_child(tabs)
	for i in range(-1, 8):
		var b := _button("Todos" if i < 0 else Cup.LETTERS[i], func(): group_tab = i; show_groups(), group_tab == i); b.name = "g%d" % (i + 1)
		b.custom_minimum_size = Vector2(150 if i < 0 else 60, 104); b.add_theme_font_size_override("font_size", 40); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tabs.add_child(b)
		for st in ["normal", "hover", "pressed", "hover_pressed"]: b.get_theme_stylebox(st).content_margin_left = 4; b.get_theme_stylebox(st).content_margin_right = 4
	var info := Kit.text("Rodada %d de %d concluída. Os 2 primeiros se classificam." % [cup.d.gday, Cup.DAYS] if cup.d.gday > 0 else "A primeira rodada ainda não começou. Os 2 primeiros se classificam.", 38, Kit.MUTED)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(info)
	var b := _scroll(v)
	if group_tab < 0:
		var grid := GridContainer.new(); grid.columns = 4 if wide else 2; grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.add_child(grid)
		for k in ["h_separation", "v_separation"]: grid.add_theme_constant_override(k, 24)
		for g in 8: grid.add_child(GroupView.new(cup, g, false, cfg.d.home, mine))
		return
	var one := Kit.stack(40); b.add_child(one); one.add_child(GroupView.new(cup, group_tab, true, cfg.d.home, mine))
	var two := one
	if wide: two = Kit.stack(40); b.add_child(two)
	for day in range(mini(cup.d.gday, Cup.DAYS - 1), -1, -1): # da mais recente para a primeira
		var gr := Kit.group(two, "Rodada %d%s" % [day + 1, "" if day < cup.d.gday else " (próxima)"]); var f := Cup.fixtures(day)
		for m in 4: _game_row(gr, cup.d.groups[group_tab][f[m][0]], cup.d.groups[group_tab][f[m][1]], cup.d.gres[group_tab][day][m])
	_drag_through(b)

func _game_row(g: VBoxContainer, x: int, y: int, score: Array) -> void:
	var h := Kit.row(g, "g", "", "", func(): pass); h.get_parent().custom_minimum_size.y = 118
	var old := h.get_child(0); h.remove_child(old); old.queue_free(); h.add_theme_constant_override("separation", 16)
	var done := not score.is_empty(); var pair := [x, y]
	for i in 2:
		var id: int = pair[i]; var lost: bool = done and int(score[i]) < int(score[1 - i])
		var l := Kit.text(cfg.d.home if id == 0 else cup.name_of(id), 40, Color(YELLOW if id == 0 else Color.WHITE, 0.5 if lost else 1.0), "bold")
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; l.custom_minimum_size.x = 10
		Kit.fit(l, 24); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if i == 0 else HORIZONTAL_ALIGNMENT_LEFT; h.add_child(l)
		if i == 0:
			var sc := Kit.text("%d x %d" % [int(score[0]), int(score[1])] if done else "x", 50, YELLOW if done else Kit.MUTED, "title"); sc.custom_minimum_size.x = 130; sc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; h.add_child(sc)

## habilidades do meu time e a evolução dos rivais
func show_skills() -> void:
	var v := _screen("skills", "Habilidades"); var b := _scroll(v)
	var one := Kit.stack(30); b.add_child(one); var two := one
	if wide: two = Kit.stack(30); b.add_child(two)
	var left: int = cup.d.points
	var head := Kit.text("Você tem %d %s para distribuir." % [left, "ponto" if left == 1 else "pontos"] if left > 0 else "Cada vitória no campeonato vale 1 ponto. A taça vale mais 3.", 44, YELLOW if left > 0 else Kit.MUTED, "bold")
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; one.add_child(head)
	var mine := cup.skills(0); var g := Kit.group(one, "Seu time: %d vitórias e %d taças" % [cup.wins(0), cup.cups(0)])
	for k in 3:
		var h := Kit.row(g, "s%d" % k, ["target", "bolt", "glove"][k], "", func(): pass); h.get_parent().custom_minimum_size.y = 190
		var old := h.get_child(1); h.remove_child(old); old.queue_free()
		var col := Kit.stack(8); col.alignment = BoxContainer.ALIGNMENT_CENTER; h.add_child(col)
		var line := HBoxContainer.new(); line.mouse_filter = Control.MOUSE_FILTER_IGNORE; col.add_child(line)
		var nm := Kit.text(Cup.SKILLS[k], 46, Color.WHITE, "bold"); nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL; line.add_child(nm); line.add_child(Kit.text(str(int(mine[k])), 50, YELLOW, "head"))
		col.add_child(SkillBar.new(mine[k], 0.0)); col.add_child(Kit.text(["A bola desvia menos da mira", "A bola chega mais rápido ao gol", "Defende mais chutes do rival"][k], 34, Kit.MUTED))
		var plus := _button("+", func(): if cup.upgrade(k): show_skills(), left > 0 and mine[k] < Cup.MAX_SKILL); plus.name = "plus%d" % k; plus.disabled = left < 1 or mine[k] >= Cup.MAX_SKILL
		plus.custom_minimum_size = Vector2(110, 110); plus.size_flags_vertical = Control.SIZE_SHRINK_CENTER; plus.add_theme_font_size_override("font_size", 64); h.add_child(plus)
		plus.add_theme_stylebox_override("disabled", Kit.box(Color("0f1b38"), 42)); plus.add_theme_color_override("font_disabled_color", Color("5470ad"))
		for st in ["normal", "hover", "pressed", "hover_pressed"]: plus.get_theme_stylebox(st).content_margin_left = 4; plus.get_theme_stylebox(st).content_margin_right = 4
	var note := Kit.text("As habilidades valem só no campeonato, para o Top 10 continuar justo.", 34, Kit.MUTED); note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; one.add_child(note)
	var ids: Array = range(0, 64); ids.sort_custom(func(x, y): return cup.total(x) > cup.total(y))
	g = Kit.group(two, "Times do mais forte ao mais fraco"); var place := 0
	for id in ids:
		place += 1
		var h := Kit.row(g, "t%d" % id, "", "", func(): pass); h.get_parent().custom_minimum_size.y = 128; h.add_theme_constant_override("separation", 20)
		var old := h.get_child(0); h.remove_child(old); old.queue_free()
		var num := Kit.text(str(place), 38, Kit.MUTED, "head"); num.custom_minimum_size.x = 48; h.add_child(num)
		var chip := ColorRect.new(); chip.color = COLORS[cfg.d.home_color][1] if id == 0 else Color(Cup.COLORS[id]); chip.custom_minimum_size = Vector2(12, 62); chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER; chip.mouse_filter = Control.MOUSE_FILTER_IGNORE; h.add_child(chip)
		var col := Kit.stack(6); col.alignment = BoxContainer.ALIGNMENT_CENTER; h.add_child(col)
		var nm := Kit.text(cfg.d.home if id == 0 else cup.name_of(id), 40, YELLOW if id == 0 else Color.WHITE, "bold"); Kit.fit(nm, 28); col.add_child(nm)
		col.add_child(SkillBar.new(cup.total(id), cup.total(id) - cup.growth(id) if id > 0 else 0.0, 16.0))
		var won: int = cup.wins(id); var tz: int = cup.cups(id)
		var st := Kit.text("%d V%s" % [won, "" if tz == 0 else ", %d T" % tz], 34, Kit.MUTED); st.custom_minimum_size.x = 130; st.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; h.add_child(st)
		var tt := Kit.text("%.1f" % cup.total(id), 44, Color.WHITE, "head"); tt.custom_minimum_size.x = 80; tt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; h.add_child(tt)
	_drag_through(b)

## placar de todos os jogos, fase por fase, da mais recente para a primeira
func show_results() -> void:
	if cup.d.tree.is_empty(): show_groups(); return
	var v := _screen("results", "Resultados"); var b := _scroll(v); var cols: Array = [Kit.stack(44)]; b.add_child(cols[0])
	if wide: cols.append(Kit.stack(44)); b.add_child(cols[1])
	var shown := 0
	for r in range(3, -1, -1):
		var games: Array = []
		for m in 8 >> r:
			var a: int = cup.d.tree[r][m * 2]; var c: int = cup.d.tree[r][m * 2 + 1]
			if a >= 0 and c >= 0: games.append([a, c, cup.d.scores[r][m]])
		if games.is_empty(): continue
		var g := Kit.group(cols[shown % cols.size()], Cup.ROUNDS[r]); shown += 1
		for q in games: _game_row(g, q[0], q[1], q[2])
	_drag_through(b)

## troca o nome dos times do campeonato
func show_names() -> void:
	var v := _screen("names", "Nomes dos times")
	var tip := Kit.text("Toque em um time para trocar o nome. A troca vale também para os próximos campeonatos.", 40, Kit.MUTED); tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(tip)
	var twice := Kit.text("", 40, YELLOW, "bold"); twice.name = "twice"; twice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(twice)
	var check := func(): # nomes repetidos de antes da 0.9.2
		var l := cup.repeated(cfg.d.home); twice.visible = not l.is_empty(); twice.text = "Nomes repetidos, troque um deles: " + ", ".join(l)
	check.call()
	var b := _scroll(v); var cols: Array = [Kit.stack(0)]; b.add_child(cols[0])
	if wide: cols.append(Kit.stack(0)); b.add_child(cols[1])
	var groups := cols.map(func(c): return Kit.group(c))
	for id in range(1, 64):
		var g: VBoxContainer = groups[(id - 1) * groups.size() / 63]
		var h := Kit.row(g, "team%d" % id, "edit", cup.name_of(id), func(): pass)
		h.get_parent().custom_minimum_size.y = 132
		var chip := ColorRect.new(); chip.color = Color(Cup.COLORS[id]); chip.custom_minimum_size = Vector2(14, 60); chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER; chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(chip); h.move_child(chip, 1); var tag := Kit.text(cup.tag_of(id), 42, Kit.MUTED, "head"); h.add_child(tag)
		var shown: Label = Kit.fit(h.get_child(2), 30)
		# troca só os textos da linha, para a lista continuar na mesma altura
		h.get_parent().pressed.connect(func(): _name_sheet("Nome do time", cup.name_of(id), func(n: String): cup.set_name(id, n); shown.text = cup.name_of(id); shown.resized.emit(); tag.text = cup.tag_of(id); check.call(), NAME_MAX, func(n: String): return cup.taken(n, id, cfg.d.home)))
	_drag_through(b)
	v.add_child(_button("Voltar aos nomes originais", func(): _ask("Restaurar todos os nomes?", "Restaurar", func(): cup.restore_names(cfg.d.home); show_names())))

func _cup_result(w: int) -> void:
	var won := w == 1; var a := me.count(true); var b := cpu.count(true); var detail := "%s %d x %d %s" % [cfg.d.home, a, b, _their_name()]
	var r: int = cup.d.round; var round_name := cup.round_name(); var grouped: bool = cup.d.stage == "groups"
	deeds.on_match(won, not me.has(false)); cup.record(me, cpu, w, _their_name(), true)
	if me.has(false): cup.d.clean = false
	var title := "Classificado!" if won else "Eliminado"; var note := ""; var had: int = cup.d.points
	if grouped:
		cup.finish_group(a, b); title = "Vitória!" if won else "Derrota"
		if cup.d.stage == "groups": note = "Você está em %dº no Grupo %s" % [cup.table(cup.my_group()).map(func(t): return t.id).find(0) + 1, Cup.LETTERS[cup.my_group()]]
		elif cup.d.active: note = "Classificado para as oitavas!\nPróximo rival: %s" % cup.rival_name(); won = true
		else: note = "Fim da fase de grupos: você não ficou entre os dois primeiros"
	else:
		if won: deeds.on_cup(r, cup.d.clean)
		if cup.finish_match(won, a, b): show_champion(detail); return
		if won: note = "Próxima fase: %s\ncontra %s" % [cup.round_name().to_lower(), cup.rival_name()]
	_clear(); state = "cup_over"; target_ring.visible = false
	var v := _panel(860)
	v.add_child(_label(title, 104, YELLOW if w == 1 else Color.WHITE)); v.add_child(_label(round_name, 42, Kit.MUTED)); v.add_child(_label(detail, 48))
	if note != "":
		var l := _label(note, 42, Color("dde5f5")); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(l)
	if cup.d.points > had: v.add_child(_label("+%d ponto de habilidade" % (cup.d.points - had), 42, Color("2ecc8f")))
	_unlocked(v)
	v.add_child(_button("Ver a chave" if cup.d.stage == "ko" else "Ver a classificação", show_cup, true))

## entrega da taça
func show_champion(detail: String) -> void:
	mode = "shootout"; _clear(); cpu_turn = false; reset_kick(); mode = "cup"
	state = "champion"; keeper.visible = false; target_ring.visible = false
	kicker.position = Vector3(0, 0, 11.6); kicker.rotation.y = 0.0; ball.position = Vector3(0.75, 0.11, 12.0)
	kicker.play("lift", 0.0); intro_t = 0.0; trophy.show_cup(Trophies.model_of(cup.d.titles)); _dress(); _hold_trophy(); _frame_trophy()
	world.cheer(); sfx.play("goal"); sfx.play("fanfare"); sfx.mood(2.0)
	var top := Kit.stack(0); _anchored(top, Control.PRESET_TOP_WIDE, 60, 330)
	top.add_child(_label("CAMPEÃO!", 170, YELLOW)); top.add_child(_label(detail, 44)); top.add_child(_label("%s, %dª conquista" % [_cup_name(Trophies.model_of(cup.d.titles)), Trophies.won(Trophies.model_of(cup.d.titles), cup.d.titles)], 48, Color("ffe58a")))
	var v := Kit.stack(20); root.add_child(v); v.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	var full := get_viewport().get_visible_rect().size; var pad := maxf((full.x - 900.0) / 2.0, 54.0)
	v.offset_left = pad; v.offset_right = -pad
	if _is_wide(): # textos à esquerda, jogador à direita
		top.offset_top = full.y * 0.12; top.offset_left = 60; top.offset_right = -full.x * 0.5; v.offset_left = 120; v.offset_right = -full.x * 0.5 - 60
	v.offset_top = -50; v.offset_bottom = -50; v.grow_vertical = Control.GROW_DIRECTION_BEGIN
	v.add_child(_label("+4 pontos de habilidade", 42, Color("2ecc8f")))
	if cup.d.titles % Trophies.EACH == 0: v.add_child(_label("Nova taça em jogo: %s" % _cup_name(Trophies.model_of(cup.d.titles + 1)), 44, YELLOW))
	_unlocked(v); v.add_child(_button("Ver a chave", show_cup, true))

func _hold_trophy() -> void:
	# a taça acompanha as mãos da animação, e depois os braços fecham a pegada nas laterais dela
	var at := kicker.hands() + Vector3(0, kicker.PALM_AT * 0.9, 0.03)
	at.y += maxf(trophy.grip[1] - 0.235, 0.0) * 0.6 * smoothstep(1.75, 2.05, at.y)   # taça pegada mais no alto: ergue mais, para a base não cobrir o rosto
	trophy.global_position = at - Vector3(0, trophy.grip[1], 0); trophy.rotation = Vector3(0, kicker.rotation.y, 0)
	kicker.hold(at, trophy.grip[0], trophy.grip[2])

func _cup_name(i: int) -> String: return Trophies.LIST[i].name
## imagem da taça i; as que ainda não foram ganhas aparecem só em silhueta
func _cup_icon(i: int, size: int, won: bool) -> TextureRect:
	var r := TextureRect.new(); r.texture = load("res://assets/ui/cups/%02d.png" % i); r.custom_minimum_size = Vector2(size, size)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if not won: r.modulate = Color(0.10, 0.17, 0.36)
	return r

## campeonato em disputa e quanto falta para a próxima taça
func _next_cup(parent: Container) -> void:
	var total: int = cup.d.titles; var i := Trophies.model_of(total + 1); var left := Trophies.EACH - total % Trophies.EACH
	var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", Kit.box(Kit.CARD, 52, 36, 26)); parent.add_child(p); p.mouse_filter = Control.MOUSE_FILTER_PASS
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 30); h.mouse_filter = Control.MOUSE_FILTER_IGNORE; p.add_child(h); h.add_child(_cup_icon(i, 190, true))
	var col := Kit.stack(8); col.alignment = BoxContainer.ALIGNMENT_CENTER; h.add_child(col)
	for o in [["Taça em disputa", 36, Kit.MUTED, "bold"], [_cup_name(i), 50, Color.WHITE, "title"], ["%s para a próxima: %s" % ["Falta 1 título" if left == 1 else "Faltam %d títulos" % left, _cup_name(Trophies.model_of(total + left + 1))], 36, Color("ced7ea"), "body"]]:
		col.add_child(Kit.fit(Kit.text(o[0], o[1], o[2], o[3]), 26))
	col.add_child(SkillBar.new(20.0 * (Trophies.EACH - left) / Trophies.EACH, 0.0, 18.0))

func show_stats() -> void:
	if state != "stats": stats_from = "challenges" if state == "challenges" else ""
	var v := _screen("stats", "Estatísticas"); var b := _scroll(v); var one := Kit.stack(40); b.add_child(one); var two := Kit.stack(24)
	if wide: b.add_child(two)
	_next_cup(one)
	var total: int = cup.d.titles; var games := cup.stat("games"); var shots := cup.stat("shots"); var faced := cup.stat("faced")
	var pct := func(a: int, n: int) -> String: return "0%" if n == 0 else "%d%%" % roundi(100.0 * a / n)
	var best: Array = cup.d.stats.get("best", [])
	for q in [["Campeonatos", [["Taças", str(total)], ["Campeonatos jogados", str(cup.d.played)], ["Aproveitamento", pct.call(total, cup.d.played)], ["Modelos de taça", "%d de %d" % [Trophies.collected(total), Trophies.LIST.size()]]]],
		["Partidas", [["Jogadas", str(games)], ["Vitórias", "%d (%s)" % [cup.stat("wins"), pct.call(cup.stat("wins"), games)]], ["Derrotas", str(cup.stat("losses"))], ["Vitórias seguidas", "%d (recorde %d)" % [cup.stat("run"), cup.stat("best_run")]],
			["Na morte súbita", str(cup.stat("sudden"))], ["Maior goleada", "%d x %d %s" % [int(best[0]), int(best[1]), best[2]] if best.size() == 3 else "ainda não"]]],
		["Cobranças", [["Gols marcados", "%d de %d (%s)" % [cup.stat("goals"), shots, pct.call(cup.stat("goals"), shots)]], ["Gols sofridos", "%d de %d" % [cup.stat("against"), faced]], ["Rival não marcou", "%d (%s)" % [faced - cup.stat("against"), pct.call(faced - cup.stat("against"), faced)]],
			["Vitórias sem errar", str(cup.stat("perfect"))], ["Partidas sem sofrer gol", str(cup.stat("sheets"))]]]]:
		var g := Kit.group(one, q[0])
		for l in q[1]:
			var h := Kit.row(g, "s", "", l[0], func(): pass); h.get_parent().custom_minimum_size.y = 104
			(h.get_child(0) as Label).add_theme_font_size_override("font_size", 40)
			var val := Kit.text(l[1], 42, YELLOW, "head"); val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; val.size_flags_horizontal = Control.SIZE_EXPAND_FILL; val.size_flags_stretch_ratio = 1.1; h.add_child(Kit.fit(val, 26))
		if q[0] == "Campeonatos" and not wide: one.add_child(two)   # em pé, a sala de troféus vem logo depois
	var note := Kit.text("Partidas e cobranças somam a disputa e o campeonato, contadas a partir da versão 0.10.0. As taças contam todas.", 34, Kit.MUTED); note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; one.add_child(note)
	two.add_child(Kit.text("Sala de troféus", 38, Kit.MUTED, "bold"))
	var grid := GridContainer.new(); grid.columns = 3; grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL; two.add_child(grid)
	for k in ["h_separation", "v_separation"]: grid.add_theme_constant_override(k, 20)
	for i in Trophies.LIST.size():
		var n := Trophies.won(i, total); var p := PanelContainer.new(); p.name = "cup%d" % i; p.add_theme_stylebox_override("panel", Kit.box(Kit.CARD, 40, 14, 20)); p.size_flags_horizontal = Control.SIZE_EXPAND_FILL; p.mouse_filter = Control.MOUSE_FILTER_PASS; grid.add_child(p)
		var c := Kit.stack(6); p.add_child(c); c.add_child(_cup_icon(i, 230, n > 0))
		var nm := Kit.text(_cup_name(i), 34, Color.WHITE if n > 0 else Kit.MUTED, "bold"); nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; nm.custom_minimum_size = Vector2(10, 88); c.add_child(nm)
		var qt := Kit.text("x %d" % n if n > 0 else "não ganha", 46 if n > 0 else 32, YELLOW if n > 0 else Color("5470ad"), "title" if n > 0 else "body"); qt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; qt.custom_minimum_size.y = 62; c.add_child(qt)
	_drag_through(b)

func _frame_trophy() -> void:
	var tall := not _is_wide(); var turn := sin(intro_t * 0.35) * 0.30
	cam.keep_aspect = Camera3D.KEEP_WIDTH if tall else Camera3D.KEEP_HEIGHT
	_set_view(Vector3(sin(turn) * 5.2, 1.25, 11.6 + cos(turn) * 5.2), Vector3(0, 1.28, 11.6), 27.0 if tall else 30.0)
	if not tall: cam.rotate_object_local(Vector3.UP, 0.22)

# ---------- desafios e prêmios ----------
func show_challenges() -> void:
	var v := _screen("challenges", "Desafios")
	var head := Kit.text("%d de %d cumpridos. Só valem gols com goleiro." % [deeds.total_done(), Challenges.LIST.size()], 42, Kit.MUTED)
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(head)
	var b := _scroll(v); var one := Kit.stack(44); b.add_child(one); var two := one
	if wide: two = Kit.stack(44); b.add_child(two)
	_next_cup(one)
	var rooms := _button("Estatísticas e sala de troféus", show_stats); rooms.name = "rooms"; one.add_child(rooms)
	var groups := [Kit.group(one, "Primeiros desafios"), Kit.group(two, "Longo prazo")]
	for i in Challenges.LIST.size():
		var c: Dictionary = Challenges.LIST[i]; var ok := deeds.done(c)
		var h := Kit.row(groups[1 if c.has("long") else 0], c.id, {"ball": "ball", "boot": "boot", "kit": "shirt"}[c.prize[0]], "", func(): gear_tab = c.prize[0]; show_gear())
		h.get_parent().custom_minimum_size.y = 204; h.get_child(0).modulate = YELLOW if ok else Color("8fb0ff")
		var old := h.get_child(1); h.remove_child(old); old.queue_free()
		var col := Kit.stack(0); col.alignment = BoxContainer.ALIGNMENT_CENTER; h.add_child(col)
		for o in [[c.title, 48, Color.WHITE, "bold"], [c.text, 37, Color("ced7ea"), "body"], ["Prêmio: " + deeds.prize_name(c), 35, YELLOW if ok else Kit.MUTED, "body"]]:
			var l := Kit.text(o[0], o[1], o[2], o[3]); l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; col.add_child(l)
		if ok: h.add_child(Kit.icon("check", 66, Color("2ecc8f")))
		else: h.add_child(Kit.text("%d/%d" % [deeds.progress(c), c.n], 50, Color.WHITE, "head"))
	_drag_through(b)
	v.add_child(_button("Bolas, chuteiras e uniformes", show_gear, true))

func show_gear() -> void:
	mode = "shootout"; _clear(); cpu_turn = false; reset_kick()
	var v := _screen("gear", "Equipamentos")
	keeper.visible = false; kicker.visible = gear_tab != "ball"; ball.visible = gear_tab == "ball"
	kicker.position = Vector3(0, 0, 11.6); kicker.rotation.y = 0.5 if gear_tab == "boot" else 0.0; kicker.play("pose", 0.0, 1.0, true)
	ball.position = Vector3(0, 0.11, 12.0)
	var body: BoxContainer = HBoxContainer.new() if wide else VBoxContainer.new()
	body.add_theme_constant_override("separation", 40); body.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(body)
	_window(body, 0.0)
	var side := Kit.stack(30); body.add_child(side); side.size_flags_vertical = Control.SIZE_EXPAND_FILL; side.size_flags_stretch_ratio = 1.15
	var tabs := HBoxContainer.new(); tabs.add_theme_constant_override("separation", 20); side.add_child(tabs)
	for o in [["ball", "Bolas"], ["boot", "Chuteiras"], ["kit", "Uniformes"]]:
		var b := _button(o[1], func(): gear_tab = o[0]; show_gear(), gear_tab == o[0]); b.name = "tab_" + o[0]
		b.add_theme_font_size_override("font_size", 44); b.custom_minimum_size.y = 116; b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tabs.add_child(b)
	var grid := GridContainer.new(); grid.columns = 3; grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _scroll(side).add_child(grid)
	for k in ["h_separation", "v_separation"]: grid.add_theme_constant_override(k, 20)
	var note := Kit.text("Toque para usar. Os itens com cadeado são prêmios dos desafios.", 38, Kit.MUTED); note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.y = 104; side.add_child(note)
	var list: Array = Challenges.KINDS[gear_tab][1]
	for i in list.size():
		var open := deeds.has_item(gear_tab, i); var used := _gear(gear_tab) == i
		var b := Button.new(); b.name = "item%d" % i; b.custom_minimum_size.y = 176; b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; grid.add_child(b)
		Kit.skin(b, Kit.CARD, Kit.PRESS, 40)
		if used:
			for st in ["normal", "hover"]:
				var bx := Kit.box(Kit.CARD, 40, 40, 0); bx.border_color = YELLOW; bx.set_border_width_all(6); b.add_theme_stylebox_override(st, bx)
		var col := Kit.stack(10); col.alignment = BoxContainer.ALIGNMENT_CENTER; b.add_child(col); col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var pic: Control
		if open: pic = GearIcon.new(gear_tab, i, COLORS[cfg.d.home_color][1])
		else: pic = Kit.icon("lock", 66, Color("6f82ad"))
		pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; col.add_child(pic)
		var l := Kit.text(list[i].name, 38, Color.WHITE if open else Kit.MUTED, "bold"); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; col.add_child(l)
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		b.pressed.connect(func():
			if open: cfg.d["gear_" + gear_tab] = i; cfg.save_file(); show_gear()
			else:
				var c := deeds.key_for(gear_tab, i); note.add_theme_color_override("font_color", YELLOW)
				note.text = "%s (%d/%d) para liberar: %s." % [c.text, deeds.progress(c), c.n, list[i].name])
	_dress()

class GearIcon extends Control:
	var kind := ""; var i := 0; var shirt := Color.WHITE
	func _init(k: String, n: int, c: Color) -> void:
		kind = k; i = n; shirt = c; custom_minimum_size = Vector2(72, 72); mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var c := size / 2.0
		if kind == "kit":
			var second := Color("eeeef2") if shirt.v < 0.8 or shirt.s > 0.5 else Color("0f1430"); var bx := Rect2(6, 6, 60, 60)
			draw_rect(bx, shirt)
			if i == 1:
				for k in 3: draw_rect(Rect2(14 + k * 20, 6, 9, 60), second)
			elif i == 2: draw_colored_polygon([Vector2(6,6), Vector2(24,6), Vector2(66,48), Vector2(66,66), Vector2(48,66), Vector2(6,24)], second)
			elif i == 3: draw_rect(Rect2(36, 6, 30, 60), second)
			elif i == 4:
				for k in 9:
					if k % 2 == 0: draw_rect(Rect2(6 + (k % 3) * 20, 6 + (k / 3) * 20, 20, 20), second)
			elif i == 5:
				for k in 12: draw_rect(Rect2(6, 6 + k * 5, 60, 5), Color(second, k / 11.0))
			elif i == 6:
				for k in 3: draw_rect(Rect2(6, 14 + k * 20, 60, 9), second)
			elif i == 7:
				for k in [16, 50]: draw_rect(Rect2(k, 6, 6, 60), Color("f0a51c"))
			draw_rect(bx, Color(1,1,1,0.35), false, 3.0); return
		var d: Dictionary = Challenges.KINDS[kind][1][i]
		if kind == "boot": draw_circle(c, 33, Color(d.color), true, -1, true); draw_circle(c, 33, Color(1,1,1,0.35), false, 3.0, true); return
		draw_circle(c, 33, Color(d.base), true, -1, true); draw_circle(c, 11, Color(d.ink), true, -1, true)
		for k in 5: draw_circle(c + Vector2.from_angle(TAU * k / 5.0 - PI / 2) * 25.0, 6.5, Color(d.ink), true, -1, true)

## aviso de desafio cumprido, por cima do jogo
func _toast(done: Array) -> void:
	if done.is_empty() or not score_label: return
	var names: Array = done.map(func(c): return "%s: %s liberada" % [c.title, deeds.prize_name(c)] if c.prize[0] != "kit" else "%s: %s liberado" % [c.title, deeds.prize_name(c)])
	var cc := CenterContainer.new(); root.add_child(cc); cc.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE); cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.offset_top = 530 if not _is_wide() else 290; cc.offset_bottom = cc.offset_top + 200
	var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", Kit.box(Color(Kit.BG, 0.94), 44, 40, 26)); p.mouse_filter = Control.MOUSE_FILTER_IGNORE; cc.add_child(p)
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 28); p.add_child(h); h.add_child(Kit.icon("star", 84, YELLOW))
	var col := Kit.stack(2); h.add_child(col); col.add_child(Kit.text("Desafio cumprido!", 48, YELLOW, "bold"))
	for n in names: col.add_child(Kit.text(n, 38))
	cc.modulate.a = 0.0; var tw := cc.create_tween()
	tw.tween_property(cc, "modulate:a", 1.0, 0.2); tw.tween_interval(4.2); tw.tween_property(cc, "modulate:a", 0.0, 0.4); tw.tween_callback(cc.queue_free)

func _unlocked(v: Container) -> void:
	for c in deeds.fresh: v.add_child(_label("Liberado: " + deeds.prize_name(c), 42, Color("2ecc8f")))
	deeds.fresh = []

func _new_target() -> void:
	target_ring.visible = _series() and _opt("targets") and score_label != null
	target_pos = Vector3([-1,1].pick_random() * randf_range(1.6, 2.95), randf_range(0.6, 1.85), 0)
	target_ring.position = target_pos

func _on_update_status(text: String, has_update: bool) -> void:
	if upd_label: upd_label.text = text
	if upd_button: upd_button.visible = has_update or up.busy

# ---------- partida ----------
func start(m: String) -> void:
	habits = []; sfx.mood(0.3); _draw_climate()
	mode = m; deeds.fresh = []; hits = 0; points = 0; streak = 0; me.clear(); cpu.clear(); cpu_turn = false
	if m == "cup" and not cup.d.live.is_empty(): # volta à partida interrompida, na mesma cobrança
		me.assign(cup.d.live.me); cpu.assign(cup.d.live.cpu); cpu_turn = me.size() > cpu.size()
		var w := winner()
		if w != 0: _clear(); _cup_result(w); return
	_clear(); _hud(); reset_kick(); sfx.play("whistle")

## horário e tempo aleatórios: um sorteio por partida
func _draw_climate() -> void:
	if cfg.d.day < 2 and cfg.d.weather < 3: return
	if cfg.d.day == 2: is_day = randf() < 0.5
	if cfg.d.weather == 3: sky_now = [0, 0, 1, 2][randi() % 4]
	apply_settings()

func _hud() -> void:
	var full := get_viewport().get_visible_rect().size
	var b := Kit.icon_button("back", _back); root.add_child(b); b.position = Vector2(30, 30)
	var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", Kit.box(Color(Kit.BG, 0.90), 34, 30, 16)); root.add_child(p)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE; p.position = Vector2(180, 30)
	p.custom_minimum_size.x = minf(full.x - 210.0, 820.0)
	board = Kit.stack(4); p.add_child(board)
	score_label = Kit.text("", 36, Kit.MUTED); board.add_child(score_label)
	msg_label = _label("", 150, YELLOW); _anchored(msg_label, Control.PRESET_TOP_WIDE, 330, 500)
	hint_label = _label("Deslize em direção ao gol. Rápido = forte. Arco = curva.", 36)
	_anchored(hint_label, Control.PRESET_BOTTOM_WIDE, -170, -40)
	_score()

func _board_row(color: Color, title: String, marks: Array, total: int, value: String) -> void:
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 20); h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.add_child(h); board.move_child(h, score_label.get_index())
	var c := ColorRect.new(); c.color = color; c.custom_minimum_size = Vector2(12, 48)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER; c.mouse_filter = Control.MOUSE_FILTER_IGNORE; h.add_child(c)
	var l := Kit.text(title, 46, Color.WHITE, "head"); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Kit.fit(l, 24); h.add_child(l)
	if total > 0: h.add_child(Kit.Dots.new(marks, total))
	var n := Kit.text(value, 58, YELLOW, "title"); n.custom_minimum_size.x = 46
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; h.add_child(n)

func _score() -> void:
	if not score_label: return
	for c in board.get_children():
		if c != score_label: board.remove_child(c); c.queue_free()
	var foot: Array = []
	if _series():
		var total: String = "%d de %d" % [me.size(), _opt("kicks")] if _opt("kicks") > 0 else str(me.size())
		_board_row(YELLOW, "Gols", me, 10, str(me.count(true)))
		foot.append("Cobranças: " + total)
		if _opt("targets"): foot.append("No alvo: %d" % hits)
	else:
		_board_row(COLORS[cfg.d.home_color][1], cfg.d.home, me, _kicks(), str(me.count(true)))
		_board_row(_their_color(), _their_name(), cpu, _kicks(), str(cpu.count(true)))
	foot.append(cup.round_name() if mode == "cup" else "Pontos: %d" % points)
	if cfg.d.wind: foot.append("Vento para a %s: %.1f" % ["direita" if wind > 0 else "esquerda", absf(wind*10.0)])
	score_label.text = "   ".join(foot); score_label.visible = foot.size() > 0

func reset_kick() -> void:
	state = "aim" if score_label else state
	shot = {}; t = 0.0; swipe.clear(); world.net.still(); trophy.hide_cup(); kicker.open_hands()
	var foul: bool = mode == "freekick" and score_label != null
	spot = SPOT
	if foul: spot = _foul_spot()
	heading = atan2(spot.x, spot.z)
	world.set_spot(spot, heading); wall.place(cfg.d.fk_wall if foul else 0, spot)
	ball.position = spot; ball.rotation = Vector3.ZERO
	wind = randf_range(-0.6, 0.6) if cfg.d.wind else 0.0
	# na falta, a barreira fecha a trave mais próxima e o goleiro cuida do resto
	keeper.position = Vector3(-wall.side * lerpf(0.55, 0.25, clampf(absf(spot.x) / 12.0, 0.0, 1.0)) if foul else 0.0, 0, 0.15); keeper.pivot.rotation = Vector3.ZERO; keeper.pivot.position = Vector3(0,1,0)
	keeper.play("ready", 0.0, 1.0, true); keeper.visible = _has_keeper()
	kicker.visible = true; ball.visible = true   # telas como a da rede escondem o batedor
	# o batedor é colocado de modo que o pé encontre a bola no instante da batida
	var foot: Vector3 = kicker.event_point("kick")
	kicker.rotation.y = PI + heading
	kicker.position = spot + Basis(Vector3.UP, heading) * Vector3(foot.x + 0.02, -spot.y, foot.z + 0.17)
	kicker.play("idle", 0.0, 1.0, true)
	_new_target(); _frame_camera()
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
	var x := randf_range(1.2, 3.4) * (1 if randf() < 0.5 else -1); var y := randf_range(0.2, 2.1); var miss := 0.08
	if mode == "cup": # a cada fase o rival erra menos e procura mais os cantos
		var l := clampf(float(cup.skills(cup.rival())[0]) / 13.0 + 0.08 * cup.stage_bonus(), 0.0, 1.35); miss = maxf(lerpf(0.24, 0.08, l), 0.03)
		x = signf(x) * randf_range(lerpf(0.6, 1.6, l), 3.2); y = randf_range(0.2, lerpf(1.5, 2.0, l))
	if randf() < miss: x = signf(x) * randf_range(3.75, 4.4)
	var force := float(cup.skills(cup.rival())[1]) * 0.006 if mode == "cup" else 0.0
	kick(Vector3(x, y, 0), randf_range(0.55, 0.80 + force) + force, randf_range(-0.35, 0.35), false)

func _flight(target: Vector3, power: float, chip: bool) -> Dictionary:
	if mode == "freekick":
		# tempo de voo proporcional à distância (25 m = 1); a altura escolhida abre o arco para passar da barreira
		if power > 0.9: target.y += (power - 0.9) * 9.0
		var time := lerpf(1.30, 0.78, power) * _reach()
		var up: float = aim_lift if cfg.d.control == 0 else (0.85 if chip else 0.5)
		return {"target": target, "dur": time, "arc": 0.5 * 9.8 * time * time / 4.0 + up * 2.0}
	if power > 0.9: target.y += (power - 0.9) * 12.0
	var dur := 1.25 if chip else lerpf(0.95, 0.42, power)
	if mode == "cup" and not chip and not cpu_turn: dur *= 1.0 - float(cup.skills(0)[1]) * 0.004   # potência do time
	return {"target": target, "dur": dur, "arc": 1.6 if chip else 0.5 * 9.8 * dur * dur / 4.0}

# ---------- mira com seta ----------
func _on_resize() -> void:
	# ao girar o aparelho, a tela é remontada na nova posição
	if backdrop and _is_wide() != wide:
		match state:
			"menu": show_menu()
			"settings": show_settings()
			"training": show_training()
			"freekick": show_freekick()
			"teams": show_teams()
			"net": show_net()
			"ranking": show_ranking()
			"update": show_update()
			"about": show_about()
			"map": show_map()
			"cup": show_cup()
			"results": show_results()
			"names": show_names()
			"groups": show_groups()
			"skills": show_skills()
			"stats": show_stats()
			"new_cup": show_new_cup()
			"challenges": show_challenges()
			"gear": show_gear()
		return
	_frame_camera(); _aim_ui()

func _slider(box: Container, title: String, lo: float, hi: float, value: float, cb: Callable) -> void:
	var h := HBoxContainer.new(); box.add_child(h)
	var l := Kit.text(title, 42); l.custom_minimum_size.x = 150; h.add_child(l)
	var s := HSlider.new(); s.min_value = lo; s.max_value = hi; s.step = 0.05; s.value = value
	s.custom_minimum_size = Vector2(300, 80); s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if lo < 0.0: # efeito: o zero fica no meio, sem preenchimento
		for n in ["grabber_area", "grabber_area_highlight"]: s.add_theme_stylebox_override(n, StyleBoxEmpty.new())
		s.draw.connect(func():
			var x := lerpf(30, s.size.x - 30, s.ratio); var mid := s.size.x / 2.0
			s.draw_rect(Rect2(minf(x, mid), s.size.y/2.0 - 7, absf(x - mid), 14), YELLOW)
			s.draw_rect(Rect2(mid - 2, s.size.y/2.0 - 18, 4, 36), Color(1,1,1,0.5)))
	s.value_changed.connect(cb); h.add_child(s)

func _aim_ui() -> void:
	if aim_box: aim_box.queue_free(); aim_box = null
	if pad and is_instance_valid(pad): pad.queue_free()
	pad = null; guide_mesh.clear_surfaces()
	if state != "aim" or cpu_turn or cfg.d.control != 0 or not score_label: return
	var size := get_viewport().get_visible_rect().size
	var p := PanelContainer.new(); aim_box = p; root.add_child(p)
	var v := VBoxContainer.new(); p.add_child(v)
	_slider(v, "Efeito", -1.4, 1.4, aim_curve, func(x): aim_curve = x; _draw_aim())
	_slider(v, "Força", 0.2, 1.0, aim_power, func(x): aim_power = x; _draw_aim())
	if mode == "freekick": _slider(v, "Altura", 0.0, 1.0, aim_lift, func(x): aim_lift = x; _draw_aim())
	var h := HBoxContainer.new(); v.add_child(h)
	h.add_theme_constant_override("separation", 20); v.add_theme_constant_override("separation", 14)
	var chip := Button.new(); chip.custom_minimum_size = Vector2(400, 148); h.add_child(chip)
	Kit.skin(chip, Kit.CARD, Kit.PRESS, 42)
	var ch := HBoxContainer.new(); ch.mouse_filter = Control.MOUSE_FILTER_IGNORE; chip.add_child(ch)
	ch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); ch.offset_left = 34; ch.offset_right = -28
	var cl := Kit.text("Cavadinha", 42); cl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; ch.add_child(cl)
	var tg := Kit.Toggle.new(aim_chip); ch.add_child(tg)
	chip.pressed.connect(func(): aim_chip = not aim_chip; tg.flip(aim_chip); _draw_aim())
	if mode == "freekick": h.remove_child(chip); chip.queue_free()
	var go := _button("Chutar", _shoot_aim, true); go.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(go)
	if size.y > size.x:
		p.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		p.offset_left = 30; p.offset_right = -30; p.offset_top = -30; p.offset_bottom = -30; p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	else:
		p.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		p.offset_left = -790; p.offset_right = -30; p.offset_top = -30; p.offset_bottom = -30; p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hint_label.text = ""
	if mode == "freekick": _goal_pad(size)
	_draw_aim()

## o caminho escolhido bate na barreira?
func _hits_wall(target: Vector3, power: float, curve: float) -> bool:
	if not wall.visible: return false
	var f := _flight(target, power, false); var last := spot
	for i in range(1, 61):
		var s := i / 60.0; var q: Vector3 = spot.lerp(f.target, s); q.y += f.arc * 4.0 * s * (1.0 - s); q += Basis(Vector3.UP, heading).x * curve * sin(PI * s)
		if wall.blocks(last, q, s * f.dur if cfg.d.fk_jump else 0.0): return true
		last = q
	return false

func _goal_pad(size: Vector2) -> void:
	pad = GoalPad.new(); root.add_child(pad); var tall := size.y > size.x
	var w := minf(size.x - 60.0, 960.0) if tall else 790.0
	pad.size = Vector2(w, GoalPad.height_for(w)); pad.position = Vector2((size.x - w) / 2.0, 290) if tall else Vector2(size.x - w - 30, 30)
	pad.target = target_pos if target_ring.visible else Vector3.INF
	pad.keeper_x = keeper.position.x if keeper.visible else INF; pad.has_wall = wall.visible
	if wall.visible: # sombra da barreira projetada no gol, vista da bola
		var xs: Array = []
		for o in [wall.offset_of(0) - 0.3, wall.offset_of(wall.count - 1) + 0.3]:
			var q: Vector3 = wall.origin + wall.ahead * 9.15 + wall.along * o; xs.append(spot.x + (q.x - spot.x) * spot.z / (spot.z - q.z))
		pad.shade = Vector2(xs.min(), xs.max())
	pad.aimed.connect(func(p: Vector3): aim = p; _draw_aim())

func _shoot_aim() -> void:
	if state == "aim" and not cpu_turn: kick(aim, aim_power, aim_curve * _bend(), aim_chip and mode != "freekick")

func _draw_aim() -> void:
	var hits_wall := mode == "freekick" and _hits_wall(aim, aim_power, aim_curve * _bend())
	_draw_guide(aim, aim_power, aim_curve * _bend(), aim_chip and mode != "freekick", hits_wall)
	if pad and is_instance_valid(pad): pad.aim = _flight(aim, aim_power, false).target; pad.blocked = hits_wall; pad.queue_redraw()

## seta da trajetória prevista (sem o vento, que o jogador precisa compensar)
func _draw_guide(target: Vector3, power: float, curve: float, chip: bool, warn := false) -> void:
	guide_mesh.clear_surfaces()
	var f := _flight(target, power, chip)
	var path := func(s: float) -> Vector3:
		var q: Vector3 = spot.lerp(f.target, s)
		q.y += f.arc * 4.0 * s * (1.0 - s)
		q += Basis(Vector3.UP, heading).x * curve * sin(PI * s)
		return q
	var last := 0.95 if cfg.d.aim_help else 0.45
	var col := YELLOW.lerp(Color("ff3b1f"), clampf((power - 0.65) / 0.35, 0.0, 1.0))
	if sky_now == 2: col = Color("1238e0")   # amarelo some no branco da neve
	if mode == "freekick": col = Color("ff3b2f") if warn else (Color("1238e0") if sky_now == 2 else YELLOW)   # vermelha: vai parar na barreira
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
	if mode == "cup" and not cpu_turn: err *= 1.0 - float(cup.skills(0)[0]) * 0.035   # pontaria do time
	if mode == "freekick": err = 0.03 + maxf(power - 0.7, 0.0) * 0.25   # de longe a mira já é difícil: a bola vai onde foi apontada
	target.x += randf_range(-err, err); target.y = maxf(target.y + randf_range(-err, err)*0.6, 0.11)
	var dur: float = f.dur
	var arc: float = f.arc
	guide_mesh.clear_surfaces()
	if aim_box: aim_box.visible = false
	if pad and is_instance_valid(pad): pad.visible = false
	shot = {"target": target, "dur": dur, "curve": curve, "arc": arc, "power": power,
		"chip": chip and mode != "freekick", "saved": false, "done": false, "result": "", "vel": Vector3.ZERO, "keeper": _keeper_plan(target, dur, chip)}
	state = "run"; t = 0.0; keeper_t = 0.0; sfx.mood(1.2)
	kicker.play("kick", 0.25)
	if hint_label: hint_label.text = ""

func _keeper_plan(target: Vector3, dur: float, chip: bool) -> Dictionary:
	# no campeonato, o chute do rival fica mais difícil de defender a cada fase
	var lvl: float = (1.0 - cup.stage_bonus() * 0.12 + float(cup.skills(0)[2]) * 0.07 if mode == "cup" else 1.0) if cpu_turn else _level()
	var read: bool = randf() < _by([0.3, 0.5, 0.72, 0.84], lvl)
	if chip: read = randf() < (_by([0.15, 0.28, 0.42, 0.5], lvl) if mode == "cup" and not cpu_turn else 0.25)
	var g := Vector2(target.x, target.y)
	if mode == "freekick": return _use_habit(_keeper_plan_foul(g, dur, int(lvl)), target, dur, false, lvl)
	if not read: g = Vector2(randf_range(-3.0, 3.0), randf_range(0.2, 2.0))
	var side := signf(g.x) if absf(g.x) > 0.7 else 0.0
	var plan := {"goal": Vector2(clampf(g.x, -3.0, 3.0), clampf(g.y, 0.1, 2.2)), "side": side,
		"delay": _by([0.2, 0.12, 0.04, 0.02], lvl), "reach": _by([0.34, 0.42, 0.5, 0.55], lvl), "time": clampf(dur, 0.42, 0.7)}
	if mode == "cup" and not cpu_turn: # chute potente: o goleiro sai atrasado e alcança menos
		var pw := float(cup.skills(0)[1]); plan.delay += pw * 0.0008; plan.reach -= pw * 0.0010
	return _use_habit(plan, target, dur, chip, lvl)

## O goleiro guarda as últimas 8 cobranças. Quanto mais o jogador repete o canto, mais ele aposta nesse canto
## e sai antes; quem muda o lado pega o goleiro no contrapé. Devolve o canto preferido e a confiança (0 a 1).
func _habit() -> Dictionary:
	var best := {"at": Vector2.ZERO, "trust": 0.0, "chips": 0.0}
	if not cfg.d.gk_learn or habits.size() < 2: return best
	var total := 0.0; var chips := 0.0; var top := 0.0; var count := 0
	for i in habits.size():
		var w := pow(0.86, habits.size() - 1 - i); total += w
		if habits[i].chip: chips += w
		var sum := 0.0; var n := 0; var mean := Vector2.ZERO
		for j in habits.size():
			var d: Vector2 = habits[j].at - habits[i].at
			if absf(d.x) < 1.2 and absf(d.y) < 1.1: var wj := pow(0.86, habits.size() - 1 - j); sum += wj; n += 1; mean += habits[j].at * wj
		if sum > top: top = sum; count = n; best.at = mean / sum
	best.trust = clampf((count - 1) / 4.0, 0.0, 1.0) * top / total
	best.chips = clampf((habits.filter(func(h): return h.chip).size() - 1) / 3.0, 0.0, 1.0) * chips / total
	return best

func _use_habit(plan: Dictionary, target: Vector3, dur: float, chip: bool, lvl: float) -> Dictionary:
	outed = false
	if cpu_turn or not keeper.visible or not score_label: return plan
	var h := _habit(); var skill := lerpf(0.72, 1.0, clampf(lvl / 2.0, 0.0, 1.0)); var home := keeper.position.x if mode == "freekick" else 0.0
	habits.append({"at": Vector2(target.x, target.y), "chip": chip and mode != "freekick"})
	if habits.size() > 8: habits.pop_front()
	if randf() < h.chips * skill and mode != "freekick":
		# conhece a cavadinha: espera em pé e só sai quando vê a bola
		if not chip: return {"goal": Vector2(0, 1.0), "side": 0.0, "delay": 0.25, "reach": plan.reach, "time": 0.6}
		outed = true
		return {"goal": Vector2(clampf(target.x, -3.0, 3.0), clampf(target.y, 0.1, 2.2)), "side": signf(target.x) if absf(target.x) > 0.7 else 0.0, "delay": maxf(dur - 0.68, 0.0), "reach": plan.reach + 0.08, "time": 0.62}
	if randf() < h.trust * skill:
		var at: Vector2 = h.at; at.x = clampf(at.x - home, -3.3, 3.3); outed = at.distance_to(Vector2(target.x - home, target.y)) < 1.3
		plan.goal = Vector2(at.x, clampf(at.y, 0.1, 2.2)); plan.side = signf(at.x) if absf(at.x) > 0.7 else 0.0
		if mode == "freekick": plan.delay = maxf(dur - plan.time - 0.05, 0.0)
		else: plan.delay *= 0.3
		plan.reach += 0.07 * h.trust
	return plan

## chute de longe: o goleiro tem tempo de ver a bola, e o que muda é o quanto demora a sair
func _keeper_plan_foul(g: Vector2, dur: float, lvl: int) -> Dictionary:
	var home := keeper.position.x
	if randf() > [0.25, 0.55, 0.80][lvl]: g += Vector2(randf_range(-1.6, 1.6), randf_range(-0.7, 0.7))
	var rel := clampf(clampf(g.x, -3.3, 3.3) - home, -3.5, 3.5)
	var time := 0.60
	return {"goal": Vector2(rel, clampf(g.y, 0.1, 2.2)), "side": signf(rel) if absf(rel) > 0.7 else 0.0,
		"delay": maxf(dur - time - 0.03, 0.0) + randf_range([0.10, 0.02, 0.0][lvl], [0.58, 0.38, 0.26][lvl]), "reach": [0.24, 0.34, 0.42][lvl], "time": time}

func _path(s: float) -> Vector3:
	var p := spot.lerp(shot.target, s)
	p.y += shot.arc * 4.0 * s * (1.0 - s)
	p += Basis(Vector3.UP, heading).x * shot.curve * sin(PI * s)   # efeito: de lado em relação ao chute
	p.x += wind * s * s
	return p

## modos em que só o jogador bate, cada um com suas opções
func _series() -> bool: return mode in ["training", "freekick"]
func _opt(key: String): return cfg.d[("fk_" if mode == "freekick" else "tr_") + key]
func _bend() -> float: return 2.2 * _reach() if mode == "freekick" else 1.0
func _reach() -> float: return _distance() / 25.0
func _kicks() -> int: return 5 if mode == "cup" else cfg.d.kicks
func _level() -> float: return cup.level() if mode == "cup" else float(cfg.d.difficulty)
## valor de uma tabela por nível, com meio-termo entre os níveis
func _by(table: Array, l: float) -> float: return lerpf(table[int(l)], table[mini(int(l) + 1, table.size() - 1)], l - int(l))

func _has_keeper() -> bool:
	return not _series() or _opt("keeper") or not score_label

func _move_keeper(time: float) -> void:
	var k: Dictionary = shot.keeper
	var g: Vector2 = k.goal
	var now: float = time - k.delay
	if now < 0.0 or not keeper.visible: return
	var u := clampf(now / k.time, 0.0, 1.0)
	if not k.has("started"):
		k.started = true
		var n: String = "jump" if g.y > 1.45 else "low"
		if k.side != 0.0: n = "dive_l" if k.side > 0.0 else "dive_r"
		keeper.play(n, 0.10, {"jump": 0.42, "low": 0.34}.get(n, 0.52) / k.time)
	# solta o ritmo normal depois do alcance máximo
	if u >= 1.0: keeper.rate = 1.0
	var e := smoothstep(0.0, 1.0, pow(u, 0.75))
	if k.side == 0.0:
		var hop := maxf(g.y - 1.75, 0.0) * sin(PI * clampf(now / (k.time * 1.5), 0.0, 1.0))
		keeper.pivot.position = Vector3(g.x * e, 1.0 + hop, 0)
		return
	var high := clampf(g.y / 2.2, 0.0, 1.0)
	var top := lerpf(86.0, 50.0, high)
	var reach := Vector2(maxf(absf(g.x) - 1.12 * sin(deg_to_rad(top)), 0.3), clampf(g.y - 1.12 * cos(deg_to_rad(top)), 0.34, 1.5))
	var ang := top * e
	var pos := Vector2(reach.x * e, lerpf(1.0, reach.y, e) + 0.16 * sin(PI * u))
	if u >= 1.0:
		# queda livre até o corpo encostar no gramado, com leve deslize
		var f: float = now - k.time
		var fall := sqrt(2.0 * maxf(reach.y - LAID, 0.0) / 9.8) + 0.02
		var w := clampf(f / fall, 0.0, 1.0)
		pos.y = lerpf(reach.y, LAID, w * w)
		pos.x += 0.55 * (1.0 - exp(-f * 3.0))
		ang = lerpf(top, 78.0, smoothstep(0.0, 1.0, w))
	keeper.pivot.rotation.z = -k.side * deg_to_rad(ang)
	keeper.pivot.position = Vector3(k.side * pos.x, pos.y, 0)

func _keeper_hit(p: Vector3) -> bool:
	if not keeper.visible: return false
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
	if goal: world.cheer(); shot.goal = true
	if _series() and goal and target_ring.visible and Vector2(ball.position.x - target_pos.x, ball.position.y - target_pos.y).length() < 0.55:
		hits += 1; result = "NO ALVO!"; shot.result = result
	if cpu_turn: cpu.append(goal)
	else:
		me.append(goal); streak = streak + 1 if goal else 0
		if goal:
			var won := Ranking.goal_points(Vector2(ball.position.x, ball.position.y), result == "NO ALVO!", shot.chip, streak, cfg.d.difficulty, keeper.visible, wall.count, _series() and _distance() >= 28.0)
			# série livre não tem fim: só as primeiras 20 valem, para o Top 10 continuar justo
			var counts: bool = not _series() or _opt("kicks") > 0 or me.size() <= Ranking.FREE_KICKS
			if counts: points += won.points
			if mode == "cup": won = {}
			if hint_label and not counts: hint_label.text = "Na série livre, valem pontos as %d primeiras cobranças" % Ranking.FREE_KICKS
			elif hint_label and not won.is_empty(): hint_label.text = "+%d pontos%s" % [won.points, "" if won.notes.is_empty() else "\n" + ", ".join(won.notes).capitalize().substr(0, 1) + ", ".join(won.notes).substr(1)]
		if score_label:
			var bp := ball.position
			_toast(deeds.on_kick({"goal": goal, "keeper": keeper.visible, "mode": mode, "chip": shot.chip, "angle": absf(bp.x) > 2.5 and bp.y > 1.6, "has_target": target_ring.visible,
				"on_target": result == "NO ALVO!", "level": _level(), "wall": wall.count, "bend": shot.curve / _bend(), "distance": _distance()}))
	if msg_label: msg_label.text = result
	# som do lance e reação da torcida: festa no meu gol, alívio na defesa do rival, lamento no quase
	if result == "NA TRAVE!": sfx.play("post")
	elif result == "DEFENDEU!": sfx.play("glove")
	elif result == "NA BARREIRA!": sfx.play("bounce", 6.0)
	if goal: sfx.play("goal", -9.0 if cpu_turn else 0.0); sfx.mood(0.8 if cpu_turn else 2.0)
	elif cpu_turn: sfx.play("cheer"); sfx.play("clap"); sfx.mood(1.0)
	else: sfx.play("ooh", 0.0 if result in ["NA TRAVE!", "DEFENDEU!"] else -4.0); sfx.mood(0.3)
	if mode == "cup" and cup.d.active: cup.d.live = {"me": me.duplicate(), "cpu": cpu.duplicate()}; cup.save_file()   # cada cobrança fica salva
	if cfg.d.vibration: Input.vibrate_handheld(220 if goal else 80)
	_score()

func winner() -> int:
	var n := _kicks()
	var a := me.count(true); var b := cpu.count(true)
	if me.size() <= n and cpu.size() <= n:
		if a > b + (n - cpu.size()): return 1
		if b > a + (n - me.size()): return -1
		if me.size() == n and cpu.size() == n:
			if a != b: return signi(a - b)
			return 2 if mode != "cup" and not cfg.d.sudden else 0   # no campeonato sempre há um vencedor
		return 0
	if me.size() == cpu.size() and a != b: return signi(a - b)
	return 0

func _end_training() -> void:
	var goals := me.count(true)
	_show_result("Fim da série", "%d gols em %d cobranças (%d%%)" % [goals, me.size(), roundi(100.0 * goals / me.size())], false)

## resultado com pontos e colocação no Top 10
func _show_result(title: String, detail: String, won: bool) -> void:
	var final := Ranking.final_points(mode, points, won)
	var date := Time.get_date_dict_from_system()
	var place := 0
	if mode == "shootout" or me.size() >= Ranking.MIN_KICKS:
		place = rank.add(mode, {"name": cfg.d.player, "points": final, "goals": me.count(true), "kicks": me.size(),
			"level": cfg.d.difficulty if _has_keeper() else -1, "date": "%02d/%02d/%d" % [date.day, date.month, date.year]})
	last_place = {"shootout": 0, "training": 0, "freekick": 0}; last_place[mode] = place; rank_mode = mode
	_clear(); state = "over"; target_ring.visible = false
	var v := _panel(860)
	v.add_child(_label(title, 96, YELLOW)); v.add_child(_label(detail, 44))
	if _series() and _opt("targets"): v.add_child(_label("No alvo: %d" % hits, 42))
	v.add_child(_label("%d pontos" % final, 84))
	if final != points: v.add_child(_label("%d nas cobranças + %d pela vitória" % [points, final - points], 38, Kit.MUTED))
	_unlocked(v)
	if place > 0:
		v.add_child(_label("Novo recorde!" if place == 1 else "%dº lugar no Top 10" % place, 48, Color("2ecc8f")))
		var b := _button("Nome no ranking: " + cfg.d.player, func(): pass); b.pressed.connect(_edit_player.bind(b, place)); v.add_child(b)
	v.add_child(_button("Jogar de novo" if mode == "shootout" else "Repetir", start.bind(mode), true))
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 20); v.add_child(h)
	for o in [["Ver Top 10", show_ranking], ["Início", show_menu]]:
		var b2 := _button(o[0], o[1]); b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(b2)

func _edit_player(b: Button, place: int) -> void:
	_name_sheet("Nome no ranking", cfg.d.player, func(n: String):
		cfg.d.player = n; cfg.save_file(); rank.rename(mode, place, n); b.text = "Nome no ranking: " + n, 18)

func show_ranking() -> void:
	var v := _screen("ranking", "Top 10")
	var tabs := HBoxContainer.new(); tabs.add_theme_constant_override("separation", 20); v.add_child(tabs)
	for o in [["shootout", "Disputa"], ["training", "Pênaltis"], ["freekick", "Faltas"]]:
		var b := _button(o[1], func(): rank_mode = o[0]; show_ranking(), rank_mode == o[0])
		b.name = "tab_" + o[0]; b.custom_minimum_size.y = 120; b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tabs.add_child(b)
	var list: Array = rank.lists[rank_mode]
	var one := Kit.stack(36); _scroll(v).add_child(one)
	if list.is_empty():
		one.add_child(Kit.gap(60))
		var e := Kit.text("Ainda não há pontuações aqui.\n" + ("Termine uma disputa para entrar no ranking." if rank_mode == "shootout" else "Faça uma série de pelo menos 5 cobranças para entrar no ranking."), 46, Kit.MUTED)
		e.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; e.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; one.add_child(e)
	else:
		var g := Kit.group(one)
		for i in list.size(): _rank_row(g, i + 1, list[i])
		var note := Kit.text("Total de pontos da disputa, mais 300 pela vitória." if rank_mode == "shootout" else "Total de pontos da série. Na série livre, valem as 20 primeiras cobranças.", 36, Kit.MUTED)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; one.add_child(note)
		one.add_child(_button("Zerar este ranking", func(): _ask("Apagar este Top 10?", "Apagar", func(): rank.clear(rank_mode); last_place[rank_mode] = 0; show_ranking())))
	_drag_through(one)

## arrasto da rolagem funciona mesmo começando sobre um botão
func _drag_through(n: Node) -> void:
	if n is Button: n.mouse_filter = Control.MOUSE_FILTER_PASS
	for c in n.get_children(): _drag_through(c)

func _rank_row(g: VBoxContainer, place: int, e: Dictionary) -> void:
	var h := Kit.row(g, "pos%d" % place, "", "", func(): pass)
	h.get_parent().custom_minimum_size.y = 166
	h.get_child(0).queue_free(); h.remove_child(h.get_child(0))
	var medal: Color = {1: YELLOW, 2: Color("cfd8e6"), 3: Color("e39a5b")}.get(place, Kit.MUTED)
	var n := Kit.text(str(place), 72 if place < 4 else 58, medal, "title"); n.custom_minimum_size.x = 84
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; h.add_child(n)
	var col := Kit.stack(0); col.alignment = BoxContainer.ALIGNMENT_CENTER; h.add_child(col)
	var mine: bool = place == last_place[rank_mode]
	var name := Kit.text(str(e.name), 48, YELLOW if mine else Color.WHITE, "bold"); name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; col.add_child(name)
	var level: int = int(e.get("level", 1))
	var d := Kit.text("%d/%d gols, %s, %s" % [int(e.get("goals", 0)), int(e.get("kicks", 0)), "sem goleiro" if level < 0 else ["fácil","médio","difícil"][clampi(level, 0, 2)], str(e.get("date", ""))], 34, Kit.MUTED)
	d.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; col.add_child(d)
	h.add_child(Kit.text(str(int(e.points)), 62, YELLOW if mine else Color.WHITE, "title"))

func _next() -> void:
	if state != "result": return
	if not _series():
		var w := winner()
		if w != 0:
			if mode == "cup": _cup_result(w); return
			deeds.on_match(w == 1, not me.has(false)); cup.record(me, cpu, w, cfg.d.away, false)
			_show_result({1:"Vitória!", -1:"Derrota", 2:"Empate"}[w], "%s %d x %d %s" % [cfg.d.home, me.count(true), cpu.count(true), cfg.d.away], w == 1)
			return
		cpu_turn = not cpu_turn
	elif _opt("kicks") > 0 and me.size() >= _opt("kicks"):
		_end_training()
		return
	state = "aim"; reset_kick()

func _process(dt: float) -> void:
	if pause_box: return
	keeper.advance(dt); kicker.advance(dt); wall.advance(dt)
	if state == "intro":
		intro_t += dt
		var k := smoothstep(0.0, 1.0, minf(intro_t / 4.0, 1.0))
		cam.position = Vector3(lerpf(7.0, 0.0, k), lerpf(0.6, 2.25, k), lerpf(13.0, 18.4, k))
		cam.look_at(Vector3(0, lerpf(0.6, 0.55, k), lerpf(9.0, 4.0, k)))
		if intro_t > 4.4: show_menu()
		return
	if state == "net": _demo(dt)
	if state == "gear":
		if gear_tab == "ball": ball.rotate_y(dt * 0.9)
		else: kicker.rotation.y += dt * 0.7
	if state in ["champion", "cup_over"] and trophy.visible:
		intro_t += dt; _hold_trophy(); _frame_trophy()
		if kicker.clip.name == "lift" and kicker.time >= kicker.length("lift") - 0.02: kicker.play("hold", 0.25, 1.0, true, true)
	if shot.is_empty(): return
	t += dt
	if state == "run":
		if t >= kicker.event_time("kick"):
			state = "fly"; t = 0.0; sfx.play("kick"); world.divot()
			if mode == "freekick" and cfg.d.fk_jump: wall.jump()
		return
	keeper_t += dt
	_move_keeper(keeper_t)
	if keeper.visible and shot.keeper.has("started"): keeper.rest_on_ground()
	_follow_ball(dt)
	if state == "fly":
		var s: float = t / shot.dur
		var p := _path(minf(s, 1.0))
		var from := ball.position; ball.position = p; ball.rotate_x(-dt * 22.0); ball.rotate_y(dt * shot.curve * 9.0)
		if wall.visible and wall.blocks(from, p):
			shot.vel = -wall.ahead * randf_range(3.0, 6.0) + wall.along * randf_range(-2.5, 2.5) + Vector3(0, randf_range(1.5, 3.5), 0)
			_finish("NA BARREIRA!", false); state = "result"; t = 0.0
		elif not shot.saved and p.z < 0.75 and p.z > 0.0 and _keeper_hit(p):
			shot.saved = true
			shot.vel = Vector3(signf(p.x - keeper.pivot.global_position.x)*3.0, 2.0, 5.0)
			_finish("DEFENDEU!", false); state = "result"; t = 0.0
			if outed and hint_label and not cpu_turn: hint_label.text = "O goleiro já conhece seu canto. Mude a cobrança!"
		elif s >= 1.0:
			var inside := absf(p.x) < 3.55 and p.y < 2.33
			if _frame_hit(p):
				shot.vel = Vector3(p.x*0.8, 1.5, 6.0); _finish("NA TRAVE!", false)
			elif inside:
				var into: Vector3 = (p - _path(0.97)) / (0.03*shot.dur)
				shot.vel = into.normalized() * clampf(into.length() * 0.85, 7.0, 19.0); _finish("GOOOL!", true)
			else:
				shot.vel = (p - _path(0.97)) / (0.03*shot.dur); _finish("PRA FORA!", false)
			state = "result"; t = 0.0
	elif state == "result":
		if t > 0.35 and not shot.has("reacted"):
			shot.reacted = true
			kicker.play("celebrate" if shot.result in ["GOOOL!", "NO ALVO!"] else "regret", 0.45, 1.0, false, true)
		var v: Vector3 = shot.vel
		v.y -= 9.8 * dt
		var before_move := ball.position; ball.position += v * dt
		if not shot.has("goal"): v = _outside(before_move, v)
		if shot.has("goal"):
			var before: bool = shot.has("caught")
			v = world.net.catch_ball(ball, v, shot)
			if not before and shot.has("caught"): sfx.play("net")
		if ball.position.y < 0.11:
			if v.y < -2.2: sfx.play("bounce", linear_to_db(clampf(-v.y / 7.0, 0.15, 1.0)))
			ball.position.y = 0.11; v.y = absf(v.y)*0.45; v.x *= 0.85; v.z *= 0.85
		shot.vel = v
		if t > (3.7 if shot.has("goal") else 2.9): _next()   # tempo para ver a rede balançar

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
		if not s.is_empty(): _draw_guide(s.target, s.power, s.curve, cfg.d.chip, mode == "freekick" and _hits_wall(s.target, s.power, s.curve))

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
		"curve": clampf(-bend / h * 9.0, -1.4, 1.4) * _bend()}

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
			_process(1.0/60.0); guard += 1
		tally[shot.result] = tally.get(shot.result, 0) + 1
	print("RESULTADOS ", tally)
	# o corpo do goleiro nunca pode saltar de um quadro para o outro
	var jump := 0.0
	for i in 12:
		cpu_turn = false; state = "aim"; reset_kick()
		kick(Vector3(randf_range(-3.4,3.4), randf_range(0.2,2.2), 0), 0.6, 0.0, false)
		var last := keeper.pivot.position; var frames := 0
		while state != "aim" and frames < 400:
			if state == "result" and t > 2.7: break
			_process(1.0/60.0); frames += 1
			jump = maxf(jump, keeper.pivot.position.distance_to(last)); last = keeper.pivot.position
		assert(keeper.pivot.position.y < 1.05)
	print("MAIOR PASSO DO GOLEIRO POR QUADRO %.3f m" % jump)
	assert(jump < 0.2)
	# só cobranças: sem goleiro não há defesa, o rival nunca bate e a série termina
	cfg.d.tr_keeper = false; cfg.d.tr_kicks = 5; cfg.d.tr_targets = true; start("training")
	for i in 5:
		assert(state == "aim" and not cpu_turn and not keeper.visible and target_ring.visible)
		kick(target_pos, 0.5, 0.0, false)
		var g2 := 0
		while me.size() == i and g2 < 600: _process(1.0/60.0); g2 += 1
		assert(shot.result != "DEFENDEU!")
		while state == "result" and g2 < 900: _process(1.0/60.0); g2 += 1
	# a bola nunca atravessa a rede, em nenhum formato ou balanço, e a rede se mexe
	var reach := 0.0
	for shp in 3:
		for sw in 16:
			cfg.d.net_shape = shp; cfg.d.net_sway = sw % 4; cfg.d.net_force = sw / 4; apply_settings(); var was := Vector3.ZERO
			for x in [-3.3, -1.0, 0.4, 3.3]:
				ball.position = Vector3(x, 1.6, 0); var c := {}; var vel := Vector3(x * 1.2, 1.0, -16.0); var peak := 0.0
				for i in 180:
					vel.y -= 9.8 / 60.0; ball.position += vel / 60.0; world.net._process(1.0 / 60.0)
					vel = world.net.catch_ball(ball, vel, c); peak = maxf(peak, world.net.push())
					if i > 12 and ball.position.distance_to(was) > 0.36: push_error("BOLA SALTOU %.2f m %s %s" % [ball.position.distance_to(was), shp, sw])
					was = ball.position
					if ball.position.y < 0.11: ball.position.y = 0.11; vel.y = absf(vel.y) * 0.4; vel.x *= 0.85; vel.z *= 0.85
					if ball.position.z < -3.7 or absf(ball.position.x) > 5.3: push_error("BOLA ATRAVESSOU %s %s" % [shp, sw])
				if not c.has("caught") or peak < 0.03: push_error("REDE PARADA %s %s %s" % [shp, sw, x])
				if ball.position.y > 0.6 or ball.position.z > 1.0: push_error("BOLA PAROU FORA DO LUGAR %s" % ball.position)
				reach = maxf(reach, peak)
	cfg.d.net_shape = 0; cfg.d.net_sway = 0; cfg.d.net_force = 1; apply_settings()
	print("REDE OK, maior empurrão %.2f m" % reach)
	print("TREINO ", me, " no alvo ", hits, " estado ", state)
	assert(state == "over" and cpu.is_empty())
	# PART roda só uma parte dos testes, para dividir em dois processos
	var only := OS.get_environment("PART")
	for q in [["1", _test_ranking], ["1", _test_foul], ["1", _test_places], ["1", _test_cup], ["2", _test_groups], ["2", _test_trophies], ["3", _test_deeds], ["3", _test_learning], ["3", _test_outside], ["3", _test_guide]]:
		if only != "" and q[0] != only: continue
		var began := Time.get_ticks_msec(); q[1].call(); await get_tree().process_frame; await get_tree().process_frame   # libera as telas da memória
		print("tempo %s %d s" % [q[1].get_method(), (Time.get_ticks_msec() - began) / 1000])
	if only in ["1", "2", "3"]: get_tree().quit(); return
	cup.new_cup(); cup.set_name(3, "Minha Cidade FC"); var other := Cup.new(); other.load_file()
	if other.name_of(3) != "Minha Cidade FC" or other.tag_of(3) != "MCF": push_error("BOLA/NOMES %s" % other.tag_of(3))
	cup.finish_match(true, 4, 2); if cup.d.scores[0].has([]): push_error("BOLA/COPA placar faltando")
	cup.d.names = {}; cup.save_file()
	for dy in 2:
		for we in 3: cfg.d.day = dy; cfg.d.weather = we; apply_settings()
	cfg.d.day = 0; cfg.d.weather = 0; apply_settings()
	await _test_cast()
	mode = "shootout"; _clear(); _hud()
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

## visita cada tela (e pares de telas) e confere quem está em campo ao começar a partida
func _play_out(limit := 60000) -> void:
	var guard := 0
	while state in ["aim", "wait", "run", "fly", "result"] and guard < limit:
		if state == "aim" and not cpu_turn: kick(Vector3([-1, 1].pick_random() * 2.9, 1.0, 0), 0.6, 0.0, false)
		if state == "wait": _cpu_kick()
		_process(1.0/60.0); guard += 1

func _test_places() -> void:
	var fail := func(ok: bool, what: String): if not ok: push_error("BOLA/POSICAO: " + what)
	cfg.d.control = 0; cfg.d.fk_kicks = 0; cfg.d.fk_wall = 4; cfg.d.fk_keeper = false; cfg.d.fk_side = 5; cfg.d.wind = false
	for x in range(-34, 35, 2):
		for z in range(0, 45, 2):
			fail.call(PitchMap.allowed(PitchMap.nearest(Vector2(x, z))), "ponto fora %d %d" % [x, z])
	var full := get_viewport().get_visible_rect(); var out := {}
	for p in [Vector2(0,17.5), Vector2(0,21.5), Vector2(0,35), Vector2(-7,30), Vector2(9,23), Vector2(-20,26), Vector2(18,17.4), Vector2(-14,31)]:
		cfg.d.fk_x = p.x; cfg.d.fk_z = p.y; start("freekick")
		fail.call(Vector2(spot.x, spot.z).distance_to(p) < 0.6, "não saiu do ponto %s: %s" % [p, spot])
		for q in [spot, kicker.position + Vector3(0,1,0), Vector3(-3.72,0,0), Vector3(3.72,2.5,0), wall.origin + wall.ahead * 9.15 + Vector3(0,1,0)]:
			fail.call(not cam.is_position_behind(q) and full.has_point(cam.unproject_position(q)), "%s fora do quadro: %s" % [p, q])
		var over := 0; var low := 0
		for i in 10:
			for c in [[1.0, 1.6], [0.0, 0.4]]:
				state = "aim"; reset_kick(); aim_lift = c[0]; kick(Vector3(wall.side * 2.4, c[1], 0), 0.6, 0.0, false)
				var guard := 0
				while not shot.done and guard < 900: _process(1.0/60.0); guard += 1
				if c[0] == 1.0 and shot.result == "GOOOL!": over += 1
				if c[0] == 0.0 and shot.result == "NA BARREIRA!": low += 1
		out[str(p)] = [over, low]; fail.call(over >= 8 and low >= 9, "%s por cima %d, na barreira %d" % [p, over, low])
	cfg.d.fk_keeper = true; aim_lift = 0.55; cfg.d.fk_side = 2
	print("FALTA POSICOES ", out)

func _test_cup() -> void:
	var fail := func(ok: bool, what: String): if not ok: push_error("BOLA/COPA: " + what)
	var kept: Dictionary = cup.d.duplicate(true)
	# chave sempre completa e rivais cada vez mais fortes
	for i in 200:
		cup.new_cup(); var last := 0; var titles: int = cup.d.titles; var stop := randi() % 5
		for r in 4:
			fail.call(cup.rival() > 0 and cup.level() > 0.05 and (r == 0 or cup.rival() > last - 5), "rival %d fase %d" % [cup.rival(), r]); last = cup.rival()
			var again := Cup.new(); again.load_file(); fail.call(again.d.tree == cup.d.tree and again.d.slot == cup.d.slot and again.d.round == cup.d.round and again.d.active == cup.d.active, "gravação")
			if r == stop: cup.finish_match(false, 2, 4); break
			fail.call(cup.finish_match(true, 4, 2) == (r == 3), "campeão fora da final")
		fail.call(cup.champion() >= 0 and not cup.d.active and not cup.d.tree[3].has(-1), "chave incompleta")
		fail.call((cup.champion() == 0) == (stop == 4) and cup.d.titles == titles + (1 if stop == 4 else 0), "taças")
	# partidas de verdade em cada fase: aproveitamento meu e do rival
	var rates: Array = []; cup.d.grow = {}; cup.d.wins = {}; cup.d.points = 0
	for r in 4:
		cup.d.grow = {}; cup.new_cup()
		for q in r: cup.finish_match(true, 4, 2)
		mode = "cup"; var mine := 0; var his := 0; var top := 0
		for i in 80:
			cup.d.live = {}; start("cup"); kick(Vector3([-1,1].pick_random() * 2.9, 1.2, 0), 0.6, 0.0, false); var g := 0
			while not shot.done and g < 900: _process(1.0/60.0); g += 1
			if me[0]: mine += 1
			cup.d.live = {}; start("cup"); kick(Vector3([-1,1].pick_random() * 3.15, 1.95, 0), 0.7, 0.0, false); g = 0
			while not shot.done and g < 900: _process(1.0/60.0); g += 1
			if me[0]: top += 1
			cup.d.live = {}; start("cup"); cpu_turn = true; state = "aim"; reset_kick(); state = "wait"; _cpu_kick(); g = 0
			while not shot.done and g < 900: _process(1.0/60.0); g += 1
			if cpu[0]: his += 1
			cup.d.live = {}
		rates.append([roundi(mine / 0.8), roundi(top / 0.8), roundi(his / 0.8)])
	print("COPA gols por fase (canto, ângulo, rival) %% %s" % [rates])
	cup.new_cup(); var games := 0
	while cup.d.active and games < 6: start("cup"); _play_out(); games += 1; fail.call(state in ["cup_over", "champion"], "fim da partida %s" % state)
	cup.new_cup()
	for q in 3: cup.finish_match(true, 4, 2)
	start("cup"); me = [true,true,true,true]; cpu = [false,false,false]; state = "result"; _next()
	fail.call(state == "champion" and trophy.visible and kicker.is_visible_in_tree(), "cerimônia %s" % state)
	for i in 240: _process(1.0/60.0)
	fail.call(kicker.clip.name == "hold" and absf(trophy.global_position.x - kicker.position.x) < 0.4 and trophy.global_position.y > 1.6, "taça na mão %s" % trophy.global_position)
	_back(); fail.call(state == "cup" and not trophy.visible, "voltar da cerimônia")
	cup.d = kept; cup.save_file(); mode = "shootout"
	print("COPA OK")

func _shot_stats() -> void:
	cup.d.titles = 27; cup.d.played = 41; cup.d.stats = {"games": 212, "wins": 158, "losses": 54, "goals": 871, "shots": 1043, "against": 612, "faced": 1010, "run": 6, "best_run": 19, "sudden": 21, "perfect": 48, "sheets": 5, "best": [5, 0, "Trovão Real"]}; show_stats()

func _shot_room() -> void:
	_shot_stats(); await get_tree().process_frame; await get_tree().process_frame; scroller.scroll_vertical = 0 if wide else 760

func _shot_twice() -> void:
	cup.d.names = {"3": cup.name_of(4)}; show_names(); (scroller.find_child("team9", true, false) as Button).pressed.emit()
	var e: LineEdit = sheet.find_children("*", "LineEdit", true, false)[0]; e.text = cup.name_of(12); e.text_submitted.emit(e.text)

## nomes com o máximo de letras em todas as telas
func _shot_long() -> void:
	cfg.d.home = "Associação Atlética do Mundo"; cfg.d.away = "Esporte Clube Vila Esperança"
	for id in range(1, 64): cup.d.names[str(id)] = "União Esportiva Campo Grande"
	show_menu()

func _shot_groups() -> void:
	cup.new_groups()
	for i in 4: cup.finish_group([5,2,4,4][i], 3)
	show_cup()

func _test_trophies() -> void:
	var fail := func(ok: bool, what: String): if not ok: push_error("BOLA/TACAS: " + what)
	var kept: Dictionary = cup.d.duplicate(true); var names := {}; var size := Trophies.LIST.size()
	for n in range(0, 300):
		var sum := 0
		for i in size: sum += Trophies.won(i, n)
		fail.call(sum == n, "soma das taças com %d títulos: %d" % [n, sum])
		if n > 0: fail.call(Trophies.won(Trophies.model_of(n), n) == Trophies.won(Trophies.model_of(n), n - 1) + 1, "título %d" % n)
	fail.call(Trophies.model_of(4) == 0 and Trophies.model_of(5) == 1 and Trophies.model_of(size * 4) == size - 1 and Trophies.model_of(size * 4 + 1) == 0, "troca a cada 4 e recomeço")
	fail.call(Trophies.collected(8) == 2 and Trophies.collected(9) == 3 and Trophies.collected(500) == size, "modelos")
	# as mãos encostam nas laterais de cada taça, com os braços alcançando
	for i in size:
		names[_cup_name(i)] = true; fail.call(ResourceLoader.exists("res://assets/ui/cups/%02d.png" % i), "imagem %d" % i)
		cup.d.titles = i * 4 + 1; show_champion("5 x 3"); fail.call(trophy.model == i, "modelo na cerimônia %d" % i)
		for clip in ["lift", "hold"]:
			kicker.play(clip, 0.0, 1.0, true)
			for k in 24:
				kicker.advance(0.09); _hold_trophy()
				for sd in ["L", "R"]:
					var side := 1.0 if sd == "L" else -1.0; var b: int = kicker._bone("wrist." + sd); var m := Vector3(side, 1, 1); var p: Transform3D = kicker.pose[b]
					var palm: Vector3 = kicker.skel.global_transform * (p.origin + p.basis * (kicker.FINGERS * m * kicker.PALM_AT)); var goal := trophy.global_position + Vector3(side * trophy.grip[0], trophy.grip[1], 0)
					fail.call(palm.distance_to(goal) < 0.02, "mão %s longe da taça %d: %.3f" % [sd, i, palm.distance_to(goal)])
	fail.call(names.size() == size, "nomes repetidos")
	# goleiro: nada abaixo do gramado
	start("shootout")
	for g in [Vector2(2.9, 0.2), Vector2(-3.0, 1.0), Vector2(2.4, 2.1), Vector2(-1.0, 0.3), Vector2(0.2, 0.3), Vector2(0, 2.1)]:
		reset_kick(); shot = {"keeper": {"goal": g, "side": signf(g.x) if absf(g.x) > 0.7 else 0.0, "delay": 0.05, "reach": 0.4, "time": 0.5}}
		var low := 1.0
		for i in 190:
			keeper.advance(1.0 / 60.0); _move_keeper(i / 60.0)
			if shot.keeper.has("started"): keeper.rest_on_ground()
			for n in ["wrist.L", "wrist.R", "lowerarm01.L", "lowerarm01.R", "foot.L", "foot.R", "lowerleg01.L", "lowerleg01.R", "head"]: low = minf(low, (keeper.skel.global_transform * keeper.pose[keeper._bone(n)].origin).y)
		fail.call(low > 0.04, "goleiro no gramado em %s: %.3f" % [g, low])
		for sd in ["L", "R"]: # punho firme: a mão segue a linha do antebraço, salvo quando o gramado a empurra
			var w: int = keeper._bone("wrist." + sd); var bent: float = rad_to_deg((keeper.pose[w].origin - keeper.pose[keeper._bone("lowerarm01." + sd)].origin).angle_to(keeper.pose[w].basis * (keeper.FINGERS * Vector3(1 if sd == "L" else -1, 1, 1))))
			fail.call(bent < 15.0, "punho do goleiro dobrado %.0f graus em %s" % [bent, g])
		if absf(g.x) > 0.7:
			var gap: float = keeper.pose[keeper._bone("wrist.L")].origin.distance_to(keeper.pose[keeper._bone("wrist.R")].origin); fail.call(gap > 0.16, "mãos do goleiro juntas: %.2f" % gap)
	shot = {}
	# estatísticas
	cup.d.stats = {}; cup.record([true, true, false, true, true], [true, false, false, true, false], 1, "A", true); cup.record([true, false, false], [true, true, true], -1, "B", false); cup.record([true, true, true], [false, false, false], 1, "C", true)
	fail.call(cup.stat("games") == 3 and cup.stat("goals") == 8 and cup.stat("shots") == 11 and cup.stat("against") == 5 and cup.stat("run") == 1 and cup.stat("cup_wins") == 2 and cup.stat("sheets") == 1 and cup.d.stats.best == [3, 0, "C"], "contas %s" % [cup.d.stats])
	var c := Cup.new(); c.load_file(); fail.call(c.stat("goals") == 8 and int(c.d.stats.best[0]) == 3, "gravação"); cup.d.stats = c.d.stats; show_stats()
	show_challenges(); show_stats(); _back(); fail.call(state == "challenges", "voltar aos desafios"); show_cup(); show_stats(); _back(); fail.call(state in ["cup", "new_cup"], "voltar ao campeonato %s" % state)
	fail.call(up.tag_from(PackedStringArray(["Server: x", "location: https://github.com/a/b/releases/tag/v0.10.0-123\r"])) == "v0.10.0-123" and up.tag_from(PackedStringArray(["Server: x"])) == "", "versão pela página")
	cup.d = kept; cup.save_file(); mode = "shootout"; print("TACAS OK")

func _groups_for_test() -> void:
	if cup.d.groups.is_empty(): cup.new_groups()
	show_groups()

func _test_groups() -> void:
	var fail := func(ok: bool, what: String): if not ok: push_error("BOLA/GRUPOS: " + what)
	var kept: Dictionary = cup.d.duplicate(true); var tags := {}
	fail.call(Cup.TEAMS.size() == 64 and Cup.COLORS.size() == 64, "64 times")
	for t in Cup.TEAMS: fail.call(not tags.has(t[1]), "sigla repetida " + t[1]); tags[t[1]] = true
	# cada time enfrenta os outros sete uma vez
	var met := {}
	for day in 7:
		var seen := {}
		for f in Cup.fixtures(day): met[[mini(f[0], f[1]), maxi(f[0], f[1])]] = true; seen[f[0]] = true; seen[f[1]] = true
		fail.call(seen.size() == 8, "rodada %d" % day)
	fail.call(met.size() == 28, "confrontos %d" % met.size())
	var passed := 0; var spots := {}
	for i in 120:
		cup.d.grow = {}; cup.new_groups(); var all := {}
		for g in cup.d.groups:
			for id in g: all[id] = true
		fail.call(all.size() == 64, "times nos grupos")
		for day in 7:
			fail.call(cup.d.stage == "groups" and cup.rival() > 0, "rival na rodada %d" % day)
			var c := Cup.new(); c.load_file(); fail.call(c.d.gres == cup.d.gres and c.d.groups == cup.d.groups and c.d.gday == day and c.rival() == cup.rival(), "gravação da rodada %d" % day)
			var win := randf() < 0.6; cup.finish_group(5 if win else 2, 3)
			for g in 8:
				var tb := cup.table(g); fail.call(tb.all(func(t): return t.j == day + 1 and t.v + t.d == t.j and t.e == 0), "jogo sem vencedor")
				for k in 7: fail.call(tb[k].pts >= tb[k + 1].pts, "ordem da tabela")
		fail.call(cup.d.stage == "ko" and cup.d.tree[0].size() == 16, "oitavas")
		var uniq := {}; for id in cup.d.tree[0]: uniq[id] = true
		var should := {}; for g in 8: should[cup.table(g)[0].id] = true; should[cup.table(g)[1].id] = true
		fail.call(uniq.size() == 16 and uniq.has_all(should.keys()), "classificados")
		if cup.d.active:
			passed += 1; spots[cup.d.slot] = true; fail.call(cup.d.tree[0][cup.d.slot] == 0 and should.has(0), "minha vaga")
			while cup.d.active: cup.finish_match(true, 4, 2)
		else: fail.call(not should.has(0) and cup.champion() > 0, "eliminado no grupo")
	fail.call(passed > 20 and passed < 118, "classificações %d" % passed)
	# campeonato começado na 0.9.1, com empates gravados
	cup.new_groups(); cup.finish_group(4, 2); cup.finish_group(4, 2)
	for g in 8: cup.d.gres[g][0] = [[3, 3], [4, 4], [2, 2], [5, 5]]
	cup.save_file(); var older := Cup.new(); older.load_file(); var again := Cup.new(); again.load_file()
	fail.call(older.d.gres == again.d.gres and range(8).all(func(g): return older.table(g).all(func(t): return t.e == 0 and t.j == 2)) and older.table(older.my_group()).filter(func(t): return t.id == 0)[0].v == 2, "empates antigos")
	# 5 a 5 no grupo segue para a morte súbita
	cup.new_groups(); start("cup"); me.assign([true,true,true,true,true]); cpu.assign(me); fail.call(winner() == 0, "empate no grupo"); me.append(true); cpu.append(false); fail.call(winner() == 1, "morte súbita no grupo"); cup.d.live = {}
	# partida interrompida continua na mesma cobrança
	cup.new_groups(); cup.d.grow = {}; start("cup")
	while me.size() + cpu.size() < 3 and state != "cup_over":
		if state == "aim" and not cpu_turn: kick(Vector3(2.9, 1.0, 0), 0.6, 0.0, false)
		if state == "wait": _cpu_kick()
		_process(1.0/60.0)
	var a := me.duplicate(); var c2 := cpu.duplicate(); _back(); _close_pause(); show_cup(); fail.call(not cup.d.live.is_empty(), "partida não ficou salva")
	var disk := Cup.new(); disk.load_file(); cup.d = disk.d; start("cup")
	fail.call(me == a and cpu == c2 and cpu_turn == (a.size() > c2.size()), "retomar %s %s" % [me, cpu]); _play_out(); fail.call(state == "cup_over" and cup.d.gday == 1 and cup.d.live.is_empty(), "fim da retomada %s" % state)
	# campeonato inteiro pelo jogo
	for i in 6: start("cup"); _play_out()
	fail.call(cup.d.stage == "ko" and cup.d.gday == 7, "sete rodadas jogadas")
	# habilidades mudam o jogo
	var out: Array = []
	for lv in [0, 5, 10, 20]:
		cup.new_cup(); for q in 3: cup.finish_match(true, 4, 2)
		cup.d.tree[3][(cup.d.slot >> 3) ^ 1] = 13; cup.d.grow = {"0": [lv, lv, lv]}; var mine_ := 0; var his := 0   # sempre o mesmo rival
		for i in 150:
			start("cup"); kick(Vector3([-1,1].pick_random() * 3.3, 1.7, 0), 0.75, 0.0, false); var n := 0
			while not shot.done and n < 900: _process(1.0/60.0); n += 1
			mine_ += int(me[0]); cup.d.live = {}; start("cup"); cpu_turn = true; state = "aim"; reset_kick(); state = "wait"; _cpu_kick(); n = 0
			while not shot.done and n < 900: _process(1.0/60.0); n += 1
			his += int(cpu[0]); cup.d.live = {}
		out.append([roundi(mine_ / 1.5), roundi(his / 1.5)])
	print("GRUPOS passou %d de 120; final com habilidade 0, 5, 10, 20 (eu, rival) em porcento %s" % [passed, out])
	fail.call(out[3][0] > out[0][0] and out[3][1] < out[0][1], "habilidade sem efeito %s" % [out])
	# muitos campeonatos: rivais evoluem sem passar do teto
	cup.d.grow = {}; cup.d.wins = {}
	for i in 30:
		cup.new_groups()
		while cup.d.active:
			if cup.d.stage == "groups": cup.finish_group(5, 3)
			else: cup.finish_match(true, 5, 3)
	var tops: Array = range(1, 64).map(func(id): return cup.total(id)); fail.call(tops.max() <= 20.0 and tops.max() > 11.0, "evolução %s" % tops.max())
	cup.d.points = 1; cup.d.grow["0"] = [0, 0, 0]; fail.call(cup.upgrade(1) and not cup.upgrade(1) and cup.skills(0)[1] == 1.0, "ponto gasto")
	print("GRUPOS OK, mais forte após 30 campeonatos %.1f, mais fraco %.1f" % [tops.max(), tops.min()])
	# aleatório
	cfg.d.day = 2; cfg.d.weather = 3; var got := {}
	for i in 60: start("training"); got["%s%d" % [is_day, sky_now]] = true
	fail.call(got.size() == 6, "sorteio do clima %s" % [got]); cfg.d.day = 0; cfg.d.weather = 0; apply_settings()
	cup.d = kept; cup.save_file(); mode = "shootout"

func _test_learning() -> void:
	var fail := func(ok: bool, what: String): if not ok: push_error("BOLA/APRENDE: " + what)
	cfg.d.control = 0; cfg.d.tr_keeper = true; cfg.d.tr_kicks = 0; cfg.d.tr_targets = false; cfg.d.wind = false; var out := {}
	var shoot := func(p: Vector3, chip: bool) -> bool:
		state = "aim"; reset_kick(); kick(p, 0.62, 0.0, chip); var g := 0
		while not shot.done and g < 900: _process(1.0/60.0); g += 1
		return shot.has("goal")
	for learn in [true, false]:
		cfg.d.gk_learn = learn
		for lvl in 3:
			cfg.d.difficulty = lvl; var same := 0; var swap := 0; var chips := 0; var vary := 0; var spots := [Vector3(2.8,0.8,0), Vector3(-2.8,1.6,0), Vector3(-2.6,0.4,0), Vector3(2.7,1.9,0), Vector3(0.2,1.9,0)]
			for round_ in 24:
				start("training")
				for i in 6: shoot.call(Vector3(2.7, 0.9, 0), false)
				for i in 2: same += int(shoot.call(Vector3(2.7, 0.9, 0), false))
				swap += int(shoot.call(Vector3(-2.7, 0.9, 0), false))
				start("training")
				for i in 5: shoot.call(Vector3(-2.4, 1.2, 0), true)
				chips += int(shoot.call(Vector3(-2.4, 1.2, 0), true))
				start("training")
				for i in 5: vary += int(shoot.call(spots[(i * 2 + round_) % 5], false))
			out["%s %d" % ["liga" if learn else "desl", lvl]] = [roundi(same / 0.48), roundi(swap / 0.24), roundi(chips / 0.24), roundi(vary / 1.2)]
	print("APRENDE gols %% (repete, muda, cavadinha repetida, varia) %s" % [out])
	for lvl in 3: fail.call(out["liga %d" % lvl][0] < out["desl %d" % lvl][0] and out["liga %d" % lvl][1] > out["liga %d" % lvl][0] + 25, "nível %d" % lvl)
	cfg.d.gk_learn = true; cfg.d.difficulty = 1

func _test_outside() -> void:
	var fail := func(ok: bool, what: String): if not ok: push_error("BOLA/PLACA: " + what)
	mode = "shootout"; _clear(); _hud(); cpu_turn = false; var n := {"board": 0, "crowd": 0, "": 0}
	for x in range(-24, 25, 3):
		for vy in [-1.0, 1.0, 3.0, 5.0, 8.0]:
			for vz in [-9.0, -16.0, -24.0]:
				if absf(x) < 5 and vy < 3.0: continue
				ball.position = Vector3(x, 1.2 if vy > 0 else 0.6, 0); var v := Vector3(x * 0.05, vy, vz); var first := ""
				for i in 170:
					var was := ball.position; v.y -= 9.8 / 60.0; ball.position += v / 60.0
					var o: Dictionary = world.outside(was, ball, v); v = o.vel
					if first == "" and o.hit != "": first = o.hit
					if ball.position.y < 0.11: ball.position.y = 0.11; v.y = absf(v.y) * 0.45; v.x *= 0.85; v.z *= 0.85
					# nunca dentro da placa nem atravessando de um lado para o outro por baixo
					var p := ball.position
					if absf(p.z + 5.2) < 0.13 and p.y < 0.90: fail.call(false, "dentro da placa %s" % p); break
					if was.z > -5.0 and p.z < -5.3 and p.y < 0.9: fail.call(false, "atravessou %s > %s" % [was, p]); break
				n[first] += 1
				if ball.position.z < -26.0: fail.call(false, "sumiu na arquibancada %s" % ball.position)
	print("PLACAS ", n); fail.call(n.board > 20 and n.crowd > 20, "contatos %s" % n)

func _test_guide() -> void:
	# o aviso "vai bater na barreira" tem de acertar o que acontece
	var right := 0; var total := 0
	cfg.d.control = 0; cfg.d.fk_wall = 5; cfg.d.fk_keeper = false; cfg.d.fk_kicks = 0; cfg.d.wind = false
	for i in 160:
		cfg.d.fk_side = [0, 1, 3, 4][i % 4]; start("freekick"); if i % 4 == 0: me.append(true); reset_kick()
		aim_lift = randf(); var a := Vector3(randf_range(-3.2, 3.2), randf_range(0.3, 2.2), 0); var pw := randf_range(0.3, 0.75); var c := randf_range(-1.4, 1.4) * _bend()
		var warn := _hits_wall(a, pw, c); kick(a, pw, c, false); var g := 0
		while not shot.done and g < 900: _process(1.0/60.0); g += 1
		total += 1; right += int(warn == (shot.result == "NA BARREIRA!"))
	print("AVISO DA BARREIRA certo em %d de %d" % [right, total]); if right < total * 0.95: push_error("BOLA/AVISO %d de %d" % [right, total])
	if pad == null: start("freekick")
	if pad == null: push_error("BOLA/AVISO sem quadro de mira")
	cfg.d.fk_keeper = true; aim_lift = 0.55; cfg.d.fk_side = 2; cfg.d.fk_wall = 4

func _test_deeds() -> void:
	var fail := func(ok: bool, what: String): if not ok: push_error("BOLA/DESAFIO: " + what)
	var kept: Dictionary = deeds.count.duplicate(); deeds.count = {}
	var base := {"goal": true, "keeper": true, "mode": "training", "chip": false, "angle": true, "has_target": false, "on_target": false, "level": 1.0, "wall": 0, "bend": 0.0, "distance": 11.0}
	var by := func(x: Dictionary) -> Dictionary: var e := base.duplicate(); e.merge(x, true); return e
	fail.call(deeds.on_kick(by.call({"keeper": false})).is_empty() and deeds.count.get("gols", 0) == 0, "sem goleiro não vale")
	deeds.on_kick(base); deeds.on_kick(base); deeds.on_kick(by.call({"goal": false})); fail.call(deeds.count.angulo == 0, "sequência zera")
	for i in 2: deeds.on_kick(base)
	fail.call(not deeds.has_item("boot", 4) and deeds.on_kick(base).size() == 1 and deeds.has_item("boot", 4), "ângulo seguidos")
	fail.call(deeds.on_kick(by.call({"mode": "freekick", "wall": 5, "bend": 1.2, "distance": 29.0})).size() == 2, "falta: barreira e distância")
	for i in 10: deeds.on_kick(by.call({"chip": true, "level": 2.0, "has_target": true, "on_target": true, "mode": "freekick", "wall": 3, "bend": -1.0}))
	for i in 5: deeds.on_match(true, true)
	deeds.on_cup(1); deeds.on_cup(3)
	for i in 500: deeds.on_kick(by.call({"mode": "freekick", "wall": 5, "distance": 30.0, "level": 2.0}))
	for i in 50: deeds.on_match(true, true)
	for i in 96: deeds.on_cup(3, true)
	fail.call(deeds.total_done() == Challenges.LIST.size(), "faltaram desafios: %s" % [deeds.count])
	for k in Challenges.KINDS:
		for i in Challenges.KINDS[k][1].size():
			fail.call(deeds.has_item(k, i) and (i == 0) == deeds.key_for(k, i).is_empty(), "item sem desafio %s %d" % [k, i])
			cfg.d["gear_" + k] = i; gear_tab = k; show_gear(); fail.call(_gear(k) == i, "usar %s %d" % [k, i])
	var again := Challenges.new(); again.load_file(); fail.call(again.total_done() == Challenges.LIST.size(), "gravação")
	deeds.count = {}; fail.call(_gear("ball") == 0, "item bloqueado não pode ficar em uso")
	for k in Challenges.KINDS: cfg.d["gear_" + k] = 0
	# pelo jogo: gol de falta com 5 na barreira
	cfg.d.fk_wall = 5; cfg.d.fk_side = 1; var tries := 0; start("freekick")
	while deeds.count.get("barreira", 0) == 0 and tries < 60:
		state = "aim"; reset_kick(); aim_lift = 0.9; kick(Vector3(3.1, 1.8, 0), 0.75, 1.0, false); var g := 0
		while not shot.done and g < 900: _process(1.0/60.0); g += 1
		tries += 1
	fail.call(deeds.has_item("ball", 2), "barreira pelo jogo"); show_challenges()
	cfg.d.fk_wall = 4; aim_lift = 0.55; deeds.count = kept; deeds.save_file(); deeds.fresh = []
	print("DESAFIOS OK")

func _test_foul() -> void:
	var fail := func(ok: bool, what: String): if not ok: push_error("BOLA/FALTA: " + what)
	cfg.d.control = 0; cfg.d.fk_kicks = 0; cfg.d.fk_wall = 5; cfg.d.fk_jump = true; cfg.d.fk_keeper = false; cfg.d.wind = false
	var seen := {}
	for side in [0, 1]:
		cfg.d.fk_side = side; start("freekick")
		var sg := -1.0 if side == 0 else 1.0
		fail.call(signf(spot.x) == sg and absf(spot.x) < 20.16 and spot.z > 16.5, "lado %s" % spot)
		# bola, batedor, barreira e as duas traves dentro do quadro
		var full := get_viewport().get_visible_rect()
		for p in [spot, kicker.position + Vector3(0,1,0), Vector3(-3.72,0,0), Vector3(3.72,2.5,0), wall.origin + wall.ahead * 9.15 + Vector3(0,1,0)]:
			fail.call(not cam.is_position_behind(p) and full.has_point(cam.unproject_position(p)), "fora do quadro: %s" % p)
		# o pé encontra a bola
		kicker.play("kick", 0.0); kicker.advance(kicker.event_time("kick"))
		var toe: Vector3 = kicker.skel.global_transform * kicker.event_point("kick")
		fail.call(Vector2(toe.x - spot.x, toe.z - spot.z).length() < 0.25, "pé longe da bola %.2f" % Vector2(toe.x - spot.x, toe.z - spot.z).length())
		for c in [["rasteiro", Vector3(sg * 2.8, 0.4, 0), 0.0, 0.0, "NA BARREIRA!"], ["por cima", Vector3(sg * 2.8, 1.6, 0), 0.0, 1.0, ""], ["contornando", Vector3(sg * 2.6, 1.2, 0), sg * 1.4, 0.2, ""]]:
			var passed := 0
			for i in 12:
				state = "aim"; reset_kick(); aim_lift = c[3]
				kick(c[1], 0.65, c[2] * _bend(), false)
				var guard := 0
				while not shot.done and guard < 900: _process(1.0/60.0); guard += 1
				seen[shot.result] = seen.get(shot.result, 0) + 1
				if (shot.result == "NA BARREIRA!") == (c[4] != ""): passed += 1
			fail.call(passed == 12, "%s, lado %d: %d de 12" % [c[0], side, passed])
	# com goleiro: nem tudo entra, nem tudo é defendido
	cfg.d.fk_keeper = true; cfg.d.fk_side = 2; var rate := []
	for lvl in 3:
		cfg.d.difficulty = lvl; start("freekick"); var goals := 0; var sides := {}
		for i in 60:
			state = "aim"; reset_kick(); sides[signf(spot.x)] = true; aim_lift = 0.85
			kick(Vector3(randf_range(-3.2, 3.2), randf_range(0.4, 2.1), 0), randf_range(0.5, 0.85), randf_range(-2.0, 2.0), false)
			var guard := 0
			while not shot.done and guard < 900: _process(1.0/60.0); guard += 1
			if shot.has("goal"): goals += 1
		rate.append(roundi(goals / 0.6)); fail.call(sides.size() == 2, "alternado")
	# chute bem colocado, no ângulo mais distante do goleiro, tem de valer a pena
	var placed := []
	for lvl in 3:
		cfg.d.difficulty = lvl; start("freekick"); var goals := 0
		for i in 60:
			state = "aim"; reset_kick(); aim_lift = 0.9; var sg := signf(spot.x)
			kick(Vector3(sg * 3.1, 1.9, 0), 0.75, sg * 0.8, false)
			var guard := 0
			while not shot.done and guard < 900: _process(1.0/60.0); guard += 1
			if shot.has("goal"): goals += 1
		placed.append(roundi(goals / 0.6))
	print("FALTA COLOCADA (%) ", placed)
	cfg.d.difficulty = 1; aim_lift = 0.55; cfg.d.fk_wall = 4
	print("FALTA ", seen, " gols por nível (%) ", rate)

## nas telas sem rolagem, nada pode passar da borda de baixo
func _test_fit() -> void:
	cup.new_cup()
	for f in [show_menu, show_net, show_map, show_names, show_results, show_cup, show_new_cup, show_skills, show_stats, show_challenges, func(): cup.new_groups(); show_groups(), show_cup, func(): group_tab = 2; show_groups(), show_gear, show_challenges, show_freekick]:
		f.call(); await get_tree().process_frame; await get_tree().process_frame
		var bottom := get_viewport().get_visible_rect().size.y
		for b in root.find_children("*", "Button", true, false):
			if scroller and scroller.is_ancestor_of(b): continue
			if b.is_visible_in_tree() and b.get_global_rect().end.y > bottom + 1.0: push_error("BOTAO FORA DA TELA %s %.0f > %.0f" % [f.get_method(), b.get_global_rect().end.y, bottom])
	print("ENCAIXE OK %s" % ("paisagem" if wide else "retrato"))

func _test_cast() -> void:
	var screens := {"menu": show_menu, "config": show_settings, "treino": show_training, "times": show_teams, "rede": show_net, "falta": show_freekick, "mapa": show_map, "copa": show_cup, "desafios": show_challenges, "equipamentos": show_gear, "campeao": show_champion.bind("a"), "resultados": show_results, "nomes": show_names, "grupos": _groups_for_test, "habilidades": show_skills, "estatisticas": show_stats, "novo": show_new_cup, "top10": show_ranking, "update": show_update}
	var bad: Array = []; var paths := 0
	var heavy := ["estatisticas", "nomes", "habilidades", "grupos", "resultados", "novo", "desafios", "top10"]   # listas longas: só com telas que mexem no cenário
	for a in screens:
		for b in screens:
			if (a in heavy or b in heavy) and not (a in ["menu", "campeao", "copa", "rede"] or b in ["menu", "campeao", "copa", "rede"]): continue
			if a in heavy and b in heavy: continue
			for md in ["shootout", "training", "freekick", "cup"]:
				await get_tree().process_frame   # libera as telas anteriores da memória
				for with_keeper in [true, false]:
					cfg.d.tr_keeper = with_keeper; cfg.d.fk_keeper = with_keeper
					screens[a].call(); screens[b].call(); cup.d.live = {}; start(md); paths += 1
					var want: bool = with_keeper or md in ["shootout", "cup"]
					var ok: bool = kicker.is_visible_in_tree() and kicker.body.is_visible_in_tree() and keeper.is_visible_in_tree() == want and ball.is_visible_in_tree()
					ok = ok and kicker.position.distance_to(spot) < 4.5 and absf(keeper.position.x) < (0.6 if md == "freekick" else 0.1) and ball.position == spot and not trophy.visible
					ok = ok and (spot == SPOT) == (md != "freekick") and wall.is_visible_in_tree() == (md == "freekick")
					if not ok: bad.append("%s > %s > %s" % [a, b, md])
	cfg.d.tr_keeper = true; cfg.d.fk_keeper = true
	if bad.is_empty(): print("ELENCO OK em %d caminhos" % paths)
	else: push_error("BOLA/ELENCO falta alguém em %d caminhos, ex.: %s" % [bad.size(), ", ".join(bad.slice(0, 4))])

func _test_ranking() -> void:
	var fail := func(ok: bool, what: String): if not ok: push_error("BOLA/RANKING: " + what)
	var kept := rank.lists.duplicate(true)
	rank.lists = {"shootout": [], "training": [], "freekick": []}
	for p in [500, 900, 100, 700, 900, 300, 200, 800, 600, 400, 1000, 50]: rank.add("training", {"name": "T%d" % p, "points": p})
	var got: Array = rank.lists.training.map(func(e): return int(e.points))
	fail.call(got == [1000, 900, 900, 800, 700, 600, 500, 400, 300, 200], "ordem %s" % [got])
	fail.call(rank.add("training", {"name": "x", "points": 10}) == 0, "11º não entra")
	fail.call(rank.add("training", {"name": "x", "points": 0}) == 0, "zero não entra")
	var again := Ranking.new(); again.load_file()
	fail.call(again.lists.training.size() == 10 and int(again.lists.training[0].points) == 1000, "gravação em disco")
	fail.call(Ranking.goal_points(Vector2(3.0, 2.0), false, false, 1, 1, true).points == 300, "ângulo no médio")
	fail.call(Ranking.goal_points(Vector2(0, 1), false, false, 1, 0, false).points == 50, "sem goleiro")
	fail.call(Ranking.final_points("training", 10425, false) == 10425 and Ranking.final_points("shootout", 600, true) == 900, "total")
	# arquivo das versões antigas, em média: vira total uma única vez
	var old := FileAccess.open(Ranking.PATH, FileAccess.WRITE)
	old.store_string(JSON.stringify({"training": [{"name": "a", "points": 6000, "kicks": 5}, {"name": "b", "points": 5213, "kicks": 20}, {"name": "c", "points": 2000, "kicks": 40}],
		"shootout": [{"name": "d", "points": 1140, "kicks": 10}, {"name": "e", "points": 800, "kicks": 5}]})); old.close()
	for i in 2:
		var conv := Ranking.new(); conv.load_file()
		fail.call(conv.lists.training.map(func(e): return [e.name, int(e.points)]) == [["b", 10425], ["c", 4000], ["a", 3000]], "conversão %s" % [conv.lists.training])
		fail.call(conv.lists.shootout.map(func(e): return int(e.points)) == [1980, 800], "conversão disputa %s" % [conv.lists.shootout])
	# disputa inteira, pelo caminho do jogo
	rank.lists = {"shootout": [], "training": [], "freekick": []}; cfg.d.kicks = 3; start("shootout")
	var guard := 0
	while state != "over" and guard < 30000:
		if state == "aim" and not cpu_turn: kick(Vector3(3.0, 1.0, 0), 0.6, 0.0, false)
		if state == "wait": _cpu_kick()
		_process(1.0/60.0); guard += 1
	fail.call(state == "over" and (points == 0 or rank.lists.shootout.size() == 1), "fim da disputa %s" % state)
	# treino livre encerrado pelo voltar
	cfg.d.tr_kicks = 0; cfg.d.tr_keeper = false; cfg.d.tr_targets = false; start("training")
	for i in 6:
		kick(Vector3(1.0, 1.0, 0), 0.5, 0.0, false); guard = 0
		while (me.size() == i or state == "result") and guard < 2000: _process(1.0/60.0); guard += 1
	_back(); fail.call(pause_box != null, "pergunta ao encerrar"); _end_training()
	fail.call(rank.lists.training.size() == 1 and state == "over", "treino livre no ranking")
	fail.call(int(rank.lists.training[0].points) == points, "ranking diferente do placar")
	# livre: da 21ª em diante não soma
	start("training"); var at20 := 0
	for i in 23:
		kick(Vector3(1.0, 1.0, 0), 0.5, 0.0, false); guard = 0
		while (me.size() == i or state == "result") and guard < 2000: _process(1.0/60.0); guard += 1
		if i == 19: at20 = points
	fail.call(at20 > 0 and points == at20, "limite da série livre %d %d" % [at20, points])
	print("RANKING OK ", rank.lists.shootout.map(func(e): return e.points), rank.lists.training.map(func(e): return e.points))
	for md in ["shootout", "training", "freekick"]: rank_mode = md; show_ranking()
	rank.lists = kept; rank.save_file(); cfg.d.kicks = 5; cfg.d.tr_keeper = true

func _test_navigation() -> void:
	Input.emulate_touch_from_mouse = true
	show_menu(); show_settings()
	for i in 3: await get_tree().process_frame
	var before: String = str(cfg.d)
	# arrasta para cima começando sobre uma linha tocável
	var option: Control = scroller.find_child("sudden", true, false)
	var at := option.get_global_rect().get_center()
	_touch(at, true)
	for i in 12:
		var e := InputEventMouseMotion.new()
		e.button_mask = MOUSE_BUTTON_MASK_LEFT; e.relative = Vector2(0, -30)
		e.position = at + Vector2(0, -30 * (i + 1)); e.global_position = e.position
		get_viewport().push_input(e, true)
		await get_tree().process_frame
	_touch(at + Vector2(0, -360), false)
	print("ROLAGEM ", scroller.scroll_vertical, " painel aberto: ", sheet != null)
	assert(scroller.scroll_vertical > 100 and sheet == null and str(cfg.d) == before)
	# toque simples: chave liga e desliga, lista abre o painel e a escolha é salva
	scroller.scroll_vertical = 0
	for i in 40: await get_tree().process_frame
	var tap := func(n: Control):
		var c := n.get_global_rect().get_center()
		_touch(c, true); await get_tree().process_frame; _touch(c, false)
		for i in 3: await get_tree().process_frame
	await tap.call(scroller.find_child("sudden", true, false)); assert(not cfg.d.sudden)
	await tap.call(scroller.find_child("sudden", true, false)); assert(cfg.d.sudden)
	await tap.call(scroller.find_child("difficulty", true, false)); assert(sheet != null)
	await tap.call(sheet.find_child("op2", true, false)); assert(sheet == null and cfg.d.difficulty == 2)
	_save_value("difficulty", 1)
	await tap.call(scroller.find_child("kicks", true, false)); assert(sheet != null)
	_back(); assert(sheet == null and state == "settings")
	for f in [show_training, show_freekick, show_teams, show_update, show_ranking, show_cup, show_challenges]:
		show_menu(); f.call()
		for i in 3: await get_tree().process_frame
		_back(); assert(state == "menu")
	show_settings(); show_net(); _back()
	if state != "settings": push_error("VOLTAR DA REDE")
	print("TOQUES OK"); show_settings()
	_back(); assert(state == "menu" and pause_box == null)
	show_update(); _back(); assert(state == "menu")
	show_settings(); show_about(); _back()
	if state != "settings": push_error("BOLA/SOBRE voltar %s" % state)
	show_about()
	if root.find_child("mail", true, false) == null or not V.CONTACT.contains("@") or V.DEV == "": push_error("BOLA/SOBRE dados")
	show_menu()
	_back(); assert(pause_box != null); _back(); assert(pause_box == null and state == "menu")
	start("shootout"); _back(); assert(pause_box != null and state == "aim"); _back(); assert(state == "aim")
	notification(NOTIFICATION_WM_GO_BACK_REQUEST); assert(pause_box != null)
	show_menu()
	print("NAVEGACAO OK")
	await _test_names()

## o teclado precisa receber o nome inteiro (cursor no fim quando o campo ganha o foco), e apagar tem de funcionar
func _test_names() -> void:
	var at := [-1]; var seen := func(c: Control): if c is LineEdit: at[0] = c.caret_column
	get_viewport().gui_focus_changed.connect(seen); var kept: Dictionary = cup.d.names.duplicate(); cup.d.names = {}
	show_names(); for i in 3: await get_tree().process_frame
	scroller.scroll_vertical = 900; await get_tree().process_frame
	var row: Button = scroller.find_child("team9", true, false); row.pressed.emit()
	var e: LineEdit = sheet.find_children("*", "LineEdit", true, false)[0]
	if at[0] != e.text.length() or e.text == "": push_error("BOLA/NOMES cursor em %d ao abrir o teclado, texto %s" % [at[0], e.text])
	var before := e.text
	for i in 3:
		var k := InputEventKey.new(); k.keycode = KEY_BACKSPACE; k.pressed = true; Input.parse_input_event(k); Input.flush_buffered_events(); await get_tree().process_frame
	if e.text != before.left(-3): push_error("BOLA/NOMES apagar: %s" % e.text)
	(sheet.find_child("wipe", true, false) as Button).pressed.emit()
	if e.text != "" or not e.has_focus(): push_error("BOLA/NOMES limpar")
	if e.max_length != 28: push_error("BOLA/NOMES limite %d" % e.max_length)
	# nome repetido: avisa, não grava e continua aberto, mesmo com outra grafia
	var mine: String = cfg.d.home
	for n in [cup.name_of(12), "  " + cup.name_of(12).to_upper() + " ", Cup.plain(cup.name_of(13)), mine]:
		e.text = n; e.text_submitted.emit(n); await get_tree().process_frame; await get_tree().process_frame
		var w: Label = sheet.find_child("warn", true, false) if sheet else null
		if w == null or not w.visible or cup.name_of(9) != before or not e.has_focus(): push_error("BOLA/NOMES aceitou repetido: " + n)
	if not cup.taken(cup.name_of(5).to_lower(), 0, mine) or cup.taken(before, 9, mine): push_error("BOLA/NOMES taken")
	cup.d.names = {"3": cup.name_of(4)}; if cup.repeated(mine) != [cup.name_of(4)]: push_error("BOLA/NOMES repetidos %s" % [cup.repeated(mine)])
	cup.restore_names(Cup.TEAMS[7][0]); if not cup.repeated(Cup.TEAMS[7][0]).is_empty(): push_error("BOLA/NOMES restaurar")
	cup.d.names = {}
	e.text = "Time Novo"; e.text_submitted.emit(e.text); await get_tree().process_frame
	if cup.name_of(9) != "Time Novo" or scroller.scroll_vertical != 900 or row.find_children("*", "Label", true, false)[0].text != "Time Novo": push_error("BOLA/NOMES salvar %s %d" % [cup.name_of(9), scroller.scroll_vertical])
	get_viewport().gui_focus_changed.disconnect(seen); cup.d.names = kept; cup.save_file(); show_menu(); print("NOMES OK")

## dados de exemplo só para as imagens de conferência; nada é gravado
func _shot_ranking() -> void:
	rank.lists.training = []
	for i in 10: rank.lists.training.append({"name": "Jogador", "points": 2450 - i * 170, "goals": 9 - i / 2, "kicks": 10, "level": 2 - i / 4, "date": "28/12/2026"})
	last_place.training = 2; rank_mode = "training"; show_ranking()

func _shot_result() -> void:
	rank.lists = {"shootout": [], "training": [], "freekick": []}; mode = "shootout"; me = [true,true,false,true,true]; cpu = [true,false,true,false,true]; points = 900
	_show_result("Vitória!", "%s 4 x 3 %s" % [cfg.d.home, cfg.d.away], true)
	rank.lists.shootout = []; rank.save_file()

func _save(path: String) -> void:
	if OS.get_environment("ONLY") != "" and not path.get_file().get_basename().split("_", true, 1)[-1] in OS.get_environment("ONLY").split(","): return
	RenderingServer.render_loop_enabled = true
	for i in 5: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	RenderingServer.render_loop_enabled = false   # só desenha o que vai virar imagem

func _shots() -> void:
	var dir := OS.get_environment("SHOTS"); var kind := OS.get_environment("KIND")
	mode = "shootout"; _hud(); state = "aim"; cfg.d.control = 0; reset_kick(); seed(4)
	aim = Vector3(2.9, 2.0, 0); aim_curve = -1.0; _aim_ui()
	if OS.get_environment("FIT") != "": await _test_fit(); get_tree().quit(); return
	if OS.get_environment("FACE") != "":
		# rosto e uniforme de perto, para conferir o modelo
		set_process(false); ui.visible = false; guide_mesh.clear_surfaces(); keeper.visible = false; ball.visible = false; cfg.d.gear_kit = 0; var n := 0
		for o in [["pose", 0.0, 0.42, 1.68], ["pose", 0.7, 0.42, 1.68], ["pose", 0.0, 1.05, 1.30], ["pose", PI, 1.05, 1.30], ["pose", 1.2, 1.05, 1.30], ["celebrate", 0.3, 1.5, 1.5], ["idle", PI, 1.05, 1.25], ["kick", 2.4, 1.6, 1.1]]:
			kicker.position = Vector3(0, 0, 11.6); kicker.rotation.y = o[1]; kicker.play(o[0], 0.0); kicker.advance(1.1); kicker.position.x -= kicker.hips().x; kicker.position.z -= kicker.hips().z - 11.6
			cam.keep_aspect = Camera3D.KEEP_HEIGHT; cam.fov = 14.0; var far: float = o[2] / (2.0 * tan(deg_to_rad(7.0)))
			cam.position = Vector3(0, o[3], 11.6 + far); cam.look_at(Vector3(0, o[3], 11.6)); await _save(dir + "/face_%d.png" % n); n += 1
		cfg.d.home_color = 3; cfg.d.away_color = 4; deeds.count = {"perfeita": 1, "vitorias": 5, "semi": 1}
		for k in 4:
			cfg.d.gear_kit = k; _dress(); kicker.position = Vector3(0, 0, 11.6); kicker.rotation.y = 0.35 if k % 2 == 0 else PI - 0.3; kicker.play("pose", 0.0)
			cam.position = Vector3(0, 1.25, 11.6 + 4.3); cam.look_at(Vector3(0, 1.25, 11.6)); await _save(dir + "/kit_%d.png" % k)
		kicker.visible = false; keeper.visible = true; cam.position = Vector3(0.8, 1.3, 6.5); cam.look_at(Vector3(0, 0.9, 0.15)); cam.fov = 20.0; await _save(dir + "/kit_4.png")
		cfg.d.fk_side = 3; start("freekick"); ui.visible = false; cam.position = wall.origin + wall.ahead * 4.5 + Vector3(0, 1.4, 0); cam.look_at(wall.origin + wall.ahead * 9.15 + wall.along * 0.4 + Vector3(0, 1.0, 0)); cam.fov = 30.0; await _save(dir + "/kit_5.png")
		get_tree().quit(); return
	if OS.get_environment("CLIP") != "":
		# gravação: rodar com --write-movie e --fixed-fps 30
		set_process(false)
		for i in 12: _process(1.0/30.0); await get_tree().process_frame
		var goal := OS.get_environment("CLIP") == "gol"
		cfg.d.net_force = int(OS.get_environment("POWER")) if OS.get_environment("POWER") != "" else 1; apply_settings()
		kick(Vector3(2.9, 1.7, 0) if goal else Vector3(-2.3, 1.1, 0), 0.62, -0.5 if goal else 0.0, false)
		shot.keeper = {"goal": Vector2(2.2, 1.2) if goal else Vector2(-2.3, 1.1), "side": 1.0 if goal else -1.0,
			"delay": 0.1, "reach": 0.25 if goal else 0.5, "time": 0.6}
		if goal: shot.target = Vector3(3.2, 2.0, 0)
		for i in 160: _process(1.0/30.0); await get_tree().process_frame
		get_tree().quit(); return
	if OS.get_environment("FOUL") != "":
		set_process(false)
		for sd in 2:
			cfg.d.fk_side = sd; cfg.d.fk_wall = 4; start("freekick")
			aim = Vector3([-2.7, 2.9][sd], [1.9, 1.5][sd], 0); aim_curve = [0.25, 1.2][sd]; aim_lift = [0.95, 0.35][sd]; _aim_ui()
			for i in 36: _process(1.0/30.0); await get_tree().process_frame
			_shoot_aim(); shot.keeper.delay += 0.16
			for i in 118: _process(1.0/30.0); await get_tree().process_frame
		get_tree().quit(); return
	if OS.get_environment("TOUR") != "":
		# prévia com som: gol de dia, chute para fora na placa, falta na neve
		set_process(false); cfg.d.gear_kit = 0; seed(9)
		for q in [[1, 0, "shootout", Vector3(2.9, 1.8, 0), 0.6, 0.4, 150], [1, 0, "shootout", Vector3(-4.15, 0.75, 0), 0.62, 0.0, 120], [1, 2, "freekick", Vector3(-2.8, 1.8, 0), 0.62, -0.7, 165]]:
			cfg.d.day = q[0]; cfg.d.weather = q[1]; cfg.d.fk_side = 3; cfg.d.fk_wall = 4; apply_settings(); start(q[2]); aim = q[3]; aim_power = q[4]; aim_curve = q[5]; aim_lift = 0.7; _aim_ui()
			for i in 28: _process(1.0/30.0); await get_tree().process_frame
			_shoot_aim(); shot.keeper.reach = 0.05
			for i in q[6]:
				if state != "result" or t < 3.55: _process(1.0/30.0)
				await get_tree().process_frame
		get_tree().quit(); return
	if OS.get_environment("NETS") != "":
		# quadro a quadro de cada balanço: rodar com --write-movie e --fixed-fps 30
		show_net(); set_process(false)
		for i in 3: await get_tree().process_frame
		for sw in 4:
			for k in [["net_sway", sw], ["net_pattern", sw], ["net_shape", [0,1,2,0][sw]], ["net_color", [0,2,3,1][sw]]]: cfg.d[k[0]] = k[1]
			apply_settings(); show_net()
			ball.position = Vector3(0.0, 0.4, 7.0); demo = {"t": 0.3, "vel": (Vector3(-1.0, 1.4, 0) - ball.position).normalized() * 17.0}
			for i in 78: _demo(1.0/30.0); await get_tree().process_frame
		get_tree().quit(); return
	RenderingServer.render_loop_enabled = false
	set_process(false)
	await _save(dir + "/" + kind + "_mira.png")
	aim_box.queue_free(); aim_box = null; guide_mesh.clear_surfaces()
	me = [true, true]; cpu = [true, false]; _score()
	kick(Vector3(3.0, 1.9, 0), 0.6, -0.5, false)
	shot.keeper = {"goal": Vector2(2.4, 1.5), "side": 1.0, "delay": 0.05, "reach": 0.2, "time": 0.6}
	while not (state == "fly" and t > 0.55): _process(1.0/60.0)
	await _save(dir + "/" + kind + "_voo.png")
	ui.visible = false
	reset_kick(); kick(Vector3(3.0, 1.9, 0), 0.6, 0, false)
	while t < kicker.event_time("kick") - 0.03: _process(1.0/60.0)
	cam.keep_aspect = Camera3D.KEEP_HEIGHT; cam.fov = 36.0
	cam.position = Vector3(2.6, 0.7, 13.4); cam.look_at(Vector3(-0.15, 0.85, 10.9))
	await _save(dir + "/" + kind + "_close.png")
	kicker.play("celebrate", 0.0); kicker.advance(1.1)
	kicker.position = Vector3(0, 0, 11.6); kicker.rotation.y = 0.35
	cam.fov = 34.0; cam.position = Vector3(0, 1.45, 14.9); cam.look_at(Vector3(0, 1.05, 11.6))
	ball.position = Vector3(0.6, 0.11, 12.0)
	await _save(dir + "/" + kind + "_jogador.png")
	ui.visible = true
	for f in [["menu", show_menu], ["config", show_settings], ["treino", show_training], ["times", show_teams], ["update", show_update], ["sobre", show_about], ["rede", show_net], ["top10", _shot_ranking], ["fim", _shot_result], ["falta", show_freekick], ["mapa", show_map], ["copa_nova", func(): cup.d.tree = []; show_cup()], ["copa", func(): cup.new_cup(); cup.finish_match(true, 4, 2); show_cup()],
		["resultados", func(): cup.new_cup(); cup.finish_match(true, 4, 2); cup.finish_match(true, 5, 3); show_results()], ["nomes", show_names], ["editar", func(): show_names(); (scroller.find_child("team9", true, false) as Button).pressed.emit()], ["estatisticas", _shot_stats], ["trofeus", _shot_room], ["repetido", _shot_twice], ["longo_menu", _shot_long], ["longo_times", show_teams], ["longo_jogo", func(): start("shootout")], ["longo_nomes", show_names], ["longo_editar", func(): show_names(); (scroller.find_child("team9", true, false) as Button).pressed.emit()],
		["longo_grupo", _shot_groups], ["longo_grupos", func(): group_tab = -1; show_groups()], ["longo_grupo_c", func(): group_tab = 2; show_groups()], ["longo_forca", show_skills], ["longo_fim", func(): start("cup"); me.assign([true,true,false,true,true]); cpu.assign([true,false,true,false,true]); _cup_result(1)], ["novo", show_new_cup], ["grupo", _shot_groups], ["grupos", func(): group_tab = -1; show_groups()], ["grupo_c", func(): group_tab = 2; show_groups()], ["habilidades", func(): cup.d.grow["0"] = [4, 2, 3]; show_skills()], ["grupo_fim", func(): cup.d.live = {}; cup.new_groups(); start("cup"); me.assign([true,true,false,true,true]); cpu.assign([true,false,true,false,true]); _cup_result(1)], ["continuar", func(): cup.d.live = {"me": [true, true, false], "cpu": [true, false]}; show_cup()], ["quadro0", func(): cup.new_cup(); cup.finish_match(true, 4, 2); cup.finish_match(true, 5, 3); show_cup()], ["quadro", func(): cup.finish_match(true, 4, 3); show_cup()],
		["desafios", func(): deeds.count = {"gols": 7, "angulo": 3, "cavadinha": 1, "barreira": 1, "longe": 1, "vitorias": 5, "efeito": 3}; show_challenges()], ["bolas", func(): gear_tab = "ball"; cfg.d.gear_ball = 2; show_gear()],
		["chuteiras", func(): gear_tab = "boot"; cfg.d.gear_boot = 4; show_gear()], ["uniformes", func(): gear_tab = "kit"; cfg.d.gear_kit = 2; show_gear()], ["taca", func(): cfg.d.gear_kit = 0; cup.d.titles = 4; show_champion("Azul FC 4 x 2 Trovão Real")]]:
		f[1].call()
		for i in 4: keeper.advance(0.1); kicker.advance(0.1); await get_tree().process_frame
		if f[0] == "taca":
			for i in 70: _process(1.0/30.0); await get_tree().process_frame
		await _save(dir + "/" + kind + "_" + f[0] + ".png")
	# partida logo depois da tela da rede: os dois jogadores precisam estar em campo
	show_net(); _back(); _back(); cfg.d.tr_targets = true; start("training")
	for i in 4: keeper.advance(0.1); kicker.advance(0.1); await get_tree().process_frame
	await _save(dir + "/" + kind + "_depois_da_rede.png")
	for sd in [0, 1, 3, 4]:
		cfg.d.fk_side = sd; cfg.d.tr_targets = false; start("freekick")
		aim = Vector3([-2.6, 2.6, 0, 2.6, -2.6][sd], 1.9, 0); aim_curve = [-0.9, 0.9, 0, 0.9, -0.9][sd]; _aim_ui()
		for i in 4: keeper.advance(0.1); kicker.advance(0.1); wall.advance(0.1); await get_tree().process_frame
		await _save(dir + "/" + kind + "_falta_%s.png" % ["esq", "dir", "", "frente", "longe"][sd])
	for w in [["dia", 1, 0], ["dia_chuva", 1, 1], ["dia_neve", 1, 2], ["noite_neve", 0, 2]]:
		cfg.d.day = w[1]; cfg.d.weather = w[2]; cfg.d.fk_side = 3; apply_settings(); start("shootout" if w[0] != "dia_neve" else "freekick"); aim = Vector3(2.6, 1.7, 0); aim_curve = 0.6; _aim_ui()
		for i in 4: keeper.advance(0.1); kicker.advance(0.1); wall.advance(0.1); await get_tree().process_frame
		await _save(dir + "/" + kind + "_" + w[0] + ".png")
	cfg.d.day = 0; cfg.d.weather = 0; apply_settings()
	show_settings(); _open_sheet("Goleiro", ["Fácil","Médio","Difícil"], 1, func(_i): pass)
	for i in 6: await get_tree().process_frame
	await get_tree().create_timer(0.4).timeout
	await _save(dir + "/" + kind + "_painel.png")
	get_tree().quit()
