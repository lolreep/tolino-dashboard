--[[--
Minimaler iCalendar-Parser (RFC 5545) für Kalender-Abos (iCloud "Öffentlicher Kalender").

Unterstützt:
- einmalige und ganztägige Termine
- RRULE mit FREQ DAILY/WEEKLY/MONTHLY/YEARLY, INTERVAL, COUNT, UNTIL,
  BYDAY (auch "2TU", "-1FR"), BYMONTHDAY, BYMONTH
- EXDATE und geänderte Einzeltermine (RECURRENCE-ID)
- Zeiten in UTC ("Z"), Gerätezeit und mit TZID: über die VTIMEZONE-
  Definitionen der Datei oder eingebaute Regeln für gängige Zonen
  (siehe tz.lua). Unbekannte Zonen gelten als Gerätezeit.

Ohne KOReader-Abhängigkeiten.
]]

local timeutil = require("tdash.timeutil")
local tz = require("tdash.tz")

local M = {}

local WD = { SU = 1, MO = 2, TU = 3, WE = 4, TH = 5, FR = 6, SA = 7 }

local function unescape(s)
    return (s:gsub("\\[nN]", " "):gsub("\\([,;\\])", "%1"))
end

--- Zeilen entfalten und in {name, params, value} zerlegen.
local function lines(text)
    text = text:gsub("\r\n", "\n"):gsub("\r", "\n")
    text = text:gsub("\n[ \t]", "")
    local out = {}
    for line in text:gmatch("[^\n]+") do
        local head, value = line:match("^([^:]+):(.*)$")
        if head then
            local name, rest = head:match("^([^;]+)(.*)$")
            local params = {}
            for k, v in rest:gmatch(";([^=;]+)=([^;]*)") do
                params[k:upper()] = v:gsub('^"(.*)"$', "%1")
            end
            table.insert(out, { name = name:upper(), params = params, value = value })
        end
    end
    return out
end

--- "20261210T083000Z" / "20261210T083000" / "20261210" -> Datumsfelder
function M.parse_dt(value, params)
    params = params or {}
    local y, mo, d = value:match("^(%d%d%d%d)(%d%d)(%d%d)")
    if not y then return nil end
    local dt = { y = tonumber(y), m = tonumber(mo), d = tonumber(d), h = 0, mi = 0, s = 0 }
    local h, mi, s, z = value:match("T(%d%d)(%d%d)(%d%d)(Z?)")
    if h and params.VALUE ~= "DATE" then
        dt.h, dt.mi, dt.s = tonumber(h), tonumber(mi), tonumber(s)
        dt.utc = (z == "Z")
        if not dt.utc then dt.tzid = params.TZID end
    else
        dt.allday = true
    end
    return dt
end

--- Datumsfelder -> Epoch
-- @param zones VTIMEZONE-Regeln der Datei (optional)
function M.dt_ts(dt, zones)
    if dt.utc then
        return timeutil.utc_ts(dt.y, dt.m, dt.d, dt.h, dt.mi, dt.s)
    end
    if dt.tzid and not dt.allday then
        local rule = tz.resolve(dt.tzid, zones)
        if type(rule) == "table" then return tz.wall_to_epoch(rule, dt) end
    end
    return timeutil.local_ts(dt.y, dt.m, dt.d, dt.h, dt.mi, dt.s)
end

local function parse_duration(v)
    local sign, rest = v:match("^([%+%-]?)P(.*)$")
    if not rest then return nil end
    local total = 0
    total = total + (tonumber(rest:match("(%d+)W")) or 0) * 7 * 86400
    total = total + (tonumber(rest:match("(%d+)D")) or 0) * 86400
    local tpart = rest:match("T(.*)$") or ""
    total = total + (tonumber(tpart:match("(%d+)H")) or 0) * 3600
    total = total + (tonumber(tpart:match("(%d+)M")) or 0) * 60
    total = total + (tonumber(tpart:match("(%d+)S")) or 0)
    if sign == "-" then total = -total end
    return total
end

local function parse_rrule(v)
    local r = {}
    for k, val in v:gmatch("([^=;]+)=([^;]*)") do
        r[k:upper()] = val
    end
    local rule = {
        freq = r.FREQ,
        interval = tonumber(r.INTERVAL) or 1,
        count = tonumber(r.COUNT),
    }
    if r.UNTIL then
        local u = M.parse_dt(r.UNTIL)
        if u then
            if u.allday then u.h, u.mi, u.s = 23, 59, 59 end
            rule["until"] = M.dt_ts(u)
        end
    end
    if r.BYDAY then
        rule.byday = {}
        for item in r.BYDAY:gmatch("[^,]+") do
            local n, wd = item:match("^([%+%-]?%d*)(%a%a)$")
            if wd and WD[wd:upper()] then
                table.insert(rule.byday, { n = tonumber(n), wday = WD[wd:upper()] })
            end
        end
    end
    if r.BYMONTHDAY then
        rule.bymonthday = {}
        for item in r.BYMONTHDAY:gmatch("[^,]+") do
            table.insert(rule.bymonthday, tonumber(item))
        end
    end
    if r.BYMONTH then
        rule.bymonth = {}
        for item in r.BYMONTH:gmatch("[^,]+") do
            rule.bymonth[tonumber(item)] = true
        end
    end
    return rule
