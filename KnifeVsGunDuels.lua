-- Levian Hub | Knife VS Gun DUELS (KnifeVsGunDuels.lua)
-- Versi ringkas: Silent Aim, Player, ESP (set default FpsV2) memakai LevianUI. discord.gg/Mc2YpMT2cF
-- Logika diambil dari script "VODKA HUB V4.2" yang dikirim pengguna; yang diganti hanya UI-nya (LevianUI).
-- ESP hanya menampilkan lawan (tim berbeda, duel yang sama), bukan teman satu tim.
-- Teman satu tim dikenali dari penanda bawaan game (TeammateHighlight / TeammateNameTag) dan data GameController.

local UI_URL = "https://raw.githubusercontent.com/PanX77/Levian/refs/heads/main/LevianUI.lua"
local SCRIPT_URL = "https://raw.githubusercontent.com/PanX77/Levian/refs/heads/main/KnifeVsGunDuels.lua"
local DISCORD = "https://discord.gg/Mc2YpMT2cF"
local VERSION = "1.2.1"

local env = getgenv()

-- menjalankan ulang script = instansi lama dimatikan dulu
if type(env.KGD_Cleanup) == "function" then
	pcall(env.KGD_Cleanup)
end

local Library = loadstring(game:HttpGet(UI_URL))()

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local HttpService = game:GetService("HttpService")
local LP = Players.LocalPlayer

----------------------------------------------------------------------
-- Pengaturan
----------------------------------------------------------------------
local HIT_PART = "Head"
local DEFAULT_WALKSPEED = 16
local RENDER_NAME = "LevianKGD_ESP"
local OVERLAY_NAME = "LevianKGD_Overlay"
local HOLDER_NAME = "LevianKGD_ESPContainer"
local ESP_COLORS = {
	Green = Color3.fromRGB(0, 255, 170),
	Red = Color3.fromRGB(255, 65, 85),
	Blue = Color3.fromRGB(50, 170, 255),
	Purple = Color3.fromRGB(185, 75, 255),
	White = Color3.fromRGB(255, 255, 255),
	Yellow = Color3.fromRGB(255, 215, 50),
}
local ESP_COLOR_LIST = { "Green", "Red", "Blue", "Purple", "White", "Yellow" }

local S = {
	SilentAim = true,
	FOV = 145,
	NoClip = false,
	InfJump = false,
	WalkSpeed = DEFAULT_WALKSPEED,
	WalkTouched = false, -- WalkSpeed baru dipakai setelah slider digeser
	Chams = false,
	Box = false,
	HealthBar = false,
	Tracers = false,
	OOF = false,
	Tag = false,
	Weapon = true,
	Color = ESP_COLORS.Green,
}

local alive = true
local conns = {}
local Main = nil
local statusLabel = nil

local function notify(title, desc, t)
	pcall(function()
		Library.CreateNoti({ Title = title, Desc = desc, ShowTime = t or 4 })
	end)
end

