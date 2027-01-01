class_name Bauteile
## Wiederverwendbare Teile der Oberflaeche: Knoepfe, Fenster, Zeilen mit Rohstoffzeichen.

const HELL := Color("e8f0f5")
const MATT := Color("a3b4bf")
const ROT := Color("ff7482")
const KNOPF := Color("263744")
const BREITE := 360.0             ## Innenbreite der Fenster


## Kleines Rohstoffzeichen
class Zeichen extends Control:
	var art := 0

	func _init(welche: int, groesse := 20.0) -> void:
		art = welche
		custom_minimum_size = Vector2(groesse, groesse)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		Formen.rohstoff(self, art, size / 2.0, size.x * 0.34, Daten.FARBEN[art])


## Rundes Bild eines Gebaeudes oder eines Forschungsbereichs ohne eigenes Gebaeude
class Bild extends Control:
	var art := 0
	var bereich := 0

	func _init(welche: int, welcher_bereich := 0) -> void:
		art = welche
		bereich = welcher_bereich
		custom_minimum_size = Vector2(44, 44)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	static func _graben_kasten() -> StyleBoxFlat:
		var kasten := StyleBoxFlat.new()
		kasten.bg_color = Daten.GESTEIN[1].farben[0]
		kasten.set_corner_radius_all(8)
		return kasten

	func _draw() -> void:
		if bereich == Daten.GRABEN:
			draw_style_box(_graben_kasten(), Rect2(Vector2(4, 4), size - Vector2(8, 8)))
			Formen.hacke(self, size / 2.0, 1.5)
			return
		if bereich == 3:
			var a := size / 2.0 + Vector2(-13, 13)
			var b := size / 2.0 + Vector2(13, -13)
			draw_line(a, b, Color("6fa5bb"), 11.0, true)
			return
		var farbe: Color = Daten.FARBEN[0] if bereich == 1 else (Color("ffd65c") if art == Daten.KERN else Daten.BAU[art].farbe)
		if bereich == 0 and Daten.FORM.has(art):   # Kleine Form
			var box := Rect2(Daten.FORM[art][0], Vector2.ZERO)
			for z: Vector2 in Daten.FORM[art]:
				box = box.expand(z)
			var s := minf(20.0, 42.0 / (maxf(box.size.x, box.size.y) + 1.0))
			var zellen := Netz.felder_von(art, size / 2.0 / s - box.get_center(), 0)
			Formen.form(self, zellen, s, s * 0.48, farbe.lerp(Color.BLACK, 0.35))
			Formen.form(self, zellen, s, s * 0.39, farbe)
			Formen.symbol(self, art, zellen[0] * s, s * 0.62, farbe.lerp(Color.BLACK, 0.62))
			return
		Formen.kreis(self, size / 2.0, 20.0, farbe.lerp(Color.BLACK, 0.35))
		Formen.kreis(self, size / 2.0 - Vector2(0.5, 1), 17.0, farbe)
		if bereich == 1:
			Formen.rohstoff(self, 0, size / 2.0, 7.0, farbe.lerp(Color.BLACK, 0.6))
			return
		Formen.symbol(self, art, size / 2.0, 20.0, farbe.lerp(Color.BLACK, 0.62))
		if bereich == Daten.FABRIK_PORTS:
			draw_line(Vector2(36, 28), Vector2(36, 42), Color.WHITE, 4.0)
			draw_line(Vector2(29, 35), Vector2(43, 35), Color.WHITE, 4.0)


## Knopf, dessen Inhalt aus Zeilen besteht. Eine Zeile ist eine Liste aus Texten und
## {roh, menge, fehlt}. Er wird nur neu gefuellt, wenn sich etwas aendert.
class Knopf extends Button:
	var kasten := VBoxContainer.new()
	var fortschritt := 0.0:
		set(wert):
			if wert != fortschritt:
				fortschritt = wert
				queue_redraw()
	var _stand := ""

	func _init(aktion: Callable, farbe := KNOPF, bild: Control = null) -> void:
		focus_mode = Control.FOCUS_NONE   # Sonst loest die Leertaste Knoepfe aus.
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pressed.connect(aktion)
		var aussen := HBoxContainer.new()
		aussen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE)
		aussen.offset_left = 12
		aussen.offset_right = -12
		aussen.offset_top = 6
		aussen.offset_bottom = -6
		aussen.mouse_filter = Control.MOUSE_FILTER_IGNORE
		aussen.add_theme_constant_override("separation", 12)
		add_child(aussen)
		if bild:
			aussen.add_child(bild)
		kasten.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		kasten.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		kasten.mouse_filter = Control.MOUSE_FILTER_IGNORE
		kasten.add_theme_constant_override("separation", 1)
		aussen.add_child(kasten)
		aussen.minimum_size_changed.connect(_groesse_setzen)
		custom_minimum_size.y = 40.0
		faerben(farbe)

	func faerben(farbe: Color) -> void:
		for paar: Array in [["normal", farbe], ["hover", farbe.lightened(0.1)], ["pressed", farbe.lightened(0.2)], ["disabled", Color("1e2a34")]]:
			var stil := StyleBoxFlat.new()
			stil.bg_color = paar[1]
			stil.set_corner_radius_all(10)
			add_theme_stylebox_override(paar[0], stil)

	## Ein Button richtet sich nicht von selbst nach seinen Kindern.
	func _groesse_setzen() -> void:
		var innen: Vector2 = get_child(0).get_combined_minimum_size()
		custom_minimum_size = Vector2(innen.x + 24.0, maxf(innen.y + 12.0, 40.0))

	func _draw() -> void:
		if fortschritt > 0.0:
			draw_rect(Rect2(0, size.y - 4.0, size.x * fortschritt, 4.0), Daten.BAU[Daten.LABOR].farbe)

	func zeigen(zeilen: Array, mittig := true) -> void:
		var stand := str(zeilen, disabled)
		if stand == _stand:
			return
		_stand = stand
		for kind in kasten.get_children():
			kasten.remove_child(kind)
			kind.queue_free()
		for zeile: Array in zeilen:
			kasten.add_child(Bauteile.teile_zeile(zeile, mittig, disabled))


