extends RefCounted
## Desafios e prêmios. Progresso em user://desafios.json; o que está em uso fica nas configurações.
const PATH := "user://desafios.json"
# bola: gomos escuros, fundo, desenho (0 gomos, 1 redemoinho), metal, brilho próprio
const BALLS := [{"name": "Clássica", "ink": "050505", "base": "ededed"}, {"name": "Brasa", "ink": "5a0f05", "base": "ff6a12"},
	{"name": "Cometa", "ink": "19c8ff", "base": "142a6b", "glow": 0.25}, {"name": "Redemoinho", "ink": "e0217a", "base": "f4f4f8", "style": 1},
	{"name": "Noturna", "ink": "101418", "base": "b6f21c", "glow": 0.35}, {"name": "Ouro", "ink": "8a5a08", "base": "ffc93a", "metal": 0.35, "glow": 0.12},
	{"name": "Galáxia", "ink": "7b2cff", "base": "120a33", "style": 1, "glow": 0.3}, {"name": "Titânio", "ink": "3a4048", "base": "aab2bd", "metal": 0.6}, {"name": "Diamante", "ink": "e8fbff", "base": "5fd4ff", "metal": 0.25, "glow": 0.3},
	{"name": "Campeã", "ink": "b3122a", "base": "ffd34d", "metal": 0.3, "glow": 0.18}, {"name": "Rubi", "ink": "3d0010", "base": "ff2d55", "metal": 0.35, "glow": 0.22}, {"name": "Lendária", "ink": "ffd34d", "base": "14161c", "style": 1, "metal": 0.4, "glow": 0.3}]
const BOOTS := [{"name": "Branca", "color": "f2f2f7"}, {"name": "Neon", "color": "c4ff1f"}, {"name": "Trovão", "color": "1470ff"}, {"name": "Fogo", "color": "ff3a14"}, {"name": "Dourada", "color": "ffc02a"},
	{"name": "Violeta", "color": "8a2be2"}, {"name": "Prata", "color": "aeb8c4"}, {"name": "Carbono", "color": "22262d"}, {"name": "Turquesa", "color": "12c9b4"}, {"name": "Esmeralda", "color": "0fbf5f"}]
const KITS := [{"name": "Liso"}, {"name": "Listrado"}, {"name": "Faixa"}, {"name": "Metades"}, {"name": "Xadrez"}, {"name": "Degradê"}, {"name": "Argolas"}, {"name": "Realeza"}]
const KINDS := {"ball": ["Bola", BALLS], "boot": ["Chuteira", BOOTS], "kit": ["Uniforme", KITS]}
const LIST := [
	{"id": "gols", "title": "Artilheiro", "text": "Marque 10 gols", "n": 10, "prize": ["ball", 1]},
	{"id": "cavadinha", "title": "Sangue frio", "text": "Marque 3 gols de cavadinha", "n": 3, "prize": ["boot", 1]},
	{"id": "angulo", "title": "Onde a coruja dorme", "text": "Marque 3 gols no ângulo seguidos", "n": 3, "prize": ["boot", 4]},
	{"id": "alvo", "title": "Pontaria", "text": "Acerte o alvo em 5 gols seguidos", "n": 5, "prize": ["ball", 4]},
	{"id": "dificil", "title": "Contra o paredão", "text": "Marque 10 gols no goleiro difícil", "n": 10, "prize": ["boot", 3]},
	{"id": "barreira", "title": "Muralha", "text": "Marque um gol de falta com 5 na barreira", "n": 1, "prize": ["ball", 2]},
	{"id": "efeito", "title": "Folha seca", "text": "Marque 3 gols de falta com muito efeito", "n": 3, "prize": ["ball", 3]},
	{"id": "longe", "title": "Tiro de longe", "text": "Marque um gol de falta a 28 metros ou mais", "n": 1, "prize": ["boot", 2]},
	{"id": "perfeita", "title": "Sem errar", "text": "Vença uma disputa sem perder cobrança", "n": 1, "prize": ["kit", 1]},
	{"id": "vitorias", "title": "Cinco vitórias", "text": "Vença 5 disputas de pênaltis", "n": 5, "prize": ["kit", 2]},
	{"id": "semi", "title": "Entre os quatro", "text": "Chegue à semifinal do campeonato", "n": 1, "prize": ["kit", 3]},
	{"id": "taca", "title": "Campeão", "text": "Ganhe o campeonato", "n": 1, "prize": ["ball", 5]},
	{"id": "gols100", "title": "Centenário", "text": "Marque 100 gols", "n": 100, "prize": ["ball", 6], "long": true},
	{"id": "angulo25", "title": "Dono do ângulo", "text": "Marque 25 gols no ângulo", "n": 25, "prize": ["boot", 5], "long": true},
	{"id": "falta50", "title": "Cobrador oficial", "text": "Marque 50 gols de falta", "n": 50, "prize": ["kit", 4], "long": true},
	{"id": "longe15", "title": "Canhão", "text": "Marque 15 gols de falta a 28 metros ou mais", "n": 15, "prize": ["boot", 6], "long": true},
	{"id": "barreira20", "title": "Fura barreira", "text": "Marque 20 gols de falta com 5 na barreira", "n": 20, "prize": ["ball", 7], "long": true},
	{"id": "seguidos15", "title": "Implacável", "text": "Marque 15 gols seguidos no goleiro difícil", "n": 15, "prize": ["kit", 5], "long": true},
	{"id": "dificil100", "title": "Terror do paredão", "text": "Marque 100 gols no goleiro difícil", "n": 100, "prize": ["boot", 7], "long": true},
	{"id": "vitorias50", "title": "Veterano", "text": "Vença 50 disputas de pênaltis", "n": 50, "prize": ["kit", 6], "long": true},
	{"id": "perfeitas10", "title": "Perfeccionista", "text": "Vença 10 disputas sem perder cobrança", "n": 10, "prize": ["boot", 8], "long": true},
	{"id": "tacas5", "title": "Dinastia", "text": "Ganhe 5 campeonatos", "n": 5, "prize": ["kit", 7], "long": true},
	{"id": "invicta", "title": "Taça perfeita", "text": "Ganhe um campeonato sem perder cobrança", "n": 1, "prize": ["ball", 9], "long": true},
	{"id": "gols500", "title": "Lenda da área", "text": "Marque 500 gols", "n": 500, "prize": ["ball", 8], "long": true},
	{"id": "tacas12", "title": "Sala de troféus", "text": "Ganhe 12 campeonatos (3 modelos de taça)", "n": 12, "prize": ["boot", 9], "long": true},
	{"id": "tacas48", "title": "Meia coleção", "text": "Ganhe 48 campeonatos (12 modelos de taça)", "n": 48, "prize": ["ball", 10], "long": true},
	{"id": "tacas96", "title": "Coleção completa", "text": "Ganhe as 24 taças, 4 vezes cada", "n": 96, "prize": ["ball", 11], "long": true}]
