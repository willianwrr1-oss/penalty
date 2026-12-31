extends RefCounted
## Campeonato mata-mata: 16 times, das oitavas à final, guardado em user://campeonato.json.
const PATH := "user://campeonato.json"
const ROUNDS := ["Oitavas de final", "Quartas de final", "Semifinal", "Final"]
const LEVEL_NAMES := ["Fácil", "Médio", "Forte", "Craque"]
const SKILLS := ["Pontaria", "Potência", "Goleiro"]
const MAX_SKILL := 20.0
const LETTERS := "ABCDEFGH"
const DAYS := 7            # rodadas da fase de grupos
# do mais fraco ao mais forte; o índice 0 é o time do jogador
const TEAMS := [["", ""], ["Serra Azul", "SER"], ["Porto Velho Mar", "PVM"], ["União da Vila", "UNV"], ["Estrela do Vale", "EST"], ["Ferroviário Sul", "FER"],
	["Leões do Cerrado", "LEO"], ["Real Mineiro", "RMI"], ["Atlético Baiano", "ATB"], ["Pampa FC", "PAM"], ["Tubarões do Norte", "TUB"],
	["Imperial Paulista", "IMP"], ["Gaviões da Costa", "GAV"], ["Dínamo Carioca", "DIN"], ["Tigre do Sertão", "TIG"], ["Trovão Real", "TRO"],
	# os 48 que completam a fase de grupos
	["Aurora FC", "AUR"], ["Barra Forte", "BAF"], ["Bandeira do Oeste", "BDO"], ["Cachoeira EC", "CAC"], ["Campo Belo", "CBE"],
	["Caravelas", "CAR"], ["Cruz do Norte", "CDN"], ["Diamante Negro", "DNE"], ["Dragões da Serra", "DRA"], ["Esperança FC", "ESP"],
	["Falcões do Planalto", "FAL"], ["Forte do Rio", "FDR"], ["Garimpo EC", "GAR"], ["Grande Lago", "GLA"], ["Horizonte Azul", "HAZ"],
	["Ilha Verde", "IVE"], ["Ipê Amarelo", "IPE"], ["Jangadeiros", "JAN"], ["Jaguar do Pantanal", "JAG"], ["Lagoa Real", "LAG"],
	["Litoral FC", "LIT"], ["Lobos da Mata", "LOB"], ["Maré Alta", "MAR"], ["Mirante", "MIR"], ["Monte Verde", "MVE"],
	["Nova Aliança", "NAL"], ["Oficina do Vale", "ODV"], ["Onça Pintada", "ONC"], ["Palmeiral", "PAL"], ["Pantera Negra", "PAN"],
	["Pedra Branca", "PBR"], ["Planalto Central", "PLC"], ["Recanto FC", "REC"], ["Ribeirinho", "RIB"], ["Rochedo", "ROC"],
	["Santa Luzia", "SLU"], ["São Miguel", "SMI"], ["Sertanejo EC", "STJ"], ["Sete Colinas", "SCO"], ["Sol Nascente", "SNA"],
	["Terra Roxa", "TRX"], ["Toca do Urso", "URS"], ["Três Rios", "TRI"], ["Uirapuru", "UIR"], ["Vale Dourado", "VDO"],
	["Ventania", "VEN"], ["Vitória-Régia", "VRE"], ["Vulcão", "VUL"]]
const COLORS := ["ffffff", "4aa3e0", "0d5c75", "7a3fa0", "e8b81c", "8a1f2b", "d9731a", "e8eaee", "1747a6", "0f7a3c", "5a6472", "b32018", "2b2f3a", "c2186b", "e07a10", "15171c",
	"f2a71b", "1f5fbf", "6b2d8f", "2aa9c9", "3b8f3f", "f0e14a", "c23b22", "1c1f26", "a11d33", "57c785", "d8d8de", "2456a8",
	"b8860b", "1e8fa8", "5aa0e8", "1f7a4d", "e6c619", "e2703a", "c98a1b", "7d3fc0", "35b6b0", "5b6673", "1767a0", "9a4f1f",
	"2c9a55", "d23f6a", "77808c", "e08e1a", "4c9f38", "23252d", "eef0f4", "b06a2c", "8e2442", "2f7fd0", "6f6259", "e9e4d0",
	"d9443f", "a8651e", "4a54b5", "f5b52e", "8c3a5a", "6d4a2f", "2f9fb5", "e85f1c", "d6b02f", "8aa7bd", "3f9d6b", "c0341d"]
