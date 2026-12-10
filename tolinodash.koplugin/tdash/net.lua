--[[--
HTTP-Abrufe innerhalb von KOReader (blockierend, mit kurzen Timeouts).
]]

local http = require("socket.http")
local ltn12 = require("ltn12")
local socket = require("socket")
local socketutil = require("socketutil")
local logger = require("logger")
local urlutil = require("tdash.urlutil")

local M = {}

-- Kurz halten: Abrufe laufen im UI-Thread und blockieren währenddessen die Bedienung.
local BLOCK_TIMEOUT = 4
local TOTAL_TIMEOUT = 8

local function has_credentials(headers)
    for k in pairs(headers or {}) do
        local lk = k:lower()
        if lk == "authorization" or lk == "cookie" then return true end
    end
    return false
end

--- Einfacher Abruf. Folgt Weiterleitungen selbst (auch http -> https).
-- Mit Zugangsdaten (Authorization/Cookie) wird eine Weiterleitung auf einen
-- anderen Host, Port oder ein anderes Protokoll abgebrochen, damit der Token
-- nie an ein fremdes Ziel geht.
-- @return body (string) oder nil, Fehlertext
function M.request(url, opts)
    opts = opts or {}
    local secret = has_credentials(opts.headers)
    for _ = 1, 5 do
        local sink = {}
        local headers = { ["Accept"] = opts.accept or "*/*" }
        for k, v in pairs(opts.headers or {}) do headers[k] = v end
        local source
        if opts.body then
            headers["Content-Type"] = opts.content_type or "application/json"
            headers["Content-Length"] = tostring(#opts.body)
            source = ltn12.source.string(opts.body)
        end
        socketutil:set_timeout(BLOCK_TIMEOUT, TOTAL_TIMEOUT)
        local ok, code, resp_headers, status = pcall(function()
            return socket.skip(1, http.request{
                url = url,
                method = opts.body and "POST" or "GET",
                headers = headers,
                source = source,
                sink = socketutil.table_sink(sink),
                redirect = false,
            })
        end)
        socketutil:reset_timeout()

        if not ok then
            logger.warn("tolinodash: Abruf fehlgeschlagen", url, code)
            return nil, "Netzwerkfehler"
        end
        if resp_headers == nil then
            logger.warn("tolinodash: keine Antwort", url, status or code)
            return nil, "offline"
        end
        if code == 301 or code == 302 or code == 303 or code == 307 or code == 308 then
            local loc = resp_headers.location or resp_headers.Location
            if not loc then return nil, "Weiterleitung ohne Ziel" end
            loc = urlutil.resolve(url, loc)
            if secret and not urlutil.same_origin(url, loc) then
                logger.warn("tolinodash: Weiterleitung mit Zugangsdaten blockiert", url)
                return nil, "Weiterleitung blockiert"
            end
            url = loc
        elseif code == 401 or code == 403 then
            return nil, "Zugriff verweigert"
        elseif code == 404 then
            return nil, "nicht gefunden"
        elseif code == 200 then
            return table.concat(sink)
        else
            logger.warn("tolinodash: HTTP", code, url)
            return nil, "HTTP " .. tostring(code)
        end
    end
    return nil, "zu viele Weiterleitungen"
end

--- JSON abrufen und dekodieren.
function M.get_json(url, opts)
    opts = opts or {}
    opts.accept = opts.accept or "application/json"
    local body, err = M.request(url, opts)
    if not body then return nil, err end
    local JSON = require("json")
    local ok, data = pcall(JSON.decode, body)
    if not ok then return nil, "ungültige Antwort" end
    return data
end

return M
