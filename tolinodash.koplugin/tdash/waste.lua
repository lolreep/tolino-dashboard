--[[--
Abfuhrkalender: feste Wochentage, einzelne Daten und optional ein ICS-Link.
]]

local timeutil = require("tdash.timeutil")

local M = {}

local WD = { montag = 1, dienstag = 2, mittwoch = 3, donnerstag = 4, freitag = 5, samstag = 6, sonntag = 7,
             mo = 1, di = 2, mi = 3, ["do"] = 4, fr = 5, sa = 6, so = 7 }

local function weekday_num(v)
    if type(v) == "number" then return v end
    if type(v) == "string" then return WD[v:lower()] end
end

--- "2026-12-19" oder "19.12.2026" -> Tagesbeginn (lokal)
function M.parse_date(s)
    if type(s) ~= "string" then return nil end
    local y, m, d = s:match("^(%d%d%d%d)-(%d%d?)-(%d%d?)")
    if not y then d, m, y = s:match("^(%d%d?)%.(%d%d?)%.(%d%d%d%d)") end
    if not y then return nil end
    return timeutil.local_ts(tonumber(y), tonumber(m), tonumber(d), 0, 0, 0)
end

--- Montag = 1 … Sonntag = 7
local function iso_wday(ts)
    local w = os.date("*t", ts).wday -- Sonntag = 1
    return (w + 5) % 7 + 1
end

--- Alle Abfuhren ab heute: { {day=ts, name=...}, ... } chronologisch
function M.collect(wcfg, now, ics_items)
    wcfg = wcfg or {}
    local from = timeutil.day_start(now)
    local ndays = wcfg.days or 60
    local to = timeutil.add_days(from, ndays)
    local list, seen = {}, {}
    local function add(ts, name)
        if not ts or not name or name == "" then return end
        local d = timeutil.day_start(ts)
        if d < from or d >= to then return end
        local key = d .. "|" .. name
        if seen[key] then return end
        seen[key] = true
        table.insert(list, { day = d, name = name })
    end
    local skip = {}
    for _, s in ipairs(wcfg.skip or {}) do
        local d = M.parse_date(s)
        if d then skip[d] = true end
    end
    for _, w in ipairs(wcfg.weekly or {}) do
        local wd = weekday_num(w.weekday)
        if wd then
            for i = 0, ndays - 1 do
                local d = timeutil.add_days(from, i)
                if iso_wday(d) == wd and not skip[d] then add(d, w.name) end
            end
        end
    end
    for _, e in ipairs(wcfg.dates or {}) do
        local dates = e.dates or { e.date }
        for _, s in ipairs(dates) do add(M.parse_date(s), e.name) end
    end
    for _, it in ipairs(ics_items or {}) do
        add(it.start, it.summary)
    end
    table.sort(list, function(a, b)
        if a.day ~= b.day then return a.day < b.day end
        return a.name < b.name
    end)
    return list
end

--- Je Abfallart nur die nächste Abfuhr, nach Datum sortiert.
function M.next_per_kind(list, limit)
    local out, seen = {}, {}
    for _, e in ipairs(list) do
        if not seen[e.name] then
            seen[e.name] = true
            table.insert(out, e)
            if limit and #out >= limit then break end
        end
    end
    return out
end

--- "Heute", "Morgen", "Mo 14.12."
function M.day_label(day, now)
    local today = timeutil.day_start(now)
    if day == today then return "Heute" end
    if day == timeutil.add_days(today, 1) then return "Morgen" end
    local t = os.date("*t", day)
    return string.format("%s %d.%d.", timeutil.WEEKDAYS_SHORT[t.wday], t.day, t.month)
end

return M
