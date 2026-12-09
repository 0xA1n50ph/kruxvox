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

## Proporção do quadro (o formato) e resolução são independentes: qualquer formato sai
## em 720p até 4K. A resolução é o lado menor (1080p em 9:16 = 1080 × 1920).
const ASPECTS := [
	{"label": "16:9 (YouTube)", "ratio": Vector2i(16, 9), "tag": "16x9"},
	{"label": "9:16 (Reels, TikTok, Shorts)", "ratio": Vector2i(9, 16), "tag": "9x16"},
	{"label": "1:1 (Instagram)", "ratio": Vector2i(1, 1), "tag": "1x1"},
	{"label": "4:5 (Instagram)", "ratio": Vector2i(4, 5), "tag": "4x5"},
]
const RESOLUTIONS := [
	{"label": "720p", "short": 720, "tag": "-720p"},
	{"label": "1080p (Full HD)", "short": 1080, "tag": ""},
	{"label": "1440p (2K)", "short": 1440, "tag": "-1440p"},
	{"label": "2160p (4K)", "short": 2160, "tag": "-4k"},
]
const FPS_OPTIONS := [30, 60]
const QUALITIES := ["Máxima", "Alta", "Média", "Leve"]
## Bits por pixel por quadro (H.264): 1080p60 fica em ~100 / 50 / 30 / 17 Mbps. Os
## visuais (feedback, caleidoscópio, aberração cromática, posterize) têm ruído fino por
## pixel, que nenhum codec comprime bem: num trecho sem perdas, 1080p60 a 50 Mbps fica
## em ~37 dB PSNR e a 100 Mbps em ~41 dB. HEVC e AV1 ganham pouco aqui (10–20%).
const BITS_PER_PIXEL := [0.80, 0.40, 0.24, 0.14]
## Teto do bitrate automático (4K60 em "Máxima" daria ~400 Mbps); o manual vai até MAX_MANUAL_MBPS.
const MAX_KBPS := 200000
const MAX_MANUAL_MBPS := 500

## Contêineres e o que cada um aceita (ids de VIDEO_CODECS / AUDIO_CODECS).
const CONTAINERS := [
	{"label": "MP4", "ext": "mp4", "video": ["h264", "hevc", "av1"], "audio": ["aac", "opus", "flac"]},
	{"label": "MOV", "ext": "mov", "video": ["h264", "hevc", "prores"], "audio": ["aac", "pcm"]},
	{"label": "MKV", "ext": "mkv", "video": ["h264", "hevc", "av1", "prores", "ffv1"], "audio": ["aac", "opus", "flac", "pcm"]},
	{"label": "WebM", "ext": "webm", "video": ["av1"], "audio": ["opus"]},
]
## factor: bitrate relativo ao H.264 na mesma qualidade. gpu/cpu: há encoder desse tipo.
## Codecs sem bitrate (intra, para edição) usam a Qualidade como perfil e `bpp` só para
## a estimativa de tamanho.
const VIDEO_CODECS := [
	{"id": "h264", "label": "H.264 (toca em tudo)", "short": "H.264", "factor": 1.0, "bitrate": true, "gpu": true, "cpu": true},
	{"id": "hevc", "label": "H.265 / HEVC", "short": "HEVC", "factor": 0.85, "bitrate": true, "gpu": true, "cpu": false},
	{"id": "av1", "label": "AV1", "short": "AV1", "factor": 0.8, "bitrate": true, "gpu": true, "cpu": true},
	{"id": "prores", "label": "ProRes (para edição)", "short": "ProRes", "bitrate": false, "gpu": false, "cpu": true,
		"bpp": [5.3, 3.55, 2.37, 1.64]},
	{"id": "ffv1", "label": "FFV1 (sem perdas)", "short": "FFV1", "bitrate": false, "gpu": false, "cpu": true,
		"bpp": [4.0, 4.0, 4.0, 4.0]},
]
## ProRes por Qualidade: 4444, 422 HQ, 422, 422 LT.
const PRORES_PROFILES := [4, 3, 2, 1]
const ENCODERS := ["Automático", "Placa de vídeo (GPU)", "Processador (CPU)"]
enum Encoder { AUTO, GPU, CPU }
const BITRATE_MODES := ["Automático (pela qualidade)", "Manual"]
const KEYINT_OPTIONS := [1, 2, 5, 10]   # segundos entre keyframes
const AUDIO_CODECS := [
	{"id": "aac", "label": "AAC", "short": "AAC", "bitrate": true, "kbps": 0},
	{"id": "opus", "label": "Opus", "short": "Opus", "bitrate": true, "kbps": 0},
	{"id": "flac", "label": "FLAC (sem perdas)", "short": "FLAC", "bitrate": false, "kbps": 1000},
	{"id": "pcm", "label": "PCM 24-bit (sem compressão)", "short": "PCM", "bitrate": false, "kbps": 2304},
]
const AUDIO_KBPS_OPTIONS := [128, 192, 256, 320]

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
var encoder_name := ""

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

