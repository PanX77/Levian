-- Levian Hub | Throw Food For Animals
local UI_URL = "https://levianstore.my.id/LevianUI.lua" -- ganti kalau nama/lokasi file UI beda

local Library = loadstring(game:HttpGet(UI_URL))()
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local VIM = game:GetService("VirtualInputManager")
local LP = Players.LocalPlayer
local env = getgenv()

-- matikan loop lama kalau script dijalankan ulang
env.TFfA_Run = (env.TFfA_Run or 0) + 1
local RUN = env.TFfA_Run
local function alive() return env.TFfA_Run == RUN end

env.TFfA_Saved = env.TFfA_Saved or {} -- hasil rekaman remote
local Saved = env.TFfA_Saved

local flags = { perfect = false, food = false, bar = false, pet = false }
local target = 20

-- Urutan food dari wiki/panduan (tier awal). Tambahkan sendiri tier berikutnya.
local Foods = {
	{ "Apple", 30 }, { "Banana", 150 }, { "Toast", 4000 },
	{ "Orange", 20000 }, { "Pear", 200000 }, { "Cheese", 1000000 },
}

---------------------------------------------------------------- log
local logs = {}
local function log(...)
	local t = {}
	for i = 1, select("#", ...) do t[#t + 1] = tostring((select(i, ...))) end
	local line = os.date("%H:%M:%S") .. " " .. table.concat(t, " ")
	logs[#logs + 1] = line
	if #logs > 300 then table.remove(logs, 1) end
	print("[TFfA]", line)
end

local function noti(t, d)
	log(t, d)
	Library.CreateNoti({ Title = t, Desc = d, ShowTime = 5 })
end

---------------------------------------------------------------- uang
local suffix = { k = 1e3, m = 1e6, b = 1e9, t = 1e12, qa = 1e15, qi = 1e18 }
local function parseMoney(v)
	if type(v) == "number" then return v end
	local s = tostring(v):lower():gsub("[%$,%s]", "")
	local n, suf = s:match("^([%d%.]+)(%a*)$")
	if not n then return nil end
	return (tonumber(n) or 0) * (suffix[suf] or 1)
end

local function getMoney()
	local ls = LP:FindFirstChild("leaderstats")
	if not ls then return nil end
	for _, name in ipairs({ "Cash", "Money", "Coins" }) do
		local v = ls:FindFirstChild(name)
		if v then return parseMoney(v.Value) end
	end
	return nil
end

---------------------------------------------------------------- perekam remote
local recording = nil -- { key, words, list }

local function capture(remote, method, ...)
	local rec = env.TFfA_Rec2
	if not rec or typeof(remote) ~= "Instance" then return end
	local ok, path = pcall(game.GetFullName, remote)
	if ok and not path:find("Analytics") then -- Ping analytics bukan aksi game
		table.insert(rec, { remote = remote, method = method, args = table.pack(...) })
	end
end

if not env.TFfA_Hooked2 and hookmetamethod and getnamecallmethod then
	env.TFfA_Hooked2 = true
	local old
	old = hookmetamethod(game, "__namecall", function(self, ...)
		local method = getnamecallmethod()
		if env.TFfA_Rec2 and not checkcaller() and (method == "FireServer" or method == "InvokeServer") then
			local args = table.pack(...)
			task.defer(capture, self, method, table.unpack(args, 1, args.n))
			if setnamecallmethod then setnamecallmethod(method) end
		end
		return old(self, ...)
	end)
	-- tangkap juga pemanggilan gaya remote.FireServer(remote, ...)
	if hookfunction then
		for class, method in pairs({ RemoteEvent = "FireServer", UnreliableRemoteEvent = "FireServer", RemoteFunction = "InvokeServer" }) do
			pcall(function()
				local sample = Instance.new(class)
				local oldFn
				oldFn = hookfunction(sample[method], function(self, ...)
					if env.TFfA_Rec2 and not checkcaller() then
						task.defer(capture, self, method, ...)
					end
					return oldFn(self, ...)
				end)
				sample:Destroy()
			end)
		end
	end
end

-- buang rekaman lama yang salah (Analytics)
for k, c in pairs(Saved) do
	if c.remote:GetFullName():find("Analytics") then Saved[k] = nil end
end

local function describe(c)
	local a = {}
	for i = 1, c.args.n do
		a[i] = typeof(c.args[i]) .. ":" .. tostring(c.args[i])
	end
	return c.remote:GetFullName() .. " | " .. c.method .. " | " .. table.concat(a, ", ")
end

local function record(key, words)
	if not env.TFfA_Hooked2 then
		return noti("Tidak didukung", "Executor tidak punya hookmetamethod")
	end
	if recording then return noti("Tunggu", "Masih merekam") end
	recording = key
	env.TFfA_Rec2 = {}
	noti("Merekam 12 detik", "Lakukan aksinya MANUAL 1x sekarang")
	task.delay(12, function()
		local list = env.TFfA_Rec2 or {}
		env.TFfA_Rec2 = nil
		recording = nil
		local pick
		for _, c in ipairs(list) do
			log("[rekam " .. key .. "]", describe(c))
			local n = c.remote.Name:lower()
			for _, w in ipairs(words) do
				if not pick and n:find(w) then pick = c end
			end
		end
		pick = pick or list[#list]
		if not pick then return noti("Gagal", "Tidak ada remote tertangkap") end
		Saved[key] = pick
		if setclipboard then setclipboard(describe(pick)) end
		noti("Tersimpan: " .. key, pick.remote.Name)
	end)
end

local function send(c, args)
	args = args or c.args
	local ok, err = pcall(function()
		if c.method == "InvokeServer" then
			c.remote:InvokeServer(table.unpack(args, 1, args.n))
		else
			c.remote:FireServer(table.unpack(args, 1, args.n))
		end
	end)
	if not ok then log("[error kirim]", err) end
end

---------------------------------------------------------------- beli food terbaik
local function buyFood()
	local c = Saved.food
	if not c then return end
	local slot
	for i = 1, c.args.n do
		for _, f in ipairs(Foods) do
			if c.args[i] == f[1] then slot = i end
		end
	end
	if not slot then
		return send(c) -- remote tipe "beli food berikutnya"
	end
	local money = getMoney()
	if not money then return end
	-- shop dibeli berurutan: coba dari yang murah sampai termahal yang terjangkau
	for _, f in ipairs(Foods) do
		money = getMoney() or 0
		if money >= f[2] then
			local args = table.pack(table.unpack(c.args, 1, c.args.n))
			args[slot] = f[1]
			send(c, args)
			task.wait(0.4)
		end
	end
end

---------------------------------------------------------------- auto perfect
-- Mencari teks angka (1-20) yang berubah cepat, lalu tap saat mencapai target
local watched = {}
local lastTap = 0

local function tap()
	local size = workspace.CurrentCamera.ViewportSize
	local x, y = size.X * 0.75, size.Y * 0.5
	VIM:SendMouseButtonEvent(x, y, 0, true, game, 0)
	task.wait()
	VIM:SendMouseButtonEvent(x, y, 0, false, game, 0)
end

local function watch(o)
	if o:IsA("TextLabel") then watched[o] = watched[o] or { last = nil, hits = 0, t = 0 } end
end
local pg = LP:WaitForChild("PlayerGui")
for _, o in ipairs(pg:GetDescendants()) do watch(o) end
local addedConn = pg.DescendantAdded:Connect(watch)

local conn
conn = RunService.RenderStepped:Connect(function()
	if not alive() then
		conn:Disconnect()
		addedConn:Disconnect()
		return
	end
	if not flags.perfect then return end
	local now = os.clock()
	for o, s in pairs(watched) do
		if not o.Parent then
			watched[o] = nil
		else
			local text = o.Text
			if text ~= s.last then
				s.last = text
				local n = tonumber(text:gsub("<[^>]->", ""):match("^%s*%+(%d+)%s*$"))
				if n and n >= 1 and n <= 20 then
					s.hits = (now - s.t < 0.8) and s.hits + 1 or 1
					s.t = now
					if s.hits == 3 then log("[meter]", o:GetFullName()) end
					-- hits >= 3 supaya teks "+N" yang cuma muncul sekali tidak ikut ter-tap
					if s.hits >= 3 and n >= target and o.Visible and now - lastTap > 1.5 then
						lastTap = now
						log("[tap] angka", n)
						task.spawn(tap)
					end
				end
			end
		end
	end
end)

---------------------------------------------------------------- loop auto
local function loop(flag, delayTime, fn)
	task.spawn(function()
		while alive() do
			if flags[flag] then
				local ok, err = pcall(fn)
				if not ok then log("[error " .. flag .. "]", err) end
			end
			task.wait(delayTime)
		end
	end)
end

loop("food", 5, buyFood)
loop("bar", 5, function() if Saved.bar then send(Saved.bar) end end)
loop("pet", 15, function() if Saved.pet then send(Saved.pet) end end)

---------------------------------------------------------------- UI
local Main = Library.CreateMain({ Title = "Levian Hub", Desc = " | Throw Food" })
local Auto = Main.CreatePage({ Title = "Auto" })
local Rec = Main.CreatePage({ Title = "Rekam" })

local s1 = Auto.CreateSection("Lempar")
s1.CreateToggle({ Title = "Auto Perfect" }, function(v) flags.perfect = v end)
s1.CreateSlider({ Title = "Tap saat angka", Min = 15, Max = 20, Default = 20 }, function(v) target = v end)

local s2 = Auto.CreateSection("Progres")
s2.CreateToggle({ Title = "Auto Beli Food" }, function(v) flags.food = v end)
s2.CreateToggle({ Title = "Auto Upgrade Bar" }, function(v) flags.bar = v end)
s2.CreateToggle({ Title = "Auto Equip Best Pet" }, function(v) flags.pet = v end)

local s3 = Rec.CreateSection("Rekam dulu (1x per server)")
s3.CreateLabel("Tekan tombol, lalu lakukan manual")
s3.CreateButton({ Title = "Rekam: Lempar" }, function() record("throw", { "throw", "launch", "meter" }) end)
s3.CreateButton({ Title = "Rekam: Beli Food" }, function() record("food", { "food", "buy", "purchase" }) end)
s3.CreateButton({ Title = "Rekam: Upgrade Bar" }, function() record("bar", { "bar", "upgrade", "pull" }) end)
s3.CreateButton({ Title = "Rekam: Equip Best Pet" }, function() record("pet", { "best", "equip", "place" }) end)

---------------------------------------------------------------- tab log
local function copyText(text)
	if writefile then pcall(writefile, "TFfA_log.txt", text) end
	local clip = setclipboard or toclipboard
	if clip and pcall(clip, text) then
		noti("Tersalin", "Paste di chat")
	else
		noti("Gagal copy", "Cek file TFfA_log.txt di folder workspace")
	end
end

local LogPage = Main.CreatePage({ Title = "Log" })
local s4 = LogPage.CreateSection("Log")
s4.CreateButton({ Title = "Copy Log" }, function()
	copyText(table.concat(logs, "\n"))
end)
s4.CreateButton({ Title = "Copy GUI Lempar (saat bar muncul)" }, function()
	local out = {}
	for _, o in ipairs(pg:GetDescendants()) do
		if o:IsA("GuiObject") then
			-- hanya yang benar-benar tampil di layar
			local v, p = true, o
			while p and p ~= pg do
				if p:IsA("GuiObject") and not p.Visible then v = false end
				if p:IsA("ScreenGui") and not p.Enabled then v = false end
				p = p.Parent
			end
			if v then
				local pos, size = o.AbsolutePosition, o.AbsoluteSize
				out[#out + 1] = string.format("%s [%s] pos=%d,%d size=%d,%d %s", o:GetFullName(), o.ClassName,
					pos.X, pos.Y, size.X, size.Y, o:IsA("TextLabel") and ("text=" .. o.Text) or "")
			end
		end
	end
	copyText(table.concat(out, "\n"))
end)

noti("Levian Hub", "Buka tab Rekam dulu")
