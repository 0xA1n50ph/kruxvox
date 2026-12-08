extends Node
## Renderização de uma música em vídeo (MP4, H.264 + AAC), sem perder quadros.
##
## O app principal (ui/render_dialog.gd) grava a tarefa em user://render/job.json e
## abre outro processo do KRUXVOX com `--fixed-fps <fps> --audio-driver Dummy --
## --render=<job>`. Nesse processo o tempo é simulado (cada quadro avança exatamente
## 1/fps), o analisador lê o espectro do áudio decodificado (offline_spectrum.gd) e a
## imagem final é composta numa SubViewport do tamanho do vídeo, independente da
## janela. Cada quadro é lido da GPU e enviado cru (RGBA) ao ffmpeg por pipe; o ffmpeg
## junta o áudio original e grava o MP4. O progresso vai para user://render/status.json,
## que o app principal lê; um arquivo user://render/cancel pede o cancelamento.

const RenderView := preload("res://scripts/ui/render_view.gd")

const FORMATS := [
	{"label": "16:9 · 1920 × 1080 (YouTube)", "size": Vector2i(1920, 1080)},
	{"label": "9:16 · 1080 × 1920 (Reels, TikTok, Shorts)", "size": Vector2i(1080, 1920)},
	{"label": "1:1 · 1080 × 1080 (Instagram)", "size": Vector2i(1080, 1080)},
	{"label": "16:9 · 3840 × 2160 (4K)", "size": Vector2i(3840, 2160)},
]
const FPS_OPTIONS := [30, 60]
const QUALITIES := ["Alta", "Média", "Leve"]
## Bits por pixel por quadro (H.264): 1080p60 em "Alta" fica em ~15 Mbps.
const BITS_PER_PIXEL := [0.12, 0.08, 0.05]
const AUDIO_KBPS := 320

const DIR := "user://render"
const JOB_PATH := DIR + "/job.json"
const STATUS_PATH := DIR + "/status.json"
const CANCEL_PATH := DIR + "/cancel"
## Onde procurar o ffmpeg: ao lado do executável exportado (o build inclui), na pasta
## tools/ do projeto (desenvolvimento) e, por último, no PATH.
const FFMPEG_PATHS := [
	"ffmpeg/ffmpeg.exe",
	"res://tools/ffmpeg/ffmpeg.exe",
]

enum Phase { RENDERING, ENCODING, DONE, FAILED, CANCELLED }

var main: Node
var job := {}
var frames_total := 0
var frames_done := 0
var phase := Phase.RENDERING
var message := ""

var _out_vp: SubViewport
var _pipe: FileAccess
var _stderr: FileAccess
var _ffmpeg_pid := -1
var _bytes_per_frame := 0
var _pix_fmt := "rgba"
var _started_ms := 0
var _last_status_ms := -1000
var _view: RenderView
var _ticks := 0
var _opened_unix := 0


# --- Lado do app principal -------------------------------------------------------

static func bitrate_kbps(size: Vector2i, fps: int, quality: int) -> int:
	var bpp: float = BITS_PER_PIXEL[clampi(quality, 0, BITS_PER_PIXEL.size() - 1)]
	return maxi(int(size.x * size.y * fps * bpp / 1000.0), 2000)


## Caminho do ffmpeg, ou "" se não houver nenhum.
static func ffmpeg_path() -> String:
	for p: String in FFMPEG_PATHS:
		var full := ProjectSettings.globalize_path(p) if p.begins_with("res://") \
			else OS.get_executable_path().get_base_dir().path_join(p)
		if FileAccess.file_exists(full):
			return full
	var out := []
	if OS.execute("ffmpeg", ["-hide_banner", "-version"], out) == 0:
		return "ffmpeg"
	return ""


## Grava a tarefa e abre o processo de renderização. Devolve o PID (ou -1).
static func launch(job_data: Dictionary) -> int:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	for p: String in [STATUS_PATH, CANCEL_PATH]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	var f := FileAccess.open(JOB_PATH, FileAccess.WRITE)
	if f == null:
		return -1
	f.store_string(JSON.stringify(job_data, "\t"))
	f.close()
	var args := PackedStringArray()
	# Rodando pelo editor ou por `godot --path .`, o executável é o do Godot.
	if not OS.has_feature("template"):
		args.append_array(["--path", ProjectSettings.globalize_path("res://")])
	args.append_array(["--fixed-fps", str(job_data.fps), "--audio-driver", "Dummy",
		"--", "--render=" + ProjectSettings.globalize_path(JOB_PATH)])
	return OS.create_process(OS.get_executable_path(), args)


