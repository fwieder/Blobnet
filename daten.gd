class_name Daten
## Alle Spielwerte an einer Stelle: Hier laesst sich die Balance aendern.
## Listen mit zehn Werten gelten fuer die Stufen 1 bis 10.

enum { KERN, SAMMLER, KNOTEN, LABOR, FABRIK, VERSTAERKER, SPEICHER, WEICHE, PORTAL, PRESSE, TURM, NEBENKERN, GIESSEREI, FRUEHER_RESONATOR,
	FRUEHER_QUELLE, PLASMAFABRIK, GLASFABRIK, NOVAGIESSEREI, OFEN,
	SCHLACKEKNOTEN, UNIVERSITAET, BRENNER, DURCHLASS, FORSCHER }
enum { MOOS, KRISTALL, GLUT, AETHER, HARZ, PLASMA, GLAS, LEGIERUNG, NOVA, SCHLACKE, GRANULAT }

const MAX := 10
const L_MAX := 10
const SICHT := 23.0        ## So weit sieht man ohne Spaehturm
const RADIUS := 40.0       ## Groesse der Karte in Feldern
const ARTEN := 11          ## Anzahl der Rohstoffe und Produkte
const LAGER := 12         ## So viele Pakete warten hoechstens in einem Blob
const EIGEN := 6          ## Davon belegt ein Sammler hoechstens so viele selbst

# [englisch, deutsch]
const ROH: Array[Array] = [["Moss","Moos"],["Crystal","Kristall"],["Ember","Glut"],["Aether","Äther"],["Resin","Harz"],["Plasma","Plasma"],["Glass","Glas"],["Alloy","Legierung"],["Nova","Nova"],["Slag","Schlacke"],["Granulate","Granulat"]]
const FARBEN: Array[Color] = [Color("7ed957"), Color("5cc8ff"), Color("ff8a3d"), Color("c78bff"), Color("ffcf4a"), Color("ff5fd2"), Color("8ff5e0"), Color("c9d1dc"), Color("fff3b0"), Color("a5806c"), Color("ecd2a4")]

## [Rohstoff, Anzahl, kleinster und groesster Abstand zum Kern]. Neue Gruppen nur hinten
## anfuegen, sonst aendern sich gespeicherte Karten.
const VORKOMMEN: Array[Array] = [
	[0, 3, 3.0, 4.0],
	[0, 6, 6.0, 15.0],
	[1, 6, 6.0, 11.0],
	[2, 6, 10.0, 16.0],
	[3, 5, 15.0, 20.0],
	[0, 5, 26.0, 38.0],
	[1, 8, 25.0, 38.0],
	[2, 8, 25.0, 38.0],
	[3, 8, 26.0, 38.0],
]
const RESERVE: Array[float] = [1350.0, 1050.0, 900.0, 750.0]   ## So viele Pakete gibt ein Vorkommen her
const AUSSEN := 10.0        ## Im Nebel liegt so viel mal mehr
const REST := 0.15          ## Anteil des Ertrags, wenn ein Vorkommen leer ist
const REICH := 2.0          ## Ertrag der Vorkommen im Nebel
const BOHREN := 2.0
const BOHR_GLUT := 0.1

const ERTRAG: Array[float] = [1.0, 1.1, 1.2, 1.3, 1.4, 1.5, 1.6, 1.7, 1.8, 2.0]      ## Wert jedes gelieferten Pakets
## Vorraete verbrennen: Ein voller Kern waere in so vielen Sekunden leer, auf Stufe 10 fuenfmal so schnell
const AB_ZEIT := 300.0
const AB_REST: Array[float] = [0.0, 0.5, 0.9]
const KAP: Array[float] = [300.0, 600.0, 1000.0, 1200.0, 1500.0, 1800.0, 2200.0, 2600.0, 3200.0, 4000.0]   ## So viel fasst der Kern allein je Rohstoff
const VOLUMEN: Array[float] = [150.0, 250.0, 400.0, 600.0, 900.0, 1300.0, 1900.0, 2700.0, 3800.0, 5000.0]   ## So viel mehr mit jedem verbundenen Lager
const SAMMELN: Array[float] = [0.7, 1.0, 1.5, 2.1, 3.0, 4.1, 5.5, 7.3, 9.4, 12.5]     ## Pakete pro Sekunde
const UMSCHLAG: Array[float] = [5.0, 8.0, 13.0, 20.0, 30.0, 44.0, 62.0, 86.0, 118.0, 160.0]   ## Durchsatz von Blobs
const L_MENGE: Array[float] = [5.0, 8.0, 13.0, 20.0, 30.0, 44.0, 62.0, 86.0, 118.0, 160.0]
## Alle Leitungen haben dieselbe Stufe, ebenso alle Weichen beim Durchsatz. Beides kommt aus dem Entwicklungszentrum.
## Die Stufe der Leitungen bestimmt auch die Reichweite aller Blobs.
const L_WEITE: Array[float] = [4.0, 5.0, 6.0, 6.0, 7.0, 7.0, 8.0, 8.0, 9.0, 9.0]
const W_MENGE: Array[float] = [7.5, 12.0, 19.5, 30.0, 45.0, 66.0, 93.0, 129.0, 177.0, 240.0]
const V_PORTS: Array[float] = [3.0, 4.0, 5.0]    ## Anschluesse einer Weiche, sie hat nur drei Stufen
const V_PREIS: Array[Array] = [[120.0, 180.0], [600.0, 900.0, 0.0, 0.0, 0.0, 0.0, 150.0]]
const V_FORSCH: Array[Array] = [[150.0, 200.0, 60.0], [900.0, 1200.0, 500.0, 0.0, 0.0, 0.0, 100.0]]
const V_DAUER: Array[float] = [60.0, 200.0]
const V_AB: Array[int] = [1, 3, 6]
const L_FAKTOR := 4.2        ## Preis der Leitungen, mal GRUND
const W_FAKTOR := 2.2        ## Preis des Weichen-Durchsatzes, mal GRUND
const L_TEMPO: Array[float] = [2.0, 2.6, 3.4, 4.4, 6.0, 7.0, 8.0, 9.0, 10.5, 12.0]     ## Felder pro Sekunde

## [Zutat, Zutat, Produkt]. Zutaten haben immer kleinere Nummern als ihr Produkt.
const REZEPTE: Dictionary = {
	FABRIK: [0, 1, 4],
	PLASMAFABRIK: [2, 3, 5],
	GLASFABRIK: [1, 2, 6],
	GIESSEREI: [4, 6, 7],
	NOVAGIESSEREI: [5, 7, 8],
}
## Verbrenner: Waerme (Bonus auf Forschung und Umbau) je Rohstoff, auf Stufe 10 doppelt
const B_WAERME: Array[float] = [0.05, 0.05, 0.05, 0.05, 0.1, 0.1, 0.1, 0.15, 0.25, 0.0, 0.05]
## Kaverne: Schub fuer alle Sammler desselben Rohstoffs
const K_SCHUB := 0.2
const K_MAX := 5
## Schlacke entsteht bei jedem Durchgang. Der Kern nimmt sie nicht.
const S_JE := 2.0           ## in Fabriken
const S_GIESS := 2.0        ## in Giessereien
const S_KERN := 3           ## Ab dieser Kern-Stufe fuellt Granulat Vorkommen auf
const S_VOLL := 30.0        ## Mehr Schlacke nimmt eine Fabrik nicht auf, dann bleibt sie stehen
const E_PLATZ := 50.0      ## So viel jeder Zutat passt in eine Fabrik
const S_VIEL := 3.0         ## so viel mal mehr in Fabriken mit der Spezialisierung "Schlackig"
const S_PLATZ := 80.0       ## So viel Schlacke nimmt eine Aufbereitung auf Vorrat
const S_ERTRAG := 1.0       ## So viel fuellt ein Granulat auf
const O_TEMPO: Array[float] = [1.5, 2.4, 3.6, 5.2, 7.5, 10.0, 13.5, 18.0, 23.0, 30.0]   ## Aufbereitung: Schlacke pro Sekunde
const O_GRANULAT: Array[float] = [2.8, 2.8, 2.8, 2.8, 2.8, 2.85, 2.9, 3.0, 3.1, 3.2]   ## Granulat je Schlacke
const PAKET_BASIS := 20      ## Paket = Rohstoff + 20 * zusaetzliche Menge (von der Presse) ...
const FEST := 1000           ## ... + 1000, wenn es an Fabriken vorbei zum Kern soll
const FABRIK_TEMPO: Array[float] = [0.5, 0.8, 1.2, 1.7, 2.4, 3.3, 4.4, 5.8, 7.5, 10.0]
const GIESSEREI_FAKTOR := 0.6
## Die Kraft eines Verstaerkers reicht fuer V_VOLL Produzenten, mehr teilen sie sich. Zurzeit nicht im Spiel.
const V_VOLL := 2.0
const V_BONUS: Array[float] = [0.25, 0.35, 0.45, 0.55, 0.65, 0.75, 0.85, 1.0, 1.15, 1.3]
const PLATZ: Array[float] = [150.0, 250.0, 400.0, 650.0, 1000.0, 1500.0, 2200.0, 3200.0, 4500.0, 6000.0]
const PAKET: Array[float] = [2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 9.0, 10.0, 12.0]
const T_WEITE: Array[float] = [8.0, 9.5, 11.0, 12.5, 14.0, 15.5, 17.0, 19.0, 21.0, 24.0]
const N_WERT: Array[float] = [0.6, 0.65, 0.7, 0.75, 0.8, 0.85, 0.9, 0.95, 1.0, 1.1]
const E_TEMPO: Array[float] = [1.0, 1.3, 1.6, 2.0, 2.5, 3.0, 3.6, 4.3, 5.0, 6.0]

