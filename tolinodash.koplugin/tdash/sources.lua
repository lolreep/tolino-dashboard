--[[--
Holt die Daten aller Quellen und legt sie im gemeinsamen Zustand ab.
Jede Quelle: state[name] = { data = ..., updated = ts, error = text|nil }
]]

local net = require("tdash.net")
local weather = require("tdash.weather")
local bus = require("tdash.bus")
local flights = require("tdash.flights")
local ical = require("tdash.ical")
local timeutil = require("tdash.timeutil")
local ha = require("tdash.homeassistant")
local lake = require("tdash.lake")
local logger = require("logger")

local S = {}

local function set(state, name, data, err, now)
    local slot = state[name] or {}
    state[name] = slot
    if data then
        slot.data = data
        slot.updated = now
        slot.error = nil
    else
        slot.error = err or "Fehler"
        logger.warn("tolinodash:", name, slot.error)
    end
end

function S.weather(cfg, state, now)
    local raw, err = net.get_json(weather.build_url(cfg))
    local data
    if raw then data, err = weather.parse(raw, now) end
    set(state, "weather", data, err, now)
end

function S.bus(cfg, state, now)
    local raw, err = net.get_json(bus.build_url(cfg))
    local data
    if raw then data, err = bus.parse(raw, now) end
    set(state, "bus", data, err, now)
end

local route_cache = {}

function S.flights(cfg, state, now)
    local raw, err = net.get_json(flights.build_url(cfg))
    local data
    if raw then data, err = flights.parse(raw, cfg) end
    if data and cfg.flight_routes and #data > 0 then
        local missing = {}
        for _, f in ipairs(data) do
            if f.callsign and route_cache[f.callsign] == nil then table.insert(missing, f) end
        end
        if #missing > 0 then
            local JSON = require("json")
            local ok, body = pcall(JSON.encode, { planes = flights.route_request(missing) })
            local res = ok and net.get_json("https://api.adsb.lol/api/0/routeset",
                { body = body, accept = "application/json" })
            local map = flights.parse_routes(res)
            for _, f in ipairs(missing) do
                route_cache[f.callsign] = map[f.callsign] or false
            end
        end
        for _, f in ipairs(data) do
            f.route = f.callsign and route_cache[f.callsign] or nil
        end
    end
    set(state, "flights", data, err, now)
end

function S.calendar(cfg, state, now)
    if not cfg.calendars or #cfg.calendars == 0 then
        set(state, "calendar", nil, cfg._config_error or "Kein Kalender eingerichtet (config.local.lua)", now)
        return
    end
    local from = timeutil.day_start(now)
    local to = timeutil.add_days(from, cfg.calendar_days or 7)
    local all, errors = {}, {}
    local prev = state.calendar and state.calendar.by_cal or {}
    local by_cal = {}
    for _, c in ipairs(cfg.calendars) do
        local body, err = net.request(ical.normalize_url(c.url), { accept = "text/calendar" })
        local events
        if body then
            local ok, res = pcall(ical.parse, body)
            if ok then events = res else err = "Kalender unlesbar" end
        end
        if events then
            by_cal[c.name or c.url] = events
        else
            -- alte Daten behalten, falls dieser Kalender gerade nicht erreichbar ist
            by_cal[c.name or c.url] = prev[c.name or c.url]
            table.insert(errors, (c.name or "Kalender") .. ": " .. tostring(err))
        end
    end
    for name, events in pairs(by_cal) do
        local ok, items = pcall(ical.expand, events, from, to, name)
        if ok then
            for _, it in ipairs(items) do table.insert(all, it) end
        end
    end
    table.sort(all, function(a, b)
        if a.start ~= b.start then return a.start < b.start end
        if a.allday ~= b.allday then return a.allday end
        return a.summary < b.summary
    end)
    local have_any = next(by_cal) ~= nil
    set(state, "calendar", have_any and { items = all, from = from } or nil,
        #errors > 0 and table.concat(errors, "; ") or nil, now)
    state.calendar.by_cal = by_cal
    if have_any and #errors > 0 then state.calendar.error = table.concat(errors, "; ") end
end

function S.home(cfg, state, now)
    if not ha.enabled(cfg) then return end
    local prev = state.home and state.home.data or {}
    local values, errs, ok_count = {}, {}, 0
    for _, id in ipairs(ha.entity_ids(cfg)) do
        local raw, err = net.get_json(ha.state_url(cfg, id), { headers = ha.headers(cfg) })
        local st = raw and ha.parse_state(raw)
        if st then
            values[id] = st
            ok_count = ok_count + 1
        else
            values[id] = prev[id] -- letzten Wert behalten
            errs[err or "Fehler"] = true
            -- Server nicht erreichbar: restliche Abfragen sparen
            if err == "offline" or err == "Netzwerkfehler" or err == "Zugriff verweigert"
                or err == "Weiterleitung blockiert" then
                for _, rest in ipairs(ha.entity_ids(cfg)) do
                    if values[rest] == nil then values[rest] = prev[rest] end
                end
                break
            end
        end
    end
    local msgs = {}
    for e in pairs(errs) do table.insert(msgs, e) end
    if ok_count > 0 then
        set(state, "home", values, nil, now)
        if #msgs > 0 then state.home.error = table.concat(msgs, ", ") end
    else
        set(state, "home", nil, #msgs > 0 and ("Home Assistant: " .. table.concat(msgs, ", ")) or nil, now)
    end
end

function S.lake(cfg, state, now)
    if cfg.lake_station == false then return end
    local raw, err = net.get_json(lake.build_url(cfg, cfg.lake_days or 5))
    local data
    if raw then data, err = lake.parse(raw, now, cfg.lake_days or 5) end
    set(state, "lake", data, err, now)
end

--- Abfuhr: feste Termine stehen in der Konfiguration, hier nur der optionale ICS-Link
function S.waste(cfg, state, now)
    local url = cfg.waste and cfg.waste.ics_url
    if not url or url == "" then
        set(state, "waste", { items = {} }, nil, now)
        return
    end
    local body, err = net.request(ical.normalize_url(url), { accept = "text/calendar" })
    local data
    if body then
        local from = timeutil.day_start(now)
        local ok, items = pcall(function()
            return ical.expand(ical.parse(body), from, timeutil.add_days(from, (cfg.waste.days or 60)), "Abfuhr")
        end)
        if ok then data = { items = items } else err = "Abfuhrkalender unlesbar" end
    end
    set(state, "waste", data, err and ("Abfuhr: " .. tostring(err)) or nil, now)
end

return S
