-- Levian Hub | Meme Sea (MemeSea.lua)
-- About Us, Farm Settings, Auto Farm (Level / Selected Enemy / Nearest), Farm Other (Meme Beast / Raid), Shop (Redeem Codes / Gacha / Race / NPC Actions / Teleport), Settings, memakai LevianUI. discord.gg/Mc2YpMT2cF
-- Logika farm diambil dari script "Fixz Hub | Meme Sea" yang dikirim pengguna (berdasarkan script redz9999);
-- yang diganti hanya UI-nya (LevianUI) dan susunan tab.

local UI_URL = "https://raw.githubusercontent.com/PanX77/Levian/refs/heads/main/LevianUI.lua"
local SCRIPT_URL = "https://raw.githubusercontent.com/PanX77/Levian/refs/heads/main/MemeSea.lua"
local DISCORD = "https://discord.gg/Mc2YpMT2cF"

print("[LevianHub] Loading Meme Sea...")

local _wait = task.wait
repeat _wait() until game:IsLoaded()
local _env = getgenv and getgenv() or {}

-- menjalankan ulang script = jendela lama ditutup, loop lama berhenti sendiri, dan semua saklar kembali mati
if type(_env.LevianMemeSea_Cleanup) == "function" then
  pcall(_env.LevianMemeSea_Cleanup)
end
_env.LevianMemeSea_Run = (_env.LevianMemeSea_Run or 0) + 1
local RUN = _env.LevianMemeSea_Run
local function current()
  return _env.LevianMemeSea_Run == RUN
end
_env["Level Farm"], _env["FS Enemie"], _env["Nearest Farm"], _env.AutoStats = false, false, false, false
_env["Meme Beast"], _env["Auto Raid"] = false, false
_env["FS Take Quest"] = true

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local VirtualUser = game:GetService("VirtualUser")
local Players = game:GetService("Players")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")

local Player = Players.LocalPlayer

local rs_Monsters = ReplicatedStorage:WaitForChild("MonsterSpawn")
local Modules = ReplicatedStorage:WaitForChild("ModuleScript")
local OtherEvent = ReplicatedStorage:WaitForChild("OtherEvent")
local Monsters = workspace:WaitForChild("Monster")

local MQuestSettings = require(Modules:WaitForChild("Quest_Settings"))
local MSetting = require(Modules:WaitForChild("Setting"))

local NPCs = workspace:WaitForChild("NPCs")
local Location = workspace:WaitForChild("Location")

local Quests_Npc = NPCs:WaitForChild("Quests_Npc")
local EnemyLocation = Location:WaitForChild("Enemy_Location")
local QuestLocation = Location:WaitForChild("QuestLocaion")

local QuestFolder = Player:WaitForChild("QuestFolder")
local Ability = Player:WaitForChild("Ability")
local PlayerData = Player:WaitForChild("PlayerData")
local PlayerLevel = PlayerData:WaitForChild("Level")

local sethiddenproperty = sethiddenproperty or (function()end)

local CFrame_Angles = CFrame.Angles
local CFrame_new = CFrame.new
local _huge = math.huge

-- Anti-AFK
if _env.LevianMemeSea_AFK then
  pcall(function() _env.LevianMemeSea_AFK:Disconnect() end)
end
_env.LevianMemeSea_AFK = Player.Idled:Connect(function()
    VirtualUser:CaptureController()
    VirtualUser:ClickButton2(Vector2.new())
end)

-- Initialize Data
local Loaded, Funcs = {}, {} do
  Loaded.WeaponsList = { "Melee", "Power", "Weapon" }
  Loaded.EnemeiesList = {}
  Loaded.EnemiesQuests = {}
  Loaded.Quests = {}

  Funcs.GetPlayerLevel = function(self)
    return PlayerLevel.Value
  end

  Funcs.GetCurrentQuest = function(self)
    for _,Quest in pairs(Loaded.Quests) do
      if Quest.Level <= self:GetPlayerLevel() and not Quest.RaidBoss and not Quest.SpecialQuest then
        return Quest
      end
    end
  end

  Funcs.CheckQuest = function(self)
    for _,v in ipairs(QuestFolder:GetChildren()) do
      if v.Target.Value ~= "None" then
        return v
      end
    end
  end

  Funcs.AbilityUnlocked = function(self, Ablt)
    return Ability:FindFirstChild(Ablt) and Ability[Ablt].Value
  end

  for Npc,Quest in pairs(MQuestSettings) do
    if QuestLocation:FindFirstChild(Npc) then
      table.insert(Loaded.Quests, {
        RaidBoss = Quest.Raid_Boss,
        SpecialQuest = Quest.Special_Quest,
        QuestPos = QuestLocation[Npc].CFrame,
        EnemyPos = EnemyLocation[Quest.Target].CFrame,
        Level = Quest.LevelNeed,
        Enemy = Quest.Target,
        NpcName = Npc
      })
    end
  end

  table.sort(Loaded.Quests, function(a, b) return a.Level > b.Level end)
  for _,v in ipairs(Loaded.Quests) do
    table.insert(Loaded.EnemeiesList, v.Enemy)
    Loaded.EnemiesQuests[v.Enemy] = v.NpcName
  end
end

-- Settings
local Settings = {} do
  Settings.AutoStats_Points = 1
  Settings.BringMobs = true
  Settings.FarmDistance = 9
  Settings.AutoHaki = true
  Settings.AutoClick = true
  Settings.ToolFarm = "Fight"
  Settings.FarmCFrame = CFrame_new(0, Settings.FarmDistance, 0) * CFrame_Angles(math.rad(-90), 0, 0)
end

-- Helper Functions
local function PlayerClick()
  local Char = Player.Character
  if Char then
    if Settings.AutoClick then
      VirtualUser:CaptureController()
      VirtualUser:Button1Down(Vector2.new(1e4, 1e4))
    end
    if Settings.AutoHaki and Char:FindFirstChild("AuraColor_Folder") and Funcs:AbilityUnlocked("Aura") then
      if #Char.AuraColor_Folder:GetChildren() < 1 then
        OtherEvent.MainEvents.Ability:InvokeServer("Aura")
      end
    end
  end
end

local function IsAlive(Char)
  local Hum = Char and Char:FindFirstChild("Humanoid")
  return Hum and Hum.Health > 0
end

local function GetNextEnemie(EnemieName)
  for _,v in ipairs(Monsters:GetChildren()) do
    if (not EnemieName or v.Name == EnemieName) and IsAlive(v) then
      return v
    end
  end
  return false
end

local function GoTo(CFrame)
  local Char = Player.Character
  if IsAlive(Char) then
    Char:SetPrimaryPartCFrame(CFrame)
  end
end

local function EquipWeapon()
  local Backpack, Char = Player:FindFirstChild("Backpack"), Player.Character
  if IsAlive(Char) and Backpack then
    for _,v in ipairs(Backpack:GetChildren()) do
      if v:IsA("Tool") and v.ToolTip:find(Settings.ToolFarm) then
        Char.Humanoid:EquipTool(v)
        return
      end
    end
    -- If no weapon in backpack, check character
    for _,v in ipairs(Char:GetChildren()) do
      if v:IsA("Tool") and v.ToolTip:find(Settings.ToolFarm) then
        return -- Already equipped
      end
    end
  end
end

local function BringMobsTo(_Enemie, CFrame)
  for _,v in ipairs(Monsters:GetChildren()) do
    if v.Name == _Enemie and IsAlive(v) then
      local PP, Hum = v.PrimaryPart, v.Humanoid
      if PP and (PP.Position - CFrame.p).Magnitude < 500 then
        Hum.WalkSpeed = 0
        Hum:ChangeState(14)
        PP.CFrame = CFrame
        PP.CanCollide = false
        PP.Transparency = 1
        PP.Size = Vector3.new(50, 50, 50)
      end
    end
  end
  return pcall(sethiddenproperty, Player, "SimulationRadius", _huge)
