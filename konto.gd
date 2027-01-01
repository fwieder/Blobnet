extends RefCounted
## Was ueber alle Karten hinweg bleibt. Eine Runde sind alle Karten auf einer Schwierigkeit.
## Die naechste Runde oeffnet sich, wenn alle grossen Karten der vorigen geschafft sind.

const DATEI := "user://konto.json"

var runden: Array[Dictionary] = []   ## je Schwierigkeit: Kartennummer -> {stufe, zeit, fertig}, stufe 0 = noch nie gespielt
var runde := 0
var aktiv := Daten.L_AB


func _init() -> void:
	for r in Daten.SCHWER.size():
		var karten := {}
		for i in liste():
			karten[i] = {"stufe": 0, "zeit": 0.0, "fertig": false}
		runden.append(karten)


## Alle Kartennummern in der Reihenfolge, in der man sie spielt
static func liste() -> Array[int]:
	var alle: Array[int] = []
	alle.assign(range(Daten.L_AB, Daten.L_AB + Daten.LEVEL.size()) + [Daten.W_NR] + range(Daten.KARTEN.size()))
	return alle


func laden() -> void:
	var daten: Variant = null
	if FileAccess.file_exists(DATEI):
		daten = JSON.parse_string(FileAccess.get_file_as_string(DATEI))
	if not daten is Dictionary:
		if FileAccess.file_exists(spielstand(0, 0)):   # aus der Zeit, als es nur eine Karte gab
			aktiv = 0
			runden[0][0].stufe = 1
		return
	if daten.has("karten"):   # Frueher gab es keine Runden.
		for i in mini(Daten.KARTEN.size(), daten.karten.size()):
			_eintragen(0, i, daten.karten[i])
	for r in mini(runden.size(), daten.get("runden", []).size()):
		for i: String in daten.runden[r]:
			_eintragen(r, int(i), daten.runden[r][i])
	runde = clampi(int(daten.get("runde", 0)), 0, runden.size() - 1)
	aktiv = int(daten.aktiv) if Daten.gibt_karte(int(daten.aktiv)) else Daten.L_AB


func _eintragen(r: int, i: int, k: Dictionary) -> void:
	if runden[r].has(i):
		runden[r][i] = {"stufe": int(k.stufe), "zeit": float(k.zeit), "fertig": bool(k.fertig)}


func speichern() -> void:
	var datei := FileAccess.open(DATEI, FileAccess.WRITE)
	if datei:
		datei.store_string(JSON.stringify({"runden": runden, "runde": runde, "aktiv": aktiv}))


static func spielstand(karte: int, r: int) -> String:
	return "user://spielstand%s%s.json" % ["_%d" % karte if karte > 0 else "", "_r%d" % r if r > 0 else ""]


func eintrag(i := aktiv, r := runde) -> Dictionary:
	return runden[0 if i == Daten.W_NR else r][i]   # Die Welt gehoert zu keiner Runde


## Zaehlt nur die Karten, das Tutorial ist freiwillig.
func geschafft(r: int) -> int:
	return range(Daten.KARTEN.size()).filter(func(i: int) -> bool: return runden[r][i].fertig).size()


func runde_frei(r: int) -> bool:
	return r == 0 or geschafft(r - 1) == Daten.KARTEN.size()


## Die Einstiegskarten sind immer offen, jede grosse Karte wird durch die davor frei. Was schon angefangen war, bleibt offen.
func frei(i: int, r := runde) -> bool:
	if not runde_frei(r):
		return false
	return i >= Daten.L_AB or i == 0 or runden[r][i].fertig or runden[r][i].stufe > 0 or runden[r][i - 1].fertig
