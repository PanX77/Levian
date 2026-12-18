-- LevianHub - MM2 (Levian UI, no key system)
repeat task.wait() until game:IsLoaded()

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local LP = Players.LocalPlayer
local Env = type(getgenv) == "function" and getgenv() or _G

-- Bersihkan eksekusi sebelumnya
if type(Env.LevianHubMM2Cleanup) == "function" then
    pcall(Env.LevianHubMM2Cleanup)
end

local LIB_URL = "https://raw.githubusercontent.com/PanX77/Levian/refs/heads/main/LevianUI.lua"
local DISCORD = "https://discord.gg/Mc2YpMT2cF"

local Library = loadstring(game:HttpGet(LIB_URL))()

local State = {
    RoleESP = false,
    WalkSpeed = false,
    Speed = 16,
    AntiAFK = false,
}
local Connections = {}
local Highlights = {}

local function Notify(title, desc)
    pcall(Library.CreateNoti, { Title = title, Desc = desc, ShowTime = 3 })
end

-- ===== Role detection =====
local function HasTool(player, name)
    local char = player.Character
    local bp = player:FindFirstChildOfClass("Backpack")
    return (char and char:FindFirstChild(name)) or (bp and bp:FindFirstChild(name)) or false
end

local function GetRole(player)
    if HasTool(player, "Knife") then return "Murderer", Color3.fromRGB(255, 50, 50) end
    if HasTool(player, "Gun") then return "Sheriff", Color3.fromRGB(60, 140, 255) end
    return "Innocent", Color3.fromRGB(80, 255, 120)
end

local function ClearESP()
    for player, hl in next, Highlights do
        pcall(function() hl:Destroy() end)
        Highlights[player] = nil
    end
end

local function UpdateESP()
    for _, player in next, Players:GetPlayers() do
        if player ~= LP and player.Character then
            local _, color = GetRole(player)
            local hl = Highlights[player]
            if not hl or not hl.Parent then
                hl = Instance.new("Highlight")
                hl.Name = "LHRoleESP"
                hl.FillTransparency = 0.5
                hl.OutlineTransparency = 0
                hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                Highlights[player] = hl
            end
            hl.Adornee = player.Character
            hl.FillColor = color
            hl.OutlineColor = color
            hl.Parent = player.Character
        end
    end
    for player, hl in next, Highlights do
        if not player.Parent then
            pcall(function() hl:Destroy() end)
            Highlights[player] = nil
        end
    end
end

task.spawn(function()
    while Env.LevianHubMM2Alive ~= false do
        if State.RoleESP then
            pcall(UpdateESP)
        end
        task.wait(0.5)
    end
end)
Env.LevianHubMM2Alive = true

-- ===== Walk speed =====
table.insert(Connections, RunService.Heartbeat:Connect(function()
    if State.WalkSpeed then
        local hum = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
        if hum then hum.WalkSpeed = State.Speed end
    end
end))

-- ===== Anti AFK =====
table.insert(Connections, LP.Idled:Connect(function()
    if State.AntiAFK then
        local vu = game:GetService("VirtualUser")
        vu:CaptureController()
        vu:ClickButton2(Vector2.new())
    end
end))

-- ===== UI =====
local Main = Library.CreateMain({ Title = "Levian Hub - Murder Mystery 2" })

local About = Main.CreatePage({ Title = "About Us" })
local AboutSec = About.CreateSection({ Title = "Info" })
AboutSec.CreateLabel({ Title = "LevianHub - Murder Mystery 2" })
AboutSec.CreateButton({ Title = "Copy Discord Link" }, function()
    if type(setclipboard) == "function" then
        setclipboard(DISCORD)
        Notify("Copied", "Discord link copied to clipboard")
    else
        Notify("Error", "Clipboard is not supported")
    end
end)

local Game = Main.CreatePage({ Title = "Main" })
local ESPSec = Game.CreateSection({ Title = "Visual" })
ESPSec.CreateToggle({ Title = "Role ESP", Desc = "Red = Murderer, Blue = Sheriff, Green = Innocent", Default = false }, function(on)
    State.RoleESP = on
    if not on then ClearESP() end
end)

local PlayerSec = Game.CreateSection({ Title = "Player" })
PlayerSec.CreateToggle({ Title = "Walk Speed", Default = false }, function(on)
    State.WalkSpeed = on
    if not on then
        local hum = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
        if hum then hum.WalkSpeed = 16 end
    end
end)
PlayerSec.CreateSlider({ Title = "Speed", Min = 16, Max = 100, Default = 16 }, function(v)
    State.Speed = v
end)
PlayerSec.CreateToggle({ Title = "Anti AFK", Default = false }, function(on)
    State.AntiAFK = on
end)

-- ===== Cleanup =====
Env.LevianHubMM2Cleanup = function()
    Env.LevianHubMM2Alive = false
    for _, c in next, Connections do pcall(function() c:Disconnect() end) end
    ClearESP()
    pcall(function() Main.Destroy() end)
end

Notify("LevianHub", "Loaded")
