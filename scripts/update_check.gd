extends Node
## Aviso de nova versão: consulta a última release do GitHub e compara com a versão
## do app (`application/config/version` no project.godot; o build grava a versão da
## release ali antes de exportar). Só lê a API pública: a única coisa enviada é o
## pedido HTTP em si. Roda uma vez ao abrir (se "Procurar atualizações ao abrir"
## estiver ligado em Configurações › Geral) e quando a pessoa clica em "Procurar agora".
## Nunca em --write-movie.

signal changed

const API_URL := "https://api.github.com/repos/0xA1n50ph/kruxvox/releases/latest"
const RELEASES_URL := "https://github.com/0xA1n50ph/kruxvox/releases/latest"
const TIMEOUT := 10.0

enum Status { IDLE, CHECKING, UP_TO_DATE, AVAILABLE, FAILED }

var status := Status.IDLE
## Versão da última release ("0.3.0"), quando a consulta deu certo.
var latest := ""
## Página da release no GitHub (notas e downloads).
var release_url := RELEASES_URL

var _http: HTTPRequest


static func current_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0.0.0"))


## Verdadeiro se a versão `a` ("1.2.3", com ou sem "v") é mais nova que `b`.
## Versões fora do formato X.Y.Z nunca contam como mais novas.
static func is_newer(a: String, b: String) -> bool:
	var va := parse_version(a)
	var vb := parse_version(b)
	if va.is_empty() or vb.is_empty():
		return false
	for i in 3:
		if va[i] != vb[i]:
			return va[i] > vb[i]
	return false


## [maior, menor, patch] ou [] se o texto não for X.Y.Z (aceita "v" na frente).
static func parse_version(text: String) -> Array[int]:
	var t := text.strip_edges().trim_prefix("v").trim_prefix("V")
	var parts := t.split(".")
	var out: Array[int] = []
	if parts.size() != 3:
		return out
	for p in parts:
		if not p.is_valid_int() or int(p) < 0:
			return []
		out.append(int(p))
	return out


static func allowed() -> bool:
	return Engine.get_write_movie_path() == ""


func check() -> void:
	if status == Status.CHECKING or not allowed():
		return
	if _http == null:
		_http = HTTPRequest.new()
		_http.timeout = TIMEOUT
		_http.request_completed.connect(_on_completed)
		add_child(_http)
	var headers := PackedStringArray([
		"Accept: application/vnd.github+json",
		"User-Agent: KRUXVOX/%s" % current_version(),
	])
	if _http.request(API_URL, headers) != OK:
		_set_status(Status.FAILED)
		return
	_set_status(Status.CHECKING)


func _on_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_set_status(Status.FAILED)
		return
	var data: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not data is Dictionary or not (data as Dictionary).has("tag_name"):
		_set_status(Status.FAILED)
		return
	var tag := str(data.tag_name)
	if parse_version(tag).is_empty():
		_set_status(Status.FAILED)
		return
	latest = tag.trim_prefix("v").trim_prefix("V")
	var url := str(data.get("html_url", ""))
	release_url = url if url.begins_with("https://github.com/") else RELEASES_URL
	_set_status(Status.AVAILABLE if is_newer(latest, current_version()) else Status.UP_TO_DATE)


func _set_status(s: Status) -> void:
	status = s
	changed.emit()


func open_release_page() -> void:
	OS.shell_open(release_url)