end

local function KillMonster(_Enemie)
  local Enemy = typeof(_Enemie) == "Instance" and _Enemie or GetNextEnemie(_Enemie)
  if IsAlive(Enemy) and Enemy.PrimaryPart then
    GoTo(Enemy.PrimaryPart.CFrame * Settings.FarmCFrame)
    EquipWeapon()
    if not Enemy:FindFirstChild("Reverse_Mark") then PlayerClick() end
    if Settings.BringMobs then BringMobsTo(_Enemie, Enemy.PrimaryPart.CFrame) end
    return true
  end
end

local function TakeQuest(QuestName, CFrame)
  local QuestGiver = Quests_Npc:FindFirstChild(QuestName)
  if QuestGiver and Player:DistanceFromCharacter(QuestGiver.WorldPivot.p) < 5 then
    return fireproximityprompt(QuestGiver.Block.QuestPrompt), _wait(0.1)
  end
  GoTo(CFrame or QuestLocation[QuestName].CFrame)
end

local function ClearQuests(Ignore)
  for _,v in ipairs(QuestFolder:GetChildren()) do
    if v.QuestGiver.Value ~= Ignore and v.Target.Value ~= "None" then
      OtherEvent.QuestEvents.Quest:FireServer("Abandon_Quest", { QuestSlot = v.Name })
    end
  end
end

local function VerifyQuest(QName)
  local Quest = Funcs:CheckQuest()
  return Quest and Quest.QuestGiver.Value == QName
end

-- Farm Functions (urutan = prioritas: Level Farm, lalu Selected Enemy, lalu Nearest)
local FarmFuncs = {
  {"Level Farm", (function()
    local Quest, QuestChecker = Funcs:GetCurrentQuest(), Funcs:CheckQuest()
    if Quest then
      if QuestChecker then
        local _QuestName = QuestChecker.QuestGiver.Value
        if _QuestName == Quest.NpcName then
          if KillMonster(Quest.Enemy) then else GoTo(Quest.EnemyPos) end
        else
          if KillMonster(QuestChecker.Target.Value) then else GoTo(QuestLocation[_QuestName].CFrame) end
        end
      else TakeQuest(Quest.NpcName) end
    end
    return true
  end)},
  {"FS Enemie", (function()
    local Enemy = _env.SelecetedEnemie
    local Quest = Loaded.EnemiesQuests[Enemy]
    if VerifyQuest(Quest) or not _env["FS Take Quest"] then
      if KillMonster(Enemy) then else GoTo(EnemyLocation[Enemy].CFrame) end
    else ClearQuests(Quest)TakeQuest(Quest) end
    return true
  end)},
  {"Nearest Farm", (function() return KillMonster(GetNextEnemie()) end)}
}