var d := {}

func _init() -> void: d = {"active": false, "slot": 0, "round": 0, "tree": [], "scores": [], "titles": 0, "played": 0, "last": "", "names": {}, "clean": true,
	"stage": "ko", "format": "ko", "groups": [], "gres": [], "gday": 0, "live": {}, "grow": {}, "wins": {}, "cups": {}, "points": -1, "stats": {}}

func load_file() -> void:
	if not FileAccess.file_exists(PATH): d.points = 0; return
	var got = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if typeof(got) != TYPE_DICTIONARY: return
	for k in d:
		if got.has(k) and (typeof(got[k]) == typeof(d[k]) or typeof(d[k]) == TYPE_INT): d[k] = int(got[k]) if typeof(d[k]) == TYPE_INT else got[k]
	# arquivo estragado não pode impedir o jogo de abrir a tela
	if not d.tree.is_empty() and (d.tree.size() != 5 or d.scores.size() != 4 or d.tree[0].size() != 16): d.tree = []; d.scores = []; d.active = false
	for r in d.scores.size(): d.scores[r] = d.scores[r].map(func(s): return s.map(func(x): return int(x)))
	for r in d.tree.size(): d.tree[r] = d.tree[r].map(func(x): return int(x))
	d.groups = d.groups.map(func(g): return g.map(func(x): return int(x)))
	d.gres = d.gres.map(func(g): return g.map(func(day): return day.map(func(s): return s.map(func(x): return int(x)))))
	if d.stage == "groups" and (d.groups.size() != 8 or d.gres.size() != 8): d.stage = "ko"; d.active = false; d.tree = []
	if d.stage == "groups" and _settle_draws(): save_file()
	if d.points < 0: d.points = d.titles * 7   # quem já ganhou taças antes das habilidades recebe os pontos delas

func save_file() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(d)); f.close()

func _start(format: String) -> void:
	d.format = format; d.round = 0; d.active = true; d.last = ""; d.clean = true; d.live = {}; d.groups = []; d.gres = []; d.gday = 0

func _bracket(first: Array) -> void:
	d.tree = [first]; d.scores = []; d.stage = "ko"; d.round = 0; d.slot = maxi(first.find(0), 0)
	for r in 4:
		var row: Array = []; row.resize(8 >> r); row.fill(-1); d.tree.append(row)
		var sc: Array = []; sc.resize(8 >> r); sc.fill([]); d.scores.append(sc)

## mata-mata direto; quanto mais longe na chave, mais forte o grupo de onde sai o próximo rival
func new_cup() -> void:
	var a := [1,2,3,4,5]; var b := [6,7,8,9,10]; var c := [11,12,13,14,15]
	a.shuffle(); b.shuffle(); c.shuffle()
	var order: Array = [0] + a + b + c
	var mask := randi() % 16; var first: Array = []; first.resize(16)
	for i in 16: first[i ^ mask] = order[i]
	_start("ko"); _bracket(first); save_file()

# ---------- fase de grupos ----------
## 64 times em 8 grupos de 8; cada grupo recebe um time de cada faixa de força
func new_groups() -> void:
	_start("groups"); d.stage = "groups"; d.tree = []; d.scores = []
	var ids: Array = range(1, 64); ids.sort_custom(func(x, y): return total(x) < total(y)); ids.push_front(0)
	for g in 8: d.groups.append([]); d.gres.append([])
	for pot in 8:
		var some: Array = ids.slice(pot * 8, pot * 8 + 8); some.shuffle()
		for g in 8: d.groups[g].append(some[g])
	for g in 8:
		d.groups[g].shuffle()
		for day in DAYS: d.gres[g].append([[], [], [], []])
	save_file()

