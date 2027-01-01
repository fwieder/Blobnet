class_name Netz
extends RefCounted
## Die ganze Spiellogik ohne Grafik. Der Kern liegt auf Feld (0, 0).
## Felder sind Vector2 mit ganzen Zahlen.

signal geliefert(kern: Blob)
signal gewachsen(blob: Blob)
signal gekippt(blob: Blob)
signal entwickelt(bereich: int, stufe: int)
signal gewonnen
signal freigelegt(vorkommen: int, felder: int)   ## Ein Fels ist weg: so viele Vorkommen und Felder sind neu zu sehen

const UNENDLICH := INF
const M32 := 0xFFFFFFFF


class Vorkommen:
	var feld: Vector2
	var art: int
	var reich: bool                  ## Liegt im Nebel und gibt doppelt so viel
	var voll: float
	var rest: float


class Blob:
	var feld: Vector2
	var art: int
	var stufe := 1
	var puffer := 0.0                ## Durchsatz, nach dem sich der Platz fuer wartende Pakete richtet
	var folge: Array[int] = []       ## Warteschlange: -1 = naechste Stufe, sonst Nummer in Daten.UPS
	var plan: Array[int] = []        ## Zentren: Themen, die als Naechstes drankommen
	var teile: Array = []            ## Anbauten: Versatz zum Anker bei Drehung 0 oder null
	var up: Array[int] = []          ## gekaufte Upgrades, siehe Daten.UPS
	var spez := 0                    ## 0 = noch keine Spezialisierung, sonst 1 bis 3
	var roh := -1                    ## Rohstoff, nur bei Sammlern
	var vorkommen: Vorkommen = null
	var leitungen: Array[Leitung] = []
	var bezahlt: Array[float] = Daten.leer()
	# Ein Paket ist eine Zahl: Einer = Rohstoff, Zehner = zusaetzliche Menge aus der Presse
	var lager: Array[int] = []
	var weg := UNENDLICH             ## Reisezeit zum naechsten Kern, UNENDLICH = nicht verbunden
	var w: Array[float] = []         ## dasselbe je Rohstoff (Weichen und Fabriken sperren)
	var f: Array[float] = []         ## Reisezeit zur naechsten Fabrik, die den Rohstoff gerade braucht
	var g: Array[float] = []         ## Reisezeit zur naechsten Fabrik, die ihn verarbeiten kann
	var v: Array[float] = []         ## Reisezeit zum naechsten Verbrenner
	var suchwert := UNENDLICH        ## Zwischenwert der Wegsuche
	var produktion := 0.0
	var pause := 0.0
	var stau := 0.0                  ## 0 bis 1: wie oft dieser Blob der Engpass ist
	var zaehler := 0
	var fluss := 0.0                 ## Pakete pro Sekunde
	var schub := 1.0                 ## Verstaerker
	var schonung := 1.0              ## Landvermesser
	var halten := false              ## Lager haelt Pakete zurueck
	var angetrieben := false         ## haengt an einem Verstaerker
	var feuer: Array[float] = Daten.leer()    ## Verbrenner: seit der letzten Messung verbrannt
	var brand: Array[float] = Daten.leer()    ## Verbrenner: pro Sekunde
	var sog := 1.0
	var glut := 0.0
	var gruppe := -1                 ## Sammler, die sich Granulat teilen
	var hunger := false
	var fuell := 0.0                 ## Granulat pro Sekunde, geglaettet
	var bekam := 0.0
	var dreh := 0
	var klein := false               ## alter Spielstand: hier passt die grosse Form nicht hin
	var hoehle := false              ## Leeres Vorkommen: Kaverne
	var schlacke := 0.0              ## Vorrat in Fabrik und Aufbereitung
	var ein: Array[float] = [0.0, 0.0]        ## Zutaten der Fabrik
	var will: Array[bool] = [false, false]
	var anteil := 1.0                ## So viel duerfen Fabriken hoechstens nehmen, der Rest geht zum Kern
	var abzweig := 0.0
	var eingaenge_ok := true         ## Giesserei: jede Zutat hat ihre eigene Leitung
	var extra := 0.0
	var press: Array[float] = Daten.leer()
	var press_zeit: Array[float] = Daten.leer()
	var sperre: Dictionary = {}      ## Weiche: gesperrte [Rohstoff, Nachbarfeld]
	var projekt: Dictionary = {}     ## Entwicklung: i, stufe, preis, dauer, rest
	var bau: Dictionary = {}         ## Umbau: rest, dauer
	# Nur fuer die Anzeige
	var radius := -1.0
	var neu := -100.0

	func _init() -> void:
		teile.resize(Daten.U_KAUF)
		up.resize(Daten.U_KAUF)
		for liste: Array[float] in [w, f, g, v]:
			liste.resize(Daten.ARTEN)
			liste.fill(UNENDLICH)

	func ist_kern() -> bool:
		return art == Daten.KERN or art == Daten.NEBENKERN

	func ist_fabrik() -> bool:
		return Daten.REZEPTE.has(art)

	## Sammler an einem Schlackerohr: Granulat fuellt sein Vorkommen auf.
	func hat_rohr() -> bool:
		return art == Daten.SAMMLER and leitungen.any(func(l: Leitung) -> bool: return l.k == Daten.L_ROHR)

	func ist_giesserei() -> bool:
		return art == Daten.GIESSEREI or art == Daten.NOVAGIESSEREI

	func verbunden() -> bool:
		return weg < UNENDLICH

	func rezept_liste() -> Array:
		return Daten.REZEPTE[art]

	func produkt() -> int:
		return rezept_liste()[2]

	## 0 oder 1, wenn der Rohstoff eine Zutat ist, sonst -1
	func zutat(r: int) -> int:
		var i := rezept_liste().find(r)
		return i if i < 2 else -1

	func platz() -> int:
		if art == Daten.SPEICHER:
			return int(Daten.PLATZ[stufe - 1]) * (3 if spez == 1 else 1)
		if art == Daten.PORTAL and spez == 1:
			return Daten.LAGER * 10
		return maxi(Daten.LAGER, floori(puffer / 2.0))


class Leitung:
	var folge: Array[int] = []       ## Warteschlange: -1 = naechste Stufe, sonst Nummer in Daten.UPS
	var ia := 0                      ## Feld von a, an dem sie haengt
	var ib := 0
	var pa := Vector2.ZERO           ## dieses Feld auf der Karte
	var pb := Vector2.ZERO
	var a: Blob
	var b: Blob
	var stufe := 1
	var portal := false
	var k := 0                       ## Leitungsart, siehe Daten.L_ROHR und L_SCHUB
	var rohr := false                ## Schlackerohr
	var zu := 0                      ## 1 = von a nach b gesperrt, 2 = von b nach a
	var laenge := 0.0
	var pause := 0.0
	var pakete: Array[Paket] = []
	var bezahlt: Array[float] = Daten.leer()
	var stau := 0.0
	var zaehler := 0
	var fluss := 0.0
	var strom: Array[float] = []     ## Pakete pro Sekunde je Rohstoff: erst von a nach b, dann zurueck
	var strom_zaehler: Array[float] = []
	var zuletzt: Blob = null
	var sorte: Dictionary = {}       ## Giesserei -> Zutat, die durch diese Leitung kommt
	var bau: Dictionary = {}         ## Leitungen werden sofort ausgebaut, das bleibt leer
	var spez := 0

	func _init() -> void:
		for liste: Array[float] in [strom, strom_zaehler]:
			liste.resize(2 * Daten.ARTEN)
			liste.fill(0.0)

	## [[Rohstoff, Menge pro Sekunde]] in eine Richtung, groesste zuerst
	func stroeme(zurueck: bool) -> Array:
		var ergebnis := []
		for r in Daten.ARTEN:
			var x := strom[r + (Daten.ARTEN if zurueck else 0)]
			if x > 0.04:
				ergebnis.append([r, x])
		ergebnis.sort_custom(func(p: Array, q: Array) -> bool: return p[1] > q[1])
		return ergebnis

	func gesperrt(von: Blob) -> bool:
		return zu & (1 if von == a else 2) > 0

	func ende(blob: Blob) -> Vector2:
		return pa if blob == a else pb

	func anderer(blob: Blob) -> Blob:
		return b if blob == a else a

	func tempo() -> float:
		return Daten.L_TEMPO[stufe - 1]


class Paket:
	var inhalt: int
	var von: Blob
	var nach: Blob
	var s := 0.0                     ## Zurueckgelegte Felder


var samen := 0
var schwer := 0
var welche := 0                               ## Nummer der Karte, siehe Daten.land
var land: Dictionary = Daten.KARTEN[0]
var gefuellt_summe := 0.0
var up: Array[int] = []                       ## erforschte Level der Daten.UPS
var lern: Dictionary = {}                     ## Stand der Aufgaben auf den ersten Karten: {i, gefuellt, halt, summe}, sonst leer
var zeit := 0.0
var fertig := false
var kern: Blob
var vorkommen: Dictionary[Vector2, Vorkommen] = {}
var felsen: Dictionary[Vector2, bool] = {}
var ab_brenner: Blob = null                   ## Verbrenner, der Vorraete aus dem Kern nimmt
var ab_roh: Array[int] = []                   ## diese Rohstoffe
var ab_rest := 0.9                            ## und so viel bleibt uebrig
var gestein: Dictionary[Vector2, int] = {}    ## nur in der Welt: Haerte je Fels, Nummer in Daten.GESTEIN
var graben: Array[Dictionary] = []            ## Felsen, an denen gerade gegraben wird: {feld, rest, dauer, preis}
var grab_plan: Array[Vector2] = []            ## und die danach
var freie: Array[Vector2] = []                ## alles, was schon weggegraben ist
var offen: Dictionary[Vector2, bool] = {}     ## Felder, die vom Kern aus frei liegen
var hell: Dictionary[Vector2, bool] = {}      ## dazu der Rand drumherum, das sieht man
var blobs: Dictionary[Vector2, Blob] = {}
var leitungen: Array[Leitung] = []
var sicht: Dictionary[Vector2, float] = {}    ## Spaehturm-Feld -> Radius
var sicht_version := 0
var vorrat: Array[float] = Daten.mal([60.0])
var rate: Array[float] = Daten.leer()
var tech: Array[int] = []                     ## Entwickelte Stufe je Bereich, 0 = nicht erforscht
var ueber: Array[bool] = []                   ## Rohstoffe, die nicht mehr in den Kern passen
var ruhe: Array[bool] = []                    ## Rohstoffe, die gerade niemand braucht

var waerme := 0.0                             ## Bonus der Verbrenner auf Forschung und Umbau
var _raster: Dictionary = {}                  ## Feld -> Blob, der es belegt

var _lagerplatz := 0.0
var _hunger_stand := ""
var _fassung := 1.0                           ## Faktor auf das Fassungsvermoegen des Kerns
var _einnahmen: Array[float] = Daten.leer()
var _messzeit := 0.0
var _zufall := 0
var _bedarf_stand := ""


func _init(karten_samen := 0, schwierigkeit := 0, karte := 0) -> void:
	welche = karte if Daten.gibt_karte(karte) else 0
	land = Daten.land(welche)
	samen = karten_samen
	schwer = schwierigkeit
	ruhe.resize(Daten.ARTEN)
	ueber.resize(Daten.ARTEN)
	tech.resize(Daten.BEREICHE_ANZAHL)
	up.resize(Daten.UPS.size())
	for i in tech.size():
		tech[i] = anfang(i)
	kern = neuer_blob(Vector2.ZERO, Daten.KERN)
	if land.has("aufgaben"):
		_level_start()
	elif welt():
		_welt_erzeugen()
		_lichten(Vector2.ZERO)
	else:
		_karte_erzeugen()
	wege()


# --- Die ersten Karten mit eigenen Zielen ----------------------------------

func _level_start() -> void:
	kern.stufe = land.kern
	vorrat = Daten.voll(land.vorrat)
	for i: int in land.tech:
		tech[i] = land.tech[i]
	for o: Array in land.vork:
		var v := Vorkommen.new()
		v.feld = Vector2(o[0], o[1])
		v.art = o[2]
		v.reich = o.size() > 4
		v.voll = floorf(float(o[3]) * Daten.L_RESERVE[schwer] + 0.5)
		v.rest = v.voll
		vorkommen[v.feld] = v
	for o: Array in land.felsen:
		felsen[Vector2(o[0], o[1])] = true
	lern = {"i": 0, "gefuellt": 0.0, "halt": 0.0, "summe": null}


func gibt_bau(art: int) -> bool:
	return not land.has("erlaubt") or land.erlaubt.has(art)


func gibt_forschung(i: int) -> bool:
	return not land.has("forsch") or land.forsch.has(i)


## Was es auf der Karte nicht gibt, wird mit Moos bezahlt.
func _passend(preis: Array[float]) -> Array[float]:
	if land.has("hat") and not preis.is_empty():
		for r in range(1, Daten.ARTEN):
			if preis[r] > 0.0 and not land.hat.has(r):
				preis[0] += preis[r]
				preis[r] = 0.0
	return preis


## Leer, wenn es keine gibt oder alle geschafft sind
func aufgabe() -> Dictionary:
	return land.aufgaben[lern.i] if not lern.is_empty() and lern.i < land.aufgaben.size() else {}


## [erreicht, noetig]
func lern_wert(a: Dictionary) -> Array[float]:
	var alle := blobs.values().filter(func(b: Blob) -> bool: return b.verbunden() and b.bau.is_empty())
	var zahl := func(regel: Callable) -> float: return alle.filter(regel).size()
	var wert := 0.0
	match a.art:
		"sammler": wert = zahl.call(func(b: Blob) -> bool: return b.art == Daten.SAMMLER and b.roh == a.r)
		"kern": wert = kern.stufe
		"tech": wert = tech[a.i]
		"rate": wert = floorf((rate.reduce(func(x: float, y: float) -> float: return x + y) if a.r < 0 else rate[a.r]) * 10.0 + 1e-6) / 10.0
		"vorrat": wert = floorf(vorrat[a.r])
		"durch": wert = zahl.call(func(b: Blob) -> bool: return b.hoehle and belegt(b, 0) > 1)
		"hoehlen": wert = zahl.call(func(b: Blob) -> bool: return b.hoehle)
		"schlacke": wert = zahl.call(func(b: Blob) -> bool: return b.ist_fabrik() and b.w[Daten.SCHLACKE] < INF)
		"gefuellt": wert = floorf(lern.gefuellt)
		"kreis": wert = floorf(lern.halt)
	return [wert, float(a.n)]


## Einmal je Sekunde. Ergebnis: wie viele Aufgaben gerade geschafft wurden
func lern_pruefen(delta: float) -> int:
	var neu := 0
	lern.gefuellt += gefuellt_summe
	gefuellt_summe = 0.0
	while lern.i < land.aufgaben.size():
		var a: Dictionary = land.aufgaben[lern.i]
		if a.art == "kreis":   # Das Produkt kommt an, und die Vorkommen werden zusammen nicht weniger
			var summe := 0.0
			for b: Blob in blobs.values():
				if b.art == Daten.SAMMLER and b.verbunden() and b.roh in Daten.REZEPTE[Daten.FABRIK]:
					summe += b.vorkommen.rest
			if rate[a.r] > 0.08 and lern.summe != null and summe >= lern.summe - 12.0:
				lern.halt += delta
			else:
				lern.halt = 0.0
				lern.summe = summe
		var stand := lern_wert(a)
		if stand[0] < stand[1]:
			break
		lern.i += 1
		lern.halt = 0.0
		lern.summe = null
		neu += 1
	return neu


# --- Karte ----------------------------------------------------------------
# Derselbe Zufall wie in der Web-Version: gleicher Samen, gleiche Karte.

static func _i32(x: int) -> int:
	x &= M32
	return x - 0x100000000 if x >= 0x80000000 else x


func _zufallszahl() -> float:
	_zufall = _i32(_zufall + 0x6D2B79F5)
	var s := _zufall
	var t := _i32(_i32(s ^ ((s & M32) >> 15)) * _i32(1 | s))
	t = _i32(_i32(t + _i32(_i32(t ^ ((t & M32) >> 7)) * _i32(61 | t))) ^ t)
	return float((t ^ ((t & M32) >> 14)) & M32) / 4294967296.0


## Naechstes Feld; "+ 0.0" macht aus -0 eine 0.
static func runden(v: Vector2) -> Vector2:
	return Vector2(floorf(v.x + 0.5) + 0.0, floorf(v.y + 0.5) + 0.0)


func _zufallsfeld(von: float, bis: float) -> Vector2:
	var d := von + _zufallszahl() * (bis - von)
	var winkel := _zufallszahl() * TAU
	return Vector2(floorf(cos(winkel) * d + 0.5) + 0.0, floorf(sin(winkel) * d + 0.5) + 0.0)


static func abstand(a: Vector2, b: Vector2) -> float:
	var dx := float(a.x) - float(b.x)
	var dy := float(a.y) - float(b.y)
	return sqrt(dx * dx + dy * dy)


func _karte_erzeugen() -> void:
	_zufall = _i32(samen)
	for gruppe in Daten.VORKOMMEN:
		var nah: bool = gruppe[2] > 3 and gruppe[2] <= Daten.SICHT
		var von: float = gruppe[2] * land.weit if nah else float(gruppe[2])
		var bis: float = minf(gruppe[3] * land.weit, Daten.RADIUS - 2.0) if nah else float(gruppe[3])
		var fehlen: int = ceili(gruppe[1] * 0.4) if gruppe[0] == land.wenig and nah else gruppe[1]
		var versuch := 0
		while fehlen > 0 and versuch < 5000:
			var feld := _zufallsfeld(von, bis)
			var weit := abstand(feld, Vector2.ZERO)
			# Erst grosszuegig verteilen, notfalls enger werden.
			var luecke := 4.0 if versuch < 2500 else 2.0
			versuch += 1
			if weit < von or weit > bis or _vorkommen_nahe(feld, luecke):
				continue
			var v := Vorkommen.new()
			v.feld = feld
			v.art = gruppe[0]
			v.reich = gruppe[2] > Daten.SICHT
			v.voll = floorf(Daten.RESERVE[v.art] * (Daten.AUSSEN if v.reich else 1.0)
				* float(Daten.SCHWER[schwer].reserve) * float(land.reserve) + 0.5)
			v.rest = v.voll
			vorkommen[feld] = v
			fehlen -= 1
	for i in ceili(150.0 * land.fels):
		var feld := _zufallsfeld(3.0, Daten.RADIUS)
		var brocken := 2 + floori(_zufallszahl() * 4.0)
		while brocken > 0:
			var weit := abstand(feld, Vector2.ZERO)
			if weit > 2.5 and weit <= Daten.RADIUS and not _vorkommen_nahe(feld, 1.6):
				felsen[feld] = true
			if _zufallszahl() < 0.5:
				feld.x += 1.0 if _zufallszahl() < 0.5 else -1.0
			else:
				feld.y += 1.0 if _zufallszahl() < 0.5 else -1.0
			brocken -= 1


# --- Die Welt: alles ist Fels ---------------------------------------------

func welt() -> bool:
	return land.has("welt")


## Faktor auf alle Zeiten
func zeit_mal() -> float:
	return Daten.ZEIT if welt() else 1.0