local function track(c)
	conns[#conns + 1] = c
	return c
end

local function setStatus(text)
	if statusLabel then
		pcall(function()
			statusLabel.SetText(text)
		end)
	end
end

----------------------------------------------------------------------
-- Silent Aim: hook Gun.Shoot milik game
----------------------------------------------------------------------
local Game = { Ctl = nil, Gun = nil, Orig = nil, Wrapper = nil }

-- Penanda tim bawaan game (dari hasil scan): teman satu tim punya Highlight "TeammateHighlight" dan
-- BillboardGui "TeammateNameTag" di karakternya; musuh tidak punya keduanya.
local function hasTeammateMark(plr)
	local char = plr.Character
	if not char then
		return false
	end
	return char:FindFirstChild("TeammateHighlight", true) ~= nil or char:FindFirstChild("TeammateNameTag", true) ~= nil
end

local function targetCenter()
	if UserInputService.KeyboardEnabled and UserInputService.MouseEnabled then
		return UserInputService:GetMouseLocation()
	end
	local vs = Workspace.CurrentCamera.ViewportSize
	return Vector2.new(vs.X / 2, vs.Y / 2)
end

-- musuh = pemain dengan tim berbeda, hanya saat sedang duel; terdekat ke pusat FOV
local function getTarget()
	local ctl = Game.Ctl
	local cam = Workspace.CurrentCamera
	if not ctl or not cam then
		return nil
	end
	local okT, myTeam = pcall(function()
		return ctl:GetTeamOf(LP.Name)
	end)
	local okD, myDuel = pcall(function()
		return ctl:GetDuelGUID(LP.Name)
	end)
	if not okT or not okD or not myDuel then
		return nil
	end
	local center = targetCenter()
	local best, bestDist = nil, math.huge
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LP then
			local okP, theirTeam = pcall(function()
				return ctl:GetTeamOf(plr.Name)
			end)
			if okP and theirTeam and theirTeam ~= myTeam and not hasTeammateMark(plr) then
				local char = plr.Character
				local part = char and char:FindFirstChild(HIT_PART)
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				if part and part:IsA("BasePart") and hum and hum.Health > 0 then
					local sp, onScreen = cam:WorldToViewportPoint(part.Position)
					if onScreen then
						local d = (Vector2.new(sp.X, sp.Y) - center).Magnitude
						if d <= S.FOV and d < bestDist then
							best, bestDist = part, d
						end
					end
				end
			end
		end
	end
	return best
end

local function tryHook()
	local okC, ctl = pcall(function()
		return require(LP.PlayerScripts.Controllers.GameController)
	end)
	local okG, gun = pcall(function()
		return require(LP.PlayerScripts.Modules.ItemTypes.Gun)
	end)
	if not (okC and okG) then
		return false
	end
	if type(ctl) ~= "table" or type(ctl.GetTeamOf) ~= "function" or type(ctl.GetDuelGUID) ~= "function" then
		return false
	end
	if type(gun) ~= "table" or type(gun.Shoot) ~= "function" then
		return false
	end
	local orig = gun.Shoot
	local function wrapper(self, aimPos, ...)
		if alive and S.SilentAim then
			local ok, part = pcall(getTarget)
			if ok and part then
				aimPos = part.Position
			end
		end
		return orig(self, aimPos, ...)
	end
	local okSet = pcall(function()
		gun.Shoot = wrapper
	end)
	if not okSet or gun.Shoot ~= wrapper then
		return false
	end
	Game.Ctl, Game.Gun, Game.Orig, Game.Wrapper = ctl, gun, orig, wrapper
	return true
end

-- Gun.Shoot hanya dikembalikan kalau masih wrapper kita; kalau sudah dibungkus script lain,
-- wrapper kita tetap meneruskan ke fungsi asli (alive = false)
local function restoreHook()
	local gun = Game.Gun
	if gun and gun.Shoot == Game.Wrapper then
		pcall(function()
			gun.Shoot = Game.Orig
		end)
	end
	Game.Ctl, Game.Gun, Game.Orig, Game.Wrapper = nil, nil, nil, nil
end

local function startHookLoader()
	task.spawn(function()
		for _ = 1, 60 do
			if not alive then
				return
			end
			if tryHook() then
				setStatus("Silent Aim status: ready")
				return
			end
			task.wait(1.5)
		end
		if alive then
			setStatus("Silent Aim status: game modules not found")
			notify("Silent Aim", "Game modules not found, Silent Aim is unavailable.", 6)
		end
	end)
end

----------------------------------------------------------------------
-- Penentu lawan untuk ESP (data dari GameController)
----------------------------------------------------------------------
-- true = lawan di duel yang sama | false = bukan lawan (tidak sedang duel, satu tim, atau duel lain)
-- nil = data game belum ada / error (ESP lalu menampilkan semua pemain, kecuali yang bertanda teman)
local function opponentOf(plr)
	if hasTeammateMark(plr) then
		return false
	end
	local ctl = Game.Ctl
	if not ctl then
		return nil
	end
	local okD, myDuel = pcall(function()
		return ctl:GetDuelGUID(LP.Name)
	end)
	if not okD then
		return nil
	end
	if not myDuel then
		return false
	end
	local okT, myTeam = pcall(function()
		return ctl:GetTeamOf(LP.Name)
	end)
	local okP, theirTeam = pcall(function()
		return ctl:GetTeamOf(plr.Name)
	end)
	if not okT or not okP then
		return nil
	end
	if not theirTeam or theirTeam == myTeam then
		return false
	end
	local okQ, theirDuel = pcall(function()
		return ctl:GetDuelGUID(plr.Name)
	end)
	if okQ and theirDuel ~= nil and theirDuel ~= myDuel then
		return false
	end
	return true
end

local VERDICT_TTL = 0.15
local verdicts = {}
local function isOpponent(plr, now)
	local c = verdicts[plr]
	if c and now - c.t < VERDICT_TTL then
		return c.v
	end
	local v = opponentOf(plr)
	verdicts[plr] = { t = now, v = v }
	return v
end

----------------------------------------------------------------------
-- ESP (set default FpsV2): Player ESP, Box, Health Bar, Tracers, Out-Of-FOV, Name/HP/Weapon tag
----------------------------------------------------------------------
local function newDrawing(kind, props)
	local ok, obj = pcall(function()
		return Drawing.new(kind)
	end)
	if not ok or not obj then
		return nil
	end
	for k, v in pairs(props) do
		pcall(function()
			obj[k] = v
		end)
	end
	return obj
end

-- lingkaran FOV Silent Aim (Drawing, seperti script asli)
local fovCircle = newDrawing("Circle", { Thickness = 2, Color = Color3.fromRGB(0, 255, 255), Filled = false, Visible = false })
local hasDrawing = fovCircle ~= nil

local function safeGuiParent()
	if type(gethui) == "function" then
		local ok, res = pcall(gethui)
		if ok and typeof(res) == "Instance" then
			return res
		end
	end
	local okCore, core = pcall(function()
		local c = game:GetService("CoreGui")
		local _ = c.Name
		return c
	end)
	if okCore and core then
		return core
	end
	local pg = LP:FindFirstChildOfClass("PlayerGui") or LP:WaitForChild("PlayerGui", 5)
	return pg or Workspace
end

local guiParent = safeGuiParent()
-- sisa instansi lama (misalnya script berhenti tanpa cleanup) dibuang dulu
pcall(function()
	for _, c in ipairs(guiParent:GetChildren()) do
		if c.Name == OVERLAY_NAME then
			c:Destroy()
		end
	end
end)
pcall(function()
	local old = Workspace:FindFirstChild(HOLDER_NAME)
	if old then
		old:Destroy()
	end
end)

local overlay = Instance.new("ScreenGui")
overlay.Name = OVERLAY_NAME
overlay.IgnoreGuiInset = true
overlay.ResetOnSpawn = false
overlay.DisplayOrder = 999
overlay.Parent = guiParent

local boxHolder = Instance.new("Folder")
boxHolder.Name = "BoxContainer"
boxHolder.Parent = overlay

local espHolder = Instance.new("Folder")
espHolder.Name = HOLDER_NAME
espHolder.Parent = Workspace

local pool3d, pool2d = {}, {}
local espErrored = false

local function usable(inst)
	return inst ~= nil and inst.Parent ~= nil
end

local function setVisible(inst, v)
	if usable(inst) then
		inst.Visible = v
	end
end

local function hide3D(e)
	if not e then
		return
	end
	if usable(e.Highlight) then
		e.Highlight.Enabled = false
		e.Highlight.Adornee = nil
	end
	if usable(e.Billboard) then
		e.Billboard.Enabled = false
		e.Billboard.Adornee = nil
	end
end

local function hide2D(e)
	setVisible(e.Box, false)
	setVisible(e.HPBg, false)
	setVisible(e.Tracer, false)
	setVisible(e.OOF, false)
end

local function cleanupPlayer(plr)
	local e3 = pool3d[plr]
	if e3 then
		pool3d[plr] = nil
		for _, inst in pairs(e3) do
			pcall(function()
				inst.Adornee = nil
				inst:Destroy()
			end)
		end
	end
	local e2 = pool2d[plr]
	if e2 then
		pool2d[plr] = nil
		for _, inst in pairs(e2) do
			pcall(function()
				inst:Destroy()
			end)
		end
	end
	verdicts[plr] = nil
end

-- hidup = karakter + HumanoidRootPart + Humanoid (health > 0), tanpa ForceField
local function aliveParts(plr)
	local char = plr.Character
	if not char or not char.Parent then
		return nil
	end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp or not hrp.Parent then
		return nil
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or not hum.Parent or hum.Health <= 0 then
		return nil
	end
	if char:FindFirstChildOfClass("ForceField") then
		return nil
	end
	return char, hrp, hum
end

-- Player ESP (Highlight) dan tag nama/HP/senjata (BillboardGui)
local function sync3D(plr, now)
	if plr == LP then
		return
	end
	local char, hrp, hum = aliveParts(plr)
	local head = char and char:FindFirstChild("Head")
	local entry = pool3d[plr]
	if not (char and head and head.Parent and isOpponent(plr, now) ~= false) then
		hide3D(entry)
		return
	end
	if not entry then
		entry = {}
		pool3d[plr] = entry
	end
	local col = S.Color

	if not usable(espHolder) then
		espHolder = Instance.new("Folder")
		espHolder.Name = HOLDER_NAME
		espHolder.Parent = Workspace
	end

	if S.Chams then
		if not usable(entry.Highlight) then
			local hl = Instance.new("Highlight")
			hl.Name = "KGD_HL_" .. plr.Name
			hl.FillTransparency = 0.45
			hl.OutlineTransparency = 0.05
			hl.OutlineColor = Color3.fromRGB(255, 255, 255)
			hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			hl.Parent = espHolder
			entry.Highlight = hl
		end
		if entry.Highlight.Adornee ~= char then
			entry.Highlight.Adornee = char
		end
		entry.Highlight.FillColor = col
		entry.Highlight.Enabled = true
	elseif usable(entry.Highlight) then
		entry.Highlight.Enabled = false
		entry.Highlight.Adornee = nil
	end

	if S.Tag then
		if not usable(entry.Billboard) then
			local bb = Instance.new("BillboardGui")
			bb.Name = "KGD_BB_" .. plr.Name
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
			nameLabel.Text = plr.DisplayName or plr.Name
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

			bb.Parent = espHolder
			entry.Billboard = bb
		end
		local bb = entry.Billboard
		if bb.Adornee ~= head then
			bb.Adornee = head
		end
		bb.Enabled = true

		local myChar = LP.Character
		local myHRP = myChar and myChar:FindFirstChild("HumanoidRootPart")
		local infoLabel = bb:FindFirstChild("InfoLabel")
		if myHRP and myHRP.Parent and infoLabel and infoLabel.Parent then
			local dist = math.floor((myHRP.Position - hrp.Position).Magnitude)
			local hp = math.floor(hum.Health)
			local tool = char:FindFirstChildOfClass("Tool")
			local weaponText = (S.Weapon and tool) and (" [" .. tool.Name .. "]") or ""
			infoLabel.Text = string.format("%d HP  |  %dm%s", hp, math.floor(dist * 0.28), weaponText)
			infoLabel.TextColor3 = col
		end
	elseif usable(entry.Billboard) then
		entry.Billboard.Enabled = false
		entry.Billboard.Adornee = nil
	end
end

local function refresh3D(now)
	now = now or os.clock()
	for _, plr in ipairs(Players:GetPlayers()) do
		pcall(sync3D, plr, now)
	end
end

local function resetAdornees()
	for _, e in pairs(pool3d) do
		if usable(e.Highlight) then
			e.Highlight.Adornee = nil
		end
		if usable(e.Billboard) then
			e.Billboard.Adornee = nil
		end
	end
end

local function getBox(plr)
	local e = pool2d[plr]
	if e and usable(e.Box) then
		return e
	end
	if e then
		-- entri lama sudah rusak (holder dihapus): buang sisanya dan buat ulang
		for _, inst in pairs(e) do
			pcall(function()
				inst:Destroy()
			end)
		end
	end
	if not usable(boxHolder) then
		boxHolder = Instance.new("Folder")
		boxHolder.Name = "BoxContainer"
		boxHolder.Parent = overlay
	end

	local box = Instance.new("Frame")
	box.BackgroundTransparency = 1
	box.Visible = false
	box.Parent = boxHolder

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 1.5
	stroke.Color = S.Color
	stroke.Parent = box

	local hpBg = Instance.new("Frame")
	hpBg.BorderSizePixel = 0
	hpBg.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
	hpBg.Visible = false
	hpBg.Parent = boxHolder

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
	tracer.Parent = boxHolder

	local oof = Instance.new("Frame")
	oof.BorderSizePixel = 0
	oof.AnchorPoint = Vector2.new(0.5, 0.5)
	oof.Size = UDim2.fromOffset(9, 9)
	oof.Visible = false
	oof.Parent = boxHolder
	local oofCorner = Instance.new("UICorner")
	oofCorner.CornerRadius = UDim.new(1, 0)
	oofCorner.Parent = oof

	e = { Box = box, Stroke = stroke, HPBg = hpBg, HPFill = hpFill, Tracer = tracer, OOF = oof }
	pool2d[plr] = e
	return e
end

-- Box ESP, Health Bar, Tracers, Out-Of-FOV
local function update2D(plr, want2D, cam, vp, center, now)
	if not want2D then
		local old = pool2d[plr]
		if old then
			hide2D(old)
		end
		return
	end
	local entry = getBox(plr)
	local char, hrp, hum = aliveParts(plr)
	local head = char and char:FindFirstChild("Head")
	if not (char and head and head.Parent and isOpponent(plr, now) ~= false) then
		hide2D(entry)
		return
	end
	local rootPos, onScreen = cam:WorldToViewportPoint(hrp.Position)
	local topPos = cam:WorldToViewportPoint(head.Position + Vector3.new(0, 0.65, 0))
	local botPos = cam:WorldToViewportPoint(hrp.Position - Vector3.new(0, 3.0, 0))
	local col = S.Color

	if onScreen and rootPos.Z > 0 and topPos.Z > 0 and botPos.Z > 0 then
		setVisible(entry.OOF, false)
		local h = math.clamp(math.abs(botPos.Y - topPos.Y), 10, 2000)
		local w = math.clamp(h * 0.6, 6, 1200)
		local bx = rootPos.X - w / 2
		local by = topPos.Y

		if S.Box and usable(entry.Box) then
			entry.Box.Visible = true
			entry.Box.Position = UDim2.fromOffset(bx, by)
			entry.Box.Size = UDim2.fromOffset(w, h)
			if usable(entry.Stroke) then
				entry.Stroke.Color = col
			end
		else
			setVisible(entry.Box, false)
		end

		if S.HealthBar and usable(entry.HPBg) then
			local maxHp = (hum.MaxHealth > 0 and hum.MaxHealth) or 100
			local pct = math.clamp(hum.Health / maxHp, 0, 1)
			entry.HPBg.Visible = true
			entry.HPBg.Position = UDim2.fromOffset(bx - 5, by)
			entry.HPBg.Size = UDim2.fromOffset(3, h)
			if usable(entry.HPFill) then
				entry.HPFill.Size = UDim2.fromScale(1, pct)
				entry.HPFill.BackgroundColor3 = Color3.fromHSV(pct * 0.33, 1, 1)
			end
		else
			setVisible(entry.HPBg, false)
		end

		if S.Tracers and usable(entry.Tracer) then
			local from = Vector2.new(center.X, vp.Y)
			local to = Vector2.new(rootPos.X, botPos.Y)
			local delta = to - from
			local mid = (from + to) / 2
			entry.Tracer.Visible = true
			entry.Tracer.BackgroundColor3 = col
			entry.Tracer.Position = UDim2.fromOffset(mid.X, mid.Y)
			entry.Tracer.Size = UDim2.fromOffset(delta.Magnitude, 1.3)
			entry.Tracer.Rotation = math.deg(math.atan2(delta.Y, delta.X))
		else
			setVisible(entry.Tracer, false)
		end
	else
		setVisible(entry.Box, false)
		setVisible(entry.HPBg, false)
		setVisible(entry.Tracer, false)
		if S.OOF and usable(entry.OOF) then
			local rel = cam.CFrame:PointToObjectSpace(hrp.Position)
			local screenY = (rel.Z > 0) and rel.Z or -rel.Y
			local angle = math.atan2(screenY, rel.X)
			local pos = center + Vector2.new(math.cos(angle) * 170, math.sin(angle) * 170)
			entry.OOF.Visible = true
			entry.OOF.BackgroundColor3 = col
			entry.OOF.Position = UDim2.fromOffset(pos.X, pos.Y)
		else
			setVisible(entry.OOF, false)
		end
	end
end

local SLOW_TICK = 0.3
local lastSlow = -math.huge

local function renderStep()
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local now = os.clock()
	if fovCircle then
		if S.SilentAim then
			fovCircle.Position = targetCenter()
			fovCircle.Radius = S.FOV
			fovCircle.Visible = true
		else
			fovCircle.Visible = false
		end
	end

	local vp = cam.ViewportSize
	if vp.X > 1 and vp.Y > 1 then
		local want2D = S.Box or S.HealthBar or S.Tracers or S.OOF
		local center = vp / 2
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr ~= LP then
				local ok, err = pcall(update2D, plr, want2D, cam, vp, center, now)
				if not ok then
					pcall(hide2D, pool2d[plr] or {})
					if not espErrored then
						espErrored = true
						warn("[LevianHub KGD] ESP error:", err)
					end
				end
			end
		end
	end

	-- Highlight dan tag diperbarui tiap 0.3 detik (seperti FpsV2)
	if now - lastSlow >= SLOW_TICK then
		lastSlow = now
		if S.Chams or S.Tag then
			refresh3D(now)
		else
			for _, e in pairs(pool3d) do
				hide3D(e)
			end
		end
	end
end

track(Players.PlayerRemoving:Connect(cleanupPlayer))
track(Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(resetAdornees))
track(LP.CharacterAdded:Connect(resetAdornees))
RunService:BindToRenderStep(RENDER_NAME, Enum.RenderPriority.Camera.Value + 1, renderStep)

----------------------------------------------------------------------
-- Player: NoClip, Infinite Jump, Walk Speed
----------------------------------------------------------------------
local noclipTouched = setmetatable({}, { __mode = "k" })
local baseSpeed = setmetatable({}, { __mode = "k" })

local function setNoClip(on)
	S.NoClip = on
	if not on then
		for part in pairs(noclipTouched) do
			noclipTouched[part] = nil
			pcall(function()
				if part.Parent then
					part.CanCollide = true
				end
			end)
		end
	end
end

track(RunService.Stepped:Connect(function()
	if not S.NoClip then
		return
	end
	local char = LP.Character
	if not char then
		return
	end
	for _, part in ipairs(char:GetDescendants()) do
		if part:IsA("BasePart") and part.CanCollide then
			noclipTouched[part] = true
			part.CanCollide = false
		end
	end
end))

track(UserInputService.JumpRequest:Connect(function()
	if not S.InfJump then
		return
	end
	local char = LP.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum:ChangeState(Enum.HumanoidStateType.Jumping)
	end
end))

local function applyWalkSpeed(hum)
	if not S.WalkTouched or not hum then
		return
	end
	if baseSpeed[hum] == nil then
		baseSpeed[hum] = hum.WalkSpeed
	end
	hum.WalkSpeed = S.WalkSpeed
end

local function currentHumanoid()
	local char = LP.Character
	return char and char:FindFirstChildOfClass("Humanoid")
end

track(LP.CharacterAdded:Connect(function(char)
	task.wait(1) -- tunggu Humanoid selesai dimuat
	if not alive or LP.Character ~= char then
		return
	end
	applyWalkSpeed(char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 10))
end))

