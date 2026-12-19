--[[
    LevianHub - Hide and Seek Extreme (PlaceId 205224386)

    -- Source by: Luna.dev (c) 2026 (open source "Hide and Seek Extreme")
    Original attribution: Luna.dev. The UI was replaced with LevianUI and the
    branding changed; the game logic is kept. Modifications and redistribution
    remain subject to the original project's licenses and third-party
    permissions. Please keep this credit.
]]

local BASE_URL = 'https://raw.githubusercontent.com/PanX77/Levian/refs/heads/main/'
local SCRIPT_FILE = 'HideSeek.lua'
local RELOAD_URL = BASE_URL .. SCRIPT_FILE
local LIB_URL = 'https://raw.githubusercontent.com/PanX77/Levian/refs/heads/main/LevianUI.lua'
local DISCORD = 'https://discord.gg/Mc2YpMT2cF'

if game.PlaceId ~= 205224386 then
    warn('[LevianHub] this script is for hide and seek extreme (205224386).')
    return
end

local players = game:GetService('Players')
local replicatedstorage = game:GetService('ReplicatedStorage')
local runservice = game:GetService('RunService')
local userinputservice = game:GetService('UserInputService')
local lighting = game:GetService('Lighting')
local collectionservice = game:GetService('CollectionService')
local httpservice = game:GetService('HttpService')
local tweenservice = game:GetService('TweenService')
local marketplace = game:GetService('MarketplaceService')
local statsservice = game:GetService('Stats')
local virtualuser = game:GetService('VirtualUser')
local teleportservice = game:GetService('TeleportService')
local localplayer = players.LocalPlayer
local playergui = localplayer:WaitForChild('PlayerGui')
local gamedata = replicatedstorage:WaitForChild('GameData', 12)

if not gamedata then
    warn('[LevianHub] game data is unavailable.')
    return
end

local Env = type(getgenv) == 'function' and getgenv() or _G
if type(Env.LevianHubHideSeekCleanup) == 'function' then
    pcall(Env.LevianHubHideSeekCleanup)
end

local function guiparent()
    if type(gethui) == 'function' then
        local ok, result = pcall(gethui)
        if ok and typeof(result) == 'Instance' then return result end
    end
    local core = game:GetService('CoreGui')
    local ok = pcall(function()
        local probe = Instance.new('Folder')
        probe.Parent = core
        probe:Destroy()
    end)
    return ok and core or playergui
end

for _, name in ipairs({ 'LevianHub_HideSeek_HUD', 'LevianHub_HideSeek_EarlyIt' }) do
    local old = guiparent():FindFirstChild(name)
    if old then old:Destroy() end
end

local loaded, Library = pcall(function()
    return loadstring(game:HttpGet(LIB_URL))()
end)
if not loaded or type(Library) ~= 'table' then
    warn('[LevianHub] Failed to load LevianUI: ' .. tostring(Library))
    return
end

local palette = {
    background = Color3.fromRGB(13, 11, 21),
    side = Color3.fromRGB(17, 14, 28),
    surface = Color3.fromRGB(20, 17, 32),
    card = Color3.fromRGB(26, 22, 41),
    raised = Color3.fromRGB(36, 29, 55),
    accent = Color3.fromRGB(180, 142, 255),
    accentmid = Color3.fromRGB(112, 82, 190),
    accentdark = Color3.fromRGB(62, 42, 100),
    border = Color3.fromRGB(50, 42, 70),
    text = Color3.fromRGB(238, 233, 248),
    muted = Color3.fromRGB(172, 162, 192),
    dim = Color3.fromRGB(125, 112, 150),
    lilac = Color3.fromRGB(214, 188, 255),
    success = Color3.fromRGB(130, 209, 177),
    danger = Color3.fromRGB(243, 159, 173),
    gold = Color3.fromRGB(255, 211, 102),
    portal = Color3.fromRGB(87, 218, 245),
    jump = Color3.fromRGB(107, 233, 169),
    glue = Color3.fromRGB(247, 163, 88),
    camera = Color3.fromRGB(239, 148, 237)
}

local alive = true
local connections, cleanups = {}, {}
local started_at = os.clock()
local S = {
    selected = nil, spectating = nil, return_cframe = nil,
    minimized = false, afk_pulses = 0, last_pulse = os.clock(), fling_active = false
}

local settings = {
    esp = true, labels = true, distance = true, credit_esp = true, teleporter_esp = true,
    fullbright = false, speed = true, jump = true, noclip = false, infinite_jump = false,
    auto_seek = false, auto_credits = false, auto_evade = false,
    pull_credits = false, pull_lobby = false, it_no_cooldown = false, it_keep_active = false,
    early_it = true, jump_pad_esp = true, seeker_radius_esp = true, closest_credit_esp = true,
    camera_esp = true, glue_esp = true, seeker_warning_distance = 45,
    auto_buy = false, auto_farm = false, anti_afk = true, auto_server_hop = true,
    lobby_plate = false
}

local initial_humanoid = localplayer.Character and localplayer.Character:FindFirstChildOfClass('Humanoid')
local move = {
    speed = math.floor(((initial_humanoid and initial_humanoid.WalkSpeed or 16) * 1.06) * 10 + 0.5) / 10,
    jump = math.floor(((initial_humanoid and initial_humanoid.JumpPower or 50) * 1.06) * 10 + 0.5) / 10,
    subtle_speed = true,
    subtle_jump = true
}


local V = { overlays = {}, credits = {}, tele = {}, hz = { jump = {}, glue = {}, camera = {} } }
local M = { collisions = {}, baselines = setmetatable({}, { __mode = 'k' }) }
local F = {
    pulled_credits = {}, loop_origin = nil,
    credit_attempts = 0, pull_credit_attempts = 0, lobby_targets = 0, pull_ticks = 0,
    lobby_cursor = 0, lobby_target = nil, lobby_started = 0, last_touch = 0, credit_inflight = false,
    verified_gains = 0, credit_last = nil,
    safe_positions = {}, last_safe = 0, last_escape = 0, last_notice = 0
}
local A = {
    handler = nil, set_original = nil, mark_original = nil, set_hook = nil, mark_hook = nil,
    active = false, active_known = false, last_clear = 0, intercepts = 0, clears = 0, err = nil,
    attempts = 0, name = 'Unknown', last_result = 'Not tested', last_attempt = 0,
    sprint_first = nil, last_character = nil,
    practice_end = 0, practice_camera = nil, objects = {}
}
local recent_credits = setmetatable({}, { __mode = 'k' })

local storage = { path = 'Levian Hub/HideSeek.json', revision = 0, loaded = false }
storage.state = 'Settings will be saved in ' .. storage.path
do
    local defaults = {}
    for key, value in pairs(settings) do defaults[key] = value end
    storage.defaults = defaults

    local function available()
        return type(readfile) == 'function' and type(writefile) == 'function' and type(makefolder) == 'function'
    end
    local function ensure_directories()
        if not available() then return false end
        for _, directory in ipairs({ 'Levian Hub' }) do
            if type(isfolder) ~= 'function' or not isfolder(directory) then
                local ok = pcall(makefolder, directory)
                if not ok and type(isfolder) == 'function' and not isfolder(directory) then
                    return false
                end
            end
        end
        return true
    end
    local function apply(saved)
        if type(saved) ~= 'table' or saved.schema ~= 1 or type(saved.options) ~= 'table' then
            return false
        end
        for key, original in pairs(defaults) do
            local value = saved.options[key]
            if type(value) == type(original) then
                settings[key] = key == 'seeker_warning_distance' and math.clamp(value, 10, 150) or value
            end
        end
        if type(saved.speed_value) == 'number' then move.speed = math.clamp(saved.speed_value, 0, 150) end
        if type(saved.jump_value) == 'number' then move.jump = math.clamp(saved.jump_value, 0, 200) end
        if type(saved.subtle_speed) == 'boolean' then move.subtle_speed = saved.subtle_speed end
        if type(saved.subtle_jump) == 'boolean' then move.subtle_jump = saved.subtle_jump end
        return true
    end
    local function load()
        if not available() then
            storage.state = 'File APIs unavailable in this executor; settings only last for this session.'
            return false
        end
        local ok, content = pcall(readfile, storage.path)
        if not ok then
            storage.state = 'No saved settings found; preferences will be saved automatically.'
            return false
        end
        local decoded, data = pcall(httpservice.JSONDecode, httpservice, content)
        if decoded and apply(data) then
            storage.loaded = true
            storage.state = 'Restored saved preferences from ' .. storage.path
            return true
        end
        storage.state = 'Settings file is invalid; defaults were used.'
        return false
    end
    function storage.save()
        if not ensure_directories() then
            storage.state = 'Could not create settings folder; check executor file access.'
            if storage.label and storage.label.Parent then storage.label.Text = storage.state end
            return false
        end
        local options = {}
        for key in pairs(defaults) do options[key] = settings[key] end
        local encoded, result = pcall(httpservice.JSONEncode, httpservice, {
            schema = 1,
            options = options,
            speed_value = move.speed,
            jump_value = move.jump,
            subtle_speed = move.subtle_speed,
            subtle_jump = move.subtle_jump
        })
        if not encoded then
            storage.state = 'Unable to encode settings.'
            return false
        end
        local ok = pcall(writefile, storage.path, result)
        storage.state = ok and ('Saved preferences to ' .. storage.path) or 'Could not write settings file.'
        if storage.label and storage.label.Parent then storage.label.Text = storage.state end
        return ok
    end
    function storage.schedule()
        storage.revision += 1
        local revision = storage.revision
        task.delay(0.65, function()
            if alive and revision == storage.revision then storage.save() end
        end)
    end
    local function migrate_old_settings()
        if not available() or type(isfile) ~= 'function' then return end
        local old_path = 'luna.dev/scripts/hide_and_seek_extreme.json'
        local ok_old, has_old = pcall(isfile, old_path)
        local ok_new, has_new = pcall(isfile, storage.path)
        if ok_old and has_old and ok_new and not has_new and ensure_directories() then
            local read_ok, data = pcall(readfile, old_path)
            if read_ok and type(data) == 'string' then pcall(writefile, storage.path, data) end
        end
    end
    migrate_old_settings()
    load()
    settings.auto_buy = false 
end
local original_lighting = {
    Brightness = lighting.Brightness,
    ClockTime = lighting.ClockTime,
    FogEnd = lighting.FogEnd,
    GlobalShadows = lighting.GlobalShadows,
    Ambient = lighting.Ambient,
    OutdoorAmbient = lighting.OutdoorAmbient
}

local function bind(signal, callback)
    local connection = signal:Connect(callback)
    table.insert(connections, connection)
    return connection
end

local function every(interval, callback)
    local acc = 0
    bind(runservice.Heartbeat, function(dt)
        if not alive then return end
        acc += dt
        if acc >= interval then
            local elapsed = acc
            acc = 0
            callback(elapsed)
        end
    end)
end

local function new(class, props, parent)
    local obj = Instance.new(class)
    for property, value in pairs(props or {}) do
        obj[property] = value
    end
    obj.Parent = parent
    return obj
end

local function round(parent, radius)
    return new('UICorner', { CornerRadius = UDim.new(0, radius or 6) }, parent)
end

local function stroke(parent, color, transparency)
    return new('UIStroke', {
        Color = color or palette.border,
        Thickness = 1,
        Transparency = transparency or 0.2,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    }, parent)
end

local function text(parent, content, size, color, props)
    local options = {
        BackgroundTransparency = 1,
        Text = content,
        Font = Enum.Font.Gotham,
        TextSize = size or 12,
        TextColor3 = color or palette.text,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center
    }
    for key, value in pairs(props or {}) do
        options[key] = value
    end
    return new('TextLabel', options, parent)
end
local ui = {}
local last_noti, last_noti_time = nil, 0
local function notify(message)
    if not alive then return end
    message = tostring(message)
    if ui.message then ui.message.Text = 'Last: ' .. message end
    if message == last_noti and os.clock() - last_noti_time < 3 then return end
    last_noti, last_noti_time = message, os.clock()
    pcall(Library.CreateNoti, { Title = 'LevianHub', Desc = message, ShowTime = 3 })
end

local function getdata(player, field)
    local data = player and player:FindFirstChild('PlayerData')
    local entry = data and data:FindFirstChild(field)
    return entry and entry.Value
end

local function ingame(player)
    return getdata(player, 'InGame') == true
end

local function isit(player)
    if getdata(player, 'It') == true then return true end
    local it = gamedata:FindFirstChild('It')
    local obj = it and it:FindFirstChild('PlayerObject')
    return obj and obj.Value == player or false
end

local function getit()
    local it = gamedata:FindFirstChild('It')
    local obj = it and it:FindFirstChild('PlayerObject')
    if obj and obj.Value and obj.Value:IsA('Player') then return obj.Value end
    for _, player in ipairs(players:GetPlayers()) do
        if getdata(player, 'It') == true then return player end
    end
end

local function getroot(player)
    local character = player and player.Character
    if not character then return nil end
    local root = character:FindFirstChild('HumanoidRootPart')
    local humanoid = character:FindFirstChildOfClass('Humanoid')
    if root and humanoid and humanoid.Health > 0 then
        return root, humanoid
    end
end

local function role_of(player)
    return isit(player) and 'IT' or (ingame(player) and 'HIDER' or 'LOBBY')
end

local function color_of(player)
    return isit(player) and palette.danger or (ingame(player) and palette.accent or palette.muted)
end

local function nearest_hider()
    local mine = getroot(localplayer)
    if not mine then return nil end
    local closest, distance
    for _, player in ipairs(players:GetPlayers()) do
        if player ~= localplayer and ingame(player) and not isit(player) then
            local root = getroot(player)
            if root then
                local d = (root.Position - mine.Position).Magnitude
                if not distance or d < distance then closest, distance = player, d end
            end
        end
    end
    return closest
end

local function find_nearest_credit(skip_recent)
    local container = workspace:FindFirstChild('GameObjects')
    local mine = getroot(localplayer)
    if not container or not mine then return nil end
    local chosen, best
    local now = os.clock()
    for _, part in ipairs(container:GetChildren()) do
        if part.Name == 'Credit' and part:IsA('BasePart') and part.Parent then
            local collected = part:FindFirstChild('Collected')
            if (not collected or not collected.Value) and (not skip_recent or now - (recent_credits[part] or -100) > 2.5) then
                local distance = (mine.Position - part.Position).Magnitude
                if not best or distance < best then chosen, best = part, distance end
            end
        end
    end
    return chosen
end

local function next_lobby_target()
    local options = {}
    for _, player in ipairs(players:GetPlayers()) do
        if player ~= localplayer and not isit(player) and not ingame(player) and getroot(player) then
            table.insert(options, player)
        end
    end
    if #options == 0 then return nil end
    table.sort(options, function(a, b) return a.UserId < b.UserId end)
    F.lobby_cursor = F.lobby_cursor % #options + 1
    return options[F.lobby_cursor]
end

