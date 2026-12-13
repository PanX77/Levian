--[[
    Levian Hub - Tower Defense (universal + Spy bawaan)
    UI  : LevianUI.lua
    Cara kerja: tab "Spy" menangkap remote game (FireServer/InvokeServer).
    Tiap aksi (Claim, Summon, Join, Next, Place, Upgrade, dst) cukup di-"Learn"
    sekali -> script mengingat remote + argumennya, lalu semua toggle memakainya.
    Kalau belum di-learn, script mencoba menekan tombol GUI game berdasarkan teksnya.
]]

---------------------------------------------------------------- KONFIGURASI
local UI_URL       = "https://raw.githubusercontent.com/PanX77/Levian/refs/heads/main/LevianUI.lua"
local DISCORD_LINK = "https://discord.gg/Mc2YpMT2cF"
local LOBBY_ID     = 108533757090220
local GAME_ID      = 123516946198836
local SCRIPT_URL   = "https://raw.githubusercontent.com/PanX77/Levian/refs/heads/main/loader.lua" -- dijalankan ulang setelah teleport
local EVENT_ID     = "elf" -- nama event aktif (argumen ke-4 LobbySetMap)

---------------------------------------------------------------- SERVICES
local Players         = game:GetService("Players")
local HttpService     = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local GuiService      = game:GetService("GuiService")
local CoreGui         = game:GetService("CoreGui")
local VirtualUser     = game:GetService("VirtualUser")
local VIM
pcall(function() VIM = game:GetService("VirtualInputManager") end)
local LP = Players.LocalPlayer
local unpack = table.unpack or unpack

if not game:IsLoaded() then game.Loaded:Wait() end

local Library = loadstring(game:HttpGet(UI_URL))()

---------------------------------------------------------------- FILE & CONFIG
local ROOT        = "Levian Hub/GTD"
local MACRO_DIR   = ROOT .. "/Macros"
local CONFIG_FILE = ROOT .. "/config.json"
local hasFS = type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function"

pcall(function()
    if makefolder then
        if not isfolder("Levian Hub") then makefolder("Levian Hub") end
        if not isfolder(ROOT) then makefolder(ROOT) end
        if not isfolder(MACRO_DIR) then makefolder(MACRO_DIR) end
    end
end)

local Config = {
    Delay = 2, Flags = {}, Learned = {}, FarmKeys = "farm,bank,cash,money,gold,eco,mine,tomato,plant",
    ScriptUrl = SCRIPT_URL, Blocked = "", Macro = nil, LoopDelay = 30, LobbyPlaceId = nil, Buttons = {},
}
if hasFS and isfile(CONFIG_FILE) then
    local ok, data = pcall(function() return HttpService:JSONDecode(readfile(CONFIG_FILE)) end)
    if ok and type(data) == "table" then
        for k, v in pairs(data) do Config[k] = v end
    end
end
if type(Config.Flags) ~= "table" then Config.Flags = {} end
if type(Config.Learned) ~= "table" then Config.Learned = {} end
if type(Config.Buttons) ~= "table" then Config.Buttons = {} end
Config.LobbyPlaceId = LOBBY_ID
Config.ClickMode = Config.ClickMode or "Auto"
Config.PadSuffix = {} -- tidak dipakai lagi (remote ditentukan dari atribut LobbyId)
if Config.AutoUnits == "unit_tomato_plant" then Config.AutoUnits = "" end -- default lama; kosong = semua slot
if Config.ScriptUrl == nil or Config.ScriptUrl == "" then Config.ScriptUrl = SCRIPT_URL end
local Flags = Config.Flags

local saving = false
local function saveConfig()
    if not hasFS or saving then return end
    saving = true
    task.delay(1, function()
        saving = false
        pcall(function() writefile(CONFIG_FILE, HttpService:JSONEncode(Config)) end)
    end)
end

---------------------------------------------------------------- UTIL
local function notify(title, desc, t)
    pcall(function() Library.CreateNoti({ Title = title, Desc = desc or "", ShowTime = t or 3 }) end)
end

local function trim(s) return (tostring(s):gsub("^%s+", ""):gsub("%s+$", "")) end
local function r3(n) return math.floor(n * 1000 + 0.5) / 1000 end

local function copy(text)
    local f = setclipboard or toclipboard or (Clipboard and Clipboard.set)
    if f then
        local ok = pcall(f, text)
        return ok
    end
    return false
end

local function httpRequest(opts)
    local f = request or http_request or (syn and syn.request) or (fluxus and fluxus.request)
    if f then return f(opts) end
end

local function inLobby()
    if game.PlaceId == GAME_ID then return false end
    return (not Config.LobbyPlaceId) or Config.LobbyPlaceId == game.PlaceId
end
local function inGame()
    if game.PlaceId == GAME_ID then return true end
    return (not Config.LobbyPlaceId) or Config.LobbyPlaceId ~= game.PlaceId
end

local function pathOf(inst)
    local t, cur = {}, inst
    while cur and cur ~= game do
        table.insert(t, 1, cur.Name)
        cur = cur.Parent
    end
    return t
end

local function resolvePath(path)
    local cur = game
    for _, name in ipairs(path or {}) do
        cur = cur and cur:FindFirstChild(name)
        if not cur then return nil end
    end
    return cur
end

---------------------------------------------------------------- SERIALISASI ARGUMEN
local function isUnitLike(v)
    return typeof(v) == "Instance" and (v:IsA("Model") or v:IsA("BasePart"))
        and v:IsDescendantOf(workspace) and not Players:GetPlayerFromCharacter(v)
end

local ser
ser = function(v, depth)
    depth = depth or 0
    if depth > 6 then return { __nil = true } end
    local t = typeof(v)
    if t == "nil" then return { __nil = true }
    elseif t == "number" then
        if v ~= v or v == math.huge or v == -math.huge then return { __nil = true } end
        return v
    elseif t == "string" or t == "boolean" then return v
    elseif t == "Vector3" then return { __v3 = { r3(v.X), r3(v.Y), r3(v.Z) } }
    elseif t == "Vector2" then return { __v2 = { r3(v.X), r3(v.Y) } }
    elseif t == "CFrame" then
        local c = { v:GetComponents() }
        for i = 1, #c do c[i] = r3(c[i]) end
        return { __cf = c }
    elseif t == "Color3" then return { __c3 = { v.R, v.G, v.B } }
    elseif t == "Instance" then
        if isUnitLike(v) then
            local ok, pos = pcall(function() return v:GetPivot().Position end)
            if ok then return { __unit = true, name = v.Name, pos = { r3(pos.X), r3(pos.Y), r3(pos.Z) } } end
        end
        return { __inst = pathOf(v) }
    elseif t == "table" then
        local n, isArr = 0, true
        for k in pairs(v) do
            n = n + 1
            if type(k) ~= "number" then isArr = false end
        end
        local out = {}
        if isArr and n == #v then
            for i = 1, n do out[i] = ser(v[i], depth + 1) end
        else
            for k, x in pairs(v) do out[tostring(k)] = ser(x, depth + 1) end
        end
        return out
    end
    return { __str = tostring(v) }
end

-- pencarian unit (model) berdasarkan posisi
local Runtime = {} -- Runtime[key] = { Remote = , Container = }

local function scan(list, pos, name, radius)
    local best, bd = nil, radius or 3
    for _, m in ipairs(list) do
        if m:IsA("Model") and (not name or m.Name == name) and not Players:GetPlayerFromCharacter(m) then
            local ok, p = pcall(function() return m:GetPivot().Position end)
            if ok then
                local d = Vector3.new(p.X - pos.X, 0, p.Z - pos.Z).Magnitude
                if d < bd then best, bd = m, d end
            end
        end
    end
    return best
end

local function getUnitContainer()
    local rt = Runtime.Upgrade
    if rt and rt.Container and rt.Container.Parent then return rt.Container end
    local L = Config.Learned.Upgrade
    if not (L and L.UnitIndex) then return nil end
    rt = rt or {}
    Runtime.Upgrade = rt
    if L.ContainerPath then
        local c = resolvePath(L.ContainerPath)
        if c then rt.Container = c return c end
    end
    local raw = L.Args and L.Args[L.UnitIndex]
    if type(raw) == "table" and raw.__unit then
        local u = scan(workspace:GetDescendants(), Vector3.new(unpack(raw.pos)), raw.name, 4)
        if u then rt.Container = u.Parent return u.Parent end
    end
    return nil
end

local function findUnitAt(pos, name)
    local c = getUnitContainer()
    local list = (c and c ~= workspace) and c:GetDescendants() or workspace:GetDescendants()
    local u = scan(list, pos, name, 3)
    if not u and name then u = scan(list, pos, nil, 2.5) end
    return u
end

local deser
deser = function(v)
    if type(v) ~= "table" then return v end
    if v.__nil then return nil end
    if v.__v3 then return Vector3.new(unpack(v.__v3)) end
    if v.__v2 then return Vector2.new(unpack(v.__v2)) end
    if v.__cf then return CFrame.new(unpack(v.__cf)) end
    if v.__c3 then return Color3.new(unpack(v.__c3)) end
    if v.__unit then return findUnitAt(Vector3.new(unpack(v.pos)), v.name) end
    if v.__inst then return resolvePath(v.__inst) end
    if v.__str then return v.__str end
    local out = {}
    for k, x in pairs(v) do out[k] = deser(x) end
    return out
end

local function deserArgs(list, n)
    local out = {}
    for i = 1, n do out[i] = deser(list[i]) end
    return out
end

