extends CanvasLayer
## Alles, was fest am Bildschirm klebt: Vorrat, naechste Kern-Stufe, Fenster, Bauauswahl, Titelbild.

const HELL := Color("e8f0f5")
const MATT := Color("a3b4bf")
const ROT := Color("ff7482")
const GOLD := Color("ffd65c")
const KARTE := Color("17212b")
const KNOPF := Color("263744")
const HINWEIS_BREITE := 560.0

var _fett: Font = preload("res://schrift/nunito-latin-800-normal.woff2")
var _wurzel := Control.new()
var _spiel := Control.new()       ## Alles ausser Titelbild und Frage
var _vorrat: Array[Dictionary] = []
var _leiste: Dictionary = {}
var _meldung: Label
var _meldezeit := 0.0
var _hinweis: Label
var _schild: Label                    ## Name des Rohstoffs am Mauszeiger
var _maus := Vector2.ZERO
var _ziele: Array = []               ## dorthin fuehrt ein Klick auf den Hinweis
var _letztes_ziel: RefCounted
var _hinweis_kasten: Array[StyleBox] = []
var _ziel: PanelContainer
var _ziel_inhalt: VBoxContainer
var _ziel_knopf: Bauteile.Knopf
var _fenster: Bauteile.Fenster
var _bauen: Bauteile.Fenster
var _setzen: Bauteile.Fenster     ## Gebaeude platzieren
var _setz_bauen: Bauteile.Knopf
var _grab_info: Label
var _setz_drehen: Bauteile.Knopf
var _frage: PanelContainer
var _frage_inhalt: VBoxContainer
var _start: Control
var _start_text: Label
var _spielen: Bauteile.Knopf
var _start_knoepfe: Dictionary = {}
var _schleier := ColorRect.new()     ## dunkelt das Spiel hinter Menues ab
var _pausemenue: PanelContainer
var _pause_knoepfe: Dictionary = {}
var _pause_wo: Label
var _pause_tasten: Label
var _vonvorn_bis := 0
var _aufgabe: PanelContainer
var _aufgabe_teile: Dictionary = {}
var tipp_offen := false
var _tipp_fuer := ""
var _tipp_uhr := 0.0
var _takt := 0.0                     ## Texte werden nur etwa zehnmal je Sekunde neu geschrieben,
var _frisch := 0                     ## ausser gerade nach einer Eingabe
var _gezeigt: RefCounted = null

@onready var welt := get_parent()


# --- Aufbau ---------------------------------------------------------------

func _ready() -> void:
	_wurzel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_wurzel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wurzel.theme = _thema()
	add_child(_wurzel)
	_spiel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_spiel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wurzel.add_child(_spiel)
	_vorrat_bauen()
	_leiste_bauen()
	_ziel_bauen()
	_aufgabe_bauen()

	_hinweis = Bauteile.text_label("", 17, HELL)
	_hinweis_kasten = [_kasten(Color(KARTE, 0.95), 12), _kasten(Color("2b4a5c"), 12)]
	_hinweis.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
			_hinweis.accept_event()
			_hinweis_folgen())
	_hinweis.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hinweis.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ankern(_hinweis, Vector2(0.5, 1), Vector2(-20, -20), Control.GROW_DIRECTION_BOTH, Control.GROW_DIRECTION_BEGIN)
	_spiel.add_child(_hinweis)
	# Im Vollbild zeigt macOS eigene kleine Fenster nicht zuverlaessig, deshalb gehoert alles ins Spielfenster.
	get_tree().root.gui_embed_subwindows = true
	_schild = Bauteile.text_label("", 17, KARTE)
	var hell := _kasten(HELL, 7)
	hell.set_content_margin_all(5)
	hell.content_margin_left = 10
	hell.content_margin_right = 10
	_schild.add_theme_stylebox_override("normal", hell)
	_schild.z_index = 50
	_schild.visible = false
	_wurzel.add_child(_schild)
	_meldung = Bauteile.text_label("", 22, ROT)
	_meldung.add_theme_font_override("font", _fett)
	_meldung.add_theme_color_override("font_outline_color", Color("0e131a"))
	_meldung.add_theme_constant_override("outline_size", 8)
	_ankern(_meldung, Vector2(0.5, 0), Vector2(0, 84), Control.GROW_DIRECTION_BOTH, Control.GROW_DIRECTION_END)
	_spiel.add_child(_meldung)

	_fenster = Bauteile.Fenster.new(func() -> void: welt.auswahl = null)
	_bauen = Bauteile.Fenster.new(func() -> void: welt.bauplatz = {})
	_setzen = Bauteile.Fenster.new(func() -> void: welt.modus = {})
	_setz_bauen = Bauteile.Knopf.new(func() -> void: welt.setzen_fertig(), Color("3f7d58"))
	_setz_drehen = Bauteile.Knopf.new(func() -> void: welt.setzen_drehen(), KNOPF)
	_grab_info = Bauteile.text_label("", 15, MATT)
	_grab_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_grab_info.custom_minimum_size.x = Bauteile.BREITE
	_setzen.inhalt.add_child(_grab_info)
	_setzen.inhalt.add_child(_setz_bauen)
	_setzen.inhalt.add_child(_setz_drehen)
	for fenster: Bauteile.Fenster in [_fenster, _bauen, _setzen]:
		fenster.titel.add_theme_font_override("font", _fett)
		_ankern(fenster, Vector2(1, 0), Vector2(-20, 76), Control.GROW_DIRECTION_BEGIN, Control.GROW_DIRECTION_END)
		_spiel.add_child(fenster)

	_frage = PanelContainer.new()
	_frage.custom_minimum_size.x = 440
	_ankern(_frage, Vector2(0.5, 0.5), Vector2.ZERO, Control.GROW_DIRECTION_BOTH, Control.GROW_DIRECTION_BOTH)
	_frage_inhalt = VBoxContainer.new()
	_frage_inhalt.add_theme_constant_override("separation", 10)
	_frage.add_child(_frage_inhalt)
	_frage.hide()
	_start_bauen()
	_schleier.color = Color(0.055, 0.075, 0.1, 0.72)
	_schleier.set_anchors_preset(Control.PRESET_FULL_RECT)
	_schleier.hide()
	_wurzel.add_child(_schleier)
	_pause_bauen()
	_wurzel.add_child(_frage)


## Heftet ein Teil ohne feste Groesse an einen Punkt; es waechst mit seinem Inhalt.
## Danach nie "size" setzen, sonst verliert es seinen Halt.
func _ankern(ding: Control, anker: Vector2, abstand: Vector2, waagrecht: Control.GrowDirection, senkrecht: Control.GrowDirection) -> void:
	ding.anchor_left = anker.x
	ding.anchor_right = anker.x
	ding.anchor_top = anker.y
	ding.anchor_bottom = anker.y
	ding.offset_left = abstand.x
	ding.offset_right = abstand.x
	ding.offset_top = abstand.y
	ding.offset_bottom = abstand.y
	ding.grow_horizontal = waagrecht
	ding.grow_vertical = senkrecht


func _thema() -> Theme:
	var thema := Theme.new()
	thema.default_font = preload("res://schrift/nunito-latin-600-normal.woff2")
	thema.set_stylebox("panel", "PanelContainer", _kasten(Color(KARTE, 0.96), 14))
	thema.set_stylebox("normal", "Button", _kasten(KNOPF, 10))
	thema.set_stylebox("hover", "Button", _kasten(KNOPF.lightened(0.1), 10))
	thema.set_stylebox("pressed", "Button", _kasten(Color("47697d"), 10))
	thema.set_stylebox("disabled", "Button", _kasten(Color("1e2a34"), 10))
	thema.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	thema.set_color("font_color", "Button", HELL)
	thema.set_color("font_hover_color", "Button", Color.WHITE)
	thema.set_font_size("font_size", "Button", 17)
	thema.set_color("font_color", "Label", HELL)
	return thema


func _kasten(farbe: Color, innen: int) -> StyleBoxFlat:
	var kasten := StyleBoxFlat.new()
	kasten.bg_color = farbe
	kasten.set_corner_radius_all(12)
	kasten.set_content_margin_all(innen)
	return kasten


func _vorrat_bauen() -> void:
	var kasten := PanelContainer.new()
	kasten.position = Vector2(20, 16)
	_spiel.add_child(kasten)
	var zeile := HBoxContainer.new()
	zeile.add_theme_constant_override("separation", 16)
	kasten.add_child(zeile)
	for i in Daten.ARTEN:
		var gruppe := HBoxContainer.new()
		gruppe.add_theme_constant_override("separation", 6)
		gruppe.mouse_filter = Control.MOUSE_FILTER_PASS
		gruppe.add_child(Bauteile.Zeichen.new(i))
		var spalte := VBoxContainer.new()
		spalte.mouse_filter = Control.MOUSE_FILTER_IGNORE
		spalte.add_theme_constant_override("separation", -5)
		spalte.custom_minimum_size.x = 58
		gruppe.add_child(spalte)
		var menge := Bauteile.text_label("", 19, HELL)
		menge.add_theme_font_override("font", _fett)
		var rate := Bauteile.text_label("", 14, MATT)
		spalte.add_child(menge)
		spalte.add_child(rate)
		zeile.add_child(gruppe)
		_vorrat.append({"gruppe": gruppe, "menge": menge, "rate": rate})


func _leiste_bauen() -> void:
	var zeile := HBoxContainer.new()
	zeile.add_theme_constant_override("separation", 6)
	_ankern(zeile, Vector2(1, 0), Vector2(-20, 20), Control.GROW_DIRECTION_BEGIN, Control.GROW_DIRECTION_END)
	_spiel.add_child(zeile)
	_undo_knopf = Button.new()
	_undo_knopf.focus_mode = Control.FOCUS_NONE
	_undo_knopf.modulate = GOLD
	_undo_knopf.pressed.connect(func() -> void: welt.undo())
	zeile.add_child(_undo_knopf)
	var eintraege := {
		"tempo": func() -> void: welt.tempo = welt.tempo % 3 + 1,
		"gitter": func() -> void: welt.gitter_an = not welt.gitter_an,
		"pause": func() -> void:
			if welt.pause:
				welt.pause = false
			else:
				menue_auf(),
	}
	for name_text: String in eintraege:
		var knopf := Button.new()
		knopf.focus_mode = Control.FOCUS_NONE
		knopf.toggle_mode = name_text in ["pause", "gitter"]
		knopf.pressed.connect(eintraege[name_text])
		zeile.add_child(knopf)
		_leiste[name_text] = knopf


func _ziel_bauen() -> void:
	_ziel = PanelContainer.new()
	_ziel.custom_minimum_size.x = 330
	_ankern(_ziel, Vector2(0, 1), Vector2(20, -20), Control.GROW_DIRECTION_END, Control.GROW_DIRECTION_BEGIN)
	_spiel.add_child(_ziel)
	var spalte := VBoxContainer.new()
	spalte.add_theme_constant_override("separation", 8)
	_ziel.add_child(spalte)
	_ziel_inhalt = VBoxContainer.new()
	spalte.add_child(_ziel_inhalt)
	_ziel_knopf = Bauteile.Knopf.new(func() -> void: welt.tun(func() -> bool: return welt.netz.ausbauen(welt.netz.kern)), Color("3f7d58"))
	spalte.add_child(_ziel_knopf)


func _start_bauen() -> void:
	_start = Control.new()
	_start.set_anchors_preset(Control.PRESET_FULL_RECT)
	_start.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wurzel.add_child(_start)
	var logo := Bauteile.text_label("Blobnet", 150, GOLD)
	logo.add_theme_font_override("font", _fett)
	logo.add_theme_color_override("font_shadow_color", Color("8f6a14"))
	logo.add_theme_constant_override("shadow_offset_x", 0)
	logo.add_theme_constant_override("shadow_offset_y", 8)
	_ankern(logo, Vector2(0.5, 0), Vector2(0, 20), Control.GROW_DIRECTION_BOTH, Control.GROW_DIRECTION_END)
	_start.add_child(logo)
	_start_text = Bauteile.text_label("", 22, HELL)
	_ankern(_start_text, Vector2(0.5, 0), Vector2(0, 214), Control.GROW_DIRECTION_BOTH, Control.GROW_DIRECTION_END)
	_start.add_child(_start_text)
	var spalte := VBoxContainer.new()
	spalte.custom_minimum_size.x = 420
	spalte.add_theme_constant_override("separation", 8)
	_ankern(spalte, Vector2(0.5, 1), Vector2(0, -32), Control.GROW_DIRECTION_BOTH, Control.GROW_DIRECTION_BEGIN)
	_start.add_child(spalte)
	_spielen = Bauteile.Knopf.new(func() -> void: welt.los_gehts(), GOLD)
	spalte.add_child(_spielen)
	_reihen(spalte, _start_knoepfe, [["karten", "teile"], ["klang", "sprache"], ["ende"]])


## Legt Menueknoepfe in Reihen an. Texte und Aktionen stehen in _menue.
func _reihen(spalte: Control, knoepfe: Dictionary, reihen: Array) -> void:
	for reihe: Array in reihen:
		var zeile := HBoxContainer.new()
		zeile.add_theme_constant_override("separation", 8)
		spalte.add_child(zeile)
		for was: String in reihe:
			knoepfe[was] = Bauteile.Knopf.new(_menue.bind(was), GOLD if was == "weiter" else KNOPF)
			knoepfe[was].custom_minimum_size.x = 60
			knoepfe[was].size_flags_stretch_ratio = 1.0
			zeile.add_child(knoepfe[was])


func klang_text() -> String:
	return [Daten.t("Music and sounds", "Musik und Geräusche"), Daten.t("Sounds only", "Nur Geräusche"), Daten.t("Silent", "Still")][welt.klang.art]


func _menue(was: String) -> void:
	match was:
		"weiter": menue_zu()
		"stehen":
			menue_zu()
			welt.pause = true
			melden(Daten.t("Time stands still. Press Space to go on", "Die Zeit steht. Weiter geht es mit der Leertaste"), GOLD, 4.0)
		"vonvorn":
			if Time.get_ticks_msec() > _vonvorn_bis:
				_vonvorn_bis = Time.get_ticks_msec() + 4000
			else:
				menue_zu()
				welt.neues_spiel(welt.konto.aktiv, welt.konto.runde)
		"karten": karten_zeigen(welt.konto.runde)
		"teile": lexikon_zeigen(-2)
		"klang": welt.klang_wechseln()
		"sprache": welt.sprache_wechseln()
		"daten": welt.daten_wechseln()
		"titel":
			menue_zu()
			welt.zum_titel()
		"ende": welt.beenden()
	_menue_zeigen()


func _menue_zeigen() -> void:
	var texte := {
		"weiter": Daten.t("Resume", "Weiterspielen"),
		"stehen": Daten.t("Look and build while time stands still", "Umschauen und bauen, Zeit steht"),
		"vonvorn": Daten.t("Sure? This network will be lost", "Sicher? Dieses Netz geht verloren") if Time.get_ticks_msec() < _vonvorn_bis else Daten.t("Start over", "Neu anfangen"),
		"karten": Daten.t("Maps", "Karten"), "teile": Daten.t("All parts", "Alle Bauteile"),
		"klang": klang_text(), "sprache": Daten.t("Deutsch", "English"),
		"daten": Daten.t("Record game data for balancing: ", "Spieldaten fürs Balancing mitschreiben: ") + (Daten.t("on", "an") if welt.spieldaten.an else Daten.t("off", "aus")),
		"titel": Daten.t("Main menu", "Hauptmenü"), "ende": Daten.t("Quit", "Beenden"),
	}
	for knoepfe: Dictionary in [_start_knoepfe, _pause_knoepfe]:
		for was: String in knoepfe:
			knoepfe[was].zeigen([[{"text": texte[was], "farbe": Color("2a2006") if was == "weiter" else HELL, "groesse": 20 if was == "weiter" else 17}]])