static func read_status() -> Dictionary:
	if not FileAccess.file_exists(STATUS_PATH):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(STATUS_PATH))
	return data if data is Dictionary else {}


static func request_cancel() -> void:
	var f := FileAccess.open(CANCEL_PATH, FileAccess.WRITE)
	if f:
		f.store_string("1")


# --- Lado do processo de renderização --------------------------------------------

static func load_job(path: String) -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}


## Chamado por main._ready quando o app abre com --render=<job>. `display` e `grade`
## (a imagem final e a camada de cor) passam para uma SubViewport do tamanho do vídeo.
func setup(m: Node, j: Dictionary, display: Control, grade: Control) -> bool:
	main = m
	job = j
	_opened_unix = int(Time.get_unix_time_from_system())
	var size := Vector2i(int(job.width), int(job.height))
	var fps := int(job.fps)
	frames_total = maxi(int(round(float(job.duration) * fps)), 1)

	_out_vp = SubViewport.new()
	_out_vp.size = size
	_out_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_out_vp)
	display.reparent(_out_vp, false)
	grade.reparent(_out_vp, false)

	_view = RenderView.new()
	var layer := CanvasLayer.new()
	layer.layer = 30
	add_child(layer)
	layer.add_child(_view)
	_view.setup(self, _out_vp.get_texture())
	_view.cancel_requested.connect(cancel)

	if not main.analyzer.start_offline(str(job.audio), float(job.start)):
		_fail(main.analyzer.last_error)
		return false
	if not _start_ffmpeg(size, fps):
		return false
	_started_ms = Time.get_ticks_msec()
	_write_status(true)
	return true


## Tarefa ausente ou ilegível: só fecha (o app principal mostra o erro pelo status).
func fail_without_job() -> void:
	phase = Phase.FAILED
	message = tr("Tarefa de renderização inválida.")
	_write_status(true)
	get_tree().quit()


func _start_ffmpeg(size: Vector2i, fps: int) -> bool:
	var exe := ffmpeg_path()
	if exe == "":
		_fail(tr("ffmpeg não encontrado."))
		return false
	var out := str(job.output)
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	_bytes_per_frame = size.x * size.y * 4
	var args := PackedStringArray([
		"-y", "-hide_banner", "-loglevel", "error",
		# Vídeo: quadros crus pelo stdin.
		"-f", "rawvideo", "-pix_fmt", _pix_fmt, "-s", "%dx%d" % [size.x, size.y],
		"-framerate", str(fps), "-i", "-",
		# Áudio: o arquivo original, no mesmo trecho.
		"-ss", "%.3f" % float(job.start), "-t", "%.3f" % float(job.duration), "-i", str(job.audio),
		"-map", "0:v:0", "-map", "1:a:0",
		"-vf", "scale=out_color_matrix=bt709:out_range=tv", "-pix_fmt", "nv12",
		# H.264 do Windows (Media Foundation): o build LGPL do ffmpeg não traz o x264.
		# Perfil High (100); o padrão do h264_mf é Constrained Baseline.
		"-c:v", "h264_mf", "-profile:v", "100", "-b:v", "%dk" % int(job.bitrate_kbps), "-g", str(fps * 2),
		# O h264_mf não grava a cor no stream: o filtro h264_metadata marca BT.709 (faixa
		# limitada), senão alguns players adivinham e as cores mudam.
		"-bsf:v", "h264_metadata=colour_primaries=1:transfer_characteristics=1:matrix_coefficients=1:video_full_range_flag=0",
		"-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709", "-color_range", "tv",
		"-c:a", "aac", "-b:a", "%dk" % AUDIO_KBPS,
		"-movflags", "+faststart", out,
	])
	# Pipes bloqueantes: cada quadro é escrito inteiro (o ffmpeg dita o ritmo). O stderr
	# só é lido depois que o ffmpeg sai; com -loglevel error ele quase não escreve.
	var r := OS.execute_with_pipe(exe, args, true)
	if r.is_empty():
		_fail(tr("Não foi possível iniciar o ffmpeg."))
		return false
	_pipe = r.stdio
	_stderr = r.stderr
	_ffmpeg_pid = int(r.pid)
	return true


