-- I making script for fun, Respect me Dont steal it😄
-- discord.gg/Mc2YpMT2cF

local base = "https://raw.githubusercontent.com/PanX77/Levian/refs/heads/main/"
local games = {
	[2753915549] = "bf.lua", -- Blox Fruits Sea 1
	[85211729168715] = "bf.lua", -- Blox Fruits Sea 1
	[4442272183] = "bf.lua", -- Sea 2
	[79091703265657] = "bf.lua", -- Sea 2 new
	[7449423635] = "bf.lua", -- Sea 3
	[100117331123089] = "bf.lua", -- Sea 3 new
	[99521272836282] = "fs.lua", -- final swarm lobby
	[79787558257549] = "fs.lua", -- final swarm
	[0] = "tapsim.lua", -- Tap Simulator reborn 72858262610964
	[7871169780] = "minesweeper.lua", -- bLockerman's Minesweeper
	[9797651295] = "minesweeper.lua", -- bLockerman's Minesweeper tutorial
	[17625359962] = "Rivals.lua", -- Rivals
	[18126510175] = "Rivals.lua", -- Rivals (mobile)
	[129604661913557] = "Rivals.lua", -- Rivals (free for all)
	[117398147513099] = "Rivals.lua", -- Rivals (Match)
	[133215910299950] = "Rivals.lua", --Rivals (Gun Game)
	[71874690745115] = "Rivals.lua", -- Rival (deathmatch)
	[0] = "TFfA.lua", -- Trow food for animals 120219252362013
	[96090480302630] = "Fps.lua", -- Fpv warfare
	[89677538378128] = "Fps.lua", -- Rush
	[111699895717277] = "Fps.lua", -- warpath beta
	[95981873281930] = "Fps.lua", --Fearless Contract
	[126053292546368] = "Fps.lua", --Fearless Contract
	[131088854031226] = "Fps.lua", --Fearless Contract kasbah
	[91808132832703] = "Fps.lua", --Fearless Contract Bind
	[108525579874146] = "Fps.lua", --Fearless Contract Ascent
	[83618065917332] = "Fps.lua", --Fearless Contract Lotus
	[85553143680843] = "Fps.lua", --Fearless Contract Game Mega
	[286090429] = "Fps.lua", -- Arsensal main
	[79137385850056] = "Fps.lua", -- Arsensal 32 Player Chaos
	[112464274410705] = "Fps.lua", -- Arsenal Clown Infection
	[78884249003161] = "VoxelWars.lua", -- Voxel wars
	[112087763192016] = "Fps.lua", -- Deaggle arena rank
	[84556640895285] = "Fps.lua", --  Deaggle arena lobby
	[94334870778766] = "Fps.lua", --  Deaggle arena event
	[136950553817177] = "Fps.lua", --  Deaggle arena trade
	[117053054741464] = "Fps.lua", --  Deaggle arena rank duo
	[112087763192016] = "Fps.lua", --  Deaggle arena rank duo2
	[81748781442029] = "Fps.lua", -- warfare
	[17516596118] = "Hypershot.lua", -- hypershot
	[108428559529058] = "Hypershot.lua", -- hypershot duels
	[134474332601640] = "Hypershot.lua", -- hypershot Duel Hub
	[92980558919575] = "Hypershot.lua", -- hypershot Snipers Only
	[122181485177067] = "Hypershot.lua", -- hypershot Gun Game
	[100040622766961] = "Hypershot.lua", -- hypershot
	[86696142930150] = "Hypershot.lua", -- hypershot
	[131008473296170] = "Hypershot.lua", -- hypershot
	[108533757090220] = "GTD.lua", -- Garden Tower Defense
	[123516946198836] = "GTD.lua", -- Garden Tower Defense game
	[116497287371701] = "Karinderya.lua", -- Karinderya
	[142823291] = "MM2.lua", -- Murder Mystery 2
	[205224386] = "HideSeek.lua", -- Hide and Seek Extreme
	[122446657157717] = "SA.lua", -- Sniper Arena
	[74424488747487] = "SA.lua", -- Sniper Arena mobile
	[126042865144779] = "SA.lua", -- Sniper Arena Arcade
	[81864505280935] = "SA.lua", -- Sniper Arena GunGmae
	[100408391741219] = "SA.lua", -- Sniper Arena Grapple
	[115517196855730] = "SA.lua", -- Sniper Arena Dash Arcade
	[114302148100793] = "SA.lua", -- Sniper Arena Ranked Arcade
	[97351083183660] = "SA.lua", -- Sniper Arena No Bots Ranked Arcade
	[119317767324342] = "SA.lua", -- Sniper Arena No Bots Ranked Arcade Mobile
	[90165746516953] = "SA.lua", -- Sniper Arena Matchmaking
	[119259569670784] = "SA.lua", -- Sniper Arena arcade andro?
	[96216501849190] = "SA.lua", -- Sniper Arena Arcade-Mobile
	[109735787761719] = "SA.lua", -- Sniper Arena ranked Arcade-Mobile
	[90568084448279] = "Fps.lua", -- One Tap
	[136801880565837] = "Flick.lua", -- [FPS] Flick
	[99125759083858] = "BowArena.lua", -- Bow Arena
	[135856908115931] = "KnifeVsGunDuels.lua", -- [DUELS] Murderers VS Sheriffs
	[12355337193] = "KnifeVsGunDuels.lua", -- MVSD | Murderers VS Sheriffs Duels
	[15385224902] = "KnifeVsGunDuels.lua", -- MVSD | Murderers VS Sheriffs Duels beginer
	[120700541929930] = "KnifeVsGunDuels.lua", -- Knife VS Gun DUELS
	[87018676608089] = "Fps.lua", -- Pistol Arena
	[15555246249] = "DogsOfWar.lua", -- Dogs Of War
	[121395544767340] = "DogsOfWar.lua", -- Dogs Of War mobile
	[82835505740239] = "PistolDuels.lua", -- PISTOL-DUELS
	[102560532380721] = "PistolDuels.lua", -- PISTOL-DUELS match
	[111631524090539] = "Fps.lua", -- Pixel Arena
	[93370370069555] = "Fps.lua", -- CuteShot
	[14518422161] = "Fps.lua", -- GunFight
	[15514727567] = "Fps.lua", -- GunFight
	[10260193230] = "MemeSea.lua", -- Meme Sea
	[130878180532794] = "RoChess.lua", -- RoChess
	[98440368952605] = "PhonkChess.lua", -- Phonk Chess
	[99228700827400] = "ChessBattle.lua", -- Chess Battle
	
}