## Frei sind nur der Platz um den Kern, die Vorkommen und ein paar Hoehlen.
func _welt_erzeugen() -> void:
	_zufall = _i32(samen)
	var p1 := _zufallszahl() * 6.28
	var p2 := _zufallszahl() * 6.28
	for gruppe in Daten.W_VORK:
		var von: float = gruppe[2]
		var bis: float = gruppe[3]
		var fehlen: int = gruppe[1]
		var versuch := 0
		while fehlen > 0 and versuch < 5000:
			var feld := _zufallsfeld(von, bis)
			var weit := abstand(feld, Vector2.ZERO)
			var luecke := 4.0 if versuch < 2500 else 2.3
			versuch += 1
			if weit < von - 0.2 or weit > bis + 0.2 or _vorkommen_nahe(feld, luecke):
				continue
			var v := Vorkommen.new()
			v.feld = feld
			v.art = gruppe[0]
			v.reich = von >= Daten.W_REICH
			v.voll = floorf(Daten.RESERVE[v.art] * (Daten.AUSSEN if v.reich else 1.0) * float(Daten.SCHWER[0].reserve) + 0.5)
			v.rest = v.voll
			vorkommen[feld] = v
			fehlen -= 1
	var hohl: Dictionary[Vector2, bool] = {}
	var nr := 0
	for feld: Vector2 in vorkommen:
		if nr % 3 == 0 and abstand(feld, Vector2.ZERO) > 7.0:
			_hoehle(hohl, feld, int(6.0 + _zufallszahl() * 9.0))
		nr += 1
	for i in 16:
		var winkel := _zufallszahl() * 6.283
		var d := 8.0 + _zufallszahl() * 27.0
		_hoehle(hohl, Vector2(floorf(cos(winkel) * d + 0.5) + 0.0, floorf(sin(winkel) * d + 0.5) + 0.0), int(6.0 + _zufallszahl() * 12.0))
	var rand := int(Daten.RADIUS)
	for x in range(-rand, rand + 1):
		for y in range(-rand, rand + 1):
			var feld := Vector2(x, y)
			var d := abstand(feld, Vector2.ZERO)
			if d > Daten.RADIUS or d <= 2.4 or vorkommen.has(feld) or hohl.has(feld):
				continue
			var q := d + minf(2.5, maxf(0.0, d - 7.0) * 0.5) * (sin(x * 0.55 + p1) * cos(y * 0.47 + p2) + 0.35 * (_zufallszahl() - 0.5))
			felsen[feld] = true
			gestein[feld] = Daten.G_GRENZE.filter(func(g: float) -> bool: return q >= g).size()


func _hoehle(hohl: Dictionary[Vector2, bool], feld: Vector2, laenge: int) -> void:
	for i in laenge:
		var weit := abstand(feld, Vector2.ZERO)
		if weit > 5.5 and weit < Daten.RADIUS - 2.0:
			for dazu: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2(0, 1)]:
				hohl[feld + dazu] = true
		if _zufallszahl() < 0.5:
			feld.x += 1.0 if _zufallszahl() < 0.5 else -1.0
		else:
			feld.y += 1.0 if _zufallszahl() < 0.5 else -1.0


## Breitet das Licht von einem freien Feld weiter aus.
func _lichten(start: Vector2) -> void:
	offen[start] = true
	hell[start] = true
	var liste: Array[Vector2] = [start]
	while not liste.is_empty():
		var mitte: Vector2 = liste.pop_back()
		for i in range(-1, 2):
			for j in range(-1, 2):
				var feld := mitte + Vector2(i, j)
				if abstand(feld, Vector2.ZERO) > Daten.RADIUS:
					continue
				hell[feld] = true
				if not offen.has(feld) and not felsen.has(feld):
					offen[feld] = true
					liste.append(feld)
	sicht_version += 1


func am_freien(feld: Vector2) -> bool:
	for i in range(-1, 2):
		for j in range(-1, 2):
			if offen.has(feld + Vector2(i, j)):
				return true
	return false


func grab_preis(feld: Vector2) -> Array[float]:
	return Daten.mal(Daten.GESTEIN[gestein[feld]].preis, pow(Daten.G_BILLIG, tech[Daten.GRABEN] - 1))


func grab_dauer(feld: Vector2) -> float:
	return Daten.GESTEIN[gestein[feld]].dauer * zeit_mal() / pow(Daten.G_TEMPO, tech[Daten.GRABEN] - 1)


## Leer, wenn man diesen Fels ausgraben kann, "-" wenn dort keiner zu sehen ist
func grab_fehler(feld: Vector2) -> String:
	if not welt() or not gestein.has(feld) or not sichtbar(feld):
		return "-"
	var g: Dictionary = Daten.GESTEIN[gestein[feld]]
	if tech[Daten.GRABEN] >= g.ab:
		return ""
	return Daten.t("%s is too hard. It needs digging level %d, from a development center.", "%s ist zu hart. Dafür brauchst du Graben Stufe %d aus einem Entwicklungszentrum.") % [Daten.t(g.name[0], g.name[1]), g.ab]


func wird_gegraben(feld: Vector2) -> bool:
	return grab_plan.has(feld) or graben.any(func(g: Dictionary) -> bool: return g.feld == feld)


func grabe(felder: Array) -> bool:
	var ging := false
	for feld: Vector2 in felder:
		if grab_fehler(feld) == "" and not wird_gegraben(feld):
			grab_plan.append(feld)
			ging = true
	return ging


func grab_weg(feld: Vector2) -> bool:
	if grab_plan.has(feld):
		grab_plan.erase(feld)
		return true
	for g in graben:
		if g.feld == feld:
			vorrat = Daten.plus(vorrat, g.preis)
			graben.erase(g)
			return true
	return false


func _fels_weg(feld: Vector2) -> void:
	felsen.erase(feld)
	gestein.erase(feld)
	freie.append(feld)
	_raster = {}


func _graben(delta: float) -> void:
	for g: Dictionary in graben.duplicate():
		g.rest -= delta * (1.0 + waerme)
		if g.rest > 0.0:
			continue
		graben.erase(g)
		var zu_sehen := func() -> int: return vorkommen.keys().filter(sichtbar).size()
		var gesehen: int = zu_sehen.call()
		var felder := hell.size()
		_fels_weg(g.feld)
		if am_freien(g.feld):
			_lichten(g.feld)
		freigelegt.emit(zu_sehen.call() - gesehen, hell.size() - felder)
	while graben.size() < Daten.bagger(tech[Daten.GRABEN]):   # Der Reihe nach. Was noch ganz im Fels steckt, wartet auf seine Nachbarn.
		var i := grab_plan.find_custom(func(feld: Vector2) -> bool: return felsen.has(feld) and am_freien(feld) and grab_fehler(feld) == "")
		if i < 0:
			return
		var feld := grab_plan[i]
		var preis := grab_preis(feld)
		if not bezahlbar(preis):
			return
		_zahlen(preis)
		grab_plan.remove_at(i)
		graben.append({"feld": feld, "rest": grab_dauer(feld), "dauer": grab_dauer(feld), "preis": preis})


func _vorkommen_nahe(feld: Vector2, luecke: float) -> bool:
	for anderes in vorkommen:
		if abstand(anderes, feld) < luecke:
			return true
	return false


func sichtbar(feld: Vector2) -> bool:
	if hell.has(runden(feld)) if welt() else abstand(feld, Vector2.ZERO) <= land.sicht:
		return true
	for turm in sicht:
		if abstand(feld, turm) <= sicht[turm]:
			return true
	return false


func turm_weite(blob: Blob) -> float:
	return Daten.T_WEITE[blob.stufe - 1] + (6.0 if blob.spez == 1 else 0.0)


func _spaehen(blob: Blob) -> void:
	sicht[blob.feld] = turm_weite(blob)
	sicht_version += 1


# --- Blobs und Leitungen anlegen ------------------------------------------

func neuer_blob(feld: Vector2, art: int) -> Blob:
	var blob := Blob.new()
	blob.feld = feld
	blob.art = art
	if art == Daten.SAMMLER:
		blob.vorkommen = vorkommen[feld]
		blob.roh = blob.vorkommen.art
		blob.hoehle = blob.vorkommen.rest <= 0.0
	blobs[feld] = blob
	_raster = {}
	if art == Daten.TURM:
		_spaehen(blob)
	return blob


# --- Formen: Felder eines Gebaeudes in seiner Drehung ---

static func felder_von(art: int, feld: Vector2, dreh: int) -> Array[Vector2]:
	var liste: Array[Vector2] = []
	for o: Vector2 in Daten.FORM.get(art, [Vector2.ZERO]):
		for i in dreh:
			o = Vector2(-o.y, o.x)
		liste.append(feld + o)
	return liste


## Anbauten gehoeren zum Gebaeude. Ihre Felder stehen hinter denen der Form.
func zellen(blob: Blob) -> Array[Vector2]:
	return grund(blob) + _teil_felder(blob, blob.feld, blob.dreh)


static func teil_feld(blob: Blob, u: int, feld: Vector2, dreh: int) -> Vector2:
	var o: Vector2 = blob.teile[u]
	for i in dreh:
		o = Vector2(-o.y, o.x)
	return feld + o


static func _teil_felder(blob: Blob, feld: Vector2, dreh: int) -> Array[Vector2]:
	var liste: Array[Vector2] = []
	for u in blob.teile.size():
		if blob.teile[u] != null:
			liste.append(teil_feld(blob, u, feld, dreh))
	return liste


static func hat_teile(blob: Blob) -> bool:
	return blob.teile.any(func(t: Variant) -> bool: return t != null)


static func alle_felder(blob: Blob, feld: Vector2, dreh: int) -> Array[Vector2]:
	return felder_von(blob.art, feld, dreh) + _teil_felder(blob, feld, dreh)


func grund(blob: Blob) -> Array[Vector2]:
	return [blob.feld] as Array[Vector2] if blob.klein else felder_von(blob.art, blob.feld, blob.dreh)


func gross(blob: Blob) -> bool:
	return not blob.klein and Daten.FORM.has(blob.art)


## Der Blob, der dieses Feld belegt
func feld_blob(feld: Vector2) -> Blob:
	if _raster.is_empty():
		for blob: Blob in blobs.values():
			for z in zellen(blob):
				_raster[z] = blob
		for blob: Blob in blobs.values():
			_raster[blob.feld] = blob
	return _raster.get(feld)


func form_geht(art: int, feld: Vector2, dreh: int, ohne: Blob = null, ohne_leitung: Leitung = null) -> bool:
	var liste := alle_felder(ohne, feld, dreh) if ohne and ohne.art == art else felder_von(art, feld, dreh)
	for z in liste:
		if liste.count(z) > 1:
			return false
		var da := feld_blob(z)
		if _feld_fehler(z) != "" or (da and da != ohne) or vorkommen.has(z) or felsen.has(z):
			return false
		for l in leitungen:
			if not l.portal and l != ohne_leitung and (ohne == null or (l.a != ohne and l.b != ohne)) and punkt_abstand(z, l.pa, l.pb) < 0.45:
				return false
	return true


## Erste Drehung, in der das Gebaeude hier Platz hat, sonst -1
func drehung(art: int, feld: Vector2, ohne: Blob = null, ohne_leitung: Leitung = null, start := 0) -> int:
	if not Daten.FORM.has(art):
		return 0
	for i in 4:
		if form_geht(art, feld, (start + i) % 4, ohne, ohne_leitung):
			return (start + i) % 4
	return -1


func zu_eng(art: int) -> String:
	if not Daten.FORM.has(art):
		return Daten.t("This cell is taken", "Dieses Feld ist belegt")
	return Daten.t("Not enough room here, this building covers %d cells", "Hier ist zu wenig Platz, dieses Gebäude braucht %d Felder") % Daten.FORM[art].size()


static func muster(liste: Array[Vector2]) -> Array[Vector2]:
	var kopie := liste.duplicate()
	kopie.sort()
	return kopie


func drehbar(blob: Blob) -> bool:
	if blob.art in [Daten.KERN, Daten.SAMMLER]:
		return false
	return hat_teile(blob) or (Daten.FORM.has(blob.art) and (blob.klein or dreht(blob.art)))


static func dreht(art: int) -> bool:
	return muster(felder_von(art, Vector2.ZERO, 1)) != muster(felder_von(art, Vector2.ZERO, 0))


## Ergebnis: Fehlertext oder ""
func drehen(blob: Blob) -> String:
	var jetzt := muster(zellen(blob))
	for i in range(0 if blob.klein else 1, 4):
		var d := (blob.dreh + i) % 4
		if muster(alle_felder(blob, blob.feld, d)) == jetzt or not form_geht(blob.art, blob.feld, d, blob):
			continue
		var plan := _umhaengen(blob, blob.feld, d)
		if not plan.has("neu"):
			continue
		_umgehaengt(blob, d, plan.neu)
		wege()
		return ""
	return Daten.t("No room to turn it", "Zum Drehen ist kein Platz")


## Alte Spielstaende: Wo die grosse Form nicht hinpasst, bleibt das Gebaeude klein und rund.
func entfalten() -> void:
	var alle := blobs.values().filter(func(b: Blob) -> bool: return Daten.FORM.has(b.art))
	for blob: Blob in alle:
		blob.klein = true
	_raster = {}
	for blob: Blob in alle:
		var d := drehung(blob.art, blob.feld, blob)
		if d >= 0:
			blob.dreh = d
			blob.klein = false
			_raster = {}


func neue_leitung(a: Blob, b: Blob, ia := 0, ib := 0) -> Leitung:
	var leitung := Leitung.new()
	leitung.a = a
	leitung.b = b
	leitung.ia = ia
	leitung.ib = ib
	leitung.pa = punkt(a, ia)
	leitung.pb = punkt(b, ib)
	leitung.laenge = abstand(leitung.pa, leitung.pb)
	leitung.k = linie_zu(a, b, b.art)
	leitung.stufe = tech[3]
	leitung.rohr = leitung.k == Daten.L_ROHR
	a.leitungen.append(leitung)
	b.leitungen.append(leitung)
	leitungen.append(leitung)
	return leitung


func koppeln(a: Blob, b: Blob) -> void:
	var leitung := neue_leitung(a, b)
	leitung.portal = true
	leitung.laenge = 3.0


## Das zweite Portal oder null
func partner(blob: Blob) -> Blob:
	for leitung in blob.leitungen:
		if leitung.portal:
			return leitung.anderer(blob)
	return null


# --- Kosten ---------------------------------------------------------------

func bezahlbar(kosten: Array[float]) -> bool:
	for i in kosten.size():
		if vorrat[i] + 0.0001 < kosten[i]:
			return false
	return true


func _zahlen(kosten: Array[float], ziel: RefCounted = null) -> void:
	for i in kosten.size():
		vorrat[i] = maxf(vorrat[i] - kosten[i], 0.0)
		if ziel:
			ziel.bezahlt[i] += kosten[i]


## Jedes weitere Zentrum einer Art kostet doppelt so viel.
func art_preis(art: int) -> Array[float]:
	if art == Daten.SPEICHER:   # Jedes weitere Lager kostet die Haelfte mehr.
		var anzahl := 0
		for blob: Blob in blobs.values():
			anzahl += int(blob.art == art)
		return _passend(Daten.mal(Daten.BAU[art].preis, pow(1.5, anzahl)))
	if art != Daten.LABOR and art != Daten.FORSCHER:
		return _passend(Daten.mal(Daten.BAU[art].preis))
	var n := zentren(art).size()
	var faktor := pow(2.0, n) * (2.0 if art == Daten.FORSCHER else 1.0)
	return _passend(Daten.mal([40.0 * faktor, 20.0 * faktor if n > 0 else 0.0, 10.0 * faktor if n > 1 else 0.0]))


func blob_preis(feld: Vector2, art: int) -> Array[float]:
	if vorkommen.has(feld):
		return _passend(Daten.mal(Daten.SAMMLER_PREIS[vorkommen[feld].art]))
	return art_preis(art)


## Lange Leitungen werden ueberproportional teuer.
func leitung_preis(laenge: float) -> Array[float]:
	return Daten.mal([2.0 * laenge + 0.5 * laenge * laenge])


## Womit man anfaengt: Weiche und Entwicklungszentrum muss man nicht erforschen.
static func anfang(i: int) -> int:
	return 1 if i < Daten.ERSTES_GEBAEUDE or i == Daten.WEICHE + 3 or i == Daten.FORSCHER + 3 else 0


## Leitungen und Knoten haben keine eigenen Stufen.
func hoechste_stufe(ding: RefCounted) -> int:
	return 1 if ding is Leitung or Daten.nur_verbindung(ding.art) else Daten.max_stufe(ding.art)


## Leer, wenn die hoechste Stufe erreicht ist
func ausbau_preis(ding: RefCounted) -> Array[float]:
	var stufe: int = ding.stufe
	if stufe >= hoechste_stufe(ding):
		return []
	var feld := bereich(ding)
	if feld >= 0 and stufe >= tech[feld] and not gibt_forschung(feld):
		return []
	var teuer := Daten.teuer(stufe) * (1.0 if lern.is_empty() else Daten.L_AUSBAU)
	if ding.art == Daten.WEICHE:
		return _passend(Daten.mal(Daten.V_PREIS[stufe - 1], 1.0 if lern.is_empty() else Daten.L_AUSBAU))
	if ding == kern:
		return kern_preis(stufe)
	return _passend(Daten.mische(Daten.P_SAMMLER + ding.roh if ding.art == Daten.SAMMLER else ding.art, stufe, Daten.A_FAKTOR[ding.art] * teuer))


## Ab Stufe 3 gewichtet jede Karte die Rohstoffe etwas anders. Leer = weiter geht es auf dieser Karte nicht.
func kern_preis(stufe: int) -> Array[float]:
	var liste := Daten.leer()
	if land.has("preise"):   # Hoehere Runden kosten mehr, aber nie mehr als in den Kern passt, ausser es ist so gewollt
		if not land.preise.has(stufe):
			return []
		var fest: Array = land.preise[stufe]
		for i in fest.size():
			var teurer := Daten.rund(float(fest[i]) * Daten.L_KOSTEN[schwer])
			liste[i] = teurer if fest[i] > Daten.KAP[stufe - 1] else minf(teurer, Daten.KAP[stufe - 1])
		return liste
	var vorlage: Array = Daten.KERN_AUSBAU[stufe - 1]
	for i in vorlage.size():
		var t := sin(samen * 12.9898 + stufe * 78.233 + i * 37.719) * 43758.5453
		var p: float = float(vorlage[i]) * float(Daten.SCHWER[schwer].kosten) * float(land.kosten)
		liste[i] = minf(Daten.rund(p), 290.0) if stufe < 2 else Daten.rund(p * (1.0 if stufe < 3 else 0.8 + 0.4 * (t - floorf(t))))
	return liste


## Weit ziehen: Zwischenknoten von "von" bis zum Feld, auch um Felsen und Blobs herum. A* ueber Felder nahe der geraden
## Linie, wenige Knoten zuerst. Ergebnis {art, punkte, preis, ziel} oder leer. Auf freiem Feld endet die Kette mit einem Knoten.
func kette(von: Blob, vi: int, feld: Vector2) -> Dictionary:
	var ziel := feld_blob(feld)
	var auf_vorkommen := ziel == null and vorkommen.has(feld)
	var mit_rohr := Daten.ist_rohr(von.art) or (ziel != null and Daten.ist_rohr(ziel.art))
	var art := Daten.SCHLACKEKNOTEN if mit_rohr else Daten.KNOTEN
	var k := Daten.L_ROHR if mit_rohr else 0
	var nie := [Daten.VERSTAERKER, Daten.PORTAL]
	if ziel == von or not frei(art) or von.art in nie or (ziel and ziel.art in nie) or _feld_fehler(feld) != "":
		return {}
	var halb := Blob.new()
	halb.art = art
	if art_fehler(von, null, art) != "" or belegt(von, k) >= ports(von, k) \
			or (ziel and (art_fehler(halb, ziel, ziel.art) != "" or belegt(ziel, k) >= ports(ziel, k))) \
			or (auf_vorkommen and art_fehler(halb, null, Daten.SAMMLER) != ""):
		return {}
	var p := punkt(von, vi)
	var geht: Dictionary[Vector2, bool] = {}
	if (ziel == null and not auf_vorkommen and not form_geht(art, feld, 0)) or (auf_vorkommen and _auf_leitung(feld)):
		return {}
	var r1 := grund_weite()
	var r0 := maxf(weite(von), r1)
	var rz := maxf(r1, weite(ziel)) if ziel else r1
	var rm := maxf(r0, rz)
	var start := abstand(p, feld)
	# Ein Schritt: [Feld, bisher, geschaetzt, Vorgaenger, Zahl der Schritte]
	var offen: Array[Array] = [[p, 0.0, start / rm + 0.02 * start, [], 0]]
	var fertige: Dictionary[Vector2, bool] = {}
	for zug in 1500:
		if offen.is_empty():
			break
		var bi := 0
		for i in range(1, offen.size()):
			if offen[i][2] < offen[bi][2] - 1e-9:
				bi = i
		var a: Array = offen[bi]
		offen[bi] = offen[-1]
		offen.pop_back()
		var hier: Vector2 = a[0]
		if fertige.has(hier):
			continue
		var ende := hier == feld
		if not a[3].is_empty():
			var extra := []
			var b: Array = a[3]
			while not b[3].is_empty():
				extra.append([b[3][0], b[0]])
				b = b[3]
			var ohne := []
			if a[3][3].is_empty():
				ohne.append(von)
			if ende and ziel:
				ohne.append(ziel)
			if _strecke(a[3][0], hier, INF, ohne, null, extra) > 0:
				continue
			# Was die Kette selbst schon gebaut hat, darf nicht im Weg liegen
			if extra.any(func(x: Array) -> bool: return punkt_abstand(hier, x[0], x[1]) < 0.45 or punkt_abstand(x[0], a[3][0], hier) < 0.45):
				continue
		fertige[hier] = true
		if ende:
			var punkte: Array[Vector2] = []
			while not a[3].is_empty():
				punkte.push_front(a[0])
				a = a[3]
			if punkte.size() < 2:
				return {}
			var preis := Daten.leer()
			var letztes := p
			for i in punkte.size():
				preis = Daten.plus(preis, leitung_preis(abstand(letztes, punkte[i])))
				letztes = punkte[i]
				if i < punkte.size() - 1 or ziel == null:
					preis = Daten.plus(preis, blob_preis(punkte[i], art))
			return {"art": art, "punkte": punkte, "preis": preis, "ziel": ziel}
		if a[4] >= 9:
			continue
		var r := r0 if a[3].is_empty() else r1
		var w := ceili(maxf(r, rz))
		for i in range(-w, w + 1):
			for j in range(-w, w + 1):
				var dorthin := hier + Vector2(i, j)
				var l := sqrt(float(i * i + j * j))
				var da := dorthin == feld
				if l == 0.0 or l > (maxf(r, rz) if da and ziel else r) + 0.001 or fertige.has(dorthin):
					continue
				if not da:
					if punkt_abstand(dorthin, p, feld) > 4.0:
						continue
					if not geht.has(dorthin):
						geht[dorthin] = form_geht(art, dorthin, 0)
					if not geht[dorthin]:
						continue
				var bisher: float = a[1] + 1.0 + 0.02 * l
				var rest := abstand(dorthin, feld)
				offen.append([dorthin, bisher, bisher + rest / rm + 0.02 * rest, a, a[4] + 1])
	return {}


