extends RefCounted
## Configurações salvas em user://config.cfg
const PATH := "user://config.cfg"
var d := {"difficulty":1, "kicks":5, "sudden":true, "wind":false, "rain":false, "day":0, "weather":-1, "gk_learn":true,
	"sensitivity":1.0, "control":0, "chip":false, "aim_help":true, "orientation":0, "quality":2,
	"fps":60, "sound":true, "vibration":true, "home":"Azul FC", "away":"Vermelho SC",
	"home_color":1, "away_color":2, "fk_side":2, "fk_wall":4, "fk_jump":true, "fk_keeper":true, "fk_kicks":0, "fk_targets":false, "fk_x":-9.0, "fk_z":23.0,
	"gear_ball":0, "gear_boot":0, "gear_kit":0,
	"player":"Jogador", "net_pattern":0, "net_shape":0, "net_color":0, "net_sway":0, "net_force":1,
	"tr_keeper":true, "tr_kicks":0, "tr_targets":false, "update_auto":true, "ignored":0}

func load_file() -> void:
	var c := ConfigFile.new()
	if c.load(PATH) != OK: d.weather = 0; return
	for k in d: d[k] = c.get_value("app", k, d[k])
	if d.weather < 0: d.weather = 1 if d.rain else 0   # a chuva virou uma das opções de tempo

func save_file() -> void:
	var c := ConfigFile.new()
	for k in d: c.set_value("app", k, d[k])
	c.save(PATH)