----------------------------------------------------------------------
-- UI
----------------------------------------------------------------------
Main = Library.CreateMain({ Title = "LevianHub", Desc = " | VS Games" })

local About = Main.CreatePage({ Title = "About Us" })
local aboutSec = About.CreateSection("LevianHub")
aboutSec.CreateButton({ Title = "Copy Discord Link" }, function()
	if type(setclipboard) == "function" then
		setclipboard(DISCORD)
		notify("Levian Hub", "Discord link copied.")
	else
		notify("Levian Hub", "Clipboard is not supported.")
	end
end)

local Combat = Main.CreatePage({ Title = "Combat" })
local sCombat = Combat.CreateSection("Silent Aim")
sCombat.CreateToggle({ Title = "Silent Aim", Desc = "Redirects gun shots to the closest enemy inside the FOV", Default = S.SilentAim }, function(v)
	S.SilentAim = v
end)
sCombat.CreateSlider({ Title = "FOV Radius", Min = 0, Max = 200, Default = S.FOV }, function(v)
	S.FOV = v
end)
statusLabel = sCombat.CreateLabel({ Title = "Silent Aim status: waiting for game modules" })

local Player = Main.CreatePage({ Title = "Player" })
local sPlayer = Player.CreateSection("Movement")
sPlayer.CreateToggle({ Title = "NoClip" }, function(v)
	setNoClip(v)
end)
sPlayer.CreateToggle({ Title = "Infinite Jump" }, function(v)
	S.InfJump = v
end)
sPlayer.CreateSlider({ Title = "Walk Speed", Min = DEFAULT_WALKSPEED, Max = 200, Default = DEFAULT_WALKSPEED }, function(v)
	S.WalkSpeed = v
	if v ~= DEFAULT_WALKSPEED then
		S.WalkTouched = true
	end
	applyWalkSpeed(currentHumanoid())
end)

