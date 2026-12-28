extends RefCounted
## Partida protegida. Cada etapa pesada é anotada antes de começar; se o app morrer nela,
## a próxima abertura pula aquela etapa em vez de travar de novo.
const PATH := "user://boot.cfg"
const NAMES := {"start": "início", "pitch": "gramado", "crowd": "torcida", "athletes": "uniforme detalhado",
	"hair": "cabelo", "effects": "efeitos de luz", "menu": "menu"}
var stage := "ok"
var skip: Array = []
var failed := ""     # etapa em que a abertura anterior parou
var version := ""

func open(current: String) -> void:
	version = current
	var c := ConfigFile.new()
	if c.load(PATH) == OK and c.get_value("boot", "version", "") == current:
		skip = c.get_value("boot", "skip", [])
		var last: String = c.get_value("boot", "stage", "ok")
		if last != "ok":
			failed = last
			# falha antes ou depois das etapas: não dá para saber qual parte pesou, então alivia todas
			for x in (["pitch", "crowd", "athletes", "hair", "effects"] if last in ["start", "menu"] else [last]):
				if x not in skip: skip.append(x)
	mark("start")

func mark(s: String) -> void:
	stage = s
	var c := ConfigFile.new()
	c.set_value("boot", "version", version); c.set_value("boot", "stage", s); c.set_value("boot", "skip", skip)
	c.save(PATH)

func has(s: String) -> bool: return s not in skip

func reset() -> void:
	skip = []; failed = ""; mark("ok")

func summary() -> String:
	return ", ".join(skip.map(func(s): return NAMES.get(s, s)))