# Kosten: [Moos, Kristall, Glut, Aether, Harz, Plasma, Glas, Legierung, Nova]
const SAMMLER_PREIS: Array[Array] = [
	[15.0],
	[40.0],
	[50.0, 30.0],
	[0.0, 60.0, 40.0],
]
const BOHRER_PREIS: Array[float] = [250.0, 150.0, 100.0]
## Ausbau-Grundpreis je Stufe, ab der 10. nur fuer Leitungen
const GRUND: Array[float] = [25.0, 70.0, 120.0, 200.0, 480.0, 950.0, 1700.0, 3000.0, 5200.0, 5200.0, 5400.0, 5600.0, 5800.0, 6000.0]
## Verteilt den Grundpreis: [Rohstoff, ab Stufe, bis Stufe, Anteil]. So braucht jedes Bauteil etwas anderes.
const P_LEITUNG := -1
const P_WEICHEN := -5
const P_GRABEN := -7
const P_LAENGE := -6        ## gibt es nicht mehr, nur noch zum Erstatten
const P_SAMMLER := 100       ## plus Rohstoff des Sammlers
const PROFIL: Dictionary = {
	P_LEITUNG: [[0, 1, 9, 0.7], [1, 2, 9, 0.5], [2, 5, 9, 0.3], [6, 5, 9, 0.15], [7, 9, 9, 0.05]],
	P_WEICHEN: [[0, 1, 9, 0.7], [1, 2, 9, 0.6], [2, 4, 9, 0.2], [6, 6, 9, 0.12]],
	P_GRABEN: [[0, 1, 9, 0.8], [1, 1, 9, 0.5], [2, 3, 9, 0.4], [3, 5, 9, 0.25], [6, 6, 9, 0.12]],
	P_LAENGE: [[1, 1, 9, 0.8], [2, 2, 9, 0.5], [3, 3, 9, 0.4]],
	KNOTEN: [[0, 1, 9, 0.7], [1, 2, 9, 0.4], [6, 6, 9, 0.15]],
	SAMMLER: [[0, 1, 9, 0.5], [1, 2, 9, 0.5], [2, 3, 9, 0.4], [3, 5, 9, 0.25]],
	P_SAMMLER + 0: [[0, 1, 2, 0.7], [1, 2, 9, 0.7], [6, 6, 9, 0.1]],
	P_SAMMLER + 1: [[0, 1, 3, 0.7], [2, 3, 9, 0.7], [4, 6, 9, 0.15]],
	P_SAMMLER + 2: [[1, 1, 9, 0.8], [3, 4, 9, 0.4], [4, 6, 9, 0.15]],
	P_SAMMLER + 3: [[2, 1, 9, 0.7], [1, 1, 9, 0.3], [6, 5, 9, 0.25], [5, 8, 9, 0.08]],
	LABOR: [[0, 1, 2, 0.8], [1, 1, 9, 0.4], [3, 3, 9, 0.5], [6, 5, 9, 0.2], [5, 7, 9, 0.1]],
	FORSCHER: [[0, 1, 9, 0.6], [1, 1, 9, 0.5], [2, 2, 9, 0.3], [4, 2, 9, 0.2], [6, 4, 9, 0.2]],
	SPEICHER: [[0, 1, 9, 0.9], [1, 1, 9, 0.3], [4, 4, 9, 0.2]],
	WEICHE: [[1, 1, 9, 0.6], [0, 1, 4, 0.4], [6, 4, 9, 0.25], [7, 8, 9, 0.08]],
	PRESSE: [[2, 1, 9, 0.7], [1, 1, 9, 0.4], [7, 5, 9, 0.15]],
	PORTAL: [[3, 1, 9, 0.8], [5, 2, 9, 0.2], [6, 3, 9, 0.3], [8, 8, 9, 0.05]],
	TURM: [[1, 1, 9, 0.5], [6, 2, 9, 0.35], [3, 3, 9, 0.5]],
	NEBENKERN: [[0, 1, 9, 0.7], [1, 1, 9, 0.6], [2, 1, 9, 0.5], [3, 1, 9, 0.4], [7, 1, 9, 0.08], [8, 7, 9, 0.03]],
	VERSTAERKER: [[1, 1, 9, 0.7], [3, 2, 9, 0.5], [5, 5, 9, 0.2], [8, 9, 9, 0.04]],
	OFEN: [[0, 1, 9, 0.6], [2, 1, 9, 0.4], [4, 4, 9, 0.2]],
	BRENNER: [[0, 1, 9, 0.7], [1, 1, 9, 0.3], [2, 4, 9, 0.2]],
	SCHLACKEKNOTEN: [[0, 1, 9, 0.7], [1, 2, 9, 0.4], [6, 6, 9, 0.15]],
	FABRIK: [[0, 1, 9, 0.9], [2, 2, 9, 0.5], [6, 5, 9, 0.2]],
	GLASFABRIK: [[1, 1, 9, 0.8], [2, 1, 9, 0.5], [4, 4, 9, 0.25]],
	PLASMAFABRIK: [[2, 1, 9, 0.8], [3, 1, 9, 0.5], [6, 4, 9, 0.25], [7, 8, 9, 0.08]],
	GIESSEREI: [[1, 1, 9, 0.5], [4, 1, 9, 0.35], [6, 1, 9, 0.35], [5, 6, 9, 0.15]],
	NOVAGIESSEREI: [[3, 1, 9, 0.7], [5, 1, 9, 0.3], [7, 1, 9, 0.25], [8, 8, 9, 0.04]],
}
const A_FAKTOR: Array[float] = [0.0, 1.0, 0.6, 1.5, 2.0, 1.5, 0.8, 0.8, 2.0, 1.2, 1.5, 4.0, 2.5, 1.5, 3.0, 2.0, 2.0, 2.5, 1.2, 0.6, 0.0, 1.0, 0.0, 1.5]   ## Faktor auf GRUND je Art
const KERN_AUSBAU: Array[Array] = [
	[220.0, 70.0],
	[550.0, 320.0, 110.0],
	[1000.0, 700.0, 400.0, 0.0, 80.0],
	[2000.0, 1500.0, 900.0, 300.0, 200.0, 0.0, 100.0],
	[3500.0, 2800.0, 1900.0, 900.0, 450.0, 120.0, 300.0],
	[6000.0, 5000.0, 3600.0, 2000.0, 900.0, 300.0, 700.0, 150.0],
	[8000.0, 6500.0, 5000.0, 3000.0, 1400.0, 550.0, 1100.0, 400.0],
	[13000.0, 11000.0, 8500.0, 5500.0, 2500.0, 1200.0, 2000.0, 900.0, 200.0],
	[20000.0, 17000.0, 13500.0, 9000.0, 4000.0, 2200.0, 3300.0, 1800.0, 700.0],
]
const BAU_DAUER: Array[float] = [3.0, 5.0, 8.0, 12.0, 16.0, 20.0, 25.0, 30.0, 40.0]   ## Sekunden Umbau je Blob


## Anschluesse von Weiche und Kern. Alle anderen Blobs haben 2, Fabriken mehr durch Entwicklung.
const W_PORTS: Array[float] = [3.0, 3.0, 3.0, 4.0, 4.0, 4.0, 4.0, 5.0, 5.0, 5.0]
const K_PORTS: Array[float] = [4.0, 4.0, 4.0, 5.0, 5.0, 5.0, 5.0, 6.0, 6.0, 6.0]
const PORTS := 2
const BELIEBIG := 999       ## so viele Rohre passen an einen Sammler

# Entwicklung. Die Bereiche 0 und 4 sind unbenutzt; ab 7 folgt je Gebaeude ein eigener
# Bereich (Art + 3). Stufe 0 = noch nicht erforscht.
const BEREICHE: Array[Array] = [["Core","Kern"],["Collectors","Sammler"],["Switch throughput","Weichen-Durchsatz"],["Lines","Leitungen"],["",""],["Digging","Graben"],["Factory connections","Fabrik-Anschlüsse"]]
const BEREICHE_ANZAHL := 27
const GRABEN := 5          ## nur in der Welt
const LAENGE := 5          ## bis Version 16 lag hier die Leitungslaenge
const FABRIK_PORTS := 6
const ERSTES_GEBAEUDE := 7
## Reihenfolge im Entwicklungszentrum
const FORSCHUNG: Array[int] = [1, GRABEN, 3, 2, FORSCHER + 3, BRENNER + 3, WEICHE + 3, FABRIK + 3, OFEN + 3, TURM + 3,
	GLASFABRIK + 3, PRESSE + 3, PLASMAFABRIK + 3, GIESSEREI + 3,
	NOVAGIESSEREI + 3]
