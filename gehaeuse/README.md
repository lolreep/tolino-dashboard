# Wand- und Standrahmen für das Tolino Shine 4 (v0.4)

> Stand: Testdruck passt, USB-C-Position gemessen. Noch geschätzt: Lage des Displays (`display_oben`).

Parametrisches OpenSCAD-Modell: ein schlanker Bilderrahmen für die Wand beim
Hauseingang, in dem das Tolino als Dashboard sitzt. Das Display bleibt bis zum
Rand per Touch bedienbar, das USB-C-Kabel verschwindet unsichtbar nach unten
oder direkt in die Wand.

| Vorne | Explosionsansicht | Wandseite |
|---|---|---|
| ![](bilder/vorschau_front.png) | ![](bilder/vorschau_explosion.png) | ![](bilder/vorschau_rueckseite.png) |

## Standpanel (zum Hinstellen, zweifarbig)

Derselbe Rahmen steckt, um 15° nach hinten geneigt, in einem Standfuss. Das
Kabel läuft unten durch den Fuss und kommt hinten heraus.

| Vorne | Hinten |
|---|---|
| ![](bilder/vorschau_standpanel.png) | ![](bilder/vorschau_standpanel_hinten.png) |

Teile: `rahmen.stl` + `rahmen_akzent.stl` (Farbe 1 + 2), `rueckwand_stand.stl`
(ohne Wandlöcher), `standfuss.stl` (Farbe 2). Fussgrösse 142 × 100 × 32 mm,
4 Vertiefungen für Silikon-Gummifüsse (10 mm).

### Zweifarbig drucken (Bambu Studio, X2D)

1. `rahmen.stl` und `rahmen_akzent.stl` **gleichzeitig** importieren und bei der
   Frage „als ein Objekt mit mehreren Teilen laden“ mit **Ja** antworten.
2. Rahmen = Farbe 1 (z. B. Weiss), Akzent = Farbe 2 (z. B. Anthrazit).
3. Front liegt unten: der Ring sind die ersten 3 Schichten, es gibt kaum
   Farbwechsel (geringer Abfall).
4. Standfuss in Farbe 2, flach auf der Unterseite, ohne Stützen.

Der Akzentring funktioniert auch beim Wandrahmen. Wer ihn nicht will, setzt
`akzent = false`.

## Teile (Wandrahmen)

| Datei | Zweck | Druck |
|---|---|---|
| `stl/testrahmen.stl` | nur die 1,6 mm Front: Displayfenster am echten Gerät prüfen (~10 min) | flach |
| `stl/rahmen.stl` | Rahmen mit Displayfenster, Tasche fürs Gerät und Steckerkammer | Front nach unten, ohne Stützen |
| `stl/rahmen_akzent.stl` | farbiger Ring ums Display (2. Farbe) | zusammen mit `rahmen.stl` |
| `stl/rueckwand.stl` | wird an die Wand geschraubt, 4 Noppen drücken das Gerät nach vorne | flach |

Aussenmass: **129 × 200 × 15,5 mm** (passt auf jedes Druckbett ab 220 × 220 mm).
Drucker: Bambu Lab X2D, PLA, 0,2 mm Schicht, 3 Wände, 15 % Infill.

## Montage

1. Rückwand mit 2 Senkkopfschrauben (4 mm) und Dübeln an die Wand schrauben.
2. USB-C-Kabel einstecken (gerader Stecker), Tolino von hinten in den Rahmen
   legen, Kabel in den Schlitz unten drücken.
3. Rahmen über die Rückwand stülpen und von unten mit 2 Schrauben
   (M3 bzw. 2,9 mm Blechschraube, ~12 mm) fixieren.
4. Zum Herausnehmen (z. B. Ein/Aus-Taste) die 2 Schrauben unten lösen.

## Masse und Annahmen

Gesichert (Herstellerangabe): Gerät **112,1 × 158,8 × 8,3 mm**, 172 g.
Display 6", 1072 × 1448 px bei 300 ppi → aktive Fläche 90,8 × 122,6 mm (berechnet).

**Annahmen, bitte am Gerät nachmessen** (Variablen oben in der `.scad`):

| Variable | Annahme | Was messen |
|---|---|---|
| `display_oben` | 11,5 mm | Oberkante Gerät bis Oberkante sichtbares Bild |
| `display_x_versatz` | 0 | sitzt das Bild seitlich mittig? |
| `usb_rand_rechts` | 33 mm (aus Messfoto, Testdruck) | Display zu dir: rechter Geräterand bis Mitte USB-C |
| `geraet_r` | 6 mm | Eckradius des Geräts |
| `stecker_l` / `stecker_b` | 26 / 13 mm | Länge/Breite deines USB-C-Steckers inkl. Knickschutz |

## Varianten

- `kabel_ausgang = "hinten"`: Kabel geht durch ein Loch in der Rückwand direkt
  in die Wand (z. B. aus einer Unterputzdose).
- `stand_neigung` (Standard 15°), `stand_tiefe`: Neigung und Tiefe des Standfusses.
- `kinn`: Höhe der unteren Rahmenleiste (Standard 30 mm, Platz für den Stecker).
- `front_dicke`, `fenster_rand`, `fenster_fase`: wie viel vom Display verdeckt wird.

## Neu erzeugen

```sh
for t in rahmen rahmen_akzent rueckwand rueckwand_stand testrahmen standfuss; do
  openscad -D "teil=\"$t\"" -o stl/$t.stl tolino_wandrahmen.scad
done
```