# --- Automatische Weichen ---

## Rechnet so, als waere die Leitung l bei c schon geteilt
func _geteilt(l: Leitung, c: Vector2, tu: Callable) -> Variant:
	var alle := leitungen
	leitungen = alle.filter(func(m: Leitung) -> bool: return m != l)
	for enden: Array in [[l.a, null, l.pa, c], [null, l.b, c, l.pb]]:
		var h := Leitung.new()
		h.a = enden[0]
		h.b = enden[1]
		h.pa = enden[2]
		h.pb = enden[3]
		h.k = l.k
		h.stufe = l.stufe
		leitungen.append(h)
	var ergebnis: Variant = tu.call()
	leitungen = alle
	return ergebnis


func voll_belegt(blob: Blob, k := 0) -> bool:
	return belegt(blob, k) >= ports(blob, k)


func _abzweig(p: Dictionary) -> Dictionary:
	var ganz := {"abzweig": true, "geht": true, "ziel": null, "frei": false, "kette": {}, "von": null, "l": null, "rueck": null, "vi": 0, "f": 0}
	ganz.merge(p, true)
	ganz.fehler = "" if bezahlbar(ganz.preis) else mangel(ganz.preis)
	return ganz


static func _naehe(a: Dictionary, b: Dictionary) -> bool:
	return a.d < b.d if absf(a.d - b.d) > 1e-9 else a.nr < b.nr


## b hat keinen Anschluss mehr frei: Die Weiche kommt in eine seiner Leitungen, moeglichst nah ans Ziel. partner = Blob am Ziel, pi = sein Feld
func weiche_plan(b: Blob, feld: Vector2, partner: Blob = null, pi := 0) -> Dictionary:
	var q := punkt(partner, pi) if partner else feld
	var auf_vorkommen := partner == null and vorkommen.has(feld)
	var ist_frei := partner == null and not auf_vorkommen
	if not frei(Daten.WEICHE) or _feld_fehler(q) != "" or (partner and voll_belegt(partner)) or (ist_frei and not form_geht(Daten.KNOTEN, feld, 0)) or (auf_vorkommen and _auf_leitung(q)):
		return {}
	var grund_plan := {"ziel": partner, "q": q, "feld": feld, "frei": ist_frei}
	var linien := b.leitungen.filter(func(l: Leitung) -> bool: return not l.portal and l.k == 0)
	var bestes := {}
	for l: Leitung in linien:   # Haengt schon eine Weiche mit freiem Anschluss dran?
		var n := l.anderer(b)
		if n == partner:
			return {}
		if n.art != Daten.WEICHE or voll_belegt(n):
			continue
		var p := pruefen(n, feld, Daten.KNOTEN)
		var d := abstand(p.p, p.q)
		if p.geht and (bestes.is_empty() or d < bestes.d - 1e-9):
			bestes = {"von": n, "d": d, "p": p.p, "preis": Daten.leer() if ist_frei else p.preis}
	if not bestes.is_empty():
		bestes.merge(grund_plan)
		return _abzweig(bestes)
	var wo: Array[Dictionary] = []
	for l: Leitung in linien:   # erst nach Entfernung ordnen, dann pruefen: Das spart fast alle teuren Pruefungen
		for x in range(int(minf(l.pa.x, l.pb.x)) - 1, int(maxf(l.pa.x, l.pb.x)) + 2):
			for y in range(int(minf(l.pa.y, l.pb.y)) - 1, int(maxf(l.pa.y, l.pb.y)) + 2):
				var c := Vector2(x, y)
				if abstand(c, q) >= 1.0 and punkt_abstand(c, l.pa, l.pb) <= 1.0:
					wo.append({"d": abstand(c, q), "nr": wo.size(), "l": l, "c": c})
	wo.sort_custom(_naehe)
	var weiche := art_preis(Daten.WEICHE)
	var weit := grund_weite()
	for o in wo:
		if o.d <= weit + 0.001 and _geteilt(o.l, o.c, func() -> bool: return _strecke(o.c, q, weit, [partner] if partner else []) == 0 and (partner != null or not _auf_leitung(q))) and not einsatz_plan(o.l, o.c, Daten.WEICHE).is_empty():
			var preis := weiche
			if not ist_frei:
				preis = Daten.plus(preis, leitung_preis(o.d))
			if auf_vorkommen:
				preis = Daten.plus(preis, blob_preis(feld, Daten.KNOTEN))
			var plan := {"l": o.l, "p": o.c, "preis": preis}
			plan.merge(grund_plan)
			return _abzweig(plan)
	for o in wo:   # Zu weit: von der neuen Weiche aus mit Knoten dazwischen
		if einsatz_plan(o.l, o.c, Daten.WEICHE).is_empty():
			continue
		var w := neuer_blob(o.c, Daten.WEICHE)
		blobs.erase(o.c)
		_raster = {}
		var kt: Dictionary = _geteilt(o.l, o.c, func() -> Dictionary: return kette(w, 0, feld))
		if not kt.is_empty():
			var plan := {"l": o.l, "p": o.c, "kette": kt, "preis": Daten.plus(weiche, kt.preis)}
			plan.merge(grund_plan)
			return _abzweig(plan)
		return {}   # Nur das naechste Feld, sonst dauert es zu lange
	return {}


## Die Leitung von "von" endet auf der Leitung l nahe bei ort: Dort entsteht eine Weiche, bei Rohren ein Schlackeknoten.
func linien_plan(von: Blob, vi: int, l: Leitung, ort: Vector2) -> Dictionary:
	var art := Daten.SCHLACKEKNOTEN if l.k == Daten.L_ROHR else Daten.WEICHE
	if l.portal or l.k == Daten.L_SCHUB or l.a == von or l.b == von or not einsetzbar(l).has(art) or linie_zu(von, null, art) != l.k \
			or art_fehler(von, null, art) != "" or voll_belegt(von, l.k):
		return {}
	var p := punkt(von, vi)
	var weit := grund_weite()
	var wo: Array[Dictionary] = []
	var alle := einsatzfelder(l, art)
	for nr in alle.size():
		var d := sqrt(pow(alle[nr].x - ort.x, 2.0) + pow(alle[nr].y - ort.y, 2.0))
		if d <= 1.3:
			wo.append({"d": d, "nr": nr, "c": alle[nr]})
	wo.sort_custom(_naehe)
	for o in wo:
		if _geteilt(l, o.c, func() -> int: return _strecke(p, o.c, weit, [von])) == 0:
			return _abzweig({"l": l, "p": o.c, "q": p, "feld": o.c, "rueck": von, "vi": vi, "preis": Daten.plus(art_preis(art), leitung_preis(abstand(p, o.c)))})
	return {}


## Was passiert, wenn man von "von" auf das Feld zieht? l = Leitung unter der Maus bei ort
func zug_plan(von: Blob, vi: int, feld: Vector2, l: Leitung = null, ort := Vector2.INF) -> Dictionary:
	var ziel := feld_blob(feld)
	if l and ziel == null and not vorkommen.has(feld):
		var plan := linien_plan(von, vi, l, ort if ort != Vector2.INF else feld)
		if not plan.is_empty():
			return plan
	var p := pruefen(von, feld, -1, {"vi": vi})
	if p.fehler == "" or p.geht or ziel == von or (ziel and von.leitungen.any(func(m: Leitung) -> bool: return m.a == ziel or m.b == ziel)) \
			or Daten.eigen(von.art) > 0 or (ziel and Daten.eigen(ziel.art) > 0):
		return p
	var a := {}
	if voll_belegt(von):
		if ziel == null or not voll_belegt(ziel):
			a = weiche_plan(von, feld, ziel, maxi(0, zellen(ziel).find(feld)) if ziel else 0)
	elif ziel and voll_belegt(ziel):
		a = weiche_plan(ziel, punkt(von, vi), von, vi)
	return p if a.is_empty() else a


## Fuehrt so einen Plan aus. Ergebnis: der letzte neue Blob, bei freiem Feld die Weiche, von der es weitergeht
func abzweigen(p: Dictionary) -> Blob:
	if not bezahlbar(p.preis):
		return null
	var s: Blob = p.von
	if s == null:
		s = einsetzen(p.l, p.p, Daten.SCHLACKEKNOTEN if p.l.k == Daten.L_ROHR else Daten.WEICHE)
	if s == null:
		return null
	if not p.kette.is_empty():
		return bau_kette(s, 0, p.kette)
	if p.rueck:
		return bauen(p.rueck, s.feld, Daten.KNOTEN, {"vi": p.vi})
	return s if p.frei else bauen(s, p.feld, Daten.KNOTEN)


## Baut die Kette und gibt ihren letzten Blob zurueck
func bau_kette(von: Blob, vi: int, plan: Dictionary) -> Blob:
	if not bezahlbar(plan.preis):
		return null
	var blob := von
	for i in plan.punkte.size():
		if blob:
			blob = bauen(blob, plan.punkte[i], plan.art, {"vi": vi if i == 0 else 0})
	return blob


func schiebe_preis(blob: Blob) -> Array[float]:
	return Daten.plus(Daten.mal(blob.bezahlt, 0.5), [30.0])


# --- Eigenschaften --------------------------------------------------------

## Darf dieses Gebaeude gebaut werden? Alle ausser Knoten und Entwicklungszentrum muss man erforschen.
func frei(art: int) -> bool:
	if not gibt_bau(art):
		return false
	if art == Daten.SCHLACKEKNOTEN:
		return tech[Daten.OFEN + 3] > 0
	return art == Daten.KNOTEN or art == Daten.LABOR or tech[art + 3] > 0


## Taucht dieser Rohstoff schon im Spiel auf?
func kennt(r: int) -> bool:
	if r >= Daten.SCHLACKE:
		return false   # kommt nie im Kern an
	if (r < 4 and (not land.has("hat") or land.hat.has(r))) or vorrat[r] > 0.0:
		return true
	var gefragt := kern_preis(kern.stufe) if kern.stufe < Daten.MAX else ([] as Array[float])
	if not gefragt.is_empty() and gefragt[r] > 0.0:
		return true
	for blob: Blob in blobs.values():
		if blob.ist_fabrik() and blob.produkt() == r:
			return true
	return false


## Reichweite: fuer alle gleich, waechst mit der Stufe der Leitungen
func grund_weite() -> float:
	return Daten.L_WEITE[tech[3] - 1]


func weite(_blob: Blob) -> float:
	return grund_weite()


func umschlag(blob: Blob) -> float:
	if blob.art in [Daten.SAMMLER, Daten.PRESSE] or Daten.nur_verbindung(blob.art):   # Die Leitung ist die Grenze
		return INF
	if blob.art == Daten.WEICHE:
		return Daten.W_MENGE[tech[2] - 1]
	return Daten.UMSCHLAG[blob.stufe - 1] * (2.0 if blob.art == Daten.OFEN else (1.5 if blob.ist_fabrik() else 1.0))


## So viele Leitungen passen an einen Blob. k = Leitungsart:
## Fuer Schlackerohre und Schubleitungen haben Produzenten je einen eigenen.
func ports(blob: Blob, k := Daten.eigen(blob.art)) -> int:
	if k == Daten.L_SCHUB:
		if blob.art == Daten.VERSTAERKER:
			return int(Daten.W_PORTS[blob.stufe - 1])
		return 2 if blob.art == Daten.PORTAL else (1 if Daten.antreibbar(blob.art) else 0)
	if k == Daten.L_ROHR:
		if Daten.ist_rohr(blob.art) or blob.art == Daten.BRENNER:
			return int(Daten.W_PORTS[blob.stufe - 1])
		if blob.art == Daten.SAMMLER:
			return Daten.BELIEBIG
		return 2 if blob.art == Daten.PORTAL else (1 if Daten.kann_rohr(blob.art) else 0)
	if blob.art == Daten.SAMMLER:
		return 2 if blob.hoehle else 1
	if blob.art == Daten.WEICHE:
		return int(Daten.V_PORTS[blob.stufe - 1])
	if blob.art == Daten.BRENNER:
		return int(Daten.W_PORTS[blob.stufe - 1])
	if blob.art == Daten.KERN:
		return int(Daten.K_PORTS[blob.stufe - 1])
	return 3 if blob.ist_giesserei() else Daten.PORTS


func belegt(blob: Blob, k := Daten.eigen(blob.art)) -> int:
	var anzahl := 0
	for leitung in blob.leitungen:
		if not leitung.portal and (blob.art == Daten.PORTAL or leitung.k == k):
			anzahl += 1
	return anzahl


## Ein Portalpaar fuehrt nur eine Leitungsart, -1 = noch offen.
func portal_art(blob: Blob) -> int:
	for portal: Blob in [blob, partner(blob)]:
		if portal:
			for leitung in portal.leitungen:
				if not leitung.portal:
					return leitung.k
	return -1


## Ein Portal gibt die Art seiner Leitungen weiter.
func linie_zu(von: Blob, ziel: Blob, art: int) -> int:
	var k := Daten.linie(von.art, art)
	if k == 0:
		for blob: Blob in [von, ziel]:
			if blob and blob.art == Daten.PORTAL:
				k = maxi(k, portal_art(blob))
	return k


## Passen die beiden Arten zusammen? Leer = ja
func art_fehler(von: Blob, ziel: Blob, art: int) -> String:
	var k := linie_zu(von, ziel, art)
	if k == Daten.L_SCHUB and not (Daten.antreibbar(art) if von.art == Daten.VERSTAERKER \
			else Daten.antreibbar(von.art) and (art == Daten.VERSTAERKER or Daten.antreibbar(art))):
		return Daten.t("A booster only connects to producers: collectors, factories, slag works, or portals", "Ein Verstärker treibt nur Produzenten an: Sammler, Fabriken, Aufbereitungen, oder Portale")
	if k == Daten.L_ROHR and not (Daten.kann_rohr(von.art) and Daten.kann_rohr(art)):
		return Daten.t("A slag pipe only connects factories, collectors, slag works, slag nodes, burners and portals", "Ein Schlackerohr verbindet nur Fabriken, Sammler, Aufbereitungen, Schlackeknoten, Verbrenner und Portale")
	for blob: Blob in [von, ziel]:
		if blob and blob.art == Daten.PORTAL and portal_art(blob) >= 0 and portal_art(blob) != k:
			return Daten.t("This portal already carries another kind of line", "Dieses Portal führt schon eine andere Art von Leitung")
	return ""


func granulat_ertrag(_blob: Blob) -> float:
	return Daten.S_ERTRAG


func bau_dauer(stufe: int) -> float:
	return Daten.BAU_DAUER[stufe - 1] * zeit_mal()


## Schickt der Sammler seinen Rohstoff gerade ins Feuer? Dieselbe Regel wie in _beste_leitung
func zum_feuer(blob: Blob) -> bool:
	var r := blob.roh
	var zu_fabrik := blob.w[r] == UNENDLICH or blob.f[r] < UNENDLICH
	return blob.v[r] < UNENDLICH and ((not zu_fabrik and ueber[r]) or (blob.f[r] if zu_fabrik else blob.w[r]) == UNENDLICH)


## Pakete pro Sekunde eines Sammlers
func ertrag(blob: Blob) -> float:
	var wert := Daten.SAMMELN[blob.stufe - 1] / zeit_mal() * blob.schub * (blob.sog if zum_feuer(blob) else 1.0)
	if blob.vorkommen.reich:
		wert *= Daten.REICH
	wert *= 1.0 + 0.25 * blob.up[3]
	wert *= Daten.REST if blob.hoehle or blob.vorkommen.rest <= 0.0 else 1.0
	return wert


## Verbrauch des Vorkommens je Paket. Was der Schub dazugibt, kostet nichts.
func _zehrung(blob: Blob) -> float:
	return blob.schonung / blob.schub


func granulat(blob: Blob) -> float:
	return Daten.O_GRANULAT[blob.stufe - 1] * (1.25 if blob.spez == 2 else 1.0)


func ofen_tempo(blob: Blob) -> float:
	return Daten.O_TEMPO[blob.stufe - 1] / zeit_mal() * blob.schub * (1.6 if blob.spez == 1 else 1.0)


func fabrik_tempo(blob: Blob) -> float:
	return Daten.FABRIK_TEMPO[blob.stufe - 1] / zeit_mal() * blob.schub \
		* (Daten.GIESSEREI_FAKTOR if blob.ist_giesserei() else 1.0) \
		* (1.6 if blob.spez == 1 else 1.0) * (1.0 + 0.25 * blob.up[5])


func entwicklungs_tempo(blob: Blob) -> float:
	return Daten.E_TEMPO[blob.stufe - 1] * (1.5 if blob.spez == 2 else 1.0) * (1.0 + waerme)


func pack_groesse(blob: Blob) -> int:
	return int(Daten.PAKET[blob.stufe - 1]) * (2 if blob.spez == 1 else 1)


func schub_bonus(blob: Blob) -> float:
	return Daten.V_BONUS[blob.stufe - 1] * (1.5 if blob.spez == 1 else 1.0) \
		* minf(1.0, Daten.V_VOLL / maxf(1.0, antreiben(blob).size()))


## Alle Produzenten, die ein Verstaerker ueber Schubleitungen (auch durch Portale) erreicht
func antreiben(verstaerker: Blob) -> Array[Blob]:
	var ziele: Array[Blob] = []
	var da := {verstaerker: true}
	var offen_: Array[Blob] = [verstaerker]
	while not offen_.is_empty():
		var blob: Blob = offen_.pop_back()
		for l in blob.leitungen:
			var n := l.anderer(blob)
			if (l.k != Daten.L_SCHUB and not l.portal) or da.has(n):
				continue
			da[n] = true
			if n.art == Daten.PORTAL:
				offen_.append(n)
			elif n.art != Daten.VERSTAERKER:
				ziele.append(n)
	return ziele


func lieferwert(blob: Blob) -> float:
	return Daten.ERTRAG[kern.stufe - 1] * (1.25 if blob.spez == 2 else 1.0) \
		* (Daten.N_WERT[blob.stufe - 1] if blob.art == Daten.NEBENKERN else 1.0)


## Nur der Kern muss waehlen, bevor er weiterwaechst.
func spez_fehlt(ding: RefCounted) -> bool:
	return ding == kern and spez_waehlbar(ding)


## Der Kern darf immer waehlen, alle anderen erst nach der Forschung.
func spez_erforscht(art: int) -> bool:
	for u in range(Daten.U_KAUF, Daten.UPS.size()):
		if Daten.UPS[u].a.has(art):
			return up[u] > 0
	return true


# --- Warteschlangen: Bezahlt wird erst, wenn etwas an die Reihe kommt. ------

var _folge_uhr := 0.0


