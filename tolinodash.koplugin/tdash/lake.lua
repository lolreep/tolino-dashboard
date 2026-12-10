--[[--
Pegelstand Bodensee (BAFU-Station, Standard 2032 Romanshorn) über die
offene Schnittstelle api.existenz.ch (Daten: BAFU, hydrodaten.admin.ch).
]]

local M = {}

M.DEFAULT_STATION = "2032"

function M.build_url(cfg, days)
    local st = tostring(cfg.lake_station or M.DEFAULT_STATION)
    return "https://api.existenz.ch/apiv1/hydro/daterange?locations=" .. st
        .. "&parameters=height&startdate=-" .. tostring((days or 5) + 1) .. "%20days&enddate=now"
        .. "&app=tolinodash"
end

local function to_ts(v)
    if type(v) == "number" then
        if v > 1e11 then v = v / 1000 end -- Millisekunden
        return v
    end
    if type(v) == "string" then
        local n = tonumber(v)
        if n then return to_ts(n) end
        return require("tdash.timeutil").parse_iso(v)
    end
end

--- JSON der API -> { level, updated, delta_cm, ref_level, points = {{t,v}}, min, max }
function M.parse(raw, now, days)
    days = days or 5
    local payload = type(raw) == "table" and (raw.payload or raw) or nil
    if type(payload) ~= "table" then return nil, "Pegel: unerwartete Antwort" end
    local pts = {}
    for _, p in ipairs(payload) do
        if type(p) == "table" and (p.par == nil or p.par == "height") then
            local t, v = to_ts(p.timestamp or p.time), tonumber(p.val or p.value)
            -- Seespiegel in m ü. M.; offensichtliche Fehlwerte verwerfen
            if t and v and v > 300 and v < 500 then table.insert(pts, { t = t, v = v }) end
        end
    end
    if #pts == 0 then return nil, "Keine Pegeldaten" end
    table.sort(pts, function(a, b) return a.t < b.t end)
    local last = pts[#pts]
    local target = (now or last.t) - days * 86400
    local ref
    for _, p in ipairs(pts) do
        if not ref or math.abs(p.t - target) < math.abs(ref.t - target) then ref = p end
    end
    -- für die Grafik ausdünnen: höchstens ein Punkt pro Stunde, nur die letzten `days` Tage
    local series, lastbin = {}, nil
    local mn, mx = math.huge, -math.huge
    for _, p in ipairs(pts) do
        if p.t >= target - 1800 then
            local bin = math.floor(p.t / 3600)
            if bin ~= lastbin then
                table.insert(series, p); lastbin = bin
            else
                series[#series] = p
            end
            mn = math.min(mn, p.v); mx = math.max(mx, p.v)
        end
    end
    local delta
    if ref and ref ~= last and (last.t - ref.t) > 86400 then
        delta = math.floor((last.v - ref.v) * 100 + (last.v >= ref.v and 0.5 or -0.5))
    end
    return {
        level = last.v, updated = last.t, ref_level = ref and ref.v, delta_cm = delta,
        points = series, min = mn, max = mx, days = days,
    }
end

function M.fmt_level(v)
    if not v then return "–" end
    return string.format("%.2f", v)
end

function M.fmt_delta(cm, days)
    if not cm then return "" end
    local s
    if cm > 0 then s = "+" .. cm elseif cm < 0 then s = "−" .. (-cm) else s = "±0" end
    return s .. " cm in " .. (days or 5) .. " Tagen"
end

function M.trend_word(cm)
    if not cm then return "" end
    if cm >= 2 then return "steigt" elseif cm <= -2 then return "sinkt" end
    return "gleich"
end

return M
