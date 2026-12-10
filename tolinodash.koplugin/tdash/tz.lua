--[[--
Zeitzonen für Kalendertermine (TZID), ohne Zeitzonen-Datenbank.

Quellen, in dieser Reihenfolge:
1. Zonen mit den gleichen Regeln wie die Gerätezeit (Mitteleuropa): als
   Gerätezeit rechnen, das ist exakt.
2. VTIMEZONE-Definitionen aus der .ics-Datei (iCloud liefert sie mit).
3. Eingebaute Regeln für gängige Zonen.
Unbekannte Zonen werden als Gerätezeit behandelt.

Eine Regel: { std = Sekunden, dst = Sekunden|nil,
              start = {m, n, wday, h, mi}, stop = {m, n, wday, h, mi} }
start/stop sind die lokalen Wanduhrzeiten direkt vor dem Wechsel.
n = 1..5 oder -1 (letzter), wday 1 = Sonntag.
]]

local timeutil = require("tdash.timeutil")

local M = {}

local H = 3600
local EU = function(std)
    -- EU: letzter Sonntag im März 01:00 UTC bis letzter Sonntag im Oktober 01:00 UTC
    local start_h = 1 + std / H
    return { std = std, dst = std + H,
             start = { 3, -1, 1, start_h, 0 }, stop = { 10, -1, 1, start_h + 1, 0 } }
end
local US = function(std)
    return { std = std, dst = std + H, start = { 3, 2, 1, 2, 0 }, stop = { 11, 1, 1, 2, 0 } }
end
local FIXED = function(off) return { std = off } end

-- Gleiche Regeln wie Europe/Zurich: können exakt als Gerätezeit gerechnet werden.
M.DEVICE_LIKE = {}
for _, z in ipairs({ "Europe/Zurich", "Europe/Berlin", "Europe/Vienna", "Europe/Paris", "Europe/Rome",
        "Europe/Amsterdam", "Europe/Brussels", "Europe/Madrid", "Europe/Luxembourg", "Europe/Monaco",
        "Europe/Vaduz", "Europe/Stockholm", "Europe/Oslo", "Europe/Copenhagen", "Europe/Prague",
        "Europe/Warsaw", "Europe/Budapest", "Europe/Bratislava", "Europe/Ljubljana", "Europe/Zagreb",
        "Europe/Belgrade", "Europe/Malta", "Europe/Andorra", "Europe/San_Marino", "Europe/Vatican",
        "CET", "MET", "W. Europe Standard Time", "Central Europe Standard Time",
        "Romance Standard Time", "Central European Standard Time" }) do
    M.DEVICE_LIKE[z] = true
end

M.BUILTIN = {
    ["UTC"] = FIXED(0), ["Etc/UTC"] = FIXED(0), ["GMT"] = FIXED(0), ["Etc/GMT"] = FIXED(0),
    ["Europe/London"] = EU(0), ["Europe/Dublin"] = EU(0), ["Europe/Lisbon"] = EU(0),
    ["GMT Standard Time"] = EU(0),
    ["Europe/Helsinki"] = EU(2 * H), ["Europe/Athens"] = EU(2 * H), ["Europe/Kiev"] = EU(2 * H),
    ["Europe/Kyiv"] = EU(2 * H), ["Europe/Bucharest"] = EU(2 * H), ["Europe/Sofia"] = EU(2 * H),
    ["Europe/Riga"] = EU(2 * H), ["Europe/Tallinn"] = EU(2 * H), ["Europe/Vilnius"] = EU(2 * H),
    ["FLE Standard Time"] = EU(2 * H), ["GTB Standard Time"] = EU(2 * H),
    ["Europe/Istanbul"] = FIXED(3 * H), ["Europe/Moscow"] = FIXED(3 * H),
    ["America/New_York"] = US(-5 * H), ["Eastern Standard Time"] = US(-5 * H),
    ["America/Toronto"] = US(-5 * H),
    ["America/Chicago"] = US(-6 * H), ["Central Standard Time"] = US(-6 * H),
    ["America/Denver"] = US(-7 * H), ["Mountain Standard Time"] = US(-7 * H),
    ["America/Phoenix"] = FIXED(-7 * H),
    ["America/Los_Angeles"] = US(-8 * H), ["Pacific Standard Time"] = US(-8 * H),
    ["America/Vancouver"] = US(-8 * H),
    ["Asia/Dubai"] = FIXED(4 * H), ["Asia/Kolkata"] = FIXED(5.5 * H), ["Asia/Calcutta"] = FIXED(5.5 * H),
    ["Asia/Bangkok"] = FIXED(7 * H), ["Asia/Singapore"] = FIXED(8 * H), ["Asia/Shanghai"] = FIXED(8 * H),
    ["Asia/Hong_Kong"] = FIXED(8 * H), ["Asia/Tokyo"] = FIXED(9 * H), ["Asia/Seoul"] = FIXED(9 * H),
}

local function parse_offset(v)
    local sign, hh, mm = (v or ""):match("^([%+%-])(%d%d)(%d%d)")
    if not sign then return nil end
    local off = tonumber(hh) * H + tonumber(mm) * 60
    return sign == "-" and -off or off