end

--- Text einer .ics-Datei -> Liste von VEVENT-Tabellen.
function M.parse(text)
    local events = {}
    local ls = lines(text)
    local zones = tz.parse_vtimezones(ls)
    events.zones = zones
    local cur
    for _, l in ipairs(ls) do
        if l.name == "BEGIN" and l.value:upper() == "VEVENT" then
            cur = { exdates = {} }
        elseif l.name == "END" and l.value:upper() == "VEVENT" then
            if cur and cur.start then table.insert(events, cur) end
            cur = nil
        elseif cur then
            if l.name == "SUMMARY" then cur.summary = unescape(l.value)
            elseif l.name == "LOCATION" then cur.location = unescape(l.value)
            elseif l.name == "UID" then cur.uid = l.value
            elseif l.name == "STATUS" then cur.status = l.value:upper()
            elseif l.name == "DTSTART" then cur.start = M.parse_dt(l.value, l.params)
            elseif l.name == "DTEND" then cur.dtend = M.parse_dt(l.value, l.params)
            elseif l.name == "DURATION" then cur.duration = parse_duration(l.value)
            elseif l.name == "RRULE" then cur.rrule = parse_rrule(l.value)
            elseif l.name == "RECURRENCE-ID" then cur.recurrence_id = M.parse_dt(l.value, l.params)
            elseif l.name == "EXDATE" then
                for v in l.value:gmatch("[^,]+") do
                    local dt = M.parse_dt(v, l.params)
                    if dt then cur.exdates[M.dt_ts(dt, zones)] = true end
                end
            end
        end
    end
    return events
end

-- Tagesarithmetik über "Mittag" (DST-sicher)
local function date_add(y, m, d, days)
    local t = os.date("*t", os.time{ year = y, month = m, day = d + days, hour = 12 })
    return t.year, t.month, t.day
end

local function wday_of(y, m, d)
    return os.date("*t", os.time{ year = y, month = m, day = d, hour = 12 }).wday
end

local function days_in_month(y, m)
    return os.date("*t", os.time{ year = y, month = m + 1, day = 0, hour = 12 }).day
end

local function with_date(start, y, m, d)
    return { y = y, m = m, d = d, h = start.h, mi = start.mi, s = start.s, utc = start.utc,
             allday = start.allday, tzid = start.tzid }
end