## Reiterleiste: zeigt nur Gruppen mit Inhalt. Ein Punkt heisst, dass dort gerade etwas bezahlbar ist.
class Reiter extends HBoxContainer:
	var wahl := 0

	func _init(anfang := 0, gewaehlt := func(_i: int) -> void: pass) -> void:
		wahl = anfang
		add_theme_constant_override("separation", 4)
		for i in Daten.GRUPPEN.size():
			var knopf := Button.new()
			knopf.focus_mode = Control.FOCUS_NONE
			knopf.toggle_mode = true
			knopf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			knopf.add_theme_font_size_override("font_size", 15)
			for zustand: String in ["normal", "hover", "pressed"]:
				var stil := StyleBoxFlat.new()
				stil.bg_color = {"normal": Color("1c2730"), "hover": KNOPF, "pressed": Color("47697d")}[zustand]
				stil.set_corner_radius_all(10)
				stil.content_margin_top = 7
				stil.content_margin_bottom = 7
				knopf.add_theme_stylebox_override(zustand, stil)
			knopf.pressed.connect(func() -> void:
				wahl = i
				gewaehlt.call(i))
			add_child(knopf)

	func zeigen(voll: Array, punkt: Array = []) -> void:
		if not voll[wahl]:
			wahl = maxi(voll.find(true), 0)
		for i in get_child_count():
			var knopf: Button = get_child(i)
			knopf.visible = voll[i]
			knopf.set_pressed_no_signal(i == wahl)
			knopf.text = Daten.t(Daten.GRUPPEN[i].name[0], Daten.GRUPPEN[i].name[1]) + (" •" if not punkt.is_empty() and punkt[i] else "")


## Fenster an der rechten Seite mit Titel, Schliessen-Knopf und rollbarem Inhalt
class Fenster extends PanelContainer:
	var titel := Label.new()
	var inhalt := VBoxContainer.new()
	var rolle := ScrollContainer.new()

	func _init(schliessen: Callable) -> void:
		var spalte := VBoxContainer.new()
		spalte.add_theme_constant_override("separation", 10)
		add_child(spalte)
		var kopf := HBoxContainer.new()
		spalte.add_child(kopf)
		titel.add_theme_font_size_override("font_size", 21)
		titel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		kopf.add_child(titel)
		var zu := Button.new()
		zu.text = " × "
		zu.focus_mode = Control.FOCUS_NONE
		zu.pressed.connect(schliessen)
		kopf.add_child(zu)
		rolle.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		rolle.custom_minimum_size.x = BREITE
		spalte.add_child(rolle)
		inhalt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		inhalt.custom_minimum_size.x = BREITE - 12.0
		inhalt.add_theme_constant_override("separation", 8)
		rolle.add_child(inhalt)

	func anpassen(hoechstens: float) -> void:
		rolle.custom_minimum_size.y = minf(inhalt.get_combined_minimum_size().y, hoechstens)


static func teile_zeile(teile: Array, mittig: bool, matt := false) -> Control:
	var zeile := HFlowContainer.new()
	zeile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	zeile.alignment = FlowContainer.ALIGNMENT_CENTER if mittig else FlowContainer.ALIGNMENT_BEGIN
	zeile.add_theme_constant_override("h_separation", 12)
	zeile.add_theme_constant_override("v_separation", 0)
	for teil: Variant in teile:
		if teil is Dictionary and teil.has("roh"):
			var paar := HBoxContainer.new()
			paar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			paar.add_theme_constant_override("separation", 4)
			paar.add_child(Zeichen.new(teil.roh, 18.0))
			paar.add_child(text_label(teil.menge, 16, ROT if teil.fehlt else HELL))
			zeile.add_child(paar)
		elif teil is Dictionary:
			var label := text_label(teil.text, teil.get("groesse", 15), teil.get("farbe", MATT))
			if teil.has("breite"):
				label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				label.custom_minimum_size.x = teil.breite
			zeile.add_child(label)
		else:
			zeile.add_child(text_label(teil, 17, MATT if matt else HELL))
	return zeile


## Name des Rohstoffzeichens an dieser Stelle oder ""
static func rohstoff_unter(teil: Node, ort: Vector2) -> String:
	for kind in teil.get_children():
		if kind is CanvasItem and not kind.visible:
			continue
		if kind is Zeichen and kind.get_parent().get_global_rect().has_point(ort):
			return Daten.roh(kind.art)
		var fund := rohstoff_unter(kind, ort)
		if fund != "":
			return fund
	return ""


static func notiz() -> Label:
	var label := text_label("", 14, MATT)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


static func text_label(text: String, groesse: int, farbe: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", groesse)
	label.add_theme_color_override("font_color", farbe)
	return label


static func buchstabe(i: int) -> String:
	return String.chr(65 + i)
