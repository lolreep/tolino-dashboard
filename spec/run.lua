-- Tests für die reinen Logik-Module (ohne KOReader).
-- Aufruf aus dem Repo-Root:  TZ=Europe/Zurich luajit spec/run.lua
package.path = "tolinodash.koplugin/?.lua;spec/?.lua;" .. package.path

local json = require("dkjson")
local timeutil = require("tdash.timeutil")
local weather = require("tdash.weather")
local bus = require("tdash.bus")
local flights = require("tdash.flights")
local ical = require("tdash.ical")
local ha = require("tdash.homeassistant")
local urlutil = require("tdash.urlutil")
local tz = require("tdash.tz")
local lake = require("tdash.lake")
local waste = require("tdash.waste")
local daily = require("tdash.daily")
local light = require("tdash.light")

local passed, failed = 0, 0
local function test(name, fn)
    local ok, err = pcall(fn)
    if ok then passed = passed + 1 else failed = failed + 1; print("FAIL " .. name .. ": " .. tostring(err)) end
end
local function eq(a, b, msg)
    if a ~= b then error((msg or "") .. " erwartet " .. tostring(b) .. ", war " .. tostring(a), 2) end
end
local function readfile(p) local f = assert(io.open(p)); local s = f:read("*a"); f:close(); return s end

-- timeutil ---------------------------------------------------------------
test("utc_ts", function() eq(timeutil.utc_ts(2026, 12, 10, 9, 41, 0), 1796895660) end)
test("parse_iso +0100", function() eq(timeutil.parse_iso("2026-12-10T10:41:00+0100"), 1796895660) end)
test("parse_iso Z", function() eq(timeutil.parse_iso("2026-12-10T09:41:00Z"), 1796895660) end)
test("parse_iso +02:00 Sommer", function() eq(timeutil.parse_iso("2026-07-01T12:00:00+02:00"), timeutil.utc_ts(2026, 7, 1, 10, 0, 0)) end)
test("local_ts Winter = UTC+1", function() eq(timeutil.local_ts(2026, 12, 10, 10, 41, 0), 1796895660) end)
test("local_ts Sommer = UTC+2", function() eq(timeutil.local_ts(2026, 7, 1, 12, 0, 0), timeutil.utc_ts(2026, 7, 1, 10, 0, 0)) end)
test("day_label", function()
    local now = timeutil.local_ts(2026, 12, 10, 10, 0)
    eq(timeutil.day_label(now + 3600, now), "Heute")
    eq(timeutil.day_label(timeutil.local_ts(2026, 12, 11, 8, 0), now), "Morgen")
    eq(timeutil.day_label(timeutil.local_ts(2026, 12, 12, 8, 0), now), "Sa, 12.12.")
end)
test("long_date", function() eq(timeutil.long_date(timeutil.local_ts(2026, 12, 10, 10)), "Donnerstag, 10. Dezember") end)

