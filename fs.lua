--[[
	Levian Hub - Final Swarm
]]
local HttpService = game:GetService("HttpService")
local LOBBY_ID, MATCH_ID = 99521272836282, 79787558257549
local IN_LOBBY = game.PlaceId == LOBBY_ID -- the Lobby tab only exists in the lobby, not in a match
local RS = game:GetService("ReplicatedStorage")

---------------------------------------------------------------- saved settings
local FOLDER = "Levian Hub"
local FILE = FOLDER .. "/" .. game:GetService("Players").LocalPlayer.Name .. "-finalswarm.json"
local cfg = {
	mode = "Solo",
	difficulty = "Normal",
	map = "None",
	challenges = {},
	raid = "None",
	raidDifficulty = "Normal",
	raidMode = "Solo",
	event = "None", -- None / Festive / Halloween
	raidStatues = "RaidTomb", -- 50%: statue (tomb) names to hit, comma separated (Enemies.RaidTomb)
	eventPad = "Festive", -- name of the Festive pad / prompt in the lobby
	raidMove = "Tween", -- Auto Raid movement: Safe (run and jump) or Tween
	raidStage = "Auto", -- Sand Worm / Dragon: Auto or a fixed stage 1-5
	raidHazards = "", -- extra hazard names to dodge during a raid (red circle, quicksand ...)
	swPillars = "", -- Sand Worm 70%: pillar / white box names
	swSpikes = "", -- Sand Worm 55%: spike pillar names (yellow circle)
	swRocks = "", -- Sand Worm 40%: rock names
	swLumps = "", -- Sand Worm 20%: sand lump names
	swRing = 27, -- Sand Worm 20%: distance to keep from the worm (used when the throw ring is not visible)
	drGold = "", -- Dragon 100%: gold circle names
	drSafe = "", -- Dragon 80% / 35%: safe circle / tube names
	drCatapult = "", -- Dragon 60%: catapult / area names
	drEdge = "", -- Dragon 15%: arena edge names
	raidCustom = "", -- manual raid id (from the Raid Spy); empty = use the built-in id
	dungeonFloor = "None",
	dungeonMode = "Solo",
	cardFallback = "Pick first card",
	cardMaxRerolls = 3,
	cardBanish = false,
	weaponsWanted = {},
	cardsWanted = {},
	banishList = {},
	bubbleMode = "Safe",
	bubbleName = "OxygenBubble",
	bubbleBelow = 80,
	bubbleSpeed = 20,
	riftMode = "Safe",
	riftSpeed = 20,
	riftStay = true,
	pressMethod = "",
	afterMatch = "Nothing",
	afterDelay = 3,
	autoExecute = false,
	autoMinimize = false,
	flyMode = "Walk Around",
	flyDistance = 30,
	flyHeight = 25,
	flySpeed = 30,
	dodgePatterns = "DangerArea,Telegraph,Indicator,HitCircle,AOE", -- part names that count as a hit zone (boss telegraphs: DangerAreaFloor / FillTelegraph)
	dodgeMode = "Tween",
	dodgeSpeed = 60,
	dodgeMargin = 6,
	bossName = "ZombieRaidBoss,SandWorm,DragonBoss", -- boss names, comma separated (Colosseum boss model = ZombieRaidBoss)
	dodgeRed = true, -- also dodge flat red parts (lines), not only parts with a matching name
	raidSelect = "Colosseum",
	raidDiscard = false, -- raid reward screen: true = Discard, false = the ticket (claim the reward)
	raidWait = 20, -- seconds to wait at a corner zone / statue
	raidZones = "ShrinePoint", -- 75%: the 4 corner markers (names, comma separated)
	raidPhase = "Auto", -- Auto = from the boss health; Corners / Lava = force that phase
	raidRocks = "Rock", -- 25%: rocks above the lava (only parts at least 12 studs wide count: Rock / BossRock, not the small Rock1 / Rock2)
}
pcall(function()
	if isfile then
		if isfile(FILE) then
			for k, v in pairs(HttpService:JSONDecode(readfile(FILE))) do
				cfg[k] = v
			end
		end
	end
end)

if type(cfg.challenges) ~= "table" then
	cfg.challenges = {}
end
if cfg.bossName == "Boss" or cfg.bossName == "Zombie King,Sand Worm" or cfg.bossName == "ZombieRaidBoss,RaidBoss,Zombie King,Sand Worm" or cfg.bossName == "ZombieRaidBoss,RaidBoss,Zombie King,Sand Worm,DragonBoss_Rigged" then
	cfg.bossName = "ZombieRaidBoss,SandWorm" -- old defaults
end
if cfg.bossName == "ZombieRaidBoss,SandWorm" then
	cfg.bossName = "ZombieRaidBoss,SandWorm,DragonBoss"
end
if cfg.raidStatues == "Rock" then
	cfg.raidStatues = "RaidTomb" -- old default
end
if cfg.raidZones == "Capture,Corner" or cfg.raidZones == "RaidCrystalShrine" then
	cfg.raidZones = "ShrinePoint" -- old defaults (the 4 corner markers)
end
if cfg.raidRocks == "Rock,Stone,Platform" then
	cfg.raidRocks = "Rock" -- old default (matched the tall Stone attack pillars)
end
-- object names found with the Object Spy (no longer editable)
local RN = {
	boss = "ZombieRaidBoss,SandWorm,DragonBoss",
	zones = "ShrinePoint",
	rocks = "Rock",
	statues = "RaidTomb",
	hazards = "Quicksand,MaelstromMaw,FillTelegraph,DragonSpinTell,DragonTwister,DragonTar,LavaArea,DragonWash,DragonLanceFire",
	swLee = "LeeZone",
	swWade = "SandWormWadeRing",
	swBoulder = "SandWormBoulder",
	drHoard = "DragonHoard",
	drTube = "DragonUpdraft",
	drLoad = "LoadZone",
}
if cfg.dodgePatterns == "HitCircle,Telegraph,Indicator,AOE,DangerZone" then
	cfg.dodgePatterns = "DangerArea,Telegraph,Indicator,HitCircle,AOE" -- old default
end
-- Auto Farm modes were renamed
if cfg.flyMode == "Walking Circle" then
	cfg.flyMode = "Walk Circle"
end
if cfg.flyMode ~= "Fly(risk)" and cfg.flyMode ~= "Walk Circle" then
	cfg.flyMode = "Walk Around"
end

local function save()
	pcall(function()
		if makefolder and not isfolder(FOLDER) then
			makefolder(FOLDER)
		end
		writefile(FILE, HttpService:JSONEncode(cfg))
	end)
end

---------------------------------------------------------------- UI library
local function loadUI()
	local urls = {
		"https://raw.githubusercontent.com/PanX77/Levian/refs/heads/main/LevianUI.lua",
	}
	for _, u in ipairs(urls) do
		local ok, lib = pcall(function()
			return loadstring(game:HttpGet(u))()
		end)
		if ok and type(lib) == "table" and lib.CreateMain then
			return lib
		end
	end
	return nil
end
local UI = loadUI()
if not UI then
	pcall(function()
		game:GetService("StarterGui"):SetCore("SendNotification", {
			Title = "Final Swarm",
			Text = "Failed to load the UI library",
			Duration = 6,
		})
	end)
	return
end

---------------------------------------------------------------- remotes
local function getRemotes()
	local root
	for _, d in ipairs(RS:GetDescendants()) do
		if d.Name == "_remotes" and d:FindFirstChild("WorldSelection") and d:FindFirstChild("QueueService") then
			root = d
			break
		end
	end
	if not root then
		return nil
	end
	local ws, qs, rq = root.WorldSelection, root.QueueService, root:FindFirstChild("RaidQueueService")
	local dq = root:FindFirstChild("DungeonQueueService")
	local fq = root:FindFirstChild("FestiveQueueService")
	return {
		wsEvent = ws:FindFirstChildOfClass("RemoteEvent"),
		wsFunc = ws:FindFirstChildOfClass("RemoteFunction"),
		qsEvent = qs:FindFirstChildOfClass("RemoteEvent"),
		rqEvent = rq and rq:FindFirstChildOfClass("RemoteEvent"),
		rqFunc = rq and rq:FindFirstChildOfClass("RemoteFunction"),
		dqEvent = dq and dq:FindFirstChildOfClass("RemoteEvent"),
		dqFunc = dq and dq:FindFirstChildOfClass("RemoteFunction"),
		fqEvent = fq and fq:FindFirstChildOfClass("RemoteEvent"),
		fqFunc = fq and fq:FindFirstChildOfClass("RemoteFunction"),
	}
end

