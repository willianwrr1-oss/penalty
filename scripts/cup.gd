extends RefCounted
## Campeonato mata-mata: 16 times, das oitavas à final, guardado em user://campeonato.json.
const PATH := "user://campeonato.json"
const ROUNDS := ["Oitavas de final", "Quartas de final", "Semifinal", "Final"]
const LEVELS := [0.2, 0.6, 1.0, 1.4]        # nível do goleiro rival em cada fase (0 fácil, 1 médio, 2 difícil, 3 acima)
const LEVEL_NAMES := ["Fácil", "Médio", "Forte", "Craque"]
# do mais fraco ao mais forte; o índice 0 é o time do jogador
const TEAMS := [["", ""], ["Serra Azul", "SER"], ["Porto Velho Mar", "PVM"], ["União da Vila", "UNV"], ["Estrela do Vale", "EST"], ["Ferroviário Sul", "FER"],
	["Leões do Cerrado", "LEO"], ["Real Mineiro", "RMI"], ["Atlético Baiano", "ATB"], ["Pampa FC", "PAM"], ["Tubarões do Norte", "TUB"],
	["Imperial Paulista", "IMP"], ["Gaviões da Costa", "GAV"], ["Dínamo Carioca", "DIN"], ["Tigre do Sertão", "TIG"], ["Trovão Real", "TRO"]]
const COLORS := ["ffffff", "4aa3e0", "0d5c75", "7a3fa0", "e8b81c", "8a1f2b", "d9731a", "e8eaee", "1747a6", "0f7a3c", "5a6472", "b32018", "2b2f3a", "c2186b", "e07a10", "15171c"]
var d := {}

func _init() -> void: d = {"active": false, "slot": 0, "round": 0, "tree": [], "scores": [], "titles": 0, "played": 0, "last": ""}

func load_file() -> void:
	if not FileAccess.file_exists(PATH): return
	var got = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if typeof(got) != TYPE_DICTIONARY: return
	for k in d:
		if got.has(k) and (typeof(got[k]) == typeof(d[k]) or typeof(d[k]) == TYPE_INT): d[k] = int(got[k]) if typeof(d[k]) == TYPE_INT else got[k]
	# arquivo estragado não pode impedir o jogo de abrir a tela
	if not d.tree.is_empty() and (d.tree.size() != 5 or d.scores.size() != 4 or d.tree[0].size() != 16): d.tree = []; d.scores = []; d.active = false
	for r in d.tree.size(): d.tree[r] = d.tree[r].map(func(x): return int(x))

func save_file() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(d)); f.close()

## sorteia a chave; quanto mais longe na chave, mais forte o grupo de onde sai o próximo rival
func new_cup() -> void:
	var a := [1,2,3,4,5]; var b := [6,7,8,9,10]; var c := [11,12,13,14,15]
	a.shuffle(); b.shuffle(); c.shuffle()
	var order: Array = [0] + a + b + c
	var mask := randi() % 16; var first: Array = []; first.resize(16)
	for i in 16: first[i ^ mask] = order[i]
	d.tree = [first]; d.scores = []
	for r in 4:
		var row: Array = []; row.resize(8 >> r); row.fill(-1); d.tree.append(row)
		var sc: Array = []; sc.resize(8 >> r); sc.fill([]); d.scores.append(sc)
	d.slot = mask; d.round = 0; d.active = true; d.last = ""; save_file()

func rival() -> int: return d.tree[d.round][(d.slot >> d.round) ^ 1]
func rival_name() -> String: return TEAMS[rival()][0]
func rival_color() -> Color: return Color(COLORS[rival()])
func level() -> float: return LEVELS[d.round]
func round_name() -> String: return ROUNDS[d.round]
func champion() -> int: return -1 if d.tree.is_empty() else d.tree[4][0]

func _simulate(r: int, m: int) -> void:
	var x: int = d.tree[r][m * 2]; var y: int = d.tree[r][m * 2 + 1]
	var first := randf() < clampf(0.5 + 0.05 * (x - y), 0.12, 0.88)
	var win := randi_range(3, 5); var lose := win - randi_range(1, 2)
	d.tree[r + 1][m] = x if first else y; d.scores[r][m] = [win, lose] if first else [lose, win]

## registra a partida do jogador e completa a fase; devolve true se foi campeão
func finish_match(won: bool, mine: int, theirs: int) -> bool:
	var r: int = d.round; var at: int = d.slot >> r; var m := at >> 1
	d.scores[r][m] = [mine, theirs] if at % 2 == 0 else [theirs, mine]
	d.tree[r + 1][m] = 0 if won else rival()
	for i in 8 >> r:
		if i != m: _simulate(r, i)
	var top := won and r == 3
	if won and not top: d.round = r + 1
	else:
		d.active = false; d.played += 1
		if top: d.titles += 1
		d.last = "Campeão" if top else ROUNDS[r]
		for q in range(r + 1, 4):
			for i in 8 >> q: _simulate(q, i)
	save_file()
	return top