func _pause_bauen() -> void:
	_pausemenue = PanelContainer.new()
	_pausemenue.add_theme_stylebox_override("panel", _kasten(KARTE, 22))
	_ankern(_pausemenue, Vector2(0.5, 0.5), Vector2.ZERO, Control.GROW_DIRECTION_BOTH, Control.GROW_DIRECTION_BOTH)
	var spalte := VBoxContainer.new()
	spalte.custom_minimum_size.x = 460
	spalte.add_theme_constant_override("separation", 8)
	_pausemenue.add_child(spalte)
	var kopf := Bauteile.text_label("Pause", 30, HELL)
	kopf.add_theme_font_override("font", _fett)
	_pause_wo = Bauteile.text_label("", 17, MATT)
	for label: Label in [kopf, _pause_wo]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		spalte.add_child(label)
	_reihen(spalte, _pause_knoepfe, [["weiter"], ["stehen"], ["vonvorn"], ["karten", "teile"], ["klang", "sprache"], ["daten"], ["titel", "ende"]])
	_pause_tasten = Bauteile.notiz()
	_pause_tasten.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	spalte.add_child(_pause_tasten)
	_pausemenue.hide()
	_wurzel.add_child(_pausemenue)


func menue_auf() -> void:
	if welt.titel:
		return
	welt._vergessen()
	welt.speichern()
	welt.pause = false
	welt.wartet = true
	_vonvorn_bis = 0
	_pause_texte()
	_menue_zeigen()
	_pausemenue.show()


func menue_zu() -> void:
	_pausemenue.hide()
	welt.wartet = false


func _pause_texte() -> void:
	var konto: RefCounted = welt.konto
	_pause_wo.text = "%s, %s" % [Daten.karten_name(konto.aktiv), Daten.t("core level %d", "Kern-Stufe %d") % welt.netz.kern.stufe]
	if konto.runde > 0:
		_pause_wo.text += ", " + Daten.t(Daten.SCHWER[konto.runde].name[0], Daten.SCHWER[konto.runde].name[1])
	_pause_tasten.text = Daten.t("Keys: Space stops time, 1 to 3 speed, G grid, U upgrade, M move, X demolish, Z undo, N sound, F full screen",
		"Tasten: Leertaste hält die Zeit an, 1 bis 3 Tempo, G Gitter, U ausbauen, M verschieben, X abreißen, Z rückgängig, N Klang, F Vollbild")


## Esc: das oberste Fenster schliessen, sonst das Pausemenue oeffnen
func _zurueck() -> void:
	if _lexikon and _lexikon.visible:
		_lexikon_schliessen()
	elif _welten and _welten.visible:
		_karten_schliessen()
	elif _frage.visible:
		_frage_schliessen()
	elif _pausemenue.visible:
		menue_zu()
	elif welt.titel:
		return
	elif welt.auswahl or not welt.bauplatz.is_empty() or not welt.modus.is_empty() or welt._zieht():
		welt._vergessen()
	else:
		menue_auf()


# --- Ziele der ersten Karten ----------------------------------------------

func _aufgabe_bauen() -> void:
	_aufgabe = PanelContainer.new()
	var stil := _kasten(Color(KARTE, 0.96), 12)
	stil.border_color = GOLD
	stil.border_width_left = 4
	stil.set_corner_radius_all(5)
	_aufgabe.add_theme_stylebox_override("panel", stil)
	_aufgabe.position = Vector2(20, 86)
	_aufgabe.custom_minimum_size.x = 380
	_aufgabe.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_aufgabe.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
			_aufgabe.accept_event()
			tipp_offen = not tipp_offen
			_tipp_uhr = INF)
	_spiel.add_child(_aufgabe)
	var spalte := VBoxContainer.new()
	spalte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spalte.add_theme_constant_override("separation", 4)
	_aufgabe.add_child(spalte)
	var kopf := HBoxContainer.new()
	kopf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spalte.add_child(kopf)
	var titel := Bauteile.text_label("", 19, HELL)
	titel.add_theme_font_override("font", _fett)
	titel.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	titel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var stand := Bauteile.text_label("", 19, GOLD)
	stand.add_theme_font_override("font", _fett)
	kopf.add_child(titel)
	kopf.add_child(stand)
	var tipp := Bauteile.text_label("", 16, Color("c6d2da"))
	tipp.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	spalte.add_child(tipp)
	var fuss := Bauteile.text_label("", 14, MATT)
	spalte.add_child(fuss)
	var balken := ProgressBar.new()
	balken.show_percentage = false
	balken.custom_minimum_size.y = 5
	balken.max_value = 1.0
	balken.step = 0.001
	balken.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for paar: Array in [["background", Color("0e131a")], ["fill", GOLD]]:
		var flach := StyleBoxFlat.new()
		flach.bg_color = paar[1]
		flach.set_corner_radius_all(3)
		balken.add_theme_stylebox_override(paar[0], flach)
	spalte.add_child(balken)
	_aufgabe_teile = {"titel": titel, "stand": stand, "tipp": tipp, "fuss": fuss, "balken": balken}


## Wer lange haengt, bekommt den Tipp von selbst.
func _aufgabe_zeigen(netz: Netz) -> void:
	var a := netz.aufgabe()
	_aufgabe.visible = not a.is_empty()
	if a.is_empty():
		return
	var i: int = netz.lern.i
	var jetzt := Time.get_ticks_msec() / 1000.0
	var fuer := "%d/%d/%d" % [netz.welche, netz.schwer, i]
	if fuer != _tipp_fuer:
		_tipp_fuer = fuer
		tipp_offen = false
		_tipp_uhr = jetzt
	if jetzt - _tipp_uhr > (6.0 if netz.welche == Daten.L_AB and i == 0 else 150.0):
		tipp_offen = true
		_tipp_uhr = INF
	var stand := netz.lern_wert(a)
	var alle: int = netz.land.aufgaben.size()
	_aufgabe_teile.titel.text = Daten.t(a.t[0], a.t[1])
	_aufgabe_teile.stand.text = "%s/%s" % [Daten.zahl(minf(stand[0], stand[1])), Daten.zahl(stand[1])] if stand[1] > 1.0 else Daten.t("%d of %d", "%d von %d") % [i + 1, alle]
	_aufgabe_teile.tipp.text = Daten.t(a.x[0], a.x[1])
	_aufgabe_teile.tipp.visible = tipp_offen
	_aufgabe_teile.fuss.text = Daten.t("Hide tip", "Tipp ausblenden") if tipp_offen else Daten.t("Tip", "Tipp")
	_aufgabe_teile.balken.value = (i + (minf(1.0, stand[0] / stand[1]) if stand[1] > 1.0 else 0.0)) / alle
	_aufgabe.reset_size()


func sprache_zeigen() -> void:
	_start_text.text = Daten.t("Connect, supply, grow", "Verbinden, versorgen, wachsen")
	var stand: Netz = welt.spielstand
	var karte: int = welt.konto.aktiv if stand else Daten.L_AB
	var unten := Daten.karten_name(karte)
	if stand:
		unten += ", " + Daten.t("core level %d", "Kern-Stufe %d") % stand.kern.stufe
	_spielen.zeigen([[{"text": Daten.t("Continue", "Weiterspielen") if stand else Daten.t("Play", "Spielen"), "farbe": Color("2a2006"), "groesse": 26}], [{"text": unten, "farbe": Color("5a4708"), "groesse": 16}]])
	_menue_zeigen()
	if not welt.titel:
		_pause_texte()
	_leiste.pause.text = Daten.t("Menu", "Menü")
	_leiste.gitter.text = Daten.t("Grid", "Gitter")
	_undo_knopf.text = Daten.t("Undo", "Rückgängig")
	_undo_knopf.tooltip_text = Daten.t("Key Z", "Taste Z")
	_leiste.tempo.tooltip_text = Daten.t("Speed (keys 1 to 3)", "Tempo (Tasten 1 bis 3)")
	_leiste.pause.tooltip_text = Daten.t("Pause and menu (Esc). Space only stops time", "Pause und Menü (Esc). Die Leertaste hält nur die Zeit an")
	_leiste.gitter.tooltip_text = Daten.t("Key G", "Taste G")
	_meldezeit = 0.0
	_fenster_stand = ""
	_ziel_stand = ""
	_bauen_stand = ""
	_frisch = 3


# --- Meldungen und Fragen -------------------------------------------------

func melden(text: String, farbe := ROT, sekunden := 2.5) -> void:
	if farbe == ROT:
		welt.klang.geraeusch("fehler")
	_meldung.text = text
	_meldung.add_theme_color_override("font_color", farbe)
	_meldezeit = sekunden


func entwickelt(bereich: int, stufe: int) -> void:
	var text := Daten.t("Researched: %s level %d", "Erforscht: %s Stufe %d") % [Daten.bereich(bereich), stufe]
	if bereich >= Daten.U0 + Daten.U_KAUF:
		text = Daten.t("Developed: %s. Choose for each blob from level 5", "Entwickelt: %s. Wähle je Blob ab Stufe 5") % Daten.bereich(bereich)
	elif bereich >= Daten.U0:
		text = Daten.t("Developed: %s %d. Click a building to add it", "Entwickelt: %s %d. Klick ein Gebäude an und setz es an") % [Daten.bereich(bereich), stufe]
	elif bereich == Daten.GRABEN:
		text = Daten.t("Digging level %d: faster and cheaper", "Graben Stufe %d: schneller und günstiger") % stufe
		for g in Daten.GESTEIN:
			if g.ab == stufe:
				text += Daten.t(", and now through %s", ", und jetzt auch durch %s") % Daten.t(g.name[0].to_lower(), g.name[1])
		if Daten.bagger(stufe) > Daten.bagger(stufe - 1):
			text += Daten.t(". %d rocks at once", ". %d Felsen gleichzeitig") % Daten.bagger(stufe)
	elif bereich == 3:
		text = Daten.t("All lines are now stronger: level %d", "Alle Leitungen sind jetzt stärker: Stufe %d") % stufe
	elif bereich == 2:
		text = Daten.t("All switches are now stronger: level %d", "Alle Weichen sind jetzt stärker: Stufe %d") % stufe
	elif stufe == 1:
		text = Daten.t("You can now build: ", "Du kannst jetzt bauen: ") + Daten.bereich(bereich)
	melden(text, Daten.BAU[Daten.ort(bereich)].farbe, 5.0)


## Karte geschafft: Glueckwunsch und weiter zur naechsten
func fertig_zeigen() -> void:
	var konto: RefCounted = welt.konto
	var alle: Array[int] = konto.liste()
	alle.erase(Daten.W_NR)   # Die Welt ist eine Zusatzkarte, sie steht in keiner Reihe
	var platz := alle.find(konto.aktiv)
	var runde: int = konto.runde
	var naechste := -1
	var text := Daten.t("In %d min.", "In %d min.") % maxi(1, roundi(welt.netz.zeit / 60.0))
	if platz + 1 < alle.size():
		naechste = alle[platz + 1]
		var info: Array = Daten.land(naechste).info
		text += " " + Daten.t("Next up: ", "Als Nächstes: ") + Daten.t(info[0], info[1]) + "."
	elif runde + 1 < Daten.SCHWER.size() and konto.runde_frei(runde + 1):
		runde += 1
		naechste = alle[0]
		text += " " + Daten.t("All big maps done. %s is unlocked!", "Alle großen Karten geschafft. %s ist freigeschaltet!") % Daten.t(Daten.SCHWER[runde].name[0], Daten.SCHWER[runde].name[1])
	elif konto.geschafft(runde) == Daten.KARTEN.size():
		text += " " + Daten.t("You have finished every big map there is.", "Du hast alle großen Karten geschafft, die es gibt.")
	welt._vergessen()
	welt.wartet = true
	for kind in _frage_inhalt.get_children():
		_frage_inhalt.remove_child(kind)
		kind.queue_free()
	var kopf := Bauteile.text_label(Daten.t("%s is done!", "%s ist geschafft!") % Daten.karten_name(konto.aktiv), 26, HELL)
	kopf.add_theme_font_override("font", _fett)
	_frage_inhalt.add_child(kopf)
	var label := Bauteile.text_label(text, 17, MATT)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 440
	_frage_inhalt.add_child(label)
	if naechste >= 0:
		var weiter := Bauteile.Knopf.new(func() -> void:
			_frage_schliessen()
			welt.karte_spielen(naechste, runde), GOLD)
		weiter.name = "weiter"
		weiter.zeigen([[{"text": Daten.karten_name(naechste), "farbe": Color("2a2006"), "groesse": 20}]])
		_frage_inhalt.add_child(weiter)
	var bleiben := Bauteile.Knopf.new(_frage_schliessen)
	bleiben.zeigen([[Daten.t("Stay here", "Hier bleiben")]])
	_frage_inhalt.add_child(bleiben)
	_frage.reset_size()
	_frage.show()


var _welten: Bauteile.Fenster = null
var _welten_wahl := -1            ## aufgeklappte Karte
var _undo_knopf: Button


var _welten_runde := 0
var _welten_neu := -1             ## "Neu anfangen" fragt fuer diese Karte noch einmal nach
var _welten_bis := 0