local function part_of(object)
    if object:IsA('BasePart') then return object end
    if object:IsA('Model') then return object:FindFirstChildWhichIsA('BasePart', true) end
end

local function restore_camera()
    S.spectating = nil
    local _, humanoid = getroot(localplayer)
    if workspace.CurrentCamera and humanoid then
        workspace.CurrentCamera.CameraSubject = humanoid
    end
end

local function teleport(player)
    if not player then notify('No target selected.'); return false end
    local myroot = getroot(localplayer)
    local targetroot = getroot(player)
    if not myroot or not targetroot then notify('One of the characters is not available.'); return false end
    if isit(player) and not isit(localplayer) then notify('Teleport blocked: target is It.'); return false end
    S.return_cframe = myroot.CFrame
    myroot.AssemblyLinearVelocity = Vector3.zero
    myroot.CFrame = targetroot.CFrame * CFrame.new(0, 1.5, 3.5)
    notify('Teleported to ' .. player.Name .. '.')
    return true
end
local gui = new('ScreenGui', {
    Name = 'LevianHub_HideSeek_HUD',
    ResetOnSpawn = false,
    IgnoreGuiInset = true,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    DisplayOrder = 500
}, guiparent())

ui.seeker_warning = text(gui, '', 12, palette.text, {
    Name = 'SeekerWarning',
    AnchorPoint = Vector2.new(1, 0),
    Position = UDim2.new(1, -15, 0, 65),
    Size = UDim2.fromOffset(250, 30),
    TextXAlignment = Enum.TextXAlignment.Right,
    TextStrokeTransparency = 0.15,
    TextStrokeColor3 = Color3.new(0, 0, 0),
    Font = Enum.Font.GothamBold,
    ZIndex = 200,
    Visible = false
})
ui.closest_line = new('Frame', {
    Name = 'ClosestCreditLine',
    BackgroundColor3 = palette.gold,
    BorderSizePixel = 0,
    Size = UDim2.fromOffset(0, 2),
    AnchorPoint = Vector2.new(0.5, 0.5),
    Visible = false,
    ZIndex = 190
}, gui)
ui.closest_label = text(gui, '', 11, palette.gold, {
    Name = 'ClosestCreditLabel',
    Size = UDim2.fromOffset(225, 25),
    TextStrokeTransparency = 0.2,
    TextStrokeColor3 = Color3.new(0, 0, 0),
    Font = Enum.Font.GothamBold,
    TextXAlignment = Enum.TextXAlignment.Center,
    ZIndex = 191,
    Visible = false
})

local early_gui = new('ScreenGui', {
    Name = 'LevianHub_HideSeek_EarlyIt',
    ResetOnSpawn = false,
    IgnoreGuiInset = true,
    DisplayOrder = 10000,
    ZIndexBehavior = Enum.ZIndexBehavior.Global
}, guiparent())
local early_banner = new('Frame', {
    AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0.5, 0, 0.07, 0),
    Size = UDim2.fromOffset(320, 36),
    BackgroundColor3 = palette.background,
    BackgroundTransparency = 0.06,
    Visible = false,
    BorderSizePixel = 0,
    ZIndex = 100
}, early_gui)
round(early_banner, 8)
stroke(early_banner, palette.accent)
local early_text = text(early_banner, 'SELECTING IT...', 12, palette.gold, {
    Size = UDim2.fromScale(1, 1),
    Font = Enum.Font.GothamBold,
    TextXAlignment = Enum.TextXAlignment.Center,
    ZIndex = 101
})
local function clear_entry(entry)
    for _, key in ipairs({ 'highlight', 'box', 'billboard' }) do
        if entry[key] then entry[key]:Destroy() end
    end
end

local function clear_store(store)
    for key, entry in pairs(store) do
        clear_entry(entry)
        store[key] = nil
    end
end

local function mark(store, key, part, o)
    local entry = store[key]
    if entry and (entry.part ~= part or not entry.box or not entry.box.Parent or not entry.billboard or not entry.billboard.Parent) then
        clear_entry(entry)
        entry = nil
    end
    if not entry then
        entry = { part = part }
        if o.highlight then
            entry.highlight = new('Highlight', {
                Name = 'lh_mark_highlight',
                Adornee = part,
                FillColor = o.color,
                OutlineColor = o.color,
                FillTransparency = o.fill or 0.45,
                OutlineTransparency = 0,
                DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            }, part)
        end
        local pad = o.pad or 0.35
        entry.box = new('BoxHandleAdornment', {
            Name = 'lh_mark_box',
            Adornee = part,
            AlwaysOnTop = true,
            Size = part.Size + Vector3.new(pad, pad, pad),
            Color3 = o.color,
            Transparency = o.box_t or 0.58,
            ZIndex = 6
        }, part)
        entry.billboard = new('BillboardGui', {
            Name = 'lh_mark_label',
            Adornee = part,
            AlwaysOnTop = true,
            Size = UDim2.fromOffset(o.width or 190, o.height or 43),
            StudsOffsetWorldSpace = Vector3.new(0, math.max(2, part.Size.Y * 0.5 + 1.3), 0),
            MaxDistance = 25000,
            LightInfluence = 0
        }, gui)
        entry.label = text(entry.billboard, '', o.text_size or 11, o.color, {
            Size = UDim2.fromScale(1, 1),
            Font = Enum.Font.GothamBold,
            TextXAlignment = Enum.TextXAlignment.Center,
            TextWrapped = true,
            TextStrokeTransparency = 0.15,
            TextStrokeColor3 = Color3.new(0, 0, 0)
        })
        store[key] = entry
    end
    entry.label.Text = o.caption
end

local function sweep(store, visible)
    for key, entry in pairs(store) do
        if not visible[key] or not entry.part or not entry.part:IsDescendantOf(workspace) then
            clear_entry(entry)
            store[key] = nil
        end
    end
end

local function studs(from_root, part)
    return from_root and (math.floor((from_root.Position - part.Position).Magnitude + 0.5) .. ' studs') or nil
end

function V.clear_overlay(player)
    local entry = V.overlays[player]
    if entry then
        clear_entry(entry)
        V.overlays[player] = nil
    end
end

function V.clear_players()
    for player in pairs(V.overlays) do V.clear_overlay(player) end
end

function V.clear_seeker_radius()
    if V.sphere then V.sphere:Destroy(); V.sphere = nil end
    ui.seeker_warning.Visible = false
end

function V.clear_closest_line()
    ui.closest_line.Visible = false
    ui.closest_label.Visible = false
end

function V.restore_lighting()
    for property, value in pairs(original_lighting) do
        lighting[property] = value
    end
end

function V.sync_players()
    local valid = {}
    local mine = getroot(localplayer)
    for _, player in ipairs(players:GetPlayers()) do
        if player ~= localplayer then
            valid[player] = true
            local character = player.Character
            local root = getroot(player)
            if settings.esp and character and root then
                local entry = V.overlays[player]
                if not entry or entry.character ~= character or not entry.highlight or not entry.highlight.Parent then
                    V.clear_overlay(player)
                    entry = { character = character }
                    entry.highlight = new('Highlight', {
                        Name = 'lh_player_esp',
                        Adornee = character,
                        FillTransparency = 0.7,
                        OutlineTransparency = 0,
                        DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                    }, character)
                    V.overlays[player] = entry
                end
                local color = color_of(player)
                entry.highlight.FillColor = color
                entry.highlight.OutlineColor = color
                if not entry.box or not entry.box.Parent or entry.box.Adornee ~= root then
                    if entry.box then entry.box:Destroy() end
                    entry.box = new('BoxHandleAdornment', {
                        Name = 'lh_player_box',
                        Adornee = root,
                        AlwaysOnTop = true,
                        Size = Vector3.new(3.5, 6, 3.5),
                        Transparency = 0.92,
                        ZIndex = 5
                    }, root)
                end
                entry.box.Color3 = color
                local head = character:FindFirstChild('Head') or root
                if settings.labels then
                    if not entry.billboard or entry.billboard.Adornee ~= head then
                        if entry.billboard then entry.billboard:Destroy() end
                        entry.billboard = new('BillboardGui', {
                            Name = 'lh_player_label',
                            Adornee = head,
                            AlwaysOnTop = true,
                            Size = UDim2.fromOffset(215, 44),
                            StudsOffsetWorldSpace = Vector3.new(0, 3, 0),
                            MaxDistance = 25000
                        }, head)
                        text(entry.billboard, '', 12, color, {
                            Size = UDim2.fromScale(1, 1),
                            Font = Enum.Font.GothamBold,
                            TextXAlignment = Enum.TextXAlignment.Center,
                            TextWrapped = true,
                            TextStrokeTransparency = 0.2,
                            TextStrokeColor3 = Color3.new(0, 0, 0)
                        })
                    end
                    local display = entry.billboard:FindFirstChildOfClass('TextLabel')
                    if display then
                        local suffix = ''
                        if settings.distance and mine then
                            suffix = '  |  ' .. math.floor((mine.Position - root.Position).Magnitude) .. ' studs'
                        end
                        display.Text = player.DisplayName .. '\n' .. role_of(player) .. suffix
                        display.TextColor3 = color
                    end
                elseif entry.billboard then
                    entry.billboard:Destroy()
                    entry.billboard = nil
                end
            else
                V.clear_overlay(player)
            end
        end
    end
    for player in pairs(V.overlays) do
        if not valid[player] then V.clear_overlay(player) end
    end
end

function V.sync_credits()
    if not settings.credit_esp then return end
    local container = workspace:FindFirstChild('GameObjects')
    local visible = {}
    local mine = getroot(localplayer)
    if container then
        for _, part in ipairs(container:GetChildren()) do
            if part.Name == 'Credit' and part:IsA('BasePart') and part.Parent then
                local collected = part:FindFirstChild('Collected')
                if not collected or not collected.Value then
                    visible[part] = true
                    local d = studs(mine, part)
                    mark(V.credits, part, part, {
                        color = palette.gold, caption = 'CREDIT' .. (d and ('\n' .. d) or ''),
                        highlight = true, fill = 0.3, box_t = 0.63, pad = 0.5,
                        text_size = 12, width = 145, height = 38
                    })
                end
            end
        end
    end
    sweep(V.credits, visible)
end

function V.sync_teleporters()
    if not settings.teleporter_esp then return end
    local registry = gamedata:FindFirstChild('Teleporters')
    local visible = {}
    local mine = getroot(localplayer)
    if registry then
        for _, object in ipairs(registry:GetChildren()) do
            local pad = object:IsA('ObjectValue') and object.Value
            if pad and pad:IsA('BasePart') and pad:IsDescendantOf(workspace) then
                local linked = pad:FindFirstChild('LinkedTeleporter')
                local destination = linked and linked:IsA('ObjectValue') and linked.Value
                local name = destination and destination:IsA('BasePart') and destination:IsDescendantOf(workspace) and destination.Name or '?'
                local d = studs(mine, pad)
                visible[pad] = true
                mark(V.tele, pad, pad, {
                    color = palette.portal, caption = 'TELEPORTER  ->  ' .. name .. (d and ('\n' .. d) or ''),
                    highlight = true, box_t = 0.55
                })
            end
        end
    end
    sweep(V.tele, visible)
end

function V.sync_hazards()
    local root = getroot(localplayer)
    if settings.jump_pad_esp then
        local visible = {}
        for _, object in ipairs(collectionservice:GetTagged('JumpPad')) do
            local part = part_of(object)
            if part and part:IsDescendantOf(workspace) then
                visible[object] = true
                local d = studs(root, part)
                mark(V.hz.jump, object, part, { color = palette.jump, caption = 'JUMP PAD' .. (d and ('\n' .. d) or '') })
            end
        end
        sweep(V.hz.jump, visible)
    end
    local objects = workspace:FindFirstChild('GameObjects')
    local glue_visible, camera_visible = {}, {}
    if objects and (settings.glue_esp or settings.camera_esp) then
        for _, object in ipairs(objects:GetChildren()) do
            local name = string.lower(object.Name)
            local part = part_of(object)
            if part and part:IsDescendantOf(workspace) then
                local d = studs(root, part)
                if settings.glue_esp and (name == 'glue' or name == 'glueclient' or name == 'glueplaced' or name == 'glueserver' or name == 'gluepuddle') then
                    glue_visible[object] = true
                    mark(V.hz.glue, object, part, { color = palette.glue, caption = 'GLUE HAZARD' .. (d and ('\n' .. d) or '') })
                end
                if settings.camera_esp and name:find('camera', 1, true) and name ~= 'cameraparticle' then
                    camera_visible[object] = true
                    mark(V.hz.camera, object, part, { color = palette.camera, caption = 'SEEKER CAMERA?' .. (d and ('\n' .. d) or '') })
                end
            end
        end
    end
    if settings.glue_esp then sweep(V.hz.glue, glue_visible) end
    if settings.camera_esp then sweep(V.hz.camera, camera_visible) end
end

function V.update_seeker_radius()
    if not settings.seeker_radius_esp or isit(localplayer) then
        V.clear_seeker_radius()
        return
    end
    local seeker = getit()
    local seeker_root = seeker and getroot(seeker)
    local root = getroot(localplayer)
    if not root or not seeker_root then
        V.clear_seeker_radius()
        return
    end
    if not V.sphere or not V.sphere.Parent or V.sphere.Adornee ~= seeker_root then
        if V.sphere then V.sphere:Destroy() end
        V.sphere = new('SphereHandleAdornment', {
            Name = 'lh_seeker_range',
            Adornee = seeker_root,
            AlwaysOnTop = false,
            Color3 = palette.danger,
            Transparency = 0.93,
            Radius = settings.seeker_warning_distance,
            ZIndex = 0
        }, seeker_root)
    end
    V.sphere.Radius = settings.seeker_warning_distance
    local dist = math.floor((seeker_root.Position - root.Position).Magnitude + 0.5)
    local danger = dist <= settings.seeker_warning_distance
    ui.seeker_warning.Visible = true
    ui.seeker_warning.Text = (danger and 'WARNING  ' or 'IT DISTANCE  ') .. dist .. ' studs'
    ui.seeker_warning.TextColor3 = danger and palette.danger or palette.jump
end

function V.update_credit_direction()
    if not settings.closest_credit_esp then V.clear_closest_line(); return end
    local camera = workspace.CurrentCamera
    local root = getroot(localplayer)
    local credit = find_nearest_credit(false)
    if not camera or not root or not credit then V.clear_closest_line(); return end
    local point, onscreen = camera:WorldToViewportPoint(credit.Position)
    if not onscreen or point.Z <= 0 then V.clear_closest_line(); return end
    local target = Vector2.new(point.X, point.Y)
    local origin = Vector2.new(camera.ViewportSize.X * 0.5, camera.ViewportSize.Y * 0.67)
    local delta = target - origin
    local length = delta.Magnitude
    if length < 12 then V.clear_closest_line(); return end
    ui.closest_line.Size = UDim2.fromOffset(length, 2)
    ui.closest_line.Position = UDim2.fromOffset((origin.X + target.X) / 2, (origin.Y + target.Y) / 2)
    ui.closest_line.Rotation = math.deg(math.atan2(delta.Y, delta.X))
    ui.closest_line.Visible = true
    ui.closest_label.Position = UDim2.fromOffset(
        math.clamp(target.X - 112, 0, math.max(0, camera.ViewportSize.X - 225)),
        math.clamp(target.Y - 32, 0, math.max(0, camera.ViewportSize.Y - 25))
    )
    ui.closest_label.Text = 'NEAREST CREDIT: ' .. math.floor((root.Position - credit.Position).Magnitude + 0.5) .. ' studs'
    ui.closest_label.Visible = true
