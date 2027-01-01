extends Node2D
## Zeichnet das Netz und uebersetzt Maus und Tasten in Bauauftraege.
## Zeichenreihenfolge: Boden (diese Node), Felsen, Nebel, Netz.

const FELD := 64.0
const Konto := preload("res://konto.gd")
const Spieldaten := preload("res://spieldaten.gd")
const EINSTELLUNGEN := "user://einstellungen.cfg"
const HELL := Color("e8f0f5")
const DUNKEL := Color("0e131a")
const ROT := Color("ff5d6c")
const GOLD := Color("ffd65c")
const GRAU := Color("39434d")
const LEER := Color("5b6873")
const BASIS_RADIUS: Array[float] = [28, 15, 10, 15, 16, 14, 16, 13, 16, 14, 15, 23, 18, 15, 13.0, 16.0, 16.0, 18.0, 14.0, 11.0, 20.0, 14.0]
const WACHSTUM: Array[float] = [2.4, 1.3, 1.5, 1.3, 1.3, 1.3, 1.5, 1.3, 1.3, 1.3, 1.3, 1.6, 1.4, 1.3, 1.3, 1.3, 1.3, 1.4, 1.3, 1.4, 0.0, 1.3]

var netz: Netz
var konto := Konto.new()
var spieldaten := Spieldaten.new()
var klang := preload("res://klang.gd").new()
var _konto_uhr := 0.0
var _undo := ""                   ## Stand vor der letzten Aenderung
var _undo_bis := 0
var _kette_fuer := []
var _kette_da := {}
var speichern_an := true          ## Tests schalten das aus
var auswahl: RefCounted = null    ## Blob oder Leitung
var gitter_an := false
var tempo := 1
var pause := false
var titel := true                 ## Titelbild: netz ist dann nur ein Schaustueck
var wartet := false               ## Eine Frage ist offen, das Spiel steht
var spielstand: Netz = null       ## Geladene Partie, wartet hinter dem Titelbild
## Offene Bauauswahl: {von, feld} fuer ein neues Feld oder {blob} zum Umbauen
var tipp_ort := Vector2.ZERO        ## wo die ausgewaehlte Leitung angeklickt wurde
var bauplatz: Dictionary = {}
## Warten auf ein Feld: {art = "portal" oder "schieben", blob, felder}
var modus: Dictionary = {}
var teil_wahl := -1               ## Angeklickter Anbau der Auswahl, sonst -1
var _haelt := false               ## der Griff wird gerade gezogen

var _maus := Vector2.ZERO         ## Mausposition im Fenster
var _quelle: Netz.Blob = null     ## Von hier wird gerade gezogen
var _quelle_feld := 0             ## und von diesem Feld des Gebaeudes
var _gedrueckt := false
var _gezogen := 0.0               ## Weg der Maus seit dem Druecken, in Pixeln
var _uhr := 0.0
var _puls := 0.0
var _puls_blob: Netz.Blob = null
var _gitter := 0.0
var _sichern := 0.0
var _sicht_gezeigt := -1
var _schrift: Font = preload("res://schrift/nunito-latin-800-normal.woff2")
var _felsen := Node2D.new()
var _nebel := Node2D.new()
var _boden := Node2D.new()         ## nur in der Welt: der Boden, soweit man ihn sieht
var _leitungen := Node2D.new()     ## wird nur neu gezeichnet, wenn sich an den Leitungen etwas aendert
var _oben := Node2D.new()
var _straenge := {}               ## Leitung -> [Kennzeichen, Ecken, Punkte, Farben]
var _straenge_uhr := 0.0
var _straenge_gezeigt := 0
var _bild := Rect2()              ## sichtbarer Teil der Karte
var _fern := false                ## weit herausgezoomt: Einzelheiten, die man nicht sieht, fallen weg

@onready var kamera: Camera2D = $Kamera
@onready var anzeige: CanvasLayer = $Anzeige


func _ready() -> void:
	kamera.rand = Daten.RADIUS * FELD
	_boden.show_behind_parent = true
	_boden.draw.connect(_boden_malen)
	for ebene: Node2D in [_boden, _felsen, _nebel, _leitungen, _oben]:
		add_child(ebene)
	_felsen.draw.connect(_felsen_malen)
	_nebel.draw.connect(func() -> void:
		var r := (Daten.RADIUS + 2.0) * FELD
		_nebel.draw_rect(Rect2(-r, -r, 2.0 * r, 2.0 * r), Color.WHITE))
	_leitungen.draw.connect(_leitungen_malen)
	_oben.draw.connect(_netz_malen)
	get_viewport().canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_bilder_herstellen()
	var stoff := ShaderMaterial.new()
	stoff.shader = preload("res://nebel.gdshader")
	stoff.set_shader_parameter("radius", Daten.RADIUS)
	_nebel.material = stoff
	add_child(klang)
	var einstellungen := ConfigFile.new()
	if einstellungen.load(EINSTELLUNGEN) == OK:
		Daten.sprache = einstellungen.get_value("spiel", "sprache", "en")
		klang.art = einstellungen.get_value("spiel", "klang", 0)
		spieldaten.an = einstellungen.get_value("spiel", "daten", true)
	if speichern_an:
		konto.laden()
		spieldaten.laden()
	spielstand = _karte_laden(konto.aktiv, konto.runde)
	_titelbild()
	get_viewport().size_changed.connect(func() -> void:
		if titel:
			_titel_kamera())
	anzeige.sprache_zeigen()


func _bilder_herstellen() -> void:
	await Bilder.herstellen(self)
	_felsen.queue_redraw()


# --- Partie ---------------------------------------------------------------

func los_gehts() -> void:
	if spielstand == null:
		neues_spiel(Daten.L_AB, 0)
		return
	_titel_weg()
	beginnen(spielstand)


## Vor jedem Wechsel: laufende Partie sichern oder das Titelbild wegraeumen
func _titel_weg() -> void:
	if not titel:
		speichern()
	titel = false
	wartet = false
	kamera.aktiv = true


func zum_titel() -> void:
	speichern()
	spielstand = Netz.aus_text(netz.als_text())   # Ein frisches Netz, damit nichts doppelt verbunden ist
	titel = true
	pause = false
	wartet = false
	kamera.aktiv = false
	_vergessen()
	_undo = ""
	_titelbild()
	_boden.queue_redraw()
	_felsen.queue_redraw()
	anzeige.sprache_zeigen()


## Eine Karte von vorn. Die Schwierigkeit kommt aus der Runde.
func neues_spiel(karte: int, runde: int, samen := -1) -> void:
	if karte == Daten.W_NR:
		runde = 0
	_titel_weg()
	konto.aktiv = karte
	konto.runde = runde
	if karte >= Daten.L_AB and karte != Daten.W_NR:
		samen = 1
	beginnen(Netz.new(samen if samen >= 0 else randi() % 1000000, runde, karte))
	speichern()


func _karte_laden(karte: int, runde: int) -> Netz:
	var datei := Konto.spielstand(karte, runde)
	return Netz.aus_text(FileAccess.get_file_as_string(datei)) if speichern_an and FileAccess.file_exists(datei) else null


## Angefangen geht eine Karte weiter, geschafft faengt das Tutorial von vorn an.
func karte_spielen(karte: int, runde: int) -> void:
	if karte == Daten.W_NR:
		runde = 0
	var hier := karte == konto.aktiv and runde == konto.runde
	if hier and not titel:
		return
	var nochmal: bool = karte >= Daten.L_AB and karte != Daten.W_NR and konto.eintrag(karte, runde).fertig and not hier
	var anderes := (spielstand if hier else _karte_laden(karte, runde)) if not nochmal else null
	if anderes == null:
		neues_spiel(karte, runde)
		return
	_titel_weg()
	konto.aktiv = karte
	konto.runde = runde
	beginnen(anderes)
	speichern()


## Einmal je Sekunde: Ziele der ersten Karten, geschaffte Karte, Spieldaten
func _konto_pruefen(delta: float) -> void:
	if speichern_an:
		spieldaten.messen(netz, konto.aktiv, konto.runde, pause, tempo)
	var k := konto.eintrag()
	if not netz.lern.is_empty():
		var vorher: int = netz.lern.i
		if netz.lern_pruefen(delta) == 0:
			return
		klang.geraeusch("ziel")
		if not netz.aufgabe().is_empty() or vorher >= netz.land.aufgaben.size():
			anzeige.melden(Daten.t("Well done!", "Gut gemacht!"), GOLD)
		else:
			_karte_fertig(k)
			anzeige.fertig_zeigen()
		speichern()
	elif netz.kern.stufe >= Daten.MAX and not k.fertig:
		_karte_fertig(k)
		klang.geraeusch("ziel")
		speichern()
		if netz.welt():
			anzeige.melden(Daten.t("%s is done!", "%s ist geschafft!") % Daten.karten_name(konto.aktiv), GOLD, 9.0)
		else:
			anzeige.fertig_zeigen()


func _karte_fertig(k: Dictionary) -> void:
	k.fertig = true
	k.zeit = netz.zeit


# --- Rueckgaengig: Vor jeder Aenderung wird der Stand gemerkt, 10 Sekunden lang kann man zurueck.
# Auch Forschung, Warteschlangen und Richtungen laufen ueber tun(), damit nie mehr als der letzte Schritt verloren geht. ---

func tun(aktion: Callable, ton := "teil") -> Variant:
	var stand := netz.als_text()
	var ergebnis: Variant = aktion.call()
	var ging := ergebnis != null
	if ergebnis is bool:
		ging = ergebnis
	elif ergebnis is String:
		ging = ergebnis == ""
	if ging:
		_undo = stand
		_undo_bis = Time.get_ticks_msec() + 10000
		klang.geraeusch("bau" if ergebnis is Netz.Blob else ton)
	return ergebnis


func undo_geht() -> bool:
	return _undo != "" and Time.get_ticks_msec() < _undo_bis


func undo() -> void:
	var altes := Netz.aus_text(_undo) if undo_geht() else null
	if altes == null:
		return
	beginnen(altes, false)
	klang.geraeusch("zurueck")
	for blob: Netz.Blob in netz.blobs.values():
		blob.radius = _ziel_radius(blob)
	anzeige.melden(Daten.t("Undone", "Rückgängig gemacht"), GOLD)
	speichern()


