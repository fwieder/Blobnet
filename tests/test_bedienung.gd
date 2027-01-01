extends SceneTree
## Spielt mit echten Maus- und Tastenereignissen und macht Bilder.
## Aufruf: godot --path . --fixed-fps 60 -s tests/test_bedienung.gd -- <Ordner fuer Bilder>

var welt: Node2D
var fehler := 0
var ordner := ""


func _init() -> void:
	var argumente := OS.get_cmdline_user_args()
	if argumente.size() > 0:
		ordner = argumente[0]
	_los.call_deferred()


func pruefe(bedingung: bool, text: String) -> void:
	if not bedingung:
		fehler += 1
		printerr("NICHT ERFUELLT: ", text)


func _warten(bilder := 4) -> void:
	for i in bilder:
		await process_frame


func _ort(feld: Vector2) -> Vector2:
	return welt.get_viewport().get_canvas_transform() * (feld * 64.0)


func _bewegen(ort: Vector2, gedrueckt: bool) -> void:
	var b := InputEventMouseMotion.new()
	b.position = ort
	b.global_position = ort
	b.relative = Vector2(20, 0) if gedrueckt else Vector2.ZERO
	b.button_mask = MOUSE_BUTTON_MASK_LEFT if gedrueckt else 0
	Input.parse_input_event(b)


func _maus(ort: Vector2, gedrueckt: bool) -> void:
	var k := InputEventMouseButton.new()
	k.button_index = MOUSE_BUTTON_LEFT
	k.position = ort
	k.global_position = ort
	k.pressed = gedrueckt
	Input.parse_input_event(k)


func _klick(ort: Vector2) -> void:
	_bewegen(ort, false)
	await _warten(2)
	_maus(ort, true)
	await _warten(3)
	_maus(ort, false)
	await _warten()


func _ziehen(von: Vector2, nach: Vector2, bild := "") -> void:
	_bewegen(_ort(von), false)
	_maus(_ort(von), true)
	await _warten(3)
	_bewegen(_ort(nach), true)
	await _warten(15)
	if bild != "":
		await _bild(bild)
	_maus(_ort(nach), false)
	await _warten(6)


func _knopf(knopf: Control) -> void:
	await _klick(knopf.get_global_rect().get_center())


func _taste(taste: Key) -> void:
	for an in [true, false]:
		var t := InputEventKey.new()
		t.keycode = taste
		t.pressed = an
		Input.parse_input_event(t)
	await _warten()


func _bild(name_text: String) -> void:
	if ordner == "":
		return
	RenderingServer.render_loop_enabled = true
	await _warten(3)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ordner.path_join(name_text + ".png"))
	RenderingServer.render_loop_enabled = false   # Nur fuer Bilder zeichnen, das spart Zeit.


func _waehlen(blob: RefCounted) -> void:
	welt.auswahl = blob
	await _warten(8)


## Bricht ab, falls ein Fehler die Schritte anhaelt.
func _process(_delta: float) -> bool:
	return Time.get_ticks_msec() > 95000