## Tamanho do vídeo (sempre par, como o H.264 em 4:2:0 exige).
static func video_size(aspect: int, resolution: int) -> Vector2i:
	var r: Vector2i = ASPECTS[clampi(aspect, 0, ASPECTS.size() - 1)].ratio
	var short: int = RESOLUTIONS[clampi(resolution, 0, RESOLUTIONS.size() - 1)].short
	var long := int(round(float(short) * maxi(r.x, r.y) / mini(r.x, r.y) / 2.0)) * 2
	return Vector2i(long, short) if r.x >= r.y else Vector2i(short, long)


static func codec_index(id: String) -> int:
	for i in VIDEO_CODECS.size():
		if VIDEO_CODECS[i].id == id:
			return i
	return 0


static func audio_index(id: String) -> int:
	for i in AUDIO_CODECS.size():
		if AUDIO_CODECS[i].id == id:
			return i
	return 0


## Bitrate automático do vídeo, pela qualidade e pelo codec (0 para codecs sem bitrate).
static func bitrate_kbps(size: Vector2i, fps: int, quality: int, codec := 0) -> int:
	var c: Dictionary = VIDEO_CODECS[clampi(codec, 0, VIDEO_CODECS.size() - 1)]
	if not c.bitrate:
		return 0
	var bpp: float = BITS_PER_PIXEL[clampi(quality, 0, BITS_PER_PIXEL.size() - 1)] * float(c.factor)
	return clampi(int(size.x * size.y * fps * bpp / 1000.0), 4000, MAX_KBPS)