const E_FAKTOR: Array[float] = [0.0, 1.0, 0.6, 0.6, 0.0, 1.0, 1.0]   ## Faktor auf GRUND
const E_FAKTOR_GEBAEUDE := 0.5
const E_DAUER: Array[float] = [20.0, 40.0, 70.0, 110.0, 160.0, 220.0, 300.0, 390.0, 500.0, 560.0, 620.0, 680.0, 740.0, 800.0]
const E_DAUER_GEBAEUDE := 0.7
## Reiter in Bauauswahl und Entwicklungszentrum: arten = Gebaeude, dazu = weitere Forschung
const GRUPPEN: Array[Dictionary] = [
	{"name": ["Network","Netz"], "arten": [KNOTEN, WEICHE, PRESSE], "dazu": [3, 2]},
	{"name": ["Base","Basis"], "arten": [LABOR, FORSCHER, BRENNER], "dazu": []},
	{"name": ["Resources","Rohstoffe"], "arten": [TURM], "dazu": [GRABEN, 1]},
	{"name": ["Factories","Fabriken"], "arten": [FABRIK, GLASFABRIK, PLASMAFABRIK, GIESSEREI, NOVAGIESSEREI, OFEN, SCHLACKEKNOTEN], "dazu": []},
]
const U_FAKTOR := 1.1                                                ## Erforschen: Faktor auf den Preis
const U_DAUER: Array[float] = [0.0, 20.0, 35.0, 60.0, 90.0, 150.0, 240.0, 300.0]   ## nach noetiger Kern-Stufe
## Mehr Anschluesse fuer Fabriken: teuer und erst ab hoeheren Kern-Stufen
const P_PREIS: Array[Array] = [
	[300.0, 200.0, 80.0],
	[900.0, 700.0, 400.0, 150.0, 40.0],
	[2200.0, 1900.0, 1300.0, 800.0, 200.0],
]
const P_DAUER: Array[float] = [90.0, 180.0, 320.0]
const P_KERN: Array[int] = [3, 5, 7]

const SCHWER: Array[Dictionary] = [
	{"name": ["Normal","Normal"], "info": ["Large deposits, cheaper core","Große Vorkommen, günstigerer Kern"], "reserve": 1.7, "kosten": 0.7},
	{"name": ["Hard","Schwer"], "info": ["Deposits run dry in time, you have to expand","Vorkommen werden mit der Zeit leer, du musst dich ausbreiten"], "reserve": 1.0, "kosten": 1.0},
	{"name": ["Brutal","Brutal"], "info": ["Small deposits, more expensive core","Kleine Vorkommen, teurerer Kern"], "reserve": 0.6, "kosten": 1.25},
]

## Karten: jede wird frei, wenn die davor geschafft ist (Kern auf Stufe 10). fels, weit, reserve = Faktoren,
## wenig = Rohstoff, von dem es nahe am Kern kaum etwas gibt
const KARTEN: Array[Dictionary] = [
	{"name": ["Home", "Heimat"], "info": ["Everything you need is close by", "Alles Nötige liegt in der Nähe"], "kosten": 1.0, "fels": 1.0, "weit": 1.0, "sicht": 23.0, "reserve": 1.0, "wenig": -1},
	{"name": ["Quarry", "Steinbruch"], "info": ["Much more rock, so lines have to wind around it", "Viel mehr Fels, Leitungen müssen sich hindurchwinden"], "kosten": 1.1, "fels": 2.6, "weit": 1.0, "sicht": 23.0, "reserve": 1.0, "wenig": -1},
	{"name": ["Dry crystal", "Kristallnot"], "info": ["Hardly any crystal near the core. Make every deposit last", "Kaum Kristall in Kernnähe. Mach etwas aus jedem Vorkommen"], "kosten": 1.15, "fels": 1.0, "weit": 1.0, "sicht": 23.0, "reserve": 1.0, "wenig": 1},
	{"name": ["Far country", "Weites Land"], "info": ["Deposits lie much further apart", "Die Vorkommen liegen viel weiter auseinander"], "kosten": 1.2, "fels": 1.0, "weit": 1.35, "sicht": 23.0, "reserve": 1.0, "wenig": -1},
	{"name": ["Sea of fog", "Nebelmeer"], "info": ["You only see your surroundings. Watchtowers show the way", "Du siehst nur deine Umgebung. Spähtürme zeigen den Weg"], "kosten": 1.25, "fels": 1.0, "weit": 1.0, "sicht": 13.0, "reserve": 1.0, "wenig": -1},
	{"name": ["Thin veins", "Dünne Adern"], "info": ["Deposits hold less than half. Without loops you run dry", "Vorkommen enthalten nicht einmal die Hälfte. Ohne Kreisläufe geht dir alles aus"], "kosten": 1.3, "fels": 1.0, "weit": 1.0, "sicht": 23.0, "reserve": 0.45, "wenig": -1},
	{"name": ["Everything at once", "Alles auf einmal"], "info": ["Rock, long ways, fog and thin veins", "Fels, weite Wege, Nebel und dünne Adern"], "kosten": 1.5, "fels": 1.8, "weit": 1.2, "sicht": 16.0, "reserve": 0.6, "wenig": -1},
]
## Die Welt, Nummer W_NR: eine Zusatzkarte ohne Schwierigkeit. Alles ist Fels, man graebt sich vom Kern aus frei.
const W_NR := 200
const WELT: Dictionary = {"name": ["The world", "Die Welt"], "info": ["Solid rock in every direction. Dig your way out", "Fels in allen Richtungen. Grab dich frei"], "welt": true, "kosten": 1.0, "fels": 1.0, "weit": 1.0, "sicht": 2.6, "reserve": 1.0, "wenig": -1}
## Vorkommen der Welt: [Rohstoff, Anzahl, von, bis]. Ab W_REICH sind sie ergiebig.
const W_VORK: Array[Array] = [[0, 2, 3.0, 3.3], [0, 2, 5.0, 7.0], [1, 2, 4.6, 6.4], [2, 3, 8.5, 12.5], [0, 4, 8.0, 15.0], [1, 4, 9.0, 16.0], [3, 4, 14.0, 19.0],
	[2, 4, 15.0, 22.0], [0, 5, 17.0, 27.0], [1, 5, 17.0, 27.0], [3, 4, 20.0, 28.0], [0, 5, 28.0, 37.0], [1, 6, 28.0, 37.0], [2, 6, 28.0, 37.0], [3, 6, 29.0, 37.0]]
const W_REICH := 27.0
const ZEIT := 2.0         ## Faktor auf alle Zeiten und Produktionen der Welt
## Gestein von innen nach aussen: noetige Grabstufe, Preis, Sekunden, Farben
const GESTEIN: Array[Dictionary] = [
	{"name": ["Loose rock", "Lockeres Gestein"], "ab": 1, "preis": [8.0], "dauer": 6.0, "farben": [Color("4a4339"), Color("6b6152")]},
	{"name": ["Stone", "Stein"], "ab": 2, "preis": [25.0, 15.0], "dauer": 20.0, "farben": [Color("36434f"), Color("566a7b")]},
	{"name": ["Granite", "Granit"], "ab": 4, "preis": [70.0, 60.0, 30.0], "dauer": 60.0, "farben": [Color("4b3a42"), Color("7a5f69")]},
	{"name": ["Basalt", "Basalt"], "ab": 6, "preis": [180.0, 160.0, 90.0, 50.0], "dauer": 180.0, "farben": [Color("232a3f"), Color("414d72")]},
	{"name": ["Obsidian", "Obsidian"], "ab": 8, "preis": [450.0, 420.0, 260.0, 150.0, 25.0], "dauer": 480.0, "farben": [Color("1b1428"), Color("55407f")]},
]
const G_GRENZE: Array[float] = [9.0, 16.0, 23.0, 31.0]   ## ab dieser Entfernung das naechste Gestein
const G_TEMPO := 1.35     ## so viel schneller je Grabstufe
const G_BILLIG := 0.93    ## und so viel billiger
const G_FAKTOR := 3.0     ## Faktor auf den Preis der Grabstufen

