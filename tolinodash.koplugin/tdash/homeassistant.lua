--[[--
Werte aus Home Assistant über die REST-API (GET /api/states/<entity_id>).
Ohne KOReader-Abhängigkeiten.

Konfiguration (in config.local.lua):
    homeassistant = {
        url = "http://homeassistant.local:8123",
        token = "…",                      -- Long-Lived Access Token
        groups = {
            { title = "Wohnung", entities = {
                { id = "sensor.wohnzimmer_temperatur", label = "Wohnzimmer" },
            } },
        },
        outdoor_temp = "sensor.wetterstation_temperatur", -- optional, im Wetter-Bereich
    }
]]

local M = {}

function M.enabled(cfg)
    local ha = cfg.homeassistant
    return type(ha) == "table" and type(ha.url) == "string" and ha.url ~= ""
        and type(ha.token) == "string" and ha.token ~= ""
end

--- Alle abzufragenden Entity-IDs (ohne Doppelte, Reihenfolge stabil).
function M.entity_ids(cfg)
    local ha = cfg.homeassistant or {}
    local ids, seen = {}, {}
    local function add(id)
        if type(id) == "string" and id ~= "" and not seen[id] then
            seen[id] = true
            table.insert(ids, id)
        end
    end
    for _, g in ipairs(ha.groups or {}) do
        for _, e in ipairs(g.entities or {}) do add(e.id) end
    end
    add(ha.outdoor_temp)
    add(ha.outdoor_humidity)
    return ids
end

function M.state_url(cfg, id)
    local base = cfg.homeassistant.url:gsub("/+$", "")
    return base .. "/api/states/" .. id
end

function M.headers(cfg)
    return {
        ["Authorization"] = "Bearer " .. cfg.homeassistant.token,
        ["Content-Type"] = "application/json",
    }
end

--- Antwort von /api/states/<id> -> { value = number|string, unit, name, updated }
function M.parse_state(data)
    if type(data) ~= "table" or data.state == nil then return nil end
    local attrs = type(data.attributes) == "table" and data.attributes or {}
    local raw = data.state
    local value
    if raw == "unavailable" or raw == "unknown" or raw == "" then
        value = nil
    else
        value = tonumber(raw) or raw
    end
    return {
        value = value,
        unit = type(attrs.unit_of_measurement) == "string" and attrs.unit_of_measurement or nil,
        name = type(attrs.friendly_name) == "string" and attrs.friendly_name or nil,
        device_class = type(attrs.device_class) == "string" and attrs.device_class or nil,
    }
end

local STATE_DE = {
    on = "an", off = "aus", open = "offen", closed = "zu",
    home = "zuhause", not_home = "weg", locked = "verriegelt", unlocked = "offen",
}

--- Wert für die Anzeige, z.B. "21.4 °C", "1.2 kW", "an", "–".
function M.format(st, entity)
    if not st or st.value == nil then return "–" end
    local v, unit = st.value, st.unit
    local decimals = entity and entity.decimals
    if type(v) == "number" then
        -- Leistung: ab 1000 W in kW
        if unit == "W" and math.abs(v) >= 1000 and not (entity and entity.keep_unit) then
            v, unit = v / 1000, "kW"
            decimals = decimals or 2
        end
        if not decimals then
            if math.abs(v) >= 100 or v == math.floor(v) then decimals = 0 else decimals = 1 end
        end
        local s = string.format("%." .. decimals .. "f", v)
        if unit and unit ~= "" then
            if unit == "°C" or unit == "%" then s = s .. unit else s = s .. " " .. unit end
        end
        return s
    end
    return STATE_DE[v] or tostring(v)
end

--- Art eines Werts für die Grafik: "temp", "power" oder "other".
function M.kind(st, entity)
    if entity and entity.kind then return entity.kind end
    if not st or type(st.value) ~= "number" then return "other" end
    if st.unit == "°C" or st.device_class == "temperature" then return "temp" end
    if st.unit == "W" or st.unit == "kW" or st.device_class == "power" then return "power" end
    return "other"
end

--- Füllgrad 0..1 für einen Balken. Temperatur: 16–26 °C, Leistung: 0–5 kW
-- (pro Entity anpassbar mit min/max in derselben Einheit wie der Wert).
function M.fraction(st, entity, kind)
    if not st or type(st.value) ~= "number" then return 0 end
    local lo, hi = entity and entity.min, entity and entity.max
    local v = st.value
    if kind == "power" then
        if st.unit == "kW" then v = v * 1000 end
        lo, hi = lo or 0, hi or 5000
    else
        lo, hi = lo or 16, hi or 26
    end
    return math.max(0, math.min(1, (v - lo) / (hi - lo)))
end

--- Werte nach Gruppen für die Anzeige aufbereiten.
-- @param values { [entity_id] = parse_state-Ergebnis }
function M.groups(cfg, values)
    local out = {}
    for _, g in ipairs((cfg.homeassistant or {}).groups or {}) do
        local items = {}
        for _, e in ipairs(g.entities or {}) do
            local st = values[e.id]
            local kind = M.kind(st, e)
            table.insert(items, {
                label = e.label or (st and st.name) or e.id,
                text = M.format(st, e),
                missing = st == nil or st.value == nil,
                kind = kind,
                fraction = M.fraction(st, e, kind),
                bar = e.bar ~= false,
            })
        end
        table.insert(out, { title = g.title or "", items = items })
    end
    return out
end

return M
