-- Rauchtest für dashboard.lua mit nachgebauten (gestubbten) KOReader-Modulen.
-- Prüft, dass alle Ansichten ohne Laufzeitfehler aufgebaut werden.
-- Aufruf aus dem Repo-Root:  TZ=Europe/Zurich luajit spec/smoke.lua
package.path = "tolinodash.koplugin/?.lua;spec/?.lua;" .. package.path
local json = require("dkjson")
local _time = os.time
os.time = function(t) if t then return _time(t) end return 1796895600 end -- 10.12.2026 10:40

local OPS = {} -- aufgezeichnete Zeichenbefehle für die Vorschau
SCREEN_W, SCREEN_H, ROT = 1072, 1448, 0
local function readfile(p) local f = assert(io.open(p)); local s = f:read("*a"); f:close(); return s end

-- generische Widget-Klasse --------------------------------------------------
local Widget = {}
Widget.__index = Widget
function Widget:extend(o) o = o or {}; setmetatable(o, self); o.__index = o; return o end
function Widget:new(o) o = self:extend(o); if o.init then o:init() end; return o end
function Widget:getSize()
    if self.dimen and self.dimen.w then return self.dimen end
    if self.width and self.text == nil and self[1] == nil then return { w = self.width, h = self.width } end
    local w, h = 0, 0
    for _, c in ipairs(self) do
        local s = c:getSize()
        if self._horizontal then w = w + s.w; h = math.max(h, s.h) else h = h + s.h; w = math.max(w, s.w) end
    end
    return { w = w, h = h }
end

local Text = Widget:extend{}
function Text:init()
    assert(type(self.text) == "string", "TextWidget.text muss string sein, war " .. type(self.text))
    assert(self.face, "face fehlt")
end
local function utf8len(str) local _, n = str:gsub("[^\128-\191]", ""); return n end
function Text:getSize()
    local w = utf8len(self.text) * self.face.size * (self.bold and 0.58 or 0.52)
    if self.max_width then w = math.min(w, self.max_width) end
    return { w = math.floor(w), h = math.floor(self.face.size * 1.25) }
end
function Text:paintTo(bb, x, y)
    table.insert(OPS, { "text", x, y, self.text, self.face.size, self.bold and true or false,
        self.fgcolor or 0, self.max_width or 0 })
end
local Image = Widget:extend{}
function Image:getSize() return { w = self.width, h = self.height } end
function Image:paintTo(bb, x, y) table.insert(OPS, { "icon", x, y, self.file, self.width, self.height }) end
local RecBB = {}
function RecBB:paintRect(x, y, w, h, c) table.insert(OPS, { "rect", x, y, w, h, c }) end
function RecBB:paintRoundedRect(x, y, w, h, c, r) table.insert(OPS, { "rrect", x, y, w, h, c, r or 0 }) end
function RecBB:paintBorder(x, y, w, h, bw, c, r) table.insert(OPS, { "border", x, y, w, h, bw, c, r or 0 }) end
function RecBB:paintCircle(cx, cy, r, c, w) table.insert(OPS, { "circle", cx, cy, r, c, w or r }) end

local HGroup = Widget:extend{ _horizontal = true }
local VGroup = Widget:extend{}
local Container = Widget:extend{}
local Frame = Widget:extend{}
function Frame:getSize()
    local s = self[1]:getSize(); local p = (self.padding or 0) * 2
    return { w = s.w + p, h = s.h + p }
end
local Span = Widget:extend{}
function Span:getSize() return { w = self.width or 0, h = self.width or 0 } end

local scheduled = {}
local UIManager = {
    show = function() end, close = function() end, setDirty = function() end,
    scheduleIn = function(_, s, f) table.insert(scheduled, f) end,
    unschedule = function() end, nextTick = function() end,
    preventStandby = function() end, allowStandby = function() end,
    forceRePaint = function() end,
    getTopWidget = function() return TOP end,
}
local charging = true
LIGHT = {}
POWERD = { fl_min = 0, fl_max = 100,
    isCharging = function() return charging end,
    setIntensity = function(_, v) LIGHT.level = v end,
    turnOnFrontlight = function() LIGHT.on = true end,
    turnOffFrontlight = function() LIGHT.on = false end }
local written = {}