end

table.insert(cleanups, function()
    V.clear_players()
    clear_store(V.credits)
    clear_store(V.tele)
    for _, store in pairs(V.hz) do clear_store(store) end
    V.clear_seeker_radius()
    V.clear_closest_line()
    if settings.fullbright then V.restore_lighting() end
end)

function M.reset_collisions()
    for part, value in pairs(M.collisions) do
        if part and part.Parent then part.CanCollide = value end
        M.collisions[part] = nil
    end
end

function M.restore(kind)
    for humanoid, baseline in pairs(M.baselines) do
        if humanoid.Parent then
            if kind == 'speed' and baseline.speed then
                humanoid.WalkSpeed = baseline.speed
                baseline.speed = nil
            elseif kind == 'jump' and baseline.jump then
                humanoid.JumpPower = baseline.jump.power
                humanoid.JumpHeight = baseline.jump.height
                baseline.jump = nil
            end
        end
    end
end

function M.step()
    local sprinting = os.clock() < A.practice_end
    if not (settings.speed or settings.jump or sprinting or A.sprint_applied) then return end
    local _, humanoid = getroot(localplayer)
    if not humanoid then return end
    local baseline = M.baselines[humanoid]
    if not baseline then
        baseline = {}
        M.baselines[humanoid] = baseline
    end
    if (settings.speed or sprinting) and not baseline.speed then
        baseline.speed = humanoid.WalkSpeed
    end
    if settings.jump and not baseline.jump then
        baseline.jump = { power = humanoid.JumpPower, height = humanoid.JumpHeight }
    end
    if settings.speed or sprinting then
        local target = baseline.speed
        if settings.speed then
            target = move.subtle_speed and math.floor(baseline.speed * 1.06 * 10 + 0.5) / 10 or move.speed
        end
        if sprinting then target = math.max(target, 29) end
        if humanoid.WalkSpeed ~= target then humanoid.WalkSpeed = target end
    end
    if sprinting then
        A.sprint_applied = true
    elseif A.sprint_applied then
        A.sprint_applied = false
        if not settings.speed then M.restore('speed') end
    end
    if settings.jump then
        local target_jump = move.subtle_jump and math.floor(baseline.jump.power * 1.06 * 10 + 0.5) / 10 or move.jump
        if humanoid.UseJumpPower then
            if humanoid.JumpPower ~= target_jump then humanoid.JumpPower = target_jump end
        else
            local original = math.max(baseline.jump.power, 1)
            local target_height = baseline.jump.height * (target_jump / original) ^ 2
            if math.abs(humanoid.JumpHeight - target_height) > 0.001 then humanoid.JumpHeight = target_height end
        end
    end
end

bind(runservice.Heartbeat, function()
    if alive then M.step() end
end)

bind(userinputservice.JumpRequest, function()
    if settings.infinite_jump then
        local _, humanoid = getroot(localplayer)
        if humanoid then humanoid:ChangeState(Enum.HumanoidStateType.Jumping) end
    end
end)

bind(runservice.Stepped, function()
    if not alive or not settings.noclip then return end
    local character = localplayer.Character
    if not character then return end
    for _, part in ipairs(character:GetDescendants()) do
        if part:IsA('BasePart') and part.CanCollide then
            if M.collisions[part] == nil then M.collisions[part] = true end
            part.CanCollide = false
        end
    end
end)

table.insert(cleanups, function()
    M.reset_collisions()
    M.restore('speed')
    M.restore('jump')
    restore_camera()
end)

function F.teleport_credit(part, automated)
    local root = getroot(localplayer)
    if not root or not part or not part.Parent then return false end
    if not automated then
        S.return_cframe = root.CFrame
    elseif not F.loop_origin then
        F.loop_origin = root.CFrame
        S.return_cframe = F.loop_origin
    end
    recent_credits[part] = os.clock()
    root.AssemblyLinearVelocity = Vector3.zero
    root.CFrame = part.CFrame + Vector3.new(0, 2.5, 0)
    return true
end

function F.restore_pulled()
    for part, original in pairs(F.pulled_credits) do
        if part.Parent then pcall(function() part.CFrame = original end) end
        F.pulled_credits[part] = nil
    end
end

function F.pull_player(target)
    local mine = getroot(localplayer)
    local theirs = getroot(target)
    if not mine or not theirs or target == localplayer then return false end
    local destination = mine.CFrame * CFrame.new(0, 0.05, 0)
    local ok = pcall(function()
        target.Character:PivotTo(destination)
        theirs.CFrame = destination
    end)
    local now = os.clock()
    if ok and type(firetouchinterest) == 'function' and now - F.last_touch >= 0.2 then
        F.last_touch = now
        pcall(function()
            firetouchinterest(mine, theirs, 0)
            firetouchinterest(mine, theirs, 1)
        end)
    end
    if ok then F.pull_ticks += 1 end
    return ok
end

function F.try_pull_credit()
    if F.credit_inflight then return false end
    local part = find_nearest_credit(true)
    local root = getroot(localplayer)
    if not part or not root or F.pulled_credits[part] then return false end
    local original = part.CFrame
    F.pulled_credits[part] = original
    recent_credits[part] = os.clock() + 6
    F.credit_inflight = true
    local data = localplayer:FindFirstChild('PlayerData')
    local balance = data and data:FindFirstChild('Credits')
    local start_balance = balance and balance.Value
    task.spawn(function()
        local started = os.clock()
        while alive and settings.pull_credits and part.Parent and F.pulled_credits[part] == original and os.clock() - started < 1.15 do
            local current = getroot(localplayer)
            local collected = part:FindFirstChild('Collected')
            if not current or (collected and collected.Value) then break end
            pcall(function() part.CFrame = CFrame.new(current.Position) * original.Rotation end)
            task.wait(0.06)
        end
        if F.pulled_credits[part] == original then
            if part.Parent then pcall(function() part.CFrame = original end) end
            F.pulled_credits[part] = nil
        end
        task.wait(0.7)
        F.credit_inflight = false
    end)
    return true
end

function F.try_pull_lobby()
    local root = getroot(localplayer)
    if not root then return false end
    local now = os.clock()
    local target = F.lobby_target
    local target_root = getroot(target)
    if not target or target.Parent ~= players or isit(target) or ingame(target) or not target_root or now - F.lobby_started >= 1.25 then
        target = next_lobby_target()
        F.lobby_target = target
        F.lobby_started = now
        if getroot(target) then F.lobby_targets += 1 end
    end
    if not target then return false end
    return F.pull_player(target)
end