## Das Tutorial, Nummer L_AB: fest angelegt, mit eigenen Zielen
## hat = Rohstoffe, die es gibt; erlaubt = baubare Teile; forsch = Forschungsbereiche; preise = Kern-Stufen; sauber = Fabriken machen keine Schlacke
## aufgaben: art und Werte siehe Netz.lern_wert, t = Ziel, x = Tipp, zug = zeigt das Ziehen von Feld zu Feld, ort = Feld, das leuchtet, ziel = Bauteil, das leuchtet
const L_AB := 100
const L_AUSBAU := 0.6     ## Dort sind Ausbauten billiger ...
const L_FORSCH := 0.5     ## ... und Forschung billiger und schneller, damit sie sich noch lohnt
const L_RESERVE: Array[float] = [1.0, 0.75, 0.55]   ## je Schwierigkeit
const L_KOSTEN: Array[float] = [1.0, 1.2, 1.35]
const LEVEL: Array[Dictionary] = [
	{"name": ["Tutorial", "Tutorial"], "info": ["The basics in about ten minutes", "Die Grundlagen in etwa zehn Minuten"], "hat": [0, 1, 4], "sicht": 11, "kern": 1, "vorrat": [90], "tech": {}, "erlaubt": [2, 3, 23, 7, 4, 18, 19, 21], "forsch": [1, 3, 2, 10, 7, 21, 24], "preise": {1: [80], 2: [180, 90], 3: [300, 220, 0, 0, 50]}, "sauber": 0, "vork": [[3, -2, 0, 300], [-3, -2, 0, 2500], [-3, 2, 0, 2500], [1, 3, 0, 2500], [5, 2, 0, 2500], [7, -2, 1, 2500], [3, -6, 1, 2500], [-7, 0, 1, 2500], [-7, -4, 0, 2500], [-2, 6, 1, 2500]], "felsen": [[5, -5], [6, -5], [8, 1], [8, 2], [-5, 4], [-6, 4], [4, 6], [5, 6], [-1, -5], [-2, -5]], "kosten": 1, "fels": 0, "weit": 1, "reserve": 1, "wenig": -1, "aufgaben": [
		{"art": "sammler", "r": 0, "n": 1, "zug": [0, 0, 3, -2], "t": ["Connect the core to moss", "Verbinde den Kern mit Moos"], "x": ["Drag from the yellow core to a green deposit.", "Zieh vom gelben Kern auf ein grünes Vorkommen."]},
		{"art": "kern", "n": 2, "ort": [0, 0], "t": ["Core level 2", "Kern auf Stufe 2"], "x": ["Click the core and choose “Upgrade” once you have enough moss. More collectors bring it in faster.", "Klick den Kern an und wähle „Ausbauen“, sobald das Moos reicht. Mit mehr Sammlern geht es schneller."]},
		{"art": "sammler", "r": 0, "n": 5, "t": ["Dig at five moss deposits", "Grab an fünf Moos-Vorkommen"], "x": ["The core has 4 connections, a collector only 1. Just drag on from a collector or from the full core to the next deposit: a switch appears in the line by itself.", "Der Kern hat 4 Anschlüsse, ein Sammler nur einen. Zieh einfach von einem Sammler oder vom vollen Kern weiter zum nächsten Vorkommen: In der Leitung entsteht von selbst eine Weiche."]},
		{"art": "sammler", "r": 1, "n": 2, "t": ["Bring in crystal from two deposits", "Hol Kristall von zwei Vorkommen"], "x": ["Drag further than a line reaches, and nodes in between build themselves. Lines must not cross.", "Zieh weiter, als eine Leitung reicht, dann entstehen Knoten dazwischen von selbst. Leitungen dürfen sich nicht kreuzen."]},
		{"art": "tech", "i": 1, "n": 2, "ziel": 3, "t": ["Research collectors level 2", "Erforsche Sammler Stufe 2"], "x": ["Drag to an empty cell and build a research center. Click it to choose what to research. After that, click your collectors and upgrade them.", "Zieh auf ein leeres Feld und bau ein Forschungszentrum. Klick es an, um auszuwählen, was erforscht wird. Danach tippst du deine Sammler an und baust sie aus."]},
		{"art": "tech", "i": 3, "n": 2, "ziel": 23, "t": ["Develop lines level 2", "Entwickle Leitungen Stufe 2"], "x": ["Build a green development center and develop “Lines” there. That makes every line stronger, faster and longer at once.", "Bau ein grünes Entwicklungszentrum und entwickle dort „Leitungen“. Das macht alle Leitungen auf einmal stärker, schneller und länger."]},
		{"art": "kern", "n": 3, "ort": [0, 0], "t": ["Core level 3", "Kern auf Stufe 3"], "x": ["Red means bottleneck: more arrives than can pass on. For a red switch, develop “Switch throughput”. For a red line, develop “Lines” or lay a second one.", "Rot heißt Engpass: Es kommt mehr an, als weiter kann. Ist eine Weiche rot, entwickle „Weichen-Durchsatz“. Ist eine Leitung rot, entwickle „Leitungen“ oder leg eine zweite."]},
		{"art": "vorrat", "r": 4, "n": 15, "t": ["Collect 15 resin", "Sammle 15 Harz"], "x": ["Research the resin factory. It has one way in and one way out: join moss and crystal with a switch, lead one line into the factory and one from it to the core.", "Erforsche die Harzfabrik. Sie hat einen Eingang und einen Ausgang: Führ Moos und Kristall mit einer Weiche zusammen, dann eine Leitung in die Fabrik und eine von ihr zum Kern."]},
		{"art": "schlacke", "n": 1, "t": ["Get rid of the slag", "Werde die Schlacke los"], "x": ["Factories make slag, and full of it they stop. Research the slag works, then drag from the factory to an empty cell and build it there. The brown pipe has its own connection.", "Fabriken machen Schlacke, und voll davon bleiben sie stehen. Erforsche die Aufbereitung, zieh dann von der Fabrik auf ein leeres Feld und bau sie dort. Das braune Rohr hat einen eigenen Anschluss."]},
		{"art": "durch", "n": 1, "t": ["Lead a line on through a cavern", "Führ eine Leitung durch eine Kaverne weiter"], "x": ["An empty deposit becomes a cavern: it gives the core room, gets a second connection and passes on any amount. The small moss deposit in the northeast runs dry first. Drag on from there.", "Ein leeres Vorkommen wird zur Kaverne: Sie gibt dem Kern Platz, bekommt einen zweiten Anschluss und leitet unbegrenzt weiter. Das kleine Moos-Vorkommen im Nordosten ist zuerst leer. Zieh von dort weiter."]},
		{"art": "kern", "n": 4, "ort": [0, 0], "t": ["Core level 4", "Kern auf Stufe 4"], "x": ["Everything you need for the big maps you know now. There, the goal is core level 10.", "Alles, was du für die großen Karten brauchst, kennst du jetzt. Dort ist Kern-Stufe 10 das Ziel."]},
	]},
]
const F_MEHR := 1.2      ## Jede weitere Stufe kostet mindestens so viel mal mehr, gerechnet ab dem Freischalten
const F_MEHR_TEUER := 1.08   ## dasselbe fuer Gebaeude ab Kern-Stufe 5, die schon beim Freischalten sehr teuer sind
const F_BAU := 1.8       ## Forschung kostet etwa das Doppelte von frueher

## Spezialisierung ab Stufe 5: [Name en, Name de, Wirkung en, Wirkung de]
const SPEZ_AB := 5
const FABRIK_SPEZ: Array = [["Assembly line","Fließband","60% faster","60 % schneller"],
	["Efficient","Effizient","50% more product from the same input","50 % mehr Produkt aus gleich viel Zutat"]]
const SPEZ: Dictionary = {
	KERN: [["Big store","Großes Lager","Core and caverns hold 50% more","Kern und Kavernen fassen 50 % mehr"],
		["Refinery","Veredler","+25% value per delivery","+25 % Wert je Lieferung"]],
	LABOR: [["Thrifty","Sparfuchs","Projects cost 30% less","Projekte kosten 30 % weniger"],
		["Hasty","Eilig","50% faster projects","50 % schnellere Projekte"]],
	FORSCHER: [["Thrifty","Sparfuchs","Projects cost 30% less","Projekte kosten 30 % weniger"],
		["Hasty","Eilig","50% faster projects","50 % schnellere Projekte"]],
	FABRIK: FABRIK_SPEZ, PLASMAFABRIK: FABRIK_SPEZ, GLASFABRIK: FABRIK_SPEZ, GIESSEREI: FABRIK_SPEZ, NOVAGIESSEREI: FABRIK_SPEZ,
	BRENNER: [["Draft","Sog","Burns 2× as fast. Deposits that feed it empty twice as fast, even through nodes and switches","Verbrennt doppelt so schnell. Vorkommen, die ihn versorgen, leeren sich doppelt so schnell, auch über Knoten und Weichen"],
		["Cosy","Behaglich","Gives 2× as much warmth","Gibt doppelt so viel Wärme"]],
	OFEN: [["Swift","Flink","60% faster","60 % schneller"],
		["Thorough","Gründlich","25% more granulate from the same slag","25 % mehr Granulat aus gleich viel Schlacke"]],
	VERSTAERKER: [["Strong","Stark","Bonus ×1.5","Bonus ×1,5"],
		["Long arm","Weitreicher","+4 cells range","+4 Felder Reichweite"]],
	SPEICHER: [["Huge","Riesig","Adds 2× as much room to the core","Bringt dem Kern doppelt so viel Platz"],
		["Express","Express","Passes on 2× as fast","Leitet doppelt so schnell weiter"]],
	PORTAL: [["Waiting hall","Wartehalle","Holds 10× as many waiting packets","Fasst 10-mal so viele wartende Pakete"],
		["Express","Express","Link two levels faster","Verbindung zwei Stufen schneller"]],
	TURM: [["Far sight","Weitblick","+6 cells sight","+6 Felder Sicht"],
		["Surveyor","Landvermesser","Deposits within 6 cells last 1.5× as long","Vorkommen im Umkreis von 6 Feldern halten 1,5-mal so lange"]],
}

