local globalEnv = (type(getgenv) == "function" and getgenv()) or _G
    if type(globalEnv.zerohub_cleanup) == "function" then
        pcall(globalEnv.zerohub_cleanup)
    end

    local Players = game:GetService("Players")
    local RunService = game:GetService("RunService")
    local UserInputService = game:GetService("UserInputService")
    local Workspace = game:GetService("Workspace")
    local Lighting = game:GetService("Lighting")
    local HttpService = game:GetService("HttpService")
    local CoreGui = game:GetService("CoreGui")
    local SoundService = game:GetService("SoundService")
    local TeleportService = game:GetService("TeleportService")
    local VirtualInputManager = pcall(function() return game:GetService("VirtualInputManager") end) and game:GetService("VirtualInputManager") or nil

    local LocalPlayer = Players.LocalPlayer
    if not LocalPlayer then
        Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
        LocalPlayer = Players.LocalPlayer
    end

    -- slot
    local IsMobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

    local zerohub = {
        Version = "1.0.0",
        Title = "Levian Hub",
        ConfigFolder = "Levian Hub/voxelwars_configs",
        Connections = {},
        LastPhase = "BOOT",
        FrameCount = 0,
        Toggles = {
            TeamCheck = true,
            ESPTeamCheck = true,
            WallCheck = true,
            StickyAim = true,
            SmartHitboxFallback = true,
            AimbotAlwaysOn = IsMobile,
            MobileQuickBar = IsMobile,
            WeaponESP = true,
            SmartTeam = true,
        },
        Values = {
            AimbotKey = IsMobile and "Touch / Fire (Mobile)" or "MouseButton2 (Right Click)",
            AimbotMethod = "Camera",
            AimbotPart = "Head",
            AimbotSmoothness = 0,
            AimbotFOV = 160,
            MaxAimDistance = 600,
            PredictionAmount = 0.12,
            TriggerDelay = 0,
            SilentAimPart = "Head",
            SilentHitChance = 100,
            SilentHeadshotChance = 90,
            HitboxSize = 7,
            HitboxTransparency = 0.65,
            CustomFOV = 90,
            ThirdPersonDist = 12,
            VMOffsetX = 0,
            VMOffsetY = 0,
            VMOffsetZ = 0,
            ESPColorName = "Green",
            TimeOfDay = 12,
            SpeedBoost = 1.4,
            JumpBoost = 60,
            FlySpeed = 75,
            SpinSpeed = 40,
            SelectedWrap = "Galaxy",
            SelectedHitSound = "Rust Headshot",
            HitSoundVolume = 1.5,
        },
        Controls = {},
        AimbotKeyEnum = Enum.UserInputType.MouseButton2,
        ESPColor = Color3.fromRGB(0, 255, 170),
        SelectedConfig = "default",
        ConfigNameInput = "default",
    }

    local function logEvent(category, msg, ...)
        local formatted = tostring(msg)
        if select("#", ...) > 0 then
            local ok, res = pcall(string.format, tostring(msg), ...)
            if ok then formatted = res end
        end
        print(string.format("[%s][LevianHub][%s] %s", os.date("%X"), tostring(category), formatted))
    end

    local function safeRun(tag, fn, ...)
        zerohub.LastPhase = tag
        local ok, err = xpcall(fn, function(e)
            return tostring(e) .. "\n" .. debug.traceback("", 2)
        end, ...)
        if not ok then
            warn(string.format("[LevianHub][ERROR][%s] %s", tostring(tag), tostring(err)))
        end
        return ok
    end

    logEvent("BOOT", "Initializing services... PlaceId=%d GameId=%d Mobile=%s", game.PlaceId, game.GameId, tostring(IsMobile))

    local function getCam()
        return Workspace.CurrentCamera
    end

    if type(getoriginalenv) == "function" then
        pcall(function()
            local origEnv = getoriginalenv()
            local curEnv = (type(getfenv) == "function" and getfenv()) or _G
            if type(origEnv) == "table" and type(curEnv) == "table" then
                for k, v in pairs(origEnv) do
                    if curEnv[k] == nil or k == "loadstring" then
                        curEnv[k] = v
                    end
                end
            end
        end)
    end

    local loadstring = (type(getoriginalenv) == "function" and getoriginalenv().loadstring) or loadstring

    local function getSafeGuiParent()
        if type(gethui) == "function" then
            local ok, res = pcall(gethui)
            if ok and typeof(res) == "Instance" then
                return res
            end
        end
        local okCore, testCore = pcall(function()
            local _ = CoreGui.Name
            return CoreGui
        end)
        if okCore and testCore then
            return testCore
        end
        if LocalPlayer then
            local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:WaitForChild("PlayerGui", 5)
            if pg then
                return pg
            end
        end
        return Workspace
    end

    local SafeGuiParent = getSafeGuiParent()

    if SafeGuiParent then
        pcall(function()
            for _, c in ipairs(SafeGuiParent:GetChildren()) do
                if c.Name == "zerohub_Overlay" or c.Name == "ESPContainer" then
                    pcall(function() c:Destroy() end)
                end
            end
        end)
    end

    pcall(function()
        local oldESP = Workspace:FindFirstChild("ESPContainer")
        if oldESP then oldESP:Destroy() end
    end)

    local httpRequest = (type(request) == "function" and request)
        or (type(http_request) == "function" and http_request)
        or (type(syn) == "table" and type(syn.request) == "function" and syn.request)
        or (type(http) == "table" and type(http.request) == "function" and http.request)
        or (type(fluxus) == "table" and type(fluxus.request) == "function" and fluxus.request)

    local function universalHttpGet(url)
        if httpRequest then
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

    local Window
    ----------------------------------------------------------------------
    -- LevianUI
    ----------------------------------------------------------------------
    local LEVIANUI_URL = "https://raw.githubusercontent.com/PanX77/Levian/refs/heads/main/LevianUI.lua" -- ganti jika lokasi library berbeda

    local LevianUI = (function()
        local src = universalHttpGet(LEVIANUI_URL)
        if type(src) ~= "string" or #src == 0 then
            error("Failed to download LevianUI from " .. LEVIANUI_URL, 0)
        end
        return loadstring(src)()
    end)()

    local Window = LevianUI.CreateMain({
        Title = "Levian Hub",
        Desc = " | VoxelWars",
    })

    local function notify(title, content, duration)
        pcall(function()
            Window.CreateNoti({
                Title = title or "Levian Hub",
                Desc = content or "",
                ShowTime = duration or 3,
            })
        end)
    end

    local OverlayGui = Instance.new("ScreenGui")
    OverlayGui.Name = "zerohub_Overlay"
    OverlayGui.IgnoreGuiInset = true
    OverlayGui.ResetOnSpawn = false
    OverlayGui.DisplayOrder = 999
    OverlayGui.Parent = SafeGuiParent

    local ESPHolder = Instance.new("Folder")
    ESPHolder.Name = "ESPContainer"
    ESPHolder.Parent = Workspace

    local BoxHolder = Instance.new("Folder")
    BoxHolder.Name = "BoxContainer"
    BoxHolder.Parent = OverlayGui

    local FOVFrame = Instance.new("Frame")
    FOVFrame.Name = "FOVRing"
    FOVFrame.BackgroundTransparency = 1
    FOVFrame.AnchorPoint = Vector2.new(0.5, 0.5)
    FOVFrame.Position = UDim2.fromScale(0.5, 0.5)
    FOVFrame.Size = UDim2.fromOffset(zerohub.Values.AimbotFOV * 2, zerohub.Values.AimbotFOV * 2)
    FOVFrame.Visible = false
    FOVFrame.Parent = OverlayGui

    local FOVCorner = Instance.new("UICorner")
    FOVCorner.CornerRadius = UDim.new(1, 0)
    FOVCorner.Parent = FOVFrame

    local FOVStroke = Instance.new("UIStroke")
    FOVStroke.Thickness = 1.5
    FOVStroke.Color = Color3.fromRGB(255, 255, 255)
    FOVStroke.Transparency = 0.15
    FOVStroke.Parent = FOVFrame

    local CrosshairHolder = Instance.new("Frame")
    CrosshairHolder.Name = "Crosshair"
    CrosshairHolder.BackgroundTransparency = 1
    CrosshairHolder.AnchorPoint = Vector2.new(0.5, 0.5)
    CrosshairHolder.Position = UDim2.fromScale(0.5, 0.5)
    CrosshairHolder.Size = UDim2.fromOffset(18, 18)
    CrosshairHolder.Visible = false
    CrosshairHolder.Parent = OverlayGui

    local CrossH = Instance.new("Frame")
    CrossH.BorderSizePixel = 0
    CrossH.BackgroundColor3 = Color3.fromRGB(0, 255, 170)
    CrossH.AnchorPoint = Vector2.new(0.5, 0.5)
    CrossH.Position = UDim2.fromScale(0.5, 0.5)
    CrossH.Size = UDim2.fromOffset(14, 2)
    CrossH.Parent = CrosshairHolder

    local CrossV = Instance.new("Frame")
    CrossV.BorderSizePixel = 0
    CrossV.BackgroundColor3 = Color3.fromRGB(0, 255, 170)
    CrossV.AnchorPoint = Vector2.new(0.5, 0.5)
    CrossV.Position = UDim2.fromScale(0.5, 0.5)
    CrossV.Size = UDim2.fromOffset(2, 14)
    CrossV.Parent = CrosshairHolder

    -- Mobile Draggable Floating Quick-Bar
    local MobileBar = Instance.new("Frame")
    MobileBar.Name = "ZH_MobileQuickBar"
    MobileBar.Size = UDim2.fromOffset(268, 38)
    MobileBar.Position = UDim2.new(0.5, -134, 0, 14)
    MobileBar.BackgroundColor3 = Color3.fromRGB(16, 18, 24)
    MobileBar.BackgroundTransparency = 0.12
    MobileBar.BorderSizePixel = 0
    MobileBar.Active = true
    MobileBar.Visible = zerohub.Toggles.MobileQuickBar == true
    MobileBar.Parent = OverlayGui

    local MobileBarCorner = Instance.new("UICorner")
    MobileBarCorner.CornerRadius = UDim.new(0, 10)
    MobileBarCorner.Parent = MobileBar

    local MobileBarStroke = Instance.new("UIStroke")
    MobileBarStroke.Thickness = 1.2
    MobileBarStroke.Color = Color3.fromRGB(255, 204, 0)
    MobileBarStroke.Transparency = 0.35
    MobileBarStroke.Parent = MobileBar

    local MobileBarLayout = Instance.new("UIListLayout")
    MobileBarLayout.FillDirection = Enum.FillDirection.Horizontal
    MobileBarLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
    MobileBarLayout.VerticalAlignment = Enum.VerticalAlignment.Center
    MobileBarLayout.Padding = UDim.new(0, 5)
    MobileBarLayout.Parent = MobileBar

    local MobileButtons = {}
    local function createMobilePill(label, onClick)
        local btn = Instance.new("TextButton")
        btn.Name = "Pill_" .. label
        btn.Size = UDim2.fromOffset(60, 26)
        btn.BackgroundColor3 = Color3.fromRGB(40, 40, 49)
        btn.BorderSizePixel = 0
        btn.Font = Enum.Font.GothamBold
        btn.TextSize = 11
        btn.TextColor3 = Color3.fromRGB(235, 235, 235)
        btn.Text = label
        btn.AutoButtonColor = true
        btn.Parent = MobileBar

        local c = Instance.new("UICorner")
        c.CornerRadius = UDim.new(0, 6)
        c.Parent = btn

        btn.Activated:Connect(function()
            pcall(onClick, btn)
        end)
        MobileButtons[label] = btn
        return btn
    end

    local function refreshMobilePillColors()
        if MobileButtons.Aim then
            MobileButtons.Aim.BackgroundColor3 = zerohub.Toggles.Aimbot and Color3.fromRGB(0, 185, 120) or Color3.fromRGB(32, 36, 46)
        end
        if MobileButtons.Silent then
            MobileButtons.Silent.BackgroundColor3 = zerohub.Toggles.SilentAim and Color3.fromRGB(0, 185, 120) or Color3.fromRGB(32, 36, 46)
        end
        if MobileButtons.ESP then
            local espOn = zerohub.Toggles.Chams or zerohub.Toggles.Box2D
            MobileButtons.ESP.BackgroundColor3 = espOn and Color3.fromRGB(0, 185, 120) or Color3.fromRGB(32, 36, 46)
        end
    end

    do
        local draggingBar = false
        local dragStartPos, barStartPos

        MobileBar.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
                draggingBar = true
                dragStartPos = input.Position
                barStartPos = MobileBar.Position
            end
        end)

        zerohub.Connections.BarDragChanged = UserInputService.InputChanged:Connect(function(input)
            if draggingBar and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseMovement) then
                local delta = input.Position - dragStartPos
                MobileBar.Position = UDim2.new(
                    barStartPos.X.Scale,
                    barStartPos.X.Offset + delta.X,
                    barStartPos.Y.Scale,
                    barStartPos.Y.Offset + delta.Y
                )
            end
        end)

        zerohub.Connections.BarDragEnded = UserInputService.InputEnded:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
                draggingBar = false
            end
        end)
    end

    local function isPointInMobileBar(screenVec2)
        if not MobileBar or not MobileBar.Visible then return false end
        local pos = MobileBar.AbsolutePosition
        local sz = MobileBar.AbsoluteSize
        return screenVec2.X >= pos.X and screenVec2.X <= (pos.X + sz.X)
            and screenVec2.Y >= pos.Y and screenVec2.Y <= (pos.Y + sz.Y)
    end


    local function getChar(player)
        local p = player or LocalPlayer
        local char = p and p.Character
        if char and char.Parent then
            return char
        end
        return nil
    end

    local function getHRP(player)
        local char = getChar(player)
        if not char or not char.Parent then return nil end
        local hrp = char:FindFirstChild("HumanoidRootPart")
            or char:FindFirstChild("UpperTorso")
            or char:FindFirstChild("Torso")
            or char.PrimaryPart
        if hrp and hrp.Parent and hrp:IsA("BasePart") then
            return hrp
        end
        return nil
    end

    local function getHum(player)
        local char = getChar(player)
        if not char or not char.Parent then return nil end
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum and hum.Parent then
            return hum
        end
        return nil
    end

    -- Always-On Hidden Rivals Native Team & Environment Check
    local TEAM_ATTR_KEYS = { "TeamID", "TeamId", "Team", "DuelTeam", "TeamNumber", "SquadID", "SquadId" }

    local function isValidTeamValue(val)
        if type(val) == "string" then
            local lower = val:lower()
            return val ~= "" and lower ~= "none" and lower ~= "ffa" and lower ~= "neutral" and lower ~= "null" and string.byte(val) ~= 0
        elseif type(val) == "number" then
            return val > 0
        end
        return false
    end

    local VW -- diisi oleh modul tim VoxelWars (di bawah)

    -- [NPC-BEGIN]
    --[[ ===== NPC / Bot targets (FpsV2) =====
    NPC = Model berisi Humanoid yang bukan karakter Player. Tiap NPC dibungkus "proxy" (Character = model)
    supaya getChar/getHRP/isAlive/isTeammate, aimbot, ESP, hitbox dan triggerbot bisa memakainya seperti
    Player. Hanya aktif saat toggle "Target NPC / Bot" menyala. ]]
    local NPC = {
        SkipWords = { "viewmodel", "lobby", "shop" }, -- model di dalam folder bernama ini diabaikan
        RefreshInterval = 0.25,
        -- atribut tim yang dibaca untuk bot ("GamemodeTeam" = Red/Blue, dari hasil scan)
        TeamKeys = { "GamemodeTeam", "TeamID", "TeamId", "Team", "DuelTeam", "TeamNumber", "SquadID", "SquadId" },
        Proxies = setmetatable({}, { __mode = "k" }), -- [proxy] = true
        Candidates = {}, -- [Model] = proxy (semua Humanoid non-player yang pernah terlihat)
        Active = {}, -- [Model] = proxy (yang lolos filter saat ini)
        List = {}, -- array dari Active
        Watching = false,
        LastRefresh = 0,
        ScanToken = 0,
        VisualCleanup = nil, -- diisi setelah cleanupPlayerVisuals dibuat
        RestoreHitbox = nil, -- diisi setelah restorePartHitbox dibuat
    }

    function NPC.isNPC(t)
        return NPC.Proxies[t] == true
    end

    function NPC.skippedByAncestor(model)
        local inst = model.Parent
        while inst and inst ~= Workspace and inst ~= game do
            if Players:GetPlayerFromCharacter(inst) then
                return true, "inside player character"
            end
            local n = string.lower(inst.Name)
            for _, w in ipairs(NPC.SkipWords) do
                if string.find(n, w, 1, true) then
                    return true, "folder " .. inst.Name
                end
            end
            inst = inst.Parent
        end
        return false
    end

    function NPC.eligible(model)
        if not model or not model.Parent or not model:IsDescendantOf(Workspace) then
            return false, "not in workspace"
        end
        local hum = model:FindFirstChildOfClass("Humanoid")
        if not hum then
            return false, "no humanoid"
        end
        local h, mh = hum.Health, hum.MaxHealth
        if h ~= h or mh ~= mh or h == math.huge or mh == math.huge or mh > 100000 then
            return false, "infinite health"
        end
        if Players:GetPlayerFromCharacter(model) then
            return false, "player character"
        end
        local myChar = LocalPlayer.Character
        if myChar and (model == myChar or model:IsDescendantOf(myChar)) then
            return false, "own character"
        end
        local cam = Workspace.CurrentCamera
        if cam and model:IsDescendantOf(cam) then
            return false, "camera"
        end
        if string.find(string.lower(model.Name), "viewmodel", 1, true) then
            return false, "viewmodel"
        end
        local skip, why = NPC.skippedByAncestor(model)
        if skip then
            return false, why
        end
        return true
    end

    function NPC.isTeammate(npc)
        local model = npc.Character
        if not model or not model.Parent then
            return true
        end
        local lChar = getChar(LocalPlayer)
        for _, key in ipairs(NPC.TeamKeys) do
            local nTeam = model:GetAttribute(key)
            local lTeam = LocalPlayer:GetAttribute(key) or (lChar and lChar:GetAttribute(key))
            if isValidTeamValue(nTeam) and isValidTeamValue(lTeam) and nTeam == lTeam then
                return true
            end
        end
        local hrp = model:FindFirstChild("HumanoidRootPart")
        local head = model:FindFirstChild("Head")
        local tmLabel = (hrp and hrp:FindFirstChild("TeammateLabel"))
            or model:FindFirstChild("TeammateLabel")
            or (head and head:FindFirstChild("TeammateLabel"))
        if tmLabel then
            if tmLabel:IsA("BillboardGui") or tmLabel:IsA("SurfaceGui") or tmLabel:IsA("LayerCollector") then
                if tmLabel.Enabled then
                    return true
                end
            elseif tmLabel:IsA("GuiObject") then
                if tmLabel.Visible then
                    return true
                end
            else
                return true
            end
        end
        -- VoxelWars: cocokkan tanda tim bot (atribut, warna, nama) dengan tim kita. Hanya menambah teman.
        if zerohub.Toggles.SmartTeam ~= false and VW and VW.npcVerdict and VW.npcVerdict(model) == true then
            return true
        end
        return false
    end

    function NPC.add(hum)
        local model = hum.Parent
        if model and model:IsA("Model") and not NPC.Candidates[model] then
            local proxy = {
                IsNPC = true,
                Name = model.Name,
                DisplayName = model.Name .. " [BOT]",
                UserId = 0,
                Character = model,
            }
            NPC.Proxies[proxy] = true
            NPC.Candidates[model] = proxy
        end
    end

    function NPC.drop(model, proxy)
        NPC.Candidates[model] = nil
        if NPC.VisualCleanup then
            pcall(NPC.VisualCleanup, proxy)
        end
        NPC.Proxies[proxy] = nil
    end

    function NPC.refresh(force)
        local now = os.clock()
        if not force and (now - NPC.LastRefresh) < NPC.RefreshInterval then
            return
        end
        NPC.LastRefresh = now
        local list, active = {}, {}
        for model, proxy in pairs(NPC.Candidates) do
            if not model.Parent or not model:IsDescendantOf(Workspace) then
                NPC.drop(model, proxy)
            elseif NPC.eligible(model) then
                list[#list + 1] = proxy
                active[model] = proxy
            elseif NPC.VisualCleanup then
                pcall(NPC.VisualCleanup, proxy)
            end
        end
        NPC.List, NPC.Active = list, active
    end

    function NPC.start()
        NPC.Watching = true
        NPC.ScanToken += 1
        local token = NPC.ScanToken
        zerohub.Connections.NPCWatch = Workspace.DescendantAdded:Connect(function(d)
            if d:IsA("Humanoid") then
                NPC.add(d)
            end
        end)
        task.spawn(function()
            local n = 0
            for _, d in ipairs(Workspace:GetDescendants()) do
                if token ~= NPC.ScanToken then
                    return
                end
                if d:IsA("Humanoid") then
                    NPC.add(d)
                end
                n += 1
                if n % 3000 == 0 then
                    task.wait()
                end
            end
            NPC.LastRefresh = 0
        end)
    end

    function NPC.stop()
        NPC.ScanToken += 1
        local conn = zerohub.Connections.NPCWatch
        if conn then
            pcall(function() conn:Disconnect() end)
            zerohub.Connections.NPCWatch = nil
        end
        for model, proxy in pairs(NPC.Candidates) do
            local hrp = getHRP(proxy)
            if hrp and NPC.RestoreHitbox then
                pcall(NPC.RestoreHitbox, hrp)
            end
            if NPC.VisualCleanup then
                pcall(NPC.VisualCleanup, proxy)
            end
            NPC.Proxies[proxy] = nil
            NPC.Candidates[model] = nil
        end
        NPC.List, NPC.Active = {}, {}
        NPC.Watching = false
    end

    -- pengganti Players:GetPlayers(): pemain asli + NPC (kalau toggle menyala)
    function NPC.targets()
        local list = Players:GetPlayers()
        if zerohub.Toggles.NPCTarget then
            if not NPC.Watching then
                NPC.start()
            end
            NPC.refresh()
            for i = 1, #NPC.List do
                list[#list + 1] = NPC.List[i]
            end
        elseif NPC.Watching then
            NPC.stop()
        end
        return list
    end

    -- masih ada di map? (untuk sticky aim); pemain asli cukup dicek Parent-nya
    function NPC.exists(t)
        if NPC.isNPC(t) then
            local c = t.Character
            return c ~= nil and c.Parent ~= nil and NPC.Candidates[c] == t
        end
        return t.Parent == Players
    end

    -- cari NPC dari part yang kena raycast (naik lewat induknya)
    function NPC.fromInstance(inst)
        if not zerohub.Toggles.NPCTarget then
            return nil
        end
        local m = inst
        while m and m ~= Workspace do
            local p = NPC.Active[m]
            if p then
                return p
            end
            m = m.Parent
        end
        return nil
    end

    -- [NPC-END]

    -- [VW-BEGIN]
    --[[ ===== VoxelWars: deteksi tim berlapis =====
    FpsV2 hanya membaca tim bawaan Roblox dan beberapa tanda khusus Rivals, jadi di VoxelWars teman satu
    tim ikut terbaca sebagai musuh. Cara kerja modul ini:
    - tiap 0,5 detik script mengumpulkan "tanda tim" semua pemain: Player.Team / TeamColor, atribut dan
      Value yang namanya mengandung team/squad/side/faction/..., folder tempat karakter berada,
      keanggotaan folder tim di Workspace / ReplicatedStorage, serta warna Highlight dan name tag;
    - sebuah tanda hanya dipakai kalau (a) kita sendiri punya nilainya, (b) pemain terbagi jadi minimal dua
      kelompok, dan (c) tidak unik di tiap pemain. Jadi tanda yang sama untuk semua orang (lobby) atau yang
      berbeda untuk tiap orang (nama, ID) otomatis diabaikan;
    - pemain yang nilainya sama dengan kita = teman. Modul ini hanya MENAMBAH teman; pengecekan lama
      FpsV2 tetap berjalan seperti biasa. ]]
    VW = {
        Interval = 0.5,
        MemberInterval = 2,
        LastRun = -10,
        LastMember = -10,
        Verdict = {}, -- [player] = true (teman) / false (musuh); nil = tidak ada data
        Data = {}, -- [player] = { [tanda] = nilai }
        Stats = {}, -- [tanda] = { tier, count, distinct, mine, usable, set }
        Member = {}, -- [player] = { ["Folder:Teams"] = "Red" }
        MineCache = {}, -- nilai tanda milik kita yang terakhir terlihat (karakter kita bisa hilang saat respawn)
        NpcCache = setmetatable({}, { __mode = "k" }), -- [model] = { t, v }
        Ident = nil, -- identitas tim kita (token nama/warna tim) untuk mencocokkan bot
        IdentT = -10,
    }

    VW.TEAM_WORDS = { "team", "squad", "side", "faction", "alliance", "clan", "crew", "army", "camp" }
    VW.COLOR_WORDS = { "color", "colour" }
    -- nama yang kelihatan seperti statistik per pemain (jangan dianggap tim)
    VW.NOISE_WORDS = { "kill", "death", "score", "point", "damage", "coin", "money", "cash", "rank", "level", "streak", "assist", "win", "time", "ping", "health" }

    local function vwHasWord(name, words)
        local l = string.lower(tostring(name))
        for _, w in ipairs(words) do
            if string.find(l, w, 1, true) then
                return true
            end
        end
        return false
    end
    VW.hasWord = vwHasWord

    local function vwColorKey(c)
        return string.format("%d,%d,%d", math.floor(c.R * 255 / 40 + 0.5), math.floor(c.G * 255 / 40 + 0.5), math.floor(c.B * 255 / 40 + 0.5))
    end

    local function vwValStr(v)
        local t = typeof(v)
        if t == "string" then
            if v == "" or string.byte(v) == 0 then
                return nil
            end
            return string.sub(v, 1, 40)
        elseif t == "number" or t == "boolean" then
            return tostring(v)
        elseif t == "BrickColor" then
            return v.Name
        elseif t == "Color3" then
            return vwColorKey(v)
        elseif t == "Instance" then
            return v.Name
        end
        return nil
    end

    -- tier 1 = tanda bernama team/squad/..., tier 2 = tanda warna / folder karakter, tier 3 = warna visual
    local function vwTierOfName(name)
        if vwHasWord(name, VW.NOISE_WORDS) then
            return nil
        end
        if vwHasWord(name, VW.TEAM_WORDS) then
            return 1
        end
        if vwHasWord(name, VW.COLOR_WORDS) then
            return 2
        end
        return nil
    end

    local function vwOwnGui(inst)
        local n = inst.Name
        return string.find(n, "^ZH_") ~= nil or string.find(n, "^VW_") ~= nil
    end

    -- kumpulkan semua tanda tim satu pemain: return vals[nama] = nilai, tiers[nama] = tier
    function VW.collect(player)
        local vals, tiers = {}, {}
        local function set(name, tier, v)
            if v ~= nil then
                vals[name] = v
                tiers[name] = tier
            end
        end

        pcall(function()
            if player.Team ~= nil then
                if not player.Neutral then
                    set("Player.Team", 1, player.Team.Name)
                end
                set("Player.TeamColor", 2, player.TeamColor.Name)
            end
        end)

        local function scanAttrs(inst, prefix)
            local ok, attrs = pcall(function() return inst:GetAttributes() end)
            if not ok or type(attrs) ~= "table" then
                return
            end
            for k, v in pairs(attrs) do
                local tier = vwTierOfName(k)
                if tier then
                    set(prefix .. "@" .. k, tier, vwValStr(v))
                end
            end
        end

        local function scanValues(inst, prefix)
            if not inst then
                return
            end
            local ok, kids = pcall(function() return inst:GetChildren() end)
            if not ok then
                return
            end
            for _, c in ipairs(kids) do
                if c:IsA("ValueBase") then
                    local tier = vwTierOfName(c.Name)
                    if tier then
                        local okv, v = pcall(function() return c.Value end)
                        if okv then
                            set(prefix .. "/" .. c.Name, tier, vwValStr(v))
                        end
                    end
                end
            end
        end

        scanAttrs(player, "Player")
        scanValues(player, "Player")
        scanValues(player:FindFirstChild("leaderstats"), "leaderstats")

        local char = player.Character
        if char and char.Parent then
            scanAttrs(char, "Char")
            scanValues(char, "Char")
            scanValues(char:FindFirstChildOfClass("Humanoid"), "Humanoid")
            if char.Parent ~= Workspace then
                set("Char.Parent", 2, char.Parent.Name)
            end

            -- tier 3: warna Highlight dan name tag bawaan game (bukan buatan script ini)
            for _, c in ipairs(char:GetChildren()) do
                if c:IsA("Highlight") and c.Enabled and not vwOwnGui(c) then
                    set("Highlight.Fill", 3, vwColorKey(c.FillColor))
                    set("Highlight.Outline", 3, vwColorKey(c.OutlineColor))
                    break
                end
            end
            local function tagOf(host)
                if not host then
                    return nil
                end
                for _, c in ipairs(host:GetChildren()) do
                    if c:IsA("BillboardGui") and not vwOwnGui(c) then
                        return c
                    end
                end
                return nil
            end
            local bb = tagOf(char:FindFirstChild("Head")) or tagOf(char:FindFirstChild("HumanoidRootPart")) or tagOf(char)
            if bb then
                for _, d in ipairs(bb:GetDescendants()) do
                    if d:IsA("TextLabel") and d.Text ~= "" then
                        set("NameTag.TextColor", 3, vwColorKey(d.TextColor3))
                        local tok = string.match(d.Text, "^%s*[%[%(<](.-)[%]%)>]")
                        if tok and tok ~= "" then
                            set("NameTag.Prefix", 3, string.sub(tok, 1, 20))
                        end
                        break
                    end
                end
            end
            if zerohub.Toggles.TeamBodyColor then
                local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
                if torso and torso:IsA("BasePart") then
                    set("Torso.Color", 3, vwColorKey(torso.Color))
                end
            end
        end
        return vals, tiers
    end

    -- keanggotaan folder tim: Workspace/ReplicatedStorage > (nama mengandung team) > bucket > entri pemain
    function VW.refreshMembership()
        local result = {}
        local byName = {}
        for _, p in ipairs(Players:GetPlayers()) do
            byName[p.Name] = p
            byName[tostring(p.UserId)] = p
        end
        local function playerOf(item)
            local p = byName[item.Name]
            if p then
                return p
            end
            if item:IsA("ObjectValue") then
                local v = item.Value
                if typeof(v) == "Instance" then
                    if v:IsA("Player") then
                        return v
                    end
                    return Players:GetPlayerFromCharacter(v)
                end
            elseif item:IsA("StringValue") then
                return byName[item.Value]
            elseif item:IsA("IntValue") or item:IsA("NumberValue") then
                return byName[tostring(item.Value)]
            end
            return nil
        end
        for _, root in ipairs({ Workspace, game:GetService("ReplicatedStorage") }) do
            for _, container in ipairs(root:GetChildren()) do
                if container.Name ~= "ESPContainer" and vwHasWord(container.Name, VW.TEAM_WORDS) and not vwHasWord(container.Name, VW.NOISE_WORDS) then
                    local buckets = container:GetChildren()
                    if #buckets > 0 and #buckets <= 24 then
                        for _, bucket in ipairs(buckets) do
                            local items = bucket:GetChildren()
                            if #items <= 300 then
                                for _, item in ipairs(items) do
                                    local p = playerOf(item)
                                    if p then
                                        local m = result[p] or {}
                                        m["Folder:" .. container.Name] = bucket.Name
                                        result[p] = m
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
        VW.Member = result
    end

    -- analisis semua pemain: return data, stats, verdict
    function VW.analyse()
        local now = os.clock()
        local data, tierOf = {}, {}
        for _, p in ipairs(Players:GetPlayers()) do
            local ok, vals, tiers = pcall(VW.collect, p)
            if ok and vals then
                data[p] = vals
                for n, t in pairs(tiers) do
                    tierOf[n] = t
                end
            end
        end
        for p, m in pairs(VW.Member) do
            if data[p] then
                for n, v in pairs(m) do
                    data[p][n] = v
                    tierOf[n] = 1
                end
            end
        end
        local me = data[LocalPlayer] or {}
        for n, v in pairs(me) do
            VW.MineCache[n] = { v = v, t = now }
        end

        local names = {}
        for n in pairs(tierOf) do
            names[#names + 1] = n
        end
        table.sort(names)

        local stats = {}
        for _, name in ipairs(names) do
            local tier = tierOf[name]
            local count, distinct, set = 0, 0, {}
            for _, vals in pairs(data) do
                local v = vals[name]
                if v ~= nil then
                    count += 1
                    if not set[v] then
                        set[v] = 0
                        distinct += 1
                    end
                    set[v] += 1
                end
            end
            local mine = me[name]
            if mine == nil then
                local c = VW.MineCache[name]
                if c and now - c.t < 20 then
                    mine = c.v
                end
            end
            local usable = mine ~= nil and distinct >= 2 and distinct < count
            if usable and tier == 3 and distinct > 4 then
                usable = false
            end
            stats[name] = { name = name, tier = tier, count = count, distinct = distinct, mine = mine, usable = usable, set = set }
        end

        local verdict = {}
        for p, vals in pairs(data) do
            if p ~= LocalPlayer then
                for tier = 1, 3 do
                    local same, diff = 0, 0
                    for _, name in ipairs(names) do
                        local s = stats[name]
                        if s.usable and s.tier == tier then
                            local v = vals[name]
                            if v ~= nil then
                                if v == s.mine then
                                    same += 1
                                else
                                    diff += 1
                                end
                            end
                        end
                    end
                    if same + diff > 0 then
                        if same >= diff then
                            verdict[p] = true
                        else
                            verdict[p] = false
                        end
                        break
                    end
                end
            end
        end
        return data, stats, verdict
    end

    -- ===== bot / NPC =====
    -- Bot tidak punya Player.Team, jadi tanda timnya dicocokkan dengan identitas tim kita: nama tim dan
    -- nama warna tim (mis. "Reds" -> "red", "Really red" -> "really","red"), warna Team, dan objek Team.
    -- Kata yang dimiliki dua tim sekaligus (mis. "really") dibuang.
    local function vwNorm(w)
        w = string.lower(tostring(w))
        w = string.gsub(w, "[^%a]", "")
        if #w > 3 and string.sub(w, -1) == "s" then
            w = string.sub(w, 1, -2)
        end
        return w
    end

    local function vwTokens(text)
        local out = {}
        local s = string.gsub(tostring(text), "(%l)(%u)", "%1 %2")
        for w in string.gmatch(s, "%a+") do
            local n = vwNorm(w)
            if #n >= 3 then
                out[#out + 1] = n
            end
        end
        return out
    end
    VW.tokens = vwTokens

    function VW.identity()
        local now = os.clock()
        if VW.Ident and now - VW.IdentT < 1 then
            return VW.Ident
        end
        local mine, other, teams = {}, {}, {}
        local myTeam = LocalPlayer.Team
        local ok, list = pcall(function() return game:GetService("Teams"):GetChildren() end)
        if ok then
            for _, tm in ipairs(list) do
                if tm:IsA("Team") then
                    local isMine = (tm == myTeam)
                    local set = isMine and mine or other
                    for _, w in ipairs(vwTokens(tm.Name)) do
                        set[w] = true
                    end
                    local brick = tm.TeamColor
                    if typeof(brick) == "BrickColor" then
                        for _, w in ipairs(vwTokens(brick.Name)) do
                            set[w] = true
                        end
                        teams[#teams + 1] = { team = tm, mine = isMine, brick = brick, color = brick.Color }
                    else
                        teams[#teams + 1] = { team = tm, mine = isMine }
                    end
                end
            end
        end
        local both = {}
        for w in pairs(mine) do
            if other[w] then
                both[#both + 1] = w
            end
        end
        for _, w in ipairs(both) do
            mine[w] = nil
            other[w] = nil
        end
        VW.Ident = { mine = mine, other = other, teams = teams, myTeam = myTeam }
        VW.IdentT = now
        return VW.Ident
    end

    local function vwColorDist(a, b)
        return math.sqrt((a.R - b.R) ^ 2 + (a.G - b.G) ^ 2 + (a.B - b.B) ^ 2)
    end

    -- +1 = tim kita, -1 = tim lain, nil = tidak jelas
    local function vwJudge(v, id)
        local t = typeof(v)
        if t == "string" then
            local m, o = false, false
            for _, w in ipairs(vwTokens(v)) do
                if id.mine[w] then
                    m = true
                end
                if id.other[w] then
                    o = true
                end
            end
            if m and not o then
                return 1
            elseif o and not m then
                return -1
            end
        elseif t == "BrickColor" then
            for _, tm in ipairs(id.teams) do
                if tm.brick and tm.brick.Name == v.Name then
                    return tm.mine and 1 or -1
                end
            end
        elseif t == "Color3" then
            local best, bestD
            for _, tm in ipairs(id.teams) do
                if tm.color then
                    local d = vwColorDist(v, tm.color)
                    if not bestD or d < bestD then
                        best, bestD = tm, d
                    end
                end
            end
            if best and bestD < 0.3 then
                return best.mine and 1 or -1
            end
        elseif t == "Instance" then
            for _, tm in ipairs(id.teams) do
                if tm.team == v then
                    return tm.mine and 1 or -1
                end
            end
            return vwJudge(v.Name, id)
        end
        return nil
    end

    -- vonis tim untuk satu bot: return true/false/nil, tier penentu, daftar bukti (teks)
    function VW.npcCompute(model)
        local id = VW.identity()
        if not next(id.mine) and not next(id.other) and #id.teams == 0 then
            return nil
        end
        -- tier A: atribut dan Value bernama team/squad/side/... pada model dan Humanoid
        local A = {}
        local function addAttrs(inst, prefix)
            local ok, attrs = pcall(function() return inst:GetAttributes() end)
            if ok and type(attrs) == "table" then
                for k, v in pairs(attrs) do
                    if vwTierOfName(k) then
                        A[#A + 1] = { prefix .. "@" .. k, v }
                    end
                end
            end
            local okc, kids = pcall(function() return inst:GetChildren() end)
            if okc then
                for _, c in ipairs(kids) do
                    if c:IsA("ValueBase") and vwTierOfName(c.Name) then
                        local okv, v = pcall(function() return c.Value end)
                        if okv then
                            A[#A + 1] = { prefix .. "/" .. c.Name, v }
                        end
                    end
                end
            end
        end
        addAttrs(model, "Bot")
        local hum = model:FindFirstChildOfClass("Humanoid")
        if hum then
            addAttrs(hum, "Humanoid")
        end

        -- tier B: warna Highlight dan name tag bawaan game
        local B = {}
        for _, c in ipairs(model:GetChildren()) do
            if c:IsA("Highlight") and c.Enabled and not vwOwnGui(c) then
                B[#B + 1] = { "Highlight.Fill", c.FillColor }
                B[#B + 1] = { "Highlight.Outline", c.OutlineColor }
                break
            end
        end
        local head = model:FindFirstChild("Head") or model:FindFirstChild("HumanoidRootPart")
        if head then
            for _, c in ipairs(head:GetChildren()) do
                if c:IsA("BillboardGui") and not vwOwnGui(c) then
                    for _, d in ipairs(c:GetDescendants()) do
                        if d:IsA("TextLabel") and d.Text ~= "" then
                            B[#B + 1] = { "NameTag.TextColor", d.TextColor3 }
                            B[#B + 1] = { "NameTag.Text", d.Text }
                            break
                        end
                    end
                    break
                end
            end
        end

        -- tier C: nama model dan folder induknya (mis. "Bot_Red", "BlueBots")
        local C = {}
        C[#C + 1] = { "name:" .. model.Name, model.Name }
        local inst, depth = model.Parent, 0
        while inst and inst ~= Workspace and inst ~= game and depth < 3 do
            C[#C + 1] = { "folder:" .. inst.Name, inst.Name }
            inst = inst.Parent
            depth += 1
        end

        for _, pair in ipairs({ { "attribute", A }, { "visual", B }, { "name", C } }) do
            local entries = pair[2]
            local m, o = 0, 0
            for _, e in ipairs(entries) do
                local j = vwJudge(e[2], id)
                if j == 1 then
                    m += 1
                elseif j == -1 then
                    o += 1
                end
            end
            if m > o then
                return true
            elseif o > m then
                return false
            end
        end
        return nil
    end

    function VW.npcVerdict(model)
        local now = os.clock()
        local c = VW.NpcCache[model]
        if c and now - c.t < VW.Interval then
            return c.v
        end
        local ok, v = pcall(VW.npcCompute, model)
        if not ok then
            v = nil
        end
        VW.NpcCache[model] = { t = now, v = v }
        return v
    end

    function VW.refresh(force)
        local now = os.clock()
        if not force and now - VW.LastRun < VW.Interval then
            return
        end
        VW.LastRun = now
        if force or now - VW.LastMember >= VW.MemberInterval then
            VW.LastMember = now
            pcall(VW.refreshMembership)
        end
        local ok, data, stats, verdict = pcall(VW.analyse)
        if ok then
            VW.Data, VW.Stats, VW.Verdict = data, stats, verdict
        else
            warn("[LevianHub][VW] analyse error: " .. tostring(data))
        end
    end

    function VW.verdictFor(player)
        if os.clock() - VW.LastRun >= VW.Interval then
            pcall(VW.refresh)
        end
        return VW.Verdict[player]
    end
    -- [VW-END]

    local function isTeammate(player)
        if not player or player == LocalPlayer then
            return true
        end
        if NPC.isNPC(player) then
            return NPC.isTeammate(player)
        end

        local lChar = getChar(LocalPlayer)
        local pChar = getChar(player)

        -- 0. VoxelWars: pemain yang masih di lobby / memilih tim bukan target (hasil scan: PickingTeam, LobbyBody)
        if player:GetAttribute("PickingTeam") == true or (pChar and pChar:GetAttribute("LobbyBody") == true) then
            return true
        end

        -- 1. Rivals EnvironmentID Check: players in a different duel/arena/lobby environment are filtered out
        local myEnv = LocalPlayer:GetAttribute("EnvironmentID") or (lChar and lChar:GetAttribute("EnvironmentID"))
        local theirEnv = player:GetAttribute("EnvironmentID") or (pChar and pChar:GetAttribute("EnvironmentID"))
        if myEnv ~= nil and theirEnv ~= nil and tostring(myEnv) ~= "" and tostring(theirEnv) ~= "" and myEnv ~= theirEnv then
            return true
        end

        -- 2. Rivals Native TeamID Check ("TeamID" attribute on Player or Character)
        for _, key in ipairs(TEAM_ATTR_KEYS) do
            local pTeam = player:GetAttribute(key) or (pChar and pChar:GetAttribute(key))
            local lTeam = LocalPlayer:GetAttribute(key) or (lChar and lChar:GetAttribute(key))
            if isValidTeamValue(pTeam) and isValidTeamValue(lTeam) and pTeam == lTeam then
                return true
            end
        end

        -- 3. Rivals Native HumanoidRootPart.TeammateLabel & Ally Highlight Check
        if pChar then
            local hrp = pChar:FindFirstChild("HumanoidRootPart")
            local head = pChar:FindFirstChild("Head")
            local tmLabel = (hrp and hrp:FindFirstChild("TeammateLabel"))
                or pChar:FindFirstChild("TeammateLabel")
                or (head and head:FindFirstChild("TeammateLabel"))
            if tmLabel then
                if tmLabel:IsA("BillboardGui") or tmLabel:IsA("SurfaceGui") or tmLabel:IsA("LayerCollector") then
                    if tmLabel.Enabled then
                        return true
                    end
                elseif tmLabel:IsA("GuiObject") then
                    if tmLabel.Visible then
                        return true
                    end
                else
                    return true
                end
            end

            for _, child in ipairs(pChar:GetChildren()) do
                if child:IsA("Highlight") and child.Enabled and not child.Name:find("^ZH_") then
                    local col = child.FillColor
                    local outCol = child.OutlineColor
                    if (col.G > 0.55 and col.R < 0.30) or (col.B > 0.65 and col.R < 0.30)
                        or (outCol.G > 0.55 and outCol.R < 0.30) or (outCol.B > 0.65 and outCol.R < 0.30) then
                        return true
                    end
                end
            end
        end

        -- 3b. VoxelWars: deteksi tim berlapis (belajar dari tim kita sendiri). Hanya menambah teman.
        if zerohub.Toggles.SmartTeam ~= false and VW.verdictFor(player) == true then
            return true
        end

        -- 4. Standard Roblox Teams Fallback
        if not player.Neutral and not LocalPlayer.Neutral then
            if player.Team ~= nil and LocalPlayer.Team ~= nil and player.Team == LocalPlayer.Team then
                return true
            end
            if player.Team ~= nil and player.TeamColor == LocalPlayer.TeamColor then
                return true
            end
        end

        return false
    end

    local function isAlive(player)
        local char = getChar(player)
        if not char or not char.Parent then return false end
        local hrp = getHRP(player)
        if not hrp or not hrp.Parent then return false end
        local hum = getHum(player)
        if not hum or not hum.Parent or hum.Health <= 0 then return false end
        if char:FindFirstChildOfClass("ForceField") then return false end
        return true
    end

    local function isWithinMaxDistance(player)
        local myHRP = getHRP(LocalPlayer)
        local tHRP = getHRP(player)
        if myHRP and tHRP then
            local maxDist = tonumber(zerohub.Values.MaxAimDistance) or 600
            return (myHRP.Position - tHRP.Position).Magnitude <= maxDist
        end
        return true
    end

    local RayParams = RaycastParams.new()
    RayParams.FilterType = Enum.RaycastFilterType.Exclude
    RayParams.IgnoreWater = true

    local function buildIgnoreList()
        local ignoreList = {}
        local myChar = getChar()
        if myChar then table.insert(ignoreList, myChar) end
        local cam = getCam()
        if cam then table.insert(ignoreList, cam) end
        local vm = Workspace:FindFirstChild("ViewModels")
        if vm then table.insert(ignoreList, vm) end
        local debris = Workspace:FindFirstChild("Debris")
        if debris then table.insert(ignoreList, debris) end
        if ESPHolder and ESPHolder.Parent then table.insert(ignoreList, ESPHolder) end
        return ignoreList
    end

    local function isIgnorableRayHit(hitInst)
        if not hitInst then return false end
        return hitInst.Transparency >= 0.9
            or not hitInst.CanCollide
            or not hitInst.CanQuery
            or hitInst.Material == Enum.Material.Glass
            or hitInst:FindFirstAncestorOfClass("Accessory") ~= nil
            or hitInst:FindFirstAncestorOfClass("Accoutrement") ~= nil
            or hitInst:FindFirstAncestorOfClass("Tool") ~= nil
    end

    local function isPointVisible(targetPos, targetChar, baseIgnore)
        local cam = getCam()
        if not cam or not cam.Parent or not targetChar or not targetChar.Parent then
            return false
        end
        local origin = cam.CFrame.Position
        local ignoreList = table.clone(baseIgnore or buildIgnoreList())

        for _ = 1, 10 do
            RayParams.FilterDescendantsInstances = ignoreList
            local dir = targetPos - origin
            if dir.Magnitude < 0.05 then
                return true
            end
            local ok, result = pcall(function()
                return Workspace:Raycast(origin, dir, RayParams)
            end)
            if not ok or not result or not result.Instance then
                return true
            end
            local hitInst = result.Instance
            if hitInst:IsDescendantOf(targetChar) then
                return true
            end
            if isIgnorableRayHit(hitInst) then
                table.insert(ignoreList, hitInst)
            else
                return false
            end
        end
        return false
    end

    local function isVisible(targetPart, targetChar)
        if not targetPart or not targetPart.Parent or not targetChar or not targetChar.Parent then
            return false
        end
        local baseIgnore = buildIgnoreList()
        local center = targetPart.Position
        if isPointVisible(center, targetChar, baseIgnore) then
            return true
        end
        local cam = getCam()
        if cam then
            local right = cam.CFrame.RightVector * 0.55
            local up = cam.CFrame.UpVector * 0.55
            if isPointVisible(center + up, targetChar, baseIgnore)
                or isPointVisible(center + right, targetChar, baseIgnore)
                or isPointVisible(center - right, targetChar, baseIgnore)
            then
                return true
            end
        end
        return false
    end
    local function getAimReferencePoint()
        local cam = getCam()
        if not cam then
            return UserInputService:GetMouseLocation()
        end
        if IsMobile or UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter then
            return cam.ViewportSize / 2
        end
        return UserInputService:GetMouseLocation()
    end

    local HITBOX_PRIORITY = { "Head", "UpperTorso", "HumanoidRootPart", "LowerTorso", "Torso" }

    local function resolveTargetPart(char, preference, refPoint, wallCheck)
        local cam = getCam()
        if not char or not cam then return nil end

        if preference == "Closest" then
            local bestPart, bestDist = nil, math.huge
            for _, name in ipairs(HITBOX_PRIORITY) do
                local p = char:FindFirstChild(name)
                if p and p:IsA("BasePart") then
                    local screenPos, onScreen = cam:WorldToViewportPoint(p.Position)
                    if onScreen and screenPos.Z > 0 then
                        local d = (Vector2.new(screenPos.X, screenPos.Y) - refPoint).Magnitude
                        if d < bestDist and (not wallCheck or isVisible(p, char)) then
                            bestDist = d
                            bestPart = p
                        end
                    end
                end
            end
            if bestPart then return bestPart end
        end

        local primary = char:FindFirstChild(preference)
            or char:FindFirstChild("Head")
            or char:FindFirstChild("HumanoidRootPart")

        if not wallCheck then
            return primary
        end

        if primary and isVisible(primary, char) then
            return primary
        end

        if zerohub.Toggles.SmartHitboxFallback then
            for _, name in ipairs(HITBOX_PRIORITY) do
                local p = char:FindFirstChild(name)
                if p and p ~= primary and p:IsA("BasePart") and isVisible(p, char) then
                    return p
                end
            end
        end

        return nil
    end

    local LockedTargetPlayer = nil
    local LastTargetVisibleTime = 0

    local function getClosestTarget(fovRadius, partPref, wallCheck, useSticky)
        local cam = getCam()
        if not cam then return nil, nil end
        local refPoint = getAimReferencePoint()
        local maxFov = fovRadius or math.huge

        if useSticky and zerohub.Toggles.StickyAim and LockedTargetPlayer then
            if NPC.exists(LockedTargetPlayer)
                and not isTeammate(LockedTargetPlayer)
                and isAlive(LockedTargetPlayer)
                and isWithinMaxDistance(LockedTargetPlayer)
            then
                local char = getChar(LockedTargetPlayer)
                local part = resolveTargetPart(char, partPref, refPoint, wallCheck)
                if not part and wallCheck and (tick() - LastTargetVisibleTime) <= 0.15 then
                    part = resolveTargetPart(char, partPref, refPoint, false)
                elseif part then
                    LastTargetVisibleTime = tick()
                end

                if part and part.Parent then
                    local screenPos, onScreen = cam:WorldToViewportPoint(part.Position)
                    if onScreen and screenPos.Z > 0 then
                        local dist = (Vector2.new(screenPos.X, screenPos.Y) - refPoint).Magnitude
                        if dist <= (maxFov * 1.35) then
                            return LockedTargetPlayer, part
                        end
                    end
                end
            end
            LockedTargetPlayer = nil
        end

        local closestPlayer = nil
        local closestPart = nil
        local shortestDist = maxFov

        for _, player in ipairs(NPC.targets()) do
            if player ~= LocalPlayer and not isTeammate(player) and isAlive(player) and isWithinMaxDistance(player) then
                local char = getChar(player)
                local part = resolveTargetPart(char, partPref, refPoint, wallCheck)
                if part and part.Parent then
                    local screenPos, onScreen = cam:WorldToViewportPoint(part.Position)
                    if onScreen and screenPos.Z > 0 then
                        local dist = (Vector2.new(screenPos.X, screenPos.Y) - refPoint).Magnitude
                        if dist <= shortestDist then
                            shortestDist = dist
                            closestPlayer = player
                            closestPart = part
                        end
                    end
                end
            end
        end

        if useSticky and closestPlayer then
            LockedTargetPlayer = closestPlayer
            LastTargetVisibleTime = tick()
        end

        return closestPlayer, closestPart
    end

    local SmoothedVelocities = setmetatable({}, { __mode = "k" })

    local function getPredictedAimPosition(targetPart, targetPlayer)
        if not targetPart or not targetPart.Parent then return Vector3.zero end
        local aimPos = targetPart.Position
        if zerohub.Toggles.AimPrediction then
            local root = (targetPlayer and getHRP(targetPlayer)) or targetPart
            local ok, vel = pcall(function() return root.AssemblyLinearVelocity end)
            if ok and typeof(vel) == "Vector3" then
                local dampedVel = Vector3.new(vel.X, vel.Y * 0.35, vel.Z)
                local prev = SmoothedVelocities[root] or dampedVel
                local smoothed = prev:Lerp(dampedVel, 0.4)
                SmoothedVelocities[root] = smoothed
                aimPos = aimPos + (smoothed * zerohub.Values.PredictionAmount)
            end
        end
        return aimPos
    end

    -- Max-Speed Hardware/Engine Triggerbot Firing Controller
    local triggerHoldingM1 = false

    local function releaseTriggerHold()
        if not triggerHoldingM1 then return end
        triggerHoldingM1 = false
        if UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
            return
        end
        if type(mouse1release) == "function" and not IsMobile then
            pcall(mouse1release)
        elseif VirtualInputManager then
            local ref = getAimReferencePoint()
            pcall(function()
                VirtualInputManager:SendMouseButtonEvent(ref.X, ref.Y, 0, false, game, 1)
            end)
        end
    end

    local function fireWeaponMaxSpeed()
        local char = getChar()
        local tool = char and char:FindFirstChildOfClass("Tool")
        if tool then
            pcall(function() tool:Activate() end)
        end

        if not IsMobile then
            if type(mouse1click) == "function" then
                pcall(mouse1click)
            end
            if type(mouse1press) == "function" then
                if triggerHoldingM1 and type(mouse1release) == "function" then
                    pcall(mouse1release)
                end
                pcall(mouse1press)
                triggerHoldingM1 = true
                return
            end
        end

        if VirtualInputManager then
            local ref = getAimReferencePoint()
            pcall(function()
                if triggerHoldingM1 then
                    VirtualInputManager:SendMouseButtonEvent(ref.X, ref.Y, 0, false, game, 1)
                end
                VirtualInputManager:SendMouseButtonEvent(ref.X, ref.Y, 0, true, game, 1)
            end)
            triggerHoldingM1 = true
        end
    end

    local isRightClicking = false
    local function triggerSecondaryAction()
        if isRightClicking then return end
        if type(mouse2click) == "function" and not IsMobile then
            pcall(mouse2click)
            return
        end
        if type(mouse2press) == "function" and type(mouse2release) == "function" and not IsMobile then
            isRightClicking = true
            pcall(mouse2press)
            task.delay(0.04, function()
                pcall(mouse2release)
                isRightClicking = false
            end)
            return
        end
        if VirtualInputManager then
            isRightClicking = true
            local ref = getAimReferencePoint()
            pcall(function()
                VirtualInputManager:SendMouseButtonEvent(ref.X, ref.Y, 1, true, game, 1)
            end)
            task.delay(0.04, function()
                pcall(function()
                    VirtualInputManager:SendMouseButtonEvent(ref.X, ref.Y, 1, false, game, 1)
                end)
                isRightClicking = false
            end)
        end
    end

    local function getCrosshairOpponentHit()
        local cam = getCam()
        if not cam or not cam.Parent then return nil, nil end
        local refPos = getAimReferencePoint()
        local ray = cam:ViewportPointToRay(refPos.X, refPos.Y)
        local origin = ray.Origin
        local direction = ray.Direction * 900
        local ignoreList = buildIgnoreList()

        for _ = 1, 10 do
            RayParams.FilterDescendantsInstances = ignoreList
            local ok, hit = pcall(function()
                return Workspace:Raycast(origin, direction, RayParams)
            end)
            if not ok or not hit or not hit.Instance then
                break
            end
            local hitInst = hit.Instance
            local model = hitInst:FindFirstAncestorOfClass("Model")
            local plr = model and Players:GetPlayerFromCharacter(model)
            if not plr then
                plr = NPC.fromInstance(hitInst)
            end
            if plr then
                if plr ~= LocalPlayer and not isTeammate(plr) and isAlive(plr) then
                    return plr, hit.Position
                else
                    table.insert(ignoreList, NPC.isNPC(plr) and plr.Character or model)
                end
            elseif isIgnorableRayHit(hitInst) then
                table.insert(ignoreList, hitInst)
            else
                break
            end
        end
        return nil, nil
    end

    local HIT_SOUNDS = {
        ["Rust Headshot"] = 4764109000,
        ["CS:GO Headshot"] = 1347140027,
        ["Neverlose"] = 6534948092,
        ["Skeet / Gamesense"] = 5447626464,
        ["Bameware"] = 3124331820,
        ["Bell Ding"] = 160432334,
        ["TF2 Critical"] = 296102734,
        ["Bubble Pop"] = 198598793,
    }
    local WRAP_PRESETS = {
        ["Galaxy"] = { Color = Color3.fromRGB(115, 65, 255), Material = Enum.Material.ForceField },
        ["Neon Emerald"] = { Color = Color3.fromRGB(0, 255, 160), Material = Enum.Material.Neon },
        ["Crimson Gold"] = { Color = Color3.fromRGB(255, 55, 85), Material = Enum.Material.Glass },
        ["Cyber Ice"] = { Color = Color3.fromRGB(60, 210, 255), Material = Enum.Material.Neon },
        ["Obsidian Chrome"] = { Color = Color3.fromRGB(35, 35, 45), Material = Enum.Material.SmoothPlastic },
        ["Solar Flare"] = { Color = Color3.fromRGB(255, 165, 20), Material = Enum.Material.ForceField },
    }

    local ESP_COLOR_MAP = {
        ["Green"] = Color3.fromRGB(0, 255, 170),
        ["Red"] = Color3.fromRGB(255, 65, 85),
        ["Blue"] = Color3.fromRGB(50, 170, 255),
        ["Purple"] = Color3.fromRGB(185, 75, 255),
        ["White"] = Color3.fromRGB(255, 255, 255),
        ["Yellow"] = Color3.fromRGB(255, 215, 50),
    }

    local AIM_KEY_MAP = {
        ["Touch / Fire (Mobile)"] = "MOBILE_TOUCH",
        ["MouseButton2 (Right Click)"] = Enum.UserInputType.MouseButton2,
        ["MouseButton1 (Left Click)"] = Enum.UserInputType.MouseButton1,
        ["LeftShift"] = Enum.KeyCode.LeftShift,
        ["LeftAlt"] = Enum.KeyCode.LeftAlt,
        ["E"] = Enum.KeyCode.E,
        ["Q"] = Enum.KeyCode.Q,
        ["C"] = Enum.KeyCode.C,
    }

    zerohub.AimbotKeyEnum = AIM_KEY_MAP[zerohub.Values.AimbotKey] or Enum.UserInputType.MouseButton2

    local PooledHitSound = Instance.new("Sound")
    PooledHitSound.Name = "ZH_HitSound"
    PooledHitSound.SoundId = "rbxassetid://4764109000"
    PooledHitSound.Volume = 1.5
    PooledHitSound.Parent = SoundService

    local PooledHitmarker = Instance.new("TextLabel")
    PooledHitmarker.Name = "ZH_Hitmarker"
    PooledHitmarker.BackgroundTransparency = 1
    PooledHitmarker.AnchorPoint = Vector2.new(0.5, 0.5)
    PooledHitmarker.Size = UDim2.fromOffset(22, 22)
    PooledHitmarker.Text = "×"
    PooledHitmarker.TextColor3 = zerohub.ESPColor
    PooledHitmarker.TextStrokeTransparency = 0.1
    PooledHitmarker.TextSize = 22
    PooledHitmarker.Font = Enum.Font.GothamBold
    PooledHitmarker.Visible = false
    PooledHitmarker.Parent = OverlayGui

    local lastHitFeedbackTime = 0
    local function playHitFeedback(targetPos)
        if (tick() - lastHitFeedbackTime) < 0.06 then return end
        lastHitFeedbackTime = tick()

        if zerohub.Toggles.HitSound then
            pcall(function()
                local id = HIT_SOUNDS[zerohub.Values.SelectedHitSound] or 4764109000
                PooledHitSound.SoundId = "rbxassetid://" .. id
                PooledHitSound.Volume = zerohub.Values.HitSoundVolume
                PooledHitSound:Play()
            end)
        end

        if zerohub.Toggles.Hitmarker2D and targetPos then
            local cam = getCam()
            if cam then
                pcall(function()
                    local sp, onScreen = cam:WorldToViewportPoint(targetPos)
                    if onScreen and sp.Z > 0 then
                        PooledHitmarker.Position = UDim2.fromOffset(sp.X, sp.Y)
                        PooledHitmarker.TextColor3 = zerohub.ESPColor
                        PooledHitmarker.Visible = true
                        task.delay(0.18, function()
                            if PooledHitmarker and PooledHitmarker.Parent then
                                PooledHitmarker.Visible = false
                            end
                        end)
                    end
                end)
            end
        end
    end
    ----------------------------------------------------------------------
    -- LevianUI adapter (keeps the original tab:Toggle / :Slider / ... calls)
    ----------------------------------------------------------------------
        if Window and not Window.Destroy then
        Window.Destroy = function(self)
            if self.Unload then
                self:Unload()
            end
        end
    end

    local function toggleMainWindowVisible()
        pcall(function()
            local env = (type(getgenv) == "function" and getgenv()) or _G
            Window.SetVisible(not env.UIToggled)
        end)
    end

    local function wrapTab(page)
        local wrapped = {}
        local current = nil

        local function target()
            return current or page
        end

        function wrapped:Section(props)
            props = props or {}
            current = page.CreateSection({ Title = props.Title or props.Name or "Section" })
            return current
        end

        function wrapped:Button(props)
            props = props or {}
            return target().CreateButton({ Title = props.Title or props.Name or "Button" }, props.Callback)
        end

        function wrapped:Toggle(props)
            props = props or {}
            local defVal = false
            if props.Value ~= nil then
                defVal = props.Value
            elseif props.Default ~= nil then
                defVal = props.Default
            end
            return target().CreateToggle({
                Title = props.Title or props.Name or "Toggle",
                Desc = props.Desc or props.Description,
                Default = defVal,
            }, props.Callback)
        end

        function wrapped:Slider(props)
            props = props or {}
            local v = props.Value or {}
            local minVal = v.Min or 0
            local maxVal = v.Max or 100
            local defVal = v.Default
            if defVal == nil then defVal = minVal end
            return target().CreateSlider({
                Title = props.Title or props.Name or "Slider",
                Min = minVal,
                Max = maxVal,
                Default = defVal,
                Precise = (props.Step or 1) < 1,
            }, props.Callback)
        end

        function wrapped:Dropdown(props)
            props = props or {}
            local ctrl = target().CreateDropdown({
                Title = props.Title or props.Name or "Dropdown",
                List = props.Values or props.Options or {},
                Default = props.Value,
            }, props.Callback)
            ctrl.Select = ctrl.Set
            ctrl.SetValue = ctrl.Set
            return ctrl
        end

        function wrapped:Input(props)
            props = props or {}
            return target().CreateBox({
                Title = props.Title or props.Name or "Input",
                Placeholder = props.Placeholder or "",
                Default = props.Value or props.Default or "",
            }, props.Callback)
        end

        function wrapped:Paragraph(props)
            props = props or {}
            return target().CreateLabel({ Text = props.Desc or props.Text or props.Title or "" })
        end

        return wrapped
    end

    local function createTab(props)
        return wrapTab(Window.CreatePage({ Title = props.Title or props.Name or "Tab" }))
    end

    local Tabs = {
        Dashboard = createTab({ Title = "about Us" }),
        Combat = createTab({ Title = "Aimbot" }),
        SilentAim = createTab({ Title = "Silent & Combat" }),
        Visuals = createTab({ Title = "ESP" }),
        World = createTab({ Title = "World & View" }),
        Movement = createTab({ Title = "Movement" }),
        Settings = createTab({ Title = "Settings" }),
    }

    local InitializingUI = true

    local function registerToggle(tab, key, info)
        local defaultVal = zerohub.Toggles[key]
        if defaultVal == nil then
            defaultVal = info.Value or false
        end
        zerohub.Toggles[key] = defaultVal
        local ctrl = tab:Toggle({
            Title = info.Title,
            Desc = info.Desc,
            Value = defaultVal,
            Callback = function(state)
                zerohub.Toggles[key] = state
                refreshMobilePillColors()
                if InitializingUI then return end
                if info.Callback then
                    safeRun("Toggle_" .. key, info.Callback, state)
                end
            end
        })
        zerohub.Controls["Toggle_" .. key] = ctrl
        return ctrl
    end

    local function registerSlider(tab, key, info)
        local defaultVal = zerohub.Values[key]
        if defaultVal == nil then
            defaultVal = info.Value.Default
        end
        zerohub.Values[key] = defaultVal
        local ctrl = tab:Slider({
            Title = info.Title,
            Desc = info.Desc,
            Step = info.Step or 1,
            Value = { Min = info.Value.Min, Max = info.Value.Max, Default = defaultVal },
            Callback = function(val)
                local num = tonumber(val)
                if num == nil then num = defaultVal end
                zerohub.Values[key] = num
                if InitializingUI then return end
                if info.Callback then
                    safeRun("Slider_" .. key, info.Callback, num)
                end
            end
        })
        zerohub.Controls["Slider_" .. key] = ctrl
        return ctrl
    end

    local function registerDropdown(tab, key, info)
        local defaultVal = zerohub.Values[key] or info.Value
        zerohub.Values[key] = defaultVal
        local ctrl = tab:Dropdown({
            Title = info.Title,
            Values = info.Values,
            Value = defaultVal,
            Callback = function(val)
                zerohub.Values[key] = val
                if InitializingUI then return end
                if info.Callback then
                    safeRun("Dropdown_" .. key, info.Callback, val)
                end
            end
        })
        zerohub.Controls["Dropdown_" .. key] = ctrl
        return ctrl
    end

    local function setToggleState(key, newState)
        zerohub.Toggles[key] = newState
        local ctrl = zerohub.Controls["Toggle_" .. key]
        if ctrl and ctrl.Set then
            pcall(function() ctrl:Set(newState) end)
        end
        refreshMobilePillColors()
    end

    createMobilePill("Menu", function()
        toggleMainWindowVisible()
    end)

    createMobilePill("Aim", function()
        setToggleState("Aimbot", not zerohub.Toggles.Aimbot)
    end)

    createMobilePill("Silent", function()
        setToggleState("SilentAim", not zerohub.Toggles.SilentAim)
    end)

    createMobilePill("ESP", function()
        local nextState = not (zerohub.Toggles.Chams or zerohub.Toggles.Box2D)
        setToggleState("Chams", nextState)
        setToggleState("Box2D", nextState)
    end)

    refreshMobilePillColors()

    local function copyToClipboard(str)
        local clip = setclipboard or toclipboard or set_clipboard or (type(Clipboard) == "table" and Clipboard.set)
        if type(clip) == "function" then
            return pcall(clip, tostring(str))
        end
        return false
    end

    ----------------------------------------------------------------------
    -- Dashboard
    ----------------------------------------------------------------------
    Tabs.Dashboard:Section({ Title = "Levian Hub" })

    Tabs.Dashboard:Button({
        Title = "Copy Discord",
        Callback = function()
            if copyToClipboard("https://discord.gg/Mc2YpMT2cF") then
                notify("Discord", "Copied invite link to clipboard")
            else
                notify("Clipboard", "Clipboard function not supported")
            end
        end
    })

    -- Floating Bar: callback dijalankan langsung (tidak lewat registerToggle) supaya tidak tertahan
    -- oleh InitializingUI. Langkahnya sama dengan registerToggle di Rivals.lua, hanya untuk toggle ini.
    zerohub.Controls.Toggle_MobileQuickBar = Tabs.Dashboard:Toggle({
        Title = "Floating Bar",
        Desc = "",
        Value = zerohub.Toggles.MobileQuickBar == true,
        Callback = function(state)
            zerohub.Toggles.MobileQuickBar = state
            MobileBar.Visible = state
            refreshMobilePillColors()
        end
    })

    Tabs.Dashboard:Section({ Title = "Server & Match Status" })

    local StatsCard = Tabs.Dashboard:Paragraph({
        Desc = string.format("Players: %d/%d  |  UniverseId: %d", #Players:GetPlayers(), Players.MaxPlayers, game.GameId)
    })

    Tabs.Dashboard:Button({
        Title = "Refresh Match Info",
        Callback = function()
            local fps = math.floor(Workspace:GetRealPhysicsFPS())
            local players = #Players:GetPlayers()
            StatsCard:SetDesc(string.format("Players: %d/%d  |  FPS: %d  |  UniverseId: %d", players, Players.MaxPlayers, fps, game.GameId))
        end
    })

    Tabs.Dashboard:Section({ Title = "Server Options" })

    Tabs.Dashboard:Button({
        Title = "Rejoin Server",
        Callback = function()
            pcall(function()
                TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer)
            end)
        end
    })

    Tabs.Dashboard:Button({
        Title = "Server Hop",
        Callback = function()
            task.spawn(function()
                local url = "https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/Public?sortOrder=Asc&limit=100"
                local body = universalHttpGet(url)
                local success, result = pcall(function()
                    return body and HttpService:JSONDecode(body)
                end)
                if success and result and type(result.data) == "table" then
                    for _, s in ipairs(result.data) do
                        if type(s) == "table" and s.playing and s.maxPlayers and s.playing < s.maxPlayers and s.id ~= game.JobId then
                            TeleportService:TeleportToPlaceInstance(game.PlaceId, s.id, LocalPlayer)
                            return
                        end
                    end
                end
                notify("Server Hop", "No other servers found")
            end)
        end
    })
    --==NPC / Bot==--
    Tabs.Combat:Section({ Title = "Targets" })

    registerToggle(Tabs.Combat, "NPCTarget", {
        Title = "Target NPC / Bot",
        Desc = "Include bots in aim, ESP, hitbox",
        Value = false,
    })

    --==Aimbot==--
    Tabs.Combat:Section({ Title = "Precision Aimbot" })

    local activeTouchCount = 0

    local function isAimKeyDown()
        local key = zerohub.AimbotKeyEnum
        if key == "MOBILE_TOUCH" then
            return activeTouchCount > 0 or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
        end
        if typeof(key) == "EnumItem" then
            if key.EnumType == Enum.UserInputType then
                return UserInputService:IsMouseButtonPressed(key) or (IsMobile and activeTouchCount > 0)
            elseif key.EnumType == Enum.KeyCode then
                return UserInputService:IsKeyDown(key)
            end
        end
        return IsMobile and activeTouchCount > 0
    end

    registerToggle(Tabs.Combat, "Aimbot", {
        Title = "Enable Aimbot",
        Desc = "",
        Value = false,
        Callback = function(state)
            if not state then
                LockedTargetPlayer = nil
            end
        end
    })

    registerToggle(Tabs.Combat, "AimbotAlwaysOn", {
        Title = "Always On",
        Desc = "Tracks opponents automatically",
        Value = IsMobile,
    })

    registerToggle(Tabs.Combat, "StickyAim", {
        Title = "Sticky Opponent Lock",
        Desc = "",
        Value = true,
    })

    registerDropdown(Tabs.Combat, "AimbotMethod", {
        Title = "Aimbot Method",
        Values = { "Camera", "Mouse (mousemoverel)" },
        Value = "Camera",
    })

    registerDropdown(Tabs.Combat, "AimbotKey", {
        Title = "Aimbot Activation Key",
        Values = {
            "Touch / Fire (Mobile)",
            "MouseButton2 (Right Click)",
            "MouseButton1 (Left Click)",
            "LeftShift",
            "LeftAlt",
            "E",
            "Q",
            "C",
        },
        Value = zerohub.Values.AimbotKey,
        Callback = function(val)
            zerohub.Values.AimbotKey = val
            zerohub.AimbotKeyEnum = AIM_KEY_MAP[val] or Enum.UserInputType.MouseButton2
        end
    })

    registerDropdown(Tabs.Combat, "AimbotPart", {
        Title = "Target Hitbox",
        Values = { "Head", "UpperTorso", "HumanoidRootPart", "Closest" },
        Value = "Head",
    })

    registerSlider(Tabs.Combat, "AimbotSmoothness", {
        Title = "Aimbot Smoothness",
        Desc = "0 = Fixed lock on target (no shake), 0.50 = Smooth legit assist",
        Step = 0.05,
        Value = { Min = 0.0, Max = 0.90, Default = 0.0 },
    })

    registerToggle(Tabs.Combat, "AimPrediction", {
        Title = "Velocity Prediction",
        Desc = "",
        Value = false,
    })

    registerSlider(Tabs.Combat, "PredictionAmount", {
        Title = "Prediction Factor",
        Desc = "Lead multiplier for moving opponents",
        Step = 0.01,
        Value = { Min = 0.02, Max = 0.35, Default = 0.12 },
    })

    registerSlider(Tabs.Combat, "AimbotFOV", {
        Title = "FOV Radius",
        Desc = "Targeting field of view radius in pixels",
        Step = 5,
        Value = { Min = 20, Max = 500, Default = 160 },
        Callback = function(val)
            FOVFrame.Size = UDim2.fromOffset(val * 2, val * 2)
        end
    })

    registerSlider(Tabs.Combat, "MaxAimDistance", {
        Title = "Max Target Distance (Studs)",
        Desc = "Maximum distance to lock onto opponents",
        Step = 50,
        Value = { Min = 100, Max = 2000, Default = 600 },
    })

    registerToggle(Tabs.Combat, "ShowFOV", {
        Title = "Show FOV Circle",
        Desc = "Draws the targeting radius ring on your screen",
        Value = false,
        Callback = function(state)
            FOVFrame.Visible = state
        end
    })

    Tabs.Combat:Section({ Title = "Target Checks & Max-Speed Triggerbot" })

    registerToggle(Tabs.Combat, "WallCheck", {
        Title = "Smart Wall / Visibility Check",
        Desc = "",
        Value = true,
    })

    registerToggle(Tabs.Combat, "SmartHitboxFallback", {
        Title = "Auto-Fallback to Visible Body Part",
        Desc = "Opponent Head is behind cover, aims at Chest/Torso",
        Value = true,
    })

    registerToggle(Tabs.Combat, "Triggerbot", {
        Title = "Max-Speed Triggerbot",
        Desc = "",
        Value = false,
        Callback = function(state)
            if not state then
                releaseTriggerHold()
            end
        end
    })

    registerSlider(Tabs.Combat, "TriggerDelay", {
        Title = "Triggerbot Delay (0 = Instant)",
        Desc = "0 = Fires as fast as the weapon allows",
        Step = 0.005,
        Value = { Min = 0.0, Max = 0.30, Default = 0.0 },
    })
    --==Silentaim==--
    Tabs.SilentAim:Section({ Title = "Full-Auto Silent Aim & Ragebot" })

    registerToggle(Tabs.SilentAim, "SilentAim", {
        Title = "Enable Silent Aim",
        Desc = "",
        Value = false,
    })

    registerToggle(Tabs.SilentAim, "Ragebot", {
        Title = "Auto-Shoot Ragebot",
        Desc = "Automatically locks and fires opponents",
        Value = false,
        Callback = function(state)
            if not state then
                releaseTriggerHold()
            end
        end
    })

    registerDropdown(Tabs.SilentAim, "SilentAimPart", {
        Title = "Silent Aim Target Part",
        Values = { "Head", "UpperTorso", "HumanoidRootPart", "Closest" },
        Value = "Head",
    })

    registerSlider(Tabs.SilentAim, "SilentHitChance", {
        Title = "Hit Chance (%)",
        Desc = "Probability that a shot redirects to the opponent",
        Step = 1,
        Value = { Min = 1, Max = 100, Default = 100 },
    })

    registerSlider(Tabs.SilentAim, "SilentHeadshotChance", {
        Title = "Headshot Chance (%)",
        Desc = "Chance to prioritize Head over body parts",
        Step = 1,
        Value = { Min = 0, Max = 100, Default = 90 },
    })

    registerToggle(Tabs.SilentAim, "Wallbang", {
        Title = "Ignore Wall Check",
        Desc = "aim to target behind thin cover",
        Value = false,
    })

    Tabs.SilentAim:Section({ Title = "Hitbox Expander" })

    local OriginalHitboxes = setmetatable({}, { __mode = "k" })

    local function restorePartHitbox(hrp)
        local orig = OriginalHitboxes[hrp]
        if orig and hrp and hrp.Parent then
            pcall(function()
                hrp.Size = orig.Size
                hrp.Transparency = orig.Transparency
                hrp.CanCollide = orig.CanCollide
            end)
        end
        OriginalHitboxes[hrp] = nil
    end
    NPC.RestoreHitbox = restorePartHitbox

    local function updateEnemyHitboxes()
        if not zerohub.Toggles.HitboxExpander then
            for hrp in pairs(OriginalHitboxes) do
                restorePartHitbox(hrp)
            end
            return
        end

        for _, p in ipairs(NPC.targets()) do
            if p ~= LocalPlayer then
                local hrp = getHRP(p)
                if hrp then
                    if not isTeammate(p) and isAlive(p) then
                        if not OriginalHitboxes[hrp] then
                            OriginalHitboxes[hrp] = {
                                Size = hrp.Size,
                                Transparency = hrp.Transparency,
                                CanCollide = hrp.CanCollide,
                            }
                        end
                        local sz = zerohub.Values.HitboxSize
                        hrp.Size = Vector3.new(sz, sz, sz)
                        hrp.Transparency = zerohub.Values.HitboxTransparency
                        hrp.CanCollide = false
                    elseif OriginalHitboxes[hrp] then
                        restorePartHitbox(hrp)
                    end
                end
            end
        end
    end

    registerToggle(Tabs.SilentAim, "HitboxExpander", {
        Title = "Hitbox Expander",
        Desc = "",
        Value = false,
        Callback = function()
            safeRun("HitboxUpdate", updateEnemyHitboxes)
        end
    })

    registerSlider(Tabs.SilentAim, "HitboxSize", {
        Title = "Hitbox Size",
        Desc = "Size in studs of expanded opponent hitboxes",
        Step = 0.5,
        Value = { Min = 2, Max = 18, Default = 7 },
        Callback = function()
            if zerohub.Toggles.HitboxExpander then
                safeRun("HitboxUpdate", updateEnemyHitboxes)
            end
        end
    })

    registerSlider(Tabs.SilentAim, "HitboxTransparency", {
        Title = "Hitbox Transparency",
        Desc = "Transparency of expanded hitboxes",
        Step = 0.05,
        Value = { Min = 0.1, Max = 1.0, Default = 0.65 },
        Callback = function()
            if zerohub.Toggles.HitboxExpander then
                safeRun("HitboxUpdate", updateEnemyHitboxes)
            end
        end
    })

    Tabs.SilentAim:Section({ Title = "Weapon & Melee" })

    registerToggle(Tabs.SilentAim, "NoRecoil", {
        Title = "No Recoil (Camera Stabilizer)",
        Desc = "Counteracts vertical weapon kickback while firing",
        Value = false,
    })

    ---------------------------------------------------------------------
    -- Visuals & ESP
    ----------------------------------------------------------------------
    Tabs.Visuals:Section({ Title = "Player ESP" })

    local ESPPool = {}
    local BoxPool = {}

    local function cleanupPlayerVisuals(player)
        local entry = ESPPool[player]
        if entry then
            if entry.Highlight then
                pcall(function()
                    entry.Highlight.Adornee = nil
                    entry.Highlight:Destroy()
                end)
            end
            if entry.Billboard then
                pcall(function()
                    entry.Billboard.Adornee = nil
                    entry.Billboard:Destroy()
                end)
            end
            ESPPool[player] = nil
        end
        local boxEntry = BoxPool[player]
        if boxEntry then
            for _, inst in pairs(boxEntry) do
                pcall(function() inst:Destroy() end)
            end
            BoxPool[player] = nil
        end
    end

    zerohub.Connections.PlayerRemoving = Players.PlayerRemoving:Connect(cleanupPlayerVisuals)
    NPC.VisualCleanup = cleanupPlayerVisuals

    local function syncPlayer3DESP(player)
        if player == LocalPlayer then return end
        local char = getChar(player)
        local head = char and char:FindFirstChild("Head")
        local alive = isAlive(player)
        local teammate = isTeammate(player)

        local entry = ESPPool[player]
        if not char or not char.Parent or not head or not head.Parent or not alive or teammate then
            if entry then
                if entry.Highlight and entry.Highlight.Parent then
                    entry.Highlight.Enabled = false
                    entry.Highlight.Adornee = nil
                end
                if entry.Billboard and entry.Billboard.Parent then
                    entry.Billboard.Enabled = false
                    entry.Billboard.Adornee = nil
                end
            end
            return
        end

        if not entry then
            entry = {}
            ESPPool[player] = entry
        end

        local col = zerohub.ESPColor

        if not ESPHolder or not ESPHolder.Parent or ESPHolder.Parent:IsA("LayerCollector") or ESPHolder.Parent:IsA("ScreenGui") then
            ESPHolder = Workspace:FindFirstChild("ESPContainer") or Instance.new("Folder")
            ESPHolder.Name = "ESPContainer"
            ESPHolder.Parent = Workspace
        end

        if zerohub.Toggles.Chams then
            if not entry.Highlight or not entry.Highlight.Parent then
                local hl = Instance.new("Highlight")
                hl.Name = "ZH_HL_" .. player.Name
                hl.FillTransparency = 0.45
                hl.OutlineTransparency = 0.05
                hl.OutlineColor = Color3.fromRGB(255, 255, 255)
                hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                hl.Parent = ESPHolder
                entry.Highlight = hl
            end
            if entry.Highlight.Adornee ~= char then
                entry.Highlight.Adornee = char
            end
            entry.Highlight.FillColor = col
            entry.Highlight.Enabled = true
        elseif entry.Highlight and entry.Highlight.Parent then
            entry.Highlight.Enabled = false
            entry.Highlight.Adornee = nil
        end

        if zerohub.Toggles.DistanceESP then
            if not entry.Billboard or not entry.Billboard.Parent then
                local bb = Instance.new("BillboardGui")
                bb.Name = "ZH_BB_" .. player.Name
                bb.Size = UDim2.new(0, 180, 0, 40)
                bb.StudsOffset = Vector3.new(0, 2.7, 0)
                bb.AlwaysOnTop = true

                local nameLabel = Instance.new("TextLabel")
                nameLabel.Name = "NameLabel"
                nameLabel.Size = UDim2.new(1, 0, 0.5, 0)
                nameLabel.BackgroundTransparency = 1
                nameLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
                nameLabel.TextStrokeTransparency = 0.15
                nameLabel.TextSize = 13
                nameLabel.Font = Enum.Font.GothamBold
                nameLabel.Text = player.DisplayName or player.Name
                nameLabel.Parent = bb

                local infoLabel = Instance.new("TextLabel")
                infoLabel.Name = "InfoLabel"
                infoLabel.Size = UDim2.new(1, 0, 0.5, 0)
                infoLabel.Position = UDim2.new(0, 0, 0.5, 0)
                infoLabel.BackgroundTransparency = 1
                infoLabel.TextColor3 = col
                infoLabel.TextStrokeTransparency = 0.15
                infoLabel.TextSize = 11
                infoLabel.Font = Enum.Font.Gotham
                infoLabel.Text = ""
                infoLabel.Parent = bb

                bb.Parent = ESPHolder
                entry.Billboard = bb
            end

            local bb = entry.Billboard
            if bb.Adornee ~= head then
                bb.Adornee = head
            end
            bb.Enabled = true

            local myHRP = getHRP()
            local tHRP = getHRP(player)
            local hum = getHum(player)
            local infoLabel = bb:FindFirstChild("InfoLabel")

            if myHRP and myHRP.Parent and tHRP and tHRP.Parent and infoLabel and infoLabel.Parent then
                local dist = math.floor((myHRP.Position - tHRP.Position).Magnitude)
                local hp = (hum and hum.Parent and hum.Health > 0) and math.floor(hum.Health) or 100
                local tool = char:FindFirstChildOfClass("Tool")
                local weaponText = (zerohub.Toggles.WeaponESP and tool) and (" [" .. tool.Name .. "]") or ""
                infoLabel.Text = string.format("%d HP  |  %dm%s", hp, math.floor(dist * 0.28), weaponText)
                infoLabel.TextColor3 = col
            end
        elseif entry.Billboard and entry.Billboard.Parent then
            entry.Billboard.Enabled = false
            entry.Billboard.Adornee = nil
        end
    end

    local function refreshAll3DESP()
        for _, p in ipairs(NPC.targets()) do
            syncPlayer3DESP(p)
        end
    end

    registerToggle(Tabs.Visuals, "Chams", {
        Title = "Player ESP",
        Desc = "",
        Value = false,
        Callback = function()
            safeRun("ChamsToggle", refreshAll3DESP)
        end
    })

    registerToggle(Tabs.Visuals, "Box2D", {
        Title = "Box ESP",
        Desc = "Draws 2D bounding boxes around opponents",
        Value = false,
    })

    registerToggle(Tabs.Visuals, "HealthBarESP", {
        Title = "ESP Health Bar",
        Desc = "",
        Value = false,
    })

    registerToggle(Tabs.Visuals, "Tracers", {
        Title = "Tracers",
        Desc = "",
        Value = false,
    })

    registerToggle(Tabs.Visuals, "OOFArrows", {
        Title = "Out-Of-FOV Indicators",
        Desc = "Markers pointing toward off-screen opponents",
        Value = false,
    })

    registerToggle(Tabs.Visuals, "DistanceESP", {
        Title = "ESP Name, HP & Weapon Tag",
        Desc = "Name, health, distance and weapon",
        Value = false,
        Callback = function()
            safeRun("DistESPToggle", refreshAll3DESP)
        end
    })

    registerToggle(Tabs.Visuals, "WeaponESP", {
        Title = "Show Equipped Weapon",
        Desc = "",
        Value = true,
    })

    registerDropdown(Tabs.Visuals, "ESPColorName", {
        Title = "ESP Accent Color",
        Values = { "Green", "Red", "Blue", "Purple", "White", "Yellow" },
        Value = "Green",
        Callback = function(val)
            zerohub.ESPColor = ESP_COLOR_MAP[val] or zerohub.ESPColor
            safeRun("ESPColorToggle", refreshAll3DESP)
        end
    })

    ----------------------------------------------------------------------
    -- World & View
    ----------------------------------------------------------------------
    Tabs.World:Section({ Title = "Camera & Viewmodel" })

    registerSlider(Tabs.World, "CustomFOV", {
        Title = "Field of View (FOV)",
        Step = 1,
        Value = { Min = 60, Max = 120, Default = 90 },
        Callback = function(val)
            local cam = getCam()
            if cam then cam.FieldOfView = val end
        end
    })

    registerToggle(Tabs.World, "LockFOV", {
        Title = "Lock Custom FOV",
        Desc = "Keeps sprinting/aiming from resetting FOV",
        Value = false,
    })

    registerToggle(Tabs.World, "ThirdPerson", {
        Title = "Third Person Mode",
        Desc = "Unlocks third-person camera zoom distance",
        Value = false,
        Callback = function(state)
            if not state then
                pcall(function()
                    LocalPlayer.CameraMaxZoomDistance = 0.5
                    LocalPlayer.CameraMinZoomDistance = 0.5
                    LocalPlayer.CameraMode = Enum.CameraMode.LockFirstPerson
                end)
            end
        end
    })

    registerSlider(Tabs.World, "ThirdPersonDist", {
        Title = "Third Person Distance",
        Step = 1,
        Value = { Min = 5, Max = 30, Default = 12 },
    })

    registerToggle(Tabs.World, "ViewmodelOffset", {
        Title = "Enable Viewmodel Offset",
        Desc = "Shifts your first-person weapon model XYZ",
        Value = false,
    })

    registerSlider(Tabs.World, "VMOffsetX", {
        Title = "Viewmodel Offset X",
        Step = 0.1,
        Value = { Min = -3.0, Max = 3.0, Default = 0 },
    })

    registerSlider(Tabs.World, "VMOffsetY", {
        Title = "Viewmodel Offset Y",
        Step = 0.1,
        Value = { Min = -3.0, Max = 3.0, Default = 0 },
    })

    registerSlider(Tabs.World, "VMOffsetZ", {
        Title = "Viewmodel Offset Z",
        Step = 0.1,
        Value = { Min = -3.0, Max = 3.0, Default = 0 },
    })

    Tabs.World:Section({ Title = "Environment & Crosshair" })

    registerToggle(Tabs.World, "Hitmarker2D", {
        Title = "Screen Hitmarkers",
        Desc = "Flashes a crisp hitmarker on target impact",
        Value = false,
    })

    registerToggle(Tabs.World, "HitSound", {
        Title = "Enable Custom Hit Sound",
        Desc = "Plays custom hitmarker audio when shooting",
        Value = false,
    })

    local hitSoundNames = {}
    for name in pairs(HIT_SOUNDS) do table.insert(hitSoundNames, name) end
    table.sort(hitSoundNames)

    registerDropdown(Tabs.World, "SelectedHitSound", {
        Title = "Select Hit Sound",
        Values = hitSoundNames,
        Value = "Rust Headshot",
    })

    registerSlider(Tabs.World, "HitSoundVolume", {
        Title = "Hit Sound Volume",
        Desc = "Volume level for custom hitmarker sounds",
        Step = 0.1,
        Value = { Min = 0.2, Max = 5.0, Default = 1.5 },
    })

    Tabs.World:Button({
        Title = "Preview Hit Sound",
        Desc = "Plays the selected hitmarker audio",
        Callback = function()
            local id = HIT_SOUNDS[zerohub.Values.SelectedHitSound] or 4764109000
            pcall(function()
                PooledHitSound.SoundId = "rbxassetid://" .. id
                PooledHitSound.Volume = zerohub.Values.HitSoundVolume
                PooledHitSound:Play()
            end)
        end
    })

    local origAmbient = Lighting.Ambient
    local origBrightness = Lighting.Brightness
    local origFogEnd = Lighting.FogEnd
    local origClockTime = Lighting.ClockTime

    registerToggle(Tabs.World, "Fullbright", {
        Title = "Fullbright",
        Desc = "Removes shadows and fog",
        Value = false,
        Callback = function(state)
            if state then
                Lighting.Ambient = Color3.fromRGB(210, 210, 210)
                Lighting.Brightness = 2.2
                Lighting.FogEnd = 100000
            else
                Lighting.Ambient = origAmbient
                Lighting.Brightness = origBrightness
                Lighting.FogEnd = origFogEnd
            end
        end
    })

    registerToggle(Tabs.World, "CustomTime", {
        Title = "Override Time of Day",
        Desc = "",
        Value = false,
        Callback = function(state)
            if state then
                Lighting.ClockTime = zerohub.Values.TimeOfDay
            else
                Lighting.ClockTime = origClockTime
            end
        end
    })

    registerSlider(Tabs.World, "TimeOfDay", {
        Title = "Time 0 = Midnight, 12 = Noon",
        Step = 1,
        Value = { Min = 0, Max = 24, Default = 12 },
        Callback = function(val)
            if zerohub.Toggles.CustomTime then
                Lighting.ClockTime = val
            end
        end
    })

    registerToggle(Tabs.World, "Crosshair", {
        Title = "Custom Crosshair",
        Desc = "Displays a static center crosshair overlay",
        Value = false,
        Callback = function(state)
            CrosshairHolder.Visible = state
        end
    })

    ----------------------------------------------------------------------
    -- Movement
    ----------------------------------------------------------------------
    Tabs.Movement:Section({ Title = "Speed & Jump" })

    registerToggle(Tabs.Movement, "SpeedBoost", {
        Title = "Speed Boost",
        Desc = "",
        Value = false,
    })

    registerSlider(Tabs.Movement, "SpeedBoost", {
        Title = "Speed Meter",
        Step = 0.1,
        Value = { Min = 0.2, Max = 4.5, Default = 1.4 },
    })

    registerToggle(Tabs.Movement, "JumpBoost", {
        Title = "Jump Boost",
        Desc = "",
        Value = false,
    })

    registerSlider(Tabs.Movement, "JumpBoost", {
        Title = "Jump Meter",
        Step = 2,
        Value = { Min = 45, Max = 140, Default = 60 },
    })

    registerToggle(Tabs.Movement, "InfJump", {
        Title = "Infinite Jump",
        Desc = "Allows jumping repeatedly in mid-air",
        Value = false,
    })

    registerToggle(Tabs.Movement, "BHop", {
        Title = "Auto Bunny Hop",
        Desc = "Hops on landing while holding Space",
        Value = false,
    })

    Tabs.Movement:Section({ Title = "Flight & Noclip" })

    registerToggle(Tabs.Movement, "Flight", {
        Title = "Fly (Zero-Drift CFrame)",
        Desc = "Flies in any camera direction, no vertical drift",
        Value = false,
    })

    registerSlider(Tabs.Movement, "FlySpeed", {
        Title = "Fly Speed",
        Step = 5,
        Value = { Min = 20, Max = 220, Default = 75 },
    })

    local CachedCollision = setmetatable({}, { __mode = "k" })

    local function restoreNoclipCollisions()
        for part, origCollide in pairs(CachedCollision) do
            if part and part.Parent then
                pcall(function() part.CanCollide = origCollide end)
            end
            CachedCollision[part] = nil
        end
    end

    registerToggle(Tabs.Movement, "Noclip", {
        Title = "Noclip",
        Desc = "Walk through walls and obstacles",
        Value = false,
        Callback = function(state)
            if not state then
                restoreNoclipCollisions()
            end
        end
    })

    registerToggle(Tabs.Movement, "Spinbot", {
        Title = "Spinbot / Anti-Aim",
        Desc = "",
        Value = false,
        Callback = function(state)
            local hum = getHum()
            if hum then
                pcall(function() hum.AutoRotate = not state end)
            end
        end
    })

    registerSlider(Tabs.Movement, "SpinSpeed", {
        Title = "Spinbot Speed",
        Desc = "Rotation degrees per frame",
        Step = 5,
        Value = { Min = 10, Max = 90, Default = 40 },
    })

    ----------------------------------------------------------------------
    -- Configs
    ----------------------------------------------------------------------

    local hasFileSystem = type(isfolder) == "function"
        and type(makefolder) == "function"
        and type(writefile) == "function"
        and type(readfile) == "function"
        and type(listfiles) == "function"

    local function ensureConfigDir()
        if hasFileSystem then
            pcall(function()
                if type(isfolder) == "function" and not isfolder("Levian Hub") then
                    makefolder("Levian Hub")
                end
                if not isfolder(zerohub.ConfigFolder) then
                    makefolder(zerohub.ConfigFolder)
                end
            end)
        end
    end

    local function getSavedConfigs()
        local list = { "default" }
        if hasFileSystem then
            pcall(function()
                ensureConfigDir()
                for _, file in ipairs(listfiles(zerohub.ConfigFolder)) do
                    local name = file:match("([^/\\]+)%.json$")
                    if name and name ~= "autoload" and not table.find(list, name) then
                        table.insert(list, name)
                    end
                end
            end)
        end
        table.sort(list)
        return list
    end

    local function serializeConfig()
        return HttpService:JSONEncode({
            Toggles = zerohub.Toggles,
            Values = zerohub.Values,
        })
    end

    local function applyConfigData(decoded)
        if type(decoded) ~= "table" then return false end
        InitializingUI = true
        if type(decoded.Values) == "table" then
            for k, v in pairs(decoded.Values) do
                zerohub.Values[k] = v
                local sCtrl = zerohub.Controls["Slider_" .. k]
                if sCtrl then
                    pcall(function() sCtrl:Set(v) end)
                end
                local dCtrl = zerohub.Controls["Dropdown_" .. k]
                if dCtrl then
                    pcall(function() dCtrl:Select(v) end)
                end
            end
        end
        if type(decoded.Toggles) == "table" then
            for k, v in pairs(decoded.Toggles) do
                if k ~= "TeamCheck" and k ~= "ESPTeamCheck" then
                    zerohub.Toggles[k] = v == true
                    local tCtrl = zerohub.Controls["Toggle_" .. k]
                    if tCtrl then
                        if tCtrl.Set then pcall(function() tCtrl:Set(v == true) end)
                        elseif tCtrl.SetValue then pcall(function() tCtrl:SetValue(v == true) end) end
                    end
                end
            end
        end
        -- Keep hidden team checks permanently active
        zerohub.Toggles.TeamCheck = true
        zerohub.Toggles.ESPTeamCheck = true
        InitializingUI = false
        zerohub.AimbotKeyEnum = AIM_KEY_MAP[zerohub.Values.AimbotKey] or Enum.UserInputType.MouseButton2
        zerohub.ESPColor = ESP_COLOR_MAP[zerohub.Values.ESPColorName] or zerohub.ESPColor
        if FOVFrame and FOVFrame.Parent then
            FOVFrame.Size = UDim2.fromOffset(zerohub.Values.AimbotFOV * 2, zerohub.Values.AimbotFOV * 2)
            FOVFrame.Visible = zerohub.Toggles.ShowFOV == true
        end
        if CrosshairHolder and CrosshairHolder.Parent then
            CrosshairHolder.Visible = zerohub.Toggles.Crosshair == true
        end
        if MobileBar and MobileBar.Parent then
            MobileBar.Visible = zerohub.Toggles.MobileQuickBar == true
        end
        refreshMobilePillColors()
        pcall(function()
            if zerohub.Toggles.Fullbright then
                Lighting.Ambient = Color3.fromRGB(210, 210, 210)
                Lighting.Brightness = 2.2
                Lighting.FogEnd = 100000
            else
                Lighting.Ambient = origAmbient
                Lighting.Brightness = origBrightness
                Lighting.FogEnd = origFogEnd
            end
            if zerohub.Toggles.CustomTime then
                Lighting.ClockTime = zerohub.Values.TimeOfDay
            else
                Lighting.ClockTime = origClockTime
            end
            if zerohub.Toggles.LockFOV then
                local cam = getCam()
                if cam and cam.Parent then cam.FieldOfView = zerohub.Values.CustomFOV end
            end
            if not zerohub.Toggles.Noclip then
                restoreNoclipCollisions()
            end
        end)
        pcall(updateEnemyHitboxes)
        pcall(refreshAll3DESP)
        return true
    end

    ----------------------------------------------------------------------
    -- Settings
    ----------------------------------------------------------------------
    -- [VW-UI-BEGIN]
    Tabs.Settings:Section({ Title = "Team Detect" })

    registerToggle(Tabs.Settings, "SmartTeam", {
        Title = "Smart Team Detect",
        Desc = "Learns your own team (Team, attributes, folders, tag colors) so teammates and allied bots are not targeted",
        Value = true,
        Callback = function()
            VW.refresh(true)
        end,
    })

    registerToggle(Tabs.Settings, "TeamBodyColor", {
        Title = "Team via Body Color",
        Desc = "Use body color as a team signal. Enable only if body color = team color",
        Value = false,
        Callback = function()
            VW.refresh(true)
        end,
    })
    -- [VW-UI-END]

    Tabs.Settings:Section({ Title = "Script Session" })

    -- Auto Execute & Auto Minimize (disimpan di Levian Hub/voxelwars_session.json)
    local SESSION_DIR = "Levian Hub"
    local SESSION_FILE = SESSION_DIR .. "/voxelwars_session.json"
    local canSessionFS = type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function"
    local AUTOEXEC_SOURCE = 'local ok, src = pcall(game.HttpGet, game, "https://raw.githubusercontent.com/PanX77/Levian/refs/heads/main/VoxelWars.lua") local fn = ok and type(src) == "string" and loadstring(src) if fn then fn() else warn("[LevianHub] Auto Execute: failed to load VoxelWars.lua (" .. tostring(src):sub(1, 80) .. ")") end' -- ganti jika URL script berbeda
    local queueTeleport = queue_on_teleport or (syn and syn.queue_on_teleport) or (fluxus and fluxus.queue_on_teleport)
    local autoExecQueued = false

    local function saveSessionSettings()
        if not canSessionFS then return end
        pcall(function()
            if type(makefolder) == "function" and type(isfolder) == "function" and not isfolder(SESSION_DIR) then
                makefolder(SESSION_DIR)
            end
            writefile(SESSION_FILE, HttpService:JSONEncode({
                AutoExecute = zerohub.Toggles.AutoExecute == true,
                AutoMinimize = zerohub.Toggles.AutoMinimize == true,
            }))
        end)
    end

    if canSessionFS then
        pcall(function()
            if isfile(SESSION_FILE) then
                local saved = HttpService:JSONDecode(readfile(SESSION_FILE))
                zerohub.Toggles.AutoExecute = saved.AutoExecute == true
                zerohub.Toggles.AutoMinimize = saved.AutoMinimize == true
            end
        end)
    end

    zerohub.Connections.AutoExecTeleport = LocalPlayer.OnTeleport:Connect(function(state)
        if autoExecQueued or not zerohub.Toggles.AutoExecute then return end
        if state == Enum.TeleportState.Started or state == Enum.TeleportState.InProgress then
            if type(queueTeleport) == "function" then
                autoExecQueued = pcall(queueTeleport, AUTOEXEC_SOURCE)
            end
        end
    end)

    registerToggle(Tabs.Settings, "AutoExecute", {
        Title = "Auto Execute",
        Desc = "",
        Value = false,
        Callback = function(state)
            saveSessionSettings()
            if state and type(queueTeleport) ~= "function" then
                notify("Auto Execute", "This executor does not support queue_on_teleport")
            end
        end
    })

    registerToggle(Tabs.Settings, "AutoMinimize", {
        Title = "Auto Minimize",
        Desc = "",
        Value = false,
        Callback = function()
            saveSessionSettings()
        end
    })

    zerohub.Connections.CameraWatch = Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
        for _, entry in pairs(ESPPool) do
            if entry.Highlight and entry.Highlight.Parent then entry.Highlight.Adornee = nil end
            if entry.Billboard and entry.Billboard.Parent then entry.Billboard.Adornee = nil end
        end
    end)

    zerohub.Connections.LocalCharWatch = LocalPlayer.CharacterAdded:Connect(function()
        LockedTargetPlayer = nil
        releaseTriggerHold()
        for _, entry in pairs(ESPPool) do
            if entry.Highlight and entry.Highlight.Parent then entry.Highlight.Adornee = nil end
            if entry.Billboard and entry.Billboard.Parent then entry.Billboard.Adornee = nil end
        end
    end)

    local function getOrCreateBoxEntry(player)
        local entry = BoxPool[player]
        if entry then return entry end

        if not BoxHolder or not BoxHolder.Parent then
            BoxHolder = Instance.new("Folder")
            BoxHolder.Name = "BoxContainer"
            BoxHolder.Parent = OverlayGui
        end

        local box = Instance.new("Frame")
        box.BackgroundTransparency = 1
        box.Visible = false
        box.Parent = BoxHolder

        local stroke = Instance.new("UIStroke")
        stroke.Thickness = 1.5
        stroke.Color = zerohub.ESPColor
        stroke.Parent = box

        local hpBg = Instance.new("Frame")
        hpBg.BorderSizePixel = 0
        hpBg.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
        hpBg.Visible = false
        hpBg.Parent = BoxHolder

        local hpFill = Instance.new("Frame")
        hpFill.BorderSizePixel = 0
        hpFill.BackgroundColor3 = Color3.fromRGB(0, 255, 100)
        hpFill.AnchorPoint = Vector2.new(0, 1)
        hpFill.Position = UDim2.fromScale(0, 1)
        hpFill.Size = UDim2.fromScale(1, 1)
        hpFill.Parent = hpBg

        local tracer = Instance.new("Frame")
        tracer.BorderSizePixel = 0
        tracer.AnchorPoint = Vector2.new(0.5, 0.5)
        tracer.Visible = false
        tracer.Parent = BoxHolder

        local oof = Instance.new("Frame")
        oof.BorderSizePixel = 0
        oof.AnchorPoint = Vector2.new(0.5, 0.5)
        oof.Size = UDim2.fromOffset(9, 9)
        oof.Visible = false
        oof.Parent = BoxHolder
        local oofCorner = Instance.new("UICorner")
        oofCorner.CornerRadius = UDim.new(1, 0)
        oofCorner.Parent = oof

        entry = {
            Box = box,
            Stroke = stroke,
            HPBg = hpBg,
            HPFill = hpFill,
            Tracer = tracer,
            OOF = oof,
        }
        BoxPool[player] = entry
        return entry
    end

    local lastTriggerTime = 0
    local lastSlowTick = tick()
    local lastLookVec = Vector3.new(0, 0, -1)
    local rainbowHue = 0

    local function performSilentAimRedirect()
        local cam = getCam()
        if not cam or not cam.Parent then return false end
        if math.random(1, 100) <= zerohub.Values.SilentHitChance then
            local pref = (math.random(1, 100) <= zerohub.Values.SilentHeadshotChance) and "Head" or zerohub.Values.SilentAimPart
            local targetPlr, targetPart = getClosestTarget(zerohub.Values.AimbotFOV, pref, not zerohub.Toggles.Wallbang, true)
            if targetPart and targetPart.Parent and cam and cam.Parent then
                local aimPos = getPredictedAimPosition(targetPart, targetPlr)
                local diff = aimPos - cam.CFrame.Position
                if diff.Magnitude > 0.1 then
                    local newCF = CFrame.new(cam.CFrame.Position, aimPos)
                    if newCF.X == newCF.X and newCF.Y == newCF.Y and newCF.Z == newCF.Z then
                        cam.CFrame = newCF
                        playHitFeedback(aimPos)
                        return true
                    end
                end
            end
        end
        return false
    end

    local function stepMaxSpeedTriggerbot()
        if not zerohub.Toggles.Triggerbot then return end
        local delayVal = tonumber(zerohub.Values.TriggerDelay) or 0
        if delayVal > 0 and (os.clock() - lastTriggerTime) < delayVal then
            return
        end
        local hitPlayer, hitPos = getCrosshairOpponentHit()
        if hitPlayer then
            lastTriggerTime = os.clock()
            fireWeaponMaxSpeed()
            if hitPos then
                playHitFeedback(hitPos)
            end
        elseif not zerohub.Toggles.Ragebot then
            releaseTriggerHold()
        end
    end

    zerohub.Connections.ShotHook = UserInputService.InputBegan:Connect(function(input, gpe)
        if input.UserInputType == Enum.UserInputType.Touch then
            local pt = Vector2.new(input.Position.X, input.Position.Y)
            if isPointInMobileBar(pt) then
                return
            end
            activeTouchCount += 1
        elseif gpe then
            return
        end

        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            if zerohub.Toggles.SilentAim then
                safeRun("SILENT_AIM_SHOT", performSilentAimRedirect)
            end
        end
    end)

    zerohub.Connections.TouchEndHook = UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.Touch then
            activeTouchCount = math.max(0, activeTouchCount - 1)
        end
    end)

    zerohub.Connections.MainRender = RunService.RenderStepped:Connect(function(dt)
        zerohub.FrameCount += 1
        local cam = getCam()
        if not cam or not cam.Parent then return end

        safeRun("RENDER_HUD", function()
            local refPos = getAimReferencePoint()
            if zerohub.Toggles.ShowFOV and FOVFrame and FOVFrame.Parent then
                FOVFrame.Position = UDim2.fromOffset(refPos.X, refPos.Y)
            end
            if zerohub.Toggles.Crosshair and CrosshairHolder and CrosshairHolder.Parent then
                CrosshairHolder.Position = UDim2.fromOffset(refPos.X, refPos.Y)
            end
            if zerohub.Toggles.LockFOV and cam and cam.Parent then
                cam.FieldOfView = zerohub.Values.CustomFOV
            end
            if zerohub.Toggles.ThirdPerson and LocalPlayer then
                pcall(function()
                    LocalPlayer.CameraMode = Enum.CameraMode.Classic
                    local dist = zerohub.Values.ThirdPersonDist
                    if LocalPlayer.CameraMaxZoomDistance < dist then
                        LocalPlayer.CameraMaxZoomDistance = dist
                        LocalPlayer.CameraMinZoomDistance = dist
                    else
                        LocalPlayer.CameraMinZoomDistance = dist
                        LocalPlayer.CameraMaxZoomDistance = dist
                    end
                end)
            end
        end)

        if zerohub.Toggles.ViewmodelOffset then
            safeRun("RENDER_VM_OFFSET", function()
                local vmFolder = Workspace:FindFirstChild("ViewModels")
                if vmFolder and vmFolder.Parent then
                    local offsetCF = CFrame.new(zerohub.Values.VMOffsetX, zerohub.Values.VMOffsetY, zerohub.Values.VMOffsetZ)
                    for _, vm in ipairs(vmFolder:GetChildren()) do
                        if vm:IsA("Model") and vm.Parent and vm.PrimaryPart and vm.PrimaryPart.Parent then
                            vm.PrimaryPart.CFrame = vm.PrimaryPart.CFrame * offsetCF
                        end
                    end
                end
            end)
        end

        if zerohub.Toggles.RainbowVM then
            safeRun("RENDER_RAINBOW_VM", function()
                rainbowHue = (rainbowHue + dt * 0.35) % 1
                local col = Color3.fromHSV(rainbowHue, 1, 1)
                local vmFolder = Workspace:FindFirstChild("ViewModels")
                if vmFolder and vmFolder.Parent then
                    for _, vm in ipairs(vmFolder:GetChildren()) do
                        styleModelParts(vm, col, Enum.Material.Neon)
                    end
                end
            end)
        end

        local aimbotLockedThisFrame = false

        if zerohub.Toggles.Aimbot and (zerohub.Toggles.AimbotAlwaysOn or isAimKeyDown()) then
            safeRun("RENDER_AIMBOT", function()
                if not cam or not cam.Parent then return end
                local refPos = getAimReferencePoint()
                local targetPlr, targetPart = getClosestTarget(zerohub.Values.AimbotFOV, zerohub.Values.AimbotPart, zerohub.Toggles.WallCheck, true)
                if targetPart and targetPart.Parent and cam and cam.Parent then
                    local aimPos = getPredictedAimPosition(targetPart, targetPlr)
                    local smooth = tonumber(zerohub.Values.AimbotSmoothness) or 0

                    if zerohub.Values.AimbotMethod == "Mouse (mousemoverel)" and type(mousemoverel) == "function" and not IsMobile then
                        local sp, onScreen = cam:WorldToViewportPoint(aimPos)
                        if onScreen and sp.Z > 0 then
                            local alpha = (smooth <= 0.01) and 0.9 or math.clamp(1 - math.pow(smooth, dt * 60), 0.08, 1)
                            pcall(mousemoverel, (sp.X - refPos.X) * alpha, (sp.Y - refPos.Y) * alpha)
                            aimbotLockedThisFrame = true
                        end
                    else
                        local diff = aimPos - cam.CFrame.Position
                        if diff.Magnitude > 0.1 then
                            local newCF = CFrame.new(cam.CFrame.Position, aimPos)
                            if newCF.X == newCF.X and newCF.Y == newCF.Y and newCF.Z == newCF.Z then
                                if smooth <= 0.01 then
                                    cam.CFrame = newCF
                                else
                                    local alpha = math.clamp(1 - math.pow(smooth, dt * 60), 0.08, 1)
                                    cam.CFrame = cam.CFrame:Lerp(newCF, alpha)
                                end
                                aimbotLockedThisFrame = true
                                lastLookVec = cam.CFrame.LookVector
                            end
                        end
                    end
                end
            end)
        else
            LockedTargetPlayer = nil
        end

        if zerohub.Toggles.SilentAim and not aimbotLockedThisFrame then
            if UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
                safeRun("RENDER_SILENT_AUTO", function()
                    if performSilentAimRedirect() then
                        aimbotLockedThisFrame = true
                    end
                end)
            end
        end

        if zerohub.Toggles.NoRecoil and not aimbotLockedThisFrame then
            safeRun("RENDER_NORECOIL", function()
                if not cam or not cam.Parent then return end
                if UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
                    local curCF = cam.CFrame
                    local dy = curCF.LookVector.Y - lastLookVec.Y
                    if dy > 0.004 and dy < 0.09 then
                        cam.CFrame = curCF * CFrame.Angles(-dy * 0.72, 0, 0)
                    end
                end
                if cam and cam.Parent then
                    lastLookVec = cam.CFrame.LookVector
                end
            end)
        elseif cam and cam.Parent then
            lastLookVec = cam.CFrame.LookVector
        end

        if zerohub.Toggles.Ragebot then
            safeRun("RENDER_RAGEBOT", function()
                if not cam or not cam.Parent then return end
                local pref = (math.random(1, 100) <= zerohub.Values.SilentHeadshotChance) and "Head" or zerohub.Values.SilentAimPart
                local targetPlr, targetPart = getClosestTarget(zerohub.Values.AimbotFOV, pref, not zerohub.Toggles.Wallbang, true)
                if targetPart and targetPart.Parent and cam and cam.Parent then
                    local aimPos = getPredictedAimPosition(targetPart, targetPlr)
                    local diff = aimPos - cam.CFrame.Position
                    if diff.Magnitude > 0.1 then
                        local newCF = CFrame.new(cam.CFrame.Position, aimPos)
                        if newCF.X == newCF.X and newCF.Y == newCF.Y and newCF.Z == newCF.Z then
                            cam.CFrame = newCF
                        end
                    end
                    fireWeaponMaxSpeed()
                    playHitFeedback(aimPos)
                elseif not zerohub.Toggles.Triggerbot then
                    releaseTriggerHold()
                end
            end)
        end

        if zerohub.Toggles.Triggerbot then
            safeRun("RENDER_TRIGGERBOT", stepMaxSpeedTriggerbot)
        end

        if zerohub.Toggles.RainbowVM then
            safeRun("RENDER_RAINBOW_VM", function()
                rainbowHue = (rainbowHue + dt * 0.35) % 1
                local col = Color3.fromHSV(rainbowHue, 1, 1)
                local vmFolder = Workspace:FindFirstChild("ViewModels")
                if vmFolder and vmFolder.Parent then
                    for _, vm in ipairs(vmFolder:GetChildren()) do
                        styleModelParts(vm, col, Enum.Material.Neon)
                    end
                end
            end)
        end

        safeRun("RENDER_ESP_2D", function()
            if not cam or not cam.Parent then return end
            local vp = cam.ViewportSize
            if vp.X <= 1 or vp.Y <= 1 then return end
            local want2D = zerohub.Toggles.Box2D or zerohub.Toggles.HealthBarESP or zerohub.Toggles.Tracers or zerohub.Toggles.OOFArrows
            local center = vp / 2

            for _, p in ipairs(NPC.targets()) do
                if p ~= LocalPlayer then
                    if want2D then
                        local entry = getOrCreateBoxEntry(p)
                        local valid = isAlive(p) and not isTeammate(p)
                        if valid then
                            local char = getChar(p)
                            local hrp = getHRP(p)
                            local head = char and char:FindFirstChild("Head")
                            local hum = getHum(p)
                            if char and char.Parent and hrp and hrp.Parent and head and head.Parent and cam and cam.Parent then
                                local rootPos, onScreen = cam:WorldToViewportPoint(hrp.Position)
                                local topPos = cam:WorldToViewportPoint(head.Position + Vector3.new(0, 0.65, 0))
                                local botPos = cam:WorldToViewportPoint(hrp.Position - Vector3.new(0, 3.0, 0))
                                local col = zerohub.ESPColor

                                if onScreen and rootPos.Z > 0 and topPos.Z > 0 and botPos.Z > 0 then
                                    if entry.OOF and entry.OOF.Parent then entry.OOF.Visible = false end
                                    local h = math.clamp(math.abs(botPos.Y - topPos.Y), 10, 2000)
                                    local w = math.clamp(h * 0.6, 6, 1200)
                                    local bx = rootPos.X - w / 2
                                    local by = topPos.Y

                                    if zerohub.Toggles.Box2D and entry.Box and entry.Box.Parent then
                                        entry.Box.Visible = true
                                        entry.Box.Position = UDim2.fromOffset(bx, by)
                                        entry.Box.Size = UDim2.fromOffset(w, h)
                                        if entry.Stroke and entry.Stroke.Parent then
                                            entry.Stroke.Color = col
                                        end
                                    elseif entry.Box and entry.Box.Parent then
                                        entry.Box.Visible = false
                                    end

                                    if zerohub.Toggles.HealthBarESP and hum and hum.Parent and entry.HPBg and entry.HPBg.Parent then
                                        local maxHp = (hum.MaxHealth > 0 and hum.MaxHealth) or 100
                                        local pct = math.clamp(hum.Health / maxHp, 0, 1)
                                        entry.HPBg.Visible = true
                                        entry.HPBg.Position = UDim2.fromOffset(bx - 5, by)
                                        entry.HPBg.Size = UDim2.fromOffset(3, h)
                                        if entry.HPFill and entry.HPFill.Parent then
                                            entry.HPFill.Size = UDim2.fromScale(1, pct)
                                            entry.HPFill.BackgroundColor3 = Color3.fromHSV(pct * 0.33, 1, 1)
                                        end
                                    elseif entry.HPBg and entry.HPBg.Parent then
                                        entry.HPBg.Visible = false
                                    end

                                    if zerohub.Toggles.Tracers and entry.Tracer and entry.Tracer.Parent then
                                        local from = Vector2.new(center.X, vp.Y)
                                        local to = Vector2.new(rootPos.X, botPos.Y)
                                        local delta = to - from
                                        local mid = (from + to) / 2
                                        entry.Tracer.Visible = true
                                        entry.Tracer.BackgroundColor3 = col
                                        entry.Tracer.Position = UDim2.fromOffset(mid.X, mid.Y)
                                        entry.Tracer.Size = UDim2.fromOffset(delta.Magnitude, 1.3)
                                        entry.Tracer.Rotation = math.deg(math.atan2(delta.Y, delta.X))
                                    elseif entry.Tracer and entry.Tracer.Parent then
                                        entry.Tracer.Visible = false
                                    end
                                else
                                    if entry.Box and entry.Box.Parent then entry.Box.Visible = false end
                                    if entry.HPBg and entry.HPBg.Parent then entry.HPBg.Visible = false end
                                    if entry.Tracer and entry.Tracer.Parent then entry.Tracer.Visible = false end
                                    if zerohub.Toggles.OOFArrows and entry.OOF and entry.OOF.Parent and cam and cam.Parent then
                                        local rel = cam.CFrame:PointToObjectSpace(hrp.Position)
                                        local screenY = (rel.Z > 0) and rel.Z or -rel.Y
                                        local angle = math.atan2(screenY, rel.X)
                                        local pos = center + Vector2.new(math.cos(angle) * 170, math.sin(angle) * 170)
                                        entry.OOF.Visible = true
                                        entry.OOF.BackgroundColor3 = col
                                        entry.OOF.Position = UDim2.fromOffset(pos.X, pos.Y)
                                    elseif entry.OOF and entry.OOF.Parent then
                                        entry.OOF.Visible = false
                                    end
                                end
                            else
                                if entry.Box and entry.Box.Parent then entry.Box.Visible = false end
                                if entry.HPBg and entry.HPBg.Parent then entry.HPBg.Visible = false end
                                if entry.Tracer and entry.Tracer.Parent then entry.Tracer.Visible = false end
                                if entry.OOF and entry.OOF.Parent then entry.OOF.Visible = false end
                            end
                        else
                            if entry.Box and entry.Box.Parent then entry.Box.Visible = false end
                            if entry.HPBg and entry.HPBg.Parent then entry.HPBg.Visible = false end
                            if entry.Tracer and entry.Tracer.Parent then entry.Tracer.Visible = false end
                            if entry.OOF and entry.OOF.Parent then entry.OOF.Visible = false end
                        end
                    elseif BoxPool[p] then
                        local entry = BoxPool[p]
                        if entry.Box and entry.Box.Parent then entry.Box.Visible = false end
                        if entry.HPBg and entry.HPBg.Parent then entry.HPBg.Visible = false end
                        if entry.Tracer and entry.Tracer.Parent then entry.Tracer.Visible = false end
                        if entry.OOF and entry.OOF.Parent then entry.OOF.Visible = false end
                    end
                end
            end
        end)

        if (tick() - lastSlowTick) >= 0.3 then
            lastSlowTick = tick()
            safeRun("SLOW_TICK_ESP3D", function()
                if zerohub.Toggles.Chams or zerohub.Toggles.DistanceESP then
                    for _, p in ipairs(NPC.targets()) do
                        syncPlayer3DESP(p)
                    end
                else
                    for _, entry in pairs(ESPPool) do
                        if entry.Highlight and entry.Highlight.Parent then
                            entry.Highlight.Enabled = false
                            entry.Highlight.Adornee = nil
                        end
                        if entry.Billboard and entry.Billboard.Parent then
                            entry.Billboard.Enabled = false
                            entry.Billboard.Adornee = nil
                        end
                    end
                end
                updateEnemyHitboxes()
                if zerohub.Toggles.AutoWrap and not zerohub.Toggles.RainbowVM then
                    applyViewmodelWrap(zerohub.Values.SelectedWrap)
                end
            end)
        end
    end)

    zerohub.Connections.MainHeartbeat = RunService.Heartbeat:Connect(function(dt)
        if zerohub.Toggles.Triggerbot then
            safeRun("HEARTBEAT_TRIGGERBOT", stepMaxSpeedTriggerbot)
        end

        safeRun("HEARTBEAT_MOVEMENT", function()
            local cam = getCam()
            local hrp = getHRP()
            local hum = getHum()
            local char = getChar()
            if not cam or not cam.Parent or not hrp or not hrp.Parent or not hum or not hum.Parent or not char or not char.Parent then
                return
            end

            if zerohub.Toggles.Flight then
                local dir = Vector3.zero
                if UserInputService:IsKeyDown(Enum.KeyCode.W) then dir += cam.CFrame.LookVector end
                if UserInputService:IsKeyDown(Enum.KeyCode.S) then dir -= cam.CFrame.LookVector end
                if UserInputService:IsKeyDown(Enum.KeyCode.D) then dir += cam.CFrame.RightVector end
                if UserInputService:IsKeyDown(Enum.KeyCode.A) then dir -= cam.CFrame.RightVector end
                if UserInputService:IsKeyDown(Enum.KeyCode.Space) then dir += Vector3.new(0, 1, 0) end
                if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then dir -= Vector3.new(0, 1, 0) end
                if IsMobile and hum.MoveDirection.Magnitude > 0 then
                    dir += Vector3.new(hum.MoveDirection.X, cam.CFrame.LookVector.Y, hum.MoveDirection.Z)
                end
                if dir.Magnitude > 0 and hrp and hrp.Parent then
                    hrp.CFrame = hrp.CFrame + (dir.Unit * zerohub.Values.FlySpeed * dt)
                end
                if hrp and hrp.Parent then
                    hrp.AssemblyLinearVelocity = Vector3.zero
                end
            elseif zerohub.Toggles.SpeedBoost and hum and hum.Parent and hrp and hrp.Parent and hum.MoveDirection.Magnitude > 0 then
                hrp.CFrame = hrp.CFrame + (hum.MoveDirection * zerohub.Values.SpeedBoost * dt * 24)
            end

            if zerohub.Toggles.Spinbot and hrp and hrp.Parent then
                hrp.CFrame = hrp.CFrame * CFrame.Angles(0, math.rad(zerohub.Values.SpinSpeed), 0)
            end

            if zerohub.Toggles.BHop and hum and hum.Parent and (UserInputService:IsKeyDown(Enum.KeyCode.Space) or (IsMobile and hum.MoveDirection.Magnitude > 0.5)) then
                if hum.FloorMaterial ~= Enum.Material.Air then
                    hum:ChangeState(Enum.HumanoidStateType.Jumping)
                end
            end

            if zerohub.Toggles.AutoParry and hrp and hrp.Parent then
                for _, enemy in ipairs(Players:GetPlayers()) do
                    if enemy ~= LocalPlayer and not isTeammate(enemy) and isAlive(enemy) then
                        local eHRP = getHRP(enemy)
                        if eHRP and eHRP.Parent and hrp and hrp.Parent then
                            local toEnemy = hrp.Position - eHRP.Position
                            local dist = toEnemy.Magnitude
                            if dist > 0.05 and dist < 65 then
                                local lookToMe = toEnemy.Unit:Dot(eHRP.CFrame.LookVector)
                                if lookToMe > 0.92 then
                                    triggerSecondaryAction()
                                    break
                                end
                            end
                        end
                    end
                end
            end
        end)
    end)

    zerohub.Connections.MainStepped = RunService.Stepped:Connect(function()
        if zerohub.Toggles.Noclip then
            safeRun("STEPPED_NOCLIP", function()
                local char = getChar()
                if char and char.Parent then
                    for _, part in ipairs(char:GetChildren()) do
                        if part:IsA("BasePart") and part.Parent and part.CanCollide then
                            if CachedCollision[part] == nil then
                                CachedCollision[part] = part.CanCollide
                            end
                            part.CanCollide = false
                        end
                    end
                end
            end)
        end
    end)

    zerohub.Connections.MainJump = UserInputService.JumpRequest:Connect(function()
        if zerohub.Toggles.InfJump or zerohub.Toggles.JumpBoost then
            safeRun("JUMP_REQUEST", function()
                local hrp = getHRP()
                local hum = getHum()
                if not hrp or not hrp.Parent or not hum or not hum.Parent then return end
                if zerohub.Toggles.InfJump then
                    local v = hrp.AssemblyLinearVelocity
                    hrp.AssemblyLinearVelocity = Vector3.new(v.X, zerohub.Values.JumpBoost, v.Z)
                elseif zerohub.Toggles.JumpBoost and hum.FloorMaterial ~= Enum.Material.Air then
                    local v = hrp.AssemblyLinearVelocity
                    hrp.AssemblyLinearVelocity = Vector3.new(v.X, zerohub.Values.JumpBoost, v.Z)
                end
            end)
        end
    end)

    logEvent( "Levian Hub | VoxelWars loaded", zerohub.Version)
    notify("Levian Hub", "VoxelWars loaded (" .. (IsMobile and "Mobile" or "PC") .. ")", Minimize)

    if zerohub.Toggles.AutoMinimize then
        task.delay(1, function()
            pcall(function()
                Window.SetVisible(false)
                notify("Levian Hub", Minimize)
            end)
        end)
    end