func _los() -> void:
	welt = load("res://main.tscn").instantiate()
	welt.speichern_an = false
	root.add_child(welt)
	RenderingServer.render_loop_enabled = false   # Braucht --fixed-fps 60
	await _warten(20)
	await _bild("1_titel")
	var a: CanvasLayer = welt.anzeige
	# Startmenue, erste Karte, Pausemenue
	await _knopf(a._start_knoepfe.karten)
	pruefe(a._welten.visible and welt.titel and not welt.konto.frei(1), "Karten vom Startmenue aus")
	await _bild("2_karten")
	await _taste(KEY_ESCAPE)
	pruefe(not a._welten.visible and welt.titel, "Esc schliesst die Karten")
	await _knopf(a._spielen)
	pruefe(not welt.titel and welt.netz.welche == 100 and welt.netz.schwer == 0, "Spielen beginnt mit der ersten Karte")
	pruefe(a._aufgabe.visible and not a.tipp_offen, "Aufgabe zu sehen")
	await _knopf(a._aufgabe)
	pruefe(a.tipp_offen, "Tipp geht auf")
	await _bild("50_erste")
	await _ziehen(Vector2.ZERO, Vector2(3, -2))
	pruefe(welt.netz.blobs.has(Vector2(3, -2)) and welt.netz.lern.i == 0, "Sammler auf der ersten Karte")
	welt._konto_pruefen(1.0)
	pruefe(welt.netz.lern.i == 1, "Erste Aufgabe geschafft")
	await _taste(KEY_ESCAPE)
	pruefe(a._pausemenue.visible and welt.wartet, "Esc oeffnet das Pausemenue")
	await _bild("51_pause")
	await _knopf(a._pause_knoepfe.stehen)
	pruefe(welt.pause and not welt.wartet, "Zeit steht, bauen geht")
	await _taste(KEY_SPACE)
	await _knopf(a._leiste.pause)
	pruefe(a._pausemenue.visible, "Menueknopf")
	await _knopf(a._pause_knoepfe.vonvorn)
	pruefe(a._pausemenue.visible and welt.netz.lern.i == 1, "Neu anfangen fragt nach")
	await _knopf(a._pause_knoepfe.vonvorn)
	pruefe(not a._pausemenue.visible and welt.netz.lern.i == 0, "Neu angefangen")
	for paar: Array in [[Vector2(-3, -2), 1], [Vector2(-3, 2), 1], [Vector2(1, 3), 1], [Vector2(3, -2), 1]]:
		welt.netz.vorrat.fill(290.0)
		await _ziehen(Vector2.ZERO, paar[0])
	welt.netz.vorrat.fill(290.0)
	await _ziehen(Vector2.ZERO, Vector2(5, 2), "60_weiche")
	pruefe(welt.netz.blobs.has(Vector2(5, 2)) and welt.netz.blobs.values().any(func(b: Netz.Blob) -> bool: return b.art == Daten.WEICHE), "Automatische Weiche")
	await _bild("61_weiche")
	welt.netz.lern.i = 10
	welt.netz.kern.stufe = 4
	welt._konto_pruefen(1.0)
	await _warten()
	pruefe(a._frage.visible and welt.konto.frei(0), "Tutorial geschafft")
	await _bild("52_geschafft")
	await _knopf(a._frage_inhalt.get_node("weiter"))
	pruefe(welt.netz.welche == 0 and not welt.wartet, "Naechste Karte")
	await _taste(KEY_ESCAPE)
	await _knopf(a._pause_knoepfe.titel)
	await _warten(6)
	pruefe(welt.titel and a._start.visible, "Zurueck zum Hauptmenue")
	await _bild("53_titel")
	await _knopf(a._spielen)
	pruefe(welt.netz.welche == 0 and not welt.titel, "Weiterspielen")
	welt.neues_spiel(100, 0)
	a.tipp_offen = true
	await _warten(8)
	await _bild("54_kruste")

	welt.neues_spiel(0, 1, 3)
	await _warten(6)
	var netz: Netz = welt.netz
	var moos: Vector2 = netz.vorkommen.keys()[0]
	await _ziehen(Vector2.ZERO, moos, "3_ziehen")
	pruefe(netz.blobs.has(moos), "Ziehen baut einen Sammler")
	netz.vorrat.fill(90000.0)
	netz.kern.stufe = 5
	netz.kern.spez = 2
	for art in range(Daten.FABRIK, Daten.NOVAGIESSEREI + 1):
		netz.tech[art + 3] = int(Daten.BAU.has(art))
	netz.wege()
	await _ziehen(Vector2.ZERO, Vector2(-2, -1))
	pruefe(a._bauen.visible, "Die Bauauswahl erscheint")
	await _bild("4_bauen")
	await _knopf(a._bau_knoepfe[Daten.WEICHE])
	pruefe(not netz.blobs.has(Vector2(-2, -1)), "Erst die Vorschau")
	await _knopf(a._setz_bauen)
	pruefe(netz.blobs.has(Vector2(-2, -1)) and netz.blobs[Vector2(-2, -1)].art == Daten.WEICHE, "Weiche gebaut")
	await _warten(6)
	pruefe(welt.auswahl is Netz.Blob, "Die Weiche ist ausgewaehlt")
	await _bild("5_weiche")
	await _knopf(a._fenster_knoepfe.schieben)
	pruefe(welt.modus.has("schiebt"), "Verschieben zeigt eine Vorschau")
	await _bild("6_schieben")
	var ziel: Vector2 = welt.modus.felder[1]
	for feld: Vector2 in welt.modus.felder:
		if feld.length() < ziel.length() and feld != Vector2(-2, -1):
			ziel = feld
	await _ziehen(Vector2(-2, -1), ziel, "32_schieben")
	pruefe(not netz.blobs.has(ziel) and welt.modus.ort == ziel, "Erst nach dem Bestaetigen")
	await _knopf(a._setz_bauen)
	pruefe(netz.blobs.has(ziel) and netz.blobs[ziel].art == Daten.WEICHE, "Verschoben")
	# Klang
	pruefe(welt.klang._toene.size() == 16, "Alle Toene geladen")
	var toene := 0
	for i in 64:
		for n: Array in welt.klang.takt():
			toene += 1
			if n[1] < 36 or n[1] > 90 or n[0] < 0.0 or n[0] > 4.0:
				pruefe(false, "Ton ausserhalb %s" % [n])
	pruefe(toene > 150 and toene < 400, "Ruhiges Klavier: %d Toene in 64 Takten" % toene)
	print("Toene in 64 Takten: ", toene)
	welt.klang.geraeusch("bau")
	await _warten(3)
	pruefe(welt.klang._spieler.any(func(s: AudioStreamPlayer) -> bool: return s.bus == "Effekte" and s.playing), "Bauen klingt")
	for k in 3:
		await _taste(KEY_N)
	pruefe(welt.klang.art == 0, "Klang einmal rundherum")
	# Klick auf den Hinweis fuehrt zu den Blobs ohne Entscheidung
	var ohne: Array = welt.netz.blobs.values().filter(func(b: Netz.Blob) -> bool: return welt.netz.spez_fehlt(b) and b.bau.is_empty())
	welt.auswahl = null
	a._ziele = ohne
	var besucht := {}
	if ohne.size() < 2:
		ohne = welt.netz.blobs.values().slice(0, 2)
	for k in ohne.size():
		a._ziele = ohne
		a._hinweis_folgen()
		await _warten(40)
		var wo := _ort(welt.auswahl.feld)
		besucht[welt.auswahl] = true
		pruefe(a._fenster.visible and wo.x > 0 and wo.x < a._fenster.get_global_rect().position.x and wo.y > 100 and wo.y < 700, "Blob frei zu sehen %s" % wo)
	pruefe(besucht.size() == ohne.size(), "Der Hinweis geht reihum")
	print("Ziele: ", ohne.size())
	var graue: Netz.Blob = welt.netz.neuer_blob(Vector2(-9, 9), Daten.KNOTEN)
	welt.auswahl = null
	await _warten(4)
	await _bild("45_hinweis")
	await _knopf(a._hinweis)
	pruefe(welt.auswahl == graue, "Echter Klick auf den Hinweis")
	await _warten(40)
	await _bild("46_hin")
	welt.netz.abreissen(graue)
	welt.auswahl = null
	welt.kamera.setzen(Vector2.ZERO, 1.0)
	await _warten(4)
	# Rollen ueber einem Fenster laesst die Karte in Ruhe, daneben nicht. Zeigen auf ein Zeichen nennt den Rohstoff.
	welt.auswahl = welt.netz.kern
	await _warten(10)
	for ueber in [true, false]:
		var vorher: Vector2 = welt.kamera.position
		var z_vorher: float = welt.kamera.ziel_zoom
		var stelle: Vector2 = a._fenster.get_global_rect().get_center() if ueber else Vector2(400, 420)
		_bewegen(stelle, false)
		await _warten(3)
		for k in 12:
			var g := InputEventPanGesture.new()
			g.position = stelle
			g.delta = Vector2(0, 1)
			Input.parse_input_event(g)
			var r := InputEventMouseButton.new()
			r.button_index = MOUSE_BUTTON_WHEEL_DOWN
			r.position = stelle
			r.global_position = stelle
			r.pressed = true
			Input.parse_input_event(r)
			var los: InputEventMouseButton = r.duplicate()
			los.pressed = false
			Input.parse_input_event(los)
			await _warten(1)
		var still: bool = welt.kamera.position == vorher and welt.kamera.ziel_zoom == z_vorher
		pruefe(still == ueber, "Rollen, Karte still: %s, ueber Fenster: %s" % [still, ueber])
	welt.kamera.setzen(Vector2.ZERO, 1.0)
	_bewegen(a._vorrat[1].gruppe.get_global_rect().get_center() - Vector2(6, 0), false)
	await _warten(4)
	_bewegen(a._vorrat[1].gruppe.get_global_rect().get_center(), false)
	await _warten(60)
	await _bild("47_name")
	pruefe(a._schild.visible and a._schild.text == Daten.roh(1), "Name oben")
	_bewegen(a._ziel_inhalt.find_children("*", "Control", true, false).filter(func(z: Node) -> bool: return z is Bauteile.Zeichen)[0].get_global_rect().get_center(), false)
	await _warten(3)
	pruefe(a._schild.visible and a._schild.text == Daten.roh(0), "Name bei der Kern-Stufe")
	for v: Netz.Vorkommen in welt.netz.vorkommen.values():
		var wo := _ort(v.feld)
		if wo.x > 400 and wo.x < 1000 and wo.y > 130 and wo.y < 700 and not welt.netz.feld_blob(v.feld):
			_bewegen(wo, false)
			await _warten(3)
			pruefe(a._schild.visible and a._schild.text == Daten.roh(v.art), "Name am Vorkommen")
			await _bild("49_vorkommen")
			break
	var knopf_ort: Vector2 = Vector2.ZERO
	for z: Node in a._fenster.find_children("*", "Control", true, false):
		if z is Bauteile.Zeichen and z.is_visible_in_tree():
			var k: Node = z
			while k and not k is Bauteile.Knopf:
				k = k.get_parent()
			if k:
				knopf_ort = z.get_global_rect().get_center()
				_bewegen(knopf_ort, false)
				await _warten(3)
				pruefe(a._schild.visible and a._schild.text == Daten.roh(z.art), "Name am Preis: " + a._schild.text)
	pruefe(knopf_ort != Vector2.ZERO, "Preiszeichen gefunden")
	welt.auswahl = null
	await _warten(4)
	# Grosse Gebaeude ueberall anklicken, kurze Verbindung in der Luecke
	var block: Netz.Blob = welt.netz.neuer_blob(Vector2(-4, 4), Daten.OFEN)
	var gut := true
	welt.kamera.setzen(Vector2(-4, 4) * 64.0, 1.0)
	await _warten(3)
	for z: Vector2 in welt.netz.zellen(block):
		for d: Vector2 in [Vector2(-0.46, -0.46), Vector2(0.46, 0.46), Vector2(0.46, -0.46)]:
			_bewegen(_ort(z + d), false)
			await _warten(2)
			gut = gut and welt._blob_unter_maus() == block
	pruefe(gut, "Block ueberall anklickbar")
	var k1: Netz.Blob = welt.netz.neuer_blob(Vector2(-10, 4), Daten.KNOTEN)
	var k2: Netz.Blob = welt.netz.neuer_blob(Vector2(-9, 4), Daten.KNOTEN)
	var kurz: Netz.Leitung = welt.netz.neue_leitung(k1, k2)
	welt.kamera.setzen(Vector2(-8, 4) * 64.0, 1.0)
	await _warten(3)
	await _klick(_ort(Vector2(-9.5, 4)))
	pruefe(welt.auswahl == kurz, "Kurze Verbindung getroffen")
	await _warten(4)
	await _bild("48_direkt")
	for b: Netz.Blob in [block, k1, k2]:
		welt.netz.abreissen(b)
	welt.auswahl = null
	welt.kamera.setzen(Vector2.ZERO, 1.0)
	await _warten(4)
	# Weit ziehen und rueckgaengig
	welt._vergessen()
	netz.vorrat.fill(250.0)
	var vorher := netz.blobs.size()
	var fern := Vector2.INF
	for f: Vector2 in [Vector2(-7, 3), Vector2(-7, -2), Vector2(-6, 4), Vector2(-7, 0), Vector2(7, 3), Vector2(-3, -6)]:
		if fern == Vector2.INF and not netz.kette(netz.kern, 0, f).is_empty():
			fern = f
	await _ziehen(Vector2.ZERO, fern, "39_kette")
	pruefe(netz.blobs.size() >= vorher + 2 and netz.blobs.has(fern), "Weit gezogen")
	pruefe(welt.undo_geht(), "Rueckgaengig moeglich")
	await _warten(3)
	await _bild("40_undo")
	await _knopf(a._undo_knopf)
	netz = welt.netz
	pruefe(netz.blobs.size() == vorher and not welt.undo_geht(), "Rueckgaengig gemacht")
	# Grosses Gebaeude: erst zeigen, ziehen, drehen, dann bauen
	welt._vergessen()
	await _ziehen(Vector2.ZERO, Vector2(1, -2))
	a._bau_reiter.wahl = Daten.gruppe(Daten.FABRIK)
	await _warten(3)
	await _knopf(a._bau_knoepfe[Daten.FABRIK])
	pruefe(welt.modus.get("art") == "setzen" and a._setzen.visible and netz.blobs.size() == 3, "Vorschau statt Bau")
	await _bild("34_setzen")
	var platz_vorher: Vector2 = welt.modus.ort
	var nach: Vector2 = welt.modus.felder.filter(func(f: Vector2) -> bool: return f != platz_vorher and f.distance_to(platz_vorher) < 2.5)[0]
	await _ziehen(platz_vorher, nach, "35_setzen")
	pruefe(welt.modus.get("ort") == nach and netz.blobs.size() == 3, "Vorschau gezogen")
	await _knopf(a._setz_drehen)
	var form := Netz.felder_von(Daten.FABRIK, welt.modus.ort, welt.modus.dreh)
	await _knopf(a._setz_bauen)
	pruefe(welt.modus.is_empty() and welt.auswahl is Netz.Blob and welt.auswahl.art == Daten.FABRIK and netz.zellen(welt.auswahl) == form, "Gebaut wie gezeigt")
	await _bild("36_gebaut")
	netz.abreissen(welt.auswahl)
	welt.auswahl = null
	welt._vergessen()
	pruefe(welt.auswahl == null, "Escape")
	await _klick(_ort(moos * 0.5))
	pruefe(welt.auswahl is Netz.Leitung, "Klick waehlt die Leitung")
	netz.tech = [1, 5, 5, 5, 1, 3, 2, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1]
	netz.tech.resize(Daten.BEREICHE_ANZAHL)
	netz.wege()
	await _waehlen(netz.blobs[moos])
	await _taste(KEY_U)
	pruefe(not netz.blobs[moos].bau.is_empty(), "U baut aus")
	netz.abbrechen(netz.blobs[moos])
	await _klick(_ort(moos))
	await _warten(6)
	await _knopf(a._fenster_knoepfe.ausbau)
	pruefe(not netz.blobs[moos].bau.is_empty(), "Der Knopf startet den Umbau")
	await _taste(KEY_X)
	pruefe(netz.blobs.has(moos), "X fragt nach")
	await _taste(KEY_X)
	pruefe(not netz.blobs.has(moos), "X reisst ab")
	await _taste(KEY_G)
	pruefe(welt.gitter_an, "Gitter")
	await _taste(KEY_G)
	welt.sprache_wechseln()
	await _warten()
	pruefe(Daten.sprache == "de", "Sprache gewechselt")
	await _grosses_netz(a)
	print("FEHLER: %d" % fehler)
	quit(1 if fehler else 0)


