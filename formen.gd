class_name Formen
## Zeichenhilfen. Jeder Rohstoff hat neben der Farbe auch eine eigene Form.


## Gefuellte Form, die von ihrer Mitte aus ueberall sichtbar ist (Kreis, Tropfen, Stern, Zahnrad).
static func faecher(flaeche: CanvasItem, mitte: Vector2, rand: PackedVector2Array, farbe: Color) -> void:
	var n := rand.size()
	var punkte := rand.duplicate()
	punkte.append(mitte)
	var ecken := PackedInt32Array()
	ecken.resize(n * 3)
	for i in n:
		ecken[i * 3] = n
		ecken[i * 3 + 1] = i
		ecken[i * 3 + 2] = (i + 1) % n
	RenderingServer.canvas_item_add_triangle_array(flaeche.get_canvas_item(), ecken, punkte, PackedColorArray([farbe]))
	rand.append(rand[0])
	flaeche.draw_polyline(rand, farbe, 1.2, true)   # Glatter Rand


static func kreis(flaeche: CanvasItem, mitte: Vector2, r: float, farbe: Color) -> void:
	if r < 60.0 and Bilder.malen(flaeche, Bilder.KREIS, mitte, r, farbe, Bilder.R_KREIS):
		return
	flaeche.draw_circle(mitte, r, farbe, true, -1.0, true)


static func ring(flaeche: CanvasItem, mitte: Vector2, r: float, farbe: Color, breite: float, anteil := 1.0) -> void:
	if anteil > 0.0:
		flaeche.draw_arc(mitte, r, -PI / 2.0, -PI / 2.0 + TAU * minf(anteil, 1.0), 48, farbe, breite, true)


static func ring_gestrichelt(flaeche: CanvasItem, mitte: Vector2, r: float, farbe: Color, breite: float, lauf: float) -> void:
	var striche := clampi(int(r / 6.0) * 2, 8, 90)
	for i in striche:
		var w := (i + lauf) * TAU / striche
		flaeche.draw_arc(mitte, r, w, w + TAU / striche * 0.5, 4, farbe, breite, true)


static func stern(mitte: Vector2, zacken: int, aussen: float, innen: float, dreh := -PI / 2.0) -> PackedVector2Array:
	var rand := PackedVector2Array()
	for i in zacken * 2:
		rand.append(mitte + Vector2.from_angle(dreh + i * PI / zacken) * (innen if i % 2 else aussen))
	return rand


static func _vieleck(mitte: Vector2, ecken: int, r: float) -> PackedVector2Array:
	var rand := PackedVector2Array()
	for i in ecken:
		rand.append(mitte + Vector2.from_angle(TAU * i / ecken - PI / 2.0) * r)
	return rand


## Umriss eines Felsens, sieben verschiedene
static func fels(m: Vector2, form_nr: int, mal := 1.0) -> PackedVector2Array:
	var rand := PackedVector2Array()
	for i in 7:
		rand.append(m + Vector2.from_angle(i * TAU / 7.0) * (29.0 + posmod(form_nr * (i + 3), 7)) * mal)
	return rand


## Spitzhacke
static func hacke(flaeche: CanvasItem, m: Vector2, s: float) -> void:
	flaeche.draw_line(m + Vector2(-5, 6) * s, m + Vector2(4, -4) * s, Color("e8f0f5"), 3.0 * s, true)
	flaeche.draw_arc(m + Vector2(-1, 1) * s, 9.0 * s, -1.35, -0.2, 12, Color("e8f0f5"), 3.6 * s, true)


static func rohstoff(flaeche: CanvasItem, art: int, m: Vector2, r: float, farbe: Color) -> void:
	if Bilder.malen(flaeche, Bilder.ROHSTOFF + art, m, r, farbe):
		return
	match art:
		Daten.MOOS:
			kreis(flaeche, m, r, farbe)
		Daten.KRISTALL:
			faecher(flaeche, m, _vieleck(m, 4, r * 1.25), farbe)
		Daten.GLUT:
			faecher(flaeche, m, _vieleck(m + Vector2(0, r * 0.15), 3, r * 1.3), farbe)
		Daten.AETHER:
			flaeche.draw_circle(m, r * 0.8, farbe, false, r * 0.6, true)
		Daten.HARZ:
			faecher(flaeche, m, _vieleck(m, 6, r * 1.15), farbe)
		Daten.PLASMA:
			faecher(flaeche, m, stern(m, 5, r * 1.35, r * 0.6), farbe)
		Daten.GLAS:
			var rand := _vieleck(m, 4, r)
			rand.append_array([rand[0], rand[1]])
			flaeche.draw_polyline(rand, farbe, r * 0.5, true)
		Daten.GRANULAT:
			for p: Vector2 in [Vector2(0, -0.55), Vector2(-0.65, 0.45), Vector2(0.65, 0.45)]:
				kreis(flaeche, m + p * r, r * 0.55, farbe)
		Daten.SCHLACKE:   # Klumpen
			var klumpen := PackedVector2Array()
			for p: Vector2 in [Vector2(-1, 0.1), Vector2(-0.45, -0.85), Vector2(0.35, -0.7), Vector2(1, -0.1), Vector2(0.7, 0.8), Vector2(-0.6, 0.8)]:
				klumpen.append(m + p * r * 1.1)
			faecher(flaeche, m, klumpen, farbe)
		Daten.LEGIERUNG:
			flaeche.draw_rect(Rect2(m - Vector2(r, r * 0.75), Vector2(r * 2.0, r * 1.5)), farbe)
		Daten.NOVA:
			faecher(flaeche, m, stern(m, 4, r * 1.6, r * 0.5), farbe)