-- display name -> id sent to the server. No selection = default (no challenges)
local CHALLENGES = {
	{ "Disable Rocks", "disable_rocks" },
	{ "POV You", "first_person" },
	{ "Dizzy Swarm", "inverted" },
	{ "One Handed", "one_weapon" },
	{ "Supdoggy's Revenge", "supdoggy_chase" },
	{ "Half Strength", "player_nerfs" },
	{ "Double Trouble", "enemy_max" },
	{ "Made Of Glass", "1_hp" },
	{ "Barebones", "no_armor" },
}
local CH_NAMES = {}
for _, c in ipairs(CHALLENGES) do
	CH_NAMES[#CH_NAMES + 1] = c[1]
end

local function challengeList()
	local want, out = {}, {}
	for _, n in ipairs(cfg.challenges or {}) do
		want[n] = true
	end
	for _, c in ipairs(CHALLENGES) do
		if want[c[1]] then
			out[#out + 1] = c[2]
		end
	end
	return out
end

local PARTY_SIZE = { Solo = 1, Duo = 2, Trio = 3, Squad = 4 }

-- display name -> id sent to the server
local RAIDS = {
	{ "Colosseum", "Colosseum" },
	{ "Sand Worm", "SandWorm" },
	{ "Dragon Colosseum", "Dragon" },
}
local RAID_NAMES = { "None" }
for _, r in ipairs(RAIDS) do
	RAID_NAMES[#RAID_NAMES + 1] = r[1]
end
local function raidId()
	for _, r in ipairs(RAIDS) do
		if r[1] == cfg.raid then
			return r[2]
		end
	end
	return nil
end

local function joinOnce()
	if cfg.map == "None" then
		return false, "Campaign map is None"
	end
	local r = getRemotes()
	if not r or not r.wsEvent or not r.wsFunc or not r.qsEvent then
		return false, "Remotes not found - are you in the lobby?"
	end
	local size = PARTY_SIZE[cfg.mode] or 1
	local chal = challengeList()
	r.wsEvent:FireServer("SetRunMode", "Normal")
	task.wait(0.3)
	r.wsEvent:FireServer("SetWorld", cfg.map)
	task.wait(0.4)
	r.wsEvent:FireServer("SetDifficulty", cfg.difficulty)
	task.wait(0.4)
	r.wsEvent:FireServer("SetChallenges", chal)
	task.wait(0.4)
	local ok, res = pcall(function()
		return r.wsFunc:InvokeServer("EnterQueue")
	end)
	if not ok then
		return false, "EnterQueue error: " .. tostring(res)
	end
	if res ~= true then
		return false, "EnterQueue rejected: " .. tostring(res)
	end
	task.wait(0.4)
	r.qsEvent:FireServer("PartySizeSelected", size)
	task.wait(0.3)
	r.qsEvent:FireServer("Created")
	return true, ("Campaign: %s / %s / %s"):format(tostring(cfg.map), tostring(cfg.difficulty), tostring(cfg.mode))
end

local function joinRaidOnce()
	local id = raidId()
	if not id then
		return false, "Raid is None"
	end
	local r = getRemotes()
	if not r or not r.wsEvent or not r.rqEvent or not r.rqFunc then
		return false, "Raid remotes not found - in the lobby?"
	end
	local size = PARTY_SIZE[cfg.raidMode] or 1
	local function fire(remote, ...)
		local args = table.pack(...)
		local ok, err = pcall(function()
			remote:FireServer(table.unpack(args, 1, args.n))
		end)
		return ok, err
	end
	-- the game's own order: SelectRaid, SetDifficulty, EnterQueue, SelectRaid, PartySizeSelected, Created
	local ok1, e1 = fire(r.rqEvent, "SelectRaid", id)
	if not ok1 then
		return false, "SelectRaid error: " .. tostring(e1)
	end
	task.wait(0.15)
	fire(r.wsEvent, "SetDifficulty", cfg.raidDifficulty)
	task.wait(0.15)
	local ok, res = pcall(function()
		return r.rqFunc:InvokeServer("EnterQueue")
	end)
	if not ok then
		return false, ("EnterQueue error (id=%s): %s"):format(id, tostring(res))
	end
	if res ~= true then
		return false, ("EnterQueue rejected (id=%s): %s. Wrong raid id? Use Raid Spy, then paste the id in 'Custom raid id'."):format(id, tostring(res))
	end
	fire(r.rqEvent, "SelectRaid", id) -- picked again right after EnterQueue
	task.wait(0.1)
	fire(r.rqEvent, "PartySizeSelected", size)
	task.wait(0.1)
	fire(r.rqEvent, "Created")
	return true, ("Raid: %s (%s) / %s / %s"):format(tostring(cfg.raid), id, tostring(cfg.raidDifficulty), tostring(cfg.raidMode))
end

local function joinDungeonOnce()
	local floor = tonumber(cfg.dungeonFloor)
	if not floor then
		return false, "Dungeon floor is None"
	end
	local r = getRemotes()
	if not r or not r.dqEvent or not r.dqFunc then
		return false, "Dungeon remotes not found - in the lobby?"
	end
	local size = PARTY_SIZE[cfg.dungeonMode] or 1
	local okL, limit = pcall(function()
		return r.dqFunc:InvokeServer("GetFloorLimit")
	end)
	limit = tonumber(limit)
	if okL and limit and floor > limit then
		floor = limit -- cannot enter a floor above the unlocked limit
	end
	task.wait(0.3)
	local ok, res = pcall(function()
		return r.dqFunc:InvokeServer("EnterQueue", floor)
	end)
	if not ok then
		return false, "EnterQueue error: " .. tostring(res)
	end
	if res ~= true then
		return false, "EnterQueue rejected: " .. tostring(res)
	end
	task.wait(0.4)
	r.dqEvent:FireServer("PartySizeSelected", size)
	task.wait(0.3)
	r.dqEvent:FireServer("Created")
	return true, ("Dungeon: Floor %d / %s"):format(floor, tostring(cfg.dungeonMode))
end

-- Festive event. There is no join remote: the game joins you when you step into the Festive pad (the circle with the
-- "Festive Fight: step in!" countdown) and the server answers "FestiveJoined". So: find the pad, step in, and only report
-- success when the answer arrives.
local FESTIVE = (function()
	local F = {}
	local function padParts()
		local P = game:GetService("Players")
		local pads, seen = {}, {}
		local function add(part)
			if part and part:IsA("BasePart") and not seen[part] then
				seen[part] = true
				pads[#pads + 1] = part
			end
		end
		-- 1) the pad a "Festive ..." label hangs on (CountdownLabel / PlayerCountLabel / Difficulty)
		local roots = { workspace }
		local pg = P.LocalPlayer and P.LocalPlayer:FindFirstChildOfClass("PlayerGui")
		if pg then
			roots[#roots + 1] = pg
		end
		for _, root in ipairs(roots) do
			for _, d in ipairs(root:GetDescendants()) do
				if d:IsA("TextLabel") and d.Text:lower():find("festive", 1, true) and (d.Name == "CountdownLabel" or d.Name == "PlayerCountLabel" or d.Name == "Difficulty") then
					local g = d:FindFirstAncestorWhichIsA("BillboardGui") or d:FindFirstAncestorWhichIsA("SurfaceGui")
					if g then
						local a = g.Adornee or g.Parent
						if a and a:IsA("Attachment") then
							a = a.Parent
						end
						if a and a:IsA("Model") then
							a = a.PrimaryPart or a:FindFirstChildWhichIsA("BasePart", true)
						end
						add(a)
					end
				end
			end
		end
		for _, d in ipairs(workspace:GetDescendants()) do
			-- 2) the model that holds the "Festive" configuration: its touch parts (or its biggest part)
			if d:IsA("Configuration") and d.Name == "Festive" and d.Parent and d.Parent ~= workspace then
				local found = false
				for _, x in ipairs(d.Parent:GetDescendants()) do
					if x:IsA("BasePart") and x:FindFirstChildOfClass("TouchInterest") then
						add(x)
						found = true
					end
				end
				if not found then
					add(d.Parent:FindFirstChildWhichIsA("BasePart", true))
				end
			-- 3) any touch part with "festive" in its path
			elseif d:IsA("BasePart") and d:FindFirstChildOfClass("TouchInterest") and d:GetFullName():lower():find("festive", 1, true) then
				add(d)
			end
		end
		return pads
	end

	function F.join()
		local r = getRemotes()
		if not r or not r.fqEvent then
			return false, "Festive remotes not found - is the event running?"
		end
		local char = game:GetService("Players").LocalPlayer.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if not hrp then
			return false, "Character not found"
		end
		local joined = false
		local conn = r.fqEvent.OnClientEvent:Connect(function(a)
			if a == "FestiveJoined" then
				joined = true
			end
		end)
		local function waitJoined(sec)
			local t = os.clock()
			while not joined and os.clock() - t < sec do
				task.wait(0.1)
			end
			return joined
		end
		local tried = 0
		for _, part in ipairs(padParts()) do
			if joined or tried >= 8 then
				break
			end
			tried = tried + 1
			if firetouchinterest then
				pcall(firetouchinterest, hrp, part, 0)
				task.wait(0.1)
				pcall(firetouchinterest, hrp, part, 1)
				waitJoined(1)
			end
			if not joined then
				hrp.CFrame = part.CFrame + Vector3.new(0, part.Size.Y / 2 + 3, 0) -- step into it
				waitJoined(2.5)
			end
		end
		conn:Disconnect()
		if joined then
			return true, "Event: Festive"
		end
		if tried == 0 then
			return false, "Festive pad not found - go to the lobby (see 'Festive pad info')"
		end
		return false, ("Festive: stepped on %d pad(s) but the server did not answer"):format(tried)
	end

	function F.info()
		local out = {}
		for _, part in ipairs(padParts()) do
			local p, z = part.Position, part.Size
			out[#out + 1] = ("%s | %s | pos %d,%d,%d | size %dx%dx%d | touch %s"):format(
				part.Name,
				part:GetFullName(),
				math.floor(p.X + 0.5), math.floor(p.Y + 0.5), math.floor(p.Z + 0.5),
				math.floor(z.X + 0.5), math.floor(z.Y + 0.5), math.floor(z.Z + 0.5),
				part:FindFirstChildOfClass("TouchInterest") and "yes" or "no"
			)
		end
		return out
	end
	return F
end)()

-- joins whichever of Campaign / Raid / Dungeon / Event is not "None"
local function joinSelected()
	local active = {}
	if cfg.map ~= "None" then
		active[#active + 1] = joinOnce
	end
	if cfg.raid ~= "None" then
		active[#active + 1] = joinRaidOnce
	end
	if tonumber(cfg.dungeonFloor) then
		active[#active + 1] = joinDungeonOnce
	end
	if cfg.event == "Festive" then
		active[#active + 1] = FESTIVE.join
	end
	if #active > 1 then
		return false, "Only one of Campaign / Raid / Dungeon / Event can be active. Set the others to None."
	end
	if #active == 0 then
		if cfg.event == "Halloween" then
			return nil -- Halloween does nothing
		end
		return false, "Select a Map, a Raid, a Dungeon floor or an Event first."
	end
	return active[1]()
end

local function leaveQueue()
	local r = getRemotes()
	local done = false
	if r and r.qsEvent then
		r.qsEvent:FireServer("Exited")
		done = true
	end
	if r and r.rqEvent then
		r.rqEvent:FireServer("Exited")
		done = true
	end
	if r and r.dqEvent then
		r.dqEvent:FireServer("Exited")
		done = true
	end
	if r and r.fqEvent then
		r.fqEvent:FireServer("Exited")
		done = true
	end
	return done
end

---------------------------------------------------------------- auto card (in-match)
-- Card UI structure found with the scanner:
--   PlayerGui.Frames.Upgrades.Holder.Selection1..N      (ImageButton, 3-5 offers; name in .ItemTitle)
--   PlayerGui.Frames.Upgrades.RerollFrame.RerollButton  (re-roll the offers)
--   PlayerGui.Frames.Upgrades.RerollFrame.BanishButton  (press it, then press the card to remove)
-- Picking = pressing the card button, so the game itself sends the choice.
local WEAPONS = {
	"Daggers", "Bow", "Sword", "Shotgun", "Revolver", "Frost Walker", "Paintball Gun", "Poison Flask",
	"Ninja Star", "Spike Ball", "Flame Walker", "Lightning Staff", "Bananarang", "Sniper", "Axe", "Missile",
	"Firestaff", "Tornado", "Flamethrower", "Aura", "Pumpkin Staff", "Minigun", "Ban Hammer", "Trident",
	"Laserbeam", "Excalibur", "Cursed Diary", "Subspace Tripmine", "Mjolnir", "Aegis", "Void Scythe",
	"Jack-o'-Launcher", "Inferno Sword",
}
local CARDS = {
	"Armor", "Attack Speed", "Crit Chance", "Crit Damage", "Damage", "Health", "Knock Resistance", "Luck",
	"Movement Speed", "Projectile Speed", "Regen", "Blaze", "Boss Damage", "Demon Slayer", "Firestorm",
	"Freeze", "Frostwater", "Landslide", "Lifesteal", "Lightning Rod", "Nightshade", "Piercing", "Prismatic",
	"Purity", "Ricochet", "Size", "Stand Strong", "Thorns", "XP Gain", "Giant Strength", "Projectile Count",
	"Soul Swiftness", "Wind Blessing", "Extra Jump", "Multishot", "Power Trio", "Undying",
}
local BANISH_ALL = {}
for _, n in ipairs(WEAPONS) do
	BANISH_ALL[#BANISH_ALL + 1] = n
end
for _, n in ipairs(CARDS) do
	BANISH_ALL[#BANISH_ALL + 1] = n
end

local function norm(s)
	return (tostring(s or ""):lower():gsub("[^%w]", ""))
end
-- alternative spellings that may appear in the game
local ALIAS = { pumpkinstaff = { "pumkinstaff" }, mjolnir = { "mjolnier" }, critchance = { "critchange" } }
local function nameMatches(offered, listed)
	local a, b = norm(offered), norm(listed)
	if a == b then
		return true
	end
	for _, al in ipairs(ALIAS[b] or {}) do
		if a == al then
			return true
		end
	end
	return false
end
local function inList(list, name)
	for _, n in ipairs(list or {}) do
		if nameMatches(name, n) then
			return true
		end
	end
	return false
end
-- multi-select result (set) -> array in list order
local function toArray(order, sel)
	local out = {}
	for _, n in ipairs(order) do
		if type(sel) == "table" and sel[n] then
			out[#out + 1] = n
		end
	end
	return out
end

local function localPG()
	return game:GetService("Players").LocalPlayer:FindFirstChild("PlayerGui")
end

local function isShown(o)
	local pg = localPG()
	local p = o
	while p and p ~= pg do
		if p:IsA("GuiObject") and not p.Visible then
			return false
		end
		if p:IsA("ScreenGui") and not p.Enabled then
			return false
		end
		p = p.Parent
	end
	return true
end

local function cleanText(t)
	t = tostring(t or ""):gsub("<[^>]+>", "")
	t = t:gsub("%s+", " ")
	return (t:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function cardUI()
	local pg = localPG()
	local f = pg and pg:FindFirstChild("Frames")
	local up = f and f:FindFirstChild("Upgrades")
	return up, up and up:FindFirstChild("Holder"), up and up:FindFirstChild("RerollFrame")
end

local function getCards()
	local up, holder = cardUI()
	if not up or not holder or not isShown(up) then
		return nil
	end
	local cards = {}
	for _, c in ipairs(holder:GetChildren()) do
		if c:IsA("GuiButton") and c.Name:match("^Selection%d+$") and isShown(c) then
			local t = c:FindFirstChild("ItemTitle")
			cards[#cards + 1] = { btn = c, name = cleanText(t and t.Text), x = c.AbsolutePosition.X }
		end
	end
	table.sort(cards, function(a, b)
		return a.x < b.x
	end)
	return (#cards > 0) and cards or nil
end

-- Several ways to press a GUI button. The first one that visibly works is remembered (bestMethod).
local function centerOf(b)
	local gui = b:FindFirstAncestorOfClass("ScreenGui")
	local inset = Vector2.zero
	if not (gui and gui.IgnoreGuiInset) then
		inset = game:GetService("GuiService"):GetGuiInset()
	end
	local p = b.AbsolutePosition + b.AbsoluteSize / 2 + inset
	return p.X, p.Y
end

local METHODS = {
	{
		"signal",
		function(b)
			if not firesignal then
				return false
			end
			local ran = false
			for _, name in ipairs({ "MouseButton1Click", "Activated" }) do
				local ok = pcall(function()
					firesignal(b[name])
				end)
				ran = ran or ok
			end
			return ran
		end,
	},
	{
		"connections",
		function(b)
			if not getconnections then
				return false
			end
			local n = 0
			for _, name in ipairs({ "MouseButton1Click", "Activated", "MouseButton1Down", "MouseButton1Up" }) do
				local ok, list = pcall(getconnections, b[name])
				if ok and type(list) == "table" then
					for _, c in ipairs(list) do
						if type(c.Function) == "function" then
							pcall(c.Function)
						elseif c.Fire then
							pcall(function()
								c:Fire()
							end)
						end
						n += 1
					end
				end
			end
			return n > 0
		end,
	},
	{
		"click",
		function(b)
			local okS, vim = pcall(function()
				return game:GetService("VirtualInputManager")
			end)
			if not okS or not vim then
				return false
			end
			local x, y = centerOf(b)
			vim:SendMouseButtonEvent(x, y, 0, true, game, 0)
			task.wait(0.06)
			vim:SendMouseButtonEvent(x, y, 0, false, game, 0)
			return true
		end,
	},
	{
		"touch",
		function(b)
			local okS, vim = pcall(function()
				return game:GetService("VirtualInputManager")
			end)
			if not okS or not vim then
				return false
			end
			local x, y = centerOf(b)
			vim:SendTouchEvent(1, 0, x, y)
			task.wait(0.06)
			vim:SendTouchEvent(1, 2, x, y)
			return true
		end,
	},
}
-- button signals first (no screen click); real clicks/touches only as a last resort and never for cards;
-- the method that worked last time is remembered between sessions
local PREF = { connections = 1, signal = 2, click = 3, touch = 4 }
table.sort(METHODS, function(a, b)
	return PREF[a[1]] < PREF[b[1]]
end)
local bestMethod = nil
for i, m in ipairs(METHODS) do
	if m[1] == cfg.pressMethod then
		bestMethod = i
	end
end

-- press once with the best known method, no verification
local function isClickMethod(i)
	return METHODS[i][1] == "click" or METHODS[i][1] == "touch"
end
local function pressRaw(btn) -- never clicks the screen
	for i, m in ipairs(METHODS) do
		if not isClickMethod(i) then
			local ok, res = pcall(m[2], btn)
			if ok and res ~= false then
				return true
			end
		end
	end
	return false
end

-- press and check (up to ~1s per method) that something changed; falls through to the next method otherwise
local function pressVerified(btn, check, noClick)
	local order = {}
	if bestMethod and not (noClick and isClickMethod(bestMethod)) then
		order[1] = bestMethod
	end
	for i = 1, #METHODS do
		if i ~= bestMethod and not (noClick and isClickMethod(i)) then
			order[#order + 1] = i
		end
	end
	for _, i in ipairs(order) do
		local ok, res = pcall(METHODS[i][2], btn)
		if ok and res ~= false then
			for _ = 1, 20 do
				task.wait(0.05)
				if check() then
					bestMethod = i
					if cfg.pressMethod ~= METHODS[i][1] then
						cfg.pressMethod = METHODS[i][1]
						save()
					end
					return true, METHODS[i][1]
				end
			end
		end
	end
	return false
end

-- wait until every card stopped moving (the reveal animation is over); returns false if the offer vanished
local function cardsLayout()
	local cards = getCards()
	if not cards then
		return nil
	end
	local parts = {}
	for _, c in ipairs(cards) do
		local p, sz = c.btn.AbsolutePosition, c.btn.AbsoluteSize
		parts[#parts + 1] = string.format("%d,%d,%d,%d", p.X, p.Y, sz.X, sz.Y)
	end
	return table.concat(parts, "|")
end
local function waitSettled(maxWait)
	local t0, last, stable = os.clock(), nil, 0
	while os.clock() - t0 < maxWait do
		local lay = cardsLayout()
		if not lay then
			return false
		end
		if lay == last then
			stable += 1
			if stable >= 3 then
				return true
			end
		else
			stable, last = 0, lay
		end
		task.wait(0.05)
	end
	return true
end

local function frameButton(word)
	local _, _, rf = cardUI()
	if not rf then
		return nil
	end
	for _, c in ipairs(rf:GetDescendants()) do
		if c:IsA("GuiButton") and c.Name:lower():find(word, 1, true) and isShown(c) then
			return c
		end
	end
	return nil
end

local function noti(title, desc, t)
	UI.CreateNoti({ Title = title, Desc = desc, ShowTime = t or 3 })
end

-- pick the first offered weapon/card that is in the Weapons or Cards list
local function chooseCard(cards)
	for _, c in ipairs(cards) do
		if inList(cfg.weaponsWanted, c.name) or inList(cfg.cardsWanted, c.name) then
			return c
		end
	end
	return nil
end

local function offerSig()
	local cards = getCards()
	if not cards then
		return nil
	end
	local names = {}
	for _, c in ipairs(cards) do
		names[#names + 1] = c.name
	end
	return table.concat(names, "|")
end

local cardAuto, cardToken = false, nil
local lastSig, lastAt, rerolls, banishes, failedSig = "", 0, 0, 0, nil
local function cardStep()
	local sig = offerSig()
	if not sig then
		lastSig, rerolls, banishes, failedSig = "", 0, 0, nil
		return
	end
	if sig == lastSig and os.clock() - lastAt < 4 then
		return -- this offer was already handled
	end
	lastSig, lastAt = sig, os.clock()
	waitSettled(3)
	local cards = getCards()
	if not cards then
		return
	end
	sig = offerSig() or sig -- the offer may still have been filling in: use what is on screen now
	lastSig = sig
	local function changed()
		return offerSig() ~= sig
	end
	-- press a card and only report success if the offer really changed
	local function choose(c, label)
		local ok = pressVerified(c.btn, changed, true)
		if ok then
			noti("Auto Card", label .. c.name, 3)
			return true
		end
		if failedSig ~= sig then
			failedSig = sig
			noti("Auto Card", "Could not press: " .. c.name, 4)
		end
		return false
	end

	local pick = chooseCard(cards)
	if pick then
		choose(pick, "Picked: ")
		return
	end

	-- nothing wanted: banish an unwanted card (opt-in, only after a press method was verified once)
	if cfg.cardBanish and bestMethod and banishes < 3 then
		for _, c in ipairs(cards) do
			if inList(cfg.banishList, c.name) then
				local bb = frameButton("banish")
				if bb then
					pressRaw(bb)
					task.wait(0.5)
					if choose(c, "Banished: ") then
						banishes += 1
						return
					end
				end
				break
			end
		end
	end

	local mode = cfg.cardFallback
	if mode == "Do nothing" then
		return
	end
	if mode == "Reroll" and rerolls < (tonumber(cfg.cardMaxRerolls) or 0) then
		local rb = frameButton("reroll")
		if rb then
			local ok = pressVerified(rb, changed, true)
			if ok then
				rerolls += 1
				noti("Auto Card", "Reroll " .. rerolls .. "/" .. tostring(cfg.cardMaxRerolls), 2)
				return
			end
		end
	end
	local fallback = cards[1]
	for _, c in ipairs(cards) do
		if not inList(cfg.banishList, c.name) then
			fallback = c
			break
		end
	end
	choose(fallback, "Picked: ")
end

---------------------------------------------------------------- auto bubble (in-match)
---------------------------------------------------------------- oxygen reading
-- Returns oxygen as a percentage (0-100) and a short description of where it came from.
-- Order: attributes -> Value objects -> an "oxygen" bar in PlayerGui.
local function percentFromGui(o)
	if o:IsA("TextLabel") or o:IsA("TextButton") then
		local txt = cleanText(o.Text)
		local a, b = txt:match("(%d+%.?%d*)%s*/%s*(%d+%.?%d*)")
		if a and b and tonumber(b) > 0 then
			return tonumber(a) / tonumber(b) * 100
		end
		local pct = txt:match("(%d+%.?%d*)%s*%%")
		if pct then
			return tonumber(pct)
		end
		return nil
	end
	if o:IsA("GuiObject") then
		local p = o.Parent
		if p and p:IsA("GuiObject") then
			local ps, os_ = p.AbsoluteSize, o.AbsoluteSize
			if ps.X >= ps.Y and ps.X > 0 then
				return math.clamp(os_.X / ps.X * 100, 0, 100)
			elseif ps.Y > 0 then
				return math.clamp(os_.Y / ps.Y * 100, 0, 100)
			end
		end
	end
	return nil
end

local function fromAttributes(inst)
	local cur, max
	for name, v in pairs(inst:GetAttributes()) do
		local n = name:lower()
		if type(v) == "number" and n:find("oxygen", 1, true) then
			if n:find("max", 1, true) then
				max = v
			else
				cur = cur or v
			end
		end
	end
	if cur then
		if max and max > 0 then
			return math.clamp(cur / max * 100, 0, 100)
		end
		if cur <= 1 then
			return cur * 100
		end
		return math.clamp(cur, 0, 100)
	end
	return nil
end

local function fromValues(root)
	local cur, max
	for _, v in ipairs(root:GetDescendants()) do
		if (v:IsA("NumberValue") or v:IsA("IntValue")) and v.Name:lower():find("oxygen", 1, true) then
			if v.Name:lower():find("max", 1, true) then
				max = v.Value
			else
				cur = cur or v.Value
			end
		end
	end
	if cur then
		if max and max > 0 then
			return math.clamp(cur / max * 100, 0, 100)
		end
		if cur <= 1 then
			return cur * 100
		end
		return math.clamp(cur, 0, 100)
	end
	return nil
end

local oxyGui, oxyGuiTry = nil, 0
local function findOxygenGui()
	local pg = localPG()
	if not pg then
		return nil
	end
	for _, d in ipairs(pg:GetDescendants()) do
		if d:IsA("GuiObject") then
			local n = d.Name:lower()
			if n:find("oxygen", 1, true) or n:find("breath", 1, true) then
				local cands = { d }
				for _, c in ipairs(d:GetDescendants()) do
					cands[#cands + 1] = c
				end
				for _, c in ipairs(cands) do
					if c:IsA("GuiObject") then
						local cn = c.Name:lower()
						if
							(c:IsA("TextLabel") or cn:find("fill", 1, true) or cn:find("bar", 1, true) or cn:find("progress", 1, true))
							and percentFromGui(c)
						then
							return c
						end
					end
				end
			end
		end
	end
	return nil
end

local function readOxygen()
	local lp = game:GetService("Players").LocalPlayer
	local char = lp.Character
	-- 1) attributes and Value objects
	for _, inst in ipairs({ lp, char, char and char:FindFirstChildOfClass("Humanoid") }) do
		local p = inst and fromAttributes(inst)
		if p then
			return p, "attribute on " .. inst.Name
		end
	end
	for _, root in ipairs({ char, lp:FindFirstChild("leaderstats"), lp:FindFirstChild("Data") }) do
		local p = root and fromValues(root)
		if p then
			return p, "value in " .. root.Name
		end
	end
	-- 2) an oxygen bar / label in the UI (cached)
	if not (oxyGui and oxyGui.Parent) and os.clock() - oxyGuiTry > 2 then
		oxyGuiTry = os.clock()
		oxyGui = findOxygenGui()
	end
	if oxyGui and oxyGui.Parent then
		local p = percentFromGui(oxyGui)
		if p then
			return p, "ui: " .. oxyGui.Name
		end
	end
	return nil, "not found"
end

local RunService = game:GetService("RunService")
local bubbleAuto, bubbleToken = false, nil
local bubbleBusy = false -- true while the bubble loop is moving the character
local dodgeBusy = false -- true while Auto Dodge / Auto Raid has control of the character (other loops wait)
local dodgeHit, raidHold, raidLava = false, false, false -- dodgeBusy = dodgeHit or raidHold; raidLava = Auto Raid is moving over the lava rocks
local bubbleCache, bubbleCacheAt, bubbleVisited = {}, 0, {}

local function objPos(o)
	if o:IsA("Model") then
		return o:GetPivot().Position
	end
	return o.Position
end

local function bubbleCandidates(hrp, char)
	if os.clock() - bubbleCacheAt > 1 then
		bubbleCacheAt = os.clock()
		bubbleCache = {}
		local pat = norm(cfg.bubbleName)
		if pat == "" then
			pat = "bubble"
		end
		local folder = workspace:FindFirstChild("EnvironmentOxygenBubbles")
		local pool = folder and folder:GetChildren() or workspace:GetDescendants()
		for _, d in ipairs(pool) do
			if
				(d:IsA("BasePart") or d:IsA("Model"))
				and not d:IsDescendantOf(char)
				and (folder ~= nil or norm(d.Name):find(pat, 1, true))
			then
				bubbleCache[#bubbleCache + 1] = d
			end
		end
	end
	local out = {}
	for _, d in ipairs(bubbleCache) do
		if d.Parent and (not bubbleVisited[d] or os.clock() - bubbleVisited[d] > 8) then
			local p = objPos(d)
			out[#out + 1] = { inst = d, pos = p, dist = (p - hrp.Position).Magnitude }
		end
	end
	table.sort(out, function(a, b)
		return a.dist < b.dist
	end)
	return out
end

local function bubbleLoop(token)
	local warnedOxy = false
	while bubbleAuto and bubbleToken == token do
		local char = game:GetService("Players").LocalPlayer.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not hrp or not hum or hum.Health <= 0 then
			task.wait(1)
		elseif dodgeBusy then
			task.wait(0.1)
		else
			local oxy = readOxygen()
			local thr = tonumber(cfg.bubbleBelow) or 80
			if oxy == nil and not warnedOxy then
				warnedOxy = true
				noti("Auto Bubble", "Oxygen not found - collecting bubbles without a limit", 5)
			end
			if oxy and oxy >= thr then
				task.wait(0.5) -- oxygen is above the limit: stay where you are
			else
			local target = bubbleCandidates(hrp, char)[1]
			if not target then
				task.wait(0.5)
			else
				local started = os.clock()
				bubbleBusy = true
				while bubbleAuto and bubbleToken == token and not dodgeBusy and os.clock() - started < 20 do
					local inst = target.inst
					if not inst.Parent or not hrp.Parent or hum.Health <= 0 then
						break
					end
					local dir = objPos(inst) - hrp.Position
					if dir.Magnitude < 3 then
						break
					end
					if cfg.bubbleMode == "Tween" then
						local dt = RunService.Heartbeat:Wait()
						local step = math.min(math.max(tonumber(cfg.bubbleSpeed) or 20, 1) * dt, dir.Magnitude)
						hrp.CFrame = hrp.CFrame + dir.Unit * step
						hrp.AssemblyLinearVelocity = Vector3.zero
					else
						hum:MoveTo(objPos(inst))
						task.wait(0.25)
					end
				end
				if not dodgeBusy then
					bubbleVisited[target.inst] = os.clock()
				end
				bubbleBusy = false
			end
			end
		end
	end
end

---------------------------------------------------------------- auto rift (in-match)
-- Rift objects live in workspace.Map.RiftRuntime (found with the scanner):
--   Rift (Model)  |  Shard.Crystal (MeshParts)  |  Checkpoint.Circle (MeshPart)
-- It goes to the nearest one of the target types chosen in the menu.
-- Safe = Roblox walking (Humanoid:MoveTo), Tween = moves at the "Tween speed" set in the menu.
-- With "Stay at rift" on it stays next to the rift while it exists. Auto Bubble has priority (oxygen).
local riftAuto, riftToken = false, nil
local riftBusy = false -- true while the rift loop is moving the character
local flyBusy = false -- true while Auto Farm (fly) is moving the character
local riftCache, riftCacheAt, riftVisited = {}, 0, {}
local RIFT_TARGETS = { "Rift", "Crystal", "Circle" } -- every rift object type is targeted

local function riftCandidates(hrp, char)
	if os.clock() - riftCacheAt > 1 then
		riftCacheAt = os.clock()
		riftCache = {}
		local map = workspace:FindFirstChild("Map")
		local root = map and map:FindFirstChild("RiftRuntime")
		if root then
			local want = {}
			for _, n in ipairs(RIFT_TARGETS) do
				want[norm(n)] = true
			end
			for _, d in ipairs(root:GetDescendants()) do
				if (d:IsA("BasePart") or d:IsA("Model")) and want[norm(d.Name)] then
					riftCache[#riftCache + 1] = d
				end
			end
		end
	end
	local set = {}
	for _, d in ipairs(riftCache) do
		set[d] = true
	end
	local out = {}
	for _, d in ipairs(riftCache) do
		if d.Parent and (not riftVisited[d] or os.clock() - riftVisited[d] > 8) then
			-- skip parts that belong to a model that is already a candidate
			local nested, p = false, d.Parent
			while p and p ~= workspace do
				if set[p] then
					nested = true
					break
				end
				p = p.Parent
			end
			if not nested then
				local pos = objPos(d)
				out[#out + 1] = { inst = d, pos = pos, dist = (pos - hrp.Position).Magnitude }
			end
		end
	end
	table.sort(out, function(a, b)
		return a.dist < b.dist
	end)
	return out
end

local function riftLoop(token)
	while riftAuto and riftToken == token do
		local char = game:GetService("Players").LocalPlayer.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not hrp or not hum or hum.Health <= 0 then
			task.wait(1)
		elseif bubbleBusy or dodgeBusy then
			task.wait(0.3) -- oxygen first
		else
			local target = riftCandidates(hrp, char)[1]
			if not target then
				task.wait(0.5)
			else
				local started = os.clock()
				riftBusy = true
				while riftAuto and riftToken == token and not bubbleBusy and not dodgeBusy and os.clock() - started < 25 do
					local inst = target.inst
					if not inst.Parent or not hrp.Parent or hum.Health <= 0 then
						break
					end
					local pos = objPos(inst)
					local dir = pos - hrp.Position
					if dir.Magnitude < 4 then
						if not cfg.riftStay then
							break
						end
						task.wait(0.3) -- stay next to the rift
						started = os.clock()
					elseif cfg.riftMode == "Tween" then
						local dt = RunService.Heartbeat:Wait()
						local step = math.min(math.max(tonumber(cfg.riftSpeed) or 20, 1) * dt, dir.Magnitude)
						hrp.CFrame = hrp.CFrame + dir.Unit * step
						hrp.AssemblyLinearVelocity = Vector3.zero
					else
						hum:MoveTo(pos)
						task.wait(0.25)
					end
				end
				if not dodgeBusy then
					riftVisited[target.inst] = os.clock()
				end
				riftBusy = false
			end
		end
	end
	riftBusy = false
end

---------------------------------------------------------------- auto farm modes: walking (in-match)
-- Auto Farm has three modes (the "Mode" dropdown, default Walk Around):
--   Fly(risk)      = flies in a circle in the air (next section)
--   Walk Around    = walks to random points around where it was switched on (Roblox walking, Humanoid:MoveTo)
--   Walk Circle    = walks around a circle on the ground (Humanoid:MoveTo)
-- "Distance" is the radius of all three. The walking modes pause while Auto Dodge, Auto Bubble or Auto Rift moves you.
local flyAuto, flyToken = false, nil
local function groundAt(pos, char)
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { char }
	params.FilterType = Enum.RaycastFilterType.Exclude
	local hit = workspace:Raycast(pos + Vector3.new(0, 60, 0), Vector3.new(0, -200, 0), params)
	return hit and hit.Position.Y or pos.Y
end

local function walkLoop(token)
	local center
	while flyAuto and flyToken == token do
		local char = game:GetService("Players").LocalPlayer.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not hrp or not hum or hum.Health <= 0 then
			center = nil
			task.wait(1)
		elseif bubbleBusy or riftBusy or dodgeBusy then
			center = nil -- take a new centre after the bubble/rift/dodge
			task.wait(0.3)
		else
			center = center or hrp.Position
			local r = math.max(tonumber(cfg.flyDistance) or 30, 5)
			local ang, dist = math.random() * math.pi * 2, 5 + math.random() * (r - 5)
			local flat = center + Vector3.new(math.cos(ang) * dist, 0, math.sin(ang) * dist)
			local target = Vector3.new(flat.X, groundAt(flat, char) + 3, flat.Z)
			hum:MoveTo(target)
			local t0 = os.clock()
			while flyAuto and flyToken == token and not bubbleBusy and not riftBusy and not dodgeBusy and os.clock() - t0 < 6 do
				local dx, dz = hrp.Position.X - target.X, hrp.Position.Z - target.Z
				if math.sqrt(dx * dx + dz * dz) < 3 then
					break
				end
				task.wait(0.2)
			end
			task.wait(0.3 + math.random() * 1.2) -- short pause like a player
		end
	end
end

local function walkCircleLoop(token)
	local center, ang, pointAt
	while flyAuto and flyToken == token do
		local char = game:GetService("Players").LocalPlayer.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not hrp or not hum or hum.Health <= 0 then
			center = nil
			task.wait(1)
		elseif bubbleBusy or riftBusy or dodgeBusy then
			task.wait(0.3)
		else
			if not center then
				center, ang, pointAt = hrp.Position, 0, os.clock()
			end
			local r = math.max(tonumber(cfg.flyDistance) or 30, 5)
			local flat = center + Vector3.new(math.cos(ang) * r, 0, math.sin(ang) * r)
			local target = Vector3.new(flat.X, groundAt(flat, char) + 3, flat.Z)
			hum:MoveTo(target)
			local dx, dz = hrp.Position.X - target.X, hrp.Position.Z - target.Z
			if math.sqrt(dx * dx + dz * dz) < 4 or os.clock() - pointAt > 3 then
				ang += 0.4 -- next point along the circle
				pointAt = os.clock()
			end
			task.wait(0.1)
		end
	end
end

---------------------------------------------------------------- auto farm: fly in a circle (in-match)
-- Flies around a circle. Centre = where you were when it was switched on,
-- Distance = radius (studs), Height = height above the ground at the centre, Speed = studs per second.
-- Auto Bubble and Auto Rift have priority (they take over, then the circle continues).
local function flyLoop(token)
	local center, ground, angle, cur
	while flyAuto and flyToken == token do
		local char = game:GetService("Players").LocalPlayer.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not hrp or not hum or hum.Health <= 0 then
			center, ground, cur = nil, nil, nil
			flyBusy = false
			task.wait(1)
		elseif bubbleBusy or riftBusy or dodgeBusy then
			flyBusy = false
			cur = nil -- take over from the real position after the trip
			hum.PlatformStand = false
			RunService.Heartbeat:Wait()
		else
			local r = math.clamp(tonumber(cfg.flyDistance) or 30, 1, 100)
			local h = math.clamp(tonumber(cfg.flyHeight) or 25, 1, 100)
			local sp = math.clamp(tonumber(cfg.flySpeed) or 30, 1, 100)
			if not center then
				center = hrp.Position
				ground = groundAt(center, char)
			end
			local dt = RunService.Heartbeat:Wait()
			flyBusy = true
			angle = (angle or 0) + math.min(sp / r, 6) * dt -- angular speed so the linear speed is ~Speed
			local target = Vector3.new(center.X + math.cos(angle) * r, ground + h, center.Z + math.sin(angle) * r)
			cur = cur or hrp.Position
			local delta = target - cur
			local dist = delta.Magnitude
			local step = math.max(sp * 2, 40) * dt -- catches up smoothly, never a teleport
			cur = (dist <= step) and target or (cur + delta.Unit * step)
			local tangent = Vector3.new(-math.sin(angle), 0, math.cos(angle))
			hum.PlatformStand = true
			hrp.CFrame = CFrame.lookAt(cur, cur + tangent)
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.AssemblyAngularVelocity = Vector3.zero
		end
	end
	flyBusy = false
	local char = game:GetService("Players").LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.PlatformStand = false
	end
end

-- starts the loop of the selected Auto Farm mode (a new token stops the previous loop)
local function startFarm()
	local token = {}
	flyToken = token
	if cfg.flyMode == "Fly(risk)" then
		task.spawn(flyLoop, token)
	elseif cfg.flyMode == "Walk Circle" then
		task.spawn(walkCircleLoop, token)
	else
		task.spawn(walkLoop, token)
	end
end

---------------------------------------------------------------- auto dodge (hit circles)
-- Hit circles are found by NAME: every Part/Model in workspace whose name contains one of the words in
-- "Hit circle names" (comma separated) is treated as a circle on the ground. The circle radius is taken from the
-- part size (half of its second-largest side, so flat discs and balls both work). If you stand inside one,
-- you are moved straight out of it (Safe = Humanoid:MoveTo, Tween = fast CFrame steps at "Dodge speed").
-- The names are a guess: stand next to a circle and use Object Spy (Raid tab) to see the real names.
-- Auto Dodge (always) / Boss Dodge (only while a boss is alive) / Auto Raid (while it is on). Circles AND lines are avoided.
local Players = game:GetService("Players")
local dodgeOn = { campaign = false, campaignBoss = false, raid = false }
local dodgeToken = nil
local dodgeSet, dodgePats, dodgeKey = {}, {}, nil

local function splitNames(text)
	local out = {}
	for part in tostring(text or ""):gmatch("[^,;|]+") do
		local n = norm(part)
		if n ~= "" then
			out[#out + 1] = n
		end
	end
	return out
end

-- does the text contain one of the (normalised) names?
local function nameHit(text, pats)
	local n = norm(text)
	for _, p in ipairs(pats) do
		if n:find(p, 1, true) then
			return true
		end
	end
	return false
end

local bossCache, bossAt = false, 0
local function bossExists()
	if os.clock() - bossAt > 2 then
		bossAt = os.clock()
		bossCache = false
		local pats = splitNames(RN.boss)
		if #pats == 0 then
			pats = { "boss" }
		end
		for _, h in ipairs(workspace:GetDescendants()) do
			if h:IsA("Humanoid") and h.Health > 0 then
				local m = h.Parent
				if m and not Players:GetPlayerFromCharacter(m) then
					if nameHit(m.Name, pats) or nameHit(h.DisplayName, pats) then
						bossCache = true
						break
					end
				end
			end
		end
	end
	return bossCache
end

-- hit circle names that are active right now (nil = nothing to dodge at the moment)
local function activePatterns()
	local set, any = {}, false
	local function add(list)
		any = true
		for _, p in ipairs(list) do
			set[p] = true
		end
	end
	local generic = splitNames(cfg.dodgePatterns)
	if dodgeOn.campaign then
		add(generic)
	end
	if dodgeOn.campaignBoss and bossExists() then
		add(generic)
	end
	if dodgeOn.raid then
		add(generic)
		add(splitNames(RN.hazards))
	end
	if not any then
		return nil
	end
	local out = {}
	for p in pairs(set) do
		out[#out + 1] = p
	end
	table.sort(out)
	return out
end

-- flat red parts (telegraph lines): thin, large, strongly red
local function isRedFlat(d)
	if not d:IsA("BasePart") or d:IsA("Terrain") or d.Transparency >= 0.95 then
		return false
	end
	local c = d.Color
	if not (c.R > 0.65 and c.G < 0.4 and c.B < 0.4) then
		return false
	end
	local sz = d.Size
	return math.min(sz.X, sz.Y, sz.Z) <= 3 and math.max(sz.X, sz.Y, sz.Z) >= 4
end

local function isHazard(d)
	if not (d:IsA("BasePart") or d:IsA("Model")) or d:IsA("Terrain") then
		return false
	end
	local n = norm(d.Name)
	local hit = false
	for _, p in ipairs(dodgePats) do
		if n:find(p, 1, true) then
			hit = true
			break
		end
	end
	if not hit and not (cfg.dodgeRed and isRedFlat(d)) then
		return false
	end
	local m = d:IsA("Model") and d or d:FindFirstAncestorOfClass("Model")
	return not (m and Players:GetPlayerFromCharacter(m))
end

-- Is `pos` inside the hazard d (grown by `grow` studs)? Returns the penetration depth (0 = outside) and the nearest
-- point outside (exitMargin studs past the edge, same height as pos).
-- A hazard is the flat plane of the part (its thinnest side is ignored): nearly square = circle, long = line/rectangle.
local function probe(d, pos, grow, exitMargin)
	local cf, size
	if d:IsA("Model") then
		cf, size = d:GetBoundingBox()
	else
		cf, size = d.CFrame, d.Size
	end
	local dims = { { size.X, "X" }, { size.Y, "Y" }, { size.Z, "Z" } }
	table.sort(dims, function(p, q)
		return p[1] < q[1]
	end)
	local tn, an, bn = dims[1][2], dims[2][2], dims[3][2]
	local ha, hb = dims[2][1] / 2, dims[3][1] / 2
	if hb < 2 or hb > 200 then
		return 0
	end
	local lp = cf:PointToObjectSpace(pos)
	if math.abs(lp[tn]) > 60 then
		return 0
	end
	local la, lb = lp[an], lp[bn]
	local round = (d:IsA("Part") and d.Shape == Enum.PartType.Ball) or hb / math.max(ha, 0.01) < 1.25
	local ra, rb, pen
	if round then
		local r = (ha + hb) / 2
		local dist = math.sqrt(la * la + lb * lb)
		pen = r + grow - dist
		if pen <= 0 then
			return 0
		end
		local ux, uz = la, lb
		if dist < 0.1 then
			ux, uz, dist = 1, 0, 1
		end
		ra, rb = ux / dist * (r + exitMargin), uz / dist * (r + exitMargin)
	else
		local ia, ib = ha + grow - math.abs(la), hb + grow - math.abs(lb)
		if ia <= 0 or ib <= 0 then
			return 0
		end
		pen = math.min(ia, ib)
		ra, rb = la, lb
		if ia <= ib then
			ra = (la >= 0 and 1 or -1) * (ha + exitMargin)
		else
			rb = (lb >= 0 and 1 or -1) * (hb + exitMargin)
		end
	end
	local v = { X = 0, Y = 0, Z = 0 }
	v[an], v[bn], v[tn] = ra, rb, lp[tn]
	local w = cf:PointToWorldSpace(Vector3.new(v.X, v.Y, v.Z))
	return pen, Vector3.new(w.X, pos.Y, w.Z)
end

local dodgeConns = {}
local function startIndex()
	dodgeConns[#dodgeConns + 1] = workspace.DescendantAdded:Connect(function(d)
		if dodgeKey and isHazard(d) then
			dodgeSet[d] = true
		end
	end)
	dodgeConns[#dodgeConns + 1] = workspace.DescendantRemoving:Connect(function(d)
		dodgeSet[d] = nil
	end)
end
local function stopIndex()
	for _, c in ipairs(dodgeConns) do
		c:Disconnect()
	end
	dodgeConns, dodgeSet, dodgeKey = {}, {}, nil
end
local function rescan()
	for _, d in ipairs(workspace:GetDescendants()) do
		if not dodgeSet[d] and isHazard(d) then
			dodgeSet[d] = true
		end
	end
end
local function refreshIndex(pats)
	local key = table.concat(pats, ",") .. "|" .. tostring(cfg.dodgeRed)
	if key == dodgeKey then
		return
	end
	dodgeKey, dodgePats, dodgeSet = key, pats, {}
	rescan()
end

-- deepest hazard overlap at a position (used by Auto Raid to find safe rocks)
local function hazardPen(pos, grow)
	local best = 0
	for d in pairs(dodgeSet) do
		if d.Parent and (not d:IsA("BasePart") or d.Transparency < 1) then
			local pen = probe(d, pos, grow, 0)
			if pen > best then
				best = pen
			end
		end
	end
	return best
end

local function dodgeLoop(token)
	startIndex()
	local lastDanger, lastScan = 0, 0
	while dodgeToken == token do
		local pats = activePatterns()
		local char = Players.LocalPlayer.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not pats or not hrp or not hum or hum.Health <= 0 then
			dodgeHit, dodgeBusy = false, raidHold
			task.wait(0.25)
		else
			refreshIndex(pats)
			if cfg.dodgeRed and os.clock() - lastScan > 2 then
				lastScan = os.clock()
				rescan() -- picks up parts that turned red after they were created
			end
			if raidLava then
				dodgeHit, dodgeBusy = false, raidHold -- Auto Raid moves between rocks itself
				task.wait(0.1)
			else
				local margin = math.clamp(tonumber(cfg.dodgeMargin) or 6, 1, 40)
				local wpen, wtgt = 0, nil
				for d in pairs(dodgeSet) do
					if d.Parent and not d:IsDescendantOf(char) and (not d:IsA("BasePart") or d.Transparency < 1) then
						local pen, tgt = probe(d, hrp.Position, 1, margin)
						if pen > wpen then
							wpen, wtgt = pen, tgt
						end
					end
				end
				local dt = RunService.Heartbeat:Wait()
				if wtgt then
					dodgeHit, dodgeBusy, lastDanger = true, true, os.clock()
					if ((dodgeOn.raid and cfg.raidMove) or cfg.dodgeMode) == "Safe" then
						hum:MoveTo(wtgt)
						hum.Jump = true
					else
						local to = wtgt - hrp.Position
						local step = math.min(math.max(tonumber(cfg.dodgeSpeed) or 60, 5) * dt, to.Magnitude)
						if to.Magnitude > 0.01 then
							hrp.CFrame = hrp.CFrame + to.Unit * step
						end
						hrp.AssemblyLinearVelocity = Vector3.zero
					end
				elseif dodgeHit and os.clock() - lastDanger > 0.4 then
					dodgeHit, dodgeBusy = false, raidHold
				end
			end
		end
	end
	dodgeHit, dodgeBusy = false, raidHold
	stopIndex()
end

local function setDodge(key, v)
	dodgeOn[key] = v and true or false
	local anyOn = false
	for _, x in pairs(dodgeOn) do
		anyOn = anyOn or x
	end
	if anyOn and not dodgeToken then
		local token = {}
		dodgeToken = token
		task.spawn(dodgeLoop, token)
	elseif not anyOn then
		dodgeToken = nil
	end
end

---------------------------------------------------------------- auto raid (Colosseum)
-- Plays the boss phases by the boss health (the boss = the non-player Humanoid matching "Boss names",
-- otherwise the one with the most max health):
--   75%  corner zones : active while the shrines exist (no boss health needed). Visits the ShrinePoint markers that still
--                       have a shrine next to them, stays until that shrine is gone ("Max wait" is the limit), then the next.
--   50%  statues      : stands next to the statues (RaidTomb) until they are gone; "Max wait" is the limit
--   25%  lava         : stand on the rocks; when a hit zone covers your rock (or you are off the rocks) hop to the
--                       nearest rock that is not covered. Auto Dodge's pushing is paused during this phase.
-- Sand Worm / Dragon: phases by boss health too (wormStep / dragonStep); the object names are in RN at the top.
-- While Auto Raid is on, hit zone dodging is on too.
local RAID = {}
do
	local running, token = false, nil
	local bossH, bossAt = nil, 0
	local visited = {}
	local cache = {}

	local function hold(v)
		raidHold = v
		dodgeBusy = dodgeHit or v
	end

	-- boss health in percent: attributes / value objects on the boss model first (some bosses keep their real health
	-- there and the Humanoid stays at 100/100), otherwise the Humanoid
	local function bossPct(h, model)
		local m, cur, max = model or (h and h.Parent), nil, nil
		local function consider(name, v)
			local n = norm(name)
			if n == "maxhealth" or n == "maxhp" then
				max = v
			elseif n == "health" or n == "hp" or n == "currenthealth" or n == "currenthp" then
				cur = v
			end
		end
		if m then
			for k, v in pairs(m:GetAttributes()) do
				if type(v) == "number" then
					consider(k, v)
				end
			end
			if not (cur and max) then
				for _, c in ipairs(m:GetChildren()) do
					if c:IsA("NumberValue") or c:IsA("IntValue") then
						consider(c.Name, c.Value)
					end
				end
			end
		end
		if cur and max and max > 0 then
			return math.clamp(cur / max * 100, 0, 100)
		end
		-- the boss bar on the HUD (HUD.Top.RaidBoss / BossHealthBarHolder), only if it shows a "75%" or "750/1000" text
		local pg = localPG()
		local top = pg and pg:FindFirstChild("HUD") and pg.HUD:FindFirstChild("Top")
		for _, holderName in ipairs({ "RaidBoss", "BossHealthBarHolder" }) do
			local holder = top and top:FindFirstChild(holderName)
			if holder and isShown(holder) then
				for _, d in ipairs(holder:GetDescendants()) do
					if d:IsA("TextLabel") and d.Visible and d.Text ~= "" then
						local p = d.Text:match("(%d+%.?%d*)%s*%%")
						if p and tonumber(p) <= 100 then
							return tonumber(p)
						end
						local a, b = d.Text:gsub(",", ""):match("(%d+)%s*/%s*(%d+)")
						if a and tonumber(b) > 0 then
							return math.clamp(tonumber(a) / tonumber(b) * 100, 0, 100)
						end
					end
				end
			end
		end
		if h then
			return h.MaxHealth > 0 and h.Health / h.MaxHealth * 100 or 100
		end
		return nil
	end

	local function findBoss()
		if bossH and bossH.Parent and bossH.Health > 0 and os.clock() - bossAt < 3 then
			return bossH
		end
		bossAt, bossH = os.clock(), nil
		local pats, best = splitNames(RN.boss), 0
		for _, h in ipairs(workspace:GetDescendants()) do
			if h:IsA("Humanoid") and h.Health > 0 and h.Parent and not Players:GetPlayerFromCharacter(h.Parent) then
				local byName = #pats > 0 and (nameHit(h.Parent.Name, pats) or nameHit(h.DisplayName, pats))
				local score = h.MaxHealth + (byName and 1e12 or 0) + (nameHit(h.Parent.Name, { "boss" }) and 1e11 or 0)
				if score > best then
					best, bossH = score, h
				end
			end
		end
		return bossH
	end

	-- Sand Worm / Dragon: the boss model by name (a model directly in "Enemies"), found without a Humanoid
	local bossModelCache, bossModelAt = nil, 0
	local function findBossModel()
		if bossModelCache and bossModelCache.Parent and os.clock() - bossModelAt < 3 then
			return bossModelCache
		end
		bossModelAt, bossModelCache = os.clock(), nil
		local pats = splitNames(RN.boss)
		if #pats == 0 then
			return nil
		end
		for _, d in ipairs(workspace:GetDescendants()) do
			if d:IsA("Model") and d.Parent and d.Parent.Name == "Enemies" and nameHit(d.Name, pats) and d:FindFirstChildWhichIsA("BasePart") then
				bossModelCache = d
				break
			end
		end
		return bossModelCache
	end

	-- (name, health %) of the boss of the selected raid
	local function bossReading()
		if cfg.raidSelect ~= "Colosseum" then
			local m = findBossModel()
			if m then
				return m.Name, bossPct(m:FindFirstChildWhichIsA("Humanoid", true), m)
			end
		end
		local h = findBoss()
		if h then
			return h.Parent and h.Parent.Name or "?", bossPct(h)
		end
		return nil
	end

	-- objects (parts/models) whose name contains one of the words; cached for 1 second
	local function find(names)
		local c = cache[names]
		if not c or os.clock() - c.at > 1 then
			c = { at = os.clock(), list = {} }
			cache[names] = c
			local pats, found, set = splitNames(names), {}, {}
			if #pats > 0 then
				for _, d in ipairs(workspace:GetDescendants()) do
					if (d:IsA("BasePart") or d:IsA("Model")) and not d:IsA("Terrain") then
						local n = norm(d.Name)
						for _, p in ipairs(pats) do
							if n:find(p, 1, true) then
								local m = d:IsA("Model") and d or d:FindFirstAncestorOfClass("Model")
								if not (m and Players:GetPlayerFromCharacter(m)) then
									found[#found + 1] = d
									set[d] = true
								end
								break
							end
						end
					end
				end
				for _, d in ipairs(found) do
					local nested, p = false, d.Parent
					while p and p ~= workspace do
						if set[p] then
							nested = true
							break
						end
						p = p.Parent
					end
					if not nested then
						c.list[#c.list + 1] = d
					end
				end
			end
		end
		local out = {}
		for _, d in ipairs(c.list) do
			if d.Parent then
				out[#out + 1] = d
			end
		end
		return out
	end

	local function walkTo(hrp, hum, pos)
		if ((dodgeOn.raid and cfg.raidMove) or cfg.dodgeMode) == "Safe" then
			hum:MoveTo(pos)
			if hrp.AssemblyLinearVelocity.Magnitude < 3 and (pos - hrp.Position).Magnitude > 4 then
				hum.Jump = true -- stuck on something: jump
			end
			task.wait(0.2)
		else
			local dir = pos - hrp.Position
			local dt = RunService.Heartbeat:Wait()
			local step = math.min(math.max(tonumber(cfg.dodgeSpeed) or 60, 5) * dt, dir.Magnitude)
			if dir.Magnitude > 0.01 then
				hrp.CFrame = hrp.CFrame + dir.Unit * step
			end
			hrp.AssemblyLinearVelocity = Vector3.zero
		end
	end

	-- go to the nearest zone that is still active (active(d) = false once it is done) and stay until it is done
	local function visit(list, hrp, hum, tok, stayDist, active, maxW)
		local best, bd
		for _, d in ipairs(list) do
			if (not active or active(d)) and (not visited[d] or os.clock() - visited[d] > 30) then
				local dist = (objPos(d) - hrp.Position).Magnitude
				if not bd or dist < bd then
					best, bd = d, dist
				end
			end
		end
		if not best then
			visited = {} -- nothing left (or all done): start over
			task.wait(0.3)
			return
		end
		local t0, arrivedAt = os.clock(), nil
		local maxWait = maxW or tonumber(cfg.raidWait) or 20
		while running and token == tok and best.Parent and hrp.Parent and hum.Health > 0 do
			if active and not active(best) then
				break -- this corner is finished: go to the next one right away
			end
			if dodgeHit then
				task.wait(0.1)
				t0 = t0 + 0.1
				if arrivedAt then
					arrivedAt = arrivedAt + 0.1
				end
			else
				local pos = objPos(best)
				pos = Vector3.new(pos.X, hrp.Position.Y, pos.Z) -- tall objects: stand next to them, not in the air
				if (pos - hrp.Position).Magnitude < stayDist then
					arrivedAt = arrivedAt or os.clock()
					if os.clock() - arrivedAt > maxWait then
						break
					end
					task.wait(0.15) -- stay until the bar is full
				else
					if os.clock() - t0 > 25 then
						break
					end
					walkTo(hrp, hum, pos)
				end
			end
		end
		if not dodgeHit and not (active and not active(best)) then
			visited[best] = os.clock() -- timed out: try the others first
		end
	end

	-- lava rocks: only parts at least 12 studs wide (the scan shows small decoration rocks with the same name start)
	local function rockList(names, minSize)
		local out = {}
		for _, r in ipairs(find(names or RN.rocks)) do
			local size
			if r:IsA("Model") then
				local _, sz = r:GetBoundingBox()
				size = sz
			else
				size = r.Size
			end
			if math.max(size.X, size.Z) >= (minSize or 12) then
				out[#out + 1] = r
			end
		end
		return out
	end

	local function isRock(inst, rocks)
		for _, r in ipairs(rocks) do
			if inst == r or inst:IsDescendantOf(r) then
				return true
			end
		end
		return false
	end
	local function rockPoint(r)
		if r:IsA("Model") then
			local cf, size = r:GetBoundingBox()
			return cf.Position + Vector3.new(0, size.Y / 2 + 3, 0)
		end
		return r.Position + Vector3.new(0, r.Size.Y / 2 + 3, 0)
	end

	-- one lava step; false = no rocks (the lava phase is over / not started)
	local function lavaStep(hrp, hum, char, names, minSize)
		local rocks = rockList(names, minSize)
		if #rocks == 0 then
			return false
		end
		local here = hrp.Position
		local params = RaycastParams.new()
		params.FilterDescendantsInstances = { char }
		params.FilterType = Enum.RaycastFilterType.Exclude
		local hit = workspace:Raycast(here, Vector3.new(0, -10, 0), params)
		local onRock = hit ~= nil and isRock(hit.Instance, rocks)
		if onRock and hazardPen(here, 3) <= 0 then
			task.wait(0.05) -- safe on a rock: stay
			return true
		end
		local best, bs
		for _, r in ipairs(rocks) do
			local p = rockPoint(r)
			local dist = (p - here).Magnitude
			if dist > 4 and dist < 250 then
				local pen = hazardPen(p, 5)
				local score = (pen > 0 and 1000 + pen or 0) + dist
				if not bs or score < bs then
					best, bs = p, score
				end
			end
		end
		if best then
			hum.Jump = true -- hop
			local dir = best - here
			local dt = RunService.Heartbeat:Wait()
			local step = math.min(math.max(tonumber(cfg.dodgeSpeed) or 60, 60) * dt, dir.Magnitude)
			hrp.CFrame = hrp.CFrame + dir.Unit * step
			hrp.AssemblyLinearVelocity = Vector3.zero
		else
			task.wait(0.1)
		end
		return true
	end

	-- The shrines (RaidCrystalShrine / Shrine models) exist only while the corner mechanic runs; the ShrinePoint
	-- markers (the 4 corners) are always there. A corner is finished when its shrine is gone.
	local function shrines()
		local out = {}
		for _, m in ipairs(find("Shrine")) do
			if not norm(m.Name):find("point", 1, true) then
				out[#out + 1] = m
			end
		end
		return out
	end
	local function shrineNear(pos)
		for _, m in ipairs(shrines()) do
			if (objPos(m) - pos).Magnitude < 16 then
				return true
			end
		end
		return false
	end

	local function zoneList()
		return find(RN.zones)
	end

	local function statueList()
		return find(RN.statues)
	end

	-- a statue is finished when it is gone, or (the model can stay for a moment) its enemy id / highlight is gone
	-- or it is faded out
	local tombSeen = setmetatable({}, { __mode = "k" })
	local function statueAlive(d)
		if not d.Parent then
			return false
		end
		local seen = tombSeen[d]
		if not seen then
			seen = {
				guid = d:GetAttribute("EnemyGuid") ~= nil,
				hl = d:FindFirstChildWhichIsA("Highlight", true) ~= nil,
				parent = d.Parent,
			}
			tombSeen[d] = seen
		end
		if d.Parent ~= seen.parent then
			return false
		end
		if seen.guid and d:GetAttribute("EnemyGuid") == nil then
			return false
		end
		if seen.hl and not d:FindFirstChildWhichIsA("Highlight", true) then
			return false
		end
		if d:IsA("BasePart") then
			return d.Transparency < 0.9
		end
		for _, part in ipairs(d:GetDescendants()) do
			if part:IsA("BasePart") and part.Transparency < 0.9 then
				return true
			end
		end
		return false
	end

	local function flat(pos, hrp)
		return Vector3.new(pos.X, hrp.Position.Y, pos.Z)
	end

	-- stay next to the nearest of the targets for as long as the phase lasts
	local function standNear(list, hrp, hum, stayDist)
		local best, bd
		for _, d in ipairs(list) do
			local dist = (flat(objPos(d), hrp) - hrp.Position).Magnitude
			if not bd or dist < bd then
				best, bd = d, dist
			end
		end
		if not best then
			task.wait(0.3)
			return
		end
		if dodgeHit then
			task.wait(0.1)
		elseif bd < stayDist then
			task.wait(0.15)
		else
			walkTo(hrp, hum, flat(objPos(best), hrp))
		end
	end

	-- the stage (1-5) of a boss from its health: cuts = the health values where the next stage starts
	local function stageNumber(pct, cuts)
		for i, c in ipairs(cuts) do
			if pct > c then
				return i
			end
		end
		return #cuts + 1
	end
	local SW_CUTS, DR_CUTS = { 70, 55, 40, 20 }, { 82, 62, 37, 17 }

	local function idle()
		raidLava = false
		hold(false)
		task.wait(0.4)
	end

	-- ===== zones with a bar (Thumper ring, hoard pad, ballista load zone)
	-- A zone is active while its ring is visible (the ring fades out when the zone is finished / not needed and shows again
	-- when it has to be redone). It is done when its fill part is as big as the ring, or when nothing changes while you stand
	-- in it for "settle" seconds (it is then left alone for 8 seconds and the next zone is visited).
	local zoneRec = setmetatable({}, { __mode = "k" })
	local function zoneDone(m, ringName, fillName, hrp, settle)
		local ring = m:FindFirstChild(ringName, true)
		if not ring or not ring:IsA("BasePart") then
			return true
		end
		local now = os.clock()
		local rec = zoneRec[m]
		if not rec then
			rec = { fp = nil, at = now, since = nil, skip = 0 }
			zoneRec[m] = rec
		end
		if ring.Transparency >= 0.97 then
			rec.since, rec.fp = nil, nil
			return true
		end
		local rs = math.max(ring.Size.X, ring.Size.Y, ring.Size.Z)
		local fill = m:FindFirstChild(fillName, true)
		local prog, ftr = 0, 0
		if fill and fill:IsA("BasePart") then
			ftr = fill.Transparency
			if rs > 0 then
				prog = math.max(fill.Size.X, fill.Size.Y, fill.Size.Z) / rs
			end
		end
		if prog >= 0.97 then
			return true
		end
		local fp = prog + ftr * 0.5 + ring.Transparency * 0.5
		if not rec.fp or math.abs(fp - rec.fp) > 0.004 then
			rec.fp, rec.at = fp, now
		end
		local dx, dz = hrp.Position.X - ring.Position.X, hrp.Position.Z - ring.Position.Z
		if math.sqrt(dx * dx + dz * dz) <= rs / 2 + 3 then
			rec.since = rec.since or now
			if now - rec.at > settle then
				rec.skip, rec.at = now + 8, now
				return true
			end
		else
			rec.since, rec.at = nil, now
		end
		return now < rec.skip
	end

	-- ===== Sand Worm (names from the Object Spy)
	-- 1 (85%) only dodge (FillTelegraph circles + Quicksand are hazards); 2 (70%) stand inside a LeeZone (the safe side of a
	-- shelter column); 3 (55%) fill the Thumper rings one after the other; 4 (40%) stand in a SandWormWadeRing; 5 (20%) pick
	-- up a SandWormBoulder, then stand near the outer edge of the throw area (GuideThrowRing shows up while you carry one)
	-- and the game throws it. The middle (the mouth) is never crossed: boulders on the other side are reached along the edge.
	local worm = { center = nil, rt = 34, rm = 19 }

	local function segDist(a, b, c)
		local abx, abz = b.X - a.X, b.Z - a.Z
		local len2 = abx * abx + abz * abz
		local t = 0
		if len2 > 0 then
			t = math.clamp(((c.X - a.X) * abx + (c.Z - a.Z) * abz) / len2, 0, 1)
		end
		local px, pz = a.X + abx * t, a.Z + abz * t
		return math.sqrt((c.X - px) ^ 2 + (c.Z - pz) ^ 2)
	end

	-- walk to target; when the straight line passes closer than minR to the center, follow the circle of radius pathR
	local function walkAround(hrp, hum, target, center, minR, pathR)
		local here = hrp.Position
		if segDist(here, target, center) >= minR then
			return walkTo(hrp, hum, target)
		end
		local a0 = math.atan2(here.Z - center.Z, here.X - center.X)
		local a1 = math.atan2(target.Z - center.Z, target.X - center.X)
		local d = (a1 - a0 + math.pi) % (2 * math.pi) - math.pi
		local wa = a0 + math.clamp(d, -0.45, 0.45)
		walkTo(hrp, hum, Vector3.new(center.X + math.cos(wa) * pathR, here.Y, center.Z + math.sin(wa) * pathR))
	end

	-- the Thumper the game points at has a marker and a text hanging over it (BillboardGui / Highlight)
	local markCache = { at = 0, set = {} }
	local function markedModels(models)
		local now = os.clock()
		if now - markCache.at < 0.5 then
			return markCache.set
		end
		local set = {}
		markCache.at, markCache.set = now, set
		local function hasText(g)
			for _, x in ipairs(g:GetDescendants()) do
				if (x:IsA("TextLabel") or x:IsA("TextButton")) and x.Visible and cleanText(x.Text) ~= "" then
					return true
				end
			end
			return false
		end
		local function consider(g)
			local a
			if g:IsA("BillboardGui") then
				if g.Enabled and hasText(g) then
					a = g.Adornee or g.Parent
				end
			elseif g.Enabled then -- Highlight
				a = g.Adornee or g.Parent
			end
			if a and a:IsA("Attachment") then
				a = a.Parent
			end
			if a then
				for _, m in ipairs(models) do
					if a == m or a:IsDescendantOf(m) then
						set[m] = true
					end
				end
			end
		end
		for _, m in ipairs(models) do
			for _, g in ipairs(m:GetDescendants()) do
				if g:IsA("BillboardGui") or g:IsA("Highlight") then
					consider(g)
				end
			end
		end
		local pg = localPG()
		if pg then
			for _, g in ipairs(pg:GetDescendants()) do
				if g:IsA("BillboardGui") then
					consider(g)
				end
			end
		end
		for _, g in ipairs(workspace:GetDescendants()) do
			if g:IsA("Highlight") then
				consider(g)
			end
		end
		return set
	end

	local function thumperStep(hrp, hum)
		local models = {}
		for _, m in ipairs(find("Thumper")) do
			if m:IsA("Model") and m:FindFirstChild("ThumperRing", true) then
				models[#models + 1] = m
			end
		end
		local marked = markedModels(models)
		local anyMarked = false
		for _, m in ipairs(models) do
			if marked[m] then
				anyMarked = true
			end
		end
		local best, bd
		for _, m in ipairs(models) do
			if (not anyMarked or marked[m]) and not zoneDone(m, "ThumperRing", "ThumperFill", hrp, 5) then
				local ring = m:FindFirstChild("ThumperRing", true)
				local dist = (flat(ring.Position, hrp) - hrp.Position).Magnitude
				if not bd or dist < bd then
					best, bd = ring, dist
				end
			end
		end
		if not best then
			return idle()
		end
		raidLava = false
		hold(true)
		local radius = math.max(best.Size.X, best.Size.Y, best.Size.Z) / 2
		if dodgeHit then
			task.wait(0.1)
		elseif bd <= math.max(2.5, radius - 5) then
			task.wait(0.15)
		else
			walkTo(hrp, hum, flat(best.Position, hrp))
		end
	end

	-- State: "pick" (go to a boulder) / "throw" (stand near the edge of the throw area). The guide ring (GuideThrowRing) may show
	-- up every round, only once, or stay visible: so a round also ends by time, and a visible ring is ignored for a while
	-- after a forced new pick.
	local lump = { mode = "pick", t = 0, saw = false, ignoreUntil = 0 }
	local function lumpStep(hrp, hum)
		raidLava = false
		hold(true)
		local now = os.clock()
		local ring = find("GuideThrowRing")[1]
		local mouth = find("GuideMouth")[1]
		local maw = find("MaelstromMaw")[1]
		local ringVis = ring and ring:IsA("BasePart") and ring.Transparency < 0.98
		if ringVis then
			worm.center = flat(ring.Position, hrp)
			worm.rt = math.max(ring.Size.X, ring.Size.Y, ring.Size.Z) / 2
		elseif maw and maw:IsA("BasePart") then
			worm.center = flat(maw.Position, hrp)
		end
		if mouth and mouth:IsA("BasePart") then
			worm.rm = math.max(mouth.Size.X, mouth.Size.Z) / 2
		elseif maw and maw:IsA("BasePart") then
			worm.rm = math.max(maw.Size.X, maw.Size.Z) / 2
		end
		local center = worm.center
		if not center then
			return idle()
		end
		local safeR = worm.rm + 8
		local pathR = math.max(safeR, worm.rt - 2)
		local here = Vector3.new(hrp.Position.X - center.X, 0, hrp.Position.Z - center.Z)
		local out = here.Magnitude > 1 and here.Unit or Vector3.new(1, 0, 0)
		local c3 = Vector3.new(center.X, hrp.Position.Y, center.Z)

		if lump.mode == "pick" then
			if ringVis and now > lump.ignoreUntil then
				lump.mode, lump.t, lump.saw = "throw", now, true
			end
		else
			if ringVis then
				lump.saw = true
			end
			if (lump.saw and not ringVis) or now - lump.t > (lump.saw and 8 or 6) then
				lump.mode = "pick" -- thrown (the guide went away) or it took too long
				lump.ignoreUntil = ringVis and now + 12 or 0
			end
		end

		if lump.mode == "throw" then
			-- stand near the outer edge of the throw area, on the side where you are
			local target = c3 + out * math.max(safeR, worm.rt - 3)
			local dx, dz = target.X - hrp.Position.X, target.Z - hrp.Position.Z
			if dodgeHit then
				task.wait(0.1)
			elseif math.sqrt(dx * dx + dz * dz) > 3 then
				walkTo(hrp, hum, target)
			else
				task.wait(0.15)
			end
			return
		end

		if here.Magnitude < safeR - 2 then
			return walkTo(hrp, hum, c3 + out * pathR) -- too close to the middle: get out first
		end
		local best, bs
		for _, d in ipairs(find(RN.swBoulder)) do
			local pp = flat(objPos(d), hrp)
			local score = (pp - hrp.Position).Magnitude + (segDist(hrp.Position, pp, center) < safeR and 60 or 0)
			if not bs or score < bs then
				best, bs = d, score
			end
		end
		if not best then
			return idle()
		end
		local pp = flat(objPos(best), hrp)
		if (pp - hrp.Position).Magnitude < 4 then
			if fireproximityprompt then
				for _, x in ipairs(best:GetDescendants()) do
					if x:IsA("ProximityPrompt") then
						pcall(fireproximityprompt, x)
					end
				end
			end
			task.wait(0.3)
			lump.mode, lump.t, lump.saw = "throw", os.clock(), false
		elseif dodgeHit then
			task.wait(0.1)
		else
			walkAround(hrp, hum, pp, c3, safeR, pathR)
		end
	end

	local function wormStep(hrp, hum, char, pct, tok)
		local st = stageNumber(pct, SW_CUTS)
		if st ~= 5 then
			lump.mode, lump.saw, lump.ignoreUntil = "pick", false, 0
		end
		if st == 2 then
			-- the storm is the danger: the circles are ignored while going to / standing in the shelter. The LeeZones show up a few
			-- seconds after the shelters, so wait next to the nearest column until then (also when you are far away).
			raidLava = true
			hold(true)
			local list = find(RN.swLee)
			if #list > 0 then
				return standNear(list, hrp, hum, 3)
			end
			local cols = find("ShelterColumn")
			if #cols > 0 then
				return standNear(cols, hrp, hum, 14)
			end
		elseif st == 3 then
			return thumperStep(hrp, hum)
		elseif st == 4 then
			local list = find(RN.swWade)
			if #list > 0 then
				raidLava = false
				hold(true)
				return standNear(list, hrp, hum, 3)
			end
		elseif st == 5 then
			return lumpStep(hrp, hum)
		end
		idle()
	end

	-- ===== Dragon (names from the Object Spy)
	-- 1 (100%) DragonHoard pads until their bar is full; 2 (80%) and 4 (35%) a DragonUpdraft tube while one exists (a yellow
	-- one first: it switches the boss skills off); boss hits are ignored while you go to / stand in a tube; 3 (60%) the
	-- ballista LoadZones until their bar is full; 5 (15%) the ram: run along the edge of the arena
	local function yellowish(m)
		for _, x in ipairs(m:GetDescendants()) do
			if x:IsA("BasePart") and x.Transparency < 0.98 then
				local c = x.Color
				if c.R > 0.75 and c.G > 0.55 and c.G < 0.95 and c.B < 0.55 then
					return true
				end
			end
		end
		return false
	end

	local function tubeAlive(m)
		if not m.Parent then
			return false
		end
		local col = m:FindFirstChild("Column", true)
		if col and col:IsA("BasePart") then
			return col.Transparency < 0.9995
		end
		return true
	end

	local function tubeStep(hrp, hum)
		local all, yellow = {}, {}
		for _, m in ipairs(find(RN.drTube)) do
			if tubeAlive(m) then
				all[#all + 1] = m
				if yellowish(m) then
					yellow[#yellow + 1] = m
				end
			end
		end
		local list = #yellow > 0 and yellow or all
		if #list == 0 then
			return false
		end
		raidLava = true -- the boss hits (circles ...) are ignored: no pushing out of the tube
		hold(true)
		local best, bd
		for _, m in ipairs(list) do
			local dist = (flat(objPos(m), hrp) - hrp.Position).Magnitude
			if not bd or dist < bd then
				best, bd = m, dist
			end
		end
		if bd < 5 then
			task.wait(0.1) -- inside: stop moving
		else
			walkTo(hrp, hum, flat(objPos(best), hrp))
		end
		return true
	end

	local arena = { c = nil, r = nil, at = 0 }
	local function fitArena(hrp)
		local now = os.clock()
		if arena.c and now - arena.at < 10 then
			return arena.c, arena.r
		end
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		local ignore = {}
		for _, x in ipairs({ hrp.Parent, workspace:FindFirstChild("VFX"), workspace:FindFirstChild("Enemies"), workspace:FindFirstChild("Characters") }) do
			if x then
				ignore[#ignore + 1] = x
			end
		end
		params.FilterDescendantsInstances = ignore
		local origin = hrp.Position + Vector3.new(0, 3, 0)
		local pts = {}
		for i = 0, 11 do
			local ang = i / 12 * math.pi * 2
			local hit = workspace:Raycast(origin, Vector3.new(math.cos(ang), 0, math.sin(ang)) * 1500, params)
			if hit and hit.Instance.CanCollide then
				pts[#pts + 1] = Vector3.new(hit.Position.X, 0, hit.Position.Z)
			end
		end
		if #pts < 6 then
			return nil
		end
		local p1, p2, p3 = pts[1], pts[math.floor(#pts / 3) + 1], pts[math.floor(#pts * 2 / 3) + 1]
		local d = 2 * (p1.X * (p2.Z - p3.Z) + p2.X * (p3.Z - p1.Z) + p3.X * (p1.Z - p2.Z))
		if math.abs(d) < 1e-3 then
			return nil
		end
		local s1, s2, s3 = p1.X ^ 2 + p1.Z ^ 2, p2.X ^ 2 + p2.Z ^ 2, p3.X ^ 2 + p3.Z ^ 2
		local ux = (s1 * (p2.Z - p3.Z) + s2 * (p3.Z - p1.Z) + s3 * (p1.Z - p2.Z)) / d
		local uz = (s1 * (p3.X - p2.X) + s2 * (p1.X - p3.X) + s3 * (p2.X - p1.X)) / d
		local r = math.sqrt((p1.X - ux) ^ 2 + (p1.Z - uz) ^ 2)
		for _, q in ipairs(pts) do
			if math.abs(math.sqrt((q.X - ux) ^ 2 + (q.Z - uz) ^ 2) - r) > r * 0.25 then
				return nil -- not a circle
			end
		end
		arena.c, arena.r, arena.at = Vector3.new(ux, hrp.Position.Y, uz), r, now
		return arena.c, arena.r
	end

	local function hoardList(hrp)
		local out = {}
		for _, d in ipairs(find(RN.drHoard)) do
			if d:IsA("Model") and not zoneDone(d, "Pad", "Fill", hrp, 6) then
				out[#out + 1] = d
			end
		end
		return out
	end
	local function hoardActive(hrp)
		return function(d)
			return d:IsA("Model") and not zoneDone(d, "Pad", "Fill", hrp, 6)
		end
	end

	local function dragonStep(hrp, hum, char, pct, tok)
		local st = stageNumber(pct, DR_CUTS)
		if st == 2 or st == 4 then
			if tubeStep(hrp, hum) then
				return
			end
		elseif st == 3 then
			-- the load zones are visible while the ballista has to be (re)loaded
			local zones = {}
			for _, d in ipairs(find(RN.drLoad)) do
				if d.Parent and not zoneDone(d.Parent, "LoadZone", "LoadFill", hrp, 4) then
					zones[#zones + 1] = d
				end
			end
			if #zones > 0 then
				raidLava = false
				hold(true)
				return visit(zones, hrp, hum, tok, 6, function(d)
					return d.Parent ~= nil and not zoneDone(d.Parent, "LoadZone", "LoadFill", hrp, 4)
				end, 12)
			end
		elseif st == 5 then
			raidLava = false
			hold(false) -- the red lanes of the ram are still dodged
			local c, r = fitArena(hrp)
			if c then
				local walkR = math.max(r - 8, r * 0.8)
				local cur = math.atan2(hrp.Position.Z - c.Z, hrp.Position.X - c.X)
				local wa = cur + 0.5 -- keep running around
				if dodgeHit then
					task.wait(0.1)
				else
					walkTo(hrp, hum, Vector3.new(c.X + math.cos(wa) * walkR, hrp.Position.Y, c.Z + math.sin(wa) * walkR))
				end
				return
			end
		end
		if st <= 4 then
			-- the gold hoards (they come back during the fight): visit the ones that are active
			local list = hoardList(hrp)
			if #list > 0 then
				raidLava = false
				hold(true)
				return visit(list, hrp, hum, tok, 5, hoardActive(hrp), 20)
			end
		end
		idle()
	end

	local function loop(tok)
		while running and token == tok do
			local char = Players.LocalPlayer.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local isNew = cfg.raidSelect == "Sand Worm" or cfg.raidSelect == "Dragon"
			local alive = hrp and hum and hum.Health > 0
			local bm = (alive and isNew) and findBossModel() or nil
			local bh = (alive and not isNew and cfg.raidSelect == "Colosseum") and findBoss() or nil
			local pct = nil
			if bm then
				pct = bossPct(bm:FindFirstChildWhichIsA("Humanoid", true), bm)
			end
			if not bh and not (bm and pct) then
				raidLava = false
				hold(false)
				task.wait(0.6)
			else
				if bh then
					pct = bossPct(bh)
				end
				if cfg.raidSelect == "Sand Worm" then
					wormStep(hrp, hum, char, pct, tok)
				elseif cfg.raidSelect == "Dragon" then
					dragonStep(hrp, hum, char, pct, tok)
				else
				local shrineOn = #shrines() > 0
				local zonesOn = shrineOn and pct > 26
				local zones = zonesOn and zoneList() or nil
				local statuesOn = not zonesOn and pct <= 52 and pct > 26
				local statues = statuesOn and statueList() or nil
				if pct <= 26 and #rockList() > 0 then
					raidLava = true
					hold(true)
					lavaStep(hrp, hum, char)
				elseif zones and #zones > 0 then
					raidLava = false
					hold(true)
					visit(zones, hrp, hum, tok, 4, shrineOn and function(d)
						return shrineNear(objPos(d))
					end or nil)
				elseif statues and #statues > 0 then
					raidLava = false
					hold(true)
					visit(statues, hrp, hum, tok, 10, statueAlive)
				else
					raidLava = false
					hold(false)
					task.wait(0.4)
				end
				end
			end
		end
		raidLava = false
		hold(false)
	end

	local function jumpTap(hum)
		hum.Jump = true
		pcall(function()
			hum:ChangeState(Enum.HumanoidStateType.Jumping)
		end)
	end

	function RAID.set(on)
		if on then
			if running then
				return
			end
			running, token = true, {}
			setDodge("raid", true)
			task.spawn(loop, token)
			local tk = token
			task.spawn(function()
				-- Safe mode = run and jump: keep jumping while Auto Raid is on
				while running and token == tk do
					local char = Players.LocalPlayer.Character
					local h = char and char:FindFirstChildOfClass("Humanoid")
					if h and h.Health > 0 and ((dodgeOn.raid and cfg.raidMove) or cfg.dodgeMode) == "Safe" then
						local hs = h:GetState()
						if hs ~= Enum.HumanoidStateType.Freefall and hs ~= Enum.HumanoidStateType.Jumping and hs ~= Enum.HumanoidStateType.Dead then
							jumpTap(h)
						end
					end
					task.wait(0.4)
				end
			end)
		else
			running, token = false, nil
			setDodge("raid", false)
			raidLava = false
			hold(false)
		end
	end

	function RAID.isOn()
		return running
	end

	-- Auto escape sand: while the "MASH! JUMP!" screen of the sand trap is up, spam the jump key until it is gone
	local esc = { token = nil, label = nil, scanAt = 0 }
	local function sandTrapUp()
		local l = esc.label
		if l and l.Parent and isShown(l) then
			return true
		end
		esc.label = nil
		if os.clock() - esc.scanAt < 0.5 then
			return false
		end
		esc.scanAt = os.clock()
		local pg = localPG()
		if not pg then
			return false
		end
		for _, d in ipairs(pg:GetDescendants()) do
			if d:IsA("TextLabel") and d.Text ~= "" and isShown(d) then
				local t = cleanText(d.Text):lower()
				if t:find("mash", 1, true) or t == "jump!" then
					esc.label = d
					return true
				end
			end
		end
		return false
	end
	function RAID.escapeSet(v)
		if not v then
			esc.token = nil
			return
		end
		if esc.token then
			return
		end
		local tk = {}
		esc.token = tk
		task.spawn(function()
			while esc.token == tk do
				if sandTrapUp() then
					local char = Players.LocalPlayer.Character
					local h = char and char:FindFirstChildOfClass("Humanoid")
					if h and h.Health > 0 then
						jumpTap(h)
						pcall(function()
							local vim = game:GetService("VirtualInputManager")
							vim:SendKeyEvent(true, Enum.KeyCode.Space, false, game)
							task.wait(0.02)
							vim:SendKeyEvent(false, Enum.KeyCode.Space, false, game)
						end)
					end
					task.wait(0.03)
				else
					task.wait(0.15)
				end
			end
		end)
	end

	function RAID.status()
		local bname, p = bossReading()
		if not bname then
			return "Boss not found"
		end
		if not p then
			return bname .. ": health % not readable"
		end
		local pct = math.floor(p + 0.5)
		if cfg.raidSelect == "Sand Worm" then
			return ("%s %d%% | stage %d | lee zones %d | thumpers %d | wade rings %d | boulders %d"):format(
				bname, pct, stageNumber(pct, SW_CUTS), #find(RN.swLee), #find("Thumper"), #find(RN.swWade), #find(RN.swBoulder)
			)
		elseif cfg.raidSelect == "Dragon" then
			return ("%s %d%% | stage %d | hoards %d | tubes %d | load zones %d"):format(
				bname, pct, stageNumber(pct, DR_CUTS), #find(RN.drHoard), #find(RN.drTube), #find(RN.drLoad)
			)
		end
		return ("%s %d%% | corner markers %d | shrines %d | rocks %d | statues %d"):format(
			bname, pct, #find(RN.zones), #shrines(), #rockList(), #statueList()
		)
	end

	-- Object Spy: logs every NEW object (name, class, size, color, boss health when it first showed up). Turn it on at the
	-- start of a raid, then copy the log: the telegraphs / quicksand / pillars show up with their real names.
	local OSPY = { on = false, conn = nil, list = {}, seen = {}, t0 = 0 }
	local function spyDescribe(d)
		local bits = { d.ClassName }
		local function r(x)
			return math.floor(x + 0.5)
		end
		if d:IsA("BasePart") then
			bits[#bits + 1] = r(d.Size.X) .. "x" .. r(d.Size.Y) .. "x" .. r(d.Size.Z)
			local c = d.Color
			bits[#bits + 1] = ("rgb %d,%d,%d"):format(r(c.R * 255), r(c.G * 255), r(c.B * 255))
			bits[#bits + 1] = d.Material.Name
			bits[#bits + 1] = ("transp %.2f"):format(d.Transparency)
		elseif d:IsA("Decal") or d:IsA("Texture") then
			local c = d.Color3
			bits[#bits + 1] = ("rgb %d,%d,%d"):format(r(c.R * 255), r(c.G * 255), r(c.B * 255))
			bits[#bits + 1] = ("transp %.2f"):format(d.Transparency)
		elseif d:IsA("Model") then
			local ok, _, sz = pcall(function()
				return d:GetBoundingBox()
			end)
			if ok and sz then
				bits[#bits + 1] = r(sz.X) .. "x" .. r(sz.Y) .. "x" .. r(sz.Z)
			end
		end
		return table.concat(bits, " | ")
	end
	local function spyAdded(d)
		if not OSPY.on or d:IsA("Terrain") then
			return
		end
		if not (d:IsA("BasePart") or d:IsA("Model") or d:IsA("Decal") or d:IsA("Texture")) then
			return
		end
		local key = d.Name .. "|" .. d.ClassName .. "|" .. (d.Parent and d.Parent.Name or "?")
		local e = OSPY.seen[key]
		if e then
			e.n = e.n + 1
			return
		end
		if #OSPY.list >= 400 then
			return
		end
		task.defer(function()
			if not OSPY.on or not d.Parent then
				return
			end
			local m = d:IsA("Model") and d or d:FindFirstAncestorOfClass("Model")
			if m and (Players:GetPlayerFromCharacter(m) or m:FindFirstChildOfClass("Humanoid")) then
				return -- players and enemies (their body parts)
			end
			local full = "." .. d:GetFullName() .. "."
			for _, pl in ipairs(Players:GetPlayers()) do
				if full:find("." .. pl.Name .. ".", 1, true) then
					return
				end
			end
			if OSPY.seen[key] then
				OSPY.seen[key].n = OSPY.seen[key].n + 1
				return
			end
			local okp, pct = pcall(function()
				local _, p = bossReading()
				return p and math.floor(p + 0.5)
			end)
			local entry = {
				n = 1,
				head = ("[+%ds %s] %s | %s | %s"):format(
					math.floor(os.clock() - OSPY.t0),
					(okp and pct) and (pct .. "%") or "?%",
					d.Name,
					spyDescribe(d),
					(d:GetFullName():gsub("^Workspace%.", ""))
				),
			}
			OSPY.seen[key] = entry
			OSPY.list[#OSPY.list + 1] = entry
		end)
	end
	function RAID.spySet(on)
		if on then
			if OSPY.on then
				return
			end
			OSPY.on, OSPY.t0 = true, os.clock()
			OSPY.conn = workspace.DescendantAdded:Connect(spyAdded)
		else
			OSPY.on = false
			if OSPY.conn then
				OSPY.conn:Disconnect()
				OSPY.conn = nil
			end
		end
	end
	function RAID.spyLines()
		local out = {}
		for i, e in ipairs(OSPY.list) do
			out[i] = e.head .. (e.n > 1 and ("  x" .. e.n) or "")
		end
		return out
	end
	function RAID.spyClear()
		OSPY.list, OSPY.seen, OSPY.t0 = {}, {}, os.clock()
	end
end

---------------------------------------------------------------- after match (replay / lobby)
-- Flow described for the game:
--   win  : "VICTORY" -> "tap to continue..." -> items -> buttons Lobby / Again / Stats
--   lose : "Give Up" button -> "DEFEAT" + "tap to continue..." -> items -> buttons Lobby / Again / Stats
-- It never presses "Lobby" mid-match: the result buttons must be on screen together (Again + Lobby).
-- text of a label, or of a small labelled button (a big container button returns "")
local function buttonLabel(o)
	if o:IsA("TextButton") or o:IsA("TextLabel") then
		return cleanText(o.Text)
	end
	if o:IsA("GuiButton") then
		local parts, n = {}, 0
		for _, c in ipairs(o:GetDescendants()) do
			if (c:IsA("TextLabel") or c:IsA("TextButton")) and c.Text ~= "" then
				n += 1
				if n > 3 then
					return ""
				end
				parts[#parts + 1] = cleanText(c.Text)
			end
		end
		local joined = table.concat(parts, " ")
		return #joined <= 30 and joined or ""
	end
	return ""
end

local function preferButton(old, new)
	if not old then
		return new
	end
	if not old:IsA("GuiButton") and new:IsA("GuiButton") then
		return new
	end
	return old
end

-- returns kind ("result" | "defeat" | "continue") and the elements found, or nil.
-- Elements can be buttons OR plain text labels (the clickable part may be a separate transparent button).
local function scanEnd()
	local pg = localPG()
	if not pg then
		return nil
	end
	local defeatE, continueE
	for _, gui in ipairs(pg:GetChildren()) do
		if gui:IsA("ScreenGui") and gui.Enabled then
			local again, lobby, giveUp, deathText, cont
			for _, d in ipairs(gui:GetDescendants()) do
				if (d:IsA("GuiButton") or d:IsA("TextLabel")) and isShown(d) then
					local n = norm(buttonLabel(d))
					if n ~= "" then
						if n:find("again", 1, true) or n:find("replay", 1, true) or n:find("retry", 1, true) then
							again = preferButton(again, d)
						elseif n:find("lobby", 1, true) then
							lobby = preferButton(lobby, d)
						elseif n:find("giveup", 1, true) then
							giveUp = preferButton(giveUp, d)
						end
						if n:find("defeat", 1, true) or n:find("died", 1, true) or n:find("revive", 1, true) then
							deathText = true
						end
						if (n:find("tap", 1, true) or n:find("click", 1, true)) and n:find("continue", 1, true) then
							cont = cont or d
						end
					end
				end
			end
			if again and lobby then
				return "result", { again = again, lobby = lobby }
			end
			if deathText and giveUp and not defeatE then
				defeatE = { giveUp = giveUp }
			end
			if cont and not continueE then
				continueE = { cont = cont }
			end
		end
	end
	if defeatE then
		return "defeat", defeatE
	end
	if continueE then
		return "continue", continueE
	end
	return nil
end

-- real click on the element's position (works even when the clickable part is another, invisible object)
local function pressByPosition(el, check)
	local okS, vim = pcall(function()
		return game:GetService("VirtualInputManager")
	end)
	if not okS or not vim then
		return false
	end
	local x, y = centerOf(el)
	for _, kind in ipairs({ "mouse", "touch" }) do
		pcall(function()
			if kind == "mouse" then
				vim:SendMouseButtonEvent(x, y, 0, true, game, 0)
				task.wait(0.05)
				vim:SendMouseButtonEvent(x, y, 0, false, game, 0)
			else
				vim:SendTouchEvent(1, 0, x, y)
				task.wait(0.05)
				vim:SendTouchEvent(1, 2, x, y)
			end
		end)
		for _ = 1, 20 do
			task.wait(0.05)
			if check() then
				return true, "position " .. kind
			end
		end
	end
	return false
end

local function pressElement(el, check)
	local btn = el:IsA("GuiButton") and el or el:FindFirstAncestorWhichIsA("GuiButton")
	if btn then
		local ok, how = pressVerified(btn, check)
		if ok then
			return true, how
		end
	end
	return pressByPosition(el, check)
end

-- a plain click in the middle of the screen ("click screen to continue")
local function clickScreen()
	local okS, vim = pcall(function()
		return game:GetService("VirtualInputManager")
	end)
	if not okS or not vim then
		return false
	end
	local cam = workspace.CurrentCamera
	local size = cam and cam.ViewportSize or Vector2.new(800, 600)
	local x = size.X * (0.45 + math.random() * 0.1)
	local y = size.Y * (0.45 + math.random() * 0.1)
	pcall(function()
		vim:SendMouseButtonEvent(x, y, 0, true, game, 0)
		task.wait(0.05)
		vim:SendMouseButtonEvent(x, y, 0, false, game, 0)
	end)
	return true
end

-- Raid reward screen fallback (other names): a button labelled "Discard" and a second button WITHOUT text (a ticket icon = claim).
-- Both must be on screen together (a lone "Discard" elsewhere, e.g. an inventory, is never pressed).
local function scanRaidChoiceByLabel()
	local pg = localPG()
	if not pg then
		return nil
	end
	local cam = workspace.CurrentCamera
	local maxW = (cam and cam.ViewportSize.X or 800) * 0.6
	for _, gui in ipairs(pg:GetChildren()) do
		if gui:IsA("ScreenGui") and gui.Enabled then
			for _, d in ipairs(gui:GetDescendants()) do
				if (d:IsA("GuiButton") or d:IsA("TextLabel")) and isShown(d) and norm(buttonLabel(d)) == "discard" then
					local discardBtn = d:IsA("GuiButton") and d or d:FindFirstAncestorWhichIsA("GuiButton")
					local container = (discardBtn or d).Parent
					for _ = 1, 5 do
						if not container or container == gui then
							break
						end
						local best, bestScore
						for _, b in ipairs(container:GetDescendants()) do
							if b:IsA("GuiButton") and b ~= discardBtn and isShown(b) and buttonLabel(b) == ""
								and not b:IsDescendantOf(discardBtn or d) and not d:IsDescendantOf(b)
								and b.AbsoluteSize.X >= 20 and b.AbsoluteSize.X <= maxW then
								local hasImage = (b:IsA("ImageButton") and b.Image ~= "") or b:FindFirstChildWhichIsA("ImageLabel", true) ~= nil
								local score = (hasImage and 0 or 100000) + (b.AbsolutePosition - d.AbsolutePosition).Magnitude
								if not bestScore or score < bestScore then
									best, bestScore = b, score
								end
							end
						end
						if best then
							return d, best
						end
						container = container.Parent
					end
				end
			end
		end
	end
	return nil
end

-- found with the scanner: PlayerGui.Frames.RoundEnd.Buttons.Discard and .ClaimReward (both ImageButtons)
local function scanRaidChoice()
	local pg = localPG()
	if not pg then
		return nil
	end
	for _, gui in ipairs(pg:GetChildren()) do
		if gui:IsA("ScreenGui") and gui.Enabled then
			for _, d in ipairs(gui:GetDescendants()) do
				if d:IsA("GuiButton") and d.Name:lower() == "discard" and d.Parent and isShown(d) then
					for _, sib in ipairs(d.Parent:GetChildren()) do
						if sib ~= d and sib:IsA("GuiButton") and sib.Name:lower():find("claim", 1, true) and isShown(sib) then
							return d, sib
						end
					end
				end
			end
		end
	end
	return scanRaidChoiceByLabel()
end

local raidChoiceAt, raidYesAt = 0, 0

-- the confirm popup after Discard ("Are you sure you want to discard?", PlayerGui.Frames.Pop-UpFrame.Pop-Up.Buttons.Yes / No)
local function discardPopupYes()
	local pg = localPG()
	if not pg then
		return nil
	end
	for _, gui in ipairs(pg:GetChildren()) do
		if gui:IsA("ScreenGui") and gui.Enabled then
			for _, d in ipairs(gui:GetDescendants()) do
				if d:IsA("GuiButton") and d.Name:lower() == "yes" and isShown(d) then
					local p = d.Parent
					while p and p ~= pg do
						if p.Name:lower():find("pop", 1, true) then
							for _, t in ipairs(p:GetDescendants()) do
								if t:IsA("TextLabel") and t.Text:lower():find("discard", 1, true) then
									return d
								end
							end
							break
						end
						p = p.Parent
					end
				end
			end
		end
	end
	return nil
end

local function raidChoiceStep() -- true = the reward screen is up (nothing else is done this round)
	if cfg.raidDiscard then
		local yes = discardPopupYes()
		if yes then
			if os.clock() - raidYesAt > 1.5 then
				raidYesAt = os.clock()
				pressElement(yes, function()
					return not yes.Parent or not isShown(yes)
				end)
				noti("Raid reward", "Discard confirmed", 3)
			end
			return true
		end
	end
	local discardEl, ticketEl = scanRaidChoice()
	if not discardEl then
		return false
	end
	if os.clock() - raidChoiceAt > 3 then
		raidChoiceAt = os.clock()
		if cfg.raidDiscard then
			pressElement(discardEl, function()
				return not discardEl.Parent or not isShown(discardEl) or discardPopupYes() ~= nil
			end)
			local yes
			for _ = 1, 25 do
				yes = discardPopupYes()
				if yes then
					break
				end
				task.wait(0.1)
			end
			if yes then
				raidYesAt = os.clock()
				pressElement(yes, function()
					return not yes.Parent or not isShown(yes)
				end)
				noti("Raid reward", "Discard confirmed", 3)
			else
				noti("Raid reward", "Discard pressed - confirm popup not found", 3)
			end
		else
			local ok = pressElement(ticketEl, function()
				return not ticketEl.Parent or not isShown(ticketEl)
			end)
			noti("Raid reward", "Ticket (claim)" .. (ok and "" or " - could not press"), 3)
		end
	end
	return true
end

local afterSeenAt, afterDoneAt, afterFailed, lastContinue, gaveUpAt, afterStage = nil, 0, false, 0, 0, nil
local function stage(name, msg)
	if afterStage ~= name then
		afterStage = name
		noti("After match", msg, 3)
	end
end
local function afterStep()
	if not IN_LOBBY and (cfg.afterMatch ~= "Nothing" or RAID.isOn()) and raidChoiceStep() then
		return
	end
	if cfg.afterMatch == "Nothing" then
		afterSeenAt, afterStage = nil, nil
		return
	end
	if os.clock() - afterDoneAt < 20 then
		return
	end
	local kind, e = scanEnd()
	if kind == "result" then
		stage("result", "Result screen found")
		afterSeenAt = afterSeenAt or os.clock()
		if os.clock() - afterSeenAt < (tonumber(cfg.afterDelay) or 3) then
			return
		end
		local el = (cfg.afterMatch == "Replay") and e.again or e.lobby
		local label = buttonLabel(el)
		local ok, how = pressElement(el, function()
			return not el.Parent or not isShown(el)
		end)
		if ok then
			afterDoneAt = os.clock()
			noti("After match", cfg.afterMatch .. ": " .. label .. " (" .. how .. ")", 4)
		elseif not afterFailed then
			afterFailed = true
			noti("After match", "Could not press: " .. label, 4)
		end
	elseif kind == "defeat" then
		afterSeenAt = nil
		stage("defeat", "You died - giving up")
		if os.clock() - gaveUpAt > 5 then
			gaveUpAt = os.clock()
			local el = e.giveUp
			pressElement(el, function()
				return not el.Parent or not isShown(el)
			end)
		end
	elseif kind == "continue" then
		afterSeenAt = nil
		stage("continue", "Tap to continue")
		if os.clock() - lastContinue > 1.2 then
			lastContinue = os.clock()
			clickScreen()
		end
	else
		afterSeenAt, afterFailed, afterStage = nil, false, nil
	end
end

-- one background loop (a newer run of the script replaces the older one)
local afterToken = {}
getgenv().__LV_AFTER = afterToken
task.spawn(function()
	while getgenv().__LV_AFTER == afterToken do
		pcall(afterStep)
		task.wait(0.8)
	end
end)

---------------------------------------------------------------- auto execute (re-run after teleport)
local LOADER_URL = "https://raw.githubusercontent.com/PanX77/Levian/refs/heads/main/loader.lua"
local LINK = "https://discord.gg/Mc2YpMT2cF"

local function queueReload()
	if getgenv().__LV_QUEUED then
		return true -- already queued in this session
	end
	local q = queue_on_teleport or (syn and syn.queue_on_teleport) or (fluxus and fluxus.queue_on_teleport)
	if not q then
		return false
	end
	local code = ([[
if not game:IsLoaded() then game.Loaded:Wait() end
local ok, saved = pcall(function() return game:GetService("HttpService"):JSONDecode(readfile(%q)) end)
if ok and type(saved) == "table" and saved.autoExecute == false then return end
loadstring(game:HttpGet(%q))()
]]):format(FILE, LOADER_URL)
	local ok = pcall(q, code)
	if ok then
		getgenv().__LV_QUEUED = true
	end
	return ok
end

local tpConn
local function setAutoExecute(on)
	cfg.autoExecute = on and true or false
	save()
	if cfg.autoExecute then
		local ok = queueReload()
		if not ok then
			UI.CreateNoti({ Title = "Auto Execute", Desc = "queue_on_teleport is not supported by this executor", ShowTime = 5 })
		end
		if not tpConn then
			tpConn = game:GetService("Players").LocalPlayer.OnTeleport:Connect(function()
				if cfg.autoExecute then
					queueReload()
				end
			end)
		end
	end
end

---------------------------------------------------------------- configs (named snapshots of the menu)
local CFGFILE = FOLDER .. "/" .. game:GetService("Players").LocalPlayer.Name .. "-finalswarm-configs.json"
local store = { configs = {}, autoLoad = "" }
pcall(function()
	if isfile and isfile(CFGFILE) then
		local d = HttpService:JSONDecode(readfile(CFGFILE))
		if type(d) == "table" then
			store.configs = type(d.configs) == "table" and d.configs or {}
			store.autoLoad = type(d.autoLoad) == "string" and d.autoLoad or ""
		end
	end
end)
local function saveStore()
	pcall(function()
		if makefolder and not isfolder(FOLDER) then
			makefolder(FOLDER)
		end
		writefile(CFGFILE, HttpService:JSONEncode(store))
	end)
end
local function configNames()
	local n = {}
	for name in pairs(store.configs) do
		n[#n + 1] = name
	end
	table.sort(n)
	return n
end
local function cleanName(v)
	v = tostring(v or ""):gsub("[^%w _%-]", "")
	v = v:gsub("^%s+", ""):gsub("%s+$", "")
	return v:sub(1, 30)
end

-- reg: setting key -> menu control, tog: toggle name -> menu control, on: current state of the runtime toggles
local reg, tog = {}, {}
local on = { autoJoin = false, autoCard = false, autoBubble = false, autoRift = false, autoFarm = false, autoDodge = false, bossDodge = false, autoRaid = false, escapeSand = false, claimDaily = false, claimAch = false, claimEventQuest = false, claimEventPass = false }
local SKIP = { pressMethod = true }
local function snapshot()
	local copy = {}
	for k, v in pairs(cfg) do
		if not SKIP[k] then
			copy[k] = v
		end
	end
	local snap = { cfg = copy, on = on }
	return HttpService:JSONDecode(HttpService:JSONEncode(snap)) -- deep copy
end
-- put a saved config into cfg AND into the menu controls (their callbacks apply it)
local function applyConfig(name)
	local snap = store.configs[name]
	if type(snap) ~= "table" then
		return false
	end
	for k, v in pairs(snap.cfg or {}) do
		cfg[k] = v
	end
	for k, v in pairs(snap.cfg or {}) do
		local c = reg[k]
		if c then
			pcall(c.SetValue, v)
		end
	end
	for k, v in pairs(snap.on or {}) do
		local c = tog[k]
		if c then
			pcall(c.SetValue, v and true or false)
		end
	end
	save()
	return true
end

---------------------------------------------------------------- remote spy (find raid / dragon names)
-- Turn it on, then pick the raid by hand in the game's own menu. Every remote call the game
-- sends (and every server reply) from the queue / world / raid remotes is logged here.
local SPY = (function() -- one local only (the script is close to Lua's 200-locals limit)
local S = { on = false, hooked = false, log = {}, found = {}, conns = {} }
local S_MAX = 250

local function spyFmt(v, depth)
	depth = depth or 0
	local t = typeof(v)
	if t == "string" then
		return string.format("%q", v)
	elseif t == "table" then
		if depth > 2 then
			return "{...}"
		end
		local parts, n = {}, 0
		for k, x in pairs(v) do
			n = n + 1
			if n > 12 then
				parts[#parts + 1] = "..."
				break
			end
			parts[#parts + 1] = "[" .. tostring(k) .. "]=" .. spyFmt(x, depth + 1)
		end
		return "{" .. table.concat(parts, ", ") .. "}"
	elseif t == "Instance" then
		return "<" .. v.ClassName .. " " .. v:GetFullName() .. ">"
	end
	return tostring(v)
end

local function spyScan(v, depth)
	-- collect any string that mentions dragon
	depth = depth or 0
	if type(v) == "string" then
		if v:lower():find("dragon", 1, true) and not S.found[v] then
			S.found[v] = true
			task.defer(function()
				pcall(noti, "Spy: dragon name!", v, 8)
			end)
		end
	elseif type(v) == "table" and depth < 3 then
		for _, x in pairs(v) do
			spyScan(x, depth + 1)
		end
	end
end

local function spyAdd(line)
	S.log[#S.log + 1] = os.date("%H:%M:%S") .. " " .. line
	if #S.log > S_MAX then
		table.remove(S.log, 1)
	end
	print("[Spy] " .. line)
end

local function spyWatched(inst)
	local path = inst:GetFullName()
	if not path:find("_remotes", 1, true) then
		return false, path
	end
	local low = path:lower()
	for _, k in ipairs({ "queue", "worldselection", "raid", "dragon", "quest", "achiev", "pass", "claim", "reward", "daily", "event", "festive" }) do
		if low:find(k, 1, true) then
			return true, path
		end
	end
	return false, path
end

local function spyInstall()
	if S.hooked then
		return true
	end
	if not (hookmetamethod and getnamecallmethod) then
		return false
	end
	local wrap = newcclosure or function(f)
		return f
	end
	local old
	old = hookmetamethod(game, "__namecall", wrap(function(self, ...)
		local method = getnamecallmethod()
		if S.on and (method == "FireServer" or method == "InvokeServer") and typeof(self) == "Instance" then
			if not (checkcaller and checkcaller()) then -- skip this script's own calls
				local args = table.pack(...)
				pcall(function()
					if self:IsA("RemoteEvent") or self:IsA("RemoteFunction") then
						local watch, path = spyWatched(self)
						if watch then
							local parts = {}
							for i = 1, args.n do
								parts[i] = spyFmt(args[i])
								spyScan(args[i])
							end
							spyAdd(("%s  %s(%s)"):format(path, method, table.concat(parts, ", ")))
						end
					end
				end)
			end
		end
		return old(self, ...)
	end))
	S.hooked = true
	return true
end

local function spyListen()
	for _, c in ipairs(S.conns) do
		pcall(function()
			c:Disconnect()
		end)
	end
	S.conns = {}
	for _, d in ipairs(RS:GetDescendants()) do
		if d:IsA("RemoteEvent") then
			local watch, path = spyWatched(d)
			if watch then
				S.conns[#S.conns + 1] = d.OnClientEvent:Connect(function(...)
					if not S.on then
						return
					end
					local args = table.pack(...)
					local parts = {}
					for i = 1, args.n do
						parts[i] = spyFmt(args[i])
						spyScan(args[i])
					end
					spyAdd(("%s  <- server(%s)"):format(path, table.concat(parts, ", ")))
				end)
			end
		end
	end
end

local function spySet(v)
	if v then
		if not spyInstall() then
			return false, "This executor has no hookmetamethod"
		end
		S.on = true
		spyListen()
	else
		S.on = false
		for _, c in ipairs(S.conns) do
			pcall(function()
				c:Disconnect()
			end)
		end
		S.conns = {}
	end
	return true
end

local function spyText()
	return table.concat(S.log, "\n")
end

-- search the game for anything named like the given word (raid models, GUI text, remotes, values)
local function findNames(word)
	word = word:lower()
	local out, seen = {}, {}
	local function add(label)
		if not seen[label] then
			seen[label] = true
			out[#out + 1] = label
		end
	end
	local Players = game:GetService("Players")
	local roots = { RS, workspace, game:GetService("StarterGui") }
	pcall(function()
		roots[#roots + 1] = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	end)
	for _, root in ipairs(roots) do
		pcall(function()
			for _, d in ipairs(root:GetDescendants()) do
				if d.Name:lower():find(word, 1, true) then
					add(d.ClassName .. ": " .. d.Name)
				end
				if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Text:lower():find(word, 1, true) then
					add("Text: " .. d.Text:sub(1, 40) .. "  (" .. d.Name .. ")")
				end
				if d:IsA("StringValue") and d.Value:lower():find(word, 1, true) then
					add("StringValue " .. d.Name .. " = " .. d.Value)
				end
				if #out >= 40 then
					return
				end
			end
		end)
	end
	return out
end
S.set, S.text, S.find = spySet, spyText, findNames
return S
end)()

---------------------------------------------------------------- UI
local Main = UI.CreateMain({ Title = "Levian Hub", Desc = " - Final Swarm" })
local PageA = Main.CreatePage({ Page_Name = "About Us", Page_Title = "About Us" })
local SAb = PageA.CreateSection("About Us")
SAb.CreateLabel({ Title = "Levian Hub" })
-- centre the label (the library labels are left-aligned by default)
pcall(function()
	for _, root in ipairs({ game:GetService("CoreGui"), (gethui and gethui()) or game:GetService("CoreGui") }) do
		local g = root:FindFirstChild("Levian Hub GUI")
		if g then
			for _, d in ipairs(g:GetDescendants()) do
				if d:IsA("TextLabel") and d.Text == "Levian Hub" then
					d.TextXAlignment = Enum.TextXAlignment.Center
					d.TextSize = 22
					d.Font = Enum.Font.GothamBold
					d.TextColor3 = Color3.fromRGB(255, 204, 0)
				end
			end
		end
	end
end)
SAb.CreateButton({ Title = "Copy Link" }, function()
	local copy = setclipboard or toclipboard or (syn and syn.write_clipboard)
	local ok = copy and pcall(copy, LINK)
	UI.CreateNoti({ Title = "Levian Hub", Desc = ok and "Link copied" or LINK, ShowTime = 4 })
end)

-- Lobby tab: only in the lobby (99521272836282), not inside a match (79787558257549)
if IN_LOBBY then
local Page = Main.CreatePage({ Page_Name = "Lobby", Page_Title = "Lobby" })

local S1 = Page.CreateSection("CAMPAIGN")
reg.mode = S1.CreateDropdown({ Title = "Mode", List = { "Solo", "Duo", "Trio", "Squad" }, Default = cfg.mode }, function(v)
	cfg.mode = v
	save()
end)
reg.difficulty = S1.CreateDropdown({ Title = "Difficulty", List = { "Normal", "Hard", "Nightmare" }, Default = cfg.difficulty }, function(v)
	cfg.difficulty = v
	save()
end)
reg.challenges = S1.CreateDropdown({
	Title = "Challenge",
	List = CH_NAMES,
	Multi = true,
	Default = cfg.challenges,
}, function(sel)
	local out = {}
	for _, c in ipairs(CHALLENGES) do
		if type(sel) == "table" and sel[c[1]] then
			out[#out + 1] = c[1]
		end
	end
	cfg.challenges = out
	save()
end)
S1.CreateLabel({ Title = "Leave empty for default (no challenges)" })
reg.map = S1.CreateDropdown({
	Title = "Map",
	List = { "None", "Grasslands", "Desert", "Swamp", "Jungle", "Frost Forest", "Volcano", "Atlantis", "Crystal Cavern" },
	Default = cfg.map,
}, function(v)
	cfg.map = v
	save()
end)

local SE = Page.CreateSection("EVENT")
reg.event = SE.CreateDropdown({ Title = "Event", List = { "None", "Festive", "Halloween" }, Default = cfg.event }, function(v)
	cfg.event = v
	save()
end)

local SR = Page.CreateSection("RAID")
reg.raid = SR.CreateDropdown({ Title = "Raid", List = RAID_NAMES, Default = cfg.raid }, function(v)
	cfg.raid = v
	save()
end)
reg.raidDifficulty = SR.CreateDropdown({ Title = "Difficulty", List = { "Normal", "Hard", "Nightmare" }, Default = cfg.raidDifficulty }, function(v)
	cfg.raidDifficulty = v
	save()
end)
reg.raidMode = SR.CreateDropdown({ Title = "Mode", List = { "Solo", "Duo", "Trio", "Squad" }, Default = cfg.raidMode }, function(v)
	cfg.raidMode = v
	save()
end)
local SD = Page.CreateSection("DUNGEON")
-- floors available to this account (GetFloorLimit = highest unlocked floor)
local floorNames = { "None", "1" }
pcall(function()
	local r = getRemotes()
	if r and r.dqFunc then
		local limit = tonumber(r.dqFunc:InvokeServer("GetFloorLimit"))
		if limit and limit >= 1 then
			floorNames = { "None" }
			for i = 1, math.min(math.floor(limit), 100) do
				floorNames[#floorNames + 1] = tostring(i)
			end
		end
	end
end)
reg.dungeonFloor = SD.CreateDropdown({ Title = "Floor", List = floorNames, Default = tostring(cfg.dungeonFloor) }, function(v)
	cfg.dungeonFloor = v
	save()
end)
reg.dungeonMode = SD.CreateDropdown({ Title = "Mode", List = { "Solo", "Duo", "Trio", "Squad" }, Default = cfg.dungeonMode }, function(v)
	cfg.dungeonMode = v
	save()
end)
SD.CreateLabel({ Title = "Only one of Campaign / Raid / Dungeon can be active. Set the others to None." })

local S2 = Page.CreateSection("Actions")
local status = S2.CreateLabel({ Title = "Status: ready" })
local function setStatus(t)
	status.SetText("Status: " .. t)
end
-- pop-up notification (replaces console output)
local function notify(ok, msg, okTitle)
	setStatus(msg)
	UI.CreateNoti({ Title = ok and (okTitle or "Queue created") or "Queue failed", Desc = msg, ShowTime = 4 })
end

S2.CreateButton({ Title = "Join Now" }, function()
	local ok, msg = joinSelected()
	if msg then
		notify(ok, msg)
	end
end)
S2.CreateButton({ Title = "Leave Queue" }, function()
	local left = leaveQueue()
	notify(left, left and "Left the queue" or "Remotes not found", "Queue")
end)

local auto = false
tog.autoJoin = S2.CreateToggle({ Title = "Auto Join", Desc = "Retries every 20s; waits 2 minutes after a success", Default = false }, function(v)
	auto = v and true or false
	on.autoJoin = auto
	UI.CreateNoti({ Title = "Auto Join", Desc = auto and "ON" or "OFF", ShowTime = 2 })
	if auto then
		task.spawn(function()
			while auto do
				local ok, msg = joinSelected()
				if msg then
					notify(ok, msg)
				end
				task.wait(ok and 120 or 20)
			end
		end)
	end
end)

end

local PageF = Main.CreatePage({ Page_Name = "Farm Setting", Page_Title = "Farm Setting" })

local SFl = PageF.CreateSection("AUTO FARM")
tog.autoFarm = SFl.CreateToggle({ Title = "Auto Farm", Desc = "Fly / walk around where you switched it on", Default = false }, function(v)
	flyAuto = v and true or false
	on.autoFarm = flyAuto
	UI.CreateNoti({ Title = "Auto Farm", Desc = flyAuto and ("ON - " .. tostring(cfg.flyMode)) or "OFF", ShowTime = 2 })
	if flyAuto then
		startFarm()
	end
end)
reg.flyMode = SFl.CreateDropdown({ Title = "Mode", List = { "Walk Around", "Walk Circle", "Fly(risk)" }, Default = cfg.flyMode }, function(v)
	cfg.flyMode = v
	save()
	if flyAuto then
		startFarm() -- switch the running mode
	end
end)
reg.flyDistance = SFl.CreateSlider({ Title = "Distance (radius)", Min = 1, Max = 100, Default = tonumber(cfg.flyDistance) or 30 }, function(v)
	cfg.flyDistance = v
	save()
end)
reg.flyHeight = SFl.CreateSlider({ Title = "Height", Min = 1, Max = 100, Default = tonumber(cfg.flyHeight) or 25 }, function(v)
	cfg.flyHeight = v
	save()
end)
reg.flySpeed = SFl.CreateSlider({ Title = "Speed", Min = 1, Max = 100, Default = tonumber(cfg.flySpeed) or 30 }, function(v)
	cfg.flySpeed = v
	save()
end)


local SF = PageF.CreateSection("AUTO CARD")
tog.autoCard = SF.CreateToggle({ Title = "Auto Card", Desc = "Picks a card when the offers appear", Default = false }, function(v)
	cardAuto = v and true or false
	on.autoCard = cardAuto
	UI.CreateNoti({ Title = "Auto Card", Desc = cardAuto and "ON" or "OFF", ShowTime = 2 })
	if cardAuto then
		local token = {}
		cardToken = token
		task.spawn(function()
			while cardAuto and cardToken == token do
				pcall(cardStep)
				task.wait(0.2)
			end
		end)
	end
end)
reg.weaponsWanted = SF.CreateDropdown({ Title = "Weapons", List = WEAPONS, Multi = true, Search = true, Default = cfg.weaponsWanted }, function(sel)
	cfg.weaponsWanted = toArray(WEAPONS, sel)
	save()
end)
reg.cardsWanted = SF.CreateDropdown({ Title = "Cards", List = CARDS, Multi = true, Search = true, Default = cfg.cardsWanted }, function(sel)
	cfg.cardsWanted = toArray(CARDS, sel)
	save()
end)
reg.cardFallback = SF.CreateDropdown({ Title = "If nothing matches", List = { "Pick first card", "Reroll", "Do nothing" }, Default = cfg.cardFallback }, function(v)
	cfg.cardFallback = v
	save()
end)
reg.cardMaxRerolls = SF.CreateSlider({ Title = "Max rerolls per offer", Min = 0, Max = 10, Default = tonumber(cfg.cardMaxRerolls) or 3 }, function(v)
	cfg.cardMaxRerolls = v
	save()
end)
reg.cardBanish = SF.CreateToggle({ Title = "Auto Banish", Desc = "Removes cards from the Banish list", Default = cfg.cardBanish }, function(v)
	cfg.cardBanish = v and true or false
	save()
end)
reg.banishList = SF.CreateDropdown({ Title = "Banish list", List = BANISH_ALL, Multi = true, Search = true, Default = cfg.banishList }, function(sel)
	cfg.banishList = toArray(BANISH_ALL, sel)
	save()
end)
-- DODGE
do
	local SDg = PageF.CreateSection("DODGE")
	tog.autoDodge = SDg.CreateToggle({ Title = "Auto Dodge", Desc = "Steps out of hit circles", Default = false }, function(v)
		on.autoDodge = v and true or false
		setDodge("campaign", v)
		UI.CreateNoti({ Title = "Auto Dodge", Desc = v and "ON" or "OFF", ShowTime = 2 })
	end)
	tog.bossDodge = SDg.CreateToggle({ Title = "Boss Dodge", Desc = "Dodges hit circles only while a boss is alive", Default = false }, function(v)
		on.bossDodge = v and true or false
		setDodge("campaignBoss", v)
		UI.CreateNoti({ Title = "Boss Dodge", Desc = v and "ON" or "OFF", ShowTime = 2 })
	end)
	reg.dodgeRed = SDg.CreateToggle({ Title = "Dodge red zones / lines", Desc = "Also avoids flat red parts, not only parts with a matching name", Default = cfg.dodgeRed }, function(v)
		cfg.dodgeRed = v and true or false
		save()
	end)
	reg.dodgeMode = SDg.CreateDropdown({ Title = "Dodge mode", List = { "Safe", "Tween" }, Default = cfg.dodgeMode }, function(v)
		cfg.dodgeMode = v
		save()
	end)
	reg.dodgeSpeed = SDg.CreateSlider({ Title = "Dodge speed (Tween)", Min = 10, Max = 150, Default = tonumber(cfg.dodgeSpeed) or 60 }, function(v)
		cfg.dodgeSpeed = v
		save()
	end)
	reg.dodgeMargin = SDg.CreateSlider({ Title = "Safe distance outside circle", Min = 1, Max = 30, Default = tonumber(cfg.dodgeMargin) or 6 }, function(v)
		cfg.dodgeMargin = v
		save()
	end)
end

local PageC = Main.CreatePage({ Page_Name = "Campaign", Page_Title = "Campaign" })

local SB = PageC.CreateSection("AUTO BUBBLE")
tog.autoBubble = SB.CreateToggle({ Title = "Auto Bubble", Desc = "Moves to the nearest bubble", Default = false }, function(v)
	bubbleAuto = v and true or false
	on.autoBubble = bubbleAuto
	if not bubbleAuto then
		bubbleBusy = false
	end
	UI.CreateNoti({ Title = "Auto Bubble", Desc = bubbleAuto and ("ON - " .. tostring(cfg.bubbleMode)) or "OFF", ShowTime = 2 })
	if bubbleAuto then
		local token = {}
		bubbleToken = token
		task.spawn(bubbleLoop, token)
	end
end)
reg.bubbleBelow = SB.CreateSlider({ Title = "Take bubble below (%)", Min = 0, Max = 100, Default = tonumber(cfg.bubbleBelow) or 80 }, function(v)
	cfg.bubbleBelow = v
	save()
end)
reg.bubbleMode = SB.CreateDropdown({ Title = "Mode", List = { "Safe", "Tween" }, Default = cfg.bubbleMode }, function(v)
	cfg.bubbleMode = v
	save()
end)
reg.bubbleSpeed = SB.CreateSlider({ Title = "Tween speed", Min = 0, Max = 100, Default = tonumber(cfg.bubbleSpeed) or 20 }, function(v)
	cfg.bubbleSpeed = v
	save()
end)
SB.CreateLabel({ Title = "Goes to a bubble when oxygen is below the slider value." })

local SR = PageC.CreateSection("AUTO RIFT")
tog.autoRift = SR.CreateToggle({ Title = "Auto Rift", Desc = "Moves to the nearest rift", Default = false }, function(v)
	riftAuto = v and true or false
	on.autoRift = riftAuto
	UI.CreateNoti({ Title = "Auto Rift", Desc = riftAuto and ("ON - " .. tostring(cfg.riftMode)) or "OFF", ShowTime = 2 })
	if riftAuto then
		local token = {}
		riftToken = token
		task.spawn(riftLoop, token)
	else
		riftBusy = false
	end
end)
reg.riftMode = SR.CreateDropdown({ Title = "Mode", List = { "Safe", "Tween" }, Default = cfg.riftMode }, function(v)
	cfg.riftMode = v
	save()
end)
reg.riftSpeed = SR.CreateSlider({ Title = "Tween speed", Min = 0, Max = 100, Default = tonumber(cfg.riftSpeed) or 20 }, function(v)
	cfg.riftSpeed = v
	save()
end)
reg.riftStay = SR.CreateToggle({ Title = "Stay at rift", Desc = "Stays next to the rift while it exists", Default = cfg.riftStay }, function(v)
	cfg.riftStay = v and true or false
	save()
end)
SR.CreateLabel({ Title = "Auto Bubble has priority when oxygen is low." })

local SA = PageC.CreateSection("AFTER MATCH")
reg.afterMatch = SA.CreateDropdown({ Title = "When the match ends", List = { "Nothing", "Replay", "Lobby" }, Default = cfg.afterMatch }, function(v)
	cfg.afterMatch = v
	save()
end)
reg.afterDelay = SA.CreateSlider({ Title = "Delay (seconds)", Min = 0, Max = 30, Default = tonumber(cfg.afterDelay) or 3 }, function(v)
	cfg.afterDelay = v
	save()
end)
SA.CreateLabel({ Title = "Keep the menu hidden: it clicks the middle of the screen." })


do
	local PageR = Main.CreatePage({ Page_Name = "Raid", Page_Title = "Raid" })
	local SRa = PageR.CreateSection("AUTO RAID")
	tog.autoRaid = SRa.CreateToggle({ Title = "Auto Raid", Desc = "Plays the boss phases of the selected raid", Default = false }, function(v)
		on.autoRaid = v and true or false
		RAID.set(v)
		UI.CreateNoti({ Title = "Auto Raid", Desc = v and ("ON - " .. tostring(cfg.raidSelect)) or "OFF", ShowTime = 2 })
	end)
	reg.raidSelect = SRa.CreateDropdown({ Title = "Raid", List = { "Colosseum", "Sand Worm", "Dragon" }, Default = cfg.raidSelect }, function(v)
		cfg.raidSelect = v
		save()
	end)
	reg.raidMove = SRa.CreateDropdown({ Title = "Move mode", List = { "Safe", "Tween" }, Default = tostring(cfg.raidMove or "Tween") }, function(v)
		cfg.raidMove = v
		save()
	end)
	tog.escapeSand = SRa.CreateToggle({ Title = "Auto escape sand", Desc = "Spams jump while the MASH! JUMP! screen is up", Default = false }, function(v)
		on.escapeSand = v and true or false
		RAID.escapeSet(v and true or false)
	end)
	reg.raidDiscard = SRa.CreateToggle({ Title = "Discard", Desc = "On: choose Discard on the reward screen. Off: choose the ticket (claim)", Default = cfg.raidDiscard }, function(v)
		cfg.raidDiscard = v and true or false
		save()
	end)
	reg.raidWait = SRa.CreateSlider({ Title = "Max wait per zone / statue (s)", Min = 5, Max = 60, Default = tonumber(cfg.raidWait) or 20 }, function(v)
		cfg.raidWait = v
		save()
	end)
	SRa.CreateButton({ Title = "Show raid status" }, function()
		noti("Raid", RAID.status(), 6)
	end)
end

do
	local PageG = Main.CreatePage({ Page_Name = "Game Settings", Page_Title = "Game Settings" })
	local SG = PageG.CreateSection("CLAIM")

	-- The "Claim" buttons of the game's own menus are pressed (the game then sends its own remote). Templates, locked rows
	-- and the premium rewards are skipped; the old "Quests [New]" copy is skipped too.
	local function claimButtons(kind)
		local pg = game:GetService("Players").LocalPlayer:FindFirstChildOfClass("PlayerGui")
		local list, all = {}, nil
		if not pg then
			return list
		end
		for _, b in ipairs(pg:GetDescendants()) do
			if b:IsA("GuiButton") then
				local nm = b.Name:lower()
				if nm == "claim" or nm == "claimbutton" or nm == "claimall" then
					local low = b:GetFullName():lower()
					if not (low:find("template", 1, true) or low:find("locked", 1, true) or low:find("[new]", 1, true) or low:find("premiumreward", 1, true)) then
						local ok = false
						if kind == "daily" then
							ok = low:find(".frames.quests.", 1, true) and low:find(".daily quests.holder.", 1, true)
								and not (low:find(".questcompleted.", 1, true) or low:find(".questuncomplete", 1, true))
						elseif kind == "achievements" then
							ok = low:find(".frames.quests.", 1, true) and low:find(".achievements.", 1, true)
						elseif kind == "eventquest" then
							ok = low:find("%.frames%.[%w_]*event%.") and (low:find(".eventpage.", 1, true) or low:find(".dailypage.", 1, true))
						elseif kind == "eventpass" then
							ok = low:find("%.frames%.[%w_]*event%.") and low:find(".passpage.", 1, true)
						end
						if ok then
							if nm == "claimall" then
								all = all or b
							else
								list[#list + 1] = b
							end
						end
					end
				end
			end
		end
		if all and all.Visible and (kind == "achievements" or kind == "eventpass") then
			return { all }
		end
		return list
	end

	local tokens = {}
	local function runClaim(key, kind, title)
		local tok = {}
		tokens[key] = tok
		task.spawn(function()
			local last = -1
			while tokens[key] == tok do
				local pressed = 0
				for _, b in ipairs(claimButtons(kind)) do
					if tokens[key] ~= tok or pressed >= 40 then
						break
					end
					local row = b.Parent
					local rowHidden = row and row:IsA("GuiObject") and not row.Visible and b.Name:lower() ~= "claimall"
					if b.Parent and b.Visible and not rowHidden then
						if pressRaw(b) then
							pressed += 1
						end
						task.wait(0.12)
					end
				end
				if pressed > 0 and pressed ~= last then
					noti(title, ("Pressed %d claim button(s)"):format(pressed), 3)
				end
				last = pressed
				for _ = 1, 60 do
					if tokens[key] ~= tok then
						return
					end
					task.wait(0.5)
				end
			end
		end)
	end
	local function claimToggle(key, kind, title)
		tog[key] = SG.CreateToggle({ Title = title, Desc = "Claims every 30 s while on", Default = false }, function(v)
			on[key] = v and true or false
			if v then
				runClaim(key, kind, title)
			else
				tokens[key] = nil
			end
		end)
	end
	claimToggle("claimDaily", "daily", "Claim daily quest")
	claimToggle("claimAch", "achievements", "Claim achievements")
	claimToggle("claimEventQuest", "eventquest", "Claim event quest")
	claimToggle("claimEventPass", "eventpass", "Claim event pass")
end

local PageS = Main.CreatePage({ Page_Name = "Settings", Page_Title = "Settings" })
local SS = PageS.CreateSection("SETTINGS")
reg.autoExecute = SS.CreateToggle({ Title = "Auto Execute", Desc = "Reloads this script after changing map (lobby <-> match)", Default = cfg.autoExecute }, function(v)
	setAutoExecute(v)
	UI.CreateNoti({ Title = "Auto Execute", Desc = v and "ON" or "OFF", ShowTime = 2 })
end)
reg.autoMinimize = SS.CreateToggle({ Title = "Auto Minimize", Desc = "Hides the menu automatically when the script loads", Default = cfg.autoMinimize }, function(v)
	cfg.autoMinimize = v and true or false
	save()
	UI.CreateNoti({ Title = "Auto Minimize", Desc = v and "ON - the menu hides on load" or "OFF", ShowTime = 2 })
end)
SS.CreateLabel({ Title = "No need to enable auto execute in your executor." })

local SC = PageS.CreateSection("CONFIG")
local cfgNameInput, cfgSelected = "", ""
local cfgList, autoList
local function withNone(names)
	local l = { "None" }
	for _, n in ipairs(names) do
		l[#l + 1] = n
	end
	return l
end
local function refreshLists()
	local names = configNames()
	pcall(cfgList.Refresh, names)
	pcall(autoList.Refresh, withNone(names))
end
SC.CreateBox({ Title = "Config name", Default = "" }, function(v)
	cfgNameInput = cleanName(v)
end)
SC.CreateButton({ Title = "Save" }, function()
	if cfgNameInput == "" then
		noti("Config", "Type a config name first", 3)
		return
	end
	store.configs[cfgNameInput] = snapshot()
	saveStore()
	refreshLists()
	noti("Config", "Saved: " .. cfgNameInput, 3)
end)
cfgList = SC.CreateDropdown({ Title = "Config", List = configNames() }, function(v)
	cfgSelected = tostring(v or "")
end)
SC.CreateButton({ Title = "Load" }, function()
	if cfgSelected == "" or not store.configs[cfgSelected] then
		noti("Config", "Select a saved config first", 3)
		return
	end
	applyConfig(cfgSelected)
	noti("Config", "Loaded: " .. cfgSelected, 3)
end)
SC.CreateButton({ Title = "Delete" }, function()
	if cfgSelected == "" or not store.configs[cfgSelected] then
		noti("Config", "Select a saved config first", 3)
		return
	end
	local gone = cfgSelected
	store.configs[gone] = nil
	if store.autoLoad == gone then
		store.autoLoad = ""
		pcall(autoList.SetValue, "None")
	end
	saveStore()
	cfgSelected = ""
	pcall(cfgList.SetValue, nil)
	refreshLists()
	noti("Config", "Deleted: " .. gone, 3)
end)
autoList = SC.CreateDropdown({
	Title = "Auto Load",
	List = withNone(configNames()),
	Default = (store.configs[store.autoLoad] and store.autoLoad) or "None",
}, function(v)
	store.autoLoad = (v == "None") and "" or tostring(v)
	saveStore()
end)
SC.CreateLabel({ Title = "Save stores the whole menu, including the toggles that are on." })

-- open the first working tab (Lobby in the lobby, Campaign in a match)
local firstTab = IN_LOBBY and "Lobby" or "Campaign"
pcall(function()
	for _, root in ipairs({ game:GetService("CoreGui"), (gethui and gethui()) or game:GetService("CoreGui") }) do
		local g = root:FindFirstChild("Levian Hub GUI")
		if g then
			for _, d in ipairs(g:GetDescendants()) do
				if d:IsA("TextButton") and d.Text == firstTab then
					local ok = pcall(function()
						for _, c in ipairs(getconnections(d.MouseButton1Click)) do
							c:Fire()
						end
					end)
					if not ok and firesignal then
						pcall(firesignal, d.MouseButton1Click)
					end
					return
				end
			end
		end
	end
end)

-- auto load the chosen config once the menu is built
local autoName = store.autoLoad
if autoName ~= "" and store.configs[autoName] then
	task.delay(1.5, function()
		if applyConfig(autoName) then
			UI.CreateNoti({ Title = "Config", Desc = "Auto loaded: " .. autoName, ShowTime = 3 })
		end
	end)
end

UI.CreateNoti({ Title = "Final Swarm v1.03", Desc = "Menu ready. Pick a mode, then Join Now.", ShowTime = 5 })

-- Auto Minimize: hide the window like the "-" button does (the X logo stays and reopens it)
if cfg.autoMinimize then
	task.delay(2, function()
		pcall(Main.SetVisible, false)
	end)
end