local stubs = {
    ["ffi/blitbuffer"] = { COLOR_BLACK = 0, COLOR_WHITE = 255, COLOR_DARK_GRAY = 100,
                           gray = function(l) return 255 - math.floor(255 * l) end },
    ["ui/widget/widget"] = Widget,
    ["ui/widget/imagewidget"] = Image,
    ["ui/widget/buttondialog"] = Widget:extend{},
    ["ui/widget/container/centercontainer"] = Container,
    ["ui/widget/container/leftcontainer"] = Container,
    ["ui/widget/container/rightcontainer"] = Container,
    ["ui/widget/container/topcontainer"] = Container,
    ["ui/widget/container/framecontainer"] = Frame,
    ["ui/widget/container/inputcontainer"] = Widget:extend{},
    ["device"] = { screen = { getWidth = function() return SCREEN_W end, getHeight = function() return SCREEN_H end,
                              getRotationMode = function() return ROT end,
                              setRotationMode = function(_, m) ROT = m; if m % 2 == 1 then SCREEN_W, SCREEN_H = 1448, 1072 else SCREEN_W, SCREEN_H = 1072, 1448 end end,
                              scaleBySize = function(_, v) return math.floor(v * 1.8) end,
                              bb = { writeToFile = function(_, path, fmt) table.insert(written, path); local f = io.open(path, "w"); f:write("x"); f:close() end } },
                   getPowerDevice = function() return POWERD end,
                   hasFrontlight = function() return true end,
                   isAndroid = function() return false end },
    ["ui/font"] = { getFace = function(_, name, size) return { size = math.floor(size * 1.8) } end },
    ["ui/geometry"] = { new = function(_, o) o.x = o.x or 0; o.y = o.y or 0; return o end },
    ["ui/gesturerange"] = Widget:extend{},
    ["ui/widget/horizontalgroup"] = HGroup,
    ["ui/widget/horizontalspan"] = Span,
    ["ui/widget/verticalgroup"] = VGroup,
    ["ui/widget/verticalspan"] = Span,
    ["ui/widget/linewidget"] = Widget:extend{},
    ["ui/widget/textwidget"] = Text,
    ["ui/network/manager"] = { isConnected = function() return true end },
    ["ui/uimanager"] = UIManager,
    ["logger"] = { err = function(...) print("ERR", ...) end, warn = function(...) end, dbg = function() end },
}
for k, v in pairs(stubs) do package.loaded[k] = v end

-- Datenquellen mit Fixtures --------------------------------------------------
local weather = require("tdash.weather")
local bus = require("tdash.bus")
local flights = require("tdash.flights")
local ical = require("tdash.ical")
local timeutil = require("tdash.timeutil")
package.loaded["tdash.net"] = {}
package.loaded["tdash.sources"] = {
    weather = function(cfg, st, now) st.weather = { data = weather.parse(json.decode(readfile("spec/fixtures/openmeteo.json")), now), updated = now } end,
    bus = function(cfg, st, now) st.bus = { data = bus.parse(json.decode(readfile("spec/fixtures/stationboard.json")), now), updated = now } end,
    flights = function(cfg, st, now) st.flights = { data = flights.parse(json.decode(readfile("spec/fixtures/adsb.json")), cfg), updated = now, error = "offline" } end,
    home = function(cfg, st, now)
        if not cfg.homeassistant then return end
        st.home = { data = { ["sensor.wz"] = { value = 21.4, unit = "°C" }, ["sensor.aussen"] = { value = 3.1, unit = "°C" },
                             ["sensor.netz"] = { value = 1530, unit = "W" } }, updated = now }
    end,
    lake = function(cfg, st, now)
        st.lake = { data = require("tdash.lake").parse(json.decode(readfile("spec/fixtures/existenz_hydro.json")), now, 5), updated = now }
    end,
    waste = function(cfg, st, now) st.waste = { data = { items = {} }, updated = now } end,
    calendar = function(cfg, st, now)
        local from = timeutil.day_start(now)
        st.calendar = { data = { items = ical.expand(ical.parse(readfile("spec/fixtures/calendar.ics")), from, timeutil.add_days(from, 7), "Privat"), from = from }, updated = now }
    end,
}

local cfg = dofile("tolinodash.koplugin/config.lua")
cfg._plugin_path = "tolinodash.koplugin"
-- Beispiel-Abfuhrtermine für Test und Vorschau (config.lua hat absichtlich keine)
cfg.waste.weekly = { { name = "Kehricht", weekday = "Montag" }, { name = "Kehricht", weekday = "Donnerstag" } }
cfg.waste.dates = { { name = "Papier + Karton", dates = { "2026-12-19" } } }
local Dashboard = require("tdash.dashboard")
-- Abrufe laufen schrittweise über den Scheduler; hier direkt abarbeiten
local function tick(dash, force)
    dash:onTick(force)
    while dash.queue and #dash.queue > 0 do dash:onStep() end
    dash:onStep()