end

local WD = { SU = 1, MO = 2, TU = 3, WE = 4, TH = 5, FR = 6, SA = 7 }

-- Wechselregel aus DTSTART + RRULE einer STANDARD/DAYLIGHT-Komponente
local function transition(comp)
    local h, mi = (comp.dtstart or ""):match("T(%d%d)(%d%d)")
    local rr = comp.rrule or ""
    local month = tonumber(rr:match("BYMONTH=(%d+)"))
    local n, wd = rr:match("BYDAY=([%+%-]?%d+)(%u%u)")
    if not (month and n and WD[wd]) then return nil end
    return { month, tonumber(n), WD[wd], tonumber(h) or 0, tonumber(mi) or 0 }
end

--- VTIMEZONE-Blöcke aus bereits entfalteten Zeilen ({name, params, value}).
function M.parse_vtimezones(lines)
    local zones = {}
    local cur, comp
    for _, l in ipairs(lines) do
        if l.name == "BEGIN" and l.value:upper() == "VTIMEZONE" then
            cur = { comps = {} }
        elseif cur and l.name == "BEGIN" and (l.value:upper() == "STANDARD" or l.value:upper() == "DAYLIGHT") then
            comp = { kind = l.value:upper() }
        elseif cur and comp and l.name == "END" and l.value:upper() == comp.kind then
            table.insert(cur.comps, comp)
            comp = nil
        elseif cur and l.name == "END" and l.value:upper() == "VTIMEZONE" then
            if cur.tzid then zones[cur.tzid] = M.rule_from_vtimezone(cur) end
            cur = nil
        elseif comp then
            if l.name == "DTSTART" then comp.dtstart = l.value
            elseif l.name == "TZOFFSETTO" then comp.to = parse_offset(l.value)
            elseif l.name == "TZOFFSETFROM" then comp.from = parse_offset(l.value)
            elseif l.name == "RRULE" then comp.rrule = l.value:upper() end
        elseif cur and l.name == "TZID" then
            cur.tzid = l.value
        end
    end
    return zones
end

function M.rule_from_vtimezone(z)
    -- jeweils die neueste STANDARD- und DAYLIGHT-Komponente nehmen
    local std, dst
    for _, c in ipairs(z.comps) do
        if c.kind == "STANDARD" and (not std or (c.dtstart or "") > (std.dtstart or "")) then std = c end
        if c.kind == "DAYLIGHT" and (not dst or (c.dtstart or "") > (dst.dtstart or "")) then dst = c end
    end
    if not std or not std.to then return nil end
    if not dst or not dst.to or not dst.rrule or not std.rrule then
        return { std = std.to }
    end
    local start, stop = transition(dst), transition(std)
    if not start or not stop then return { std = std.to } end
    return { std = std.to, dst = dst.to, start = start, stop = stop }
end

--- Regel für eine TZID. Rückgabe: "local" | Regel | nil (unbekannt)
function M.resolve(tzid, zones)
    if not tzid then return "local" end
    tzid = tzid:gsub('^"(.*)"$', "%1")
    if M.DEVICE_LIKE[tzid] then return "local" end
    if zones and zones[tzid] then return zones[tzid] end
    if M.BUILTIN[tzid] then return M.BUILTIN[tzid] end
    -- iCloud/Outlook schreiben manchmal Pfade wie "/freeassociation.sourceforge.net/Europe/Berlin"
    local tail = tzid:match("(%a+/[%a_]+)$")
    if tail and tail ~= tzid then return M.resolve(tail, zones) end
    return nil
end

-- Tag des n-ten Wochentags im Monat (n = -1: letzter)
local function nth_wday(y, m, n, wday)
    if n > 0 then
        local first = os.date("!*t", timeutil.utc_ts(y, m, 1, 12)).wday
        return 1 + (wday - first) % 7 + (n - 1) * 7
    end
    local dim = os.date("!*t", timeutil.utc_ts(y, m + 1, 0, 12)).day
    local last = os.date("!*t", timeutil.utc_ts(y, m, dim, 12)).wday
    return dim - (last - wday) % 7
end

--- Wanduhrzeit (Felder y,m,d,h,mi,s) in Zone `rule` -> Epoch
function M.wall_to_epoch(rule, f)
    local naive = timeutil.utc_ts(f.y, f.m, f.d, f.h, f.mi, f.s)
    if not rule.dst then return naive - rule.std end
    local s, e = rule.start, rule.stop
    local start_utc = timeutil.utc_ts(f.y, s[1], nth_wday(f.y, s[1], s[2], s[3]), s[4], s[5], 0) - rule.std
    local stop_utc = timeutil.utc_ts(f.y, e[1], nth_wday(f.y, e[1], e[2], e[3]), e[4], e[5], 0) - rule.dst
    local t = naive - rule.std
    local in_dst
    if start_utc < stop_utc then
        in_dst = t >= start_utc and t < stop_utc
    else -- Südhalbkugel
        in_dst = t >= start_utc or t < stop_utc
    end
    if in_dst then return naive - rule.dst end
    return t
end

M._nth_wday = nth_wday

return M
