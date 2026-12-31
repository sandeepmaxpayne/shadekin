extends Node
## 100% Original Copyright-Free Procedural 4-Stem Adaptive Music & SFX Engine.
## Synthesizes all 7 Shadow Soul themes and 6 musical stingers mathematically
## via Godot's AudioStreamGenerator—zero external copyrighted MP3s or samples.

const MIX_RATE := 22050.0
const TWO_PI := TAU

const NOTE_HZ := {
	"G2": 98.00, "A2": 110.00, "Bb2": 116.54, "B2": 123.47,
	"C3": 130.81, "C#3": 138.59, "D3": 146.83, "Eb3": 155.56, "E3": 164.81,
	"F3": 174.61, "F#3": 185.00, "G3": 196.00, "Ab3": 207.65, "A3": 220.00,
	"Bb3": 233.08, "B3": 246.94,
	"C4": 261.63, "C#4": 277.18, "D4": 293.66, "Eb4": 311.13, "E4": 329.63,
	"F4": 349.23, "F#4": 369.99, "G4": 392.00, "Ab4": 415.30, "A4": 440.00,
	"Bb4": 466.16, "B4": 493.88,
	"C5": 523.25, "C#5": 554.37, "D5": 587.33, "Eb5": 622.25, "E5": 659.25,
	"F5": 698.46, "G5": 783.99, "A5": 880.00
}

const TRACKS := {
	"prologue_belfry_drift": {
		"title": "Belfry Drift",
		"step_sec": 0.468,
		"pad": ["D3", "A3", "F4", "C4", "A3", "G3", "Bb3", "F4", "A3", "E3", "C4", "G3"],
		"pulse": ["D3", "", "A3", "", "C3", "", "G3", ""],
		"lead": ["D4", "", "F4", "A4", "", "C5", "C4", "", "E4", "G4", "", "B4", "Bb3", "", "D4", "F4", "", "A4", "A3", "", "C4", "E4", "", ""],
		"wave": "sine"
	},
	"w1_suncinder_ruins": {
		"title": "Sun-Cinder Ruins",
		"step_sec": 0.394,
		"pad": ["A2", "E3", "F3", "C4", "G3", "D4", "E3", "B3"],
		"pulse": ["A3", "E3", "F3", "C3", "G3", "D3", "E3", "B2"],
		"lead": ["E5", "", "D5", "C5", "", "A4", "B4", "", "C5", "", "A4", "G4", "", "E4", "G4", ""],
		"wave": "triangle"
	},
	"w2_moonwell_galleries": {
		"title": "Moonwell Galleries",
		"step_sec": 0.441,
		"pad": ["C3", "G3", "Ab3", "Eb4", "F3", "C4", "G3", "D4"],
		"pulse": ["C3", "", "G3", "Eb3", "F3", "", "G3", "D3"],
		"lead": ["G5", "", "", "Eb5", "D5", "", "C5", "", "Bb4", "", "C5", "", "G4", "", "", ""],
		"wave": "sine"
	},
	"w3_prismatic_sanctum": {
		"title": "Prismatic Sanctum",
		"step_sec": 0.365,
		"pad": ["E3", "B3", "F3", "C4", "D3", "A3", "F3", "C4", "E3", "B3"],
		"pulse": ["E3", "F3", "G3", "", "B3", "E3", "F3", "A3", "", "G3"],
		"lead": ["E4", "F4", "G4", "", "B4", "A4", "G4", "F4", "E4", ""],
		"wave": "triangle"
	},
	"w4_hollow_eclipse": {
		"title": "Hollow Eclipse",
		"step_sec": 0.326,
		"pad": ["D3", "D3", "Bb2", "F3", "G2", "D3", "A2", "E3"],
		"pulse": ["D3", "D3", "A3", "Bb3", "A3", "F3", "E3", "C#3"],
		"lead": ["D4", "", "F4", "E4", "C#4", "A3", "Bb3", "A3", "D4", "", "A4", "G4", "F4", "E4", "C#4", ""],
		"wave": "soft_saw"
	},
	"ending_dawn_together": {
		"title": "Dawn Together",
		"step_sec": 0.416,
		"pad": ["F3", "C4", "G3", "D4", "E3", "B3", "A3", "E4"],
		"pulse": ["F3", "A3", "C4", "G3", "E3", "G3", "B3", "E4"],
		"lead": ["C5", "", "B4", "A4", "G4", "", "A4", "C5", "D5", "", "C5", "A4", "G4", "", "F4", ""],
		"wave": "sine"
	},
	"ending_hollow_lamp": {
		"title": "The Long Light",
		"step_sec": 0.650,
		"pad": ["A2", "", "", "", "E3", "", "", ""],
		"pulse": ["", "", "", "", "", "", "", ""],
		"lead": ["E5", "", "", "", "C5", "", "", "", "B4", "", "A4", "", "", "", "", ""],
		"wave": "sine"
	}
}