----------------------------------------------------------------------
-- Farm Other: Meme Beast (raid boss) and Raid. Both are entries of FarmFuncs, so they share the farm loop below.
--   Meme Beast: attacks a living "Meme Beast" as soon as one exists (in workspace.Monster or workspace.Raids).
--               While none exists it does nothing, so the other farm switches keep working.
--   Raid: a raid is joined by waiting in the raid join area; the game then moves the player into the arena
--         (Location.Raid_Location.Raid is the arena). The script walks to the fixed join spot below and waits there.
--         In the arena it starts the raid and fights the enemies there.
-- The raid is started like the game's own Start button does (recorded with the Remote Spy):
--   OtherEvent.MiscEvents.StartRaid:FireServer("Start")
-- If that remote is missing or fails, the start step falls back to a visible Start button in the raid GUI, then to a
-- raid / start prompt or click detector next to the spot, and prints what it used (or that it found nothing).
----------------------------------------------------------------------
local FarmOther = { radius = 450, onStatus = nil }
do
  local BOSS_NAME = "meme beast"
  local START_RETRY = 10 -- seconds to wait for enemies after pressing Start before pressing it again
  local START_QUIET = 30 -- a raid that produced enemies is running: Start is pressed again only after this long without any
  local SPOT_RANGE = 60  -- a prompt / click detector this close to the raid spot can be its Start trigger
  local ARENA_RANGE = 600 -- within this many studs of the raid spot = inside the arena
  local JOIN_NEAR = 15   -- this close to the join spot = standing in the join area
  local shown = {}       -- last status text per kind: a line is printed only when it changes
  local lastTry, lastFoe = -1e9, -1e9

  -- important = also show a notification (spawn, or a problem the user should know about)
  local function say(kind, text, important)
    if shown[kind] == text then return end
    shown[kind] = text
    print("[LevianHub] " .. kind .. ": " .. text)
    if FarmOther.onStatus then pcall(FarmOther.onStatus, kind, text, important) end
  end
  function FarmOther.reset(kind)
    shown[kind] = nil
    if kind == "Raid" then lastTry, lastFoe = -1e9, -1e9 end
  end

  local function rootOf(m)
    return m.PrimaryPart or m:FindFirstChild("HumanoidRootPart")
  end

  -- the raid join area: wait here, the game moves the player into the arena by itself
  FarmOther.joinPos = Vector3.new(2752, -57, -4524)

  -- calls fn(model) for every enemy model of workspace.Raids (raid > group > enemy, at most 3 levels)
  local function eachRaidEnemy(fn)
    local raids = workspace:FindFirstChild("Raids")
    if not raids then return end
    local function walk(folder, depth)
      for _, c in ipairs(folder:GetChildren()) do
        if c:FindFirstChild("Humanoid") then
          fn(c)
        elseif depth < 3 and (c:IsA("Folder") or c:IsA("Model")) then
          walk(c, depth + 1)
        end
      end
    end
    walk(raids, 1)
  end

  local function isBoss(m)
    return string.find(string.lower(m.Name), BOSS_NAME, 1, true) ~= nil and IsAlive(m)
  end
  local function findBoss()
    for _, m in ipairs(Monsters:GetChildren()) do
      if isBoss(m) then return m end
    end
    local found
    eachRaidEnemy(function(m)
      if not found and isBoss(m) then found = m end
    end)
    return found
  end

  -- stand above the enemy and hit it, the same way KillMonster does (KillMonster needs a PrimaryPart, this does not)
  -- Bring Mobs for raid enemies (BringMobsTo only knows the monsters that share one name)
  local function bringFoes(foes, cf)
    for _, m in ipairs(foes) do
      local root, hum = rootOf(m), m:FindFirstChild("Humanoid")
      if root and hum and (root.Position - cf.p).Magnitude < 500 then
        hum.WalkSpeed = 0
        hum:ChangeState(14)
        root.CFrame = cf
        root.CanCollide = false
        root.Transparency = 1
        root.Size = Vector3.new(50, 50, 50)
      end
    end
    pcall(sethiddenproperty, Player, "SimulationRadius", _huge)
  end

  local function attackModel(m)
    local root = rootOf(m)
    if not root then return false end
    GoTo(root.CFrame * Settings.FarmCFrame)
    EquipWeapon()
    if not m:FindFirstChild("Reverse_Mark") then PlayerClick() end
    return true
  end

  local function raidSpot()
    local folder = Location:FindFirstChild("Raid_Location")
    if not folder then return nil end
    local spot = folder:FindFirstChild("Raid")
    if spot and spot:IsA("BasePart") then return spot end
    for _, c in ipairs(folder:GetChildren()) do
      if c:IsA("BasePart") then return c end
    end
    return nil
  end

  -- living enemies to fight during a raid: anything in workspace.Raids, and the normal monsters near the raid spot
  local function raidEnemies(pos)
    local list = {}
    for _, m in ipairs(Monsters:GetChildren()) do
      local root = IsAlive(m) and rootOf(m)
      if root and (root.Position - pos).Magnitude <= FarmOther.radius then list[#list + 1] = m end
    end
    eachRaidEnemy(function(m)
      if IsAlive(m) and rootOf(m) then list[#list + 1] = m end
    end)
    return list
  end

  local function nearestTo(list, pos)
    local best, bestD
    for _, m in ipairs(list) do
      local d = (rootOf(m).Position - pos).Magnitude
      if not bestD or d < bestD then best, bestD = m, d end
    end
    return best
  end

  -- path of a GUI object below PlayerGui, lower case (the player's own name is not part of it)
  local function relPath(inst, top)
    local parts, cur = {}, inst
    while cur and cur ~= top do
      table.insert(parts, 1, cur.Name)
      cur = cur.Parent
    end
    return table.concat(parts, ".")
  end

  local function isShown(gui, top)
    local cur = gui
    while cur and cur ~= top do
      if cur:IsA("GuiObject") and not cur.Visible then return false end
      if cur:IsA("ScreenGui") and not cur.Enabled then return false end
      cur = cur.Parent
    end
    return true
  end

  -- a visible button inside something called "raid" whose own name / text (best) or path says "start"
  local function findStartButton()
    local gui = Player:FindFirstChild("PlayerGui")
    if not gui then return nil end
    local best, bestScore
    for _, d in ipairs(gui:GetDescendants()) do
      if (d:IsA("TextButton") or d:IsA("ImageButton")) and isShown(d, gui) then
        local path = string.lower(relPath(d, gui))
        local own = string.lower(d.Name)
        if d:IsA("TextButton") then own = own .. " " .. string.lower(d.Text) end
        local score = string.find(own, "start", 1, true) and 2 or (string.find(path, "start", 1, true) and 1 or 0)
        if score > 0 and string.find(path, "raid", 1, true) and (not bestScore or score > bestScore) then
          best, bestScore = d, score
        end
      end
    end
    return best, best and relPath(best, gui)
  end

  -- fires the signals a real click fires, so every handler the game connected runs once
  local function pressButton(btn)
    local fired = false
    for _, ev in ipairs({ "MouseButton1Down", "MouseButton1Up", "MouseButton1Click", "Activated" }) do
      local signal = btn[ev]
      if type(firesignal) == "function" then
        if pcall(firesignal, signal) then fired = true end
      elseif type(getconnections) == "function" then
        local ok, conns = pcall(getconnections, signal)
        if ok and type(conns) == "table" then
          for _, c in ipairs(conns) do
            if pcall(function() c:Fire() end) then fired = true end
          end
        end
      end
    end
    return fired
  end

  local function nearSpot(inst, pos)
    local holder = inst.Parent
    local p
    if holder and holder:IsA("BasePart") then
      p = holder.Position
    elseif holder and holder:IsA("Attachment") then
      p = holder.WorldPosition
    end
    return p ~= nil and (p - pos).Magnitude <= SPOT_RANGE
  end

  -- returns true + what was pressed, or false + why nothing was pressed
  local function pressStart(spot)
    local events = OtherEvent:FindFirstChild("MiscEvents")
    local remote = events and events:FindFirstChild("StartRaid")
    if remote and remote:IsA("RemoteEvent") and pcall(function() remote:FireServer("Start") end) then
      return true, "fired StartRaid (Start), waiting for enemies"
    end
    local btn, path = findStartButton()
    if btn then
      if pressButton(btn) then
        return true, string.format("pressed Start (%s), waiting for enemies", path)
      end
      return false, string.format("found the Start button (%s) but this executor cannot press GUI buttons", path)
    end
    local pos = spot.Position
    for _, d in ipairs(workspace:GetDescendants()) do
      local isPrompt = d:IsA("ProximityPrompt")
      if isPrompt or d:IsA("ClickDetector") then
        local label = string.lower(d.Name .. (isPrompt and (" " .. tostring(d.ActionText) .. " " .. tostring(d.ObjectText)) or ""))
        if (string.find(label, "raid", 1, true) or string.find(label, "start", 1, true)) and nearSpot(d, pos) then
          local fire
          if isPrompt then fire = fireproximityprompt else fire = fireclickdetector end
          if type(fire) == "function" and pcall(fire, d) then
            return true, string.format("used %s %s, waiting for enemies", isPrompt and "the prompt" or "the click detector", d.Name)
          end
        end
      end
    end
    return false, "no StartRaid remote, Start button, prompt or click detector found. Run MemeSeaScan at the raid location with Remote Spy on, start the raid by hand and send the result"
  end

  table.insert(FarmFuncs, 1, {"Meme Beast", function()
    local boss = findBoss()
    if boss and attackModel(boss) then
      say("Meme Beast", "attacking", true)
      return true
    end
    say("Meme Beast", "waiting for it to spawn")
    return false
  end})

  table.insert(FarmFuncs, 2, {"Auto Raid", function()
    local spot = raidSpot()
    if not spot then
      say("Raid", "the raid location was not found in this game", true)
      return false
    end
    local pos = spot.Position
    local Char = Player.Character
    local me = Char and Char:FindFirstChild("HumanoidRootPart")
    local foes = raidEnemies(pos)
    if #foes > 0 then
      lastFoe = time()
      local target = nearestTo(foes, me and me.Position or pos)
      if attackModel(target) then
        if Settings.BringMobs then pcall(bringFoes, foes, rootOf(target).CFrame) end
        say("Raid", "fighting")
        return true
      end
    end
    if not me or not IsAlive(Char) then return true end -- dead: wait for the respawn
    local join = FarmOther.joinPos
    if (me.Position - join).Magnitude <= JOIN_NEAR then
      -- standing in the join area: the game moves the player into the arena
      say("Raid", "waiting in the raid join area for the game to move you into the arena")
      return true
    end
    if (me.Position - pos).Magnitude > ARENA_RANGE then
      -- outside the arena: the raid is joined by waiting in the join area
      say("Raid", "going to the raid join area")
      GoTo(CFrame_new(join))
      return true
    end
    if (me.Position - pos).Magnitude > 25 then
      say("Raid", "going to the raid location")
      GoTo(CFrame_new(pos + Vector3.new(0, 3, 0)))
      return true
    end
    local now = time()
    if now - lastTry >= START_RETRY and now - lastFoe >= START_QUIET then
      lastTry = now
      local ok, text = pressStart(spot)
      say("Raid", text, not ok)
    end
    return true
  end})
end

-- Start Farm Loop
local farmPaused = false -- true only while the Shop tab moves the player to a gacha NPC
task.spawn(function()
  while _wait() and current() do
    if not farmPaused then
      for _,f in FarmFuncs do
        if _env[f[1]] then
          local s,r=pcall(f[2])
          if s and r then break end
        end
      end
    end
  end
end)

-- Auto Stats (satu loop tetap; hanya bekerja saat saklar Auto Stats menyala)
local StatsName = {
    ["Power"] = "MemePowerLevel",
    ["Health"] = "DefenseLevel",
    ["Weapon"] = "SwordLevel",
    ["Melee"] = "MeleeLevel"
}
local StatsList = { "Power", "Health", "Weapon", "Melee" }
local SelectedStats = {}

local function AutoStatsStep()
  local _Points = PlayerData.SkillPoint
  for stat, enabled in pairs(SelectedStats) do
    local _p, _s = _Points.Value, PlayerData[StatsName[stat]]
    if enabled and _p > 0 and _s.Value < MSetting.Setting.MaxLevel then
      pcall(function()
        OtherEvent.MainEvents.StatsFunction:InvokeServer({
          ["Target"] = StatsName[stat],
          ["Action"] = "UpgradeStats",
          ["Amount"] = math.clamp(Settings.AutoStats_Points or 1, 0, MSetting.Setting.MaxLevel - _s.Value)
        })
      end)
    end
  end
end

task.spawn(function()
  while _wait(0.5) and current() do
    if _env.AutoStats then pcall(AutoStatsStep) end
  end
end)

----------------------------------------------------------------------
-- UI (LevianUI)
----------------------------------------------------------------------
local Library = loadstring(game:HttpGet(UI_URL))()

local ready = false -- notifikasi baru muncul setelah UI selesai dibuat
local function notify(title, desc, t)
  if not ready then return end
  pcall(function()
    Library.CreateNoti({ Title = title, Desc = desc, ShowTime = t or 3 })
  end)
end

local Main = Library.CreateMain({ Title = "LevianHub", Desc = " | Meme Sea" })

local function copyDiscord()
  if type(setclipboard) == "function" then
    setclipboard(DISCORD)
    notify("Levian Hub", "Discord link copied.")
  else
    notify("Levian Hub", "Clipboard is not supported.")
  end
end

----------------------------------------------------------------------
-- Server hop
----------------------------------------------------------------------
local httpRequest = request or http_request or (syn and syn.request)

local function httpGet(url)
  if type(httpRequest) == "function" then
    local ok, res = pcall(httpRequest, { Url = url, Method = "GET" })
    if ok and type(res) == "table" and (res.StatusCode == 200 or res.Success) and type(res.Body) == "string" and #res.Body > 0 then
      return res.Body
    end
  end
  local ok, res = pcall(function()
    return game:HttpGet(url)
  end)
  if ok and type(res) == "string" and #res > 0 then
    return res
  end
  return nil
end

-- public servers of this game that still have room, without the one we are in
local function fetchServers()
  local url = "https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/Public?sortOrder=Asc&limit=100&excludeFullGames=true"
  local body = httpGet(url)
  if not body then return nil end
  local ok, data = pcall(function()
    return HttpService:JSONDecode(body)
  end)
  if not ok or type(data) ~= "table" or type(data.data) ~= "table" then return nil end
  local list = {}
  for _, sv in ipairs(data.data) do
    if type(sv) == "table" and sv.id and sv.id ~= game.JobId
      and type(sv.playing) == "number" and type(sv.maxPlayers) == "number" and sv.playing < sv.maxPlayers then
      table.insert(list, sv)
    end
  end
  return list
end

local hopping = false
local function hopTo(mode)
  if hopping then
    notify("Server", "Already searching for a server...", 2)
    return
  end
  hopping = true
  task.delay(8, function() hopping = false end) -- a full or failed teleport must not lock the buttons
  task.spawn(function()
    local list = fetchServers()
    if not list then
      hopping = false
      notify("Server", "Could not load the server list. Try again in a few seconds.", 4)
      return
    end
    if #list == 0 then
      hopping = false
      notify("Server", "No other servers found.", 3)
      return
    end
    local pick
    if mode == "fewest" then
      for _, sv in ipairs(list) do
        if not pick or sv.playing < pick.playing then pick = sv end
      end
    else
      pick = list[math.random(1, #list)]
    end
    notify("Server", string.format("Joining a server with %d/%d players...", pick.playing, pick.maxPlayers), 3)
    local ok = pcall(function()
      TeleportService:TeleportToPlaceInstance(game.PlaceId, pick.id, Player)
    end)
    if not ok then
      hopping = false
      notify("Server", "Teleport failed. Try again.", 3)
    end
  end)
end

----------------------------------------------------------------------
-- Session: Auto Execute / Auto Minimize (kept in a file so it survives a new server)
----------------------------------------------------------------------
local SESSION_DIR, SESSION_FILE = "Levian Hub", "Levian Hub/memesea_session.json"
local canFS = type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function"
local queueTeleport = queue_on_teleport or (syn and syn.queue_on_teleport) or (fluxus and fluxus.queue_on_teleport)
local session = { AutoExecute = false, AutoMinimize = false }
local autoExecQueued = false
local AUTOEXEC_SOURCE = 'local ok, src = pcall(game.HttpGet, game, "'
  .. SCRIPT_URL
  .. '") local fn = ok and type(src) == "string" and loadstring(src) if fn then fn() else warn("[LevianHub] Auto Execute: failed to load MemeSea.lua") end'

local function saveSession()
  if not canFS then return end
  pcall(function()
    if type(makefolder) == "function" and type(isfolder) == "function" and not isfolder(SESSION_DIR) then
      makefolder(SESSION_DIR)
    end
    writefile(SESSION_FILE, HttpService:JSONEncode(session))
  end)
end

if canFS then
  pcall(function()
    if isfile(SESSION_FILE) then
      local saved = HttpService:JSONDecode(readfile(SESSION_FILE))
      session.AutoExecute = saved.AutoExecute == true
      session.AutoMinimize = saved.AutoMinimize == true
    end
  end)
end

local teleportConn = Player.OnTeleport:Connect(function(state)
  if not current() or autoExecQueued or not session.AutoExecute then return end
  if state == Enum.TeleportState.Started or state == Enum.TeleportState.InProgress then
    if type(queueTeleport) == "function" then
      autoExecQueued = pcall(queueTeleport, AUTOEXEC_SOURCE)
    end
  end
end)

_env.LevianMemeSea_Cleanup = function()
  pcall(function() teleportConn:Disconnect() end)
  pcall(function() Main.Destroy() end)
end

----------------------------------------------------------------------
-- Tab 1: About Us
----------------------------------------------------------------------
local AboutPage = Main.CreatePage({ Title = "About Us" })

local sAbout = AboutPage.CreateSection("Levian Hub")
sAbout.CreateButton({ Title = "Copy Discord Link" }, copyDiscord)

local sServer = AboutPage.CreateSection("Server")
sServer.CreateButton({ Title = "Hop Server" }, function()
  hopTo("random")
end)
sServer.CreateButton({ Title = "Fewest Server" }, function()
  hopTo("fewest")
end)

----------------------------------------------------------------------
-- Tab 2: Farm Settings
----------------------------------------------------------------------
local TOOL_NAMES = { Melee = "Fight" } -- shown name -> the game's tool name (matched against the Tool tooltip)
local SettingsPage = Main.CreatePage({ Title = "Farm Settings" })

local sTool = SettingsPage.CreateSection("Farm Configuration")
sTool.CreateDropdown({ Title = "Farm Tool", List = Loaded.WeaponsList, Default = "Melee" }, function(value)
  Settings.ToolFarm = TOOL_NAMES[value] or value -- "Melee" is the game's "Fight" tool
  notify("Farm Tool Changed", "Now using: " .. tostring(value), 2)
end)

local sStats = SettingsPage.CreateSection("Auto Stats Upgrade")
sStats.CreateDropdown({ Title = "Select Stats to Upgrade", List = StatsList, Multi = true }, function(selected)
  SelectedStats = {}
  for stat, on in pairs(selected) do
    if on and StatsName[stat] then
      SelectedStats[stat] = true
    end
  end
end)
sStats.CreateToggle({ Title = "Auto Stats", Desc = "Automatically upgrade the selected stats" }, function(state)
  _env.AutoStats = state
  if state then
    notify("Auto Stats ON", "Upgrading selected stats automatically")
  end
end)

local sCombat = SettingsPage.CreateSection("Combat Settings")
sCombat.CreateToggle({ Title = "Bring Mobs", Desc = "Teleport mobs to you for easier farming", Default = Settings.BringMobs }, function(state)
  Settings.BringMobs = state
  notify(state and "Bring Mobs ON" or "Bring Mobs OFF", state and "Teleporting mobs to you" or "Disabled mob bringing", 2)
end)
sCombat.CreateToggle({ Title = "Auto Haki", Desc = "Auto enable Aura ability when available", Default = Settings.AutoHaki }, function(state)
  Settings.AutoHaki = state
end)
sCombat.CreateToggle({ Title = "Auto Attack", Desc = "Auto click to attack enemies", Default = Settings.AutoClick }, function(state)
  Settings.AutoClick = state
end)

local sDistance = SettingsPage.CreateSection("Distance Settings")
sDistance.CreateSlider({ Title = "Farm Distance", Min = 5, Max = 15, Default = Settings.FarmDistance }, function(value)
  Settings.FarmDistance = value
  Settings.FarmCFrame = CFrame_new(0, value, 0) * CFrame_Angles(math.rad(-90), 0, 0)
end)

----------------------------------------------------------------------
-- Tab 3: Auto Farm
----------------------------------------------------------------------
local FarmPage = Main.CreatePage({ Title = "Auto Farm" })

local sFarm = FarmPage.CreateSection("Auto Farm Options")

sFarm.CreateToggle({ Title = "Auto Farm Level", Desc = "Farm best quest for your level (auto quest + kill)" }, function(state)
  _env["Level Farm"] = state
  notify(state and "Level Farm ON" or "Level Farm OFF", state and "Auto farming levels" or "Stopped level farming")
end)

sFarm.CreateToggle({ Title = "Auto Farm Nearest", Desc = "Farm closest enemy without quests" }, function(state)
  _env["Nearest Farm"] = state
  notify(state and "Nearest Farm ON" or "Nearest Farm OFF", state and "Farming nearest enemies" or "Stopped farming")
end)

local sEnemy = FarmPage.CreateSection("Enemy Select Farm")

sEnemy.CreateDropdown({ Title = "Select Enemy", List = Loaded.EnemeiesList, Default = Loaded.EnemeiesList[1], Search = true }, function(value)
  _env.SelecetedEnemie = value
  notify("Enemy Selected", "Selected: " .. tostring(value), 2)
end)

sEnemy.CreateToggle({ Title = "Auto Farm Selected Enemy", Desc = "Farm the selected enemy" }, function(state)
  _env["FS Enemie"] = state
  notify(state and "Enemy Farm ON" or "Enemy Farm OFF", state and ("Farming: " .. tostring(_env.SelecetedEnemie or "None")) or "Stopped farming")
end)

sEnemy.CreateToggle({ Title = "Take Quest (Selected Enemy)", Desc = "Auto take quest for selected enemy", Default = true }, function(state)
  _env["FS Take Quest"] = state
end)

----------------------------------------------------------------------
-- Tab 4: Farm Other (Auto Meme Beast, Auto Raid)
----------------------------------------------------------------------
do
  local OtherPage = Main.CreatePage({ Title = "Farm Other" })

  local sBoss = OtherPage.CreateSection("Meme Beast")
  sBoss.CreateToggle({ Title = "Auto Meme Beast", Desc = "Attack Meme Beast as soon as it spawns" }, function(state)
    _env["Meme Beast"] = state
    FarmOther.reset("Meme Beast")
    notify(state and "Auto Meme Beast ON" or "Auto Meme Beast OFF", state and "Waiting for Meme Beast to spawn" or "Stopped")
  end)

  local sRaid = OtherPage.CreateSection("Raid")
  sRaid.CreateToggle({ Title = "Auto Raid", Desc = "Wait in the raid join area, start the raid in the arena and fight the enemies there" }, function(state)
    _env["Auto Raid"] = state
    FarmOther.reset("Raid")
    notify(state and "Auto Raid ON" or "Auto Raid OFF", state and "Starting the raid" or "Stopped")
  end)

  -- the farm loop reports here (the loop starts before the UI exists)
  FarmOther.onStatus = function(kind, text, important)
    if important then notify(kind, text, 5) end
  end
end

----------------------------------------------------------------------
-- Tab 5: Shop (one group with Redeem Codes, Race and the NPC actions, then the Gacha group)
-- Only calls that were recorded by MemeSeaScan's Remote Spy in the real game are used here:
--   OtherEvent.MainEvents.Code:InvokeServer("<code>")
--   OtherEvent.MainEvents.Modules:FireServer("Random_Power", {Type, NPCName, GachaType})
--   OtherEvent.MainEvents.Modules:FireServer("<PromptName>", "<NpcName>")   (Reroll_Race, Weapon_Seller, Ability_Teacher, ...)
----------------------------------------------------------------------
local ShopPage = Main.CreatePage({ Title = "Shop" })

local function fmtNum(n)
  local s = tostring(math.floor(tonumber(n) or 0))
  local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
  return (out:gsub("^,", ""))
end

-- InvokeServer that cannot hang this thread forever
local function invokeTimeout(remote, timeout, ...)
  local args = table.pack(...)
  local done, ok, res = false, false, nil
  task.spawn(function()
    ok, res = pcall(function()
      return remote:InvokeServer(table.unpack(args, 1, args.n))
    end)
    done = true
  end)
  for _ = 1, math.max(1, math.floor(timeout / 0.1)) do
    if done then break end
    _wait(0.1)
  end
  if not done then return false, "timeout" end
  return ok, res
end

-- codes that were active when the game was scanned; used only if the live CodeList cannot be read
local FALLBACK_CODES = {
  "100KActive", "100KFavorites", "100KLikes", "100MVisits", "10KLikes",
  "10kMembers", "70KActive", "FloppaNeverDies", "SadNoob", "Update4",
}

local function getActiveCodes()
  local list, readOk = {}, false
  pcall(function()
    local data = require(Modules:WaitForChild("CodeList", 3))
    if type(data) == "table" then
      readOk = true
      for name, info in pairs(data) do
        if type(name) == "string" and type(info) == "table" and info.Status == true then
          table.insert(list, name)
        end
      end
    end
  end)
  if not readOk then
    for _, name in ipairs(FALLBACK_CODES) do table.insert(list, name) end
  end
  table.sort(list)
  return list
end

local sShop = ShopPage.CreateSection("Shop") -- Redeem Codes, Race and the NPC actions; the Gacha group comes below it
local redeeming = false
sShop.CreateButton({ Title = "Redeem All Active Codes" }, function()
  if redeeming then
    notify("Redeem Codes", "Already running...", 2)
    return
  end
  local remote = OtherEvent.MainEvents:FindFirstChild("Code")
  if not remote then
    notify("Redeem Codes", "Code remote was not found.", 3)
    return
  end
  redeeming = true
  task.spawn(function()
    local codes = getActiveCodes()
    if #codes == 0 then
      redeeming = false
      notify("Redeem Codes", "There are no active codes right now.", 4)
      return
    end
    local counts, order = {}, {}
    for _, code in ipairs(codes) do
      if not current() then return end
      local ok, res = invokeTimeout(remote, 5, code)
      local text
      if not ok then
        text = res == "timeout" and "(timeout)" or "(error)"
      elseif res == nil then
        text = "(no reply)"
      elseif type(res) == "string" or type(res) == "number" or type(res) == "boolean" then
        text = tostring(res):sub(1, 30)
      else
        text = "(" .. typeof(res) .. ")"
      end
      print(string.format("[LevianHub] Code %s -> %s", code, text))
      if not counts[text] then
        counts[text] = 0
        table.insert(order, text)
      end
      counts[text] = counts[text] + 1
      _wait(0.7)
    end
    redeeming = false
    if not current() then return end
    local parts = {}
    for _, text in ipairs(order) do
      table.insert(parts, string.format("%s x%d", text, counts[text]))
    end
    local summary = string.format("Tried %d codes. Replies: %s", #codes, table.concat(parts, ", "))
    notify("Redeem Codes", summary, 6)
  end)
end)

-- Shared by every NPC action below (gacha, race reroll, NPC actions): go next to the NPC, act, report, go back.
-- Position of an NPC = the part that holds its prompt (where the game expects you to stand).
local function modelSpot(model)
  local pos
  pcall(function()
    for _, d in ipairs(model:GetDescendants()) do
      if d:IsA("ProximityPrompt") then
        local holder = d.Parent
        if holder and holder:IsA("BasePart") then
          pos = holder.Position
        elseif holder and holder:IsA("Attachment") then
          pos = holder.WorldPosition
        end
        if pos then return end
      end
    end
    local cf = model:GetPivot()
    if cf then pos = cf.Position end
  end)
  return pos
end
local function npcPosition(folderName, modelName, inWorkspace)
  local pos
  pcall(function()
    local folder = (inWorkspace and workspace or NPCs):FindFirstChild(folderName)
    local model = folder and folder:FindFirstChild(modelName)
    if model then pos = modelSpot(model) end
  end)
  return pos
end

-- Values that change all the time on their own: never reported as the result of a shop action.
local SKIP_VALUES = { PlayTime = true, Kill_List = true, HitDamage = true }
local ITEM_FOLDERS = { "Weapon", "Accessory", "Power", "ItemStorage", "AuraColor", "FightingStyle" }
local MAX_CHANGES = 5
local NOTHING_CHANGED = "Nothing changed. The server may have refused it (not enough funds, cooldown, or already done)."

local function readValue(inst)
  local ok, v = pcall(function() return inst.Value end)
  if ok and (type(v) == "number" or type(v) == "string" or type(v) == "boolean") then return v end
  return nil
end

-- Everything a shop action could change: the PlayerData values, the Ability flags and the items you own.
local function snapshot()
  local snap = { vals = {}, abil = {}, items = {} }
  pcall(function()
    for _, c in ipairs(PlayerData:GetChildren()) do
      if not SKIP_VALUES[c.Name] and not string.find(c.Name, "Exp$") then
        local v = readValue(c)
        if v ~= nil then snap.vals[c.Name] = v end
      end
    end
  end)
  pcall(function()
    local ab = Player:FindFirstChild("Ability")
    if ab then
      for _, c in ipairs(ab:GetChildren()) do
        local v = readValue(c)
        if v ~= nil then snap.abil[c.Name] = v end
      end
    end
  end)
  pcall(function()
    local items = Player:FindFirstChild("Items")
    if items then
      for _, fname in ipairs(ITEM_FOLDERS) do
        local f = items:FindFirstChild(fname)
        if f then
          local set = {}
          for _, c in ipairs(f:GetChildren()) do set[c.Name] = true end
          snap.items[fname] = set
        end
      end
    end
  end)
  return snap
end

local function spentOf(before, after, key)
  local b, a = before.vals[key], after.vals[key]
  if type(b) == "number" and type(a) == "number" then
    return b - a
  end
  return 0
end

-- sign = 1 lists what went down ("Spent"), sign = -1 what went up ("Gained")
local function moneyText(before, after, word, sign)
  local parts = {}
  local g, m = sign * spentOf(before, after, "Gem"), sign * spentOf(before, after, "Money")
  if g > 0 then table.insert(parts, fmtNum(g) .. " Gem") end
  if m > 0 then table.insert(parts, fmtNum(m) .. " Money") end
  if #parts == 0 then return nil end
  return word .. " " .. table.concat(parts, " and ")
end

local function sortedKeys(t)
  local keys = {}
  for name in pairs(t) do table.insert(keys, name) end
  table.sort(keys)
  return keys
end

local function nameList(names)
  table.sort(names)
  if #names <= 3 then return table.concat(names, ", ") end
  return string.format("%s, %s, %s (+%d more)", names[1], names[2], names[3], #names - 3)
end

-- Short English summary of what changed between two snapshots, or nil when nothing did.
local function describeChanges(before, after)
  local out = {}
  local bv, av = before.vals, after.vals
  if bv.Race ~= nil and av.Race ~= nil and bv.Race ~= av.Race then
    table.insert(out, string.format("Changed %s -> %s", tostring(bv.Race), tostring(av.Race)))
  end
  local spent = moneyText(before, after, "Spent", 1)
  if spent then table.insert(out, spent) end
  local gained = moneyText(before, after, "Gained", -1)
  if gained then table.insert(out, gained) end
  for _, name in ipairs(sortedKeys(av)) do
    if name ~= "Race" and name ~= "Money" and name ~= "Gem" and bv[name] ~= nil and bv[name] ~= av[name] then
      table.insert(out, string.format("%s: %s -> %s", name, tostring(bv[name]), tostring(av[name])))
    end
  end
  for _, name in ipairs(sortedKeys(after.abil)) do
    local was = before.abil[name]
    if was ~= nil and was ~= after.abil[name] then
      table.insert(out, string.format("Ability %s: %s -> %s", name, tostring(was), tostring(after.abil[name])))
    end
  end
  for _, fname in ipairs(ITEM_FOLDERS) do
    local bset, aset = before.items[fname], after.items[fname]
    if bset and aset then
      local got, lost = {}, {}
      for name in pairs(aset) do if not bset[name] then table.insert(got, name) end end
      for name in pairs(bset) do if not aset[name] then table.insert(lost, name) end end
      if #got > 0 then table.insert(out, string.format("Got %s: %s", fname, nameList(got))) end
      if #lost > 0 then table.insert(out, string.format("Lost %s: %s", fname, nameList(lost))) end
    end
  end
  if #out == 0 then return nil end
  if #out > MAX_CHANGES then
    local extra = #out - MAX_CHANGES
    out = { table.unpack(out, 1, MAX_CHANGES) }
    table.insert(out, string.format("+%d more", extra))
  end
  return table.concat(out, ". ")
end

local function farmIsOn()
  return _env["Level Farm"] or _env["FS Enemie"] or _env["Nearest Farm"] or _env["Meme Beast"] or _env["Auto Raid"]
end
local function playerRoot()
  local c = Player.Character
  local r = c and c:FindFirstChild("HumanoidRootPart")
  if r and IsAlive(c) then return r end
  return nil
end

local shopBusy = false

-- o: tag, npcName, pos() -> Vector3, remote, fire(), settle, failText, resultTitle,
--    report(fired, before, after) -> text, resultLine(text) -> text
local function runAtNpc(o)
  if shopBusy then
    notify(o.tag, "Another shop action is still running...", 2)
    return
  end
  local Char = Player.Character
  local root = Char and Char:FindFirstChild("HumanoidRootPart")
  if not o.remote or not root or not IsAlive(Char) then
    notify(o.tag, "Character or remote is not ready.", 3)
    return
  end
  shopBusy = true
  task.spawn(function()
    local backCFrame = root.CFrame
    farmPaused = true
    _wait(0.3) -- let the farm loop finish its current step before moving the character
    if not current() then return end -- the script was run again meanwhile: this old run must not touch anything
    local moved = pcall(function()
      local target = o.pos() + Vector3.new(0, 1, 2)
      local dist = math.floor((root.CFrame.p - target).Magnitude)
      local msg = string.format("Teleporting to %s (%d studs away)...", o.npcName, dist)
      print("[LevianHub] " .. o.tag .. ": " .. msg)
      notify(o.tag, msg, 3)
      root.CFrame = CFrame_new(target)
      _wait(0.5)
      if not current() then return end
      local before = snapshot()
      local fired = select(1, pcall(o.fire))
      _wait(o.settle)
      local after = snapshot()
      local text = o.report(fired, before, after)
      if current() then
        local line = o.resultLine(text)
        print("[LevianHub] " .. o.tag .. ": " .. line)
        notify(o.resultTitle, text, 4)
      end
    end)
    if current() and not moved then
      notify(o.tag, o.failText, 3)
    end
    if current() then
      pcall(function()
        local c = Player.Character
        local r = c and c:FindFirstChild("HumanoidRootPart")
        if r and IsAlive(c) then
          r.CFrame = backCFrame
          print("[LevianHub] " .. o.tag .. ": back at your previous position.")
        end
      end)
    end
    farmPaused = false
    shopBusy = false
  end)
end

-- One recorded NPC call: go next to the NPC, fire Modules:FireServer(<prompt name>, <npc name>), report what changed, go back.
-- o: tag, call, folder, npc, inWorkspace (the folder is in workspace, not in workspace.NPCs), fallback,
--    failText, notSentText, resultTitle, named
local function runNpcCall(o)
  runAtNpc({
    tag = o.tag,
    npcName = o.npc,
    remote = OtherEvent.MainEvents:FindFirstChild("Modules"),
    pos = function() return npcPosition(o.folder, o.npc, o.inWorkspace) or o.fallback end,
    fire = function()
      OtherEvent.MainEvents.Modules:FireServer(o.call, o.npc)
    end,
    settle = 3,
    failText = o.failText,
    resultTitle = o.resultTitle,
    report = function(fired, before, after)
      if not fired then return o.notSentText end
      return describeChanges(before, after) or NOTHING_CHANGED
    end,
    resultLine = function(text)
      if o.named then return o.npc .. " - " .. text end
      return text
    end,
  })
end

-- Race reroll (Watermelon Man): ("Reroll_Race", "Watermelon Man"). Confirmed working in the game (spends Gem, may change the race).
sShop.CreateButton({ Title = "Reroll Race (Watermelon Man)" }, function()
  runNpcCall({
    tag = "Race",
    call = "Reroll_Race",
    folder = "Misc_Npc",
    npc = "Watermelon Man",
    fallback = Vector3.new(334, -38, -597),
    failText = "The reroll failed (the character may have died).",
    notSentText = "The reroll could not be sent.",
    resultTitle = "Reroll Race",
  })
end)

-- The other NPC prompts, all of the form ("<PromptName>", "<NpcName>"). The spy recorded every one of them
-- except the Doge and Cheems weapon sellers, which use the same prompt name as Hanger, so the same call form.
-- Baller is the secret spot in workspace.Secret; the spy recorded ("FightingStyle_Teacher", "Baller") there.
-- What each one does is not known for sure, so every press reports what really changed.
local NPC_ACTIONS = {
  { title = "Weapon Seller (Hanger)",            call = "Weapon_Seller",         folder = "Shop_Npc",           npc = "Hanger",           fallback = Vector3.new(209, 3, -1268) },
  { title = "Weapon Seller (Doge)",              call = "Weapon_Seller",         folder = "Shop_Npc",           npc = "Doge",             fallback = Vector3.new(383, -38, -855) },
  { title = "Weapon Seller (Cheems)",            call = "Weapon_Seller",         folder = "Shop_Npc",           npc = "Cheems",           fallback = Vector3.new(114, -5, -1575) },
  { title = "Ability Teacher (Nugget Man)",      call = "Ability_Teacher",       folder = "AbilityTrainer_Npc", npc = "Nugget Man",       fallback = Vector3.new(977, 44, -549) },
  { title = "Fighting Style Teacher (Maxwell)",  call = "FightingStyle_Teacher", folder = "FightingStyle_Npc",  npc = "Maxwell",          fallback = Vector3.new(56, 0, -612) },
  { title = "Fighting Style Teacher (Baller)",   call = "FightingStyle_Teacher", folder = "Secret",             npc = "Baller",           inWorkspace = true, fallback = Vector3.new(1684, -78, -4728) },
  { title = "Upgrade Quest (Popcat)",            call = "Upgrade_Quest",         folder = "Misc_Npc",           npc = "Popcat",           fallback = Vector3.new(417, -5, -1153) },
  { title = "Change Team (Floppa Recruiter)",    call = "Change_Team",           folder = "Misc_Npc",           npc = "Floppa Recruiter", fallback = Vector3.new(653, -4, -1088) },
  { title = "Change Team (Cheems Recruiter)",    call = "Change_Team",           folder = "Misc_Npc",           npc = "Cheems Recruiter", fallback = Vector3.new(989, -38, -1580) },
}
for _, cfg in ipairs(NPC_ACTIONS) do
  sShop.CreateButton({ Title = cfg.title }, function()
    runNpcCall({
      tag = "NPC",
      call = cfg.call,
      folder = cfg.folder,
      npc = cfg.npc,
      inWorkspace = cfg.inWorkspace,
      fallback = cfg.fallback,
      failText = "The action failed (the character may have died).",
      notSentText = "The request could not be sent.",
      resultTitle = cfg.npc,
      named = true,
    })
  end)
end

-- Gacha. Floppa Gacha is paid with Money and Doge Gacha with Gem (the two combinations seen in the spy log).
local GACHA = {
  ["Floppa Gacha"] = { Currency = "Money", Fallback = Vector3.new(186, -39, -717) },
  ["Doge Gacha"]   = { Currency = "Gem",   Fallback = Vector3.new(157, -39, -717) },
}
local ROLL_LIST = { "x1 (Once)", "x3 (Triple)", "x10 (Decuple)" }
local ROLL_TYPE = { ["x1 (Once)"] = "Once", ["x3 (Triple)"] = "Triple", ["x10 (Decuple)"] = "Decuple" }
local rollChoice = ROLL_LIST[1]

local sGacha = ShopPage.CreateSection("Gacha")
sGacha.CreateDropdown({ Title = "Roll Amount", List = ROLL_LIST, Default = rollChoice }, function(value)
  if ROLL_TYPE[value] then rollChoice = value end
end)

local function rollGacha(npcName)
  local cfg = GACHA[npcName]
  local rollType = ROLL_TYPE[rollChoice]
  runAtNpc({
    tag = "Gacha",
    npcName = npcName,
    remote = OtherEvent.MainEvents:FindFirstChild("Modules"),
    pos = function() return npcPosition("Shop_Npc", npcName) or cfg.Fallback end,
    fire = function()
      OtherEvent.MainEvents.Modules:FireServer("Random_Power", { Type = rollType, NPCName = npcName, GachaType = cfg.Currency })
    end,
    settle = 1.5,
    failText = "The roll failed (the character may have died).",
    resultTitle = npcName .. " " .. rollType,
    report = function(fired, before, after)
      if not fired then return "The roll could not be sent." end
      local spent = spentOf(before, after, cfg.Currency)
      if spent > 0 then
        return string.format("Spent %s %s", fmtNum(spent), cfg.Currency)
      end
      return "No " .. cfg.Currency .. " was spent. Not enough funds, or the roll was rejected."
    end,
    resultLine = function(text) return string.format("%s %s - %s", npcName, rollType, text) end,
  })
end

sGacha.CreateButton({ Title = "Roll Floppa Gacha (Money)" }, function()
  rollGacha("Floppa Gacha")
end)
sGacha.CreateButton({ Title = "Roll Doge Gacha (Gem)" }, function()
  rollGacha("Doge Gacha")
end)

-- Teleport to any NPC (quest givers are skipped) or to a spot in workspace.Secret (Baller, Rickroll, Beast):
-- stand next to it, then use its prompt by hand.
local NPC_ORDER = { Shop_Npc = 1, Misc_Npc = 2, AbilityTrainer_Npc = 3, FightingStyle_Npc = 4 }
local function collectNpcs()
  local list = {}
  for _, folder in ipairs(NPCs:GetChildren()) do
    if folder.ClassName == "Folder" and folder.Name ~= "Quests_Npc" then
      local cat = string.gsub(folder.Name, "_Npc$", "")
      for _, npc in ipairs(folder:GetChildren()) do
        if npc:IsA("Model") then
          table.insert(list, { label = string.format("%s [%s]", npc.Name, cat), folder = folder.Name, name = npc.Name })
        end
      end
    end
  end
  local secret = workspace:FindFirstChild("Secret")
  if secret then
    for _, spot in ipairs(secret:GetChildren()) do
      if spot:IsA("Model") or spot:IsA("BasePart") then
        table.insert(list, { label = string.format("%s [Secret]", spot.Name), folder = "Secret", name = spot.Name, inWorkspace = true })
      end
    end
  end
  table.sort(list, function(a, b)
    local pa, pb = NPC_ORDER[a.folder] or 9, NPC_ORDER[b.folder] or 9
    if pa ~= pb then return pa < pb end
    if a.folder ~= b.folder then return a.folder < b.folder end
    return a.name < b.name
  end)
  return list
end

local NPC_BY_LABEL, NPC_LABELS = {}, {}
for _, info in ipairs(collectNpcs()) do
  NPC_BY_LABEL[info.label] = info
  table.insert(NPC_LABELS, info.label)
end
local hasNpcs = #NPC_LABELS > 0
if not hasNpcs then NPC_LABELS[1] = "(no NPC found)" end
local selectedNpc = NPC_LABELS[1]

----------------------------------------------------------------------
-- Tab 6: Teleport (islands, NPCs)
----------------------------------------------------------------------
local TeleportPage = Main.CreatePage({ Title = "Teleport" })

-- Islands and the level each one opens at (from public guides). The game's quest data has no island names, so an island
-- is reached at the quest giver of its first quest: the lowest normal quest from the island's level up to the next island's.
-- (an island without any quest in that range is left out)
local ISLANDS = {
  { "Floppa Island", 1 }, { "Snow Island", 300 }, { "Gorilla Island", 600 }, { "Sand Island", 750 },
  { "Pumpkin Island", 950 }, { "Moai Island", 1250 }, { "Sus Island", 1500 }, { "MrBeast Island", 2100 },
}
local ISLAND_POS, ISLAND_LABELS = {}, {}
for i, isl in ipairs(ISLANDS) do
  local upTo = ISLANDS[i + 1] and ISLANDS[i + 1][2] or _huge
  local best
  for _, q in ipairs(Loaded.Quests) do
    if not q.RaidBoss and not q.SpecialQuest and q.Level >= isl[2] and q.Level < upTo and (not best or q.Level < best.Level) then
      best = q
    end
  end
  if best then
    ISLAND_POS[isl[1]] = best.QuestPos.p
    table.insert(ISLAND_LABELS, isl[1])
  end
end

-- Places without a quest. The game's data has no position for them, so the spot is looked up by name when the button is
-- pressed: the spawn of the enemy of a quest that mentions "Evil Noob", then an NPC or part of that name anywhere in the workspace.
local EXTRA_PLACES = {
  { name = "Forgotten Island", finds = { "Aura Master", "Forgotten Island", "ForgottenIsland" } },
  { name = "PvP Arena", finds = { "PvP Buff Expert", "PvP Arena", "PvP_Arena", "PVP Arena", "PVP_Arena", "PvPArena" } },
  { name = "Noob Arena", quest = "evil noob", finds = { "Evil Noob", "Noob Arena", "NoobArena" } },
}
local EXTRA_BY_NAME = {}
for _, place in ipairs(EXTRA_PLACES) do
  EXTRA_BY_NAME[place.name] = place
  table.insert(ISLAND_LABELS, place.name)
end
local function extraPosition(place)
  local pos
  pcall(function()
    if place.quest then
      for _, q in ipairs(Loaded.Quests) do
        if string.find(string.lower(q.Enemy), place.quest, 1, true) then
          pos = q.EnemyPos.p
          return
        end
      end
    end
    for _, n in ipairs(place.finds) do
      local inst = workspace:FindFirstChild(n, true)
      if inst then
        if inst:IsA("BasePart") then
          pos = inst.Position
        else
          pos = modelSpot(inst)
        end
        if pos then return end
      end
    end
  end)
  return pos
end
local selectedIsland = ISLAND_LABELS[1]

local sIsland = TeleportPage.CreateSection("Teleport to Island")
sIsland.CreateDropdown({ Title = "Island", List = ISLAND_LABELS, Default = ISLAND_LABELS[1] }, function(value)
  selectedIsland = value
end)
sIsland.CreateButton({ Title = "Teleport To Island" }, function()
  local pos = ISLAND_POS[selectedIsland]
  local extra = EXTRA_BY_NAME[selectedIsland]
  if not pos and not extra then
    notify("Teleport", "Pick an island first.", 3)
    return
  end
  if farmIsOn() then
    notify("Teleport", "Turn off the farm switches first, or they will move you away.", 4)
    return
  end
  if shopBusy then
    notify("Teleport", "Another shop action is still running...", 2)
    return
  end
  local root = playerRoot()
  if not root then
    notify("Teleport", "Your character is not ready.", 3)
    return
  end
  if extra then
    pos = extraPosition(extra)
    if not pos then
      notify("Teleport", selectedIsland .. " was not found in the game.", 3)
      return
    end
  end
  local target = pos + Vector3.new(0, 3, 0)
  local dist
  local ok = pcall(function()
    dist = math.floor((root.CFrame.p - target).Magnitude)
    root.CFrame = CFrame_new(target)
  end)
  if not ok then
    notify("Teleport", "Teleport failed. Try again.", 3)
    return
  end
  local msg = string.format("Teleported to %s (%d studs away).", selectedIsland, dist)
  print("[LevianHub] " .. msg)
  notify("Teleport", msg, 3)
end)

local sTele = TeleportPage.CreateSection("Teleport to NPC")
sTele.CreateDropdown({ Title = "NPC", List = NPC_LABELS, Default = NPC_LABELS[1], Search = true }, function(value)
  selectedNpc = value
end)
sTele.CreateButton({ Title = "Teleport To NPC" }, function()
  if not hasNpcs then
    notify("Teleport", "No NPCs were found in this game.", 3)
    return
  end
  local info = NPC_BY_LABEL[selectedNpc]
  if not info then
    notify("Teleport", "Pick an NPC first.", 3)
    return
  end
  if farmIsOn() then
    notify("Teleport", "Turn off the farm switches first, or they will move you away.", 4)
    return
  end
  if shopBusy then
    notify("Teleport", "Another shop action is still running...", 2)
    return
  end
  local root = playerRoot()
  if not root then
    notify("Teleport", "Your character is not ready.", 3)
    return
  end
  local pos = npcPosition(info.folder, info.name, info.inWorkspace)
  if not pos then
    notify("Teleport", info.name .. " was not found in the game.", 3)
    return
  end
  local target = pos + Vector3.new(0, 1, 2)
  local dist
  local ok = pcall(function()
    dist = math.floor((root.CFrame.p - target).Magnitude)
    root.CFrame = CFrame_new(target)
  end)
  if not ok then
    notify("Teleport", "Teleport failed. Try again.", 3)
    return
  end
  local msg = string.format("Teleported to %s (%d studs away).", info.name, dist)
  print("[LevianHub] " .. msg)
  notify("Teleport", msg, 3)
end)

----------------------------------------------------------------------
-- Tab 7: Settings
----------------------------------------------------------------------
local ScriptPage = Main.CreatePage({ Title = "Settings" })

local sSession = ScriptPage.CreateSection("Script Session")
sSession.CreateToggle({ Title = "Auto Execute", Desc = "Run the script again after teleporting to another server", Default = session.AutoExecute }, function(v)
  session.AutoExecute = v
  saveSession()
  if v and type(queueTeleport) ~= "function" then
    notify("Auto Execute", "This executor does not support queue_on_teleport.", 4)
  end
end)
sSession.CreateToggle({ Title = "Auto Minimize", Desc = "Hide the menu when the script loads", Default = session.AutoMinimize }, function(v)
  session.AutoMinimize = v
  saveSession()
end)

ready = true
notify("Levian Hub", "Meme Sea Auto Farm ready!", 4)

print("[LevianHub] Meme Sea loaded.")

if session.AutoMinimize then
  task.delay(1, function()
    if current() then
      pcall(function() Main.SetVisible(false) end)
    end
  end)
end