func beginnen(neues: Netz, neue_ansicht := true) -> void:
	netz = neues
	_undo = ""
	_kette_fuer = []
	_vergessen()
	pause = false
	_sicht_gezeigt = -1
	_felsen.queue_redraw()
	if neue_ansicht:
		kamera.setzen(Vector2.ZERO, 1.0)
	netz.geliefert.connect(_beim_liefern)
	netz.gewachsen.connect(func(blob: Netz.Blob) -> void:
		blob.neu = _uhr
		klang.geraeusch("wachs"))
	netz.gekippt.connect(func(blob: Netz.Blob) -> void:
		if blob.hoehle:
			klang.geraeusch("hoehle")
		if blob.hoehle and not netz.fuellbar(blob):
			anzeige.melden(Daten.t("%s deposit is empty and now a cavern. The core holds +%s", "%s-Vorkommen ist leer und jetzt eine Kaverne. Der Kern fasst +%s")
				% [Daten.roh(blob.roh), Daten.kurz(netz.volumen(blob))], Color("ffd65c"), 5.0))
	netz.entwickelt.connect(anzeige.entwickelt)
	netz.freigelegt.connect(func(neu_da: int, felder: int) -> void:
		klang.geraeusch("ziel" if neu_da > 0 else "ab")
		if neu_da > 0:
			anzeige.melden(Daten.t("%d deposits found", "%d Vorkommen gefunden") % neu_da if neu_da > 1 else Daten.t("Deposit found", "Vorkommen gefunden"), GOLD, 3.0)
		elif felder > 14:
			anzeige.melden(Daten.t("You broke into a cave", "Du bist auf eine Höhle gestoßen"), GOLD, 3.0))
	netz.entwickelt.connect(func(_bereich: int, _stufe: int) -> void: klang.geraeusch("forsch"))


func _beim_liefern(blob: Netz.Blob) -> void:
	_puls = 1.0
	_puls_blob = blob


func _vergessen() -> void:
	auswahl = null
	_quelle = null
	_gedrueckt = false
	bauplatz = {}
	modus = {}


func _notification(was: int) -> void:
	if was == NOTIFICATION_WM_CLOSE_REQUEST:
		beenden()


func speichern() -> void:
	if titel or not speichern_an:
		return
	konto.eintrag().stufe = netz.kern.stufe
	konto.speichern()
	var datei := FileAccess.open(Konto.spielstand(konto.aktiv, konto.runde), FileAccess.WRITE)
	if datei:
		datei.store_string(netz.als_text())


func beenden() -> void:
	speichern()
	if speichern_an and not titel:
		spieldaten.sichern("%d/%d" % [konto.aktiv, konto.runde])
	get_tree().quit()


func daten_wechseln() -> void:
	spieldaten.an = not spieldaten.an
	_einstellungen_speichern()


func sprache_wechseln() -> void:
	Daten.sprache = "en" if Daten.sprache == "de" else "de"
	_einstellungen_speichern()
	anzeige.sprache_zeigen()


func klang_wechseln() -> void:
	klang.art = (klang.art + 1) % 3
	_einstellungen_speichern()
	anzeige.melden(anzeige.klang_text(), GOLD, 1.8)


func _einstellungen_speichern() -> void:
	if speichern_an:
		var einstellungen := ConfigFile.new()
		einstellungen.set_value("spiel", "sprache", Daten.sprache)
		einstellungen.set_value("spiel", "klang", klang.art)
		einstellungen.set_value("spiel", "daten", spieldaten.an)
		einstellungen.save(EINSTELLUNGEN)


func _process(delta: float) -> void:
	_uhr += delta
	if titel or (not pause and not wartet):
		netz.schritt(minf(delta, 0.1) * tempo)
	_konto_uhr += delta
	if _konto_uhr >= 1.0:
		if not titel and not wartet:
			_konto_pruefen(_konto_uhr)
		_konto_uhr = 0.0
	for blob: Netz.Blob in netz.blobs.values():
		blob.radius = lerpf(_radius(blob), _ziel_radius(blob), minf(delta * 6.0, 1.0))
	_puls = maxf(_puls - delta * 3.0, 0.0)
	var gitter_zeigen := gitter_an or _zieht() or not modus.is_empty() or not bauplatz.is_empty()
	_gitter = move_toward(_gitter, 1.0 if gitter_zeigen else 0.0, delta * 5.0)
	if _zieht():
		_am_rand_wandern(delta)
	_sichern += delta
	if _sichern > 10.0:
		_sichern = 0.0
		speichern()
	if _sicht_gezeigt != netz.sicht_version:
		_sicht_gezeigt = netz.sicht_version
		_nebel_setzen()
	_bild = _sichtfeld()
	_fern = kamera.zoom.x < 0.6
	_straenge_uhr -= delta
	if _straenge_uhr <= 0.0:
		_straenge_uhr = 0.1
		_straenge_pruefen()
	queue_redraw()
	_oben.queue_redraw()


## Am Fensterrand wandert die Karte beim Ziehen mit.
func _am_rand_wandern(delta: float) -> void:
	var g := get_viewport_rect().size
	var richtung := Vector2(
		float(_maus.x > g.x - 24.0) - float(_maus.x < 24.0),
		float(_maus.y > g.y - 24.0) - float(_maus.y < 24.0))
	kamera.verschieben(richtung * 420.0 * delta)


func _nebel_setzen() -> void:
	var loecher := PackedVector3Array([Vector3(0, 0, netz.land.sicht)])
	for turm in netz.sicht:
		if loecher.size() < 64:
			loecher.append(Vector3(turm.x, turm.y, netz.sicht[turm]))
	var anzahl := loecher.size()
	loecher.resize(64)
	_nebel.material.set_shader_parameter("loecher", loecher)
	_nebel.material.set_shader_parameter("anzahl", anzahl)
	_nebel.visible = not titel and not netz.welt()
	_boden.queue_redraw()
	if netz.welt():
		_felsen.queue_redraw()


# --- Titelbild ------------------------------------------------------------

func _titelbild() -> void:
	netz = Netz.new(3)
	netz.vorkommen.clear()
	netz.felsen.clear()
	netz.kern.stufe = 9
	netz.geliefert.connect(_beim_liefern)
	var k := netz.kern
	var fabrik := _schau(Vector2(-3, 2), Daten.FABRIK, 7, k)
	var weiche := _schau(Vector2(-3, -2), Daten.WEICHE, 6, k)
	var presse := _schau(Vector2(3, -2), Daten.PRESSE, 7, k)
	var lager := _schau(Vector2(3, 2), Daten.KNOTEN, 6, k)
	_schau(Vector2(-6, 1), Daten.SAMMLER, 8, fabrik, Daten.MOOS)
	_schau(Vector2(-5.6, 3.3), Daten.SAMMLER, 6, fabrik, Daten.KRISTALL)
	_schau(Vector2(-5.8, -2.6), Daten.SAMMLER, 9, weiche, Daten.AETHER)
	_schau(Vector2(5.8, -2.8), Daten.SAMMLER, 7, presse, Daten.GLUT)
	_schau(Vector2(6.2, -0.6), Daten.SAMMLER, 10, presse, Daten.KRISTALL)
	_schau(Vector2(5.9, 2.9), Daten.SAMMLER, 8, lager, Daten.AETHER)
	netz.entfalten()
	fabrik.dreh = 2
	netz._raster = {}
	netz.tech[2] = 6
	netz.tech[3] = 6
	netz.wege()
	netz.schritt(25.0)
	_titel_kamera()


func _schau(feld: Vector2, art: int, stufe: int, an: Netz.Blob, roh := 0) -> Netz.Blob:
	if art == Daten.SAMMLER:
		var v := Netz.Vorkommen.new()
		v.feld = feld
		v.art = roh
		v.voll = 1e9
		v.rest = 1e9
		netz.vorkommen[feld] = v
	var blob := netz.neuer_blob(feld, art)
	blob.stufe = mini(stufe, Daten.max_stufe(art))
	netz.neue_leitung(an, blob)
	return blob


func _titel_kamera() -> void:
	var g := get_viewport_rect().size
	kamera.setzen(Vector2(0, -40), minf(g.x / (15.0 * FELD), g.y / (9.4 * FELD)))


# --- Eingabe --------------------------------------------------------------

func _zieht() -> bool:
	return _quelle != null and _gezogen > 8.0


func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_maus = event.position
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_F, KEY_F11] \
			and not event.is_command_or_control_pressed():
		var fenster := get_window()
		fenster.mode = Window.MODE_WINDOWED if fenster.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN


## Mausposition in Feldern
func _maus_feld() -> Vector2:
	return get_canvas_transform().affine_inverse() * _maus / FELD


func _ziel_feld() -> Vector2:
	var ort := _maus_feld()
	var ziel := Netz.runden(ort)
	if netz.feld_blob(ziel):
		return ziel
	# Vorkommen und Blobs ziehen die Maus leicht an.
	var bester := 0.8
	var felder: Array = netz.vorkommen.keys()
	for blob: Netz.Blob in netz.blobs.values():
		if blob != _quelle:
			felder.append_array(netz.zellen(blob))
	for feld: Vector2 in felder:
		var d := feld.distance_to(ort)
		if d < bester and feld != _quelle.feld and netz.sichtbar(feld):
			bester = d
			ziel = feld
	return ziel


func _blob_unter_maus() -> Netz.Blob:
	var ort := _maus_feld() * FELD
	var bester: Netz.Blob = null
	var kleinste := INF
	for blob: Netz.Blob in netz.blobs.values():
		var d := INF
		var drauf := false          # Grosse Gebaeude zaehlen auf ihrer ganzen Flaeche
		for z in netz.zellen(blob):
			d = minf(d, ort.distance_to(z * FELD))
			var ab := (ort - z * FELD).abs()
			drauf = drauf or (netz.gross(blob) and maxf(ab.x, ab.y) <= FELD / 2.0)
		if (drauf or d < maxf(_aussen(blob) + 4.0, 16.0 / kamera.zoom.x)) and d < kleinste:
			kleinste = d
			bester = blob
	return bester


func vorkommen_unter_maus() -> String:
	var ort := _maus_feld()
	var feld := ort.round() + Vector2.ZERO
	if ort.distance_to(feld) * FELD > 30.0 or not netz.vorkommen.has(feld) or not netz.sichtbar(feld) or netz.feld_blob(feld):
		return ""
	return Daten.roh(netz.vorkommen[feld].art)


func _naechstes_feld(felder: Array[Vector2]) -> int:
	var ort := _maus_feld()
	var beste := 0
	for i in felder.size():
		if felder[i].distance_to(ort) < felder[beste].distance_to(ort):
			beste = i
	return beste


## Klick: Wer in der Luecke zwischen zwei Blobs genau auf die Leitung zeigt, meint die Leitung
func _klick_ziel(blob: Netz.Blob) -> RefCounted:
	var leitung := _leitung_unter_maus()
	if blob == null or leitung == null:
		return blob if blob else leitung
	if Netz.punkt_abstand(_maus_feld(), leitung.pa, leitung.pb) * FELD >= 12.0:
		return blob
	for b: Netz.Blob in [leitung.a, leitung.b, blob]:
		for z in netz.zellen(b):
			if _maus_feld().distance_to(z) * FELD <= _radius(b):
				return blob
	return leitung


func _leitung_unter_maus() -> Netz.Leitung:
	var ort := _maus_feld()
	var beste: Netz.Leitung = null
	var kleinste := 14.0 / kamera.zoom.x / FELD
	for leitung in netz.leitungen:
		var d := Netz.punkt_abstand(ort, leitung.pa, leitung.pb)
		if not leitung.portal and d < kleinste:
			kleinste = d
			beste = leitung
	return beste