local Visuals = Main.CreatePage({ Title = "ESP" })
local sEsp = Visuals.CreateSection("Player ESP")
sEsp.CreateToggle({ Title = "Player ESP" }, function(v)
	S.Chams = v
	refresh3D()
end)
sEsp.CreateToggle({ Title = "Box ESP", Desc = "Draws 2D bounding boxes around opponents" }, function(v)
	S.Box = v
end)
sEsp.CreateToggle({ Title = "ESP Health Bar" }, function(v)
	S.HealthBar = v
end)
sEsp.CreateToggle({ Title = "Tracers" }, function(v)
	S.Tracers = v
end)
sEsp.CreateToggle({ Title = "Out-Of-FOV Indicators", Desc = "Markers pointing toward off-screen opponents" }, function(v)
	S.OOF = v
end)
sEsp.CreateToggle({ Title = "ESP Name, HP & Weapon Tag", Desc = "Name, health, distance and weapon" }, function(v)
	S.Tag = v
	refresh3D()
end)
sEsp.CreateToggle({ Title = "Show Equipped Weapon", Default = S.Weapon }, function(v)
	S.Weapon = v
end)
sEsp.CreateDropdown({ Title = "ESP Accent Color", List = ESP_COLOR_LIST, Default = "Green" }, function(v)
	S.Color = ESP_COLORS[v] or S.Color
	refresh3D()
end)

