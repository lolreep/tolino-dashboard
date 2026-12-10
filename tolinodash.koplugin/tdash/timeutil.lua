--[[--
Zeit-Hilfsfunktionen ohne KOReader-Abhängigkeiten.

Alle "lokalen" Zeiten beziehen sich auf die Zeitzone des Geräts
(auf dem Tolino: Europe/Zurich).
]]

local M = {}

-- Offset der lokalen *Normalzeit* zu UTC in Sekunden (CET: +3600).
local function std_offset()
    -- 2000-01-01 00:00 UTC = 946684800; Januar = sicher keine Sommerzeit
    local t = os.time{ year = 2000, month = 1, day = 1, hour = 0, min = 0, sec = 0, isdst = false }
    return 946684800 - t
end
M._std_offset = std_offset()

--- Epoch für lokale Wanduhrzeit (Sommerzeit wird automatisch bestimmt).
function M.local_ts(y, mo, d, h, mi, s)
    return os.time{ year = y, month = mo, day = d, hour = h or 0, min = mi or 0, sec = s or 0 }
end

--- Epoch für eine UTC-Zeit.
function M.utc_ts(y, mo, d, h, mi, s)
    local t = os.time{ year = y, month = mo, day = d, hour = h or 0, min = mi or 0, sec = s or 0, isdst = false }
    return t + M._std_offset
end

--- ISO 8601 wie "2026-12-10T10:41:00+0100", "...+01:00" oder "...Z" -> Epoch.
function M.parse_iso(str)
    if type(str) ~= "string" then return nil end
    local y, mo, d, h, mi, s, rest = str:match("^(%d%d%d%d)-(%d%d)-(%d%d)[T ](%d%d):(%d%d):?(%d*)(.*)$")
    if not y then return nil end
    s = tonumber(s) or 0
    local base = M.utc_ts(tonumber(y), tonumber(mo), tonumber(d), tonumber(h), tonumber(mi), s)
    rest = rest:gsub("^%.%d+", "")
    if rest == "Z" then return base end
    local sign, oh, om = rest:match("^([%+%-])(%d%d):?(%d%d)$")
    if sign then
        local off = tonumber(oh) * 3600 + tonumber(om) * 60
        if sign == "+" then return base - off else return base + off end
    end
    -- ohne Zeitzone: lokale Zeit
    return M.local_ts(tonumber(y), tonumber(mo), tonumber(d), tonumber(h), tonumber(mi), s)
end

--- Mitternacht (lokal) des Tages von ts.
function M.day_start(ts)
    local t = os.date("*t", ts)
    return M.local_ts(t.year, t.month, t.day, 0, 0, 0)
end

--- ts + n Kalendertage (DST-sicher), Ergebnis = Mitternacht lokal.
function M.add_days(ts, n)
    local t = os.date("*t", ts)
    return M.local_ts(t.year, t.month, t.day + n, 0, 0, 0)
end

M.WEEKDAYS = { "Sonntag", "Montag", "Dienstag", "Mittwoch", "Donnerstag", "Freitag", "Samstag" }
M.WEEKDAYS_SHORT = { "So", "Mo", "Di", "Mi", "Do", "Fr", "Sa" }
M.MONTHS = { "Januar", "Februar", "März", "April", "Mai", "Juni", "Juli",
             "August", "September", "Oktober", "November", "Dezember" }

function M.hhmm(ts)
    return os.date("%H:%M", ts)
end

function M.long_date(ts)
    local t = os.date("*t", ts)
    return string.format("%s, %d. %s", M.WEEKDAYS[t.wday], t.day, M.MONTHS[t.month])
end

--- "Heute", "Morgen" oder "Fr, 12.12."
function M.day_label(ts, now)
    local d = M.day_start(ts)
    local today = M.day_start(now)
    if d == today then return "Heute" end
    if d == M.add_days(today, 1) then return "Morgen" end
    local t = os.date("*t", ts)
    return string.format("%s, %d.%d.", M.WEEKDAYS_SHORT[t.wday], t.day, t.month)
end

return M