func _unhandled_input(event: InputEvent) -> void:
	if titel or wartet:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			bauplatz = {}
			_gedrueckt = true
			_gezogen = 0.0
			_quelle = _blob_unter_maus() if modus.is_empty() else null
			_quelle_feld = _naechstes_feld(netz.zellen(_quelle)) if _quelle else 0
			_haelt = not modus.is_empty() and _griff_unter_maus()
		elif _gedrueckt:
			_loslassen()
	elif event is InputEventMouseMotion and _gedrueckt:
		_gezogen += event.relative.length()
		if _haelt and not modus.is_empty():
			if _gezogen > 5.0:
				_griff_ziehen()
		elif _quelle == null and _gezogen > 5.0:
			kamera.verschieben(-event.relative)
	elif event is InputEventKey and event.pressed and not event.echo \
			and not event.is_command_or_control_pressed():
		_taste(event.keycode)


func _taste(taste: Key) -> void:
	match taste:
		KEY_G: gitter_an = not gitter_an
		KEY_Z: undo()
		KEY_N: klang_wechseln()
		KEY_U: ausbauen()
		KEY_X, KEY_DELETE, KEY_BACKSPACE: abreissen()
		KEY_M: schieben_starten()
		KEY_R:
			if auswahl is Netz.Blob and netz.drehbar(auswahl):
				drehen()
		KEY_SPACE: pause = not pause
		KEY_1: tempo = 1
		KEY_2: tempo = 2
		KEY_3: tempo = 3


func _loslassen() -> void:
	_gedrueckt = false
	var quelle := _quelle
	var gezogen := _zieht()
	var feld := _ziel_feld() if quelle else Vector2.ZERO
	_quelle = null
	if modus.get("art") == "graben":
		return
	if modus.get("art") == "setzen":
		if modus.has("zug"):
			anzeige.melden(Daten.t("No room there", "Dort ist kein Platz"))
		modus.erase("zug")
	elif gezogen:
		if netz.feld_blob(feld) != quelle:
			_ziehen(quelle, feld)
	elif quelle:
		auswahl = _klick_ziel(quelle)
		teil_wahl = _teil_unter_maus(auswahl) if auswahl is Netz.Blob else -1
		tipp_ort = _maus_feld()
		anzeige.freistellen()
	elif _gezogen <= 5.0:
		auswahl = _leitung_unter_maus()
		tipp_ort = _maus_feld()
		if auswahl == null and _fels_bei(tipp_ort) != Vector2.INF:
			_grab_start(_fels_bei(tipp_ort))


## Was das Loslassen gerade bewirken wuerde: Leitung, automatische Weiche oder Kette aus Knoten. Bleibt, bis sich Ziel oder Netz aendern.
func _zug_ergebnis(quelle: Netz.Blob, vi: int, feld: Vector2) -> Dictionary:
	var l := _leitung_unter_maus()
	var ort := (_maus_feld() * 4.0).round() / 4.0
	var stand := [quelle.feld, vi, feld, l, ort if l else Vector2.ZERO, netz.blobs.size(), netz.leitungen.size(), netz.tech[3], Daten.sprache]
	if stand != _kette_fuer:
		_kette_fuer = stand
		var p := netz.zug_plan(quelle, vi, feld, l, ort)
		if not p.has("abzweig") and p.fehler != "" and not p.geht and p.f >= 1 and p.f <= 4:
			var k := netz.kette(quelle, vi, feld)
			if not k.is_empty():
				p.merge({"kt": k, "preis": k.preis, "ziel": k.ziel, "geht": true}, true)
		_kette_da = p
	var jetzt := _kette_da.duplicate()
	if jetzt.geht:
		jetzt.fehler = "" if netz.bezahlbar(jetzt.preis) else netz.mangel(jetzt.preis)
	return jetzt


func _ziehen(quelle: Netz.Blob, feld: Vector2) -> void:
	var o := {"vi": _quelle_feld}
	var p := _zug_ergebnis(quelle, _quelle_feld, feld)
	auswahl = null
	if p.fehler != "":
		anzeige.melden(p.fehler)
	elif p.has("abzweig"):
		var neu: Netz.Blob = tun(func() -> Netz.Blob: return netz.abzweigen(p))
		if neu and p.frei and p.kette.is_empty():
			bauplatz = {"von": neu, "vi": 0, "feld": p.feld}
			anzeige.freistellen()
	elif p.has("kt"):
		tun(func() -> Netz.Blob: return netz.bau_kette(quelle, o.vi, p.kt))
	elif p.ziel or netz.vorkommen.has(feld):
		tun(func() -> Netz.Blob: return netz.bauen(quelle, feld, Daten.KNOTEN, o))
	else:
		bauplatz = {"von": quelle, "vi": _quelle_feld, "feld": feld}
		anzeige.freistellen()


## Ein Gebaeude aus der Bauauswahl
func gebaeude_bauen(art: int) -> void:
	if bauplatz.is_empty():
		return
	var ort := setz_ort(bauplatz, art)
	if ort == Vector2.INF:
		anzeige.melden(netz.zu_eng(art))
	else:
		_setzen_starten(art, ort)


# --- Gebaeude mit Form: erst zeigen, dann bauen ---

## Der Plan aus Netz fuer das gezeigte Gebaeude, leer = geht so nicht
func setz_pruefen(o := {"start": modus.dreh}) -> Dictionary:
	if modus.has("anbau"):
		return {"dreh": 0}
	if modus.has("schiebt"):
		if modus.ort == modus.schiebt.feld:
			return {"dreh": modus.schiebt.dreh, "neu": []}
		var plan := netz.schiebe_plan(modus.schiebt, modus.ort)
		return plan if plan.has("neu") else {}
	if modus.wandelt:
		return netz.umbau_plan(modus.wandelt, modus.bau, modus.ort, o)
	if modus.leitung:
		return netz.einsatz_plan(modus.leitung, modus.ort, modus.bau, o)
	o.vi = modus.vi
	var p := netz.pruefen(modus.von, modus.ort, modus.bau, o)
	return p if p.geht else {}


func _frei_fuer(platz: Dictionary, feld: Vector2, art: int) -> bool:
	return netz.feld_blob(feld) == null and not netz.vorkommen.has(feld) and netz.pruefen(platz.von, feld, art, {"vi": platz.vi}).geht


## Das naechste Feld zum Bauplatz, an dem das Gebaeude stehen kann, sonst Vector2.INF
func setz_ort(platz: Dictionary, art: int) -> Vector2:
	if platz.has("blob"):
		return _naechster_ort(_umbau_felder(platz.blob, art, 2), platz.blob.feld)
	var mitte: Vector2 = platz.stelle if platz.has("leitung") else platz.feld
	var felder: Array[Vector2] = []
	if platz.has("leitung"):
		felder = netz.einsatzfelder(platz.leitung, art)
	else:
		for x in range(-2, 3):
			for y in range(-2, 3):
				felder.append(mitte + Vector2(x, y))
	var bestes := Vector2.INF
	for feld in felder:
		if feld.distance_to(mitte) < bestes.distance_to(mitte) and (platz.has("leitung") or _frei_fuer(platz, feld, art)):
			bestes = feld
	return bestes


func _naechster_ort(felder: Array[Vector2], mitte: Vector2) -> Vector2:
	var bestes := Vector2.INF
	for feld in felder:
		if feld.distance_to(mitte) < bestes.distance_to(mitte):
			bestes = feld
	return bestes


func _umbau_felder(blob: Netz.Blob, art: int, w: int) -> Array[Vector2]:
	var felder: Array[Vector2] = []
	for x in range(-w, w + 1):
		for y in range(-w, w + 1):
			if not netz.umbau_plan(blob, art, blob.feld + Vector2(x, y)).is_empty():
				felder.append(blob.feld + Vector2(x, y))
	return felder


func _setzen_starten(art: int, ort: Vector2) -> void:
	var platz := bauplatz
	var felder: Array[Vector2] = []
	if platz.has("blob"):
		felder = _umbau_felder(platz.blob, art, ceili(netz.grund_weite()))
	elif platz.has("leitung"):
		felder = netz.einsatzfelder(platz.leitung, art)
	else:
		var mitte := netz.punkt(platz.von, platz.vi)
		var w := ceili(maxf(netz.weite(platz.von), netz.grund_weite())) + 1
		for x in range(-w, w + 1):
			for y in range(-w, w + 1):
				if _frei_fuer(platz, mitte + Vector2(x, y), art):
					felder.append(mitte + Vector2(x, y))
	modus = {"art": "setzen", "bau": art, "von": platz.get("von"), "vi": platz.get("vi", 0), "leitung": platz.get("leitung"), "wandelt": platz.get("blob"), "ort": ort, "dreh": 0, "felder": felder}
	modus.dreh = setz_pruefen().dreh
	bauplatz = {}
	auswahl = null


func setzen_drehen() -> void:
	for i in range(1, 4):
		var d: int = (modus.dreh + i) % 4
		if Netz.dreht(modus.bau) and not setz_pruefen({"dreh": d}).is_empty() \
				and Netz.muster(Netz.felder_von(modus.bau, Vector2.ZERO, d)) != Netz.muster(Netz.felder_von(modus.bau, Vector2.ZERO, modus.dreh)):
			modus.dreh = d
			return
	anzeige.melden(Daten.t("No room to turn it", "Zum Drehen ist kein Platz"))


func setz_preis() -> Array[float]:
	if modus.has("anbau"):
		return netz.up_preis(modus.blob, modus.anbau, 0)
	if modus.has("schiebt"):
		return Daten.leer() if modus.ort == modus.schiebt.feld else netz.schiebe_preis(modus.schiebt)
	if modus.leitung or modus.wandelt:
		return netz.art_preis(modus.bau)
	return netz.pruefen(modus.von, modus.ort, modus.bau, {"vi": modus.vi, "start": modus.dreh}).preis


func anbau_starten(blob: Netz.Blob, u: int) -> void:
	var felder := netz.anbau_felder(blob, u)
	if felder.is_empty():
		anzeige.melden(Daten.t("No free cell next to this building", "Neben diesem Gebäude ist kein Feld frei"))
		return
	var ort := felder[0]
	for feld in felder:
		if feld.x == blob.feld.x or feld.y == blob.feld.y:
			ort = feld
			break
	modus = {"art": "setzen", "bau": -1, "anbau": u, "blob": blob, "ort": ort, "dreh": 0, "felder": felder}
	bauplatz = {}
	auswahl = null


func _anbau_fertig() -> void:
	var blob: Netz.Blob = modus.blob
	var u: int = modus.anbau
	var ort: Vector2 = modus.ort
	var preis := setz_preis()
	var fehler := netz.anbau_fehler(blob, u, ort) if netz.blobs.get(blob.feld) == blob else Daten.t("Not possible", "Geht nicht")
	if fehler == "" and not netz.bezahlbar(preis):
		fehler = netz.mangel(preis)
	if fehler != "":
		anzeige.melden(fehler)
		return
	tun(func() -> bool: return netz.anbauen(blob, u, ort), "bau")
	modus = {}
	auswahl = blob
	teil_wahl = u
	anzeige.freistellen()


