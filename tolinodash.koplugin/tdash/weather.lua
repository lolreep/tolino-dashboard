--[[--
Wetter über Open-Meteo mit den MeteoSchweiz-Modellen ICON-CH1/CH2
("meteoswiss_icon_seamless": CH1 für die ersten 33 h, danach CH2 bis 5 Tage).
Ohne KOReader-Abhängigkeiten.
]]

local M = {}

-- WMO-Wettercodes -> deutscher Text
M.CODES = {
    [0] = "Klar", [1] = "Überwiegend klar", [2] = "Teilweise bewölkt", [3] = "Bedeckt",
    [45] = "Nebel", [48] = "Reifnebel",
    [51] = "Leichter Niesel", [53] = "Niesel", [55] = "Starker Niesel",
    [56] = "Gefrierender Niesel", [57] = "Gefrierender Niesel",
    [61] = "Leichter Regen", [63] = "Regen", [65] = "Starker Regen",
    [66] = "Gefrierender Regen", [67] = "Gefrierender Regen",
    [71] = "Leichter Schneefall", [73] = "Schneefall", [75] = "Starker Schneefall",
    [77] = "Schneegriesel",
    [80] = "Leichte Schauer", [81] = "Schauer", [82] = "Starke Schauer",
    [85] = "Schneeschauer", [86] = "Starke Schneeschauer",
    [95] = "Gewitter", [96] = "Gewitter mit Hagel", [99] = "Gewitter mit Hagel",
}

-- Kurzform für schmale Spalten
M.SHORT = {
    [0] = "klar", [1] = "klar", [2] = "wolkig", [3] = "bedeckt",
    [45] = "Nebel", [48] = "Nebel",
    [51] = "Niesel", [53] = "Niesel", [55] = "Niesel", [56] = "Glatteis", [57] = "Glatteis",
    [61] = "Regen", [63] = "Regen", [65] = "Regen", [66] = "Glatteis", [67] = "Glatteis",
    [71] = "Schnee", [73] = "Schnee", [75] = "Schnee", [77] = "Schnee",
    [80] = "Schauer", [81] = "Schauer", [82] = "Schauer", [85] = "Schnee", [86] = "Schnee",
    [95] = "Gewitter", [96] = "Gewitter", [99] = "Gewitter",
}

function M.describe(code, short)
    if type(code) ~= "number" then return "" end
    local t = short and M.SHORT or M.CODES
    return t[code] or ("Code " .. code)
end

--- Name des Symbols in icons/ für einen WMO-Code.
function M.icon_name(code)
    if type(code) ~= "number" then return "bedeckt" end
    if code <= 1 then return "sonne" end
    if code == 2 then return "wolkig" end
    if code == 3 then return "bedeckt" end
    if code == 45 or code == 48 then return "nebel" end
    if (code >= 71 and code <= 77) or code == 85 or code == 86 then return "schnee" end
    if code >= 95 then return "gewitter" end
    return "regen"
end

local function is_wet(code)
    return type(code) == "number" and code >= 51 and code < 95 and not (code == 45 or code == 48)
end

--- Kurztext wie "Bedeckt, ab 13 Uhr Regen" oder "Leichter Regen, bis 15 Uhr".
function M.summary(wd, now)
    local c = wd.current or {}
    local text = M.describe(c.code)
    local wet_now = is_wet(c.code) or (c.precip and c.precip >= 0.1)
    for i = 2, math.min(#wd.hours, 13) do
        local h = wd.hours[i]
        local wet = (h.precip and h.precip >= 0.1) or false
        if not wet_now and wet then
            local what = M.SHORT[h.code] or "Regen"
            if what == "bedeckt" or what == "wolkig" or what == "klar" then what = "Regen" end
            return text .. ", ab " .. os.date("%H", h.time) .. " Uhr " .. what
        elseif wet_now and not wet then
            return text .. ", bis " .. os.date("%H", h.time) .. " Uhr"
        end
    end
    return text
end

function M.build_url(cfg)
    return "https://api.open-meteo.com/v1/forecast"
        .. "?latitude=" .. cfg.lat .. "&longitude=" .. cfg.lon
        .. "&models=" .. (cfg.weather_model or "meteoswiss_icon_seamless")
        .. "&current=temperature_2m,apparent_temperature,weather_code,wind_speed_10m,wind_gusts_10m,precipitation,relative_humidity_2m,is_day,shortwave_radiation"
        .. "&hourly=temperature_2m,precipitation,precipitation_probability,weather_code,wind_speed_10m"
        .. "&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_sum,sunrise,sunset,sunshine_duration"
        .. "&timezone=Europe%2FZurich&timeformat=unixtime&forecast_days=5"
end

local function num(v)
    if type(v) == "number" then return v end
    return nil
end

local function at(arr, i)
    if type(arr) ~= "table" then return nil end
    return num(arr[i])
end

--- Antwort von Open-Meteo in eine schlanke Struktur umwandeln.
-- @param data dekodiertes JSON
-- @param now  aktuelle Epoch-Zeit
function M.parse(data, now)
    if type(data) ~= "table" then return nil, "keine Daten" end
    if data.error then return nil, tostring(data.reason or "API-Fehler") end
    local res = { hours = {}, days = {} }

    local c = data.current
    if type(c) == "table" then
        res.current = {
            time = num(c.time),
            temp = num(c.temperature_2m),
            feels = num(c.apparent_temperature),
            code = num(c.weather_code),
            wind = num(c.wind_speed_10m),
            gust = num(c.wind_gusts_10m),
            precip = num(c.precipitation),
            humidity = num(c.relative_humidity_2m),
            is_day = num(c.is_day),
            radiation = num(c.shortwave_radiation), -- W/m², Mass für die Helligkeit
        }
    end

    local h = data.hourly
    if type(h) == "table" and type(h.time) == "table" then
        for i, t in ipairs(h.time) do
            -- laufende Stunde mitnehmen, ältere überspringen
            if type(t) == "number" and t + 3600 > now then
                table.insert(res.hours, {
                    time = t,
                    temp = at(h.temperature_2m, i),
                    precip = at(h.precipitation, i),
                    prob = at(h.precipitation_probability, i),
                    code = at(h.weather_code, i),
                    wind = at(h.wind_speed_10m, i),
                })
            end
        end
    end

    local d = data.daily
    if type(d) == "table" and type(d.time) == "table" then
        for i, t in ipairs(d.time) do
            if type(t) == "number" then
                table.insert(res.days, {
                    time = t,
                    code = at(d.weather_code, i),
                    tmax = at(d.temperature_2m_max, i),
                    tmin = at(d.temperature_2m_min, i),
                    precip = at(d.precipitation_sum, i),
                    sunrise = at(d.sunrise, i),
                    sunset = at(d.sunset, i),
                    sunshine = at(d.sunshine_duration, i),
                })
            end
        end
    end

    if not res.current and #res.hours == 0 then
        return nil, "unvollständige Wetterdaten"
    end
    return res
end

function M.fmt_temp(v)
    if not v then return "–" end
    return string.format("%d°", math.floor(v + 0.5))
end

function M.fmt_mm(v)
    if not v or v < 0.05 then return "" end
    if v < 10 then return string.format("%.1f mm", v) end
    return string.format("%d mm", math.floor(v + 0.5))
end

return M