## Stufe, wenn alles Laufende und Wartende fertig ist
func ziel_stufe(ding: RefCounted) -> int:
	return ding.stufe + int(not ding.bau.is_empty()) + ding.folge.count(-1)


func preis_ab(ding: RefCounted, stufe: int) -> Array[float]:
	var alt: int = ding.stufe
	ding.stufe = stufe
	var preis := ausbau_preis(ding)
	ding.stufe = alt
	return preis


func entwickelt_ab(ding: RefCounted, stufe: int) -> bool:
	var alt: int = ding.stufe
	ding.stufe = stufe
	var ergebnis := ist_entwickelt(ding)
	ding.stufe = alt
	return ergebnis


## Baut sofort aus oder stellt die naechste Stufe hinten an.
func einreihen(ding: RefCounted) -> bool:
	if ding.bau.is_empty() and not ding.folge.has(-1) and ausbauen(ding):
		return true
	var stufe := ziel_stufe(ding)
	if ding.folge.size() >= Daten.FOLGE_MAX or preis_ab(ding, stufe).is_empty() or not entwickelt_ab(ding, stufe) or spez_fehlt(ding):
		return false
	ding.folge.append(-1)
	return true


func up_ziel(blob: Blob, u: int) -> int:
	return blob.up[u] + blob.folge.count(u)


func up_einreihen(blob: Blob, u: int, ganze := false) -> bool:
	if ganze:
		var ging := false
		for x: Blob in up_gruppe(blob, u).get("dran", []):
			ging = up_einreihen(x, u) or ging
		return ging
	if blob.up[u] == 0:
		return false
	if not blob.folge.has(u) and up_kaufen(blob, u):
		return true
	var level := up_ziel(blob, u)
	if blob.folge.size() >= Daten.FOLGE_MAX or level >= up[u] or up_preis(blob, u, level).is_empty():
		return false
	blob.folge.append(u)
	return true


## So viele Level dieses Themas laufen schon oder warten, egal in welchem Zentrum
func voraus(i: int) -> int:
	var n := 0
	for blob: Blob in blobs.values():
		n += int(blob.projekt.get("i", -1) == i) + blob.plan.count(i)
	return n


func planen(zentrum: Blob, i: int) -> bool:
	if zentrum.art != Daten.ort(i):
		return false
	var davor := voraus(i)
	if davor == 0 and zentrum.projekt.is_empty() and zentrum.plan.is_empty() and entwickeln(zentrum, i):
		return true
	if zentrum.plan.size() >= Daten.FOLGE_MAX or angebot(i, zentrum, davor).is_empty():
		return false
	zentrum.plan.append(i)
	return true


## Zweimal je Sekunde. Was noch auf eine Kern-Stufe oder Forschung wartet, wird uebersprungen, auf Rohstoffe wird gewartet.
func _folgen() -> void:
	for blob: Blob in blobs.values():
		var n := 0
		while blob.projekt.is_empty() and n < blob.plan.size():
			var a := angebot(blob.plan[n], blob)
			if a.is_empty():
				blob.plan.remove_at(n)
			elif a.belegt or kern.stufe < a.ab:
				n += 1
			else:
				if entwickeln(blob, blob.plan[n]):
					blob.plan.remove_at(n)
				break
	for ding: RefCounted in blobs.values() + leitungen:
		var n := 0
		while n < ding.folge.size():
			var u: int = ding.folge[n]
			if u < 0 and not ding.bau.is_empty():
				n += 1
			elif (ausbau_preis(ding) if u < 0 else up_preis(ding, u)).is_empty():
				ding.folge.remove_at(n)
			elif (not ist_entwickelt(ding) or spez_fehlt(ding)) if u < 0 else ding.up[u] >= up[u]:
				n += 1
			else:
				if ausbauen(ding) if u < 0 else up_kaufen(ding, u):
					ding.folge.remove_at(n)
				break


# --- Upgrades fuer einzelne Blobs -------------------------------------------

func up_moeglich(ding: RefCounted, u: int) -> bool:
	return ding is Blob and not ding.hoehle and Daten.UPS[u].a.has(ding.art)


## Leer, wenn es nichts mehr gibt
func up_preis(blob: Blob, u: int, ab := -1) -> Array[float]:
	var level := blob.up[u] if ab < 0 else ab
	if not up_moeglich(blob, u) or level >= Daten.UPS[u].n:
		return []
	return _passend(_up_kosten(u, pow(Daten.U_MEHR, level)))


func _up_kosten(u: int, faktor: float) -> Array[float]:
	var preis := Daten.voll(Daten.UPS[u].preis)
	for r in preis.size():
		preis[r] = Daten.rund(preis[r] * faktor)
	return preis


## Wer gehoert dazu? Alle derselben Art, Sammler nur vom selben Rohstoff.
## Leer oder dran, level, preis
func up_gruppe(blob: Blob, u: int) -> Dictionary:
	var alle: Array = blobs.values().filter(func(x: Blob) -> bool: return x.art == blob.art and x.roh == blob.roh and x.verbunden() and up_moeglich(x, u) and x.up[u] > 0)
	if alle.size() < 2:
		return {}
	var level: int = alle.map(func(x: Blob) -> int: return up_ziel(x, u)).min()
	if level >= up[u]:
		return {}
	var dran := alle.filter(func(x: Blob) -> bool: return up_ziel(x, u) == level)
	var preis := Daten.leer()
	for x: Blob in dran:
		preis = Daten.plus(preis, up_preis(x, u, level))
	return {"dran": dran, "level": level + 1, "preis": preis}


# Anbauten: jeder einmal je Gebaeude, auf einem freien Feld daneben

func anbau_fehler(blob: Blob, u: int, feld: Vector2) -> String:
	if not up_moeglich(blob, u) or blob.teile[u] != null or up[u] == 0:
		return Daten.t("Not possible", "Geht nicht")
	var fehler := _feld_fehler(feld)
	if fehler != "":
		return fehler
	if not grund(blob).any(func(z: Vector2) -> bool: return maxf(absf(z.x - feld.x), absf(z.y - feld.y)) == 1.0):
		return Daten.t("It has to touch the building", "Er muss das Gebäude berühren")
	if feld_blob(feld) or vorkommen.has(feld):
		return Daten.t("This cell is taken", "Dieses Feld ist belegt")
	if felsen.has(feld):
		return Daten.t("Rock is in the way", "Hier ist Fels")
	return Daten.t("A line runs through here", "Hier verläuft eine Leitung") if _auf_leitung(feld) else ""


func anbau_felder(blob: Blob, u: int) -> Array[Vector2]:
	var liste: Array[Vector2] = []
	for z in grund(blob):
		for i in range(-1, 2):
			for j in range(-1, 2):
				var feld := z + Vector2(i, j)
				if not liste.has(feld) and anbau_fehler(blob, u, feld) == "":
					liste.append(feld)
	return liste


## Aendert die Anbauten. Leitungen behalten ihr Feld, auch wenn sich dessen Nummer aendert. Faellt es weg, gehen sie an den Anker.
func _teile_aendern(blob: Blob, tu: Callable) -> void:
	var alt := zellen(blob)
	tu.call()
	_raster = {}
	var neu := zellen(blob)
	for l in blob.leitungen:
		var nr := l.ia if l.a == blob else l.ib
		var i := neu.find(alt[nr if nr < alt.size() else 0])
		if l.a == blob:
			l.ia = maxi(0, i)
		else:
			l.ib = maxi(0, i)
		if i < 0:
			_enden(l)


func _ansetzen(blob: Blob, u: int, feld: Vector2) -> void:
	var o := feld - blob.feld
	for i in (4 - blob.dreh) % 4:
		o = Vector2(-o.y, o.x)
	_teile_aendern(blob, func() -> void: blob.teile[u] = o)


func anbauen(blob: Blob, u: int, feld: Vector2) -> bool:
	var preis := up_preis(blob, u, 0)
	if anbau_fehler(blob, u, feld) != "" or preis.is_empty() or not bezahlbar(preis):
		return false
	_zahlen(preis, blob)
	_ansetzen(blob, u, feld)
	blob.up[u] = 1
	wege()
	return true


## Ergebnis: Fehlertext oder ""
func anbau_weg(blob: Blob, u: int) -> String:
	if blob.teile[u] == null:
		return "-"
	var feld := teil_feld(blob, u, blob.feld, blob.dreh)
	if blob.leitungen.any(func(l: Leitung) -> bool: return not l.portal and l.ende(blob) == feld):
		return Daten.t("Remove the line on it first", "Entferne erst die Leitung daran")
	_teile_aendern(blob, func() -> void: blob.teile[u] = null)
	blob.up[u] = 0
	while blob.folge.has(u):
		blob.folge.erase(u)
	wege()
	return ""


## Was der Anbau bisher gekostet hat
func up_wert(blob: Blob, u: int) -> Array[float]:
	var summe := Daten.leer()
	for level in blob.up[u]:
		summe = Daten.plus(summe, _passend(_up_kosten(u, pow(Daten.U_MEHR, level))))
	return summe


## Alte Spielstaende: Blobversity, Fabrik-Anschluesse, Stufen und Anbauten von Knoten, Durchlass der Sammler gibt es nicht mehr.
func _erstatten(daten: Dictionary) -> void:
	var geben := func(preis: Array) -> void: vorrat = Daten.plus(vorrat, Daten.voll(preis))
	for preis: Array in daten.get("topf", []):
		geben.call(preis)
	tech[Daten.UNIVERSITAET + 3] = 0
	for stufe in range(mini(tech[Daten.FABRIK_PORTS], Daten.P_PREIS.size() + 1), 1, -1):
		geben.call(Daten.mal(Daten.P_PREIS[stufe - 2], Daten.F_BAU))
	tech[Daten.FABRIK_PORTS] = 1
	for stufe in range(1, tech[2]):
		geben.call(Daten.mische(Daten.KNOTEN, stufe, 0.6 * Daten.forsch_teuer(stufe)))
	tech[2] = 1
	for blob: Blob in blobs.values():
		if Daten.nur_verbindung(blob.art):
			for stufe in range(1, blob.stufe + int(not blob.bau.is_empty())):
				geben.call(_passend(Daten.mische(blob.art, stufe, Daten.A_FAKTOR[blob.art] * Daten.teuer(stufe))))
			blob.bau = {}
			blob.spez = 0
			blob.folge = blob.folge.filter(func(f: int) -> bool: return f >= 0)
		var weg := func(i: int) -> bool: return i == 2 or i == Daten.FABRIK_PORTS or i == Daten.UNIVERSITAET + 3
		blob.plan = blob.plan.filter(func(i: int) -> bool: return not weg.call(i))
		if not blob.projekt.is_empty() and weg.call(int(blob.projekt.i)):
			geben.call(blob.projekt.preis)
			blob.projekt = {}


## Vor Version 17 hatte jede Leitung ihre eigene Stufe. weichen: [Stufe, Durchsatz-Level] aller Weichen
func _vereinheitlichen(weichen: Array) -> void:
	var geben := func(preis: Array) -> void: vorrat = Daten.plus(vorrat, Daten.voll(preis))
	if not lern.is_empty() and lern.i >= 5:
		lern.i += 1   # Das Tutorial hat eine Aufgabe mehr
	for stufe in range(1, tech[Daten.LAENGE]):
		geben.call(Daten.mische(Daten.P_LAENGE, stufe, Daten.forsch_teuer(stufe)))
	tech[Daten.LAENGE] = 1
	for stufe in tech[Daten.NEBENKERN + 3]:
		geben.call(Daten.mal([2000.0, 1500.0, 1000.0, 600.0, 150.0], 1.98 * pow(1.08, stufe)))
	tech[Daten.NEBENKERN + 3] = 0
	for u in up.size():
		if Daten.UPS[u].a.is_empty():
			for level in up[u]:
				geben.call(_passend(_up_kosten(u, Daten.UF_FAKTOR * pow(Daten.UF_MEHR, level))))
			up[u] = 0
	tech[3] = mini(Daten.L_MAX, tech[3])
	var kraft := 5.0
	for w: Array in weichen:
		kraft = maxf(kraft, Daten.UMSCHLAG[w[0] - 1] * (1.0 + 0.4 * w[1]))
	tech[2] = 1
	while tech[2] < tech[3] and Daten.W_MENGE[tech[2] - 1] < kraft:
		tech[2] += 1
	var neu := func(stufe: int) -> int: return 3 if stufe > 7 else (2 if stufe > 3 else 1)
	tech[Daten.WEICHE + 3] = neu.call(tech[Daten.WEICHE + 3])
	for blob: Blob in blobs.values():
		for u in Daten.U_KAUF:
			if blob.up[u] > 0 and not Daten.UPS[u].a.has(blob.art):
				geben.call(up_wert(blob, u))
				_teile_aendern(blob, func() -> void: blob.teile[u] = null)
				blob.up[u] = 0
				while blob.folge.has(u):
					blob.folge.erase(u)
		if blob.art == Daten.WEICHE:
			for stufe in range(1, blob.stufe + int(not blob.bau.is_empty())):
				geben.call(_passend(Daten.mische(Daten.WEICHE, stufe, Daten.A_FAKTOR[Daten.WEICHE] * Daten.teuer(stufe))))
			blob.bau = {}
			blob.stufe = neu.call(blob.stufe)
			tech[Daten.WEICHE + 3] = maxi(tech[Daten.WEICHE + 3], blob.stufe)
			blob.folge.clear()
			blob.bezahlt = Daten.voll(art_preis(Daten.WEICHE))
		if blob.spez > 0 and (not Daten.SPEZ.has(blob.art) or blob.spez > Daten.SPEZ[blob.art].size()):
			blob.spez = 0
		var weg := func(i: int) -> bool: return i in [2, 3, Daten.LAENGE, Daten.NEBENKERN + 3, Daten.WEICHE + 3] or (i >= Daten.U0 and Daten.UPS[i - Daten.U0].a.is_empty())
		blob.plan = blob.plan.filter(func(i: int) -> bool: return not weg.call(i))
		if not blob.projekt.is_empty() and weg.call(int(blob.projekt.i)):
			geben.call(blob.projekt.preis)
			blob.projekt = {}
	for l in leitungen:
		l.folge.clear()


func up_kaufen(blob: Blob, u: int) -> bool:
	var preis := up_preis(blob, u)
	if preis.is_empty() or blob.up[u] == 0 or blob.up[u] >= up[u] or not bezahlbar(preis):
		return false
	_zahlen(preis, blob)
	blob.up[u] += 1
	wege()
	return true


func ausbeute(blob: Blob) -> float:
	return (0.5 if blob.spez == 2 else 0.0) + 0.2 * blob.up[6]


func spez_waehlbar(ding: RefCounted) -> bool:
	if not ding is Blob or ding.hoehle or ding.spez > 0:
		return false
	return ding.art != Daten.SAMMLER and not Daten.nur_verbindung(ding.art) and ding.stufe >= Daten.SPEZ_AB and spez_erforscht(ding.art)


func spezialisieren(blob: Blob, wahl: int) -> bool:
	if not spez_waehlbar(blob):
		return false
	blob.spez = wahl
	if blob.art == Daten.TURM:
		_spaehen(blob)
	wege()
	return true


# --- Kern -----------------------------------------------------------------

## So viel fasst der Kern je Rohstoff: er selbst und alle verbundenen Lager
func fassungsvermoegen() -> float:
	return (Daten.KAP[kern.stufe - 1] + _lagerplatz) * _fassung


func volumen(lager: Blob) -> float:
	if lager.hoehle:
		return Daten.VOLUMEN[lager.stufe - 1] * (4.0 if lager.vorkommen.reich else 2.0)
	return Daten.VOLUMEN[lager.stufe - 1] * (2.0 if lager.spez == 1 else 1.0)


func kavernen(r: int) -> int:
	var anzahl := 0
	for blob: Blob in blobs.values():
		if blob.hoehle and blob.roh == r and blob.verbunden():
			anzahl += 1
	return mini(anzahl, Daten.K_MAX)


## Passt dieser Preis ueberhaupt in den Kern?
func passt(preis: Array[float]) -> bool:
	return preis.is_empty() or preis.max() <= fassungsvermoegen()


func mangel(preis: Array[float]) -> String:
	if passt(preis):
		return Daten.t("Not enough resources", "Zu wenig Rohstoffe")
	return Daten.t("Costs more than the core can hold. Empty deposits give it room.", "Kostet mehr, als der Kern fasst. Leere Vorkommen geben ihm Platz.")


## Abbrechen gibt alles zurueck.
func abbrechen(blob: Blob) -> bool:
	if blob.bau.is_empty():
		return false
	var preis := ausbau_preis(blob)
	for i in Daten.ARTEN:
		preis[i] = minf(preis[i], blob.bezahlt[i])
	vorrat = Daten.plus(vorrat, preis)
	for i in Daten.ARTEN:
		blob.bezahlt[i] = maxf(0.0, blob.bezahlt[i] - preis[i])
	blob.bau = {}
	blob.folge = blob.folge.filter(func(f: int) -> bool: return f >= 0)
	wege()
	return true


func forschung_abbrechen(zentrum: Blob) -> bool:
	if zentrum.projekt.is_empty():
		return false
	vorrat = Daten.plus(vorrat, zentrum.projekt.preis)
	var thema: int = zentrum.projekt.i
	zentrum.plan = zentrum.plan.filter(func(i: int) -> bool: return i != thema)
	zentrum.projekt = {}
	return true


## Nichtstun kostet nichts: Ist der Kern voll mit einem Rohstoff und braucht ihn
## niemand, ruhen dessen Sammler und schonen ihr Vorkommen.
func _ruhe_pruefen() -> void:
	var fuellt := false
	var gebraucht: Array[bool] = []
	gebraucht.resize(Daten.ARTEN)
	var fabriken: Array[Blob] = []
	for blob: Blob in blobs.values():
		if blob.halten and blob.lager.size() < blob.platz():
			fuellt = true
		if blob.ist_fabrik() and blob.bau.is_empty() and blob.verbunden():
			fabriken.append(blob)
	# Von den Endprodukten zu den Rohstoffen: Eine Zutat ruht nur, wenn auch ihr Produkt ruht.
	for r in range(Daten.ARTEN - 1, -1, -1):
		var voll := vorrat[r] >= fassungsvermoegen() - 2.0
		ueber[r] = voll and r < Daten.SCHLACKE
		ruhe[r] = voll and not fuellt and not gebraucht[r]
		for blob in fabriken:
			if blob.produkt() == r and not ruht(blob, r):
				if true:
					gebraucht[blob.rezept_liste()[0]] = true
					gebraucht[blob.rezept_liste()[1]] = true


# --- Bauen ----------------------------------------------------------------

static func punkt_abstand(p: Vector2, a: Vector2, b: Vector2) -> float:
	var dx := float(b.x) - float(a.x)
	var dy := float(b.y) - float(a.y)
	var l := dx * dx + dy * dy
	var t := 0.0
	if l > 0.0:
		t = clampf(((float(p.x) - float(a.x)) * dx + (float(p.y) - float(a.y)) * dy) / l, 0.0, 1.0)
	var ex := float(p.x) - float(a.x) - t * dx
	var ey := float(p.y) - float(a.y) - t * dy
	return sqrt(ex * ex + ey * ey)


## ohne = Blob, dessen eigene Leitungen nicht zaehlen (beim Verschieben)
func _auf_leitung(feld: Vector2, ohne: Blob = null) -> bool:
	for l in leitungen:
		if not l.portal and (ohne == null or (l.a != ohne and l.b != ohne)) and punkt_abstand(feld, l.pa, l.pb) < 0.45:
			return true
	return false


func _fels_im_weg(a: Vector2, b: Vector2) -> bool:
	for x in range(ceili(minf(a.x, b.x) - 0.55), floori(maxf(a.x, b.x) + 0.55) + 1):
		for y in range(ceili(minf(a.y, b.y) - 0.55), floori(maxf(a.y, b.y) + 0.55) + 1):
			if felsen.has(Vector2(x, y)) and punkt_abstand(Vector2(x, y), a, b) < 0.55:
				return true
	return false


func _blob_im_weg(a: Vector2, b: Vector2, ohne: Array) -> bool:
	for blob: Blob in blobs.values():
		if ohne.has(blob):
			continue
		for z in zellen(blob):
			if punkt_abstand(z, a, b) < 0.45:
				return true
	return false


# Leitungen haengen an einem bestimmten Feld eines Gebaeudes: ia und ib zaehlen in FORM, pa und pb sind die Stellen auf der Karte.