## Bitrate aproximado do arquivo (vídeo), para a estimativa de tamanho.
static func estimate_kbps(size: Vector2i, fps: int, quality: int, codec: int, kbps: int) -> int:
	var c: Dictionary = VIDEO_CODECS[clampi(codec, 0, VIDEO_CODECS.size() - 1)]
	if c.bitrate:
		return kbps
	var bpp: float = c.bpp[clampi(quality, 0, c.bpp.size() - 1)]
	return int(size.x * size.y * fps * bpp / 1000.0)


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
	# O processo de renderização pode estar trocando o arquivo neste instante (leitura
	# vazia ou cortada): JSON.parse_string imprimiria um erro, então usa a instância,
	# que só devolve o código. Quem chama mantém o último status válido.
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(STATUS_PATH)) != OK:
		return {}
	return json.data if json.data is Dictionary else {}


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
	var codec := str(job.get("vcodec", "h264"))
	var acodec := str(job.get("acodec", "aac"))
	var ext := out.get_extension().to_lower()
	var candidates := encoder_candidates(codec, int(job.get("encoder", Encoder.AUTO)),
		int(job.bitrate_kbps), fps, int(job.get("keyint", 2)), int(job.get("quality", 1)))
	var enc := {}
	for c: Dictionary in candidates:
		if not c.hw or _encoder_works(exe, c, size, fps):
			enc = c
			break
	if enc.is_empty():
		var label: String = VIDEO_CODECS[codec_index(codec)].short
		_fail(tr("Nenhum encoder de %s funcionou neste computador. Tente outro codec ou o encoder Automático.") % label)
		return false
	encoder_name = "%s%s" % [enc.name, " (GPU)" if enc.hw else ""]
	print("KRUXVOX render: %s, %d kbps" % [encoder_name, int(job.bitrate_kbps)])

	var args := PackedStringArray([
		"-y", "-hide_banner", "-loglevel", "error",
		# Vídeo: quadros crus pelo stdin.
		"-f", "rawvideo", "-pix_fmt", _pix_fmt, "-s", "%dx%d" % [size.x, size.y],
		"-framerate", str(fps), "-i", "-",
		# Áudio: o arquivo original, no mesmo trecho.
		"-ss", "%.3f" % float(job.start), "-t", "%.3f" % float(job.duration), "-i", str(job.audio),
		"-map", "0:v:0", "-map", "1:a:0",
	])
	if enc.pix_fmt == "gbrp":
		# Sem perdas: fica em RGB (só perde o alfa).
		args.append_array(["-pix_fmt", "gbrp"])
	else:
		# RGB → YUV com arredondamento exato e croma filtrado (lanczos) em vez do bilinear
		# padrão: as franjas coloridas da aberração cromática borram menos.
		args.append_array([
			# setparams marca BT.709 nos quadros: sem isso ProRes e AV1 saíam com primárias e
			# curva "unknown".
			"-vf", "scale=out_color_matrix=bt709:out_range=tv:flags=lanczos+accurate_rnd+full_chroma_int,"
				+ "setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=tv",
			"-pix_fmt", enc.pix_fmt,
			"-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709", "-color_range", "tv",
		])
	args.append_array(enc.args)
	# O Media Foundation não grava a cor no stream: os filtros *_metadata marcam BT.709
	# (faixa limitada), senão alguns players adivinham e as cores mudam.
	match codec:
		"h264", "hevc":
			args.append_array(["-bsf:v", "%s_metadata=colour_primaries=1:transfer_characteristics=1:matrix_coefficients=1:video_full_range_flag=0" % codec])
		"av1":
			args.append_array(["-bsf:v", "av1_metadata=color_primaries=1:transfer_characteristics=1:matrix_coefficients=1:color_range=tv"])
	if codec == "hevc" and ext in ["mp4", "mov"]:
		args.append_array(["-tag:v", "hvc1"])   # a Apple (QuickTime, iPhone) só toca HEVC marcado como hvc1
	var akbps := "%dk" % int(job.get("audio_kbps", 320))
	match acodec:
		"opus": args.append_array(["-c:a", "libopus", "-b:a", akbps])
		"flac": args.append_array(["-c:a", "flac"])
		"pcm": args.append_array(["-c:a", "pcm_s24le"])
		_: args.append_array(["-c:a", "aac", "-b:a", akbps])
	if ext in ["mp4", "mov"]:
		args.append_array(["-movflags", "+faststart"])
	args.append(out)
	# Pipes bloqueantes: cada quadro é escrito inteiro (o ffmpeg dita o ritmo). O stderr
	# só é lido depois que o ffmpeg sai; com -loglevel error ele quase não escreve.
	var r := OS.execute_with_pipe(exe, args, true)
	if r.is_empty():
		_fail(tr("Não foi possível iniciar o ffmpeg."))
		return false
	_pipe = r.stdio
	_stderr = r.stderr
	_ffmpeg_pid = int(r.pid)
	if _view:
		_view.refresh_detail()
	return true


