extends Node
## Analisa o áudio e expõe energia por banda de frequência, energias agregadas
## (bass/mid/high) e um sinal de batida.
##
## Fontes:
##  - FILE: arquivo tocado pelo próprio Godot (audível).
##  - LOOPBACK: o que está tocando na saída padrão do Windows, capturado pelo helper
##    tools/loopback/LoopbackCapture.exe e recebido por UDP.
##  - MIC: dispositivo de entrada do Windows (microfone, Mixagem estéreo, cabo virtual).
##  - OFFLINE: arquivo decodificado e analisado em tempo simulado (offline_spectrum.gd),
##    para a renderização de vídeo; nada toca.
## LOOPBACK e MIC passam pelo bus VizLive, que é analisado mas silenciado.

signal beat(strength: float)

enum Source { FILE, LOOPBACK, MIC, OFFLINE }

const OfflineSpectrum := preload("res://scripts/offline_spectrum.gd")

const BAND_COUNT := 64
const MIN_FREQ := 40.0
const MAX_FREQ := 16000.0
const RANGE_DB := 60.0
const BASS_MAX_HZ := 160.0
const MID_MAX_HZ := 2500.0
const FILE_BUS := "VizFile"
const LIVE_BUS := "VizLive"
const LN2 := 0.693147
const LOOPBACK_PORT := 47321
## Máximo de áudio ao vivo enfileirado antes da análise (segundos).
const LIVE_MAX_QUEUE := 0.04
const HELPER_PATHS := [
	"res://tools/loopback/LoopbackCapture.exe",
	"loopback/LoopbackCapture.exe",  # relativo ao executável exportado
]

var bands := PackedFloat32Array()
var bass := 0.0
var mid := 0.0
var high := 0.0
var level := 0.0
var gain_db := 0.0
var attack_speed := 60.0
var release_speed := 6.0
var beat_ratio := 1.3
var beat_floor := 0.15

## Medidas para o modo "Resposta ao som" (sem suavização; main.gd suaviza).
## level_raw: energia média instantânea. complexity_raw: 0..1 combinando bandas ativas,
## fluxo espectral (mudança), volume e densidade de batidas.
var level_raw := 0.0
var complexity_raw := 0.0
var active_ratio := 0.0
var flux := 0.0
var beat_density := 0.0
var spread := 0.0
var entropy := 0.0
var _prev_raw := PackedFloat32Array()
var _beat_times: Array[float] = []
var _clock := 0.0

var source := Source.FILE
var current_file := ""
var last_error := ""

var _player: AudioStreamPlayer
var _offline: OfflineSpectrum
var _offline_length := 0.0
var _live_player: AudioStreamPlayer
var _edges := PackedFloat32Array()
var _tilt := PackedFloat32Array()
var _bass_end := 0
var _mid_end := 0
var _history := PackedFloat32Array()
var _history_pos := 0
var _beat_cooldown := 0.0
var _prev_bass_raw := 0.0

var _udp: PacketPeerUDP
var _helper_pid := -1
var _gen_playback: AudioStreamGeneratorPlayback
var _gen_rate := 0
var _gen_capacity := 0
var _last_packet_ms := -100000


func _ready() -> void:
	bands.resize(BAND_COUNT)
	_prev_raw.resize(BAND_COUNT)
	_history.resize(60)
	for i in BAND_COUNT + 1:
		_edges.append(MIN_FREQ * pow(MAX_FREQ / MIN_FREQ, float(i) / BAND_COUNT))
	for i in BAND_COUNT:
		var center := sqrt(_edges[i] * _edges[i + 1])
		# Compensa a queda natural de energia nos agudos (~+2.5 dB por oitava).
		_tilt.append(2.5 * log(center / 200.0) / LN2)
		if center < BASS_MAX_HZ:
			_bass_end = i + 1
		if center < MID_MAX_HZ:
			_mid_end = i + 1

	_create_bus(FILE_BUS, false)
	# Silenciado: evita microfonia e, no loopback, evita realimentar a própria saída.
	_create_bus(LIVE_BUS, true)

	_player = AudioStreamPlayer.new()
	_player.bus = FILE_BUS
	_player.finished.connect(_on_player_finished)
	add_child(_player)

	_live_player = AudioStreamPlayer.new()
	_live_player.bus = LIVE_BUS
	add_child(_live_player)


func _exit_tree() -> void:
	_stop_loopback()