func setzen_fertig() -> void:
	if modus.get("art") == "graben":
		grab_fertig()
		return
	if modus.has("anbau"):
		_anbau_fertig()
		return
	if modus.has("schiebt"):
		var blob: Netz.Blob = modus.schiebt
		var ort: Vector2 = modus.ort
		if netz.blobs.get(blob.feld) == blob and ort != blob.feld:
			var grund: String = tun(func() -> String: return netz.verschieben(blob, ort))
			if grund != "":
				anzeige.melden(grund)
				return
		modus = {}
		auswahl = blob
		anzeige.freistellen()
		return
	var o := {"vi": modus.vi, "start": modus.dreh}
	var preis := setz_preis()
	var fehler := "" if netz.bezahlbar(preis) else netz.mangel(preis)
	if modus.wandelt:
		var knoten: Netz.Blob = modus.wandelt
		if netz.blobs.get(knoten.feld) != knoten:
			modus = {}
			return
		if fehler != "" or not tun(func() -> bool: return netz.umbauen(knoten, modus.bau, modus.ort, o), "bau"):
			anzeige.melden(fehler if fehler != "" else Daten.t("Not possible", "Geht nicht"))
			return
		modus = {}
		auswahl = knoten
		anzeige.freistellen()
		return
	if fehler == "" and modus.leitung == null:
		fehler = netz.pruefen(modus.von, modus.ort, modus.bau, o).fehler
	var neu: Netz.Blob = null
	if fehler == "":
		neu = tun(func() -> Netz.Blob: return netz.einsetzen(modus.leitung, modus.ort, modus.bau, o) if modus.leitung else netz.bauen(modus.von, modus.ort, modus.bau, o))
	if neu == null:
		anzeige.melden(fehler if fehler != "" else Daten.t("Not possible", "Geht nicht"))
		return
	auswahl = null if modus.bau == Daten.KNOTEN and modus.leitung == null else neu
	modus = {}
	anzeige.freistellen()


func _setzen_malen() -> void:
	var platz_da := not modus.has("zug")
	var ort: Vector2 = modus.get("zug", modus.ort)
	if modus.has("anbau"):
		var rand := HELL if platz_da else ROT
		_oben.draw_dashed_line(_naechstes_grund(modus.blob, ort) * FELD, ort * FELD, rand, 4.0, 10.0, true, true)
		_viereck(ort * FELD, FELD * 0.3 + 5.0 + 1.5 * sin(_uhr * 4.0), rand)
		_anbau_malen(modus.anbau, ort * FELD, FELD * 0.3, Daten.ANBAU[modus.anbau][0], 0)
		return
	var z := _setz_felder(ort)
	var h := FELD * 0.3
	var farbe: Color = Daten.BAU[modus.bau].farbe
	var plan := setz_pruefen() if platz_da else {}
	if modus.has("schiebt") or modus.wandelt:
		var wer: Netz.Blob = modus.get("schiebt", modus.get("wandelt"))
		for paar: Array in plan.get("neu", []):
			_oben.draw_dashed_line(paar[0].ende(paar[0].anderer(wer)) * FELD, z[paar[1]] * FELD, HELL, 4.0, 10.0, true, true)
	elif not plan.is_empty():
		var paare := [[modus.leitung.pa, plan.ia], [modus.leitung.pb, plan.ib]] if modus.leitung else [[netz.punkt(modus.von, modus.vi), plan.zi]]
		for paar: Array in paare:
			_oben.draw_dashed_line(paar[0] * FELD, z[paar[1]] * FELD, HELL, 4.0, 10.0, true, true)
	Formen.form(_oben, z, FELD, h + 5.0 + 1.5 * sin(_uhr * 4.0), HELL if platz_da else ROT)
	Formen.form(_oben, z, FELD, h, farbe.lerp(Color.BLACK, 0.35))
	Formen.form(_oben, z, FELD, h * 0.84, farbe.lerp(DUNKEL, 0.25))
	Formen.symbol(_oben, modus.bau, ort * FELD, h, farbe.lerp(Color.BLACK, 0.62))


## Einsetzen: erst das Teil waehlen, dann an der Leitung entlang ziehen
func einsetzen_waehlen() -> void:
	bauplatz = {"leitung": auswahl, "stelle": netz.einsatzfeld(auswahl, tipp_ort)}
	auswahl = null
	anzeige.freistellen()


func umbau_waehlen() -> void:
	bauplatz = {"blob": auswahl}
	auswahl = null


func drehen() -> void:
	var fehler: String = tun(func() -> String: return netz.drehen(auswahl))
	if fehler != "":
		anzeige.melden(fehler)


func schieben_starten() -> void:
	if not auswahl is Netz.Blob or auswahl.art == Daten.KERN or auswahl.art == Daten.SAMMLER:
		return
	var felder: Array[Vector2] = []
	for x in range(-14, 15):
		for y in range(-14, 15):
			var feld: Vector2 = auswahl.feld + Vector2(x, y)
			if netz.schiebe_fehler(auswahl, feld) == "":
				felder.append(feld)
	if felder.is_empty():
		anzeige.melden(Daten.t("No free cell within reach of its lines", "Kein freies Feld in Reichweite der Leitungen"))
		return
	felder.push_front(auswahl.feld)
	modus = {"art": "setzen", "schiebt": auswahl, "bau": auswahl.art, "ort": auswahl.feld, "dreh": auswahl.dreh, "felder": felder}
	auswahl = null


# --- Graben: Felsen anklicken oder darueberstreichen, dann bestaetigen ------

## Sichtbarer Fels unter der Maus, sonst Vector2.INF
func _fels_bei(ort: Vector2) -> Vector2:
	var feld := Netz.runden(ort)
	return feld if netz.welt() and netz.gestein.has(feld) and netz.sichtbar(feld) else Vector2.INF


func _grab_merken(feld: Vector2, an: bool) -> void:
	if not an:
		modus.zellen.erase(feld)
		return
	if modus.zellen.has(feld) or netz.wird_gegraben(feld):
		return
	var grund := netz.grab_fehler(feld)
	if grund == "":
		modus.zellen[feld] = true
	elif grund != "-" and modus.get("fehler") != grund:
		modus.fehler = grund
		anzeige.melden(grund, anzeige.ROT, 4.0)


func _grab_start(feld: Vector2) -> void:
	if netz.wird_gegraben(feld):
		tun(func() -> bool: return netz.grab_weg(feld))
		anzeige.melden(Daten.t("No longer being dug", "Wird nicht mehr gegraben"), GOLD, 1.8)
		return
	modus = {"art": "graben", "zellen": {}}
	auswahl = null
	_grab_merken(feld, true)
	if modus.zellen.is_empty():
		modus = {}


func grab_fertig() -> void:
	var felder: Array = modus.zellen.keys()
	felder.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.length_squared() < b.length_squared())
	modus = {}
	tun(func() -> bool: return netz.grabe(felder))


func _griff_unter_maus() -> bool:
	if modus.art == "graben":
		var feld := _fels_bei(_maus_feld())
		if feld == Vector2.INF:
			return false
		modus.an = not modus.zellen.has(feld)
		modus.zuletzt = _maus_feld()
		_grab_merken(feld, modus.an)
		return true
	modus.fass = modus.ort - _maus_feld()   # Irgendein Feld anfassen, der Abstand zum Anker bleibt
	var z := _setz_felder(modus.ort)
	return z[_naechstes_feld(z)].distance_to(_maus_feld()) < maxf(0.6, 22.0 / FELD / kamera.zoom.x)


func _griff_ziehen() -> void:
	if modus.art == "graben":
		var ziel := _maus_feld()
		var teile := maxi(1, ceili(ziel.distance_to(modus.zuletzt) / 0.4))
		for i in range(1, teile + 1):
			var feld := _fels_bei(modus.zuletzt.lerp(ziel, float(i) / teile))
			if feld != Vector2.INF:
				_grab_merken(feld, modus.an)
		modus.zuletzt = ziel
		return
	var ort: Vector2 = _maus_feld() + modus.fass
	var naechstes := Vector2.INF
	for feld: Vector2 in modus.felder:
		if feld.distance_to(ort) < minf(0.9, naechstes.distance_to(ort)):
			naechstes = feld
	if naechstes == Vector2.INF:
		modus.zug = ort
		return
	modus.erase("zug")
	if naechstes != modus.ort:
		modus.ort = naechstes
		modus.dreh = setz_pruefen().get("dreh", modus.dreh)


func _setz_felder(ort: Vector2) -> Array[Vector2]:
	return Netz.alle_felder(modus.schiebt, ort, modus.dreh) if modus.has("schiebt") else Netz.felder_von(modus.bau, ort, modus.dreh)


## Waehlt einen Blob oder eine Leitung aus und faehrt die Karte dorthin
func hin_zu(ding: RefCounted) -> void:
	teil_wahl = -1
	bauplatz = {}
	modus = {}
	auswahl = ding
	anzeige.hinfahren(mitte_von(ding) * FELD)


func mitte_von(ding: RefCounted) -> Vector2:
	return (ding.pa + ding.pb) / 2.0 if ding is Netz.Leitung else ding.feld


## Springt zu einem Entwicklungszentrum und dort zum gesuchten Thema.
func forschen(i: int) -> void:
	var zentren := netz.zentren(Daten.ort(i))
	if zentren.is_empty():
		var name_text: Array = Daten.BAU[Daten.ort(i)].name
		anzeige.melden(Daten.t("Build a %s first" % name_text[0].to_lower(), "Bau zuerst ein %s" % name_text[1]))
		return
	var ziel: Netz.Blob = zentren[0]
	for zentrum in zentren:
		if zentrum.projekt.is_empty():
			ziel = zentrum
			break
	var angebot := netz.angebot(i, ziel)
	if not angebot.is_empty() and angebot.ab > netz.kern.stufe:
		anzeige.melden(Daten.t("Needs core level %d", "Braucht Kern-Stufe %d") % angebot.ab)
	bauplatz = {}
	auswahl = ziel
	anzeige.thema_zeigen(i)
	anzeige.freistellen()


func ausbauen() -> void:
	if auswahl == null:
		return
	if (auswahl is Netz.Leitung and auswahl.k != Daten.L_SCHUB) or (auswahl is Netz.Blob and Daten.nur_verbindung(auswahl.art)):
		forschen(3)   # Alle Leitungen zusammen, im Entwicklungszentrum
		return
	var stufe := netz.ziel_stufe(auswahl)
	if stufe >= netz.hoechste_stufe(auswahl) or netz.preis_ab(auswahl, stufe).is_empty():
		anzeige.melden(Daten.t("Highest level reached", "Höchste Stufe erreicht"))
	elif netz.spez_fehlt(auswahl):
		anzeige.melden(Daten.t("Choose a specialisation first", "Wähle erst eine Spezialisierung"))
	elif not netz.entwickelt_ab(auswahl, stufe):
		forschen(netz.bereich(auswahl))
	elif not tun(func() -> bool: return netz.einreihen(auswahl)):
		anzeige.melden(Daten.t("The queue is full", "Die Warteschlange ist voll"))


var _abriss_fuer: RefCounted = null
var _abriss_bis := 0
var _rueck_fuer: RefCounted = null
var _rueck_bis := 0


