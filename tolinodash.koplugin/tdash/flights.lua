--[[--
Flugzeuge im Umkreis über die freien ADS-B-Dienste adsb.lol / airplanes.live
(beide liefern das gleiche "readsb"-Format: {"ac": [...]}).
Ohne KOReader-Abhängigkeiten.
]]

local M = {}

M.PROVIDERS = {
    adsblol = "https://api.adsb.lol/v2/point/%s/%s/%d",
    airplaneslive = "https://api.airplanes.live/v2/point/%s/%s/%d",
}

local R_EARTH = 6371.0

--- Abstand in km (Haversine).
function M.distance_km(lat1, lon1, lat2, lon2)
    local rad = math.pi / 180
    local dlat = (lat2 - lat1) * rad
    local dlon = (lon2 - lon1) * rad
    local a = math.sin(dlat / 2) ^ 2
        + math.cos(lat1 * rad) * math.cos(lat2 * rad) * math.sin(dlon / 2) ^ 2
    return 2 * R_EARTH * math.asin(math.min(1, math.sqrt(a)))
end

--- Richtung vom Beobachter zum Flugzeug in Grad (0 = Nord).
function M.bearing(lat1, lon1, lat2, lon2)
    local rad = math.pi / 180
    local y = math.sin((lon2 - lon1) * rad) * math.cos(lat2 * rad)
    local x = math.cos(lat1 * rad) * math.sin(lat2 * rad)
        - math.sin(lat1 * rad) * math.cos(lat2 * rad) * math.cos((lon2 - lon1) * rad)
    local b = math.atan2(y, x) / rad
    return (b + 360) % 360
end

local DIRS = { "N", "NO", "O", "SO", "S", "SW", "W", "NW" }
function M.compass(deg)
    if type(deg) ~= "number" then return "" end
    return DIRS[math.floor(((deg + 22.5) % 360) / 45) + 1]
end

function M.build_url(cfg)
    local tpl = M.PROVIDERS[cfg.flight_provider or "adsblol"] or M.PROVIDERS.adsblol
    -- API-Radius in Seemeilen, etwas grösser; genau gefiltert wird danach in km
    local nm = math.ceil((cfg.flight_radius_km or 10) / 1.852) + 1
    return string.format(tpl, tostring(cfg.lat), tostring(cfg.lon), nm)
end

local function trim(s)
    if type(s) ~= "string" then return nil end
    s = s:gsub("^%s+", ""):gsub("%s+$", "")
    if s == "" then return nil end
    return s
end

local function num(v) if type(v) == "number" then return v end end

--- Antwort -> Liste der Flugzeuge innerhalb des Radius, nach Distanz sortiert.
function M.parse(data, cfg)
    if type(data) ~= "table" then return nil, "keine Flugdaten" end
    local ac = data.ac or data.aircraft
    if type(ac) ~= "table" then
        if data.msg and data.msg ~= "No error" then return nil, tostring(data.msg) end
        return {}
    end
    local radius = cfg.flight_radius_km or 10
    local max_alt = cfg.flight_max_alt_ft
    local list = {}
    for _, a in ipairs(ac) do
        local lat, lon = num(a.lat), num(a.lon)
        if not lat and type(a.lastPosition) == "table" then
            lat, lon = num(a.lastPosition.lat), num(a.lastPosition.lon)
        end
        if lat and lon then
            local dist = M.distance_km(cfg.lat, cfg.lon, lat, lon)
            local on_ground = a.alt_baro == "ground"
            local alt_ft = num(a.alt_baro) or num(a.alt_geom)
            if dist <= radius and not on_ground
                and not (max_alt and alt_ft and alt_ft > max_alt) then
                table.insert(list, {
                    hex = trim(a.hex),
                    callsign = trim(a.flight),
                    reg = trim(a.r),
                    type = trim(a.t),
                    desc = trim(a.desc),
                    owner = trim(a.ownOp),
                    alt_ft = alt_ft,
                    alt_m = alt_ft and math.floor(alt_ft * 0.3048 + 0.5) or nil,
                    speed_kmh = num(a.gs) and math.floor(a.gs * 1.852 + 0.5) or nil,
                    track = num(a.track),
                    vrate = num(a.baro_rate) or num(a.geom_rate),
                    dist_km = dist,
                    bearing = M.bearing(cfg.lat, cfg.lon, lat, lon),
                    lat = lat, lon = lon,
                })
            end
        end
    end
    table.sort(list, function(x, y) return x.dist_km < y.dist_km end)
    return list
end

