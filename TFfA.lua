--[[
    Levian Hub | Throw Food For Animals
    Source : Levian Hub (discord.gg/Mc2YpMT2cF)
    Referensi cara loader : github.com/ummarxfarooq/mystrix-hub
]]
local UI_URL = "https://levianstore.my.id/LevianUI.lua" -- ganti kalau nama/lokasi file UI beda

local Library = loadstring(game:HttpGet(UI_URL))()
local env = getgenv()

-- matikan loop lama kalau script dijalankan ulang
env.TFfA_Run = (env.TFfA_Run or 0) + 1
local RUN = env.TFfA_Run
local function alive() return env.TFfA_Run == RUN end

local Remotes = game:GetService("ReplicatedStorage"):WaitForChild("Remotes")
local flags = { throw = false, food = false, bar = false, pet = false }
local accuracy, throwDelay = 1, 10
local DEFAULT_THROW = CFrame.new(0, 5.598025321960449, -45, 1, 0, 0, 0, 1, 0, 0, 0, 1)
-- posisi shop relatif terhadap plot sendiri
local DEFAULT_SHOP = CFrame.new(28.527481079101562, 3.498013973236084, 10.444183349609375, -0.9180161356925964, -2.2027333290708384e-09, -0.39654308557510376, 1.7877624713946716e-08, 1, -4.694239308378201e-08, 0.39654308557510376, -5.0183121658164964e-08, -0.9180161356925964)
local TARGET_ACC = 0.97
local bestAcc, bestTime, testTime = 0, 0.96, 0.96
local fineStep, badCount = 0, 0
local FINE = { 0.02, -0.02, 0.04, -0.04, 0.06, -0.06, 0.01, -0.01, 0.03, -0.03 }
local TIME_FILE = "TFfA_timing.txt"
pcall(function()
	if not (isfile and isfile(TIME_FILE)) then return end
	local t, a = readfile(TIME_FILE):match("([%d%.]+),([%d%.]+)")
	if t then bestTime, testTime, bestAcc = tonumber(t), tonumber(t), tonumber(a) end
end)