## Alle Karten einer Runde
func karten_zeigen(runde: int) -> void:
	if _welten == null:
		_welten = Bauteile.Fenster.new(_karten_schliessen)
		_welten.titel.add_theme_font_override("font", _fett)
		_welten.rolle.custom_minimum_size.x = 620
		_ankern(_welten, Vector2(0.5, 0.5), Vector2.ZERO, Control.GROW_DIRECTION_BOTH, Control.GROW_DIRECTION_BOTH)
		_wurzel.add_child(_welten)
	var rollen := _welten.rolle.scroll_vertical if _welten.visible and runde == _welten_runde else -1
	_welten_runde = runde
	welt._vergessen()
	welt.wartet = true
	_welten.titel.text = Daten.t("Maps", "Karten")
	for kind in _welten.inhalt.get_children():
		_welten.inhalt.remove_child(kind)
		kind.queue_free()
	var konto: RefCounted = welt.konto
	var zeile := HBoxContainer.new()
	_welten.inhalt.add_child(zeile)
	var zu := -1
	for r in Daten.SCHWER.size():
		var knopf := Bauteile.Knopf.new(func() -> void:
			_welten_wahl = -1
			karten_zeigen(r), Color("47697d") if r == runde else KNOPF)
		knopf.name = "runde%d" % r
		knopf.disabled = not konto.runde_frei(r)
		if knopf.disabled and zu < 0:
			zu = r
		knopf.zeigen([[Daten.t(Daten.SCHWER[r].name[0], Daten.SCHWER[r].name[1])]])
		zeile.add_child(knopf)
	if zu > 0:
		var notiz := Bauteile.text_label(Daten.t("Finish all {n} maps on {a} to unlock {b}. Done: {x}", "Schaffe alle {n} Karten auf {a}, um {b} freizuschalten. Geschafft: {x}").format({
			"n": Daten.KARTEN.size(), "a": Daten.t(Daten.SCHWER[zu - 1].name[0], Daten.SCHWER[zu - 1].name[1]), "b": Daten.t(Daten.SCHWER[zu].name[0], Daten.SCHWER[zu].name[1]), "x": konto.geschafft(zu - 1)}), 15, MATT)
		notiz.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_welten.inhalt.add_child(notiz)
	var hier_knopf: Control = null
	var davor := -1
	for i: int in konto.liste():
		if i == Daten.L_AB or i == 0 or i == Daten.W_NR:
			var gruppe := Bauteile.text_label(Daten.t("Extra map, one large world", "Zusatzkarte, eine große Welt") if i == Daten.W_NR else Daten.t("Reach core level 10 on each", "Auf jeder zählt Kern-Stufe 10") if i == 0 else Daten.t("New here?", "Neu hier?"), 18, GOLD)
			gruppe.add_theme_font_override("font", _fett)
			_welten.inhalt.add_child(gruppe)
		var knopf := _karte_knopf(i, davor)
		davor = i
		if i == konto.aktiv and (runde == konto.runde or i == Daten.W_NR):
			hier_knopf = knopf
	_welten.show()
	_welten.rolle.custom_minimum_size.y = _wurzel.size.y - 160.0
	for _i in 2:
		await get_tree().process_frame
	if rollen >= 0:
		_welten.rolle.scroll_vertical = rollen
	elif hier_knopf and is_instance_valid(hier_knopf):
		_welten.rolle.ensure_control_visible(hier_knopf)


func _karte_knopf(i: int, davor: int) -> Control:
	var konto: RefCounted = welt.konto
	var runde := _welten_runde
	var o := Daten.land(i)
	var k: Dictionary = konto.eintrag(i, runde)
	var hier: bool = i == konto.aktiv and (runde == konto.runde or i == Daten.W_NR) and not welt.titel
	var knopf := Bauteile.Knopf.new(func() -> void:
		if k.stufe == 0 and not hier:
			_karten_schliessen()
			menue_zu()
			welt.karte_spielen(i, runde)
		else:
			_welten_wahl = -1 if _welten_wahl == i else i
			karten_zeigen(runde), Color("35546a") if hier else KNOPF)
	knopf.name = "karte%d" % i
	knopf.disabled = not konto.frei(i, runde)
	var stand := PackedStringArray()
	if knopf.disabled:
		stand.append(Daten.t("Finish “%s” first", "Schaffe erst „%s“") % Daten.karten_name(davor) if davor >= 0 else Daten.t("locked", "gesperrt"))
	else:
		if hier:
			stand.append(Daten.t("You are here", "Hier bist du"))
		if k.fertig:
			stand.append(Daten.t("done in %d min", "geschafft in %d min") % maxi(1, roundi(k.zeit / 60.0)))
		else:
			stand.append(Daten.t("core level %d", "Kern-Stufe %d") % k.stufe if k.stufe > 0 else Daten.t("new", "neu"))
	var unten := []
	for r: int in o.get("hat", []):
		unten.append({"roh": r, "menge": "", "fehlt": false})
	unten.append({"text": ", ".join(stand), "farbe": GOLD})
	knopf.zeigen([[Daten.karten_name(i)], [{"text": Daten.t(o.info[0], o.info[1]), "farbe": HELL, "breite": 560}], unten], false)
	_welten.inhalt.add_child(knopf)
	if _welten_wahl == i:
		var zeile := HBoxContainer.new()
		_welten.inhalt.add_child(zeile)
		var spielen := Bauteile.Knopf.new(func() -> void:
			_karten_schliessen()
			menue_zu()
			welt.karte_spielen(i, runde), Color("3f7d58"))
		spielen.name = "spielen"
		spielen.zeigen([[Daten.t("Keep playing", "Weiterspielen") if hier else (Daten.t("Play again", "Noch einmal spielen") if i >= Daten.L_AB and i != Daten.W_NR and k.fertig else Daten.t("Play", "Spielen"))]])
		var sicher := _welten_neu == i and Time.get_ticks_msec() < _welten_bis
		var neu := Bauteile.Knopf.new(func() -> void:
			if _welten_neu == i and Time.get_ticks_msec() < _welten_bis:
				_karten_schliessen()
				menue_zu()
				welt.neues_spiel(i, runde)
			else:
				_welten_neu = i
				_welten_bis = Time.get_ticks_msec() + 4000
				karten_zeigen(runde), Color("7a2f3a") if sicher else KNOPF)
		neu.name = "neu"
		neu.zeigen([[Daten.t("Sure? This network will be lost", "Sicher? Dieses Netz geht verloren") if sicher else Daten.t("Start over", "Neu anfangen")]])
		zeile.add_child(spielen)
		zeile.add_child(neu)
	return knopf


func _karten_schliessen() -> void:
	_welten.hide()
	_welten_wahl = -1
	_welten_neu = -1
	welt.wartet = _pausemenue.visible


## Nachschlagewerk mit allen Bauteilen. art = Eintrag, der hervorgehoben wird
func lexikon_zeigen(art: int) -> void:
	if _lexikon == null:
		_lexikon = Bauteile.Fenster.new(_lexikon_schliessen)
		_lexikon.titel.add_theme_font_override("font", _fett)
		_lexikon.rolle.custom_minimum_size.x = 620
		_ankern(_lexikon, Vector2(0.5, 0.5), Vector2.ZERO, Control.GROW_DIRECTION_BOTH, Control.GROW_DIRECTION_BOTH)
		_wurzel.add_child(_lexikon)
	_lexikon.titel.text = Daten.t("All parts", "Alle Bauteile")
	for kind in _lexikon.inhalt.get_children():
		_lexikon.inhalt.remove_child(kind)
		kind.queue_free()
	var ziel: Control = null
	for eintrag: int in Daten.LEXIKON:
		var kasten := PanelContainer.new()
		kasten.add_theme_stylebox_override("panel", _kasten(KNOPF if eintrag == art else Color(KNOPF, 0.0), 8))
		var zeile := HBoxContainer.new()
		zeile.add_theme_constant_override("separation", 14)
		kasten.add_child(zeile)
		var bereich := 3 if eintrag < 0 else (1 if eintrag == Daten.SAMMLER else 0)
		var bild := Bauteile.Bild.new(eintrag if bereich == 0 else Daten.KNOTEN, bereich)
		bild.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		zeile.add_child(bild)
		var spalte := VBoxContainer.new()
		spalte.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		spalte.add_theme_constant_override("separation", 0)
		zeile.add_child(spalte)
		var kopf := Bauteile.text_label(_art_name(eintrag), 18, HELL)
		kopf.add_theme_font_override("font", _fett)
		spalte.add_child(kopf)
		var text := Bauteile.notiz()
		text.text = Daten.t(Daten.LEXIKON[eintrag][0], Daten.LEXIKON[eintrag][1])
		if Daten.FORM.has(eintrag):
			text.text += Daten.t(" Covers %d cells; lines can start and end at any of them.", " Belegt %d Felder; Leitungen können an jedem davon hängen.") % Daten.FORM[eintrag].size()
			if Netz.dreht(eintrag):
				text.text += Daten.t(" You can rotate it for free.", " Drehen kostet nichts.")
		text.add_theme_font_size_override("font_size", 16)
		spalte.add_child(text)
		_lexikon.inhalt.add_child(kasten)
		if eintrag == art:
			ziel = kasten
	_lexikon.rolle.custom_minimum_size.y = _wurzel.size.y - 160.0
	_lexikon.show()
	welt.wartet = true
	await get_tree().process_frame
	await get_tree().process_frame
	_lexikon.rolle.scroll_vertical = int(ziel.position.y) if ziel else 0


func _lexikon_schliessen() -> void:
	_lexikon.hide()
	welt.wartet = _pausemenue.visible


func _art_name(art: int) -> String:
	match art:
		-1: return Daten.t("Line", "Leitung")
		Daten.KERN: return Daten.t("Core", "Kern")
		Daten.SAMMLER: return Daten.t("Collector", "Sammler")
	return Daten.t(Daten.BAU[art].name[0], Daten.BAU[art].name[1])


func _frage_schliessen() -> void:
	_frage.hide()
	welt.wartet = false


## Schiebt die Karte zur Seite, falls ein Fenster den gewaehlten Blob verdeckt.
func freistellen() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var fenster := _bauen if _bauen.visible else _fenster
	var feld := Vector2.INF
	if not welt.bauplatz.is_empty():
		feld = welt.bauplatz.get("feld", welt.bauplatz.get("stelle", Vector2.INF))
		if welt.bauplatz.has("blob"):
			feld = welt.bauplatz.blob.feld
	elif welt.auswahl is Netz.Blob:
		feld = welt.auswahl.feld
	if feld == Vector2.INF or not fenster.visible:
		return
	var ort: Vector2 = welt.get_canvas_transform() * (feld * welt.FELD)
	var platz: float = 70.0 * welt.kamera.zoom.x
	var flaeche := fenster.get_global_rect().grow(platz)
	if flaeche.has_point(ort):
		welt.kamera.verschieben(Vector2(ort.x - flaeche.position.x, 0))


# --- Laufend --------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_maus = event.position
	if not event is InputEventMouseMotion or event.button_mask != 0:
		_frisch = 3
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_zurueck()


## Sofort und ohne Wartezeit: Name des Rohstoffs unter der Maus, in Fenstern, oben und bei Vorkommen auf der Karte
func _schild_zeigen() -> void:
	var maus := _maus
	var name_text := ""
	if not welt.titel and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		var ueber := get_viewport().gui_get_hovered_control()
		if ueber:
			name_text = Bauteile.rohstoff_unter(ueber, maus)
		else:
			name_text = welt.vorkommen_unter_maus()
	_schild.visible = name_text != ""
	if _schild.visible:
		_schild.text = name_text
		_schild.reset_size()
		var platz := _wurzel.size - _schild.size
		_schild.position = Vector2(clampf(maus.x + 14, 6, platz.x - 6), maus.y + 22 if maus.y + 22 < platz.y else maus.y - _schild.size.y - 8)