func _grosses_netz(a: CanvasLayer) -> void:
	welt.neues_spiel(0, 1, 3)
	var netz: Netz = welt.netz
	netz.vorkommen.clear()
	netz.felsen.clear()
	for feld in [Vector2(8, 5), Vector2(9, 5), Vector2(-9, 5), Vector2(-9, 6), Vector2(-8, -6)]:
		netz.felsen[feld] = true
	netz.kern.stufe = 6
	netz.kern.spez = 1
	netz.tech = [1, 6, 6, 6, 1, 3, 2, 6, 6, 3, 3, 0, 2, 1, 0, 4, 5, 1, 2, 4, 0]
	netz.tech.resize(Daten.BEREICHE_ANZAHL)
	netz.vorrat = Daten.mal([2100, 1800, 1700, 1300, 420, 160, 260, 120])
	var giesserei := _blob(Vector2(0, -4), Daten.GIESSEREI, 3, netz.kern)
	var harz := _blob(Vector2(-4, -5), Daten.FABRIK, 6, giesserei)
	var glas := _blob(Vector2(4, -5), Daten.GLASFABRIK, 4, giesserei)
	for i in 4:
		var s := _sammler(Vector2([-7, -4, 4, 7][i], -8), [0, 1, 1, 2][i], 4 + i, harz if i < 2 else glas)
	var aether := _sammler(Vector2(5, 0), Daten.AETHER, 7, netz.kern)

	var resonator := _blob(Vector2(5, 4), Daten.KNOTEN, 5, aether)
	resonator.spez = 1
	var labor := _blob(Vector2(0, 5), Daten.LABOR, 4, resonator)
	var kristall := _sammler(Vector2(-3, 3), Daten.KRISTALL, 8, labor)
	netz.neue_leitung(kristall, netz.kern).stufe = 3
	var lager := _blob(Vector2(-5, 0), Daten.BRENNER, 3, netz.kern)
	_sammler(Vector2(-9, 0), Daten.MOOS, 3, lager)
	netz.wege()
	netz.entwickeln(labor, 1)
	netz.schritt(45.0)
	netz.ausbauen(lager)
	netz.schritt(2.0)
	welt._felsen.queue_redraw()
	welt._sicht_gezeigt = -1
	welt.kamera.setzen(Vector2(0, -110), 0.72)
	await _warten(10)
	await _bild("7_netz")
	netz.vorrat.fill(3000.0)
	await _waehlen(labor)
	netz.schritt(80.0)   # Die laufende Entwicklung wird fertig.
	await _warten(4)
	await _knopf(a._fenster_knoepfe.bereich12)
	pruefe(labor.projekt.get("i", -1) == 12, "Entwicklung per Knopf gestartet")
	await _bild("14_projekt")
	await _knopf(a._fenster_knoepfe.projekt_ab)
	pruefe(labor.projekt.is_empty(), "Entwicklung abgebrochen")
	await _knopf(a._fenster_knoepfe.reiter.get_child(3))
	pruefe(a._fenster_knoepfe["bereich7"].visible and not a._fenster_knoepfe.bereich12.visible, "Reiter Fabriken")
	await _bild("15_reiter")
	await _knopf(a._fenster_knoepfe.reiter.get_child(0))
	netz.tech[Daten.BRENNER + 3] = 9
	netz.ausbauen(lager)
	await _waehlen(lager)
	await _bild("16_abbruch")
	await _knopf(a._fenster_knoepfe.abbruch)
	pruefe(lager.bau.is_empty(), "Umbau abgebrochen")
	await _waehlen(labor)
	a.lexikon_zeigen(-2)
	await _warten()
	await _warten(3)
	pruefe(a._lexikon.visible and welt.wartet, "Nachschlagewerk offen")
	a._lexikon_schliessen()
	a.lexikon_zeigen(Daten.OFEN)
	await _warten(4)
	await _bild("17_lexikon")
	a._lexikon_schliessen()
	pruefe(not welt.wartet, "Nachschlagewerk zu")
	var kern_stufe := netz.kern.stufe
	netz.kern.spez = 2
	var platz_vorher := lager.stufe
	lager.stufe = 10
	aether.vorkommen.rest = 0.0
	aether.stufe = 10
	aether.hoehle = true
	netz.wege()
	netz.vorrat.fill(9000.0)
	await _warten(16)
	await _knopf(a._ziel_knopf)
	pruefe(not netz.kern.bau.is_empty(), "Kern ausgebaut")
	netz.abbrechen(netz.kern)
	netz.vorrat.fill(3000.0)
	lager.stufe = platz_vorher
	netz.wege()
	pruefe(netz.kern.stufe == kern_stufe, "Kern-Ausbau abgebrochen")
	for paar: Array in [["8_labor", labor], ["9_giesserei", giesserei], ["10_sammler", kristall], ["11_kern", netz.kern]]:
		await _waehlen(paar[1])
		await _bild(paar[0])
	welt.auswahl = null
	netz.kern.stufe = 6
	var fabrik := _blob(Vector2(-8, 6), Daten.PLASMAFABRIK, 4, kristall)
	var ofen := _blob(Vector2(-8, 10), Daten.OFEN, 6, fabrik)
	_sammler(Vector2(-11, 5), Daten.GLUT, 5, fabrik)
	_sammler(Vector2(-11, 8), Daten.AETHER, 5, fabrik)
	var knoten := _blob(Vector2(-4, 6), Daten.KNOTEN, 5, kristall)
	var rest := _sammler(Vector2(-4, 9), Daten.MOOS, 5, knoten)
	rest.vorkommen.rest = 0.0
	netz.neue_leitung(ofen, rest).stufe = 4
	netz.tech.fill(6)
	netz.vorrat.fill(500.0)
	netz.wege()
	welt.kamera.setzen(Vector2(-400, 420), 1.0)
	await _waehlen(rest)
	pruefe(netz.fuellbar(rest) and rest.hoehle, "Leer: Kaverne von selbst")
	await _bild("31_leer")
	netz.schritt(40.0)
	await _waehlen(rest)
	pruefe(rest.fluss > 0.3, "Aufgefuellter Sammler arbeitet: %s" % rest.fluss)
	await _bild("13_schlacke")
	await _waehlen(ofen)
	await _bild("18_aufbereitung")
	var schub := _blob(Vector2(-1, 11), Daten.SCHLACKEKNOTEN, 3, rest)
	netz.wege()
	await _waehlen(rest)
	await _bild("26_angetrieben")
	await _waehlen(schub)
	await _knopf(a._fenster_knoepfe.abriss)
	pruefe(welt.netz.blobs.has(schub.feld) and welt.abriss_frage(schub), "Abriss fragt nach")
	await _bild("27_abriss")
	await _knopf(a._fenster_knoepfe.abriss)
	pruefe(not welt.netz.blobs.has(schub.feld), "Abriss beim zweiten Druck")
	await _waehlen(knoten)
	pruefe(a._fenster_knoepfe.strang.visible and not a._fenster_knoepfe.ausbau.visible, "Knoten: alle Leitungen entwickeln")
	await _bild("28_strang")
	netz.vorrat.fill(600.0)
	var feuer := _blob(Vector2(-2, 7), Daten.BRENNER, 2, knoten)
	netz.wege()
	await _waehlen(feuer)
	netz.vorrat.fill(netz.fassungsvermoegen())
	netz.schritt(12.0)
	pruefe(feuer.glut > 0.3, "Verbrenner bekommt den Ueberschuss")
	await _bild("30_brenner")
	netz.abreissen(feuer)
	welt.auswahl = null
	# Teil in eine Leitung einsetzen
	var strang: Netz.Leitung = knoten.leitungen[0]
	await _waehlen(strang)
	await _knopf(a._fenster_knoepfe.hin)
	pruefe(strang.zu == 1, "Richtung sperren")
	await _bild("24_einbahn")
	await _knopf(a._fenster_knoepfe.hin)
	welt.tipp_ort = Vector2(-4, 4)
	await _knopf(a._fenster_knoepfe.aktion)
	pruefe(welt.bauplatz.has("leitung"), "Teil waehlen")
	await _bild("21_einsetzen")
	await _knopf(a._bau_knoepfe[Daten.WEICHE])
	pruefe(welt.modus.get("leitung") == strang and welt.modus.felder.size() > 1, "Teil einsetzen")
	var stelle: Vector2 = welt.modus.felder.filter(func(f: Vector2) -> bool: return f != welt.modus.ort)[0]
	await _ziehen(welt.modus.ort, stelle, "33_einsetzen")
	await _knopf(a._setz_bauen)
	pruefe(netz.blobs.has(stelle), "Dort eingesetzt")
	pruefe(welt.auswahl is Netz.Blob and welt.auswahl.art == Daten.WEICHE and welt.auswahl.leitungen.size() == 2, "Weiche eingesetzt")
	welt.auswahl.stufe = 3
	await _warten(12)
	await _knopf(a._fenster_knoepfe.rueck)
	pruefe(welt.auswahl.stufe == 3 and welt.rueck_frage(welt.auswahl), "Zurueckstufen fragt nach")
	await _bild("38_rueck")
	await _knopf(a._fenster_knoepfe.rueck)
	pruefe(welt.auswahl.stufe == 2, "Zurueckgestuft %d %s %d" % [welt.auswahl.stufe, welt.netz.rueck_fehler(welt.auswahl), Time.get_ticks_msec() - welt._rueck_bis])
	welt.auswahl.stufe = 1
	await _warten(12)
	pruefe(a._fenster_knoepfe.strang.visible, "Weiche: Durchsatz entwickeln")
	# Erst erforschen: springt zum Thema
	netz.tech[Daten.WEICHE + 3] = 1
	await _warten(12)
	await _knopf(a._fenster_knoepfe.ausbau)
	await _warten(6)
	pruefe(welt.auswahl.art == Daten.LABOR and a._fenster_knoepfe["bereich%d" % (Daten.WEICHE + 3)].is_visible_in_tree(), "Sprung zur Forschung")
	await _bild("22_forschung")
	netz.kern.stufe = 8
	var glut: Netz.Blob = netz.blobs[Vector2(-11, 5)]
	welt.kamera.setzen(Vector2(-400, 420), 1.0)
	await _waehlen(glut)
	await _knopf(a._fenster_knoepfe.teil50)
	pruefe(glut.anteil == 0.5, "Aufteilung per Knopf")
	await _bild("19_aufteilung")
	glut.vorkommen.rest = 0.0
	await _warten(4)
	await _bild("29_leer")
	pruefe(glut.hoehle, "Kaverne von selbst")
	await _bild("20_kaverne")
	welt.auswahl = null
	# Forschungszentrum und Upgrades
	var n: Netz = welt.netz
	n.felsen.clear()
	n.kern.stufe = 4
	n.tech[Daten.FORSCHER + 3] = 1
	n.up[5] = 2
	n.up[6] = 1
	var fz := n.neuer_blob(Vector2(-13, 9), Daten.FORSCHER)
	var kn := n.neuer_blob(Vector2(-10, 9), Daten.FABRIK)
	var kz := n.neuer_blob(Vector2(-10, 12), Daten.KNOTEN)
	n._ansetzen(kn, 5, n.anbau_felder(kn, 5)[0])
	kn.up[5] = 1
	n.neue_leitung(fz, kn)
	n.neue_leitung(kn, kz)
	n.neue_leitung(kz, n.neuer_blob(Vector2(-7, 12), Daten.LABOR))
	n._raster = {}
	n.wege()
	n.vorrat.fill(1000.0)
	welt._vergessen()
	a._labor_reiter = 0
	welt.kamera.position = Vector2(-9, 10) * welt.FELD
	welt.auswahl = fz
	await _warten(12)
	pruefe(a._fenster_knoepfe["bereich3"].visible and a._fenster_knoepfe["bereich2"].visible and a._fenster_knoepfe.has("bereich103") and not a._fenster_knoepfe.has("bereich1"), "Themen im Entwicklungszentrum")
	await _bild("55_forschung")
	welt.auswahl = kn
	await _warten(12)
	await _bild("56_upgrades")
	await _knopf(a._fenster_knoepfe.up5)
	pruefe(kn.up[5] == 2, "Upgrade gekauft")
	await _warten(12)
	await _knopf(a._fenster_knoepfe.up6)
	await _warten(12)
	pruefe(welt.modus.get("anbau", -1) == 6, "Anbau platzieren")
	await _bild("57a_ansetzen")
	await _knopf(a._setz_bauen)
	await _warten(12)
	pruefe(kn.up[6] == 1 and welt.teil_wahl == 6 and welt.auswahl == kn, "Anbau gebaut")
	await _warten(12)
	await _bild("57_gekauft")
	n.tech[Daten.FABRIK + 3] = 5
	n.vorrat.fill(20.0)
	for i in 3:
		await _warten(12)
		await _knopf(a._fenster_knoepfe.ausbau)
	await _warten(12)
	pruefe(n.ziel_stufe(kn) == 4 and kn.folge.size() >= 2, "Ausbau angestellt")
	await _bild("58_reihe")
	welt.auswahl = fz
	await _warten(12)
	await _knopf(a._fenster_knoepfe.bereich3)
	await _warten(12)
	await _knopf(a._fenster_knoepfe.bereich3)
	await _warten(12)
	welt.auswahl = kz.leitungen[0]
	await _warten(12)
	await _knopf(a._fenster_knoepfe.strang)
	await _warten(12)
	pruefe(welt.auswahl == fz, "Leitung fuehrt zum Entwicklungszentrum")
	# Umbauen: erst Platz und Drehung, dann bestaetigen
	n.vorrat.fill(1000.0)
	n.tech[Daten.PLASMAFABRIK + 3] = 1
	welt.auswahl = kz
	await _warten(12)
	await _knopf(a._fenster_knoepfe.aktion)
	await _warten(12)
	welt.gebaeude_bauen(Daten.PLASMAFABRIK)
	await _warten(12)
	pruefe(welt.modus.get("wandelt") == kz and welt.modus.felder.size() > 3 and kz.art == Daten.KNOTEN, "Umbau zeigt erst den Platz")
	var hin: Vector2 = welt.modus.felder.filter(func(f: Vector2) -> bool: return f != welt.modus.ort and f.distance_to(kz.feld) < 3.5 and range(4).all(func(d: int) -> bool: return not n.umbau_plan(kz, Daten.PLASMAFABRIK, f, {"dreh": d}).is_empty()))[-1]
	await _ziehen(welt.modus.ort, hin, "62_umbau")
	var dreh: int = welt.modus.dreh
	await _knopf(a._setz_drehen)
	await _warten(4)
	pruefe(welt.modus.dreh != dreh, "Umbau gedreht")
	dreh = welt.modus.dreh
	await _bild("63_umbau_gedreht")
	await _knopf(a._setz_bauen)
	await _warten(4)
	pruefe(kz.art == Daten.PLASMAFABRIK and kz.feld == hin and kz.dreh == dreh and kz.leitungen.size() == 2 and welt.auswahl == kz, "Umgebaut")
	await _bild("64_umgebaut")
	await _bild("59_plan")
	pruefe(fz.plan.size() >= 1 and n.voraus(3) == 2, "Forschung angestellt")
	welt._vergessen()

	# Karten und Runden
	for karte: int in welt.konto.liste():
		if karte != 0 and karte < 100:
			break
		welt.konto.eintrag(karte, 0).fertig = karte >= 100
	welt.konto.runde = 0
	a.karten_zeigen(0)
	await _warten(6)
	await _bild("41_karten")
	pruefe(a._welten.inhalt.find_child("runde1", true, false).disabled, "Schwer noch zu")
	a._karten_schliessen()
	await _brennen(a)
	welt.netz.kern.stufe = 10
	await _warten(90)
	pruefe(welt.konto.eintrag(0, 0).fertig and a._frage.visible, "Karte geschafft")
	await _bild("43_geschafft")
	for karte: int in welt.konto.liste():
		welt.konto.eintrag(karte, 0).fertig = karte != 6
	welt.konto.aktiv = 6
	welt.konto.eintrag().fertig = true
	a.fertig_zeigen()
	await _warten()
	await _bild("44_runde")
	await _knopf(a._frage_inhalt.get_node("weiter"))
	pruefe(welt.konto.runde == 1 and welt.netz.welche == 100 and welt.netz.schwer == 1, "Zweite Runde beginnt")
	welt.neues_spiel(0, 1, 5)
	welt.kamera.setzen(Vector2.ZERO, 0.17)
	await _warten(4)
	await _bild("12_karte")
	await _welt_spielen(a)