local Settings = Main.CreatePage({ Title = "Settings" })
local sSession = Settings.CreateSection("Script Session")

local SESSION_DIR, SESSION_FILE = "Levian Hub", "Levian Hub/knifevsgunduels_session.json"
local canFS = type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function"
local queueTeleport = queue_on_teleport or (syn and syn.queue_on_teleport) or (fluxus and fluxus.queue_on_teleport)
local session = { AutoExecute = false, AutoMinimize = false }
local autoExecQueued = false
local AUTOEXEC_SOURCE = 'local ok, src = pcall(game.HttpGet, game, "'
	.. SCRIPT_URL
	.. '") local fn = ok and type(src) == "string" and loadstring(src) if fn then fn() else warn("[LevianHub] Auto Execute: failed to load KnifeVsGunDuels.lua") end'

local function saveSession()
	if not canFS then
		return
	end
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

track(LP.OnTeleport:Connect(function(state)
	if autoExecQueued or not session.AutoExecute then
		return
	end
	if state == Enum.TeleportState.Started or state == Enum.TeleportState.InProgress then
		if type(queueTeleport) == "function" then
			autoExecQueued = pcall(queueTeleport, AUTOEXEC_SOURCE)
		end
	end
end))

sSession.CreateToggle({ Title = "Auto Execute", Desc = "Run the script again after teleporting to another server", Default = session.AutoExecute }, function(v)
	session.AutoExecute = v
	saveSession()
	if v and type(queueTeleport) ~= "function" then
		notify("Auto Execute", "This executor does not support queue_on_teleport.")
	end
end)
sSession.CreateToggle({ Title = "Auto Minimize", Desc = "Hide the menu when the script loads", Default = session.AutoMinimize }, function(v)
	session.AutoMinimize = v
	saveSession()
end)

