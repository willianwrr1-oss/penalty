extends Node
## Sons gerados em código (sem arquivos de áudio).
var enabled := true
var cache := {}

func _make(kind: String) -> AudioStreamWAV:
	var rate := 22050
	var dur: float = {"kick":0.18, "post":0.5, "goal":2.4, "save":1.0, "whistle":0.55, "net":0.4, "fanfare":3.4}[kind]
	var n := int(rate * dur)
	var data := PackedByteArray(); data.resize(n * 2)
	var rng := RandomNumberGenerator.new(); rng.seed = hash(kind)
	var low := 0.0
	for i in n:
		var t := float(i) / rate; var s := 0.0
		low = lerpf(low, rng.randf_range(-1,1), 0.16)
		match kind:
			"kick": s = sin(TAU*(110.0*t - 180.0*t*t)) * exp(-t*26.0) + low*exp(-t*60.0)
			"post": s = (sin(TAU*523.0*t) + 0.6*sin(TAU*1307.0*t)) * 0.5 * exp(-t*9.0)
			"goal": s = low * 2.2 * minf(t*5.0, 1.0) * clampf((dur-t)/1.2, 0.0, 1.0) * (0.85 + 0.15*sin(TAU*5.0*t))
			"save": s = low * 1.6 * minf(t*8.0, 1.0) * exp(-t*3.0)
			"net": s = (low*0.5 + rng.randf_range(-0.25,0.25)) * minf(t*40.0, 1.0) * exp(-t*11.0)
			"fanfare":
				# acorde ascendente de metais: dó, mi, sol e o dó de cima sustentado
				for k in [[0.0,0.28,523.3],[0.30,0.28,659.3],[0.60,0.28,784.0],[0.90,2.3,1046.5],[0.90,2.3,784.0],[0.90,2.3,523.3]]:
					var u: float = t - k[0]
					if u > 0.0 and u < k[1]:
						var amp := minf(u * 30.0, 1.0) * clampf((k[1] - u) * 6.0, 0.0, 1.0)
						for h2 in 5: s += sin(TAU * k[2] * 0.5 * (h2 + 1) * u + 0.4 * sin(TAU * 5.0 * u)) * amp * 0.11 / (h2 + 1)
			"whistle": s = 0.35 * sin(TAU*2850.0*t + 3.0*sin(TAU*38.0*t)) * clampf((dur-t)*20.0, 0.0, 1.0)
		data.encode_s16(i*2, int(clampf(s, -1.0, 1.0) * 28000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS; w.mix_rate = rate; w.data = data
	return w

func play(kind: String) -> void:
	if not enabled: return
	if not cache.has(kind): cache[kind] = _make(kind)
	var p := AudioStreamPlayer.new(); add_child(p)
	p.stream = cache[kind]; p.finished.connect(p.queue_free); p.play()