var count := {}
var fresh: Array = []     # cumpridos na partida atual

func load_file() -> void:
	if not FileAccess.file_exists(PATH): return
	var got = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if typeof(got) != TYPE_DICTIONARY: return
	for c in LIST: count[c.id] = clampi(int(got.get(c.id, 0)), 0, c.n)

func save_file() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(count)); f.close()

## taças ganhas antes de o desafio existir também contam
func catch_up(titles: int) -> void:
	for c in LIST:
		if c.id in ["tacas12", "tacas48", "tacas96"]: count[c.id] = clampi(maxi(titles, count.get(c.id, 0)), 0, c.n)

func progress(c: Dictionary) -> int: return count.get(c.id, 0)
func done(c: Dictionary) -> bool: return progress(c) >= c.n
func total_done() -> int: return LIST.filter(done).size()
func prize_name(c: Dictionary) -> String: return "%s %s" % [KINDS[c.prize[0]][0], KINDS[c.prize[0]][1][c.prize[1]].name]

## desafio que libera o item, ou {} se ele já vem com o jogo
func key_for(kind: String, i: int) -> Dictionary:
	for c in LIST:
		if c.prize[0] == kind and c.prize[1] == i: return c
	return {}
func has_item(kind: String, i: int) -> bool:
	var c := key_for(kind, i); return c.is_empty() or done(c)

func _step(id: String, ok: bool, in_a_row := false) -> Array:
	var c: Dictionary = LIST.filter(func(x): return x.id == id)[0]
	if done(c): return []
	if not ok:
		if in_a_row: count[id] = 0
		return []
	count[id] = progress(c) + 1
	if not done(c): return []
	fresh.append(c); return [c]

## cobrança do jogador; só vale com goleiro no gol
func on_kick(e: Dictionary) -> Array:
	if not e.keeper: return []
	var out: Array = []; var g: bool = e.goal; var foul: bool = e.mode == "freekick"
	out += _step("gols", g); out += _step("cavadinha", g and e.chip); out += _step("angulo", g and e.angle, true)
	if e.has_target: out += _step("alvo", g and e.on_target, true)
	out += _step("dificil", g and e.level >= 2.0)
	out += _step("barreira", g and foul and e.wall == 5)
	out += _step("efeito", g and foul and absf(e.bend) >= 0.9)
	out += _step("longe", g and foul and e.distance >= 28.0)
	out += _step("gols100", g); out += _step("gols500", g); out += _step("angulo25", g and e.angle)
	out += _step("falta50", g and foul); out += _step("longe15", g and foul and e.distance >= 28.0); out += _step("barreira20", g and foul and e.wall == 5)
	if e.level >= 2.0: out += _step("dificil100", g); out += _step("seguidos15", g, true)
	save_file(); return out

func on_match(won: bool, clean: bool) -> Array:
	var out: Array = _step("vitorias", won) + _step("perfeita", won and clean) + _step("vitorias50", won) + _step("perfeitas10", won and clean); save_file(); return out

func on_cup(round_won: int, clean := false) -> Array:
	var out: Array = _step("semi", round_won >= 1) + _step("taca", round_won >= 3) + _step("tacas5", round_won >= 3) + _step("tacas12", round_won >= 3) + _step("tacas48", round_won >= 3) + _step("tacas96", round_won >= 3) + _step("invicta", round_won >= 3 and clean); save_file(); return out
