--[[--
Haus-Dashboard für KOReader (Tolino Shine 4).
Öffnen: Menü > Werkzeuge > Haus-Dashboard (oder automatisch beim Start).
]]

local DataStorage = require("datastorage")
local Dispatcher = require("dispatcher")
local InfoMessage = require("ui/widget/infomessage")
local LuaSettings = require("luasettings")
local UIManager = require("ui/uimanager")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local logger = require("logger")
local _ = require("gettext")

-- nur einmal pro KOReader-Start automatisch öffnen
local autostarted = false
local current -- offenes Dashboard
local shared_state = {} -- Daten bleiben beim Schliessen/Öffnen erhalten

local TolinoDash = WidgetContainer:extend{
    name = "tolinodash",
    is_doc_only = false,
}

function TolinoDash:loadConfig()
    local ok, cfg = pcall(dofile, self.path .. "/config.lua")
    if not ok or type(cfg) ~= "table" then
        logger.err("tolinodash: config.lua fehlerhaft", cfg)
        cfg = {}
    end
    -- persönliche Werte (z.B. Kalender-Links) aus config.local.lua, nicht im Git
    local f = io.open(self.path .. "/config.local.lua", "r")
    if f then
        local src = f:read("*a")
        f:close()
        -- TextEdit & Co. ersetzen " gern durch typografische Anführungszeichen
        src = src:gsub("\226\128\156", '"'):gsub("\226\128\157", '"'):gsub("\226\128\158", '"')
                 :gsub("\226\128\152", "'"):gsub("\226\128\153", "'")
        local chunk, perr = loadstring(src, "config.local.lua")
        local ok2, loc = false, perr
        if chunk then ok2, loc = pcall(chunk) end
        if ok2 and type(loc) == "table" then
            for k, v in pairs(loc) do cfg[k] = v end
        else
            logger.err("tolinodash: config.local.lua fehlerhaft", loc)
            cfg._config_error = "config.local.lua fehlerhaft: " .. tostring(loc):gsub("^.-:(%d+):", "Zeile %1:")
        end
    end
    self.settings = LuaSettings:open(DataStorage:getSettingsDir() .. "/tolinodash.lua")
    for _, key in ipairs({ "autostart", "keep_screen_on", "flight_radius_km", "orientation", "rot_hoch", "rot_quer" }) do
        local v = self.settings:readSetting(key)
        if v ~= nil then cfg[key] = v end
    end
    local fm = self.settings:readSetting("frontlight_mode")
    if fm then
        cfg.frontlight = cfg.frontlight or {}
        cfg.frontlight.mode = fm
    end
    cfg.lat = cfg.lat or 47.5655
    cfg.lon = cfg.lon or 9.3794
    cfg.bus_station = cfg.bus_station or "Romanshorn, Bahnhof"
    cfg.refresh = cfg.refresh or {}
    cfg._plugin_path = self.path
    return cfg
end

function TolinoDash:init()
    self.cfg = self:loadConfig()
    Dispatcher:registerAction("tolinodash_show", {
        category = "none", event = "ShowTolinoDash", title = _("Haus-Dashboard"), general = true,
    })
    self.ui.menu:registerToMainMenu(self)
    if self.cfg.autostart and not autostarted then
        autostarted = true
        UIManager:scheduleIn(1, function() self:onShowTolinoDash() end)
    end
end

function TolinoDash:onShowTolinoDash()
    if current then return true end
    local ok, Dashboard = pcall(require, "tdash.dashboard")
    if not ok then
        logger.err("tolinodash:", Dashboard)
        UIManager:show(InfoMessage:new{ text = "Dashboard konnte nicht geladen werden:\n" .. tostring(Dashboard) })
        return true
    end
    current = Dashboard:new{
        cfg = self.cfg,
        state = shared_state,
        save_setting = function(key, value)
            self.settings:saveSetting(key, value)
            self.settings:flush()
        end,
        close_callback = function() current = nil end,
    }
    local orig = current.onCloseWidget
    current.onCloseWidget = function(w)
        orig(w)
        current = nil
    end
    UIManager:show(current)
    return true
end

function TolinoDash:addToMainMenu(menu_items)
    menu_items.tolinodash = {
        text = _("Haus-Dashboard"),
        sorting_hint = "tools",
        sub_item_table = {
            {
                text = _("Dashboard öffnen"),
                callback = function() self:onShowTolinoDash() end,
            },
            {
                text = _("Beim Start automatisch öffnen"),
                checked_func = function() return self.cfg.autostart end,
                callback = function()
                    self.cfg.autostart = not self.cfg.autostart
                    self.settings:saveSetting("autostart", self.cfg.autostart)
                    self.settings:flush()
                end,
            },
            {
                text = _("Bildschirm anlassen"),
                checked_func = function() return self.cfg.keep_screen_on end,
                callback = function()
                    self.cfg.keep_screen_on = not self.cfg.keep_screen_on
                    self.settings:saveSetting("keep_screen_on", self.cfg.keep_screen_on)
                    self.settings:flush()
                end,
            },
            {
                text_func = function()
                    local o = self.cfg.orientation
                    local quer = o == "quer" or o == "quer_rechts" or o == "quer_links"
                    return _("Ausrichtung: ") .. (quer and "Querformat" or "Hochformat")
                end,
                keep_menu_open = true,
                callback = function(touchmenu_instance)
                    local o = self.cfg.orientation
                    local quer = o == "quer" or o == "quer_rechts" or o == "quer_links"
                    local nxt = quer and "hoch" or "quer"
                    self.cfg.orientation = nxt
                    self.settings:saveSetting("orientation", nxt)
                    self.settings:flush()
                    if touchmenu_instance then touchmenu_instance:updateItems() end
                end,
            },
            {
                text_func = function()
                    return _("Flugzeug-Radius: ") .. (self.cfg.flight_radius_km or 20) .. " km"
                end,
                keep_menu_open = true,
                callback = function(touchmenu_instance)
                    local steps = { 5, 10, 15, 20, 30, 50 }
                    local cur = self.cfg.flight_radius_km or 20
                    local nxt = steps[1]
                    for i, s in ipairs(steps) do
                        if s == cur then nxt = steps[i % #steps + 1] end
                    end
                    self.cfg.flight_radius_km = nxt
                    self.settings:saveSetting("flight_radius_km", nxt)
                    self.settings:flush()
                    if touchmenu_instance then touchmenu_instance:updateItems() end
                end,
            },
        },
    }
end

return TolinoDash
