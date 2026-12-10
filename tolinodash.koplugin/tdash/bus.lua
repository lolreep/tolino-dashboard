--[[--
Abfahrten einer Haltestelle über transport.opendata.ch (Daten der SBB-Plattform
opentransportdata.swiss, inkl. Echtzeit-Prognosen).
Ohne KOReader-Abhängigkeiten.
]]

local timeutil = require("tdash.timeutil")

local M = {}

local function urlencode(s)
    return (tostring(s):gsub("[^%w%-_%.~]", function(c)
        return string.format("%%%02X", string.byte(c))
    end))
end

function M.build_url(cfg)
    local url = "https://transport.opendata.ch/v1/stationboard?limit=" .. (cfg.bus_limit or 20)
    if cfg.bus_station_id then
        url = url .. "&id=" .. urlencode(cfg.bus_station_id)
    else
        url = url .. "&station=" .. urlencode(cfg.bus_station)
    end
    return url .. "&showCancelled=1"
end

local function num(v) if type(v) == "number" then return v end end
local function str(v) if type(v) == "string" and v ~= "" then return v end end

--- Liniennummer so, wie sie die Anzeigetafel zeigt (z.B. "1", "S7", "IR 13").
function M.line_label(j)
    local number = str(j.number)
    local cat = str(j.category) or ""
    if cat == "B" or cat == "BUS" or cat == "Bus" or cat == "T" or cat == "NFB" or cat == "NFO" then
        return number or cat
    end
    if number and number:match("^%d%d%d%d+$") then
        -- lange Zugnummern (z.B. 13543) sind keine Liniennummern
        return cat
    end
    if number then
        if cat:match("^[A-Z]$") or cat == "" then
            return cat .. number
        end
        return cat .. " " .. number
    end
    return cat
end

--- Stationboard-Antwort -> Liste von Abfahrten.
function M.parse(data, now)
    if type(data) ~= "table" or type(data.stationboard) ~= "table" then
        return nil, "keine Abfahrtsdaten"
    end
    local list = {}
    for _, j in ipairs(data.stationboard) do
        local stop = type(j.stop) == "table" and j.stop or {}
        local planned = num(stop.departureTimestamp) or timeutil.parse_iso(stop.departure)
        if planned then
            local delay = num(stop.delay) or 0
            local real
            local prog = type(stop.prognosis) == "table" and stop.prognosis or nil
            if prog and str(prog.departure) then
                real = timeutil.parse_iso(prog.departure)
            end
            if not real then real = planned + delay * 60 end
            local delay_min = math.floor((real - planned) / 60 + 0.5)
            local platform = (prog and str(prog.platform)) or str(stop.platform)
            local cancelled = j.cancelled == true or stop.cancelled == true
            -- schon abgefahrene Kurse (mehr als 30 s) ausblenden
            if real >= now - 30 then
                table.insert(list, {
                    line = M.line_label(j),
                    to = str(j.to) or "?",
                    planned = planned,
                    real = real,
                    delay = delay_min,
                    platform = platform,
                    cancelled = cancelled,
                    category = str(j.category),
                })
            end
        end
    end
    table.sort(list, function(a, b) return a.real < b.real end)
    return list
end

--- Nur noch nicht abgefahrene Kurse. Wird beim Zeichnen angewendet, damit
-- auch bei ausgefallener API keine alten Busse als "jetzt" stehen bleiben.
function M.visible(list, now)
    local out = {}
    for _, d in ipairs(list or {}) do
        if d.real and d.real >= now - 30 then table.insert(out, d) end
    end
    return out
end

--- Anzeige wie auf der Haltestellen-Tafel: "0'" -> Bus-Symbol, sonst Minuten.
function M.countdown(dep, now)
    if dep.cancelled then return "fällt aus" end
    local mins = math.floor((dep.real - now) / 60)
    if mins <= 0 then return "jetzt" end
    if mins < 60 then return mins .. "'" end
    return timeutil.hhmm(dep.real)
end

--- Zusätzlicher Hinweis zur Verspätung, z.B. "+3".
function M.delay_label(dep)
    if dep.cancelled or not dep.delay or dep.delay < 1 then return "" end
    return "+" .. dep.delay
end

return M