func rueck_frage(ding: RefCounted) -> bool:
	return _rueck_fuer == ding and Time.get_ticks_msec() < _rueck_bis


## Kostet und braucht deshalb auch einen zweiten Druck.
func zurueckstufen() -> void:
	var fehler := netz.rueck_fehler(auswahl)
	if fehler != "":
		anzeige.melden(fehler)
	elif not rueck_frage(auswahl):
		_rueck_fuer = auswahl
		_rueck_bis = Time.get_ticks_msec() + 4000
	else:
		_rueck_fuer = null
		tun(func() -> String: return netz.zurueckstufen(auswahl), "ab")


func abriss_frage(ding: RefCounted) -> bool:
	return _abriss_fuer == ding and Time.get_ticks_msec() < _abriss_bis


func _teil_unter_maus(blob: Netz.Blob) -> int:
	for u in blob.teile.size():
		if blob.teile[u] != null:
			var ab := (_maus_feld() - Netz.teil_feld(blob, u, blob.feld, blob.dreh)).abs()
			if maxf(ab.x, ab.y) <= 0.5:
				return u
	return -1


## Ist gerade ein Anbau der Auswahl gemeint?
func teil_dran() -> bool:
	return teil_wahl >= 0 and auswahl is Netz.Blob and auswahl.teile[teil_wahl] != null


## Braucht einen zweiten Druck innerhalb von 4 Sekunden, denn es gibt nichts zurueck.
func abreissen() -> void:
	if auswahl and auswahl != netz.kern:
		if not abriss_frage(auswahl):
			_abriss_fuer = auswahl
			_abriss_bis = Time.get_ticks_msec() + 4000
			return
		_abriss_fuer = null
		if teil_dran():
			var fehler: String = tun(func() -> String: return netz.anbau_weg(auswahl, teil_wahl), "ab")
			if fehler != "":
				anzeige.melden(fehler)
			else:
				teil_wahl = -1
			return
		tun(func() -> bool:
			netz.abreissen(auswahl)
			return true, "ab")
		auswahl = null


# --- Boden ----------------------------------------------------------------

func _ziel_radius(blob: Netz.Blob) -> float:
	if netz.gross(blob):
		return FELD * (0.28 + 0.016 * blob.stufe)
	return BASIS_RADIUS[blob.art] + (blob.stufe - 1) * WACHSTUM[blob.art]


func _radius(blob: Netz.Blob) -> float:
	return blob.radius if blob.radius > 0.0 else _ziel_radius(blob)


## Radius samt Knospen und Zacken
func _aussen(blob: Netz.Blob) -> float:
	if netz.gross(blob):
		return _radius(blob) * 1.06
	return _radius(blob) * (1.28 if blob.stufe >= 3 else 1.0)


func _sichtfeld() -> Rect2:
	var g := get_viewport_rect().size / kamera.zoom.x
	return Rect2(kamera.position - g / 2.0, g).grow(80.0)


func _draw() -> void:
	if not titel:
		var radius := Daten.RADIUS * FELD
		draw_arc(Vector2.ZERO, radius + FELD * 0.6, 0, TAU, 160, Color(HELL, 0.1), 2.0, true)
		if _gitter > 0.0:
			var farbe := Color(HELL, 0.09 * _gitter)
			for i in range(-int(Daten.RADIUS), int(Daten.RADIUS) + 1):
				var halb := sqrt(maxf(radius * radius - pow(i * FELD, 2.0), 0.0))
				draw_line(Vector2(i * FELD, -halb), Vector2(i * FELD, halb), farbe, 1.2 / kamera.zoom.x)
				draw_line(Vector2(-halb, i * FELD), Vector2(halb, i * FELD), farbe, 1.2 / kamera.zoom.x)
	for v: Netz.Vorkommen in netz.vorkommen.values():
		if _bild.has_point(v.feld * FELD) and (titel or not netz.welt() or netz.sichtbar(v.feld)):
			_vorkommen_malen(v)


func _vorkommen_malen(v: Netz.Vorkommen) -> void:
	var ort := v.feld * FELD
	var farbe := Daten.FARBEN[v.art] if v.rest > 0.0 else LEER
	var belegt := netz.blobs.has(v.feld)
	var dreh := v.feld.x * 7.0 + v.feld.y * 13.0
	for r: float in ([46.0, 40.0, 34.0, 25.0] if v.reich else [34.0, 25.0]):
		Formen.kreis(self, ort, r, Color(farbe, 0.09))
	for i in 6:
		if i > 0 and i >= ceilf(6.0 * v.rest / v.voll):
			break   # Weniger Brocken = weniger Vorrat
		var weit := 25.0 if belegt else 10.0 + (i % 3) * 6.0
		var stelle := ort + Vector2.from_angle(dreh + i * TAU / 6.0) * weit
		var glanz := (0.6 + 0.25 * sin(_uhr * 1.5 + i * 2.0 + dreh)) * (0.5 if belegt else 1.0)
		Formen.rohstoff(self, v.art, stelle, (3.5 + i % 3) * (1.4 if v.reich else 1.0), Color(farbe, glanz))


## Der Boden der Welt: hell, was vom Kern aus frei liegt und was ein Spaehturm zeigt, alles andere bleibt dunkel.
func _boden_malen() -> void:
	if titel or not netz.welt():
		return
	_boden.draw_circle(Vector2.ZERO, (Daten.RADIUS + 400.0) * FELD, Color("0a0d12"))
	for stufe: Array in [[0.95, Color("121821")], [0.78, Color("1b232d")]]:
		for turm in netz.sicht:
			_boden.draw_circle(turm * FELD, (netz.sicht[turm] + stufe[0] - 0.3) * FELD, stufe[1], true, -1.0, true)
		for feld in netz.hell:
			Formen.kreis(_boden, feld * FELD, stufe[0] * FELD, stufe[1])


## Gestein der Welt: nur was man sieht. Farbige Splitter verraten, welches Vorkommen dahinter liegt.
func _gestein_malen() -> void:
	var tief := netz.vorkommen.values().filter(func(v: Netz.Vorkommen) -> bool: return not netz.sichtbar(v.feld))
	for feld in netz.gestein:
		if not netz.sichtbar(feld):
			continue
		var haerte := netz.gestein[feld]
		var v := posmod(int(feld.x) * 31 + int(feld.y) * 17, 4)
		var ort := feld * FELD
		var h := FELD / 2.0 + 1.5
		var z := func(i: int) -> float: return sin(v * 7.1 + i * 3.7) * 4.0
		var rand := PackedVector2Array([Vector2(-h + z.call(1), -h + 6), Vector2(-h + 8, -h + z.call(2) * 0.4), Vector2(h - 7, -h + z.call(3) * 0.4), Vector2(h, -h + 8 + z.call(4)),
			Vector2(h + z.call(5) * 0.3, h - 8), Vector2(h - 9, h), Vector2(-h + 6, h + z.call(6) * 0.3), Vector2(-h, h - 7)])
		var farben: Array = Daten.GESTEIN[haerte].farben
		_felsen.draw_colored_polygon(Transform2D(0.0, ort) * rand, farben[0].lerp(Color.BLACK, 0.3))
		_felsen.draw_colored_polygon(Transform2D(0.0, Vector2(0.9, 0.9), 0.0, ort - Vector2(0, 1)) * rand, farben[0])
		_felsen.draw_colored_polygon(PackedVector2Array([ort + Vector2(-h * 0.72, -h * 0.62), ort + Vector2(h * (0.1 + v * 0.12), -h * 0.72), ort + Vector2(h * (-0.1 + v * 0.1), -h * 0.12), ort + Vector2(-h * 0.5, h * (0.05 + v * 0.07))]), Color(farben[1], 0.8))
		_felsen.draw_colored_polygon(PackedVector2Array([ort + Vector2(h * 0.2, h * 0.1), ort + Vector2(h * 0.7, h * (-0.1 + v * 0.06)), ort + Vector2(h * 0.55, h * 0.6)]), Color(farben[1], 0.35))
		if haerte == 4:
			_felsen.draw_polyline(PackedVector2Array([ort + Vector2(-h, h) * 0.5, ort + Vector2(0, h * 0.1), ort + Vector2(h * 0.6, -h * 0.5)]), Color("a585ff"), 1.6, true)
		for s: Netz.Vorkommen in tief:
			if Netz.abstand(s.feld, feld) < 3.1:
				for i in 4:
					Formen.kreis(_felsen, ort + Vector2.from_angle(feld.x * 5.0 + feld.y * 3.0 + i * 2.2) * (4.0 + i * 4.5), 3.6 - i * 0.5, Color(Daten.FARBEN[s.art], 0.95))
				break


## Was zum Graben vorgemerkt ist, und wie weit die Arbeit ist
func _graben_malen() -> void:
	var gemerkt: Array = netz.grab_plan + (modus.zellen.keys() if modus.get("art") == "graben" else [])
	for feld: Vector2 in gemerkt:
		var o := feld * FELD
		var h := FELD * 0.4
		var ecken := [o + Vector2(-h, -h), o + Vector2(h, -h), o + Vector2(h, h), o + Vector2(-h, h)]
		for i in 4:
			_oben.draw_dashed_line(ecken[i], ecken[(i + 1) % 4], GOLD, 2.5, 7.0, true, true)
	for g in netz.graben:
		var o: Vector2 = g.feld * FELD
		Formen.kreis(_oben, o, FELD * 0.34, Color(DUNKEL, 0.55))
		_oben.draw_arc(o, FELD * 0.27, 0, TAU, 32, Color(1, 1, 1, 0.18), 5.0, true)
		_oben.draw_arc(o, FELD * 0.27, -PI / 2.0, -PI / 2.0 + TAU * (1.0 - g.rest / g.dauer), 32, GOLD, 5.0, true)
		_oben.draw_set_transform(o, sin(_uhr * 7.0 + g.feld.x) * 0.35)
		Formen.hacke(_oben, Vector2.ZERO, 1.0)
		_oben.draw_set_transform(Vector2.ZERO)


## Kantige Brocken mit einer Lichtseite; wird nur einmal je Karte gezeichnet.
func _felsen_malen() -> void:
	if netz.welt():
		if not titel:
			_gestein_malen()
		return
	for feld in netz.felsen:
		var ort := feld * FELD
		var form := posmod(int(feld.x) * 31 + int(feld.y) * 17, 7)
		if Bilder.malen(_felsen, Bilder.FELS + form, ort, 1.0, Color("222b35"), 1.6):
			Bilder.malen(_felsen, Bilder.LICHT + form, ort, 1.0, Color("33404c"), 1.6)
			continue
		var rand := Formen.fels(ort, form)
		Formen.faecher(_felsen, ort, rand.duplicate(), Color("222b35"))
		_felsen.draw_colored_polygon(PackedVector2Array([rand[3], rand[4], rand[5], rand[6], ort + Vector2(4, 3)]), Color("33404c"))


# --- Netz -----------------------------------------------------------------