func _create_bus(bus_name: String, silent: bool) -> void:
	var idx := AudioServer.bus_count
	AudioServer.add_bus(idx)
	AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, "Master")
	var spectrum := AudioEffectSpectrumAnalyzer.new()
	# 1024 amostras (~23 ms): metade do atraso do 2048, ainda com resolução boa nos graves.
	spectrum.fft_size = AudioEffectSpectrumAnalyzer.FFT_SIZE_1024
	# O padrão (10 ms) olha para trás no histórico; queremos o bloco mais recente.
	# A propriedade não existe em todas as versões do Godot (sumiu na 4.7).
	if &"tap_back_pos" in spectrum:
		spectrum.set(&"tap_back_pos", 0.0)
	AudioServer.add_bus_effect(idx, spectrum, 0)
	if silent:
		var amp := AudioEffectAmplify.new()
		amp.volume_db = -80.0
		AudioServer.add_bus_effect(idx, amp, 1)


# --- Análise -------------------------------------------------------------------

func _process(delta: float) -> void:
	if source == Source.LOOPBACK:
		_poll_loopback()
	elif source == Source.OFFLINE:
		_offline.advance(delta)

	var inst = _get_spectrum()
	var attack := 1.0 - exp(-delta * attack_speed)
	var release := 1.0 - exp(-delta * release_speed)
	var raw_bass := 0.0
	var sum_bass := 0.0
	var sum_mid := 0.0
	var sum_high := 0.0
	var sum_raw := 0.0
	var active := 0
	var frame_flux := 0.0
	var raw := PackedFloat32Array()
	raw.resize(BAND_COUNT)

	for i in BAND_COUNT:
		var e := 0.0
		if inst:
			var mag: Vector2 = inst.get_magnitude_for_frequency_range(_edges[i], _edges[i + 1])
			var db := linear_to_db(maxf(mag.length(), 0.0000001)) + gain_db + _tilt[i]
			e = pow(clampf((db + RANGE_DB) / RANGE_DB, 0.0, 1.0), 1.5)
		sum_raw += e
		raw[i] = e
		if e > 0.3:
			active += 1
		frame_flux += maxf(e - _prev_raw[i], 0.0)
		_prev_raw[i] = e
		var k := attack if e > bands[i] else release
		bands[i] = lerpf(bands[i], e, k)
		if i < _bass_end:
			raw_bass += e
			sum_bass += bands[i]
		elif i < _mid_end:
			sum_mid += bands[i]
		else:
			sum_high += bands[i]

	bass = sum_bass / maxi(_bass_end, 1)
	mid = sum_mid / maxi(_mid_end - _bass_end, 1)
	high = sum_high / maxi(BAND_COUNT - _mid_end, 1)
	level = (bass + mid + high) / 3.0
	_detect_beat(raw_bass / maxi(_bass_end, 1), delta)
	_update_complexity(raw, sum_raw, active, frame_flux, delta)


func _update_complexity(raw: PackedFloat32Array, sum_raw: float, active: int, frame_flux: float, delta: float) -> void:
	var lvl := sum_raw / BAND_COUNT
	level_raw = lvl
	active_ratio = float(active) / BAND_COUNT
	# Espalhamento: entropia normalizada da distribuição de energia entre as bandas.
	# Um único instrumento concentra energia (baixo); uma mixagem cheia espalha (alto).
	var h := 0.0
	if sum_raw > 0.01:
		for e in raw:
			if e > 0.0001:
				var p := e / sum_raw
				h -= p * log(p)
		h /= log(float(BAND_COUNT))
	# A entropia fica alta mesmo com ruído de fundo fraco: realça só a parte superior.
	entropy = h
	var target_spread := clampf((h - 0.72) / 0.2, 0.0, 1.0)
	spread = lerpf(spread, target_spread, 1.0 - exp(-delta * 3.0))
	# Fluxo por segundo (independe da taxa de quadros), suavizado.
	var rate := frame_flux / maxf(delta, 0.001) / BAND_COUNT
	flux = lerpf(flux, clampf(rate * 0.5, 0.0, 1.0), 1.0 - exp(-delta * 4.0))
	_clock += delta
	while not _beat_times.is_empty() and _clock - _beat_times[0] > 4.0:
		_beat_times.pop_front()
	beat_density = clampf(_beat_times.size() / 8.0, 0.0, 1.0)  # 2 batidas/s = 1
	# Pesos calibrados com um áudio de complexidade crescente (bumbo -> + chimbal ->
	# + baixo/acordes -> + arpejo): ~0.17 / 0.46 / 0.65 / 0.72.
	complexity_raw = clampf(
		0.5 * spread
		+ 0.2 * clampf(active_ratio * 3.0, 0.0, 1.0)
		+ 0.2 * flux
		+ 0.1 * beat_density, 0.0, 1.0)