local SETTINGS_DIR = "Levian Hub"
local SETTINGS_FILE = SETTINGS_DIR .. "/Intro_LevianHub.txt"

local function readSettings()
	local cfg = {Intro = true, LastSession = "", exists = false}
	if isfile and readfile then
		local ok, exists = pcall(isfile, SETTINGS_FILE)
		if ok and exists then
			cfg.exists = true
			local ok2, content = pcall(readfile, SETTINGS_FILE)
			if ok2 and type(content) == "string" then
				for line in content:gmatch("[^\r\n]+") do
					local k, v = line:match("^%s*([%w_]+)%s*=%s*(.-)%s*$")
					if k == "Intro" then
						local lv = v:lower()
						cfg.Intro = not (lv == "false" or lv == "off" or lv == "no" or lv == "0")
					elseif k == "LastSession" then
						cfg.LastSession = v
					end
				end
			end
		end
	end
	return cfg
end

local function writeSettings(cfg)
	if not writefile then return end
	pcall(function()
		if makefolder and isfolder and not isfolder(SETTINGS_DIR) then
			makefolder(SETTINGS_DIR)
		end
		writefile(SETTINGS_FILE, table.concat({
			"-- Levian Hub intro settings",
			"Intro=" .. (cfg.Intro and "true" or "false"),
			"LastSession=" .. tostring(cfg.LastSession or ""),
		}, "\n"))
	end)
end

local function getSessionId()
	local ok, id = pcall(function()
		return game:GetService("RbxAnalyticsService"):GetSessionId()
	end)
	if ok and type(id) == "string" and id ~= "" then
		return id
	end
	return nil
end

local function shouldPlayIntro()
	local env = (getgenv and getgenv()) or _G
	local cfg = readSettings()
	if not cfg.exists then
		writeSettings(cfg)
	end

	local sid = getSessionId()
	local function markSession()
		env.LevianIntroPlayed = true
		if sid then
			cfg.LastSession = sid
			writeSettings(cfg)
		end
	end

	local t = (time and time()) or 999
	if not game:IsLoaded() or t < 5 then
		markSession() 
		return false
	end

	if not cfg.Intro then
		return false
	end

	if env.LevianIntroPlayed or (sid and cfg.LastSession == sid) then
		return false
	end

	markSession()
	return true
end

local file = games[game.PlaceId]
if file then
	if shouldPlayIntro() then
		task.spawn(function()
			pcall(function()
				loadstring(game:HttpGet(base .. "intro.lua"))()
			end)
		end)
	end
	loadstring(game:HttpGet(base .. file))()
else
	warn("Game not supported yet: " .. tostring(game.PlaceId))
	pcall(function()
		loadstring(game:HttpGet(base .. "unsupported.lua"))()
	end)
end