--- Tage eines Monats, die auf BYDAY / BYMONTHDAY passen.
local function month_days(rule, y, m, default_day)
    local days = {}
    local dim = days_in_month(y, m)
    if rule.bymonthday then
        for _, md in ipairs(rule.bymonthday) do
            local d = md > 0 and md or (dim + md + 1)
            if d >= 1 and d <= dim then table.insert(days, d) end
        end
    elseif rule.byday then
        for _, bd in ipairs(rule.byday) do
            local matches = {}
            for d = 1, dim do
                if wday_of(y, m, d) == bd.wday then table.insert(matches, d) end
            end
            if bd.n then
                local idx = bd.n > 0 and bd.n or (#matches + bd.n + 1)
                if matches[idx] then table.insert(days, matches[idx]) end
            else
                for _, d in ipairs(matches) do table.insert(days, d) end
            end
        end
    elseif default_day <= dim then
        table.insert(days, default_day)
    end
    table.sort(days)
    return days
end

--- Alle Startzeitpunkte (Datumsfelder) einer Serie bis `to_ts`.
local function occurrences(ev, to_ts, zones)
    local rule, s = ev.rrule, ev.start
    local out = {}
    local first_ts = M.dt_ts(s, zones)
    local n = 0
    local guard = 0

    local function emit(dt)
        local ts = M.dt_ts(dt, zones)
        if ts < first_ts then return true end
        if rule["until"] and ts > rule["until"] then return false end
        if ts > to_ts then return false end
        n = n + 1
        if rule.count and n > rule.count then return false end
        table.insert(out, { dt = dt, ts = ts })
        return true
    end

    local interval = math.max(1, rule.interval or 1)
    if rule.freq == "DAILY" then
        local y, m, d = s.y, s.m, s.d
        while guard < 5000 do
            guard = guard + 1
            if not (rule.bymonth and not rule.bymonth[m]) then
                if not emit(with_date(s, y, m, d)) then break end
            elseif M.dt_ts(with_date(s, y, m, d), zones) > to_ts then
                break
            end
            y, m, d = date_add(y, m, d, interval)
        end
    elseif rule.freq == "WEEKLY" then
        local wdays = {}
        if rule.byday and #rule.byday > 0 then
            for _, bd in ipairs(rule.byday) do table.insert(wdays, bd.wday) end
        else
            wdays = { wday_of(s.y, s.m, s.d) }
        end
        -- Montag als Wochenbeginn: Offset 0..6
        local function off(wd) return (wd + 5) % 7 end
        table.sort(wdays, function(a, b) return off(a) < off(b) end)
        local wy, wm, wd = date_add(s.y, s.m, s.d, -off(wday_of(s.y, s.m, s.d)))
        local stop = false
        while not stop and guard < 5000 do
            guard = guard + 1
            for _, w in ipairs(wdays) do
                local y, m, d = date_add(wy, wm, wd, off(w))
                if not emit(with_date(s, y, m, d)) then stop = true break end
            end
            wy, wm, wd = date_add(wy, wm, wd, 7 * interval)
        end
    elseif rule.freq == "MONTHLY" then
        local y, m = s.y, s.m
        local stop = false
        while not stop and guard < 2000 do
            guard = guard + 1
            for _, d in ipairs(month_days(rule, y, m, s.d)) do
                if not emit(with_date(s, y, m, d)) then stop = true break end
            end
            if M.dt_ts(with_date(s, y, m, 1), zones) > to_ts then break end
            m = m + interval
            while m > 12 do m = m - 12; y = y + 1 end
        end
    elseif rule.freq == "YEARLY" then
        local y = s.y
        local months = {}
        if rule.bymonth then
            for mo = 1, 12 do if rule.bymonth[mo] then table.insert(months, mo) end end
        else
            months = { s.m }
        end
        local stop = false
        while not stop and guard < 500 do
            guard = guard + 1
            for _, mo in ipairs(months) do
                for _, d in ipairs(month_days(rule, y, mo, s.d)) do
                    if not emit(with_date(s, y, mo, d)) then stop = true break end
                end
                if stop then break end
            end
            if y > os.date("*t", to_ts).year then break end
            y = y + interval
        end
    else
        emit(s)
    end
    return out
end

--- Termine im Zeitfenster [from_ts, to_ts) als flache, sortierte Liste.
-- @param events Ergebnis von M.parse (gerne mehrere Kalender zusammengeführt)
function M.expand(events, from_ts, to_ts, cal_name)
    local zones = events.zones
    local overrides = {}
    for _, ev in ipairs(events) do
        if ev.recurrence_id and ev.uid then
            overrides[ev.uid .. "@" .. M.dt_ts(ev.recurrence_id, zones)] = true
        end
    end

    local out = {}
    for _, ev in ipairs(events) do
        if ev.status ~= "CANCELLED" then
            local start_ts = M.dt_ts(ev.start, zones)
            local dur
            if ev.dtend then
                dur = M.dt_ts(ev.dtend, zones) - start_ts
            elseif ev.duration then
                dur = ev.duration
            elseif ev.start.allday then
                dur = 86400
            else
                dur = 0
            end

            local starts
            if ev.rrule and ev.rrule.freq and not ev.recurrence_id then
                starts = occurrences(ev, to_ts, zones)
            else
                starts = { { dt = ev.start, ts = start_ts } }
            end

            for _, o in ipairs(starts) do
                local s_ts = o.ts
                local skip = ev.exdates[s_ts]
                    or (not ev.recurrence_id and ev.uid and overrides[ev.uid .. "@" .. s_ts])
                if not skip then
                    local e_ts
                    if ev.start.allday then
                        -- ganze Tage über lokale Mitternacht rechnen (DST-sicher)
                        local days = math.max(1, math.floor(dur / 86400 + 0.5))
                        local y, m, d = date_add(o.dt.y, o.dt.m, o.dt.d, days)
                        e_ts = timeutil.local_ts(y, m, d)
                    else
                        e_ts = s_ts + dur
                    end
                    local overlaps = (e_ts > from_ts or (e_ts == s_ts and s_ts >= from_ts)) and s_ts < to_ts
                    if overlaps then
                        table.insert(out, {
                            start = s_ts,
                            ["end"] = e_ts,
                            allday = ev.start.allday or false,
                            summary = ev.summary or "(ohne Titel)",
                            location = ev.location,
                            calendar = cal_name,
                        })
                    end
                end
            end
        end
    end

    table.sort(out, function(a, b)
        if a.start ~= b.start then return a.start < b.start end
        if a.allday ~= b.allday then return a.allday end
        return a.summary < b.summary
    end)
    return out
end

--- Termine nach Tagen gruppieren: { {day = ts, items = {...}}, ... }
-- Mehrtägige Termine erscheinen an jedem Tag.
function M.group_by_day(items, from_ts, days)
    local groups = {}
    for i = 0, days - 1 do
        local d0 = timeutil.add_days(from_ts, i)
        local d1 = timeutil.add_days(from_ts, i + 1)
        local g = { day = d0, items = {} }
        for _, it in ipairs(items) do
            if it.start < d1 and (it["end"] > d0 or (it["end"] == it.start and it.start >= d0)) then
                table.insert(g.items, it)
            end
        end
        table.insert(groups, g)
    end
    return groups
end

--- "webcal://" -> "https://"
function M.normalize_url(url)
    return (url:gsub("^webcals?://", "https://"))
end

return M