func punkt(blob: Blob, i := 0) -> Vector2:
	var liste := zellen(blob)
	return liste[i] if i >= 0 and i < liste.size() else liste[0]


## Setzt die Enden einer Leitung neu, nachdem sich ein Blob bewegt hat.
func _enden(l: Leitung) -> void:
	l.pa = punkt(l.a, l.ia)
	l.pb = punkt(l.b, l.ib)
	if l.portal:
		return
	var d := abstand(l.pa, l.pb)
	for paket in l.pakete:
		paket.s *= d / l.laenge
	l.laenge = d


## 0 = geht, 1 = zu weit, 2 = Blob im Weg, 3 = Fels, 4 = kreuzt. extra: weitere Strecken [von, nach], die nicht gekreuzt werden duerfen
func _strecke(p: Vector2, q: Vector2, weit: float, ohne: Array, ohne_blob: Blob = null, extra: Array = []) -> int:
	if abstand(p, q) > weit + 0.001:
		return 1
	if _blob_im_weg(p, q, ohne):
		return 2
	if _fels_im_weg(p, q):
		return 3
	return 4 if _kreuzt(p, q, ohne_blob, extra) else 0


## Das naechste Feld aus z, das sich mit p verbinden laesst, am liebsten "gern": [Nummer oder -1, naechstes Feld, dessen Fehler]
func _beste_zelle(z: Array[Vector2], p: Vector2, weit: float, ohne: Array, ohne_blob: Blob = null, extra: Array = [], gern := -1) -> Array[int]:
	if gern >= 0 and gern < z.size() and _strecke(p, z[gern], weit, ohne, ohne_blob, extra) == 0:
		return [gern, gern, 0]
	var beste := -1
	var beste_weite := INF
	var naechste := 0
	var naechste_weite := INF
	var fehler := 0
	for k in z.size():
		var d := abstand(p, z[k])
		if d >= naechste_weite - 1e-9 and d >= beste_weite - 1e-9:
			continue
		var f := _strecke(p, z[k], weit, ohne, ohne_blob, extra)
		if d < naechste_weite - 1e-9:
			naechste_weite = d
			naechste = k
			fehler = f
		if f == 0 and d < beste_weite - 1e-9:
			beste_weite = d
			beste = k
	return [beste, naechste, fehler]


## Wie ein neues Gebaeude auf "feld" stehen und welches Feld die Leitung von p bekommen kann. Leer = zu eng
func _setz_plan(von: Blob, p: Vector2, feld: Vector2, art: int, weit: float, o: Dictionary) -> Dictionary:
	var erster := {}
	for i in 4:
		var d: int = (o.get("start", 0) + i) % 4
		if (o.has("dreh") and d != o.dreh) or not form_geht(art, feld, d):
			continue
		var w := _beste_zelle(felder_von(art, feld, d), p, weit, [von])
		if w[0] >= 0:
			return {"dreh": d, "zi": w[0], "f": 0}
		if erster.is_empty():
			erster = {"dreh": d, "zi": w[1], "f": w[2]}
	return erster


## Neue Felder fuer alle Leitungen, wenn der Blob auf "feld" so gedreht steht: {neu = [[Leitung, Feld]]} oder {f = Fehler}
func _umhaengen(blob: Blob, feld: Vector2, d: int) -> Dictionary:
	var z := alle_felder(blob, feld, d)
	var neu := []
	var extra := []
	for l in blob.leitungen:
		if l.portal:
			continue
		var n := l.anderer(blob)
		var p := l.ende(n)
		var w := _beste_zelle(z, p, maxf(grund_weite(), l.laenge), [n, blob], blob, extra, l.ia if l.a == blob else l.ib)
		if w[0] < 0:
			return {"f": w[2]}
		neu.append([l, w[0]])
		extra.append([p, z[w[0]]])
	return {"neu": neu}


func _umgehaengt(blob: Blob, d: int, neu: Array) -> void:
	blob.dreh = d
	blob.klein = false
	_raster = {}
	for paar: Array in neu:
		var l: Leitung = paar[0]
		if l.a == blob:
			l.ia = paar[1]
		else:
			l.ib = paar[1]
		_enden(l)


## {dreh, neu} oder {f = Fehler, 5 = zu eng}
func schiebe_plan(blob: Blob, feld: Vector2) -> Dictionary:
	var f := 0
	for i in 4:
		var d := (blob.dreh + i) % 4
		if not form_geht(blob.art, feld, d, blob):
			continue
		var plan := _umhaengen(blob, feld, d)
		if plan.has("neu"):
			return {"dreh": d, "neu": plan.neu}
		if f == 0:
			f = plan.f
	return {"f": f if f > 0 else 5}


## Ein Teil in die Leitung l setzen: {dreh, ia, ib} fuer beide Haelften, oder leer
func einsatz_plan(l: Leitung, feld: Vector2, art := Daten.KNOTEN, o := {}) -> Dictionary:
	var stelle := leitungen.find(l)
	leitungen.remove_at(stelle)
	var plan := {}
	for i in 4:
		var d: int = (o.get("start", 0) + i) % 4
		if (o.has("dreh") and d != o.dreh) or not form_geht(art, feld, d):
			continue
		var z := felder_von(art, feld, d)
		var a := _beste_zelle(z, l.pa, INF, [l.a])
		if a[0] < 0:
			continue
		var b := _beste_zelle(z, l.pb, INF, [l.b], null, [[l.pa, z[a[0]]]])
		if b[0] >= 0:
			plan = {"dreh": d, "ia": a[0], "ib": b[0]}
			break
	leitungen.insert(stelle, l)
	return plan


static func _seite(p: Vector2, u: Vector2, v: Vector2) -> float:
	return signf((u.x - p.x) * (v.y - p.y) - (u.y - p.y) * (v.x - p.x))


static func _quer(a: Vector2, b: Vector2, p: Vector2, q: Vector2) -> bool:
	if p == a or p == b or q == a or q == b:
		return false
	return _seite(a, b, p) * _seite(a, b, q) < 0.0 and _seite(p, q, a) * _seite(p, q, b) < 0.0


func _kreuzt(a: Vector2, b: Vector2, ohne: Blob = null, extra: Array = []) -> bool:
	for strecke: Array in extra:
		if _quer(a, b, strecke[0], strecke[1]):
			return true
	for l in leitungen:
		if not l.portal and (ohne == null or (l.a != ohne and l.b != ohne)) and _quer(a, b, l.pa, l.pb):
			return true
	return false


## Leer, wenn auf diesem Feld gebaut werden darf.
func _feld_fehler(feld: Vector2) -> String:
	if abstand(feld, Vector2.ZERO) > Daten.RADIUS:
		return Daten.t("The map ends here", "Hier endet die Karte")
	if not sichtbar(feld):
		return Daten.t("You cannot see this spot yet", "Diesen Ort siehst du noch nicht") if welt() else Daten.t("Hidden in fog, build a watchtower", "Im Nebel, bau einen Spähturm")
	return ""


## Was wuerde es kosten, von "von" nach "feld" zu ziehen?
## Ergebnis: { "fehler": String (leer = geht), "preis": Array[float], "ziel": Blob oder null }
## Ohne art wird geschaut, ob ueberhaupt etwas dorthin passt.
## o: vi = Feld von "von", an dem die Leitung beginnt, dreh = nur diese Drehung, start = diese zuerst
func pruefen(von: Blob, feld: Vector2, art := -1, o := {}) -> Dictionary:
	if art < 0:
		var p := pruefen(von, feld, [Daten.KNOTEN, Daten.SCHLACKEKNOTEN, Daten.FABRIK][Daten.eigen(von.art)], o)
		if p.fehler == "" or p.ziel or vorkommen.has(feld):
			return p
		for a: int in [Daten.SCHLACKEKNOTEN, Daten.VERSTAERKER]:
			if frei(a) and art_fehler(von, null, a) == "":
				var q := pruefen(von, feld, a, o)
				if q.fehler == "":
					return q
		return p
	var ziel := feld_blob(feld)
	var ziel_art: int = ziel.art if ziel else (Daten.SAMMLER if vorkommen.has(feld) else art)
	var weit := maxf(weite(von), weite(ziel) if ziel else grund_weite())
	var p := punkt(von, o.get("vi", 0))
	var q := feld
	var plan := {}
	if ziel == null and Daten.FORM.has(ziel_art):
		plan = _setz_plan(von, p, feld, ziel_art, weit, o)
	var eng := plan.is_empty() and ziel == null and Daten.FORM.has(ziel_art)
	if plan.is_empty():
		plan = {"dreh": 0, "zi": maxi(0, zellen(ziel).find(feld)) if ziel else 0, "f": _strecke(p, q, weit, [von, ziel] if ziel else [von])}
	else:
		q = felder_von(ziel_art, feld, plan.dreh)[plan.zi]
	var preis := leitung_preis(abstand(p, q))
	if ziel == null:
		preis = Daten.plus(preis, blob_preis(feld, art))
	var fehler := _bau_fehler(von, feld, ziel, ziel_art, weit, plan.f, q)
	if fehler == "" and eng:
		fehler = zu_eng(ziel_art)
	var geht := fehler == ""
	if geht and not bezahlbar(preis):
		fehler = mangel(preis)
	return {"fehler": fehler, "geht": geht, "preis": preis, "ziel": ziel, "p": p, "q": q, "zi": plan.zi, "dreh": plan.dreh, "f": plan.f}


func _bau_fehler(von: Blob, feld: Vector2, ziel: Blob, ziel_art: int, reichweite: float, f: int, q: Vector2) -> String:
	if ziel == von:
		return Daten.t("Drag to another cell", "Zieh auf ein anderes Feld")
	if ziel:
		for leitung in von.leitungen:
			if leitung.anderer(von) == ziel:
				return Daten.t("Already connected", "Schon verbunden")
	var falsch := art_fehler(von, ziel, ziel_art)
	if falsch != "":
		return falsch
	var k := linie_zu(von, ziel, ziel_art)
	for blob: Blob in [von, ziel]:
		if blob and belegt(blob, k) >= ports(blob, k):
			if k == Daten.L_SCHUB:
				return Daten.t("No free booster connection (%d at most)", "Kein Schubanschluss frei (höchstens %d)") % ports(blob, k)
			if k == Daten.L_ROHR:
				return Daten.t("No free pipe connection (%d at most)", "Kein Rohranschluss frei (höchstens %d)") % ports(blob, k)
			return Daten.t("No free connection (%d at most)", "Kein Anschluss frei (höchstens %d)") % ports(blob, k)
	if abstand(feld, Vector2.ZERO) > Daten.RADIUS:
		return _feld_fehler(feld)
	if f == 1:
		return Daten.t("Too far away (%d cells at most)", "Zu weit weg (höchstens %d Felder)") % int(reichweite)
	var fehler := _feld_fehler(feld)
	if fehler != "":
		return fehler
	if f == 2:
		return Daten.t("A blob is in the way", "Da ist ein Blob im Weg")
	if f == 3:
		return Daten.t("Rock is in the way", "Fels ist im Weg")
	if f == 4:
		return Daten.t("Lines cannot cross", "Leitungen dürfen sich nicht kreuzen")
	if ziel == null and _auf_leitung(q):
		return Daten.t("A line runs through here", "Hier verläuft eine Leitung")
	return ""


## Zieht eine Leitung und baut am Ziel einen Blob, falls dort noch keiner ist.
func bauen(von: Blob, feld: Vector2, art := Daten.KNOTEN, o := {}) -> Blob:
	if not frei(art):
		return null
	var pruefung := pruefen(von, feld, art, o)
	if pruefung.fehler != "":
		return null
	var ziel := feld_blob(feld)
	var ist_neu := ziel == null
	if ist_neu:
		var preis := blob_preis(feld, art)
		ziel = neuer_blob(feld, Daten.SAMMLER if vorkommen.has(feld) else art)
		ziel.dreh = pruefung.dreh
		_raster = {}
		_zahlen(preis, ziel)
	var leitung := neue_leitung(von, ziel, o.get("vi", 0), pruefung.zi)
	_zahlen(leitung_preis(leitung.laenge), leitung)
	if ist_neu:
		_fertig_gebaut(ziel)
	else:
		wege()
	return ziel


## Sperrt oder oeffnet die Richtung, die bei "von" beginnt.
func richtung(l: Leitung, von: Blob) -> void:
	l.zu ^= 1 if von == l.a else 2
	wege()


## Teile, die man in eine bestehende Leitung setzen kann
func einsetzbar(l: Leitung) -> Array:
	if l.portal or l.k == Daten.L_SCHUB:
		return []
	return ([Daten.SCHLACKEKNOTEN, Daten.OFEN] if l.rohr else [Daten.KNOTEN, Daten.WEICHE, Daten.PRESSE]).filter(frei)


## Naechstes brauchbares Feld zu "ort", an dem die Leitung geteilt werden kann, sonst Vector2.INF
func einsatzfeld(l: Leitung, ort: Vector2) -> Vector2:
	var bestes := Vector2.INF
	var weit := INF
	for feld in einsatzfelder(l):
		var w := abstand(feld, ort) + punkt_abstand(feld, l.pa, l.pb)
		if w < weit - 1e-9:
			weit = w
			bestes = feld
	return bestes


func einsatzfelder(l: Leitung, art := Daten.KNOTEN) -> Array[Vector2]:
	var a := l.pa
	var b := l.pb
	var liste: Array[Vector2] = []
	for x in range(int(minf(a.x, b.x)) - 1, int(maxf(a.x, b.x)) + 2):
		for y in range(int(minf(a.y, b.y)) - 1, int(maxf(a.y, b.y)) + 2):
			var feld := Vector2(x, y)
			if punkt_abstand(feld, a, b) <= 1.0 and not einsatz_plan(l, feld, art).is_empty():
				liste.append(feld)
	return liste


func einsetzen(l: Leitung, feld: Vector2, art: int, o := {}) -> Blob:
	if not leitungen.has(l) or not einsetzbar(l).has(art):
		return null
	var preis := art_preis(art)
	if not bezahlbar(preis):
		return null
	var plan := einsatz_plan(l, feld, art, o)
	if plan.is_empty():
		return null
	var neu := neuer_blob(feld, art)
	neu.dreh = plan.dreh
	_raster = {}
	_zahlen(preis, neu)
	var weg_a := abstand(l.pa, punkt(neu, plan.ia))
	var teil := weg_a / (weg_a + abstand(punkt(neu, plan.ib), l.pb))
	leitungen.erase(l)
	for n: Blob in [l.a, l.b]:
		var erste := n == l.a
		var stelle := n.leitungen.find(l)
		var halb := neue_leitung(n, neu, l.ia, plan.ia) if erste else neue_leitung(neu, n, plan.ib, l.ib)
		n.leitungen.pop_back()
		n.leitungen[stelle] = halb
		halb.zu = l.zu
		for i in l.bezahlt.size():
			var anteil := floorf(l.bezahlt[i] * teil)
			halb.bezahlt[i] = anteil if erste else l.bezahlt[i] - anteil
		# Schalter benachbarter Weichen zeigen auf das neue Teil.
		var alt := l.anderer(n).feld
		for eintrag: Array in n.sperre.keys():
			if eintrag[1] == alt:
				n.sperre.erase(eintrag)
				n.sperre[[eintrag[0], feld]] = true
	for paket in l.pakete:
		_ankommen(paket)
	_fertig_gebaut(neu)
	return neu


## Wie blob als "art" auf dem Feld stehen kann: {dreh, neu} mit neuen Feldern der Leitungen, oder leer
func umbau_plan(blob: Blob, art: int, feld: Vector2, o := {}) -> Dictionary:
	var alte_art := blob.art
	var alte_teile := blob.teile
	var plan := {}
	feld_blob(blob.feld)   # Raster vorher bauen, sonst entsteht es mit der neuen Form
	blob.art = art
	blob.teile = []
	blob.teile.resize(Daten.U_KAUF)
	for i in 4:
		var d: int = (o.get("start", 0) + i) % 4
		if (o.has("dreh") and d != o.dreh) or not form_geht(art, feld, d, blob):
			continue
		var neu := _umhaengen(blob, feld, d)
		if neu.has("neu"):
			plan = {"dreh": d, "neu": neu.neu}
			break
	blob.art = alte_art
	blob.teile = alte_teile
	return plan


## Macht aus einem Knoten ein anderes Gebaeude, wenn man will gleich an einer anderen Stelle.
func umbauen(blob: Blob, art: int, feld := Vector2.INF, o := {}) -> bool:
	if feld == Vector2.INF:
		feld = blob.feld
	if Daten.eigen(art) > 0 or art == Daten.BRENNER or blob.art != Daten.KNOTEN or not blob.bau.is_empty() or art == Daten.KNOTEN \
			or not frei(art) or not bezahlbar(art_preis(art)):
		return false
	var plan := umbau_plan(blob, art, feld, o)
	if plan.is_empty():
		return false
	_zahlen(art_preis(art), blob)
	blob.art = art
	blob.stufe = 1
	blob.spez = 0
	blob.folge.clear()
	blob.teile.fill(null)
	blob.up.fill(0)
	_umsetzen(blob, feld)
	_umgehaengt(blob, plan.dreh, plan.neu)
	_fertig_gebaut(blob)
	return true


func _umsetzen(blob: Blob, feld: Vector2) -> void:
	var alt := blob.feld
	if alt == feld:
		return
	blobs.erase(alt)
	blob.feld = feld
	blobs[feld] = blob
	for leitung in blob.leitungen:
		if leitung.portal:
			continue
		# Schalter benachbarter Weichen zeigen auf das neue Feld.
		var n := leitung.anderer(blob)
		for eintrag: Array in n.sperre.keys():
			if eintrag[1] == alt:
				n.sperre.erase(eintrag)
				n.sperre[[eintrag[0], feld]] = true


func _fertig_gebaut(blob: Blob) -> void:
	if blob.art == Daten.TURM:
		_spaehen(blob)
	if blob.art == Daten.PORTAL and partner(blob) == null:
		for anderer: Blob in blobs.values():
			if anderer != blob and anderer.art == Daten.PORTAL and partner(anderer) == null \
					and (portal_art(anderer) < 0 or portal_art(blob) < 0 or portal_art(anderer) == portal_art(blob)):
				koppeln(anderer, blob)
				break
	wege()


## Setzt das zweite Portal auf ein beliebiges freies Feld. Ergebnis: Fehlertext oder ""
func portal_setzen(von: Blob, feld: Vector2) -> String:
	var fehler := _feld_fehler(feld)
	if fehler != "":
		return fehler
	if blobs.has(feld) or vorkommen.has(feld):
		return Daten.t("This cell is taken", "Dieses Feld ist belegt")
	if felsen.has(feld):
		return Daten.t("Rock is in the way", "Hier ist Fels")
	if _auf_leitung(feld):
		return Daten.t("A line runs through here", "Hier verläuft eine Leitung")
	var preis := art_preis(Daten.PORTAL)
	if not bezahlbar(preis):
		return mangel(preis)
	var blob := neuer_blob(feld, Daten.PORTAL)
	_zahlen(preis, blob)
	koppeln(von, blob)
	wege()
	return ""


## Weiche: Sperrt oder oeffnet die Leitung zu "nachbar" fuer einen Rohstoff.
func schalten(weiche: Blob, r: int, nachbar: Blob) -> void:
	var eintrag := [r, nachbar.feld]
	if not weiche.sperre.erase(eintrag):
		weiche.sperre[eintrag] = true
	wege()


func ausbauen(ding: RefCounted) -> bool:
	var preis := ausbau_preis(ding)
	if preis.is_empty() or not ding.bau.is_empty() or not ist_entwickelt(ding) or spez_fehlt(ding) \
			or not bezahlbar(preis):
		return false
	_zahlen(preis, ding)
	var dauer := bau_dauer([4, 8][ding.stufe - 1] if ding.art == Daten.WEICHE else ding.stufe)
	ding.bau = {"rest": dauer, "dauer": dauer}
	_wirkung()
	return true


## Eine Stufe zurueck kostet halb so viel wie der Ausbau dieser Stufe. Leer = geht nicht.
func rueck_preis(ding: RefCounted) -> Array[float]:
	if ding == kern or ding is Leitung or ding.stufe < 2:
		return []
	ding.stufe -= 1
	var preis := ausbau_preis(ding)
	ding.stufe += 1
	return Daten.mal(preis, 0.5) if not preis.is_empty() else preis