func _process(_delta: float) -> void:
	_ticks += 1
	match phase:
		Phase.RENDERING:
			_render_step()
		Phase.ENCODING:
			if not OS.is_process_running(_ffmpeg_pid):
				_finish_encoding()
	_write_status(false)


## A textura da SubViewport tem o quadro desenhado no fim do quadro anterior: no
## quadro n lemos o n-1. Por isso o primeiro tique não lê nada.
func _render_step() -> void:
	if _ticks % 15 == 0 and _cancel_requested():
		cancel()
		return
	if _ticks == 1:
		return
	if not OS.is_process_running(_ffmpeg_pid):
		_fail(_ffmpeg_error(tr("O ffmpeg parou durante a renderização.")))
		return
	var img := _out_vp.get_texture().get_image()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	_pipe.store_buffer(img.get_data())
	frames_done += 1
	if frames_done >= frames_total:
		_pipe.close()   # fim do vídeo: o ffmpeg termina de gravar e sai
		_pipe = null
		phase = Phase.ENCODING


## Pedido de cancelamento feito depois que este processo abriu (um arquivo antigo,
## de outra gravação, é ignorado).
func _cancel_requested() -> bool:
	if not FileAccess.file_exists(CANCEL_PATH):
		return false
	return FileAccess.get_modified_time(CANCEL_PATH) >= _opened_unix - 1


func _finish_encoding() -> void:
	var out := str(job.output)
	if FileAccess.file_exists(out) and FileAccess.open(out, FileAccess.READ).get_length() > 0:
		phase = Phase.DONE
		_write_status(true)
		get_tree().quit()
	else:
		_fail(_ffmpeg_error(tr("O ffmpeg não gerou o vídeo.")))


func cancel() -> void:
	if phase in [Phase.DONE, Phase.FAILED, Phase.CANCELLED]:
		return
	phase = Phase.CANCELLED
	_stop_ffmpeg()
	_remove_partial(str(job.output))
	_write_status(true)
	get_tree().quit()


## O Windows pode manter o arquivo preso por um instante depois que o ffmpeg sai.
static func _remove_partial(path: String) -> void:
	for i in 10:
		if not FileAccess.file_exists(path) or DirAccess.remove_absolute(path) == OK:
			return
		OS.delay_msec(100)


func _fail(text: String) -> void:
	phase = Phase.FAILED
	message = text
	_stop_ffmpeg()
	_write_status(true)
	if _view:
		_view.show_error(text)
	else:
		get_tree().quit()


func _stop_ffmpeg() -> void:
	if _pipe:
		_pipe.close()
		_pipe = null
	if _ffmpeg_pid > 0 and OS.is_process_running(_ffmpeg_pid):
		OS.kill(_ffmpeg_pid)
		# Espera sair (até ~2 s) para o arquivo parcial não ficar preso.
		var waited := 0
		while OS.is_process_running(_ffmpeg_pid) and waited < 2000:
			OS.delay_msec(20)
			waited += 20


func _ffmpeg_error(fallback: String) -> String:
	if _stderr == null:
		return fallback
	var text := _stderr.get_as_text().strip_edges()
	if text == "":
		return fallback
	var lines := text.split("\n")
	return "%s\n%s" % [fallback, lines[lines.size() - 1].strip_edges()]


## Fecha a janela = cancelar (e sair).
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if phase == Phase.FAILED:
			get_tree().quit()
		else:
			cancel()


func is_encoding() -> bool:
	return phase == Phase.ENCODING


func progress() -> float:
	return clampf(float(frames_done) / frames_total, 0.0, 1.0)


## Segundos estimados até o fim (−1 enquanto não dá para estimar).
func eta() -> float:
	if frames_done < 10:
		return -1.0
	var elapsed := (Time.get_ticks_msec() - _started_ms) / 1000.0
	return elapsed / frames_done * (frames_total - frames_done)


func _write_status(force: bool) -> void:
	var now := Time.get_ticks_msec()
	if not force and now - _last_status_ms < 250:
		return
	_last_status_ms = now
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var names := {Phase.RENDERING: "rendering", Phase.ENCODING: "encoding", Phase.DONE: "done",
		Phase.FAILED: "failed", Phase.CANCELLED: "cancelled"}
	var data := {
		"state": names[phase], "progress": progress(), "frame": frames_done,
		"frames": frames_total, "eta": eta(), "message": message, "output": str(job.get("output", "")),
	}
	var tmp := STATUS_PATH + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data))
	f.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(STATUS_PATH))
	if _view:
		_view.refresh()