--- Body für die Routen-Abfrage bei adsb.lol (Herkunft/Ziel aus Rufzeichen).
function M.route_request(list)
    local planes = {}
    for _, f in ipairs(list) do
        if f.callsign then
            table.insert(planes, { callsign = f.callsign, lat = f.lat, lng = f.lon })
        end
    end
    return planes
end

--- Antwort der Routen-Abfrage -> { [callsign] = "ZRH–LHR" }
function M.parse_routes(data)
    local map = {}
    if type(data) ~= "table" then return map end
    for _, r in ipairs(data) do
        if type(r) == "table" and type(r.callsign) == "string" then
            local codes = r._airport_codes_iata or r.airport_codes
            if type(codes) == "string" and codes ~= "" and codes ~= "unknown" then
                map[trim(r.callsign)] = codes:gsub("%-", "–")
            end
        end
    end
    return map
end

function M.fmt_alt(f)
    if not f.alt_m then return "" end
    local m = f.alt_m
    if m >= 1000 then
        return string.format("%d'%03d m", math.floor(m / 1000), m % 1000)
    end
    return m .. " m"
end

function M.trend(f)
    if not f.vrate then return "" end
    if f.vrate > 300 then return "steigt" end
    if f.vrate < -300 then return "sinkt" end
    return ""
end

-- ICAO-Kürzel (erste drei Buchstaben des Rufzeichens) -> Airline
M.AIRLINES = {
    SWR = "Swiss", EDW = "Edelweiss", OAW = "Helvetic", DLH = "Lufthansa", CLH = "Lufthansa CityLine",
    GEC = "Lufthansa Cargo", EWG = "Eurowings", EWL = "Eurowings", DLA = "Air Dolomiti", AUA = "Austrian",
    CFG = "Condor", TUI = "TUI fly", SXS = "SunExpress", KLM = "KLM", AFR = "Air France", BAW = "British Airways",
    EZY = "easyJet", EJU = "easyJet Europe", EZS = "easyJet Switzerland", RYR = "Ryanair", RUK = "Ryanair UK",
    WZZ = "Wizz Air", WMT = "Wizz Air Malta", VLG = "Vueling", IBE = "Iberia", AEA = "Air Europa",
    TAP = "TAP Air Portugal", ITY = "ITA Airways", BEL = "Brussels Airlines", LGL = "Luxair", SAS = "SAS",
    FIN = "Finnair", ICE = "Icelandair", NOZ = "Norwegian", NSZ = "Norwegian", LOT = "LOT", CSA = "Czech Airlines",
    BTI = "airBaltic", AEE = "Aegean", CTN = "Croatia Airlines", ROT = "Tarom", THY = "Turkish Airlines",
    PGT = "Pegasus", UAE = "Emirates", QTR = "Qatar Airways", ETD = "Etihad", SVA = "Saudia", ELY = "El Al",
    MSR = "EgyptAir", RAM = "Royal Air Maroc", ETH = "Ethiopian", AIC = "Air India", SIA = "Singapore Airlines",
    THA = "Thai", CPA = "Cathay Pacific", CCA = "Air China", CES = "China Eastern", CSN = "China Southern",
    KAL = "Korean Air", JAL = "Japan Airlines", ANA = "ANA", UAL = "United", DAL = "Delta", AAL = "American",
    ACA = "Air Canada", VIR = "Virgin Atlantic", FDX = "FedEx", UPS = "UPS", DHK = "DHL", BCS = "DHL",
    CLX = "Cargolux", SAZ = "Rega", SUI = "Schweizer Luftwaffe", GAF = "Luftwaffe", NJE = "NetJets",
    VJT = "VistaJet", JFA = "Jet Fly", LXA = "Jet Aviation", PVG = "Privatair", BCI = "Blue Islands",
    TVS = "Smartwings", ENT = "Enter Air", AHY = "Azerbaijan Airlines", KZR = "Air Astana", UZB = "Uzbekistan",
    AZG = "Silk Way", HFY = "Hi Fly", BOX = "AeroLogic", ABW = "AirBridgeCargo", MGX = "Montenegro Airlines",
    ASL = "Air Serbia", JAT = "Air Serbia", BUC = "Bulgarian Air Charter", LZB = "Bulgaria Air",
}

--- Airline-Name aus Rufzeichen (z.B. "SWR123" -> "Swiss"), sonst Betreiber aus der Datenbank
function M.airline(f)
    local cs = f and f.callsign
    if cs then
        local pre = cs:match("^(%u%u%u)%d")
        if pre and M.AIRLINES[pre] then return M.AIRLINES[pre] end
    end
    if f and f.owner and f.owner ~= "" then return f.owner end
    return nil
end

function M.title(f)
    return f.callsign or f.reg or (f.hex and f.hex:upper()) or "?"
end

return M
