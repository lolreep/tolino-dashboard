--[[--
Vollbild-Dashboard für E-Ink.

Bedienung:
- Antippen eines Bereichs: Detailansicht (Bus, Wetter, Flugzeuge, Kalender)
- In der Detailansicht antippen: zurück zur Übersicht
- Wischen: sofort alles aktualisieren
- Lange drücken: Menü (aktualisieren, Hoch-/Querformat, schliessen)
]]

local Blitbuffer = require("ffi/blitbuffer")
local ButtonDialog = require("ui/widget/buttondialog")
local CenterContainer = require("ui/widget/container/centercontainer")
local Device = require("device")
local Font = require("ui/font")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local HorizontalSpan = require("ui/widget/horizontalspan")
local InputContainer = require("ui/widget/container/inputcontainer")
local LeftContainer = require("ui/widget/container/leftcontainer")
local LineWidget = require("ui/widget/linewidget")
local NetworkMgr = require("ui/network/manager")
local RightContainer = require("ui/widget/container/rightcontainer")
local TextWidget = require("ui/widget/textwidget")
local TopContainer = require("ui/widget/container/topcontainer")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")
local logger = require("logger")
local Screen = Device.screen

local timeutil = require("tdash.timeutil")
local weather = require("tdash.weather")
local bus = require("tdash.bus")
local flights = require("tdash.flights")
local ical = require("tdash.ical")
local sources = require("tdash.sources")
local ha = require("tdash.homeassistant")
local overview = require("tdash.overview")
local lake = require("tdash.lake")
local waste = require("tdash.waste")
local daily = require("tdash.daily")
local light = require("tdash.light")

local BLACK = Blitbuffer.COLOR_BLACK
local WHITE = Blitbuffer.COLOR_WHITE
local GRAY = Blitbuffer.COLOR_DARK_GRAY

-- Schriftgrössen (werden von KOReader an die Pixeldichte angepasst)
local FS = { title = 12, small = 13, body = 17, big = 46, clock = 36, badge = 16 }

local ORDER = { "bus", "flights", "home", "weather", "lake", "calendar", "waste" }

---------------------------------------------------------------------------
-- Bausteine
---------------------------------------------------------------------------

local function text(str, size, opts)
    opts = opts or {}
    return TextWidget:new{
        text = str or "",
        face = Font:getFace("cfont", size),
        bold = opts.bold,
        fgcolor = opts.color or BLACK,
        max_width = opts.w,
    }
end

local _lh = {}
local function line_height(size)
    if not _lh[size] then _lh[size] = text("Ågj", size):getSize().h end
    return _lh[size]
end

--- Fester Kasten w×h, Inhalt oben links.
local function box(w, h, widget)
    return TopContainer:new{ dimen = Geom:new{ w = w, h = h }, widget }
end

--- Zeile aus Spalten: { {w=, align="left"|"right"|"center", widget}, ... }
local function row(h, cols)
    local g = HorizontalGroup:new{ align = "center" }
    for _, c in ipairs(cols) do
        local C = (c.align == "right" and RightContainer)
            or (c.align == "center" and CenterContainer) or LeftContainer
        table.insert(g, C:new{ dimen = Geom:new{ w = c.w, h = h }, c[1] })
    end
    return g
end

local function hline(w, thick)
    return LineWidget:new{ dimen = Geom:new{ w = w, h = thick or Screen:scaleBySize(1) }, background = BLACK }
end

local function badge(str, w, h)
    return FrameContainer:new{
        bordersize = 0, padding = 0, margin = 0, background = BLACK,
        CenterContainer:new{
            dimen = Geom:new{ w = w, h = h },
            text(str, FS.badge, { bold = true, color = WHITE, w = w }),
        },
    }
end

--- Abschnittstitel mit Statushinweis rechts.
local function section_title(w, title, slot, now)
    local status = ""
    if slot and slot.error and slot.updated then
        status = "Stand " .. timeutil.hhmm(slot.updated)
    elseif slot and slot.error then
        status = "keine Verbindung"
    end
    local h = line_height(FS.title) + Screen:scaleBySize(4)
    local vg = VerticalGroup:new{ align = "left",
        row(h, {
            { w = math.floor(w * 0.7), align = "left", text(title, FS.title, { bold = true, w = math.floor(w * 0.7) }) },
            { w = w - math.floor(w * 0.7), align = "right", text(status, FS.title, { color = GRAY }) },
        }),
        hline(w),
        VerticalSpan:new{ width = Screen:scaleBySize(3) },
    }
    return vg, vg:getSize().h
end

local function message(w, h, str)
    return box(w, h, LeftContainer:new{
        dimen = Geom:new{ w = w, h = line_height(FS.body) * 2 },
        text(str, FS.body, { color = GRAY, w = w }),
    })
end

---------------------------------------------------------------------------
-- Abschnitte. Jeder baut ein Widget genau w×h gross.
---------------------------------------------------------------------------

local Sections = {}

function Sections.header(self, w, h, now)
    local left = VerticalGroup:new{ align = "left",
        text(timeutil.long_date(now), FS.body, { bold = true, w = math.floor(w * 0.68) }),
        text(self:modeLabel(now), FS.small, { color = GRAY, w = math.floor(w * 0.68) }),
    }
    return box(w, h, row(h, {
        { w = math.floor(w * 0.68), align = "left", left },
        { w = w - math.floor(w * 0.68), align = "right", text(timeutil.hhmm(now), FS.clock, { bold = true }) },
    }))
end

