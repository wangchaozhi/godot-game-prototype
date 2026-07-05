class_name Sfx
extends RefCounted

const SAMPLE_RATE := 44100


static func make_tone(start_frequency: float, end_frequency: float, duration: float, volume: float = 0.35) -> AudioStreamWAV:
	var sample_count := maxi(1, int(SAMPLE_RATE * duration))
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	for i in sample_count:
		var progress := float(i) / float(maxi(1, sample_count - 1))
		var time := float(i) / float(SAMPLE_RATE)
		var frequency := lerpf(start_frequency, end_frequency, progress)
		var sample := sin(TAU * frequency * time) * volume * _short_envelope(progress)
		_write_s16(data, i, sample)

	return _new_stream(data, sample_count)


static func make_footstep(seed_offset: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1907 + seed_offset
	var sample_count := int(SAMPLE_RATE * 0.14)
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	for i in sample_count:
		var progress := float(i) / float(maxi(1, sample_count - 1))
		var time := float(i) / float(SAMPLE_RATE)
		var thump := sin(TAU * lerpf(86.0, 46.0, progress) * time) * 0.55
		var grit := (rng.randf() * 2.0 - 1.0) * 0.24 * (1.0 - progress)
		var sample := (thump + grit) * _percussive_envelope(progress) * 0.65
		_write_s16(data, i, sample)

	return _new_stream(data, sample_count)


static func make_land() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8312
	var sample_count := int(SAMPLE_RATE * 0.22)
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	for i in sample_count:
		var progress := float(i) / float(maxi(1, sample_count - 1))
		var time := float(i) / float(SAMPLE_RATE)
		var body := sin(TAU * lerpf(70.0, 32.0, progress) * time) * 0.8
		var dust := (rng.randf() * 2.0 - 1.0) * 0.28 * (1.0 - progress)
		var sample := (body + dust) * _percussive_envelope(progress) * 0.72
		_write_s16(data, i, sample)

	return _new_stream(data, sample_count)


static func make_splash() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4419
	var sample_count := int(SAMPLE_RATE * 0.34)
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	var filtered := 0.0
	for i in sample_count:
		var progress := float(i) / float(maxi(1, sample_count - 1))
		var noise := rng.randf() * 2.0 - 1.0
		filtered = lerpf(filtered, noise, 0.18)
		var ripple := sin(TAU * lerpf(180.0, 80.0, progress) * float(i) / float(SAMPLE_RATE)) * 0.22
		var sample := (filtered * 0.72 + ripple) * _percussive_envelope(progress) * 0.6
		_write_s16(data, i, sample)

	return _new_stream(data, sample_count)


static func make_ambient_loop() -> AudioStreamWAV:
	var duration := 4.0
	var sample_count := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	for i in sample_count:
		var time := float(i) / float(SAMPLE_RATE)
		var slow := sin(TAU * 0.25 * time) * 0.12
		var low := sin(TAU * 55.0 * time) * 0.035
		var overtone := sin(TAU * 82.5 * time + 0.7) * 0.025
		_write_s16(data, i, slow + low + overtone)

	return _new_stream(data, sample_count, true)


static func _short_envelope(progress: float) -> float:
	var attack := smoothstep(0.0, 0.08, progress)
	var release := 1.0 - smoothstep(0.72, 1.0, progress)
	return attack * release


static func _percussive_envelope(progress: float) -> float:
	var attack := smoothstep(0.0, 0.03, progress)
	var decay := pow(1.0 - progress, 2.2)
	return attack * decay


static func _new_stream(data: PackedByteArray, sample_count: int, loop: bool = false) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.data = data
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = sample_count
	return stream


static func _write_s16(data: PackedByteArray, sample_index: int, value: float) -> void:
	data.encode_s16(sample_index * 2, int(clampf(value, -1.0, 1.0) * 32767.0))