func rueck_fehler(ding: RefCounted) -> String:
	var preis := rueck_preis(ding)
	if preis.is_empty() or not ding.bau.is_empty():
		return Daten.t("Not possible here", "Das geht hier nicht")
	if ding is Blob:
		var fehler := ""
		ding.stufe -= 1
		for k: int in [0, Daten.L_ROHR]:
			if fehler == "" and belegt(ding, k) > ports(ding, k):
				fehler = Daten.t("%d lines are connected, level %d only allows %d", "%d Leitungen hängen dran, Stufe %d erlaubt nur %d") % [belegt(ding, k), ding.stufe, ports(ding, k)]
		ding.stufe += 1
		if fehler != "":
			return fehler
	return "" if bezahlbar(preis) else mangel(preis)


## Unter SPEZ_AB wird die Spezialisierung wieder frei. Ergebnis: Fehlertext oder ""
func zurueckstufen(ding: RefCounted) -> String:
	var fehler := rueck_fehler(ding)
	if fehler != "":
		return fehler
	_zahlen(rueck_preis(ding))
	ding.stufe -= 1
	var voll := ausbau_preis(ding)
	for i in Daten.ARTEN:
		ding.bezahlt[i] = maxf(0.0, ding.bezahlt[i] - voll[i])
	ding.folge = ding.folge.filter(func(f: int) -> bool: return f >= 0)
	if ding is Blob:
		if ding.stufe < Daten.SPEZ_AB:
			ding.spez = 0
	wege()
	return ""


func _umbau_fertig(blob: Blob) -> void:
	blob.bau = {}
	blob.stufe += 1
	if blob.art == Daten.TURM:
		_spaehen(blob)
	wege()
	gewachsen.emit(blob)
	if blob == kern and blob.stufe == Daten.MAX and not fertig:
		fertig = true
		gewonnen.emit()


## Reisst einen Blob samt seinen Leitungen oder eine einzelne Leitung ab.
## Es kommt nichts zurueck.
func abreissen(ding: RefCounted) -> void:
	if ding == kern or (ding is Leitung and ding.portal):
		return
	var weg: Array[Leitung] = []
	if ding is Leitung:
		weg.append(ding)
	else:
		weg.assign(ding.leitungen)
	for leitung in weg:
		leitung.a.leitungen.erase(leitung)
		leitung.b.leitungen.erase(leitung)
		leitungen.erase(leitung)
	if ding is Blob:
		blobs.erase(ding.feld)
		_raster = {}
		if ding == ab_brenner:
			ab_brenner = null
	wege()


## Verschieben: Leitungen bleiben dran, solange sie nicht zu lang werden.
func schiebe_fehler(blob: Blob, feld: Vector2) -> String:
	var fehler := _feld_fehler(feld)
	if fehler != "":
		return fehler
	var da := feld_blob(feld)
	if (da and (da != blob or feld == blob.feld)) or vorkommen.has(feld):
		return Daten.t("This cell is taken", "Dieses Feld ist belegt")
	if felsen.has(feld):
		return Daten.t("Rock is in the way", "Hier ist Fels")
	if _auf_leitung(feld, blob):
		return Daten.t("A line runs through here", "Hier verläuft eine Leitung")
	match schiebe_plan(blob, feld).get("f", 0):
		1: return Daten.t("Too far for its lines", "Zu weit für die Leitungen")
		2: return Daten.t("A blob would block a line", "Ein Blob läge in einer Leitung")
		3: return Daten.t("Rock is in the way", "Fels ist im Weg")
		4: return Daten.t("Lines cannot cross", "Leitungen dürfen sich nicht kreuzen")
		5: return zu_eng(blob.art)
	if not bezahlbar(schiebe_preis(blob)):
		return mangel(schiebe_preis(blob))
	return ""


func verschieben(blob: Blob, feld: Vector2) -> String:
	if blob.art == Daten.KERN or blob.art == Daten.SAMMLER:
		return "-"
	var fehler := schiebe_fehler(blob, feld)
	if fehler != "":
		return fehler
	var plan := schiebe_plan(blob, feld)
	_zahlen(schiebe_preis(blob))
	if blob.art == Daten.TURM:
		sicht.erase(blob.feld)   # Ein Turm nimmt seine Sicht mit
	_umsetzen(blob, feld)
	_umgehaengt(blob, plan.dreh, plan.neu)
	if blob.art == Daten.TURM:
		_spaehen(blob)
	wege()
	return ""


# --- Entwicklung ----------------------------------------------------------

func zentren(art := Daten.LABOR) -> Array[Blob]:
	var liste: Array[Blob] = []
	for blob: Blob in blobs.values():
		if blob.art == art:
			liste.append(blob)
	return liste


## Bereich, der fuer den Ausbau entwickelt sein muss; -1 = keiner
func bereich(ding: RefCounted) -> int:
	if ding is Leitung:
		return 3
	if ding.art == Daten.LABOR or ding.art == Daten.KERN:
		return -1
	if ding.art == Daten.SCHLACKEKNOTEN:
		return Daten.OFEN + 3
	return ding.art if ding.art < Daten.LABOR else ding.art + 3


func ist_entwickelt(ding: RefCounted) -> bool:
	var i := bereich(ding)
	return i < 0 or tech[i] > ding.stufe


## Leer, wenn der Bereich fertig ist. Sonst: stufe, ab, preis, dauer, belegt
func angebot(i: int, zentrum: Blob, davor := 0) -> Dictionary:
	if i == Daten.FABRIK_PORTS or (i == Daten.GRABEN and not welt()) or (i >= Daten.ERSTES_GEBAEUDE and i < Daten.U0 and not Daten.BAU.has(i - 3)) or (i >= Daten.U0 and Daten.UPS[i - Daten.U0].a.is_empty()):
		return {}
	var laeuft := blobs.values().any(func(b: Blob) -> bool: return b.projekt.get("i", -1) == i)
	if i >= Daten.U0:
		var u := i - Daten.U0
		var level := up[u] + davor
		if level >= Daten.UPS[u].n:
			return {}
		return {"stufe": level + 1, "ab": int(Daten.UPS[u].ab[level]), "belegt": laeuft,
			"preis": _passend(_up_kosten(u, Daten.UF_FAKTOR * pow(Daten.UF_MEHR, level) * (0.7 if zentrum.spez == 1 else 1.0))),
			"dauer": (120.0 if u >= Daten.U_KAUF else Daten.UF_DAUER[level]) * zeit_mal()}
	var stufe := tech[i] + davor
	if i == 0 or i == 4 or stufe >= Daten.bereich_max(i) or not gibt_forschung(i):
		return {}
	var schnell := 1.0 if lern.is_empty() else Daten.L_FORSCH
	var sparen := (0.7 if zentrum.spez == 1 else 1.0) * schnell
	var gebaeude := i >= Daten.ERSTES_GEBAEUDE
	var a := {"stufe": stufe + 1, "ab": 1, "belegt": laeuft}
	if gebaeude and stufe == 0:
		a.ab = Daten.BAU[i - 3].ab
		a.preis = Daten.mal(Daten.BAU[i - 3].preis, Daten.BAU[i - 3].get("forsch", Daten.U_FAKTOR) * Daten.F_BAU * sparen)
		a.dauer = Daten.U_DAUER[a.ab]
	elif i == 2 or i == 3:
		a.ab = Daten.stufe_ab(i, stufe + 1)
		a.preis = Daten.mische(Daten.P_LEITUNG if i == 3 else Daten.P_WEICHEN, stufe, (Daten.L_FAKTOR if i == 3 else Daten.W_FAKTOR) * sparen)
		a.dauer = Daten.E_DAUER[stufe - 1]
	elif i == Daten.GRABEN:
		a.ab = Daten.stufe_ab(i, stufe + 1)
		a.preis = Daten.mische(Daten.P_GRABEN, stufe, Daten.G_FAKTOR * sparen)
		a.dauer = Daten.E_DAUER[stufe - 1]
	elif i == Daten.WEICHE + 3:
		a.ab = Daten.stufe_ab(i, stufe + 1)
		a.preis = Daten.mal(Daten.V_FORSCH[stufe - 1], sparen)
		a.dauer = Daten.V_DAUER[stufe - 1]
	else:
		a.preis = Daten.mische(i - 3 if gebaeude else Daten.SAMMLER, stufe, (Daten.E_FAKTOR_GEBAEUDE if gebaeude else Daten.E_FAKTOR[i]) * Daten.forsch_teuer(stufe) * sparen)
		if gebaeude:   # Jede weitere Stufe kostet mindestens 20 % mehr als die davor (ganz teure Gebaeude 8 %), gerechnet ab dem Freischalten
			var mindestens := Daten.mal(Daten.BAU[i - 3].preis)
			for k in mindestens.size():
				mindestens[k] = Daten.rund(mindestens[k] * Daten.BAU[i - 3].get("forsch", Daten.U_FAKTOR) * Daten.F_BAU * pow(Daten.F_MEHR if Daten.BAU[i - 3].ab < 5 else Daten.F_MEHR_TEUER, stufe) * sparen)
			if mindestens.reduce(func(x: float, y: float) -> float: return x + y) > a.preis.reduce(func(x: float, y: float) -> float: return x + y):
				a.preis = mindestens
		a.ab = Daten.stufe_ab(i, stufe + 1)
		a.dauer = Daten.E_DAUER[stufe - 1] * (Daten.E_DAUER_GEBAEUDE if gebaeude else 1.0)
	a.dauer *= schnell * zeit_mal()
	_passend(a.preis)
	return a


func entwickeln(zentrum: Blob, i: int) -> bool:
	var a := angebot(i, zentrum)
	if zentrum.art != Daten.ort(i) or not zentrum.projekt.is_empty() or a.is_empty() or a.belegt or kern.stufe < a.ab or not bezahlbar(a.preis):
		return false
	_zahlen(a.preis)
	zentrum.projekt = {"i": i, "stufe": a.stufe, "preis": a.preis, "dauer": a.dauer, "rest": a.dauer}
	return true


# --- Wege -----------------------------------------------------------------

## Wer zu einem Verbrenner liefern kann, ruht nie.
func ruht(blob: Blob, r: int) -> bool:
	return ruhe[r] and blob.v[r] == UNENDLICH


## Dijkstra von den Zielen aus; schreibt die Reisezeit in blob.suchwert.
## r = Rohstoff, -1 = Verbindung ueberhaupt. zu_fabrik = Ziele sind Fabriken statt Kerne.
func _suche(r: int, ziele: Array[Blob], zu_fabrik := false, zu_brenner := false) -> void:
	var zu := not durch()
	for blob: Blob in blobs.values():
		blob.suchwert = UNENDLICH
	var offen: Array[Blob] = ziele.duplicate()
	for blob in ziele:
		blob.suchwert = 0.0
	while not offen.is_empty():
		var stelle := 0
		for i in range(1, offen.size()):
			if offen[i].suchwert < offen[stelle].suchwert:
				stelle = i
		var b := offen[stelle]
		offen.remove_at(stelle)
		for l in b.leitungen:
			if r >= 0 and not l.portal and l.k != int(r >= Daten.SCHLACKE):
				continue
			var n := l.b if l.a == b else l.a
			if r >= 0 and l.gesperrt(n):
				continue
			if r >= 0 and not zu_brenner and n.art == Daten.BRENNER:
				continue   # Durch einen Verbrenner geht nichts hindurch
			var neu := b.suchwert + l.laenge / l.tempo()
			if neu >= n.suchwert:
				continue
			if r >= 0 and not n.sperre.is_empty() and n.sperre.has([r, b.feld]):
				continue
			if zu_fabrik and (n.ist_kern() or (b.ist_giesserei() and b.suchwert == 0.0 and l.sorte.get(b, -1) != r)):
				continue
			n.suchwert = neu
			# Fabriken lassen nichts durch: Sie bekommen einen Wert fuer ihr eigenes Produkt, mehr nicht.
			if (r < 0 or not zu or not n.ist_fabrik()) and not offen.has(n):
				offen.append(n)


## Reisezeit jedes Blobs bis zum naechsten Ziel, fuer jeden Rohstoff einzeln.
func wege() -> void:
	for l in leitungen:
		l.stufe = tech[3]
	for blob: Blob in blobs.values():
		if Daten.nur_verbindung(blob.art):
			blob.stufe = tech[3]
		blob.puffer = maxf(Daten.UMSCHLAG[blob.stufe - 1], Daten.L_MENGE[tech[3] - 1])
		if blob.art == Daten.WEICHE:
			blob.puffer = maxf(blob.puffer, Daten.W_MENGE[tech[2] - 1])
	_raster = {}
	var alle: Array[Blob] = []
	var kerne: Array[Blob] = []
	var fabriken: Array[Blob] = []
	var gesperrt := false
	var rohre := false
	var brenner: Array[Blob] = []
	alle.assign(blobs.values())
	for l in leitungen:
		if l.k > 0 or l.zu > 0:
			rohre = true
	for blob in alle:
		if blob.ist_kern():
			kerne.append(blob)
		if not blob.sperre.is_empty():
			gesperrt = true
	_suche(-1, kerne)
	for blob in alle:
		blob.weg = blob.suchwert
		if blob.ist_fabrik() and blob.verbunden():
			fabriken.append(blob)
		if blob.art == Daten.BRENNER:
			rohre = true
			if blob.bau.is_empty() and blob.verbunden():
				brenner.append(blob)
		if blob.ist_giesserei():
			_eingaenge(blob)
	# Fuer Rohstoffe, die keine Weiche sperrt, sind die Wege zum Kern alle gleich.
	var gemeinsam_fertig := false
	for r in Daten.ARTEN:
		if gesperrt or not gemeinsam_fertig:
			if gesperrt or rohre or not fabriken.is_empty():
				_suche(r, kerne)
			gemeinsam_fertig = true
			for blob in alle:
				blob.w[r] = blob.suchwert
		else:
			for blob in alle:
				blob.w[r] = blob.w[0]
	# Schlacke will zu den Aufbereitungen, Granulat zu leeren Vorkommen, beides nie durch den Kern.
	for r: int in [Daten.SCHLACKE, Daten.GRANULAT]:
		var ziele: Array[Blob] = []
		for blob in alle:
			if blob.verbunden() and (blob.art == Daten.OFEN if r == Daten.SCHLACKE else fuellbar(blob)):
				ziele.append(blob)
		_suche(r, ziele, true)
		for blob in alle:
			blob.w[r] = blob.suchwert
	for r in Daten.ARTEN:
		_fabrik_wege(r, alle, fabriken, false)
	for r in Daten.ARTEN:
		if r != Daten.SCHLACKE and not brenner.is_empty():
			_suche(r, brenner, true, true)
			for blob in alle:
				blob.v[r] = blob.suchwert
		else:
			for blob in alle:
				blob.v[r] = UNENDLICH
	# Sog: Ist der naechste Verbrenner schnell, foerdern seine Sammler doppelt, solange sie ihn beliefern.
	for blob in alle:
		blob.sog = 1.0
	var schnell: Array[Blob] = brenner.filter(func(b: Blob) -> bool: return b.spez == 1)
	if not schnell.is_empty():
		for r in 4:
			_suche(r, schnell, true, false)
			for blob in alle:
				if blob.art == Daten.SAMMLER and blob.roh == r and blob.suchwert < UNENDLICH and blob.suchwert <= blob.v[r] + 1e-6:
					blob.sog = 2.0
	# Pakete ohne erlaubten Weg wuerden den Blob fuer immer verstopfen.
	if gesperrt or rohre or not fabriken.is_empty():
		for blob in alle:
			if blob.verbunden() and not blob.lager.is_empty():
				blob.lager = blob.lager.filter(func(p: int) -> bool:
					return blob.w[p % Daten.PAKET_BASIS] < UNENDLICH or blob.g[p % Daten.PAKET_BASIS] < UNENDLICH or blob.v[p % Daten.PAKET_BASIS] < UNENDLICH \
						or (blob.art == Daten.OFEN and p % Daten.PAKET_BASIS == Daten.GRANULAT))
	_gruppieren()
	_bedarf_stand = "?"
	_bedarf()
	_wirkung()


## Blobs, zwischen denen Granulat wandern kann. Kerne und Fabriken trennen.
func _gruppieren() -> void:
	var nr := 0
	for blob: Blob in blobs.values():
		blob.gruppe = -1
	for start: Blob in blobs.values():
		if not fuellbar(start) or start.gruppe >= 0:
			continue
		start.gruppe = nr
		var offen: Array[Blob] = [start]
		while not offen.is_empty():
			var blob: Blob = offen.pop_back()
			for leitung in blob.leitungen:
				var n := leitung.anderer(blob)
				if (leitung.rohr or leitung.portal) and not leitung.gesperrt(n) and n.gruppe < 0 and not n.ist_kern() and not n.ist_fabrik() and not n.sperre.has([Daten.GRANULAT, blob.feld]):
					n.gruppe = nr
					offen.append(n)
		nr += 1


func _fabrik_wege(r: int, alle: Array[Blob], fabriken: Array[Blob], nur_bedarf: bool) -> void:
	var ziele: Array[Blob] = []
	for blob in fabriken:
		var i := blob.zutat(r)
		if i >= 0 and (blob.will[i] or not nur_bedarf):
			ziele.append(blob)
	if r == Daten.GRANULAT and nur_bedarf:
		for blob in alle:
			if fuellbar(blob) and blob.will[0]:
				ziele.append(blob)
	if not ziele.is_empty():
		_suche(r, ziele, true)
	for blob in alle:
		var wert := UNENDLICH if ziele.is_empty() else blob.suchwert
		if nur_bedarf:
			blob.f[r] = wert
		else:
			blob.g[r] = wert


## Fabriken ziehen Zutaten an, solange ihr Vorrat klein ist. Sonst fliesst alles zum Kern.
## Reserve, ab der nachbestellt wird, und bis zu der aufgefuellt wird. Der Bedarf wird nur einmal pro Sekunde geprueft.
func _fehlt(da: float, tempo: float, schon: bool) -> bool:
	return da < (maxf(14.0, minf(46.0, 3.5 * tempo)) if schon else maxf(8.0, minf(36.0, 2.5 * tempo)))


func _bedarf() -> void:
	var fabriken: Array[Blob] = []
	var stand := ""
	for blob: Blob in blobs.values():
		if blob.ist_fabrik() and blob.verbunden():
			fabriken.append(blob)
			for i in 2:
				blob.will[i] = blob.bau.is_empty() and not ruht(blob, blob.produkt()) \
					and _fehlt(blob.ein[i], fabrik_tempo(blob), blob.will[i])
				stand += "1" if blob.will[i] else "0"
	var hunger := ""
	var arm := {}   # Das leerste Vorkommen ist zuerst dran, der Rest wird gleichmaessig aufgefuellt.
	var sammler: Array[Blob] = []
	for blob: Blob in blobs.values():
		if fuellbar(blob):
			sammler.append(blob)
			blob.fuell += (blob.bekam - blob.fuell) * 0.2
			blob.bekam = 0.0
			var v := blob.vorkommen
			blob.hunger = blob.bau.is_empty() and v.rest < v.voll - (1.0 if blob.hunger else minf(20.0, v.voll * 0.1))
			if blob.hunger:
				arm[blob.gruppe] = minf(v.rest, arm.get(blob.gruppe, INF))
	for blob in sammler:
		blob.will[0] = blob.hunger and blob.vorkommen.rest <= arm[blob.gruppe] + maxf(10.0, 4.0 * Daten.SAMMELN[blob.stufe - 1])
		hunger += "1" if blob.will[0] else "0"
	if hunger != _hunger_stand or _bedarf_stand == "?":
		_hunger_stand = hunger
		var jeder: Array[Blob] = []
		jeder.assign(blobs.values())
		_fabrik_wege(Daten.GRANULAT, jeder, [], true)
	if stand == _bedarf_stand:
		return
	var alles_neu := _bedarf_stand == "?" or stand.length() != _bedarf_stand.length()
	var alt := _bedarf_stand
	_bedarf_stand = stand
	var betroffen: Dictionary = {}
	if not alles_neu:
		for k in stand.length():
			if stand[k] != alt[k]:
				betroffen[fabriken[k / 2].rezept_liste()[k % 2]] = true
	var alle: Array[Blob] = []
	alle.assign(blobs.values())
	for r in Daten.ARTEN:
		if r < Daten.SCHLACKE and (alles_neu or betroffen.has(r)):
			_fabrik_wege(r, alle, fabriken, true)


