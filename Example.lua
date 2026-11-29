-- Put the clarity-ui folder in your executor's workspace, then run this file.
local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/tanchdenis/clarit/main/Library.lua"))()
local assets = Library.LoadAssets()
for _, message in ipairs(assets.Errors) do warn("[Clarity assets] " .. message) end

local env = type(getgenv) == "function" and getgenv() or _G
if env.ClarityDemo then env.ClarityDemo:Destroy() end
local window = Library:CreateWindow({ Title = "clarity", Assets = assets, TextSize = 12,
    TextShadow = true, Resizable = true,
    Width = 480, Height = 540, ToggleKey = Enum.KeyCode.Insert })
env.ClarityDemo = window

-- These controls demonstrate UI state only; they do not modify gameplay.
local aimbot = window:Tab("aimbot")
local visuals = window:Tab("visuals")
local misc = window:Tab("misc")
local skins = window:Tab("skins")
local demos = window:Tab("demos")
local players = window:Tab("players")

local general = aimbot:Section({ Name = "general", Side = "left", Height = 240 })
general:Toggle({ Name = "enable aimbot", Flag = "aim_enabled" })
general:Toggle({ Name = "silent aim", Flag = "silent_aim" })
general:Toggle({ Name = "backtrack", Flag = "backtrack" })
general:Toggle({ Name = "zeus bug", Flag = "zeus" }):Keybind({ Flag = "zeus_key" })
general:Toggle({ Name = "auto pistol", Flag = "auto_pistol" })

local trigger = aimbot:Section({ Name = "triggerbot", Side = "left", Y = 250, Height = 242 })
trigger:Toggle({ Name = "enable triggerbot", Flag = "trigger_enabled" }):Keybind({ Flag = "trigger_key" })
trigger:Dropdown({ Name = "hitboxes", Flag = "trigger_hitboxes", Multi = true, Items = { "head", "chest", "stomach", "arms", "legs" } })
trigger:Slider({ Name = "min damage", Flag = "trigger_damage", Min = 1, Max = 100, Default = 1, Suffix = "hp" })
trigger:Divider("filters")
trigger:Toggle({ Name = "filter flashes", Flag = "filter_flashes" })
trigger:Toggle({ Name = "filter smokes", Flag = "filter_smokes" })
trigger:Toggle({ Name = "filter teammates", Flag = "filter_teammates" })

local settings = aimbot:Section({ Name = "settings", Side = "right", Height = 492 })
settings:Dropdown({ Name = "weapon", Flag = "weapon", Items = { "pistol", "rifle", "sniper", "smg", "shotgun" } })
settings:Toggle({ Name = "enable for pistol", Flag = "pistol_enabled" })
settings:Toggle({ Name = "nonsticky", Flag = "nonsticky" })
settings:Toggle({ Name = "disable target switching", Flag = "no_switch" })
settings:Slider({ Name = "smoothing amount", Flag = "smooth", Min = 0, Max = 100 })
settings:Slider({ Name = "field of view", Flag = "fov", Min = 0, Max = 180, Suffix = " degrees" })
settings:Slider({ Name = "autowall min damage", Flag = "autowall_damage", Min = 1, Max = 100, Suffix = " hp" })
settings:Toggle({ Name = "autowall if lethal", Flag = "lethal" })
settings:Slider({ Name = "rcs x", Flag = "rcs_x", Min = 0, Max = 100, Suffix = "%" })
settings:Slider({ Name = "rcs y", Flag = "rcs_y", Min = 0, Max = 100, Suffix = "%" })
settings:Dropdown({ Name = "hitboxes", Flag = "aim_hitboxes", Multi = true, Items = { "head", "chest", "stomach", "arms", "legs" } })

local esp = visuals:Section({ Name = "players", Side = "left", Height = 492 })
esp:Toggle({ Name = "box esp", Flag = "box_esp", Default = true, Color = Color3.fromRGB(105, 124, 209) }):Colorpicker({ Flag = "box_color", Default = Color3.fromRGB(105, 124, 209) })
esp:Dropdown({ Name = "box type", Flag = "box_type", Items = { "default", "corners" } })
esp:Toggle({ Name = "health text", Flag = "health_text" })
esp:Toggle({ Name = "name", Flag = "name_esp" })
esp:Toggle({ Name = "weapon", Flag = "weapon_esp" })
esp:Colorbox({ Name = "accent", Flag = "selected_color", Default = Color3.fromRGB(0, 211, 159) })
local world = visuals:Section({ Name = "world", Side = "right", Height = 492 })
world:Toggle({ Name = "enabled", Flag = "world_enabled" })
world:Colorpicker({ Name = "tint", Flag = "world_tint", Default = Color3.fromRGB(0, 211, 159) })
world:Slider({ Name = "brightness", Flag = "brightness", Min = 0, Max = 100, Default = 50, Suffix = "%" })

local other = misc:Section({ Name = "general", Height = 492 })
other:Toggle({ Name = "watermark", Flag = "watermark", Default = true })
other:Keybind({ Name = "example bind", Flag = "demo_bind", Key = "MouseButton3", Mode = "toggle",
    OnActive = function(active) print("[Clarity] example bind:", active) end })
local config = misc:Section({ Name = "config", Side = "right", Height = 492 })
local configName = config:Textbox({ Name = "config name", Flag = "config_name", Default = "default", MaxLength = 64 })
local status = config:Label("ready")
local function report(fn)
    local ok, result, err = pcall(fn)
    status.Text = ok and result ~= false and "done" or "error (see console)"
    if not ok or result == false then warn("[Clarity config] " .. tostring(err or result)) end
end
config:Button({ Name = "save", Callback = function() report(function() return window:SaveConfig(configName:Get()) end) end })
config:Button({ Name = "load", Callback = function() report(function() return window:LoadConfig(configName:Get()) end) end })
config:Space(8)
config:Button({ Name = "unload", Callback = function() window:Destroy(); env.ClarityDemo = nil end })

local cosmetic = skins:Section({ Name = "appearance", Height = 492 })
cosmetic:Dropdown({ Name = "preset", Flag = "skin_preset", Items = { "default", "classic", "custom" } })
cosmetic:Colorpicker({ Name = "color", Flag = "skin_color", Default = Color3.fromRGB(0, 211, 159) })
local demo = demos:Section({ Name = "demos", Height = 492 })
demo:Textbox({ Name = "name", Flag = "demo_name", Default = "example" })
demo:Button({ Name = "print current values", Callback = function() print(window:ExportConfig()) end })
local playerSettings = players:Section({ Name = "players", Height = 492 })
playerSettings:Dropdown({ Name = "selection", Flag = "player_selection", Items = { "local player", "all players" } })
playerSettings:Toggle({ Name = "highlight selection", Flag = "highlight_selection" })

return window