## jogos da rodada: cada time enfrenta os outros sete uma vez
static func fixtures(day: int) -> Array:
	var out: Array = [[7, day] if day % 2 == 0 else [day, 7]]
	for k in range(1, 4): out.append([(day + k) % 7, (day - k + 7) % 7])
	return out

func my_group() -> int:
	for g in d.groups.size():
		if d.groups[g].has(0): return g
	return 0

func _my_game() -> int:
	var at: int = d.groups[my_group()].find(0); var f := fixtures(d.gday)
	for m in 4:
		if f[m].has(at): return m
	return 0

## classificação: pontos, vitórias, saldo e gols marcados. days limita às primeiras rodadas
func table(g: int, days := DAYS) -> Array:
	var rows: Array = d.groups[g].map(func(id): return {"id": id, "pts": 0, "j": 0, "v": 0, "e": 0, "d": 0, "gp": 0, "gc": 0})
	for day in mini(days, d.gres[g].size()):
		var f := fixtures(day)
		for m in 4:
			var s: Array = d.gres[g][day][m]
			if s.is_empty(): continue
			for i in 2:
				var t: Dictionary = rows[f[m][i]]; var a: int = s[i]; var b: int = s[1 - i]
				t.j += 1; t.gp += a; t.gc += b
				if a > b: t.v += 1; t.pts += 3
				elif a == b: t.e += 1; t.pts += 1
				else: t.d += 1
	var order: Array = d.groups[g]
	rows.sort_custom(func(x, y):
		if x.pts != y.pts: return x.pts > y.pts
		if x.v != y.v: return x.v > y.v
		if x.gp - x.gc != y.gp - y.gc: return x.gp - x.gc > y.gp - y.gc
		if x.gp != y.gp: return x.gp > y.gp
		return order.find(x.id) < order.find(y.id))
	return rows

## até a 0.9.1 o grupo aceitava empate. Num campeonato em andamento, cada um ganha um vencedor por morte súbita
func _settle_draws() -> bool:
	var any := false
	for g in 8:
		for day in d.gres[g].size():
			var f := fixtures(day)
			for m in 4:
				var s: Array = d.gres[g][day][m]
				if s.is_empty() or s[0] != s[1]: continue
				var x: int = d.groups[g][f[m][0]]; var y: int = d.groups[g][f[m][1]]
				s[0 if x == 0 or (y != 0 and randf() < chance(x, y)) else 1] += 1; any = true
	return any

func _group_sim(x: int, y: int) -> Array:
	var first := randf() < chance(x, y); var win := randi_range(3, 5); var lose := win - randi_range(1, 3)
	if randf() < 0.2: lose = randi_range(3, 5); win = lose + 1   # decidido na morte súbita
	_won(x if first else y)
	return [win, lose] if first else [lose, win]

## registra o jogo do grupo, simula os outros 31 da rodada e, na última, monta as oitavas
func finish_group(mine: int, theirs: int) -> void:
	var my := my_group(); var game := _my_game(); var f := fixtures(d.gday); d.live = {}
	for g in 8:
		for m in 4:
			if g == my and m == game: d.gres[g][d.gday][m] = [mine, theirs] if d.groups[g][f[m][0]] == 0 else [theirs, mine]
			else: d.gres[g][d.gday][m] = _group_sim(d.groups[g][f[m][0]], d.groups[g][f[m][1]])
	if mine > theirs: _won(0)
	d.gday += 1
	if d.gday == DAYS: _qualify()
	save_file()

## 1º de um grupo contra o 2º do vizinho; os dois do mesmo grupo só se cruzam na final
func _qualify() -> void:
	var t: Array = range(8).map(func(g): return table(g)); var first: Array = []
	for side in 2:
		for g in [0, 2, 4, 6]: first.append_array([t[g + side][0].id, t[g + 1 - side][1].id])
	_bracket(first)
	if not first.has(0): # eliminado no grupo: o campeonato segue sem o jogador
		d.active = false; d.played += 1; d.last = "Fase de grupos"; _play_rest(0)

