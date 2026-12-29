extends RefCounted
## Pontuação por cobrança e Top 10 de cada modo, guardados no aparelho.
const PATH := "user://ranking.json"
const SIZE := 10
const MIN_KICKS := 5       # treino livre só entra no ranking a partir daqui
var lists := {"shootout": [], "training": [], "freekick": []}

func load_file() -> void:
	if not FileAccess.file_exists(PATH): return
	var data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if typeof(data) != TYPE_DICTIONARY: return
	for k in lists:
		if typeof(data.get(k)) == TYPE_ARRAY:
			lists[k] = data[k].filter(func(e): return typeof(e) == TYPE_DICTIONARY and e.has("points") and e.has("name")).slice(0, SIZE)

func save_file() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(lists)); f.close()

## pontos de um gol; streak conta os gols seguidos, incluindo este
static func goal_points(at: Vector2, on_target: bool, chip: bool, streak: int, level: int, has_keeper: bool, wall := 0) -> Dictionary:
	var pts := 100; var notes: Array = []
	if absf(at.x) > 2.5 and at.y > 1.6: pts += 100; notes.append("no ângulo")
	elif absf(at.x) > 2.7: pts += 50; notes.append("no canto")
	if on_target: pts += 100; notes.append("no alvo")
	if chip: pts += 50; notes.append("cavadinha")
	if wall > 0: pts += wall * 20; notes.append("barreira de %d" % wall)
	if streak > 1: pts += mini((streak - 1) * 20, 100); notes.append("%d seguidos" % streak)
	var k: float = [1.0, 1.5, 2.0][level] if has_keeper else 0.5
	return {"points": int(round(pts * k)), "notes": notes}

## séries de tamanhos diferentes ficam comparáveis: disputa em 5 cobranças, treino em 10
static func final_points(mode: String, total: int, kicks: int, won: bool) -> int:
	if kicks <= 0: return 0
	var base := 5.0 if mode == "shootout" else 10.0
	return int(round(total * base / kicks)) + (300 if won and mode == "shootout" else 0)

## devolve a colocação (1 a 10) ou 0 se ficou de fora
func add(mode: String, entry: Dictionary) -> int:
	if entry.points <= 0: return 0
	var list: Array = lists[mode]; var place := 0
	while place < list.size() and int(list[place].points) >= entry.points: place += 1
	if place >= SIZE: return 0
	list.insert(place, entry); lists[mode] = list.slice(0, SIZE); save_file()
	return place + 1

func rename(mode: String, place: int, name: String) -> void:
	lists[mode][place - 1].name = name; save_file()

func clear(mode: String) -> void:
	lists[mode] = []; save_file()
