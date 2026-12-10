# Tolino-Dashboard

**Ein altes Tolino als Live-Dashboard für den Hauseingang:** Wetter von
MeteoSchweiz, Abfahrten der nächsten Haltestelle, Flugzeuge in der Nähe,
Kalender, Seepegel und Abfuhrtermine. Läuft direkt auf dem E-Reader als
[KOReader](https://koreader.rocks)-Plugin, ohne Server, ohne Root.

*English: A KOReader plugin that turns an old Tolino Shine 4 (or other
Android-based e-reader) into a live e-ink home dashboard: Swiss weather
(MeteoSwiss), public transport departures (Switzerland), nearby aircraft
(ADS-B), iCloud/ICS calendar, lake level and waste collection. The UI and docs
are in German; config is a single Lua file. MIT licensed.*

| Hochformat | Querformat |
|---|---|
| ![Dashboard im Hochformat](docs/bilder/dashboard-hoch.png) | ![Dashboard im Querformat](docs/bilder/dashboard-quer.png) |

<sub>Vorschau mit Testdaten, gerendert aus der echten Oberfläche (`spec/preview.py`).</sub>

## Was es zeigt

- **Wetter** aus den MeteoSchweiz-Modellen ICON-CH1/ICON-CH2 (über
  [Open-Meteo](https://open-meteo.com/en/docs/meteoswiss-api)): aktuell,
  nächste 12 Stunden und die kommenden Tage
- **Abfahrten** einer Haltestelle mit Echtzeit-Verspätungen und Ausfällen wie
  auf einer digitalen Anzeigetafel (über [transport.opendata.ch](https://transport.opendata.ch))
- **Flugzeuge im Umkreis** (Standard 20 km) mit Rufzeichen, Typ, Höhe,
  Richtung und wenn möglich Route (über [adsb.lol](https://adsb.lol), gratis,
  ohne Schlüssel)
- **Kalender** (iCloud oder jeder andere ICS-Link) für heute und die nächsten Tage
- **Seepegel** mit 5-Tage-Verlauf, **nächste Abfuhr** und abwechselnd ein
  Zitat oder ein Mundart-Wort des Tages
- optional **Home Assistant**: Temperaturen, Energie, eigene Wetterstation
- Frontlicht nach Tageslicht, Sparmodus ohne Kabel, Kiosk-Betrieb

Getestet auf einem **Tolino Shine 4** mit Firmware 16.2.1. Andere Tolinos und
Android-E-Reader mit KOReader sollten gehen, sind aber nicht ausprobiert.

Dazu passt ein [3D-gedruckter Wand- oder Standrahmen](gehaeuse/).

## Bedienung

| Geste | Wirkung |
|---|---|
| Kachel antippen | Detailansicht (mehr Abfahrten, Stunden-Wetter, 7 Tage Kalender, Flugzeug-Details) |
| In der Detailansicht tippen | Zurück zur Übersicht |
| Wischen | Sofort alles aktualisieren |
| Lange drücken | Menü: aktualisieren, Hochformat / Querformat / Umdrehen, Bildschirm neu zeichnen, Dashboard schliessen |

Das Shine 4 hat keinen Lagesensor. Hoch- oder Querformat wählst du darum von
Hand (langes Drücken oder Menü > Werkzeuge > Haus-Dashboard > Ausrichtung).
Die Wahl bleibt gespeichert. Android dreht den Bildschirm; das Dashboard
misst danach einige Sekunden lang nach und baut sich passend auf. Steht es auf dem Kopf,
„Umdrehen“ wählen; das wird für Hoch- und Querformat getrennt gespeichert.

Frontlicht: Das Shine 4 hat keinen Lichtsensor. Das Dashboard schätzt die
Helligkeit draussen aus den Wetterdaten (Sonnenstrahlung von MeteoSchweiz):
nachts und bei trübem Wetter aus, bei viel Sonne an. Ohne Stromkabel bleibt das
Licht immer aus. Per langem Drücken umschaltbar: automatisch, immer aus, immer
an. Schwelle und Helligkeit stehen in `config.lua` unter `frontlight`.

Solange Home Assistant nicht eingerichtet ist, zeigt die Kachel oben rechts
„See · Abfuhr“: Pegel eines Sees (BAFU-Station, z.B. Bodensee bei Romanshorn) mit Verlauf der
letzten 5 Tage, die nächsten Abfuhren und abwechselnd ein Zitat oder ein
Mundart-Wort des Tages. Mit Home Assistant steht dort wieder „Zuhause“, und
Pegel plus nächste Abfuhr erscheinen als Fusszeile.

Aktualisierung: Busse alle 30 s, Flugzeuge alle 15 s, Kalender alle 15 Min.,
Wetter alle 30 Min. Alle 10 Aktualisierungen und spätestens alle 3 Minuten wird der Bildschirm
einmal komplett neu gezeichnet, damit keine Schlieren bleiben. Die Intervalle stehen in
`config.lua`.

## Installation

So hat es auf einem Shine 4 mit einem Mac funktioniert. Unter Windows oder
Linux geht es gleich, nur `adb` wird anders installiert
([Platform Tools](https://developer.android.com/tools/releases/platform-tools)).

### 1. `adb` auf dem Mac

Das Tolino erscheint am Mac **nicht** im Finder (es spricht MTP). Wir nehmen
`adb`, das Android-Werkzeug für die Kommandozeile.

1. [Homebrew](https://brew.sh) installieren, falls noch nicht vorhanden.
2. Im Terminal:

   ```sh
   brew install android-platform-tools
   ```

### 2. USB-Debugging am Tolino einschalten

1. Firmware-Version nachsehen: *Einstellungen › Info*.
2. In der **Suche** (Lupe) den Code für deine Firmware eingeben und suchen.
   Das öffnet ein verstecktes Debug-Menü:

   | Firmware | Code |
   |---|---|
   | 16.x (getestet mit 16.2.1) | `112358132fb` |
   | 15.x | `1123581321` |
   | 14.x | `124816` |

3. Im Debug-Menü **USB debugging** einschalten.
4. Tolino per USB-Kabel am Mac anschliessen und im Terminal:

   ```sh
   adb devices
   ```

   Auf dem Tolino die Frage zum USB-Debugging mit „Zulassen“ bestätigen.
   Danach zeigt `adb devices` eine Zeile mit `device`.

> **Stolperfalle:** Läuft am Mac *Android File Transfer* (oder OpenMTP), sieht
> `adb` das Gerät nicht oder bricht ab. Vorher beenden, auch im Menübalken:
> `killall "Android File Transfer" "Android File Transfer Agent"`.

### 3. KOReader installieren

1. Die aktuelle KOReader-APK für **Android ARM** herunterladen:
   <https://github.com/koreader/koreader/releases> (Datei `koreader-android-arm-….apk`,
   nicht `arm64`).
2. Installieren:

   ```sh
   adb install ~/Downloads/koreader-android-arm-*.apk
   ```

3. KOReader einmal auf dem Tolino starten, damit es seinen Ordner anlegt
   (der erste Start dauert bis zu 30 s).

### 4. Plugin kopieren und einrichten

1. Unter [Releases](../../releases) `tolinodash.koplugin-….zip` laden und
   entpacken (oder das Repository als ZIP laden).
2. Im Ordner `tolinodash.koplugin` die Datei `config.local.example.lua` nach
   `config.local.lua` kopieren und deine Werte eintragen (siehe
   [Einstellungen](#einstellungen)).
3. Aufs Tolino kopieren:

   ```sh
   cd ~/Downloads
   adb push tolinodash.koplugin /sdcard/koreader/plugins/
   ```

   Falls `adb shell ls /sdcard/koreader` nichts findet, liegt KOReader unter
   `/sdcard/Android/data/org.koreader.launcher/files/koreader/`.
4. KOReader das Recht geben, das Frontlicht zu steuern (sonst erscheint
   „Modify system settings“ und das Licht bleibt, wie es ist):

   ```sh
   adb shell appops set org.koreader.launcher WRITE_SETTINGS allow
   ```

5. KOReader neu starten. Das Dashboard öffnet sich automatisch, sonst über
   *Menü › Werkzeuge › Haus-Dashboard › Dashboard öffnen*.

Updates werden genau gleich kopiert. `config.local.lua` bleibt dabei erhalten,
solange das neue Paket keine eigene enthält.

### 5. Tolino-Wecker und Kiosk-Betrieb (optional)

Die kleine Helfer-App `wecker/` macht zwei Dinge: Sie weckt das Tolino ohne
Kabel zu festen Zeiten (siehe [Mit und ohne Stromkabel](#mit-und-ohne-stromkabel)),
und sie kann **Startbildschirm** sein. Dann startet das Tolino nach dem
Einschalten direkt KOReader mit dem Dashboard.

1. Unter [Releases](../../releases) `tolino-wecker-….apk` laden.
2. Installieren:

   ```sh
   adb install ~/Downloads/tolino-wecker-*.apk
   ```

3. Auf dem Tolino die Home-Taste bzw. „Home“ drücken, **Tolino-Wecker** und
   **Immer** wählen.

Die Tolino-Leseapp bleibt installiert und ist über die Wecker-App erreichbar.
Entfernen solltest du sie nicht: Sie ist auch für das
Schlafbild, das Frontlicht und das Aufwachen zuständig. Weitere Apps lassen sich
ohne Root deaktivieren und jederzeit wieder einschalten:

```sh
adb shell pm list packages                       # zuerst ansehen, was installiert ist
adb shell pm disable-user --user 0 <paketname>   # deaktivieren
adb shell pm enable <paketname>                  # wieder einschalten
```

Zurück zum Werkszustand: Apps wieder einschalten, `adb uninstall
ch.arbon.tolinowecker` und `adb uninstall org.koreader.launcher`, oder auf dem
Tolino *Einstellungen › Auf Werkseinstellungen zurücksetzen*.

> Hinweis: Ein Tolino-Firmware-Update kann KOReader wieder entfernen.

## Einstellungen

Alle Werte stehen in `tolinodash.koplugin/config.lua` und sind dort
kommentiert. Eigene Werte gehören in **`config.local.lua`**: Diese Datei
überschreibt `config.lua`, ist in `.gitignore` und wird bei Updates nicht
ersetzt. Beispiel:

```lua
return {
    lat = 47.3769, lon = 8.5417,        -- Koordinaten (map.geo.admin.ch, Rechtsklick)
    place_name = "Zürich",
    bus_station = "Zürich, Bellevue",   -- wie in der SBB-App geschrieben
    lake_station = 2209, lake_title = "Zürichsee", lake_name = "Zürich",
    waste = {
        weekly = { { name = "Kehricht", weekday = "Dienstag" } },
        dates = { { name = "Papier", dates = { "2027-01-16", "2027-03-13" } } },
        skip = {}, days = 70,
    },
    calendars = {
        { name = "Privat", url = "webcal://p00-caldav.icloud.com/published/2/…" },
    },
}
```

Seepegel-Stationen findest du auf [hydrodaten.admin.ch](https://www.hydrodaten.admin.ch)
(die Nummer steht in der Adresse der Station). `lake_station = false` blendet
den Pegel aus.

> **Stolperfallen beim Bearbeiten**
> - *TextEdit* auf dem Mac macht aus `"` gern `“`. Das Plugin repariert das
>   inzwischen selbst, sicherer ist trotzdem *Format › In reinen Text
>   umwandeln* und *Bearbeiten › Ersetzungen › Intelligente Anführungszeichen*
>   ausschalten, oder ein Code-Editor.
> - Jede `{` braucht ihre `}`, und zwischen Einträgen steht ein Komma. Ist die
>   Datei fehlerhaft, zeigt das Dashboard oben „config.local.lua fehlerhaft:
>   Zeile …“.

### iCloud-Kalender

1. Mac: Kalender-App › Rechtsklick auf den Kalender › **Kalender freigeben…**
   › **Öffentlicher Kalender** anhaken › Link kopieren.
   iPhone: Kalender › Kalender › (i) › Öffentlicher Kalender.
2. Den Link (`webcal://p…-caldav.icloud.com/published/…`) unter `calendars`
   in `config.local.lua` eintragen. Mehrere Kalender sind möglich, jeder
   ICS-Link (Google, Nextcloud …) geht auch.

Achtung: Wer den Link kennt, kann den Kalender lesen. Darum gehört er nur in
`config.local.lua`.

### Home Assistant (optional)

Werte aus Home Assistant erscheinen im Bereich **Zuhause**, zum Beispiel
Wohnungstemperaturen, Energie oder die eigene Wetterstation. Die gemessene
Aussentemperatur der Station steht zusätzlich im Wetter-Bereich.

1. **Token erstellen:** in Home Assistant unten links auf das Profil ›
   *Sicherheit* › *Langlebige Zugangs-Token* › *Token erstellen*. Am besten
   dafür einen eigenen Benutzer ohne Admin-Rechte anlegen. Ein Token kann
   alles, was sein Benutzer darf.
2. **Entity-IDs finden:** *Einstellungen › Geräte & Dienste › Entitäten*
   (oder *Entwicklerwerkzeuge › Zustände*). Eine ID sieht so aus:
   `sensor.wohnzimmer_temperatur`.
3. URL, Token und IDs in `config.local.lua` eintragen. Eine Vorlage steht in
   `config.local.example.lua`. Token und URL gehören nur in diese Datei, nicht
   ins Repository und nicht in einen Chat.

Die interne URL (z.B. `http://192.168.1.50:8123`) funktioniert nur, wenn
das Tolino im gleichen Netzwerk wie der Home-Assistant-Server hängt.

### In KOReader

- *Menü › Werkzeuge › Haus-Dashboard*: automatisch starten, Bildschirm
  anlassen, Flugzeug-Radius, Frontlicht
- WLAN muss eingeschaltet bleiben. Im Live-Modus sollte das Tolino am Strom hängen.

## Mit und ohne Stromkabel

| | Am Strom (Live) | Ohne Strom (Sparmodus) |
|---|---|---|
| Aktualisierung | Busse 30 s, Flugzeuge 15 s, Wetter 30 Min. | beim Aufwecken mit der Ein-Taste |
| Bildschirm | bleibt an, antippbar | Tolino schläft und zeigt das letzte Dashboard als Schlafbild |
| Akku | lädt | hält voraussichtlich Wochen |

Der Wechsel passiert automatisch, sobald das Kabel ein- oder ausgesteckt wird
(`power_mode` in `config.lua`). Im Sparmodus steht oben „Sparmodus, Stand
hh:mm“. Nach dem Aufwecken holt das Dashboard neue Daten, speichert das
Bild als Schlafbild und das Tolino schläft nach der eingestellten Zeit wieder
ein (Tolino-Einstellungen › Energie sparen: kurze Zeit wählen, z.B. 1–5 Min.).

Schläft das Tolino trotz Kabel nach einer Weile ein, zusätzlich Android
sagen, dass es am Strom wach bleiben soll (gilt nur, solange ein Kabel steckt;
ohne Kabel schläft es weiter normal):

```
adb shell settings put global stay_on_while_plugged_in 7
```

Rückgängig: derselbe Befehl mit `0` am Ende.

KOReader kann das Tolino nicht selbst zu festen Uhrzeiten aufwecken. Das
übernimmt die kleine Helfer-App **Tolino-Wecker** (Ordner `wecker/`).

### Tolino-Wecker (feste Zeiten ohne Kabel)

Die App weckt das Tolino standardmässig um **06:30, 12:00 und 17:00**. Sie
schaltet den Bildschirm ein und holt KOReader nach vorne. Das Dashboard holt
neue Daten, legt das Schlafbild ab, und nach etwa zwei Minuten schläft das
Tolino wieder ein.

Installation siehe Schritt 5 oben. In der App Auf dem Tolino die App **Tolino-Wecker** öffnen. Dort lassen sich die Zeiten
   ändern, und mit „Test: in 1 Minute wecken“ prüfst du, ob das Wecken
   funktioniert: Test tippen, Ein-Taste drücken, eine Minute warten.

Noch nicht bestätigt: ob die Tolino-Firmware das Wecken durch eine fremde App
zulässt und ob danach wieder das Schlafbild erscheint. Das zeigt der Test.

### Schlafbild testen

Das Tolino zeigt im Schlaf ein eigenes Bild, wenn eine bestimmte Datei
vorhanden ist. Den Namen erwartet jede Firmware etwas anders. Für das
Shine 4 ist er noch nicht bestätigt, Standard ist `/sdcard/suspend_others.jpg`.

1. Kabel abziehen, Dashboard öffnen, warten bis „Sparmodus“ oben steht.
2. Ein-Taste kurz drücken. Erscheint das Dashboard als Schlafbild, passt alles.
3. Falls nicht: in `config.local.lua` `sleep_image_path = "/sdcard/suspend.jpg"`
   eintragen und erneut testen.
4. Prüfen, ob die Datei geschrieben wurde: `adb shell ls -l /sdcard/*.jpg`

Das Schlafbild erscheint nur, wenn das Tolino nicht per USB am Mac hängt.

## Bekannte Grenzen

- Abfahrten gibt es nur für die Schweiz (transport.opendata.ch). Die
  Haltestelle wird über ihren Namen gesucht. Falls eine falsche erscheint,
  die Haltestellen-Nummer bei `bus_station_id` eintragen. Die Nummer findest
  du über `https://transport.opendata.ch/v1/locations?query=Romanshorn`.
- Kalender: Wiederholungen nach den gängigen Regeln (täglich, wöchentlich,
  monatlich, jährlich, Ausnahmen, verschobene Einzeltermine) werden
  unterstützt. Termine mit Zeitzone (`TZID`) werden in Schweizer Zeit
  umgerechnet: über die Zeitzonen-Angaben in der Kalenderdatei (iCloud liefert
  sie mit) oder eingebaute Regeln für gängige Zonen (Europa, USA, Asien).
  Nur ganz unbekannte Zonen erscheinen unverändert.
- Abrufe laufen im Bedien-Thread von KOReader. Sie laufen deshalb einzeln mit
  kurzen Timeouts (höchstens etwa 8 s), dazwischen reagiert das Dashboard auf
  Tippen und Wischen. Ein langsamer Dienst wird nach Fehlern seltener gefragt
  (1, 2, 4 … bis 10 Minuten). Ein einzelner hängender Abruf kann die Bedienung
  trotzdem kurz verzögern.
- Mit Home-Assistant-Token folgt das Dashboard keiner Weiterleitung auf einen
  anderen Host, Port oder ein anderes Protokoll. Der Abruf bricht dann ab.
- Flugzeug-Routen stammen aus einer Community-Datenbank und fehlen manchmal.
- Pegel: Daten des BAFU über api.existenz.ch, alle 30 Minuten.
- Abfuhr: Viele Gemeinden haben keinen offenen Kalender-Link. Die Termine
  stehen dann von Hand unter `waste` (wöchentlich, einzelne Daten, Feiertage
  unter `skip`). Wer `waste` in `config.local.lua` setzt, ersetzt den ganzen Block.
- Wetter über die MeteoSchweiz-Modelle deckt die Schweiz und die Nachbarregionen
  ab. Ausserhalb `weather_model = "best_match"` setzen.
- Die Datendienste sind gratis für private Nutzung. Bitte die Intervalle nicht
  stark verkürzen.

## Entwicklung

Die Logik (Parser für Wetter, Abfahrten, Flugzeuge und iCalendar) ist ohne
KOReader testbar:

```sh
TZ=Europe/Zurich luajit spec/run.lua     # Unit-Tests
TZ=Europe/Zurich luajit spec/smoke.lua   # Oberfläche mit nachgebauten KOReader-Modulen
```

Benötigt `luajit` und `dkjson` (`apt install luajit lua-dkjson`).

Ungefähre Vorschau der Übersicht als Bild (zusätzlich Pillow und cairosvg):

```sh
PREVIEW_OUT=/tmp/ops TZ=Europe/Zurich luajit spec/smoke.lua
python3 spec/preview.py /tmp/ops-hoch.json docs/bilder/dashboard-hoch.png
python3 spec/preview.py /tmp/ops-quer.json docs/bilder/dashboard-quer.png
```

Aufbau:

```
tolinodash.koplugin/
  _meta.lua, main.lua    Plugin-Einstieg, Menü, Autostart
  config.lua             Einstellungen
  tdash/dashboard.lua    Vollbild-Oberfläche, Gesten, Live-Aktualisierung, Detailansichten
  tdash/overview.lua     Übersicht im Kachel-Stil mit Grafiken
  tdash/draw.lua         Karten, Linien, Balken, Radar-Pfeile
  icons/                 SVG-Symbole (Wetter, Bus, Haus, Flugzeug …)
  tdash/sources.lua      Datenabruf pro Quelle
  tdash/net.lua          HTTP mit Timeouts und Weiterleitungen
  tdash/weather.lua      Open-Meteo / MeteoSchweiz
  tdash/bus.lua          Abfahrtstafel
  tdash/flights.lua      ADS-B-Flugzeuge
  tdash/ical.lua         iCalendar-Parser
  tdash/timeutil.lua     Zeitfunktionen
spec/                    Tests und Testdaten
wecker/                  Android-Helfer-App (Wecken, Startbildschirm)
gehaeuse/                3D-Rahmen (OpenSCAD + STL)
```

## Releases

Ein Tag `v…` (oder *Actions › Release › Run workflow*) baut ein Release mit
`tolinodash.koplugin-….zip` und `tolino-wecker-….apk`. Die App wird mit einem
festen Schlüssel aus dem Repo signiert, damit neue Versionen sich über alte
installieren lassen.

## Lizenz

[MIT](LICENSE). Daten: MeteoSchweiz über Open-Meteo (CC BY 4.0),
transport.opendata.ch, adsb.lol (ODbL), BAFU-Hydrodaten über api.existenz.ch.
Dieses Projekt ist mit keinem dieser Dienste und nicht mit Tolino verbunden.