func _process(delta: float) -> void:
	_schild_zeigen()
	_spiel.visible = not welt.titel
	_start.visible = welt.titel
	_schleier.visible = _pausemenue.visible or _frage.visible or (_welten != null and _welten.visible) or (_lexikon != null and _lexikon.visible)
	if _pausemenue.visible and _vonvorn_bis > 0 and Time.get_ticks_msec() > _vonvorn_bis:
		_vonvorn_bis = 0
		_menue_zeigen()
	if welt.titel:
		return
	var netz: Netz = welt.netz
	_meldezeit -= delta
	_meldung.modulate.a = clampf(_meldezeit * 2.0, 0.0, 1.0)
	_takt -= delta
	_frisch -= 1
	if _takt > 0.0 and _frisch < 0 and _gezeigt == welt.auswahl:
		return
	if _gezeigt != welt.auswahl:
		_gezeigt = welt.auswahl
		_frisch = 3
	_takt = 0.08
	for i in Daten.ARTEN:
		var feld := _vorrat[i]
		feld.gruppe.visible = netz.kennt(i)
		feld.menge.text = Daten.kurz(netz.vorrat[i])
		feld.menge.modulate = GOLD if netz.vorrat[i] >= netz.fassungsvermoegen() - 0.5 else Color.WHITE
		feld.rate.text = "+%s/s" % Daten.zahl(snappedf(netz.rate[i], 0.1))
	_leiste.tempo.text = "%d×" % welt.tempo
	_leiste.pause.set_pressed_no_signal(welt.pause)
	_leiste.pause.text = Daten.t("Go on", "Weiter") if welt.pause else Daten.t("Menu", "Menü")
	_leiste.gitter.set_pressed_no_signal(welt.gitter_an)
	_undo_knopf.visible = welt.undo_geht()
	var hinweis := _hinweis_text(netz)
	_aufgabe_zeigen(netz)
	if not netz.lern.is_empty() and welt.modus.is_empty() and (_ziele.is_empty() or (_ziele[0] is Netz.Blob and _ziele[0].art == Daten.LABOR)):
		hinweis = ""   # Auf den ersten Karten fuehren die Aufgaben.
		_ziele = []
	_hinweis.visible = hinweis != ""
	var klickbar := 0 if _ziele.is_empty() else 1
	if _hinweis.get_theme_stylebox("normal") != _hinweis_kasten[klickbar]:
		_hinweis.add_theme_stylebox_override("normal", _hinweis_kasten[klickbar])
		_hinweis.mouse_filter = Control.MOUSE_FILTER_STOP if klickbar else Control.MOUSE_FILTER_IGNORE
		_hinweis.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if klickbar else Control.CURSOR_ARROW
	if _hinweis.text != hinweis:
		_hinweis.text = hinweis
		# Lange Hinweise umbrechen, damit sie zwischen Ziel und Fenster passen.
		var breite := _hinweis.get_theme_font("font").get_string_size(hinweis, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 40.0
		_hinweis.custom_minimum_size.x = minf(breite, HINWEIS_BREITE)
	_ziel.visible = netz.kern.stufe < Daten.MAX and netz.blobs.size() > 2 and not netz.ausbau_preis(netz.kern).is_empty()
	if _ziel.visible:
		_ziel_zeigen(netz)
	var platz: float = _wurzel.size.y - 170.0
	_bauen.visible = not welt.bauplatz.is_empty()
	if _bauen.visible:
		_bauen_zeigen(netz)
		_bauen.anpassen(platz)
	_setzen.visible = not welt.modus.is_empty()
	if _setzen.visible:
		_setzen_zeigen(netz)
		_setzen.anpassen(platz)
	_fenster.visible = welt.auswahl != null and not _bauen.visible
	if _fenster.visible:
		_fenster_zeigen(netz, welt.auswahl)
		_fenster.anpassen(platz)


func _graben_zeigen(netz: Netz) -> void:
	var felder: Array = welt.modus.zellen.keys().filter(func(feld: Vector2) -> bool: return netz.gestein.has(feld))
	var preis := Daten.leer()
	var dauer := 0.0
	var arten := {}
	for feld: Vector2 in felder:
		preis = Daten.plus(preis, netz.grab_preis(feld))
		dauer += netz.grab_dauer(feld)
		arten[netz.gestein[feld]] = true
	dauer /= (1.0 + netz.waerme) * clampi(felder.size(), 1, Daten.bagger(netz.tech[Daten.GRABEN]))
	var nummern := arten.keys()
	nummern.sort()
	_setzen.titel.text = Daten.t("Dig out 1 rock", "1 Felsen ausgraben") if felder.size() == 1 else Daten.t("Dig out %d rocks", "%d Felsen ausgraben") % felder.size()
	_grab_info.text = Daten.t("Click rocks or swipe across them.", "Klick Felsen an oder streich darüber.")
	if not felder.is_empty():
		_grab_info.text = ", ".join(nummern.map(func(h: int) -> String: return Daten.t(Daten.GESTEIN[h].name[0], Daten.GESTEIN[h].name[1]))) \
			+ ". " + Daten.t("Takes about", "Dauert etwa") + " " + Daten.dauer(dauer) + (Daten.t(". Paid rock by rock.", ". Bezahlt wird Fels für Fels.") if felder.size() > 1 else ".")
	_setz_bauen.disabled = felder.is_empty()
	_setz_bauen.zeigen([[Daten.t("Dig", "Graben")] + _preis(netz, preis)])
	_setz_drehen.hide()


func _setzen_zeigen(netz: Netz) -> void:
	_grab_info.visible = welt.modus.art == "graben"
	if _grab_info.visible:
		_graben_zeigen(netz)
		return
	var preis: Array[float] = welt.setz_preis()
	_setzen.titel.text = Daten.bereich(Daten.U0 + welt.modus.anbau) if welt.modus.has("anbau") else _art_name(welt.modus.bau)
	_setz_bauen.disabled = not netz.bezahlbar(preis) or welt.modus.has("zug")
	var schiebt: bool = welt.modus.has("schiebt")
	_setz_bauen.zeigen([[(Daten.t("Leave it here", "Hier lassen") if preis.max() <= 0.0 else Daten.t("Move", "Verschieben")) if schiebt else (Daten.t("Convert", "Umbauen") if welt.modus.get("wandelt") else Daten.t("Build", "Bauen"))] + _preis(netz, preis)])
	_setz_drehen.visible = not schiebt and Netz.dreht(welt.modus.bau)
	_setz_drehen.zeigen([[Daten.t("Rotate", "Drehen")]])


func _hinweis_text(netz: Netz) -> String:
	_ziele = []
	if welt.modus.has("anbau"):
		return Daten.t("Drag the add-on to a free cell next to the building, then click Build.", "Zieh den Anbau auf ein freies Feld neben dem Gebäude und klick dann auf Bauen.")
	if welt.modus.has("schiebt"):
		return Daten.t("Drag it to a green dot, then click Move. Its lines and add-ons come along.", "Zieh es auf einen grünen Punkt und klick dann auf Verschieben. Leitungen und Anbauten kommen mit.")
	if welt.modus.get("leitung"):
		return Daten.t("Drag the part along the line, or click Build if it is already right.", "Zieh das Teil an der Leitung entlang oder klick auf Bauen, wenn es schon richtig liegt.")
	if welt.modus.get("wandelt"):
		return Daten.t("Drag it to a green dot and turn it as you like, then click Convert. Its lines come along.", "Zieh es auf einen grünen Punkt, dreh es, wie du magst, und klick dann auf Umbauen. Die Leitungen kommen mit.")
	if welt.modus.get("art") == "graben":
		return ""
	if not welt.modus.is_empty():
		return Daten.t("Drag it to where you want it, or click Build if it is already right.", "Zieh es dorthin, wo es stehen soll, oder klick auf Bauen, wenn es schon richtig liegt.")
	var blobs := netz.blobs.values()
	if blobs.size() == 1:
		return Daten.t("Drag from the yellow core to a green moss deposit.", "Zieh mit der Maus vom gelben Kern auf ein grünes Moos-Vorkommen.")
	var gibt := func(regel: Callable) -> bool: return blobs.any(regel)
	_ziele = blobs.filter(func(b: Netz.Blob) -> bool: return not b.verbunden())
	if _ziele:
		return Daten.t("Grey blobs are not connected to the core. Drag a line to them.", "Graue Blobs sind nicht mit dem Kern verbunden. Zieh eine Leitung zu ihnen.")
	if netz.welt() and blobs.size() >= 3 and netz.graben.is_empty() and netz.grab_plan.is_empty() and netz.freie.size() < 6:
		return Daten.t("Solid rock all around. Click a rock to dig, then drag across more of them. Coloured specks show what lies behind.", "Ringsum ist alles Fels. Klick einen Felsen an, um zu graben, und zieh dann über weitere. Farbige Splitter verraten, was dahinter liegt.")
	if netz.kern.stufe == 1 and not gibt.call(func(b: Netz.Blob) -> bool: return b.roh == Daten.KRISTALL):
		if netz.welt():
			return Daten.t("You need crystal. Look for blue specks in the rock and dig towards them.", "Du brauchst Kristall. Such blaue Splitter im Fels und grab dich dorthin.")
		if blobs.size() < 6:
			return Daten.t("Collect more: drag from the core, or drag on from a collector to the next deposit. A switch then appears in its line.", "Sammle mehr: Zieh vom Kern oder von einem Sammler weiter zum nächsten Vorkommen. In seiner Leitung entsteht dann eine Weiche.")
		return Daten.t("Drag further than a line reaches, and nodes appear in between. That gets you to the blue crystals.", "Zieh weiter, als eine Leitung reicht, dann entstehen Knoten dazwischen. So erreichst du die blauen Kristalle.")
	var zentren := netz.zentren()
	if zentren.is_empty():
		return Daten.t("Drag to an empty cell and pick a research center. That is where you research new levels.",
			"Zieh auf ein leeres Feld und wähle ein Forschungszentrum. Dort erforschst du neue Stufen.")
	var ohne_projekt := zentren.all(func(b: Netz.Blob) -> bool: return b.projekt.is_empty())
	if ohne_projekt and range(netz.tech.size()).all(func(i: int) -> bool: return netz.tech[i] == Netz.anfang(i)):
		_ziele = zentren
		return Daten.t("Click your pink research center and start researching.", "Klick auf dein rosa Forschungszentrum und starte eine Forschung.")
	if netz.kern.stufe < Daten.MAX and not netz.passt(netz.ausbau_preis(netz.kern)):
		return Daten.t("The next core level costs more than the core can hold. Empty a deposit: it becomes a cavern and gives room. A burner speeds that up.",
			"Die nächste Kern-Stufe kostet mehr, als der Kern fasst. Leere ein Vorkommen: Es wird zur Kaverne und gibt Platz. Mit einem Verbrenner geht das schneller.")
	_ziele = blobs.filter(func(b: Netz.Blob) -> bool: return b.stau > 0.5) + netz.leitungen.filter(func(l: Netz.Leitung) -> bool: return l.stau > 0.5)
	if _ziele:
		var weichen := _ziele.filter(func(x: RefCounted) -> bool: return x is Netz.Blob and x.art == Daten.WEICHE)
		var linien := _ziele.filter(func(x: RefCounted) -> bool: return x is Netz.Leitung)
		if weichen:
			_ziele = weichen
			return Daten.t("A red switch is a bottleneck: develop “Switch throughput” in a development center.", "Eine rote Weiche ist ein Engpass: Entwickle „Weichen-Durchsatz“ in einem Entwicklungszentrum.")
		if linien:
			_ziele = linien
			return Daten.t("A red line is a bottleneck: develop “Lines” in a development center, put a press before it or lay a second one.", "Eine rote Leitung ist ein Engpass: Entwickle „Leitungen“ in einem Entwicklungszentrum, setz eine Presse davor oder leg eine zweite.")
		return Daten.t("Red means bottleneck: upgrade this building.", "Rot heißt Engpass: Bau dieses Gebäude aus.")
	_ziele = blobs.filter(func(b: Netz.Blob) -> bool: return netz.spez_waehlbar(b) and b.bau.is_empty())
	if _ziele.size() > 1:
		return Daten.t("%d blobs can be specialised. Click here to go to the next one.", "%d Blobs können sich spezialisieren. Klick hier, um zum nächsten zu springen.") % _ziele.size()
	if _ziele:
		return Daten.t("A blob can be specialised. Click here to go there.", "Ein Blob kann sich spezialisieren. Klick hier, um hinzuspringen.")
	_ziele = blobs.filter(func(b: Netz.Blob) -> bool: return b.ist_giesserei() and not b.eingaenge_ok)
	if _ziele:
		return Daten.t("A foundry needs each ingredient on its own line.", "Eine Gießerei braucht für jede Zutat eine eigene Leitung.")
	_ziele = blobs.filter(func(b: Netz.Blob) -> bool: return b.art == Daten.SAMMLER and b.w[b.roh] == INF and b.g[b.roh] == INF and b.v[b.roh] == INF)
	if _ziele:
		return Daten.t("A collector has no way to deliver. A factory or a blocked direction is in the way.", "Ein Sammler kann nicht liefern. Eine Fabrik oder eine gesperrte Richtung ist im Weg.")
	for b: Netz.Blob in netz.blobs.values():
		if b.ist_fabrik() and b.schlacke >= Daten.S_VOLL - 1.0:
			_ziele = [b]
			for o: Netz.Blob in netz.blobs.values():
				if o.art == Daten.OFEN and netz.gestaut(o) and o.f[Daten.GRANULAT] == INF and o.v[Daten.GRANULAT] == INF:
					_ziele = [o]
					return Daten.t("Granulate is piling up and stops a factory. Connect the slag works to a collector or a burner with a slag pipe.", "Granulat staut sich und hält eine Fabrik an. Verbinde die Aufbereitung mit einem Schlackerohr mit einem Sammler oder einem Verbrenner.") if o.w[Daten.GRANULAT] == INF else Daten.t("Deposits are full, so granulate piles up and stops a factory. A burner on the slag works takes the surplus.", "Die Vorkommen sind voll. Granulat staut sich und hält eine Fabrik an. Ein Verbrenner an der Aufbereitung nimmt den Überschuss.")
			if b.w[Daten.SCHLACKE] < INF:
				return Daten.t("A factory keeps stopping: It makes more slag than you process. Upgrade the slag works or add a second one.", "Eine Fabrik stockt: Sie macht mehr Schlacke, als du aufbereitest. Bau die Aufbereitung aus oder nimm eine zweite dazu.")
			if netz.frei(Daten.OFEN):
				return Daten.t("A factory is full of slag and has stopped. Connect it to a slag works with a slag pipe.", "Eine Fabrik ist voller Schlacke und steht. Verbinde sie mit einem Schlackerohr mit einer Aufbereitung.")
			return Daten.t("A factory is full of slag and has stopped. Research the slag works.", "Eine Fabrik ist voller Schlacke und steht. Erforsche die Aufbereitung.")
	if netz.kern.stufe >= 5 and ohne_projekt and not netz.frei(Daten.OFEN) and gibt.call(func(b: Netz.Blob) -> bool: return b.art == Daten.SAMMLER and b.hoehle):
		return Daten.t("Deposits run dry. Research the slag works: slag from factories can refill them forever.", "Vorkommen werden leer. Erforsche die Aufbereitung: Schlacke aus Fabriken kann sie endlos wieder auffüllen.")
	if netz.kern.stufe < Daten.MAX:
		var gefordert := netz.ausbau_preis(netz.kern)
		for p in range(Daten.HARZ, Daten.ARTEN):
			if not gefordert.is_empty() and gefordert[p] > 0.0 and not gibt.call(func(b: Netz.Blob) -> bool: return b.ist_fabrik() and b.produkt() == p):
				return _fabrik_hinweis(netz, p)
	if netz.kern.stufe >= 2 and netz.gibt_bau(Daten.FORSCHER) and netz.zentren(Daten.FORSCHER).is_empty():
		return Daten.t("Build a development center. It makes all your lines and switches stronger at once.", "Bau ein Entwicklungszentrum. Es macht alle deine Leitungen und Weichen auf einmal stärker.")
	if netz.kern.stufe >= 2 and netz.sicht.is_empty():
		if netz.welt():
			return Daten.t("A watchtower looks through the rock. Then you know where digging pays off.", "Ein Spähturm blickt durch den Fels. Dann weißt du, wohin sich das Graben lohnt.")
		return Daten.t("A watchtower near the edge clears the fog. Rich deposits are hidden there.", "Ein Spähturm am Rand lichtet den Nebel. Dort liegen ergiebige Vorkommen.")
	return ""


## Klick auf den Hinweis: zum naechstgelegenen Ziel, danach reihum
func _hinweis_folgen() -> void:
	if _ziele.is_empty():
		return
	var i := _ziele.find(_letztes_ziel)
	var ziel: RefCounted = _ziele[(i + 1) % _ziele.size()]
	if i < 0:
		for o: RefCounted in _ziele:
			if welt.kamera.position.distance_to(welt.mitte_von(o) * welt.FELD) < welt.kamera.position.distance_to(welt.mitte_von(ziel) * welt.FELD):
				ziel = o
	_letztes_ziel = ziel
	welt.hin_zu(ziel)


## Faehrt die Karte so, dass die Stelle mitten im freien Platz neben dem Fenster liegt
func hinfahren(ort: Vector2) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var groesse := _wurzel.size
	var frei := _fenster.get_global_rect().position.x if _fenster.visible else groesse.x
	var zoom := maxf(welt.kamera.zoom.x, 0.6)
	welt.kamera.fliegen(ort + Vector2((groesse.x - frei) / 2.0 / zoom, 0), zoom)


func _fabrik_hinweis(netz: Netz, produkt: int) -> String:
	for art: int in Daten.REZEPTE:
		var q: Array = Daten.REZEPTE[art]
		if q[2] == produkt:
			var gebaeude: String = Daten.t(Daten.BAU[art].name[0].to_lower(), Daten.BAU[art].name[1])
			if not netz.frei(art):
				return Daten.t("The next core level needs %s: research the %s first.", "Die nächste Kern-Stufe braucht %s: Erforsche zuerst die %s.") % [Daten.roh(produkt), gebaeude]
			return Daten.t("The next core level needs %s: build a %s and feed it %s and %s.", "Die nächste Kern-Stufe braucht %s: Bau eine %s und versorge sie mit %s und %s.") \
				% [Daten.roh(produkt), gebaeude, Daten.roh(q[0]), Daten.roh(q[1])]
	return ""


var _ziel_stand := ""


func _ziel_zeigen(netz: Netz) -> void:
	var preis := netz.ausbau_preis(netz.kern)
	var passt := netz.passt(preis)
	var bau: Dictionary = netz.kern.bau
	var teile := []
	for i in Daten.ARTEN:
		if preis[i] > 0.0 and bau.is_empty():
			teile.append({"roh": i, "menge": "%s / %s" % [Daten.kurz(minf(netz.vorrat[i], preis[i])), Daten.kurz(preis[i])], "fehlt": netz.vorrat[i] < preis[i]})
	var rechts := Daten.t("Core holds ", "Kern fasst ") + Daten.kurz(netz.fassungsvermoegen())
	if not bau.is_empty():
		rechts = Daten.t("Upgrading, ", "Umbau, ") + Daten.dauer(bau.rest)
	_ziel_knopf.visible = not netz.kern.folge.has(-1) and passt and netz.bezahlbar(preis) and bau.is_empty() and not netz.spez_fehlt(netz.kern)
	_ziel_knopf.zeigen([[Daten.t("Upgrade the core", "Kern ausbauen")]])
	var stand := str(teile, rechts, passt, netz.kern.stufe)
	if stand == _ziel_stand:
		return
	_ziel_stand = stand
	for kind in _ziel_inhalt.get_children():
		_ziel_inhalt.remove_child(kind)
		kind.queue_free()
	var kopf := HBoxContainer.new()
	var links := Bauteile.text_label(Daten.t("Core level %d", "Kern-Stufe %d") % (netz.kern.stufe + 1), 17, HELL)
	links.add_theme_font_override("font", _fett)
	links.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kopf.add_child(links)
	kopf.add_child(Bauteile.text_label(rechts, 15, MATT))
	_ziel_inhalt.add_child(kopf)
	if not bau.is_empty():
		return
	_ziel_inhalt.add_child(Bauteile.teile_zeile(teile, false))
	if not passt:
		var notiz := Bauteile.notiz()
		notiz.text = Daten.t("The core is too small for this. Caverns give it room.", "Dafür ist der Kern zu klein. Kavernen geben ihm Platz.")
		_ziel_inhalt.add_child(notiz)


func _preis(netz: Netz, preis: Array[float]) -> Array:
	var teile := []
	for i in preis.size():
		if preis[i] > 0.0:
			teile.append({"roh": i, "menge": Daten.kurz(preis[i]), "fehlt": netz.vorrat[i] < preis[i]})
	return teile


# --- Bauauswahl -----------------------------------------------------------

var _bau_knoepfe: Dictionary = {}
var _bauen_stand := ""


var _bau_reiter: Bauteile.Reiter
var _bau_notiz: Label
var _bau_forschen: HFlowContainer


## Laesst sich diese Art hier anschliessen?
func _passt_hin(netz: Netz, platz: Dictionary, art: int) -> bool:
	if platz.has("leitung"):
		return netz.einsetzbar(platz.leitung).has(art)
	if not platz.has("feld"):
		return art != Daten.KNOTEN and Daten.eigen(art) == 0 and art != Daten.BRENNER
	var rohr := netz.linie_zu(platz.von, null, art)
	return netz.art_fehler(platz.von, null, art) == "" and netz.belegt(platz.von, rohr) < netz.ports(platz.von, rohr)


func _bauen_zeigen(netz: Netz) -> void:
	if _bau_knoepfe.is_empty():
		_bau_reiter = Bauteile.Reiter.new()
		_bauen.inhalt.add_child(_bau_reiter)
		for gruppe in Daten.GRUPPEN:
			for art: int in gruppe.arten:
				_bau_knoepfe[art] = Bauteile.Knopf.new(func() -> void: welt.gebaeude_bauen(art), KNOPF, Bauteile.Bild.new(Daten.FABRIK if art == Daten.DURCHLASS else art))
				_bauen.inhalt.add_child(_bau_knoepfe[art])
		_bau_notiz = Bauteile.notiz()
		_bauen.inhalt.add_child(_bau_notiz)
		_bau_forschen = HFlowContainer.new()
		_bauen.inhalt.add_child(_bau_forschen)
		for art: int in _bau_knoepfe:
			var knopf := Button.new()
			knopf.focus_mode = Control.FOCUS_NONE
			knopf.set_meta("art", art)
			knopf.pressed.connect(func() -> void: welt.forschen(art + 3))
			_bau_forschen.add_child(knopf)
	_bauen.titel.text = Daten.t("What do you want to build?", "Was willst du bauen?")
	var platz: Dictionary = welt.bauplatz
	var leitung := Daten.leer()
	if platz.has("feld"):
		leitung = netz.leitung_preis(Netz.abstand(netz.punkt(platz.von, platz.vi), platz.feld))
	var da := _bau_knoepfe.keys().filter(func(art: int) -> bool: return netz.frei(art) and art != Daten.DURCHLASS and _passt_hin(netz, platz, art))
	_bau_reiter.visible = da.size() > 5   # Bei wenig Auswahl reicht eine Liste.
	_bau_reiter.zeigen(range(4).map(func(g: int) -> bool: return da.any(func(a: int) -> bool: return Daten.gruppe(a) == g)))
	var spaeter: Array[int] = []
	for art: int in _bau_knoepfe:
		var knopf: Bauteile.Knopf = _bau_knoepfe[art]
		var o: Dictionary = Daten.BAU[art]
		var hier := not _bau_reiter.visible or Daten.gruppe(art) == _bau_reiter.wahl
		knopf.visible = hier and da.has(art)
		if hier and not netz.frei(art) and netz.gibt_bau(art) and o.ab <= netz.kern.stufe and art != Daten.SCHLACKEKNOTEN:
			spaeter.append(art)
		if not knopf.visible:
			continue
		var preis := Daten.plus(netz.art_preis(art), leitung)
		var raum := true
		if Daten.FORM.has(art):
			var orte: Dictionary = platz.get_or_add("orte", {})
			if not orte.has(art):
				orte[art] = welt.setz_ort(platz, art)
			raum = orte[art] != Vector2.INF
		knopf.disabled = not raum or not netz.bezahlbar(preis)
		var kosten := _preis(netz, preis) if raum else [{"text": netz.zu_eng(art), "farbe": GOLD, "breite": 262}]
		if not netz.passt(preis):
			kosten.append(_zu_klein())
		knopf.zeigen([[Daten.t(o.name[0], o.name[1])], [{"text": Daten.t(o.info[0], o.info[1]), "breite": 262}], kosten], false)
	_bau_notiz.visible = not spaeter.is_empty()
	_bau_notiz.text = Daten.t("Research first:", "Erst erforschen:")
	for knopf: Button in _bau_forschen.get_children():
		knopf.visible = spaeter.has(knopf.get_meta("art"))
		knopf.text = _art_name(knopf.get_meta("art"))


func _zu_klein() -> Dictionary:
	return {"text": Daten.t("core too small", "Kern zu klein"), "farbe": GOLD}


# --- Fenster fuer den gewaehlten Blob oder die Leitung --------------------

var _fenster_stand := ""
var _fenster_knoepfe: Dictionary = {}
var _labor_reiter := 0
var _lexikon: Bauteile.Fenster = null


## Baut die Bausteine des Fensters neu, wenn etwas anderes ausgewaehlt ist oder sich die Art geaendert hat.
## Danach werden nur noch Texte ausgetauscht, damit kein Klick verloren geht.
func _fenster_zeigen(netz: Netz, ding: RefCounted) -> void:
	var gerade_leitung := ding is Netz.Leitung
	var art: int = -1 if gerade_leitung else ding.art
	var nachbarn: int = 0 if gerade_leitung else ding.leitungen.size()
	var stand := str(ding.get_instance_id(), art, ding.spez, netz.spez_waehlbar(ding), ding is Netz.Blob and ding.hoehle, ding.stufe, netz.kern.stufe >= Daten.S_KERN, netz.frei(Daten.OFEN), Daten.sprache,
		_ab_stand(netz, ding), _up_reihen(netz, ding), _teilbar(netz, ding) if not gerade_leitung else -1, nachbarn if art == Daten.WEICHE else 0, _bekannte(netz).size() if art == Daten.WEICHE else 0)
	if stand != _fenster_stand:
		_fenster_stand = stand
		_fenster_bauen(netz, ding, art)
	_fenster_fuellen(netz, ding, art)


func _bekannte(netz: Netz) -> Array[int]:
	var liste: Array[int] = []
	for i in Daten.ARTEN:
		if netz.kennt(i):
			liste.append(i)
	return liste


func _fenster_bauen(netz: Netz, ding: RefCounted, art: int) -> void:
	for kind in _fenster.inhalt.get_children():
		_fenster.inhalt.remove_child(kind)
		kind.queue_free()
	_fenster_knoepfe = {}
	var werte := GridContainer.new()
	werte.columns = 2
	werte.add_theme_constant_override("h_separation", 14)
	werte.add_theme_constant_override("v_separation", 1)
	_fenster.inhalt.add_child(werte)
	_fenster_knoepfe["werte"] = werte
	if art == Daten.LABOR or art == Daten.FORSCHER:
		var laeuft := HBoxContainer.new()
		_fenster.inhalt.add_child(laeuft)
		_fenster_knopf("projekt", func() -> void: pass, KNOPF, laeuft)
		_fenster_knopf("projekt_ab", func() -> void: _abgebrochen(welt.tun(func() -> bool: return welt.netz.forschung_abbrechen(ding))), Color("7a2f3a"), laeuft)
		_fenster_knoepfe.projekt_ab.size_flags_horizontal = Control.SIZE_SHRINK_END
		_fenster_knoepfe.projekt_ab.zeigen([[Daten.t("Cancel", "Abbrechen")]])
		_folge_bauen("plan")
		_fenster_knoepfe["reiter"] = Bauteile.Reiter.new(_labor_reiter, func(i: int) -> void: _labor_reiter = i)
		_fenster.inhalt.add_child(_fenster_knoepfe.reiter)
		for i in Daten.alle_themen().filter(func(n: int) -> bool: return Daten.ort(n) == art):
			var bild_art: int = Daten.UPS[i - Daten.U0].a[0] if i >= Daten.U0 else i - 3 if i >= Daten.ERSTES_GEBAEUDE else (Daten.WEICHE if i == 2 else Daten.KNOTEN)
			var bild := Bauteile.Bild.new(bild_art, (1 if bild_art == Daten.SAMMLER else 0) if i >= Daten.U0 else (i if i < Daten.ERSTES_GEBAEUDE and i != 2 else 0))
			var knopf := Bauteile.Knopf.new(func() -> void: welt.tun(func() -> bool: return welt.netz.planen(ding, i)), KNOPF, bild)
			_fenster.inhalt.add_child(knopf)
			_fenster_knoepfe["bereich%d" % i] = knopf
		_fenster_knoepfe["notiz"] = Bauteile.notiz()
		_fenster.inhalt.add_child(_fenster_knoepfe.notiz)
	_fenster_knopf("ausbau", func() -> void: welt.ausbauen(), Color("3f7d58"))
	_fenster_knopf("abbruch", func() -> void: _abgebrochen(welt.tun(func() -> bool: return welt.netz.abbrechen(ding))), Color("7a2f3a"))
	_fenster_knoepfe.abbruch.zeigen([[Daten.t("Cancel upgrade", "Umbau abbrechen")]])
	_folge_bauen("folge")
	if _ab_stand(netz, ding):
		_ab_bauen(netz, ding)
	if netz.spez_waehlbar(ding):
		_spez_bauen(ding)
	_ups_bauen(ding, _up_reihen(netz, ding))
	if art >= 0 and _teilbar(netz, ding) >= 0:
		_teilung_bauen(ding, _teilbar(netz, ding))
	_fenster_knopf("wasist", func() -> void: lexikon_zeigen(art))
	_fenster_knoepfe.wasist.zeigen([[Daten.t("What does this do?", "Was macht das?")]])
	if ding is Netz.Leitung and ding.k != Daten.L_SCHUB:
		var zeile_r := HBoxContainer.new()
		_fenster.inhalt.add_child(zeile_r)
		_fenster_knopf("hin", func() -> void: welt.tun(func() -> bool:
			welt.netz.richtung(ding, ding.a)
			return true), KNOPF, zeile_r)
		_fenster_knopf("her", func() -> void: welt.tun(func() -> bool:
			welt.netz.richtung(ding, ding.b)
			return true), KNOPF, zeile_r)
	_fenster_knopf("strang", func() -> void: welt.forschen(_staerken(ding)), Color("2f6a6a"))
	_fenster_knopf("aktion", func() -> void: welt.einsetzen_waehlen() if ding is Netz.Leitung else _aktion_ausfuehren(ding), Color("87466a"))
	_fenster_knopf("rueck", func() -> void: welt.zurueckstufen())
	var zeile := HBoxContainer.new()
	_fenster.inhalt.add_child(zeile)
	_fenster_knopf("drehen", func() -> void: welt.drehen(), KNOPF, zeile)
	_fenster_knoepfe.drehen.zeigen([[Daten.t("Rotate", "Drehen")]])
	_fenster_knoepfe.drehen.visible = ding is Netz.Blob and netz.drehbar(ding)
	_fenster_knopf("schieben", func() -> void: welt.schieben_starten(), KNOPF, zeile)
	_fenster_knopf("abriss", func() -> void: welt.abreissen(), KNOPF, zeile)
	_fenster_knoepfe.abriss.visible = art != Daten.KERN


func _abgebrochen(ging: bool) -> void:
	if ging:
		melden(Daten.t("Cancelled, everything refunded", "Abgebrochen, alles zurückerstattet"), GOLD)


func _fenster_knopf(name_text: String, aktion: Callable, farbe := KNOPF, eltern: Control = null) -> void:
	var knopf := Bauteile.Knopf.new(aktion, farbe)
	(eltern if eltern else _fenster.inhalt as Control).add_child(knopf)
	_fenster_knoepfe[name_text] = knopf


## Was im Entwicklungszentrum dieses Teil staerker macht: Leitungen, Weichen-Durchsatz oder -1
func _staerken(ding: RefCounted) -> int:
	if ding is Netz.Leitung:
		return 3 if ding.k != Daten.L_SCHUB else -1
	if ding.art == Daten.WEICHE:
		return 2
	return 3 if Daten.nur_verbindung(ding.art) or ding.art == Daten.PRESSE else -1


func _strang_zeigen(netz: Netz, ding: RefCounted) -> void:
	var i := _staerken(ding)
	var zentren := netz.zentren(Daten.FORSCHER)
	var a := netz.angebot(i, zentren[0] if zentren else Netz.Blob.new(), netz.voraus(i)) if i > 0 else {}
	var knopf: Bauteile.Knopf = _fenster_knoepfe.strang
	knopf.visible = not a.is_empty()
	if a.is_empty():
		return
	var text := Daten.t("Develop all lines to level %d", "Alle Leitungen auf Stufe %d entwickeln") if i == 3 else Daten.t("Develop switch throughput level %d", "Weichen-Durchsatz Stufe %d entwickeln")
	knopf.zeigen([[text % a.stufe], _preis(netz, a.preis) if a.ab <= netz.kern.stufe else [Daten.t("needs core level %d", "braucht Kern-Stufe %d") % a.ab]])


# Warteschlangen. Ein Klick nimmt den Eintrag heraus.
func _folge_bauen(was: String) -> void:
	var zeile := HFlowContainer.new()
	zeile.set_meta("stand", "")
	_fenster.inhalt.add_child(zeile)
	_fenster_knoepfe[was] = zeile
	_fenster_knoepfe[was + "_grund"] = Bauteile.notiz()
	_fenster.inhalt.add_child(_fenster_knoepfe[was + "_grund"])


func _folge_zeigen(was: String, ding: RefCounted, namen: Array, grund: String) -> void:
	var zeile: HFlowContainer = _fenster_knoepfe[was]
	zeile.visible = not namen.is_empty()
	_fenster_knoepfe[was + "_grund"].visible = zeile.visible and grund != ""
	_fenster_knoepfe[was + "_grund"].text = grund
	if zeile.get_meta("stand") == str(namen):
		return
	zeile.set_meta("stand", str(namen))
	for kind in zeile.get_children():
		zeile.remove_child(kind)
		kind.queue_free()
	zeile.add_child(Bauteile.text_label(Daten.t("Queue", "Danach"), 16, GOLD))
	for n in namen.size():
		var knopf := Button.new()
		knopf.focus_mode = Control.FOCUS_NONE
		knopf.text = "%d. %s ×" % [n + 1, namen[n]]
		knopf.tooltip_text = Daten.t("Remove from the queue", "Aus der Warteschlange nehmen")
		knopf.pressed.connect(func() -> void:
			var liste: Array = ding.get(was)
			if n < liste.size():
				welt.tun(func() -> bool:
					liste.remove_at(liste.rfind(liste[n]))
					return true))
		zeile.add_child(knopf)


func _wartet_text(netz: Netz, preis: Array[float]) -> String:
	if preis.is_empty() or netz.bezahlbar(preis):
		return ""
	return Daten.t("Starts as soon as there are enough resources.", "Geht los, sobald genug Rohstoffe da sind.") if netz.passt(preis) else Daten.t("Waits until the core has room for it.", "Wartet, bis der Kern Platz dafür hat.")


func _folge_fuellen(netz: Netz, ding: RefCounted) -> void:
	var namen := []
	for n: int in ding.folge.size():
		var u: int = ding.folge[n]
		var davor: int = ding.folge.slice(0, n).count(u) + 1
		if u < 0:
			namen.append(Daten.t("Level %d", "Stufe %d") % (ding.stufe + int(not ding.bau.is_empty()) + davor))
		else:
			namen.append(Daten.bereich(Daten.U0 + u) + (" %d" % (ding.up[u] + davor) if Daten.UPS[u].n > 1 else ""))
	var grund := ""
	if not namen.is_empty() and ding.bau.is_empty():
		grund = _wartet_text(netz, netz.ausbau_preis(ding) if ding.folge[0] < 0 else netz.up_preis(ding, ding.folge[0]))
	_folge_zeigen("folge", ding, namen, grund)


func _plan_fuellen(netz: Netz, zentrum: Netz.Blob) -> void:
	var namen := []
	var grund := ""
	for n in zentrum.plan.size():
		var i := zentrum.plan[n]
		var laeuft := netz.blobs.values().any(func(b: Netz.Blob) -> bool: return b.projekt.get("i", -1) == i)
		var stufe := (netz.up[i - Daten.U0] if i >= Daten.U0 else netz.tech[i]) + int(laeuft) + zentrum.plan.slice(0, n).count(i) + 1
		namen.append(_forsch_name(i, stufe) + (" %d" % stufe if stufe > 1 and i != Daten.FABRIK_PORTS else ""))
	if zentrum.projekt.is_empty() and not namen.is_empty():
		var angebote := zentrum.plan.map(func(i: int) -> Dictionary: return netz.angebot(i, zentrum)).filter(func(a: Dictionary) -> bool: return not a.is_empty() and not a.belegt)
		var bereit := angebote.filter(func(a: Dictionary) -> bool: return a.ab <= netz.kern.stufe)
		if not bereit.is_empty():
			grund = _wartet_text(netz, bereit[0].preis)
		elif not angebote.is_empty():
			grund = Daten.t("Waits for core level %d.", "Wartet auf Kern-Stufe %d.") % angebote[0].ab
	_folge_zeigen("plan", zentrum, namen, grund)


func _anstellen() -> Dictionary:
	return {"text": Daten.t("+ queue", "+ anstellen"), "farbe": Color("8fc7e6")}


## Upgrades, die fuer diesen Blob erforscht oder gekauft sind
func _up_reihen(netz: Netz, ding: RefCounted) -> Array:
	return range(Daten.U_KAUF).filter(func(u: int) -> bool: return netz.up_moeglich(ding, u) and (netz.up[u] > 0 or ding.up[u] > 0))


func _ups_bauen(blob: RefCounted, reihen: Array) -> void:
	if reihen.is_empty():
		return
	_fenster.inhalt.add_child(Bauteile.text_label(Daten.t("Add-ons", "Anbauten"), 17, Daten.BAU[Daten.FORSCHER].farbe))
	for u: int in reihen:
		var zeile := HBoxContainer.new()
		_fenster.inhalt.add_child(zeile)
		_fenster_knopf("up%d" % u, func() -> void:
			if welt.netz.up_ziel(blob, u) >= welt.netz.up[u]:
				welt.forschen(Daten.U0 + u)
			elif blob.up[u] == 0:
				welt.anbau_starten(blob, u)
			else:
				welt.tun(func() -> bool: return welt.netz.up_einreihen(blob, u), "wachs"), Color("34481f"), zeile)
		_fenster_knopf("alle%d" % u, func() -> void: welt.tun(func() -> bool: return welt.netz.up_einreihen(blob, u, true), "wachs"), Color("34481f"), zeile)
		_fenster_knoepfe["alle%d" % u].size_flags_horizontal = Control.SIZE_SHRINK_END


func _up_text(u: int, level: int) -> String:
	var o: Dictionary = Daten.UPS[u]
	match o.ein:
		"f": return Daten.t("+%d cells", "+%d Felder") % (o.je * level)
		"v": return Daten.t("+%d%% per further resource", "+%d %% je weiterem Rohstoff") % o.je
	return "+%d %%" % (o.je * level)


func _ups_zeigen(netz: Netz, blob: Netz.Blob) -> void:
	for u: int in _up_reihen(netz, blob):
		var o: Dictionary = Daten.UPS[u]
		var level := blob.up[u]
		var ziel := netz.up_ziel(blob, u)
		var preis := netz.up_preis(blob, u, ziel)
		var wirkung := PackedStringArray()
		if level > 0:
			wirkung.append(_up_text(u, level))
		if not preis.is_empty():
			wirkung.append(_up_text(u, ziel + 1))
		var unten := _preis(netz, preis)
		if preis.is_empty():
			unten = [Daten.t("All levels queued", "Alle Level eingereiht") if ziel > level else Daten.t("Highest level", "Höchstes Level")]
		elif ziel >= netz.up[u]:
			unten = [Daten.t("Develop level %d first", "Level %d erst entwickeln") % (ziel + 1)]
		elif level == 0:
			unten.push_front({"text": Daten.t("+ add", "+ ansetzen"), "farbe": Color("8fc7e6")})
		elif ziel > level or not netz.bezahlbar(preis):
			unten.append(_anstellen())
		var knopf: Bauteile.Knopf = _fenster_knoepfe["up%d" % u]
		knopf.disabled = preis.is_empty() or (ziel < netz.up[u] and blob.folge.size() >= Daten.FOLGE_MAX)
		knopf.zeigen([[Daten.bereich(Daten.U0 + u) + (" %d" % level if o.n > 1 and level > 0 else ""), {"text": " → ".join(wirkung), "farbe": Color("c3d3a4")}], unten], false)
		knopf.modulate = Color(1.35, 1.3, 0.9) if welt.teil_wahl == u and level > 0 else Color.WHITE
		var gruppe := netz.up_gruppe(blob, u)
		knopf = _fenster_knoepfe["alle%d" % u]
		knopf.visible = not gruppe.is_empty() and gruppe.dran.size() > 1
		if knopf.visible:
			knopf.zeigen([["%d×" % gruppe.dran.size()], [{"text": Daten.t("to %d", "auf %d") % gruppe.level, "farbe": Color("c3d3a4")}]])


func _spez_bauen(blob: Netz.Blob) -> void:
	_fenster.inhalt.add_child(Bauteile.text_label(Daten.t("Choose one for good:", "Wähle einen Weg, endgültig:"), 17, GOLD))
	for i in Daten.SPEZ[blob.art].size():
		var o: Array = Daten.SPEZ[blob.art][i]
		var knopf := Bauteile.Knopf.new(func() -> void: welt.tun(func() -> bool: return welt.netz.spezialisieren(blob, i + 1)), Color("5a4a1c"))
		knopf.zeigen([[Daten.t(o[0], o[1])], [{"text": Daten.t(o[2], o[3]), "farbe": HELL, "breite": 310}]], false)
		_fenster.inhalt.add_child(knopf)


## Vorraete verbrennen: im Fenster des Kerns und jedes Verbrenners. Leer, wenn es hier nichts zu waehlen gibt
func _ab_stand(netz: Netz, ding: RefCounted) -> Array:
	if not ding is Netz.Blob or not (ding.art == Daten.BRENNER or (ding == netz.kern and (netz.frei(Daten.BRENNER) or netz.brenner()))):
		return []
	return [netz.ab_brenner, netz.ab_roh, netz.ab_rest, _bekannte(netz), netz.fassungsvermoegen(), netz.brenner().map(func(b: Netz.Blob) -> Array: return [b.feld, b.stufe, b.spez, b.verbunden(), b.bau.is_empty()])]


func _ab_bauen(netz: Netz, ding: Netz.Blob) -> void:
	_fenster.inhalt.add_child(Bauteile.text_label(Daten.t("Burn the core’s stock", "Vorräte aus dem Kern verbrennen"), 17, GOLD))
	var alle := netz.brenner()
	var notiz := Bauteile.notiz()
	if alle.is_empty():
		notiz.text = Daten.t("Build a burner and connect it to the network. Then you choose here what it takes from the core.", "Bau einen Verbrenner und verbinde ihn mit dem Netz. Dann wählst du hier, was er dem Kern abnimmt.")
		_fenster.inhalt.add_child(notiz)
		return
	var wer := ding
	if ding == netz.kern:
		wer = netz.ab_brenner
		if wer == null:
			wer = alle.reduce(func(a: Netz.Blob, b: Netz.Blob) -> Netz.Blob: return b if b.weg < a.weg else a)
		if alle.size() > 1:
			var wahl := _ab_zeile()
			for i in alle.size():
				var b := alle[i]
				_ab_schalter("ab_wer%d" % i, Daten.t("Burner %d", "Verbrenner %d") % (i + 1), b == wer, wahl, func(n: Netz) -> bool: return n.ab_waehlen(b))
	var meiner := netz.ab_brenner == wer
	var an := meiner and not netz.ab_roh.is_empty()
	var rohe := _ab_zeile()
	for r in _bekannte(netz):
		if r >= Daten.SCHLACKE:
			continue
		var knopf := _ab_schalter("ab_roh%d" % r, "", meiner and netz.ab_roh.has(r), rohe, func(n: Netz) -> bool: return n.ab_waehlen(wer, r))
		knopf.tooltip_text = Daten.roh(r)
		knopf.custom_minimum_size = Vector2(38, 38)
		knopf.draw.connect(func() -> void: Formen.rohstoff(knopf, r, knopf.size / 2.0, 8.0, Daten.FARBEN[r]))
	if an:
		var reste := _ab_zeile()
		for x in Daten.AB_REST:
			_ab_schalter("ab_rest%d" % roundi(x * 100.0), Daten.t("Keep %d%%", "%d %% behalten") % roundi(x * 100.0) if x > 0.0 else Daten.t("Burn it all", "Alles weg"), netz.ab_rest == x, reste, func(n: Netz) -> bool:
				n.ab_rest = x
				return true)
	if not wer.verbunden():
		notiz.text = Daten.t("This burner is not connected to the core.", "Dieser Verbrenner ist nicht mit dem Kern verbunden.")
	elif not wer.bau.is_empty():
		notiz.text = Daten.t("Paused while the burner is being upgraded.", "Macht Pause, solange der Verbrenner umgebaut wird.")
	elif an:
		notiz.text = Daten.t("Up to %s/s of each", "Bis zu %s/s je Rohstoff") % Daten.zahl(snappedf(netz.ab_tempo(wer), 0.1))
	elif netz.ab_brenner != null and not meiner and not netz.ab_roh.is_empty():
		notiz.text = Daten.t("Another burner is doing this now. Click a resource to hand it over to this one.", "Gerade macht das ein anderer Verbrenner. Klick einen Rohstoff an, dann übernimmt dieser.")
	else:
		notiz.text = Daten.t("Click what it should take from the core.", "Klick an, was er dem Kern abnehmen soll.")
	_fenster.inhalt.add_child(notiz)


func _ab_zeile() -> HBoxContainer:
	var zeile := HBoxContainer.new()
	zeile.add_theme_constant_override("separation", 4)
	_fenster.inhalt.add_child(zeile)
	return zeile


func _ab_schalter(name_text: String, text: String, an: bool, zeile: Control, tut: Callable) -> Button:
	var knopf := Button.new()
	knopf.text = text
	knopf.focus_mode = Control.FOCUS_NONE
	knopf.toggle_mode = true
	knopf.button_pressed = an
	knopf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	knopf.pressed.connect(func() -> void:
		knopf.set_pressed_no_signal(an)   # Das Fenster baut sich gleich neu auf
		welt.tun(func() -> bool: return tut.call(welt.netz)))
	zeile.add_child(knopf)
	_fenster_knoepfe[name_text] = knopf
	return knopf


## Eine Zeile je Leitung, ein Schalter je Rohstoff
## Rohstoff, den ein Blob zwischen Fabriken und Kern aufteilen kann, sonst -1
func _teilbar(netz: Netz, blob: Netz.Blob) -> int:
	var r := blob.roh if blob.art == Daten.SAMMLER and not blob.hoehle else (blob.produkt() if blob.ist_fabrik() else -1)
	return r if r >= 0 and (blob.g[r] < INF or blob.anteil < 1.0) else -1


func _teilung_bauen(blob: Netz.Blob, r: int) -> void:
	var text := Bauteile.notiz()
	text.text = Daten.t("Share of %s that factories may take. The rest goes straight to the core.", "So viel %s dürfen Fabriken nehmen. Der Rest geht direkt zum Kern.") % Daten.roh(r)
	_fenster.inhalt.add_child(text)
	var zeile := HBoxContainer.new()
	zeile.add_theme_constant_override("separation", 4)
	_fenster.inhalt.add_child(zeile)
	var gruppe := ButtonGroup.new()
	for teil: float in [1.0, 0.75, 0.5, 0.25, 0.0]:
		var knopf := Button.new()
		knopf.text = "%d %%" % roundi(teil * 100.0)
		knopf.focus_mode = Control.FOCUS_NONE
		knopf.toggle_mode = true
		knopf.button_group = gruppe
		knopf.button_pressed = blob.anteil == teil
		knopf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		knopf.pressed.connect(func() -> void:
			if blob.anteil != teil:
				welt.tun(func() -> bool:
					blob.anteil = teil
					return true))
		zeile.add_child(knopf)
		_fenster_knoepfe["teil%d" % roundi(teil * 100.0)] = knopf


## Zusaetzlicher Bauteile.Knopf je nach Blob: {text, preis, geht}
func _aktion(netz: Netz, blob: Netz.Blob) -> Dictionary:
	if not blob.bau.is_empty():
		return {}
	match blob.art:
		Daten.KNOTEN:
			return {"text": Daten.t("Convert into …", "Umbauen zu …")}
	return {}


func _aktion_leitung(netz: Netz, leitung: Netz.Leitung) -> Dictionary:
	if netz.einsetzbar(leitung).is_empty():
		return {}
	if netz.einsatzfeld(leitung, welt.tipp_ort) == Vector2.INF:
		return {"text": Daten.t("No room to insert a part", "Kein Platz, um ein Teil einzusetzen"), "geht": false}
	return {"text": Daten.t("Insert a part …", "Teil einsetzen …")}


func _aktion_ausfuehren(blob: Netz.Blob) -> void:
	var netz: Netz = welt.netz
	match blob.art:
		Daten.KNOTEN: welt.umbau_waehlen()
		Daten.SPEICHER: blob.halten = not blob.halten


func _fenster_fuellen(netz: Netz, ding: RefCounted, art: int) -> void:
	var stufe: int = ding.stufe
	var name_text := Daten.linien_name(ding.k if art < 0 else 0)
	if art == Daten.KERN:
		name_text = Daten.t("Core", "Kern")
	elif art == Daten.SAMMLER:
		name_text = _blob_name(ding)
	elif art >= 0:
		name_text = Daten.t(Daten.BAU[art].name[0], Daten.BAU[art].name[1])
	_fenster.titel.text = name_text if Daten.nur_verbindung(art) or (art < 0 and ding.k == Daten.L_SCHUB) else Daten.t("%s, level %d", "%s, Stufe %d") % [name_text, stufe]
	_werte_zeigen(_werte_leitung(ding) if art < 0 else _werte_blob(netz, ding))

	_folge_fuellen(netz, ding)
	if art >= 0:
		_ups_zeigen(netz, ding)
	if art == Daten.LABOR or art == Daten.FORSCHER:
		_labor_zeigen(netz, ding)
	if _fenster_knoepfe.has("hin"):
		for paar: Array in [["hin", "A → B: ", ding.a], ["her", "B → A: ", ding.b]]:
			var zu: bool = ding.gesperrt(paar[2])
			_fenster_knoepfe[paar[0]].zeigen([[{"text": paar[1] + (Daten.t("blocked", "gesperrt") if zu else Daten.t("open", "offen")), "farbe": Bauteile.ROT if zu else HELL, "groesse": 16}]])
	_strang_zeigen(netz, ding)
	var rueck := netz.rueck_preis(ding) if ding.bau.is_empty() else ([] as Array[float])
	_fenster_knoepfe.rueck.visible = not rueck.is_empty()
	if not rueck.is_empty():
		var frage: bool = welt.rueck_frage(ding)
		var text := Daten.t("Sure? Back to level %d", "Sicher? Zurück auf Stufe %d") if frage else Daten.t("Back to level %d", "Zurück auf Stufe %d")
		var zeilen := [[text % (ding.stufe - 1)] + _preis(netz, rueck)]
		if ding is Netz.Blob and ding.spez > 0 and ding.stufe == Daten.SPEZ_AB:
			zeilen.append([{"text": Daten.t("frees the specialisation", "Spezialisierung wird frei"), "farbe": GOLD}])
		_fenster_knoepfe.rueck.zeigen(zeilen)
		_fenster_knoepfe.rueck.modulate = Color(1.9, 0.75, 0.75) if frage else Color.WHITE
	_fenster_knoepfe.abriss.zeigen([[Daten.t("Sure? No refund", "Sicher? Keine Erstattung") if welt.abriss_frage(ding) else (Daten.t("Remove add-on: ", "Anbau abreißen: ") + Daten.bereich(Daten.U0 + welt.teil_wahl) if welt.teil_dran() else Daten.t("Demolish", "Abreißen"))]])
	_fenster_knoepfe.abriss.modulate = Color(1.9, 0.75, 0.75) if welt.abriss_frage(ding) else Color.WHITE
	var aktion := _aktion_leitung(netz, ding) if art < 0 else _aktion(netz, ding)
	var knopf: Bauteile.Knopf = _fenster_knoepfe.aktion
	knopf.visible = not aktion.is_empty()
	if knopf.visible:
		var preis: Array[float] = aktion.get("preis", Daten.leer())
		knopf.disabled = not aktion.get("geht", true) or not netz.bezahlbar(preis)
		knopf.zeigen([[aktion.text] + _preis(netz, preis)])
	_ausbau_zeigen(netz, ding)
	knopf = _fenster_knoepfe.schieben
	knopf.visible = art > Daten.SAMMLER
	if knopf.visible:
		var preis := netz.schiebe_preis(ding)
		knopf.disabled = not netz.bezahlbar(preis) or not ding.bau.is_empty()
		knopf.zeigen([[Daten.t("Move", "Verschieben")] + _preis(netz, preis)])


func _ausbau_zeigen(netz: Netz, ding: RefCounted) -> void:
	var knopf: Bauteile.Knopf = _fenster_knoepfe.ausbau
	var ziel := netz.ziel_stufe(ding)
	var preis := netz.preis_ab(ding, ziel) if ziel < netz.hoechste_stufe(ding) else ([] as Array[float])
	var teile := []
	_fenster_knoepfe.abbruch.visible = not ding.bau.is_empty()
	knopf.visible = netz.hoechste_stufe(ding) > 1 and not (ding is Netz.Blob and Daten.nur_verbindung(ding.art))
	var gesperrt := true   # Erst am Ende setzen: Kurzes Sperren wuerde einen Klick verschlucken.
	if preis.is_empty():
		teile = [Daten.t("All levels queued", "Alle Stufen eingereiht") if ziel > ding.stufe else Daten.t("Highest level", "Höchste Stufe")]
	elif netz.spez_fehlt(ding):
		teile = [Daten.t("Choose a specialisation first", "Wähle erst eine Spezialisierung")]
	elif not netz.entwickelt_ab(ding, ziel):
		gesperrt = false
		teile = [Daten.t("Research level %d first", "Stufe %d erst erforschen") % (ziel + 1)]
	else:
		gesperrt = ding.folge.size() >= Daten.FOLGE_MAX
		teile = [Daten.t("Queue level %d", "Stufe %d anstellen") % (ziel + 1) if ziel > ding.stufe or not netz.bezahlbar(preis) else Daten.t("Upgrade", "Ausbauen")] + _preis(netz, preis)
		if not netz.passt(preis):
			teile.append(_zu_klein())
		elif ding is Netz.Blob:
			teile.append({"text": Daten.dauer(netz.bau_dauer(ziel)), "farbe": HELL})
	knopf.disabled = gesperrt
	knopf.zeigen([teile])


func _zuwachs(liste: Array[float], stufe: int, en: String, de: String, vor_en: String, vor_de: String) -> Array:
	var text := Daten.zahl(liste[stufe - 2]) + " → " + Daten.zahl(liste[stufe - 1])
	return [vor_en + text + en, vor_de + text + de]


func _forsch_name(i: int, stufe: int) -> String:
	if i == Daten.FABRIK_PORTS:
		return Daten.t("+%d factory connections", "+%d Fabrik-Anschlüsse") % (stufe - 1)
	return Daten.bereich(i)


var _gesucht := -1


## Oeffnet den passenden Reiter, rollt zum Thema und hebt es kurz hervor.
func thema_zeigen(i: int) -> void:
	_labor_reiter = Daten.gruppe(i - 3, i)
	_fenster_stand = ""
	_gesucht = i
	for _i in 3:
		await get_tree().process_frame
	var knopf: Control = _fenster_knoepfe.get("bereich%d" % i)
	if knopf and knopf.is_visible_in_tree():
		_fenster.rolle.ensure_control_visible(knopf)
	await get_tree().create_timer(4.0).timeout
	if is_instance_valid(knopf):
		knopf.modulate = Color.WHITE
	if _gesucht == i:
		_gesucht = -1


func _labor_zeigen(netz: Netz, zentrum: Netz.Blob) -> void:
	var tempo := netz.entwicklungs_tempo(zentrum)
	var p := zentrum.projekt
	_plan_fuellen(netz, zentrum)
	var laeuft: Bauteile.Knopf = _fenster_knoepfe.projekt
	laeuft.visible = not p.is_empty()
	_fenster_knoepfe.projekt_ab.visible = laeuft.visible
	if laeuft.visible:
		var text := Daten.t("left: ", "noch ") + Daten.dauer(p.rest / tempo)
		if not zentrum.bau.is_empty():
			text = Daten.t("paused", "pausiert")
		elif not zentrum.verbunden():
			text = Daten.t("not connected", "nicht verbunden")
		var name_text := _forsch_name(p.i, p.stufe)
		if p.i >= Daten.U0:
			name_text += " %d" % p.stufe if Daten.UPS[p.i - Daten.U0].n > 1 else ""
		elif p.i != Daten.FABRIK_PORTS and p.stufe > 1:
			name_text += Daten.t(" level %d", " Stufe %d") % p.stufe
		laeuft.fortschritt = 1.0 - p.rest / p.dauer
		laeuft.disabled = true
		laeuft.zeigen([[{"text": name_text, "farbe": HELL, "groesse": 17}], [{"text": text, "farbe": Daten.BAU[zentrum.art].farbe}]], false)
	var voll := [false, false, false, false]
	var punkt := [false, false, false, false]
	var angebote := {}
	var themen: Array = Daten.alle_themen().filter(func(i: int) -> bool: return Daten.ort(i) == zentrum.art)
	# Gesperrte Stufen bleiben grau stehen.
	var sicht := func(i: int, a: Dictionary) -> bool: return netz.kern.stufe >= a.ab or (a.stufe > 1 and i < Daten.U0) or (i >= Daten.U0 and (a.stufe > 1 or a.ab <= netz.kern.stufe + 1))
	for i: int in themen:
		if not netz.gibt_forschung(i) and i < Daten.U0:
			continue
		var a := netz.angebot(i, zentrum, netz.voraus(i))
		var g := Daten.gruppe(i - 3, i)
		angebote[i] = a
		voll[g] = voll[g] or a.is_empty() or sicht.call(i, a)
		punkt[g] = punkt[g] or (p.is_empty() and zentrum.plan.is_empty() and not a.is_empty() and netz.kern.stufe >= a.ab and not a.belegt and netz.bezahlbar(a.preis))
	_fenster_knoepfe.reiter.zeigen(voll, punkt)
	var spaeter: Array[String] = []
	var fertig: Array[String] = []
	for i: int in themen:
		var knopf: Bauteile.Knopf = _fenster_knoepfe["bereich%d" % i]
		if not angebote.has(i):
			knopf.hide()
			continue
		var a: Dictionary = angebote[i]
		var hier: bool = Daten.gruppe(i - 3, i) == _fenster_knoepfe.reiter.wahl
		knopf.visible = hier and not a.is_empty() and sicht.call(i, a)
		if hier and a.is_empty() and netz.angebot(i, zentrum).is_empty():
			fertig.append(Daten.bereich(i))
		elif hier and not a.is_empty() and not knopf.visible and a.ab <= netz.kern.stufe + 2:
			spaeter.append(_forsch_name(i, a.stufe) + Daten.t(" (core %d)", " (Kern %d)") % a.ab)
		knopf.modulate = Color(1.5, 1.35, 0.8) if i == _gesucht else Color.WHITE
		if not knopf.visible:
			continue
		var zu: bool = netz.kern.stufe < a.ab
		var spaet: bool = zu or not p.is_empty() or not zentrum.plan.is_empty() or a.belegt or not netz.bezahlbar(a.preis)
		knopf.disabled = zentrum.plan.size() >= Daten.FOLGE_MAX
		if spaet and i != _gesucht:
			knopf.modulate = Color(0.82, 0.82, 0.82)
		var kopf := [_forsch_name(i, a.stufe)]
		if a.stufe == 1:
			kopf.append({"text": "Level 1" if i >= Daten.U0 and Daten.UPS[i - Daten.U0].n > 1 else Daten.t("new", "neu"), "farbe": GOLD})
		elif i != Daten.FABRIK_PORTS:
			kopf.append({"text": "%d → %d" % [a.stufe - 1, a.stufe], "farbe": GOLD})
		var teile := _preis(netz, a.preis)
		var info: Array = Daten.UPS[i - Daten.U0].info if i >= Daten.U0 else (Daten.BAU[i - 3].info if a.stufe == 1 and i >= Daten.ERSTES_GEBAEUDE else [])
		if i == 3:
			info = _zuwachs(Daten.L_MENGE, a.stufe, "/s", "/s", "All lines: ", "Alle Leitungen: ")
			if Daten.L_WEITE[a.stufe - 1] > Daten.L_WEITE[a.stufe - 2]:
				var weit := _zuwachs(Daten.L_WEITE, a.stufe, " cells", " Felder", ", reach ", ", Reichweite ")
				info = [info[0] + weit[0], info[1] + weit[1]]
		elif i == 2:
			info = _zuwachs(Daten.W_MENGE, a.stufe, "/s", "/s", "All switches: ", "Alle Weichen: ")
		elif i == Daten.WEICHE + 3:
			info = _zuwachs(Daten.V_PORTS, a.stufe, "", "", "Connections: ", "Anschlüsse: ")
		var erklaerung := [] if info.is_empty() else [{"text": Daten.t(info[0], info[1]), "breite": 262}]
		if zu:
			teile = [{"text": Daten.t("needs core level %d", "braucht Kern-Stufe %d") % a.ab}]
		elif netz.passt(a.preis):
			teile.append({"text": Daten.dauer(a.dauer / tempo)})
		else:
			teile.append(_zu_klein())
		if spaet:
			teile.append(_anstellen())
		knopf.zeigen([kopf, erklaerung, teile] if erklaerung else [kopf, teile], false)
	var notiz: Label = _fenster_knoepfe.notiz
	var texte: Array[String] = []
	if not spaeter.is_empty():
		texte.append(Daten.t("Later: ", "Später: ") + ", ".join(spaeter))
	if not fertig.is_empty():
		texte.append(Daten.t("Done: ", "Fertig: ") + ", ".join(fertig))
	notiz.visible = not texte.is_empty()
	notiz.text = ". ".join(texte)


# --- Werte ----------------------------------------------------------------

func _werte_zeigen(zeilen: Array) -> void:
	var raster: GridContainer = _fenster_knoepfe.werte
	while raster.get_child_count() > zeilen.size() * 2:
		var letztes := raster.get_child(-1)
		raster.remove_child(letztes)
		letztes.queue_free()
	while raster.get_child_count() < zeilen.size() * 2:
		raster.add_child(Bauteile.text_label("", 16, MATT))
		var wert := Bauteile.text_label("", 16, HELL)
		wert.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wert.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		wert.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		raster.add_child(wert)
	for i in zeilen.size():
		raster.get_child(i * 2).text = zeilen[i][0]
		raster.get_child(i * 2 + 1).text = zeilen[i][1]


## "Name: jetzt → naechste Stufe"
func _wert(name_text: String, liste: Array[float], stufe: int, einheit := "", faktor := 1.0, plus := 0.0) -> Array:
	var text := Daten.zahl(liste[stufe - 1] * faktor + plus)
	if stufe < liste.size():
		text += " → " + Daten.zahl(liste[stufe] * faktor + plus)
	return [name_text, text + einheit]


func _fluss(ding: RefCounted, hoechstens: float) -> Array:
	var text := Daten.t("%s of %s/s", "%s von %s/s") % [Daten.zahl(snappedf(ding.fluss, 0.1)), Daten.zahl(hoechstens)]
	if hoechstens == INF:
		text = Daten.zahl(snappedf(ding.fluss, 0.1)) + "/s"
	if ding.stau > 0.5:
		text += Daten.t(" (bottleneck)", " (Engpass)")
	return [Daten.t("Right now", "Gerade"), text]


func _werte_leitung(leitung: Netz.Leitung) -> Array:
	var z := []
	if leitung.k == Daten.L_SCHUB:
		var v := leitung.a if leitung.a.art == Daten.VERSTAERKER else leitung.b
		return [[Daten.t("Effect", "Wirkung"), "+%d%%" % roundi(welt.netz.schub_bonus(v) * 100.0) if v.art == Daten.VERSTAERKER else Daten.t("passes the boost on", "leitet den Schub weiter")]]
	for zurueck: bool in [false, true]:
		var stroeme := leitung.stroeme(zurueck)
		z.append([Daten.t("To ", "Zu: ") + _blob_name(leitung.a if zurueck else leitung.b), _strom_text(stroeme) if not stroeme.is_empty() else "–"])
	z.append_array([
		_fluss(leitung, Daten.L_MENGE[leitung.stufe - 1]),
		_wert(Daten.t("Capacity", "Durchsatz"), Daten.L_MENGE, leitung.stufe, "/s"),
		_wert(Daten.t("Speed", "Tempo"), Daten.L_TEMPO, leitung.stufe, Daten.t(" cells/s", " Felder/s")),
		_wert(Daten.t("Reach", "Reichweite"), Daten.L_WEITE, leitung.stufe, Daten.t(" cells", " Felder")),
	])
	return z


func _blob_name(blob: Netz.Blob) -> String:
	if blob.hoehle:
		return Daten.t("%s cavern", "%s-Kaverne") % Daten.roh(blob.roh)
	if blob.art == Daten.SAMMLER:
		return Daten.t("%s collector", "%s-Sammler") % Daten.roh(blob.roh)
	return _art_name(blob.art)


func _strom_text(stroeme: Array) -> String:
	var teile: Array[String] = []
	for s: Array in stroeme:
		teile.append("%s %s" % [Daten.roh(s[0]), Daten.zahl(maxf(0.1, snappedf(s[1], 0.1)))])
	return ", ".join(teile) + " /s"


## Was kommt an, was geht hinaus?
func _stroeme_blob(blob: Netz.Blob) -> Array:
	var z := []
	for raus: bool in [false, true]:
		var summe := {}
		for l in blob.leitungen:
			for s: Array in l.stroeme((l.a == blob) != raus):
				summe[s[0]] = summe.get(s[0], 0.0) + s[1]
		var liste := []
		for r: int in summe:
			liste.append([r, summe[r]])
		liste.sort_custom(func(p: Array, q: Array) -> bool: return p[1] > q[1])
		if raus or blob.art != Daten.SAMMLER or blob.hoehle:
			z.append([Daten.t("Leaves", "Geht hinaus") if raus else Daten.t("Arrives", "Kommt an"), _strom_text(liste) if not liste.is_empty() else "–"])
	return z


func _werte_blob(netz: Netz, blob: Netz.Blob) -> Array:
	var z := []
	var stufe := blob.stufe
	var felder := Daten.t(" cells", " Felder")
	var veredler := 1.25 if blob.spez == 2 else 1.0
	match blob.art:
		Daten.KERN:
			z.append(_wert(Daten.t("Holds of each", "Fasst je Rohstoff"), Daten.KAP, stufe, "", netz._fassung, netz._lagerplatz * netz._fassung))
			z.append(_wert(Daten.t("Value per delivery", "Wert je Lieferung"), Daten.ERTRAG, stufe, "", veredler))
			z.append(_wert(Daten.t("Room for lines", "Platz für Leitungen"), Daten.K_PORTS, stufe))
		Daten.SAMMLER:
			z.append_array(_werte_sammler(netz, blob))
		Daten.LABOR, Daten.FORSCHER:
			z.append(_wert(Daten.t("Speed", "Tempo"), Daten.E_TEMPO, stufe, "×", netz.entwicklungs_tempo(blob) / Daten.E_TEMPO[stufe - 1]))
		Daten.BRENNER:
			var teile: Array[String] = []
			var bonus := 0.0
			if netz.frei(Daten.OFEN):
				z.append([Daten.t("Slag pipes", "Schlackerohre"), Daten.t("%d of %d", "%d von %d") % [netz.belegt(blob, Daten.L_ROHR), netz.ports(blob, Daten.L_ROHR)]])
			for r in Daten.ARTEN:
				if blob.brand[r] >= 0.05:
					teile.append("%s %s" % [Daten.roh(r), Daten.zahl(snappedf(blob.brand[r], 0.1))])
					bonus += netz.waerme_von(blob, r)
			z.append([Daten.t("Burning", "Verbrennt"), Daten.t("nothing right now", "gerade nichts") if teile.is_empty() else ", ".join(teile) + " /s"])
			z.append([Daten.t("Projects and upgrades", "Projekte und Umbauten"), "+%d%%" % roundi(bonus * 100.0)])
			z.append([Daten.t("All burners together", "Alle Verbrenner zusammen"), "+%d%%" % roundi(netz.waerme * 100.0)])
		Daten.OFEN:
			z.append(_wert(Daten.t("Processes slag", "Verarbeitet Schlacke"), Daten.O_TEMPO, stufe, "/s", netz.ofen_tempo(blob) / Daten.O_TEMPO[stufe - 1]))
			z.append(_wert(Daten.t("Granulate per slag", "Granulat je Schlacke"), Daten.O_GRANULAT, stufe, "", 1.25 if blob.spez == 2 else 1.0))
			if blob.f[Daten.GRANULAT] < INF:
				pass
			elif blob.v[Daten.GRANULAT] < INF:
				z.append([Daten.roh(Daten.GRANULAT), Daten.t("surplus goes to the burner", "Überschuss geht in den Verbrenner")])
			elif netz.kern.stufe < Daten.S_KERN:
				z.append([Daten.roh(Daten.GRANULAT), Daten.t("no use before core level %d, needs a burner", "erst ab Kern-Stufe %d nützlich, braucht einen Verbrenner") % Daten.S_KERN])
			elif blob.w[Daten.GRANULAT] == INF:
				z.append([Daten.roh(Daten.GRANULAT), Daten.t("jammed, connect a collector or burner", "gestaut, verbinde Sammler oder Verbrenner")])
			elif netz.gestaut(blob):
				z.append([Daten.roh(Daten.GRANULAT), Daten.t("jammed, deposits are full", "gestaut, Vorkommen sind voll")])
			z.append([Daten.roh(Daten.SCHLACKE), Daten.t("%d waiting", "%d wartet") % floori(blob.schlacke)])
		Daten.FABRIK, Daten.PLASMAFABRIK, Daten.GLASFABRIK, Daten.GIESSEREI, Daten.NOVAGIESSEREI:
			var q := blob.rezept_liste()
			var faktor := netz.fabrik_tempo(blob) / Daten.FABRIK_TEMPO[stufe - 1] * (1.0 + netz.ausbeute(blob))
			z.append(_wert(Daten.t("Makes ", "Macht ") + Daten.roh(q[2]), Daten.FABRIK_TEMPO, stufe, "/s", faktor))
			if netz.ruht(blob, q[2]):
				z.append(["Status", Daten.t("resting, core is full", "ruht, Kern ist voll")])
			if not blob.eingaenge_ok:
				z.append(["Problem", Daten.t("each ingredient needs its own line", "jede Zutat braucht eine eigene Leitung")])
			z.append([Daten.t("In stock", "Vorrat"), "%d %s, %d %s" % [floori(blob.ein[0]), Daten.roh(q[0]), floori(blob.ein[1]), Daten.roh(q[1])]])
			z.append(_wert(Daten.t("Makes slag", "Macht Schlacke"), Daten.FABRIK_TEMPO, stufe, "/s", netz.fabrik_tempo(blob) / Daten.FABRIK_TEMPO[stufe - 1] * netz.schlacke_je(blob)))
			z.append([Daten.roh(Daten.SCHLACKE), Daten.t("full, factory stopped", "voll, Fabrik steht") if blob.schlacke >= Daten.S_VOLL
				else Daten.t("%d of %d", "%d von %d") % [floori(blob.schlacke), int(Daten.S_VOLL)]])
		Daten.VERSTAERKER:
			z.append(_wert(Daten.t("Speed for up to two", "Tempo für bis zu zwei"), Daten.V_BONUS, stufe, "%", 150.0 if blob.spez == 1 else 100.0))
			z.append([Daten.t("Right now for each", "Gerade für jeden"), "+%d%%" % roundi(netz.schub_bonus(blob) * 100.0)])
			var namen := netz.antreiben(blob).map(_blob_name)
			z.append([Daten.t("Drives", "Treibt an"), ", ".join(namen) if not namen.is_empty() else Daten.t("nobody yet", "noch niemanden")])
			z.append(_wert(Daten.t("Room for booster lines", "Platz für Schubleitungen"), Daten.W_PORTS, stufe))
		Daten.SPEICHER:
			z.append(_wert(Daten.t("Room added to the core", "Mehr Platz im Kern"), Daten.VOLUMEN, stufe, "", 2.0 if blob.spez == 1 else 1.0))
			if not blob.verbunden():
				z.append(["Problem", Daten.t("not connected to the core", "nicht mit dem Kern verbunden")])
			z.append([Daten.t("Buffered packets", "Gepufferte Pakete"), Daten.t("%d of %d", "%d von %d") % [blob.lager.size(), blob.platz()]])
		Daten.PRESSE:
			z.append(_wert(Daten.t("Packs into one", "Packt in eines"), Daten.PAKET, stufe, Daten.t(" packets", " Pakete"), 2.0 if blob.spez == 1 else 1.0))
		Daten.TURM:
			z.append(_wert(Daten.t("Sight", "Sicht"), Daten.T_WEITE, stufe, felder, 1.0, 6.0 if blob.spez == 1 else 0.0))
		Daten.PORTAL:
			z.append([Daten.t("Second portal", "Zweites Portal"), Daten.t("linked", "verbunden") if netz.partner(blob) else Daten.t("missing", "fehlt")])
		Daten.WEICHE:
			z.append(_wert(Daten.t("Room for lines", "Platz für Leitungen"), Daten.V_PORTS, stufe))
			var ohne_weg: Array[String] = []
			for r in Daten.ARTEN:
				if blob.verbunden() and netz.kennt(r) and blob.w[r] == INF and blob.g[r] == INF:
					ohne_weg.append(Daten.roh(r))
			if not ohne_weg.is_empty():
				z.append([Daten.t("No way out for", "Kein Weg für"), ", ".join(ohne_weg)])
	if Daten.nur_verbindung(blob.art):
		z.append([Daten.t("Passes on", "Leitet weiter"), Daten.t("as much as its lines", "so viel wie ihre Leitungen")])
	elif blob.art == Daten.PRESSE:
		z.append([Daten.t("Passes on", "Leitet weiter"), Daten.t("as much as its lines", "so viel wie ihre Leitungen")])
	if blob.art != Daten.KERN:
		z.append_array(_stroeme_blob(blob))
	if Daten.ist_rohr(blob.art):
		z.append(_wert(Daten.t("Room for pipes", "Platz für Rohre"), Daten.W_PORTS, stufe))
	elif netz.frei(Daten.OFEN) and not blob.hoehle and (blob.ist_fabrik() or blob.art == Daten.SAMMLER):
		z.append([Daten.t("Slag pipe", "Schlackerohr"), (Daten.t("connected, works from core level %d", "verbunden, wirkt ab Kern-Stufe %d") % Daten.S_KERN if blob.art == Daten.SAMMLER and netz.kern.stufe < Daten.S_KERN else Daten.t("connected", "verbunden")) if netz.belegt(blob, Daten.L_ROHR) > 0 else Daten.t("none", "keines")])
	if netz.frei(Daten.VERSTAERKER) and Daten.antreibbar(blob.art) and blob.art != Daten.PORTAL and not blob.hoehle:
		z.append([Daten.t("Booster", "Verstärker"), "+%d%%" % roundi((blob.schub - 1.0) * 100.0) if blob.angetrieben else Daten.t("none", "keiner")])
	z.append([Daten.t("Connections", "Anschlüsse"), Daten.t("%d of %d", "%d von %d") % [netz.belegt(blob), netz.ports(blob)]])
	if blob.spez > 0 and Daten.SPEZ.has(blob.art):
		var o: Array = Daten.SPEZ[blob.art][blob.spez - 1]
		z.append([Daten.t("Specialised", "Spezialisiert"), Daten.t(o[0], o[1]) if o[2].length() > 60 else Daten.t("%s: %s" % [o[0], o[2]], "%s: %s" % [o[1], o[3]])])
	if not blob.ist_kern() and blob.art != Daten.VERSTAERKER:
		z.append(_fluss(blob, netz.umschlag(blob)))
		if blob.art < Daten.LABOR:
			z.append([Daten.t("Waiting packets", "Wartende Pakete"), str(blob.lager.size())])
	if not blob.bau.is_empty():
		z.append([Daten.t("Upgrading, ", "Umbau, ") + Daten.dauer(blob.bau.rest), Daten.t("keeps running", "läuft weiter") if blob.ist_kern()
			else Daten.t("paused until done", "steht so lange still")])
	return z


func _werte_kaverne(netz: Netz, blob: Netz.Blob) -> Array:
	var z := [[Daten.t("Passes on", "Leitet weiter"), Daten.t("unlimited", "unbegrenzt")], _wert(Daten.t("Room added to the core", "Mehr Platz im Kern"), Daten.VOLUMEN, blob.stufe, "", netz.volumen(blob) / Daten.VOLUMEN[blob.stufe - 1]),
		[Daten.t("Boost for other %s collectors", "Schub für andere %s-Sammler") % Daten.roh(blob.roh), "+%d%%" % roundi(Daten.K_SCHUB * 100.0)],
		[Daten.t("Caverns of this kind", "Kavernen dieser Art"), Daten.t("%d of %d", "%d von %d") % [netz.kavernen(blob.roh), Daten.K_MAX]],
		[Daten.t("Still drips", "Tröpfelt noch"), Daten.zahl(netz.ertrag(blob)) + "/s"]]
	if netz.fuellbar(blob):
		z.append([Daten.t("Refill", "Auffüllen"), Daten.t("+%s/s, %d stored", "+%s/s, %d gespeichert") % [Daten.zahl(blob.fuell * netz.granulat_ertrag(blob)), floori(blob.vorkommen.rest)]])
	if not blob.verbunden():
		z.append(["Problem", Daten.t("not connected to the core", "nicht mit dem Kern verbunden")])
	return z


func _werte_sammler(netz: Netz, blob: Netz.Blob) -> Array:
	if blob.hoehle:
		return _werte_kaverne(netz, blob)
	var v := blob.vorkommen
	var ertrag := netz.ertrag(blob)
	var z := [_wert(Daten.t("Collects", "Sammelt"), Daten.SAMMELN, blob.stufe, "/s", ertrag / Daten.SAMMELN[blob.stufe - 1])]
	if netz.ruht(blob, blob.roh):
		z.append(["Status", Daten.t("resting, core is full", "ruht, Kern ist voll")])
	z.append([Daten.t("Deposit", "Vorkommen"), Daten.t("%s of %s", "%s von %s") % [Daten.kurz(v.rest), Daten.kurz(v.voll)]
		if v.rest > 0.0 else Daten.t("empty", "leer")])
	if netz.fuellbar(blob):
		z.append([Daten.t("Refill", "Auffüllen"), Daten.t("+%s/s, digging takes %s/s", "+%s/s, Abbau %s/s") % [Daten.zahl(blob.fuell * netz.granulat_ertrag(blob)), Daten.zahl(netz.abbau(blob))]])
	var bonus: Array[String] = []
	if v.reich:
		bonus.append(Daten.t("rich ×2", "ergiebig ×2"))
	if blob.sog > 1.0 and welt.netz.zum_feuer(blob):
		bonus.append(Daten.t("fast burner ×2", "schneller Verbrenner ×2"))
	if blob.schub > 1.0:
		bonus.append(Daten.t("boost +%d%%", "Schub +%d%%") % roundi((blob.schub - 1.0) * 100.0))
	if not bonus.is_empty():
		z.append(["Bonus", ", ".join(bonus)])
	return z