# ---------- habilidades ----------
## pontaria, potência e goleiro, de 0 a 20. Rivais partem de uma base e crescem a cada vitória;
## o time do jogador começa em zero e cresce com os pontos que ele distribui
func skills(id: int) -> Array:
	var g: Array = d.grow.get(str(id), [0.0, 0.0, 0.0])
	if id == 0: return g.duplicate()
	var b := base(id)
	return range(3).map(func(k): return minf(b[k] + float(g[k]), MAX_SKILL))
static func base(id: int) -> Array:
	var s := 2.5 + (id - 1) * 0.5 if id < 16 else 2.0 + (id * 5 % 16) * 0.5
	return [s + (id % 3 - 1) * 0.7, s + (id / 3 % 3 - 1) * 0.7, s - (id % 3 - 1) * 0.7]
func total(id: int) -> float: var s := skills(id); return (float(s[0]) + float(s[1]) + float(s[2])) / 3.0
func growth(id: int) -> float: var g: Array = d.grow.get(str(id), [0, 0, 0]); return (float(g[0]) + float(g[1]) + float(g[2])) / 3.0
func chance(x: int, y: int) -> float: return clampf(0.5 + 0.055 * (total(x) - total(y)), 0.12, 0.88)
func wins(id: int) -> int: return int(d.wins.get(str(id), 0))
func cups(id: int) -> int: return d.titles if id == 0 else int(d.cups.get(str(id), 0))

func _won(id: int) -> void:
	d.wins[str(id)] = wins(id) + 1
	if id == 0: d.points += 1; return
	var g: Array = d.grow.get(str(id), [0.0, 0.0, 0.0]).duplicate(); g[randi() % 3] += 0.25; d.grow[str(id)] = g

func _champion(id: int) -> void:
	if id == 0: d.titles += 1; d.points += 3
	else: d.cups[str(id)] = cups(id) + 1

## estatísticas do time: disputas e campeonatos, a partir da 0.10.0. Taças e campeonatos jogados já eram contados antes
func stat(k: String) -> int: return int(d.stats.get(k, 0))
func record(mine: Array, theirs: Array, w: int, foe: String, in_cup: bool) -> void:
	var t: Dictionary = d.stats; var a := mine.count(true); var b := theirs.count(true)
	for q in [["games", 1], ["wins", int(w == 1)], ["losses", int(w == -1)], ["goals", a], ["shots", mine.size()], ["against", b], ["faced", theirs.size()],
		["perfect", int(w == 1 and not mine.has(false))], ["sheets", int(b == 0)], ["sudden", int(w == 1 and mine.size() > 5)], ["cup_games", int(in_cup)], ["cup_wins", int(in_cup and w == 1)]]: t[q[0]] = stat(q[0]) + q[1]
	t.run = stat("run") + 1 if w == 1 else 0; t.best_run = maxi(stat("best_run"), t.run)
	if w == 1 and a - b > int(t.get("best", [0, 0, ""])[0]) - int(t.get("best", [0, 0, ""])[1]): t.best = [a, b, foe]
	save_file()

func upgrade(k: int) -> bool:
	var g: Array = skills(0)
	if d.points < 1 or float(g[k]) >= MAX_SKILL: return false
	g[k] = float(g[k]) + 1.0; d.grow["0"] = g; d.points -= 1; save_file(); return true

func rival() -> int:
	if d.stage == "groups":
		var g := my_group(); var f: Array = fixtures(d.gday)[_my_game()]; var at: int = d.groups[g].find(0)
		return d.groups[g][f[1] if f[0] == at else f[0]]
	return d.tree[d.round][(d.slot >> d.round) ^ 1]
func rival_name() -> String: return name_of(rival())
func name_of(id: int) -> String: return d.names.get(str(id), TEAMS[id][0])
## sigla de três letras; nome trocado gera a sua
func tag_of(id: int) -> String:
	if not d.names.has(str(id)): return TEAMS[id][1]
	return short(d.names[str(id)])
