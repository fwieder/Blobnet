extends Node
## Leises Klavier, das sich selbst Takt fuer Takt etwas ausdenkt, und wenige gestimmte Geraeusche.
## Die Toene in klang/ sind fuer das Spiel berechnet (dieselben wie in der Web-Version).

const HOEHEN: Array[int] = [36, 40, 44, 48, 52, 56, 60, 64, 68, 72, 76, 80, 84, 88]
const SCHLAG := 60.0 / 56.0
const LEITER: Array[int] = [0, 2, 4, 5, 7, 9, 11]
const FUENF: Array[int] = [0, 2, 4, 7, 9]
const FOLGEN: Array[Array] = [[0, 5, 3, 4], [3, 0, 1, 4], [0, 2, 3, 3], [5, 3, 0, 4], [0, 4, 5, 3]]
const RHYTHMUS: Array[Array] = [[0.0, 2.5], [1.0, 2.0, 3.5], [0.5, 1.5], [2.0], [0.0, 1.5, 2.5], [1.0]]
## Geraeusche: [Klang, Stufe der Fuenftonleiter, Verzoegerung in s, Staerke]
const ARTEN := {
	"bau": [["holz", 5, 0.0, 0.30], ["holz", 7, 0.09, 0.24]],
	"teil": [["holz", 5, 0.0, 0.18]],
	"ab": [["dumpf", 0, 0.0, 0.5]],
	"zurueck": [["holz", 7, 0.0, 0.22], ["holz", 5, 0.09, 0.20]],
	"wachs": [["holz", 5, 0.0, 0.20], ["holz", 7, 0.10, 0.20], ["holz", 9, 0.20, 0.18]],
	"forsch": [["holz", 5, 0.0, 0.22], ["holz", 8, 0.13, 0.22], ["holz", 10, 0.26, 0.20]],
	"hoehle": [["dumpf", 0, 0.0, 0.4], ["holz", 2, 0.10, 0.16]],
	"fehler": [["holz", 1, 0.0, 0.20], ["holz", 0, 0.10, 0.16]],
	"ziel": [["klavier", 5, 0.0, 0.4], ["klavier", 7, 0.16, 0.38], ["klavier", 9, 0.32, 0.38], ["klavier", 10, 0.50, 0.42]],
}
const PAUSE := {"wachs": 1500, "hoehle": 2500, "fehler": 400, "teil": 150}   ## so lange schweigt dasselbe Geraeusch danach, in ms

var art := 0:                     ## 0 = Musik und Geraeusche, 1 = nur Geraeusche, 2 = still
	set(wert):
		art = wert
		if _musik >= 0:
			create_tween().tween_method(func(x: float) -> void: AudioServer.set_bus_volume_linear(_musik, x),
				AudioServer.get_bus_volume_linear(_musik), 0.42 if art == 0 else 0.0, 1.5 if art == 0 else 0.4)

var _musik := -1
var _effekt := -1
var _toene := {}
var _spieler: Array[AudioStreamPlayer] = []
var _geplant: Array[Array] = []   ## [Zeit, Klang, Tonhoehe, Staerke, Bus]
var _uhr := 0.0
var _naechster := 1.2
var _zuletzt := {}
# Der Pianist
var _grund := 0
var _takte := 0
var _ruhe := 0
var _folge: Array = FOLGEN[0]
var _ort := 7
var _motiv := []


func _ready() -> void:
	for name_text in ["holz", "dumpf"] + HOEHEN.map(func(h: int) -> String: return "klavier_%d" % h):
		var pfad := "res://klang/%s.wav" % name_text
		if ResourceLoader.exists(pfad):
			_toene[name_text] = load(pfad)
	_musik = _bus("Musik")
	_effekt = _bus("Effekte")
	AudioServer.set_bus_volume_linear(_musik, 0.42 if art == 0 else 0.0)
	AudioServer.set_bus_volume_linear(_effekt, 0.5)
	for i in 24:
		var spieler := AudioStreamPlayer.new()
		add_child(spieler)
		_spieler.append(spieler)
	_grund = [0, 2, 5, 7].pick_random()


func _bus(name_text: String) -> int:
	var i := AudioServer.get_bus_index(name_text)
	if i < 0:
		AudioServer.add_bus()
		i = AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, name_text)
		var hall := AudioEffectReverb.new()
		hall.room_size = 0.75
		hall.damping = 0.6
		hall.wet = 0.22
		hall.dry = 0.9
		AudioServer.add_bus_effect(i, hall)
	return i