## Die Welt: zum Moos ziehen, Felsen anklicken und darueberstreichen, bestaetigen, abbrechen, neu laden
func _welt_spielen(a: CanvasLayer) -> void:
	welt.neues_spiel(Daten.W_NR, 1, 3)
	await _warten(6)
	var netz: Netz = welt.netz
	pruefe(netz.welt() and welt.konto.runde == 0, "Die Welt beginnt")
	for feld: Vector2 in netz.vorkommen.keys().filter(netz.sichtbar):
		await _ziehen(Vector2.ZERO, feld)
	pruefe(netz.blobs.size() == 3, "Zwei Sammler in der Welt")
	await _bild("70_welt")
	# drei Felsen nebeneinander
	var reihe := Vector2.INF
	for feld: Vector2 in netz.gestein:
		if netz.sichtbar(feld) and netz.gestein.has(feld + Vector2(1, 0)) and netz.sichtbar(feld + Vector2(1, 0)) and netz.gestein.has(feld + Vector2(2, 0)) and netz.sichtbar(feld + Vector2(2, 0)) and absf(feld.y) >= 2.0:
			reihe = feld
			break
	await _klick(_ort(reihe))
	pruefe(welt.modus.get("art") == "graben" and a._setzen.visible, "Graben beginnt")
	await _ziehen(reihe + Vector2(1, 0), reihe + Vector2(2, 0))
	pruefe(welt.modus.zellen.size() == 3, "Darüberstreichen wählt Felsen")
	netz.vorrat[0] = 100.0
	await _warten(10)
	await _bild("71_graben")
	await _knopf(a._setz_bauen)
	await _warten(30)
	pruefe(netz.graben.size() == 1 and netz.grab_plan.size() == 2, "Es wird gegraben")
	await _bild("72_graebt")
	await _klick(_ort(netz.grab_plan[1]))
	pruefe(netz.grab_plan.size() == 1, "Anklicken nimmt einen Felsen zurück")
	netz.schritt(40.0)
	await _warten(10)
	pruefe(netz.freie.size() == 2, "Zwei Felsen sind weg")
	netz.vorrat.fill(290.0)
	for feld: Vector2 in netz.gestein.keys():
		if feld.length() < 7.0:
			netz._fels_weg(feld)
	netz.offen.clear()
	netz._lichten(Vector2.ZERO)
	var zentrum: Netz.Blob = null
	for x in range(-4, 5):
		for y in range(-4, 5):
			if zentrum == null:
				zentrum = netz.bauen(netz.kern, Vector2(x, y), Daten.FORSCHER)
	netz.schritt(30.0)
	netz.vorrat.fill(290.0)
	welt.auswahl = zentrum
	await _warten(10)
	a.thema_zeigen(Daten.GRABEN)
	await _warten(20)
	await _bild("73_entwickeln")
	pruefe(a._fenster_knoepfe["bereich%d" % Daten.GRABEN].visible, "Graben im Entwicklungszentrum")
	welt.auswahl = null
	netz.gestein.keys().filter(func(f: Vector2) -> bool: return f.length() < 20.0 and (absf(f.x) < 2.0 or absf(f.y) < 2.0)).map(netz._fels_weg)
	netz.offen.clear()
	netz._lichten(Vector2.ZERO)
	welt.kamera.setzen(Vector2.ZERO, 0.4)
	await _warten(10)
	await _bild("74_weit")
	welt.netz.kern.stufe = 10
	await _warten(90)
	pruefe(welt.konto.eintrag().fertig and not a._frage.visible, "Kern 10 in der Welt öffnet kein Fenster")
	a.karten_zeigen(0)
	await _warten(6)
	await _bild("75_karten")
	a._karten_schliessen()


