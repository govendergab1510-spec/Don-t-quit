class_name AudioMgr
extends Node

var bgm_player: AudioStreamPlayer
var sfx_pool: Array[AudioStreamPlayer] = []
var sfx_streams: Dictionary = {}
var muted: bool = false
var using_external_bgm: bool = false
var _started: bool = false
var _sfx_idx: int = 0

const MIX_RATE := 22050

func _ready() -> void:
	bgm_player = AudioStreamPlayer.new()
	bgm_player.volume_db = -10.5
	add_child(bgm_player)

	for i in range(6):
		var p := AudioStreamPlayer.new()
		p.volume_db = -5.0
		add_child(p)
		sfx_pool.append(p)

	_load_or_build_bgm()
	_build_sfx()

func _load_or_build_bgm() -> void:
	var candidates: Array[String] = [
		"res://assets/audio/bgm.ogg",
		"res://assets/audio/bgm.mp3",
	]
	for path in candidates:
		if ResourceLoader.exists(path):
			var stream := load(path)
			if stream is AudioStream:
				if stream is AudioStreamMP3:
					(stream as AudioStreamMP3).loop = true
				elif stream is AudioStreamOggVorbis:
					(stream as AudioStreamOggVorbis).loop = true
				bgm_player.stream = stream
				using_external_bgm = true
				return

	bgm_player.stream = _synth_mischief_loop()
	using_external_bgm = false

func start_music_if_needed() -> void:
	if _started:
		return
	_started = true
	if not muted and bgm_player.stream != null:
		bgm_player.play()

func toggle_mute() -> bool:
	muted = not muted
	AudioServer.set_bus_mute(0, muted)
	if not muted and _started and not bgm_player.playing and bgm_player.stream != null:
		bgm_player.play()
	return muted

func play(sfx_name: String) -> void:
	if muted or not sfx_streams.has(sfx_name):
		return
	var p: AudioStreamPlayer = sfx_pool[_sfx_idx]
	_sfx_idx = (_sfx_idx + 1) % sfx_pool.size()
	p.stream = sfx_streams[sfx_name]
	p.play()

func _build_sfx() -> void:
	sfx_streams["jump"] = _make_sweep(260.0, 620.0, 0.13, 0.36, "square")
	sfx_streams["bonk"] = _make_sweep(340.0, 90.0, 0.18, 0.50, "triangle")
	sfx_streams["crack"] = _make_noise(0.11, 0.34)
	sfx_streams["spike"] = _make_sweep(1200.0, 320.0, 0.10, 0.36, "saw")
	sfx_streams["troll"] = _make_notes([523.25, 392.0, 311.13, 233.08], 0.065, 0.35)
	sfx_streams["coin"] = _make_notes([987.77, 1318.51], 0.065, 0.32)
	sfx_streams["checkpoint"] = _make_notes([523.25, 659.25, 783.99, 1046.5], 0.07, 0.34)
	sfx_streams["thud"] = _make_sweep(140.0, 38.0, 0.24, 0.58, "sine")
	sfx_streams["boing"] = _make_sweep(210.0, 760.0, 0.22, 0.34, "sine")
	sfx_streams["death"] = _make_notes([330.0, 277.18, 220.0, 146.83], 0.075, 0.40)
	sfx_streams["win"] = _make_notes([523.25, 659.25, 783.99, 659.25, 1046.5, 1318.51], 0.09, 0.38)

func _osc(phase: float, wave: String) -> float:
	var s := sin(phase)
	match wave:
		"square":
			return 1.0 if s >= 0.0 else -1.0
		"triangle":
			return (2.0 / PI) * asin(s)
		"saw":
			return fmod(phase / PI, 2.0) - 1.0
		_:
			return s

func _pack_wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var count := samples.size()
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in range(count):
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = count
	return wav

func _make_sweep(f0: float, f1: float, dur: float, amp: float, wave: String) -> AudioStreamWAV:
	var count := int(dur * MIX_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(maxi(count - 1, 1))
		var freq := lerpf(f0, f1, t)
		var env := (1.0 - t) * (1.0 - t)
		phase += TAU * freq / MIX_RATE
		samples[i] = _osc(phase, wave) * amp * env
	return _pack_wav(samples)

func _make_noise(dur: float, amp: float) -> AudioStreamWAV:
	var count := int(dur * MIX_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i in range(count):
		var t := float(i) / float(maxi(count - 1, 1))
		samples[i] = rng.randf_range(-1.0, 1.0) * amp * (1.0 - t)
	return _pack_wav(samples)

func _make_notes(freqs: Array, note_dur: float, amp: float) -> AudioStreamWAV:
	var per_note := int(note_dur * MIX_RATE)
	var total := per_note * freqs.size()
	var samples := PackedFloat32Array()
	samples.resize(total)
	var phase := 0.0
	for n in range(freqs.size()):
		var freq := float(freqs[n])
		for i in range(per_note):
			var t := float(i) / float(maxi(per_note - 1, 1))
			var attack := minf(t * 14.0, 1.0)
			var decay := 1.0 - t * 0.85
			phase += TAU * freq / MIX_RATE
			samples[n * per_note + i] = _osc(phase, "triangle") * amp * attack * decay
	return _pack_wav(samples)

func _synth_mischief_loop() -> AudioStreamWAV:
	# Cheeky 128 BPM bouncy polka-style background loop (approx 7.5s seamless loop)
	var bpm := 128.0
	var step_dur := 60.0 / bpm / 2.0 # eighth notes
	var melody: Array = [
		392.0, 0.0, 493.88, 523.25, 587.33, 0.0, 493.88, 440.0,
		392.0, 0.0, 329.63, 392.0, 440.0, 0.0, 0.0, 0.0,
		523.25, 0.0, 622.25, 659.25, 587.33, 0.0, 523.25, 493.88,
		440.0, 523.25, 493.88, 392.0, 349.23, 392.0, 329.63, 293.66,
	]
	var bass: Array = [
		196.0, 0.0, 146.83, 0.0, 196.0, 0.0, 146.83, 0.0,
		164.81, 0.0, 123.47, 0.0, 146.83, 0.0, 196.0, 0.0,
		130.81, 0.0, 196.0, 0.0, 146.83, 0.0, 196.0, 0.0,
		174.61, 0.0, 164.81, 0.0, 146.83, 0.0, 123.47, 146.83,
	]
	var per_step := int(step_dur * MIX_RATE)
	var total := per_step * melody.size()
	var samples := PackedFloat32Array()
	samples.resize(total)
	var ph_m := 0.0
	var ph_b := 0.0

	for s in range(melody.size()):
		var fm := float(melody[s])
		var fb := float(bass[s])
		for i in range(per_step):
			var t := float(i) / float(per_step)
			var val := 0.0
			if fm > 0.0:
				var env_m := minf(t * 20.0, 1.0) * pow(1.0 - t, 1.35)
				ph_m += TAU * fm / MIX_RATE
				val += _osc(ph_m, "triangle") * 0.24 * env_m
			if fb > 0.0:
				var env_b := minf(t * 18.0, 1.0) * pow(1.0 - t, 1.9)
				ph_b += TAU * fb / MIX_RATE
				val += _osc(ph_b, "sine") * 0.28 * env_b
			samples[s * per_step + i] = val
	return _pack_wav(samples, true)