## Sinnbild im Blob, auch fuer die Bauauswahl
static func symbol(flaeche: CanvasItem, art: int, m: Vector2, r: float, farbe: Color, w := 0.0) -> void:
	var breite := r * 0.17
	match art:
		Daten.LABOR, Daten.FORSCHER:
			for i in 3:
				kreis(flaeche, m + Vector2.from_angle(w + i * TAU / 3.0) * r * 0.42, r * 0.16, farbe)
		Daten.FABRIK, Daten.PLASMAFABRIK, Daten.GLASFABRIK:
			var rand := PackedVector2Array()
			for i in 24:
				rand.append(m + Vector2.from_angle(w + i * TAU / 24.0) * r * (0.58 if i % 4 < 2 else 0.42))
			faecher(flaeche, m, rand, farbe)
			_produkt(flaeche, art, m, r)
		Daten.SCHLACKEKNOTEN:
			ring(flaeche, m, r * 0.4, farbe, r * 0.16)
			kreis(flaeche, m, r * 0.14, farbe)
		Daten.BRENNER:   # Flamme
			var zucken := 0.06 * sin(w * 3.3)
			var kurve := Curve2D.new()
			kurve.add_point(Vector2(0, -0.62 - zucken), Vector2.ZERO, Vector2(0.12, 0.32 + zucken))
			kurve.add_point(Vector2(0.42, 0.22), Vector2(0.08, -0.34), Vector2(-0.06, 0.28))
			kurve.add_point(Vector2(-0.42, 0.22), Vector2(0.06, 0.28), Vector2(-0.04, -0.24))
			kurve.add_point(Vector2(-0.18, -0.32), Vector2(-0.02, 0.22), Vector2(0.14, 0.08))
			kurve.add_point(Vector2(0, -0.62 - zucken), Vector2(0, 0.2), Vector2.ZERO)
			var flamme := PackedVector2Array()
			for p in kurve.tessellate(4, 6.0):
				flamme.append(m + p * r)
			flamme.remove_at(flamme.size() - 1)
			if not Geometry2D.triangulate_polygon(flamme).is_empty():
				flaeche.draw_colored_polygon(flamme, farbe)
			kreis(flaeche, m + Vector2(0, 0.22) * r, r * (0.16 + zucken * 0.5), Color(1.0, 0.89, 0.59, 0.9))
		Daten.OFEN:   # Trichter und Koerner
			var trichter := PackedVector2Array()
			for p: Vector2 in [Vector2(-0.55, -0.5), Vector2(0.55, -0.5), Vector2(0.14, 0.02), Vector2(-0.14, 0.02)]:
				trichter.append(m + p * r)
			faecher(flaeche, m + Vector2(0, -0.25) * r, trichter, farbe)
			for p: Vector2 in [Vector2(0, 0.22), Vector2(-0.26, 0.45), Vector2(0.26, 0.45)]:
				kreis(flaeche, m + p * r, r * 0.12, farbe)
		Daten.GIESSEREI, Daten.NOVAGIESSEREI:
			var rand := PackedVector2Array()
			for p: Vector2 in [Vector2(-0.6, -0.4), Vector2(0.6, -0.4), Vector2(0.38, 0.5), Vector2(-0.38, 0.5)]:
				rand.append(m + p * r)
			faecher(flaeche, m, rand, farbe)
			_produkt(flaeche, art, m, r)
		Daten.VERSTAERKER:
			_zug(flaeche, m, r, [Vector2(-0.35, 0.05), Vector2(0, -0.3), Vector2(0.35, 0.05)], farbe, breite)
			_zug(flaeche, m, r, [Vector2(-0.35, 0.4), Vector2(0, 0.05), Vector2(0.35, 0.4)], farbe, breite)
		Daten.SPEICHER:
			flaeche.draw_rect(Rect2(m - Vector2.ONE * r * 0.36, Vector2.ONE * r * 0.72), farbe, false, r * 0.13)
			_zug(flaeche, m, r, [Vector2(-0.36, -0.02), Vector2(0.36, -0.02)], farbe, r * 0.13)
		Daten.WEICHE:
			_zug(flaeche, m, r, [Vector2(0, 0.45), Vector2(0, 0.05), Vector2(-0.36, -0.36)], farbe, breite)
			_zug(flaeche, m, r, [Vector2(0, 0.05), Vector2(0.36, -0.36)], farbe, breite)
		Daten.PRESSE:
			_zug(flaeche, m, r, [Vector2(-0.5, -0.28), Vector2(-0.16, 0), Vector2(-0.5, 0.28)], farbe, breite)
			_zug(flaeche, m, r, [Vector2(0.5, -0.28), Vector2(0.16, 0), Vector2(0.5, 0.28)], farbe, breite)
		Daten.PORTAL:
			flaeche.draw_arc(m, r * 0.26, w, w + 4.4, 20, farbe, breite, true)
			flaeche.draw_arc(m, r * 0.5, 1.0 - w * 0.6, 5.4 - w * 0.6, 24, farbe, breite, true)
		Daten.TURM:
			var auge := PackedVector2Array()
			for i in 25:
				var a := i * TAU / 24.0
				auge.append(m + Vector2(cos(a) * 0.55, sin(a) * 0.34) * r)
			flaeche.draw_polyline(auge, farbe, breite, true)
			kreis(flaeche, m + Vector2(cos(w * 0.4) * r * 0.12, 0), r * 0.17, farbe)