-- lake -------------------------------------------------------------------
test("lake url", function()
    local u = lake.build_url({}, 5)
    assert(u:find("locations=2032", 1, true) and u:find("startdate=-6%20days", 1, true), u)
end)
test("lake parse", function()
    local raw = json.decode(readfile("spec/fixtures/existenz_hydro.json"))
    local now = 1796895600
    local d = assert(lake.parse(raw, now, 5))
    eq(lake.fmt_level(d.level), "395.02")
    assert(d.delta_cm <= -5 and d.delta_cm >= -7, "delta " .. tostring(d.delta_cm))
    assert(#d.points >= 100 and #d.points <= 130, "stündlich ausgedünnt " .. #d.points)
    eq(lake.fmt_delta(-6, 5), "−6 cm in 5 Tagen")
    eq(lake.fmt_delta(3, 5), "+3 cm in 5 Tagen")
    eq(lake.fmt_delta(0, 5), "±0 cm in 5 Tagen")
end)
test("lake leer/kaputt", function()
    local d, err = lake.parse({ payload = {} }, 0); assert(not d and err)
    d, err = lake.parse("x", 0); assert(not d and err)
    d = lake.parse({ payload = { { timestamp = "2026-12-10T09:00:00Z", par = "height", val = "395.1" } } }, 0)
    eq(d.level, 395.1); eq(d.delta_cm, nil)
end)

-- waste ------------------------------------------------------------------
test("waste collect", function()
    local now = timeutil.local_ts(2026, 12, 10, 10, 0) -- Donnerstag
    local cfgw = { weekly = { { name = "Kehricht", weekday = "Montag" } },
                   dates = { { name = "Papier + Karton", dates = { "2026-12-19", "19.12.2026", "2026-12-01" } } },
                   skip = { "2026-12-28" }, days = 30 }
    local list = waste.collect(cfgw, now, { { start = timeutil.local_ts(2026, 12, 11, 0), summary = "Grüngut" } })
    eq(list[1].name, "Grüngut"); eq(waste.day_label(list[1].day, now), "Morgen")
    eq(list[2].name, "Kehricht"); eq(waste.day_label(list[2].day, now), "Mo 14.12.")
    local n = 0
    for _, e in ipairs(list) do
        if e.name == "Papier + Karton" then n = n + 1 end
        assert(e.day ~= timeutil.local_ts(2026, 12, 28, 0), "Feiertag übersprungen")
    end
    eq(n, 1, "doppelte Daten zusammengefasst, vergangene weg")
    local nx = waste.next_per_kind(list, 3)
    eq(#nx, 3); eq(nx[3].name, "Papier + Karton")
    eq(waste.day_label(timeutil.day_start(now), now), "Heute")
end)

-- daily ------------------------------------------------------------------
test("daily pick + wrap", function()
    local seen = {}
    for i = 0, 60 do
        local p = daily.pick(1796895600 + i * 86400)
        assert(p.text and p.text ~= "", "Text")
        seen[p.kind] = true
    end
    assert(seen["Zitat des Tages"] and seen["Wort des Tages"], "abwechselnd")
    eq(daily.pick(1796895600, "zitat").kind, "Zitat des Tages")
    eq(daily.pick(1796895600, "wort").kind, "Wort des Tages")
    local lines = daily.wrap("eins zwei drei vier fünf sechs", 10)
    eq(#lines, 3); eq(lines[1], "eins zwei")
    local cut = daily.wrap("aa bb cc dd ee ff gg", 5, 2)
    eq(#cut, 2); eq(cut[2], "cc dd …")
end)

-- light ------------------------------------------------------------------
test("light decide", function()
    local lc = { mode = "auto", bright_wm2 = 150 }
    local day = { current = { is_day = 1, radiation = 300 } }
    eq(light.decide(lc, day, 0, true, false), true, "hell")
    eq(light.decide(lc, day, 0, false, true), false, "ohne Strom nie")
    eq(light.decide(lc, { current = { is_day = 0, radiation = 0 } }, 0, true, true), false, "Nacht")
    eq(light.decide(lc, { current = { is_day = 1, radiation = 100 } }, 0, true, false), false, "trüb")
    eq(light.decide(lc, { current = { is_day = 1, radiation = 100 } }, 0, true, true), true, "Hysterese")
    eq(light.decide(lc, { current = { is_day = 1, radiation = 80 } }, 0, true, true), false, "unter 60 %")
    eq(light.decide({ mode = "an" }, nil, 0, true, false), true)
    eq(light.decide({ mode = "an" }, nil, 0, false, false), false)
    eq(light.decide({ mode = "aus" }, day, 0, true, true), false)
    local sun = { days = { { sunrise = 1000, sunset = 5000 } } }
    eq(light.decide(lc, sun, 2000, true, false), true, "Tag ohne Strahlung")
    eq(light.decide(lc, sun, 6000, true, true), false, "nach Sonnenuntergang")
end)

test("airline", function()
    eq(flights.airline({ callsign = "SWR123" }), "Swiss")
    eq(flights.airline({ callsign = "EDW24K" }), "Edelweiss")
    eq(flights.airline({ callsign = "HBZXY", owner = "Fluggruppe" }), "Fluggruppe")
    eq(flights.airline({ callsign = "HBZXY" }), nil)
    eq(flights.airline({ callsign = "XYZ123" }), nil)
end)

-- weather ----------------------------------------------------------------
test("weather url", function()
    local u = weather.build_url{ lat = 47.5655, lon = 9.3794 }
    assert(u:find("models=meteoswiss_icon_seamless", 1, true))
    assert(u:find("timeformat=unixtime", 1, true))
end)
test("weather parse", function()
    local data = json.decode(readfile("spec/fixtures/openmeteo.json"))
    local now = 1796895660
    local w = assert(weather.parse(data, now))
    eq(w.current.temp, 3.4)
    eq(weather.describe(w.current.code), "Bedeckt")
    eq(w.hours[1].time, 1796893200, "laufende Stunde zuerst")
    eq(#w.hours, 3)
    eq(w.hours[2].prob, nil, "null -> nil")
    eq(#w.days, 2)
    eq(weather.fmt_temp(w.days[1].tmin), "-1°")
    eq(weather.fmt_temp(-0.4), "0°")
    eq(weather.fmt_mm(0.0), "")
    eq(weather.fmt_mm(1.25), "1.3 mm")
end)
test("weather error", function()
    local w, err = weather.parse({ error = true, reason = "Bad model" }, 0)
    eq(w, nil); eq(err, "Bad model")
end)

-- bus --------------------------------------------------------------------
test("bus url", function()
    eq(bus.build_url{ bus_station = "Romanshorn, Bahnhof", bus_limit = 10 },
        "https://transport.opendata.ch/v1/stationboard?limit=10&station=Romanshorn%2C%20Bahnhof&showCancelled=1")
end)
test("bus parse", function()
    local data = json.decode(readfile("spec/fixtures/stationboard.json"))
    local now = timeutil.parse_iso("2026-12-10T10:40:00+0100")
    local list = assert(bus.parse(data, now))
    eq(#list, 3, "abgefahrener Kurs ausgeblendet")
    eq(list[1].line, "1"); eq(list[1].to, "Arbon, Bahnhof")
    eq(bus.countdown(list[1], now), "1'")
    eq(list[2].delay, 3); eq(bus.delay_label(list[2]), "+3")
    eq(bus.countdown(list[2], now), "8'")
    eq(list[3].line, "S7")
    eq(list[3].cancelled, true); eq(bus.countdown(list[3], now), "fällt aus")
end)
test("bus countdown jetzt / Uhrzeit", function()
    local now = 1000000
    eq(bus.countdown({ real = now + 20 }, now), "jetzt")
    eq(bus.countdown({ real = timeutil.local_ts(2026, 12, 10, 12, 5) }, timeutil.local_ts(2026, 12, 10, 10, 0)), "12:05")
end)

-- flights ----------------------------------------------------------------
local cfg = { lat = 47.5655, lon = 9.3794, flight_radius_km = 10 }
test("distance", function()
    local d = flights.distance_km(47.5655, 9.3794, 47.6555, 9.3794) -- 0.09° Nord
    assert(math.abs(d - 10.0) < 0.1, d)
    eq(flights.compass(flights.bearing(47.5, 9.4, 47.6, 9.4)), "N")
    eq(flights.compass(flights.bearing(47.5, 9.4, 47.5, 9.5)), "O")
end)
test("flights url", function() eq(flights.build_url(cfg), "https://api.adsb.lol/v2/point/47.5655/9.3794/7") end)
test("flights parse", function()
    local data = json.decode(readfile("spec/fixtures/adsb.json"))
    local list = assert(flights.parse(data, cfg))
    eq(#list, 2, "Boden + ausserhalb 10 km gefiltert")
    eq(list[1].callsign, "EDW24K")
    eq(flights.fmt_alt(list[1]), "3'048 m")
    eq(flights.trend(list[1]), "sinkt")
    eq(flights.title(list[2]), "HBZXY")
    local req = flights.route_request(list)
    eq(#req, 1)
    local routes = flights.parse_routes(json.decode('[{"callsign":"EDW24K","_airport_codes_iata":"ZRH-PMI"}]'))
    eq(routes.EDW24K, "ZRH–PMI")
end)
test("flights max alt", function()
    local data = json.decode(readfile("spec/fixtures/adsb.json"))
    local list = flights.parse(data, { lat = cfg.lat, lon = cfg.lon, flight_radius_km = 10, flight_max_alt_ft = 5000 })
    eq(#list, 1)
end)

-- ical -------------------------------------------------------------------
test("ical parse + expand", function()
    local events = ical.parse(readfile("spec/fixtures/calendar.ics"))
    local from = timeutil.local_ts(2026, 12, 10)
    local to = timeutil.add_days(from, 7)
    local items = ical.expand(events, from, to, "Privat")
    local titles = {}
    for _, it in ipairs(items) do table.insert(titles, os.date("%d.%m %H:%M", it.start) .. " " .. it.summary) end
    local got = table.concat(titles, "\n")
    local expected = table.concat({
        "08.12 00:00 Ferien Engadin",
        "10.12 07:30 Joggen",
        "10.12 18:00 Zahnarzt, Romanshorn",
        "11.12 07:30 Joggen",
        "12.12 00:00 Geburtstag Anna",
        "12.12 11:00 Brunch",
        "14.12 07:30 Joggen",
        "15.12 19:30 Chorprobe (verschoben)",
        "16.12 07:30 Joggen",
    }, "\n")
    eq(got, expected, "\n")
end)
test("ical group_by_day mehrtägig", function()
    local events = ical.parse(readfile("spec/fixtures/calendar.ics"))
    local from = timeutil.local_ts(2026, 12, 10)
    local items = ical.expand(events, from, timeutil.add_days(from, 3))
    local g = ical.group_by_day(items, from, 3)
    eq(g[1].items[1].summary, "Ferien Engadin")
    eq(g[2].items[1].summary, "Ferien Engadin")
    eq(g[3].items[1].summary, "Geburtstag Anna", "Ferien enden am 12. (exklusiv)")
end)
test("ical monthly last friday + count", function()
    local ics = "BEGIN:VEVENT\nUID:x\nDTSTART:20260130T200000\nDTEND:20260130T210000\nRRULE:FREQ=MONTHLY;BYDAY=-1FR;COUNT=12\nSUMMARY:Stamm\nEND:VEVENT"
    local from = timeutil.local_ts(2026, 12, 1)
    local items = ical.expand(ical.parse(ics), from, timeutil.add_days(from, 62))
    eq(#items, 1, "COUNT=12 endet im Dezember")
    eq(os.date("%d.%m.%Y %H:%M", items[1].start), "25.12.2026 20:00")
end)
test("ical utc zeit", function()
    local ics = "BEGIN:VEVENT\nUID:u\nDTSTART:20260701T100000Z\nDURATION:PT1H\nSUMMARY:Call\nEND:VEVENT"
    local from = timeutil.local_ts(2026, 7, 1)
    local items = ical.expand(ical.parse(ics), from, timeutil.add_days(from, 1))
    eq(os.date("%H:%M", items[1].start), "12:00")
    eq(items[1]["end"] - items[1].start, 3600)
end)
test("webcal", function() eq(ical.normalize_url("webcal://p01-caldav.icloud.com/x"), "https://p01-caldav.icloud.com/x") end)

-- homeassistant ------------------------------------------------------------
local hacfg = { homeassistant = { url = "http://192.168.1.50:8123/", token = "abc",
    outdoor_temp = "sensor.aussen",
    groups = {
        { title = "Wohnung", entities = { { id = "sensor.wz", label = "Wohnzimmer" }, { id = "sensor.aussen" } } },
        { title = "Energie", entities = { { id = "sensor.netz", label = "Netz" }, { id = "switch.boiler", label = "Boiler" } } },
    } } }
test("ha enabled/ids/url", function()
    assert(ha.enabled(hacfg)); assert(not ha.enabled({}))
    assert(not ha.enabled({ homeassistant = { url = "x", token = "" } }))
    eq(table.concat(ha.entity_ids(hacfg), ","), "sensor.wz,sensor.aussen,sensor.netz,switch.boiler")
    eq(ha.state_url(hacfg, "sensor.wz"), "http://192.168.1.50:8123/api/states/sensor.wz")
    eq(ha.headers(hacfg).Authorization, "Bearer abc")
end)
test("ha parse + format", function()
    local st = ha.parse_state(json.decode('{"entity_id":"sensor.wz","state":"21.43","attributes":{"unit_of_measurement":"°C","friendly_name":"WZ Temp"}}'))
    eq(st.value, 21.43); eq(ha.format(st), "21.4°C")
    eq(ha.format(ha.parse_state({ state = "1530", attributes = { unit_of_measurement = "W" } })), "1.53 kW")
    eq(ha.format(ha.parse_state({ state = "230", attributes = { unit_of_measurement = "W" } })), "230 W")
    eq(ha.format(ha.parse_state({ state = "12.345", attributes = { unit_of_measurement = "kWh" } })), "12.3 kWh")
    eq(ha.format(ha.parse_state({ state = "55", attributes = { unit_of_measurement = "%" } })), "55%")
    eq(ha.format(ha.parse_state({ state = "on", attributes = {} })), "an")
    eq(ha.format(ha.parse_state({ state = "unavailable", attributes = {} })), "–")
    eq(ha.parse_state({ message = "Entity not found." }), nil)
end)
test("ha groups", function()
    local g = ha.groups(hacfg, { ["sensor.wz"] = { value = 21.4, unit = "°C" }, ["sensor.aussen"] = { value = 3.1, unit = "°C", name = "Aussen" } })
    eq(#g, 2); eq(g[1].items[2].label, "Aussen"); eq(g[1].items[1].text, "21.4°C")
    eq(g[2].items[1].text, "–"); eq(g[2].items[1].missing, true)
end)

-- urlutil (Schutz des Tokens bei Weiterleitungen) -------------------------
test("same_origin", function()
    assert(urlutil.same_origin("http://192.168.1.50:8123/api/states/x", "http://192.168.1.50:8123/auth"))
    assert(urlutil.same_origin("https://HA.local/a", "https://ha.local:443/b"))
    assert(not urlutil.same_origin("http://ha:8123/a", "https://ha:8123/a"), "Protokoll")
    assert(not urlutil.same_origin("http://ha:8123/a", "http://ha:8124/a"), "Port")
    assert(not urlutil.same_origin("http://ha:8123/a", "http://evil.example:8123/a"), "Host")
    assert(not urlutil.same_origin("http://ha:8123/a", "http://user@evil.example:8123/a"), "Userinfo")
end)
test("resolve", function()
    eq(urlutil.resolve("http://ha:8123/api/states/x", "/login"), "http://ha:8123/login")
    eq(urlutil.resolve("http://ha:8123/api/states/x", "y"), "http://ha:8123/api/states/y")
    eq(urlutil.resolve("http://ha:8123/a", "//evil.example/x"), "http://evil.example/x")
    eq(urlutil.resolve("http://ha/a", "https://other/x"), "https://other/x")
end)

-- bus: Filter beim Zeichnen -----------------------------------------------
test("bus visible", function()
    local list = { { real = 100 }, { real = 200 }, { real = 400 } }
    eq(#bus.visible(list, 160), 2)
    eq(#bus.visible(list, 1000), 0)
end)

-- tz ----------------------------------------------------------------------
test("nth weekday", function()
    eq(tz._nth_wday(2026, 3, -1, 1), 29)  -- letzter So im März 2026
    eq(tz._nth_wday(2026, 3, 2, 1), 8)    -- 2. So im März 2026
    eq(tz._nth_wday(2026, 11, 1, 1), 1)   -- 1. So im Nov 2026
    eq(tz._nth_wday(2026, 10, -1, 1), 25)
end)
test("tz builtin New York", function()
    local ny = tz.resolve("America/New_York")
    eq(tz.wall_to_epoch(ny, { y = 2026, m = 12, d = 10, h = 9, mi = 0, s = 0 }), timeutil.utc_ts(2026, 12, 10, 14, 0, 0))
    eq(tz.wall_to_epoch(ny, { y = 2026, m = 3, d = 20, h = 9, mi = 0, s = 0 }), timeutil.utc_ts(2026, 3, 20, 13, 0, 0))
    eq(tz.resolve("Europe/Berlin"), "local")
    eq(tz.resolve("/freeassociation.sourceforge.net/Europe/Zurich"), "local")
    eq(tz.resolve("Mars/Olympus"), nil)
end)
test("ical TZID New York (eingebaut)", function()
    local ics = "BEGIN:VEVENT\nUID:n\nDTSTART;TZID=America/New_York:20261210T090000\nDTEND;TZID=America/New_York:20261210T100000\nSUMMARY:Call NY\nEND:VEVENT"
    local from = timeutil.local_ts(2026, 12, 10)
    local items = ical.expand(ical.parse(ics), from, timeutil.add_days(from, 1))
    eq(os.date("%H:%M", items[1].start), "15:00")
    eq(items[1]["end"] - items[1].start, 3600)
end)
test("ical TZID mit VTIMEZONE, Serie über DST-Wechsel", function()
    local ics = table.concat({
        "BEGIN:VCALENDAR",
        "BEGIN:VTIMEZONE", "TZID:Custom/NewYork",
        "BEGIN:DAYLIGHT", "TZOFFSETFROM:-0500", "TZOFFSETTO:-0400", "DTSTART:20070311T020000",
        "RRULE:FREQ=YEARLY;BYMONTH=3;BYDAY=2SU", "END:DAYLIGHT",
        "BEGIN:STANDARD", "TZOFFSETFROM:-0400", "TZOFFSETTO:-0500", "DTSTART:20071104T020000",
        "RRULE:FREQ=YEARLY;BYMONTH=11;BYDAY=1SU", "END:STANDARD",
        "END:VTIMEZONE",
        "BEGIN:VEVENT", "UID:w", "DTSTART;TZID=Custom/NewYork:20260302T090000",
        "DTEND;TZID=Custom/NewYork:20260302T093000", "RRULE:FREQ=WEEKLY;COUNT=5", "SUMMARY:Weekly", "END:VEVENT",
        "END:VCALENDAR" }, "\n")
    local from = timeutil.local_ts(2026, 3, 1)
    local items = ical.expand(ical.parse(ics), from, timeutil.add_days(from, 40))
    local got = {}
    for _, it in ipairs(items) do table.insert(got, os.date("%d.%m %H:%M", it.start)) end
    -- NY Winter 09:00 = 15:00 CH; 9.-28.3. NY Sommer, CH Winter = 14:00; ab 29.3. beide Sommer = 15:00
    eq(table.concat(got, ","), "02.03 15:00,09.03 14:00,16.03 14:00,23.03 14:00,30.03 15:00")
end)
test("ical TZID unbekannt = Gerätezeit", function()
    local ics = "BEGIN:VEVENT\nUID:u\nDTSTART;TZID=Mars/Olympus:20261210T090000\nSUMMARY:X\nEND:VEVENT"
    local from = timeutil.local_ts(2026, 12, 10)
    eq(os.date("%H:%M", ical.expand(ical.parse(ics), from, timeutil.add_days(from, 1))[1].start), "09:00")
end)

-- Grafik-Helfer -----------------------------------------------------------
test("weather icon + summary", function()
    eq(weather.icon_name(0), "sonne"); eq(weather.icon_name(2), "wolkig"); eq(weather.icon_name(61), "regen")
    eq(weather.icon_name(73), "schnee"); eq(weather.icon_name(95), "gewitter"); eq(weather.icon_name(45), "nebel")
    local wd = { current = { code = 3, precip = 0 }, hours = {
        { time = timeutil.local_ts(2026, 12, 10, 10), precip = 0 },
        { time = timeutil.local_ts(2026, 12, 10, 11), precip = 0 },
        { time = timeutil.local_ts(2026, 12, 10, 13), precip = 0.4, code = 61 } } }
    eq(weather.summary(wd, 0), "Bedeckt, ab 13 Uhr Regen")
    wd.current = { code = 61, precip = 0.5 }
    eq(weather.summary(wd, 0), "Leichter Regen, bis 11 Uhr")
end)
test("ha kind + fraction", function()
    local t = { value = 21, unit = "°C" }
    eq(ha.kind(t), "temp"); eq(ha.fraction(t, nil, "temp"), 0.5)
    local p = { value = 2.5, unit = "kW" }
    eq(ha.kind(p), "power"); eq(ha.fraction(p, nil, "power"), 0.5)
    eq(ha.fraction({ value = 9000, unit = "W" }, { max = 10000 }, "power"), 0.9)
    eq(ha.kind({ value = "on" }), "other")
end)

print(string.format("%d bestanden, %d fehlgeschlagen", passed, failed))
os.exit(failed == 0 and 0 or 1)
