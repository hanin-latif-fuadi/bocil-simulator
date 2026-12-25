class_name AudioSynth
extends Node

## Cozy procedural audio synthesizer using AudioStreamGenerator.
## Zero external .wav files needed and completely safe in headless / Dummy audio mode.

const MIX_RATE: float = 22050.0
const BUFFER_LENGTH: float = 0.28
const MAX_VOICES: int = 8

var enabled: bool = true

var _player: AudioStreamPlayer = null
var _playback: AudioStreamGeneratorPlayback = null
var _audio_available: bool = false
var _voices: Array[Dictionary] = []
var _noise_seed: int = 1337


func _ready() -> void:
	_setup_stream()


func _setup_stream() -> void:
	var driver: String = AudioServer.get_driver_name()
	if driver == "Dummy" or driver.is_empty():
		_audio_available = false
		return

	_player = AudioStreamPlayer.new()
	_player.name = "ProceduralSFXPlayer"
	_player.bus = "Master"

	var stream := AudioStreamGenerator.new()
	stream.mix_rate = MIX_RATE
	stream.buffer_length = BUFFER_LENGTH
	_player.stream = stream
	add_child(_player)

	_player.play()
	var pb: AudioStreamPlayback = _player.get_stream_playback()
	if pb is AudioStreamGeneratorPlayback:
		_playback = pb as AudioStreamGeneratorPlayback
		_audio_available = true
	else:
		_audio_available = false


func set_enabled(value: bool) -> void:
	enabled = value
	if not enabled:
		_voices.clear()


func is_enabled() -> bool:
	return enabled


func play_sfx(kind: String) -> void:
	if not enabled:
		return
	if not _audio_available or _playback == null:
		return

	match kind:
		"tap":
			_spawn_voice(520.0, 720.0, 0.085, 0.22, "sine", 0.0)
		"coin":
			_spawn_voice(987.77, 987.77, 0.12, 0.22, "sine", 0.0)
			_spawn_voice(1318.51, 1318.51, 0.24, 0.20, "sine", 0.075)
			_spawn_voice(1975.53, 1975.53, 0.18, 0.08, "triangle", 0.075)
		"bell":
			_spawn_voice(587.33, 587.33, 0.85, 0.22, "sine", 0.0)
			_spawn_voice(1174.66, 1174.66, 0.55, 0.10, "sine", 0.0)
			_spawn_voice(1760.0, 1760.0, 0.35, 0.05, "triangle", 0.0)
		"splash":
			_spawn_voice(260.0, 110.0, 0.32, 0.20, "noise", 0.0)
			_spawn_voice(440.0, 760.0, 0.11, 0.12, "sine", 0.06)
			_spawn_voice(580.0, 920.0, 0.10, 0.10, "sine", 0.14)
		"closed":
			_spawn_voice(300.0, 220.0, 0.11, 0.18, "wood", 0.0)
			_spawn_voice(230.0, 175.0, 0.14, 0.16, "wood", 0.11)
		"ps":
			_spawn_voice(523.25, 523.25, 0.18, 0.13, "triangle", 0.0)
			_spawn_voice(659.25, 659.25, 0.20, 0.12, "triangle", 0.06)
			_spawn_voice(783.99, 783.99, 0.24, 0.12, "triangle", 0.12)
			_spawn_voice(1046.50, 1046.50, 0.34, 0.14, "sine", 0.18)
		"sleep":
			_spawn_voice(261.63, 261.63, 0.45, 0.14, "sine", 0.0)
			_spawn_voice(329.63, 329.63, 0.45, 0.13, "sine", 0.22)
			_spawn_voice(392.00, 392.00, 0.55, 0.13, "sine", 0.44)
			_spawn_voice(329.63, 261.63, 0.65, 0.12, "sine", 0.72)
		"kick":
			_spawn_voice(195.0, 52.0, 0.17, 0.34, "sine", 0.0)
			_spawn_voice(420.0, 180.0, 0.055, 0.16, "noise", 0.0)
		_:
			_spawn_voice(480.0, 560.0, 0.07, 0.14, "sine", 0.0)


func _spawn_voice(
	f0: float,
	f1: float,
	dur: float,
	amp: float,
	wave: String,
	delay: float
) -> void:
	if _voices.size() >= MAX_VOICES:
		_voices.remove_at(0)
	_voices.append({
		"f0": f0,
		"f1": f1,
		"dur": maxf(dur, 0.02),
		"amp": amp,
		"wave": wave,
		"t": -delay,
		"phase": 0.0,
	})


func _next_noise() -> float:
	_noise_seed = (_noise_seed * 1664525 + 1013904223) & 0x7fffffff
	return (float(_noise_seed) / 1073741823.5) - 1.0


func _process(_delta: float) -> void:
	if not _audio_available or _playback == null:
		return
	if not _player.playing:
		return

	var frames: int = _playback.get_frames_available()
	if frames <= 0:
		return

	var inv_rate: float = 1.0 / MIX_RATE
	for _i in range(frames):
		var sample: float = 0.0
		if enabled and not _voices.is_empty():
			var idx: int = _voices.size() - 1
			while idx >= 0:
				var v: Dictionary = _voices[idx]
				var t: float = float(v["t"]) + inv_rate
				v["t"] = t
				var dur: float = float(v["dur"])
				if t >= dur:
					_voices.remove_at(idx)
					idx -= 1
					continue
				if t >= 0.0:
					var u: float = t / dur
					var freq: float = lerpf(float(v["f0"]), float(v["f1"]), u)
					var phase: float = float(v["phase"]) + TAU * freq * inv_rate
					if phase > TAU:
						phase -= TAU
					v["phase"] = phase

					var atk: float = minf(t / 0.012, 1.0)
					var env: float = atk * pow(1.0 - u, 1.8)
					var w: String = str(v["wave"])
					var raw: float = 0.0
					match w:
						"sine":
							raw = sin(phase)
						"triangle":
							raw = asin(sin(phase)) * 0.63661977
						"wood":
							raw = sin(phase) * 0.72 + sin(phase * 2.1) * 0.28
						"noise":
							raw = _next_noise() * 0.65 + sin(phase) * 0.35
						_:
							raw = sin(phase)
					sample += raw * env * float(v["amp"])
				idx -= 1

		sample = clampf(sample, -0.85, 0.85)
		_playback.push_frame(Vector2(sample, sample))
