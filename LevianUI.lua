-- LevianUI - library UI
-- LevianUI - library UI
local Library = {}

local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")

local Theme = {
	Bg = Color3.fromRGB(22, 22, 27),
	Panel = Color3.fromRGB(30, 30, 37),
	Element = Color3.fromRGB(40, 40, 49),
	Accent = Color3.fromRGB(255, 204, 0),
	Text = Color3.fromRGB(235, 235, 235),
	SubText = Color3.fromRGB(172, 178, 194),
	Off = Color3.fromRGB(72, 72, 84),
	OnAccent = Color3.fromRGB(0, 0, 0), -- text on top of the accent colour
}

Library.GuiName = "Levian Hub GUI"
Library.LogoUrl = "https://raw.githubusercontent.com/PanX77/Levian/refs/heads/main/levian_logo.png"

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props or {}) do
		o[k] = v
	end
	if parent then
		o.Parent = parent
	end
	return o
end

local function corner(o, r)
	new("UICorner", { CornerRadius = UDim.new(0, r or 6) }, o)
end

local function tween(o, props, t)
	TweenService:Create(o, TweenInfo.new(t or 0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play()
end

local function args(self, ...)
	local first = ...
	if first == self then
		return select(2, ...)
	end
	return ...
end

local function fire(cb, ...)
	if type(cb) ~= "function" then
		return
	end
	local n, a = select("#", ...), { ... }
	task.spawn(function()
		local ok, err = pcall(cb, table.unpack(a, 1, n))
		if not ok then
			warn("[LevianUI] callback error:", err)
		end
	end)
end

local function norm(spec)
	if type(spec) == "string" then
		return { Title = spec }
	end
	return spec or {}
end

local function label(parent, text, size, color, bold)
	return new("TextLabel", {
		BackgroundTransparency = 1,
		Text = tostring(text or ""),
		TextSize = size or 14,
		Font = bold and Enum.Font.GothamBold or Enum.Font.Gotham,
		TextColor3 = color or Theme.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, parent)
end

local function makeDraggable(handle, target)
	local dragging, dragStart, startPos = false, nil, nil
	handle.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging, dragStart, startPos = true, i.Position, target.Position
			i.Changed:Connect(function()
				if i.UserInputState == Enum.UserInputState.End then
					dragging = false
				end
			end)
		end
	end)
	UserInputService.InputChanged:Connect(function(i)
		if
			dragging
			and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch)
		then
			local d = i.Position - dragStart
			target.Position =
				UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end)
end

local function parentGui(gui)
	local ok = pcall(function()
		gui.Parent = game:GetService("CoreGui")
	end)
	if ok and gui.Parent then
		return
	end
	ok = pcall(function()
		gui.Parent = gethui()
	end)
	if ok and gui.Parent then
		return
	end
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

local function safeObj(t)
	return setmetatable(t, {
		__index = function()
			return function() end
		end,
	})
end

function Library.ApplyLogo(btn)
	local src = Library.LogoUrl
	if type(src) ~= "string" or src == "" or not btn or btn:FindFirstChild("LevianLogo") then
		return false
	end
	local asset = src
	if src:match("^https?://") then
		local okF, data = pcall(function()
			return game:HttpGet(src)
		end)
		if not okF or type(data) ~= "string" or #data < 100 then
			return false
		end
		local okW = pcall(function()
			if makefolder and isfolder and not isfolder("Levian Hub") then
				makefolder("Levian Hub")
			end
			writefile("Levian Hub/logo.png", data)
		end)
		if not okW then
			return false
		end
		local okA, a = pcall(function()
			return (getcustomasset or getsynasset)("Levian Hub/logo.png")
		end)
		if not okA or not a then
			return false
		end
		asset = a
	end
	if not btn.Parent then
		return false
	end
	if btn:FindFirstChild("LevianLogo") then
		return true 
	end
	local img = new("ImageLabel", {
		Name = "LevianLogo",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 1, 0),
		Image = asset,
		ScaleType = Enum.ScaleType.Stretch,
	}, btn)
	corner(img, 20)
	btn.Text = ""
	btn.BackgroundTransparency = 1
	return true
end

