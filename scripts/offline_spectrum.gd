extends RefCounted
## Espectro calculado a partir do áudio decodificado, para a renderização de vídeo
## (video_render.gd): o tempo é simulado, então não dá para escutar a placa de som.
## Reproduz AudioEffectSpectrumAnalyzerInstance (Godot 4.6/4.7, FFT_SIZE_1024): blocos
## de 2048 amostras sem sobreposição, janela de Hann com período de 1024 amostras (como
## no Godot, duas "corcovas" por bloco), magnitude |X| / 1024 nas 1024 primeiras raias e,
## por faixa, o pico (MAGNITUDE_MAX). Assim o vídeo reage como o app ao vivo.
## Uso: `open(stream, start)`, depois `advance(delta)` uma vez por quadro e
## `get_magnitude_for_frequency_range(lo, hi)` (mesma assinatura do Godot).

const FFT_SIZE := 1024          # "fft_size" do Godot; a FFT em si tem o dobro
const BLOCK := FFT_SIZE * 2
## Quanto a análise "olha à frente" do áudio. Um bloco só é analisado quando termina,
## então a imagem reagia ~20 ms (0 a ~50 ms) depois da batida. Ao vivo isso não aparece:
## o analisador do Godot recebe o áudio antes de ele sair da placa de som. No vídeo o
## player sincroniza áudio e imagem com exatidão, e o atraso ficava visível. Medido no
## MP4 final (batidas de 60 Hz, 30 e 60 fps, WAV e MP3): com 20 ms a subida do `bass`
## cai em média junto com a batida (±25 ms, o passo dos blocos de 2048 amostras); com
## 30 ms a imagem já vinha antes do som.
const LOOKAHEAD := 0.020

var mix_rate := 44100.0
## Segundos de áudio já "tocados" desde o início da renderização.
var time := 0.0

var _playback: AudioStreamPlayback
var _ended := false
var _pending := PackedVector2Array()      # amostras decodificadas ainda não usadas
var _blocks_done := 0
var _left := PackedFloat32Array()         # magnitudes do último bloco completo
var _right := PackedFloat32Array()
var _has_block := false
var _window := PackedFloat32Array()
var _re := PackedFloat32Array()
var _im := PackedFloat32Array()
var _rev := PackedInt32Array()
var _cos := PackedFloat32Array()
var _sin := PackedFloat32Array()


func open(stream: AudioStream, start_sec: float) -> bool:
	if stream == null:
		return false
	mix_rate = AudioServer.get_mix_rate()
	_playback = stream.instantiate_playback()
	if _playback == null:
		return false
	_playback.start(maxf(start_sec, 0.0))
	_left.resize(FFT_SIZE)
	_right.resize(FFT_SIZE)
	_left.fill(0.0)
	_right.fill(0.0)
	_prepare_tables()
	return true


## Avança o relógio do áudio e processa os blocos que ficaram completos.
func advance(delta: float) -> void:
	time += delta
	var available := int(floor((time + LOOKAHEAD) * mix_rate))
	var target_blocks := available / BLOCK
	while _blocks_done < target_blocks:
		_process_block()
		_blocks_done += 1


func get_magnitude_for_frequency_range(from_hz: float, to_hz: float) -> Vector2:
	if not _has_block:
		return Vector2.ZERO
	var b := clampi(int(from_hz * FFT_SIZE / (mix_rate * 0.5)), 0, FFT_SIZE - 1)
	var e := clampi(int(to_hz * FFT_SIZE / (mix_rate * 0.5)), 0, FFT_SIZE - 1)
	if b > e:
		var t := b
		b = e
		e = t
	var mx := Vector2.ZERO
	for i in range(b, e + 1):
		mx.x = maxf(mx.x, _left[i])
		mx.y = maxf(mx.y, _right[i])
	return mx


# --- Interno -------------------------------------------------------------------

func _read(frames: int) -> PackedVector2Array:
	while _pending.size() < frames and not _ended:
		var got := _playback.mix_audio(1.0, maxi(frames - _pending.size(), 4096))
		if got.is_empty():
			_ended = true
			break
		_pending.append_array(got)
		if not _playback.is_playing():
			_ended = true
	var out := _pending.slice(0, frames)
	_pending = _pending.slice(frames)
	if out.size() < frames:
		var pad := frames - out.size()
		out.resize(frames)
		for i in range(frames - pad, frames):
			out[i] = Vector2.ZERO
	return out


## Uma FFT complexa com o canal esquerdo na parte real e o direito na imaginária;
## os dois espectros são separados pela simetria das entradas reais.
func _process_block() -> void:
	var s := _read(BLOCK)
	for i in BLOCK:
		var w := _window[i]
		_re[i] = s[i].x * w
		_im[i] = s[i].y * w
	_fft()
	var norm := 1.0 / FFT_SIZE
	for k in FFT_SIZE:
		var nk := (BLOCK - k) & (BLOCK - 1)
		var zr := _re[k]
		var zi := _im[k]
		var cr := _re[nk]
		var ci := -_im[nk]
		# L = (Z[k] + conj(Z[N-k])) / 2 ;  R = (Z[k] - conj(Z[N-k])) / 2i
		var lr := (zr + cr) * 0.5
		var li := (zi + ci) * 0.5
		var rr := (zi - ci) * 0.5
		var ri := -(zr - cr) * 0.5
		_left[k] = sqrt(lr * lr + li * li) * norm
		_right[k] = sqrt(rr * rr + ri * ri) * norm
	_has_block = true


func _prepare_tables() -> void:
	_window.resize(BLOCK)
	for i in BLOCK:
		_window[i] = -0.5 * cos(TAU / FFT_SIZE * i) + 0.5
	_re.resize(BLOCK)
	_im.resize(BLOCK)
	_rev.resize(BLOCK)
	var bits := 0
	while (1 << bits) < BLOCK:
		bits += 1
	for i in BLOCK:
		var r := 0
		for b in bits:
			if i & (1 << b):
				r |= 1 << (bits - 1 - b)
		_rev[i] = r
	_cos.resize(BLOCK / 2)
	_sin.resize(BLOCK / 2)
	for k in BLOCK / 2:
		_cos[k] = cos(-TAU * k / BLOCK)
		_sin[k] = sin(-TAU * k / BLOCK)


func _fft() -> void:
	var n := BLOCK
	for i in n:
		var j := _rev[i]
		if i < j:
			var t := _re[i]
			_re[i] = _re[j]
			_re[j] = t
			t = _im[i]
			_im[i] = _im[j]
			_im[j] = t
	var size := 2
	while size <= n:
		var half := size >> 1
		var step := n / size
		var i := 0
		while i < n:
			for k in half:
				var wr := _cos[k * step]
				var wi := _sin[k * step]
				var a := i + k
				var b := a + half
				var xr := _re[b] * wr - _im[b] * wi
				var xi := _re[b] * wi + _im[b] * wr
				_re[b] = _re[a] - xr
				_im[b] = _im[a] - xi
				_re[a] += xr
				_im[a] += xi
			i += size
		size <<= 1