func _blob(feld: Vector2, art: int, stufe: int, an: Netz.Blob) -> Netz.Blob:
	var blob: Netz.Blob = welt.netz.neuer_blob(feld, art)
	blob.stufe = stufe
	welt.netz.neue_leitung(an, blob).stufe = 4
	return blob


func _sammler(feld: Vector2, roh: int, stufe: int, an: Netz.Blob) -> Netz.Blob:
	var v := Netz.Vorkommen.new()
	v.feld = feld
	v.art = roh
	v.voll = 900.0
	v.rest = 700.0
	welt.netz.vorkommen[feld] = v
	return _blob(feld, Daten.SAMMLER, stufe, an)


## Im Kern einen Verbrenner und Rohstoffe waehlen
func _brennen(a: CanvasLayer) -> void:
	welt.neues_spiel(0, 0, 5)
	await _warten(6)
	var netz: Netz = welt.netz
	netz.kern.stufe = 5
	netz.tech.fill(1)
	netz.wege()
	for feld: Vector2 in [Vector2(-3, 0), Vector2(0, 3), Vector2(3, 0), Vector2(0, -3), Vector2(2, 2), Vector2(-2, -2), Vector2(-2, 2)]:
		netz.vorrat.fill(1000.0)
		if netz.brenner().size() < 2 and not netz.vorkommen.has(feld):
			netz.bauen(netz.kern, feld, Daten.BRENNER)
	pruefe(netz.brenner().size() == 2, "Zwei Verbrenner")
	welt.auswahl = netz.kern
	await _warten(10)
	await _knopf(a._fenster_knoepfe.ab_wer1)
	await _knopf(a._fenster_knoepfe.ab_roh1)
	await _warten(6)
	pruefe(netz.ab_brenner == netz.brenner()[1] and netz.ab_roh == [1], "Verbrenner und Rohstoff gewählt")
	await _knopf(a._fenster_knoepfe.ab_rest50)
	await _warten(6)
	pruefe(netz.ab_rest == 0.5, "Rest gewählt")
	await _bild("80_brennen")
	welt.auswahl = netz.brenner()[0]
	await _warten(6)
	await _bild("81_brenner")