static func short(n: String) -> String:
	var w := n.strip_edges().split(" ", false)
	if w.size() >= 3 and w[0].length() + w[1].length() + w[2].length() > 0: return (w[0].left(1) + w[1].left(1) + w[2].left(1)).to_upper()
	return "".join(w).left(3).to_upper()
## compara nomes sem diferenciar maiúsculas, acentos e espaços a mais
static func plain(n: String) -> String:
	var t := " ".join(n.to_lower().split(" ", false))
	for p in [["á à â ã ä", "a"], ["é è ê ë", "e"], ["í ì î ï", "i"], ["ó ò ô õ ö", "o"], ["ú ù û ü", "u"], ["ç", "c"], ["ñ", "n"]]:
		for c in p[0].split(" "): t = t.replace(c, p[1])
	return t
## já existe outro time com esse nome? id 0 é o time do jogador
func taken(n: String, id: int, home: String) -> bool:
	for i in 64:
		if i != id and plain(home if i == 0 else name_of(i)) == plain(n): return true
	return false
func repeated(home: String) -> Array:
	var seen := {}; var out: Array = []
	for i in 64:
		var n: String = home if i == 0 else name_of(i); var k := plain(n)
		if seen.get(k, 0) == 1: out.append(n)
		seen[k] = seen.get(k, 0) + 1
	return out
func restore_names(home: String) -> void:
	d.names = {}
	for i in range(1, 64):
		if plain(TEAMS[i][0]) == plain(home): d.names[str(i)] = TEAMS[i][0] + " 2"
	save_file()
func set_name(id: int, n: String) -> void:
	if n == TEAMS[id][0]: d.names.erase(str(id))
	else: d.names[str(id)] = n
	save_file()
func rival_color() -> Color: return Color(COLORS[rival()])
## nível do goleiro rival (0 fácil, 1 médio, 2 difícil): vem da habilidade dele e sobe um pouco a cada fase
func level() -> float: return clampf(-0.1 + float(skills(rival())[2]) * 0.13 + 0.1 * stage_bonus(), 0.1, 2.8)
func stage_bonus() -> int: return 0 if d.stage == "groups" else d.round
func level_name() -> String: var l := level(); return LEVEL_NAMES[0 if l < 0.55 else (1 if l < 1.1 else (2 if l < 1.7 else 3))]
func round_name() -> String: return "Grupo %s, rodada %d de %d" % [LETTERS[my_group()], d.gday + 1, DAYS] if d.stage == "groups" else ROUNDS[d.round]
func champion() -> int: return -1 if d.tree.is_empty() else d.tree[4][0]

func _simulate(r: int, m: int) -> void:
	var x: int = d.tree[r][m * 2]; var y: int = d.tree[r][m * 2 + 1]
	var first := randf() < chance(x, y)
	var win := randi_range(3, 5); var lose := win - randi_range(1, 2)
	d.tree[r + 1][m] = x if first else y; d.scores[r][m] = [win, lose] if first else [lose, win]
	_won(x if first else y)
	if r == 3: _champion(x if first else y)

func _play_rest(from: int) -> void:
	for q in range(from, 4):
		for i in 8 >> q: _simulate(q, i)

## registra a partida do jogador e completa a fase; devolve true se foi campeão
func finish_match(won: bool, mine: int, theirs: int) -> bool:
	var r: int = d.round; var at: int = d.slot >> r; var m := at >> 1; d.live = {}
	d.scores[r][m] = [mine, theirs] if at % 2 == 0 else [theirs, mine]
	var foe := rival(); d.tree[r + 1][m] = 0 if won else foe
	_won(0 if won else foe)
	for i in 8 >> r:
		if i != m: _simulate(r, i)
	var top := won and r == 3
	if won and not top: d.round = r + 1
	else:
		d.active = false; d.played += 1
		if r == 3: _champion(0 if won else foe)
		d.last = "Campeão" if top else ROUNDS[r]
		_play_rest(r + 1)
	save_file()
	return top
