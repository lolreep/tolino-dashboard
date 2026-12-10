--[[--
Einstellungen des Haus-Dashboards.

Diese Datei kannst du vor dem Kopieren aufs Tolino anpassen.
Werte, die du im Dashboard-Menü änderst, werden zusätzlich in
koreader/settings/tolinodash.lua gespeichert und haben Vorrang.
]]

return {
    -- Standort für Wetter und Flugzeuge. Beispielwerte (Bahnhof Romanshorn):
    -- trage deine eigenen am besten in config.local.lua ein, dann überschreibt
    -- ein Update sie nicht. Koordinaten z.B. per Rechtsklick in map.geo.admin.ch.
    lat = 47.5655,
    lon = 9.3794,
    place_name = "Romanshorn",

    -- Wetter: MeteoSchweiz ICON-CH1/CH2 über Open-Meteo.
    -- Alternativen: "meteoswiss_icon_ch1" (1 km, 33 h) oder "meteoswiss_icon_ch2" (2 km, 5 Tage)
    weather_model = "meteoswiss_icon_seamless",

    -- Bushaltestelle wie in der SBB-App geschrieben.
    -- Optional die Haltestellen-Nummer (DiDok/UIC) in bus_station_id, dann ist es eindeutig.
    bus_station = "Romanshorn, Bahnhof",
    bus_station_id = nil,
    bus_limit = 20,

    -- Flugzeuge
    flight_provider = "adsblol",   -- oder "airplaneslive"
    flight_radius_km = 20,        -- auch per langem Drücken umschaltbar (5–50 km)
    flight_max_alt_ft = nil,       -- z.B. 20000, um Überflüge in Reiseflughöhe auszublenden
    flight_routes = true,          -- Herkunft/Ziel nachschlagen (adsb.lol)

    -- Kalender: iCloud -> Kalender teilen -> "Öffentlicher Kalender" -> Link kopieren.
    -- webcal://... Links funktionieren direkt.
    calendars = {
        -- { name = "Privat", url = "webcal://p00-caldav.icloud.com/published/2/XXXX" },
    },
    calendar_days = 7,

    -- Home Assistant: URL und Token gehören in config.local.lua (siehe
    -- config.local.example.lua), nicht hierher.
    homeassistant = nil,

    -- Seepegel (BAFU-Station über api.existenz.ch). 2032 = Bodensee bei
    -- Romanshorn. Stationsnummern: hydrodaten.admin.ch. false schaltet den Pegel ab.
    lake_station = 2032,
    lake_title = "Bodensee",
    lake_name = "Romanshorn",
    lake_days = 5,

    -- Abfuhrkalender. Viele Gemeinden haben keinen ICS-Link, darum lassen sich
    -- Termine von Hand eintragen. Beispiel:
    --   weekly = { { name = "Kehricht", weekday = "Montag" } },
    --   dates  = { { name = "Papier + Karton", dates = { "2027-01-16", "2027-03-13" } } },
    -- Einen ICS-Link (falls vorhanden) als ics_url eintragen.
    -- Ohne Einträge zeigt die Kachel "Keine Abfuhrdaten".
    waste = {
        weekly = {},
        dates = {},
        skip = {},       -- Feiertage ohne Abfuhr, z.B. { "2027-04-05" }
        ics_url = nil,
        days = 70,       -- so weit im Voraus suchen
    },

    -- "abwechselnd" (Zitat und Mundart-Wort im Wechsel), "zitat" oder "wort"
    daily_text = "abwechselnd",

    -- Ausrichtung: "hoch" oder "quer". Im Dashboard per langem Drücken
    -- umschaltbar (wird gespeichert). "Umdrehen" dreht um 180°.
    -- Drehwerte von KOReader auf dem Tolino Shine 4: hoch = 0, quer = 3.
    orientation = "hoch",
    rot_hoch = 0,
    rot_quer = 3,

    -- Frontlicht (das Tolino hat keinen Lichtsensor; die Helligkeit draussen
    -- kommt aus den Wetterdaten):
    --   mode "auto": nachts aus, bei viel Sonnenlicht an, sonst aus
    --        "aus" / "an": fest; "nie_steuern": Dashboard fasst das Licht nicht an
    --   Ohne Stromkabel ist das Licht immer aus.
    --   bright_wm2: ab dieser Sonnenstrahlung (W/m²) gilt es als "sehr hell"
    --   level: Helligkeit in Prozent, wenn das Licht an ist
    frontlight = { mode = "auto", bright_wm2 = 150, level = 40 },

    -- Aktualisierung in Sekunden
    refresh = {
        tick = 15,        -- wie oft geprüft wird, was fällig ist
        home = 60,
        bus = 30,
        flights = 15,
        weather = 1800,
        calendar = 900,
        lake = 1800,
        waste = 21600,
    },

    -- Nach so vielen Teil-Aktualisierungen den Bildschirm einmal komplett
    -- neu zeichnen (gegen Schlieren auf E-Ink).
    full_refresh_every = 10,
    -- und spätestens alle so viele Minuten (0 = aus)
    full_refresh_minutes = 3,

    -- Dashboard beim Start von KOReader automatisch öffnen
    autostart = true,

    -- Bildschirm nie ausschalten, solange das Dashboard offen ist
    -- (gilt nur im Live-Modus, also am Strom)
    keep_screen_on = true,

    -- Stromsparen ohne Kabel:
    --   "auto": am Strom live, ohne Strom Sparmodus
    --   "live": immer live (Akku hält nur wenige Tage)
    --   "eco":  immer Sparmodus
    power_mode = "auto",

    -- Im Sparmodus schläft das Tolino. Es zeigt dann sein Schlafbild, und dort
    -- legen wir jeweils das aktuelle Dashboard ab. Der Dateiname hängt von
    -- Modell/Firmware ab (siehe README, "Schlafbild testen").
    sleep_image_path = "/sdcard/suspend_others.jpg",
}