static func _produkt(flaeche: CanvasItem, art: int, m: Vector2, r: float) -> void:
	var p: int = Daten.REZEPTE[art][2]
	rohstoff(flaeche, p, m, r * 0.24, Daten.FARBEN[p])


static func _zug(flaeche: CanvasItem, m: Vector2, r: float, punkte: Array, farbe: Color, breite: float) -> void:
	var linie := PackedVector2Array()
	for p: Vector2 in punkte:
		linie.append(m + p * r)
	flaeche.draw_polyline(linie, farbe, breite, true)
	for p in [linie[0], linie[linie.size() - 1]]:
		kreis(flaeche, p, breite / 2.0, farbe)


## Weicher, leicht wabernder Tropfen
## Vereinigung runder Felder: Kreise, dazwischen Stege
static func form(flaeche: CanvasItem, zellen: Array[Vector2], feld: float, h: float, farbe: Color) -> void:
	for z in zellen:
		var m := z * feld
		kreis(flaeche, m, h, farbe)
		var rechts := zellen.has(z + Vector2(1, 0))
		var unten := zellen.has(z + Vector2(0, 1))
		if rechts:
			Bilder.rechteck(flaeche, Rect2(m.x, m.y - h, feld, 2.0 * h), farbe)
		if unten:
			Bilder.rechteck(flaeche, Rect2(m.x - h, m.y, 2.0 * h, feld), farbe)
		if rechts and unten and zellen.has(z + Vector2(1, 1)):
			Bilder.rechteck(flaeche, Rect2(m.x, m.y, feld, feld), farbe)


static func tropfen(flaeche: CanvasItem, m: Vector2, r: float, farbe: Color, t: float) -> void:
	var rand := PackedVector2Array()
	for i in 36:
		var w := TAU * i / 36.0
		rand.append(m + Vector2.from_angle(w) * r * (1.0 + (sin(w * 3.0 + t * 1.3) + sin(w * 2.0 - t * 0.9)) * 0.025))
	faecher(flaeche, m, rand, farbe)


## Verbindung, die sich an den Enden zu den Blobs hin verbreitert. Haengt ihre Dreiecke an die drei Listen an,
## so kommt das ganze Leitungsnetz mit einem einzigen Zeichenaufruf aus. saum = weicher Rand in Kartenpixeln
static func strang(ecken: PackedInt32Array, punkte: PackedVector2Array, farben: PackedColorArray, a: Vector2, b: Vector2, breite: float, ende: float, farbe: Color, saum: float) -> void:
	var quer := (b - a).normalized().orthogonal()
	var laenge := a.distance_to(b)
	var klar := Color(farbe, 0.0)
	var start := punkte.size()
	for i in 21:
		var t := i / 20.0
		var rand := minf(t, 1.0 - t) * laenge
		var halb := breite / 2.0 + ende * exp(-pow(rand / (ende * 1.9), 2.0))
		var mitte := a.lerp(b, t)
		punkte.append(mitte + quer * (halb + saum))
		punkte.append(mitte + quer * halb)
		punkte.append(mitte - quer * halb)
		punkte.append(mitte - quer * (halb + saum))
		farben.append(klar)
		farben.append(farbe)
		farben.append(farbe)
		farben.append(klar)
		if i > 0:
			for j in 3:
				var k := start + i * 4 + j
				ecken.append_array([k - 4, k - 3, k, k - 3, k + 1, k])
