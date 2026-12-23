extends Node
## Alle Sounds werden beim Start berechnet (Autoload "Sfx"), es gibt keine Audiodateien.

var rate := 22050 if Mobile.on else 44100 ## das Handy rechnet die Töne beim Start schneller
var _sounds := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# [Frequenz, Lautstärke, Abklingrate] je Teilton; dazu Rauschen
	_sounds["clink"] = _tone([[880, .5, 22], [2210, .3, 30], [3760, .18, 42]], 0.22, .25, 160)
	_sounds["gold"] = _tone([[1046, .4, 5], [1568, .35, 5], [2093, .3, 6], [3136, .15, 8]], 0.9, 0, 1)
	_sounds["thump"] = _tone([[52, 1.0, 9], [84, .5, 14], [410, .15, 25]], 0.5, .6, 28)
	_sounds["drop"] = _tone([[300, .4, 30], [710, .2, 40]], 0.15, .2, 90)
	_sounds["cash"] = _tone([[1318, .4, 16], [1975, .35, 13], [2637, .15, 20]], 0.3, .1, 200)
	_sounds["full"] = _tone([[196, .5, 14], [147, .5, 12]], 0.3, 0, 1)
	_sounds["crash"] = _tone([[70, .8, 10], [173, .4, 16], [467, .3, 14], [1130, .2, 20], [2310, .12, 26]], 0.6, .8, 14)
	_sounds["hit"] = _tone([[110, .7, 20], [390, .35, 24], [870, .2, 30]], 0.25, .5, 40)
	_sounds["turbo"] = _tone([[62, .5, 5], [93, .4, 6]], 0.55, .55, 6)
	_sounds["pulse"] = _tone([[110, .6, 4], [165, .45, 5], [220, .35, 6], [331, .2, 7]], 0.8, .1, 9)
	_sounds["event"] = _arp([784.0, 784.0, 1175.0])
	_sounds["upgrade"] = _arp([523.0, 659.0, 784.0, 1046.0, 1318.0])
	for i in 20:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)


func play(id: String, pitch := 1.0, db := -8.0) -> void:
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _sounds[id]
	p.pitch_scale = clampf(pitch, 0.1, 4.0)
	p.volume_db = db
	p.play()


func _tone(parts: Array, length: float, noise: float, noise_decay: float) -> AudioStreamWAV:
	var n := int(length * rate)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in n:
		var t := float(i) / rate
		var s := rng.randf_range(-1, 1) * noise * exp(-t * noise_decay)
		for p in parts:
			s += sin(TAU * p[0] * t) * p[1] * exp(-t * p[2])
		buf[i] = s * minf(1.0, (length - t) * 100.0)
	return _wav(buf)


func _arp(notes: Array[float]) -> AudioStreamWAV:
	var n := int(0.9 * rate)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i in n:
		var t := float(i) / rate
		var s := 0.0
		for k in notes.size():
			var tt := t - k * 0.07
			if tt > 0.0:
				s += (sin(TAU * notes[k] * tt) + 0.3 * sin(TAU * notes[k] * 2.0 * tt)) * 0.3 * exp(-tt * 7.0) * minf(1.0, tt * 400.0)
		buf[i] = s * minf(1.0, (0.9 - t) * 50.0)
	return _wav(buf)


func _wav(buf: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(buf.size() * 2)
	for i in buf.size():
		bytes.encode_s16(i * 2, int(clampf(buf[i] * 0.7, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = bytes
	return w
