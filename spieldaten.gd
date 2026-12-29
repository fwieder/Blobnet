extends RefCounted
## Schreibt mit, wie eine Partie laeuft, damit sich die Zahlen im Spiel ausgleichen lassen.
## Je Partie eine Datei: wann welche Kern-Stufe, was gebaut und erforscht wurde, Einnahmen und Engpaesse.
## Aus dem Editor gestartet liegen sie im Projekt unter spieldaten/, sonst im Benutzerordner.

const FASSUNG := 4        ## hochzaehlen, wenn sich Preise oder Regeln spuerbar aendern
const MERKEN := "user://spieldaten.json"

var an := true
var laeufe := {}          ## "Karte/Runde" -> laufende Aufzeichnung
var _uhr := 0


static func ordner() -> String:
	return "res://spieldaten" if OS.has_feature("editor") else "user://spieldaten"


func laden() -> void:
	if FileAccess.file_exists(MERKEN):
		var daten: Variant = JSON.parse_string(FileAccess.get_file_as_string(MERKEN))
		if daten is Dictionary:
			laeufe = daten


## Einmal je Sekunde Spielzeit
func messen(netz: Netz, karte: int, runde: int, pause: bool, tempo: int) -> void:
	if not an:
		return
	var t := roundi(netz.zeit)
	var platz := "%d/%d" % [karte, runde]
	var l: Dictionary = laeufe.get(platz, {})
	if l.is_empty() or int(l.samen) != netz.samen or int(l.fassung) != FASSUNG or l.dauer > t + 120:
		l = {"id": "%x_%d_%d" % [int(Time.get_unix_time_from_system()), karte, runde], "spiel": "godot", "fassung": FASSUNG, "karte": karte, "schwer": netz.schwer, "samen": netz.samen,
			"ab": t, "seit": Time.get_datetime_string_from_system(true).left(16), "dauer": t, "echt": 0, "pause": 0, "schnell": 0, "kern": [[netz.kern.stufe, t]], "tech": Array(netz.tech),
			"forsch": [], "erste": {}, "spez": {}, "aufgabe": [], "zuKlein": 0, "spart": 0, "proben": []}
		laeufe[platz] = l
	l.dauer = maxi(l.dauer, t)
	l.echt += 1
	l.pause += int(pause)
	l.schnell += int(tempo > 1)
	if int(l.kern[-1][0]) != netz.kern.stufe:
		l.kern.append([netz.kern.stufe, t])
	for i in netz.tech.size():
		if netz.tech[i] > int(l.tech[i]):
			l.forsch.append([i, netz.tech[i], t])
			l.tech[i] = netz.tech[i]
	var alle := netz.blobs.values()
	for b: Netz.Blob in alle:
		if b.art != Daten.KERN and not l.erste.has(str(b.art)):
			l.erste[str(b.art)] = t
	if not netz.lern.is_empty() and netz.lern.i != (int(l.aufgabe[-1][0]) if not l.aufgabe.is_empty() else 0):
		l.aufgabe.append([netz.lern.i, t])
	var preis := netz.ausbau_preis(netz.kern)
	if not netz.passt(preis):   # Sekunden, in denen der Kern zu klein war oder gespart wurde
		l.zuKlein += 1
	elif not preis.is_empty() and not netz.bezahlbar(preis):
		l.spart += 1
	if l.proben.size() < 400 and (l.proben.is_empty() or t >= l.proben[-1][0] + (300 if l.proben.size() > 150 else 60)):
		var zahl := {}
		var hoch := {}
		var spez := {}
		for b: Netz.Blob in alle:
			if b.art == Daten.KERN:
				continue
			var art := str(b.art)
			zahl[art] = zahl.get(art, 0) + 1
			hoch[art] = maxi(hoch.get(art, 0), b.stufe)
			if b.spez > 0:
				var wahl: String = "%s/%d" % [art, b.spez]
				spez[wahl] = spez.get(wahl, 0) + 1
		var rot := (alle + netz.leitungen).filter(func(o: RefCounted) -> bool: return o.stau > 0.5).size()
		l.proben.append([t, netz.kern.stufe, roundi(netz.fassungsvermoegen()), netz.vorrat.slice(0, 9).map(func(x: float) -> int: return roundi(x)),
			netz.rate.slice(0, 9).map(func(x: float) -> float: return snappedf(x, 0.01)), alle.filter(func(b: Netz.Blob) -> bool: return b.hoehle).size(), netz.leitungen.size(), rot, zahl, hoch])
		l.spez = spez
		l.up = Array(netz.up)
		l.kauf = range(Daten.U_KAUF).map(func(u: int) -> int: return alle.reduce(func(x: int, b: Netz.Blob) -> int: return x + b.up[u], 0))
	_uhr += 1
	if _uhr >= 45:
		sichern(platz)


func sichern(platz: String) -> void:
	_uhr = 0
	if not an or not laeufe.has(platz):
		return
	var merken := FileAccess.open(MERKEN, FileAccess.WRITE)
	if merken:
		merken.store_string(JSON.stringify(laeufe))
	var ort := ordner()
	if not DirAccess.dir_exists_absolute(ort):
		DirAccess.make_dir_recursive_absolute(ort)
		FileAccess.open(ort + "/.gdignore", FileAccess.WRITE)   # Der Editor soll sie nicht einlesen.
	var datei := FileAccess.open("%s/%s.json" % [ort, laeufe[platz].id], FileAccess.WRITE)
	if datei:
		datei.store_string(JSON.stringify(laeufe[platz]))
