extends SceneTree
## Prueft die Spielregeln ohne Grafik.
## Aufruf: godot --headless --path . -s tests/test_regeln.gd

var fehler := 0


func _init() -> void:
	_karten()
	_produktion()
	_ketten()
	_kern_und_ruhe()
	_schlacke()
	_kaverne()
	_einsetzen()
	_brenner()
	_durchlaessig()
	_ohne_verstaerker()
	_alter_verwerter()
	_aufteilung()
	_lager_und_abbruch()
	_forschung()
	_formen()
	_stau()
	_ecken()
	_schlackig()
	_upgrades()
	_warteschlangen()
	_feste()
	_anbauten()
	_anschluesse()
	_karten_und_konto()
	_erste_karten()
	_zurueck()
	_speichern()
	print("FEHLER: %d" % fehler)
	quit(1 if fehler else 0)


func pruefe(bedingung: bool, text: String) -> void:
	if not bedingung:
		fehler += 1
		printerr("NICHT ERFUELLT: ", text)


## Leere Karte mit vollem Vorrat
func _leer() -> Netz:
	var netz := Netz.new(1, 1)
	netz.vorkommen.clear()
	netz.felsen.clear()
	netz.kern.stufe = 6
	netz.vorrat = Daten.leer()
	return netz


func _blob(netz: Netz, feld: Vector2, art: int, stufe := 5) -> Netz.Blob:
	var blob := netz.neuer_blob(feld, art)
	blob.stufe = stufe
	return blob


func _sammler(netz: Netz, feld: Vector2, roh: int, stufe := 4) -> Netz.Blob:
	var v := Netz.Vorkommen.new()
	v.feld = feld
	v.art = roh
	v.voll = 1e9
	v.rest = 1e9
	netz.vorkommen[feld] = v
	return _blob(netz, feld, Daten.SAMMLER, stufe)


func _verbinden(netz: Netz, a: Netz.Blob, b: Netz.Blob) -> Netz.Leitung:
	var leitung := netz.neue_leitung(a, b)
	leitung.stufe = 6
	return leitung


## Pakete pro Sekunde, ohne den Wert je Lieferung
func _lieferung(netz: Netz, r: int) -> float:
	netz.schritt(60.0)
	var vorher := netz.vorrat[r]
	netz.schritt(100.0)
	return (netz.vorrat[r] - vorher) / 100.0 / Daten.ERTRAG[netz.kern.stufe - 1]


func _karten() -> void:
	for samen in 60:
		var netz := Netz.new(samen, 1)
		netz.vorrat = Daten.mal([999, 999, 999, 999])
		pruefe(netz.vorkommen.size() == 55, "Karte %d hat alle Vorkommen" % samen)
		var nah := 0
		for feld in netz.vorkommen:
			if feld.length() <= 4.0 and netz.pruefen(netz.kern, feld).fehler == "":
				nah += 1
		pruefe(nah >= 2, "Karte %d: Moos am Start erreichbar" % samen)


func _produktion() -> void:
	var netz := _leer()
	var sammler := _sammler(netz, Vector2(3, 0), Daten.KRISTALL, 3)
	_verbinden(netz, sammler, netz.kern)
	netz.wege()
	pruefe(absf(_lieferung(netz, Daten.KRISTALL) - 1.5) < 0.05, "Sammler Stufe 3")
	sammler.vorkommen.rest = 0.0
	pruefe(is_equal_approx(netz.ertrag(sammler), 0.225), "Leeres Vorkommen troepfelt")
	var davor := netz.vorrat.duplicate()
	netz.abreissen(sammler.leitungen[0])
	pruefe(netz.vorrat == davor, "Abriss erstattet nichts")
	pruefe(not sammler.verbunden(), "Getrennt")


func _ketten() -> void:
	var netz := _leer()
	var giesserei := _blob(netz, Vector2(4, 0), Daten.GIESSEREI)
	var harz := _blob(netz, Vector2(8, 3), Daten.FABRIK, 5)
	var glas := _blob(netz, Vector2(8, -3), Daten.GLASFABRIK, 5)
	_verbinden(netz, giesserei, netz.kern)
	_verbinden(netz, harz, giesserei)
	var zweite := _verbinden(netz, glas, giesserei)
	_verbinden(netz, _sammler(netz, Vector2(12, 5), Daten.MOOS), harz)
	_verbinden(netz, _sammler(netz, Vector2(12, 2), Daten.KRISTALL), harz)
	_verbinden(netz, _sammler(netz, Vector2(12, -2), Daten.KRISTALL), glas)
	_verbinden(netz, _sammler(netz, Vector2(12, -5), Daten.GLUT), glas)
	for fabrik in [giesserei, harz, glas]:
		_ofen(netz, fabrik.feld + Vector2(0, 0.6), fabrik)
	netz.wege()
	pruefe(giesserei.eingaenge_ok and _lieferung(netz, Daten.LEGIERUNG) > 1.2, "Legierung")
	pruefe(netz.vorrat[Daten.GLUT] == 0.0, "Fabriken lassen nichts durch")
	netz.abreissen(zweite)
	_verbinden(netz, glas, harz)
	netz.wege()
	pruefe(not giesserei.eingaenge_ok, "Giesserei braucht zwei Leitungen")


func _kern_und_ruhe() -> void:
	var netz := Netz.new(3, 1)
	netz.vorrat.fill(300.0)
	var v: Netz.Vorkommen = netz.vorkommen.values()[0]
	netz.bauen(netz.kern, v.feld)
	netz.schritt(60.0)
	var rest := v.rest
	netz.schritt(1200.0)
	pruefe(v.rest >= rest - 30.0, "Nichtstun kostet nichts")
	pruefe(netz.ausbauen(netz.kern), "Der Kern kostet nur Rohstoffe")
	netz.schritt(4.0)
	pruefe(netz.kern.stufe == 2, "Der Kern ist gewachsen")