# Active music parameters (4-stem adaptive mixing)
var current_track_id: String = "prologue_belfry_drift"
var master_volume: float = 0.42
var stem_bed_gain: float = 0.24
var stem_pulse_gain: float = 0.0
var stem_umbra_gain: float = 0.14
var stem_tension_gain: float = 0.0

var _target_pulse_gain: float = 0.08
var _target_umbra_gain: float = 0.18
var _target_tension_gain: float = 0.0

var _player: AudioStreamPlayer
var _playback: AudioStreamGeneratorPlayback
var _audio_active: bool = false

# Sequencer & voice pool
var _step_index: int = 0
var _step_timer: float = 0.0
var _voices: Array[Dictionary] = []
var _tension_phase: float = 0.0
var _tension_tick: float = 0.0

func _ready() -> void:
	# Skip hardware audio output if running under Godot Dummy audio driver (headless tests)
	if DisplayServer.get_name() == "headless":
		_audio_active = false
		return
	_player = AudioStreamPlayer.new()
	var stream := AudioStreamGenerator.new()
	stream.mix_rate = MIX_RATE
	stream.buffer_length = 0.12
	_player.stream = stream
	_player.volume_db = -2.0
	add_child(_player)
	_player.play()
	_playback = _player.get_stream_playback() as AudioStreamGeneratorPlayback
	_audio_active = _playback != null

func set_track(track_id: String) -> void:
	if not TRACKS.has(track_id):
		track_id = "w1_suncinder_ruins"
	if current_track_id == track_id:
		return
	current_track_id = track_id
	_step_index = 0
	_step_timer = 0.0

func set_adaptive_state(trust_0_100: int, lamp_active: bool, glare_amount: float) -> void:
	var t_norm := clampf(float(trust_0_100) / 100.0, 0.0, 1.0)
	_target_pulse_gain = 0.18 if lamp_active else 0.06
	# Stem C (Umbra counter-melody) blooms gently from muted (<35) to full (>=75)
	_target_umbra_gain = clampf((t_norm - 0.30) / 0.45, 0.0, 1.0) * 0.24
	# Stem D (Tension drone) fades up inside MOON_BLUE / Sentinel sweeps
	_target_tension_gain = clampf(glare_amount, 0.0, 1.0) * 0.18

func play_sfx(sfx_name: String) -> void:
	if GameState.muted:
		return
	match sfx_name:
		"trust":
			_spawn_note(NOTE_HZ["D4"], 0.38, 0.24, "sine", 0.0)
			_spawn_note(NOTE_HZ["F#4"], 0.55, 0.22, "sine", 0.10)
			_spawn_note(NOTE_HZ["A4"], 0.78, 0.24, "triangle", 0.20)
		"resist":
			_spawn_note(NOTE_HZ["Eb3"], 0.45, 0.24, "soft_saw", 0.0)
			_spawn_note(NOTE_HZ["D3"], 0.50, 0.22, "soft_saw", 0.14)
		"switch":
			_spawn_note(NOTE_HZ["G4"], 0.25, 0.22, "triangle", 0.0)
			_spawn_note(NOTE_HZ["D5"], 0.40, 0.20, "sine", 0.075)
		"door":
			_spawn_note(NOTE_HZ["D3"], 1.1, 0.28, "triangle", 0.0)
			_spawn_note(NOTE_HZ["A3"], 1.2, 0.22, "sine", 0.04)
			_spawn_note(NOTE_HZ["F4"], 1.3, 0.20, "sine", 0.25)
		"glare":
			_spawn_note(NOTE_HZ["F#4"], 0.18, 0.20, "soft_saw", 0.0)
			_spawn_note(NOTE_HZ["F4"], 0.28, 0.18, "soft_saw", 0.12)
		"echo":
			_spawn_note(NOTE_HZ["E5"], 0.90, 0.20, "sine", 0.0)
			_spawn_note(NOTE_HZ["B4"], 1.00, 0.17, "sine", 0.14)
			_spawn_note(NOTE_HZ["A5"], 1.10, 0.13, "sine", 0.28)
		"step":
			_spawn_note(NOTE_HZ["A2"] * 1.15, 0.07, 0.07, "sine", 0.0)
		"tick":
			_spawn_note(NOTE_HZ["E5"], 0.08, 0.08, "triangle", 0.0)