## Encoders a tentar, em ordem, para o codec e a preferência (GPU/CPU/Automático).
## Cada um: {name, hw, args (a partir de -c:v), pix_fmt}. Os de GPU são testados antes
## (_encoder_works); a ordem vem de medições num trecho sem perdas: em H.264 o MFT da
## placa (Media Foundation, qualquer fabricante) rendeu mais por bit que o NVENC; em
## HEVC o MFT ficou bem atrás, então vem por último. HEVC não tem encoder de CPU no
## build LGPL (o libkvazaar trava).
static func encoder_candidates(codec: String, pref: int, kbps: int, fps: int, keyint: int, quality: int) -> Array:
	var rate := ["-b:v", "%dk" % kbps]
	var peak := ["-maxrate", "%dk" % int(kbps * 1.5), "-bufsize", "%dk" % (kbps * 2)]
	var gop := ["-g", str(fps * keyint)]
	var high := ["-profile:v", "high"] if codec == "h264" else []
	var gpu := []
	var cpu := []
	if codec in ["h264", "hevc", "av1"]:
		var mf := _enc(codec + "_mf", true,
			["-hw_encoding", "1"] + (["-profile:v", "100"] if codec == "h264" else []) + rate + gop)
		var nv := _enc(codec + "_nvenc", true,
			["-preset", "p7", "-tune", "hq", "-rc", "vbr", "-spatial-aq", "1", "-bf", "3"] + high + rate + peak + gop)
		var amf := _enc(codec + "_amf", true, ["-quality", "quality", "-rc", "vbr_peak"] + high + rate + peak + gop)
		var qsv := _enc(codec + "_qsv", true, ["-preset", "veryslow"] + high + rate + peak + gop)
		gpu = [mf, nv, amf, qsv] if codec == "h264" else [nv, amf, qsv, mf]
	match codec:
		"h264":
			cpu = [_enc("h264_mf", false, ["-profile:v", "100"] + rate + gop)]
		"av1":
			cpu = [_enc("libsvtav1", false, ["-preset", "8"] + rate + gop, "yuv420p")]
		"prores":
			var prof: int = PRORES_PROFILES[clampi(quality, 0, PRORES_PROFILES.size() - 1)]
			cpu = [_enc("prores_ks", false, ["-profile:v", str(prof), "-vendor", "apl0"],
				"yuv444p10le" if prof == 4 else "yuv422p10le")]
		"ffv1":
			cpu = [_enc("ffv1", false, ["-level", "3", "-slices", "24", "-slicecrc", "1", "-g", "1"], "gbrp")]
	match pref:
		Encoder.GPU:
			return gpu if not gpu.is_empty() else cpu
		Encoder.CPU:
			return cpu if not cpu.is_empty() else gpu
	return gpu + cpu


static func _enc(name: String, hw: bool, args: Array, pix_fmt := "nv12") -> Dictionary:
	return {"name": name, "hw": hw, "args": PackedStringArray(["-c:v", name] + args), "pix_fmt": pix_fmt}


## Testa um encoder de GPU com meio segundo de vídeo no tamanho, fps e ajustes da tarefa
## (alguns não aceitam 4K60 ou 9:16; os de outro fabricante falham na hora).
static func _encoder_works(exe: String, enc: Dictionary, size: Vector2i, fps: int) -> bool:
	var args := PackedStringArray(["-hide_banner", "-loglevel", "error",
		"-f", "lavfi", "-i", "testsrc2=s=%dx%d:r=%d" % [size.x, size.y, fps], "-t", "0.5",
		"-pix_fmt", enc.pix_fmt])
	args.append_array(enc.args)
	args.append_array(["-f", "null", "-"])
	var out := []
	return OS.execute(exe, args, out, true) == 0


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
	# No Windows a troca falha se o app principal estiver lendo o status nesse instante.
	# Atualizações de progresso podem se perder (vem outra em 250 ms); as finais não.
	var attempts := 40 if force else 1
	for i in attempts:
		if DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp),
				ProjectSettings.globalize_path(STATUS_PATH)) == OK:
			break
		OS.delay_msec(5)
	if _view:
		_view.refresh()
