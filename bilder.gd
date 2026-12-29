class_name Bilder
## Fertige kleine Bilder fuer alles, was im Netz oft vorkommt. Sie liegen zusammen auf einer Textur,
## deshalb zeichnet die Grafikkarte Hunderte davon in einem Rutsch. Alle sind weiss und werden beim Zeichnen gefaerbt.
## Solange es sie noch nicht gibt (und ohne Bildschirm), malen die Formen selbst.

const ZELLE := 128
const SPALTEN := 8
const REIHEN := 6
const HALB := 36.0             ## Radius 1 in Pixeln, der Rest der Zelle ist Platz fuer Zacken
const KREIS := 0               ## Kreis und Ring nutzen die ganze Zelle
const RING := 1
const PFEIL := 2
const VOLL := 3
const ROHSTOFF := 4            ## bis 14
const STERN := 15              ## Zacken fuer Stufe 6 bis 10
const FELS := 20               ## 7 Umrisse
const LICHT := 27              ## und ihre hellen Seiten
const SYMBOL := 34             ## dahinter die Gebaeude aus SINNBILDER
const SINNBILDER: Array[int] = [Daten.LABOR, Daten.WEICHE, Daten.PRESSE, Daten.TURM, Daten.OFEN, Daten.SCHLACKEKNOTEN, Daten.BRENNER, Daten.FABRIK, Daten.GIESSEREI]
const R_KREIS := 60.0

static var textur: Texture2D = null


static func herstellen(eltern: Node) -> void:
	if textur or DisplayServer.get_name() == "headless":
		return
	var fenster := SubViewport.new()
	fenster.size = Vector2i(ZELLE * SPALTEN, ZELLE * REIHEN)
	fenster.transparent_bg = true
	fenster.disable_3d = true
	fenster.render_target_update_mode = SubViewport.UPDATE_ONCE
	var blatt := Node2D.new()
	blatt.draw.connect(_malen.bind(blatt))
	fenster.add_child(blatt)
	eltern.add_child(fenster)
	await RenderingServer.frame_post_draw
	var bild := fenster.get_texture().get_image()
	fenster.queue_free()
	if bild == null or bild.is_empty():
		return
	bild.convert(Image.FORMAT_RGBA8)
	# Alles ist weiss. Nur die Deckung zaehlt, sonst bekaemen die Raender einen dunklen Saum.
	var daten := bild.get_data()
	var weiss := PackedByteArray()
	weiss.resize(daten.size() / 2)
	weiss.fill(255)
	for i in weiss.size() / 2:
		weiss[i * 2 + 1] = daten[i * 4 + 3]
	bild = Image.create_from_data(ZELLE * SPALTEN, ZELLE * REIHEN, false, Image.FORMAT_LA8, weiss)
	bild.generate_mipmaps()
	textur = ImageTexture.create_from_image(bild)


static func _mitte(nummer: int) -> Vector2:
	return Vector2(nummer % SPALTEN + 0.5, nummer / SPALTEN + 0.5) * ZELLE


static func _malen(blatt: Node2D) -> void:
	var w := Color.WHITE
	blatt.draw_circle(_mitte(KREIS), R_KREIS, w, true, -1.0, true)
	blatt.draw_circle(_mitte(RING), R_KREIS - 4.0, w, false, 8.0, true)
	var m := _mitte(PFEIL)
	Formen.faecher(blatt, m, PackedVector2Array([m + Vector2(1.0, 0) * HALB, m + Vector2(-0.6, 0.75) * HALB, m + Vector2(-0.2, 0) * HALB, m + Vector2(-0.6, -0.75) * HALB]), w)
	blatt.draw_rect(Rect2(_mitte(VOLL) - Vector2(56, 56), Vector2(112, 112)), w)
	for r in Daten.ARTEN:
		Formen.rohstoff(blatt, r, _mitte(ROHSTOFF + r), HALB, w)
	for i in 5:
		m = _mitte(STERN + i)
		Formen.faecher(blatt, m, Formen.stern(m, i + 8, R_KREIS, R_KREIS * 0.9 / 1.32, 0.0), w)
	for i in 7:
		m = _mitte(FELS + i)
		var rand := Formen.fels(m, i, 1.6)
		Formen.faecher(blatt, m, rand, w)
		m = _mitte(LICHT + i)
		rand = Formen.fels(m, i, 1.6)
		blatt.draw_colored_polygon(PackedVector2Array([rand[3], rand[4], rand[5], rand[6], m + Vector2(4, 3) * 1.6]), w)
	for i in SINNBILDER.size():
		Formen.symbol(blatt, SINNBILDER[i], _mitte(SYMBOL + i), HALB * 1.5, w)


## Ein Bild mit Radius r. Ergebnis: false, wenn es die Bilder noch nicht gibt
static func malen(flaeche: CanvasItem, nummer: int, m: Vector2, r: float, farbe: Color, basis := HALB) -> bool:
	if textur == null:
		return false
	var halb := r * ZELLE * 0.5 / basis
	flaeche.draw_texture_rect_region(textur, Rect2(m.x - halb, m.y - halb, halb * 2.0, halb * 2.0),
		Rect2((nummer % SPALTEN) * ZELLE, (nummer / SPALTEN) * ZELLE, ZELLE, ZELLE), farbe)
	return true


static func rechteck(flaeche: CanvasItem, wo: Rect2, farbe: Color) -> void:
	if textur:
		flaeche.draw_texture_rect_region(textur, wo, Rect2(_mitte(VOLL) - Vector2(8, 8), Vector2(16, 16)), farbe)
	else:
		flaeche.draw_rect(wo, farbe)


static func symbol(flaeche: CanvasItem, art: int, m: Vector2, r: float, farbe: Color) -> void:
	if art == Daten.FORSCHER:
		art = Daten.LABOR
	var gleich: int = {Daten.PLASMAFABRIK: Daten.FABRIK, Daten.GLASFABRIK: Daten.FABRIK, Daten.NOVAGIESSEREI: Daten.GIESSEREI}.get(art, art)
	var i := SINNBILDER.find(gleich)
	if i < 0 or not malen(flaeche, SYMBOL + i, m, r, farbe, HALB * 1.5):
		Formen.symbol(flaeche, art, m, r, farbe)
	elif Daten.REZEPTE.has(art):
		var p: int = Daten.REZEPTE[art][2]
		malen(flaeche, ROHSTOFF + p, m, r * 0.24, Daten.FARBEN[p])
