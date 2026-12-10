--[[--
URL-Hilfen ohne KOReader-Abhängigkeiten.
]]

local M = {}

--- "https://Host:8123/pfad" -> "https", "host", 8123
function M.origin(url)
    if type(url) ~= "string" then return nil end
    local scheme, authority = url:match("^(%a[%w+.-]*)://([^/?#]*)")
    if not scheme then return nil end
    scheme = scheme:lower()
    authority = authority:gsub("^.*@", "") -- Benutzerangaben entfernen
    local host, port = authority:match("^%[(.-)%]:?(%d*)$") -- IPv6
    if not host then host, port = authority:match("^([^:]*):?(%d*)$") end
    port = tonumber(port) or (scheme == "https" and 443) or (scheme == "http" and 80) or nil
    return scheme, (host or ""):lower(), port
end

function M.same_origin(a, b)
    local s1, h1, p1 = M.origin(a)
    local s2, h2, p2 = M.origin(b)
    return s1 ~= nil and s1 == s2 and h1 == h2 and p1 == p2
end

--- Weiterleitungsziel (absolut oder relativ) gegen die aktuelle URL auflösen.
function M.resolve(base, loc)
    if loc:match("^%a[%w+.-]*://") then return loc end
    local root = base:match("^(%a[%w+.-]*://[^/?#]*)")
    if loc:sub(1, 2) == "//" then
        return base:match("^(%a[%w+.-]*:)") .. loc
    end
    if loc:sub(1, 1) == "/" then return root .. loc end
    local dir = base:match("^(.*/)") or (root .. "/")
    if dir == root .. "//" or #dir <= #root then dir = root .. "/" end
    return dir .. loc
end

return M