local function fmtVal(v, depth)
    depth = depth or 0
    local t = typeof(v)
    if t == "Instance" then return v:GetFullName() end
    if t == "table" then
        if depth > 2 then return "{...}" end
        local p = {}
        for k, x in pairs(v) do
            p[#p + 1] = tostring(k) .. "=" .. fmtVal(x, depth + 1)
            if #p >= 6 then break end
        end
        return "{" .. table.concat(p, ", ") .. "}"
    end
    if t == "string" then return '"' .. v .. '"' end
    return tostring(v)
end

---------------------------------------------------------------- REMOTE / AKSI
local ActionKeys = { "ClaimReward", "Summon", "Join", "Next", "Replay", "ReturnLobby", "SkipWave",
    "SummonEvent", "Start", "Restart", "AutoPlay", "Cutscene", "Place", "Upgrade", "Sell" }

local Words = {
    ClaimReward = { "claim" }, Summon = { "summon" }, Join = { "join", "enter" },
    Next = { "next" }, Replay = { "replay", "play again", "retry" },
    ReturnLobby = { "return to lobby", "back to lobby", "lobby", "return" },
    SkipWave = { "skip" }, Start = { "start", "ready" }, Restart = { "restart" },
    AutoPlay = { "auto play", "autoplay" }, Upgrade = { "upgrade" }, Sell = { "sell" },
    Cutscene = { "skip cutscene", "skip scene", "skip intro" }, SummonEvent = { "summon" },
}

local function getRemote(key)
    local L = Config.Learned[key]
    if not L then return nil end
    local rt = Runtime[key]
    if not rt then rt = {} Runtime[key] = rt end
    if rt.Remote and rt.Remote.Parent then return rt.Remote end
    rt.Remote = resolvePath(L.Path)
    return rt.Remote
end

local function callRemote(remote, method, args, n)
    if not remote then return false end
    if method == "InvokeServer" then
        task.spawn(function() pcall(function() remote:InvokeServer(unpack(args, 1, n)) end) end)
    else
        pcall(function() remote:FireServer(unpack(args, 1, n)) end)
    end
    return true
end

local function fireLearned(key, unit)
    local L = Config.Learned[key]
    local remote = getRemote(key)
    if not (L and remote) then return false end
    local args = deserArgs(L.Args, L.N)
    if unit and L.UnitIndex then args[L.UnitIndex] = unit end
    return callRemote(remote, L.Method, args, L.N)
end

---------------------------------------------------------------- FALLBACK: TEKAN TOMBOL GUI
local OWN = { "Levian Hub GUI", "LevianUI Toggle", "LevianUI Noti" }
local function isOwn(o)
    for _, n in ipairs(OWN) do
        if o:FindFirstAncestor(n) then return true end
    end
    return false
end

local function visibleChain(o)
    local cur = o
    while cur and cur ~= game do
        if cur:IsA("GuiObject") and not cur.Visible then return false end
        if cur:IsA("ScreenGui") and not cur.Enabled then return false end
        cur = cur.Parent
    end
    return true
end

local function btnText(b)
    local txt = ""
    if b:IsA("TextButton") then txt = b.Text end
    if txt == "" then
        for _, c in ipairs(b:GetDescendants()) do
            if c:IsA("TextLabel") and c.Text ~= "" then txt = txt .. " " .. c.Text end
        end
    end
    return (txt .. " " .. b.Name):lower()
end

local function onScreen(b)
    return visibleChain(b) and b.AbsoluteSize.X > 0 and b.AbsoluteSize.Y > 0
end

local function mouseClick(b)
    if not VIM then return false end
    return (pcall(function()
        local sg = b:FindFirstAncestorOfClass("ScreenGui")
        local inset = GuiService:GetGuiInset()
        local dy = (sg and sg.IgnoreGuiInset) and 0 or inset.Y
        local pos = b.AbsolutePosition + b.AbsoluteSize / 2
        VIM:SendMouseButtonEvent(pos.X, pos.Y + dy, 0, true, game, 0)
        task.wait(0.06)
        VIM:SendMouseButtonEvent(pos.X, pos.Y + dy, 0, false, game, 0)
    end))
end

local function signalClick(b)
    local done = false
    if firesignal then
        for _, sig in ipairs({ "MouseButton1Down", "MouseButton1Click", "Activated", "MouseButton1Up" }) do
            pcall(function() firesignal(b[sig]) done = true end)
        end
    end
    if not done and getconnections then
        for _, sig in ipairs({ "MouseButton1Click", "Activated" }) do
            pcall(function()
                for _, c in ipairs(getconnections(b[sig])) do
                    c:Fire()
                    done = true
                end
            end)
        end
    end
    return done
end

local function pressButton(b)
    local mode = Config.ClickMode or "Auto"
    if mode == "Mouse" then return mouseClick(b) end
    if mode == "Signal" then return signalClick(b) end
    if onScreen(b) and mouseClick(b) then return true end
    return signalClick(b) or mouseClick(b)
end

local BtnCache, BtnCacheAt = {}, -100
local function guiButtons() -- daftar tombol di-cache 5 detik supaya tidak scan PlayerGui terus-menerus
    local now = os.clock()
    if now - BtnCacheAt > 5 then
        BtnCacheAt = now
        local list = {}
        local pg = LP:FindFirstChildOfClass("PlayerGui")
        if pg then
            for _, b in ipairs(pg:GetDescendants()) do
                if (b:IsA("TextButton") or b:IsA("ImageButton")) and not isOwn(b) then
                    list[#list + 1] = { b = b, t = btnText(b) }
                end
            end
        end
        BtnCache = list
    end
    return BtnCache
end

local function clickByText(words, maxPress)
    local n = 0
    for _, e in ipairs(guiButtons()) do
        local b = e.b
        if b.Parent then
            for _, w in ipairs(words) do
                if e.t:find(w, 1, true) then
                    if visibleChain(b) then
                        pressButton(b)
                        n = n + 1
                    end
                    break
                end
            end
            if n >= (maxPress or 3) then break end
        end
    end
    return n
end

-- aksi: pakai remote hasil learn, kalau belum ada coba tekan tombol GUI
local function btnPath(b)
    local pg = LP:FindFirstChildOfClass("PlayerGui")
    local t, cur = {}, b
    while cur and cur ~= pg do
        table.insert(t, 1, cur.Name)
        cur = cur.Parent
    end
    if cur == pg then return t end
end

local function resolveBtn(path)
    local cur = LP:FindFirstChildOfClass("PlayerGui")
    for _, n in ipairs(path or {}) do
        cur = cur and cur:FindFirstChild(n)
    end
    return cur
end

-- klik berurutan pada tombol GUI yang sudah di-learn (Spy > Learn Tombol GUI)
local function pressPaths(key)
    local list = Config.Buttons[key]
    if type(list) ~= "table" or #list == 0 then return false, nil end
    local pressed, missing = 0, {}
    for _, path in ipairs(list) do
        local b = resolveBtn(path)
        if b and b:IsA("GuiButton") then
            pressButton(b)
            pressed = pressed + 1
            task.wait(0.5)
        else
            missing[#missing + 1] = tostring(path[#path])
        end
    end
    local rep = ("ditekan %d/%d"):format(pressed, #list)
    if #missing > 0 then rep = rep .. ", tidak ketemu: " .. table.concat(missing, ", ") end
    return pressed > 0, rep
end

-- mengembalikan (berhasil, keterangan)
local function act(key)
    if Config.Learned[key] and fireLearned(key) then return true, "remote" end
    local okp, rep = pressPaths(key)
    if okp then return true, rep end
    if Words[key] then
        local n = clickByText(Words[key])
        if n > 0 then return true, "tombol teks x" .. n end
    end
    return false, rep or "belum ada remote/tombol (Learn di tab Spy)"
end

---------------------------------------------------------------- HELPER GAME
local RS = game:GetService("ReplicatedStorage")
local RemoteCache, RemoteNeg = {}, {}
local function findRemote(key)
    local prefix, exact = key, false
    if key:sub(-1) == "$" then prefix, exact = key:sub(1, -2), true end
    local c = RemoteCache[key]
    if c and c.Parent then return c end
    local neg = RemoteNeg[key]
    if neg and os.clock() - neg < 5 then return nil end
    local best
    for _, d in ipairs(RS:GetDescendants()) do
        if d:IsA("RemoteEvent") or d:IsA("RemoteFunction") or d:IsA("UnreliableRemoteEvent") then
            if d.Name == prefix then best = d break end
            if not exact and not best and d.Name:sub(1, #prefix) == prefix then best = d end
        end
    end
    RemoteCache[key] = best
    if not best then RemoteNeg[key] = os.clock() end
    return best
end

local function invoke(remote, ...)
    local args, n = { ... }, select("#", ...)
    if remote:IsA("RemoteFunction") then
        return pcall(function() return remote:InvokeServer(unpack(args, 1, n)) end)
    end
    return pcall(function() remote:FireServer(unpack(args, 1, n)) end)
end

local function gcall(prefix, ...)
    local r = findRemote(prefix)
    if not r then return false, "remote '" .. prefix .. "' tidak ditemukan" end
    return invoke(r, ...)
end

local Run = { ids = {} }
local Track = { ids = {}, pending = nil, confirmed = 0, placed = {}, matchStart = os.clock(), matchTick = 0, autoPlaced = 0, autoPos = {}, autoBad = {} }

-- membaca wave dari teks GUI (mis. "Wave 5/30")
local WaveLabel
local WaveNextScan = 0
local function parseWave(t)
    t = tostring(t or ""):lower()
    if t:find("best", 1, true) or t:find("record", 1, true) or t:find("highest", 1, true) or t:find("max", 1, true) then return nil end
    local n = t:match("^%s*wave%s*:?%s*(%d+)") or t:match("wave%s*:?%s*(%d+)")
    return n and tonumber(n) or nil
end

local function waveVisible(l)
    return l.Parent ~= nil and visibleChain(l) and l.AbsoluteSize.X > 0 and l.AbsoluteSize.Y > 0
end

local function scanWave()
    local pg = LP:FindFirstChildOfClass("PlayerGui")
    if not pg then return nil end
    local best, bestScore, bestN
    for _, l in ipairs(pg:GetDescendants()) do
        if l:IsA("TextLabel") and not isOwn(l) then
            local n = parseWave(l.Text)
            if n and waveVisible(l) then
                local score = 0
                if l.Text:lower():find("wave%s*:?%s*%d+%s*/%s*%d+") then score = score + 3 end
                if l.Name:lower():find("wave", 1, true) then score = score + 2 end
                if l.Parent and l.Parent.Name:lower():find("wave", 1, true) then score = score + 1 end
                if not bestScore or score > bestScore then best, bestScore, bestN = l, score, n end
            end
        end
    end
    return best, bestN
end

-- label wave dicek ulang tiap panggilan (hilang/tersembunyi setelah replay -> cari lagi)
local function getWave(force)
    if not force and WaveLabel and waveVisible(WaveLabel) then
        local n = parseWave(WaveLabel.Text)
        if n then return n end
    end
    if not force and os.clock() < WaveNextScan then return nil end
    WaveNextScan = os.clock() + 3
    local l, n = scanWave()
    if l then
        WaveLabel = l
        WaveNextScan = 0
        return n
    end
    WaveLabel = nil
    return nil
end

-- penanda match: berubah saat Workspace.Contexts berganti (restart/replay/match baru)
local function contextKey()
    local c = workspace:FindFirstChild("Contexts")
    local names = {}
    if c then
        for _, ch in ipairs(c:GetChildren()) do names[#names + 1] = ch.Name end
    end
    table.sort(names)
    return table.concat(names, ",") .. (c and "" or ("|" .. tostring(Track.matchTick or 0)))
end

local function onNewMatch()
    Track.ids, Track.pending, Track.placed = {}, nil, {}
    Track.autoPlaced, Track.autoPos, Track.autoTry, Track.path, Track.enemyCont = 0, {}, 0, nil, nil
    Track.autoBad = {}
    Track.matchStart = os.clock()
    Run.ids, Run.awaiting = {}, nil
end

local function applyAutoSkip()
    if inGame() and (Flags.AutoNext or Flags.AutoSkip) then gcall("SetAutoSkip", true) end
end

-- kecepatan game (ChangeTickSpeed): dikirim ulang tiap match baru karena bisa kembali ke 1x
local function applySpeed()
    if inGame() and type(Config.GameSpeed) == "number" then gcall("ChangeTickSpeed", Config.GameSpeed) end
end

---------------------------------------------------------------- PAD LOBBY
local Pads = { list = {}, groups = {}, order = {}, tele = {} }
local MODE_NAMES = {
    { "winter", "New Santa Showdown (Event)" }, { "santa", "New Santa Showdown (Event)" },
    { "corn", "Corn Maze" }, { "survival", "Survival Mode" }, { "morph", "Morph Mode" },
    { "cave", "Cave Clash" }, { "modifier", "Modifiers" }, { "sandbox", "Sandbox Mode" },
    { "endless", "Endless Mode" }, { "pvp", "PVP" }, { "underground", "Underground (Boss)" }, { "tunnel", "Tunnel (Story Boss)" }, { "garden", "Play (Classic)" }, { "farm", "Play (Classic)" },
}
local function modeName(pathLower, fallback)
    for _, m in ipairs(MODE_NAMES) do
        if pathLower:find(m[1], 1, true) then return m[2] end
    end
    return fallback
end

local function parseCap(model)
    local cnt = 0
    for _, d in ipairs(model:GetDescendants()) do
        cnt = cnt + 1
        if cnt > 300 then break end
        if d:IsA("TextLabel") then
            local _, b = d.Text:match("(%d+)%s*/%s*(%d+)")
            if b then return tonumber(b) end
        end
    end
    return 0
end

-- cari lantai area pembuatan match (part bernama *LobbyVFX), dikelompokkan per mode
local function scanPads()
    local list, n, tele = {}, 0, {}
    for _, d in ipairs(workspace:GetDescendants()) do
        n = n + 1
        if n % 3000 == 0 then task.wait() end
        if d:IsA("BasePart") and d.Name:lower():find("lobbyvfx", 1, true) then
            local model = d.Parent
            local container = model and model.Parent
            if model and container then
                local fl = container:GetFullName():lower()
                local mode = modeName(fl, nil)
                local kind
                if model:GetAttribute("IsTeleporter") == true then
                    kind = fl:find("trad", 1, true) and "Trading Arena" or "Teleporter"
                end
                if not mode then
                    local cn = container.Name:lower()
                    if fl:find("trad", 1, true) or cn == "map" then kind = "Trading Arena"
                    elseif fl:find("afk", 1, true) or cn == "model" then kind = "AFK" end
                    mode = container.Name
                end
                local entry = { part = d, model = model, pos = d.Position, mode = mode, cap = tonumber(model:GetAttribute("MaxPlayers")) or parseCap(model), lobbyId = model:GetAttribute("LobbyId") }
                if kind then tele[kind] = tele[kind] or entry else list[#list + 1] = entry end
            end
        end
    end
    local groups, order = {}, {}
    for _, pd in ipairs(list) do
        if not groups[pd.mode] then
            groups[pd.mode] = {}
            order[#order + 1] = pd.mode
        end
        table.insert(groups[pd.mode], pd)
    end
    for _, g in pairs(groups) do
        table.sort(g, function(a, b)
            if a.cap ~= b.cap then return a.cap < b.cap end
            if math.abs(a.pos.X - b.pos.X) > 1 then return a.pos.X < b.pos.X end
            return a.pos.Z < b.pos.Z
        end)
        for i, pd in ipairs(g) do
            pd.idx = i
            pd.key = pd.mode .. "#" .. i
        end
    end
    table.sort(order, function(a, b)
        if a == "Play (Classic)" then return b ~= "Play (Classic)" end
        if b == "Play (Classic)" then return false end
        return a < b
    end)
    Pads.list, Pads.groups, Pads.order, Pads.tele = list, groups, order, tele
    return list
end

local function nearestPad(pos, maxd)
    local best, bd = nil, maxd or 14
    for _, pd in ipairs(Pads.list) do
        local d = (pd.pos - pos).Magnitude
        if d < bd then best, bd = pd, d end
    end
    return best
end

local function padReport()
    local lines = {}
    for _, mode in ipairs(Pads.order) do
        for _, pd in ipairs(Pads.groups[mode]) do
            local info = {}
            for k, v in pairs(pd.model:GetAttributes()) do info[#info + 1] = k .. "=" .. tostring(v) end
            for _, c in ipairs(pd.model:GetChildren()) do
                if c:IsA("ValueBase") then info[#info + 1] = c.Name .. "=" .. tostring(c.Value)
                else info[#info + 1] = c.Name .. ":" .. c.ClassName end
                if #info >= 14 then break end
            end
            lines[#lines + 1] = ("%s | pad %d | kapasitas %d | pos (%.1f, %.1f, %.1f) | suffix: %s\n   %s\n   %s"):format(
                mode, pd.idx, pd.cap, pd.pos.X, pd.pos.Y, pd.pos.Z, tostring(Config.PadSuffix[pd.key] or "-"),
                pd.model:GetFullName(), table.concat(info, ", "))
        end
    end
    local names = {}
    for _, d in ipairs(RS:GetDescendants()) do
        if (d:IsA("RemoteFunction") or d:IsA("RemoteEvent")) and d.Name:find("Lobby", 1, true) then names[#names + 1] = d.Name end
    end
    table.sort(names)
    lines[#lines + 1] = "Remote lobby: " .. table.concat(names, ", ")
    return table.concat(lines, "\n")
end

---------------------------------------------------------------- SPY
local Spy = { Log = {}, Count = 0, Enabled = true, Learning = nil, Recording = false, Last = "-", Selected = "ClaimReward" }
local Rec = { Steps = {}, Start = 0 }

local IGNORE = { "recorder", "ping", "heartbeat", "cursor", "mouse", "camera", "analytic", "latency", "fps" }
local function isIgnored(remote)
    local n = remote.Name:lower()
    for _, w in ipairs(IGNORE) do
        if n:find(w, 1, true) then return true end
    end
    for w in tostring(Config.Blocked or ""):gmatch("[^,]+") do
        w = trim(w):lower()
        if w ~= "" and n:find(w, 1, true) then return true end
    end
    return false
end

local function assignLearn(key, remote, method, packed)
    local n = packed.n
    local args, unitIndex, container = {}, nil, nil
    for i = 1, n do
        args[i] = ser(packed[i])
        if (key == "Upgrade" or key == "Sell") and not unitIndex and isUnitLike(packed[i]) then
            unitIndex, container = i, packed[i].Parent
        end
    end
    Config.Learned[key] = {
        Path = pathOf(remote), Method = method, N = n, Args = args, UnitIndex = unitIndex,
        ContainerPath = container and pathOf(container) or nil,
    }
    Runtime[key] = { Remote = remote, Container = container }
    saveConfig()
    notify("Learned: " .. key, remote.Name .. " (" .. method .. ")", 4)
end

local function classify(remote, packed)
    local matches = {}
    for _, k in ipairs({ "Place", "Upgrade", "Sell" }) do
        if Config.Learned[k] and getRemote(k) == remote then matches[#matches + 1] = k end
    end
    if #matches == 0 then return nil end
    if #matches == 1 then return matches[1] end
    for _, k in ipairs(matches) do
        local la = Config.Learned[k].Args[1]
        if type(la) == "string" and la == packed[1] then return k end
    end
    return nil
end

local function onRemote(remote, method, packed, clock)
    if typeof(remote) ~= "Instance" then return end
    if not (remote:IsA("RemoteEvent") or remote:IsA("RemoteFunction") or remote:IsA("UnreliableRemoteEvent")) then return end
    local ignored = isIgnored(remote)
    Spy.Total = (Spy.Total or 0) + 1
    if ignored then Spy.Ignored = (Spy.Ignored or 0) + 1 end

    -- pelacak unit (khusus game ini): PlaceUnit -> SetViewingUnit(ctx, id) -> UpgradeUnit(id)
    local rn = remote.Name
    local now = clock or os.clock()
    if rn:sub(1, 9) == "PlaceUnit" then
        local st
        local parg = packed[2]
        if type(parg) == "table" and typeof(parg.Position) == "Vector3" then -- posisi unit yang kamu taruh sendiri
            Track.userPlaced = Track.userPlaced or {}
            table.insert(Track.userPlaced, parg.Position)
            if #Track.userPlaced > 30 then table.remove(Track.userPlaced, 1) end
        end
        local un = tostring(packed[1])
        Track.knownSet = Track.knownSet or {}
        if not Track.knownSet[un] then
            Track.knownSet[un] = true
            Track.knownList = Track.knownList or {}
            table.insert(Track.knownList, un)
        end
        if Spy.Recording then
            local args = {}
            for i = 1, packed.n do args[i] = ser(packed[i]) end
            st = { t = now - Rec.Start, k = "Place", p = pathOf(remote), m = method, n = packed.n, a = args, nm = tostring(packed[1]), w = getWave() }
        end
        Track.lastPlaceName = tostring(packed[1])
        Track.pending = { name = tostring(packed[1]), step = st, at = now }
    elseif rn:sub(1, 14) == "SetViewingUnit" then
        local id = packed[2]
        if type(id) == "number" and Run.awaiting and (now - Run.awaiting.at) < 8 and not Track.ids[id] then
            local ast = Run.awaiting.step
            Run.ids[ast.pi or 0] = id
            Track.ids[id] = { name = ast.nm or "?", idx = ast.pi }
            Run.awaiting = nil
        elseif type(id) == "number" then
            local pd = Track.pending
            if pd and (now - pd.at) < 3 then
                Track.confirmed = Track.confirmed + 1
                Track.ids[id] = { name = pd.name, idx = Track.confirmed }
                if pd.step and Spy.Recording then
                    pd.step.pi = Track.confirmed
                    table.insert(Rec.Steps, pd.step)
                    if Rec.OnStep then Rec.OnStep(#Rec.Steps, "Place") end
                end
                Track.pending = nil
            elseif not Track.ids[id] then
                Track.ids[id] = { name = "?" }
            end
        end
    elseif rn:sub(1, 11) == "UpgradeUnit" or rn:lower():find("sell", 1, true) then
        local id = packed[1]
        local info = type(id) == "number" and Track.ids[id] or nil
        local isUp = rn:sub(1, 11) == "UpgradeUnit"
        if Spy.Recording and info and info.idx then
            local args = {}
            for i = 1, packed.n do args[i] = ser(packed[i]) end
            local k = isUp and "Upgrade" or "Sell"
            table.insert(Rec.Steps, { t = now - Rec.Start, k = k, p = pathOf(remote), m = method, n = packed.n, a = args, u = info.idx, id = id, w = getWave() })
            if Rec.OnStep then Rec.OnStep(#Rec.Steps, k) end
        end
        if (not isUp) and type(id) == "number" then Track.ids[id] = nil end
    elseif rn:sub(1, 15) == "RequestCutscene" then
        Track.matchStart = now
        if Flags.AutoCutscene then
            task.delay(1.5, function() gcall("SkipMapEntryCutscene") end)
        end
    elseif rn:sub(1, 12) == "ReplayLanded" or rn:sub(1, 11) == "RestartGame" then
        Track.matchTick = (Track.matchTick or 0) + 1
    end

    if Spy.Learning and not ignored then
        local key = Spy.Learning
        Spy.Learning = nil
        assignLearn(key, remote, method, packed)
    end

    if Spy.Enabled and (Spy.LogAll or not ignored) then
        Spy.Count = Spy.Count + 1
        table.insert(Spy.Log, { id = Spy.Count, remote = remote, method = method, packed = packed, time = os.date("%H:%M:%S") })
        if #Spy.Log > 60 then table.remove(Spy.Log, 1) end
        Spy.Last = remote.Name .. ":" .. method
    end


end

local SpyQueue = {}
local hooked = false
if hookmetamethod and getnamecallmethod and newcclosure then
    local oldNamecall
    hooked = pcall(function()
        oldNamecall = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
            local method = getnamecallmethod()
            if (method == "FireServer" or method == "InvokeServer") and not (checkcaller and checkcaller()) then
                local q = SpyQueue
                if #q < 300 then q[#q + 1] = { self, method, table.pack(...), os.clock() } end
            end
            if setnamecallmethod then setnamecallmethod(method) end
            return oldNamecall(self, ...)
        end))
    end)
end

if hookfunction and newcclosure then
    for _, info in ipairs({ { "RemoteEvent", "FireServer" }, { "RemoteFunction", "InvokeServer" }, { "UnreliableRemoteEvent", "FireServer" } }) do
        pcall(function()
            local inst = Instance.new(info[1])
            local orig
            orig = hookfunction(inst[info[2]], newcclosure(function(self, ...)
                if not (checkcaller and checkcaller()) then
                    local q = SpyQueue
                    if #q < 300 then q[#q + 1] = { self, info[2], table.pack(...), os.clock() } end
                end
                return orig(self, ...)
            end))
            inst:Destroy()
            hooked = true
        end)
    end
end

-- pemroses antrean: jalan di thread executor (bukan thread game) supaya boleh menyentuh UI
local lastSig, lastClock = nil, 0
task.spawn(function()
    while true do
        task.wait(0.1)
        if #SpyQueue > 0 then
            local batch = SpyQueue
            SpyQueue = {}
            for _, e in ipairs(batch) do
                local sig
                pcall(function() sig = e[2] .. tostring(e[1]) .. fmtVal(e[3][1]) end)
                if not (sig and sig == lastSig and (e[4] - lastClock) < 0.03) then -- buang duplikat hook ganda
                    lastSig, lastClock = sig, e[4]
                    pcall(onRemote, e[1], e[2], e[3], e[4])
                end
            end
        end
    end
end)

---------------------------------------------------------------- MACRO
local function sanitize(n) return (tostring(n or ""):gsub("[^%w%-_ ]", ""):gsub("^%s+", ""):gsub("%s+$", "")) end
local function macroPath(name) return MACRO_DIR .. "/" .. name .. ".json" end

local function listMacros()
    local out = {}
    if hasFS and listfiles then
        local ok, files = pcall(listfiles, MACRO_DIR)
        if ok and type(files) == "table" then
            for _, f in ipairs(files) do
                local n = f:match("([^/\\]+)%.json$")
                if n then out[#out + 1] = n end
            end
        end
    end
    table.sort(out)
    return out
end

local function loadMacro(name)
    if not name or not hasFS then return nil end
    local p = macroPath(name)
    if not isfile(p) then return nil end
    local ok, d = pcall(function() return HttpService:JSONDecode(readfile(p)) end)
    if ok and type(d) == "table" then
        d.steps = d.steps or {}
        return d
    end
end

local function saveMacro(name, data)
    if not hasFS then return false end
    return pcall(function() writefile(macroPath(name), HttpService:JSONEncode(data)) end)
end

local function stepPos(step)
    for _, a in ipairs(step.a or {}) do
        if type(a) == "table" then
            if a.__cf then return Vector3.new(a.__cf[1], a.__cf[2], a.__cf[3]) end
            if a.__v3 then return Vector3.new(unpack(a.__v3)) end
        end
    end
end

local function stepName(step)
    for _, a in ipairs(step.a or {}) do
        if type(a) == "string" then return a end
    end
end

local function macroInfo(data)
    local counts = { Place = 0, Upgrade = 0, Sell = 0 }
    local names, seen = {}, {}
    for _, s in ipairs(data.steps) do
        counts[s.k] = (counts[s.k] or 0) + 1
        if s.k == "Place" then
            local nm = stepName(s)
            if nm and not seen[nm] then seen[nm] = true names[#names + 1] = nm end
        end
    end
    local last = data.steps[#data.steps]
    return counts, names, last and last.t or 0
end

-- ===== remote bawaan game ini (dicari di ReplicatedStorage; akhiran seperti _35 diabaikan) =====
local function triggerInst(inst, kind)
    if not inst then return false end
    local hrp = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
    if kind == "Prompt" and fireproximityprompt then
        return (pcall(fireproximityprompt, inst))
    elseif kind == "Click" and fireclickdetector then
        return (pcall(fireclickdetector, inst))
    elseif firetouchinterest and hrp then
        local part = inst:IsA("BasePart") and inst or inst.Parent
        if part and part:IsA("BasePart") then
            return (pcall(function()
                firetouchinterest(hrp, part, 0)
                task.wait(0.2)
                firetouchinterest(hrp, part, 1)
            end))
        end
    end
    return false
end

local function goArea(pos, jt, key)
    if type(pos) ~= "table" then return false end
    local hrp = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
    if not hrp then return false end
    local target = Vector3.new(pos[1], pos[2], pos[3])
    if (hrp.Position - target).Magnitude > 6 then
        hrp.CFrame = CFrame.new(target)
        task.wait(1.5)
    end
    if type(jt) == "table" then
        Track.trig = Track.trig or {}
        if os.clock() - (Track.trig[key] or 0) > 10 then
            Track.trig[key] = os.clock()
            triggerInst(resolvePath(jt.path), jt.kind)
            task.wait(1)
        end
    end
    return true
end

local function goJoinArea() return goArea(Config.JoinPos, Config.JoinTarget, "join") end

local function selectedPad()
    if #Pads.list == 0 then scanPads() end
    local function pick()
        local mode = Config.JoinMode
        if not (mode and Pads.groups[mode]) then
            mode = Pads.groups["Play (Classic)"] and "Play (Classic)" or Pads.order[1]
        end
        local g = mode and Pads.groups[mode]
        if not g then return nil end
        local idx = (mode == Config.JoinMode) and (Config.JoinPad or 1) or 1
        return g[idx] or g[1]
    end
    local pd = pick()
    if pd and not pd.part.Parent then
        scanPads()
        pd = pick()
    end
    return pd
end

-- masuk ke lantai pad lobby supaya server mengenali kita ada di area itu
local function goPad(pd)
    local hrp = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
    if not hrp then return false end
    local target = pd.pos + Vector3.new(0, 4, 0)
    if (hrp.Position - target).Magnitude > 6 then
        hrp.CFrame = CFrame.new(target)
        task.wait(1.5)
        if firetouchinterest then
            local c = 0
            for _, d in ipairs(pd.model:GetDescendants()) do
                if d:IsA("BasePart") and d:FindFirstChild("TouchInterest") then
                    pcall(function()
                        firetouchinterest(hrp, d, 0)
                        task.wait(0.05)
                        firetouchinterest(hrp, d, 1)
                    end)
                    c = c + 1
                    if c >= 8 then break end
                end
            end
        end
        task.wait(0.5)
    end
    return true
end

local function lobbySuffixes()
    local out, seen = {}, {}
    for _, d in ipairs(RS:GetDescendants()) do
        if d:IsA("RemoteFunction") or d:IsA("RemoteEvent") then
            local n = d.Name:match("^LobbySetMap_(%d+)$")
            if n and not seen[n] then
                seen[n] = true
                out[#out + 1] = n
            end
        end
    end
    table.sort(out, function(a, b) return tonumber(a) < tonumber(b) end)
    return out
end

-- pad dianggap sudah diset kalau tulisan "Pick a ..." di papannya hilang
local function padPicked(pd)
    for _, d in ipairs(pd.model:GetDescendants()) do
        if d:IsA("TextLabel") and d.Text:lower():find("pick a", 1, true) then return false end
    end
    return true
end

-- cari suffix remote milik pad ini: satu-satunya remote, atau coba satu per satu dan cek papan pad
local function diffArg()
    local d = Config.Difficulty
    if d == nil or d == "" then return "dif_easy" end
    if d == "none" then return nil end
    return d
end

local function modArg()
    local m = Config.Modifier
    if m == nil or m == "" then return nil end
    return m
end

-- dugaan awal remote tiap area (dari urutan join di log); dipakai hanya sebagai percobaan pertama
local DEFAULT_SUFFIX = { ["Play (Classic)"] = { "39", "33", "26", "28" } }

local function probeSuffix(pd)
    local list = lobbySuffixes()
    for _ = 1, 3 do
        if #list > 0 then break end
        task.wait(1)
        list = lobbySuffixes()
    end
    if #list == 1 then return list[1] end
    local order, used = {}, {}
    local pref = DEFAULT_SUFFIX[pd.mode] and DEFAULT_SUFFIX[pd.mode][pd.idx]
    if pref then
        order[1] = pref
        used[pref] = true
    end
    for _, n in ipairs(list) do
        if not used[n] then order[#order + 1] = n end
    end
    for _, n in ipairs(order) do
        local ok, ret = gcall("LobbySetMap_" .. n .. "$", Config.MapId or "map_farm", diffArg(), Flags.JoinGlobal == true, modArg())
        if ok and ret ~= false then
            task.wait(0.7)
            if padPicked(pd) then return n end
        end
    end
    return nil
end

-- map yang boleh dipilih di pad ini (atribut AllowedMaps / EndlessMaps)
local EVENT_MODES = { ["Play (Classic)"] = true, ["New Santa Showdown (Event)"] = true, ["Corn Maze"] = true, ["Survival Mode"] = true }

local function padMap(pd)
    local want = Config.MapId or "map_farm"
    if not pd then return want, nil end
    local raw = pd.model:GetAttribute("AllowedMaps") or pd.model:GetAttribute("EndlessMaps")
    local allowed = {}
    if type(raw) == "string" then
        for m in raw:gmatch("[^;]+") do allowed[#allowed + 1] = m end
    end
    if #allowed == 0 then return want, nil end
    for _, m in ipairs(allowed) do
        if m == want then return want, allowed end
    end
    return pd.model:GetAttribute("DefaultMap") or allowed[1], allowed
end

local function joinMap(suffix, pd)
    local sfx = suffix and ("_" .. suffix .. "$") or ""
    local model = pd and pd.model
    if pd and pd.mode == "PVP" then
        local ok, err = gcall("LobbySetPvpFormat" .. sfx, Config.PvpFormat or "1v1")
        if not ok then return false, err end
        task.wait(0.8)
        return gcall("StartLobby" .. sfx)
    end
    -- pad dengan map tetap (Underground, tunnel) cukup di-start
    if model and model:GetAttribute("CanPickMap") ~= true then
        return gcall("StartLobby" .. sfx)
    end
    local map = padMap(pd)
    local diff = diffArg()
    if model and model:GetAttribute("Mode") ~= nil then diff = nil end -- Endless / Sandbox tanpa difficulty
    local global = Flags.JoinGlobal == true and not (model and model:GetAttribute("GlobalEnabled") == false)
    local mod = nil
    if model and model:GetAttribute("ModifiersEnabled") == true then
        mod = modArg()
    elseif Flags.JoinEvent and pd and EVENT_MODES[pd.mode] then
        mod = EVENT_ID
    end
    local ok, err = gcall("LobbySetMap" .. sfx, map, diff, global, mod)
    if not ok then return false, err end
    task.wait(0.8)
    return gcall("StartLobby" .. sfx)
end

local function joinNow()
    local pd = selectedPad()
    local sx = Config.JoinSuffix
    if sx == "" then sx = nil end
    if pd then
        goPad(pd)
        if not sx and pd.lobbyId then sx = tostring(pd.lobbyId) end -- remote = LobbyId pad
        if not sx and pd.mode ~= "PVP" then
            sx = probeSuffix(pd)
        end
    else
        goJoinArea()
    end
    return joinMap(sx, pd)
end

local function summonNow(event)
    local key = event and "SummonEvent" or "Summon"
    goArea(event and Config.SummonEventPos or Config.SummonPos, event and Config.SummonEventTarget or Config.SummonTarget, key)
    return act(key)
end

local function isFail(ret)
    if ret == false then return true end
    if type(ret) == "table" and (ret.success == false or ret.Success == false or ret.ok == false or ret.Ok == false) then return true end
    if type(ret) == "string" then
        local l = ret:lower()
        if l:find("not enough", 1, true) or l:find("fail", 1, true) or l:find("invalid", 1, true) then return true end
    end
    return false
end

local function extractId(v)
    if type(v) == "number" then return v end
    if type(v) == "table" then
        for _, k in ipairs({ "Id", "id", "ID", "UnitId", "unitId", "UnitID", "uid", "Uid", "UID", "Index", "index" }) do
            if type(v[k]) == "number" then return v[k] end
        end
    end
    return nil
end

local function placeOnce(step)
    local remote = resolvePath(step.p) or findRemote("PlaceUnit")
    if not remote then return false end
    local args = deserArgs(step.a, step.n)
    Run.awaiting = { step = step, at = os.clock() } -- game memanggil SetViewingUnit(id) untuk unit baru
    local ok, ret = invoke(remote, unpack(args, 1, step.n))
    if not Track.shownRet then
        Track.shownRet = true
        notify("PlaceUnit hasil", ok and fmtVal(ret) or ("error: " .. tostring(ret)), 6)
    end
    if not ok or isFail(ret) then
        Run.awaiting = nil
        return false
    end
    local id = extractId(ret)
    if not id then
        local t0 = os.clock()
        while os.clock() - t0 < 5 and not Run.ids[step.pi or 0] do task.wait(0.1) end
        id = Run.ids[step.pi or 0]
    end
    Run.awaiting = nil
    if id then
        Run.ids[step.pi or 0] = id
        Track.ids[id] = { name = step.nm or "?", idx = step.pi }
    else
        Run.noId = fmtVal(ret)
    end
    return true
end

local function runStep(step)
    if step.k == "Place" then
        for _ = 1, 15 do -- ulangi kalau uang belum cukup
            if not Flags.PlayMacro then return end
            if placeOnce(step) then break end
            task.wait(1.5)
        end
        if Run.noId and not Run.warned then
            Run.warned = true
            notify("Macro", "PlaceUnit tidak mengembalikan ID unit (hasil: " .. Run.noId .. "). Upgrade macro tidak bisa dipetakan; kirim pesan ini ke Levian.", 9)
        end
    else
        local remote = resolvePath(step.p) or findRemote(step.k == "Sell" and "SellUnit" or "UpgradeUnit")
        local id = Run.ids[step.u]
        if not (remote and id) then return end
        for _ = 1, 10 do
            if not Flags.PlayMacro then return end
            local ok, ret = invoke(remote, id)
            if ok and not isFail(ret) then return end
            task.wait(1.5)
        end
    end
end

local function playMacroOnce(data, key)
    Run.ids = {}
    Run.warned = nil
    Run.noId = nil
    local prev = 0
    for _, step in ipairs(data.steps) do
        if not Flags.PlayMacro then return end
        if key and contextKey() ~= key then return end
        if Flags.IgnoreTime then
            task.wait(0.3)
        else
            local cur = getWave()
            if step.w and cur then
                while Flags.PlayMacro and contextKey() == (key or contextKey()) do
                    local c = getWave()
                    if not c or c >= step.w then break end
                    task.wait(1)
                end
                task.wait(0.3)
            else
                task.wait(math.clamp((step.t or 0) - prev, 0.25, 60))
            end
        end
        prev = step.t or prev
        if Flags.PlayMacro and (not key or contextKey() == key) then runStep(step) end
    end
end

---------------------------------------------------------------- AUTO UPGRADE / PLACE
local function isFarm(name)
    local n = name:lower()
    for w in tostring(Config.FarmKeys or ""):gmatch("[^,]+") do
        w = trim(w):lower()
        if w ~= "" and n:find(w, 1, true) then return true end
    end
    return false
end

local function upgradeAll(farmOnly)
    local list = {}
    for id, info in pairs(Track.ids) do list[#list + 1] = { id = id, name = tostring(info.name or "?") } end
    table.sort(list, function(a, b) return (isFarm(a.name) and 1 or 0) > (isFarm(b.name) and 1 or 0) end)
    for _, u in ipairs(list) do
        if not (Flags.AutoUpgrade or Flags.UpgradePlace) then break end
        if (not farmOnly) or isFarm(u.name) then
            local ok, ret = gcall("UpgradeUnit", u.id)
            if not Track.shownUp then
                Track.shownUp = true
                notify("UpgradeUnit hasil", ok and fmtVal(ret) or ("error: " .. tostring(ret)), 5)
            end
            task.wait(0.2)
        end
    end
end

local function placeAndUpgrade()
    local data = loadMacro(Config.Macro)
    if data and #data.steps > 0 then
        local places = {}
        for _, st in ipairs(data.steps) do
            if st.k == "Place" then places[#places + 1] = st end
        end
        if Flags.FocusFarm then
            table.sort(places, function(a, b)
                return (isFarm(a.nm or "") and 1 or 0) > (isFarm(b.nm or "") and 1 or 0)
            end)
        end
        for _, st in ipairs(places) do
            if not Flags.UpgradePlace then return end
            local key = tostring(Config.Macro) .. ":" .. tostring(st.pi) .. ":" .. tostring(st.t)
            local waveOk = Flags.IgnoreTime or not st.w or (getWave() or 999) >= st.w
            if waveOk and not Track.placed[key] and placeOnce(st) then Track.placed[key] = true end
            task.wait(0.5)
        end
    end
    upgradeAll(Flags.FocusFarm)
end

---------------------------------------------------------------- AUTO PLAY (placement dekat jalur musuh)
local function pathInfo(pts)
    local seg, total = {}, 0
    for i = 1, #pts - 1 do
        local d = (pts[i + 1] - pts[i]).Magnitude
        seg[i] = d
        total = total + d
    end
    return seg, total
end

local function pointAt(pts, seg, total, dist)
    dist = math.clamp(dist, 0, total)
    for i = 1, #seg do
        if dist <= seg[i] or i == #seg then
            local a, b = pts[i], pts[i + 1]
            local t = seg[i] > 0 and math.clamp(dist / seg[i], 0, 1) or 0
            local d = b - a
            d = Vector3.new(d.X, 0, d.Z)
            d = d.Magnitude > 0 and d.Unit or Vector3.new(1, 0, 0)
            return a:Lerp(b, t), d
        end
        dist = dist - seg[i]
    end
end

local function orderParts(parts)
    local numbered = true
    for _, pt in ipairs(parts) do
        if not pt.Name:match("%d+%s*$") then numbered = false break end
    end
    if numbered then
        table.sort(parts, function(a, b)
            return tonumber(a.Name:match("(%d+)%s*$")) < tonumber(b.Name:match("(%d+)%s*$"))
        end)
        return parts, true
    end
    local c = Vector3.new(0, 0, 0)
    for _, pt in ipairs(parts) do c = c + pt.Position end
    c = c / #parts
    local start, sd = parts[1], -1
    for _, pt in ipairs(parts) do
        local d = (pt.Position - c).Magnitude
        if d > sd then start, sd = pt, d end
    end
    local out, used = { start }, { [start] = true }
    while #out < #parts do
        local last, nxt, nd = out[#out], nil, nil
        for _, pt in ipairs(parts) do
            if not used[pt] then
                local d = (pt.Position - last.Position).Magnitude
                if not nd or d < nd then nxt, nd = pt, d end
            end
        end
        out[#out + 1] = nxt
        used[nxt] = true
    end
    return out, false
end

-- cari folder waypoint/jalur di workspace
local function detectWaypoints()
    local words = { "waypoint", "path", "route", "checkpoint", "node", "track", "lane" }
    local best, bestScore
    local n = 0
    for _, d in ipairs(workspace:GetDescendants()) do
        n = n + 1
        if n % 3000 == 0 then task.wait() end
        if d:IsA("Folder") or d:IsA("Model") then
            local nm = d.Name:lower()
            for _, w in ipairs(words) do
                if nm:find(w, 1, true) then
                    local parts = {}
                    for _, c in ipairs(d:GetChildren()) do
                        if c:IsA("BasePart") then parts[#parts + 1] = c end
                    end
                    if #parts >= 3 then
                        local ordered, numbered = orderParts(parts)
                        local score = #ordered + (numbered and 100 or 0)
                        if not bestScore or score > bestScore then best, bestScore = ordered, score end
                    end
                    break
                end
            end
        end
    end
    if not best then return nil end
    local pts = {}
    for _, pt in ipairs(best) do pts[#pts + 1] = pt.Position end
    return pts
end

local function findEnemyContainer()
    local words = { "enem", "mob", "npc", "zombie", "monster", "creep", "minion" }
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("Folder") then
            local nm = d.Name:lower()
            for _, w in ipairs(words) do
                if nm:find(w, 1, true) then return d end
            end
        end
    end
end

-- cadangan: ikuti satu musuh dari spawn sampai hilang, simpan lintasannya sebagai jalur
local function observeEnemyPath()
    local cont = Track.enemyCont
    if not (cont and cont.Parent) then
        if os.clock() - (Track.enemyTry or 0) < 15 then return end
        Track.enemyTry = os.clock()
        Track.enemyCont = findEnemyContainer()
        return
    end
    local target
    for _, m in ipairs(cont:GetChildren()) do
        if m:IsA("Model") then target = m break end
    end
    if not target then return end
    local pts, last = {}, nil
    while target.Parent and Flags.AutoPlay and #pts < 400 do
        local ok, pp = pcall(function() return target:GetPivot().Position end)
        if ok and (not last or (pp - last).Magnitude > 4) then
            pts[#pts + 1] = pp
            last = pp
        end
        task.wait(0.4)
    end
    if #pts >= 5 then Track.path = pts end
end

-- jalur spawn -> base (titik manual lebih diutamakan)
local function getPath()
    local pts = Track.path
    if not pts then
        if type(Config.PathPoints) == "table" and #Config.PathPoints >= 2 then
            pts = {}
            for _, pp in ipairs(Config.PathPoints) do pts[#pts + 1] = Vector3.new(pp[1], pp[2], pp[3]) end
        elseif os.clock() - (Track.pathTry or 0) > 20 then
            Track.pathTry = os.clock()
            pts = detectWaypoints()
        end
        Track.path = pts
    end
    if pts and Flags.PathReverse then
        local rev = {}
        for i = #pts, 1, -1 do rev[#rev + 1] = pts[i] end
        return rev
    end
    return pts
end

local function distToPath(pts, pos)
    local best = math.huge
    for i = 1, #pts - 1 do
        local a, b = pts[i], pts[i + 1]
        local dx, dz = b.X - a.X, b.Z - a.Z
        local len2 = dx * dx + dz * dz
        local t = len2 > 0 and math.clamp(((pos.X - a.X) * dx + (pos.Z - a.Z) * dz) / len2, 0, 1) or 0
        local px, pz = a.X + dx * t, a.Z + dz * t
        local d = math.sqrt((pos.X - px) ^ 2 + (pos.Z - pz) ^ 2)
        if d < best then best = d end
    end
    return best
end

-- jarak samping unit dari jalur: ikuti kebiasaanmu menaruh unit (median), default 5 studs
local function preferredLateral(pts)
    local up = Track.userPlaced
    if up and #up >= 2 and #up ~= Track.latCount then
        Track.latCount = #up
        local ds = {}
        for _, pp in ipairs(up) do
            local d = distToPath(pts, pp)
            if d < 25 then ds[#ds + 1] = d end
        end
        if #ds >= 2 then
            table.sort(ds)
            Config.PlaceLat = r3(math.clamp(ds[math.ceil(#ds / 2)], 2.5, 14))
            saveConfig()
        end
    end
    return Config.PlaceLat or 5
end

-- calon posisi, terurut dari yang paling rapi: dekat jalur, selang-seling kiri/kanan, maju bertahap
local function placeCandidates(pts, frac, n)
    local seg, total = pathInfo(pts)
    if total <= 0 then return {} end
    local base = frac * total
    local lat0 = preferredLateral(pts)
    local k = math.floor(n / 2)
    local alongPref = (k == 0) and 0 or (((k % 2 == 1) and 1 or -1) * math.ceil(k / 2) * 5)
    local sidePref = (n % 2 == 0) and 1 or -1
    local list = {}
    for _, along in ipairs({ -15, -10, -5, 0, 5, 10, 15 }) do
        local dist = base + alongPref + along
        if dist >= 0 and dist <= total then
            local pp, dir = pointAt(pts, seg, total, dist)
            local right = Vector3.new(-dir.Z, 0, dir.X)
            for _, dl in ipairs({ -2, -1, 0, 1, 2 }) do
                local lat = lat0 + dl * 1.2
                if lat >= 2.5 then
                    for _, side in ipairs({ 1, -1 }) do
                        local pos = pp + right * (lat * side)
                        if distToPath(pts, pos) >= math.max(2.5, lat * 0.7) then
                            list[#list + 1] = { pos = pos, cost = math.abs(dl) * 2 + math.abs(along) * 0.4 + (side ~= sidePref and 3 or 0) }
                        end
                    end
                end
            end
        end
    end
    table.sort(list, function(a, b)
        if a.cost ~= b.cost then return a.cost < b.cost end
        return (a.pos.X + a.pos.Z) < (b.pos.X + b.pos.Z)
    end)
    return list
end

local function groundAt(pos)
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    local ex = {}
    if LP.Character then ex[#ex + 1] = LP.Character end
    local dbg = workspace:FindFirstChild("LevianDebug")
    if dbg then ex[#ex + 1] = dbg end
    params.FilterDescendantsInstances = ex
    local r = workspace:Raycast(pos + Vector3.new(0, 30, 0), Vector3.new(0, -80, 0), params)
    if r and math.abs(r.Position.Y - pos.Y) <= 8 then return Vector3.new(pos.X, r.Position.Y, pos.Z) end
    return pos
end

local function tooClose(pos)
    for _, q in ipairs(Track.autoPos) do
        if Vector3.new(q.X - pos.X, 0, q.Z - pos.Z).Magnitude < 4 then return true end
    end
    return false
end

local function badKey(pos) return math.floor(pos.X / 2) .. "," .. math.floor(pos.Z / 2) end

-- taruh satu unit; sukses kalau game mengirim ID unit baru (SetViewingUnit) atau remote mengembalikan hasil
local function placeAt(unitName, pos)
    local remote = findRemote("PlaceUnit")
    if not remote then return false end
    Track.autoSeq = (Track.autoSeq or 100000) + 1
    local step = { pi = Track.autoSeq, nm = unitName }
    local cf = CFrame.new(pos) * CFrame.Angles(0, math.rad(180), 0)
    Run.awaiting = { step = step, at = os.clock() }
    local ok, ret = invoke(remote, unitName, { CF = cf, WasFastPlaced = false, Position = pos, Attempt = 1, Valid = true, Rotation = 180 })
    local id
    if ok and not isFail(ret) then
        id = extractId(ret)
        if not id then
            local t0 = os.clock()
            while os.clock() - t0 < 2.5 and not Run.ids[step.pi] do task.wait(0.1) end
            id = Run.ids[step.pi]
        end
    end
    Run.awaiting = nil
    if id then
        Run.ids[step.pi] = id
        Track.ids[id] = { name = unitName, idx = step.pi }
        return true
    end
    return ok and ret == true
end

-- unit di slot pemain: elemen GUI bernama unit_xxx yang terlihat (hotbar), cadangan: data pemain / unit yang pernah ditaruh
local function detectUnits(force)
    if not force and Track.unitCache and os.clock() - (Track.unitCacheAt or 0) < 5 then
        return Track.unitCache, Track.unitSrc
    end
    local out, seen, src = {}, {}, "-"
    local function add(n)
        if type(n) == "string" and n:match("^unit_[%w_]+$") and not seen[n] then
            seen[n] = true
            out[#out + 1] = n
        end
    end
    local pg = LP:FindFirstChildOfClass("PlayerGui")
    if pg then
        local hits, cnt = {}, 0
        for _, d in ipairs(pg:GetDescendants()) do
            cnt = cnt + 1
            if cnt % 3000 == 0 then task.wait() end
            if d:IsA("GuiObject") and not isOwn(d) then
                local nm, hit = d.Name, nil
                local nl = nm:lower()
                if nm:match("^unit_[%w_]+$") then
                    hit = nm
                elseif nl:find("slot", 1, true) or nl:find("unit", 1, true) or nl:find("hotbar", 1, true) then
                    for _, v in pairs(d:GetAttributes()) do
                        if type(v) == "string" and v:match("^unit_[%w_]+$") then hit = v break end
                    end
                end
                if hit and visibleChain(d) then hits[#hits + 1] = { n = hit, d = d } end
            end
        end
        table.sort(hits, function(a, b)
            local ay, by = a.d.AbsolutePosition.Y, b.d.AbsolutePosition.Y
            if math.abs(ay - by) > 20 then return ay < by end
            return a.d.AbsolutePosition.X < b.d.AbsolutePosition.X
        end)
        for _, h in ipairs(hits) do add(h.n) end
        if #out > 0 then src = "slot GUI" end
    end
    if #out == 0 then
        for _, c in ipairs(LP:GetChildren()) do
            if c.Name ~= "PlayerGui" and c.Name ~= "PlayerScripts" then
                for _, v in pairs(c:GetAttributes()) do add(v) end
                local m = 0
                for _, d in ipairs(c:GetDescendants()) do
                    m = m + 1
                    if m > 400 then break end
                    if d:IsA("StringValue") then add(d.Value) end
                    for _, v in pairs(d:GetAttributes()) do add(v) end
                end
            end
        end
        for _, v in pairs(LP:GetAttributes()) do add(v) end
        if #out > 10 then -- terlalu banyak = kemungkinan seluruh inventori, bukan loadout
            out, seen = {}, {}
        end
        if #out > 0 then src = "data pemain" end
    end
    if #out == 0 and Track.knownList then
        for _, n in ipairs(Track.knownList) do add(n) end
        if #out > 0 then src = "unit yang pernah kamu taruh" end
    end
    Track.unitCache, Track.unitCacheAt, Track.unitSrc = out, os.clock(), src
    return out, src
end

local function autoPlayStep()
    if (Track.autoPlaced or 0) >= (Config.MaxAuto or 6) then return end
    local names = {}
    for w in tostring(Config.AutoUnits or ""):gmatch("[^,]+") do
        w = trim(w)
        if w ~= "" then names[#names + 1] = w end
    end
    if #names == 0 then names = (detectUnits(false)) end
    if #names == 0 and Track.lastPlaceName then names = { Track.lastPlaceName } end
    if #names == 0 then
        if os.clock() - (Track.warnUnits or -100) > 30 then
            Track.warnUnits = os.clock()
            notify("Auto Play", "Unit slot tidak terbaca. Taruh tiap unit sekali secara manual, atau isi nama unit di kolom.", 7)
        end
        return
    end
    local pts = getPath()
    if not pts then
        observeEnemyPath()
        pts = getPath()
    end
    if not pts then
        if os.clock() - (Track.warnPath or -100) > 30 then
            Track.warnPath = os.clock()
            notify("Auto Play", "Jalur musuh belum ketemu. Tandai titik jalur manual (tab Auto Play) atau tunggu musuh lewat.", 7)
        end
        return
    end
    local n = Track.autoPlaced or 0
    local list = placeCandidates(pts, math.clamp((Config.PlacePct or 15) / 100, 0, 1), n)
    if #list == 0 then return end
    local calls = 0
    for u = 0, #names - 1 do -- putar semua slot; unit yang gagal (mis. mahal) dilewati ke unit berikutnya
        local name = names[(n + u) % #names + 1]
        local tried = 0
        for _, c in ipairs(list) do
            if not Flags.AutoPlay or calls >= 6 then return end
            local pos = groundAt(c.pos)
            local bk = name .. "|" .. badKey(pos)
            local bad = Track.autoBad[bk]
            if (not tooClose(pos)) and not (bad and os.clock() - bad < 40) then
                tried, calls = tried + 1, calls + 1
                if placeAt(name, pos) then
                    Track.autoPlaced = n + 1
                    table.insert(Track.autoPos, pos)
                    return
                end
                Track.autoBad[bk] = os.clock() -- gagal dilewati 40 detik (bisa karena uang, jadi dicoba lagi nanti)
                if tried >= 2 then break end
                task.wait(0.3)
            end
        end
    end
end

---------------------------------------------------------------- SETTINGS: REJOIN / ANTI AFK
LP.Idled:Connect(function()
    pcall(function()
        VirtualUser:CaptureController()
        VirtualUser:ClickButton2(Vector2.new())
    end)
end)

local rejoining = false
local function rejoin()
    if rejoining then return end
    rejoining = true
    notify("Auto Rejoin", "Terputus, mencoba masuk lagi...", 5)
    task.spawn(function()
        while true do
            pcall(function()
                if game.PrivateServerId ~= "" then
                    TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LP)
                else
                    TeleportService:Teleport(game.PlaceId, LP)
                end
            end)
            task.wait(8)
        end
    end)
end
GuiService.ErrorMessageChanged:Connect(function(msg)
    if Flags.AutoRejoin and msg and msg ~= "" then rejoin() end
end)
pcall(function()
    CoreGui.RobloxPromptGui.promptOverlay.ChildAdded:Connect(function(c)
        if Flags.AutoRejoin and c.Name == "ErrorPrompt" then
            task.wait(1)
            rejoin()
        end
    end)
end)

local function queueExecute()
    if Track.execQueued then return end
    local q = queue_on_teleport or (syn and syn.queue_on_teleport) or (fluxus and fluxus.queue_on_teleport)
    if not q then notify("Auto Execute", "Executor tidak mendukung queue_on_teleport", 4) return end
    if pcall(q, ('task.wait(1) loadstring(game:HttpGet(%q))()'):format(SCRIPT_URL)) then
        Track.execQueued = true
    end
end
pcall(function()
    LP.OnTeleport:Connect(function()
        if Flags.AutoExecute then queueExecute() end
    end)
end)

task.spawn(function() -- walk around
    while true do
        task.wait(math.random(15, 30))
        if Flags.WalkAround then
            local ch = LP.Character
            local hum = ch and ch:FindFirstChildOfClass("Humanoid")
            local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
            if hum and hrp and hum.Health > 0 then
                hum:MoveTo(hrp.Position + Vector3.new(math.random(-6, 6), 0, math.random(-6, 6)))
                if math.random() < 0.4 then hum.Jump = true end
            end
        end
    end
end)

---------------------------------------------------------------- UI
local Main = Library.CreateMain({ Title = "Levian Hub", Desc = " | Tower Defense" })

local function tg(sec, flag, title, desc, cb)
    return sec.CreateToggle({ Title = title, Desc = desc, Default = Flags[flag] == true }, function(v)
        Flags[flag] = v
        saveConfig()
        if cb then cb(v) end
    end)
end

-- 1. About Us
do
    local p = Main.CreatePage({ Page_Title = "About Us" })
    local s = p.CreateSection({ Title = "About Us" })
    s.CreateLabel({ Title = "Levian Hub" })
    s.CreateButton({ Title = "Copy Link Discord" }, function()
        if copy(DISCORD_LINK) then notify("Levian Hub", "Link Discord disalin!", 3)
        else notify("Levian Hub", "Executor tidak mendukung clipboard: " .. DISCORD_LINK, 6) end
    end)
end

-- 2. Lobby
do
    local p = Main.CreatePage({ Page_Title = "Lobby" })
    local s = p.CreateSection({ Title = "Lobby" })
    local function savePos(key, label)
        return function()
            local hrp = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
            if not hrp then notify("Lobby", "Karakter belum siap", 3) return end
            Config[key] = { r3(hrp.Position.X), r3(hrp.Position.Y), r3(hrp.Position.Z) }
            saveConfig()
            notify("Lobby", "Posisi area " .. label .. " tersimpan", 3)
        end
    end
    s.CreateButton({ Title = "Claim Reward" }, function()
        if not act("ClaimReward") then notify("Claim Reward", "Belum ada remote/tombol. Learn di tab Spy.", 4) end
    end)
    tg(s, "AutoClaim", "Auto Claim Reward", "Claim berulang sesuai jeda (di lobby)")
    s.CreateButton({ Title = "Summon Units" }, function()
        task.spawn(function()
            local ok, rep = summonNow(false)
            notify("Summon", ok and ("OK: " .. tostring(rep)) or ("Gagal: " .. tostring(rep)), 5)
        end)
    end)
    tg(s, "AutoSummon", "Auto Summon Units", "Ke area summon lalu summon berulang (di lobby)")
    s.CreateButton({ Title = "Summon Event" }, function()
        task.spawn(function()
            local ok, rep = summonNow(true)
            notify("Summon Event", ok and ("OK: " .. tostring(rep)) or ("Gagal: " .. tostring(rep)), 5)
        end)
    end)
    tg(s, "AutoSummonEvent", "Auto Summon Event", "Ke area summon event lalu summon berulang (di lobby)")
    s.CreateButton({ Title = "Simpan posisi area Summon (berdiri di area)" }, savePos("SummonPos", "Summon"))
    s.CreateButton({ Title = "Simpan posisi area Summon Event (berdiri di area)" }, savePos("SummonEventPos", "Summon Event"))
end

-- 3. Joiner
do
    local p = Main.CreatePage({ Page_Title = "Joiner" })
    local s = p.CreateSection({ Title = "Joiner" })
    local ddMode, ddPad, ddMap
    local CLASSIC = { "Area 1 - Solo", "Area 2 - Duo", "Area 3 - Trio", "Area 4 - Squad" }
    local MAPS = { "map_farm", "map_toxic", "map_graveyard", "map_back_garden", "map_space", "map_dojo", "map_christmas",
        "map_volcano", "map_fantasy", "map_underwater", "map_island", "map_santa_workshop", "map_halloween_event26",
        "map_halloween_event", "map_dungeon_farm", "map_dungeon_jungle", "map_dungeon_tropical", "map_dungeon_toxic",
        "map_dungeon_graveyard", "map_dungeon_back_garden", "map_dungeon_space", "map_dungeon_dojo", "map_dungeon_halloween_event26" }
    local DIFFS = { "dif_easy", "dif_normal", "dif_halloween", "none" }

    local function padLabels(mode)
        local out = {}
        for i, pd in ipairs(Pads.groups[mode or ""] or {}) do
            local nm = (mode == "Play (Classic)" and CLASSIC[i]) or ("Area " .. i)
            out[#out + 1] = ("%d. %s (kapasitas %d)"):format(i, nm, pd.cap)
        end
        return out
    end
    local function refreshMaps()
        local pd = (#Pads.list > 0) and selectedPad() or nil
        local _, allowed = padMap(pd)
        if ddMap then ddMap.Refresh(allowed or MAPS) end
    end
    local function applySelection()
        ddMode.Refresh(Pads.order)
        if Config.JoinMode and Pads.groups[Config.JoinMode] then
            ddMode.SetValue(Config.JoinMode)
            local lbl = padLabels(Config.JoinMode)[Config.JoinPad or 1]
            if lbl then ddPad.SetValue(lbl) end
        end
        refreshMaps()
    end
    local function doScan(silent)
        scanPads()
        applySelection()
        if silent then return end
        local parts = {}
        for _, m in ipairs(Pads.order) do parts[#parts + 1] = m .. " " .. #Pads.groups[m] end
        for k in pairs(Pads.tele) do parts[#parts + 1] = "[teleport] " .. k end
        notify("Scan lobby", #parts > 0 and table.concat(parts, ", ") or "Tidak ada area lobby (harus di lobby)", 8)
    end
    local function teleTo(kind)
        if #Pads.list == 0 and not next(Pads.tele) then scanPads() end
        local pd = Pads.tele[kind]
        local hrp = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
        if pd and hrp then hrp.CFrame = CFrame.new(pd.pos + Vector3.new(0, 4, 0))
        else notify("Teleport", kind .. " tidak ditemukan (scan di lobby)", 4) end
    end

    ddMode = s.CreateDropdown({ Title = "Mode", List = {}, Default = Config.JoinMode }, function(v)
        if Config.JoinMode ~= v then Config.JoinPad = 1 end
        Config.JoinMode = v
        saveConfig()
        if ddPad then ddPad.Refresh(padLabels(v)) end
        refreshMaps()
    end)
    ddPad = s.CreateDropdown({ Title = "Area pembuatan (pad)", List = {} }, function(v)
        Config.JoinPad = tonumber(tostring(v):match("^(%d+)")) or 1
        saveConfig()
        refreshMaps()
    end)
    s.CreateButton({ Title = "Scan area lobby" }, function() task.spawn(doScan, false) end)

    ddMap = s.CreateDropdown({ Title = "Map", List = MAPS, Default = Config.MapId or "map_farm" }, function(v)
        Config.MapId = v
        saveConfig()
    end)
    s.CreateDropdown({ Title = "Difficulty (none = tanpa difficulty)", List = DIFFS, Default = Config.Difficulty or "dif_easy" }, function(v)
        Config.Difficulty = v
        saveConfig()
    end)
    s.CreateBox({ Title = "Modifier (khusus mode Modifiers)", Placeholder = "kosong = tanpa", Default = Config.Modifier or "" }, function(t)
        Config.Modifier = trim(t)
        saveConfig()
    end)
    tg(s, "JoinGlobal", "Global (gabung lobby pemain lain)", "Mati = lokal. Tidak berpengaruh kalau main solo")
    tg(s, "JoinEvent", "Event", "Aktif: mode Classic, Santa Showdown, Corn Maze, dan Survival otomatis ikut event")
    tg(s, "AutoJoin", "Auto Join Map", "Otomatis: masuk pad (default Play Area 1 Solo), set map, start lobby")
    s.CreateButton({ Title = "Join Sekarang" }, function()
        task.spawn(function()
            local ok, why = joinNow()
            if not ok then ok, why = act("Join") end
            notify("Join", ok and "Join dikirim" or ("Gagal: " .. tostring(why)), 5)
        end)
    end)
    s.CreateButton({ Title = "Teleport ke Trading Arena" }, function() teleTo("Trading Arena") end)
    s.CreateButton({ Title = "Teleport ke AFK" }, function() teleTo("AFK") end)
    s.CreateButton({ Title = "Copy info pad lobby" }, function()
        if #Pads.list == 0 then scanPads() end
        notify("Joiner", copy(padReport()) and "Info pad disalin" or "Clipboard tidak didukung", 3)
    end)
    task.spawn(function()
        task.wait(2)
        if inLobby() then doScan(true) end
    end)
end

-- 4. Game
do
    local p = Main.CreatePage({ Page_Title = "Game" })
    local s = p.CreateSection({ Title = "Game" })
    tg(s, "AutoNext", "Auto Next", "Lanjut ke wave berikutnya (cukup dinyalakan)", function(v)
        if not inGame() then return end
        if v then gcall("SetAutoSkip", true) elseif not Flags.AutoSkip then gcall("SetAutoSkip", false) end
    end)
    tg(s, "AutoReplay", "Auto Replay", "Ulang stage yang sama")
    tg(s, "AutoReturn", "Auto Return Lobby", "Jangan aktif bersamaan dengan Next/Replay")
    tg(s, "AutoSkip", "Auto Skip Wave", "Cukup dinyalakan (SetAutoSkip)", function(v)
        if not inGame() then return end
        if v then gcall("SetAutoSkip", true) elseif not Flags.AutoNext then gcall("SetAutoSkip", false) end
    end)
    tg(s, "AutoStart", "Auto Start", "Mulai match otomatis")
    tg(s, "AutoRestart", "Auto Restart", "Restart match otomatis")
    tg(s, "AutoCutscene", "Auto Skip Cutscene", "Lewati cutscene masuk map")
    local SPEEDS = { "1x", "2x", "3x (gamepass)" }
    s.CreateDropdown({ Title = "Kecepatan game", List = SPEEDS, Default = Config.GameSpeed and SPEEDS[Config.GameSpeed] or nil }, function(v)
        local n = tonumber(tostring(v):match("^(%d)"))
        if not n then return end
        Config.GameSpeed = n
        saveConfig()
        task.spawn(applySpeed)
    end)
    s.CreateSlider({ Title = "Jeda aksi (detik)", Min = 0.5, Max = 10, Default = Config.Delay or 2, Precise = true }, function(v)
        Config.Delay = v
        saveConfig()
    end)
end

-- 5. Auto Play
do
    local p = Main.CreatePage({ Page_Title = "Auto Play" })
    local s = p.CreateSection({ Title = "Auto Play" })
    tg(s, "AutoPlay", "Auto Play", "Taruh unit otomatis di dekat jalur musuh")
    s.CreateSlider({ Title = "Posisi placement (%)", Min = 1, Max = 100, Default = Config.PlacePct or 15 }, function(v)
        Config.PlacePct = v
        saveConfig()
    end)
    s.CreateLabel({ Title = "1% = dekat spawn musuh | 100% = dekat base" })
    s.CreateBox({ Title = "Unit auto play (kosong = semua slot)", Placeholder = "kosong / unit_a, unit_b", Default = Config.AutoUnits or "" }, function(t)
        Config.AutoUnits = tostring(t or "")
        saveConfig()
    end)
    s.CreateButton({ Title = "Cek unit slot" }, function()
        task.spawn(function()
            local list, src = detectUnits(true)
            notify("Unit slot", #list > 0 and (table.concat(list, ", ") .. " (" .. src .. ")") or "Tidak terbaca. Taruh tiap unit sekali manual atau isi kolom unit.", 9)
        end)
    end)
    s.CreateSlider({ Title = "Maks unit auto play", Min = 1, Max = 30, Default = Config.MaxAuto or 6 }, function(v)
        Config.MaxAuto = v
        saveConfig()
    end)
    tg(s, "PathReverse", "Balik arah jalur", "Aktifkan jika 1% ternyata dekat base")
    s.CreateButton({ Title = "Cek jalur" }, function()
        local pts = getPath()
        if not pts then notify("Jalur", "Belum ketemu (tandai titik manual atau tunggu musuh lewat)", 6) return end
        local _, total = pathInfo(pts)
        local a, b = pts[1], pts[#pts]
        notify("Jalur", ("%d titik | %d studs | spawn (%d,%d,%d) > base (%d,%d,%d)"):format(#pts, total, a.X, a.Y, a.Z, b.X, b.Y, b.Z), 8)
    end)
    s.CreateButton({ Title = "Tampilkan jalur & calon posisi (15 dtk)" }, function()
        local pts = getPath()
        if not pts then notify("Jalur", "Belum ketemu", 4) return end
        local old = workspace:FindFirstChild("LevianDebug")
        if old then old:Destroy() end
        local f = Instance.new("Folder")
        f.Name = "LevianDebug"
        f.Parent = workspace
        local function mark(pos, color)
            local m = Instance.new("Part")
            m.Anchored, m.CanCollide, m.CanQuery, m.CanTouch = true, false, false, false
            m.Shape = Enum.PartType.Ball
            m.Material = Enum.Material.Neon
            m.Size = Vector3.new(1.2, 1.2, 1.2)
            m.Color = color
            m.Position = pos + Vector3.new(0, 1, 0)
            m.Parent = f
        end
        for _, pp in ipairs(pts) do mark(pp, Color3.fromRGB(0, 255, 0)) end
        local list = placeCandidates(pts, math.clamp((Config.PlacePct or 15) / 100, 0, 1), Track.autoPlaced or 0)
        for i = 1, math.min(#list, 6) do mark(groundAt(list[i].pos), Color3.fromRGB(255, 60, 60)) end
        task.delay(15, function() if f.Parent then f:Destroy() end end)
        notify("Jalur", "Hijau = titik jalur, merah = calon posisi unit", 6)
    end)
    s.CreateButton({ Title = "Tandai titik jalur (urut spawn ke base)" }, function()
        local hrp = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
        if not hrp then notify("Jalur", "Karakter belum siap", 3) return end
        if type(Config.PathPoints) ~= "table" then Config.PathPoints = {} end
        table.insert(Config.PathPoints, { r3(hrp.Position.X), r3(hrp.Position.Y), r3(hrp.Position.Z) })
        Track.path = nil
        saveConfig()
        notify("Jalur manual", "Titik #" .. #Config.PathPoints .. " disimpan", 3)
    end)
    s.CreateButton({ Title = "Reset jalur manual" }, function()
        Config.PathPoints = {}
        Track.path = nil
        saveConfig()
        notify("Jalur manual", "Dihapus, kembali ke deteksi otomatis", 3)
    end)
    tg(s, "AutoUpgrade", "Auto Upgrade", "Upgrade semua unit milikmu (Learn 'Upgrade')")
    tg(s, "UpgradePlace", "Upgrade and Place", "Taruh unit dari macro terpilih lalu upgrade")
    tg(s, "FocusFarm", "Focus on Farm", "Hanya unit farm yang di-upgrade, farm ditaruh duluan")
    s.CreateBox({ Title = "Kata kunci farm", Placeholder = "farm,bank,cash", Default = Config.FarmKeys }, function(t)
        Config.FarmKeys = tostring(t or "")
        saveConfig()
    end)
end

-- 6. Macro
local ddMacro, lblMacro, RecToggle, PlayToggle
local function refreshMacros()
    if ddMacro then ddMacro.Refresh(listMacros()) end
end
do
    local p = Main.CreatePage({ Page_Title = "Macro" })
    local s = p.CreateSection({ Title = "Macro" })
    local newName, importText = "", ""

    ddMacro = s.CreateDropdown({ Title = "Select Macro", List = listMacros() }, function(v)
        Config.Macro = v
        saveConfig()
    end)
    if Config.Macro and loadMacro(Config.Macro) then ddMacro.SetValue(Config.Macro) else Config.Macro = nil end

    s.CreateBox({ Title = "Nama macro baru", Placeholder = "mis. Stage1" }, function(t) newName = sanitize(t) end)
    s.CreateButton({ Title = "Create Macro" }, function()
        if newName == "" then notify("Create Macro", "Isi nama macro dulu", 3) return end
        if not hasFS then notify("Create Macro", "Executor tidak mendukung file", 4) return end
        saveMacro(newName, { name = newName, version = 1, steps = {} })
        refreshMacros()
        ddMacro.SetValue(newName)
        notify("Create Macro", "Dibuat: " .. newName, 3)
    end)

    s.CreateButton({ Title = "Delete Select Macro" }, function()
        local n = Config.Macro
        if not n then notify("Delete Macro", "Pilih macro dulu", 3) return end
        pcall(function() delfile(macroPath(n)) end)
        Config.Macro = nil
        saveConfig()
        refreshMacros()
        ddMacro.SetValue(nil)
        notify("Delete Macro", "Dihapus: " .. n, 3)
    end)

    s.CreateBox({ Title = "Import (link / JSON)", Placeholder = "tempel di sini" }, function(t) importText = tostring(t or "") end)
    s.CreateButton({ Title = "Import Macro" }, function()
        local txt = trim(importText)
        if txt == "" then notify("Import Macro", "Tempel link atau JSON dulu", 3) return end
        local ok, data = pcall(function()
            if txt:match("^https?://") then txt = game:HttpGet(txt) end
            return HttpService:JSONDecode(txt)
        end)
        if not ok or type(data) ~= "table" or type(data.steps) ~= "table" then
            notify("Import Macro", "Format macro tidak valid", 4)
            return
        end
        local name = sanitize(data.name)
        if name == "" then name = "Import_" .. os.date("%H%M%S") end
        if hasFS and isfile(macroPath(name)) then name = name .. "_" .. os.date("%H%M%S") end
        data.name = name
        saveMacro(name, data)
        refreshMacros()
        ddMacro.SetValue(name)
        notify("Import Macro", "Tersimpan: " .. name .. " (" .. #data.steps .. " langkah)", 4)
    end)

    s.CreateButton({ Title = "Copy Macro Link" }, function()
        local data = loadMacro(Config.Macro)
        if not data then notify("Copy Macro Link", "Pilih macro dulu", 3) return end
        local json = HttpService:JSONEncode(data)
        local ok, res = pcall(function()
            return httpRequest({ Url = "https://paste.rs", Method = "POST", Headers = { ["Content-Type"] = "text/plain" }, Body = json })
        end)
        local link = ok and res and tostring(res.Body or ""):match("https?://%S+")
        if link and copy(link) then
            notify("Copy Macro Link", "Link disalin (paste.rs, bersifat publik): " .. link, 6)
        elseif copy(json) then
            notify("Copy Macro Link", "Upload gagal, JSON macro disalin sebagai gantinya", 6)
        else
            notify("Copy Macro Link", "Gagal: executor tidak mendukung request/clipboard", 5)
        end
    end)

    lblMacro = s.CreateLabel({ Title = "Info macro: -" })
    s.CreateButton({ Title = "Check Macro Unit" }, function()
        local data = loadMacro(Config.Macro)
        if not data then notify("Check Macro", "Pilih macro dulu", 3) return end
        local c, names, dur = macroInfo(data)
        lblMacro.SetText(("Langkah %d | Place %d | Upgrade %d | Sell %d | %ds"):format(#data.steps, c.Place or 0, c.Upgrade or 0, c.Sell or 0, math.floor(dur)))
        notify("Unit di macro", #names > 0 and table.concat(names, ", ") or "(tidak ada nama unit terbaca)", 6)
    end)

    PlayToggle = tg(s, "PlayMacro", "Play Macro", "Aktif = macro diulang otomatis tiap match baru", function() Track.macroDone = nil end)
    tg(s, "IgnoreTime", "Ignore Time", "Macro jalan tanpa menunggu wave atau waktu")
    s.CreateButton({ Title = "Cek Wave saat ini" }, function()
        local w = getWave(true)
        notify("Wave", w and ("Wave " .. w .. (WaveLabel and (" | " .. WaveLabel:GetFullName() .. ' | "' .. WaveLabel.Text .. '"') or "")) or "Wave tidak terbaca (macro memakai waktu)", 8)
    end)

    local lblRec = s.CreateLabel({ Title = "Rekaman: -" })
    Rec.OnStep = function(n, k) lblRec.SetText(("Rekaman: %d langkah (terakhir: %s)"):format(n, k)) end

    local function finishRecording()
        local steps = Rec.Steps
        if #steps == 0 then notify("Record Macro", "Tidak ada langkah terekam", 4) return end
        local t0 = math.huge
        for _, st in ipairs(steps) do t0 = math.min(t0, st.t) end
        for _, st in ipairs(steps) do st.t = r3(st.t - t0) end
        table.sort(steps, function(a, b) return a.t < b.t end)
        local cur = loadMacro(Config.Macro)
        local name = Config.Macro
        if not name or (cur and #cur.steps > 0) then name = "Macro_" .. os.date("%H%M%S") end
        saveMacro(name, { name = name, version = 1, steps = steps })
        refreshMacros()
        ddMacro.SetValue(name)
        notify("Record Macro", "Tersimpan: " .. name .. " (" .. #steps .. " langkah)", 5)
    end

    RecToggle = s.CreateToggle({ Title = "Record Macro", Desc = "Ikuti aksimu: taruh unit, upgrade, sell" }, function(v)
        if v then
            if not hooked then
                notify("Record Macro", "Executor tidak mendukung hookmetamethod", 5)
                task.defer(function() RecToggle.SetValue(false) end)
                return
            end
            Rec.Steps, Rec.Start, Spy.Recording = {}, os.clock(), true
            lblRec.SetText("Rekaman: merekam...")
            notify("Record Macro", "Merekam... taruh unit & upgrade seperti biasa", 4)
        elseif Spy.Recording then
            Spy.Recording = false
            finishRecording()
        end
    end)
end

-- 7. Settings
do
    local p = Main.CreatePage({ Page_Title = "Settings" })
    local s = p.CreateSection({ Title = "Settings" })
    tg(s, "AutoExecute", "Auto Execute", "Jalankan script otomatis setelah teleport/rejoin", function(v)
        if v then queueExecute() end
    end)
    tg(s, "AutoMinimize", "Auto Minimize", "Sembunyikan UI otomatis setelah dimuat", function(v)
        if v then task.delay(2, function() Main.SetVisible(false) end) end
    end)
    tg(s, "WalkAround", "Walk Around", "Gerak acak kecil + anti-AFK supaya tidak terdeteksi idle")
    tg(s, "AutoRejoin", "Auto Rejoin", "Masuk lagi jika disconnect / terkick")
    s.CreateDropdown({ Title = "Metode klik tombol", List = { "Auto", "Mouse", "Signal" }, Default = Config.ClickMode or "Auto" }, function(v)
        Config.ClickMode = v
        saveConfig()
    end)

end

-- 8. Spy
do
    local p = Main.CreatePage({ Page_Title = "Spy" })
    local s = p.CreateSection({ Title = "Spy & Learn" })
    local lblLast = s.CreateLabel({ Title = "Remote terakhir: -" })
    Spy.OnLog = function(txt) lblLast.SetText("Remote terakhir: " .. txt) end
    local lblHook = s.CreateLabel({ Title = "Hook: ..." })
    task.spawn(function()
        while true do
            lblHook.SetText(("Hook: %s | panggilan: %d (diabaikan %d)"):format(hooked and "aktif" or "TIDAK ADA", Spy.Total or 0, Spy.Ignored or 0))
            lblLast.SetText("Remote terakhir: " .. tostring(Spy.Last))
            task.wait(1.5)
        end
    end)

    s.CreateDropdown({ Title = "Aksi", List = ActionKeys, Default = Spy.Selected }, function(v) Spy.Selected = v end)

    s.CreateButton({ Title = "Learn (lalu lakukan aksinya di game)" }, function()
        if not hooked then notify("Spy", "Executor tidak mendukung hookmetamethod", 5) return end
        local key = Spy.Selected
        Spy.Learning = key
        local id = os.clock()
        Spy.LearnId = id
        notify("Learn: " .. key, "Sekarang klik/lakukan aksi itu di game (30 detik)", 5)
        task.delay(30, function()
            if Spy.Learning == key and Spy.LearnId == id then
                Spy.Learning = nil
                notify("Learn", "Waktu habis, tidak ada remote tertangkap", 3)
            end
        end)
    end)
    s.CreateButton({ Title = "Batal Learn" }, function() Spy.Learning = nil end)

    -- Learn tombol GUI: rekam klik berurutan (untuk aksi yang tidak memakai remote, mis. Join map)
    local UIS = game:GetService("UserInputService")
    local ClickLearn
    local function insideOwn(x, y)
        for _, root in ipairs({ CoreGui, gethui and gethui() or nil }) do
            local g = root and root:FindFirstChild("Levian Hub GUI")
            local w = g and g:FindFirstChildOfClass("Frame")
            if w and w.Visible then
                local pp, sz = w.AbsolutePosition, w.AbsoluteSize
                if x >= pp.X and x <= pp.X + sz.X and y >= pp.Y - 40 and y <= pp.Y + sz.Y + 40 then return true end
            end
        end
        return false
    end
    UIS.InputBegan:Connect(function(i)
        if not ClickLearn then return end
        if i.UserInputType ~= Enum.UserInputType.MouseButton1 and i.UserInputType ~= Enum.UserInputType.Touch then return end
        local pg = LP:FindFirstChildOfClass("PlayerGui")
        if not pg then return end
        local ix, iy = i.Position.X, i.Position.Y
        if insideOwn(ix, iy) then return end
        local inset = GuiService:GetGuiInset()
        local b
        for _, py in ipairs({ iy, iy - inset.Y }) do
            local ok, objs = pcall(function() return pg:GetGuiObjectsAtPosition(ix, py) end)
            if ok then
                for _, o in ipairs(objs) do
                    if (o:IsA("TextButton") or o:IsA("ImageButton")) and not isOwn(o) then b = o break end
                end
            end
            if b then break end
        end
        local path = b and btnPath(b)
        if path then
            table.insert(ClickLearn.list, path)
            notify("Tombol #" .. #ClickLearn.list, b.Name, 2)
        end
    end)
    s.CreateButton({ Title = "Learn Tombol GUI (klik berurutan)" }, function()
        ClickLearn = { key = Spy.Selected, list = {} }
        notify("Learn Tombol: " .. Spy.Selected, "Klik tombol-tombol di game berurutan, lalu tekan 'Selesai Learn Tombol'", 6)
    end)
    s.CreateButton({ Title = "Selesai Learn Tombol" }, function()
        if not ClickLearn then return end
        if #ClickLearn.list == 0 then
            notify("Learn Tombol", "Tidak ada tombol terekam", 3)
        else
            Config.Buttons[ClickLearn.key] = ClickLearn.list
            saveConfig()
            notify("Tersimpan: " .. ClickLearn.key, #ClickLearn.list .. " tombol", 4)
        end
        ClickLearn = nil
    end)

    local logMap = {}
    local ddLog = s.CreateDropdown({ Title = "Log remote", List = {} }, function() end)
    local function refreshLog()
        local list = {}
        logMap = {}
        for i = #Spy.Log, 1, -1 do
            local e = Spy.Log[i]
            local a1 = e.packed.n > 0 and fmtVal(e.packed[1]) or ""
            local label = ("#%d %s %s"):format(e.id, e.remote.Name, a1:sub(1, 22))
            list[#list + 1] = label
            logMap[label] = e
        end
        ddLog.Refresh(list)
    end
    s.CreateButton({ Title = "Refresh Log" }, refreshLog)
    s.CreateButton({ Title = "Pakai log terpilih untuk Aksi" }, function()
        local sel = ddLog.GetValue()
        local e = sel and logMap[sel]
        if not e then notify("Spy", "Pilih entri log dulu (Refresh Log)", 3) return end
        assignLearn(Spy.Selected, e.remote, e.method, e.packed)
    end)

    s.CreateButton({ Title = "Blokir remote log terpilih" }, function()
        local sel = ddLog.GetValue()
        local e = sel and logMap[sel]
        if not e then notify("Spy", "Pilih entri log dulu (Refresh Log)", 3) return end
        Config.Blocked = (tostring(Config.Blocked or "") ~= "" and (Config.Blocked .. ",") or "") .. e.remote.Name
        saveConfig()
        notify("Spy", "Diblokir dari log: " .. e.remote.Name, 3)
    end)
    s.CreateToggle({ Title = "Spy Log aktif", Default = true }, function(v) Spy.Enabled = v end)
    s.CreateToggle({ Title = "Log semua remote (tanpa filter)" }, function(v) Spy.LogAll = v end)
    s.CreateButton({ Title = "Copy Log" }, function()
        local lines = {}
        for _, e in ipairs(Spy.Log) do
            local parts = {}
            for i = 1, e.packed.n do parts[#parts + 1] = fmtVal(e.packed[i]) end
            lines[#lines + 1] = ("[%s] %s:%s(%s)"):format(e.time, e.remote:GetFullName(), e.method, table.concat(parts, ", "))
        end
        if copy(table.concat(lines, "\n")) then notify("Spy", #lines .. " baris log disalin", 3)
        else notify("Spy", "Clipboard tidak didukung", 3) end
    end)

    s.CreateButton({ Title = "Test Aksi terpilih" }, function()
        local ok, rep = act(Spy.Selected)
        notify("Test " .. Spy.Selected, ok and ("OK: " .. tostring(rep)) or ("Gagal: " .. tostring(rep)), 5)
    end)
    s.CreateButton({ Title = "Hapus Learned aksi terpilih" }, function()
        Config.Learned[Spy.Selected] = nil
        Config.Buttons[Spy.Selected] = nil
        Runtime[Spy.Selected] = nil
        saveConfig()
        notify("Spy", "Dihapus: " .. Spy.Selected, 3)
    end)
    s.CreateButton({ Title = "Status Learned" }, function()
        local ok, no = {}, {}
        for _, k in ipairs(ActionKeys) do
            if Config.Learned[k] or Config.Buttons[k] then ok[#ok + 1] = k else no[#no + 1] = k end
        end
        notify("Sudah di-learn", #ok > 0 and table.concat(ok, ", ") or "-", 6)
        notify("Belum", #no > 0 and table.concat(no, ", ") or "-", 6)
    end)
    s.CreateBox({ Title = "Blokir remote (koma)", Placeholder = "mis. Footstep,Sound", Default = Config.Blocked }, function(t)
        Config.Blocked = tostring(t or "")
        saveConfig()
    end)
end

-- 9. Spy Lobby
do
    local p = Main.CreatePage({ Page_Title = "Spy Lobby" })
    local s = p.CreateSection({ Title = "Area interaksi (lobby)" })
    local recs, byLabel = {}, {}
    local ddArea = s.CreateDropdown({ Title = "Hasil scan", List = {} }, function() end)
    local NAMEWORDS = { "zone", "area", "pad", "teleport", "portal", "lobby", "queue", "join", "match", "start", "map", "trigger", "interact", "hitbox", "enter", "elevator", "door", "gate" }

    local function myPos()
        local hrp = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
        return hrp and hrp.Position
    end

    local function ctxTexts(part)
        local out, cnt = {}, 0
        local root = part:FindFirstAncestorOfClass("Model") or part.Parent
        if root then
            for _, d in ipairs(root:GetDescendants()) do
                cnt = cnt + 1
                if cnt > 400 or #out >= 4 then break end
                if d:IsA("TextLabel") and d.Text ~= "" then out[#out + 1] = (d.Text:gsub("%s+", " ")) end
            end
        end
        return table.concat(out, " | ")
    end

    local function attrsOf(inst)
        local out = {}
        for k, v in pairs(inst:GetAttributes()) do
            out[#out + 1] = k .. "=" .. tostring(v)
            if #out >= 6 then break end
        end
        return table.concat(out, ", ")
    end

    local function scan()
        recs = {}
        local me = myPos()
        local seen = {}
        local function add(kind, inst, part, extra)
            if not part or not part:IsA("BasePart") or seen[inst] then return end
            seen[inst] = true
            recs[#recs + 1] = { kind = kind, inst = inst, part = part, extra = extra or "", dist = me and (part.Position - me).Magnitude or 0 }
        end
        local n = 0
        for _, d in ipairs(workspace:GetDescendants()) do
            n = n + 1
            if n % 3000 == 0 then task.wait() end
            if d:IsA("ProximityPrompt") and not (d:GetFullName():lower():find("snowball", 1, true) or d:GetFullName():lower():find("storyline", 1, true)) then
                local part = d.Parent
                if part and not part:IsA("BasePart") then
                    part = part:IsA("Attachment") and part.Parent or part:FindFirstChildWhichIsA("BasePart", true)
                end
                add("Prompt", d, part, ("Action='%s' Object='%s' Hold=%s Jarak=%s"):format(d.ActionText, d.ObjectText, tostring(d.HoldDuration), tostring(d.MaxActivationDistance)))
            elseif d:IsA("ClickDetector") then
                add("Click", d, d.Parent, "Jarak=" .. tostring(d.MaxActivationDistance))
            elseif d:IsA("TouchTransmitter") then
                local tp = d.Parent
                if not (tp and tp.Parent and tp.Parent.Name == "Cage") then add("Touch", tp, tp, "TouchInterest") end
            elseif d:IsA("BasePart") then
                local nm = d.Name:lower()
                for _, w in ipairs(NAMEWORDS) do
                    if nm:find(w, 1, true) and ((not d.CanCollide) or d.Transparency > 0.3) then
                        add("Zona?", d, d, "CanCollide=" .. tostring(d.CanCollide) .. " Transparansi=" .. tostring(d.Transparency))
                        break
                    end
                end
            end
        end
        table.sort(recs, function(a, b) return a.dist < b.dist end)
        local caps, cnt, final = { Touch = 60, ["Zona?"] = 40 }, {}, {}
        for _, r in ipairs(recs) do
            cnt[r.kind] = (cnt[r.kind] or 0) + 1
            local keep = r.inst.Name:lower():find("interaction", 1, true)
            if keep or not caps[r.kind] or cnt[r.kind] <= caps[r.kind] then final[#final + 1] = r end
        end
        recs = final
        local list = {}
        byLabel = {}
        for i, r in ipairs(recs) do
            if i <= 60 then
                r.text = ctxTexts(r.part)
                r.attrs = attrsOf(r.inst)
            end
            local label = ("#%d [%s] %s (%dm)"):format(i, r.kind, r.inst:GetFullName():sub(-55), r.dist)
            list[#list + 1] = label
            byLabel[label] = r
        end
        ddArea.Refresh(list)
        local c = {}
        for _, r in ipairs(recs) do c[r.kind] = (c[r.kind] or 0) + 1 end
        local parts = {}
        for k, v in pairs(c) do parts[#parts + 1] = k .. " " .. v end
        notify("Scan lobby", #recs > 0 and table.concat(parts, ", ") or "Tidak ada area interaksi ditemukan", 6)
    end

    local function sel()
        local v = ddArea.GetValue()
        local r = v and byLabel[v]
        if not r then notify("Spy Lobby", "Pilih hasil scan dulu", 3) end
        return r
    end

    local function reportOf(r)
        local pp, sz = r.part.Position, r.part.Size
        return ("[%s] %s\n  pos=(%.1f, %.1f, %.1f) size=(%.1f, %.1f, %.1f) jarak=%dm\n  %s\n  teks: %s\n  atribut: %s"):format(
            r.kind, r.inst:GetFullName(), pp.X, pp.Y, pp.Z, sz.X, sz.Y, sz.Z, r.dist, r.extra, r.text or "-", r.attrs or "-")
    end

    s.CreateButton({ Title = "Scan Lobby (area interaksi)" }, function() task.spawn(scan) end)
    s.CreateButton({ Title = "Teleport ke area terpilih" }, function()
        local r = sel()
        local hrp = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
        if r and hrp then hrp.CFrame = CFrame.new(r.part.Position + Vector3.new(0, r.part.Size.Y / 2 + 3, 0)) end
    end)
    s.CreateButton({ Title = "Trigger area terpilih" }, function()
        local r = sel()
        if r then
            local ok = triggerInst(r.inst, r.kind)
            notify("Trigger", ok and "Terkirim" or "Gagal (executor tidak mendukung / bukan tipe yang bisa di-trigger)", 4)
        end
    end)
    s.CreateButton({ Title = "Pakai sebagai area Join" }, function()
        local r = sel()
        if not r then return end
        local pp = r.part.Position
        Config.JoinPos = { r3(pp.X), r3(pp.Y + r.part.Size.Y / 2 + 3), r3(pp.Z) }
        Config.JoinTarget = { path = pathOf(r.inst), kind = r.kind }
        saveConfig()
        notify("Joiner", "Area join disimpan (teleport + trigger saat Join)", 4)
    end)
    local function useAsArea(posKey, targetKey, label)
        local r = sel()
        if not r then return end
        local pp = r.part.Position
        Config[posKey] = { r3(pp.X), r3(pp.Y + r.part.Size.Y / 2 + 3), r3(pp.Z) }
        Config[targetKey] = { path = pathOf(r.inst), kind = r.kind }
        saveConfig()
        notify("Lobby", "Area " .. label .. " disimpan", 4)
    end
    s.CreateButton({ Title = "Pakai sebagai area Summon" }, function() useAsArea("SummonPos", "SummonTarget", "Summon") end)
    s.CreateButton({ Title = "Pakai sebagai area Summon Event" }, function() useAsArea("SummonEventPos", "SummonEventTarget", "Summon Event") end)
    s.CreateButton({ Title = "Copy semua hasil scan" }, function()
        local lines = {}
        for _, r in ipairs(recs) do lines[#lines + 1] = reportOf(r) end
        notify("Spy Lobby", copy(table.concat(lines, "\n\n")) and (#lines .. " area disalin") or "Clipboard tidak didukung", 4)
    end)

    -- spy live: prompt yang muncul & area sentuh yang diinjak karakter
    local logs, lastLog, conns = {}, {}, {}
    local lblEv = s.CreateLabel({ Title = "Interaksi terakhir: -" })
    local function addLog(kind, inst, extra)
        local key = kind .. inst:GetFullName()
        if lastLog[key] and os.clock() - lastLog[key] < 2 then return end
        lastLog[key] = os.clock()
        logs[#logs + 1] = ("[%s] %s %s%s"):format(os.date("%H:%M:%S"), kind, inst:GetFullName(), extra or "")
        if #logs > 100 then table.remove(logs, 1) end
        lblEv.SetText("Interaksi terakhir: " .. kind .. " " .. inst.Name)
    end
    local function connectChar(ch)
        local hrp = ch:WaitForChild("HumanoidRootPart", 5)
        if not hrp then return end
        conns[#conns + 1] = hrp.Touched:Connect(function(other)
            if other and other.Parent and other:FindFirstChild("TouchInterest") then
                addLog("Touch", other, (" pos=(%d,%d,%d)"):format(other.Position.X, other.Position.Y, other.Position.Z))
            end
        end)
    end
    s.CreateToggle({ Title = "Spy interaksi karakter (live)", Desc = "Catat prompt & area sentuh yang kamu dekati/injak" }, function(v)
        for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
        conns = {}
        if not v then return end
        local PPS = game:GetService("ProximityPromptService")
        conns[#conns + 1] = PPS.PromptShown:Connect(function(pr) addLog("PromptShown", pr, (" Action='%s'"):format(pr.ActionText)) end)
        conns[#conns + 1] = PPS.PromptTriggered:Connect(function(pr) addLog("PromptTriggered", pr, "") end)
        if LP.Character then task.spawn(connectChar, LP.Character) end
        conns[#conns + 1] = LP.CharacterAdded:Connect(function(ch) task.spawn(connectChar, ch) end)
    end)
    s.CreateButton({ Title = "Copy log interaksi" }, function()
        notify("Spy Lobby", copy(table.concat(logs, "\n")) and (#logs .. " baris disalin") or "Clipboard tidak didukung", 3)
    end)
end

---------------------------------------------------------------- LOOP FITUR
local function loopFlag(flag, gate, fn, delayMul)
    task.spawn(function()
        while true do
            if Flags[flag] and gate() then pcall(fn) end
            task.wait((Config.Delay or 2) * (delayMul or 1))
        end
    end)
end

loopFlag("AutoClaim", inLobby, function() act("ClaimReward") end, 5)
loopFlag("AutoSummon", inLobby, function() summonNow(false) end, 2)
loopFlag("AutoSummonEvent", inLobby, function() summonNow(true) end, 2)
loopFlag("AutoJoin", inLobby, function()
    local ok = joinNow()
    if not ok then act("Join") end
end)
loopFlag("AutoCutscene", inGame, function()
    if os.clock() - (Track.matchStart or 0) < 120 then
        gcall("SkipMapEntryCutscene")
        if Config.Buttons.Cutscene then pressPaths("Cutscene") end
    end
end, 0.5)

loopFlag("AutoReplay", inGame, function() act("Replay") end)
loopFlag("AutoReturn", inGame, function() act("ReturnLobby") end)
loopFlag("AutoStart", function() return true end, function() act("Start") end)
loopFlag("AutoRestart", inGame, function() act("Restart") end)

loopFlag("AutoUpgrade", inGame, function()
    if not Flags.UpgradePlace then upgradeAll(Flags.FocusFarm) end
end)
loopFlag("UpgradePlace", inGame, placeAndUpgrade)
loopFlag("AutoPlay", inGame, autoPlayStep, 2)

task.spawn(function() -- pengawas match + pemutar macro
    local lastKey = contextKey()
    task.delay(4, applySpeed)
    while true do
        local key = contextKey()
        if key ~= lastKey then
            lastKey = key
            onNewMatch()
            task.spawn(applyAutoSkip)
            task.spawn(applySpeed)
        end
        if Flags.PlayMacro and inGame() and Track.macroDone ~= key then
            local data = loadMacro(Config.Macro)
            if data and #data.steps > 0 then
                Track.macroDone = key
                pcall(playMacroOnce, data, key)
            else
                PlayToggle.SetValue(false)
                notify("Play Macro", "Pilih macro yang berisi langkah dulu", 4)
            end
        end
        task.wait(1)
    end
end)

if not hooked then
    notify("Levian Hub", "hookmetamethod tidak ada: Spy/Learn/Record nonaktif, fallback tekan tombol GUI tetap jalan", 7)
else
    notify("Levian Hub", "Siap. Buka tab Spy untuk Learn aksi game.", 4)
end