local function cleanup()
	alive = false
	for _, c in ipairs(conns) do
		pcall(function()
			c:Disconnect()
		end)
	end
	pcall(function()
		RunService:UnbindFromRenderStep(RENDER_NAME)
	end)
	restoreHook()
	setNoClip(false)
	local hum = currentHumanoid()
	if hum and baseSpeed[hum] ~= nil then
		pcall(function()
			hum.WalkSpeed = baseSpeed[hum]
		end)
	end
	for plr in pairs(pool3d) do
		cleanupPlayer(plr)
	end
	for plr in pairs(pool2d) do
		cleanupPlayer(plr)
	end
	for _, inst in ipairs({ overlay, espHolder, boxHolder }) do
		pcall(function()
			inst:Destroy()
		end)
	end
	if fovCircle then
		pcall(function()
			fovCircle:Remove()
		end)
		fovCircle = nil
	end
	if Main then
		pcall(function()
			Main.Destroy()
		end)
		Main = nil
	end
end
env.KGD_Cleanup = cleanup

sSession.CreateButton({ Title = "Unload Script" }, function()
	cleanup()
	env.KGD_Cleanup = nil
end)

startHookLoader()
if not hasDrawing then
	notify("Silent Aim", "Drawing is not supported by this executor: the FOV circle is disabled.", 6)
end
print("[Levian Hub] VS Games v" .. VERSION .. " | PlaceId=" .. tostring(game.PlaceId))
notify("Levian Hub", "VS Games v" .. VERSION .. " loaded", 5)

if session.AutoMinimize then
	task.delay(1, function()
		pcall(function()
			if Main then
				Main.SetVisible(false)
			end
		end)
	end)
end
