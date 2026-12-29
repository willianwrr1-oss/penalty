extends RefCounted
## Pontuação por cobrança e Top 10 de cada modo, guardados no aparelho.
const PATH := "user://ranking.json"
const SIZE := 10
const WIN := 300
const FREE_KICKS := 20     # na série livre, só as primeiras 20 valem pontos
const MIN_KICKS := 5       # treino livre só entra no ranking a partir daqui
var lists := {"shootout": [], "training": [], "freekick": []}

func load_file() -> void:
	if not FileAccess.file_exists(PATH): return
	var data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if typeof(data) != TYPE_DICTIONARY: return
	for k in lists:
		if typeof(data.get(k)) == TYPE_ARRAY:
			lists[k] = data[k].filter(func(e): return typeof(e) == TYPE_DICTIONARY and e.has("points") and e.has("name")).slice(0, SIZE)
	if int(data.get("format", 1)) < 2:
		for k in lists:
			for e in lists[k]: e.points = _from_average(k, e)
			lists[k].sort_custom(func(a, b): return a.points > b.points)
		save_file()

func save_file() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	var data := lists.duplicate(); data["format"] = 2
	if f: f.store_string(JSON.stringify(data)); f.close()

## pontos de um gol; streak conta os gols seguidos, incluindo este
static func goal_points(at: Vector2, on_target: bool, chip: bool, streak: int, level: int, has_keeper: bool, wall := 0, far := false) -> Dictionary:
	var pts := 100; var notes: Array = []
	if absf(at.x) > 2.5 and at.y > 1.6: pts += 100; notes.append("no ângulo")
	elif absf(at.x) > 2.7: pts += 50; notes.append("no canto")
	if on_target: pts += 100; notes.append("no alvo")
	if chip: pts += 50; notes.append("cavadinha")
	if wall > 0: pts += wall * 20; notes.append("barreira de %d" % wall)
	if far: pts += 50; notes.append("de longe")
	if streak > 1: pts += mini((streak - 1) * 20, 100); notes.append("%d seguidos" % streak)
	var k: float = [1.0, 1.5, 2.0][level] if has_keeper else 0.5
	return {"points": int(round(pts * k)), "notes": notes}

## o ranking guarda o mesmo total mostrado no jogo; a vitória na disputa soma 300
static func final_points(mode: String, total: int, won: bool) -> int:
	return total + (WIN if won and mode == "shootout" else 0)

## até a 0.6.3 o ranking guardava a média (5 cobranças na disputa, 10 nos outros modos); refaz o total
static func _from_average(mode: String, e: Dictionary) -> int:
	var p := float(e.points); var kicks := float(e.get("kicks", 0))
	if kicks <= 0.0: return int(p)
	if mode != "shootout": return int(snappedf(p * minf(kicks, FREE_KICKS) / 10.0, 5.0))
	# na disputa, os 300 da vitória não entravam na média: vê com qual conta o total fecha em múltiplo de 5
	var k := kicks / 5.0; var with_win := (p - WIN) * k; var without := p * k
	var fits := func(x: float) -> bool: return x > 0.0 and absf(x - snappedf(x, 5.0)) <= 0.5 * k + 0.01
	if fits.call(with_win) or not fits.call(without): return int(snappedf(maxf(with_win, 0.0), 5.0)) + WIN if with_win > 0.0 else int(snappedf(without, 5.0))
	return int(snappedf(without, 5.0))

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