## Upgrades aus dem Forschungszentrum. Die ersten U_KAUF kauft man fuer einzelne Blobs, die uebrigen erlauben Spezialisierungen.
## a = Blobarten, g = Reiter, ab = noetige Kern-Stufe je Level, je = Wirkung je Level (ein: % = Prozent, f = Felder, v = Prozent je weiterem Rohstoff)
## Zeichen der Anbauten: Farbe und Linienzuege in einem Feld von -1 bis 1
const ANBAU: Array[Array] = [
	[Color("5cc8ff"), [[Vector2(-0.6, -0.5), Vector2(-0.1, 0), Vector2(-0.6, 0.5)], [Vector2(0.1, -0.5), Vector2(0.6, 0), Vector2(0.1, 0.5)]]],
	[Color("4fd6c2"), [[Vector2(-0.7, 0), Vector2(0.7, 0)], [Vector2(-0.35, -0.35), Vector2(-0.7, 0), Vector2(-0.35, 0.35)], [Vector2(0.35, -0.35), Vector2(0.7, 0), Vector2(0.35, 0.35)]]],
	[Color("dfe6ee"), [[Vector2(-0.7, 0), Vector2(0.7, 0)]]],
	[Color("8ee06a"), [[Vector2(0, -0.7), Vector2(0, 0.6)], [Vector2(-0.45, 0.15), Vector2(0, 0.6), Vector2(0.45, 0.15)]]],
	[Color("5cc8ff"), [[Vector2(-0.35, -0.55), Vector2(0.25, 0), Vector2(-0.35, 0.55)]]],
	[Color("ffb04d"), [[Vector2(0.2, -0.75), Vector2(-0.35, 0.1), Vector2(0.3, 0.05), Vector2(-0.2, 0.75)]]],
	[Color("ffd65c"), [[Vector2(-0.6, 0), Vector2(0.6, 0)], [Vector2(0, -0.6), Vector2(0, 0.6)]]],
	[Color("c9895a"), [[Vector2(0, -0.7), Vector2(0.5, 0.2), Vector2(0.25, 0.6), Vector2(-0.25, 0.6), Vector2(-0.5, 0.2), Vector2(0, -0.7)]]],
	[Color("b48cff"), [[Vector2(-0.6, -0.6), Vector2(0.6, 0.6)], [Vector2(-0.6, 0.6), Vector2(0.6, -0.6)]]],
]
const FOLGE_MAX := 10          ## So viel passt in eine Warteschlange
const U0 := 100                 ## Forschungsnummern: ab hier folgen die UPS
const U_KAUF := 9
const U_MEHR := 1.9             ## Kaufpreis je Level
const UF_FAKTOR := 3.0          ## Forschungspreis: Vielfaches des Kaufpreises
const UF_MEHR := 1.8
const UF_DAUER: Array[float] = [40.0, 80.0, 130.0, 190.0, 260.0]
const U_FRISCH := 20.0          ## So lange zaehlt ein Rohstoff als gerade hindurchgelaufen
## Upgrades mit leerem a gibt es nicht mehr, ihre Plaetze bleiben fuer alte Spielstaende.
const UPS: Array[Dictionary] = [
	{"n": 5, "a": [], "g": 0, "ab": [3, 4, 5, 6, 7], "preis": [60, 40, 0, 0, 5], "je": 40, "ein": "%", "name": ["Throughput", "Durchsatz"], "info": ["Switches, presses and slag works pass on 40% more per level", "Weichen, Pressen und Aufbereitungen leiten je Level 40 % mehr weiter"]},
	{"n": 3, "a": [], "g": 0, "ab": [3, 5, 7], "preis": [50, 80, 0, 0, 0, 0, 10], "je": 2, "ein": "f", "name": ["Range", "Reichweite"], "info": ["Lines of this building reach 2 cells further per level", "Leitungen dieses Gebäudes reichen je Level 2 Felder weiter"]},
	{"n": 1, "a": [], "g": 0, "ab": [4], "preis": [100, 100, 60, 0, 15, 0, 10], "je": 100, "ein": "%", "name": ["Pure line", "Reine Linie"], "info": ["Passes on twice as fast as long as only one kind of resource runs through", "Leitet doppelt so schnell, solange nur ein einziger Rohstoff hindurchläuft"]},
	{"n": 5, "a": [1], "g": 2, "ab": [3, 4, 5, 6, 7], "preis": [50, 50, 30, 0, 6], "je": 25, "ein": "%", "name": ["Digging speed", "Fördertempo"], "info": ["Collectors dig 25% faster per level", "Sammler fördern je Level 25 % schneller"]},
	{"n": 5, "a": [], "g": 2, "ab": [3, 4, 5, 6, 7], "preis": [50, 30, 0, 0, 4], "je": 40, "ein": "%", "name": ["Passing on", "Durchlass"], "info": ["Collectors pass on 40% more per level, good for long chains", "Sammler leiten je Level 40 % mehr weiter, gut für lange Ketten"]},
	{"n": 5, "a": [4, 16, 15, 12, 17], "g": 3, "ab": [3, 4, 5, 6, 7], "preis": [150, 120, 80, 0, 10, 0, 10], "je": 25, "ein": "%", "name": ["Working speed", "Arbeitstempo"], "info": ["Factories work 25% faster per level and need more ingredients for it", "Fabriken arbeiten je Level 25 % schneller und brauchen dafür mehr Zutaten"]},
	{"n": 3, "a": [4, 16, 15, 12, 17], "g": 3, "ab": [4, 6, 8], "preis": [200, 200, 100, 60, 20, 0, 20], "je": 20, "ein": "%", "name": ["Yield", "Ausbeute"], "info": ["20% more product per level from the same ingredients", "Je Level 20 % mehr Produkt aus gleich viel Zutat"]},
	{"n": 3, "a": [4, 16, 15, 12, 17], "g": 3, "ab": [3, 5, 7], "preis": [150, 100, 100, 0, 10], "je": 50, "ein": "%", "name": ["More slag", "Mehr Schlacke"], "info": ["Factories make 50% more slag per level, so more granulate for your loops", "Fabriken machen je Level 50 % mehr Schlacke, also mehr Granulat für deine Kreisläufe"]},
	{"n": 1, "a": [], "g": 0, "ab": [5], "preis": [200, 200, 100, 50, 30, 0, 30], "je": 20, "ein": "v", "name": ["Hub", "Knotenpunkt"], "info": ["A switch passes on 20% more for every further kind of resource that runs through", "Eine Weiche leitet für jeden weiteren Rohstoff, der hindurchläuft, 20 % mehr weiter"]},
	{"n": 1, "a": [], "g": 0, "ab": [5], "preis": [200, 170, 100, 0, 20, 0, 20], "je": 0, "ein": "s", "name": ["Specialised nodes", "Spezialisierte Knoten"], "info": ["From level 5 you can choose a specialisation for each of them", "Ab Stufe 5 kannst du für jeden davon eine Spezialisierung wählen"]},
	{"n": 1, "a": [], "g": 0, "ab": [5], "preis": [200, 170, 100, 0, 20, 0, 20], "je": 0, "ein": "s", "name": ["Specialised switches and presses", "Spezialisierte Weichen und Pressen"], "info": ["From level 5 you can choose a specialisation for each of them", "Ab Stufe 5 kannst du für jeden davon eine Spezialisierung wählen"]},
	{"n": 1, "a": [4, 16, 15, 12, 17], "g": 3, "ab": [5], "preis": [200, 170, 100, 0, 20, 0, 20], "je": 0, "ein": "s", "name": ["Specialised factories", "Spezialisierte Fabriken"], "info": ["From level 5 you can choose a specialisation for each of them", "Ab Stufe 5 kannst du für jeden davon eine Spezialisierung wählen"]},
	{"n": 1, "a": [18], "g": 3, "ab": [5], "preis": [200, 170, 100, 0, 20, 0, 20], "je": 0, "ein": "s", "name": ["Specialised slag works", "Spezialisierte Aufbereitungen"], "info": ["From level 5 you can choose a specialisation for each of them", "Ab Stufe 5 kannst du für jeden davon eine Spezialisierung wählen"]},
	{"n": 1, "a": [10], "g": 2, "ab": [5], "preis": [200, 170, 100, 0, 20, 0, 20], "je": 0, "ein": "s", "name": ["Specialised watchtowers", "Spezialisierte Spähtürme"], "info": ["From level 5 you can choose a specialisation for each of them", "Ab Stufe 5 kannst du für jeden davon eine Spezialisierung wählen"]},
	{"n": 1, "a": [21], "g": 1, "ab": [5], "preis": [200, 170, 100, 0, 20, 0, 20], "je": 0, "ein": "s", "name": ["Specialised burners", "Spezialisierte Verbrenner"], "info": ["From level 5 you can choose a specialisation for each of them", "Ab Stufe 5 kannst du für jeden davon eine Spezialisierung wählen"]},
	{"n": 1, "a": [3, 23], "g": 1, "ab": [5], "preis": [200, 170, 100, 0, 20, 0, 20], "je": 0, "ein": "s", "name": ["Specialised centers", "Spezialisierte Zentren"], "info": ["From level 5 you can choose a specialisation for each of them", "Ab Stufe 5 kannst du für jeden davon eine Spezialisierung wählen"]},
]