func _netz_malen() -> void:
	if auswahl == netz.kern and netz.ab_brenner and not titel:   # Wer gerade Vorraete verbrennt
		_oben.draw_arc(netz.ab_brenner.feld * FELD, 38.0 + 1.5 * sin(_uhr * 4.0), 0, TAU, 40, Color("ff9a4d"), 3.0, true)
	if netz.welt() and not titel:
		_graben_malen()
	var zu_sehen := netz.leitungen.filter(func(l: Netz.Leitung) -> bool:
		return _bild.intersects(Rect2(l.pa * FELD, Vector2.ZERO).expand(l.pb * FELD).grow(1.0)))
	for leitung: Netz.Leitung in zu_sehen:
		_richtung_malen(leitung)
		_pfeile_malen(leitung)
	for leitung: Netz.Leitung in zu_sehen:
		_pakete_malen(leitung)
	for blob: Netz.Blob in netz.blobs.values():
		if _bild.has_point(blob.feld * FELD):
			if _fern and Bilder.textur:
				_blob_fern_malen(blob)
			else:
				_blob_malen(blob)
	if auswahl is Netz.Blob:
		_auswahl_malen(auswahl)
	elif auswahl is Netz.Leitung and not auswahl.portal:
		_enden_malen(auswahl)
	if not modus.is_empty():
		for feld: Vector2 in modus.get("felder", []):
			Formen.kreis(_oben, feld * FELD, 7.0, Color(Daten.FARBEN[Daten.MOOS], 0.75))
	if modus.get("art") == "setzen":
		_setzen_malen()
	if bauplatz.has("leitung"):
		Formen.tropfen(_oben, bauplatz.stelle * FELD, 14.0, Color(HELL, 0.5), _uhr)
		Formen.ring(_oben, bauplatz.stelle * FELD, 30.0, HELL, 3.0)
	if bauplatz.has("feld"):
		_plan_malen(netz.punkt(bauplatz.von, bauplatz.vi), bauplatz.feld, HELL, 14.0)
	if _zieht():
		_vorschau_malen()
	if not titel:
		_aufgabe_malen()


## Zeigt auf der Karte, wo es weitergeht: ein leuchtender Ring oder ein Punkt, der das Ziehen vormacht
func _aufgabe_malen() -> void:
	var a := netz.aufgabe()
	if a.is_empty() or not anzeige.tipp_offen or _zieht() or not bauplatz.is_empty() or not modus.is_empty():
		return
	var puls := 0.5 + 0.5 * sin(_uhr * 4.0)
	var ring := func(ort: Vector2, radius: float) -> void: Formen.ring(_oben, ort, radius + 4.0 + 6.0 * puls, Color(GOLD, 0.35 + 0.6 * puls), 4.0)
	if a.has("zug") and netz.feld_blob(Vector2(a.zug[2], a.zug[3])) == null:
		var von := Vector2(a.zug[0], a.zug[1]) * FELD
		var nach := Vector2(a.zug[2], a.zug[3]) * FELD
		_oben.draw_dashed_line(von, nach, Color(GOLD, 0.5), 5.0, 14.0, true, true)
		ring.call(nach, 26.0)
		var ort := von.lerp(nach, smoothstep(0.0, 1.0, minf(1.0, fmod(_uhr * 0.5, 1.0) * 1.35)))
		Formen.kreis(_oben, ort, 13.0, GOLD)
		Formen.kreis(_oben, ort, 5.0, Color("2a2006"))
	elif auswahl == null:
		var preis := netz.ausbau_preis(netz.kern)
		if a.has("ort") and not preis.is_empty() and netz.bezahlbar(preis) and netz.kern.bau.is_empty():
			ring.call(Vector2.ZERO, _aussen(netz.kern) + 8.0)
		if a.has("ziel"):
			for b: Netz.Blob in netz.blobs.values():
				if b.art == a.ziel and b.projekt.is_empty():
					ring.call(b.feld * FELD, _aussen(b) + 8.0)


## Zehnmal je Sekunde: Hat sich an einer Leitung etwas Sichtbares geaendert?
func _straenge_pruefen() -> void:
	var saum := 1.2 / clampf(kamera.zoom.x, 0.3, 1.0)
	saum = snappedf(saum, 0.6)
	var alle := netz.leitungen.size()
	for l in netz.leitungen:
		var ra := _radius(l.a)
		var rb := _radius(l.b)
		var kennzeichen := hash([l.pa, l.pb, l.stufe, l.stau > 0.5, l.a.verbunden(), l == auswahl, snappedf(minf(ra, rb), 0.25), saum])
		alle = hash([alle, kennzeichen])
		var alt: Array = _straenge.get(l, [])
		if alt.is_empty() or alt[0] != kennzeichen:
			_straenge[l] = _strang_bauen(l, minf(ra, rb), saum, kennzeichen)
	if alle != _straenge_gezeigt:
		_straenge_gezeigt = alle
		if _straenge.size() > netz.leitungen.size() + 40:   # Abgerissene vergessen
			for l: Netz.Leitung in _straenge.keys():
				if not netz.leitungen.has(l):
					_straenge.erase(l)
		_leitungen.queue_redraw()


func _leitungen_malen() -> void:
	var ecken := PackedInt32Array()
	var punkte := PackedVector2Array()
	var farben := PackedColorArray()
	for l in netz.leitungen:
		var s: Array = _straenge.get(l, [])
		if s.is_empty() or s[2].is_empty():
			continue
		var start := punkte.size()
		for e: int in s[1]:
			ecken.append(e + start)
		punkte.append_array(s[2])
		farben.append_array(s[3])
	if not punkte.is_empty():
		RenderingServer.canvas_item_add_triangle_array(_leitungen.get_canvas_item(), ecken, punkte, farben)


func _strang_bauen(leitung: Netz.Leitung, radius: float, saum: float, kennzeichen: int) -> Array:
	var a := leitung.pa * FELD
	var b := leitung.pb * FELD
	var ueber := maxi(0, leitung.stufe - Daten.MAX)
	var breite := 5.5 + (leitung.stufe - ueber) * 1.6 + ueber * 0.8
	var ende := radius * 0.55
	var ecken := PackedInt32Array()
	var punkte := PackedVector2Array()
	var farben := PackedColorArray()
	if leitung.portal:
		return [kennzeichen, ecken, punkte, farben]
	if leitung == auswahl:
		Formen.strang(ecken, punkte, farben, a, b, breite + 7.0, ende, HELL, saum)
	var farbe := Color("2a3138")
	if leitung.a.verbunden():
		farbe = Color("2f4a5a").lerp(Color("6fa5bb"), minf((leitung.stufe - 1) / 9.0, 1.0)).lerp(Color("ffe08a"), ueber * 0.13)
		if leitung.stau > 0.5:
			farbe = farbe.lerp(Color("d8505f"), 0.75)
	if leitung.rohr:   # Schlackerohr: braun mit hellem Rand
		var rand := Color("39434d")
		if leitung.a.verbunden():
			rand = Color("d8505f") if leitung.stau > 0.5 else Color("8a6552").lerp(Color("d3a78a"), minf((leitung.stufe - 1) / 9.0, 1.0))
		Formen.strang(ecken, punkte, farben, a, b, breite + 4.0, ende, rand, saum)
		Formen.strang(ecken, punkte, farben, a, b, breite - 1.0, ende, Color("33251f"), saum)
	else:
		Formen.strang(ecken, punkte, farben, a, b, breite, ende, farbe, saum)
	return [kennzeichen, ecken, punkte, farben]


## Einbahn: weisse Winkel in die offene Richtung, rotes Kreuz, wenn beide gesperrt sind
func _richtung_malen(leitung: Netz.Leitung) -> void:
	if leitung.zu == 0:
		return
	var m := (leitung.pa + leitung.pb) * 0.5 * FELD
	if leitung.zu == 3:
		_oben.draw_line(m - Vector2(8, 8), m + Vector2(8, 8), ROT, 4.0, true)
		_oben.draw_line(m - Vector2(8, -8), m + Vector2(8, -8), ROT, 4.0, true)
		return
	var hin := (leitung.pb - leitung.pa).normalized() * (-1.0 if leitung.zu == 1 else 1.0)
	var quer := hin.orthogonal() * 8.0
	for o: float in [-7.0, 3.0]:
		var spitze := m + hin * (o + 5.0)
		_oben.draw_polyline(PackedVector2Array([spitze - hin * 8.0 + quer, spitze, spitze - hin * 8.0 - quer]), Color.WHITE, 4.0, true)


## Die Enden der gewaehlten Leitung heissen A und B.
func _enden_malen(leitung: Netz.Leitung) -> void:
	var groesse := 1.0 / minf(kamera.zoom.x, 1.0)
	for blob: Netz.Blob in [leitung.a, leitung.b]:
		var n := leitung.anderer(blob)
		var ort := leitung.ende(blob).lerp(leitung.ende(n), minf(0.42, (_radius(blob) / FELD + 0.42) / leitung.laenge)) * FELD
		Formen.kreis(_oben, ort, 12.0 * groesse, Color("4c6fd6"))
		_text("A" if blob == leitung.a else "B", ort + Vector2(0, 5) * groesse, int(15 * groesse), HELL)


## Pfeile neben der Leitung, immer rechts in Fahrtrichtung, in den Farben der Rohstoffe
func _pfeile_malen(leitung: Netz.Leitung) -> void:
	if leitung.portal:
		return
	for zurueck: bool in [false, true]:
		var arten := leitung.stroeme(zurueck)
		var a := leitung.b if zurueck else leitung.a
		var b := leitung.anderer(a)
		var von := _radius(a) + 8.0
		var platz := leitung.laenge * FELD - von - _radius(b) - 8.0
		if arten.is_empty() or platz <= 0.0:
			continue
		var richtung := (leitung.ende(b) - leitung.ende(a)).normalized()
		var rechts := richtung.orthogonal() * -1.0
		var anzahl := maxi(1, roundi(platz / (0.75 * FELD * maxf(1.0, 0.6 / kamera.zoom.x))))
		var gross := 10.0 * clampf(0.5 / kamera.zoom.x, 1.0, 1.7)
		var seite := 14.5 + minf(leitung.stufe, Daten.MAX) * 0.8
		for i in anzahl:
			var t := (i + fposmod(_uhr * 0.35, 1.0)) / anzahl
			var ort := leitung.ende(a) * FELD + richtung * (von + t * platz) + rechts * seite
			var art: int = arten[(i + floori(_uhr * 0.35) * (anzahl - 1)) % arten.size()][0]
			var deckung := 0.4 + 0.6 * sin(PI * t) if anzahl == 1 else minf(1.0, minf(6.0 * t, 6.0 * (1.0 - t)))
			if Bilder.textur:
				_oben.draw_set_transform(ort, richtung.angle())
				Bilder.malen(_oben, Bilder.PFEIL, Vector2.ZERO, gross, Color(Daten.FARBEN[art], deckung))
				_oben.draw_set_transform(Vector2.ZERO)
				continue
			var pfeil := PackedVector2Array([ort + richtung * 10.0, ort - richtung * 6.0 + rechts * 7.5, ort - richtung * 2.0, ort - richtung * 6.0 - rechts * 7.5])
			Formen.faecher(_oben, ort, pfeil, Color(Daten.FARBEN[art], deckung))