func _schlacke() -> void:
	var netz := _leer()
	var fabrik := _blob(netz, Vector2(4, 0), Daten.FABRIK)
	var knoten := _blob(netz, Vector2(2, 0), Daten.KNOTEN)
	_verbinden(netz, knoten, netz.kern)
	_verbinden(netz, fabrik, knoten)
	_verbinden(netz, _sammler(netz, Vector2(8, 2), Daten.MOOS), fabrik)
	_verbinden(netz, _sammler(netz, Vector2(8, -2), Daten.KRISTALL), fabrik)
	netz.wege()
	netz.schritt(120.0)
	pruefe(fabrik.schlacke == Daten.S_VOLL and netz.vorrat[Daten.HARZ] > 5.0, "Voller Schlacke steht sie")
	var ofen := _blob(netz, Vector2(4, 4), Daten.OFEN, 5)
	var rohr := _verbinden(netz, ofen, fabrik)
	var rest := _sammler(netz, Vector2(2, 3), Daten.AETHER, 5)
	rest.vorkommen.rest = 0.0
	_verbinden(netz, rest, knoten)
	netz.wege()
	netz.schritt(1.0)
	pruefe(is_equal_approx(netz.ertrag(rest), 3.0 * Daten.REST * 1.2), "Ohne Granulat nur ein Rinnsal")
	_verbinden(netz, rest, ofen)
	netz.wege()
	netz.schritt(100.0)
	pruefe(netz.vorrat[Daten.AETHER] > 15.0 and rest.fuell > 0.3 and netz.vorrat[Daten.SCHLACKE] == 0.0, "Aufgefuellt: %s %s" % [rest.fuell, rest.vorkommen.rest])
	for l in netz.leitungen:
		for r in Daten.ARTEN:
			pruefe(l.strom[r] + l.strom[r + Daten.ARTEN] < 1e-9 or l.rohr == (r >= Daten.SCHLACKE), "Rohre und Leitungen getrennt")
	var vorher := netz.vorrat[Daten.AETHER]
	var verstaerker := _blob(netz, Vector2(0, 5), Daten.VERSTAERKER, 3)
	var schub := _verbinden(netz, verstaerker, rest)
	_verbinden(netz, verstaerker, ofen)
	netz.wege()
	pruefe(schub.k == Daten.L_SCHUB and netz.granulat_ertrag(rest) == 1.0 and vorher > 40.0, "Granulat traegt sich: %s" % vorher)
	pruefe(netz.art_fehler(verstaerker, null, Daten.KNOTEN) != "" and netz.art_fehler(netz.kern, null, Daten.VERSTAERKER) != "", "Nur Produzenten")
	pruefe(netz.ports(rest, Daten.L_ROHR) == Daten.BELIEBIG and netz.ports(rest) == (2 if rest.hoehle else 1) and netz.belegt(rest) == 1, "Rohre zaehlen am Sammler nicht")
	pruefe(rohr.rohr and netz.granulat(ofen) == 2.8 and netz.ports(ofen) == 4, "Aufbereitung")
	pruefe(netz.art_fehler(netz.kern, ofen, Daten.OFEN) != "" and netz.art_fehler(ofen, null, Daten.KNOTEN) != ""
		and netz.art_fehler(ofen, null, Daten.SCHLACKEKNOTEN) == "", "Wer an ein Rohr darf")
	# Alter Spielstand mit Resonator und Quelle
	var frueher := Netz.new(1, 1)
	_verbinden(frueher, _blob(frueher, Vector2(2, 0), Daten.OFEN), frueher.kern)
	var alt: Dictionary = JSON.parse_string(frueher.als_text())
	alt.version = 3
	alt.tech.resize(21)
	alt.tech[7] = 2
	alt.tech[16] = 4
	for b: Dictionary in alt.blobs:
		b.erase("schlacke")
		if int(b.art) == Daten.OFEN:
			b.art = Daten.FRUEHER_RESONATOR
			b.bezahlt = [500.0]
	alt.vorrat = [100.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	var neu := Netz.aus_text(JSON.stringify(alt))
	pruefe(neu != null and neu.vorrat[0] >= 600.0 and neu.tech[16] == 0 and neu.frei(Daten.OFEN) and neu.blobs[Vector2(2, 0)].art == Daten.KNOTEN, "Resonator wird erstattet")


func _aufteilung() -> void:
	# Moos-Sammler haengt an einem Knoten, der zur Fabrik und zum Kern fuehrt.
	var werte: Array[float] = []
	for anteil: float in [1.0, 0.5, 0.0]:
		var netz := _leer()
		var knoten := _blob(netz, Vector2(3, 0), Daten.KNOTEN)
		var fabrik := _blob(netz, Vector2(3, 3), Daten.FABRIK)
		_verbinden(netz, knoten, netz.kern)
		_verbinden(netz, fabrik, knoten)
		_ofen(netz, Vector2(3, 5), fabrik)
		var moos := _sammler(netz, Vector2(6, 0), Daten.MOOS)
		moos.anteil = anteil
		_verbinden(netz, moos, knoten)
		_verbinden(netz, _sammler(netz, Vector2(6, 3), Daten.KRISTALL), fabrik)
		netz.wege()
		werte.append(_lieferung(netz, Daten.MOOS))
		if anteil == 0.5:
			var hin: Array = knoten.leitungen[0].stroeme(false)
			pruefe(hin.any(func(x: Array) -> bool: return x[0] == Daten.MOOS and x[1] > 0.5), "Strom zum Kern: %s" % [hin])
	pruefe(werte[0] < 0.4 and absf(werte[1] - 1.25) < 0.1 and absf(werte[2] - 2.3) < 0.1, "Aufteilung %s" % [werte])


func _forschung() -> void:
	var netz := Netz.new(3, 1)
	netz.felsen.clear()
	netz.vorrat.fill(300.0)
	pruefe(netz.ports(netz.kern) == 4 and netz.frei(Daten.WEICHE), "Kern mit 4, Weiche von Anfang an")
	var zentrum := netz.bauen(netz.kern, Vector2(1, 1), Daten.LABOR)
	pruefe(not netz.entwickeln(zentrum, Daten.FABRIK + 3), "Die Fabrik braucht Kern-Stufe 2")
	pruefe(netz.entwickeln(zentrum, Daten.WEICHE + 3), "Weiche erforschen")
	netz.schritt(21.0)
	pruefe(netz.frei(Daten.WEICHE) and not netz.frei(Daten.SPEICHER), "Nur die Weiche ist frei")
	netz.vorrat.fill(300.0)
	var weiche := netz.bauen(netz.kern, Vector2(-1, 1), Daten.WEICHE)
	pruefe(netz.ports(weiche) == 3, "Eine Weiche hat 3 Anschluesse")
	pruefe(netz.ports(netz.neuer_blob(Vector2(5, 5), Daten.FABRIK)) == 2 and netz.ports(netz.neuer_blob(Vector2(6, 6), Daten.KNOTEN)) == 2, "Fabrik: hinein und hinaus")
	weiche.stufe = 10
	pruefe(netz.ports(weiche) == 5, "Eine Weiche hat hoechstens 5 Anschluesse")
	# Leitungen gehen bis Stufe 15
	netz.kern.stufe = 9
	netz.tech[3] = 10
	var lager := _drei_lager(netz, 9)
	pruefe(netz.angebot(3, zentrum).preis.max() <= netz.fassungsvermoegen(), "Leitungen Stufe 11 bezahlbar")
	netz.tech[3] = 15
	var lang := netz.neue_leitung(netz.kern, netz.neuer_blob(Vector2(10, 0), Daten.KNOTEN))
	netz.kern.stufe = 10
	_stufen(netz, lager, 10)
	while not netz.ausbau_preis(lang).is_empty():
		pruefe(netz.ausbau_preis(lang).max() <= netz.fassungsvermoegen(), "Leitung passt: %d" % lang.stufe)
		netz.vorrat.fill(99000.0)
		pruefe(netz.ausbauen(lang), "Leitung ausbauen: %d" % lang.stufe)
	pruefe(lang.stufe == 15 and netz.angebot(3, zentrum).is_empty(), "Leitung endet auf Stufe 15")
	netz.kern.stufe = 1
	# Alles muss in den Kern passen, sonst waere es nie bezahlbar.
	for art: int in Daten.BAU:
		if art > Daten.LABOR:
			netz.kern.stufe = Daten.BAU[art].ab
			_stufen(netz, lager, Daten.BAU[art].ab)
			netz.tech[art + 3] = 0
			pruefe(netz.angebot(art + 3, zentrum).preis.max() <= netz.fassungsvermoegen(), "Preis passt: %d" % art)
	for schwer in 3:   # Mit fuenf Lagern der Stufe 10 passt auch die teuerste Kern-Stufe.
		for samen in 30:
			var probe := Netz.new(samen, schwer)
			for i in 5:
				_verbinden(probe, _blob(probe, Vector2(-3 - i, -60), Daten.SPEICHER, 10), probe.kern)
			probe.wege()
			for stufe in range(1, Daten.MAX):
				probe.kern.stufe = stufe
				if schwer < 2 or stufe < 9:
					pruefe(probe.passt(probe.ausbau_preis(probe.kern)), "Kern-Ausbau passt: %d %d" % [schwer, stufe])
				var fehlt: float = probe.ausbau_preis(probe.kern).max() - Daten.KAP[stufe - 1]
				pruefe((fehlt > 0.0 or stufe < 5) and fehlt <= 4.0 * 2.0 * Daten.VOLUMEN[stufe - 1], "1 bis 4 Kavernen reichen: %d %d %s" % [schwer, stufe, fehlt])


func _drei_lager(netz: Netz, stufe: int) -> Array[Netz.Blob]:
	var liste: Array[Netz.Blob] = []
	for i in 3:
		liste.append(_blob(netz, Vector2(-3 - i, -6), Daten.SPEICHER))
		_verbinden(netz, liste[i], netz.kern)
	_stufen(netz, liste, stufe)
	return liste


func _stufen(netz: Netz, lager: Array[Netz.Blob], stufe: int) -> void:
	for blob in lager:
		blob.stufe = stufe
	netz.wege()


func _lager_und_abbruch() -> void:
	var netz := Netz.new(3, 1)
	netz.felsen.clear()
	pruefe(netz.fassungsvermoegen() == 300.0 and netz.art_preis(Daten.SPEICHER)[0] == 60.0, "Der Kern allein fasst 300")
	var lager := _drei_lager(netz, 1)
	pruefe(netz.fassungsvermoegen() == 750.0 and netz.art_preis(Daten.SPEICHER)[0] == 203.0, "Drei Lager bringen Platz und kosten mehr")
	netz.abreissen(lager[0].leitungen[0])
	pruefe(netz.fassungsvermoegen() == 600.0, "Nur verbundene Lager zaehlen")
	netz.tech[Daten.SPEICHER + 3] = 3
	netz.vorrat.fill(500.0)
	var vorher := netz.vorrat.duplicate()
	pruefe(netz.ausbauen(lager[1]) and netz.vorrat != vorher, "Lager-Ausbau laeuft")
	pruefe(netz.abbrechen(lager[1]) and netz.vorrat == vorher and lager[1].stufe == 1 and not netz.abbrechen(lager[1]), "Ausbau abgebrochen, alles zurueck")
	var zentrum := netz.bauen(netz.kern, Vector2(1, 1), Daten.LABOR)
	if zentrum == null:
		zentrum = _blob(netz, Vector2(1, 1), Daten.LABOR)
	vorher = netz.vorrat.duplicate()
	pruefe(netz.entwickeln(zentrum, 1) and netz.vorrat != vorher, "Entwicklung laeuft")
	pruefe(netz.forschung_abbrechen(zentrum) and netz.vorrat == vorher and netz.tech[1] == 1, "Entwicklung abgebrochen, alles zurueck")


func _speichern() -> void:
	var netz := Netz.new(7, 2)
	netz.vorrat.fill(250.0)
	for feld: Vector2 in netz.vorkommen.keys().slice(0, 3):
		netz.bauen(netz.kern, feld)
	netz.schritt(3.0)
	var kopie := Netz.aus_text(netz.als_text())
	pruefe(kopie != null and kopie.als_text() == netz.als_text(), "Laden ergibt denselben Stand")
	var alt: Dictionary = JSON.parse_string(netz.als_text())
	alt.version = 1
	for b: Dictionary in alt.blobs:
		b.rezept = 0
	alt.tech = [1, 3, 2, 2, 4, 2, 6]
	alt.blobs[0].stufe = 3
	var neu := Netz.aus_text(JSON.stringify(alt))
	pruefe(neu != null and neu.tech[Daten.WEICHE + 3] == 4 and neu.tech[Daten.PORTAL + 3] == 0
		and neu.tech[Daten.FABRIK_PORTS] == 1, "Alter Spielstand wird umgerechnet")
	pruefe(Netz.aus_text("{\"version\": 99}") == null, "Fremder Spielstand wird erkannt")


func _kaverne() -> void:
	var netz := Netz.new(1, 1)
	netz.felsen.clear()
	var sammler: Array[Netz.Blob] = []
	for v: Netz.Vorkommen in netz.vorkommen.values():
		if v.art == 0 and not v.reich and sammler.size() < 3:
			var blob := netz.neuer_blob(v.feld, Daten.SAMMLER)
			blob.stufe = 5
			netz.neue_leitung(blob, netz.kern)
			sammler.append(blob)
	netz.wege()
	pruefe(not sammler[0].hoehle, "Kaverne erst, wenn leer")
	var platz := netz.fassungsvermoegen()
	sammler[0].vorkommen.rest = 0.5
	netz.schritt(2.0)
	pruefe(sammler[0].hoehle and netz.fassungsvermoegen() == platz + 1800.0 and netz.ertrag(sammler[0]) < 0.6
		and is_equal_approx(sammler[1].schub, 1.2), "Kaverne von selbst")
	sammler[0].vorkommen.rest = 200.0
	netz.schritt(1.0)
	pruefe(not sammler[0].hoehle and netz.fassungsvermoegen() == platz, "Aufgefuellt: Platz weg")
	sammler[0].vorkommen.rest = 0.0
	netz.schritt(1.0)
	var text := netz.als_text()
	var geladen := Netz.aus_text(text)
	pruefe(geladen.als_text() == text and geladen.fassungsvermoegen() == platz + 1800.0, "Kaverne gespeichert")
	var alt: Dictionary = JSON.parse_string(text)
	alt.version = 4
	alt.reste[0] = 10
	var v0: Netz.Vorkommen = Netz.aus_text(JSON.stringify(alt)).vorkommen.values()[0]
	pruefe(v0.rest == roundf(v0.voll * 2.0 / 3.0) + 10.0, "Alter Stand aufgefuellt")


func _einsetzen() -> void:
	var netz := _leer()
	netz.vorrat.fill(1e5)
	netz.tech.fill(9)
	var weiche := _blob(netz, Vector2(6, 1), Daten.WEICHE)
	var l := _verbinden(netz, weiche, netz.kern)
	l.stufe = 8
	l.bezahlt[0] = 101.0
	var feld := netz.einsatzfeld(l, Vector2(4, 1))
	var neu := netz.einsetzen(l, feld, Daten.PRESSE)
	netz.richtung(neu.leitungen[0], weiche)
	pruefe(neu.leitungen[0].gesperrt(weiche) and weiche.w[0] == INF and weiche.verbunden(), "Einbahn")
	pruefe(feld == Vector2(4, 1) and neu != null and neu.leitungen.size() == 2 and neu.leitungen[0].stufe == 8
		and neu.leitungen[0].bezahlt[0] + neu.leitungen[1].bezahlt[0] == 101.0 and netz.umschlag(neu) == Daten.UMSCHLAG[7]
		and not netz.leitungen.has(l), "Presse in Leitung eingesetzt")


func _brenner() -> void:
	var netz := Netz.new(1, 1)
	netz.felsen.clear()
	var brenner := netz.neuer_blob(Vector2(1, 1), Daten.BRENNER)
	netz.neue_leitung(brenner, netz.kern)
	netz.wege()
	var v: Netz.Vorkommen = netz.vorkommen.values()[0]
	v.rest = 30.0
	var sammler := netz.neuer_blob(netz.vorkommen.keys()[0], Daten.SAMMLER)
	sammler.stufe = 5
	netz.neue_leitung(sammler, brenner)
	netz.wege()
	netz.schritt(8.0)
	pruefe(brenner.brand[v.art] > 1.0 and is_equal_approx(netz.waerme, 0.05), "Verbrennt, was ankommt: %s" % [brenner.brand])
	netz.schritt(30.0)
	pruefe(sammler.hoehle and sammler.verbunden() and sammler.w[v.art] == INF, "Leer gebrannt: Kaverne")
	pruefe(netz.ports(brenner) == 3 and not netz.umbauen(netz.neuer_blob(Vector2(-3, -3), Daten.KNOTEN), Daten.BRENNER), "Verbrenner")


func _ohne_verstaerker() -> void:
	var netz := Netz.new(1, 1)
	netz.felsen.clear()
	var fabrik := netz.neuer_blob(Vector2(1, 1), Daten.FABRIK)
	netz.neue_leitung(fabrik, netz.kern)
	var alt := netz.neuer_blob(Vector2(1, 3), Daten.VERSTAERKER)
	alt.bezahlt = Daten.voll([120.0, 60.0])
	netz.neue_leitung(alt, fabrik)
	netz.wege()
	var neu := Netz.aus_text(netz.als_text())
	pruefe(neu != null and neu.blobs.size() == 2 and neu.leitungen.size() == 1 and neu.vorrat[0] == netz.vorrat[0] + 120.0
		and is_equal_approx(neu.blobs[Vector2(1, 1)].schub, 1.0), "Verstaerker erstattet")


func _alter_verwerter() -> void:
	var netz := Netz.new(1, 1)
	var v: Netz.Vorkommen = netz.vorkommen.values()[0]
	v.rest = 0.0
	var feld: Vector2 = netz.vorkommen.keys()[0]
	var blob := netz.neuer_blob(feld, Daten.SAMMLER)
	netz.neue_leitung(blob, netz.kern)
	blob.stufe = 8
	blob.spez = 3
	blob.schlacke = 7.0
	netz.wege()
	pruefe(not netz.spez_waehlbar(blob) and not netz.spez_fehlt(blob), "Sammler braucht keine Wahl")
	var stand: Dictionary = JSON.parse_string(netz.als_text())
	stand.version = 8
	var neu := Netz.aus_text(JSON.stringify(stand)).blobs[feld] as Netz.Blob
	pruefe(neu.spez == 0 and neu.schlacke == 0.0 and neu.vorkommen.rest == 107.0, "Alter Resteverwerter wird Sammler: %s" % neu.vorkommen.rest)


func _durchlaessig() -> void:
	for an in 2:
		var netz := _leer()
		netz.tech[Daten.DURCHLASS + 3] = an
		var fabrik := _blob(netz, Vector2(4, 0), Daten.FABRIK, 5)
		_verbinden(netz, fabrik, netz.kern)
		_verbinden(netz, _blob(netz, Vector2(4, 3), Daten.OFEN, 5), fabrik)
		_verbinden(netz, _sammler(netz, Vector2(8, 2), Daten.MOOS, 5), fabrik)
		_verbinden(netz, _sammler(netz, Vector2(8, -2), Daten.KRISTALL, 5), fabrik)
		_verbinden(netz, _sammler(netz, Vector2(8, 0), Daten.AETHER, 5), fabrik)
		netz.wege()
		netz.schritt(60.0)
		pruefe((netz.vorrat[Daten.AETHER] > 60.0) == false and netz.vorrat[Daten.HARZ] > 60.0, "Durchlass %d: %s" % [an, netz.vorrat])


## Aufbereitung mit Verbrenner, damit kein Granulat den Betrieb staut
func _ofen(netz: Netz, feld: Vector2, fabrik: Netz.Blob) -> Netz.Blob:
	var ofen := _blob(netz, feld, Daten.OFEN)
	_verbinden(netz, ofen, fabrik)
	_verbinden(netz, _blob(netz, feld + Vector2(0.3, 0.3), Daten.BRENNER), ofen)
	return ofen


func _stau() -> void:
	var netz := _leer()
	netz.kern.stufe = 3
	var fabrik := _blob(netz, Vector2(4, 0), Daten.FABRIK)
	var ofen := _blob(netz, Vector2(4, 4), Daten.OFEN)
	_verbinden(netz, fabrik, netz.kern)
	_verbinden(netz, ofen, fabrik)
	_verbinden(netz, _sammler(netz, Vector2(8, 2), Daten.MOOS), fabrik)
	_verbinden(netz, _sammler(netz, Vector2(8, -2), Daten.KRISTALL), fabrik)
	netz.wege()
	for i in 200:
		netz.schritt(1.0)
	pruefe(netz.gestaut(ofen) and fabrik.schlacke >= Daten.S_VOLL and _lieferung(netz, Daten.HARZ) < 0.01, "Granulat staut sich")
	var brenner := _blob(netz, Vector2(0, 5), Daten.BRENNER)
	var rohr := _verbinden(netz, ofen, brenner)
	netz.wege()
	for i in 60:
		netz.schritt(1.0)
	pruefe(rohr.rohr and brenner.brand[Daten.GRANULAT] > 0.5 and _lieferung(netz, Daten.HARZ) > 0.2, "Verbrenner loest den Stau")


func _zurueck() -> void:
	var netz := _leer()
	netz.kern.stufe = 9
	netz.vorrat.fill(1e5)
	var fabrik := _blob(netz, Vector2(4, 0), Daten.FABRIK)
	_verbinden(netz, fabrik, netz.kern)
	fabrik.stufe = 5
	fabrik.spez = 1
	var preis := netz.rueck_preis(fabrik)
	var vorher := netz.vorrat[0]
	pruefe(netz.zurueckstufen(fabrik) == "" and fabrik.stufe == 4 and fabrik.spez == 0 and vorher - netz.vorrat[0] == preis[0], "Zurueckstufen")
	pruefe(netz.rueck_preis(netz.kern).is_empty() and netz.zurueckstufen(netz.kern) != "", "Kern bleibt")


func _karten_und_konto() -> void:
	for i in Daten.KARTEN.size():
		var netz := Netz.new(5 + i, 1, i)
		pruefe(netz.vorkommen.size() > 45 and Netz.aus_text(netz.als_text()).welche == i, "Karte %d" % i)
	pruefe(not Netz.new(5, 1, 4).sichtbar(Vector2(15, 0)) and Netz.new(5, 1, 0).sichtbar(Vector2(15, 0)), "Nebelmeer")
	var netz := _leer()
	netz.vorrat.fill(1e4)
	var plan := netz.kette(netz.kern, 0, Vector2(12, 0))
	netz.tech[Daten.LAENGE] = 1
	netz.felsen.clear()
	plan = netz.kette(netz.kern, 0, Vector2(12, 0))
	pruefe(plan.get("punkte", []).size() == 2 and netz.bau_kette(netz.kern, 0, plan).feld == Vector2(12, 0) and netz.leitungen.size() == 2, "Kette aus Knoten %s" % [plan])
	var konto: RefCounted = load("res://konto.gd").new()
	pruefe(konto.liste().size() == 8 and konto.aktiv == 100, "Tutorial und 7 Karten, die erste zuerst")
	pruefe(konto.frei(100, 0) and konto.frei(0, 0) and not konto.frei(1, 0), "Einstieg freiwillig, grosse Karten der Reihe nach")
	konto.eintrag(3, 0).stufe = 4
	pruefe(konto.frei(3, 0) and not konto.frei(4, 0), "Angefangene Karte bleibt offen")
	pruefe(not konto.runde_frei(1) and not konto.frei(100, 1), "Zweite Runde zu")
	for i in 7:
		konto.eintrag(i, 0).fertig = true
	pruefe(konto.runde_frei(1) and not konto.runde_frei(2) and konto.frei(0, 1) and not konto.frei(1, 1), "Zweite Runde offen")


func _erste_karten() -> void:
	for i in Daten.LEVEL.size():
		for r in 3:
			var netz := Netz.new(1, r, 100 + i)
			pruefe(netz.kern.stufe == Daten.LEVEL[i].kern and netz.vorkommen.size() == Daten.LEVEL[i].vork.size() and not netz.aufgabe().is_empty(), "Karte %d Runde %d" % [i + 1, r])
			for a: Dictionary in netz.land.aufgaben:
				pruefe(netz.lern_wert(a).size() == 2, "Ziel " + a.t[0])
			for art: int in netz.land.erlaubt:
				pruefe(netz.art_preis(art).size() == Daten.ARTEN, "Preis")
	var netz := Netz.new(1, 0, 100)
	pruefe(netz.lern_pruefen(1.0) == 0, "Noch nichts geschafft")
	pruefe(netz.bauen(netz.kern, Vector2(3, -2)) != null, "Sammler")
	pruefe(netz.lern_pruefen(1.0) == 1 and netz.lern.i == 1, "Erstes Ziel")
	pruefe(netz.kern_preis(1)[0] == 80.0 and netz.kern_preis(4).is_empty() and netz.kennt(1) and not netz.kennt(2) and netz.frei(Daten.WEICHE), "Tutorial")
	var zwei := Netz.aus_text(netz.als_text())
	pruefe(zwei != null and zwei.lern.i == 1 and zwei.welche == 100, "Ziel gespeichert")
	netz = Netz.new(1, 0, 100)
	pruefe(netz.angebot(Daten.TURM + 3, netz.kern).is_empty() and netz.art_preis(Daten.FABRIK)[2] >= 0.0, "Harzkarte")

func _schlackig() -> void:
	var netz := _leer()
	netz.kern.stufe = 9
	var fabrik := _blob(netz, Vector2(4, 0), Daten.FABRIK)
	pruefe(netz.schlacke_je(fabrik) == 2.0, "Schlacke normal")
	fabrik.stufe = 5
	pruefe(not netz.spezialisieren(fabrik, 3), "Erst erforschen")
	netz.up[11] = 1
	pruefe(netz.spezialisieren(fabrik, 3) and netz.schlacke_je(fabrik) == 6.0, "Schlackig macht dreimal so viel")
	pruefe(Daten.SPEZ[Daten.FABRIK].size() == 3 and netz.umschlag(fabrik) > Daten.UMSCHLAG[4], "Fabrik laesst mehr durch")


func _ecken() -> void:
	var netz := _leer()
	netz.kern.stufe = 9
	netz.tech.fill(9)
	netz.vorrat.fill(1e6)
	var f := netz.bauen(netz.kern, Vector2(4, 0), Daten.NOVAGIESSEREI)
	pruefe(f != null and f.leitungen[0].laenge == 3.0 and f.leitungen[0].pb == Vector2(3, 0), "Leitung ans naechste Feld")
	var k := netz.bauen(f, Vector2(7, 1), Daten.KNOTEN, {"vi": netz.zellen(f).find(Vector2(5, 1))})
	pruefe(k != null and k.leitungen[0].pa == Vector2(5, 1), "Von der Ecke aus")
	var text: Dictionary = JSON.parse_string(netz.als_text())
	pruefe(text.leitungen[1][9] > 0.0 and text.leitungen[0].size() == 12, "Enden im Spielstand")
	var frei := Netz.new(3, 1)
	frei.kern.stufe = 9
	frei.tech.fill(9)
	frei.vorrat.fill(1e6)
	for x in range(-6, 7):
		for y in range(-6, 7):
			frei.bauen(frei.kern, Vector2(x, y), Daten.PLASMAFABRIK)
	var geladen := Netz.aus_text(frei.als_text())
	var gleich := geladen != null and geladen.leitungen.size() > 1
	for i in frei.leitungen.size():
		gleich = gleich and geladen.leitungen[i].pa == frei.leitungen[i].pa and geladen.leitungen[i].pb == frei.leitungen[i].pb
	pruefe(gleich, "Ecke gespeichert")


func _formen() -> void:
	var netz := _leer()
	netz.kern.stufe = 9
	netz.tech.fill(9)
	netz.vorrat.fill(1e6)
	var k := netz.bauen(netz.kern, Vector2(3, 0), Daten.KNOTEN)
	var f := netz.bauen(k, Vector2(6, 0), Daten.FABRIK)
	pruefe(netz.zellen(f).size() == 4 and netz.feld_blob(Vector2(7, 1)) == f and netz.gross(f), "Form belegt Felder")
	pruefe(netz.pruefen(netz.kern, Vector2(7, 1)).ziel == f, "Jedes Feld ist Ziel")
	var alt := netz.zellen(f)
	pruefe(netz.drehbar(f) and netz.drehen(f) == "" and netz.zellen(f) != alt, "Drehen")
	pruefe(netz.verschieben(f, Vector2(6, 4)) == "" and netz.feld_blob(Vector2(6, 0)) == null, "Schieben raeumt Felder")
	netz.abreissen(f)
	netz.felsen[Vector2(6, -1)] = true
	netz.felsen[Vector2(8, -1)] = true
	pruefe(netz.pruefen(k, Vector2(7, 0), Daten.NOVAGIESSEREI).fehler == netz.zu_eng(Daten.NOVAGIESSEREI), "Zu eng %s" % netz.pruefen(k, Vector2(7, 0), Daten.NOVAGIESSEREI).fehler)
	var m := netz.bauen(k, Vector2(7, 0), Daten.KNOTEN)
	pruefe(not netz.umbauen(m, Daten.NOVAGIESSEREI) and netz.umbauen(m, Daten.FABRIK), "Umbau nur mit Platz")
	var frei := Netz.new(3, 1)
	frei.kern.stufe = 9
	frei.tech.fill(9)
	frei.vorrat.fill(1e6)
	var u: Netz.Blob = null
	for x in range(-4, 5):
		if u == null:
			u = frei.bauen(frei.kern, Vector2(x, 3), Daten.LABOR)
	frei.drehen(u)
	var geladen := Netz.aus_text(frei.als_text())
	pruefe(geladen.zellen(geladen.blobs[u.feld]) == frei.zellen(u), "Drehung gespeichert")
	var daten: Dictionary = JSON.parse_string(frei.als_text())
	daten.version = 10
	pruefe(Netz.aus_text(JSON.stringify(daten)).gross(Netz.aus_text(JSON.stringify(daten)).blobs[u.feld]), "Alter Stand entfaltet")


func _upgrades() -> void:
	var netz := Netz.new(1, 1)
	netz.felsen.clear()
	netz.kern.stufe = 3
	var l := _blob(netz, Vector2(-3, 1), Daten.LABOR)
	var z := _blob(netz, Vector2(-3, 5), Daten.FORSCHER)
	netz.neue_leitung(netz.kern, l)
	netz.neue_leitung(l, z)
	netz.wege()
	netz.vorrat.fill(1e5)
	pruefe(not netz.entwickeln(l, Daten.U0) and not netz.entwickeln(z, 1), "Jedes Zentrum hat seine Themen")
	pruefe(netz.entwickeln(z, Daten.U0) and netz.entwickeln(l, 1), "Beide Zentren arbeiten")
	netz.schritt(100.0)
	pruefe(netz.up[0] == 1 and netz.angebot(Daten.U0, z).ab == 4, "Durchsatz erforscht, Level 2 ab Kern 4")
	pruefe(netz.angebot(1, l).ab == 2, "Stufe 3 ab Kern 2")
	var k := _blob(netz, Vector2(4, 0), Daten.WEICHE)
	var vorher := netz.umschlag(k)
	pruefe(netz.anbauen(k, 0, Vector2(4, 1)) and is_equal_approx(netz.umschlag(k), vorher * 1.4) and not netz.up_kaufen(k, 0), "Durchsatz gekauft")
	var neu := Netz.aus_text(netz.als_text())
	pruefe(neu != null and neu.up[0] == 1 and neu.blobs[Vector2(4, 0)].up[0] == 1, "Upgrades gespeichert")
	var alt: Dictionary = JSON.parse_string(netz.als_text())
	alt.version = 12
	alt.erase("up")
	alt.tech.pop_back()
	for b: Dictionary in alt.blobs:
		b.erase("up")
		if int(b.art) == Daten.WEICHE:
			b.spez = 1
	neu = Netz.aus_text(JSON.stringify(alt))
	pruefe(neu != null and neu.up[10] == 1 and neu.up[11] == 0 and not neu.frei(Daten.FORSCHER), "Alter Spielstand")


func _warteschlangen() -> void:
	var netz := Netz.new(1, 1)
	netz.felsen.clear()
	netz.kern.stufe = 4
	var l := _blob(netz, Vector2(-3, 1), Daten.LABOR)
	var k := _blob(netz, Vector2(3, 0), Daten.WEICHE, 1)
	netz.neue_leitung(netz.kern, l)
	netz.neue_leitung(netz.kern, k)
	netz.wege()
	netz.vorrat.fill(1e5)
	netz.tech[Daten.WEICHE + 3] = 4
	for i: int in [1, 1, 3, 1]:
		pruefe(netz.planen(l, i), "Anstellen")
	pruefe(l.projekt.i == 1 and l.plan == ([1, 3, 1] as Array[int]), "Reihe im Zentrum")
	netz.schritt(400.0)
	pruefe(netz.tech[1] == 4 and netz.tech[3] == 2 and l.plan.is_empty(), "Alles entwickelt")
	netz.vorrat.fill(0.0)
	pruefe(netz.einreihen(k) and netz.einreihen(k) and k.bau.is_empty() and k.folge.size() == 2, "Ausbau wartet auf Rohstoffe")
	var neu := Netz.aus_text(netz.als_text())
	pruefe(neu.blobs[Vector2(3, 0)].folge == ([-1, -1] as Array[int]), "Reihe gespeichert")
	netz.vorrat.fill(1e5)
	netz.schritt(60.0)
	pruefe(k.stufe == 3 and k.folge.is_empty(), "Zwei Stufen gebaut")


func _feste() -> void:
	var netz := Netz.new(1, 1)
	netz.felsen.clear()
	netz.kern.stufe = 6
	netz.tech[3] = 4
	var kette: Array[Netz.Blob] = [netz.kern]
	for x in [2, 3, 4, 5]:
		var k := _blob(netz, Vector2(x, 0), Daten.KNOTEN)
		netz.neue_leitung(kette[-1], k)
		kette.append(k)
	pruefe(netz.leitungen.all(func(l: Netz.Leitung) -> bool: return not netz.ausbau_preis(l).is_empty()), "Nachbarn haben normale Leitungen")
	var h := _sammler(_leer(), Vector2(-6, 0), Daten.MOOS, 1)
	h.vorkommen.rest = 0.0
	h.hoehle = true
	pruefe(netz.umschlag(h) == INF, "Kaverne leitet unbegrenzt")
	var vor := netz.als_text().replace('"version":16', '"version":14')
	var neu := Netz.aus_text(vor)
	pruefe(neu != null and neu.leitungen[2].stufe == 4 and neu.leitungen[1].stufe == 4, "Alte Kette bleibt brauchbar")


func _anbauten() -> void:
	var netz := Netz.new(1, 1)
	netz.felsen.clear()
	netz.sicht[Vector2.ZERO] = 30.0
	netz.tech.fill(3)
	for i: int in [8, 9, 16, 17, Daten.DURCHLASS + 3]:
		netz.tech[i] = 0
	netz.kern.stufe = 6
	netz.up.fill(2)
	netz.vorrat.fill(1e5)
	var a := _blob(netz, Vector2(4, 0), Daten.WEICHE)
	var b := _blob(netz, Vector2(8, 0), Daten.KNOTEN)
	netz.neue_leitung(netz.kern, a)
	netz.wege()
	pruefe(netz.anbau_fehler(a, 0, Vector2(3, 0)) != "" and netz.anbau_fehler(a, 0, Vector2(6, 0)) != "", "Nicht auf der Leitung, nicht zu weit weg")
	pruefe(netz.anbauen(a, 1, Vector2(5, 0)) and netz.anbauen(a, 0, Vector2(4, 1)) and not netz.anbauen(a, 0, Vector2(4, -1)), "Einmal je Gebaeude")
	var l := netz.neue_leitung(a, b, netz.zellen(a).find(Vector2(5, 0)))
	pruefe(l.laenge == 3.0 and netz.belegt(a) == 2, "Leitung am Anbau")
	pruefe(netz.anbau_weg(a, 1) != "" and netz.anbau_weg(a, 0) == "" and l.pa == netz.zellen(a)[l.ia], "Abreissen nur ohne Leitung")
	netz.anbauen(a, 0, Vector2(4, 1))
	pruefe(netz.up_einreihen(a, 0) and a.up[0] == 2, "Leveln")
	pruefe(netz.verschieben(a, Vector2(4, 2)) == "" and netz.feld_blob(Vector2(4, 3)) == a and netz.feld_blob(Vector2(5, 0)) == null and l.pa == netz.zellen(a)[l.ia], "Mitverschoben")
	pruefe(netz.drehen(a) == "" and l.pa == netz.zellen(a)[l.ia], "Gedreht")
	var neu := Netz.aus_text(netz.als_text())
	pruefe(neu != null and neu.als_text() == netz.als_text(), "Anbauten gespeichert")
	var c := _blob(netz, Vector2(-6, 4), Daten.KNOTEN)
	netz.anbauen(c, 1, netz.anbau_felder(c, 1)[0])
	pruefe(netz.umbauen(c, Daten.FABRIK) and not Netz.hat_teile(c), "Fabrik ohne Anbauten")


func _anschluesse() -> void:
	var netz := Netz.new(1, 0, 100)
	netz.vorrat.fill(1000.0)
	for feld: Vector2 in [Vector2(3, -2), Vector2(-3, -2), Vector2(-3, 2), Vector2(1, 3)]:
		pruefe(netz.bauen(netz.kern, feld) != null, "Sammler am Kern")
	var p := netz.zug_plan(netz.kern, 0, Vector2(5, 2))
	pruefe(p.has("abzweig") and p.l != null, "Voller Kern: Weiche")
	pruefe(netz.abzweigen(p) != null and netz.blobs.has(Vector2(5, 2)) and netz.blobs[Vector2(5, 2)].verbunden(), "Fuenfter Sammler haengt dran")
	var a: Netz.Blob = netz.blobs[Vector2(-3, 2)]
	pruefe(netz.ports(a) == 1 and netz.voll_belegt(a), "Sammler hat 1 Anschluss")
	a.vorkommen.rest = 0.0
	a.hoehle = true
	pruefe(netz.ports(a) == 2 and netz.umschlag(a) == INF, "Kaverne hat 2")
	var k := _blob(netz, Vector2(0, -5), Daten.KNOTEN)
	var l := netz.neue_leitung(netz.kern, k)
	l.stufe = 4
	netz.wege()
	pruefe(k.stufe == 4 and netz.ausbau_preis(k).is_empty(), "Knoten folgt seiner Leitung")
	var alt: Dictionary = JSON.parse_string(Netz.new(1, 0, 0).als_text())
	alt.version = 15
	alt.topf = [[50.0]]
	alt.tech[6] = 2
	var neu := Netz.aus_text(JSON.stringify(alt))
	pruefe(neu != null and neu.vorrat[0] > 600.0 and neu.tech[6] == 1 and neu.tech[10] == 1, "Erstattung %s" % [neu.vorrat if neu else "-"])