## Bauauswahl. "ab" = noetige Kern-Stufe
const BAU: Dictionary = {
	FORSCHER: {"ab": 1, "preis": [80.0, 40.0], "farbe": Color("b8e05a"),
		"name": ["Development center","Entwicklungszentrum"],
		"info": ["Makes all lines and switches stronger, and develops add-ons and specialisations","Macht alle Leitungen und Weichen stärker und entwickelt Anbauten und Spezialisierungen"]},
	KNOTEN: {"ab": 1, "preis": [10.0], "farbe": Color("a9b8c6"),
		"name": ["Node","Knoten"],
		"info": ["Passes packets on and extends your range","Leitet weiter und vergrößert deine Reichweite"]},
	LABOR: {"ab": 1, "preis": [], "farbe": Color("ff9ccb"),
		"name": ["Research center","Forschungszentrum"],
		"info": ["Researches new buildings and levels","Erforscht neue Gebäude und Stufen"]},
	FABRIK: {"ab": 2, "preis": [150.0, 80.0], "farbe": Color("82d08f"),
		"name": ["Resin factory","Harzfabrik"],
		"info": ["Draws in moss and crystal and makes resin. Lets nothing else through","Zieht Moos und Kristall an und macht daraus Harz. Lässt nichts anderes durch"]},
	GLASFABRIK: {"ab": 3, "preis": [200.0, 150.0, 60.0], "farbe": Color("6be4cc"),
		"name": ["Glass factory","Glasfabrik"],
		"info": ["Draws in crystal and ember and makes glass. Lets nothing else through","Zieht Kristall und Glut an und macht daraus Glas. Lässt nichts anderes durch"]},
	PLASMAFABRIK: {"ab": 4, "preis": [300.0, 250.0, 180.0, 90.0], "farbe": Color("959dc2"),
		"name": ["Plasma factory","Plasmafabrik"],
		"info": ["Draws in ember and aether and makes plasma. Lets nothing else through","Zieht Glut und Äther an und macht daraus Plasma. Lässt nichts anderes durch"]},
	VERSTAERKER: {"ab": 2, "preis": [120.0, 60.0], "farbe": Color("d4f06a"),
		"name": ["Booster","Verstärker"],
		"info": ["Drives producers through booster lines: its power is enough for two, more of them share it.","Treibt Produzenten über Schubleitungen an: Seine Kraft reicht für zwei, mehr müssen sie sich teilen."]},
	SPEICHER: {"ab": 1, "preis": [60.0, 20.0], "farbe": Color("cda47c"),
		"name": ["Storage","Lager"],
		"info": ["Raises how much the core can hold of everything. Also buffers packets during jams. Each further one costs more","Der Kern fasst von allem mehr. Puffert außerdem Pakete bei Stau. Jedes weitere kostet mehr"]},
	WEICHE: {"ab": 1, "preis": [35.0], "farbe": Color("8fa6ff"),
		"name": ["Switch","Weiche"],
		"info": ["Branches your network: 3 connections at first, up to 5 at higher levels","Verzweigt dein Netz: anfangs 3 Anschlüsse, auf höheren Stufen bis zu 5"]},
	PORTAL: {"ab": 4, "preis": [500.0, 400.0, 300.0, 150.0], "farbe": Color("7f7bff"),
		"name": ["Portal","Portal"],
		"info": ["Two portals link distant places without a line","Zwei Portale verbinden ferne Orte ohne Leitung"]},
	PRESSE: {"ab": 3, "preis": [150.0, 120.0, 60.0], "farbe": Color("e8bda6"),
		"name": ["Press","Presse"],
		"info": ["Packs several packets into one to relieve lines","Packt mehrere Pakete in eines und entlastet Leitungen"]},
	TURM: {"ab": 2, "preis": [200.0, 80.0, 20.0], "farbe": Color("b9ecff"),
		"name": ["Watchtower","Spähturm"],
		"info": ["Clears the fog and reveals rich deposits. In the world it looks through the rock","Lichtet den Nebel und zeigt ergiebige Vorkommen. In der Welt blickt er durch den Fels"]},
	GIESSEREI: {"ab": 4, "preis": [500.0, 400.0, 200.0, 60.0, 60.0], "farbe": Color("9fb4c9"),
		"name": ["Alloy foundry","Legierungsgießerei"],
		"info": ["Makes alloy from resin and glass. Each ingredient needs its own line","Macht Legierung aus Harz und Glas. Jede Zutat braucht ihre eigene Leitung"]},
	NOVAGIESSEREI: {"ab": 6, "preis": [1400.0, 1200.0, 800.0, 500.0, 150.0, 120.0, 80.0, 80.0], "farbe": Color("d9daba"),
		"name": ["Nova foundry","Novagießerei"],
		"info": ["Makes nova from plasma and alloy. Each ingredient needs its own line","Macht Nova aus Plasma und Legierung. Jede Zutat braucht ihre eigene Leitung"]},
	SCHLACKEKNOTEN: {"ab": 2, "preis": [60.0, 30.0], "farbe": Color("b98f78"),
		"name": ["Slag node","Schlackeknoten"],
		"info": ["Extends and branches slag pipes: 3 connections, later up to 5. Resources cannot pass","Verlängert und verzweigt Schlackerohre: 3 Anschlüsse, später bis zu 5. Rohstoffe kommen nicht durch"]},
	BRENNER: {"ab": 1, "preis": [60.0, 20.0], "farbe": Color("f2643d"),
		"name": ["Burner","Verbrenner"],
		"info": ["Burns everything that reaches it. Empties deposits on purpose or takes what no longer fits into the core. Its warmth makes research, development and upgrades a little faster","Verbrennt alles, was bei ihm ankommt. Leert Vorkommen mit Absicht oder nimmt, was nicht mehr in den Kern passt. Seine Wärme macht Forschung, Projekte und Umbauten etwas schneller"]},
	DURCHLASS: {"ab": 4, "preis": [500.0, 300.0, 200.0, 0.0, 60.0], "farbe": Color("82d08f"),
		"name": ["Permeable factories","Durchlässige Fabriken"],
		"info": ["Factories let other resources through, so you no longer need to lead lines around them. They still keep what they need","Fabriken lassen andere Rohstoffe durch, du musst keine Leitungen mehr um sie herumführen. Was sie selbst brauchen, behalten sie"]},
	OFEN: {"ab": 2, "preis": [120.0, 60.0], "farbe": Color("e0705a"),
		"name": ["Slag works","Aufbereitung"],
		"info": ["Turns slag from factories into granulate, which refills deposits. Works only with slag pipes and has 3 connections, later up to 5","Macht aus der Schlacke der Fabriken Granulat, das Vorkommen auffüllt. Arbeitet nur mit Schlackerohren und hat 3 Anschlüsse, später bis zu 5"]},
}