func _detect_beat(raw: float, delta: float) -> void:
	_beat_cooldown -= delta
	var avg := 0.0
	for v in _history:
		avg += v
	avg /= _history.size()
	_history[_history_pos] = raw
	_history_pos = (_history_pos + 1) % _history.size()
	# Só conta como batida na subida (ataque). Sem isso a cauda de um bumbo longo
	# (808) ainda fica acima da média após o cooldown e gera uma segunda batida ~200 ms
	# depois, que parece "atraso".
	var rising := raw - _prev_bass_raw
	_prev_bass_raw = raw
	if _beat_cooldown <= 0.0 and rising > 0.06 and raw > beat_floor and raw > avg * beat_ratio + 0.03:
		_beat_cooldown = 0.2
		_beat_times.append(_clock)
		beat.emit(clampf(raw - avg, 0.0, 1.0))


## O analisador do bus (ou o espectro offline, que tem o mesmo método
## get_magnitude_for_frequency_range); null quando nada toca.
func _get_spectrum() -> Object:
	if source == Source.OFFLINE:
		return _offline
	var bus := FILE_BUS
	if source == Source.FILE:
		if not _player.playing or _player.stream_paused:
			return null
	else:
		if not _live_player.playing:
			return null
		bus = LIVE_BUS
	return AudioServer.get_bus_effect_instance(AudioServer.get_bus_index(bus), 0) as AudioEffectSpectrumAnalyzerInstance


# --- Arquivo -------------------------------------------------------------------

func load_file(path: String) -> bool:
	var stream := _load_stream(path)
	if stream == null:
		last_error = tr("Não foi possível abrir: %s (use .wav, .ogg ou .mp3)") % path.get_file()
		return false
	_stop_live()
	_player.stream = stream
	_player.stream_paused = false
	_player.play()
	current_file = path
	last_error = ""
	return true


## Renderização de vídeo: analisa o arquivo em tempo simulado a partir de `start_sec`,
## sem tocar nada. O relógio avança com o delta de cada quadro (--fixed-fps).
func start_offline(path: String, start_sec := 0.0) -> bool:
	var stream := _load_stream(path)
	if stream == null:
		last_error = tr("Não foi possível abrir: %s (use .wav, .ogg ou .mp3)") % path.get_file()
		return false
	_stop_live()
	_player.stop()
	_offline = OfflineSpectrum.new()
	if not _offline.open(stream, start_sec):
		return false
	_offline_length = stream.get_length()
	source = Source.OFFLINE
	current_file = path
	last_error = ""
	return true


func _load_stream(path: String) -> AudioStream:
	if not FileAccess.file_exists(path):
		return null
	match path.get_extension().to_lower():
		"wav":
			return AudioStreamWAV.load_from_file(path)
		"ogg":
			return AudioStreamOggVorbis.load_from_file(path)
		"mp3":
			var mp3 := AudioStreamMP3.new()
			mp3.data = FileAccess.get_file_as_bytes(path)
			return mp3 if mp3.get_length() > 0.0 else null
	return null


func _on_player_finished() -> void:
	if source == Source.FILE and _player.stream:
		_player.play()


func toggle_pause() -> void:
	if source != Source.FILE or _player.stream == null:
		return
	if not _player.playing:
		_player.stream_paused = false
		_player.play()
	else:
		_player.stream_paused = not _player.stream_paused


func seek(offset: float) -> void:
	if source != Source.FILE or not _player.playing:
		return
	_player.seek(clampf(_player.get_playback_position() + offset, 0.0, get_length()))


func get_position() -> float:
	if source == Source.OFFLINE:
		return _offline.time
	return _player.get_playback_position() if _player.playing else 0.0


func get_length() -> float:
	if source == Source.OFFLINE:
		return _offline_length
	return _player.stream.get_length() if _player.stream else 0.0


## O arquivo tocando (fonte FILE), ou "".
func playing_file() -> String:
	return current_file if source == Source.FILE and _player.stream else ""


## Duração de um arquivo de áudio sem tocá-lo (0 se não abrir).
func file_length(path: String) -> float:
	var stream := _load_stream(path)
	return stream.get_length() if stream else 0.0


