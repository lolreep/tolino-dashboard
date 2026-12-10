--[[--
Übersicht im Kachel-Stil mit Grafiken (Variante C).
Koordinaten sind für 1072×1448 Pixel (Tolino Shine 4) angegeben und werden
auf die tatsächliche Bildschirmgrösse skaliert.
]]

local Device = require("device")
local Font = require("ui/font")
local ImageWidget = require("ui/widget/imagewidget")
local TextWidget = require("ui/widget/textwidget")
local Screen = Device.screen

local draw = require("tdash.draw")
local timeutil = require("tdash.timeutil")
local weather = require("tdash.weather")
local bus = require("tdash.bus")
local flights = require("tdash.flights")
local ical = require("tdash.ical")
local ha = require("tdash.homeassistant")
local lake = require("tdash.lake")
local waste = require("tdash.waste")
local daily = require("tdash.daily")

local B, W_, DARK, MID, LIGHT, PALE = draw.BLACK, draw.WHITE, draw.DARK, draw.MID, draw.LIGHT, draw.PALE

local O = {}

-- Pfad zu den Symbolen (wird von main.lua gesetzt)
O.icon_dir = "plugins/tolinodash.koplugin/icons"

local S = 1      -- Skalierung Entwurf -> Bildschirm
local K = 1      -- KOReader-Schriftskalierung

local function px(v) return math.floor(v * S + 0.5) end

local function T(str, size, opts)
    opts = opts or {}
    return TextWidget:new{
        text = str or "",
        face = Font:getFace("cfont", math.max(6, size * S / K)),
        bold = opts.bold,
        fgcolor = opts.color or B,
        max_width = opts.w and px(opts.w) or nil,
    }
end

local function icon(name, size)
    return ImageWidget:new{
        file = O.icon_dir .. "/" .. name .. ".svg",
        width = px(size), height = px(size),
        alpha = true,
    }
end

--- Karte mit Rahmen, Symbol und Titel. Rückgabe: Abs-Widget
local function card(x, y, w, h, title, ic, opts)
    opts = opts or {}
    local inv = opts.inverted
    local c = draw.Abs:new{
        w = px(w), h = px(h),
        background = inv and B or W_,
        border = px(3), border_color = B, radius = px(18),
    }
    local tx = 20
    if ic then
        c:add(icon(ic, 28), px(18), px(14))
        tx = 54
    end
    c:add(T(title, 20, { bold = true, color = inv and W_ or DARK, w = w - tx - 140 }), px(tx), px(18))
    if opts.right and opts.right ~= "" then
        c:add(T(opts.right, 20, { color = inv and LIGHT or MID, w = 200 }), px(w - 20), px(18), "right")
    end
    c._x, c._y = x, y
    return c
end

local function msg(c, text, y, inv)
    c:add(T(text, 24, { color = inv and LIGHT or MID, w = c.w / S - 40 }), px(20), px(y))
end

---------------------------------------------------------------------------
-- Karten
---------------------------------------------------------------------------

