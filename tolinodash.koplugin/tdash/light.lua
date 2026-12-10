--[[--
Frontlicht nach Tageslicht. Das Shine 4 hat keinen Lichtsensor, darum
schätzen wir die Helligkeit draussen aus den Wetterdaten:
Sonnenstrahlung (W/m²) von MeteoSchweiz/Open-Meteo, sonst Sonnenauf- und
-untergang.

Wunsch David: dunkel -> Licht aus, sehr hell -> Licht an,
ohne Stromkabel nie Licht.
]]

local M = {}

M.MODES = { "auto", "aus", "an" }
M.LABELS = { auto = "Licht: automatisch", aus = "Licht: immer aus", an = "Licht: immer an" }

local function is_daytime(wd, now)
    local cur = wd and wd.current
    if cur and cur.is_day ~= nil then return cur.is_day == 1 end
    for _, d in ipairs(wd and wd.days or {}) do
        if d.sunrise and d.sunset and now >= d.sunrise - 43200 and now < d.sunset + 43200 then
            return now >= d.sunrise and now < d.sunset
        end
    end
    return nil
end

--- Soll das Licht an sein?
-- @param lc       Einstellungen (cfg.frontlight)
-- @param wd       Wetterdaten (weather.parse) oder nil
-- @param charging true = am Strom
-- @param was_on   letzter Entscheid (für Hysterese)
-- Rückgabe: on (bool), Grund (Text)
function M.decide(lc, wd, now, charging, was_on)
    lc = lc or {}
    if not charging then return false, "ohne Strom" end
    local mode = lc.mode or "auto"
    if mode == "aus" then return false, "immer aus" end
    if mode == "an" then return true, "immer an" end
    local day = is_daytime(wd, now)
    if day == false then return false, "dunkel" end
    local rad = wd and wd.current and wd.current.radiation
    local bright = lc.bright_wm2 or 150
    if rad then
        -- Hysterese: einmal an, erst unter 60 % der Schwelle wieder aus
        local limit = was_on and bright * 0.6 or bright
        if rad >= limit then return true, "hell" end
        return false, "trüb"
    end
    if day == true then return true, "Tag" end
    return was_on and true or false, "unbekannt"
end

return M