func _process(delta: float) -> void:
	_uhr += delta
	if art == 0 and _uhr > _naechster - 0.5:
		_naechster = maxf(_naechster, _uhr)
		for n: Array in takt():
			_geplant.append([_naechster + n[0] * SCHLAG, "klavier", n[1], n[2], "Musik"])
		_naechster += 4.0 * SCHLAG
	for i in range(_geplant.size() - 1, -1, -1):
		var n := _geplant[i]
		if n[0] <= _uhr:
			_geplant.remove_at(i)
			if n[4] == "Effekte" or art == 0:
				_spielen(n[1], n[2], n[3], n[4])


func geraeusch(was: String) -> void:
	var jetzt := Time.get_ticks_msec()
	if art == 2 or jetzt - _zuletzt.get(was, -100000) < PAUSE.get(was, 60):
		return
	_zuletzt[was] = jetzt
	for n: Array in ARTEN[was]:
		var midi: int = 60 + _grund + FUENF[n[1] % 5] + 12 * (n[1] / 5)
		_geplant.append([_uhr + n[2], n[0], midi, n[3], "Effekte"])


func _spielen(was: String, midi: int, staerke: float, bus: String) -> void:
	var tempo := 1.0
	var name_text := was
	if was == "klavier":
		var naechste := HOEHEN[0]
		for h in HOEHEN:
			if absi(h - midi) < absi(naechste - midi):
				naechste = h
		name_text = "klavier_%d" % naechste
		tempo = pow(2.0, (midi - naechste) / 12.0)
	elif was == "holz":
		tempo = pow(2.0, (midi - 69) / 12.0)
	if not _toene.has(name_text):
		return
	for spieler in _spieler:
		if not spieler.playing:
			spieler.stream = _toene[name_text]
			spieler.pitch_scale = tempo
			spieler.volume_linear = staerke
			spieler.bus = bus
			spieler.play()
			return


func _ton(stufe: int, basis: int) -> int:
	return basis + _grund + LEITER[posmod(stufe, 7)] + 12 * floori(stufe / 7.0)


## Erfindet einen Takt: Liste aus [Schlag, Tonhoehe, Staerke]
func takt() -> Array:
	if _ruhe > 0:
		_ruhe -= 1
		return []
	var i := _takte % 4
	var neu := []
	if i == 0:
		_folge = FOLGEN.pick_random()
		if _takte > 0 and _takte % 16 == 0:
			_grund = posmod(_grund + [5, -5, 2].pick_random(), 12)
			if _grund > 8:
				_grund -= 12
	var a: int = _folge[i]
	var laut := randf_range(0.8, 1.0)
	# Linke Hand: gebrochener Akkord, eine ruhige Welle je Takt
	var links: Array = [[a, a + 4, a + 9], [a, a + 4, a + 9, a + 8], [a, a + 4, a + 6], [a, a + 9]].pick_random()
	var basis := 36 if _ton(a, 36) > 45 else 48
	for k in links.size():
		neu.append([k + (randf() * 0.02 if k else 0.0), _ton(links[k], basis), (0.30 if k else 0.42) * laut])
	# Rechte Hand: wenige Toene, oft kehrt das letzte Motiv wieder. Der vierte Takt atmet aus.
	if randf() < (0.25 if i == 3 else 0.65):
		if _motiv.is_empty() or randf() >= 0.4:
			var r: Array = RHYTHMUS.pick_random()
			_motiv = [r, r.map(func(_t: float) -> int: return [-2, -1, -1, 1, 1, 2].pick_random())]
		for k in _motiv[0].size():
			_ort += _motiv[1][k]
			if _ort < 4:
				_ort += 3
			if _ort > 11:
				_ort -= 3
			var s := _ort
			if s % 7 in [3, 6]:       # Fuenftonleiter, reibt sich mit nichts
				s -= 1
			if k == 0 and not posmod(s - a, 7) in [0, 2, 4, 6]:
				for q: int in [s - 1, s + 1]:
					if not posmod(q, 7) in [3, 6] and posmod(q - a, 7) in [0, 2, 4, 6]:
						s = q
						break
			neu.append([_motiv[0][k] + randf() * 0.03, _ton(s, 60), randf_range(0.30, 0.42) * laut])
	_takte += 1
	if _takte % 8 == 0 and randf() < 0.5:
		_ruhe = randi_range(1, 2)
	return neu