## Nachschlagewerk: Art -> [englisch, deutsch], -1 = Leitung
## Welche Felder ein Gebaeude belegt, vom Anker aus. An den Anker gehen alle Leitungen. Was fehlt, belegt ein Feld.
const FORM: Dictionary = {
	LABOR: [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)],
	FORSCHER: [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)],
	FABRIK: [Vector2(0, 0), Vector2(0, -1), Vector2(0, 1), Vector2(1, 1)],
	GLASFABRIK: [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 1)],
	PLASMAFABRIK: [Vector2(0, 0), Vector2(-1, 0), Vector2(1, 0), Vector2(0, 1)],
	GIESSEREI: [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1), Vector2(0, -1), Vector2(1, -1)],
	NOVAGIESSEREI: [Vector2(0, 0), Vector2(-1, -1), Vector2(0, -1), Vector2(1, -1), Vector2(-1, 0), Vector2(1, 0), Vector2(-1, 1), Vector2(0, 1), Vector2(1, 1)],
	OFEN: [Vector2(0, 0), Vector2(-1, 0), Vector2(1, 0)],
	PRESSE: [Vector2(0, 0), Vector2(1, 0)],
	TURM: [Vector2(0, 0), Vector2(0, -1)],
	NEBENKERN: [Vector2(0, 0), Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)],
}
const LEXIKON: Dictionary = {
	FORSCHER: ["Makes your whole network stronger: “Lines” raises capacity, speed and reach of all lines at once, “Switch throughput” does the same for all switches. From core level 3 it also develops add-ons: faster digging, faster factories, better yield or more slag. An add-on is one cell big and becomes part of the building you put it on. Lines can also connect to it. Each building can have every add-on once, and you raise its level separately. Specialisations come from here, too.",
		"Macht dein ganzes Netz stärker: „Leitungen“ erhöht Durchsatz, Tempo und Reichweite aller Leitungen auf einmal, „Weichen-Durchsatz“ tut dasselbe für alle Weichen. Ab Kern-Stufe 3 entwickelt es auch Anbauten: schnelleres Fördern, schnellere Fabriken, bessere Ausbeute oder mehr Schlacke. Ein Anbau ist ein Feld groß und wird Teil des Gebäudes, an das du ihn setzt. Auch Leitungen kannst du an ihn legen. Jedes Gebäude kann jeden Anbau einmal haben, und du levelst ihn einzeln. Auch Spezialisierungen kommen von hier."],
	KERN: ["The heart of your network. Everything is delivered here and paid from here. To upgrade it, save up what the next level costs. The core alone holds only a little, so you need caverns for that: empty deposits give it room. Higher levels unlock new buildings and give more connections. Level 10 is the goal.",
		"Das Herz deines Netzes. Hier kommt alles an, und von hier wird alles bezahlt. Zum Ausbauen sparst du an, was die nächste Stufe kostet. Der Kern allein fasst nur wenig, also brauchst du dafür Kavernen: Leere Vorkommen geben ihm Platz. Höhere Stufen schalten neue Gebäude frei und geben mehr Anschlüsse. Stufe 10 ist das Ziel."],
	SAMMLER: ["Sits on a deposit and digs out its resource. An empty deposit turns into a cavern by itself: Only a trickle is left, but it gets a second connection and passes on any amount, so it becomes part of the line. The core can hold much more, and all other collectors of this resource get 20% faster, up to 100% with five caverns. Higher levels give more room, and rich deposits twice as much. From core level 3 you can refill deposits: connect the collector to a slag works with a slag pipe, and every granulate adds 1. That only works while the cavern has a single line. As soon as it digs again, the room of the cavern is gone. So decide for each deposit whether you need it for its resource or for its room. You can set how much factories may take at most, the rest goes straight to the core.",
		"Sitzt auf einem Vorkommen und fördert dessen Rohstoff. Ein leeres Vorkommen wird von selbst zur Kaverne: Es tröpfelt nur noch, aber sie bekommt einen zweiten Anschluss und leitet unbegrenzt weiter, wird also Teil der Leitung. Der Kern fasst viel mehr, und alle anderen Sammler dieses Rohstoffs werden 20 % schneller, mit fünf Kavernen 100 %. Höhere Stufen geben mehr Platz, ergiebige Vorkommen doppelt so viel. Ab Kern-Stufe 3 kannst du Vorkommen auffüllen: Verbinde den Sammler mit einem Schlackerohr mit einer Aufbereitung, und jedes Granulat gibt 1 zurück. Das geht nur, solange die Kaverne eine einzige Leitung hat. Sobald er wieder fördert, ist der Platz der Kaverne weg. Entscheide also für jedes Vorkommen, ob du den Rohstoff brauchst oder den Platz. Du kannst einstellen, wie viel davon höchstens an Fabriken geht, der Rest läuft direkt zum Kern."],
	-1: ["Carries packets between two blobs, in both directions. All lines share one level: a development center makes them all faster, stronger and longer at once. Red means it is the bottleneck. Lines cannot cross and cannot pass through rock. You can also block one direction of a line. An existing line stays usable: tap it and choose “Insert a part” to put a node, switch or press into it.",
		"Trägt Pakete zwischen zwei Blobs, in beide Richtungen. Alle Leitungen haben dieselbe Stufe: Ein Entwicklungszentrum macht sie alle auf einmal schneller, stärker und länger. Rot heißt, dass sie der Engpass ist. Leitungen dürfen sich nicht kreuzen und nicht durch Fels führen. Du kannst bei einer Leitung auch eine Richtung sperren. Eine Leitung musst du zum Umbauen nicht abreißen: Tippe sie an und wähle „Teil einsetzen“, um einen Knoten, eine Weiche oder eine Presse einzufügen."],
	KNOTEN: ["A connecting piece to reach farther. It has no level of its own: it passes on as much as its lines. You can convert it into other buildings later.",
		"Ein Verbindungsstück, um weiter zu kommen. Er hat keine eigene Stufe: Er leitet so viel weiter wie seine Leitungen. Du kannst ihn später in andere Gebäude umbauen."],
	WEICHE: ["Joins several lines. A collector has only 1 connection, nodes and factories have 2, a switch has 3 to 5. Drag on from a full blob, or drop a line onto another line, and a switch appears there by itself. Its level only counts for its connections. How much switches pass on is developed for all of them at once in a development center. To keep packets out of a line, tap the line and block a direction.",
		"Führt mehrere Leitungen zusammen. Ein Sammler hat nur 1 Anschluss, Knoten und Fabriken haben 2, eine Weiche hat 3 bis 5. Zieh von einem vollen Blob weiter oder lass eine Leitung auf einer anderen los, dann entsteht dort von selbst eine Weiche. Ihre Stufe zählt nur für ihre Anschlüsse. Wie viel Weichen weiterleiten, entwickelst du für alle auf einmal in einem Entwicklungszentrum. Sollen Pakete nicht durch eine Leitung, tippe die Leitung an und sperre eine Richtung."],
	PRESSE: ["Squeezes several packets of the same resource into one. A pressed packet takes up only one place on a line. The press itself always keeps up with its lines. Put it in front of a long, crowded line.",
		"Drückt mehrere Pakete desselben Rohstoffs zu einem zusammen. Ein gepresstes Paket braucht auf der Leitung nur einen Platz. Die Presse selbst hält immer mit ihren Leitungen mit. Setz sie vor eine lange, volle Leitung."],
	LABOR: ["Researches new buildings and higher levels, one topic at a time. Click more topics, or the same one again, to queue them. Many levels need a certain core level first. Several centers work in parallel on different topics, but each further one costs twice as much.",
		"Erforscht neue Gebäude und höhere Stufen, immer ein Thema auf einmal. Klick weitere Themen an, auch dasselbe noch einmal, dann warten sie in der Reihe. Viele Stufen brauchen erst eine bestimmte Kern-Stufe. Mehrere Zentren arbeiten parallel an verschiedenen Themen, jedes weitere kostet aber doppelt so viel."],
	TURM: ["Clears the fog around it. In the world it looks through the rock instead and shows deposits and caves. The deposits out there give twice as much and last five times as long. You can build only where you can see.",
		"Lichtet den Nebel um sich herum. In der Welt blickt er stattdessen durch den Fels und zeigt Vorkommen und Höhlen. Die Vorkommen dort draußen geben doppelt so viel und halten fünfmal so lange. Bauen kannst du nur, wo du etwas siehst."],
	OFEN: ["Turns slag into granulate. Factories make slag along with their product, but only while they are working. Lead it here through a slag pipe. A factory full of slag stops until it can get rid of some. From core level 3, granulate refills deposits: every piece adds 1. One factory makes enough for four collectors of its level. Two of them cover what the factory needs, the other two are pure gain. The emptiest deposit is served first. Built cleanly, the loop then runs forever. Granulate that nobody needs piles up: First the slag works stops, then the factory. A burner connected with a slag pipe takes the surplus.",
		"Macht aus Schlacke Granulat. Fabriken machen neben ihrem Produkt auch Schlacke, aber nur, solange sie arbeiten. Leite sie durch ein Schlackerohr hierher. Eine Fabrik voller Schlacke steht, bis sie wieder welche loswird. Ab Kern-Stufe 3 füllt Granulat Vorkommen wieder auf, jedes Stück um 1. Eine Fabrik macht genug für vier Sammler ihrer Stufe. Zwei davon decken, was die Fabrik braucht, die anderen zwei sind reiner Gewinn. Das leerste Vorkommen kommt zuerst dran. Sauber gebaut läuft der Kreis dann endlos. Granulat, das keiner braucht, staut sich: Erst steht die Aufbereitung, dann die Fabrik. Ein Verbrenner an einem Schlackerohr nimmt den Überschuss."],
	SCHLACKEKNOTEN: ["Slag and granulate only travel through slag pipes, never through normal lines. Every line that touches a slag works or a slag node is a slag pipe. Pipes and lines cannot cross each other. Pipes never use up normal connections: each factory has an extra one for a pipe, and collectors take as many pipes as you like. So a pipe can run on from one collector to the next, with a slag node in between. It has as many connections as the level of your lines allows.",
		"Schlacke und Granulat fließen nur durch Schlackerohre, nie durch normale Leitungen. Jede Leitung an einer Aufbereitung oder einem Schlackeknoten ist ein Schlackerohr. Rohre und Leitungen dürfen sich nicht kreuzen. Rohre belegen nie einen normalen Anschluss: Jede Fabrik hat dafür einen eigenen, und an Sammler passen beliebig viele Rohre. Ein Rohr kann also von einem Sammler zum nächsten weiterlaufen, mit einem Schlackeknoten dazwischen. Wie viele Anschlüsse er hat, hängt von der Stufe deiner Leitungen ab."],
	BRENNER: ["Burns every packet that reaches it, and nothing passes through it. Collectors and factories that are only connected to the burner send everything into the fire. That is how you empty a deposit on purpose, so that it becomes a cavern. If they are also connected to the core, the burner only gets what no longer fits into the core, and production never has to stop. To keep something out of the fire, block the direction of a line. As long as it burns, its warmth speeds up develop and upgrades: 5% for moss, crystal, ember, aether or granulate, 10% for resin, plasma or glass, 15% for alloy and 25% for nova, up to twice as much at level 10. Every resource counts once. Through a slag pipe it also burns granulate, but only what no deposit needs. In the core or in the burner you can also choose stock that it takes straight out of the core, so nothing stays full for good.",
		"Verbrennt jedes Paket, das bei ihm ankommt, und lässt nichts durch. Sammler und Fabriken, die nur am Verbrenner hängen, schicken alles ins Feuer. So leerst du ein Vorkommen mit Absicht, damit es zur Kaverne wird. Sind sie auch mit dem Kern verbunden, bekommt der Verbrenner nur, was nicht mehr in den Kern passt, und die Produktion steht nie still. Soll etwas nicht ins Feuer, sperre die Richtung einer Leitung. Solange er brennt, macht seine Wärme Projekte und Umbauten schneller: 5 % bei Moos, Kristall, Glut, Äther oder Granulat, 10 % bei Harz, Plasma oder Glas, 15 % bei Legierung und 25 % bei Nova, auf Stufe 10 doppelt so viel. Jeder Rohstoff zählt einmal. Über ein Schlackerohr verbrennt er auch Granulat, aber nur, was kein Vorkommen braucht. Im Kern oder im Verbrenner kannst du auch Vorräte wählen, die er direkt aus dem Kern nimmt, damit nichts dauerhaft voll bleibt."],
	FABRIK: ["Turns moss and crystal into resin. It draws in what it needs by itself. It has one connection in and one out, so join both ingredients with a switch before it. Nothing else passes through a factory. It also makes slag. Lead it away through a slag pipe, or the factory stops.",
		"Macht aus Moos und Kristall Harz. Sie zieht selbst an, was sie braucht. Sie hat einen Anschluss hinein und einen hinaus, also führ beide Zutaten vorher mit einer Weiche zusammen. Sonst lässt eine Fabrik nichts durch. Dabei entsteht Schlacke. Leite sie durch ein Schlackerohr ab, sonst bleibt die Fabrik stehen."],
	GLASFABRIK: ["Turns crystal and ember into glass. Like every factory, it lets nothing else through.",
		"Macht aus Kristall und Glut Glas. Wie jede Fabrik lässt sie sonst nichts durch."],
	PLASMAFABRIK: ["Turns ember and aether into plasma. Like every factory, it lets nothing else through.",
		"Macht aus Glut und Äther Plasma. Wie jede Fabrik lässt sie sonst nichts durch."],
	GIESSEREI: ["Turns resin and glass into alloy. The two must arrive on two different lines. If they share a line, the foundry stands still.",
		"Macht aus Harz und Glas Legierung. Beide müssen auf zwei verschiedenen Leitungen ankommen. Teilen sie sich eine Leitung, steht die Gießerei still."],
	NOVAGIESSEREI: ["Turns plasma and alloy into nova, the most precious resource. Here too, each ingredient needs its own line.",
		"Macht aus Plasma und Legierung Nova, den wertvollsten Rohstoff. Auch hier braucht jede Zutat ihre eigene Leitung."],
}