local function weather_card(self, x, y, w, h, now)
    local slot = self.state.weather
    local status = (slot and slot.error and slot.updated) and ("Stand " .. timeutil.hhmm(slot.updated)) or "MeteoSchweiz"
    local c = card(x, y, w, h, "WETTER " .. string.upper(self.cfg.place_name or ""), "thermometer", { right = status })
    local wd = slot and slot.data
    if not wd then
        msg(c, slot and slot.error or "Wetter wird geladen …", 70)
        return c
    end
    local cur = wd.current or {}
    c:add(icon(weather.icon_name(cur.code), 120), px(18), px(56))
    c:add(T(weather.fmt_temp(cur.temp), 110, { bold = true }), px(150), px(44))
    c:add(T(weather.summary(wd, now), 26, { bold = true, w = w - 40 }), px(20), px(178))

    local extra = {}
    local hacfg = self.cfg.homeassistant
    local hv = self.state.home and self.state.home.data
    if hacfg and hv and hacfg.outdoor_temp and hv[hacfg.outdoor_temp]
        and type(hv[hacfg.outdoor_temp].value) == "number" then
        table.insert(extra, "Station " .. ha.format(hv[hacfg.outdoor_temp]))
    end
    if cur.feels then table.insert(extra, "gefühlt " .. weather.fmt_temp(cur.feels)) end
    if cur.wind then table.insert(extra, string.format("Wind %d", math.floor(cur.wind + 0.5))) end
    c:add(T(table.concat(extra, " · "), 20, { color = DARK, w = w - 40 }), px(20), px(212))

    -- 12-Stunden-Kurve mit Regenbalken
    local n = math.min(13, #wd.hours)
    if n >= 2 then
        local gx, gy, gw, gh = 30, 256, w - 60, 96
        local temps, rain = {}, {}
        local tmin, tmax = math.huge, -math.huge
        for i = 1, n do
            local hr = wd.hours[i]
            temps[i] = hr.temp or 0
            rain[i] = hr.precip or 0
            tmin = math.min(tmin, temps[i]); tmax = math.max(tmax, temps[i])
        end
        tmin, tmax = tmin - 1, tmax + 1
        local function pt(i)
            return gx + gw * (i - 1) / (n - 1), gy + gh * 0.65 * (1 - (temps[i] - tmin) / (tmax - tmin))
        end
        c.draw = function(bb, ox, oy)
            local function X(v) return ox + px(v) end
            local function Y(v) return oy + px(v) end
            for i = 1, n do
                if rain[i] > 0.05 then
                    local bx = gx + gw * (i - 1) / (n - 1)
                    local bh = math.min(rain[i] / 1.5, 1) * gh * 0.38
                    draw.rect(bb, X(bx - 9), Y(gy + gh - bh), px(18), px(bh), LIGHT)
                end
            end
            draw.rect(bb, X(gx), Y(gy + gh), px(gw), 1, MID)
            for i = 1, n - 1 do
                local x0, y0 = pt(i)
                local x1, y1 = pt(i + 1)
                draw.line(bb, X(x0), Y(y0), X(x1), Y(y1), px(4), B)
            end
            for i = 1, n, 4 do
                local x0, y0 = pt(i)
                draw.dot(bb, X(x0), Y(y0), px(6), B)
            end
        end
        for i = 1, n, 4 do
            local x0, y0 = pt(i)
            c:add(T(weather.fmt_temp(temps[i]), 20, { bold = true }), px(x0), px(y0 - 32), "center")
            c:add(T(os.date("%H", wd.hours[i].time), 18, { color = MID }), px(x0), px(gy + gh + 4), "center")
        end
    end

    -- nächste drei Tage
    local dw = (w - 40) / 3
    for i = 2, math.min(4, #wd.days) do
        local d = wd.days[i]
        local cx = 20 + (i - 2) * dw + dw / 2
        local wd_ = timeutil.WEEKDAYS_SHORT[os.date("*t", d.time).wday]
        c:add(T(wd_, 20, { bold = true }), px(cx), px(400), "center")
        c:add(icon(weather.icon_name(d.code), 36), px(cx - 18), px(426))
        c:add(T(weather.fmt_temp(d.tmin) .. " / " .. weather.fmt_temp(d.tmax), 20), px(cx), px(466), "center")
    end
    return c
end

---------------------------------------------------------------------------
-- Bodensee, Abfuhr, Zitat (solange Home Assistant nicht eingerichtet ist)
---------------------------------------------------------------------------

--- Nächste Abfuhren aus Einstellungen und optionalem ICS
local function waste_list(self, now)
    local slot = self.state.waste
    local ok, list = pcall(waste.collect, self.cfg.waste, now, slot and slot.data and slot.data.items)
    return ok and list or {}
end
O.waste_list = waste_list

--- Pegel-Verlauf als Kurve in den Bereich gx..gx+gw / gy..gy+gh zeichnen
local function lake_chart(c, ld, gx, gy, gw, gh, now)
    local pts = ld.points or {}
    if #pts < 2 then return nil end
    local t1 = ld.updated or pts[#pts].t
    local t0 = t1 - (ld.days or 5) * 86400
    local lo, hi = ld.min, ld.max
    -- mindestens 6 cm Spannweite, damit Messrauschen nicht wie ein Sturz aussieht
    if hi - lo < 0.06 then
        local mid = (hi + lo) / 2
        lo, hi = mid - 0.03, mid + 0.03
    end
    local function P(p)
        local fx = math.max(0, math.min(1, (p.t - t0) / (t1 - t0)))
        return gx + gw * fx, gy + gh * (1 - (p.v - lo) / (hi - lo))
    end
    -- Tagesstriche mit Wochentag
    local ticks = {}
    local d = timeutil.day_start(t1)
    while d > t0 do
        local fx = (d - t0) / (t1 - t0)
        table.insert(ticks, gx + gw * fx)
        local t = os.date("*t", d)
        c:add(T(timeutil.WEEKDAYS_SHORT[t.wday], 15, { color = MID }), px(gx + gw * fx + 4), px(gy + gh + 2))
        d = timeutil.add_days(d, -1)
    end
    return function(bb, ox, oy)
        draw.rect(bb, ox + px(gx), oy + px(gy + gh), px(gw), 1, MID)
        for _, tx in ipairs(ticks) do draw.rect(bb, ox + px(tx), oy + px(gy), 1, px(gh), PALE) end
        local px0, py0 = P(pts[1])
        for i = 2, #pts do
            local x1, y1 = P(pts[i])
            draw.line(bb, ox + px(px0), oy + px(py0), ox + px(x1), oy + px(y1), px(3), B)
            px0, py0 = x1, y1
        end
        draw.dot(bb, ox + px(px0), oy + px(py0), px(6), B)
    end
end

local function extras_card(self, x, y, w, h, now)
    local c = card(x, y, w, h, (self.cfg.lake_title or "Bodensee"):upper() .. " · ABFUHR", "welle", { right = "" })
    local paint = {}
    -- Pegel
    local ls = self.state.lake
    local ld = ls and ls.data
    local station = self.cfg.lake_name or "Romanshorn"
    if ld then
        c:add(T(lake.fmt_level(ld.level), 50, { bold = true }), px(20), px(56))
        c:add(T("m ü. M.", 18, { color = MID }), px(20), px(122))
        local dl = lake.fmt_delta(ld.delta_cm, ld.days)
        c:add(T(dl ~= "" and dl or station, 18, { bold = dl ~= "", color = dl ~= "" and B or MID, w = 200 }), px(20), px(146))
        local f = lake_chart(c, ld, 230, 64, w - 250, 84, now)
        if f then table.insert(paint, f) end
        if ls.error then c:add(T("Stand " .. timeutil.hhmm(ld.updated or ls.updated), 15, { color = MID }), px(w - 20), px(22), "right") end
    else
        c:add(T(ls and ls.error or "Pegel wird geladen …", 22, { color = MID, w = w - 40 }), px(20), px(70))
    end
    local sep1 = 176
    -- Abfuhr
    local yy = sep1 + 12
    c:add(icon("abfall", 26), px(18), px(yy))
    c:add(T("Nächste Abfuhr", 20, { bold = true, color = DARK }), px(52), px(yy + 2))
    yy = yy + 36
    local nexts = waste.next_per_kind(waste_list(self, now), 3)
    local pills = {}
    if #nexts == 0 then
        c:add(T("Keine Abfuhrdaten (config.local.lua).", 20, { color = MID, w = w - 40 }), px(20), px(yy))
        yy = yy + 32
    end
    for _, e in ipairs(nexts) do
        local lbl = waste.day_label(e.day, now)
        local soon = lbl == "Heute" or lbl == "Morgen"
        if soon then table.insert(pills, yy) end
        c:add(T(lbl, 21, { bold = true, color = soon and W_ or B, w = 130 }), px(soon and 30 or 20), px(yy))
        c:add(T(e.name, 21, { bold = soon, w = w - 180 }), px(160), px(yy))
        yy = yy + 32
    end
    local sep2 = yy + 4
    -- Zitat oder Wort des Tages
    local dq = daily.pick(now, self.cfg.daily_text)
    yy = sep2 + 10
    c:add(icon("zitat", 22), px(20), px(yy + 2))
    c:add(T(dq.kind, 18, { bold = true, color = DARK }), px(52), px(yy + 2))
    yy = yy + 30
    local room = h - 20 - yy
    if dq.word then
        c:add(T(dq.word, 30, { bold = true, w = w - 40 }), px(20), px(yy))
        yy = yy + 40
        for _, line in ipairs(daily.wrap(dq.text, math.floor((w - 40) / 11), math.max(1, math.floor((room - 40) / 28)))) do
            c:add(T(line, 20, { w = w - 40 }), px(20), px(yy))
            yy = yy + 28
        end
    else
        local max_lines = math.max(1, math.floor((room - 22) / 27))
        for _, line in ipairs(daily.wrap(dq.text, math.floor((w - 40) / 10.6), max_lines)) do
            c:add(T(line, 20, { w = w - 40 }), px(20), px(yy))
            yy = yy + 27
        end
        c:add(T("– " .. dq.by, 17, { color = MID, w = w - 40 }), px(w - 20), px(math.min(yy + 1, h - 36)), "right")
    end
    c.draw = function(bb, ox, oy)
        draw.rect(bb, ox + px(20), oy + px(sep1), px(w - 40), px(2), LIGHT)
        draw.rect(bb, ox + px(20), oy + px(sep2), px(w - 40), px(2), LIGHT)
        for _, py in ipairs(pills) do
            draw.round_rect(bb, ox + px(16), oy + px(py - 3), px(124), px(32), B, px(8))
        end
        for _, f in ipairs(paint) do f(bb, ox, oy) end
    end
    return c
end

--- Kurzfassung für die Fusszeile der Zuhause-Karte (mit Home Assistant)
local function extras_line(self, now)
    local parts = {}
    local ld = self.state.lake and self.state.lake.data
    if ld then
        local dl = ld.delta_cm and (" (" .. lake.fmt_delta(ld.delta_cm, ld.days):gsub(" in .*", "") .. ")") or ""
        table.insert(parts, "See " .. lake.fmt_level(ld.level) .. dl)
    end
    local nx = waste.next_per_kind(waste_list(self, now), 1)[1]
    if nx then table.insert(parts, waste.day_label(nx.day, now) .. " " .. nx.name) end
    return table.concat(parts, " · ")
end

local function home_card(self, x, y, w, h, now)
    local slot = self.state.home
    local status = (slot and slot.error and slot.updated) and ("Stand " .. timeutil.hhmm(slot.updated)) or ""
    local c = card(x, y, w, h, "ZUHAUSE", "haus", { right = status })
    if not ha.enabled(self.cfg) then
        msg(c, "Home Assistant ist noch nicht eingerichtet (config.local.lua).", 70)
        return c
    end
    if not (slot and slot.data) then
        msg(c, slot and slot.error or "Home Assistant wird geladen …", 70)
        return c
    end
    local temps, powers, others = {}, {}, {}
    for _, g in ipairs(ha.groups(self.cfg, slot.data)) do
        for _, it in ipairs(g.items) do
            if it.kind == "temp" and it.bar then table.insert(temps, it)
            elseif it.kind == "power" and it.bar then table.insert(powers, it)
            else table.insert(others, it) end
        end
    end
    local bars = {}
    local yy = 64
    local footer = extras_line(self, now)
    local bottom = footer ~= "" and h - 80 or h - 44
    if footer ~= "" then
        table.insert(bars, { sep = h - 56 })
        c:add(T(footer, 20, { bold = true, w = w - 40 }), px(20), px(h - 46))
    end
    local function bar_row(it, fill, big)
        c:add(T(it.label, big and 22 or 20, { color = DARK, w = w - 200 }), px(20), px(yy))
        c:add(T(it.text, big and 30 or 24, { bold = true, color = it.missing and MID or B }), px(w - 20), px(yy - (big and 4 or 2)), "right")
        table.insert(bars, { y = yy + (big and 36 or 30), f = it.fraction, fill = fill, hgt = big and 8 or 12 })
        yy = yy + (big and 68 or 58)
    end
    for _, it in ipairs(temps) do
        if yy + 68 > bottom then break end
        bar_row(it, B, true)
    end
    if #powers > 0 and yy + 44 + 58 <= bottom then
        local sep = yy + 2
        table.insert(bars, { sep = sep })
        yy = yy + 16
        c:add(icon("energie", 30), px(18), px(yy))
        c:add(T("Energie jetzt", 22, { bold = true }), px(56), px(yy + 4))
        yy = yy + 44
        for i, it in ipairs(powers) do
            if yy + 58 > bottom then break end
            bar_row(it, i == 1 and B or MID, false)
        end
    end
    if #others > 0 then
        local parts = {}
        for _, it in ipairs(others) do table.insert(parts, it.label .. " " .. it.text) end
        c:add(T(table.concat(parts, " · "), 20, { color = DARK, w = w - 40 }), px(20), px(math.min(yy, bottom)))
    end
    c.draw = function(bb, ox, oy)
        for _, b in ipairs(bars) do
            if b.sep then
                draw.rect(bb, ox + px(20), oy + px(b.sep), px(w - 40), px(2), LIGHT)
            else
                local bx, bw = ox + px(20), px(w - 40)
                draw.round_rect(bb, bx, oy + px(b.y), bw, px(b.hgt), PALE, px(b.hgt / 2))
                if b.f > 0 then
                    draw.round_rect(bb, bx, oy + px(b.y), math.max(px(b.hgt), bw * b.f), px(b.hgt), b.fill, px(b.hgt / 2))
                end
            end
        end
    end
    return c
end

local function bus_card(self, x, y, w, h, now)
    local slot = self.state.bus
    local status = (slot and slot.error and slot.updated) and ("Stand " .. timeutil.hhmm(slot.updated)) or "Echtzeit"
    local c = card(x, y, w, h, "ABFAHRTEN " .. string.upper(self.cfg.bus_station or ""), "bus-weiss",
        { inverted = true, right = status })
    local list = slot and slot.data
    if not list then
        msg(c, slot and slot.error or "Abfahrten werden geladen …", 70, true)
        return c
    end
    list = bus.visible(list, now)
    if #list == 0 then
        msg(c, slot.error and "Keine aktuellen Abfahrtsdaten." or "Keine Abfahrten in nächster Zeit.", 70, true)
        return c
    end
    local rows = math.max(1, math.floor((h - 70) / 52))
    local shapes = {}
    local yy = 60
    for i = 1, math.min(rows, #list) do
        local d = list[i]
        table.insert(shapes, { kind = "badge", y = yy })
        -- dreistellige Linien (z.B. 200) etwas kleiner, damit sie ins Schild passen
        local lsize = #d.line >= 3 and 21 or 26
        c:add(T(d.line, lsize, { bold = true, w = 52 }), px(48), px(yy + 21), "center", "middle")
        local dest_w = w - 96 - 270
        c:add(T(d.to, 30, { color = d.cancelled and MID or W_, w = dest_w }), px(96), px(yy + 5))
        local dl = bus.delay_label(d)
        if dl ~= "" then
            table.insert(shapes, { kind = "delay", y = yy })
            c:add(T(dl, 20, { bold = true, color = W_ }), px(w - 223), px(yy + 21), "center", "middle")
        end
        if not d.cancelled and (d.real - now) < 3600 then
            local mins = (d.real - now) / 60
            table.insert(shapes, { kind = "progress", y = yy, f = math.max(0.08, math.min(1, 1 - mins / 30)) })
        end
        local cd = bus.countdown(d, now)
        local cd_size = cd:find(":") and 28 or 34
        c:add(T(cd, cd_size, { bold = true, color = W_ }), px(w - 20), px(yy + 3 + (34 - cd_size) / 2), "right")
        yy = yy + 52
    end
    c.draw = function(bb, ox, oy)
        for _, s in ipairs(shapes) do
            local sy = oy + px(s.y)
            if s.kind == "badge" then
                draw.round_rect(bb, ox + px(20), sy, px(56), px(42), W_, px(8))
            elseif s.kind == "delay" then
                draw.frame(bb, ox + px(w - 250), sy + px(6), px(54), px(30), px(2), W_, px(6))
            elseif s.kind == "progress" then
                local bx = ox + px(w - 180)
                draw.frame(bb, bx, sy + px(16), px(70), px(10), px(2), LIGHT, px(5))
                draw.round_rect(bb, bx, sy + px(16), px(70) * s.f, px(10), W_, px(5))
            end
        end
    end
    return c
end

local function calendar_card(self, x, y, w, h, now)
    local slot = self.state.calendar
    local status = (slot and slot.error and slot.updated) and ("Stand " .. timeutil.hhmm(slot.updated)) or ""
    local c = card(x, y, w, h, "KALENDER", "kalender", { right = status })
    local cal = slot and slot.data
    if not cal then
        msg(c, slot and slot.error or "Kalender wird geladen …", 70)
        return c
    end
    local today = timeutil.day_start(now)
    -- Zeitleiste 06–22 Uhr
    local t0, t1 = today + 6 * 3600, today + 22 * 3600
    local blocks = {}
    for _, it in ipairs(cal.items) do
        if not it.allday and it["end"] > t0 and it.start < t1 then
            table.insert(blocks, { math.max(it.start, t0), math.min(math.max(it["end"], it.start + 900), t1) })
        end
    end
    local tx0, tx1, ty = 24, w - 24, 72
    local function hx(ts) return tx0 + (tx1 - tx0) * (ts - t0) / (t1 - t0) end
    for _, hh in ipairs({ 6, 10, 14, 18, 22 }) do
        c:add(T(tostring(hh), 16, { color = MID }), px(hx(today + hh * 3600)), px(ty + 26), "center")
    end
    c.draw = function(bb, ox, oy)
        draw.round_rect(bb, ox + px(tx0), oy + px(ty), px(tx1 - tx0), px(22), PALE, px(6))
        for _, b in ipairs(blocks) do
            draw.round_rect(bb, ox + px(hx(b[1])), oy + px(ty), math.max(px(8), px(hx(b[2]) - hx(b[1]))), px(22), B, px(4))
        end
        if now > t0 and now < t1 then
            draw.rect(bb, ox + px(hx(now)) - px(2), oy + px(ty - 8), px(4), px(38), B)
        end
        for _, p in ipairs(c._pills or {}) do
            draw.round_rect(bb, ox + px(20), oy + px(p + 2), px(100), px(24), PALE, px(6))
        end
    end
    c._pills = {}
    local yy = ty + 60
    local groups = ical.group_by_day(cal.items, today, self.cfg.calendar_days or 7)
    for _, g in ipairs(groups) do
        local items = {}
        for _, it in ipairs(g.items) do
            if it.allday or it["end"] > now or it.start >= now then table.insert(items, it) end
        end
        if #items > 0 then
            if yy + 28 + 32 > h - 12 then break end
            c:add(T(timeutil.day_label(g.day, now), 20, { bold = true }), px(20), px(yy))
            yy = yy + 28
            for _, it in ipairs(items) do
                if yy + 32 > h - 12 then break end
                if it.allday or (it.start < g.day and it["end"] >= timeutil.add_days(g.day, 1)) then
                    table.insert(c._pills, yy)
                    c:add(T("ganztags", 16, { bold = true, color = DARK }), px(70), px(yy + 14), "center", "middle")
                else
                    local t = it.start < g.day and ("bis " .. timeutil.hhmm(it["end"])) or timeutil.hhmm(it.start)
                    c:add(T(t, 22, { color = MID }), px(20), px(yy))
                end
                c:add(T(it.summary, 22, { w = w - 152 }), px(132), px(yy))
                yy = yy + 32
            end
            yy = yy + 6
        end
    end
    if yy == ty + 60 then msg(c, "Keine Termine in den nächsten Tagen.", yy) end
    return c
end

local function flights_card(self, x, y, w, h, now)
    local slot = self.state.flights
    local radius = self.cfg.flight_radius_km or 10
    local c = card(x, y, w, h, "FLUGZEUGE", "flugzeug", { right = radius .. " km" })
    local list = slot and slot.data or {}
    local list_h = #list > 0 and 104 or 44
    local R = math.min(w, h - 70 - list_h) / 2 - 10
    local cx, cy = w / 2, 60 + (h - 70 - list_h) / 2 + 6
    c:add(T("N", 18, { bold = true }), px(cx), px(cy - R - 24), "center")
    c:add(icon("haus", 24), px(cx - 12), px(cy - 12))
    local marks = {}
    for i, f in ipairs(list) do
        if i > 6 then break end
        local r = math.min(1, f.dist_km / radius) * R
        local a = math.rad(f.bearing or 0)
        local mx, my = cx + r * math.sin(a), cy - r * math.cos(a)
        table.insert(marks, { mx, my, f.track })
        local label = flights.title(f)
        if mx > cx + R * 0.1 then
            c:add(T(label, 18, { bold = true }), px(mx - 20), px(my - 10), "right")
        else
            c:add(T(label, 18, { bold = true }), px(mx + 20), px(my - 10))
        end
    end
    c.draw = function(bb, ox, oy)
        local X, Y = ox + px(cx), oy + px(cy)
        draw.ring(bb, X, Y, px(R), px(3), B)
        draw.ring(bb, X, Y, px(R / 2), px(2), LIGHT)
        draw.rect(bb, X, Y - px(R), 1, px(2 * R), PALE)
        draw.rect(bb, X - px(R), Y, px(2 * R), 1, PALE)
        for _, m in ipairs(marks) do
            draw.plane_arrow(bb, ox + px(m[1]), oy + px(m[2]), px(30), m[3] or 0, B)
        end
    end
    local yy = h - list_h
    if not slot or (not slot.data and slot.error) then
        msg(c, slot and slot.error or "Flugdaten werden geladen …", yy)
    elseif #list == 0 then
        c:add(T("Gerade kein Flugzeug in der Nähe.", 20, { color = DARK, w = w - 40 }), px(20), px(yy))
    else
        local f = list[1]
        local function with_airline(x)
            local al = flights.airline(x)
            return flights.title(x) .. (al and ("  " .. al) or "")
        end
        local head = with_airline(f) .. (f.route and ("  " .. f.route) or "")
        c:add(T(head, 22, { bold = true, w = w - 40 }), px(20), px(yy))
        local tr = flights.trend(f)
        c:add(T(string.format("%s%s%s · %.1f km %s", f.type and (f.type .. " · ") or "", flights.fmt_alt(f),
            tr ~= "" and (" " .. tr) or "", f.dist_km, flights.compass(f.bearing)), 20, { color = DARK, w = w - 40 }),
            px(20), px(yy + 28))
        if list[2] then
            local g = list[2]
            c:add(T(string.format("%s · %s · %.1f km %s", with_airline(g),
                flights.fmt_alt(g), g.dist_km, flights.compass(g.bearing)), 20, { color = DARK, w = w - 40 }),
                px(20), px(yy + 56))
        end
    end
    return c
end

---------------------------------------------------------------------------

--- Ganze Übersicht bauen. Rückgabe: Abs-Widget, Liste der Tipp-Bereiche
function O.build(self, sw, sh, now, mode_label)
    local landscape = sw > sh
    local DW = landscape and 1448 or 1072 -- Entwurfsbreite
    S = sw / DW
    K = Screen:scaleBySize(1000) / 1000
    local H = sh / S -- Höhe in Entwurfs-Einheiten
    local root = draw.Abs:new{ w = sw, h = sh, background = W_ }
    local P, G = 20, 16

    root:add(T(timeutil.hhmm(now), 96, { bold = true }), px(P + 4), px(14))
    root:add(T(timeutil.long_date(now), 30, { bold = true, w = 760 }), px(P + 280), px(30))
    root:add(T(mode_label or "", 22, { color = MID, w = 760 }), px(P + 280), px(72))

    local regions = {}
    local function place(c, name)
        root:add(c, px(c._x), px(c._y))
        table.insert(regions, { x0 = px(c._x), y0 = px(c._y), x1 = px(c._x) + c.w, y1 = px(c._y) + c.h, name = name })
    end
    local function put(fn, name, title, x, yy, w, h)
        local ok, c = pcall(fn, self, x, yy, w, h, now)
        if not ok then
            local logger = require("logger")
            logger.err("tolinodash: Karte", name, c)
            c = card(x, yy, w, h, title)
            msg(c, "Anzeigefehler", 70)
        end
        place(c, name)
    end

    local with_ha = ha.enabled(self.cfg)
    local mid_fn = with_ha and home_card or extras_card
    local mid_name = with_ha and "home" or "extras"
    local mid_title = with_ha and "ZUHAUSE" or ((self.cfg.lake_title or "Bodensee"):upper() .. " · ABFUHR")
    local y = 140

    if landscape then
        -- Querformat: oben Wetter | Bodensee/Zuhause | Flugzeuge, unten Abfahrten | Kalender
        local cw = (DW - 2 * P - 2 * G) / 3
        local top_h = 500
        local rest = H - y - top_h - G - P
        put(weather_card, "weather", "WETTER", P, y, cw, top_h)
        put(mid_fn, mid_name, mid_title, P + cw + G, y, cw, top_h)
        put(flights_card, "flights", "FLUGZEUGE", P + 2 * (cw + G), y, cw, top_h)
        y = y + top_h + G
        put(bus_card, "bus", "ABFAHRTEN", P, y, 2 * cw + G, rest)
        put(calendar_card, "calendar", "KALENDER", P + 2 * (cw + G), y, cw, rest)
        return root, regions
    end

    local cw = (DW - 2 * P - G) / 2
    local x2 = P + cw + G
    local top_h = 500 * H / 1448
    local bus_h = 330 * H / 1448
    put(weather_card, "weather", "WETTER", P, y, cw, top_h)
    put(mid_fn, mid_name, mid_title, x2, y, cw, top_h)
    y = y + top_h + G
    put(bus_card, "bus", "ABFAHRTEN", P, y, DW - 2 * P, bus_h)
    y = y + bus_h + G
    local rest = H - y - P
    put(calendar_card, "calendar", "KALENDER", P, y, cw, rest)
    put(flights_card, "flights", "FLUGZEUGE", x2, y, cw, rest)
    return root, regions
end

return O