function F.try_evade()
    local running = gamedata:FindFirstChild('GameRunning')
    local seeking = gamedata:FindFirstChild('ItSeeking')
    if not settings.auto_evade or isit(localplayer) or not ingame(localplayer) or not running or not running.Value then
        table.clear(F.safe_positions)
        return
    end
    local mine = getroot(localplayer)
    local seeker = getit()
    local seeker_root = getroot(seeker)
    if not mine or not seeker_root or seeker == localplayer then return end
    local now = os.clock()
    local distance = (mine.Position - seeker_root.Position).Magnitude
    if distance > 90 and now - F.last_safe > 1.2 then
        local last = F.safe_positions[#F.safe_positions]
        if not last or (last.cf.Position - mine.Position).Magnitude > 13 then
            table.insert(F.safe_positions, { cf = mine.CFrame, t = now })
            if #F.safe_positions > 16 then table.remove(F.safe_positions, 1) end
            F.last_safe = now
        end
    end
    if not seeking or not seeking.Value or distance > 38 or now - F.last_escape < 2 then return end
    local destination
    local best = 80
    for _, spot in ipairs(F.safe_positions) do
        local d = (spot.cf.Position - seeker_root.Position).Magnitude
        if now - spot.t < 50 and d > best and (spot.cf.Position - mine.Position).Magnitude > 30 then
            best, destination = d, spot.cf
        end
    end
    for _, player in ipairs(players:GetPlayers()) do
        if player ~= localplayer and player ~= seeker and ingame(player) and not isit(player) then
            local other = getroot(player)
            if other then
                local d = (other.Position - seeker_root.Position).Magnitude
                if d > best and (other.Position - mine.Position).Magnitude > 30 then
                    best, destination = d, other.CFrame * CFrame.new(4, 0, 4)
                end
            end
        end
    end
    if destination then
        F.last_escape = now
        mine.AssemblyLinearVelocity = Vector3.zero
        mine.CFrame = destination
        notify('Auto evade: escaped from It (not guaranteed against server tags).')
    elseif now - F.last_notice > 8 then
        F.last_notice = now
        notify('Auto evade: no known safe destination yet.')
    end
end

table.insert(cleanups, F.restore_pulled)

function A.clear_hooks()
    local handler = A.handler
    if handler then
        if handler.SetCooldown == A.set_hook then handler.SetCooldown = A.set_original end
        if handler.MarkAbilityAsActive == A.mark_hook then handler.MarkAbilityAsActive = A.mark_original end
    end
    A.handler, A.set_original, A.mark_original, A.set_hook, A.mark_hook = nil, nil, nil, nil, nil
    A.active, A.active_known = false, false
end

function A.bridge()
    if A.handler and A.handler.SetCooldown == A.set_hook then return true end
    local scripts = localplayer:FindFirstChild('PlayerScripts')
    local modules = scripts and scripts:FindFirstChild('Modules')
    local module_script = modules and modules:FindFirstChild('AbilityHandler')
    if not module_script then A.last_result = 'AbilityHandler missing'; return false end
    local ok, module = pcall(require, module_script)
    if not ok or type(module) ~= 'table' or type(module.SetCooldown) ~= 'function' then
        A.last_result = 'AbilityHandler unavailable'
        return false
    end
    if A.handler and A.handler ~= module then A.clear_hooks() end
    if A.handler == module then
        if module.SetCooldown == A.set_hook then return true end
        A.clear_hooks()
    end
    A.handler = module
    A.set_original = module.SetCooldown
    A.mark_original = module.MarkAbilityAsActive
    A.set_hook = function(self, duration, ...)
        if alive and settings.it_no_cooldown and isit(localplayer) and type(duration) == 'number' then
            if duration > 0 then A.intercepts += 1 end
            duration = 0
        end
        return A.set_original(self, duration, ...)
    end
    module.SetCooldown = A.set_hook
    if type(A.mark_original) == 'function' then
        A.mark_hook = function(self, active, ...)
            local result = A.mark_original(self, active, ...)
            if alive then
                A.active_known = true
                A.active = active == true
            end
            return result
        end
        module.MarkAbilityAsActive = A.mark_hook
    end
    return true
end

function A.can_use()
    local running = gamedata:FindFirstChild('GameRunning')
    local seeking = gamedata:FindFirstChild('ItSeeking')
    local character = localplayer.Character
    local root, humanoid = getroot(localplayer)
    return running and running.Value and seeking and seeking.Value and isit(localplayer)
        and root ~= nil and humanoid ~= nil and character and character:GetAttribute('IsSeekerCharacter') == true
end

function A.equipped_name()
    local data = localplayer:FindFirstChild('PlayerData')
    local equipped = data and data:FindFirstChild('EquippedCharacter')
    local wanted = equipped and tostring(equipped.Value)
    if not wanted or wanted == '' then return 'Unknown' end
    local main = playergui:FindFirstChild('MainGui')
    local shop = main and main:FindFirstChild('ShopFrame')
    if shop then
        for _, child in ipairs(shop:GetDescendants()) do
            if child.Name == 'Data' then
                local character = child:FindFirstChild('CharacterName')
                if character and tostring(character.Value) == wanted then
                    local ability = child:FindFirstChild('Ability')
                    if ability and ability:IsA('StringValue') then return ability.Value end
                end
            end
        end
    end
    return 'Unknown'
end

function A.press()
    if not A.can_use() then A.last_result = 'Not seeking as It'; return false end
    local main = playergui:FindFirstChild('MainGui')
    local frame = main and main:FindFirstChild('AbilityFrame')
    local control = frame and frame:FindFirstChild('AbilityButton')
    if not control then A.last_result = 'Ability button unavailable'; return false end
    if type(firesignal) == 'function' then
        local ok = pcall(firesignal, control.MouseButton1Click)
        if ok then
            A.last_result = 'Button signal sent'
            A.attempts += 1
            return true
        end
    end
    local ok = pcall(function()
        local virtual_input = game:GetService('VirtualInputManager')
        virtual_input:SendKeyEvent(true, Enum.KeyCode.One, false, game)
        virtual_input:SendKeyEvent(false, Enum.KeyCode.One, false, game)
    end)
    if ok then
        A.last_result = 'Key 1 sent'
        A.attempts += 1
        return true
    end
    A.last_result = 'No supported activation method'
    return false
end

function A.clear_cooldown()
    if not A.bridge() or not A.handler or not A.can_use() then return false end
    local now = os.clock()
    if now - A.last_clear < 0.2 then return true end
    local ok, err = pcall(A.set_original, A.handler, 0)
    if ok then
        A.last_clear = now
        A.clears += 1
        A.err = nil
    else
        A.err = tostring(err)
    end
    return ok
end

local function practice_effect(obj)
    table.insert(A.objects, obj)
    return obj
end

function A.practice_sprint()
    if not getroot(localplayer) then notify('Practice Sprint: character unavailable.'); return end
    A.practice_end = os.clock() + 6
    A.last_result = 'Practice Sprint: local boost for 6s'
    notify('Practice Sprint active (local movement only).')
end

function A.practice_glue()
    local root = getroot(localplayer)
    if not root then return end
    local ground = workspace:Raycast(root.Position, Vector3.new(0, -18, 0))
    local point = ground and ground.Position or root.Position - Vector3.new(0, 3, 0)
    local glue = practice_effect(new('Part', {
        Name = 'lh_practice_glue',
        Anchored = true, CanCollide = false, CanTouch = false,
        Material = Enum.Material.Neon,
        Color = Color3.fromRGB(121, 224, 121),
        Transparency = 0.4,
        Shape = Enum.PartType.Ball,
        Size = Vector3.new(0.22, 10, 10),
        CFrame = CFrame.new(point + Vector3.new(0, 0.13, 0))
    }, workspace))
    task.delay(7, function() if glue.Parent then glue:Destroy() end end)
    A.last_result = 'Practice Glue: visual patch only'
    notify('Practice Glue spawned locally; it cannot trap anyone.')
end

function A.practice_camera_toggle()
    local camera = workspace.CurrentCamera
    local root = getroot(localplayer)
    if not camera or not root then return end
    if A.practice_camera then
        camera.CameraType = A.practice_camera.kind
        camera.CameraSubject = A.practice_camera.subject
        camera.CFrame = A.practice_camera.cf
        A.practice_camera = nil
        A.last_result = 'Practice Camera: exited'
        notify('Practice Camera closed.')
        return
    end
    A.practice_camera = { kind = camera.CameraType, subject = camera.CameraSubject, cf = camera.CFrame }
    camera.CameraType = Enum.CameraType.Scriptable
    camera.CFrame = CFrame.lookAt(root.Position + root.CFrame.LookVector * 10 + Vector3.new(0, 6, 0), root.Position)
    A.last_result = 'Practice Camera: local POV active'
    notify('Practice Camera active. Press again to exit.')
end

function A.practice_smash()
    local root = getroot(localplayer)
    if not root then return end
    local ring = practice_effect(new('Part', {
        Name = 'lh_practice_smash',
        Anchored = true, CanCollide = false, CanTouch = false,
        Shape = Enum.PartType.Ball,
        Size = Vector3.new(0.12, 2, 2),
        CFrame = CFrame.new(root.Position - Vector3.new(0, 2.6, 0)),
        Material = Enum.Material.Neon,
        Color = palette.accent,
        Transparency = 0.15
    }, workspace))
    tweenservice:Create(ring, TweenInfo.new(0.65), { Size = Vector3.new(0.12, 23, 23), Transparency = 1 }):Play()
    task.delay(0.8, function() if ring.Parent then ring:Destroy() end end)
    A.last_result = 'Practice Smash: local ring only'
    notify('Practice Smash visual (no players stunned).')
end

table.insert(cleanups, function()
    A.clear_hooks()
    if A.practice_camera and workspace.CurrentCamera then
        local camera = workspace.CurrentCamera
        camera.CameraType = A.practice_camera.kind
        camera.CameraSubject = A.practice_camera.subject
        camera.CFrame = A.practice_camera.cf
        A.practice_camera = nil
    end
    for _, item in ipairs(A.objects) do
        if item.Parent then item:Destroy() end
    end
end)

local function afk_pulse()
    if not alive or not settings.anti_afk then return false end
    local ok = pcall(function()
        virtualuser:CaptureController()
        virtualuser:ClickButton2(Vector2.new(0, 0))
    end)
    if ok then
        S.afk_pulses += 1
        S.last_pulse = os.clock()
    end
    return ok
end

bind(localplayer.Idled, function() afk_pulse() end)
every(45, function()
    
    if settings.anti_afk and os.clock() - S.last_pulse >= 240 then afk_pulse() end
end)

local Main = Library.CreateMain({ Title = 'LevianHub', Desc = ' | Hide and Seek Extreme' })
local ui_ready = false
local toggles = {}
local pages, current_section = {}, {}
local WRAP = 42

local page_defs = {
    { 'about', 'About Us' }, { 'players', 'Players' }, { 'autofarm', 'Auto Farm' },
    { 'visuals', 'Visuals' }, { 'movement', 'Movement' }, { 'farming', 'Farming' },
    { 'abilities', 'Abilities' }, { 'shop', 'Shop' }, { 'tests', 'Tests' }, { 'config', 'Config' }
}
local page_titles = {}
for _, def in ipairs(page_defs) do
    page_titles[def[1]] = def[2]
    pages[def[1]] = Main.CreatePage({ Title = def[2] })
end

local function titlecase(value)
    value = tostring(value or '')
    if value:find('%l') then return value end
    return (value:lower():gsub('(%a)(%w*)', function(a, b) return a:upper() .. b end))
end

local function sec(pagename)
    if not current_section[pagename] then
        current_section[pagename] = pages[pagename].CreateSection({ Title = page_titles[pagename] })
    end
    return current_section[pagename]
end

local function heading(pagename, content_text)
    current_section[pagename] = pages[pagename].CreateSection({ Title = titlecase(content_text) })
    return current_section[pagename]
end

local function split_lines(content_text, width)
    local lines = {}
    for raw in (tostring(content_text or '') .. '\n'):gmatch('(.-)\n') do
        if raw == '' then
            table.insert(lines, '')
        else
            local line = ''
            for word in raw:gmatch('%S+') do
                if line == '' then
                    line = word
                elseif #line + 1 + #word <= width then
                    line = line .. ' ' .. word
                else
                    table.insert(lines, line)
                    line = word
                end
            end
            table.insert(lines, line)
        end
    end
    return lines
end

-- LevianUI labels are single-line, so multi-line text is split over fixed label rows.
-- The returned proxy supports `.Text = ...` like the original TextLabel did.
local function make_text(section, initial, lines, width)
    width = width or WRAP
    local parts = split_lines(initial, width)
    lines = lines or math.max(#parts, 1)
    local rows, shown = {}, {}
    for i = 1, lines do
        rows[i] = section.CreateLabel({ Title = parts[i] or '' })
        shown[i] = parts[i] or ''
    end
    local current = tostring(initial or '')
    return setmetatable({}, {
        __index = function(_, key)
            if key == 'Text' then return current end
            if key == 'Parent' then return true end
        end,
        __newindex = function(_, key, value)
            if key ~= 'Text' then return end
            current = tostring(value or '')
            local p = split_lines(current, width)
            if #p > lines then
                for i = lines + 1, #p do p[i] = nil end
                p[lines] = (p[lines] or '') .. '...'
            end
            for i = 1, lines do
                local line = p[i] or ''
                if shown[i] ~= line then
                    shown[i] = line
                    rows[i].SetText(line)
                end
            end
        end
    })
end

local function info(pagename, content_text, _color, _size, lines)
    return make_text(sec(pagename), content_text, lines)
end

local function status_card(pagename, _color, lines)
    return make_text(sec(pagename), '', lines or 3, 1000)
end

local function warn_card(pagename, title, body, lines)
    local section = sec(pagename)
    section.CreateLabel({ Title = '! ' .. titlecase(title) })
    return make_text(section, body, lines)
end

local function update_toggle(key)
    local control = toggles[key]
    if control then control.SetValue(settings[key] == true) end
end

local function box_input(section, title, value, min_value, max_value, apply)
    return section.CreateBox({ Title = title, Default = value, Number = true }, function(number)
        if not ui_ready or type(number) ~= 'number' then return end
        number = math.floor(math.clamp(number, min_value, max_value) * 10 + 0.5) / 10
        apply(number)
    end)
end

local function toggle(pagename, title, desc, key, callback, input)
    local section = sec(pagename)
    toggles[key] = section.CreateToggle({ Title = title, Desc = desc, Default = settings[key] == true }, function(value)
        settings[key] = value
        if not ui_ready then return end
        if callback then callback(value) end
        storage.schedule()
    end)
    if input then
        box_input(section, title .. ' Value', input.value, input.min, input.max, input.apply)
    end
    return toggles[key]
end

local function input_row(pagename, title, _desc, value, min_value, max_value, apply)
    return box_input(sec(pagename), title, value, min_value, max_value, apply)
end

local function buttons(pagename, defs)
    local made = {}
    for i, def in ipairs(defs) do
        local control = sec(pagename).CreateButton({ Title = titlecase(def[1]) }, def[2])
        made[i] = setmetatable({}, {
            __newindex = function(_, key, value)
                if key == 'Text' then control.SetTitle(titlecase(value)) end
            end
        })
    end
    return made
end

local on = {}
function on.esp(enabled) if not enabled then V.clear_players() end end
function on.credit_esp(enabled) if not enabled then clear_store(V.credits) end end
function on.teleporter_esp(enabled) if not enabled then clear_store(V.tele) end end
function on.jump_pad_esp(enabled) if not enabled then clear_store(V.hz.jump) end end
function on.glue_esp(enabled) if not enabled then clear_store(V.hz.glue) end end
function on.camera_esp(enabled) if not enabled then clear_store(V.hz.camera) end end
function on.seeker_radius_esp(enabled) if not enabled then V.clear_seeker_radius() end end
function on.closest_credit_esp(enabled) if not enabled then V.clear_closest_line() end end
function on.fullbright(enabled) if not enabled then V.restore_lighting() end end
function on.speed(enabled) if not enabled then M.restore('speed') end end
function on.jump(enabled) if not enabled then M.restore('jump') end end
function on.noclip(enabled) if not enabled then M.reset_collisions() end end
function on.auto_credits(enabled)
    F.loop_origin = nil
    if enabled then
        settings.pull_credits = false
        update_toggle('pull_credits')
        F.restore_pulled()
        F.credit_attempts = 0
    end
end
function on.pull_credits(enabled)
    if enabled then
        settings.auto_credits = false
        update_toggle('auto_credits')
    else
        F.restore_pulled()
    end
end
function on.pull_lobby(enabled)
    F.lobby_target = nil
    F.lobby_started = 0
    if enabled then
        settings.auto_seek = false
        update_toggle('auto_seek')
        notify('Pulling lobby players. Client-only: tags and rewards are not confirmed.')
    end
end
function on.auto_seek(enabled)
    if enabled then
        settings.pull_lobby = false
        update_toggle('pull_lobby')
    end
end
function on.it_no_cooldown(enabled)
    if enabled then
        A.bridge()
        A.clear_cooldown()
    elseif not settings.it_keep_active then
        A.clear_hooks()
    end
end
function on.it_keep_active(enabled)
    if enabled then
        A.bridge()
        A.sprint_first = nil
        A.last_attempt = 0
    elseif not settings.it_no_cooldown then
        A.clear_hooks()
    end
end

do
    heading('about', 'LevianHub')
    info('about', 'LevianHub - Hide and Seek Extreme', nil, nil, 1)
    sec('about').CreateButton({ Title = 'Copy Discord Link' }, function()
        if type(setclipboard) == 'function' then
            setclipboard(DISCORD)
            notify('Discord link copied.')
        else
            notify('Clipboard is not supported.')
        end
    end)
    ui.message = info('about', 'Last: Ready.', nil, nil, 1)
    heading('about', 'Status')
    ui.status = info('about', 'Reading round status...', nil, nil, 1)
    ui.stats = info('about', 'FPS -- / --', nil, nil, 1)
    ui.home_status = status_card('about', nil, 3)
    ui.home_chance = status_card('about', nil, 1)
end

do
    local section = heading('players', 'Players')
    ui.roster = make_text(section, 'Players', 1)
    local name_map = {}
    local function priority(player)
        if isit(player) then return 0 end
        if ingame(player) then return 1 end
        return 2
    end
    local function sorted_roster()
        local roster = players:GetPlayers()
        table.sort(roster, function(a, b)
            local ap, bp = priority(a), priority(b)
            if ap ~= bp then return ap < bp end
            return string.lower(a.Name) < string.lower(b.Name)
        end)
        return roster
    end
    local dropdown = section.CreateDropdown({ Title = 'Target', List = {}, Search = true }, function(value)
        local chosen = name_map[value]
        if chosen then
            S.selected = chosen
            notify('Target set to ' .. chosen.Name .. '.')
        end
    end)
    ui.selected_label = make_text(section, 'Selected: nobody', 1)

    function ui.refresh_players()
        local list = {}
        name_map = {}
        for _, player in ipairs(sorted_roster()) do
            local key = player.DisplayName .. ' (@' .. player.Name .. ')'
            name_map[key] = player
            table.insert(list, key)
        end
        dropdown.Refresh(list)
        if S.selected and S.selected.Parent ~= players then S.selected = nil end
    end

    function ui.update_rows()
        local counts = { 0, 0, 0 }
        for _, player in ipairs(players:GetPlayers()) do
            counts[priority(player) + 1] += 1
        end
        ui.roster.Text = string.format('It %d | Hiders %d | Lobby %d', counts[1], counts[2], counts[3])
        if S.selected and S.selected.Parent == players then
            local myroot, root = getroot(localplayer), getroot(S.selected)
            local distance = myroot and root and math.floor((myroot.Position - root.Position).Magnitude + 0.5)
            ui.selected_label.Text = S.selected.DisplayName .. ' | ' .. role_of(S.selected) .. (distance and (' | ' .. distance .. ' studs') or '')
        else
            S.selected = nil
            ui.selected_label.Text = 'Selected: nobody'
        end
    end

    local function defer_refresh()
        task.defer(function() if alive then ui.refresh_players() end end)
    end
    bind(players.PlayerAdded, defer_refresh)
    bind(players.PlayerRemoving, function(player)
        if S.selected == player then S.selected = nil end
        defer_refresh()
    end)
    buttons('players', { { 'Refresh Player List', function() ui.refresh_players() end } })

    buttons('players', {
        { 'TELEPORT TO PLAYER', function() teleport(S.selected) end, true },
        { 'NEAREST HIDER', function()
            if not isit(localplayer) then notify('Nearest hider teleport requires being It.'); return end
            teleport(nearest_hider())
        end }
    })
    buttons('players', {
        { 'SPECTATE / STOP', function()
            if S.spectating then restore_camera(); notify('Spectating stopped.'); return end
            local _, humanoid = getroot(S.selected)
            if not humanoid then notify('Choose a living player to spectate.'); return end
            S.spectating = S.selected
            if workspace.CurrentCamera then workspace.CurrentCamera.CameraSubject = humanoid end
            notify('Spectating ' .. S.selected.Name .. '.')
        end }
    })
    toggle('players', 'Auto Evade It', 'Escape to a safe spot when It is near', 'auto_evade', function(enabled)
        if not enabled then table.clear(F.safe_positions) end
    end)

    heading('players', 'PLAYER FLING')
    info('players', 'Spins into players to fling them. Auto Farm pauses meanwhile; results depend on the server.')
    local fling = {
        active = false, token = 0, power = 1300, attempts = 0, skipped = 0, hits = 0,
        last = 'none', mode = 'idle', original = nil, spinner = nil,
        attachment = nil, last_root = nil, last_humanoid = nil
    }
    input_row('players', 'Spin (300-3000)', '', fling.power, 300, 3000, function(value)
        fling.power = math.floor(value)
    end)
    local fling_status = status_card('players', nil, 4)
    local function restore_fling()
        if fling.spinner then pcall(function() fling.spinner:Destroy() end) end
        if fling.attachment then pcall(function() fling.attachment:Destroy() end) end
        fling.spinner, fling.attachment = nil, nil
        local original, root, humanoid = fling.original, fling.last_root, fling.last_humanoid
        fling.original, fling.last_root, fling.last_humanoid = nil, nil, nil
        if root and root.Parent then
            pcall(function()
                root.AssemblyLinearVelocity = Vector3.zero
                root.AssemblyAngularVelocity = Vector3.zero
                if original and root == getroot(localplayer) then root.CFrame = original.cf end
            end)
        end
        if humanoid and humanoid.Parent and original then
            pcall(function()
                humanoid.PlatformStand = original.stand
                humanoid.AutoRotate = original.rotate
                if not original.stand then humanoid:ChangeState(Enum.HumanoidStateType.GettingUp) end
            end)
        end
    end
    local function stop_fling()
        fling.token += 1
        fling.active = false
        fling.mode = 'stopped'
        restore_fling()
        S.fling_active = false
    end
    local function eligible_fling_target(player)
        return player and player ~= localplayer and player.Parent == players
            and not isit(player) and getroot(player) ~= nil
    end
    local function spin_at(player, token)
        local myroot, humanoid = getroot(localplayer)
        if not myroot or not humanoid or not eligible_fling_target(player) then return false end
        fling.original = { cf = myroot.CFrame, stand = humanoid.PlatformStand, rotate = humanoid.AutoRotate }
        fling.last_root, fling.last_humanoid = myroot, humanoid
        local installed = pcall(function()
            humanoid.PlatformStand = true
            humanoid.AutoRotate = false
            humanoid:ChangeState(Enum.HumanoidStateType.Physics)
        end)
        if not installed then restore_fling(); return false end
        local began = os.clock()
        local flip = 1
        while alive and fling.active and token == fling.token and eligible_fling_target(player)
            and os.clock() - began < 1.6 do
            local targetroot = getroot(player)
            if not targetroot or not myroot.Parent or getroot(localplayer) ~= myroot then break end
            if os.clock() - began > 0.15 and targetroot.AssemblyLinearVelocity.Magnitude > 220 then
                fling.hits += 1
                break
            end
            flip = -flip
            local lead = targetroot.AssemblyLinearVelocity * 0.12
            local jitter = Vector3.new((math.random() - 0.5) * 1.6, (math.random() - 0.5) * 1.2, (math.random() - 0.5) * 1.6)
            pcall(function()
                myroot.CFrame = CFrame.new(targetroot.Position + lead + jitter)
                myroot.AssemblyLinearVelocity = Vector3.new(flip * fling.power * 80, fling.power * 60, -flip * fling.power * 80)
                myroot.AssemblyAngularVelocity = Vector3.new(fling.power * flip, fling.power, fling.power * -flip)
            end)
            runservice.Heartbeat:Wait()
        end
        if token == fling.token then restore_fling() end
        return true
    end
    local function start_fling(mode)
        if fling.active then notify('A fling is already running. Use STOP FLING first.'); return end
        local targets = {}
        if mode == 'selected' then
            if not eligible_fling_target(S.selected) then
                notify('Select a living player other than It first.')
                return
            end
            table.insert(targets, S.selected)
        else
            for _, player in ipairs(players:GetPlayers()) do
                if eligible_fling_target(player) then table.insert(targets, player) end
            end
        end
        if #targets == 0 then notify('No eligible players: It and you are excluded.'); return end
        table.sort(targets, function(a, b) return a.UserId < b.UserId end)
        fling.token += 1
        local token = fling.token
        fling.active, fling.mode = true, mode
        fling.attempts, fling.skipped, fling.hits = 0, 0, 0
        S.fling_active = true
        task.spawn(function()
            for _, player in ipairs(targets) do
                if not alive or not fling.active or token ~= fling.token then break end
                if eligible_fling_target(player) then
                    fling.last = player.DisplayName
                    local ok, result = pcall(spin_at, player, token)
                    if token ~= fling.token then break end
                    if not ok then restore_fling() end
                    if ok and result then fling.attempts += 1 else fling.skipped += 1 end
                    task.wait(0.16)
                else
                    fling.skipped += 1
                end
            end
            if token == fling.token then
                fling.active, fling.mode = false, 'finished'
                restore_fling()
                S.fling_active = false
                notify('Spin fling finished: ' .. fling.attempts .. ' attempts. Auto Farm resumed if enabled.')
            end
        end)
    end
    buttons('players', {
        { 'FLING SELECTED', function() start_fling('selected') end, true },
        { 'FLING ALL EXCEPT IT', function() start_fling('all') end }
    })
    buttons('players', {
        { 'STOP FLING', function() stop_fling(); notify('Fling stopped and character restored.') end }
    })
    every(0.3, function()
        fling_status.Text = 'Status: ' .. fling.mode .. ' | Running: ' .. (fling.active and 'YES' or 'NO')
            .. '\nAttempts: ' .. fling.attempts .. ' | Launched: ' .. fling.hits .. ' | Skipped: ' .. fling.skipped
            .. '\nLast target: ' .. fling.last .. ' | Spin: ' .. fling.power
            .. '\nAuto Farm: ' .. (S.fling_active and 'movement paused for fling' or (settings.auto_farm and 'running' or 'off'))
    end)
    table.insert(cleanups, stop_fling)
end

do
    heading('visuals', 'Players')
    toggle('visuals', 'Player ESP', 'Highlight players, It is red', 'esp', on.esp)
    toggle('visuals', 'Name Labels', 'Name and role above players', 'labels')
    toggle('visuals', 'Distance On Labels', 'Distance in studs on labels', 'distance')
    toggle('visuals', 'Seeker Radius', 'Range ring and seeker distance', 'seeker_radius_esp', on.seeker_radius_esp)
    ui.warn_slider = sec('visuals').CreateSlider({
        Title = 'Warning Distance', Min = 10, Max = 150, Default = settings.seeker_warning_distance
    }, function(value)
        settings.seeker_warning_distance = math.floor(value + 0.5)
        if ui_ready then storage.schedule() end
    end)
    heading('visuals', 'Credits')
    toggle('visuals', 'Credit ESP', 'Highlight uncollected credits', 'credit_esp', on.credit_esp)
    toggle('visuals', 'Closest Credit Line', 'Line to the nearest credit', 'closest_credit_esp', on.closest_credit_esp)
    heading('visuals', 'World')
    toggle('visuals', 'Fullbright', 'Bright environment, no fog (local)', 'fullbright', on.fullbright)
    toggle('visuals', 'Early It Indicator', 'Show the next It while selecting', 'early_it')
    toggle('visuals', 'Teleporter ESP', 'Mark teleporter pads', 'teleporter_esp', on.teleporter_esp)
    toggle('visuals', 'Jump Pad ESP', 'Mark jump pads', 'jump_pad_esp', on.jump_pad_esp)
    toggle('visuals', 'Glue ESP', 'Highlight placed glue hazards', 'glue_esp', on.glue_esp)
    toggle('visuals', 'Camera ESP (Beta)', 'Mark likely seeker cameras', 'camera_esp', on.camera_esp)
    info('visuals', 'Red = It, Purple = Hider, Grey = Lobby, Cyan = Teleporter', nil, nil, 2)
end

do
    heading('movement', 'Movement')
    toggle('movement', 'Walk Speed', 'Subtle +6% unless a value is typed', 'speed', on.speed, {
        value = move.speed, min = 0, max = 150,
        apply = function(value)
            move.subtle_speed = false
            move.speed = value
            if not settings.speed then settings.speed = true; update_toggle('speed') end
            storage.schedule()
            notify('Walk speed set to ' .. value .. '.')
        end
    })
    toggle('movement', 'Jump Power', 'Subtle +6% unless a value is typed', 'jump', on.jump, {
        value = move.jump, min = 0, max = 200,
        apply = function(value)
            move.subtle_jump = false
            move.jump = value
            if not settings.jump then settings.jump = true; update_toggle('jump') end
            storage.schedule()
            notify('Jump power set to ' .. value .. '.')
        end
    })
    toggle('movement', 'Noclip', 'Pass through map parts locally', 'noclip', on.noclip)
    toggle('movement', 'Infinite Jump', 'Jump again while airborne', 'infinite_jump')
    toggle('movement', 'Auto Seek Teleport', 'As It, teleport to nearest hider', 'auto_seek', on.auto_seek)
    heading('movement', 'Teleport')
    buttons('movement', {
        { 'Teleport To Nearest Credit', function()
            local part = find_nearest_credit(false)
            if part and F.teleport_credit(part, false) then notify('Teleported to nearby credit.')
            else notify('No available credits found.') end
        end },
        { 'Return To Old Spot', function()
            local root = getroot(localplayer)
            if root and S.return_cframe then
                settings.auto_credits = false
                F.loop_origin = nil
                update_toggle('auto_credits')
                local destination = S.return_cframe
                S.return_cframe = root.CFrame
                root.AssemblyLinearVelocity = Vector3.zero
                root.CFrame = destination
                notify('Returned to previous position.')
            else
                notify('No previous position saved.')
            end
        end }
    })
end

do
    heading('farming', 'Automated Collection')
    toggle('farming', 'Loop Credit Teleport', 'Visit credits every 0.7 seconds', 'auto_credits', on.auto_credits)
    toggle('farming', 'Loop Pull Lobby Players', 'Overlap lobby players with you', 'pull_lobby', on.pull_lobby)
    warn_card('farming', 'Very obvious cheating',
        'Pulls players onto you locally. Tags and rewards are not guaranteed.')
    ui.farm_status = info('farming', 'Credit TPs: 0 | Lobby targets: 0', nil, nil, 2)
    ui.lobby_debug = info('farming', 'Lobby diagnostic: pending', nil, nil, 2)
    buttons('farming', { { 'Unload LevianHub', function() ui.shutdown() end } })
end

do
    local auto = {
        phase = 'idle', empty = 0, passes = 0, pulls = 0, scans = 0, last_target = 'none',
        shelter = nil, shelter_origin = nil, map = nil, target = nil, target_since = 0,
        time_left = nil, time_valid = false, round_started = false, release_all = false,
        hop_attempt = false, hop_last = 0, hop_status = 'Monitoring population',
        seed = nil, seed_userid = nil, seed_captured = false, sweep_index = 0,
        lobby_index = 0,
        round_resets = 0, last_round_reset = 'Startup',
        seen_running = nil, seen_selecting = nil, seen_it = nil, seen_role = nil,
        shelter_character = nil, shelter_recovery_at = 0,
        seed_replacements = 0, seed_last_left = 'none', seed_replacement_after = 0
    }

    toggle('autofarm', 'Hop From Dead Servers', 'Join a busier server if you are alone', 'auto_server_hop')
    toggle('autofarm', 'Smart AFK Farming', 'One hider first, then lobby only', 'auto_farm', function(enabled)
        if enabled then
            for _, key in ipairs({ 'auto_credits', 'pull_lobby', 'auto_seek', 'pull_credits' }) do
                if settings[key] then
                    settings[key] = false
                    if on[key] then on[key](false) end
                end
                update_toggle(key)
            end
            auto.empty = 0
            auto.phase = 'checking new round'
            auto.map = nil
            auto.shelter_character = nil
            auto.seed = nil
            auto.seed_userid = nil
            auto.seed_captured = false
            auto.seed_replacements, auto.seed_last_left, auto.seed_replacement_after = 0, 'none', 0
            auto.time_valid = false
            auto.release_all = false
        else
            auto.phase, auto.empty, auto.target = 'idle', 0, nil
            auto.seed = nil
            auto.seed_userid = nil
            auto.release_all = false
            ui.clear_shelter(true)
        end
    end)
    toggle('autofarm', 'Rest On Lobby Baseplate', 'Wait on Lobby.BasePlate while farming', 'lobby_plate', function()
        ui.clear_shelter(false)
    end)
    info('autofarm', 'Order: credits, then one hider if the lobby is empty, then lobby only until the final 30s.')
    info('autofarm', 'Server hop needs a teleport-queue API in your executor.')
    ui.auto_state = status_card('autofarm', nil, 6)
    warn_card('autofarm', 'Highly visible, experimental',
        'Pulling is client-side; tags and rewards are not guaranteed. Other players can report auto farming.')

    function ui.clear_shelter(restore)
        if auto.shelter then
            if auto.shelter.Name == 'lh_shelter' then auto.shelter:Destroy() end
            auto.shelter = nil
        end
        if restore and auto.shelter_origin then
            local root = getroot(localplayer)
            if root then root.CFrame = auto.shelter_origin end
        end
        auto.shelter_origin = nil
        auto.shelter_character = nil
        auto.shelter_recovery_at = 0
    end

    local function reset_round(reason)
        if not settings.auto_farm then return end
        auto.round_resets += 1
        auto.last_round_reset = reason
        auto.empty = 0
        auto.map = nil
        auto.target, auto.target_since = nil, 0
        auto.seed, auto.seed_userid, auto.seed_captured = nil, nil, false
        auto.seed_replacements, auto.seed_last_left, auto.seed_replacement_after = 0, 'none', 0
        auto.sweep_index, auto.lobby_index = 0, 0
        auto.time_left, auto.time_valid, auto.release_all = nil, false, false
        auto.phase = 'Round reset (' .. reason .. '): waiting for next role'
        ui.clear_shelter(false)
    end

    local function on_seed_departure(player)
        if not settings.auto_farm or not player or auto.seed_userid ~= player.UserId then return end
        auto.seed_replacements += 1
        auto.seed_last_left = player.DisplayName
        auto.seed, auto.seed_userid, auto.seed_captured = nil, nil, false
        auto.seed_replacement_after = os.clock() + 0.75
        auto.target, auto.target_since = nil, 0
        auto.phase = 'Captured target left: checking lobby or one new hider'
        notify('Auto Farm: ' .. player.DisplayName .. ' left; replacing only if the lobby is empty.')
    end
    bind(players.PlayerRemoving, on_seed_departure)

    local function is_round_ready()
        local running = gamedata:FindFirstChild('GameRunning')
        local selecting = gamedata:FindFirstChild('SelectingIt')
        if not running or not running.Value then return false, 'waiting for next round' end
        if selecting and selecting.Value then return false, 'waiting for It selection' end
        if not isit(localplayer) and not ingame(localplayer) then
            return false, 'waiting for role assignment'
        end
        return true
    end

    local function monitor_round()
        local running = gamedata:FindFirstChild('GameRunning')
        local selecting = gamedata:FindFirstChild('SelectingIt')
        local now_running = running and running.Value == true or false
        local now_selecting = selecting and selecting.Value == true or false
        local it = getit()
        local now_it = it and it.UserId or 0
        local now_role = isit(localplayer) and 'IT' or (ingame(localplayer) and 'HIDER' or 'LOBBY')
        if auto.seen_running ~= nil then
            if auto.seen_running ~= now_running then
                reset_round(now_running and 'round started' or 'round ended')
            elseif auto.seen_selecting ~= now_selecting then
                reset_round(now_selecting and 'It selection started' or 'It selection finished')
            elseif auto.seen_it ~= now_it and now_it ~= 0 then
                reset_round('new It chosen')
            elseif auto.seen_role ~= now_role and now_running then
                reset_round('your role changed to ' .. now_role)
            end
        end
        auto.seen_running, auto.seen_selecting = now_running, now_selecting
        auto.seen_it, auto.seen_role = now_it, now_role
    end

    for _, name in ipairs({ 'GameRunning', 'SelectingIt' }) do
        local signal = gamedata:FindFirstChild(name)
        if signal and signal:IsA('ValueBase') then
            bind(signal:GetPropertyChangedSignal('Value'), monitor_round)
        end
    end
    local it_data = gamedata:FindFirstChild('It')
    local it_object = it_data and it_data:FindFirstChild('PlayerObject')
    if it_object and it_object:IsA('ObjectValue') then
        bind(it_object:GetPropertyChangedSignal('Value'), monitor_round)
    end
    bind(localplayer.CharacterAdded, function()
        reset_round('character respawned')
    end)
    monitor_round()
    every(0.5, monitor_round)

    local function lobby_plate()
        local lobby = workspace:FindFirstChild('Lobby')
        if not lobby then return nil end
        local plates = {}
        for _, child in ipairs(lobby:GetChildren()) do
            if child.Name == 'BasePlate' and child:IsA('BasePart') then table.insert(plates, child) end
        end
        return plates[2] or plates[1]
    end

    local function rest_point()
        if not auto.shelter or not auto.shelter.Parent then return nil end
        if auto.shelter.Name == 'lh_shelter' then return auto.shelter.CFrame + Vector3.new(0, 4, 0) end
        local root, humanoid = getroot(localplayer)
        local hip = humanoid and humanoid.RigType == Enum.HumanoidRigType.R6 and 2 or (humanoid and humanoid.HipHeight or 2)
        local half = root and root.Size.Y * 0.5 or 1
        return CFrame.new(auto.shelter.Position + Vector3.new(0, auto.shelter.Size.Y * 0.5 + hip + half + 0.1, 0))
    end

    local function outside_map()
        local root = getroot(localplayer)
        if not root then return false end
        if settings.lobby_plate then
            local plate = lobby_plate()
            if plate then
                if not auto.shelter_origin then auto.shelter_origin = root.CFrame end
                auto.shelter = plate
                root.AssemblyLinearVelocity = Vector3.zero
                root.CFrame = rest_point()
                auto.shelter_character = localplayer.Character
                auto.shelter_recovery_at = os.clock() + 3
                return true
            end
        end
        local map = workspace:FindFirstChild('Map')
        if not map then return false end
        local center, extents
        if map:IsA('Model') then
            center, extents = map:GetBoundingBox()
        elseif map:IsA('BasePart') then
            center, extents = map.CFrame, map.Size
        else
            return false
        end
        if extents.X > 20000 or extents.Z > 20000 then return false end
        if not auto.shelter_origin then auto.shelter_origin = root.CFrame end
        local position = Vector3.new(center.Position.X + extents.X * 0.5 + 115, center.Position.Y + math.max(20, extents.Y * 0.35), center.Position.Z)
        if not auto.shelter or not auto.shelter.Parent then
            auto.shelter = new('Part', {
                Name = 'lh_shelter',
                Anchored = true, CastShadow = false, CanCollide = true, CanTouch = false,
                Size = Vector3.new(18, 1, 18), CFrame = CFrame.new(position),
                Material = Enum.Material.SmoothPlastic, Color = palette.accentdark, Transparency = 0.5
            }, workspace)
        end
        root.AssemblyLinearVelocity = Vector3.zero
        root.CFrame = auto.shelter.CFrame + Vector3.new(0, 4, 0)
        auto.shelter_character = localplayer.Character
        auto.shelter_recovery_at = os.clock() + 3
        return true
    end

    local function credit_count()
        local objects = workspace:FindFirstChild('GameObjects')
        if not objects then return nil end
        local count = 0
        for _, part in ipairs(objects:GetChildren()) do
            if part:IsA('BasePart') and part.Name == 'Credit' then
                local collected = part:FindFirstChild('Collected')
                if not collected or not collected.Value then count += 1 end
            end
        end
        return count
    end

    local function round_seconds()
        local timer = replicatedstorage:FindFirstChild('Timer')
        local remaining = timer and timer:FindFirstChild('Time')
        local visible = timer and timer:FindFirstChild('TimeVisible')
        if not remaining or not remaining:IsA('ValueBase') then return nil end
        if visible and visible:IsA('BoolValue') and not visible.Value then return nil end
        local value = tonumber(remaining.Value)
        if not value or value < 0 or value > 86400 then return nil end
        return value
    end

    local function active_hiders()
        local result = {}
        for _, player in ipairs(players:GetPlayers()) do
            if player ~= localplayer and player.Parent == players and not isit(player) and ingame(player) and getroot(player) then
                table.insert(result, player)
            end
        end
        table.sort(result, function(a, b) return a.UserId < b.UserId end)
        return result
    end

    local function sweep_target()
        local candidates = active_hiders()
        if #candidates == 0 then return nil end
        auto.sweep_index = auto.sweep_index % #candidates + 1
        return candidates[auto.sweep_index]
    end

    local function lobby_target()
        local candidates = {}
        for _, player in ipairs(players:GetPlayers()) do
            if player ~= localplayer and player.Parent == players and not isit(player)
                and not ingame(player) and getroot(player) then
                table.insert(candidates, player)
            end
        end
        if #candidates == 0 then return nil end
        table.sort(candidates, function(a, b) return a.UserId < b.UserId end)
        auto.lobby_index = auto.lobby_index % #candidates + 1
        return candidates[auto.lobby_index]
    end

    local function queue_loader()
        local q = (type(queue_on_teleport) == 'function' and queue_on_teleport)
            or (type(queueonteleport) == 'function' and queueonteleport)
            or (type(syn) == 'table' and type(syn.queue_on_teleport) == 'function' and syn.queue_on_teleport)
            or (type(fluxus) == 'table' and type(fluxus.queue_on_teleport) == 'function' and fluxus.queue_on_teleport)
        if type(q) ~= 'function' then
            auto.hop_status = 'Executor has no teleport-queue API'
            return false
        end
        local fetched, content = pcall(function() return game:HttpGet(RELOAD_URL) end)
        if not fetched or type(content) ~= 'string' or #content < 200 then
            auto.hop_status = SCRIPT_FILE .. ' is not reachable on the server'
            return false
        end
        local loader = 'local f = loadstring(game:HttpGet("' .. RELOAD_URL .. '")); if f then f() end'
        local ok = pcall(q, loader)
        if not ok then auto.hop_status = 'Teleport reinjection could not be queued' end
        return ok
    end

    local function fetch_public_servers(cursor)
        local url = 'https://games.roblox.com/v1/games/' .. tostring(game.PlaceId) .. '/servers/Public?sortOrder=Desc&limit=100'
        if cursor and cursor ~= '' then url = url .. '&cursor=' .. httpservice:UrlEncode(cursor) end
        local provider = (type(request) == 'function' and request)
            or (type(http_request) == 'function' and http_request)
            or (type(syn) == 'table' and type(syn.request) == 'function' and syn.request)
        local ok, body
        if provider then
            ok, body = pcall(function()
                local result = provider({ Url = url, Method = 'GET' })
                if not result or result.StatusCode and result.StatusCode ~= 200 then error('server list request failed') end
                return result.Body
            end)
        else
            ok, body = pcall(function() return game:HttpGet(url) end)
        end
        if not ok or type(body) ~= 'string' then return nil end
        local decoded, result = pcall(httpservice.JSONDecode, httpservice, body)
        return decoded and type(result) == 'table' and result or nil
    end

    local function hop_to_busier_server()
        if auto.hop_attempt or not alive or S.fling_active or not settings.auto_server_hop or not settings.auto_farm then return end
        if #players:GetPlayers() >= 2 or os.clock() - started_at < 5 then return end
        if auto.hop_last > 0 and os.clock() - auto.hop_last < 35 then return end
        auto.hop_attempt = true
        auto.hop_last = os.clock()
        auto.hop_status = 'Looking for a populated server...'
        task.spawn(function()
            local best, largest = nil, 1
            local cursor = nil
            for _ = 1, 2 do
                if not alive or not settings.auto_farm or #players:GetPlayers() >= 2 then break end
                local response = fetch_public_servers(cursor)
                if not response or type(response.data) ~= 'table' then
                    auto.hop_status = 'Server list unavailable; will retry'
                    break
                end
                for _, server in ipairs(response.data) do
                    if type(server) == 'table' and type(server.id) == 'string'
                        and server.id ~= game.JobId and type(server.playing) == 'number'
                        and type(server.maxPlayers) == 'number'
                        and server.playing >= 2 and server.playing < server.maxPlayers
                        and server.playing > largest then
                        best, largest = server.id, server.playing
                    end
                end
                if best then break end
                cursor = response.nextPageCursor
                if not cursor then break end
            end
            if best and alive and settings.auto_farm and #players:GetPlayers() < 2 then
                if not queue_loader() then
                    if auto.hop_status == 'Looking for a populated server...' then
                        auto.hop_status = 'Autoexec not ready; staying in current server'
                    end
                else
                    storage.save()
                    auto.hop_status = 'Joining server with ' .. largest .. ' players'
                    local ok, err = pcall(function()
                        teleportservice:TeleportToPlaceInstance(game.PlaceId, best, localplayer)
                    end)
                    if not ok then
                        auto.hop_status = 'Teleport failed: ' .. tostring(err)
                    end
                end
            elseif auto.hop_status == 'Looking for a populated server...' then
                auto.hop_status = 'No suitable public server found; retrying'
            end
            auto.hop_attempt = false
        end)
    end

    every(2, hop_to_busier_server)

    every(0.8, function()
        if not settings.auto_farm then return end
        if S.fling_active then auto.phase = 'Paused for player fling'; return end
        local ready, reason = is_round_ready()
        if not ready then
            auto.empty = 0
            auto.phase = reason
            if auto.shelter then ui.clear_shelter(false) end
            return
        end
        local map = workspace:FindFirstChild('Map')
        if map ~= auto.map then
            auto.map, auto.empty, auto.target, auto.phase = map, 0, nil, 'checking'
            auto.seed, auto.seed_userid, auto.seed_captured = nil, nil, false
            auto.seed_replacements, auto.seed_last_left, auto.seed_replacement_after = 0, 'none', 0
            auto.time_valid, auto.release_all = false, false
            ui.clear_shelter(true)
        end
        local count = credit_count()
        auto.scans += 1
        if count == nil then
            auto.empty = 0
            auto.phase = 'waiting for GameObjects'
        elseif count > 0 then
            auto.empty = 0
            auto.phase = 'credits (' .. count .. ' available)'
            ui.clear_shelter(true)
            local part = find_nearest_credit(true)
            if part and F.teleport_credit(part, true) then auto.passes += 1 end
        else
            auto.empty = math.min(8, auto.empty + 1)
            auto.phase = auto.empty < 8 and ('confirming no credits (' .. auto.empty .. '/8)') or 'no credits confirmed'
        end
    end)

    every(0.06, function()
        if not settings.auto_farm or auto.empty < 8 or S.fling_active then return end
        local ready, reason = is_round_ready()
        if not ready then
            auto.phase = reason
            if auto.shelter then ui.clear_shelter(false) end
            return
        end
        local running = gamedata:FindFirstChild('GameRunning')
        local seeking = gamedata:FindFirstChild('ItSeeking')
        if not running or not running.Value then
            auto.phase = 'waiting for a round'
            auto.seed, auto.seed_userid, auto.target = nil, nil, nil
            auto.time_valid, auto.release_all = false, false
        elseif isit(localplayer) and seeking and seeking.Value then
            ui.clear_shelter(false)
            local now = os.clock()
            local remaining = round_seconds()
            auto.time_left = remaining
            if remaining and remaining > 0 then auto.time_valid = true end
            auto.release_all = auto.time_valid and remaining ~= nil and remaining <= 30
            if auto.release_all then
                auto.phase = 'FINAL 30 SECONDS: remaining hiders eligible'
                if not auto.target or auto.target.Parent ~= players or not ingame(auto.target)
                    or now - auto.target_since >= 0.75 then
                    auto.target = sweep_target()
                    auto.target_since = now
                end
            else
                if auto.seed_userid and auto.seed and auto.seed.Parent ~= players then
                    on_seed_departure(auto.seed)
                end
                if auto.seed_userid == nil and os.clock() >= auto.seed_replacement_after then
                    local lobby_available = false
                    for _, player in ipairs(players:GetPlayers()) do
                        if player ~= localplayer and player.Parent == players
                            and not isit(player) and not ingame(player) and getroot(player) then
                            lobby_available = true
                            break
                        end
                    end
                    if not lobby_available then
                        local hiders = active_hiders()
                        if #hiders > 0 then
                            auto.seed = hiders[1]
                            auto.seed_userid = auto.seed.UserId
                            auto.seed_captured = false
                        end
                    end
                end
                local seed = auto.seed
                if seed and seed.Parent == players and seed.UserId == auto.seed_userid
                    and not ingame(seed) then
                    auto.seed_captured = true
                end
                if not auto.seed_captured and seed and ingame(seed) and getroot(seed) then
                    auto.target = seed
                    auto.phase = 'FIRST hider only: ' .. seed.DisplayName
                else
                    auto.target = lobby_target()
                    auto.phase = auto.target and 'LOBBY ONLY: remaining hiders protected'
                        or 'Waiting for a lobby target; other hiders protected'
                end
                if not remaining then
                    auto.phase = auto.phase .. ' (round timer unavailable)'
                end
            end
            if auto.target then
                local eligible = auto.release_all and ingame(auto.target)
                    or (not auto.release_all and
                        ((auto.seed_userid ~= nil and not auto.seed_captured
                            and auto.target.UserId == auto.seed_userid and ingame(auto.target))
                        or (not ingame(auto.target))))
                if eligible and F.pull_player(auto.target) then
                    auto.pulls += 1
                    auto.last_target = auto.target.DisplayName
                end
            end
        elseif ingame(localplayer) and not isit(localplayer) then
            local character = localplayer.Character
            if auto.shelter_character ~= character then
                ui.clear_shelter(false)
            end
            if not auto.shelter or not auto.shelter.Parent then
                auto.phase = outside_map() and 'hider: local out-of-map shelter' or 'hider: shelter unavailable'
            else
                auto.phase = 'hider: local out-of-map shelter'
                if os.clock() >= auto.shelter_recovery_at then
                    auto.shelter_recovery_at = os.clock() + 3
                    local root = getroot(localplayer)
                    local point = rest_point()
                    if root and point and (root.Position - point.Position).Magnitude > 14 then
                        root.AssemblyLinearVelocity = Vector3.zero
                        root.CFrame = point
                        auto.phase = 'hider: shelter position recovered'
                    end
                end
            end
        else
            auto.phase = 'waiting for It to start seeking'
            auto.seed = nil
            auto.seed_userid = nil
            auto.time_valid, auto.release_all = false, false
        end
    end)

    every(0.3, function()
        ui.auto_state.Text = string.format('Status: %s\nRound: %s | Players: %d | %s\nScans: %d | Empty: %d/8 | Credit TPs: %d\nPulls: %d | Last: %s\nTarget left: %d (%s) | Resets: %d\nServer: %s',
            (S.fling_active and settings.auto_farm) and 'Paused for player fling' or auto.phase, auto.time_left and (math.floor(auto.time_left) .. 's') or 'n/a',
            #players:GetPlayers(), auto.release_all and 'FINAL 30s' or 'LOBBY ONLY',
            auto.scans, auto.empty, auto.passes, auto.pulls, auto.last_target,
            auto.seed_replacements, auto.seed_last_left, auto.round_resets, auto.hop_status)
    end)

    table.insert(cleanups, function() ui.clear_shelter(false) end)
end

do
    heading('abilities', 'IT ABILITIES')
    toggle('abilities', 'No Local Cooldown', 'Clears client timer, server may apply', 'it_no_cooldown', on.it_no_cooldown)
    toggle('abilities', 'Keep Ability Active', 'Re-uses your It ability while seeking', 'it_keep_active', on.it_keep_active)
    ui.ability_status = status_card('abilities', nil, 3)
    buttons('abilities', {
        { 'ACTIVATE ABILITY', function()
            if settings.it_no_cooldown then A.clear_cooldown() end
            A.press()
            notify('Ability input: ' .. A.last_result .. '. Server activation is not confirmed.')
        end, true },
        { 'RESET CLIENT TIMER', function()
            if not A.can_use() then notify('Reset needs your seeker character during the seeking phase.')
            elseif A.clear_cooldown() then notify('Client timer cleared. Server cooldowns may still apply.')
            else notify('Client timer clear failed; check game state or the ability UI.') end
        end }
    })
    warn_card('abilities', 'Experimental, client side',
        'Clears the AbilityHandler timer locally. Server cooldowns still apply.')
    heading('abilities', 'PRACTICE AS A HIDER')
    info('abilities', 'Local previews only; no server abilities are used.')
    buttons('abilities', {
        { 'PRACTICE SPRINT', A.practice_sprint, true },
        { 'PRACTICE GLUE', A.practice_glue }
    })
    buttons('abilities', {
        { 'PRACTICE CAMERA / EXIT', A.practice_camera_toggle },
        { 'PRACTICE SMASH', A.practice_smash }
    })

    every(0.2, function()
        if settings.it_no_cooldown then
            A.bridge()
            A.clear_cooldown()
        end
    end)

    every(1, function()
        local character = localplayer.Character
        if character ~= A.last_character then
            A.last_character = character
            A.sprint_first = nil
            A.active, A.active_known = false, false
        end
        if settings.it_no_cooldown or settings.it_keep_active then A.bridge() end
        if settings.it_no_cooldown then A.clear_cooldown() end
        if settings.it_keep_active and A.can_use() then
            A.name = A.equipped_name()
            local is_sprint = string.lower(A.name) == 'sprint'
            local should_press = not A.active
            if is_sprint and not A.active_known and A.sprint_first == character then should_press = false end
            if should_press and os.clock() - A.last_attempt > (is_sprint and 4 or 2.3) then
                A.last_attempt = os.clock()
                if is_sprint then A.sprint_first = character end
                A.press()
            end
        elseif not A.can_use() then
            A.name = 'Unknown'
        end
    end)
end

do
    local purchase = {
        auto = false, running = false, queued = false, cancelled = false,
        bought = 0, spent = 0, failed = 0, scanned = 0, unconfirmed = 0,
        status = 'Ready. Purchases can deduct credits without awarding an item.', last_balance = nil
    }
    heading('shop', 'CREDIT AUTO BUYER')
    info('shop', 'Characters, then taunts, then pets; cheapest first. Credits only.')
    local balance_label = info('shop', 'Balance: checking...', palette.text, 11)
    local scan_label = info('shop', 'Shop: not scanned', palette.muted, 10)
    local status_label = info('shop', purchase.status, palette.text, 10)
    local stats_label = info('shop', '', nil, nil, 2)
    local warning_label = warn_card('shop', 'CREDIT PURCHASE WARNING',
        'Credits may be deducted without an item. Auto Buy starts off; buttons need a second click.', 3)

    local pending_action, pending_expires = nil, 0
    local function acknowledge(action)
        if pending_action == action and os.clock() < pending_expires then
            pending_action = nil
            warning_label.Text = 'Spending acknowledged. Inventory is checked after each purchase.'
            return true
        end
        pending_action = action
        pending_expires = os.clock() + 10
        warning_label.Text = 'CAUTION: credits may be deducted without the item appearing. Click the same option again within 10 seconds to proceed.'
        notify('Purchase warning: click again within 10 seconds to confirm.')
        return false
    end

    local auto_button
    local function update_display()
        if not alive then return end
        local data = localplayer:FindFirstChild('PlayerData')
        local credit = data and data:FindFirstChild('Credits')
        balance_label.Text = 'Balance: ' .. (credit and tostring(credit.Value) or 'unavailable') .. ' credits'
        scan_label.Text = 'Found ' .. purchase.scanned .. ' credit-priced shop items'
        status_label.Text = purchase.status
        stats_label.Text = 'Confirmed: ' .. purchase.bought .. '  |  Spent: ' .. purchase.spent .. '  |  Unconfirmed: ' .. purchase.unconfirmed .. '  |  Failed: ' .. purchase.failed
        if auto_button then
            auto_button.Text = 'AUTO BUY: ' .. (purchase.auto and 'ON' or 'OFF')
            auto_button.BackgroundColor3 = purchase.auto and palette.accentdark or palette.raised
        end
    end

    local function scan_shop()
        local maingui = playergui:FindFirstChild('MainGui')
        local shopframe = maingui and maingui:FindFirstChild('ShopFrame')
        local results, seen = {}, {}
        if not shopframe then return results, false end
        local kinds = {
            CharacterCredits = { 'Character', 'Characters', 'CharacterName', 1 },
            TauntCredits = { 'Taunt', 'Taunts', 'TauntName', 2 },
            PetCredits = { 'Pet', 'Pets', 'PetName', 3 }
        }
        local has_scroller = false
        for _, main_name in ipairs({ 'MainFrame', 'XBoxMainFrame' }) do
            local main = shopframe:FindFirstChild(main_name)
            local scrolling = main and main:FindFirstChild('ScrollingFrame')
            if scrolling then
                has_scroller = true
                for _, element in ipairs(scrolling:GetDescendants()) do
                    local data = element:FindFirstChild('Data')
                    if data then
                        local entry_type = data:FindFirstChild('Type')
                        local kind = entry_type and kinds[entry_type.Value]
                        if kind then
                            local name_obj = data:FindFirstChild(kind[3])
                            local price_obj = data:FindFirstChild('Prize')
                            local name = name_obj and tostring(name_obj.Value) or ''
                            local price = price_obj and tonumber(price_obj.Value)
                            local key = kind[1] .. ':' .. name
                            if name ~= '' and price and price >= 0 and price < 1000000000 and not seen[key] then
                                seen[key] = true
                                table.insert(results, { category = kind[1], bag = kind[2], name = name, price = price, priority = kind[4] })
                            end
                        end
                    end
                end
            end
        end
        table.sort(results, function(a, b)
            if a.priority ~= b.priority then return a.priority < b.priority end
            if a.price ~= b.price then return a.price < b.price end
            return a.name < b.name
        end)
        return results, has_scroller
    end

    local function start_purchase()
        if not alive or purchase.running then return end
        purchase.running = true
        purchase.cancelled = false
        task.spawn(function()
            local items, has_shop = scan_shop()
            purchase.scanned = #items
            local data = localplayer:FindFirstChild('PlayerData')
            local credit = data and data:FindFirstChild('Credits')
            local inventory = localplayer:FindFirstChild('Inventory')
            local remotes = replicatedstorage:FindFirstChild('Remotes')
            local remote = remotes and remotes:FindFirstChild('PurchaseItem')
            if not has_shop or not credit or not inventory or not remote or not remote:IsA('RemoteFunction') then
                purchase.status = 'Shop, inventory, credits or purchase remote not ready.'
                purchase.running = false
                update_display()
                return
            end
            local successful, pending = 0, 0
            for _, item in ipairs(items) do
                if not alive or purchase.cancelled then break end
                local bag = inventory:FindFirstChild(item.bag)
                if bag and not bag:FindFirstChild(item.name) then
                    local balance = tonumber(credit.Value)
                    if balance and balance >= item.price then
                        purchase.status = 'Buying ' .. item.category .. ': ' .. item.name .. ' (' .. item.price .. ' Cr)'
                        update_display()
                        local before = balance
                        local ok, result = pcall(function() return remote:InvokeServer(item.name, item.category) end)
                        if not alive then break end
                        if ok and result then
                            local expiration = os.clock() + 3
                            while alive and not purchase.cancelled and not bag:FindFirstChild(item.name) and os.clock() < expiration do
                                task.wait(0.1)
                            end
                            if bag:FindFirstChild(item.name) then
                                purchase.bought += 1
                                successful += 1
                                purchase.spent += math.max(0, before - (tonumber(credit.Value) or before))
                            else
                                pending += 1
                                purchase.status = 'Server accepted ' .. item.name .. '; inventory not yet confirmed'
                            end
                        else
                            purchase.failed += 1
                            purchase.status = 'Purchase declined: ' .. item.name
                        end
                        local charged = math.max(0, before - (tonumber(credit.Value) or before))
                        if charged > 0 and not bag:FindFirstChild(item.name) then
                            purchase.unconfirmed += 1
                            purchase.spent += charged
                            purchase.auto = false
                            settings.auto_buy = false
                            purchase.cancelled = true
                            purchase.status = 'WARNING: spent ' .. charged .. ' credits on ' .. item.name .. ' but ownership was not confirmed. Purchases stopped.'
                            warning_label.Text = 'WARNING: credits were deducted but ownership is not confirmed. Buying stopped to prevent further losses.'
                            storage.schedule()
                            update_display()
                            break
                        end
                        update_display()
                        task.wait(0.25)
                    end
                end
            end
            purchase.running = false
            if alive then
                if purchase.cancelled then
                    purchase.status = purchase.unconfirmed > 0 and purchase.status or 'Purchase run stopped.'
                else
                    purchase.status = 'Finished: ' .. successful .. ' confirmed, ' .. pending .. ' pending. Other items may be unaffordable or rejected.'
                end
                update_display()
                if purchase.auto and purchase.queued and not purchase.cancelled then
                    purchase.queued = false
                    task.delay(0.5, function()
                        if alive and purchase.auto and not purchase.running then start_purchase() end
                    end)
                else
                    purchase.queued = false
                end
            end
        end)
    end

    local made = buttons('shop', {
        { 'BUY AFFORDABLE NOW', function()
            if not acknowledge('buy') then return end
            if purchase.running then notify('A purchase run is already active.')
            else purchase.queued = false; start_purchase() end
        end, true },
        { 'AUTO BUY: OFF', function()
            if not purchase.auto and not acknowledge('auto') then return end
            purchase.auto = not purchase.auto
            settings.auto_buy = purchase.auto
            storage.schedule()
            if purchase.auto then
                purchase.cancelled = false
                if purchase.running then purchase.queued = true else start_purchase() end
            else
                purchase.queued = false
                if purchase.running then
                    purchase.cancelled = true
                    purchase.status = 'Auto buy disabled; finishing current request.'
                end
            end
            update_display()
        end }
    })
    auto_button = made[2]
    buttons('shop', {
        { 'STOP PURCHASES', function()
            purchase.auto = false
            settings.auto_buy = false
            storage.schedule()
            purchase.queued = false
            purchase.cancelled = true
            purchase.status = 'Stopping after the current server request...'
            update_display()
        end }
    })
    info('shop', 'Skips gamepasses, dev products and owned items.')
    update_display()

    task.spawn(function()
        local data = localplayer:WaitForChild('PlayerData', 12)
        local credit = data and data:WaitForChild('Credits', 12)
        if not alive or not credit then return end
        purchase.last_balance = tonumber(credit.Value)
        bind(credit:GetPropertyChangedSignal('Value'), function()
            if not alive then return end
            local current = tonumber(credit.Value)
            local increased = current and purchase.last_balance and current > purchase.last_balance
            purchase.last_balance = current
            update_display()
            if purchase.auto and increased then
                if purchase.running then
                    purchase.queued = true
                else
                    task.delay(0.35, function()
                        if alive and purchase.auto and not purchase.running then start_purchase() end
                    end)
                end
            end
        end)
        update_display()
    end)
end

do
    heading('tests', 'SEEKER CHANCE MONITOR')
    local chance_status = status_card('tests', nil, 4)
    info('tests', 'Client-calculated display chance, not verified server odds.')
    local preview = { value = 2, active = false, original = nil, instance = nil }
    local function multiplier_object()
        local data = localplayer:FindFirstChild('PlayerData')
        local obj = data and data:FindFirstChild('ItWeightMultiplier')
        if obj and obj:IsA('ValueBase') and type(obj.Value) == 'number' then return obj end
        return nil
    end
    local function reset_preview()
        if preview.active and preview.instance and preview.instance.Parent and preview.original ~= nil then
            pcall(function() preview.instance.Value = preview.original end)
        end
        preview.active, preview.original, preview.instance = false, nil, nil
    end
    info('tests', 'Experimental: changes only your local UI value, not server odds.')
    input_row('tests', 'Multiplier (0.1-20)', '', 2, 0.1, 20, function(value)
        preview.value = value
    end)
    buttons('tests', {
        { 'APPLY LOCAL TEST', function()
            local obj = multiplier_object()
            if not obj then notify('ItWeightMultiplier is not available on your client.'); return end
            if preview.active and preview.instance ~= obj then reset_preview() end
            if not preview.active then
                preview.original = obj.Value
                preview.instance = obj
            end
            local ok = pcall(function() obj.Value = preview.value end)
            if ok then
                preview.active = true
                notify('Client UI preview: x' .. tostring(preview.value) .. '. Server chance is unchanged unless the server explicitly accepts it.')
            else
                notify('Experimental local multiplier could not be changed.')
            end
        end },
        { 'RESET LOCAL TEST', function()
            reset_preview()
            notify('Restored the pre-test client multiplier.')
        end }
    })
    every(0.6, function()
        if preview.active and (not preview.instance or not preview.instance.Parent) then
            preview.active, preview.original, preview.instance = false, nil, nil
        end
        local data = localplayer:FindFirstChild('PlayerData')
        local weight_obj = data and data:FindFirstChild('ItWeight')
        local multi_obj = multiplier_object()
        local afk_obj = data and data:FindFirstChild('AFK')
        local weight = weight_obj and tonumber(weight_obj.Value)
        local multiplier = multi_obj and tonumber(multi_obj.Value)
        local afk_known = afk_obj and afk_obj:IsA('BoolValue')
        local is_afk = afk_known and afk_obj.Value or false
        local eligible, combined, missing = 0, 0, 0
        for _, player in ipairs(players:GetPlayers()) do
            local pdata = player:FindFirstChild('PlayerData')
            local pw = pdata and pdata:FindFirstChild('ItWeight')
            local pm = pdata and pdata:FindFirstChild('ItWeightMultiplier')
            local pa = pdata and pdata:FindFirstChild('AFK')
            local wn, mn = pw and tonumber(pw.Value), pm and tonumber(pm.Value)
            if not wn or not mn or not pa or not pa:IsA('BoolValue') then
                missing += 1
            elseif not pa.Value then
                eligible += 1
                combined += math.max(0, wn * mn)
            end
        end
        local estimate
        if missing > 0 or weight == nil or multiplier == nil or not afk_known then
            estimate = 'Loading selection data'
        elseif is_afk then
            estimate = '0.00% (game AFK flag is ON)'
        elseif combined <= 0 then
            estimate = 'Unavailable (zero total weight)'
        else
            estimate = string.format('%.2f%%', math.clamp(weight * multiplier / combined * 100, 0, 100))
        end
        local state = not afk_known and 'UNKNOWN' or (is_afk and 'AFK: INELIGIBLE' or 'ELIGIBLE')
        local weight_text = weight and string.format('%.2f', weight) or '?'
        local multiplier_text = multiplier and string.format('%.2fx', multiplier) or '?'
        local preview_text = preview.active and ('ON (local x' .. tostring(preview.value) .. ')') or 'OFF'
        local msg = 'Display chance: ' .. estimate .. '\n'
            .. 'Status: ' .. state .. ' | Weight: ' .. weight_text .. ' | Mult: ' .. multiplier_text .. '\n'
            .. 'Candidates: ' .. tostring(eligible) .. ' | Missing data: ' .. tostring(missing) .. '\n'
            .. 'Preview: ' .. preview_text .. ' | Server odds unknown'
        chance_status.Text = msg
        if ui.home_chance then ui.home_chance.Text = msg:match('^[^\n]*') end
    end)
    table.insert(cleanups, reset_preview)
end

do
    heading('tests', 'LOCAL EXPERIMENTS')
    toggle('tests', 'Pull Credits To Me', 'Holds one coin at you for 1.15s', 'pull_credits', on.pull_credits)
    warn_card('tests', 'Client-only test',
        'Pickups may vanish locally without awarding coins. Rewards are server-controlled.')
    local owned_label = info('tests', 'Triple Coin Value (pass 592144): not checked', palette.muted, 10)
    ui.test_stats = info('tests', 'Coin pull attempts: 0 | Credits: +0', palette.muted, 10)

    local running_equip = false
    local function discover_gamepass_items()
        local main = playergui:FindFirstChild('MainGui')
        local shop = main and main:FindFirstChild('ShopFrame')
        if not shop then return {} end
        local items, recorded = {}, {}
        local remote_for = { CharacterGamepass = 'EquipCharacter', TauntGamepass = 'EquipTaunt', PetGamepass = 'EquipPet' }
        local name_for = { CharacterGamepass = 'CharacterName', TauntGamepass = 'TauntName', PetGamepass = 'PetName' }
        for _, section in ipairs({ 'MainFrame', 'XBoxMainFrame' }) do
            local frame = shop:FindFirstChild(section)
            local scroller = frame and frame:FindFirstChild('ScrollingFrame')
            if scroller then
                for _, item in ipairs(scroller:GetDescendants()) do
                    local data = item:FindFirstChild('Data')
                    local type_value = data and data:FindFirstChild('Type')
                    local kind = type_value and type(type_value.Value) == 'string' and type_value.Value
                    if kind and remote_for[kind] then
                        local name_value = data:FindFirstChild(name_for[kind])
                        if name_value and name_value.Value ~= '' then
                            local id = remote_for[kind] .. ':' .. tostring(name_value.Value)
                            if not recorded[id] then
                                recorded[id] = true
                                table.insert(items, { name = name_value.Value, remote = remote_for[kind] })
                            end
                        end
                    end
                end
            end
        end
        return items
    end

    buttons('tests', {
        { 'CHECK 3X OWNERSHIP', function()
            notify('Checking gamepass ownership...')
            task.spawn(function()
                local ok, result = pcall(function() return marketplace:UserOwnsGamePassAsync(localplayer.UserId, 592144) end)
                if not alive then return end
                owned_label.Text = 'Triple Coin Value: ' .. (ok and (result and 'OWNED' or 'NOT OWNED') or 'check unavailable')
                notify(ok and 'Gamepass ownership check complete.' or 'Could not check gamepass ownership.')
            end)
        end },
        { 'TRY GAMEPASS EQUIPS', function()
            if running_equip then notify('An equip test is already running.'); return end
            local items = discover_gamepass_items()
            if #items == 0 then notify('No gamepass entries found in the shop UI.'); return end
            local remotes = replicatedstorage:FindFirstChild('Remotes')
            if not remotes then notify('Game equip remotes are unavailable.'); return end
            running_equip = true
            notify('Sending normal equip requests. Non-owned gamepasses are not granted.')
            task.spawn(function()
                local attempted = 0
                for i, entry in ipairs(items) do
                    if not alive or i > 16 then break end
                    local remote = remotes:FindFirstChild(entry.remote)
                    if remote and remote:IsA('RemoteEvent') then
                        if pcall(function() remote:FireServer(entry.name) end) then attempted += 1 end
                    end
                    task.wait(0.4)
                end
                running_equip = false
                if alive then notify('Sent ' .. attempted .. ' equip requests. Ownership is server-controlled.') end
            end)
        end }
    })
end

do
    heading('config', 'Saved Preferences')
    storage.label = info('config', storage.state, nil, nil, 3)
    buttons('config', {
        { 'Save Settings Now', function()
            if storage.save() then notify('Saved all LevianHub settings.')
            else notify('Could not save: no file access.') end
        end },
        { 'Reset To Defaults', function()
            for key, value in pairs(storage.defaults) do
                if settings[key] ~= value then
                    settings[key] = value
                    if on[key] then on[key](value) end
                end
                update_toggle(key)
            end
            if ui.warn_slider then ui.warn_slider.SetValue(settings.seeker_warning_distance) end
            move.subtle_speed, move.subtle_jump = true, true
            storage.schedule()
            notify('Settings reset to defaults.')
        end }
    })
    heading('config', 'System')
    toggle('config', 'Anti-AFK', 'Sends input when you go idle', 'anti_afk')
    ui.config_afk = info('config', 'Anti-AFK pulses sent: 0', nil, nil, 1)
    info('config', 'Auto-save covers all switches and values. Right Shift hides or shows the menu.', nil, nil, 2)
    info('config', 'Storage: ' .. storage.path, nil, nil, 1)
end

local selecting_it = gamedata:FindFirstChild('SelectingIt')
local it_record = gamedata:FindFirstChild('It')
local it_object = it_record and it_record:FindFirstChild('PlayerObject')
local last_seen_it = it_object and it_object.Value
local early_candidate

local function refresh_early_it()
    if not settings.early_it or not selecting_it or not selecting_it.Value then
        early_banner.Visible = false
        return
    end
    early_banner.Visible = true
    if early_candidate and early_candidate.Parent == players then
        early_text.Text = 'NEXT IT: ' .. early_candidate.DisplayName .. ' (@' .. early_candidate.Name .. ')'
        early_text.TextColor3 = palette.gold
    else
        early_text.Text = 'SELECTING IT  |  Awaiting server choice'
        early_text.TextColor3 = palette.muted
    end
end

if selecting_it then
    bind(selecting_it:GetPropertyChangedSignal('Value'), function()
        early_candidate = nil
        if selecting_it.Value and it_object and it_object.Value and it_object.Value ~= last_seen_it then
            early_candidate = it_object.Value
        end
        refresh_early_it()
    end)
end
if it_object then
    bind(it_object:GetPropertyChangedSignal('Value'), function()
        if selecting_it and selecting_it.Value and it_object.Value and it_object.Value:IsA('Player') then
            early_candidate = it_object.Value
        end
        last_seen_it = it_object.Value
        refresh_early_it()
    end)
end

local function watch_it_flag(player)
    task.spawn(function()
        local data = player:FindFirstChild('PlayerData') or player:WaitForChild('PlayerData', 10)
        local it_flag = data and (data:FindFirstChild('It') or data:WaitForChild('It', 10))
        if not alive or player.Parent ~= players or not it_flag then return end
        bind(it_flag:GetPropertyChangedSignal('Value'), function()
            if selecting_it and selecting_it.Value and it_flag.Value == true then
                early_candidate = player
                refresh_early_it()
            end
        end)
    end)
end
for _, player in ipairs(players:GetPlayers()) do watch_it_flag(player) end
bind(players.PlayerAdded, watch_it_flag)

function ui.shutdown()
    if not alive then return end
    storage.revision += 1
    storage.save()
    alive = false
    for _, connection in ipairs(connections) do connection:Disconnect() end
    for _, fn in ipairs(cleanups) do pcall(fn) end
    pcall(function() Main.Destroy() end)
    early_gui:Destroy()
    gui:Destroy()
    if Env.LevianHubHideSeekCleanup == ui.shutdown then Env.LevianHubHideSeekCleanup = nil end
end
Env.LevianHubHideSeekCleanup = ui.shutdown

Main.CreateBind({ Key = Enum.KeyCode.RightShift }, function()
    Main.SetVisible(not getgenv().UIToggled)
end)

bind(gui.AncestryChanged, function(_, parent)
    if not parent then ui.shutdown() end
end)

do
    local frames, frame_time = 0, 0
    local function ping()
        local ok, value = pcall(function() return statsservice.Network.ServerStatsItem['Data Ping']:GetValue() end)
        return ok and math.floor(value + 0.5) or nil
    end
    bind(runservice.Heartbeat, function(dt)
        frames += 1
        frame_time += dt
        if frame_time >= 0.5 then
            local fps = math.floor(frames / frame_time + 0.5)
            local p = ping()
            ui.stats.Text = 'FPS ' .. fps .. ' / ' .. (p and (p .. 'ms') or '--')
            frames, frame_time = 0, 0
        end
    end)
end

local function format_time(seconds)
    seconds = math.floor(seconds)
    return string.format('%dh %02dm', seconds // 3600, (seconds % 3600) // 60)
end

every(0.15, function()
    if settings.fullbright then
        lighting.Brightness = 3
        lighting.ClockTime = 14
        lighting.FogEnd = 100000
        lighting.GlobalShadows = false
        lighting.Ambient = Color3.fromRGB(210, 210, 220)
        lighting.OutdoorAmbient = Color3.fromRGB(210, 210, 220)
    end
    V.sync_players()
    ui.update_rows()
    refresh_early_it()
    V.update_seeker_radius()
    V.update_credit_direction()

    
    local running = gamedata:FindFirstChild('GameRunning')
    local seeking = gamedata:FindFirstChild('ItSeeking')
    local it = getit()
    local phase = (not running or not running.Value) and 'INTERMISSION' or (seeking and seeking.Value and 'SEEKING' or 'HIDING')
    local role = isit(localplayer) and 'IT' or (ingame(localplayer) and 'HIDER' or 'SPECTATOR')
    ui.status.Text = phase .. '  /  ' .. role .. '  /  IT: ' .. (it and it.Name or '?')

    
    local data = localplayer:FindFirstChild('PlayerData')
    local credit = data and data:FindFirstChild('Credits')
    local balance = credit and typeof(credit.Value) == 'number' and credit.Value
    if balance then
        if F.credit_last ~= nil and balance > F.credit_last then F.verified_gains += balance - F.credit_last end
        F.credit_last = balance
    end

    
    local lobby_count, hider_count = 0, 0
    for _, player in ipairs(players:GetPlayers()) do
        if player ~= localplayer and getroot(player) then
            if not ingame(player) and not isit(player) then lobby_count += 1
            elseif ingame(player) and not isit(player) then hider_count += 1 end
        end
    end
    local reason = not isit(localplayer) and 'not It'
        or (not running or not running.Value) and 'no round'
        or (not seeking or not seeking.Value) and 'waiting for seek'
        or lobby_count == 0 and 'no eligible lobby targets'
        or 'server acceptance unknown'
    ui.lobby_debug.Text = string.format('%d lobby targets / %d hiders | %s', lobby_count, hider_count, reason)
    ui.farm_status.Text = 'Credit TPs: ' .. F.credit_attempts .. '  |  Lobby targets: ' .. F.lobby_targets .. '  |  Pull ticks: ' .. F.pull_ticks
    ui.test_stats.Text = 'Coin pull attempts: ' .. F.pull_credit_attempts .. ' | Credits: +' .. F.verified_gains
    ui.ability_status.Text = 'Ability: ' .. A.name .. '  |  Active: ' .. (A.active_known and (A.active and 'YES' or 'NO') or 'UNKNOWN') .. '  |  Attempts: ' .. A.attempts
        .. '\nClient cooldown: ' .. (settings.it_no_cooldown and (A.err and 'clear failed' or ('cleared ' .. A.clears .. ' / intercepted ' .. A.intercepts)) or 'off')
        .. '\n' .. A.last_result
    ui.config_afk.Text = 'Anti-AFK pulses sent: ' .. S.afk_pulses
    ui.home_status.Text = string.format('Round: %s | Role: %s\nIt: %s\nCredits: %s | Session: %s | AFK pulses: %d',
        phase, role, it and it.DisplayName or '?', balance and tostring(balance) or '--', format_time(os.clock() - started_at), S.afk_pulses)

    if S.spectating then
        local _, humanoid = getroot(S.spectating)
        if not humanoid then restore_camera() end
    end
end)

every(0.2, function()
    V.sync_credits()
    V.sync_teleporters()
    V.sync_hazards()
end)
every(0.12, function() if not S.fling_active then F.try_evade() end end)
every(1.6, function()
    if not S.fling_active and settings.pull_credits and F.try_pull_credit() then F.pull_credit_attempts += 1 end
end)
every(0.06, function()
    local running = gamedata:FindFirstChild('GameRunning')
    local seeking = gamedata:FindFirstChild('ItSeeking')
    if not S.fling_active and settings.pull_lobby and isit(localplayer) and running and running.Value and seeking and seeking.Value then
        F.try_pull_lobby()
    else
        F.lobby_target = nil
        F.lobby_started = 0
    end
end)
every(0.7, function()
    if not S.fling_active and settings.auto_credits then
        local part = find_nearest_credit(true)
        if part and F.teleport_credit(part, true) then F.credit_attempts += 1 end
    end
end)
every(2, function()
    local running = gamedata:FindFirstChild('GameRunning')
    local seeking = gamedata:FindFirstChild('ItSeeking')
    if not S.fling_active and settings.auto_seek and isit(localplayer) and running and running.Value and seeking and seeking.Value then
        local target = nearest_hider()
        if target then teleport(target) end
    end
end)

ui.refresh_players()
V.sync_players()
if not storage.loaded then storage.save() end
task.delay(0.6, function() ui_ready = true end)
notify('LevianHub loaded' .. (storage.loaded and ' (settings restored)' or '') .. '. Right Shift hides the menu.')
