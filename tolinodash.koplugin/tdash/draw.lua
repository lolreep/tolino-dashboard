--[[--
Zeichen-Bausteine für das Kachel-Layout: absolut positionierte Gruppen,
Karten mit abgerundetem Rahmen und frei gezeichnete Grafiken (Linien,
Balken, Punkte, Dreiecke) direkt in den Blitbuffer.
]]

local Blitbuffer = require("ffi/blitbuffer")
local Geom = require("ui/geometry")
local Widget = require("ui/widget/widget")

local M = {}

M.BLACK = Blitbuffer.COLOR_BLACK
M.WHITE = Blitbuffer.COLOR_WHITE
M.DARK = Blitbuffer.gray(0.73)   -- ~ 70/255
M.MID = Blitbuffer.gray(0.45)
M.LIGHT = Blitbuffer.gray(0.22)
M.PALE = Blitbuffer.gray(0.09)

---------------------------------------------------------------------------
-- Absolut positionierte Gruppe
---------------------------------------------------------------------------

--- Kinder: { widget = W, x = , y = , align = "left"|"right"|"center", valign = "top"|"middle" }
-- align bezieht sich auf x (rechts/mittig ausgerichtet an x).
M.Abs = Widget:extend{
    w = 0, h = 0,
    background = nil,     -- Füllfarbe
    border = nil,         -- Rahmenstärke
    border_color = nil,
    radius = 0,
    draw = nil,           -- optional: function(bb, x, y, w, h) vor den Kindern
}

function M.Abs:init()
    self.children = self.children or {}
    self.dimen = Geom:new{ x = 0, y = 0, w = self.w, h = self.h }
end

function M.Abs:add(widget, x, y, align, valign)
    table.insert(self.children, { widget = widget, x = x, y = y, align = align, valign = valign })
    return widget
end

function M.Abs:getSize()
    return Geom:new{ w = self.w, h = self.h }
end

function M.Abs:paintTo(bb, x, y)
    self.dimen.x, self.dimen.y = x, y
    if self.background then
        if self.radius > 0 then
            bb:paintRoundedRect(x, y, self.w, self.h, self.background, self.radius)
        else
            bb:paintRect(x, y, self.w, self.h, self.background)
        end
    end
    if self.border and self.border > 0 then
        bb:paintBorder(x, y, self.w, self.h, self.border, self.border_color or M.BLACK, self.radius)
    end
    if self.draw then self.draw(bb, x, y, self.w, self.h) end
    for _, c in ipairs(self.children) do
        local s = c.widget:getSize()
        local cx = c.x
        if c.align == "right" then cx = cx - s.w
        elseif c.align == "center" then cx = cx - math.floor(s.w / 2) end
        local cy = c.y
        if c.valign == "middle" then cy = cy - math.floor(s.h / 2) end
        c.widget:paintTo(bb, x + math.floor(cx), y + math.floor(cy))
    end
end

function M.Abs:free()
    for _, c in ipairs(self.children) do
        if c.widget.free then c.widget:free() end
    end
end

---------------------------------------------------------------------------
-- Primitive
---------------------------------------------------------------------------

local floor = math.floor

function M.rect(bb, x, y, w, h, c)
    if w <= 0 or h <= 0 then return end
    bb:paintRect(floor(x), floor(y), floor(w + 0.5), floor(h + 0.5), c)
end

function M.round_rect(bb, x, y, w, h, c, r)
    if w <= 0 or h <= 0 then return end
    r = math.min(r or 0, floor(h / 2), floor(w / 2))
    bb:paintRoundedRect(floor(x), floor(y), floor(w + 0.5), floor(h + 0.5), c, r)
end

function M.frame(bb, x, y, w, h, bw, c, r)
    bb:paintBorder(floor(x), floor(y), floor(w + 0.5), floor(h + 0.5), bw, c, r)
end

function M.dot(bb, cx, cy, r, c)
    bb:paintCircle(floor(cx), floor(cy), floor(r), c)
end

function M.ring(bb, cx, cy, r, bw, c)
    bb:paintCircle(floor(cx), floor(cy), floor(r), c, bw)
end

--- Linie mit Stärke t (quadratischer Pinsel).
function M.line(bb, x0, y0, x1, y1, t, c)
    t = t or 1
    local dx, dy = x1 - x0, y1 - y0
    local steps = math.max(math.abs(dx), math.abs(dy), 1)
    local h = floor(t / 2)
    for i = 0, steps do
        local px = x0 + dx * i / steps
        local py = y0 + dy * i / steps
        bb:paintRect(floor(px) - h, floor(py) - h, t, t, c)
    end
end

--- Gefülltes Dreieck (Scanline).
function M.triangle(bb, p1, p2, p3, c)
    local pts = { p1, p2, p3 }
    table.sort(pts, function(a, b) return a[2] < b[2] end)
    local function xat(a, b, y)
        if b[2] == a[2] then return a[1] end
        return a[1] + (b[1] - a[1]) * (y - a[2]) / (b[2] - a[2])
    end
    for y = floor(pts[1][2]), floor(pts[3][2]) do
        local xa = xat(pts[1], pts[3], y)
        local xb
        if y < pts[2][2] then xb = xat(pts[1], pts[2], y) else xb = xat(pts[2], pts[3], y) end
        if xa > xb then xa, xb = xb, xa end
        bb:paintRect(floor(xa), y, math.max(1, floor(xb - xa + 0.5)), 1, c)
    end
end

--- Flugzeug-Pfeil an (cx, cy), Spitze zeigt in Richtung heading (Grad, 0 = Nord).
function M.plane_arrow(bb, cx, cy, size, heading, c)
    local a = math.rad(heading or 0)
    local function rot(px, py)
        return cx + px * math.cos(a) - py * math.sin(a), cy + px * math.sin(a) + py * math.cos(a)
    end
    local s = size / 2
    local tip = { rot(0, -s) }
    local left = { rot(-s * 0.75, s * 0.8) }
    local mid = { rot(0, s * 0.35) }
    local right = { rot(s * 0.75, s * 0.8) }
    M.triangle(bb, tip, left, mid, c)
    M.triangle(bb, tip, mid, right, c)
end

return M
