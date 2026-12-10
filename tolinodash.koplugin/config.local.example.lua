-- Kopiere diese Datei nach config.local.lua und trage deine Werte ein.
-- config.local.lua wird nicht ins Git eingecheckt.
-- Alles aus config.lua lässt sich hier überschreiben.
return {
    -- Standort (Koordinaten z.B. per Rechtsklick in map.geo.admin.ch)
    -- lat = 47.3769, lon = 8.5417, place_name = "Zürich",
    -- bus_station = "Zürich, Bellevue",
    -- lake_station = 2209, lake_title = "Zürichsee", lake_name = "Zürich",

    calendars = {
        { name = "Privat", url = "webcal://p00-caldav.icloud.com/published/2/HIER_DEIN_LINK" },
    },

    -- Home Assistant (optional). Token: in Home Assistant unten links auf dein
    -- Profil > Sicherheit > "Langlebige Zugangs-Token" > Token erstellen.
    homeassistant = {
        url = "http://192.168.1.50:8123",   -- interne Adresse, ohne / am Ende
        token = "HIER_DEIN_TOKEN",
        -- Aussentemperatur der eigenen Wetterstation (erscheint im Wetter-Bereich)
        outdoor_temp = "sensor.wetterstation_temperatur",
        outdoor_humidity = nil,
        groups = {
            { title = "Wohnung", entities = {
                { id = "sensor.wohnzimmer_temperatur", label = "Wohnzimmer" },
                { id = "sensor.schlafzimmer_temperatur", label = "Schlafzimmer" },
            } },
            { title = "Wetterstation", entities = {
                { id = "sensor.wetterstation_wind", label = "Wind" },
                { id = "sensor.wetterstation_regen_heute", label = "Regen heute" },
            } },
            { title = "Energie", entities = {
                { id = "sensor.netzbezug_leistung", label = "Netzbezug" },
                { id = "sensor.pv_leistung", label = "Solar" },
                { id = "sensor.energie_heute", label = "Heute" },
            } },
        },
    },
}