static var sprache := "en"


## Schlacke und Granulat laufen nur durch Schlackerohre: Das ist jede Leitung an Aufbereitung oder Schlackeknoten.
## Knoten haben keine eigene Stufe: Sie sind so gut wie ihre schwaechste Leitung.
static func nur_verbindung(art: int) -> bool:
	return art == KNOTEN or art == SCHLACKEKNOTEN


static func ist_rohr(art: int) -> bool:
	return art == OFEN or art == SCHLACKEKNOTEN


static func kann_rohr(art: int) -> bool:
	return ist_rohr(art) or art == SAMMLER or art == BRENNER or art == PORTAL or REZEPTE.has(art)


## Leitungsarten: 0 = Rohstoffe, 1 = Schlackerohr, 2 = Schubleitung vom Verstaerker
const L_ROHR := 1
const L_SCHUB := 2


static func eigen(art: int) -> int:
	return L_SCHUB if art == VERSTAERKER else int(ist_rohr(art))


static func linie(a: int, b: int) -> int:
	return maxi(eigen(a), eigen(b))


static func antreibbar(art: int) -> bool:
	return art == SAMMLER or art == OFEN or art == PORTAL or REZEPTE.has(art)


static func linien_name(k: int) -> String:
	return t("Booster line", "Schubleitung") if k == L_SCHUB else (t("Slag pipe", "Schlackerohr") if k == L_ROHR else t("Line", "Leitung"))


## Text in der eingestellten Sprache
static func t(en: String, de: String) -> String:
	return de if sprache == "de" else en


static func roh(i: int) -> String:
	return t(ROH[i][0], ROH[i][1])


## Neue Stufen entwickelt das Entwicklungszentrum, alles andere erforscht das Forschungszentrum.
static func ort(i: int) -> int:
	return FORSCHER if i >= U0 or i == 2 or i == 3 or i == GRABEN or i == FABRIK_PORTS or i == DURCHLASS + 3 else LABOR


## Noetige Kern-Stufe, um eine Stufe zu entwickeln
static func stufe_ab(i: int, stufe: int) -> int:
	if i == WEICHE + 3:
		return V_AB[stufe - 1]
	return mini(MAX, maxi(BAU[i - 3].ab if i >= ERSTES_GEBAEUDE else 1, stufe - 1))


## Alles, was sich entwickeln oder erforschen laesst
static func alle_themen() -> Array[int]:
	var liste := FORSCHUNG.duplicate()
	for u in UPS.size():
		if not UPS[u].a.is_empty():
			liste.append(U0 + u)
	return liste


static func bereich(i: int) -> String:
	if i >= U0:
		return t(UPS[i - U0].name[0], UPS[i - U0].name[1])
	if i >= ERSTES_GEBAEUDE:
		return t(BAU[i - 3].name[0], BAU[i - 3].name[1])
	return t(BEREICHE[i][0], BEREICHE[i][1])


## Hoechste Stufe eines Bereichs
## Reiter eines Gebaeudes oder Forschungsbereichs
static func gruppe(art: int, bereich := -1) -> int:
	if bereich >= U0:
		return UPS[bereich - U0].g
	for i in GRUPPEN.size():
		if (bereich >= 0 and bereich < ERSTES_GEBAEUDE and GRUPPEN[i].dazu.has(bereich)) or ((bereich < 0 or bereich >= ERSTES_GEBAEUDE) and GRUPPEN[i].arten.has(art)):
			return i
	return 0


## Hoechste Stufe eines Bereichs
static func bereich_max(i: int) -> int:
	return max_stufe(i - 3)


## Die Stufe einer Weiche zaehlt nur fuer ihre Anschluesse.
static func max_stufe(art: int) -> int:
	return 3 if art == WEICHE else (1 if art == DURCHLASS else MAX)


## Bringt eine Preisliste auf volle Laenge, malt sie mit dem Faktor und rundet auf.
static func mal(kosten: Array, faktor := 1.0) -> Array[float]:
	var ergebnis: Array[float] = []
	for i in ARTEN:
		ergebnis.append(ceilf(float(kosten[i]) * faktor - 0.0001) if i < kosten.size() else 0.0)
	return ergebnis


## Glatte Preise: bis 40 genau, darueber auf 5, ab 400 auf 10
static func gibt_karte(i: int) -> bool:
	return (i >= 0 and i < KARTEN.size()) or (i >= L_AB and i < L_AB + LEVEL.size()) or i == W_NR


static func land(i: int) -> Dictionary:
	if i == W_NR:
		return WELT
	return LEVEL[i - L_AB] if i >= L_AB else KARTEN[i]


## So viele Felsen werden bei dieser Grabstufe gleichzeitig abgebaut.
static func bagger(stufe: int) -> int:
	return 1 + int(stufe >= 3) + int(stufe >= 5) + int(stufe >= 7) + int(stufe >= 9)


static func karten_name(i: int) -> String:
	return ("" if i >= L_AB else "%d. " % (i + 1)) + t(land(i).name[0], land(i).name[1])


static func rund(x: float) -> float:
	if x <= 0.0:
		return 0.0
	var schritt := 1.0 if x < 40.0 else (5.0 if x < 400.0 else 10.0)
	return ceilf((x - 0.0001) / schritt) * schritt


## Teuerung: Ausbauten steigen mit der Stufe von +10 auf +90 %
static func teuer(stufe: int) -> float:
	return 1.0 + 0.1 * mini(stufe, 9)


static func forsch_teuer(stufe: int) -> float:
	return 1.6 + 0.15 * mini(stufe, 9)


static func mische(was: int, stufe: int, faktor: float) -> Array[float]:
	var ergebnis := leer()
	for teil: Array in PROFIL[was]:
		if stufe >= teil[1] and stufe <= teil[2]:
			ergebnis[teil[0]] = rund(GRUND[stufe - 1] * float(teil[3]) * faktor)
	return ergebnis


static func plus(a: Array, b: Array) -> Array[float]:
	var ergebnis: Array[float] = []
	for i in ARTEN:
		ergebnis.append((float(a[i]) if i < a.size() else 0.0) + (float(b[i]) if i < b.size() else 0.0))
	return ergebnis


## Gespeicherte Liste auf die heutige Laenge bringen
static func voll(liste: Array) -> Array[float]:
	return plus(liste, [])


static func leer() -> Array[float]:
	var ergebnis: Array[float] = []
	ergebnis.resize(ARTEN)
	ergebnis.fill(0.0)
	return ergebnis


## Schreibt 1.5 als "1.5" oder "1,5" und 2.0 als "2".
static func zahl(wert: float) -> String:
	var text := "%.2f" % (floorf(wert * 100.0 + 0.5) / 100.0)
	text = text.rstrip("0").rstrip(".")
	return text.replace(".", ",") if sprache == "de" else text


static func kurz(wert: float) -> String:
	return zahl(floorf(wert / 100.0) / 10.0) + "k" if wert >= 10000.0 else str(floori(wert))


static func dauer(sekunden: float) -> String:
	var s := ceili(sekunden)
	return "%d:%02d" % [s / 60, s % 60]
