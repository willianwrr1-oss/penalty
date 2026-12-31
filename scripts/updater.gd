extends Node
## Consulta a última Release, baixa o APK e abre o instalador do Android.
signal status(text: String, has_update: bool)
const V := preload("res://scripts/version.gd")
var apk_url := ""
var remote_code := 0
var busy := false
var by_page := false
var api := HTTPRequest.new()
var dl := HTTPRequest.new()

func _ready() -> void:
	add_child(api); add_child(dl)
	api.timeout = 12.0
	api.request_completed.connect(_on_api)
	dl.request_completed.connect(_on_dl)
	var j = _java()
	if j: j.cleanup(_activity())

func _activity():
	return Engine.get_singleton("AndroidRuntime").getActivity()

func _java():
	if not Engine.has_singleton("AndroidRuntime"): return null
	return JavaClassWrapper.wrap("com.willian.penaltipro.PenaltiUpdater")

func installed_code() -> int:
	var j = _java()
	return int(j.versionCode(_activity())) if j else 0

## A página de downloads redireciona para a versão mais nova e não entra no limite de 60 consultas por hora da API.
## A API fica de reserva.
func check() -> void:
	if busy: return
	status.emit("Verificando...", false); by_page = true; api.max_redirects = 0
	if api.request("https://github.com/%s/releases/latest" % V.REPO, ["User-Agent: PenaltiPro"]) != OK: _ask_api()

func _ask_api() -> void:
	by_page = false; api.max_redirects = 8
	var err := api.request("https://api.github.com/repos/%s/releases/latest" % V.REPO,
		["Accept: application/vnd.github+json", "User-Agent: PenaltiPro"])
	if err != OK: status.emit("Não foi possível verificar. Tente de novo.", false)

## "Location: https://github.com/dono/repo/releases/tag/v0.10.0-123" -> "v0.10.0-123"
static func tag_from(headers: PackedStringArray) -> String:
	for h in headers:
		if h.to_lower().begins_with("location:") and h.contains("/releases/tag/"): return h.get_slice("/releases/tag/", 1).strip_edges().uri_decode()
	return ""

func _on_api(result: int, code: int, h: PackedStringArray, body: PackedByteArray) -> void:
	if by_page:
		var tag := tag_from(h)
		if tag == "": _ask_api.call_deferred(); return
		apk_url = "https://github.com/%s/releases/download/%s/Penalti-Pro.apk" % [V.REPO, tag]; _compare(tag); return
	if code in [403, 429]: status.emit("O GitHub limitou as consultas desta rede. Tente de novo em até 1 hora ou troque entre Wi-Fi e dados móveis.", false); return
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		status.emit("Sem conexão com o GitHub. Confira a internet." if code == 0 else "O GitHub não respondeu (código %d). Tente mais tarde." % code, false); return
	var j = JSON.parse_string(body.get_string_from_utf8())
	if typeof(j) != TYPE_DICTIONARY: status.emit("Resposta inválida.", false); return
	apk_url = ""
	for a in j.get("assets", []):
		if str(a.name).ends_with(".apk"): apk_url = a.browser_download_url
	_compare(str(j.get("tag_name", "")))

func _compare(tag: String) -> void:
	remote_code = int(tag.get_slice("-", 1))
	if apk_url != "" and remote_code > installed_code():
		status.emit("Nova versão disponível: %s" % tag, true)
	else:
		status.emit("Você está na versão mais recente (%s)." % V.NAME, false)

func install() -> void:
	if busy or apk_url == "": return
	var j = _java()
	if j == null: OS.shell_open(apk_url); return
	if not j.canInstall(_activity()):
		j.askPermission(_activity())
		status.emit("Permita instalar apps, volte e toque de novo.", true); return
	busy = true
	dl.download_file = "user://update.apk"
	if dl.request(apk_url, ["User-Agent: PenaltiPro"]) != OK:
		busy = false; status.emit("Falha ao iniciar o download.", true)

func _process(_dt: float) -> void:
	if busy and dl.get_body_size() > 0:
		status.emit("Baixando... %d%%" % (100 * dl.get_downloaded_bytes() / dl.get_body_size()), false)

func _on_dl(result: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
	busy = false
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		status.emit("Download falhou (código %d)." % code, true); return
	var msg: String = str(_java().install(_activity(), ProjectSettings.globalize_path("user://update.apk")))
	status.emit("Confirme a instalação." if msg == "" else msg, msg != "")