end
local d = Dashboard:new{ cfg = cfg, state = {} }
assert(#d.regions == 5, "5 Kacheln in der Übersicht (ohne Daten)")
tick(d)
assert(d.state.bus.data and #d.state.bus.data > 0)
for _, view in ipairs({ "overview", "bus", "weather", "flights", "calendar", "extras", "overview" }) do
    d.view = view
    d:build()
    local s = (d[1][1] or d[1]):getSize()
    assert(s.h <= 1448, view .. " zu hoch")
end
-- Tippen auf den Bus-Bereich öffnet die Detailansicht
d.view = "overview"; d:build()
local busr; for _, r in ipairs(d.regions) do if r.name == "bus" then busr = r end end
d:onTap(nil, { pos = { x = math.floor((busr.x0 + busr.x1) / 2), y = math.floor((busr.y0 + busr.y1) / 2) } })
assert(d.view == "bus", "Tap öffnet Bus, war " .. d.view)
d:onTap(nil, { pos = { y = 10 } })
assert(d.view == "overview")
local exr; for _, r in ipairs(d.regions) do if r.name == "extras" then exr = r end end
assert(exr, "Bodensee-Kachel ohne Home Assistant")
-- Querformat umschalten und gespeichert
local saved = {}
d.save_setting = function(k, v) saved[k] = v end
d:setOrientation("quer")
assert(saved.orientation == "quer", "Querformat gespeichert")
assert(ROT == 3 and d.dimen.w == 1448, "Android gedreht und Grösse übernommen, ROT " .. ROT)
d:flip()
assert(ROT == 1 and saved.rot_quer == 1 and d.dimen.w == 1448, "umgedreht und gemerkt")
assert(#d.regions == 5, "5 Kacheln quer")
for _, r in ipairs(d.regions) do assert(r.x1 <= 1448 and r.y1 <= 1072, r.name .. " ragt hinaus") end
d.view = "extras"; d:build(); d.view = "overview"
-- verzögerte Grössenmeldung: Nachmessen baut neu auf
SCREEN_W, SCREEN_H = 1072, 1448
assert(d:syncScreen() == true and d.dimen.w == 1072)
SCREEN_W, SCREEN_H = 1448, 1072
assert(d:syncScreen() == true and d.dimen.w == 1448)
assert(d:syncScreen() == false)
d:setOrientation("hoch")
assert(d:logicalSize() == 1072)
-- Fehlerfall: keine Daten, nur Fehler
local d2 = Dashboard:new{ cfg = cfg, state = { bus = { error = "HTTP 500" }, weather = { error = "offline" } } }
d2:build()
-- mit Home Assistant
local cfgh = dofile("tolinodash.koplugin/config.lua")
cfgh._plugin_path = "tolinodash.koplugin"
cfgh.homeassistant = { url = "http://ha:8123", token = "t", outdoor_temp = "sensor.aussen", groups = {
    { title = "Wohnung", entities = { { id = "sensor.wz", label = "Wohnzimmer" } } },
    { title = "Energie", entities = { { id = "sensor.netz", label = "Netz" }, { id = "sensor.pv", label = "Solar" } } } } }
local dh = Dashboard:new{ cfg = cfgh, state = {} }
tick(dh)
assert(#dh.regions == 5, "5 Bereiche mit Home Assistant")
for _, view in ipairs({ "overview", "home", "weather" }) do dh.view = view; dh:build() end

-- Sparmodus: ohne Strom wird ein Schlafbild geschrieben
local ticks = {}
UIManager.nextTick = function(_, f) f() end
local cfg2 = dofile("tolinodash.koplugin/config.lua")
cfg2.sleep_image_path = os.tmpname()
charging = false
local d3 = Dashboard:new{ cfg = cfg2, state = {} }
tick(d3)
assert(d3.live == false, "Sparmodus erkannt")
assert(LIGHT.on == false, "ohne Strom Licht aus")
assert(#written == 1, "Schlafbild geschrieben")
assert(io.open(cfg2.sleep_image_path) ~= nil)
os.remove(cfg2.sleep_image_path)
charging = true
tick(d3)
assert(d3.live == true, "zurück in Live")
-- am Strom, Tag mit viel Sonne: Licht an
d3.state.weather = { data = { current = { is_day = 1, radiation = 400 }, hours = {}, days = {} } }
d3:updateLight()
assert(LIGHT.on == true and LIGHT.level == 40, "hell: Licht an")
d3.state.weather.data.current = { is_day = 0, radiation = 0 }
d3:updateLight()
assert(LIGHT.on == false, "dunkel: Licht aus")
-- Abgefahrene Busse verschwinden beim Zeichnen, auch ohne neuen Abruf
local _t = os.time
os.time = function(t) if t then return _t(t) end return 1796895600 + 3600 end
d.view = "bus"; d:build()
os.time = function(t) if t then return _t(t) end return 1796895600 end
-- Backoff nach Fehler
local failing = Dashboard:new{ cfg = cfg, state = {} }
local good_bus = package.loaded["tdash.sources"].bus
package.loaded["tdash.sources"].bus = function(_, st) st.bus = st.bus or {}; st.bus.error = "HTTP 500" end
tick(failing)
assert(failing.fails.bus == 1, "Fehler gezählt")
assert(failing.due.bus - os.time() == 30, "erster Retry nach 30 s, war " .. (failing.due.bus - os.time()))
tick(failing, true)
assert(failing.fails.bus == 2 and failing.due.bus - os.time() == 60, "Backoff verdoppelt")
-- Vorschau der Kachel-Übersicht aufzeichnen (spec/preview.py zeichnet sie)
package.loaded["tdash.sources"].bus = good_bus
local pv = Dashboard:new{ cfg = cfgh, state = {} }
tick(pv)
-- volle 12-Stunden-Kurve und drei Folgetage für die Vorschau
local wd = pv.state.weather.data
local base = wd.hours[1].time
local tt = { 3, 3, 4, 4, 4, 5, 5, 5, 4, 4, 3, 3, 2 }
local rr = { 0, 0.2, 0.4, 1.2, 0.9, 0.6, 0.3, 0, 0, 0, 0, 0, 0 }
for i = 1, 13 do wd.hours[i] = { time = base + (i - 1) * 3600, temp = tt[i], precip = rr[i], code = rr[i] > 0 and 61 or 3 } end
wd.days[3] = { time = wd.days[2].time + 86400, code = 2, tmin = -3, tmax = 3 }
wd.days[4] = { time = wd.days[2].time + 2 * 86400, code = 0, tmin = -2, tmax = 5 }
pv.view = "overview"; pv:build()
assert(#pv.regions == 5, "5 Kacheln")
local function record(dash, name)
    for i = #OPS, 1, -1 do OPS[i] = nil end
    dash:build()
    dash[1]:paintTo(RecBB, 0, 0)
    assert(#OPS > 50, "Übersicht zeichnet")
    if os.getenv("PREVIEW_OUT") then
        local f = assert(io.open(os.getenv("PREVIEW_OUT") .. "-" .. name .. ".json", "w"))
        local lw, lh = dash:logicalSize()
        f:write(json.encode({ w = lw, h = lh, ops = OPS })); f:close()
    end
end
record(pv, "ha")
-- ohne Home Assistant: Bodensee, Abfuhr, Zitat; hoch und quer
local px_ = Dashboard:new{ cfg = cfg, state = pv.state }
record(px_, "hoch")
px_:setOrientation("quer")
record(px_, "quer")
px_:setOrientation("hoch")
-- nach einem Hinweis-Fenster wird voll aufgefrischt
local modes = {}
UIManager.setDirty = function(_, w, f) if type(f) == "function" then table.insert(modes, (f())) end end
TOP = "infomessage"; pv:repaint()
TOP = pv; pv:repaint()
assert(modes[#modes] == "full", "nach Hinweis voll auffrischen, war " .. tostring(modes[#modes]))
pv.last_full = os.time(); pv:repaint()
assert(modes[#modes] == "ui", "sonst Teil-Auffrischung")
-- Umkreis umschalten wird gespeichert
local sv = {}
pv.save_setting = function(k, v) sv[k] = v end
pv.cfg.flight_radius_km = 20
pv:cycleRadius()
assert(pv.cfg.flight_radius_km == 30 and sv.flight_radius_km == 30 and pv.due.flights == 0, "Umkreis")
pv.cfg.flight_radius_km = 20
print("Rauchtest ok")