local notiHolder
local function ensureNotiHolder()
	if notiHolder and notiHolder.Parent then
		return notiHolder
	end
	local gui = new("ScreenGui", { Name = "LevianUI Noti", ResetOnSpawn = false, DisplayOrder = 999 })
	parentGui(gui)
	notiHolder = new("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -12, 1, -12),
		Size = UDim2.new(0, 270, 1, -24),
	}, gui)
	new("UIListLayout", {
		Padding = UDim.new(0, 6),
		VerticalAlignment = Enum.VerticalAlignment.Bottom,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, notiHolder)
	return notiHolder
end

function Library.CreateNoti(...)
	local spec = norm(args(Library, ...))
	local holder = ensureNotiHolder()
	local f = new("Frame", {
		BackgroundColor3 = Theme.Panel,
		BackgroundTransparency = 1,
		Size = UDim2.new(0, 260, 0, 66),
	}, holder)
	corner(f, 8)
	local bar = new("Frame", { BackgroundColor3 = Theme.Accent, Size = UDim2.new(0, 3, 1, -14), Position = UDim2.new(0, 6, 0, 7), BackgroundTransparency = 1 }, f)
	corner(bar, 2)
	local t = label(f, spec.Title or "Notification", 14, Theme.Text, true)
	t.Position, t.Size, t.TextTransparency = UDim2.new(0, 18, 0, 8), UDim2.new(1, -26, 0, 18), 1
	local d = label(f, spec.Desc or spec.Content or "", 12, Theme.SubText)
	d.Position, d.Size, d.TextTransparency = UDim2.new(0, 18, 0, 28), UDim2.new(1, -26, 0, 34), 1
	d.TextWrapped, d.TextTruncate = true, Enum.TextTruncate.None

	tween(f, { BackgroundTransparency = 0.05 }, 0.25)
	tween(bar, { BackgroundTransparency = 0 }, 0.25)
	tween(t, { TextTransparency = 0 }, 0.25)
	tween(d, { TextTransparency = 0 }, 0.25)

	task.delay(tonumber(spec.ShowTime) or 4, function()
		if not f.Parent then
			return
		end
		tween(f, { BackgroundTransparency = 1 }, 0.3)
		tween(bar, { BackgroundTransparency = 1 }, 0.3)
		tween(t, { TextTransparency = 1 }, 0.3)
		tween(d, { TextTransparency = 1 }, 0.3)
		task.wait(0.35)
		f:Destroy()
	end)
end
Library.CreateNotification = Library.CreateNoti

local function addBind(spec, cb)
	spec = norm(spec)
	local key = spec.Key or spec.Default or Enum.KeyCode.RightControl
	local listening = false
	local obj
	obj = safeObj({
		SetKey = function(...)
			local k = args(obj, ...)
			if k then
				key = k
			end
		end,
		GetKey = function()
			return key
		end,
	})
	UserInputService.InputBegan:Connect(function(i, processed)
		if listening then
			return
		end
		if not processed and i.UserInputType == Enum.UserInputType.Keyboard and i.KeyCode == key then
			fire(cb, key)
		end
	end)
	obj._startListen = function(onDone)
		listening = true
		local c
		c = UserInputService.InputBegan:Connect(function(i)
			if i.UserInputType == Enum.UserInputType.Keyboard then
				key = i.KeyCode
				listening = false
				c:Disconnect()
				if onDone then
					onDone(key)
				end
			end
		end)
	end
	return obj
end

function Library.CreateBind(...)
	return addBind(args(Library, ...))
end

---------------------------------------------------- appearance settings
local SETTINGS_NAME = "LevianUI.json"
local ROOT = "Levian Hub"
local FRAME_DIR = ROOT .. "/Frames"
local SETTINGS_DIR = ROOT .. "/Settings"
local SETTINGS_FILE = SETTINGS_DIR .. "/" .. SETTINGS_NAME

local function makeFolders()
	for _, dir in ipairs({ ROOT, FRAME_DIR, SETTINGS_DIR }) do
		pcall(function()
			if makefolder and not (isfolder and isfolder(dir)) then
				makefolder(dir)
			end
		end)
	end
end

local function listNames(dir)
	local names = {}
	pcall(function()
		for _, path in ipairs(listfiles(dir)) do
			names[#names + 1] = tostring(path):match("[^/\\]+$")
		end
	end)
	return names
end

-- deletes every saved frame / image and this UI's settings; returns false if something could not be deleted
local function clearFiles()
	local ok = true
	local function remove(path)
		local exists = false
		pcall(function()
			exists = isfile(path)
		end)
		if exists and not pcall(function()
			delfile(path)
		end) then
			ok = false
		end
	end
	for _, name in ipairs(listNames(FRAME_DIR)) do
		if name:match("^LevianImg_") then
			remove(FRAME_DIR .. "/" .. name)
		end
	end
	remove(SETTINGS_FILE)
	-- files that older versions left directly in the workspace
	for _, name in ipairs(listNames("")) do
		if name:match("^LevianImg_") then
			remove(name)
		end
	end
	remove(SETTINGS_NAME)
	remove(SETTINGS_DIR .. "/LevianUI_saran6.json") -- from the test version
	remove("LevianUI_saran6.json")
	return ok
end
local BACKGROUNDS = { -- Bg, Panel, Element, Off
	Soft = { { 25, 27, 34 }, { 34, 37, 46 }, { 45, 49, 61 }, { 86, 92, 110 } },
	Dark = { { 22, 22, 27 }, { 30, 30, 37 }, { 40, 40, 49 }, { 72, 72, 84 } },
	Navy = { { 13, 17, 28 }, { 20, 26, 42 }, { 29, 37, 58 }, { 56, 66, 96 } },
	Black = { { 8, 8, 9 }, { 16, 16, 18 }, { 26, 26, 30 }, { 56, 56, 64 } },
}
local ACCENTS = { "#FFCC00", "#00D6FF", "#7AA2F7", "#EB4650", "#3CD278", "#FF69B4" }
local DEFAULTS = { theme = "Soft", accent = "#7AA2F7", bg = "", bgOpacity = 60, shortcut = "Alt", shortcutDisabled = true }
local settings = {}
for k, v in pairs(DEFAULTS) do
	settings[k] = v
end

local function loadSettings()
	pcall(function()
		if not (isfile and readfile) then
			return
		end
		local file = isfile(SETTINGS_FILE) and SETTINGS_FILE or SETTINGS_NAME -- old location
		if not isfile(file) then
			return
		end
		local data = game:GetService("HttpService"):JSONDecode(readfile(file))
		for k, v in pairs(DEFAULTS) do
			if type(data[k]) == type(v) then
				settings[k] = data[k]
			end
		end
	end)
end

local function saveSettings()
	pcall(function()
		if writefile then
			makeFolders()
			writefile(SETTINGS_FILE, game:GetService("HttpService"):JSONEncode(settings))
		end
	end)
end

local function hexRGB(text)
	local r, g, b = tostring(text):match("^%s*#?(%x%x)(%x%x)(%x%x)%s*$")
	if r then
		return tonumber(r, 16), tonumber(g, 16), tonumber(b, 16)
	end
end

-- builds the colour set for the current settings; every colour stays unique so it can be swapped live
local function buildColors()
	local set = BACKGROUNDS[settings.theme] or BACKGROUNDS.Soft
	local c = {}
	for i, key in ipairs({ "Bg", "Panel", "Element", "Off" }) do
		c[key] = Color3.fromRGB(set[i][1], set[i][2], set[i][3])
	end
	local r, g, b = hexRGB(settings.accent)
	if not r then
		r, g, b = 255, 204, 0
	end
	local function clashes(col)
		if col == Theme.Text or col == Theme.SubText or col == Color3.fromRGB(255, 255, 255) then
			return true
		end
		for _, set2 in pairs(BACKGROUNDS) do
			for _, v in ipairs(set2) do
				if col == Color3.fromRGB(v[1], v[2], v[3]) then
					return true
				end
			end
		end
		return false
	end
	local accent = Color3.fromRGB(r, g, b)
	while clashes(accent) or accent == Color3.fromRGB(0, 0, 0) or accent == Color3.fromRGB(255, 255, 254) do
		b = b < 128 and b + 1 or b - 1
		accent = Color3.fromRGB(r, g, b)
	end
	c.Accent = accent
	local light = 0.299 * r + 0.587 * g + 0.114 * b
	c.OnAccent = light > 140 and Color3.fromRGB(0, 0, 0) or Color3.fromRGB(255, 255, 254)
	return c
end

-- PNG / JPG load directly. Roblox cannot decode GIF / WEBP, so those are converted to PNG frames by wsrv.nl
local MAX_FRAMES = 30 -- longer animations are sampled evenly to keep memory low on phones

-- returns the delay (seconds) of every frame in a GIF
local function gifDelays(d)
	local function skipBlocks(p)
		while true do
			local n = d:byte(p)
			if not n or n == 0 then
				return p + 1
			end
			p = p + n + 1
		end
	end
	local function tableSize(flags)
		return flags >= 128 and 3 * 2 ^ (flags % 8 + 1) or 0
	end
	local delays, delay = {}, 0.1
	local p = 14 + tableSize(d:byte(11) or 0)
	while p <= #d do
		local kind = d:byte(p)
		if kind == 0x21 then
			if d:byte(p + 1) == 0xF9 then
				delay = ((d:byte(p + 4) or 0) + 256 * (d:byte(p + 5) or 0)) / 100
			end
			p = skipBlocks(p + 2)
		elseif kind == 0x2C then
			delays[#delays + 1] = delay < 0.02 and 0.1 or delay
			p = skipBlocks(p + 11 + tableSize(d:byte(p + 9) or 0))
			delay = 0.1
		else
			break
		end
	end
	return delays
end

-- returns the delay (seconds) of every frame in an animated WEBP (empty for a still one)
local function webpDelays(d)
	local function le(p, n)
		local v = 0
		for i = n - 1, 0, -1 do
			v = v * 256 + (d:byte(p + i) or 0)
		end
		return v
	end
	local delays, p = {}, 13
	while p + 7 <= #d do
		local name, size = d:sub(p, p + 3), le(p + 4, 4)
		if name == "ANMF" then
			local ms = le(p + 20, 3)
			delays[#delays + 1] = ms < 20 and 0.1 or ms / 1000
		end
		p = p + 8 + size + size % 2
	end
	return delays
end

local function encodeUrl(u)
	return (u:gsub("[^%w%-_%.~]", function(c)
		return string.format("%%%02X", c:byte())
	end))
end

local function download(url)
	local ok, data = pcall(function()
		return game:HttpGet(url)
	end)
	if ok and type(data) == "string" then
		return data
	end
end

local function imageType(data)
	if data:sub(1, 4) == "\137PNG" then
		return "png"
	elseif data:sub(1, 3) == "\255\216\255" then
		return "jpg"
	elseif data:sub(1, 4) == "GIF8" then
		return "gif"
	elseif data:sub(1, 4) == "RIFF" and data:sub(9, 12) == "WEBP" then
		return "webp"
	end
end

-- returns asset, error, frames ({ { image, delay }, ... } only for animations)
local function loadImage(src, progress, cancelled)
	src = tostring(src or ""):gsub("^%s+", ""):gsub("%s+$", "")
	if src:match("^%d+$") then
		return "rbxthumb://type=Asset&id=" .. src .. "&w=420&h=420"
	end
	if src:match("^rbxassetid://%d+$") then
		return src
	end
	if not src:match("^https?://") then
		return nil, "Paste a direct image link or a Roblox image ID"
	end
	local custom = getcustomasset or getsynasset
	if not (custom and writefile) then
		return nil, "This executor cannot load links. Use a Roblox image ID"
	end
	local hash = 0
	for i = 1, #src do
		hash = (hash * 31 + src:byte(i)) % 2147483647
	end
	local base = FRAME_DIR .. "/LevianImg_" .. hash
	makeFolders()
	-- saved copies keep working after a Discord link expires
	for _, ext in ipairs({ "png", "jpg" }) do
		if isfile and isfile(base .. "." .. ext) then
			return custom(base .. "." .. ext)
		end
	end
	if isfile and readfile and isfile(base .. ".anim") then
		local frames, n = {}, 0
		for delay in readfile(base .. ".anim"):gmatch("[%d%.]+") do
			n += 1
			local name = base .. "_" .. n .. ".png"
			if not isfile(name) then
				frames = {}
				break
			end
			frames[n] = { image = custom(name), delay = tonumber(delay) or 0.1 }
		end
		if #frames > 1 then
			return frames[1].image, nil, frames
		end
	end

	local data = download(src)
	if not data then
		return nil, "Download failed, the link may have expired"
	end
	local kind = imageType(data)
	if not kind then
		return nil, "Only direct PNG, JPG, GIF or WEBP links work"
	end
	local function save(name, bytes)
		local ok, asset = pcall(function()
			writefile(name, bytes)
			return custom(name)
		end)
		return ok and asset or nil
	end
	if kind == "png" or kind == "jpg" then
		local asset = save(base .. "." .. kind, data)
		if asset then
			return asset
		end
		return nil, "Could not save the image"
	end

	local delays = kind == "gif" and gifDelays(data) or webpDelays(data)
	local convert = "https://wsrv.nl/?url=" .. encodeUrl(src) .. "&output=png&w=640&we"
	if #delays < 2 then
		local png = download(convert)
		local asset = png and imageType(png) == "png" and save(base .. ".png", png)
		if asset then
			return asset
		end
		return nil, "Could not convert the image"
	end

	-- pick frames evenly; a picked frame also covers the time of the skipped ones
	local count = math.min(#delays, MAX_FRAMES)
	local frames, saved = {}, {}
	for n = 1, count do
		local first = math.floor((n - 1) * #delays / count) + 1
		local last = math.floor(n * #delays / count)
		local delay = 0
		for i = first, last do
			delay += delays[i]
		end
		if progress then
			progress(n, count)
		end
		local png = download(convert .. "&page=" .. (first - 1))
		if cancelled and cancelled() then
			return nil, "Cancelled"
		end
		local asset = png and imageType(png) == "png" and save(base .. "_" .. n .. ".png", png)
		if not asset then
			return nil, "Could not convert frame " .. n .. ", try again"
		end
		frames[n] = { image = asset, delay = delay }
		saved[n] = string.format("%.3f", delay)
	end
	pcall(writefile, base .. ".anim", table.concat(saved, ","))
	return frames[1].image, nil, frames
end

function Library.CreateMain(...)
	local spec = norm(args(Library, ...))

	loadSettings()
	if settings.shortcut ~= "Alt" and not pcall(function()
		return Enum.KeyCode[settings.shortcut]
	end) then
		settings.shortcut = "Alt"
	end
	for k, v in pairs(buildColors()) do
		Theme[k] = v
	end

	pcall(function()
		for _, n in ipairs({ Library.GuiName, "LevianUI Toggle" }) do
			local old = game:GetService("CoreGui"):FindFirstChild(n)
			if old then
				old:Destroy()
			end
		end
	end)

	local gui = new("ScreenGui", { Name = Library.GuiName, ResetOnSpawn = false, DisplayOrder = 998 })
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	parentGui(gui)
	getgenv().UIToggled = true

	local win = new("Frame", {
		BackgroundColor3 = Theme.Bg,
		Size = UDim2.new(0, 520, 0, 340),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		ClipsDescendants = true,
	}, gui)
	-- skala otomatis: jendela 500x320 dikecilkan kalau layar HP tidak cukup
	local scaler = new("UIScale", {}, win)
	corner(win, 16)
	new("UIStroke", { Color = Theme.Accent, Transparency = 0.6, Thickness = 1 }, win)

	local bar = new("Frame", { BackgroundColor3 = Theme.Panel, Size = UDim2.new(1, 0, 0, 36) }, win)
	corner(bar, 16)
	new("Frame", { BackgroundColor3 = Theme.Panel, Size = UDim2.new(1, 0, 0, 10), Position = UDim2.new(0, 0, 1, -10), BorderSizePixel = 0 }, bar)
	local title = label(bar, (spec.Title or "LevianUI") .. (spec.Desc or ""), 15, Theme.Accent, true)
	title.Position, title.Size = UDim2.new(0, 12, 0, 0), UDim2.new(1, -120, 1, 0)

	-- round title bar buttons; icons are drawn with frames so they look the same on every device
	local function barBtn(x, hover)
		local b = new("TextButton", {
			BackgroundColor3 = Theme.Element,
			Text = "",
			Size = UDim2.new(0, 28, 0, 28),
			Position = UDim2.new(1, x, 0.5, -14),
			AutoButtonColor = false,
		}, bar)
		corner(b, 14)
		b.MouseEnter:Connect(function()
			tween(b, { BackgroundColor3 = type(hover) == "string" and Theme[hover] or hover })
		end)
		b.MouseLeave:Connect(function()
			tween(b, { BackgroundColor3 = Theme.Element })
		end)
		return b
	end
	local function stroke(parent, rotation)
		local l = new("Frame", {
			BackgroundColor3 = Theme.Text,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, 0),
			Size = UDim2.new(0, 12, 0, 2),
			Rotation = rotation or 0,
		}, parent)
		corner(l, 1)
		return l
	end
	local minBtn = barBtn(-68, "Off")
	local minLine = stroke(minBtn)
	local restoreIcon = new("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = UDim2.new(0, 10, 0, 10),
		Visible = false,
	}, minBtn)
	corner(restoreIcon, 2)
	new("UIStroke", { Color = Theme.Text, Thickness = 1.5 }, restoreIcon)
	local closeBtn = barBtn(-34, Color3.fromRGB(220, 68, 68))
	stroke(closeBtn, 45)
	stroke(closeBtn, -45)
	local gearBtn = barBtn(-102, "Off")
	for i, x in ipairs({ 8, 3, 6 }) do
		local line = new("Frame", { BackgroundColor3 = Theme.Text, BorderSizePixel = 0, Position = UDim2.new(0, 8, 0, 4 + i * 5), Size = UDim2.new(0, 12, 0, 1) }, gearBtn)
		new("Frame", { BackgroundColor3 = Theme.Text, BorderSizePixel = 0, Position = UDim2.new(0, x, 0, -2), Size = UDim2.new(0, 3, 0, 5) }, line)
	end
	makeDraggable(bar, win)

	local side = new("ScrollingFrame", {
		BackgroundColor3 = Theme.Panel,
		Position = UDim2.new(0, 8, 0, 94),
		Size = UDim2.new(0, 130, 1, -102),
		ScrollBarThickness = 2,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		BorderSizePixel = 0,
	}, win)
	corner(side, 14)
	new("UIListLayout", { Padding = UDim.new(0, 4) }, side)
	new("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }, side)

	local content = new("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 146, 0, 88),
		Size = UDim2.new(1, -154, 1, -108),
	}, win)

	local searchBox = new("TextBox", {
		Name = "LevianSearch",
		BackgroundColor3 = Theme.Panel,
		Position = UDim2.new(0, 146, 0, 44),
		Size = UDim2.new(1, -154, 0, 36),
		PlaceholderText = "Search...",
		PlaceholderColor3 = Theme.SubText,
		Text = "",
		TextColor3 = Theme.Text,
		Font = Enum.Font.Gotham,
		TextSize = 13,
		ClearTextOnFocus = false,
	}, win)
	corner(searchBox, 8)
	new("UIStroke", { Color = Theme.Off, Transparency = 0.3, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, searchBox)
	local results = new("ScrollingFrame", {
		Name = "LevianResults",
		BackgroundTransparency = 1,
		Position = content.Position,
		Size = content.Size,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 3,
		BorderSizePixel = 0,
		Visible = false,
	}, win)
	new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, results)

	local panel = new("ScrollingFrame", {
		Name = "LevianSettings",
		BackgroundTransparency = 1,
		Position = content.Position,
		Size = content.Size,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 3,
		BorderSizePixel = 0,
		Visible = false,
	}, win)
	new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, panel)
	new("UIPadding", { PaddingRight = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }, panel)

	local minimized, settingsOpen = false, false
	local function refreshViews()
		local searching = searchBox.Text ~= ""
		panel.Visible = not minimized and settingsOpen
		content.Visible = not minimized and not settingsOpen and not searching
		results.Visible = not minimized and not settingsOpen and searching
	end

	local grip = new("TextButton", {
		Name = "LevianResize",
		BackgroundTransparency = 1,
		Text = "",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, 0, 1, 0),
		Size = UDim2.new(0, 34, 0, 34),
		ZIndex = 40,
	}, win)
	for _, d in ipairs({ { 6, 6 }, { 11, 6 }, { 16, 6 }, { 6, 11 }, { 11, 11 }, { 6, 16 } }) do
		local dot = new("Frame", {
			BackgroundColor3 = Theme.SubText,
			BorderSizePixel = 0,
			Position = UDim2.new(1, -d[1] - 2, 1, -d[2] - 2),
			Size = UDim2.new(0, 3, 0, 3),
			ZIndex = 40,
		}, grip)
		corner(dot, 2)
	end

	-- profil pemain di kiri bawah (dibungkus pcall supaya tidak pernah menggagalkan menu)
	pcall(function()
		local lp = Players.LocalPlayer
		local card = new("Frame", {
			Name = "LevianProfile",
			BackgroundColor3 = Theme.Panel,
			Position = UDim2.new(0, 8, 0, 44),
			Size = UDim2.new(0, 130, 0, 42),
			Active = true,
		}, win)
		corner(card, 8)
		local avatar = new("ImageLabel", {
			BackgroundColor3 = Theme.Element,
			Position = UDim2.new(0, 5, 0.5, -16),
			Size = UDim2.new(0, 32, 0, 32),
		}, card)
		corner(avatar, 16)
		local nick = label(card, "", 13, Theme.Text, true)
		nick.Position, nick.Size = UDim2.new(0, 43, 0, 5), UDim2.new(1, -47, 0, 17)
		nick.TextTruncate = Enum.TextTruncate.AtEnd
		local ver = label(card, "Free Version", 11, Theme.Accent)
		ver.Position, ver.Size = UDim2.new(0, 43, 0, 22), UDim2.new(1, -47, 0, 14)

		local hidden = spec.HideName == true
		local function render()
			nick.Text = hidden and "Hidden" or lp.DisplayName
			avatar.Image = hidden and "" or ("rbxthumb://type=AvatarHeadShot&id=" .. lp.UserId .. "&w=48&h=48")
		end
		render()
		-- klik / ketuk profil untuk menyembunyikan atau menampilkan nama
		card.InputBegan:Connect(function(i)
			if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
				hidden = not hidden
				render()
			end
		end)
	end)

	-- tombol melayang untuk buka/tutup
	local tgui = new("ScreenGui", { Name = "LevianUI Toggle", ResetOnSpawn = false, DisplayOrder = 999 })
	parentGui(tgui)
	local fab = new("TextButton", {
		BackgroundColor3 = Theme.Accent,
		Text = "X",
		TextColor3 = Theme.OnAccent,
		Font = Enum.Font.GothamBold,
		TextSize = 20,
		Size = UDim2.new(0, 46, 0, 46),
		Position = UDim2.new(0, 10, 0.4, 0),
	}, tgui)
	corner(fab, 23)
	makeDraggable(fab, fab)
	task.spawn(function()
		Library.ApplyLogo(fab)
	end)
	-- lapisan pemudar: tetap Frame biasa, ringan, dan tidak mengubah struktur jendela
	local veil = new("Frame", {
		Name = "LevianVeil",
		BackgroundColor3 = Theme.Bg,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 1, 0),
		ZIndex = 50,
		Visible = false,
	}, win)
	corner(veil, 16)

	local function animate(o, props, t, direction)
		TweenService:Create(o, TweenInfo.new(t, Enum.EasingStyle.Quint, direction), props):Play()
	end

	local baseScale, shown, animId = 1, true, 0
	local fullSize = Vector2.new(520, 340) -- changed by the resize grip
	local function fitScale()
		pcall(function()
			local vp = workspace.CurrentCamera.ViewportSize
			if vp.X > 0 and vp.Y > 0 then
				baseScale = math.clamp(math.min(vp.X * 0.95 / fullSize.X, vp.Y * 0.85 / fullSize.Y), 0.5, 1)
			end
		end)
		scaler.Scale = baseScale
	end
	fitScale()
	pcall(function() -- ikut menyesuaikan saat HP diputar
		local conn
		conn = workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			if not gui.Parent then
				conn:Disconnect()
				return
			end
			fitScale()
		end)
	end)

	local function setVisible(v)
		v = v and true or false
		getgenv().UIToggled = v
		if v == shown and win.Visible == v then
			return
		end
		shown = v
		animId += 1
		local id = animId
		if v then
			if not win.Visible then
				scaler.Scale = baseScale * 0.85
				veil.BackgroundTransparency = 0
			end
			veil.Visible = true
			win.Visible = true
			animate(scaler, { Scale = baseScale }, 0.35, Enum.EasingDirection.Out)
			animate(veil, { BackgroundTransparency = 1 }, 0.35, Enum.EasingDirection.Out)
			task.delay(0.35, function()
				if id == animId then
					veil.Visible = false
				end
			end)
		else
			-- mengecil sampai habis supaya tidak ada kotak yang tertinggal
			veil.Visible = false
			TweenService:Create(scaler, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Scale = 0 }):Play()
			task.delay(0.22, function()
				if id == animId then
					win.Visible = false
					veil.Visible = false
					scaler.Scale = baseScale
				end
			end)
		end
	end
	fab.MouseButton1Click:Connect(function()
		setVisible(not (shown and win.Visible))
	end)
	closeBtn.MouseButton1Click:Connect(function()
		setVisible(false) -- the floating logo stays
	end)

	-- the window is anchored at its centre, so move it by half the change to keep the top-left corner still
	local function resizedPosition(from, dw, dh)
		return UDim2.new(from.X.Scale, from.X.Offset + dw * scaler.Scale / 2, from.Y.Scale, from.Y.Offset + dh * scaler.Scale / 2)
	end

	local function setMinimized(v)
		if v == minimized then
			return
		end
		minimized = v
		minLine.Visible = not v
		restoreIcon.Visible = v
		if not v then
			win.Size = UDim2.new(0, fullSize.X, 0, fullSize.Y)
		else
			win.Size = UDim2.new(0, fullSize.X, 0, 36)
		end
		local diff = fullSize.Y - 36
		win.Position = resizedPosition(win.Position, 0, v and -diff or diff)
		for _, o in ipairs(win:GetChildren()) do
			if o.Name == "LevianSearch" or o.Name == "LevianProfile" or o.Name == "LevianResize" then
				o.Visible = not v
			end
		end
		side.Visible = not v
		refreshViews()
	end
	minBtn.MouseButton1Click:Connect(function()
		setMinimized(not minimized)
	end)

	local resizeInput, resizeStart, resizeFrom, resizePos = nil, nil, nil, nil
	grip.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			resizeInput, resizeStart, resizeFrom, resizePos = i, i.Position, fullSize, win.Position
		end
	end)
	UserInputService.InputChanged:Connect(function(i)
		if not resizeInput or minimized then
			return
		end
		if i ~= resizeInput and i.UserInputType ~= Enum.UserInputType.MouseMovement then
			return
		end
		local d = i.Position - resizeStart
		local s = math.max(scaler.Scale, 0.1)
		local maxW, maxH = 900, 600
		pcall(function()
			local vp = workspace.CurrentCamera.ViewportSize
			if vp.X > 0 and vp.Y > 0 then
				maxW, maxH = math.min(maxW, vp.X * 0.98 / s), math.min(maxH, vp.Y * 0.95 / s)
			end
		end)
		local w = math.floor(math.clamp(resizeFrom.X + d.X / s, 420, math.max(420, maxW)))
		local h = math.floor(math.clamp(resizeFrom.Y + d.Y / s, 260, math.max(260, maxH)))
		fullSize = Vector2.new(w, h)
		win.Size = UDim2.new(0, w, 0, h)
		win.Position = resizedPosition(resizePos, w - resizeFrom.X, h - resizeFrom.Y)
	end)
	UserInputService.InputEnded:Connect(function(i)
		if resizeInput and (i == resizeInput or i.UserInputType == Enum.UserInputType.MouseButton1) then
			resizeInput = nil
		end
	end)

	-- PC only: a key opens or closes the window. By default a tap on Alt (Alt combined with another key, like Alt+Tab,
	-- is ignored). The key can be changed, or the shortcut turned off, in Settings.
	local altDown = false
	local captureKey = nil -- set by the settings panel while it waits for the new shortcut key
	local function isAlt(i)
		return i.KeyCode == Enum.KeyCode.LeftAlt or i.KeyCode == Enum.KeyCode.RightAlt
	end
	local function toggleByShortcut()
		if not settings.shortcutDisabled and gui.Parent and not UserInputService:GetFocusedTextBox() then
			setVisible(not (shown and win.Visible))
		end
	end
	UserInputService.InputBegan:Connect(function(i, processed)
		if i.UserInputType ~= Enum.UserInputType.Keyboard then
			return
		end
		if captureKey then
			altDown = false
			captureKey(i)
			return
		end
		if settings.shortcut == "Alt" then
			altDown = isAlt(i)
		elseif not processed and i.KeyCode.Name == settings.shortcut then
			toggleByShortcut()
		end
	end)
	UserInputService.InputEnded:Connect(function(i)
		if altDown and isAlt(i) then
			altDown = false
			if settings.shortcut == "Alt" then
				toggleByShortcut()
			end
		end
	end)
	pcall(function()
		UserInputService.WindowFocusReleased:Connect(function()
			altDown = false
		end)
	end)

	local Main = {}
	local pages, activePage = {}, nil
	local entries = {} -- every control, for the search box

	local function selectPage(p)
		for _, q in ipairs(pages) do
			q.frame.Visible = (q == p)
			tween(q.btn, { BackgroundColor3 = Theme.Accent, BackgroundTransparency = (q == p) and 0 or 1 }, 0.12)
			q.btn.TextColor3 = (q == p) and Theme.OnAccent or Theme.SubText
		end
		activePage = p
		if settingsOpen then
			settingsOpen = false
			refreshViews()
		end
		if searchBox.Text ~= "" then
			searchBox.Text = ""
		end
	end

	local function openResult(e)
		searchBox.Text = ""
		selectPage(e.page)
		local row = e.row
		if not row then
			return
		end
		task.delay(0.05, function()
			if not row.Parent then
				return
			end
			local f = e.page.frame
			local y = (row.AbsolutePosition.Y - f.AbsolutePosition.Y) / math.max(scaler.Scale, 0.1) + f.CanvasPosition.Y
			f.CanvasPosition = Vector2.new(0, math.max(0, y - 8))
			local mark = new("UIStroke", { Color = Theme.Accent, Thickness = 2 }, row)
			task.delay(1.6, function()
				mark:Destroy()
			end)
		end)
	end

	local function runSearch()
		for _, c in ipairs(results:GetChildren()) do
			if c:IsA("TextButton") or c:IsA("TextLabel") then
				c:Destroy()
			end
		end
		local q = searchBox.Text:lower()
		local searching = q ~= ""
		if searching then
			settingsOpen = false
		end
		refreshViews()
		if not searching then
			return
		end
		local found = 0
		local function add(e, title, where)
			if found >= 40 or not title:lower():find(q, 1, true) then
				return
			end
			found += 1
			local b = new("TextButton", {
				BackgroundColor3 = Theme.Element,
				Size = UDim2.new(1, -6, 0, 40),
				Text = "",
				LayoutOrder = found,
			}, results)
			corner(b, 6)
			local t = label(b, title, 13)
			t.Position, t.Size = UDim2.new(0, 10, 0, 4), UDim2.new(1, -20, 0, 18)
			local w = label(b, where, 11, Theme.SubText)
			w.Position, w.Size = UDim2.new(0, 10, 0, 22), UDim2.new(1, -20, 0, 14)
			b.MouseButton1Click:Connect(function()
				openResult(e)
			end)
		end
		for _, p in ipairs(pages) do
			add({ page = p }, p.name, "Tab")
		end
		for _, e in ipairs(entries) do
			if e.row.Parent then
				add(e, tostring(e.title()), e.section ~= "" and (e.page.name .. " > " .. e.section) or e.page.name)
			end
		end
		if found == 0 then
			local none = label(results, "No results", 13, Theme.SubText)
			none.Size = UDim2.new(1, -6, 0, 30)
		end
	end
	searchBox:GetPropertyChangedSignal("Text"):Connect(runSearch)

	---------------------------------------------------- settings panel
	local fixed = {} -- objects that keep their own colour (colour swatches)
	local glass = {} -- surfaces made see-through while a background image is shown
	local bgImage = new("ImageLabel", {
		Name = "LevianBackground",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 1, 0),
		ScaleType = Enum.ScaleType.Crop,
		ZIndex = 0,
		Visible = false,
	}, win)
	corner(bgImage, 16)

	-- animation: one label per frame, only the current one is visible (swapping one label would flicker)
	local layers, current, animId, loadId = {}, nil, 0, 0
	local function applyOpacity()
		local t = 1 - settings.bgOpacity / 100
		bgImage.ImageTransparency = current and 1 or t
		if current then
			current.ImageTransparency = t
		end
	end
	local function showImage(asset, frames)
		animId += 1
		local id = animId
		for _, l in ipairs(layers) do
			l:Destroy()
		end
		layers, current = {}, nil
		bgImage.Image = asset
		if not frames then
			applyOpacity()
			return
		end
		for n, f in ipairs(frames) do
			local l = new("ImageLabel", {
				Name = "LevianFrame",
				BackgroundTransparency = 1,
				Size = UDim2.new(1, 0, 1, 0),
				ScaleType = Enum.ScaleType.Crop,
				Image = f.image,
				ImageTransparency = n == 1 and 0 or 0.999,
			}, bgImage)
			corner(l, 16)
			layers[n] = l
		end
		current = layers[1]
		applyOpacity()
		local n = 1
		local function step()
			if id ~= animId or not gui.Parent then
				return
			end
			current.ImageTransparency = 0.999 -- nearly invisible, so the texture stays loaded
			n = n % #frames + 1
			current = layers[n]
			applyOpacity()
			task.delay(frames[n].delay, step)
		end
		task.delay(frames[1].delay, step)
	end

	local function glassify(o)
		if o == bar or o.Parent == bar or o == veil or o == bgImage or fixed[o] then
			return
		end
		if not (o:IsA("Frame") or o:IsA("ScrollingFrame") or o:IsA("TextButton") or o:IsA("TextBox")) then
			return
		end
		if bgImage.Visible then
			local col = o.BackgroundColor3
			if o.BackgroundTransparency == 0 and (col == Theme.Panel or col == Theme.Element) then
				glass[o] = true
				o.BackgroundTransparency = 0.35
			end
		elseif glass[o] then
			glass[o] = nil
			o.BackgroundTransparency = 0
		end
	end
	local function refreshGlass()
		for _, o in ipairs(win:GetDescendants()) do
			glassify(o)
		end
	end
	win.DescendantAdded:Connect(function(o)
		task.defer(function()
			if bgImage.Visible and o.Parent then
				glassify(o)
			end
		end)
	end)

	local function recolor()
		local nextColors = buildColors()
		local swaps = {}
		for key, col in pairs(nextColors) do
			swaps[#swaps + 1] = { Theme[key], col }
		end
		local function swap(o, prop)
			local current = o[prop]
			for _, pair in ipairs(swaps) do
				if current == pair[1] then
					o[prop] = pair[2]
					return
				end
			end
		end
		local roots = { gui, tgui }
		if notiHolder then
			roots[#roots + 1] = notiHolder
		end
		for _, root in ipairs(roots) do
			for _, o in ipairs(root:GetDescendants()) do
				if o:IsA("UIStroke") then
					swap(o, "Color")
				elseif not fixed[o] and (o:IsA("Frame") or o:IsA("ScrollingFrame") or o:IsA("TextButton") or o:IsA("TextBox") or o:IsA("TextLabel") or o:IsA("ImageLabel")) then
					swap(o, "BackgroundColor3")
					if o:IsA("TextButton") or o:IsA("TextBox") or o:IsA("TextLabel") then
						swap(o, "TextColor3")
					end
					if o:IsA("TextBox") then
						swap(o, "PlaceholderColor3")
					end
				end
			end
		end
		win.BackgroundColor3 = nextColors.Bg
		for key, col in pairs(nextColors) do
			Theme[key] = col
		end
	end

	local function say(msg)
		Library.CreateNoti({ Title = "Settings", Desc = msg, ShowTime = 4 })
	end

	local function setBackground(src)
		loadId += 1
		local id = loadId
		task.spawn(function()
			if src == "" then
				settings.bg = ""
				showImage("")
				bgImage.Visible = false
				refreshGlass()
				saveSettings()
				return
			end
			local asset, err, frames = loadImage(src, function(n, count)
				if n == 1 then
					say("Converting animation (" .. count .. " frames), please wait")
				end
			end, function()
				return id ~= loadId
			end)
			if id ~= loadId then
				return -- a newer choice was made while this one was loading
			end
			if not asset then
				say(err)
				return
			end
			settings.bg = src
			showImage(asset, frames)
			bgImage.Visible = true
			refreshGlass()
			saveSettings()
		end)
	end

	local order = 0
	local function group(title, h)
		order += 1
		local box = new("Frame", { BackgroundColor3 = Theme.Element, Size = UDim2.new(1, 0, 0, h), LayoutOrder = order }, panel)
		corner(box, 8)
		local t = label(box, title, 13, Theme.Accent, true)
		t.Position, t.Size = UDim2.new(0, 10, 0, 6), UDim2.new(1, -20, 0, 18)
		return box
	end
	local function button(parent, text, position, size, click)
		local b = new("TextButton", {
			BackgroundColor3 = Theme.Panel,
			Position = position,
			Size = size,
			Text = text,
			TextColor3 = Theme.Text,
			Font = Enum.Font.GothamMedium,
			TextSize = 12,
		}, parent)
		corner(b, 6)
		b.MouseButton1Click:Connect(click)
		return b
	end
	local function input(parent, name, placeholder, text, position, size)
		local tb = new("TextBox", {
			Name = name,
			BackgroundColor3 = Theme.Panel,
			Position = position,
			Size = size,
			PlaceholderText = placeholder,
			PlaceholderColor3 = Theme.SubText,
			Text = text,
			TextColor3 = Theme.Text,
			Font = Enum.Font.Gotham,
			TextSize = 12,
			TextTruncate = Enum.TextTruncate.AtEnd,
			ClearTextOnFocus = false,
		}, parent)
		corner(tb, 6)
		return tb
	end

	local colorBox = group("Accent color", 104)
	local hexInput
	local function setAccent(hex)
		if not hexRGB(hex) then
			say("Use a hex colour such as #FF8800")
			return
		end
		settings.accent = hex
		hexInput.Text = hex
		recolor()
		saveSettings()
	end
	for i, hex in ipairs(ACCENTS) do
		local r, g, b = hexRGB(hex)
		local sw = new("TextButton", {
			Name = "Swatch" .. i,
			BackgroundColor3 = Color3.fromRGB(r, g, b),
			Position = UDim2.new(0, 10 + (i - 1) * 38, 0, 30),
			Size = UDim2.new(0, 30, 0, 30),
			Text = "",
		}, colorBox)
		corner(sw, 15)
		fixed[sw] = true
		sw.MouseButton1Click:Connect(function()
			setAccent(hex)
		end)
	end
	hexInput = input(colorBox, "Hex", "#RRGGBB", settings.accent, UDim2.new(0, 10, 0, 68), UDim2.new(1, -20, 0, 30))
	hexInput.FocusLost:Connect(function()
		setAccent(hexInput.Text)
	end)

	local themeBox = group("Theme", 70)
	for i, name in ipairs({ "Soft", "Dark", "Navy", "Black" }) do
		button(themeBox, name, UDim2.new((i - 1) / 4, i == 1 and 10 or 4, 0, 30), UDim2.new(1 / 4, -10, 0, 32), function()
			settings.theme = name
			recolor()
			saveSettings()
		end)
	end

	-- shortcut: tap the key button, then press the new key (Esc cancels); the Disable switch turns the shortcut off
	local keyBox = group("Open / close shortcut (PC)", 80)
	keyBox.Visible = UserInputService.KeyboardEnabled ~= false -- no keyboard (phone): nothing to set
	local onKeyTap
	local keyBtn = button(keyBox, "", UDim2.new(0, 10, 0, 34), UDim2.new(1, -126, 0, 36), function()
		onKeyTap()
	end)
	keyBtn.TextColor3 = Theme.Accent
	keyBtn.TextTruncate = Enum.TextTruncate.AtEnd
	local offLabel = label(keyBox, "Disable", 12, Theme.SubText)
	offLabel.Position, offLabel.Size, offLabel.TextXAlignment = UDim2.new(1, -112, 0, 34), UDim2.new(0, 48, 0, 36), Enum.TextXAlignment.Right
	local offTrack = new("Frame", {
		Name = "ShortcutOff",
		BackgroundColor3 = Theme.Off,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0, 52),
		Size = UDim2.new(0, 46, 0, 24),
	}, keyBox)
	corner(offTrack, 12)
	local offKnob = new("Frame", {
		BackgroundColor3 = Color3.new(1, 1, 1),
		Size = UDim2.new(0, 20, 0, 20),
		Position = UDim2.new(0, 2, 0.5, -10),
	}, offTrack)
	corner(offKnob, 10)
	local offHit = new("TextButton", { BackgroundTransparency = 1, Text = "", Size = UDim2.new(1, 0, 1, 0) }, offTrack)
	local listenId = 0
	local function showShortcut()
		keyBtn.Text = captureKey and "Press a key..." or ("Key: " .. settings.shortcut)
		tween(offTrack, { BackgroundColor3 = settings.shortcutDisabled and Theme.Accent or Theme.Off })
		tween(offKnob, { Position = settings.shortcutDisabled and UDim2.new(0, 24, 0.5, -10) or UDim2.new(0, 2, 0.5, -10) })
	end
	local function stopListening()
		captureKey = nil
		listenId += 1
		showShortcut()
	end
	onKeyTap = function()
		if captureKey then
			stopListening() -- tapped again: cancel
			return
		end
		listenId += 1
		local id = listenId
		captureKey = function(i)
			if i.KeyCode == Enum.KeyCode.Escape then
				stopListening()
				return
			end
			if i.KeyCode == Enum.KeyCode.Unknown then
				return
			end
			settings.shortcut = isAlt(i) and "Alt" or i.KeyCode.Name
			saveSettings()
			stopListening()
			say("Shortcut: " .. settings.shortcut)
		end
		showShortcut()
		task.delay(10, function()
			if captureKey and id == listenId then
				stopListening() -- nothing pressed
			end
		end)
	end
	offHit.MouseButton1Click:Connect(function()
		settings.shortcutDisabled = not settings.shortcutDisabled
		saveSettings()
		showShortcut()
		say(settings.shortcutDisabled and "Shortcut disabled" or ("Shortcut on: " .. settings.shortcut))
	end)
	showShortcut()

	local bgBox = group("Background (PNG, JPG, GIF, WEBP link)", 106)
	local bgInput = input(bgBox, "BgLink", "Paste Discord or image link", settings.bg, UDim2.new(0, 10, 0, 30), UDim2.new(1, -20, 0, 32))
	button(bgBox, "Apply", UDim2.new(0, 10, 0, 68), UDim2.new(0, 60, 0, 32), function()
		setBackground(bgInput.Text)
	end)
	button(bgBox, "Remove", UDim2.new(0, 76, 0, 68), UDim2.new(0, 66, 0, 32), function()
		bgInput.Text = ""
		setBackground("")
	end)
	local opacity = label(bgBox, "", 12, Theme.Text)
	opacity.Position, opacity.Size, opacity.TextXAlignment = UDim2.new(1, -104, 0, 68), UDim2.new(0, 62, 0, 32), Enum.TextXAlignment.Center
	local function changeOpacity(d)
		settings.bgOpacity = math.clamp(settings.bgOpacity + d, 10, 100)
		opacity.Text = settings.bgOpacity .. "%"
		applyOpacity()
		saveSettings()
	end
	button(bgBox, "-", UDim2.new(1, -138, 0, 68), UDim2.new(0, 32, 0, 32), function()
		changeOpacity(-10)
	end)
	button(bgBox, "+", UDim2.new(1, -42, 0, 68), UDim2.new(0, 32, 0, 32), function()
		changeOpacity(10)
	end)
	opacity.Text = settings.bgOpacity .. "%"

	order += 1
	local RESET_TEXT = "Reset all (deletes saved frames)"
	local reset, armed, armId = nil, false, 0
	local function disarm()
		armed = false
		armId += 1
		reset.Text = RESET_TEXT
		reset.BackgroundColor3 = Theme.Element
		reset.TextColor3 = Theme.Text
	end
	reset = button(panel, RESET_TEXT, UDim2.new(), UDim2.new(1, 0, 0, 38), function()
		if not armed then
			armed = true
			armId += 1
			local id = armId
			reset.Text = "Confirm? Tap again to delete"
			reset.BackgroundColor3 = Color3.fromRGB(220, 68, 68)
			reset.TextColor3 = Color3.fromRGB(255, 255, 255)
			task.delay(4, function()
				if armed and id == armId then
					disarm()
				end
			end)
			return
		end
		disarm()
		for k, v in pairs(DEFAULTS) do
			settings[k] = v
		end
		hexInput.Text, bgInput.Text = settings.accent, ""
		opacity.Text = settings.bgOpacity .. "%"
		stopListening()
		recolor()
		setBackground("") -- also cancels a download that is still running
		if clearFiles() then
			say("Settings and saved frames deleted")
		else
			say("Settings reset, but some files could not be deleted")
		end
	end)
	reset.LayoutOrder = order
	reset.BackgroundColor3 = Theme.Element

	gearBtn.MouseButton1Click:Connect(function()
		if minimized then
			return
		end
		settingsOpen = not settingsOpen
		if settingsOpen then
			searchBox.Text = ""
		end
		refreshViews()
	end)

	if settings.bg ~= "" then
		setBackground(settings.bg)
	end

	function Main.CreatePage(...)
		local ps = norm(args(Main, ...))
		local name = ps.Page_Title or ps.Page_Name or ps.Title or ps.Name or ("Page " .. (#pages + 1))

		local btn = new("TextButton", {
			BackgroundColor3 = Theme.Element,
			Size = UDim2.new(1, 0, 0, 38),
			Text = tostring(name),
			TextColor3 = Theme.Text,
			Font = Enum.Font.GothamMedium,
			TextSize = 14,
			TextTruncate = Enum.TextTruncate.AtEnd,
			LayoutOrder = #pages + 1,
		}, side)
		corner(btn, 10)
		btn.BackgroundTransparency = 1

		local frame = new("ScrollingFrame", {
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 1, 0),
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollBarThickness = 3,
			BorderSizePixel = 0,
			Visible = false,
		}, content)
		new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, frame)
		new("UIPadding", { PaddingRight = UDim.new(0, 6), PaddingBottom = UDim.new(0, 8) }, frame)

		local Page = { frame = frame, btn = btn, name = tostring(name) }
		pages[#pages + 1] = Page
		btn.MouseButton1Click:Connect(function()
			selectPage(Page)
		end)
		if not activePage then
			selectPage(Page)
		end

		local sectionCount = 0

		function Page.CreateSection(...)
			local ss = norm(args(Page, ...))
			sectionCount += 1
			local box = new("Frame", {
				BackgroundColor3 = Theme.Panel,
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				LayoutOrder = sectionCount,
			}, frame)
			corner(box, 12)
			new("UIStroke", { Color = Theme.Off, Transparency = 0.55, Thickness = 1 }, box)
			new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, box)
			new("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, box)

			local head = label(box, ss.Title or ss.Name or "Section", 14, Theme.Accent, true)
			head.Size, head.LayoutOrder = UDim2.new(1, 0, 0, 20), 0

			local order = 0
			local Section = {}

			local function register(row, title)
				entries[#entries + 1] = { page = Page, section = tostring(ss.Title or ss.Name or ""), row = row, title = title }
			end

			local function element(h)
				order += 1
				local r = new("Frame", {
					BackgroundColor3 = Theme.Element,
					Size = UDim2.new(1, 0, 0, h),
					LayoutOrder = order,
				}, box)
				corner(r, 10)
				return r
			end

			function Section.CreateToggle(...)
				local sp, cb = args(Section, ...)
				sp = norm(sp)
				local hasDesc = sp.Desc ~= nil and sp.Desc ~= ""
				local row = element(hasDesc and 52 or 44)
				register(row, function()
					return sp.Title or "Toggle"
				end)
				local t = label(row, sp.Title or "Toggle", 14)
				t.Position, t.Size = UDim2.new(0, 10, 0, hasDesc and 6 or 0), UDim2.new(1, -72, 0, hasDesc and 22 or 44)
				if hasDesc then
					local d = label(row, sp.Desc, 11, Theme.SubText)
					d.Position, d.Size = UDim2.new(0, 10, 0, 29), UDim2.new(1, -72, 0, 16)
				end
				local track = new("Frame", {
					BackgroundColor3 = Theme.Off,
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -10, 0.5, 0),
					Size = UDim2.new(0, 46, 0, 24),
				}, row)
				corner(track, 12)
				local knob = new("Frame", {
					BackgroundColor3 = Color3.new(1, 1, 1),
					Size = UDim2.new(0, 20, 0, 20),
					Position = UDim2.new(0, 2, 0.5, -10),
				}, track)
				corner(knob, 10)
				local hit = new("TextButton", { BackgroundTransparency = 1, Text = "", Size = UDim2.new(1, 0, 1, 0) }, row)

				local value = false
				local obj
				local function render(v)
					tween(track, { BackgroundColor3 = v and Theme.Accent or Theme.Off })
					tween(knob, { Position = v and UDim2.new(0, 24, 0.5, -10) or UDim2.new(0, 2, 0.5, -10) })
				end
				obj = safeObj({
					SetValue = function(...)
						local v = args(obj, ...)
						v = v and true or false
						if v == value then
							return
						end
						value = v
						render(v)
						fire(cb, v)
					end,
					GetValue = function()
						return value
					end,
				})
				obj.Set, obj.Toggle = obj.SetValue, function()
					obj.SetValue(not value)
				end
				hit.MouseButton1Click:Connect(function()
					obj.SetValue(not value)
				end)
				if sp.Default == true then
					value = true
					render(true)
					fire(cb, true)
				end
				return obj
			end

			function Section.CreateButton(...)
				local sp, cb = args(Section, ...)
				sp = norm(sp)
				local row = element(42)
				local b = new("TextButton", {
					BackgroundTransparency = 1,
					Size = UDim2.new(1, 0, 1, 0),
					Text = tostring(sp.Title or "Button"),
					TextColor3 = Theme.Text,
					Font = Enum.Font.GothamMedium,
					TextSize = 14,
				}, row)
				register(row, function()
					return b.Text
				end)
				b.MouseButton1Click:Connect(function()
					tween(row, { BackgroundColor3 = Theme.Accent }, 0.08)
					b.TextColor3 = Theme.OnAccent
					task.delay(0.12, function()
						tween(row, { BackgroundColor3 = Theme.Element }, 0.15)
						b.TextColor3 = Theme.Text
					end)
					fire(cb)
				end)
				local obj
				obj = safeObj({
					SetTitle = function(...)
						b.Text = tostring((args(obj, ...)))
					end,
				})
				return obj
			end

			function Section.CreateLabel(...)
				local sp = norm((args(Section, ...)))
				local row = element(32)
				local l = label(row, sp.Title or sp.Text or "", 13, Theme.SubText)
				l.Position, l.Size = UDim2.new(0, 10, 0, 0), UDim2.new(1, -20, 1, 0)
				register(row, function()
					return l.Text
				end)
				local obj
				local function set(...)
					local v = args(obj, ...)
					if type(v) == "table" then
						v = v.Title or v.Text or ""
					end
					l.Text = tostring(v or "")
				end
				obj = safeObj({
					GetText = function()
						return l.Text
					end,
				})
				obj.SetText, obj.Set, obj.SetTitle, obj.SetValue, obj.SetDesc = set, set, set, set, set
				return obj
			end

			function Section.CreateSlider(...)
				local sp, cb = args(Section, ...)
				sp = norm(sp)
				local min, max = tonumber(sp.Min) or 0, tonumber(sp.Max) or 100
				if max <= min then
					max = min + 1
				end
				local row = element(58)
				register(row, function()
					return sp.Title or "Slider"
				end)
				local t = label(row, sp.Title or "Slider", 14)
				t.Position, t.Size = UDim2.new(0, 10, 0, 4), UDim2.new(1, -90, 0, 20)
				local vl = label(row, "", 13, Theme.Accent, true)
				vl.Position, vl.Size, vl.TextXAlignment = UDim2.new(1, -80, 0, 4), UDim2.new(0, 70, 0, 20), Enum.TextXAlignment.Right
				local rail = new("Frame", { BackgroundColor3 = Theme.Off, Position = UDim2.new(0, 10, 0, 36), Size = UDim2.new(1, -20, 0, 8) }, row)
				corner(rail, 3)
				local fill = new("Frame", { BackgroundColor3 = Theme.Accent, Size = UDim2.new(0, 0, 1, 0) }, rail)
				corner(fill, 3)

				local value = min
				local obj
				local function clampRound(v)
					v = math.clamp(tonumber(v) or min, min, max)
					if sp.Precise then
						return math.floor(v * 100 + 0.5) / 100
					end
					return math.floor(v + 0.5)
				end
				local function render()
					fill.Size = UDim2.new((value - min) / (max - min), 0, 1, 0)
					vl.Text = tostring(value)
				end
				local function set(v, silent)
					v = clampRound(v)
					if v == value and silent == nil then
						return
					end
					value = v
					render()
					if not silent then
						fire(cb, value)
					end
				end
				obj = safeObj({
					SetValue = function(...)
						set((args(obj, ...)))
					end,
					GetValue = function()
						return value
					end,
				})
				obj.Set = obj.SetValue

				local dragging = false
				local function fromX(x)
					local a = (x - rail.AbsolutePosition.X) / math.max(rail.AbsoluteSize.X, 1)
					set(min + math.clamp(a, 0, 1) * (max - min))
				end
				-- taller invisible touch area around the thin rail
				local hit = new("Frame", { BackgroundTransparency = 1, Active = true, Position = UDim2.new(0, 4, 0, 24), Size = UDim2.new(1, -8, 0, 30), ZIndex = 2 }, row)
				hit.InputBegan:Connect(function(i)
					if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
						dragging = true
						frame.ScrollingEnabled = false -- do not scroll the page while sliding
						fromX(i.Position.X)
					end
				end)
				UserInputService.InputEnded:Connect(function(i)
					if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
						dragging = false
						frame.ScrollingEnabled = true
					end
				end)
				UserInputService.InputChanged:Connect(function(i)
					if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
						fromX(i.Position.X)
					end
				end)

				value = clampRound(sp.Default or min)
				render()
				if sp.Default ~= nil then
					fire(cb, value)
				end
				return obj
			end

			function Section.CreateDropdown(...)
				local sp, cb = args(Section, ...)
				sp = norm(sp)
				local list = {}
				for _, v in ipairs(sp.List or sp.Options or {}) do
					list[#list + 1] = v
				end
				local multi = sp.Multi == true
				local selected = multi and {} or nil
				local single = nil
				local open = false

				order += 1
				local wrap = new("Frame", {
					BackgroundColor3 = Theme.Element,
					Size = UDim2.new(1, 0, 0, 44),
					AutomaticSize = Enum.AutomaticSize.Y,
					LayoutOrder = order,
				}, box)
				corner(wrap, 6)
				register(wrap, function()
					return sp.Title or "Dropdown"
				end)
				new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, wrap)

				local head = new("TextButton", {
					BackgroundTransparency = 1,
					Size = UDim2.new(1, 0, 0, 44),
					Text = "",
					LayoutOrder = 1,
				}, wrap)
				local t = label(head, sp.Title or "Dropdown", 14)
				t.Position, t.Size = UDim2.new(0, 10, 0, 0), UDim2.new(0.5, -10, 1, 0)
				local vl = label(head, "-", 13, Theme.Accent)
				vl.Position, vl.Size, vl.TextXAlignment = UDim2.new(0.5, 0, 0, 0), UDim2.new(0.5, -28, 1, 0), Enum.TextXAlignment.Right
				local arrow = label(head, "v", 12, Theme.SubText, true)
				arrow.Position, arrow.Size, arrow.TextXAlignment = UDim2.new(1, -22, 0, 0), UDim2.new(0, 16, 1, 0), Enum.TextXAlignment.Center

				local panel = new("Frame", {
					BackgroundTransparency = 1,
					Size = UDim2.new(1, 0, 0, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					Visible = false,
					LayoutOrder = 2,
				}, wrap)
				new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, panel)
				new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }, panel)

				local search
				if sp.Search then
					search = new("TextBox", {
						BackgroundColor3 = Theme.Panel,
						Size = UDim2.new(1, 0, 0, 32),
						PlaceholderText = "Search...",
						Text = "",
						TextColor3 = Theme.Text,
						PlaceholderColor3 = Theme.SubText,
						Font = Enum.Font.Gotham,
						TextSize = 13,
						ClearTextOnFocus = false,
						LayoutOrder = 1,
					}, panel)
					corner(search, 5)
				end
				local items = new("ScrollingFrame", {
					BackgroundTransparency = 1,
					Size = UDim2.new(1, 0, 0, 148),
					CanvasSize = UDim2.new(),
					AutomaticCanvasSize = Enum.AutomaticSize.Y,
					ScrollBarThickness = 3,
					BorderSizePixel = 0,
					LayoutOrder = 2,
				}, panel)
				new("UIListLayout", { Padding = UDim.new(0, 3) }, items)

				local obj
				local function summary()
					if multi then
						local n = {}
						for k, v in pairs(selected) do
							if v then
								n[#n + 1] = tostring(k)
							end
						end
						table.sort(n)
						return #n > 0 and table.concat(n, ", ") or "-"
					end
					return single ~= nil and tostring(single) or "-"
				end

				local function rebuild()
					for _, c in ipairs(items:GetChildren()) do
						if c:IsA("TextButton") then
							c:Destroy()
						end
					end
					local q = search and search.Text:lower() or ""
					for _, v in ipairs(list) do
						local s = tostring(v)
						if q == "" or s:lower():find(q, 1, true) then
							local on = multi and selected[s] or (not multi and single == v)
							local b = new("TextButton", {
								BackgroundColor3 = on and Theme.Accent or Theme.Panel,
								Size = UDim2.new(1, -4, 0, 34),
								Text = s,
								TextColor3 = on and Theme.OnAccent or Theme.Text,
								Font = Enum.Font.Gotham,
								TextSize = 13,
							}, items)
							corner(b, 5)
							b.MouseButton1Click:Connect(function()
								if multi then
									selected[s] = not selected[s] or nil
									vl.Text = summary()
									fire(cb, selected)
									rebuild()
								else
									single = v
									vl.Text = summary()
									fire(cb, v)
									open = false
									panel.Visible = false
									arrow.Text = "v"
									rebuild()
								end
							end)
						end
					end
				end
				if search then
					search:GetPropertyChangedSignal("Text"):Connect(rebuild)
				end
				head.MouseButton1Click:Connect(function()
					open = not open
					panel.Visible = open
					arrow.Text = open and "^" or "v"
					if open then
						rebuild()
					end
				end)

				obj = safeObj({
					SetValue = function(...)
						local v = args(obj, ...)
						if multi then
							selected = {}
							for k, x in pairs(type(v) == "table" and v or {}) do
								if type(k) == "number" then
									selected[tostring(x)] = true
								elseif x then
									selected[tostring(k)] = true
								end
							end
							fire(cb, selected)
						else
							single = v
							if v ~= nil then
								fire(cb, v)
							end
						end
						vl.Text = summary()
					end,
					GetValue = function()
						return multi and selected or single
					end,
					Refresh = function(...)
						local l = args(obj, ...)
						list = {}
						for _, v in ipairs(l or {}) do
							list[#list + 1] = v
						end
						if open then
							rebuild()
						end
					end,
				})
				obj.Set, obj.SetList, obj.SetOptions = obj.SetValue, obj.Refresh, obj.Refresh

				if sp.Default ~= nil then
					obj.SetValue(sp.Default)
				end
				return obj
			end

			function Section.CreateBox(...)
				local sp, cb = args(Section, ...)
				sp = norm(sp)
				local row = element(44)
				register(row, function()
					return sp.Title or "Input"
				end)
				local t = label(row, sp.Title or "Input", 14)
				t.Position, t.Size = UDim2.new(0, 10, 0, 0), UDim2.new(0.5, -14, 1, 0)
				local tb = new("TextBox", {
					BackgroundColor3 = Theme.Panel,
					Position = UDim2.new(0.5, 0, 0.5, -16),
					Size = UDim2.new(0.5, -8, 0, 32),
					Text = sp.Default ~= nil and tostring(sp.Default) or "",
					PlaceholderText = tostring(sp.Placeholder or ""),
					PlaceholderColor3 = Theme.SubText,
					TextColor3 = Theme.Text,
					Font = Enum.Font.Gotham,
					TextSize = 13,
					ClearTextOnFocus = false,
				}, row)
				corner(tb, 5)
				local function out()
					if sp.Number then
						return tonumber(tb.Text)
					end
					return tb.Text
				end
				tb.FocusLost:Connect(function()
					fire(cb, out())
				end)
				local obj
				obj = safeObj({
					SetValue = function(...)
						tb.Text = tostring((args(obj, ...)) or "")
						fire(cb, out())
					end,
					GetValue = out,
				})
				obj.Set = obj.SetValue
				if sp.Default ~= nil and sp.Default ~= "" then
					fire(cb, out())
				end
				return obj
			end

			---------------------------------------------------- bind
			function Section.CreateBind(...)
				local sp, cb = args(Section, ...)
				sp = norm(sp)
				local row = element(44)
				register(row, function()
					return sp.Title or "Keybind"
				end)
				local t = label(row, sp.Title or "Keybind", 14)
				t.Position, t.Size = UDim2.new(0, 10, 0, 0), UDim2.new(1, -110, 1, 0)
				local b = new("TextButton", {
					BackgroundColor3 = Theme.Panel,
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -8, 0.5, 0),
					Size = UDim2.new(0, 90, 0, 32),
					TextColor3 = Theme.Accent,
					Font = Enum.Font.GothamMedium,
					TextSize = 12,
					Text = "",
				}, row)
				corner(b, 5)
				local o = addBind(sp, cb)
				b.Text = tostring(o.GetKey().Name)
				b.MouseButton1Click:Connect(function()
					b.Text = "..."
					o._startListen(function(k)
						b.Text = k.Name
					end)
				end)
				return o
			end

			return safeObj(Section)
		end

		local default
		local function ds()
			default = default or Page.CreateSection("")
			return default
		end
		for _, name in ipairs({ "CreateToggle", "CreateButton", "CreateLabel", "CreateSlider", "CreateDropdown", "CreateBox", "CreateBind" }) do
			Page[name] = function(...)
				local a = ...
				local rest = (a == Page) and { select(2, ...) } or { ... }
				return ds()[name](table.unpack(rest, 1, 2))
			end
		end

		return safeObj(Page)
	end

	Main.CreateBind = function(...)
		return addBind(args(Main, ...))
	end
	Main.CreateNoti = Library.CreateNoti
	Main.CreateNotification = Library.CreateNoti
	Main.SetVisible = function(...)
		setVisible(args(Main, ...) and true or false)
	end
	Main.Destroy = function()
		gui:Destroy()
		tgui:Destroy()
	end

	return safeObj(Main)
end

return Library