## Welche Leitung einer Giesserei welche Zutat bringt: Es muessen zwei verschiedene sein.
func _eingaenge(giesserei: Blob) -> void:
	var a: int = giesserei.rezept_liste()[0]
	var b: int = giesserei.rezept_liste()[1]
	var bringt: Array[Dictionary] = []
	for leitung in giesserei.leitungen:
		bringt.append(_produkte_hinter(leitung, giesserei))
	var erste := -1
	var zweite := -1
	for i in bringt.size():
		for k in bringt.size():
			if erste < 0 and i != k and bringt[i].has(a) and bringt[k].has(b):
				erste = i
				zweite = k
	giesserei.eingaenge_ok = erste >= 0
	for i in bringt.size():
		var sorte := a if bringt[i].has(a) else (b if bringt[i].has(b) else -1)
		if i == erste:
			sorte = a
		elif i == zweite:
			sorte = b
		giesserei.leitungen[i].sorte[giesserei] = sorte


func _produkte_hinter(leitung: Leitung, giesserei: Blob) -> Dictionary:
	var produkte := {}
	if leitung.k > 0 or leitung.gesperrt(leitung.anderer(giesserei)):
		return produkte
	var start := leitung.anderer(giesserei)
	var gesehen := {giesserei: true, start: true}
	var offen: Array[Blob] = [start]
	while not offen.is_empty():
		var n: Blob = offen.pop_back()
		if n.ist_kern() or n.art == Daten.BRENNER:
			continue
		if n.ist_fabrik():
			produkte[n.produkt()] = true
			if not durch():
				continue
		for l in n.leitungen:
			var o := l.anderer(n)
			if l.k == 0 and not l.gesperrt(o) and not gesehen.has(o):
				gesehen[o] = true
				offen.append(o)
	return produkte


func grundtempo() -> float:
	return 1.0


## Verstaerker: Nur der jeweils staerkste zaehlt.
func _wirkung() -> void:
	var verstaerker: Array[Blob] = []
	var vermesser: Array[Blob] = []
	_fassung = 1.5 if kern.spez == 1 else 1.0
	_lagerplatz = 0.0
	for blob: Blob in blobs.values():
		if blob.art == Daten.TURM and blob.spez == 2:
			vermesser.append(blob)
		if (blob.art == Daten.SPEICHER or blob.hoehle) and blob.verbunden():
			_lagerplatz += volumen(blob)
		if blob.art == Daten.NEBENKERN and blob.spez == 1:
			_fassung *= 1.25
		if blob.bau.is_empty() and blob.verbunden():
			if blob.art == Daten.VERSTAERKER:
				verstaerker.append(blob)
	var kaverne: Array[float] = []
	for r in 4:
		kaverne.append(kavernen(r) * Daten.K_SCHUB)
	for blob: Blob in blobs.values():
		blob.schub = grundtempo() if Daten.antreibbar(blob.art) else 1.0
		blob.angetrieben = false
	for o in verstaerker:
		for blob in antreiben(o):
			blob.angetrieben = true
			blob.schub = maxf(blob.schub, grundtempo() + schub_bonus(o))
	for blob: Blob in blobs.values():
		if blob.art != Daten.SAMMLER:
			continue
		blob.schub += kaverne[blob.roh]
		blob.schonung = 1.0
		for o in vermesser:
			if abstand(o.feld, blob.feld) <= 6.001:
				blob.schonung = 1.0 / 1.5


# --- Ablauf ---------------------------------------------------------------

func schritt(delta: float) -> void:
	# In kleine Schritte zerlegen, damit auch schnelle Leitungen genau rechnen.
	while delta > 1e-9:
		_teilschritt(minf(delta, 0.05))
		delta -= 0.05


func _teilschritt(delta: float) -> void:
	if not graben.is_empty() or not grab_plan.is_empty():
		_graben(delta)
	zeit += delta
	_folge_uhr += delta
	if _folge_uhr >= 0.5:
		_folge_uhr = 0.0
		_folgen()
	if vorrat[Daten.MOOS] < fassungsvermoegen():
		vorrat[Daten.MOOS] += 0.3 * delta / zeit_mal()   # Damit man nie ganz feststeckt
	_vorrat_brennen(delta)
	for leitung in leitungen:
		leitung.pause = maxf(leitung.pause - delta, -0.05)
		if leitung.pakete.is_empty():
			continue
		var strecke := leitung.tempo() * delta
		for i in range(leitung.pakete.size() - 1, -1, -1):
			var paket := leitung.pakete[i]
			paket.s += strecke
			if paket.s >= leitung.laenge:
				leitung.pakete.remove_at(i)
				_ankommen(paket)
	for blob: Blob in blobs.values():
		if not blob.bau.is_empty():
			blob.bau.rest -= delta * (1.0 + waerme)
			if blob.bau.rest <= 0.0:
				_umbau_fertig(blob)
		if blob.ist_kern():
			continue   # Kerne nehmen auch im Umbau alles an, sonst stuende das ganze Netz.
		if not blob.bau.is_empty():
			blob.pause = 0.0
			blob.stau *= 1.0 - delta
			continue
		_arbeiten(blob, delta)
		_weiterleiten(blob, delta)
	_messzeit += delta
	if _messzeit >= 1.0:
		_messen()
		_messzeit = 0.0


func _arbeiten(blob: Blob, delta: float) -> void:
	match blob.art:
		Daten.SAMMLER:
			if _ohne_granulat(blob) < Daten.EIGEN and not ruht(blob, blob.roh):
				_sammeln(blob, delta)
			# Ein leeres Vorkommen ist eine Kaverne, bis es wieder etwas gefuellt ist.
			var v := blob.vorkommen
			if (v.rest >= minf(v.voll * 0.1, maxf(20.0, 5.0 * Daten.SAMMELN[blob.stufe - 1]))) if blob.hoehle else (v.rest <= 0.0):
				blob.hoehle = not blob.hoehle
				_wirkung()
				gekippt.emit(blob)
		Daten.FABRIK, Daten.PLASMAFABRIK, Daten.GLASFABRIK, Daten.GIESSEREI, Daten.NOVAGIESSEREI:
			_nachholen(blob)
			_herstellen(blob, delta)
		Daten.OFEN:
			_aufbereiten(blob, delta)
		Daten.PRESSE:
			# Reste nicht ewig zurueckhalten
			for r in Daten.ARTEN:
				if blob.press[r] > 0.0:
					blob.press_zeit[r] += delta
					if blob.press_zeit[r] > 4.0:
						blob.lager.append(r + Daten.PAKET_BASIS * (int(blob.press[r]) - 1))
						blob.press[r] = 0.0
						blob.press_zeit[r] = 0.0
		Daten.LABOR, Daten.FORSCHER:
			if not blob.projekt.is_empty() and blob.verbunden():
				blob.projekt.rest -= delta * entwicklungs_tempo(blob)
				if blob.projekt.rest <= 0.0:
					var i: int = blob.projekt.i
					var stufe: int = blob.projekt.stufe
					if i >= Daten.U0:
						up[i - Daten.U0] = stufe
					else:
						tech[i] = stufe
					if i == 2 or i == 3:
						wege()
					blob.projekt = {}
					entwickelt.emit(i, stufe)


func waerme_von(blob: Blob, r: int) -> float:
	return Daten.B_WAERME[r] * (1.0 + (blob.stufe - 1) / 9.0) * (2.0 if blob.spez == 2 else 1.0)


## Jeder Rohstoff zaehlt einmal.
## Der Kern gibt von gewaehlten Rohstoffen etwas an einen Verbrenner ab, bis nur noch der eingestellte Rest da ist.
func ab_tempo(blob: Blob) -> float:
	return fassungsvermoegen() / Daten.AB_ZEIT * (1.0 + (blob.stufe - 1) * 4.0 / 9.0) * (2.0 if blob.spez == 1 else 1.0) / zeit_mal()


func _vorrat_brennen(delta: float) -> void:
	if ab_brenner == null or ab_roh.is_empty() or not ab_brenner.bau.is_empty() or not ab_brenner.verbunden():
		return
	var rest := ab_rest * fassungsvermoegen()
	var menge := ab_tempo(ab_brenner) * delta
	for r in ab_roh:
		var x := minf(menge, vorrat[r] - rest)
		if x > 0.0:
			vorrat[r] -= x
			ab_brenner.feuer[r] += x


func brenner() -> Array[Blob]:
	var liste: Array[Blob] = []
	liste.assign(blobs.values().filter(func(b: Blob) -> bool: return b.art == Daten.BRENNER))
	return liste


## r schaltet einen Rohstoff um, -1 waehlt nur den Verbrenner.
func ab_waehlen(blob: Blob, r := -1) -> bool:
	var liste := ab_roh.duplicate() if ab_brenner != null or r < 0 else ([] as Array[int])
	if r >= 0:
		if not liste.has(r):
			liste.append(r)
		elif ab_brenner == blob:
			liste.erase(r)
	liste.sort()
	ab_roh = liste
	ab_brenner = blob
	return true


func _waerme_messen() -> void:
	var je := Daten.leer()
	for blob: Blob in blobs.values():
		if blob.art != Daten.BRENNER:
			continue
		blob.glut = 0.0
		for r in Daten.ARTEN:
			blob.brand[r] += (blob.feuer[r] / _messzeit - blob.brand[r]) * 0.3
			blob.feuer[r] = 0.0
			blob.glut += blob.brand[r]
			if blob.brand[r] > 0.1 / zeit_mal() and blob.bau.is_empty() and blob.verbunden():
				je[r] = maxf(je[r], waerme_von(blob, r))
	waerme = 0.0
	for r in Daten.ARTEN:
		waerme += je[r]


## Durchlaufendes Granulat darf einen Sammler nicht aushungern oder blockieren.
func _ohne_granulat(blob: Blob) -> int:
	var zahl := 0
	var stelle := 0
	var holt := fuellbar(blob)
	while stelle < blob.lager.size():
		if blob.lager[stelle] % Daten.PAKET_BASIS != Daten.GRANULAT:
			zahl += 1
		elif holt and (blob.vorkommen.rest < 8.0 or blob.f[Daten.GRANULAT] == UNENDLICH):
			_auffuellen(blob, 1 + blob.lager[stelle] % Daten.FEST / Daten.PAKET_BASIS)
			blob.lager.remove_at(stelle)
			continue
		stelle += 1
	return zahl


func _auffuellen(blob: Blob, menge: int) -> void:
	blob.vorkommen.rest = minf(blob.vorkommen.voll, blob.vorkommen.rest + menge * granulat_ertrag(blob))
	blob.bekam += menge
	gefuellt_summe += menge


func fuellbar(blob: Blob) -> bool:
	return kern.stufe >= Daten.S_KERN and blob.verbunden() and blob.hat_rohr() and not (blob.hoehle and belegt(blob, 0) > 1)


## Verbrauch und Nachschub des Vorkommens pro Sekunde
func abbau(blob: Blob) -> float:
	return ertrag(blob) * _zehrung(blob)


func _sammeln(blob: Blob, delta: float) -> void:
	blob.produktion += ertrag(blob) * delta
	while blob.produktion >= 1.0:
		blob.produktion -= 1.0
		_liefern(blob, blob.roh)
		if not blob.hoehle:
			blob.vorkommen.rest = maxf(blob.vorkommen.rest - _zehrung(blob), 0.0)


func _herstellen(blob: Blob, delta: float) -> void:
	var produkt := blob.produkt()
	while blob.schlacke >= 1.0 and blob.w[Daten.SCHLACKE] < UNENDLICH \
			and blob.lager.count(Daten.SCHLACKE) < 4:
		blob.schlacke -= 1.0
		blob.lager.append(Daten.SCHLACKE)
	if blob.schlacke >= Daten.S_VOLL or blob.ein[0] < 1.0 or blob.ein[1] < 1.0 or ruht(blob, produkt) \
			or blob.lager.filter(func(p: int) -> bool: return p % Daten.PAKET_BASIS in [produkt, Daten.SCHLACKE]).size() >= blob.platz():
		return
	blob.produktion += fabrik_tempo(blob) * delta
	while blob.produktion >= 1.0 and blob.ein[0] >= 1.0 and blob.ein[1] >= 1.0:
		blob.produktion -= 1.0
		blob.ein[0] -= 1.0
		blob.ein[1] -= 1.0
		blob.schlacke += schlacke_je(blob)
		_liefern(blob, produkt)
		blob.extra += ausbeute(blob)   # manchmal ein Produkt mehr
		while blob.extra >= 1.0:
			blob.extra -= 1.0
			_liefern(blob, produkt)
	blob.produktion = minf(blob.produktion, 1.0)


## Nur der eingestellte Anteil darf an Fabriken gehen, der Rest ist fuer den Kern bestimmt.
func _liefern(blob: Blob, r: int) -> void:
	if blob.anteil < 1.0 and blob.w[r] < UNENDLICH and blob.f[r] < UNENDLICH and vorrat[r] < fassungsvermoegen():
		blob.abzweig += 1.0 - blob.anteil
		if blob.abzweig >= 1.0 - 1e-9:
			blob.abzweig -= 1.0
			r += Daten.FEST
	blob.lager.append(r)


## Unverbrauchtes Granulat staut sich. Dann steht die Aufbereitung und danach die Fabrik.
func gestaut(blob: Blob) -> bool:
	var zahl := 0
	for p in blob.lager:
		if p % Daten.PAKET_BASIS == Daten.GRANULAT:
			zahl += 1
	return zahl >= Daten.LAGER + Daten.UMSCHLAG[blob.stufe - 1]


func _aufbereiten(blob: Blob, delta: float) -> void:
	# Schlacke, die bei vollem Vorrat ankam, nachholen. Sonst verstopft sie die Aufbereitung fuer immer.
	var stelle := 0
	while stelle < blob.lager.size() and blob.schlacke < Daten.S_PLATZ:
		if blob.lager[stelle] % Daten.PAKET_BASIS == Daten.SCHLACKE:
			blob.schlacke += 1 + blob.lager[stelle] % Daten.FEST / Daten.PAKET_BASIS
			blob.lager.remove_at(stelle)
		else:
			stelle += 1
	if blob.schlacke < 1.0:
		return
	blob.produktion += ofen_tempo(blob) * delta
	while blob.produktion >= 1.0 and blob.schlacke >= 1.0 and not gestaut(blob):
		blob.produktion -= 1.0
		blob.schlacke -= 1.0
		blob.extra += granulat(blob)
		while blob.extra >= 1.0:
			blob.extra -= 1.0
			blob.lager.append(Daten.GRANULAT)
	blob.produktion = minf(blob.produktion, 1.0)


func _messen() -> void:
	for i in Daten.ARTEN:
		rate[i] += (_einnahmen[i] / _messzeit - rate[i]) * 0.15
		_einnahmen[i] = 0.0
	for leitung in leitungen:
		leitung.fluss += (leitung.zaehler / _messzeit - leitung.fluss) * 0.3
		leitung.zaehler = 0
		for i in 2 * Daten.ARTEN:
			leitung.strom[i] += (leitung.strom_zaehler[i] / _messzeit - leitung.strom[i]) * 0.2
			leitung.strom_zaehler[i] = 0.0
	for blob: Blob in blobs.values():
		blob.fluss += (blob.zaehler / _messzeit - blob.fluss) * 0.3
		blob.zaehler = 0
	_ruhe_pruefen()
	_waerme_messen()
	_bedarf()


func _weiterleiten(blob: Blob, delta: float) -> void:
	blob.pause -= delta
	# Engpass suchen: Warten Pakete, weil der Blob oder weil die Leitung nicht nachkommt?
	var warten := blob.lager.size() >= 3 and blob.verbunden() and not blob.halten
	blob.stau += ((1.0 if warten and blob.pause > 0.0 else 0.0) - blob.stau) * delta * 0.7
	for l in blob.leitungen:
		if l.zuletzt == blob or (l.b if l.a == blob else l.a).weg < blob.weg:
			l.stau += ((1.0 if warten and l.pause > 0.0 else 0.0) - l.stau) * delta * 0.7
	while blob.pause <= 0.0:
		var stelle := -1
		if not blob.lager.is_empty() and blob.verbunden() and not blob.halten:
			stelle = _waehlen(blob)
		if stelle < 0:
			blob.pause = 0.0
			return
		var l := _gewaehlt
		var paket := Paket.new()
		paket.inhalt = blob.lager.pop_at(stelle)
		paket.von = blob
		paket.nach = l.anderer(blob)
		paket.s = maxf(-l.pause, 0.0) * l.tempo()
		l.pakete.append(paket)
		l.strom_zaehler[paket.inhalt % Daten.PAKET_BASIS + (0 if l.a == blob else Daten.ARTEN)] += 1 + paket.inhalt % Daten.FEST / Daten.PAKET_BASIS
		l.zuletzt = blob
		l.zaehler += 1
		blob.zaehler += 1
		l.pause += 1.0 / Daten.L_MENGE[l.stufe - 1]
		blob.pause += 1.0 / umschlag(blob)


var _gewaehlt: Leitung = null   ## Leitung zum Ergebnis von _waehlen


## Naechstes Paket, das weiter kann, oder -1. Sammler lassen fremde Rohstoffe vor,
## damit Moos am Kern nicht die seltenen von draussen blockiert.
func _waehlen(blob: Blob) -> int:
	var gesehen := 0
	for durchgang in ([0, 1] if blob.art == Daten.SAMMLER else [1]):
		for i in blob.lager.size():
			var r := blob.lager[i] % Daten.PAKET_BASIS
			var fest := blob.lager[i] >= Daten.FEST
			var bit := r + (16 if fest else 0)
			if gesehen >> bit & 1 or (durchgang == 0 and (r == blob.roh or r == Daten.GRANULAT)):
				continue
			gesehen |= 1 << bit
			_gewaehlt = _beste_leitung(blob, r, fest)
			if _gewaehlt:
				return i
	return -1


## Die schnellste freie Leitung, die naeher zum Ziel fuehrt. Parallele Leitungen helfen gegen Stau.
func _beste_leitung(blob: Blob, r: int, fest := false) -> Leitung:
	if r == Daten.GRANULAT:   # Erst die Vorkommen, der Ueberschuss ins Feuer, sonst warten
		var braucht_wer := blob.f[r] < UNENDLICH
		var weg := _leitung_nach(blob, r, fest, true, false) if braucht_wer else null
		if weg or blob.v[r] == UNENDLICH or (braucht_wer and blob.lager.size() < Daten.LAGER):
			return weg
		return _leitung_nach(blob, r, fest, false, true)
	# Braucht eine Fabrik das Paket, geht es dorthin, sonst zum Kern.
	var selbst := blob.ist_fabrik() and blob.f[r] == 0.0   # Eine Zutat, die hier nicht hineindarf, laeuft weiter
	var zu_fabrik := blob.w[r] == UNENDLICH or (blob.f[r] < UNENDLICH and not fest and not selbst)
	var eigene := blob.f[r] if zu_fabrik else blob.w[r]
	# Was nicht in den Kern passt oder nirgends sonst hinkann, geht ins Feuer.
	var zu_brenner := blob.v[r] < UNENDLICH and ((not zu_fabrik and ueber[r]) or eigene == UNENDLICH)
	return _leitung_nach(blob, r, fest, zu_fabrik and not zu_brenner, zu_brenner)


func _leitung_nach(blob: Blob, r: int, fest: bool, zu_fabrik: bool, zu_brenner: bool) -> Leitung:
	var eigene := blob.v[r] if zu_brenner else (blob.f[r] if zu_fabrik else blob.w[r])
	if eigene == UNENDLICH:
		return null
	var beste: Leitung = null
	var beste_zeit := UNENDLICH
	for l in blob.leitungen:
		if l.pause > 0.0 or (not l.portal and l.k != int(r >= Daten.SCHLACKE)) or l.gesperrt(blob):
			continue
		var n := l.b if l.a == blob else l.a
		var rest := n.v[r] if zu_brenner else (n.f[r] if zu_fabrik else n.w[r])
		if rest >= eigene:
			continue
		if not n.ist_kern() and (not n.bau.is_empty() or (n.lager.size() >= n.platz() and not (r >= Daten.SCHLACKE and rest == 0.0) and _belegt_mit(n, l, r, fest))):
			continue
		if n.ist_fabrik() and (not durch() or (zu_fabrik and n.f[r] == 0.0)):
			var i := n.zutat(r)
			if not zu_fabrik or i < 0 or n.ein[i] + l.pakete.size() >= Daten.E_PLATZ:
				continue
			if n.ist_giesserei() and l.sorte.get(n, -1) != r:
				continue
		if r >= Daten.SCHLACKE and rest == 0.0 and n.schlacke + l.pakete.size() >= Daten.S_PLATZ:
			continue
		if not blob.sperre.is_empty() and blob.sperre.has([r, n.feld]):
			continue
		var dauer := rest + l.laenge / l.tempo()
		if r == Daten.GRANULAT:   # Granulat geht reihum
			dauer += l.zaehler * 1000.0
		if dauer < beste_zeit:
			beste_zeit = dauer
			beste = l
	return beste