func _pakete_malen(leitung: Netz.Leitung) -> void:
	if leitung.portal:
		return
	for paket in leitung.pakete:
		var art := paket.inhalt % Daten.PAKET_BASIS
		var groesse := 5.0 + minf((paket.inhalt % Daten.FEST / Daten.PAKET_BASIS) * 0.7, 5.0)
		var ort := leitung.ende(paket.von).lerp(leitung.ende(paket.nach), minf(paket.s / leitung.laenge, 1.0)) * FELD
		Formen.rohstoff(_oben, art, ort, groesse, Daten.FARBEN[art].lerp(Color.WHITE, 0.25))


func _farbe(blob: Netz.Blob) -> Color:
	var farbe := GOLD
	if blob.art == Daten.SAMMLER:
		farbe = Daten.FARBEN[blob.roh]
	elif blob.art != Daten.KERN:
		farbe = Daten.BAU[blob.art].farbe
	if not blob.verbunden():
		return farbe.lerp(GRAU, 0.75)
	return farbe if blob.bau.is_empty() else farbe.lerp(GRAU, 0.45)


## Stufe 2: Ring, ab 3: Knospen, ab 6: Zacken, ab 8: kreisende Funken, 10: goldener Rand
func _blob_malen(blob: Netz.Blob) -> void:
	var m := blob.feld * FELD
	var r := _radius(blob)
	var aussen := _aussen(blob)
	var farbe := _farbe(blob)
	var stufe := blob.stufe
	var t := _uhr + blob.feld.x * 5.0 + blob.feld.y * 11.0
	if not blob.bau.is_empty():
		r *= 0.88 + 0.05 * sin(_uhr * 6.0)
	if blob.ist_kern():
		if blob == _puls_blob:
			r *= 1.0 + 0.05 * _puls
		for i in 3:
			_oben.draw_circle(m, r * (1.35 + i * 0.3), Color(farbe, 0.05 + 0.03 * _puls))
	if Netz.hat_teile(blob):
		_anbauten_malen(blob, farbe)
	var viel := netz.gross(blob)
	if viel:
		_gross_malen(blob, r, farbe)
	if stufe >= 6 and not viel:
		Formen.faecher(_oben, m, Formen.stern(m, stufe + 2, r * 1.32, r * 0.9, t * 0.15), farbe.lerp(Color.WHITE, 0.25))
	if stufe >= 3 and not viel:
		var n := stufe + 2
		for i in n:
			var w := t * 0.15 + (i + (0.5 if stufe >= 6 else 0.0)) * TAU / n
			Formen.kreis(_oben, m + Vector2.from_angle(w) * r * 0.98, r * minf(0.28, 1.9 / n), farbe.lerp(Color.BLACK, 0.45))
	if not viel:
		Formen.tropfen(_oben, m, r, GOLD if stufe >= Daten.MAX else farbe.lerp(Color.BLACK, 0.35), t)
		Formen.tropfen(_oben, m + Vector2(-1, -2), r * 0.82, farbe, t)
	if stufe >= 2 and not viel:
		Formen.ring(_oben, m, r * 0.62, farbe.lerp(Color.WHITE, 0.55), 1.5 + stufe * 0.15)
	Formen.kreis(_oben, m - Vector2.ONE * r * 0.32, r * 0.17, Color(1, 1, 1, 0.45))
	if blob.art == Daten.SAMMLER:
		_sammler_malen(blob, m, r, farbe)
	elif blob.art >= Daten.LABOR:
		Formen.symbol(_oben, blob.art, m, r, farbe.lerp(Color.BLACK, 0.62), _uhr * 2.0 if _arbeitet(blob) else 0.0)
		_schub_malen(blob, m, r)
	_zustand_malen(blob, m, aussen)
	_beschriften(blob, m, aussen)


## Dasselbe von weitem: nur, was man in dieser Groesse noch erkennt, und alles aus fertigen Bildern
func _blob_fern_malen(blob: Netz.Blob) -> void:
	var m := blob.feld * FELD
	var r := _radius(blob)
	var aussen := _aussen(blob)
	var farbe := _farbe(blob)
	var stufe := blob.stufe
	if not blob.bau.is_empty():
		r *= 0.88 + 0.05 * sin(_uhr * 6.0)
	if blob.ist_kern():
		if blob == _puls_blob:
			r *= 1.0 + 0.05 * _puls
		for i in 3:
			Bilder.malen(_oben, Bilder.KREIS, m, r * (1.35 + i * 0.3), Color(farbe, 0.05 + 0.03 * _puls), Bilder.R_KREIS)
	if netz.gross(blob):
		_gross_malen(blob, r, farbe)
	else:
		if blob == auswahl:
			Bilder.malen(_oben, Bilder.RING, m, aussen + 14.0, HELL, Bilder.R_KREIS)
		elif blob.stau > 0.5:
			Bilder.malen(_oben, Bilder.RING, m, aussen + 6.0, ROT, Bilder.R_KREIS)
		if stufe >= 6:
			Bilder.malen(_oben, Bilder.STERN + stufe - 6, m, r * 1.32, farbe.lerp(Color.WHITE, 0.25), Bilder.R_KREIS)
		Bilder.malen(_oben, Bilder.KREIS, m, r, GOLD if stufe >= Daten.MAX else farbe.lerp(Color.BLACK, 0.35), Bilder.R_KREIS)
		Bilder.malen(_oben, Bilder.KREIS, m - Vector2(1, 2), r * 0.82, farbe, Bilder.R_KREIS)
		if stufe >= 2:
			Bilder.malen(_oben, Bilder.RING, m, r * 0.66, farbe.lerp(Color.WHITE, 0.55), Bilder.R_KREIS)
	if blob.art == Daten.SAMMLER:
		if blob.hoehle:
			Formen.kreis(_oben, m, r * 0.6, DUNKEL)
		Formen.rohstoff(_oben, blob.roh, m, r * (0.22 if blob.hoehle else 0.36), farbe if blob.hoehle else farbe.lerp(Color.BLACK, 0.6))
		var rest := blob.vorkommen.rest / blob.vorkommen.voll
		if rest <= 0.25 and rest > 0.0 and blob.bau.is_empty():
			_oben.draw_arc(m, aussen + 8.0, -PI / 2.0, -PI / 2.0 + TAU * rest, 12, Daten.FARBEN[Daten.GLUT], 4.0)
	elif blob.art >= Daten.LABOR:
		Bilder.symbol(_oben, blob.art, m, r, farbe.lerp(Color.BLACK, 0.62))
	if not blob.projekt.is_empty():
		_oben.draw_arc(m, aussen + 8.0, -PI / 2.0, -PI / 2.0 + TAU * (1.0 - blob.projekt.rest / blob.projekt.dauer), 24, Daten.BAU[blob.art].farbe, 6.0)
	if not blob.bau.is_empty():
		_oben.draw_arc(m, aussen + 7.0, -PI / 2.0, -PI / 2.0 + TAU * (1.0 - blob.bau.rest / blob.bau.dauer), 24, HELL, 6.0)
	if kamera.zoom.x >= 0.35 or _zieht():
		_beschriften(blob, m, aussen)


func _anbau_malen(u: int, m: Vector2, h: float, farbe: Color, level: int) -> void:
	_viereck(m, h, farbe.lerp(Color.BLACK, 0.2))
	_viereck(m, h * 0.84, farbe.lerp(DUNKEL, 0.72))
	var mitte := m - Vector2(0, 3.0 if level > 1 else 0.0)
	for zug: Array in Daten.ANBAU[u][1]:
		var punkte := PackedVector2Array()
		for p: Vector2 in zug:
			punkte.append(mitte + p * h * 0.55)
		_oben.draw_polyline(punkte, farbe, h * 0.17, true)
	if level > 1 and kamera.zoom.x >= 0.35:
		for i in level:
			Formen.kreis(_oben, m + Vector2((i - (level - 1) / 2.0) * 6.0, h * 0.62), 2.1, farbe)


func _viereck(m: Vector2, h: float, farbe: Color) -> void:
	var stil := StyleBoxFlat.new()
	stil.bg_color = farbe
	stil.set_corner_radius_all(roundi(h * 0.42))
	_oben.draw_style_box(stil, Rect2(m - Vector2(h, h), Vector2(h, h) * 2.0))


## Anbauten haengen mit einem breiten Steg am naechsten Feld des Gebaeudes.
func _anbauten_malen(blob: Netz.Blob, farbe: Color) -> void:
	for u in blob.teile.size():
		if blob.teile[u] == null:
			continue
		var feld := Netz.teil_feld(blob, u, blob.feld, blob.dreh)
		_oben.draw_line(_naechstes_grund(blob, feld) * FELD, feld * FELD, farbe.lerp(Color.BLACK, 0.35), FELD * 0.3)
		if blob == auswahl:
			_viereck(feld * FELD, FELD * 0.3 + 5.0, GOLD if teil_wahl == u else HELL)
		_anbau_malen(u, feld * FELD, FELD * 0.3, Daten.ANBAU[u][0] if netz.up_moeglich(blob, u) else Color("39434d"), blob.up[u])


func _naechstes_grund(blob: Netz.Blob, feld: Vector2) -> Vector2:
	var bestes := blob.feld
	for z in netz.grund(blob):
		if z.distance_to(feld) < bestes.distance_to(feld) - 0.001:
			bestes = z
	return bestes


## Grosses Gebaeude: Rand, Flaeche, ab 2 heller Streifen, ab 6 heller Saum, 10: goldener Rand. In den Feldern neben dem Anker leuchten Fenster.
func _gross_malen(blob: Netz.Blob, r: float, farbe: Color) -> void:
	var z := netz.grund(blob)
	if blob == auswahl:
		Formen.form(_oben, z, FELD, r + 10.0, HELL)
		Formen.form(_oben, z, FELD, r + 7.0, DUNKEL)
	elif blob.stau > 0.5:
		Formen.form(_oben, z, FELD, r + 5.0, ROT)
	if blob.stufe >= 6:
		Formen.form(_oben, z, FELD, r * 1.12, farbe.lerp(Color.WHITE, 0.25))
	Formen.form(_oben, z, FELD, r, GOLD if blob.stufe >= Daten.MAX else farbe.lerp(Color.BLACK, 0.35))
	Formen.form(_oben, z, FELD, r * 0.84, farbe)
	if blob.stufe >= 2:
		Formen.form(_oben, z, FELD, r * 0.66, farbe.lerp(Color.WHITE, 0.5))
		Formen.form(_oben, z, FELD, r * 0.66 - 1.2 - blob.stufe * 0.12, farbe.lerp(Color.BLACK, 0.08))
	var an := _arbeitet(blob)
	for i in range(1, z.size()):
		Formen.kreis(_oben, z[i] * FELD, r * 0.36, farbe.lerp(Color.BLACK, 0.5))
		Formen.kreis(_oben, z[i] * FELD, r * 0.24, Color("fff3b8").lerp(farbe, 0.3 + 0.3 * sin(_uhr * 3.0 + i * 1.7)) if an else farbe.lerp(Color.BLACK, 0.3))