-- cari waktu terbaik terus-menerus dan simpan hasilnya
local function learn(used, acc)
	if acc >= bestAcc or (used == bestTime and acc >= TARGET_ACC) then
		bestAcc, bestTime, badCount = acc, used, 0
		if writefile then pcall(writefile, TIME_FILE, bestTime .. "," .. bestAcc) end
	elseif used == bestTime then
		badCount += 1
		if badCount >= 3 then -- ping berubah, cari ulang di sekitar waktu ini
			bestAcc, badCount = acc, 0
		end
	end
	if bestAcc >= TARGET_ACC then
		testTime = bestTime
		return
	end
	fineStep += 1
	if bestAcc >= 0.75 then
		testTime = bestTime + FINE[(fineStep - 1) % #FINE + 1]
	else
		testTime = 0.8 + (fineStep % 15) * 0.1
	end
end

-- task.wait hanya presisi per frame, sisa waktunya ditunggu manual
local function preciseWait(sec)
	local finish = os.clock() + sec
	task.wait(sec - 0.05)
	while os.clock() < finish do end
end
local quickBack = true
local busy = false -- supaya lempar dan beli food tidak teleport bersamaan
local MAX_FOOD = 38 -- jumlah food di shop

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

---------------------------------------------------------------- remote
local function call(name, ...)
	local r = Remotes:FindFirstChild(name)
	if not r then
		log("[remote tidak ada]", name)
		return false
	end
	local res
	if r:IsA("RemoteFunction") then
		res = table.pack(pcall(r.InvokeServer, r, ...))
	else
		res = table.pack(pcall(r.FireServer, r, ...))
	end
	if not res[1] then log("[error]", name, res[2]) end
	return table.unpack(res, 1, res.n)
end

local function show(v)
	if type(v) ~= "table" then return tostring(v) end
	local t = {}
	for k, x in pairs(v) do t[#t + 1] = tostring(k) .. "=" .. tostring(x) end
	return "{" .. table.concat(t, ", ") .. "}"
end

---------------------------------------------------------------- karakter
local LP = game:GetService("Players").LocalPlayer

local function parts()
	local char = LP.Character
	if not char then return end
	return char:FindFirstChild("HumanoidRootPart"), char:FindFirstChildOfClass("Humanoid")
end

local function snapshot()
	local root, hum = parts()
	if not root or not hum then return end
	return { cf = root.CFrame, speed = hum.WalkSpeed, power = hum.JumpPower, height = hum.JumpHeight }
end

local normal = snapshot() -- kondisi saat script dijalankan (jangan sedang melempar)

local function restore(snap)
	local root, hum = parts()
	if not root or not hum then return end
	local base = normal or snap
	root.Anchored = false
	hum.PlatformStand = false
	if base then
		hum.WalkSpeed, hum.JumpPower, hum.JumpHeight = base.speed, base.power, base.height
	end
	if snap then root.CFrame = snap.cf end
	local cam = workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Custom
	cam.CameraSubject = hum
	pcall(function()
		require(LP.PlayerScripts.PlayerModule):GetControls():Enable()
	end)
end

---------------------------------------------------------------- lempar
-- posisi lempar sama di semua server, jadi disimpan ke file
local THROW_FILE = "TFfA_throwpos.txt"
pcall(function()
	if env.TFfA_Throw or not (isfile and isfile(THROW_FILE)) then return end
	local n = {}
	for v in readfile(THROW_FILE):gmatch("[^,%s]+") do n[#n + 1] = tonumber(v) end
	if #n == 12 then env.TFfA_Throw = CFrame.new(table.unpack(n)) end
end)

local function throwOnce(before)
	local root = parts()
	if env.TFfA_Throw and root then
		root.CFrame = env.TFfA_Throw
		task.wait(quickBack and 0.25 or 0.5)
	end
	local ok, start = call("Throw_Start")
	if quickBack and before then
		-- keluar dari area supaya meter bawaan game tidak mengunci karakter
		task.defer(restore, before)
	end
	if not ok or type(start) ~= "table" or not start.Ok then
		log("[Throw_Start gagal]", show(start))
		local reason = type(start) == "table" and start.Reason
		if reason == "Busy" then
			call("Throw_Revealed") -- coba tutup sesi lempar yang masih menggantung
		end
		task.wait((reason == "Busy" or reason == "Cooldown") and 10 or 3)
		return
	end
	local used = testTime
	call("Throw_MeterStarted")
	preciseWait(used)
	local _, res = call("Throw_Resolve", accuracy)
	if type(res) ~= "table" or not res.Ok then
		log("[Throw_Resolve gagal]", show(res))
		return
	end
	local acc = tonumber(res.Accuracy) or 0
	log(string.format("[lempar] tunggu=%.2f akurasi=%.3f bonus=+%.1f %s", used, acc, tonumber(res.Bonus) or 0, tostring(res.DisplayName)))
	task.wait((tonumber(res.FlightTime) or 2) + 1.5)
	call("Throw_Revealed")

	learn(used, acc)
end

local function doThrow()
	if busy then return end
	if not env.TFfA_Throw then
		noti("Posisi lempar belum ada", "Tekan Simpan Posisi Lempar")
		task.wait(10)
		return
	end
	busy = true
	local before = snapshot()
	local ok, err = pcall(throwOnce, before)
	task.wait(0.5)
	restore(before)
	busy = false
	if not ok then log("[error lempar]", err) end
end

---------------------------------------------------------------- beli food
---------------------------------------------------------------- plot sendiri
local function myPlot()
	local plots = workspace:FindFirstChild("Plots")
	if not plots then return end
	for _, plot in ipairs(plots:GetChildren()) do
		if plot:GetAttribute("OwnerUserId") == LP.UserId then return plot end
	end
end

-- posisi shop disimpan RELATIF terhadap plot, jadi berlaku di plot mana pun
local SHOP_FILE = "TFfA_shopoffset.txt"
local shopOffset
pcall(function()
	if not (isfile and isfile(SHOP_FILE)) then return end
	local n = {}
	for v in readfile(SHOP_FILE):gmatch("[^,%s]+") do n[#n + 1] = tonumber(v) end
	if #n == 12 then shopOffset = CFrame.new(table.unpack(n)) end
end)

local function shopCF()
	local plot = myPlot()
	if plot and shopOffset then return plot.CFrame * shopOffset end
end

-- harga per nomor food (id 2-7 dari panduan), tier di atasnya belum diketahui
local PRICE = { [2] = 30, [3] = 150, [4] = 4000, [5] = 20000, [6] = 200000, [7] = 1000000 }
local SUFFIX = { k = 1e3, m = 1e6, b = 1e9, t = 1e12 }
local TWEEN_SPEED = 40 -- stud per detik
local instantTP = true
local owned, lastTry = nil, 0

local function getMoney()
	local ls = LP:FindFirstChild("leaderstats")
	if not ls then return end
	for _, name in ipairs({ "Cash", "Money", "Coins" }) do
		local v = ls:FindFirstChild(name)
		if v then
			local n, suf = tostring(v.Value):lower():gsub("[%$,%s]", ""):match("^([%d%.]+)(%a*)$")
			if n and (suf == "" or SUFFIX[suf]) then
				return tonumber(n) * (SUFFIX[suf] or 1)
			end
		end
	end
end

-- Shop_Equip bisa dari mana saja, dipakai untuk mencari food tertinggi yang dimiliki
local function findOwned()
	local best = 1
	for id = 2, MAX_FOOD do
		local _, res = call("Shop_Equip", id)
		if type(res) ~= "table" or not res.Ok then break end
		best = id
		task.wait(0.15)
	end
	return best
end

local function tweenTo(cf)
	local root = parts()
	if not root then return end
	if instantTP then
		root.CFrame = cf
		task.wait(0.3) -- beri waktu server membaca posisi baru
		return
	end
	local time = math.max((root.Position - cf.Position).Magnitude / TWEEN_SPEED, 0.2)
	local tw = game:GetService("TweenService"):Create(root, TweenInfo.new(time, Enum.EasingStyle.Linear), { CFrame = cf })
	root.Anchored = true
	tw:Play()
	tw.Completed:Wait()
	root.Anchored = false
end

local function buyFood()
	if busy then return end
	if not shopCF() then
		log("[food] shop belum disetel / plot tidak ketemu")
		return
	end
	owned = owned or findOwned()
	local nextId = owned + 1
	if nextId > MAX_FOOD then return end

	local money, price = getMoney(), PRICE[nextId]
	if money and price then
		if money < price then return end -- uang belum cukup, tidak usah ke shop
	elseif os.clock() - lastTry < 120 then
		return -- uang/harga tidak terbaca: coba tiap 2 menit saja
	end
	lastTry = os.clock()

	local root = parts()
	if not root or busy then return end
	busy = true
	local back = root.CFrame
	local ok, err = pcall(function()
		tweenTo(shopCF())
		task.wait(0.5)
		while alive() and flags.food and owned < MAX_FOOD do
			local _, res = call("Shop_Buy", owned + 1)
			if type(res) ~= "table" or not (res.Ok or res.Reason == "Owned") then
				log("[food] berhenti di", owned + 1, show(res), "uang=" .. tostring(money))
				break
			end
			owned += 1
			call("Shop_Equip", owned)
			log("[food] punya nomor", owned)
			task.wait(0.4)
		end
	end)
	tweenTo(back) -- tetap kembali walaupun pembelian error
	local r2 = parts()
	if r2 then r2.Anchored = false end -- jangan ubah speed/kamera di sini
	busy = false
	if not ok then log("[error food]", err) end
end

local function loop(flag, getDelay, fn)
	task.spawn(function()
		while alive() do
			if flags[flag] then
				local ok, err = pcall(fn)
				if not ok then log("[error " .. flag .. "]", err) end
				task.wait(getDelay())
			else
				task.wait(0.5)
			end
		end
	end)
end

loop("throw", function() return throwDelay end, doThrow)
loop("food", function() return 5 end, buyFood)
local function upgradeBar()
	if busy then return end
	local _, res = call("Stand_Upgrade")
	if type(res) == "table" and res.Reason == "TooFar" then
		local plot, root = myPlot(), parts()
		local server = plot and plot:FindFirstChild("Server")
		local stand = server and server:FindFirstChild("PullUpStand")
		if not stand or not root then return log("[bar] stand tidak ketemu") end
		busy = true
		local back = root.CFrame
		local pos = stand:GetPivot().Position
		local ok, err = pcall(function()
			tweenTo(CFrame.new(pos.X, root.Position.Y, pos.Z))
			task.wait(0.5)
			_, res = call("Stand_Upgrade")
		end)
		tweenTo(back)
		busy = false
		if not ok then log("[error bar]", err) end
	end
	if type(res) == "table" and not res.Ok then
		log("[bar]", show(res))
		task.wait(55) -- uang kurang dsb: jangan bolak-balik terus
	end
end
loop("bar", function() return 5 end, upgradeBar)
loop("pet", function() return 15 end, function() call("Plot_EquipBest") end)

---------------------------------------------------------------- UI
local Main = Library.CreateMain({ Title = "Levian Hub", Desc = " | Throw Food" })
local Auto = Main.CreatePage({ Title = "Auto" })

local s1 = Auto.CreateSection("Lempar (tanpa tap)")
s1.CreateToggle({ Title = "Auto Perfect Throw" }, function(v) flags.throw = v end)
s1.CreateToggle({ Title = "Langsung kembali dari area", Default = true }, function(v) quickBack = v end)
s1.CreateSlider({ Title = "Jeda antar lempar (detik)", Min = 5, Max = 30, Default = 10 }, function(v) throwDelay = v end)

s1.CreateButton({ Title = "Simpan Posisi Lempar (berdiri di area)" }, function()
	local root = parts()
	if root then
		env.TFfA_Throw = root.CFrame
		if writefile then
			pcall(writefile, THROW_FILE, table.concat({ root.CFrame:GetComponents() }, ","))
		end
		noti("Tersimpan", "Posisi lempar")
	end
end)
s1.CreateButton({ Title = "Reset Karakter (respawn)" }, function()
	local _, hum = parts()
	if hum then hum.Health = 0 end
end)
s1.CreateButton({ Title = "Ulang Kalibrasi Perfect" }, function()
	bestAcc, bestTime, testTime, fineStep, badCount = 0, 0.96, 0.96, 0, 0
	noti("Kalibrasi", "Diulang")
end)
s1.CreateButton({ Title = "Lepas Karakter (kalau stuck)" }, function() restore() end)

local s2 = Auto.CreateSection("Progres")
s2.CreateButton({ Title = "Setel Shop (cukup sekali)" }, function()
	local root, plot = parts(), myPlot()
	if not root or not plot then
		return noti("Gagal", "Plot kamu tidak ketemu")
	end
	shopOffset = plot.CFrame:ToObjectSpace(root.CFrame)
	local text = table.concat({ shopOffset:GetComponents() }, ",")
	if writefile then pcall(writefile, SHOP_FILE, text) end
	log("[shop offset]", text)
	noti("Tersimpan", "Berlaku di semua server")
end)
s2.CreateToggle({ Title = "Auto Beli Food" }, function(v) flags.food = v end)
s2.CreateToggle({ Title = "Instant TP (mati = tween)", Default = true }, function(v) instantTP = v end)
s2.CreateToggle({ Title = "Auto Upgrade Bar" }, function(v) flags.bar = v end)
s2.CreateToggle({ Title = "Auto Equip Best Pet" }, function(v) flags.pet = v end)

env.TFfA_Throw = env.TFfA_Throw or DEFAULT_THROW
shopOffset = shopOffset or DEFAULT_SHOP

---------------------------------------------------------------- sembunyikan meter bawaan
-- game memunculkan meter sendiri saat karakter ada di area lempar
task.spawn(function()
	local hidden
	while alive() do
		local gui = LP.PlayerGui:FindFirstChild("ThrowSequence")
		local meter = gui and gui:FindFirstChild("Meter")
		if flags.throw then
			if meter and meter.Visible then
				meter.Visible = false
				hidden = meter
			end
		elseif hidden then
			hidden.Visible = true
			hidden = nil
		end
		task.wait()
	end
	if hidden then hidden.Visible = true end
end)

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
s4.CreateButton({ Title = "Copy Map (untuk auto posisi)" }, function()
	local root = parts()
	local out = { "player=" .. LP.Name .. " id=" .. LP.UserId, "posisi=" .. tostring(root and root.Position) }
	local words = { "plot", "base", "shop", "stand", "food", "bar", "pull", "train" }
	local mine = myPlot()
	local plots = workspace:FindFirstChild("Plots")
	for _, o in ipairs(workspace:GetDescendants()) do
		if #out >= 400 then break end
		if plots and o:IsDescendantOf(plots) and not (mine and (o == mine or o:IsDescendantOf(mine))) then continue end
		if o:FindFirstAncestor("Animals") or o:IsA("Constraint") or o:IsA("WeldConstraint") then continue end
		local name, hit = o.Name:lower(), false
		for _, w in ipairs(words) do
			if name:find(w) then hit = true end
		end
		local attrs = {}
		for k, v in pairs(o:GetAttributes()) do
			attrs[#attrs + 1] = k .. "=" .. tostring(v)
			if tostring(k):lower():find("owner") then hit = true end
		end
		if o:IsA("ProximityPrompt") then
			hit = true
			attrs[#attrs + 1] = "prompt=" .. o.ActionText .. "/" .. o.ObjectText
		elseif o:IsA("TextLabel") and (o.Text:find(LP.DisplayName, 1, true) or o.Text:lower():find("food")) then
			hit = true
			attrs[#attrs + 1] = "text=" .. o.Text
		elseif o:IsA("ObjectValue") or o:IsA("StringValue") then
			if name:find("owner") then
				hit = true
				attrs[#attrs + 1] = "value=" .. tostring(o.Value)
			end
		end
		-- lewati part kecil di dalam model supaya log tidak penuh
		if hit and not (o:IsA("BasePart") and #attrs == 0 and o.Parent:IsA("Model")) then
			local pos = ""
			if o:IsA("Model") then
				pos = " pos=" .. tostring(o:GetPivot().Position)
			elseif o:IsA("BasePart") then
				pos = " pos=" .. tostring(o.Position)
			end
			out[#out + 1] = o:GetFullName() .. " [" .. o.ClassName .. "]" .. pos .. " " .. table.concat(attrs, "; ")
		end
	end
	copyText(table.concat(out, "\n"))
end)
s4.CreateButton({ Title = "Copy Posisi (untuk ditanam)" }, function()
	local function fmt(cf)
		return cf and ("CFrame.new(" .. table.concat({ cf:GetComponents() }, ", ") .. ")") or "belum disetel"
	end
	copyText("DEFAULT_THROW = " .. fmt(env.TFfA_Throw) .. "\nDEFAULT_SHOP = " .. fmt(shopOffset))
end)
s4.CreateButton({ Title = "Rekam Rep (20 detik)" }, function()
	if not (hookmetamethod and getnamecallmethod) then
		return noti("Tidak didukung", "Executor tidak punya hookmetamethod")
	end
	if env.TFfA_Rec3 then return end
	if not env.TFfA_Hooked3 then
		env.TFfA_Hooked3 = true
		local old
		old = hookmetamethod(game, "__namecall", function(self, ...)
			local method = getnamecallmethod()
			local rec = env.TFfA_Rec3
			if rec and not checkcaller() and (method == "FireServer" or method == "InvokeServer") then
				rec[#rec + 1] = { self, method, table.pack(...) }
				if setnamecallmethod then setnamecallmethod(method) end
			end
			return old(self, ...)
		end)
	end
	env.TFfA_Rec3 = {}
	noti("Merekam 20 detik", "Mulai rep, tekan 2x, lalu STOP")
	task.delay(20, function()
		local count = {}
		for _, c in ipairs(env.TFfA_Rec3 or {}) do
			local path = c[1]:GetFullName()
			count[path] = (count[path] or 0) + 1
			if not path:find("Analytics") and count[path] <= 3 then
				local a = {}
				for i = 1, c[3].n do a[i] = typeof(c[3][i]) .. ":" .. show(c[3][i]) end
				log("[rep]", path, c[2], table.concat(a, ", "))
			end
		end
		env.TFfA_Rec3 = nil
		noti("Rekam selesai", "Tekan Copy Log")
	end)
end)
s4.CreateButton({ Title = "Copy Tombol di Layar (saat ada 2x)" }, function()
	local out = {}
	for _, o in ipairs(LP.PlayerGui:GetDescendants()) do
		if o:IsA("GuiButton") or o:IsA("TextLabel") then
			local visible, p = true, o
			while p and p ~= LP.PlayerGui do
				if p:IsA("GuiObject") and not p.Visible then visible = false end
				if p:IsA("ScreenGui") and not p.Enabled then visible = false end
				p = p.Parent
			end
			if visible then
				out[#out + 1] = o:GetFullName() .. " [" .. o.ClassName .. "] " .. ((o:IsA("TextLabel") or o:IsA("TextButton")) and o.Text or "")
			end
		end
	end
	copyText(table.concat(out, "\n"))
end)
noti("Levian Hub", "Siap")