## Schlacke je Durchgang einer Fabrik
func schlacke_je(blob: Blob) -> float:
	if land.get("sauber", 0):
		return 0.0
	return (Daten.S_GIESS if blob.ist_giesserei() else Daten.S_JE) * (Daten.S_VIEL if blob.spez == 3 else 1.0) * (1.0 + 0.5 * blob.up[7])


func durch() -> bool:
	return false   # Durchlaessige Fabriken gibt es nicht mehr, sie machten die Netze zu einfach.


## Giessereien nehmen jede Zutat nur aus ihrer eigenen Leitung.
func _richtige_leitung(blob: Blob, von: Blob, r: int) -> bool:
	if not blob.ist_giesserei():
		return true
	for l in blob.leitungen:
		if l.anderer(blob) == von:
			return l.sorte.get(blob, -1) == r
	return false


## Zutaten, die nur durchlaufen sollten und jetzt doch fehlen
func _nachholen(blob: Blob) -> void:
	for i in 2:
		var r: int = blob.rezept_liste()[i]
		if not (blob.w[r] == UNENDLICH or (blob.will[i] and not blob.ist_giesserei())):
			continue
		var stelle := 0
		while stelle < blob.lager.size() and blob.ein[i] < Daten.E_PLATZ:
			var p := blob.lager[stelle]
			if p < Daten.FEST and p % Daten.PAKET_BASIS == r:
				blob.ein[i] += 1 + p % Daten.FEST / Daten.PAKET_BASIS
				blob.lager.remove_at(stelle)
			else:
				stelle += 1


## Volle Blobs nehmen von jedem Rohstoff noch ein paar an. So blockiert sich Gegenverkehr nie ganz.
func _belegt_mit(n: Blob, l: Leitung, r: int, fest: bool) -> bool:
	var zahl := 0
	for p in n.lager:
		if p % Daten.PAKET_BASIS == r and (p >= Daten.FEST) == fest:
			zahl += 1
	for paket in l.pakete:
		if paket.nach == n and paket.inhalt % Daten.PAKET_BASIS == r and (paket.inhalt >= Daten.FEST) == fest:
			zahl += 1
	return zahl >= 3


func _ankommen(paket: Paket) -> void:
	var blob := paket.nach
	var r := paket.inhalt % Daten.PAKET_BASIS
	var menge := 1 + paket.inhalt % Daten.FEST / Daten.PAKET_BASIS
	if blob.ist_kern():
		var wert := menge * lieferwert(blob)
		if vorrat[r] < fassungsvermoegen():
			vorrat[r] = minf(vorrat[r] + wert, fassungsvermoegen())
		_einnahmen[r] += wert
		geliefert.emit(blob)
		return
	if blob.art == Daten.BRENNER:
		blob.zaehler += 1
		blob.feuer[r] += menge
		return
	if blob.ist_fabrik():
		var i := blob.zutat(r)
		var weiter := durch() and (blob.w[r] < UNENDLICH or blob.v[r] < UNENDLICH)
		if i >= 0 and (not weiter or (paket.inhalt < Daten.FEST and blob.will[i] and blob.ein[i] < Daten.E_PLATZ and _richtige_leitung(blob, paket.von, r))):
			blob.ein[i] += menge
			return
	if r == Daten.GRANULAT and blob.art == Daten.SAMMLER and not (blob.hoehle and belegt(blob, 0) > 1) and (blob.f[r] == 0.0 or blob.f[r] == UNENDLICH \
			or blob.leitungen.filter(func(l: Leitung) -> bool: return l.k == Daten.L_ROHR).size() < 2):
		_auffuellen(blob, menge)
		return
	if r == Daten.SCHLACKE and blob.art == Daten.OFEN and blob.schlacke < Daten.S_PLATZ + 10.0:
		blob.schlacke += menge
		blob.bekam += menge
		return
	if blob.art == Daten.PRESSE and paket.inhalt < Daten.FEST:
		var groesse := pack_groesse(blob)
		if menge < groesse:
			blob.press[r] += menge
			while blob.press[r] >= groesse:
				blob.press[r] -= groesse
				blob.press_zeit[r] = 0.0
				blob.lager.append(r + Daten.PAKET_BASIS * (groesse - 1))
			return
	blob.lager.append(paket.inhalt)


# --- Speichern ------------------------------------------------------------

func als_text() -> String:
	var reste := []
	for v: Vorkommen in vorkommen.values():
		reste.append(ceili(v.rest - 0.000001))
	var turm_liste := []
	for feld in sicht:
		turm_liste.append([feld.x, feld.y, sicht[feld]])
	var blob_liste := []
	for b: Blob in blobs.values():
		var sperren := []
		for eintrag: Array in b.sperre:
			sperren.append([eintrag[0], eintrag[1].x, eintrag[1].y])
		blob_liste.append({"x": b.feld.x, "y": b.feld.y, "art": b.art, "stufe": b.stufe, "basis": 1,
			"spez": b.spez, "folge": b.folge, "plan": b.plan, "up": b.up, "teile": b.teile.map(func(t: Variant) -> Variant: return null if t == null else [t.x, t.y]), "bezahlt": b.bezahlt, "projekt": b.projekt, "bau": b.bau, "lager": b.lager,
			"halten": b.halten, "schlacke": b.schlacke, "hoehle": b.hoehle, "dreh": b.dreh, "klein": b.klein, "anteil": b.anteil, "ein": b.ein, "press": b.press,
			"sperre": sperren})
	var leitung_liste := []
	for l in leitungen:
		leitung_liste.append([l.a.feld.x, l.a.feld.y, l.b.feld.x, l.b.feld.y, l.stufe, l.bezahlt, l.portal, l.zu, l.k, l.ia, l.ib, l.folge,
			l.pakete.map(func(p: Paket) -> Array: return [p.inhalt, int(p.nach == l.b), p.s])])
	var paar := func(feld: Vector2) -> Array: return [feld.x, feld.y]
	return JSON.stringify({"version": 17, "ab": [ab_brenner.feld.x, ab_brenner.feld.y, ab_roh, ab_rest] if ab_brenner else null, "frei": freie.map(paar), "grab_plan": grab_plan.map(paar),
		"graben": graben.map(func(g: Dictionary) -> Array: return [g.feld.x, g.feld.y, g.rest, g.dauer, g.preis]),
		"up": up, "samen": samen, "schwer": schwer, "welche": welche, "lern": lern, "zeit": zeit, "vorrat": vorrat,
		"rate": rate, "tech": tech, "reste": reste,
		"sicht": turm_liste, "blobs": blob_liste, "leitungen": leitung_liste})


## In Version 1 gab es einen gemeinsamen Bereich fuer alle Gebaeude und Anschluesse fuer alle Blobs.
static func _tech_laden(netz: Netz, daten: Dictionary) -> void:
	for i in mini(netz.tech.size(), daten.tech.size()):
		netz.tech[i] = int(daten.tech[i])
	if daten.version > 1.0:
		if daten.version < 3.0:
			netz.tech[Daten.PLASMAFABRIK + 3] = netz.tech[Daten.FABRIK + 3]
			netz.tech[Daten.GLASFABRIK + 3] = netz.tech[Daten.FABRIK + 3]
			netz.tech[Daten.NOVAGIESSEREI + 3] = netz.tech[Daten.GIESSEREI + 3]
		return
	netz.tech[Daten.FABRIK_PORTS] = mini(netz.tech[Daten.FABRIK_PORTS], Daten.bereich_max(Daten.FABRIK_PORTS))
	var kern_stufe := 1
	for b: Dictionary in daten.blobs:
		if int(b.art) == Daten.KERN:
			kern_stufe = int(b.stufe)
	for i in range(Daten.ERSTES_GEBAEUDE, netz.tech.size()):
		netz.tech[i] = netz.tech[4] if Daten.BAU.has(i - 3) and kern_stufe >= Daten.BAU[i - 3].ab else 0
	for b: Dictionary in daten.blobs:
		if int(b.art) > Daten.LABOR:
			netz.tech[int(b.art) + 3] = maxi(netz.tech[int(b.art) + 3], int(b.stufe))


## Gibt null zurueck, wenn der Spielstand nicht lesbar ist.
static func aus_text(text: String) -> Netz:
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary or not json.data.get("version") in [1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 9.0, 10.0, 11.0, 12.0, 13.0, 14.0, 15.0, 16.0, 17.0]:
		return null
	var daten: Dictionary = json.data
	if daten.version < 16.0 and int(daten.get("welche", 0)) >= Daten.L_AB:
		return null   # Die sieben Einstiegskarten gibt es nicht mehr
	if daten.version < 3.0:   # Frueher waehlte man das Produkt erst in der Fabrik.
		for b: Dictionary in daten.blobs:
			if int(b.art) == Daten.FABRIK:
				b.art = [Daten.FABRIK, Daten.PLASMAFABRIK, Daten.GLASFABRIK][int(b.rezept)]
			elif int(b.art) == Daten.GIESSEREI and int(b.rezept) == 1:
				b.art = Daten.NOVAGIESSEREI
	var netz := Netz.new(int(daten.samen), int(daten.schwer), int(daten.get("welche", 0)))
	if not netz.lern.is_empty() and daten.get("lern"):
		netz.lern = {"i": int(daten.lern.i), "gefuellt": float(daten.lern.gefuellt), "halt": float(daten.lern.halt), "summe": daten.lern.summe}
	netz.zeit = daten.zeit
	netz.vorrat = Daten.voll(daten.vorrat)
	netz.rate = Daten.voll(daten.rate)
	_tech_laden(netz, daten)
	netz.tech[Daten.VERSTAERKER + 3] = 0
	netz.tech[Daten.SPEICHER + 3] = 0
	netz.tech[Daten.FRUEHER_RESONATOR + 3] = 0
	netz.tech[Daten.FRUEHER_QUELLE + 3] = 0
	if daten.version < 4.0 and (netz.frei(Daten.FABRIK) or netz.frei(Daten.GLASFABRIK) or netz.frei(Daten.PLASMAFABRIK)):
		netz.tech[Daten.OFEN + 3] = maxi(netz.tech[Daten.OFEN + 3], 1)
	var liste := netz.vorkommen.values()
	if liste.size() != daten.reste.size():
		return null   # Die Karte wurde seitdem geaendert.
	for i in liste.size():
		liste[i].rest = float(daten.reste[i])
		if daten.version < 5.0:   # Seitdem ist jedes Vorkommen dreimal so gross.
			liste[i].rest = minf(liste[i].voll, floorf(liste[i].rest + liste[i].voll * 2.0 / 3.0 + 0.5))
	var entfallen := {}
	var weichen := []
	for b: Dictionary in daten.blobs:
		var feld := Vector2(b.x, b.y)
		var art := int(b.art)
		if art == Daten.WEICHE:
			weichen.append([maxi(int(b.basis), int(b.stufe)), int(b.up[0]) if b.get("up", []).size() > 0 else 0])
		# Resonator und Quelle gibt es nicht mehr, und Aufbereitungen und Verstaerker brauchen jetzt eigene Leitungen: Sie werden zu Knoten, und alles wird erstattet.
		if art == Daten.FRUEHER_RESONATOR or art == Daten.FRUEHER_QUELLE or (art == Daten.OFEN and daten.version < 6.0) \
				or (art == Daten.VERSTAERKER and daten.version < 7.0) or art == Daten.SPEICHER or art == Daten.NEBENKERN:
			art = Daten.KNOTEN
			entfallen[feld] = true
			netz.vorrat = Daten.plus(netz.vorrat, b.bezahlt)
			b.bezahlt = []
			b.spez = 0
			b.folge = []
			b.up = []
			b.teile = []
			b.dreh = 0
			b.halten = false
			b.bau = {}
		if not b.projekt.is_empty() and int(b.projekt.i) in [Daten.VERSTAERKER + 3, Daten.SPEICHER + 3, Daten.PORTAL + 3, Daten.FRUEHER_RESONATOR + 3, Daten.FRUEHER_QUELLE + 3]:
			netz.vorrat = Daten.plus(netz.vorrat, b.projekt.preis)
			b.projekt = {}
		if art == Daten.VERSTAERKER or art == Daten.UNIVERSITAET:   # gibt es nicht mehr
			netz.vorrat = Daten.plus(netz.vorrat, b.bezahlt)
			continue
		if art == Daten.SAMMLER and not netz.vorkommen.has(feld):
			return null
		var blob := netz.kern if art == Daten.KERN else netz.neuer_blob(feld, art)
		blob.stufe = int(b.stufe)
		blob.spez = int(b.spez)
		for f: float in b.get("folge", []):
			blob.folge.append(int(f))
		for f: float in b.get("plan", []):
			blob.plan.append(int(f))
		for u in mini(Daten.U_KAUF, b.get("up", []).size()):
			blob.up[u] = int(b.up[u])
		for u in mini(Daten.U_KAUF, b.get("teile", []).size()):
			if b.teile[u] != null:
				blob.teile[u] = Vector2(b.teile[u][0], b.teile[u][1])
		blob.bezahlt = Daten.voll(b.bezahlt)
		blob.bau = b.bau
		if not b.projekt.is_empty():
			var preis := Daten.voll(b.projekt.preis)
			blob.projekt = {"i": int(b.projekt.i), "stufe": int(b.projekt.stufe), "preis": preis,
				"dauer": b.projekt.dauer, "rest": b.projekt.rest}
		for p: float in b.lager:
			blob.lager.append(int(p) if daten.version > 3.0 else int(p) % 10 + Daten.PAKET_BASIS * (int(p) / 10))
		if int(b.get("bohrer", 0)) > 0:   # gibt es nicht mehr
			netz.vorrat = Daten.plus(netz.vorrat, Daten.BOHRER_PREIS)
		blob.halten = b.halten
		blob.ein.assign(b.ein)
		blob.press = Daten.voll(b.press)
		blob.schlacke = b.get("schlacke", 0.0) if daten.version > 5.0 else 0.0
		# Sammler haben keine Spezialisierung mehr. Resteverwerter bekommen einen Grundstock, damit ihr Kreis weiterlaeuft.
		if art == Daten.SAMMLER:
			if blob.spez == 3 and daten.version > 5.0 and daten.version < 9.0:
				blob.vorkommen.rest = minf(blob.vorkommen.voll, blob.vorkommen.rest + blob.schlacke + 100.0)
			blob.spez = 0
			blob.schlacke = 0.0
		blob.hoehle = b.get("hoehle", false) or (art == Daten.SAMMLER and blob.vorkommen.rest <= 0.0)
		blob.anteil = b.get("anteil", 1.0)
		blob.dreh = int(b.get("dreh", 0))
		blob.klein = b.get("klein", false)
	if netz.welt():
		for feld: Array in daten.get("frei", []):
			netz._fels_weg(Vector2(feld[0], feld[1]))
		netz.offen.clear()
		netz.hell.clear()
		netz._lichten(Vector2.ZERO)
		for feld: Array in daten.get("grab_plan", []):
			netz.grab_plan.append(Vector2(feld[0], feld[1]))
		for g: Array in daten.get("graben", []):
			netz.graben.append({"feld": Vector2(g[0], g[1]), "rest": g[2], "dauer": g[3], "preis": Daten.voll(g[4])})
	netz.sicht.clear()
	for turm: Array in daten.sicht:
		netz.sicht[Vector2(turm[0], turm[1])] = turm[2]
	for l: Array in daten.leitungen:
		if not (netz.blobs.has(Vector2(l[0], l[1])) and netz.blobs.has(Vector2(l[2], l[3]))):
			continue
		var leitung := netz.neue_leitung(netz.blobs[Vector2(l[0], l[1])], netz.blobs[Vector2(l[2], l[3])], int(l[9]) if l.size() > 9 and not entfallen.has(Vector2(l[0], l[1])) else 0, int(l[10]) if l.size() > 10 and not entfallen.has(Vector2(l[2], l[3])) else 0)
		leitung.stufe = int(l[4])
		if l.size() > 11:
			for f: float in l[11]:
				leitung.folge.append(int(f))
		leitung.bezahlt = Daten.voll(l[5])
		if l.size() > 7:
			leitung.zu = int(l[7])
		if l.size() > 8:
			leitung.k = 0 if int(l[8]) == Daten.L_SCHUB else int(l[8])
			leitung.rohr = leitung.k == Daten.L_ROHR
		if l[6]:
			leitung.portal = true
			leitung.laenge = 3.0
		if l.size() > 12:   # Pakete, die gerade unterwegs waren
			for p: Array in l[12]:
				var paket := Paket.new()
				paket.inhalt = int(p[0])
				paket.von = leitung.a if int(p[1]) == 1 else leitung.b
				paket.nach = leitung.b if int(p[1]) == 1 else leitung.a
				paket.s = p[2]
				leitung.pakete.append(paket)
	netz.fertig = netz.kern.stufe >= Daten.MAX
	if daten.version < 12.0:   # Neue Wahl: Fabriken duerfen einmal neu entscheiden
		for blob: Blob in netz.blobs.values():
			if blob.ist_fabrik():
				blob.spez = 0
	for u in mini(netz.up.size(), daten.get("up", []).size()):
		netz.up[u] = int(daten.up[u])
	if daten.version < 13.0:   # Was schon spezialisiert ist, gilt als erforscht
		for u in range(Daten.U_KAUF, Daten.UPS.size()):
			netz.up[u] = int(netz.blobs.values().any(func(b: Blob) -> bool: return b.spez > 0 and Daten.UPS[u].a.has(b.art)))
	if daten.version < 11.0:
		netz.entfalten()
	if daten.version < 14.0:   # Durchlaessige Fabriken werden erstattet, und was nicht mehr fest verbunden ist, wird eine gut ausgebaute Leitung
		var thema := Daten.DURCHLASS + 3
		for blob: Blob in netz.blobs.values():
			blob.plan = blob.plan.filter(func(i: int) -> bool: return i != thema)
			if blob.projekt.get("i", -1) == thema:
				netz.vorrat = Daten.plus(netz.vorrat, Daten.voll(blob.projekt.preis))
				blob.projekt = {}
		if netz.tech[thema] > 0:
			netz.tech[thema] = 0
			var a := netz.angebot(thema, netz.kern)
			if not a.is_empty():
				netz.vorrat = Daten.plus(netz.vorrat, a.preis)
	if daten.version < 15.0:   # Upgrades werden Anbauten, ohne freies Feld gibt es das Geld zurueck. Feste Verbindungen werden gut ausgebaute Leitungen.
		netz._raster = {}
		for blob: Blob in netz.blobs.values():
			for u in Daten.U_KAUF:
				if blob.up[u] == 0:
					continue
				var felder: Array[Vector2] = netz.anbau_felder(blob, u) if netz.up[u] > 0 and not blob.hoehle else ([] as Array[Vector2])
				if not felder.is_empty():
					netz._ansetzen(blob, u, felder[0])
				else:
					netz.vorrat = Daten.plus(netz.vorrat, netz.up_wert(blob, u))
					blob.up[u] = 0
					while blob.folge.has(u):
						blob.folge.erase(u)
		for leitung in netz.leitungen:
			if not leitung.portal and leitung.k != Daten.L_SCHUB and leitung.laenge < 1.5:
				leitung.stufe = maxi(leitung.stufe, netz.tech[3])
	for i: int in [Daten.WEICHE + 3, Daten.FORSCHER + 3]:
		netz.tech[i] = maxi(1, netz.tech[i])
	if daten.version < 16.0:
		netz._erstatten(daten)
	if daten.version < 17.0:
		netz._vereinheitlichen(weichen)
	netz._raster = {}
	netz.wege()
	if daten.get("ab") is Array:
		var wer: Blob = netz.blobs.get(Vector2(daten.ab[0], daten.ab[1]))
		if wer and wer.art == Daten.BRENNER:
			netz.ab_brenner = wer
			netz.ab_roh.assign(daten.ab[2].map(func(r: float) -> int: return int(r)))
			netz.ab_rest = daten.ab[3]
	return netz