func _spawn_note(freq: float, dur: float, gain: float, wave: String, delay: float) -> void:
	if freq <= 10.0 or _voices.size() > 28:
		return
	_voices.append({
		"freq": freq,
		"dur": dur,
		"age": -delay,
		"phase": 0.0,
		"gain": gain,
		"wave": wave
	})

func _process(delta: float) -> void:
	if not _audio_active or _playback == null:
		return
	if GameState.muted:
		_voices.clear()
		var clear_frames := _playback.get_frames_available()
		for _i in range(mini(clear_frames, 512)):
			_playback.push_frame(Vector2.ZERO)
		return

	stem_pulse_gain = lerpf(stem_pulse_gain, _target_pulse_gain, clampf(delta * 3.0, 0.0, 1.0))
	stem_umbra_gain = lerpf(stem_umbra_gain, _target_umbra_gain, clampf(delta * 2.0, 0.0, 1.0))
	stem_tension_gain = lerpf(stem_tension_gain, _target_tension_gain, clampf(delta * 4.0, 0.0, 1.0))

	var track: Dictionary = TRACKS.get(current_track_id, TRACKS["prologue_belfry_drift"])
	var step_sec := float(track["step_sec"])
	_step_timer -= delta
	if _step_timer <= 0.0:
		_step_timer = step_sec
		_trigger_sequencer_step(track, step_sec)
		_step_index += 1

	var frames := _playback.get_frames_available()
	var dt := 1.0 / MIX_RATE
	for _i in range(frames):
		var sample := 0.0

		# Active voices
		var idx := _voices.size() - 1
		while idx >= 0:
			var v: Dictionary = _voices[idx]
			var age := float(v["age"]) + dt
			v["age"] = age
			var dur := float(v["dur"])
			if age >= dur:
				_voices.remove_at(idx)
			elif age >= 0.0:
				var phase := float(v["phase"]) + float(v["freq"]) * dt
				if phase >= 1.0:
					phase -= 1.0
				v["phase"] = phase
				var env := clampf(age / 0.035, 0.0, 1.0) * pow(1.0 - (age / dur), 1.65)
				var raw := _eval_wave(str(v["wave"]), phase)
				sample += raw * float(v["gain"]) * env
			idx -= 1

		# Stem D: subtle dissonant fifth drone + soft clock tick when glared
		if stem_tension_gain > 0.005:
			_tension_phase += 73.42 * dt  # D2
			if _tension_phase >= 1.0:
				_tension_phase -= 1.0
			_tension_tick += dt
			var tick_env := 0.0
			if fmod(_tension_tick, 0.5) < 0.035:
				tick_env = 0.28 * (1.0 - fmod(_tension_tick, 0.5) / 0.035)
			var drone := (sin(_tension_phase * TWO_PI) * 0.65 + sin(_tension_phase * 1.498 * TWO_PI) * 0.35)
			sample += (drone * 0.45 + tick_env * sin(_tension_tick * 1200.0)) * stem_tension_gain

		var out := clampf(sample * master_volume, -0.92, 0.92)
		_playback.push_frame(Vector2(out, out))

func _trigger_sequencer_step(track: Dictionary, step_sec: float) -> void:
	var pad_arr: Array = track["pad"]
	if not pad_arr.is_empty() and _step_index % 2 == 0:
		var p_note := str(pad_arr[(_step_index / 2) % pad_arr.size()])
		if p_note != "" and NOTE_HZ.has(p_note):
			_spawn_note(float(NOTE_HZ[p_note]), step_sec * 2.5, stem_bed_gain * 0.62, "sine", 0.0)

	var pulse_arr: Array = track["pulse"]
	if not pulse_arr.is_empty() and stem_pulse_gain > 0.01:
		var b_note := str(pulse_arr[_step_index % pulse_arr.size()])
		if b_note != "" and NOTE_HZ.has(b_note):
			_spawn_note(float(NOTE_HZ[b_note]), step_sec * 0.95, stem_pulse_gain * 0.55, "triangle", 0.0)

	var lead_arr: Array = track["lead"]
	if not lead_arr.is_empty() and stem_umbra_gain > 0.01:
		var l_note := str(lead_arr[_step_index % lead_arr.size()])
		if l_note != "" and NOTE_HZ.has(l_note):
			_spawn_note(float(NOTE_HZ[l_note]), step_sec * 1.75, stem_umbra_gain * 0.72, str(track["wave"]), 0.0)

func _eval_wave(wave: String, phase: float) -> float:
	match wave:
		"triangle":
			return 4.0 * absf(phase - 0.5) - 1.0
		"soft_saw":
			return sin(phase * TWO_PI) * 0.68 + sin(phase * TWO_PI * 2.0) * 0.22 + sin(phase * TWO_PI * 3.0) * 0.10
		_:
			return sin(phase * TWO_PI)