func _sammler_malen(blob: Netz.Blob, m: Vector2, r: float, farbe: Color) -> void:
	if blob.hoehle:
		Formen.kreis(_oben, m, r * 0.6, DUNKEL)
		for k: float in [0.45, 0.3]:
			Formen.ring(_oben, m, r * k, farbe.lerp(Color.BLACK, 0.35), 2.0)
		Formen.rohstoff(_oben, blob.roh, m, r * 0.18, farbe)
		return
	Formen.rohstoff(_oben, blob.roh, m, r * 0.32, farbe.lerp(Color.BLACK, 0.6))
	_schub_malen(blob, m, r)


func _schub_malen(blob: Netz.Blob, m: Vector2, r: float) -> void:
	if blob.schub > netz.grundtempo():   # Kleines Dreieck: Kavernen wirken
		var spitze := PackedVector2Array([m + Vector2(0.55, -1.15) * r, m + Vector2(0.95, -0.6) * r, m + Vector2(0.15, -0.6) * r])
		Formen.faecher(_oben, m + Vector2(0.55, -0.78) * r, spitze, Daten.BAU[Daten.VERSTAERKER].farbe)


func _arbeitet(blob: Netz.Blob) -> bool:
	if not blob.verbunden() or not blob.bau.is_empty():
		return false
	match blob.art:
		Daten.LABOR, Daten.FORSCHER: return not blob.projekt.is_empty()
		Daten.OFEN: return blob.schlacke >= 1.0
		Daten.BRENNER: return blob.glut > 0.2
		Daten.FABRIK, Daten.PLASMAFABRIK, Daten.GLASFABRIK, Daten.GIESSEREI, Daten.NOVAGIESSEREI: return blob.ein[0] >= 1.0 and blob.ein[1] >= 1.0 and blob.schlacke < Daten.S_VOLL
		Daten.PORTAL: return netz.partner(blob) != null
		Daten.TURM: return true
	return false


func _zustand_malen(blob: Netz.Blob, m: Vector2, aussen: float) -> void:
	if not blob.projekt.is_empty():
		Formen.ring(_oben, m, aussen + 6.0, Daten.BAU[blob.art].farbe, 4.0, 1.0 - blob.projekt.rest / blob.projekt.dauer)
	if blob.vorkommen and blob.bau.is_empty() and not titel:   # Rest im Vorkommen
		var rest := blob.vorkommen.rest / blob.vorkommen.voll
		Formen.ring(_oben, m, aussen + 8.0, Color(HELL, 0.55) if rest > 0.25 else Daten.FARBEN[Daten.GLUT], 3.0, rest)
	if blob.art == Daten.SPEICHER:
		Formen.ring(_oben, m, aussen + 3.0, Color("ffe3c2"), 4.0, float(blob.lager.size()) / blob.platz())
	if blob.spez > 0:
		var ecke := m - Vector2.ONE * aussen * 0.72
		Formen.faecher(_oben, ecke, Formen.stern(ecke, 5, 10.0, 5.0), DUNKEL)
		Formen.faecher(_oben, ecke, Formen.stern(ecke, 5, 8.0, 3.8), GOLD)
	if blob.stufe >= 8 and blob.bau.is_empty() and not netz.gross(blob):
		for i in blob.stufe - 6:
			Formen.kreis(_oben, m + Vector2.from_angle(_uhr * 1.2 + i * TAU / (blob.stufe - 6)) * (aussen + 4.0), 2.6, Color.WHITE)
	if not blob.bau.is_empty():   # Umbau: gestrichelte Huelle und Fortschritt
		Formen.ring_gestrichelt(_oben, m, aussen + 7.0, Color(HELL, 0.35), 2.0, _uhr)
		Formen.ring(_oben, m, aussen + 7.0, HELL, 4.0, 1.0 - blob.bau.rest / blob.bau.dauer)
	var seit := (_uhr - blob.neu) / 0.8
	if seit < 1.0:   # Kurzer Ring, wenn der Ausbau fertig ist
		Formen.ring(_oben, m, aussen + seit * 45.0, Color(1, 1, 1, 1.0 - seit), 5.0 * (1.0 - seit) + 1.0)
	if blob.stau > 0.5 and not netz.gross(blob):
		Formen.ring(_oben, m, aussen + 3.0, ROT, 3.0)
	if blob == auswahl and not netz.gross(blob):
		Formen.ring(_oben, m, aussen + 12.0, HELL, 2.5)


func _beschriften(blob: Netz.Blob, m: Vector2, aussen: float) -> void:
	if titel:
		return
	var text := ""
	var farbe := HELL
	if _zieht():   # Beim Ziehen zeigen alle Blobs ihre Anschluesse.
		var rohr := Daten.eigen(_quelle.art) if Daten.eigen(_quelle.art) > 0 else Daten.eigen(blob.art)
		text = "%d/%d" % [netz.belegt(blob, rohr), netz.ports(blob, rohr)] if netz.ports(blob, rohr) > 0 and netz.ports(blob, rohr) < Daten.BELIEBIG else ""
		if netz.belegt(blob, rohr) >= netz.ports(blob, rohr):
			farbe = ROT
	elif not blob.bau.is_empty():
		text = "%ds" % ceili(blob.bau.rest)
	elif blob.stufe > 1 and not Daten.nur_verbindung(blob.art):
		text = str(blob.stufe)
	if not _zieht() and blob.folge.size() + blob.plan.size() > 0:
		text += " +%d" % (blob.folge.size() + blob.plan.size())
	if text != "":
		var tief := aussen + (30.0 if not blob.bau.is_empty() or blob == auswahl else 22.0)
		var unten := blob.feld.y
		for z in netz.zellen(blob):
			if z.x == blob.feld.x:
				unten = maxf(unten, z.y)
		_text(text, Vector2(m.x, unten * FELD + tief), 15, farbe)


## Zentrierter Text mit dunklem Rand
func _text(text: String, ort: Vector2, groesse: int, farbe: Color) -> void:
	var breite := _schrift.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, groesse).x
	var start := ort - Vector2(breite / 2.0, 0)
	_oben.draw_string_outline(_schrift, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, groesse, 5, DUNKEL)
	_oben.draw_string(_schrift, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, groesse, farbe)


func _auswahl_malen(blob: Netz.Blob) -> void:
	var m := blob.feld * FELD


func _plan_malen(von: Vector2, nach: Vector2, farbe: Color, r: float) -> void:
	_oben.draw_dashed_line(von * FELD, nach * FELD, farbe, 4.0, 10.0, true, true)
	if r > 0.0:
		Formen.tropfen(_oben, nach * FELD, r, Color(farbe, 0.5), _uhr)
	Formen.ring(_oben, nach * FELD, 30.0, farbe, 3.0)


func _vorschau_malen() -> void:
	var weite := netz.weite(_quelle) * FELD
	var start := netz.punkt(_quelle, _quelle_feld) * FELD
	_oben.draw_circle(start, weite, Color(HELL, 0.04))
	_oben.draw_arc(start, weite, 0, TAU, 96, Color(HELL, 0.4), 1.5 / kamera.zoom.x, true)
	var feld := _ziel_feld()
	if netz.feld_blob(feld) == _quelle:
		return
	var pruefung := _zug_ergebnis(_quelle, _quelle_feld, feld)
	var plan: Dictionary = pruefung.get("kt", pruefung.get("kette", {}))
	if not plan.is_empty():
		pruefung.knoten = plan.punkte.size() - (1 if plan.ziel or netz.vorkommen.has(feld) else 0)
	var ab: bool = pruefung.has("abzweig")
	var r := 0.0 if pruefung.ziel or (ab and pruefung.rueck) else (19.0 if netz.vorkommen.has(feld) else 12.0)
	var farbe := HELL if pruefung.fehler == "" else ROT
	var von: Vector2 = pruefung.p if ab else netz.punkt(_quelle, _quelle_feld)
	for i in plan.punkte.size() - 1 if not plan.is_empty() else 0:
		_oben.draw_dashed_line(von * FELD, plan.punkte[i] * FELD, farbe, 4.0, 10.0, true, true)
		von = plan.punkte[i]
		Formen.kreis(_oben, von * FELD, 13.0, farbe)
	_plan_malen(von, pruefung.q if ab else feld, farbe, r)
	if ab and pruefung.l:
		var g := 15.0 + 1.5 * sin(_uhr * 4.0)
		Formen.kreis(_oben, pruefung.p * FELD, g + 4.0, farbe)
		Formen.kreis(_oben, pruefung.p * FELD, g, DUNKEL)
		Formen.symbol(_oben, Daten.WEICHE if pruefung.l.k == 0 else Daten.SCHLACKEKNOTEN, pruefung.p * FELD, g, farbe)
	_schild_malen(feld, pruefung)


## Schild mit Preis, bei jedem Zoom gleich gross
func _schild_malen(feld: Vector2, pruefung: Dictionary) -> void:
	_oben.draw_set_transform(feld * FELD, 0.0, Vector2.ONE / kamera.zoom.x)
	var name_text := Daten.t("Build here", "Hier bauen")
	if pruefung.has("abzweig") and pruefung.rueck:
		name_text = Daten.t("Join with a switch", "Mit Weiche verbinden")
	elif pruefung.has("abzweig") and pruefung.l and not pruefung.has("knoten"):
		name_text = Daten.t("With a switch", "Mit Weiche")
	elif pruefung.has("knoten"):
		name_text = Daten.t("Chain, nodes: %d", "Kette, Knoten: %d") % pruefung.knoten
	elif pruefung.ziel:
		name_text = Daten.linien_name(netz.linie_zu(_quelle, pruefung.ziel, pruefung.ziel.art))
	elif netz.vorkommen.has(feld):
		name_text = Daten.roh(netz.vorkommen[feld].art) + Daten.t(" collector", "-Sammler")
	var fehler: String = pruefung.fehler
	var breite := 180.0
	for text in [name_text, fehler]:
		breite = maxf(breite, _schrift.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 28.0)
	var ecke := Vector2(40.0 * minf(kamera.zoom.x, 1.0) + 8.0, -100)
	var kasten := StyleBoxFlat.new()
	kasten.bg_color = Color("17212bf5")
	kasten.set_corner_radius_all(10)
	_oben.draw_style_box(kasten, Rect2(ecke, Vector2(breite, 58.0 if fehler == "" else 84.0)))
	_oben.draw_string(_schrift, ecke + Vector2(14, 23), name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, HELL)
	var x := 21.0
	for i in Daten.ARTEN:
		var menge: float = pruefung.preis[i]
		if menge > 0.0:
			var text := "%d" % menge
			Formen.rohstoff(_oben, i, ecke + Vector2(x, 42), 6.0, Daten.FARBEN[i])
			_oben.draw_string(_schrift, ecke + Vector2(x + 12, 48), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, HELL if netz.vorrat[i] >= menge else ROT)
			x += 34.0 + _schrift.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	if fehler != "":
		_oben.draw_string(_schrift, ecke + Vector2(14, 72), fehler, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ROT)
	_oben.draw_set_transform(Vector2.ZERO)
