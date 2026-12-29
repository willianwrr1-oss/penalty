extends Node
## Sons gravados (assets/sfx, todos em domínio público; origem em CREDITOS.md).
const DIR := "res://assets/sfx/"
# variações de cada som e volume em dB
const BANK := {"kick": [["kick_1", "kick_2"], -1.0], "post": [["post"], 1.0], "goal": [["goal_1", "goal_2", "goal_3", "goal_4"], 1.0], "ooh": [["ooh_1"], 0.0],
	"cheer": [["roar_1", "roar_2"], -2.0], "clap": [["clap"], -8.0], "glove": [["glove"], 3.0], "net": [["net_1", "net_2"], -9.0], "board": [["board"], -3.0],
	"bounce": [["bounce"], -8.0], "whistle": [["whistle_1", "whistle_2"], -5.0], "fanfare": [["fanfare"], -6.0]}
const BEDS := {"crowd_calm": -16.0, "crowd_loud": -26.0, "rain": -80.0}
var enabled := true: set = _set_enabled
var cache := {}
var beds := {}
var goalset := {}
var last := {}

func _ready() -> void:
	if AudioServer.get_bus_effect_count(0) == 0: # gol, torcida e chute somados não podem estourar
		var lim := AudioEffectHardLimiter.new(); lim.ceiling_db = -1.0; lim.pre_gain_db = 0.0; AudioServer.add_bus_effect(0, lim)
	for k in BEDS:
		var p := AudioStreamPlayer.new(); p.stream = _stream(k); add_child(p)
		if p.stream is AudioStreamOggVorbis: p.stream.loop = true
		p.volume_db = -80.0; beds[k] = p; goalset[k] = BEDS[k]
	_set_enabled(enabled)

func _stream(n: String) -> AudioStream:
	if not cache.has(n): cache[n] = load(DIR + n + ".ogg")
	return cache[n]

func _set_enabled(on: bool) -> void:
	enabled = on
	for k in beds:
		if on and not beds[k].playing: beds[k].play(randf() * 8.0)
		elif not on: beds[k].stop()

## clima da torcida: 0 quieta, 1 cobrança prestes a sair, 2 festa
func mood(level: float) -> void:
	goalset["crowd_calm"] = lerpf(-17.0, -12.0, clampf(level, 0.0, 1.0))
	goalset["crowd_loud"] = lerpf(-28.0, -10.0, clampf(level / 2.0, 0.0, 1.0))

func raining(on: bool) -> void: goalset["rain"] = -12.0 if on else -80.0

func _process(dt: float) -> void:
	for k in beds: beds[k].volume_db = move_toward(beds[k].volume_db, goalset[k], dt * (60.0 if beds[k].volume_db < -40.0 else 14.0))

func play(kind: String, gain := 0.0) -> void:
	if not enabled or not BANK.has(kind): return
	var names: Array = BANK[kind][0]; var i := randi() % names.size()
	if names.size() > 1 and i == last.get(kind, -1): i = (i + 1) % names.size()   # não repete a mesma gravação em seguida
	last[kind] = i
	var p := AudioStreamPlayer.new(); add_child(p); p.stream = _stream(names[i]); p.volume_db = BANK[kind][1] + gain
	if kind in ["kick", "bounce", "board", "post", "net", "glove"]: p.pitch_scale = randf_range(0.94, 1.06)
	p.finished.connect(p.queue_free); p.play()