func is_paused() -> bool:
	return _player.stream_paused or not _player.playing


# --- Fontes ao vivo ------------------------------------------------------------

## Alterna entre a fonte dada e o arquivo.
func toggle_source(target: Source) -> void:
	if source == target:
		_stop_live()
		if _player.stream:
			_player.play()
	elif target == Source.LOOPBACK:
		start_loopback()
	elif target == Source.MIC:
		start_mic()


func _stop_live() -> void:
	_stop_loopback()
	_live_player.stop()
	source = Source.FILE


func start_mic() -> void:
	_stop_live()
	_player.stop()
	_live_player.stream = AudioStreamMicrophone.new()
	_live_player.play()
	source = Source.MIC
	last_error = ""


func next_input_device() -> void:
	var list := AudioServer.get_input_device_list()
	if list.is_empty():
		return
	var idx := list.find(AudioServer.input_device)
	set_input_device(list[(idx + 1) % list.size()])


func set_input_device(device: String) -> void:
	if AudioServer.input_device == device:
		return
	AudioServer.input_device = device
	if source == Source.MIC:
		start_mic()


func start_loopback() -> void:
	_stop_live()
	var exe := _find_helper()
	if exe == "":
		last_error = tr("Helper não encontrado. Compile com: dotnet publish helper/LoopbackCapture -c Release -o tools/loopback")
		return
	_udp = PacketPeerUDP.new()
	var err := _udp.bind(LOOPBACK_PORT, "127.0.0.1")
	if err != OK:
		last_error = tr("Não foi possível abrir a porta UDP %d (erro %d)") % [LOOPBACK_PORT, err]
		_udp = null
		return
	_helper_pid = OS.create_process(exe, [str(LOOPBACK_PORT), str(OS.get_process_id())])
	if _helper_pid <= 0:
		last_error = tr("Falha ao iniciar %s") % exe
		_stop_loopback()
		return
	_player.stop()
	_gen_rate = 0
	_last_packet_ms = -100000
	source = Source.LOOPBACK
	last_error = ""


func _stop_loopback() -> void:
	if _helper_pid > 0:
		OS.kill(_helper_pid)
		_helper_pid = -1
	if _udp:
		_udp.close()
		_udp = null
	_gen_playback = null
	_gen_rate = 0


func _find_helper() -> String:
	for p: String in HELPER_PATHS:
		var full := ProjectSettings.globalize_path(p) if p.begins_with("res://") \
				else OS.get_executable_path().get_base_dir().path_join(p)
		if full != "" and FileAccess.file_exists(full):
			return full
	return ""


func _poll_loopback() -> void:
	if _udp == null:
		return
	while _udp.get_available_packet_count() > 0:
		var pkt := _udp.get_packet()
		if pkt.size() < 16 or pkt.slice(0, 4).get_string_from_ascii() != "LBK1":
			continue
		var rate := pkt.decode_s32(4)
		# só taxas de áudio plausíveis: um pacote corrompido não deve recriar o gerador
		if rate < 8000 or rate > 384000:
			continue
		if rate != _gen_rate or _gen_playback == null:
			_start_generator(rate)
		var floats := pkt.slice(8).to_float32_array()
		var n := floats.size() / 2
		# Mantém pouco áudio enfileirado: se a captura andar um pouco mais rápido que a
		# mixagem do Godot, a fila cresceria até o buffer inteiro (atraso constante).
		var queued := _gen_capacity - _gen_playback.get_frames_available()
		if queued + n > int(rate * LIVE_MAX_QUEUE):
			continue
		var frames := PackedVector2Array()
		frames.resize(n)
		for i in n:
			frames[i] = Vector2(floats[2 * i], floats[2 * i + 1])
		_gen_playback.push_buffer(frames)
		_last_packet_ms = Time.get_ticks_msec()


func _start_generator(rate: int) -> void:
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = rate
	gen.buffer_length = 0.12
	_live_player.stream = gen
	_live_player.play()
	_gen_playback = _live_player.get_stream_playback() as AudioStreamGeneratorPlayback
	_gen_capacity = _gen_playback.get_frames_available()
	_gen_rate = rate


## true se chegou áudio do helper recentemente (Windows não envia nada durante silêncio).
func is_loopback_receiving() -> bool:
	return Time.get_ticks_msec() - _last_packet_ms < 1500


func is_helper_running() -> bool:
	return _helper_pid > 0 and OS.is_process_running(_helper_pid)