function Sections.weather(self, w, h, now, detail)
    local slot = self.state.weather
    local title, th = section_title(w, "WETTER " .. string.upper(self.cfg.place_name or "")
        .. " · MeteoSchweiz ICON-CH", slot, now)
    local vg = VerticalGroup:new{ align = "left", title }
    local avail = h - th
    local wd = slot and slot.data
    if not wd then
        table.insert(vg, message(w, avail, slot and slot.error or "Wetter wird geladen …"))
        return box(w, h, vg)
    end

    -- aktuell
    local c = wd.current or {}
    local big = text(weather.fmt_temp(c.temp), FS.big, { bold = true })
    local bw = big:getSize().w + Screen:scaleBySize(12)
    local extra = {}
    local hacfg = self.cfg.homeassistant
    local hv = self.state.home and self.state.home.data
    if hacfg and hv and hacfg.outdoor_temp and hv[hacfg.outdoor_temp]
        and type(hv[hacfg.outdoor_temp].value) == "number" then
        local st = "Station " .. ha.format(hv[hacfg.outdoor_temp])
        if hacfg.outdoor_humidity and hv[hacfg.outdoor_humidity] then
            st = st .. " " .. ha.format(hv[hacfg.outdoor_humidity])
        end
        table.insert(extra, st)
    end
    if c.feels then table.insert(extra, "gefühlt " .. weather.fmt_temp(c.feels)) end
    if c.wind then
        local wtxt = string.format("Wind %d km/h", math.floor(c.wind + 0.5))
        if c.gust and c.gust >= 30 then wtxt = wtxt .. string.format(", Böen %d", math.floor(c.gust + 0.5)) end
        table.insert(extra, wtxt)
    end
    local today = wd.days[1]
    if today and today.sunset and today.sunrise then
        table.insert(extra, "Sonne " .. timeutil.hhmm(today.sunrise) .. "–" .. timeutil.hhmm(today.sunset))
    end
    local cur = HorizontalGroup:new{ align = "center",
        big,
        HorizontalSpan:new{ width = Screen:scaleBySize(12) },
        VerticalGroup:new{ align = "left",
            text(weather.describe(c.code), FS.body, { bold = true, w = w - bw }),
            text(table.concat(extra, " · "), FS.small, { w = w - bw }),
        },
    }
    table.insert(vg, cur)
    local used = th + cur:getSize().h + Screen:scaleBySize(6)
    table.insert(vg, VerticalSpan:new{ width = Screen:scaleBySize(6) })

    if detail then
        -- Stundenliste
        local rh = line_height(FS.body) + Screen:scaleBySize(4)
        local days_h = (rh) * math.min(#wd.days, 5) + line_height(FS.title) * 2
        local n = math.max(0, math.floor((h - used - days_h) / rh))
        local cw = { math.floor(w * 0.16), math.floor(w * 0.13), math.floor(w * 0.30), math.floor(w * 0.2) }
        cw[5] = w - cw[1] - cw[2] - cw[3] - cw[4]
        for i = 1, math.min(n, #wd.hours) do
            local hr = wd.hours[i]
            table.insert(vg, row(rh, {
                { w = cw[1], text(os.date("%H:%M", hr.time), FS.body) },
                { w = cw[2], align = "right", text(weather.fmt_temp(hr.temp), FS.body, { bold = true }) },
                { w = cw[3], text("  " .. weather.describe(hr.code, true), FS.body, { w = cw[3] }) },
                { w = cw[4], align = "right", text(weather.fmt_mm(hr.precip), FS.body) },
                { w = cw[5], align = "right", text(hr.prob and (hr.prob .. " %") or "", FS.body, { color = GRAY }) },
            }))
        end
        table.insert(vg, VerticalSpan:new{ width = Screen:scaleBySize(6) })
        table.insert(vg, hline(w))
        for i = 1, math.min(#wd.days, 5) do
            local d = wd.days[i]
            table.insert(vg, row(rh, {
                { w = cw[1] + cw[2], text(timeutil.day_label(d.time, now), FS.body, { bold = true }) },
                { w = cw[3], text(weather.fmt_temp(d.tmin) .. " / " .. weather.fmt_temp(d.tmax), FS.body) },
                { w = cw[4] + cw[5], align = "right",
                  text(weather.describe(d.code, true) .. "  " .. weather.fmt_mm(d.precip), FS.body, { w = cw[4] + cw[5] }) },
            }))
        end
        return box(w, h, vg)
    end

    -- Stundenstreifen: nächste 12 h in 2-h-Schritten
    local cols = 6
    local colw = math.floor(w / cols)
    local strip = HorizontalGroup:new{ align = "top" }
    for i = 1, cols do
        local hr = wd.hours[(i - 1) * 2 + 2] -- ab nächster Stunde
        if hr then
            table.insert(strip, CenterContainer:new{
                dimen = Geom:new{ w = colw, h = line_height(FS.small) * 2 + line_height(FS.body) },
                VerticalGroup:new{ align = "center",
                    text(os.date("%H", hr.time) .. " Uhr", FS.small, { color = GRAY }),
                    text(weather.fmt_temp(hr.temp), FS.body, { bold = true }),
                    text(weather.fmt_mm(hr.precip) ~= "" and weather.fmt_mm(hr.precip)
                        or weather.describe(hr.code, true), FS.small, { w = colw }),
                },
            })
        end
    end
    local sh = strip:getSize().h
    if used + sh <= h then
        table.insert(vg, strip)
        used = used + sh
    end

    -- Tage
    local rh = line_height(FS.small) + Screen:scaleBySize(3)
    if used + rh <= h then
        table.insert(vg, VerticalSpan:new{ width = Screen:scaleBySize(4) })
        used = used + Screen:scaleBySize(4)
    end
    for i = 2, #wd.days do
        if used + rh > h then break end
        local d = wd.days[i]
        table.insert(vg, row(rh, {
            { w = math.floor(w * 0.25), text(timeutil.day_label(d.time, now), FS.small, { bold = true }) },
            { w = math.floor(w * 0.25), text(weather.fmt_temp(d.tmin) .. " / " .. weather.fmt_temp(d.tmax), FS.small) },
            { w = w - 2 * math.floor(w * 0.25), align = "right",
              text(weather.describe(d.code) .. "  " .. weather.fmt_mm(d.precip), FS.small, { w = w - 2 * math.floor(w * 0.25) }) },
        }))
        used = used + rh
    end
    return box(w, h, vg)
end

function Sections.bus(self, w, h, now, detail)
    local slot = self.state.bus
    local title, th = section_title(w, "ABFAHRTEN " .. string.upper(self.cfg.bus_station), slot, now)
    local vg = VerticalGroup:new{ align = "left", title }
    local list = slot and slot.data
    if not list then
        table.insert(vg, message(w, h - th, slot and slot.error or "Abfahrten werden geladen …"))
        return box(w, h, vg)
    end
    list = bus.visible(list, now)
    if #list == 0 then
        table.insert(vg, message(w, h - th, slot.error and "Keine aktuellen Abfahrtsdaten."
            or "Keine Abfahrten in nächster Zeit."))
        return box(w, h, vg)
    end
    local lh = line_height(FS.body)
    local rh = lh + Screen:scaleBySize(8)
    local n = math.floor((h - th) / rh)
    local bw = Screen:scaleBySize(44)
    local gap = Screen:scaleBySize(10)
    local cd_w = Screen:scaleBySize(70)
    local dl_w = Screen:scaleBySize(36)
    local time_w = detail and Screen:scaleBySize(56) or 0
    local dest_w = w - bw - gap - cd_w - dl_w - time_w
    for i = 1, math.min(n, #list) do
        local d = list[i]
        local cols = {
            { w = bw, badge(d.line, bw, lh + Screen:scaleBySize(2)) },
            { w = gap, HorizontalSpan:new{ width = gap } },
            { w = dest_w, text(d.to, FS.body, { w = dest_w - Screen:scaleBySize(4), color = d.cancelled and GRAY or BLACK }) },
        }
        if detail then
            table.insert(cols, { w = time_w, align = "right", text(timeutil.hhmm(d.planned), FS.body, { color = GRAY }) })
        end
        table.insert(cols, { w = dl_w, align = "right", text(bus.delay_label(d), FS.small, { bold = true }) })
        table.insert(cols, { w = cd_w, align = "right", text(bus.countdown(d, now), FS.body, { bold = true }) })
        table.insert(vg, row(rh, cols))
    end
    return box(w, h, vg)
end

function Sections.flights(self, w, h, now, detail)
    local slot = self.state.flights
    local title, th = section_title(w, string.format("FLUGZEUGE IM UMKREIS VON %d KM",
        self.cfg.flight_radius_km or 10), slot, now)
    local vg = VerticalGroup:new{ align = "left", title }
    local list = slot and slot.data
    if not list then
        table.insert(vg, message(w, h - th, slot and slot.error or "Flugdaten werden geladen …"))
        return box(w, h, vg)
    end
    if #list == 0 then
        table.insert(vg, message(w, h - th, "Gerade kein Flugzeug in der Nähe."))
        return box(w, h, vg)
    end
    local rh = (detail and (line_height(FS.body) + line_height(FS.small)) or line_height(FS.body))
        + Screen:scaleBySize(6)
    local n = math.max(1, math.floor((h - th) / rh))
    local lw = math.floor(w * 0.55)
    for i = 1, math.min(n, #list) do
        local f = list[i]
        local left = flights.title(f)
        local al = flights.airline(f)
        if al then left = left .. "  " .. al end
        if f.type then left = left .. "  " .. f.type end
        if f.route then left = left .. "  " .. f.route end
        local right = flights.fmt_alt(f)
        local tr = flights.trend(f)
        if tr ~= "" then right = right .. " " .. tr end
        right = right .. string.format(" · %.1f km %s", f.dist_km, flights.compass(f.bearing))
        if detail then
            local sub = {}
            if f.desc then table.insert(sub, f.desc) end
            if f.reg and f.reg ~= f.callsign then table.insert(sub, f.reg) end
            if f.speed_kmh then table.insert(sub, f.speed_kmh .. " km/h") end
            if f.track then table.insert(sub, "Kurs " .. flights.compass(f.track)) end
            table.insert(vg, VerticalGroup:new{ align = "left",
                row(line_height(FS.body), {
                    { w = lw, text(left, FS.body, { bold = true, w = lw }) },
                    { w = w - lw, align = "right", text(right, FS.body, { w = w - lw }) },
                }),
                text(table.concat(sub, " · "), FS.small, { color = GRAY, w = w }),
                VerticalSpan:new{ width = Screen:scaleBySize(6) },
            })
        else
            table.insert(vg, row(rh, {
                { w = lw, text(left, FS.body, { bold = true, w = lw }) },
                { w = w - lw, align = "right", text(right, FS.small, { w = w - lw }) },
            }))
        end
    end
    if #list > n then
        table.insert(vg, text(string.format("+ %d weitere", #list - n), FS.small, { color = GRAY }))
    end
    return box(w, h, vg)
end

function Sections.calendar(self, w, h, now, detail)
    local slot = self.state.calendar
    local title, th = section_title(w, "KALENDER", slot, now)
    local vg = VerticalGroup:new{ align = "left", title }
    local cal = slot and slot.data
    if not cal then
        table.insert(vg, message(w, h - th, slot and slot.error or "Kalender wird geladen …"))
        return box(w, h, vg)
    end
    local days = detail and (self.cfg.calendar_days or 7) or 3
    local groups = ical.group_by_day(cal.items, timeutil.day_start(now), days)
    local dh = line_height(FS.small) + Screen:scaleBySize(6)
    local rh = line_height(FS.body) + Screen:scaleBySize(3)
    local tw = Screen:scaleBySize(84)
    local used = th
    for _, g in ipairs(groups) do
        -- vergangene Termine von heute ausblenden
        local items = {}
        for _, it in ipairs(g.items) do
            if it.allday or it["end"] > now or it.start >= now then table.insert(items, it) end
        end
        if #items > 0 or g.day == timeutil.day_start(now) then
            if used + dh + rh > h then break end
            table.insert(vg, row(dh, { { w = w, text(timeutil.day_label(g.day, now), FS.small, { bold = true }) } }))
            used = used + dh
            if #items == 0 then
                table.insert(vg, row(rh, { { w = w, text("Keine Termine mehr", FS.body, { color = GRAY }) } }))
                used = used + rh
            end
            for _, it in ipairs(items) do
                if used + rh > h then break end
                local t
                if it.allday or (it.start < g.day and it["end"] >= timeutil.add_days(g.day, 1)) then
                    t = "ganztags"
                elseif it.start < g.day then
                    t = "bis " .. timeutil.hhmm(it["end"])
                else
                    t = timeutil.hhmm(it.start)
                end
                local label = it.summary
                if detail and it.location then label = label .. " · " .. it.location end
                if detail and it.calendar and #(self.cfg.calendars or {}) > 1 then
                    label = label .. " (" .. it.calendar .. ")"
                end
                table.insert(vg, row(rh, {
                    { w = tw, text(t, FS.body, { color = GRAY }) },
                    { w = w - tw, text(label, FS.body, { w = w - tw }) },
                }))
                used = used + rh
            end
        end
    end
    return box(w, h, vg)
end

function Sections.home(self, w, h, now, detail)
    local slot = self.state.home
    local title, th = section_title(w, "ZUHAUSE", slot, now)
    local vg = VerticalGroup:new{ align = "left", title }
    if not (slot and slot.data) then
        table.insert(vg, message(w, h - th, slot and slot.error or "Home Assistant wird geladen …"))
        return box(w, h, vg)
    end
    local groups = ha.groups(self.cfg, slot.data)
    if detail then
        local gh = line_height(FS.small) + Screen:scaleBySize(6)
        local rh = line_height(FS.body) + Screen:scaleBySize(4)
        local used = th
        local lw = math.floor(w * 0.6)
        for _, g in ipairs(groups) do
            if used + gh + rh > h then break end
            table.insert(vg, row(gh, { { w = w, text(g.title, FS.small, { bold = true }) } }))
            used = used + gh
            for _, it in ipairs(g.items) do
                if used + rh > h then break end
                table.insert(vg, row(rh, {
                    { w = lw, text(it.label, FS.body, { w = lw }) },
                    { w = w - lw, align = "right", text(it.text, FS.body, { bold = true, color = it.missing and GRAY or BLACK }) },
                }))
                used = used + rh
            end
        end
        return box(w, h, vg)
    end
    -- Übersicht: Kacheln, 3 pro Zeile
    local cols = 3
    local cw = math.floor(w / cols)
    local th2 = line_height(FS.small) + line_height(FS.body) + Screen:scaleBySize(4)
    local max_rows = math.max(1, math.floor((h - th) / th2))
    local items = {}
    for _, g in ipairs(groups) do
        for _, it in ipairs(g.items) do table.insert(items, it) end
    end
    local r = HorizontalGroup:new{ align = "top" }
    local rows_done = 0
    for i, it in ipairs(items) do
        table.insert(r, box(cw, th2, VerticalGroup:new{ align = "left",
            text(it.label, FS.small, { color = GRAY, w = cw - Screen:scaleBySize(6) }),
            text(it.text, FS.body, { bold = true, w = cw - Screen:scaleBySize(6), color = it.missing and GRAY or BLACK }),
        }))
        if i % cols == 0 or i == #items then
            table.insert(vg, r)
            rows_done = rows_done + 1
            if rows_done >= max_rows then break end
            r = HorizontalGroup:new{ align = "top" }
        end
    end
    return box(w, h, vg)
end

--- Detailansicht Bodensee, Abfuhr, Zitat
function Sections.extras(self, w, h, now)
    local vg = VerticalGroup:new{ align = "left" }
    local rh = line_height(FS.body) + Screen:scaleBySize(4)
    local gh = line_height(FS.small) + Screen:scaleBySize(8)
    local used = 0
    local function add_row(cols, hh)
        if used + hh > h then return false end
        table.insert(vg, row(hh, cols))
        used = used + hh
        return true
    end
    local lw = math.floor(w * 0.45)
    add_row({ { w = w, text((self.cfg.lake_title or "Bodensee"):upper() .. " · " .. (self.cfg.lake_name or "Romanshorn"), FS.small, { bold = true }) } }, gh)
    local ls = self.state.lake
    local ld = ls and ls.data
    if ld then
        add_row({ { w = lw, text("Pegel jetzt", FS.body) },
                  { w = w - lw, align = "right", text(lake.fmt_level(ld.level) .. " m ü. M.", FS.body, { bold = true }) } }, rh)
        if ld.ref_level then
            add_row({ { w = lw, text("vor " .. ld.days .. " Tagen", FS.body, { color = GRAY }) },
                      { w = w - lw, align = "right", text(lake.fmt_level(ld.ref_level) .. " m ü. M.", FS.body) } }, rh)
        end
        add_row({ { w = lw, text("Veränderung", FS.body, { color = GRAY }) },
                  { w = w - lw, align = "right", text(lake.fmt_delta(ld.delta_cm, ld.days), FS.body, { bold = true }) } }, rh)
        add_row({ { w = lw, text("Spannweite", FS.body, { color = GRAY }) },
                  { w = w - lw, align = "right", text(lake.fmt_level(ld.min) .. " – " .. lake.fmt_level(ld.max), FS.body) } }, rh)
        add_row({ { w = w, text("Messung " .. timeutil.hhmm(ld.updated) .. " · Daten BAFU", FS.small, { color = GRAY }) } }, rh)
    else
        add_row({ { w = w, text(ls and ls.error or "Pegel wird geladen …", FS.body, { color = GRAY, w = w }) } }, rh)
    end
    add_row({ { w = w, text(" ", FS.small) } }, gh)
    add_row({ { w = w, text("ABFUHR", FS.small, { bold = true }) } }, gh)
    local list = overview.waste_list(self, now)
    local tw = math.floor(w * 0.3)
    if #list == 0 then add_row({ { w = w, text("Keine Abfuhrdaten.", FS.body, { color = GRAY }) } }, rh) end
    local reserve = 6 * rh
    for _, e in ipairs(list) do
        if used + rh > h - reserve then break end
        add_row({ { w = tw, text(waste.day_label(e.day, now), FS.body, { bold = true }) },
                  { w = w - tw, text(e.name, FS.body, { w = w - tw }) } }, rh)
    end
    local dq = daily.pick(now, self.cfg.daily_text)
    add_row({ { w = w, text(" ", FS.small) } }, gh)
    add_row({ { w = w, text(string.upper(dq.kind), FS.small, { bold = true }) } }, gh)
    if dq.word then add_row({ { w = w, text(dq.word, FS.body, { bold = true }) } }, rh) end
    for _, line in ipairs(daily.wrap(dq.text, 48)) do
        add_row({ { w = w, text(line, FS.body, { w = w }) } }, rh)
    end
    if dq.by then add_row({ { w = w, align = "right", text("– " .. dq.by, FS.small, { color = GRAY }) } }, rh) end
    return box(w, h, vg)
end

local TITLES = { home = "Zuhause", bus = "Abfahrten", flights = "Flugzeuge", weather = "Wetter", calendar = "Kalender",
                 extras = "Bodensee · Abfuhr · Zitat" }

---------------------------------------------------------------------------
-- Widget
---------------------------------------------------------------------------

local Dashboard = InputContainer:extend{
    name = "tolinodash",
    covers_fullscreen = true,
    cfg = nil,
    view = "overview",
}

-- Ausrichtung: "hoch" oder "quer".
-- Beim Tolino passen KOReaders Drehwerte nicht zu den üblichen Namen
-- (0 ist dort hoch, 3 quer). Darum stehen die Werte für hoch und quer in den
-- Einstellungen (rot_hoch, rot_quer). "Umdrehen" dreht um 180°
-- und merkt sich das für die aktuelle Ausrichtung.
local function norm_orientation(name)
    if name == "quer" or name == "quer_rechts" or name == "quer_links" then return "quer" end
    return "hoch"
end

function Dashboard:rotationKey()
    return norm_orientation(self.cfg.orientation) == "quer" and "rot_quer" or "rot_hoch"
end

function Dashboard:wantedMode()
    local key = self:rotationKey()
    local v = tonumber(self.cfg[key])
    if v == nil then v = key == "rot_quer" and 3 or 0 end
    return v % 4
end

function Dashboard:applyOrientation()
    local want = self:wantedMode()
    local ok, err = pcall(function()
        if Screen.getRotationMode and Screen.setRotationMode and Screen:getRotationMode() ~= want then
            Screen:setRotationMode(want)
            if UIManager.onRotation then UIManager:onRotation() end
        end
    end)
    if not ok then logger.warn("tolinodash: Drehen", err) end
end

function Dashboard:logicalSize()
    return self.dimen.w, self.dimen.h
end

--- Bildschirmgrösse neu lesen. Rückgabe: true, wenn sie sich geändert hat
function Dashboard:syncScreen()
    local W, H = Screen:getWidth(), Screen:getHeight()
    if W == self.dimen.w and H == self.dimen.h then return false end
    self.dimen.w, self.dimen.h = W, H
    local range = Geom:new{ x = 0, y = 0, w = W, h = H }
    self.ges_events = {
        Tap = { GestureRange:new{ ges = "tap", range = range } },
        Swipe = { GestureRange:new{ ges = "swipe", range = range } },
        Hold = { GestureRange:new{ ges = "hold", range = range } },
    }
    return true
end

--- Nach einer Drehung einige Male nachmessen, bis Android die Grösse meldet
function Dashboard:scheduleResync()
    if not self.resync_fn then
        self.resync_fn = function()
            if self:syncScreen() then self:repaint("full") end
        end
    end
    UIManager:unschedule(self.resync_fn)
    for _, t in ipairs({ 0.3, 1, 2, 4 }) do UIManager:scheduleIn(t, self.resync_fn) end
end

function Dashboard:afterRotate()
    self.view = "overview"
    self:syncScreen()
    self:repaint("full")
    self:scheduleResync()
end

function Dashboard:setOrientation(name)
    self.cfg.orientation = norm_orientation(name)
    if self.save_setting then self.save_setting("orientation", self.cfg.orientation) end
    self:applyOrientation()
    self:afterRotate()
end

--- Um 180° drehen und für die aktuelle Ausrichtung merken
function Dashboard:flip()
    local key = self:rotationKey()
    local v = (self:wantedMode() + 2) % 4
    self.cfg[key] = v
    if self.save_setting then self.save_setting(key, v) end
    self:applyOrientation()
    self:afterRotate()
end

-- KOReader meldet geänderte Bildschirmmasse
function Dashboard:onSetDimensions()
    self:scheduleResync()
end
Dashboard.onScreenResize = Dashboard.onSetDimensions

function Dashboard:init()
    self:applyOrientation()
    self.dimen = Geom:new{ x = 0, y = 0, w = Screen:getWidth(), h = Screen:getHeight() }
    self.state = self.state or {}
    self.due = {}
    self.fails = {}
    self.queue = {}
    self.repaints = 0
    self.regions = {}
    local range = Geom:new{ x = 0, y = 0, w = self.dimen.w, h = self.dimen.h }
    self.ges_events = {
        Tap = { GestureRange:new{ ges = "tap", range = range } },
        Swipe = { GestureRange:new{ ges = "swipe", range = range } },
        Hold = { GestureRange:new{ ges = "hold", range = range } },
    }
    self.tick_fn = function() self:onTick() end
    self.step_fn = function() self:onStep() end
    self:build()
end

function Dashboard:build()
    local now = os.time()
    self:syncScreen()
    local W, H = self:logicalSize()
    if self.view == "overview" then
        if self.cfg._plugin_path then overview.icon_dir = self.cfg._plugin_path .. "/icons" end
        local ok, root, regions = pcall(overview.build, self, W, H, now, self:modeLabel(now))
        if ok then
            self[1] = root
            self.regions = regions
            return
        end
        logger.err("tolinodash: Übersicht", root)
        -- Rückfall auf die einfache Listenansicht
    end
    local pad = Screen:scaleBySize(12)
    local w = W - 2 * pad
    local gap = Screen:scaleBySize(10)
    local content = VerticalGroup:new{ align = "left" }
    self.regions = {}

    local header_h = line_height(FS.clock) + Screen:scaleBySize(6)
    table.insert(content, Sections.header(self, w, header_h, now))
    table.insert(content, hline(w, Screen:scaleBySize(2)))
    table.insert(content, VerticalSpan:new{ width = gap })
    local y = pad + header_h + Screen:scaleBySize(2) + gap
    local avail = H - 2 * pad - header_h - Screen:scaleBySize(2) - gap

    local function add(name, h, detail)
        local ok, widget = pcall(Sections[name], self, w, h, now, detail)
        if not ok then
            logger.err("tolinodash: Fehler beim Zeichnen von", name, widget)
            widget = message(w, h, "Anzeigefehler: " .. tostring(widget))
        end
        table.insert(content, widget)
        table.insert(self.regions, { y0 = y, y1 = y + h + gap, name = name })
        y = y + h + gap
        table.insert(content, VerticalSpan:new{ width = gap })
    end

    if self.view == "overview" then
        local with_home = ha.enabled(self.cfg)
        local usable = avail - (with_home and 4 or 3) * gap
        local has_flights = self.state.flights and self.state.flights.data and #self.state.flights.data > 0
        local fl_h = math.floor(usable * (has_flights and 0.14 or 0.08))
        local we_h = math.floor(usable * (with_home and 0.26 or 0.30))
        local bus_h = math.floor(usable * (with_home and 0.25 or 0.29))
        local home_h = with_home and math.floor(usable * 0.14) or 0
        local cal_h = usable - fl_h - we_h - bus_h - home_h
        add("weather", we_h)
        if with_home then add("home", home_h) end
        add("bus", bus_h)
        add("flights", fl_h)
        add("calendar", cal_h)
    else
        table.insert(content, text("‹ " .. (TITLES[self.view] or "") .. "  ·  Tippen für Übersicht",
            FS.small, { color = GRAY }))
        table.insert(content, VerticalSpan:new{ width = gap })
        local th = line_height(FS.small) + gap
        y = y + th
        add(self.view, avail - th - gap, true)
    end

    self[1] = FrameContainer:new{
        bordersize = 0, margin = 0, padding = pad, background = WHITE,
        width = W, height = H,
        box(w, H - 2 * pad, content),
    }
end

--- Liegt gerade ein anderes Fenster (Hinweis, Menü) über dem Dashboard?
function Dashboard:isCovered()
    local ok, top = pcall(function() return UIManager:getTopWidget() end)
    if not ok or top == nil then return false end
    return top ~= self and top ~= self.name
end

function Dashboard:repaint(mode)
    self:build()
    self.repaints = self.repaints + 1
    local now = os.time()
    -- Nach einem Hinweis/Menü bleiben auf E-Ink Geisterbilder: dann voll auffrischen
    if self:isCovered() then
        self.was_covered = true
    elseif self.was_covered then
        self.was_covered = false
        mode = "full"
    end
    local every = self.cfg.full_refresh_every or 10
    local minutes = self.cfg.full_refresh_minutes or 3
    if not mode then
        mode = "ui"
        if (every > 0 and self.repaints % every == 0)
            or (minutes > 0 and now - (self.last_full or 0) >= minutes * 60) then
            mode = "full"
        end
    end
    if mode == "full" then self.last_full = now end
    UIManager:setDirty(self, function() return mode, self.dimen end)
end

--- Menü schliessen und danach sauber (voll) neu zeichnen
function Dashboard:closeDialog(dialog)
    UIManager:close(dialog)
    UIManager:scheduleIn(0.2, function() self:repaint("full") end)
end

--- true, wenn am Strom (oder Modus fest auf "live").
function Dashboard:isLive()
    local mode = self.cfg.power_mode or "auto"
    if mode == "live" then return true end
    if mode == "eco" then return false end
    local ok, charging = pcall(function()
        local p = Device:getPowerDevice()
        return p and p:isCharging()
    end)
    if not ok then return true end -- unbekannt: lieber live
    return charging and true or false
end

function Dashboard:modeLabel(now)
    if self.live == false then
        return (self.cfg.place_name or "") .. " · Sparmodus · Ein-Taste: aktualisieren"
    end
    local l = ""
    if self.light_why == "keine Berechtigung" then l = " · Licht: Berechtigung fehlt"
    elseif self.light_why then l = " · Licht " .. (self.light_on and "an" or "aus") end
    return (self.cfg.place_name or "") .. " · Live · aktualisiert " .. timeutil.hhmm(now) .. l
end

--- Aktuellen Bildschirm als Tolino-Schlafbild speichern.
function Dashboard:saveSleepImage()
    local path = self.cfg.sleep_image_path
    if not path or path == "" then return end
    local ok, err = pcall(function()
        UIManager:forceRePaint()
        local tmp = path .. ".tmp.jpg"
        if Screen.bb:writeToFile(tmp, "jpg", 90, true) == false then error("Schreiben fehlgeschlagen") end
        os.remove(path)
        assert(os.rename(tmp, path))
    end)
    if not ok then logger.warn("tolinodash: Schlafbild", err) end
end

function Dashboard:isOnline()
    local ok, on = pcall(function() return NetworkMgr:isConnected() end)
    return (not ok) or on ~= false
end

--- Fällige Quellen bestimmen und nacheinander abrufen.
-- Jede Quelle läuft in einem eigenen Schritt. Zwischen den Schritten kommt
-- KOReader wieder zum Zug, damit Tippen und Wischen nicht lange warten.
function Dashboard:onTick(force)
    UIManager:unschedule(self.tick_fn)
    UIManager:unschedule(self.step_fn)
    local now = os.time()
    local live = self:isLive()
    if live ~= self.live then
        self.live = live
        self:keepAwake(live)
        -- beim Wechsel in den Sparmodus einmal alles frisch holen
        if not live then force = true end
        self:updateLight()
    end
    local intervals = self.cfg.refresh or {}
    self.queue = {}
    if self:isOnline() then
        for _, name in ipairs(ORDER) do
            if force or now >= (self.due[name] or 0) then
                -- vorläufig, damit ein paralleler Tick die Quelle nicht doppelt holt
                self.due[name] = now + (intervals[name] or 60)
                table.insert(self.queue, name)
            end
        end
    else
        for _, name in ipairs(ORDER) do
            self.state[name] = self.state[name] or {}
            self.state[name].error = "offline"
        end
        -- Sparmodus nach dem Aufwachen: WLAN braucht evtl. noch etwas
        if not live and (self.eco_retries or 0) < 3 then
            self.eco_retries = (self.eco_retries or 0) + 1
            UIManager:scheduleIn(10, self.tick_fn)
            return
        end
    end
    self.eco_retries = 0
    self.tick_force = force
    if #self.queue > 0 then
        UIManager:scheduleIn(0.05, self.step_fn)
    else
        self:finishTick(false)
    end
end

--- Eine Quelle abrufen, dann der Bedienung Vorrang lassen.
function Dashboard:onStep()
    local name = table.remove(self.queue or {}, 1)
    if not name then
        self:finishTick(true)
        return
    end
    local intervals = self.cfg.refresh or {}
    local now = os.time()
    local before = self.state[name] and self.state[name].updated
    local ok, err = pcall(sources[name], self.cfg, self.state, now)
    if not ok then
        logger.err("tolinodash: Quelle", name, err)
        self.state[name] = self.state[name] or {}
        self.state[name].error = "Fehler"
    end
    local slot = self.state[name]
    local failed = not ok or (slot and slot.error and slot.updated == before)
    if failed then
        -- Backoff: ein langsamer oder kaputter Dienst bremst nicht ständig
        self.fails[name] = (self.fails[name] or 0) + 1
        -- erneuter Versuch nach 1, 2, 4 … Minuten (Busse: ab 30 s), höchstens 10 Min.
        local base = math.min(intervals[name] or 60, 60)
        self.due[name] = now + math.min(base * 2 ^ (self.fails[name] - 1), 600)
    else
        self.fails[name] = 0
        self.due[name] = now + (intervals[name] or 60)
    end
    UIManager:scheduleIn(0.05, self.step_fn)
end

--- Frontlicht nach Tageslicht setzen (nur bei Änderungen, damit Handeinstellungen bleiben)
function Dashboard:updateLight(force)
    local lc = self.cfg.frontlight or {}
    if lc.mode == "nie_steuern" then return end
    local okc, charging = pcall(function() return Device:getPowerDevice():isCharging() end)
    if not okc or charging == nil then charging = self.live ~= false end
    local wd = self.state.weather and self.state.weather.data
    local on, why = light.decide(lc, wd, os.time(), charging, self.light_on)
    self.light_why = why
    if on == self.light_on and not force then return end
    self.light_on = on
    -- Ohne Android-Berechtigung "Systemeinstellungen ändern" zeigt KOReader bei
    -- jedem Versuch einen Hinweis. Dann lieber gar nicht schalten.
    if Device.isAndroid and Device:isAndroid() then
        local okp, can = pcall(function()
            local android = require("android")
            if android.settings and android.settings.canWrite then return android.settings.canWrite() end
            return true
        end)
        if okp and can == false then
            self.light_why = "keine Berechtigung"
            self.light_on = nil
            return
        end
    end
    local ok, err = pcall(function()
        if Device.hasFrontlight and not Device:hasFrontlight() then return end
        local powerd = Device:getPowerDevice()
        if on then
            local lvl = lc.level or 40
            local mn, mx = powerd.fl_min or 0, powerd.fl_max or 100
            powerd:setIntensity(math.floor(mn + (mx - mn) * lvl / 100 + 0.5))
            if powerd.turnOnFrontlight then powerd:turnOnFrontlight() end
        else
            if powerd.turnOffFrontlight then powerd:turnOffFrontlight() end
        end
    end)
    if not ok then logger.warn("tolinodash: Licht", err) end
end

function Dashboard:cycleLightMode()
    local lc = self.cfg.frontlight or {}
    self.cfg.frontlight = lc
    local cur = lc.mode or "auto"
    local nxt = "auto"
    for i, m in ipairs(light.MODES) do
        if m == cur then nxt = light.MODES[i % #light.MODES + 1] end
    end
    lc.mode = nxt
    if self.save_setting then self.save_setting("frontlight_mode", nxt) end
    self:updateLight(true)
end

local RADII = { 5, 10, 15, 20, 30, 50 }

--- Flugzeug-Umkreis weiterschalten, speichern und sofort neu abfragen
function Dashboard:cycleRadius()
    local cur = self.cfg.flight_radius_km or 20
    local nxt = RADII[1]
    for i, r in ipairs(RADII) do
        if r == cur then nxt = RADII[i % #RADII + 1] end
    end
    self.cfg.flight_radius_km = nxt
    if self.save_setting then self.save_setting("flight_radius_km", nxt) end
    self.due.flights = 0
    UIManager:scheduleIn(0.3, self.tick_fn)
end

function Dashboard:finishTick(fetched)
    local now = os.time()
    self:updateLight()
    local live = self.live ~= false
    if live then self:keepAwake(true, true) end
    local force = self.tick_force
    self.tick_force = nil
    local intervals = self.cfg.refresh or {}
    local minute = math.floor(now / 60)
    if fetched or minute ~= self.last_minute or force then
        self.last_minute = minute
        self:repaint(not live and "full" or nil)
    end
    if live then
        UIManager:scheduleIn(intervals.tick or 15, self.tick_fn)
    else
        -- Sparmodus: Bild ablegen und das Tolino schlafen lassen. Nur noch
        -- selten prüfen, ob wieder ein Kabel steckt (läuft nur, solange wach).
        UIManager:nextTick(function() self:saveSleepImage() end)
        UIManager:scheduleIn(60, self.tick_fn)
    end
end

function Dashboard:onShow()
    self:scheduleResync()
    UIManager:setDirty(self, function() return "full", self.dimen end)
    -- erst anzeigen, dann im nächsten Durchlauf die Daten holen
    UIManager:scheduleIn(0.5, self.tick_fn)
    return true
end

function Dashboard:onTap(_, ges)
    if self.view ~= "overview" then
        self.view = "overview"
        self:repaint("flashui")
        return true
    end
    local x = ges and ges.pos and ges.pos.x
    local y = ges and ges.pos and ges.pos.y
    if y then
        for _, r in ipairs(self.regions) do
            if y >= r.y0 and y < r.y1 and (not r.x0 or not x or (x >= r.x0 and x < r.x1)) then
                self.view = r.name
                self:repaint("flashui")
                return true
            end
        end
    end
    return true
end

function Dashboard:onSwipe()
    self:onTick(true)
    return true
end

function Dashboard:onHold()
    local dialog
    dialog = ButtonDialog:new{
        buttons = {
            { { text = "Jetzt aktualisieren", callback = function()
                self:closeDialog(dialog)
                self:onTick(true)
            end } },
            { { text = "Hochformat", callback = function()
                self:closeDialog(dialog)
                self:setOrientation("hoch")
            end }, { text = "Querformat", callback = function()
                self:closeDialog(dialog)
                self:setOrientation("quer")
            end }, { text = "Umdrehen", callback = function()
                self:closeDialog(dialog)
                self:flip()
            end } },
            { { text = string.format("Flugzeug-Umkreis: %d km (ändern)", self.cfg.flight_radius_km or 20),
                callback = function()
                    self:cycleRadius()
                    UIManager:close(dialog)
                    self:onHold()
                end } },
            { { text = light.LABELS[(self.cfg.frontlight or {}).mode or "auto"] .. " (ändern)", callback = function()
                self:closeDialog(dialog)
                self:cycleLightMode()
            end } },
            { { text = "Bildschirm neu zeichnen", callback = function()
                self:closeDialog(dialog)
                self:repaint("full")
            end } },
            { { text = "Dashboard schliessen", callback = function()
                UIManager:close(dialog)
                self:onClose()
            end } },
            { { text = "Abbrechen", callback = function() self:closeDialog(dialog) end } },
        },
    }
    UIManager:show(dialog)
    return true
end

function Dashboard:onClose()
    UIManager:close(self)
    return true
end

function Dashboard:onCloseWidget()
    if self.resync_fn then UIManager:unschedule(self.resync_fn) end
    UIManager:unschedule(self.tick_fn)
    UIManager:unschedule(self.step_fn)
    self:keepAwake(false)
    UIManager:setDirty(nil, "full")
end

--- Bildschirm an lassen (Android/Tolino) und Standby verhindern.
-- reassert: im Live-Modus bei jedem Durchlauf erneut setzen, weil KOReader
-- nach dem Aufwachen oder nach Menüs seinen eigenen Timeout wieder einstellt.
function Dashboard:keepAwake(on, reassert)
    if not self.cfg.keep_screen_on then return end
    if on == self._awake and not reassert then return end
    if on ~= self._awake then
        if on then UIManager:preventStandby() else UIManager:allowStandby() end
    end
    self._awake = on
    if Device:isAndroid() then
        local ok, err = pcall(function()
            local android = require("android")
            local C = require("ffi").C
            if on then
                local cur = android.timeout.get()
                if cur ~= C.AKEEP_SCREEN_ON_ENABLED and not self._old_saved then
                    self._old_timeout = cur
                    self._old_saved = true
                end
                if cur ~= C.AKEEP_SCREEN_ON_ENABLED then android.timeout.set(C.AKEEP_SCREEN_ON_ENABLED) end
            else
                android.timeout.set(self._old_timeout or C.AKEEP_SCREEN_ON_DISABLED)
                self._old_saved = false
            end
        end)
        if not ok then logger.warn("tolinodash: Bildschirm-Timeout", err) end
    end
end

-- Nach dem Aufwachen sofort aktualisieren
function Dashboard:onResume()
    self.due = {}
    -- nach dem Aufwachen braucht das WLAN einige Sekunden
    UIManager:scheduleIn(self.live == false and 8 or 2, self.tick_fn)
end

-- Kabel ein-/ausstecken: Modus sofort neu prüfen
function Dashboard:onCharging()
    UIManager:scheduleIn(1, self.tick_fn)
end
Dashboard.onNotCharging = Dashboard.onCharging

return Dashboard
