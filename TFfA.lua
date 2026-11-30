-- Levian Hub | Throw Food For Animals
local UI_URL = "https://levianstore.my.id/LevianUI.lua" -- ganti kalau nama/lokasi file UI beda

local Library = loadstring(game:HttpGet(UI_URL))()
local env = getgenv()

-- matikan loop lama kalau script dijalankan ulang
env.TFfA_Run = (env.TFfA_Run or 0) + 1
local RUN = env.TFfA_Run
local function alive() return env.TFfA_Run == RUN end

local Remotes = game:GetService("ReplicatedStorage"):WaitForChild("Remotes")
local flags = { throw = false, food = false, bar = false, pet = false }
local accuracy, throwDelay, meterTime = 1, 5, 1.5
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

-- urutan sama seperti hasil rekaman
local function doThrow()
	local ok, a, b = call("Throw_Start")
	log("[Throw_Start]", ok, show(a), show(b))
	if not ok or a == false then return end
	call("Throw_MeterStarted")
	task.wait(meterTime)
	local ok2, c, d = call("Throw_Resolve", accuracy)
	log("[Throw_Resolve]", ok2, show(c), show(d))
	task.wait(1)
	call("Throw_Revealed")
end

-- server menolak sendiri kalau uang kurang / belum punya
local function buyFood()
	for id = 2, MAX_FOOD do
		if not (alive() and flags.food) then return end
		local _, bought = call("Shop_Buy", id)
		local _, equipped = call("Shop_Equip", id)
		if id <= 5 then log("[food]", id, "buy=" .. show(bought), "equip=" .. show(equipped)) end
		task.wait(0.15)
	end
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
loop("food", function() return 30 end, buyFood)
loop("bar", function() return 5 end, function() call("Stand_Upgrade") end)
loop("pet", function() return 15 end, function() call("Plot_EquipBest") end)

---------------------------------------------------------------- UI
local Main = Library.CreateMain({ Title = "Levian Hub", Desc = " | Throw Food" })
local Auto = Main.CreatePage({ Title = "Auto" })

local s1 = Auto.CreateSection("Lempar (tanpa tap)")
s1.CreateToggle({ Title = "Auto Perfect Throw" }, function(v) flags.throw = v end)
s1.CreateSlider({ Title = "Akurasi (%)", Min = 80, Max = 100, Default = 100 }, function(v) accuracy = v / 100 end)
s1.CreateSlider({ Title = "Jeda antar lempar (detik)", Min = 2, Max = 20, Default = 5 }, function(v) throwDelay = v end)

local s2 = Auto.CreateSection("Progres")
s2.CreateToggle({ Title = "Auto Beli Food" }, function(v) flags.food = v end)
s2.CreateToggle({ Title = "Auto Upgrade Bar" }, function(v) flags.bar = v end)
s2.CreateToggle({ Title = "Auto Equip Best Pet" }, function(v) flags.pet = v end)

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
noti("Levian Hub", "Siap")
