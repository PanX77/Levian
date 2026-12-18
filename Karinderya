--// Levian Hub - Restaurant
--// UI: LevianUI.lua

local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/PanX77/Levian/refs/heads/main/LevianUI.lua"))()

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local LocalPlayer = Players.LocalPlayer

--==================== CONFIG ====================
local Config = {
    DiscordLink = "https://discord.gg/ISI_LINK_DISCORD_KAMU",
    Language = "en", -- "en" (default) or "id"

    -- prompt text (ActionText / ObjectText), case-insensitive
    TakeOrder = { "take order" },
    Assign    = { "assign" },
    Serve     = { "serve" },
    Wash      = { "wash" }, -- only prompts whose action is exactly "Wash"

    -- ONLY these foods are picked up (ActionText must CONTAIN one of these words).
    -- "Silog" matches HungSilog / HotSilog / BangSilog, "Tocilog" is spelled differently (no "silog" inside), "Lugaw" matches LugawPlain / LugawGoto, ...
    -- food slots (Workspace.<Restaurant>.Serve.<n>) that are traps: pressing them gets you kicked for "unusual movement"
    TrapSlots = { ["13"] = true },
    Food = { "Lugaw", "Silog", "Tocilog", "Lutong", "Pasta", "Prito", "Gulay", "Seafood" },

    -- Prompts containing these words are always ignored (buy prompts, trap prompts)
    Exclude = { "buy", "purchase", "crispypata", "crispy pata" },

    -- "Teleport" (instant) or "Walk"
    MoveMode = "Teleport",
    MaxTeleport = 120,       -- farther prompts are skipped (anti "unusual movement")
    MaxWalk = 80,
    WalkTimeout = 6,
    Radius = 80,
    RestaurantName = "",     -- optional manual override, e.g. "Karenderya" (leave empty = auto detect)             -- prompts outside the restaurant model must be this close to it

    TakeRetry = 4,           -- re-open Take Order if no Assign button is visible (seconds)

    WashHold = 3,            -- Auto Wash: hold seconds, then release and repeat

    TruckMaxTeleport = 250,
    CleanMaxTeleport = 250,
    EventMaxTeleport = 250,

    -- If one of these texts shows up on screen, Auto Event stops by itself
    EventStop = { "not enough", "insufficient", "don't have enough", "dont have enough",
                  "cannot afford", "can't afford", "tidak cukup", "kurang" },

    BuyWords = { "buy", "purchase" }, -- text of the buy buttons inside the shop UI
    ShopTabs = { "low", "meats", "frozen", "drinks", "others" }, -- category tabs of the Grocery UI
    BuyDelay = 0.3,

    -- Shop purchases are sent straight to the server (copied with the Shop Spy):
    -- ReplicatedStorage.Remotes.ShopRemotes.BuyIngredient:InvokeServer(id, amount, "Cash")
    BuyRemote = { "Remotes", "ShopRemotes", "BuyIngredient" },
    -- { id, display name }. IDs marked (*) were inferred from the UI names, not seen in the remote yet.
    ShopItems = {
        { "Rice", "25kg Rice" }, { "Condiments", "Condiments" }, { "Egg", "Egg" },
        { "Vegetable", "1kg Vegetable" }, -- (*)
        { "CornBeef", "12 Cans Cornbeef" }, { "Cheese", "Cheese 430g" },
        { "SpaghettiPack", "Spaghetti Pack" }, { "CarbonaraPack", "Carbonara Pack" },
        { "Noodles", "Noodles" }, { "Chicharon", "Chicharon" },
        { "Suprise", "Suprise 12 Pcs" }, { "Loyal", "Loyal 12 Pcs" }, { "Kola", "Kola 12 Pcs" },
        { "Bacon", "1kg Bacon" }, { "Tapa", "1kg Tapa" }, { "Tocino", "1kg Tocino" },
        { "Hotdog", "1kg Hotdog" }, { "Hungarian", "1kg Hungarian" },
        { "IhawBundle", "Ihaw Bundle" }, { "Lobster", "1kg Lobster" }, { "TunaFillet", "1kg TunaFillet" },
        { "SalmonFillet", "1kg SalmonFillet" }, { "Squid", "1kg Squid" }, { "Crab", "1kg Crab" },
        { "Prawn", "1kg Prawn" }, { "Shrimp", "1kg Shrimp" },
        { "Chicken", "1kg Chicken" }, { "Beef", "1kg Beef" }, { "Pork", "1kg Pork" }, { "Bangus", "1kg Bangus" }, -- (*)
    },

    -- BuyFurniture:InvokeServer(category, sub, name, price)  (from the spy log)
    FurnRemote = { "Remotes", "ShopRemotes", "BuyFurniture" },
    FurnItems = {
        { "Dining", "Tables", "WoodPlank", 124 },
        { "Dining", "Tables", "Wooden", 362 },
        { "Dining", "Tables", "RedWoodTable", 418 },
        { "Dining", "Tables", "MonoblockTable", 731 },
        { "Dining", "Tables", "ElegantWoodTable", 2859 },
        { "Dining", "Tables", "ParsonsTable", 4983 },
        { "Dining", "Tables", "SlatBackTable", 6797 },
        { "Dining", "Chairs", "Wooden", 365 },
        { "Dining", "Chairs", "RedWoodChair", 415 },
        { "Dining", "Chairs", "MonoblockChair", 735 },
        { "Dining", "Chairs", "ElegantWoodChair", 2855 },
        { "Dining", "Chairs", "ParsonsChair", 4985 },
        { "Kitchen", "Stoves", "StandardStove", 2198 },
        { "Dining", "Paints", "Red", 250 },
        { "Dining", "Paints", "Yellow", 250 },
        { "Dining", "Paints", "Pink", 250 },
        { "Dining", "Paints", "Green", 250 },
        { "Dining", "Paints", "Brown", 250 },
        { "Dining", "Paints", "PastelOrange", 250 },
        { "Dining", "Paints", "PastelViolet", 250 },
        { "Dining", "Paints", "PastelBrown", 250 },
        { "Dining", "Paints", "Gray", 250 },
        { "Dining", "Paints", "CarnationPink", 250 },
        { "Dining", "Paints", "NeonOrange", 250 },
        { "Dining", "Paints", "DeepOrange", 250 },
        { "Dining", "Paints", "LimeGreen", 250 },
        { "Dining", "Paints", "Maroon", 250 },
        { "Dining", "Materials", "Cement", 1000 },
        { "Dining", "Materials", "WoodPlank", 2000 },
        { "Dining", "Materials", "Brick", 3000 },
        { "Dining", "Materials", "Ceramic", 5000 },
        { "Dining", "Materials", "Marble", 5000 },
        { "Dining", "Materials", "Pebble", 5000 },
        { "Dining", "Materials", "Cobblestone", 5000 },
        { "Dining", "Tiles", "Tile1", 500000 },
        { "Dining", "Tiles", "Tile2", 500000 },
        { "Dining", "Tiles", "Tile3", 500000 },
        { "Dining", "Tiles", "Tile4", 500000 },
        { "Dining", "Tiles", "Tile5", 500000 },
        { "Dining", "Tiles", "Tile7", 500000 },
        { "Dining", "Tiles", "Tile8", 500000 },
        { "Dining", "Tiles", "Tile9", 500000 },
        { "Dining", "Tiles", "Tile12", 500000 },
        { "Dining", "Tiles", "Tile13", 500000 },
        { "Dining", "Tiles", "Tile15", 500000 },
        { "Dining", "Tiles", "Tile16", 500000 },
        { "Dining", "Tiles", "Tile17", 500000 },
        { "Dining", "Tiles", "Tile20", 500000 },
        { "Dining", "Tiles", "Tile23", 500000 },
        { "Dining", "Tiles", "Tile25", 500000 },
        { "Dining", "Tiles", "Tile27", 500000 },
        { "Dining", "Tiles", "Tile28", 500000 },
        { "Dining", "Tiles", "Tile29", 500000 },
        { "Dining", "Tiles", "Tile30", 500000 },
        { "Dining", "Tiles", "Tile31", 500000 },
        { "Dining", "Tiles", "Tile34", 500000 },
        { "Dining", "Tiles", "Tile35", 500000 },
        { "Dining", "Tiles", "Tile36", 500000 },
        { "Dining", "Tiles", "Tile37", 500000 },
        { "Dining", "Tiles", "Tile38", 500000 },
        { "Dining", "Tiles", "Tile39", 500000 },
        { "Dining", "Tiles", "Tile41", 500000 },
        { "Dining", "Tiles", "Tile42", 500000 },
    },

    -- Auto Stop Thief: hit customers who run off without paying
    ThiefTools = { "Pan", "Spatula" },       -- tool names in your inventory
    ThiefWords = { "stole", "ran off", "without paying" }, -- on-screen notice
    ThiefBillboards = { "runaway" },         -- BillboardGui name above a fleeing customer (seen with the debug button)
    ThiefMax = 250,                          -- max distance (studs) to the angry customer
    ThiefTimeout = 15,                       -- seconds to chase one customer

    -- return to the restaurant after leaving it (Garbage, Clean Up, Carolers, Gift, Thief) and before Take/Serve/Wash
    ReturnHop = 0,        -- 0 = one teleport; e.g. 60 = go back in hops of 60 studs
    ReturnHopWait = 0.35, -- seconds between hops
    -- movement log (saved in the executor's workspace folder) to find what triggers "unusual movement"
    MoveLog = true,
    MoveLogFile = "LevianHub_MovementLog.txt",
    MoveWarnDist = 100,   -- mark a single move above this many studs as [FAR]
    MoveWarnSpeed = 150,  -- mark moves faster than this (studs/second) as [FAST]

    Notifications = false, -- true = show popups again (Shop Spy popups are always shown)

    Delay = 0.8,             -- pause between loop iterations (seconds)
}
--================================================

--------------------------- language ---------------------------
local Strings = {
    en = {
        about = "About Us", main = "Main", event = "Event", shop = "Shop",
        copy_discord = "Copy Discord", discord = "Discord", discord_copied = "Discord link copied",
        hop = "Hop Server", fewest = "Fewest Server", server = "Server",
        hop_none = "No other server found", fewest_none = "No quiet server found",
        hop_go = "Joining (%d/%d)", hop_fail = "Teleport failed: %s",
        player = "Player", select_player = "Select Player", refresh_player = "Refresh Player",
        target = "Target: %s", player_list = "Player list updated", status = "Status: %s", idle = "idle",
        auto = "Auto", tools = "Tools",
        farm = "Auto Farm", farm_d = "Runs Take Order + Serve + Wash",
        take = "Auto Take Order", take_d = "Opens Take Order and presses the top Assign",
        serve = "Auto Serve", serve_d = "Picks up food, goes to the customer, presses Serve",
        wash = "Auto Wash", wash_d = "Only Wash prompts (hold 3s, release, repeat)",
        clean = "Auto Clean Up", clean_d = "Only Clean Up prompts (any trash)",
        garbage = "Auto Garbage", garbage_d = "Picks up trash instantly, presses Throw until it disappears",
        scan = "Scan Prompts (see F9)", scan_done = "%d prompts found, check console (F9)",
        scan_shop = "Scan Shop UI (see F9)",
        ev_toggle = "Auto Carolers", ev_d = "Give 100 Ang Pao",
        gift = "Auto Open Santa Gift", gift_d = "Only Open Gift (Santa Gifts) prompts",
        shop_items = "Shop Items", shop_pick = "Items to buy", refresh_items = "Refresh Items (open shop first)",
        autobuy = "Auto Buy", autobuy_d = "Buys only the selected items (sent straight to the server)",
        buyall = "Buy All", buyall_d = "Buys every item in the shop",
        items_found = "%d shop items found", items_none = "No shop items found. Open the shop UI first.",
        buy_sel_none = "Buy: select items first", buy_do = "Buy: %s",
        spy = "Shop Spy (press the buttons you want)", spy_d = "Copies buttons, prompts (pick up / serve) AND what the game sends to the server",
        spy_rec = "Recorded: %s", spy_on = "Spy ON: now click the buy buttons in the shop", spy_off = "Spy OFF",
        spy_clear = "Clear Recorded Buttons", spy_cleared = "Recorded buttons cleared",
        usemax = "Use Max button", usemax_d = "Auto Buy / Buy All press Max instead of Buy!",
        spy_purchase = "Purchase copied: %s", spy_nohook = "This executor cannot hook remotes (hookmetamethod). Only buttons will be recorded.",
        spy_copy = "Copy Recorded to Clipboard", spy_copied = "%d recording(s) copied. Paste it in chat.", spy_copy_fail = "No clipboard support; see the console (F9)",
        amount = "Amount per purchase", spy_section = "Shop Spy", buy_nomoney = "Not enough money, buying stopped", buy_noremote = "Buy remote not found (check Config.BuyRemote)",
        thief = "Auto Stop Thief", thief_d = "Hits customers who run off without paying (Pan / Spatula)",
        thief_notool = "No Pan or Spatula in your inventory", thief_chase = "Thief: hitting the customer", thief_done = "Thief: done",
        furn = "Furniture", furn_pick = "Furniture to buy", furn_amount = "Amount per item", furn_buy = "Buy Selected", furn_tables = "Buy All Tables", furn_chairs = "Buy All Chairs",
        furn_done = "Furniture purchase finished", furn_none = "Furniture: select items first", st_g_back = "Returning to the restaurant",
        loaded = "Script loaded",
        st_rest = "Restaurant detected: %s", st_rest_none = "Restaurant not found. Stand inside your restaurant and turn it on again",
        st_skip = "SKIPPED (too far, %d studs): %s", st_walk = "walking to: %s",
        st_serve_none = "Serve: no food ready", st_serve_pick = "Serve: picking up %s (Table %s)",
        st_serve_go = "Serve: delivering to Table %s", st_serve_nofind = "Serve: Serve prompt for Table %s not found",
        st_serve_far = "Serve: %s is too far / unreachable", st_retry = "retry %d",
        st_wash = "Wash: holding %d sec",
        st_g_none = "Garbage: no trash", st_g_wait = "Garbage: waiting %d second to action",
        st_g_pick = "Garbage: picking up", st_g_throw = "Garbage: throwing in truck",
        st_g_truck = "Garbage: truck prompt not found / too far",
        st_c_none = "Clean Up: no trash", st_c_do = "Clean Up: %s",
        st_gift_none = "Gift: no Santa Gift", st_gift_do = "Gift: %s",
        st_ev_none = "Event: Carolers not found", st_ev_do = "Event: %s",
        st_ev_stop = "Event stopped: not enough notification",
    },
    id = {
        about = "Tentang Kami", main = "Utama", event = "Event", shop = "Toko",
        copy_discord = "Salin Discord", discord = "Discord", discord_copied = "Link Discord disalin",
        hop = "Pindah Server", fewest = "Server Tersepi", server = "Server",
        hop_none = "Server lain tidak ditemukan", fewest_none = "Server sepi tidak ditemukan",
        hop_go = "Pindah (%d/%d)", hop_fail = "Gagal pindah: %s",
        player = "Pemain", select_player = "Pilih Pemain", refresh_player = "Refresh Pemain",
        target = "Target: %s", player_list = "Daftar pemain diperbarui", status = "Status: %s", idle = "diam",
        auto = "Otomatis", tools = "Alat",
        farm = "Auto Farm", farm_d = "Menjalankan Take Order + Serve + Wash",
        take = "Auto Take Order", take_d = "Membuka Take Order dan menekan Assign paling atas",
        serve = "Auto Serve", serve_d = "Ambil makanan, ke pelanggan, tekan Serve",
        wash = "Auto Wash", wash_d = "Hanya prompt Wash (tahan 3 dtk, lepas, ulangi)",
        clean = "Auto Clean Up", clean_d = "Hanya prompt Clean Up (sampah apa pun)",
        garbage = "Auto Garbage", garbage_d = "Ambil sampah langsung, tekan Throw sampai hilang",
        scan = "Scan Prompt (lihat F9)", scan_done = "%d prompt ditemukan, cek console (F9)",
        scan_shop = "Scan UI Toko (lihat F9)",
        ev_toggle = "Auto Carolers", ev_d = "Give 100 Ang Pao",
        gift = "Auto Buka Santa Gift", gift_d = "Hanya prompt Open Gift (Santa Gifts)",
        shop_items = "Item Toko", shop_pick = "Item yang dibeli", refresh_items = "Refresh Item (buka toko dulu)",
        autobuy = "Auto Buy", autobuy_d = "Hanya membeli item yang dipilih (langsung ke server)",
        buyall = "Buy All", buyall_d = "Membeli semua item di toko",
        items_found = "%d item toko ditemukan", items_none = "Item toko tidak ditemukan. Buka UI toko dulu.",
        buy_sel_none = "Buy: pilih item dulu", buy_do = "Buy: %s",
        spy = "Spy Toko (tekan tombol yang diinginkan)", spy_d = "Menyalin tombol, prompt (ambil makanan / serve) DAN yang dikirim game ke server",
        spy_rec = "Terekam: %s", spy_on = "Spy AKTIF: klik tombol beli di toko", spy_off = "Spy MATI",
        spy_clear = "Hapus Tombol Terekam", spy_cleared = "Tombol terekam dihapus",
        usemax = "Pakai tombol Max", usemax_d = "Auto Buy / Buy All menekan Max, bukan Buy!",
        spy_purchase = "Pembelian disalin: %s", spy_nohook = "Executor ini tidak bisa hook remote (hookmetamethod). Hanya tombol yang direkam.",
        spy_copy = "Salin Rekaman ke Clipboard", spy_copied = "%d rekaman disalin. Tempel di chat.", spy_copy_fail = "Tidak ada clipboard; lihat console (F9)",
        amount = "Jumlah per pembelian", spy_section = "Spy Toko", buy_nomoney = "Uang tidak cukup, pembelian dihentikan", buy_noremote = "Remote beli tidak ditemukan (cek Config.BuyRemote)",
        thief = "Auto Stop Thief", thief_d = "Memukul pelanggan yang kabur tanpa bayar (Pan / Spatula)",
        thief_notool = "Pan atau Spatula tidak ada di inventory", thief_chase = "Thief: memukul pelanggan", thief_done = "Thief: selesai",
        furn = "Furnitur", furn_pick = "Furnitur yang dibeli", furn_amount = "Jumlah per item", furn_buy = "Beli yang Dipilih", furn_tables = "Beli Semua Meja", furn_chairs = "Beli Semua Kursi",
        furn_done = "Pembelian furnitur selesai", furn_none = "Furnitur: pilih item dulu", st_g_back = "Kembali ke toko",
        loaded = "Script dimuat",
        st_rest = "Restoran terdeteksi: %s", st_rest_none = "Restoran tidak ditemukan. Berdirilah di dalam restoranmu lalu nyalakan lagi",
        st_skip = "DILEWATI (terlalu jauh, %d studs): %s", st_walk = "jalan ke: %s",
        st_serve_none = "Serve: belum ada makanan siap", st_serve_pick = "Serve: ambil %s (Table %s)",
        st_serve_go = "Serve: antar ke Table %s", st_serve_nofind = "Serve: prompt Serve Table %s tidak ditemukan",
        st_serve_far = "Serve: %s terlalu jauh / tidak terjangkau", st_retry = "ulang %d",
        st_wash = "Wash: tahan %d dtk",
        st_g_none = "Garbage: tidak ada sampah", st_g_wait = "Garbage: waiting %d second to action",
        st_g_pick = "Garbage: ambil sampah", st_g_throw = "Garbage: buang ke truk",
        st_g_truck = "Garbage: prompt truk tidak ditemukan / terlalu jauh",
        st_c_none = "Clean Up: tidak ada sampah", st_c_do = "Clean Up: %s",
        st_gift_none = "Gift: tidak ada Santa Gift", st_gift_do = "Gift: %s",
        st_ev_none = "Event: Carolers tidak ditemukan", st_ev_do = "Event: %s",
        st_ev_stop = "Event berhenti: notifikasi tidak cukup",
    },
}

local function tr(k, ...)
    local s = (Strings[Config.Language] or Strings.en)[k] or Strings.en[k] or k
    if select("#", ...) > 0 then
        local ok, out = pcall(string.format, s, ...)
        return ok and out or s
    end
    return s
end

--------------------------- state ---------------------------
local Target = LocalPlayer -- selected player (default: yourself)
local Keys = { "Farm", "Take", "Serve", "Wash", "CleanUp", "Garbage", "Event", "Gift", "Buy", "BuyAll", "Thief" }
local State, Run, Active = {}, {}, {}
for _, k in ipairs(Keys) do State[k] = false; Run[k] = 0; Active[k] = false end
local Toggles = {}

-- popups: off by default (Config.Notifications). The Shop Spy keeps its own popups.
local function notify(t)
    if Config.Notifications then Library.CreateNoti(t) end
end

--------------------------- movement log ---------------------------
local MoveLog = { lines = {}, pending = {}, t0 = os.clock(), lastT = nil, lastMoveT = -100, count = 0 }

local function hrpNow()
    local c = LocalPlayer.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end

local function flushLog()
    if #MoveLog.pending == 0 then return end
    local text = table.concat(MoveLog.pending, "\n") .. "\n"
    MoveLog.pending = {}
    if not writefile then return end
    if appendfile then
        pcall(appendfile, Config.MoveLogFile, text)
    else
        pcall(writefile, Config.MoveLogFile, table.concat(MoveLog.lines, "\n") .. "\n")
    end
end

local function logLine(text, urgent)
    if not Config.MoveLog then return end
    local line = string.format("[%s +%7.1fs] %s", os.date("%H:%M:%S"), os.clock() - MoveLog.t0, text)
    local l = MoveLog.lines
    l[#l + 1] = line
    if #l > 600 then table.remove(l, 1) end
    MoveLog.pending[#MoveLog.pending + 1] = line
    if urgent then flushLog() end
end

local function logMove(why, from, to)
    local now = os.clock()
    local d = (from and to) and (from - to).Magnitude or 0
    local dt = MoveLog.lastT and (now - MoveLog.lastT) or 0
    MoveLog.lastT, MoveLog.lastMoveT = now, now
    MoveLog.count = MoveLog.count + 1
    local c = LocalPlayer.Character
    local hum = c and c:FindFirstChildOfClass("Humanoid")
    local flag = ""
    if d > Config.MoveWarnDist then flag = flag .. " [FAR]" end
    if dt > 0 and d / dt > Config.MoveWarnSpeed then flag = flag .. " [FAST]" end
    logLine(string.format("MOVE %s | dist=%.0f since_last_move=%.2fs speed=%.0f st/s walkspeed=%s state=%s%s", why, d, dt,
        dt > 0 and d / dt or 0, hum and tostring(hum.WalkSpeed) or "?", hum and tostring(hum:GetState()) or "?", flag), flag ~= "")
end

-- teleport with logging
local function tpCF(cf, why)
    local hrp = hrpNow()
    if not hrp then return false end
    logMove(why, hrp.Position, cf.Position)
    hrp.CFrame = cf
    return true
end

if Config.MoveLog and writefile then pcall(writefile, Config.MoveLogFile, "") end
logLine(string.format("SESSION PlaceId=%s JobId=%s user=%s MoveMode=%s MaxTeleport=%s Radius=%s", tostring(game.PlaceId), tostring(game.JobId),
    LocalPlayer.Name, tostring(Config.MoveMode), tostring(Config.MaxTeleport), tostring(Config.Radius)), true)

-- jumps the script did not make (server rubber-band / game teleport) + game messages about movement
task.spawn(function()
    local lastPos, lastT
    while true do
        task.wait(0.25)
        local hrp = hrpNow()
        if hrp then
            local now = os.clock()
            if lastPos then
                local d = (hrp.Position - lastPos).Magnitude
                if d > 40 then
                    local ours = now - MoveLog.lastMoveT < 0.9
                    logLine(string.format("JUMP %.0f studs in %.2fs (%s)", d, now - lastT,
                        ours and "our own teleport" or "NOT ours: the game moved the character"), not ours)
                end
            end
            lastPos, lastT = hrp.Position, now
        end
    end
end)

task.spawn(function() while true do task.wait(3) flushLog() end end)

local WarnWords = { "unusual", "suspicious", "exploit", "cheat", "detect", "kicked", "movement", "teleport" }
local function watchLabel(d)
    if not (d:IsA("TextLabel") or d:IsA("TextButton")) then return end
    local function check()
        local t = string.lower(d.Text or "")
        if t == "" then return end
        for _, w in ipairs(WarnWords) do
            if string.find(t, w, 1, true) then
                logLine("!!! GAME MESSAGE: '" .. d.Text .. "' (" .. d:GetFullName() .. ")", true)
                return
            end
        end
    end
    check()
    d:GetPropertyChangedSignal("Text"):Connect(check)
end
task.spawn(function()
    local gui = LocalPlayer:WaitForChild("PlayerGui", 30)
    if gui then gui.DescendantAdded:Connect(watchLabel) end
end)
pcall(function()
    game:GetService("GuiService").ErrorMessageChanged:Connect(function()
        logLine("!!! ERROR MESSAGE: " .. tostring(game:GetService("GuiService"):GetErrorMessage()), true)
    end)
end)
LocalPlayer.CharacterRemoving:Connect(function() logLine("CHARACTER REMOVED (respawn / reset)", true) end)
LocalPlayer.CharacterAdded:Connect(function() logLine("CHARACTER ADDED", true) end)

local StatusLabel
local lastStatusLog
local function setStatus(t)
    print("[Levian Hub] " .. t)
    if t ~= lastStatusLog then lastStatusLog = t; logLine("STATUS " .. t) end
    if StatusLabel then pcall(function() StatusLabel.SetText(tr("status", t)) end) end
end

-- only one feature moves/acts at a time (they take turns)
local Busy = false
local function locked(fn)
    local t0 = os.clock()
    while Busy and os.clock() - t0 < 30 do task.wait(0.05) end
    Busy = true
    local ok, err = pcall(fn)
    Busy = false
    if not ok then warn("[Levian Hub] " .. tostring(err)) end
end

--------------------------- helpers ---------------------------
local function lower(s) return string.lower(tostring(s or "")) end
local function has(t, w) return string.find(t, w, 1, true) ~= nil end
local function norm(x) return (lower(x):gsub("%s", "")) end

local function promptText(p)
    return lower(p.ActionText) .. " " .. lower(p.ObjectText)
end

local function matchAny(text, list)
    for _, w in ipairs(list) do
        if string.find(text, lower(w), 1, true) then return true end
    end
    return false
end

local function getHRP()
    local c = LocalPlayer.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end

local function promptPosition(p)
    local par = p.Parent
    if not par then return nil end
    if par:IsA("BasePart") then return par.Position end
    if par:IsA("Attachment") then return par.WorldPosition end
    if par:IsA("Model") then return par:GetPivot().Position end
    local part = par:FindFirstChildWhichIsA("BasePart", true)
    return part and part.Position
end

-- Get close to a prompt. Returns true when the prompt can be pressed.
-- away = true: first step ~12 studs away, then come back (makes a hidden prompt button show up again)
-- ground check: the movement log showed the kick came right after a teleport to a spot with no floor
-- (the character was in "Freefall / FallingDown" state). We only teleport onto real ground.
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude

local function groundAt(v)
    local ignore = {}
    if LocalPlayer.Character then ignore[#ignore + 1] = LocalPlayer.Character end
    local npcs = workspace:FindFirstChild("ClientNPCs")
    if npcs then ignore[#ignore + 1] = npcs end
    groundParams.FilterDescendantsInstances = ignore
    local r = workspace:Raycast(v + Vector3.new(0, 3, 0), Vector3.new(0, -14, 0), groundParams)
    return r and r.Position
end

local blockParams = OverlapParams.new()
blockParams.FilterType = Enum.RaycastFilterType.Exclude
-- true when a solid part occupies the place where the character would stand (inside a wall / furniture)
local function blocked(v)
    local ignore = {}
    if LocalPlayer.Character then ignore[#ignore + 1] = LocalPlayer.Character end
    local npcs = workspace:FindFirstChild("ClientNPCs")
    if npcs then ignore[#ignore + 1] = npcs end
    blockParams.FilterDescendantsInstances = ignore
    for _, part in ipairs(workspace:GetPartBoundsInBox(CFrame.new(v), Vector3.new(2, 4, 1.5), blockParams)) do
        if part.CanCollide then return true end
    end
    return false
end

-- a standing spot d studs from pos (tries 4 directions), snapped onto the floor. nil = no floor around
local function groundSpot(pos, dir, d, lenient)
    local dists = d <= 4 and { d, d + 1.5, d + 3.5, 7.5 } or { d }
    local ang = { 0, math.pi, math.pi / 2, -math.pi / 2, math.pi / 4, -math.pi / 4, 3 * math.pi / 4, -3 * math.pi / 4 }
    for pass = 1, (lenient and 2 or 1) do
        for _, dd in ipairs(dists) do
            for _, a in ipairs(ang) do
                local c, sn = math.cos(a), math.sin(a)
                local dx, dz = dir.X * c - dir.Z * sn, dir.X * sn + dir.Z * c
                local p = Vector3.new(pos.X + dx * dd, pos.Y + 1, pos.Z + dz * dd)
                local g = groundAt(p)
                if g then
                    local v = Vector3.new(p.X, g.Y + 3, p.Z)
                    -- pass 2 (big objects like the garbage truck, whose prompt sits in its middle): collision ignored
                    if pass == 2 or not blocked(v) then return v end
                end
            end
        end
    end
    return nil
end

-- prompt hangs high / over nothing: stand on the floor level we are on, right below it, if that is within reach
local function belowSpot(pos, refY, reach)
    local ang = { 0, math.pi / 4, math.pi / 2, 3 * math.pi / 4, math.pi, -3 * math.pi / 4, -math.pi / 2, -math.pi / 4 }
    for _, r in ipairs({ 0, 2, 4, 6 }) do
        for _, a in ipairs(r == 0 and { 0 } or ang) do
            local p = Vector3.new(pos.X + math.cos(a) * r, refY, pos.Z + math.sin(a) * r)
            local g = groundAt(p)
            if g then
                local v = Vector3.new(p.X, g.Y + 3, p.Z)
                if (v - pos).Magnitude <= reach and not blocked(v) then return v end
            end
        end
    end
    return nil
end

local badPrompt = {} -- prompts we could not safely reach (instance -> os.clock() until)
local function fellDown()
    local c = LocalPlayer.Character
    local hum = c and c:FindFirstChildOfClass("Humanoid")
    if not hum then return false end
    local st = hum:GetState()
    return st == Enum.HumanoidStateType.Freefall or st == Enum.HumanoidStateType.FallingDown
        or st == Enum.HumanoidStateType.Ragdoll
end

local function teleportNear(p, maxDist, away, lenient)
    local hrp, pos = getHRP(), promptPosition(p)
    if not (hrp and pos) then return false end
    if badPrompt[p] and badPrompt[p] > os.clock() then return false end
    local reach = math.max(p.MaxActivationDistance - 1.5, 3)
    local dist = (hrp.Position - pos).Magnitude

    if Config.MoveMode == "Teleport" then
        if dist > (maxDist or Config.MaxTeleport) then
            warn("[Levian Hub] " .. tr("st_skip", dist, p:GetFullName()))
            return false
        end
        local dir = Vector3.new(hrp.Position.X - pos.X, 0, hrp.Position.Z - pos.Z)
        dir = dir.Magnitude > 0.5 and dir.Unit or Vector3.new(0, 0, 1)
        local back = hrp.CFrame -- known safe place to return to
        if away then
            local far = groundSpot(pos, dir, 14, lenient)
            if far then
                tpCF(CFrame.new(far), "step away from " .. p:GetFullName())
                task.wait(0.3)
                hrp = getHRP()
                if not hrp then return false end
                dist = (hrp.Position - pos).Magnitude
            end
        end
        if dist <= reach and not away then return true end
        local near = groundSpot(pos, dir, 3.5, lenient)
        if not near then
            -- nowhere to stand: most likely a trap prompt. Never press it (not even from far away) - skip for 10 minutes
            warn("[Levian Hub] no floor near " .. p:GetFullName() .. " - skipped (possible trap)")
            logLine("NO GROUND near " .. p:GetFullName() .. " - skipped 10 min (possible trap)", true)
            badPrompt[p] = os.clock() + 600
            return false
        end
        tpCF(CFrame.new(near), "near " .. p:GetFullName())
        -- wait until the character stands on something. Landing on a truck bed / dropping a few studs is fine;
        -- only a real fall (more than 10 studs below the target while still in the air) counts
        local fell = false
        local tl = os.clock()
        while os.clock() - tl < 1.2 do
            task.wait(0.1)
            local h = getHRP()
            local hm = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
            if not h then break end
            if h.Position.Y < near.Y - 10 then fell = true break end
            if hm and hm.FloorMaterial ~= Enum.Material.Air then break end
        end
        if fell then
            warn("[Levian Hub] fell after teleport near " .. p:GetFullName() .. " - going back")
            logLine("FELL after teleport near " .. p:GetFullName() .. " - going back (prompt skipped 60s)", true)
            badPrompt[p] = os.clock() + 60
            tpCF(back, "fell: back to safe place")
            return false
        end
        return true
    end

    -- Walk mode
    if dist <= reach then return true end
    if dist > Config.MaxWalk then
        warn("[Levian Hub] " .. tr("st_skip", dist, p:GetFullName()))
        return false
    end
    local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
    if not hum then return false end
    print("[Levian Hub] " .. tr("st_walk", p:GetFullName()))
    logMove("walk to " .. p:GetFullName(), hrp.Position, pos)
    local t0 = os.clock()
    repeat
        hum:MoveTo(pos)
        task.wait(0.2)
        hrp = getHRP()
        if not hrp then return false end
        dist = (hrp.Position - pos).Magnitude
        if hrp.Position.Y < pos.Y + 2 and os.clock() - t0 > 1.5 and hum.MoveDirection.Magnitude == 0 then
            hum.Jump = true
        end
    until dist <= reach or os.clock() - t0 > Config.WalkTimeout
    return dist <= reach
end

local function holdPrompt(p, secs)
    local ok = pcall(function() p:InputHoldBegin() end)
    if not ok and fireproximityprompt then
        pcall(fireproximityprompt, p, secs)
        task.wait(0.2)
        return
    end
    task.wait(secs)
    pcall(function() p:InputHoldEnd() end)
end

-- Click prompts (HoldDuration 0) are fired instantly; prompts that need a hold are held for their real duration.
local function trigger(p)
    pcall(function() p.RequiresLineOfSight = false end)
    local hd = p.HoldDuration
    if hd > 0.05 then
        holdPrompt(p, hd + 0.15)
    elseif fireproximityprompt then
        pcall(fireproximityprompt, p)
    else
        pcall(function() p:InputHoldBegin(); task.wait(0.05); p:InputHoldEnd() end)
    end
end

-- press a prompt with a plain CLICK (no hold); if it is still active afterwards
-- (stuck / button not visible), step away and click again
local function pressWithRetry(p, tries, maxDist)
    for i = 1, tries do
        if not (p.Parent and p.Enabled) then return true end
        if i > 1 then setStatus(tr("st_retry", i)) end
        if not teleportNear(p, maxDist, i > 1) then return false end
        task.wait(0.25)
        trigger(p)
        task.wait(0.7)
        if not (p.Parent and p.Enabled) then return true end
    end
    print("[Levian Hub] still active after retries: " .. p:GetFullName())
    badPrompt[p] = os.clock() + 120
    logLine("PROMPT SKIPPED 120s (stayed active after retries): " .. p:GetFullName())
    return false
end

local function isOwnPrompt(p)
    return LocalPlayer.Character and p:IsDescendantOf(LocalPlayer.Character)
end

--------------------------- ownership ---------------------------
local function valueIsPlayer(val, plr)
    if val == nil then return nil end
    if typeof(val) == "Instance" then return val == plr end
    local sv = lower(val)
    if sv == "" then return nil end
    return sv == lower(plr.Name) or sv == lower(plr.DisplayName) or sv == tostring(plr.UserId)
end

local OwnerKeys = { "owner", "ownerid", "player", "playername", "userid", "plot", "tycoonowner" }

local function ownedBy(inst, plr)
    local sawInfo = false
    local cur = inst
    while cur and cur ~= workspace and cur ~= game do
        if valueIsPlayer(cur.Name, plr) then return true end
        if cur:IsA("Model") or cur:IsA("Folder") then
            for _, k in ipairs(OwnerKeys) do
                for name, val in pairs(cur:GetAttributes()) do
                    if lower(name) == k then
                        local m = valueIsPlayer(val, plr)
                        if m ~= nil then sawInfo = true; if m then return true end end
                    end
                end
                for _, c in ipairs(cur:GetChildren()) do
                    if lower(c.Name) == k and c:IsA("ValueBase") then
                        local m = valueIsPlayer(c.Value, plr)
                        if m ~= nil then sawInfo = true; if m then return true end end
                    end
                end
            end
        end
        cur = cur.Parent
    end
    if sawInfo then return false end
    return nil
end

-- Restaurant = "Karenderya*" model in workspace; owner is read from ApplyPrompt.ObjectText ("Rinn's Karinderya")
local function isRestaurant(m)
    -- may be a Model or a Folder
    return not m:IsA("BasePart") and string.find(lower(m.Name), "^karenderya") ~= nil
end

local function pivotOf(m)
    if m:IsA("Model") then return m:GetPivot().Position end
    local part = m:FindFirstChildWhichIsA("BasePart", true)
    return part and part.Position or Vector3.new(0, 0, 0)
end

local function restaurantOfRaw(plr)
    if Config.RestaurantName and Config.RestaurantName ~= "" then
        local m = workspace:FindFirstChild(Config.RestaurantName)
        if m then return m end
    end
    local names = { lower(plr.Name), lower(plr.DisplayName) }
    for _, m in ipairs(workspace:GetChildren()) do
        if isRestaurant(m) then
            for _, d in ipairs(m:GetDescendants()) do
                if d:IsA("ProximityPrompt") and d.Name == "ApplyPrompt" then
                    local o = lower(d.ObjectText)
                    local owner = o:match("^(.-)'s%s+karinderya") or o:match("^(.-)\226\128\153s%s+karinderya")
                    if owner then
                        owner = owner:gsub("^%s+", ""):gsub("%s+$", "")
                        for _, n in ipairs(names) do
                            if n ~= "" and owner == n then return m end
                        end
                    end
                end
            end
        end
    end
    -- owner text did not match: use the restaurant the player is standing in
    local hrp = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
    if hrp then
        local best, bd
        for _, m in ipairs(workspace:GetChildren()) do
            if isRestaurant(m) then
                local inside = false
                if m:IsA("Model") then
                    local ok, cf, size = pcall(function() return m:GetBoundingBox() end)
                    if ok then
                        local rel = cf:PointToObjectSpace(hrp.Position)
                        inside = math.abs(rel.X) <= size.X / 2 + 8 and math.abs(rel.Z) <= size.Z / 2 + 8
                    end
                else
                    inside = (pivotOf(m) - hrp.Position).Magnitude <= 70 -- Folder: no bounding box, use distance
                end
                if inside then
                    local d = (pivotOf(m) - hrp.Position).Magnitude
                    if not bd or d < bd then best, bd = m, d end
                end
            end
        end
        if best then return best end
    end
    return nil
end

local function dumpRestaurants()
    local n = 0
    for _, m in ipairs(workspace:GetChildren()) do
        local l = lower(m.Name)
        if string.find(l, "karen", 1, true) or string.find(l, "karin", 1, true) then
            n = n + 1
            print(string.format("[Levian Hub] workspace child: %s (%s)", m.Name, m.ClassName))
        end
    end
    print("[Levian Hub] restaurants matched: " .. n)
    for _, m in ipairs(workspace:GetChildren()) do
        if isRestaurant(m) then
            for _, d in ipairs(m:GetDescendants()) do
                if d:IsA("ProximityPrompt") and d.Name == "ApplyPrompt" then
                    print(string.format("[Levian Hub] restaurant %s | ApplyPrompt Object='%s' Enabled=%s",
                        m.Name, d.ObjectText, tostring(d.Enabled)))
                end
            end
        end
    end
end

local rcache = { plr = nil, t = 0, val = nil }
local function restaurantOf(plr)
    if rcache.plr == plr and os.clock() - rcache.t < 3 then return rcache.val end
    rcache.plr, rcache.t, rcache.val = plr, os.clock(), restaurantOfRaw(plr)
    return rcache.val
end

local function restaurantContaining(inst)
    local cur = inst
    while cur and cur ~= workspace do
        if cur.Parent == workspace and isRestaurant(cur) then return cur end
        cur = cur.Parent
    end
    return nil
end

local restList = { t = 0, list = {} }
local function restaurants()
    if os.clock() - restList.t < 3 then return restList.list end
    local l = {}
    for _, m in ipairs(workspace:GetChildren()) do
        if isRestaurant(m) then table.insert(l, { m = m, pos = pivotOf(m) }) end
    end
    restList.t, restList.list = os.clock(), l
    return l
end

local function nearestRestaurant(pos)
    local best, bd
    for _, r in ipairs(restaurants()) do
        local d = (r.pos - pos).Magnitude
        if not bd or d < bd then best, bd = r.m, d end
    end
    return best, bd
end

---------------------------- return to the restaurant ----------------------------
local HomeCF -- a place inside our own restaurant
local GarbageCarry = false -- true while we still hold a garbage bag (never go home with it)

local function rememberHome()
    local hrp, mine = getHRP(), restaurantOf(Target)
    if hrp and mine then
        local near, d = nearestRestaurant(hrp.Position)
        if near == mine and d <= Config.Radius then HomeCF = hrp.CFrame end
    end
end

local function farFromHome()
    local hrp, mine = getHRP(), restaurantOf(Target)
    if not (hrp and mine) then return false end
    local near, d = nearestRestaurant(hrp.Position)
    return near ~= mine or d > Config.Radius
end

local function goHome(fallback)
    if GarbageCarry then return end
    local home = HomeCF or fallback
    local hrp = getHRP()
    if not (hrp and home) then return end
    if (hrp.Position - home.Position).Magnitude < 6 then return end
    setStatus(tr("st_g_back"))
    if Config.MoveMode == "Teleport" then
        local total = (home.Position - hrp.Position).Magnitude
        local hop = Config.ReturnHop or 0
        if hop > 0 and total > hop then
            local from = hrp.Position
            local steps = math.ceil(total / hop)
            for i = 1, steps - 1 do
                tpCF(CFrame.new(from:Lerp(home.Position, i / steps)), string.format("return hop %d/%d", i, steps))
                task.wait(Config.ReturnHopWait or 0.35)
            end
        end
        tpCF(home, "return to restaurant")
    else
        local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
        if hum then
            logMove("walk back to restaurant", hrp.Position, home.Position)
            hum:MoveTo(home.Position)
            local t0 = os.clock()
            while os.clock() - t0 < Config.WalkTimeout and getHRP() and (getHRP().Position - home.Position).Magnitude > 6 do task.wait(0.2) end
        end
    end
    task.wait(0.2)
end

local function belongsToTarget(p)
    local mine = restaurantOf(Target)
    if mine then
        -- Carolers are grouped per restaurant:  Workspace.Carolers.Carolers_<RestaurantName>
        local c = p
        while c and c ~= workspace do
            if string.sub(c.Name, 1, 9) == "Carolers_" then
                return c.Name == "Carolers_" .. mine.Name
            end
            c = c.Parent
        end
        local inRest = restaurantContaining(p)
        if inRest then return inRest == mine end
        -- outside every restaurant model (NPCs): belongs to the NEAREST restaurant
        local pos = promptPosition(p)
        if not pos then return false end
        local near, d = nearestRestaurant(pos)
        return near == mine and d <= Config.Radius
    end
    local r = ownedBy(p, Target)
    if r ~= nil then return r end
    local hrp = Target.Character and Target.Character:FindFirstChild("HumanoidRootPart")
    local pos = promptPosition(p)
    if hrp and pos then return (hrp.Position - pos).Magnitude <= Config.Radius end
    return false
end

--------------------------- prompt search (cached) ---------------------------
local scan = { root = nil, t = 0, list = {} }
local function scanPrompts()
    local root = restaurantOf(Target) or workspace
    if scan.root == root and os.clock() - scan.t < 1.5 then return scan.list end
    local list = {}
    for _, v in ipairs(root:GetDescendants()) do
        if v:IsA("ProximityPrompt") then list[#list + 1] = v end
    end
    scan.root, scan.t, scan.list = root, os.clock(), list
    return list
end

local wideScan = { t = 0, list = {} }
local function scanWide()
    if os.clock() - wideScan.t < 1.5 then return wideScan.list end
    local list = {}
    for _, v in ipairs(workspace:GetDescendants()) do
        if v:IsA("ProximityPrompt") then list[#list + 1] = v end
    end
    wideScan.t, wideScan.list = os.clock(), list
    return list
end

-- prompts of the selected player's restaurant. wide = true also searches outside the restaurant model
-- (NPCs) but still only keeps prompts that belong to the selected player.
local function findPrompts(filter, wide)
    local out = {}
    for _, v in ipairs(wide and scanWide() or scanPrompts()) do
        if v.Parent and v.Enabled and not isOwnPrompt(v) then
            local t = promptText(v)
            if not matchAny(t, Config.Exclude) and filter(t) and belongsToTarget(v) then
                table.insert(out, v)
            end
        end
    end
    return out
end

-- global prompts (garbage truck, trash): no owner filter
local function findWide(filter)
    local out = {}
    for _, v in ipairs(scanWide()) do
        if v.Parent and v.Enabled and not isOwnPrompt(v) then
            local t = promptText(v)
            if not matchAny(t, Config.Exclude) and filter(t) then table.insert(out, v) end
        end
    end
    return out
end

--------------------------- GUI helpers ---------------------------
local function playerGui() return LocalPlayer:FindFirstChild("PlayerGui") end

local function reallyVisible(o)
    local cur = o
    while cur and cur ~= game do
        if cur:IsA("GuiObject") and not cur.Visible then return false end
        if cur:IsA("ScreenGui") and not cur.Enabled then return false end
        cur = cur.Parent
    end
    return true
end

local function buttonText(b)
    local txt = b:IsA("TextButton") and lower(b.Text) or ""
    if txt == "" then
        for _, d in ipairs(b:GetDescendants()) do
            if d:IsA("TextLabel") then txt = txt .. " " .. lower(d.Text) end
        end
    end
    return txt
end

local function pressButton(b)
    pcall(function()
        if firesignal then
            firesignal(b.MouseButton1Click)
            firesignal(b.Activated)
        elseif getconnections then
            for _, c in ipairs(getconnections(b.MouseButton1Click)) do c:Fire() end
            for _, c in ipairs(getconnections(b.Activated)) do c:Fire() end
        end
    end)
end

-- press the TOPMOST visible ASSIGN button (empty tables always appear first)
local function clickAssignButton()
    local gui = playerGui()
    if not gui then return false end
    local best
    for _, b in ipairs(gui:GetDescendants()) do
        if (b:IsA("TextButton") or b:IsA("ImageButton")) and reallyVisible(b)
            and matchAny(buttonText(b), Config.Assign) then
            if not best or b.AbsolutePosition.Y < best.AbsolutePosition.Y then best = b end
        end
    end
    if best then pressButton(best) return true end
    return false
end

--------------------------- loops ---------------------------
local NoLock = { Garbage = true, Buy = true, BuyAll = true, Thief = true } -- these manage their own locking / do not move

-- while a garbage bag is in hand, only Garbage (and non-moving Buy) may run
local function carryBlocks(key)
    return GarbageCarry and key ~= "Garbage" and key ~= "Buy" and key ~= "BuyAll"
end

local LeaveKeys = { CleanUp = true, Garbage = true, Event = true, Gift = true, Thief = true }
local HomeKeys = { Take = true, Serve = true, Wash = true }

local function startLoop(key, body)
    Run[key] = Run[key] + 1
    local id = Run[key]
    task.spawn(function()
        while State[key] and Run[key] == id do
            if carryBlocks(key) then
                task.wait(0.3) -- we are carrying a garbage bag: nothing else may move us until it is thrown
            elseif NoLock[key] then
                rememberHome()
                local before = MoveLog.count
                local ok, err = pcall(body)
                if not ok then warn("[Levian Hub] " .. key .. ": " .. tostring(err)) end
                if LeaveKeys[key] and MoveLog.count ~= before and farFromHome() then locked(goHome) end
            else
                locked(function()
                    if HomeKeys[key] and farFromHome() then goHome() end -- too far from the restaurant: go back first
                    rememberHome()
                    local before = MoveLog.count
                    body()
                    if LeaveKeys[key] and MoveLog.count ~= before and farFromHome() then goHome() end
                end)
            end
            task.wait(Config.Delay)
        end
    end)
end

---------------------------- Take Order ----------------------------
-- Presses the topmost Assign when the Take Order UI is open. When it is closed
-- (e.g. you went to wash), opens it again so the customer list is refreshed.
local lastTake = 0
local function autoTakeOrder()
    if clickAssignButton() then return end
    if os.clock() - lastTake < Config.TakeRetry then return end
    local p = findPrompts(function(t) return matchAny(t, Config.TakeOrder) end)[1]
    if p and teleportNear(p) then
        lastTake = os.clock()
        task.wait(0.15)
        trigger(p)
        task.wait(0.5)
        clickAssignButton()
    end
end

---------------------------- Serve ----------------------------
-- food prompt : ActionText = food name, ObjectText = "Table1"
-- serve prompt: ObjectText = "Table1", ActionText = "Serve (food)"
local function tableOf(p)
    local o, t = lower(p.ObjectText), lower(p.ActionText)
    local tbl = o:match("table%s*(%d+)") or t:match("table%s*(%d+)")
    local seat = (o .. " " .. t):match("seat%s*(%d+)")
    return tbl, seat
end

local function isServePrompt(p)
    return matchAny(lower(p.ActionText) .. " " .. lower(p.ObjectText), Config.Serve)
end

local function isFoodName(name)
    local n = norm(name)
    if n == "" then return false end
    for _, f in ipairs(Config.Food) do
        local fn = norm(f)
        if string.find(n, fn, 1, true) then return true end
    end
    return false
end

-- real food prompts live in  <Restaurant>.Serve.<n>.Cooked_<Food>.<part>  (anti trap prompts)
local function isRealFood(p)
    local inServe, inCooked = false, false
    local cur = p.Parent
    while cur and cur ~= workspace do
        if cur.Name == "Serve" then inServe = true end
        if cur.Parent and cur.Parent.Name == "Serve" and Config.TrapSlots[cur.Name] then return false end
        if string.find(lower(cur.Name), "^cooked_") then inCooked = true end
        cur = cur.Parent
    end
    return inServe and inCooked
end

-- real Serve prompts live on the dining tables:  DiningPlot*.Table<N>....Serve<seat>
local function isRealServe(p)
    local cur = p.Parent
    while cur and cur ~= workspace do
        if string.find(lower(cur.Name), "^diningplot") then return true end
        cur = cur.Parent
    end
    return false
end

local function allPrompts(wide)
    return findPrompts(function() return true end, wide)
end

local function autoServe()
    local foods = {}
    for _, p in ipairs(allPrompts()) do
        if tableOf(p) and not isServePrompt(p) and isFoodName(p.ActionText) and isRealFood(p) then
            table.insert(foods, p)
        end
    end
    if #foods == 0 then
        setStatus(tr("st_serve_none"))
        return
    end

    for _, f in ipairs(foods) do
        if not State.Serve then return end
        local tbl, seat = tableOf(f)
        local foodName = norm(f.ActionText)

        setStatus(tr("st_serve_pick", f.ActionText, tostring(tbl)))
        if pressWithRetry(f, 2) then
            task.wait(0.6)
            -- Serve prompt of the same table (on the dining table, one per seat)
            local match, fallback
            for _, s in ipairs(allPrompts()) do
                if isServePrompt(s) and isRealServe(s) then
                    local t2, seat2 = tableOf(s)
                    if t2 == tbl and (not seat or not seat2 or seat == seat2) then
                        fallback = fallback or s
                        if string.find(norm(s.ActionText), foodName, 1, true) then
                            match = s
                            break
                        end
                    end
                end
            end
            local target = match or fallback
            if target then
                setStatus(tr("st_serve_go", tostring(tbl)))
                pressWithRetry(target, 3)
            else
                setStatus(tr("st_serve_nofind", tostring(tbl)))
            end
        else
            setStatus(tr("st_serve_far", f.ActionText))
        end
    end
end

---------------------------- Wash ----------------------------
-- one hold cycle per iteration (hold, release); next iteration repeats while the prompt is still there
local function autoWash()
    local p = findPrompts(function(t) return (t:gsub("%s+", "")) == "wash" end)[1]
    if p and teleportNear(p) then
        task.wait(0.15)
        setStatus(tr("st_wash", Config.WashHold))
        holdPrompt(p, Config.WashHold)
        task.wait(0.3)
    end
end

---------------------------- Clean Up ----------------------------
local function autoCleanUp()
    local list = findWide(function(t) return string.sub(t, 1, 8) == "clean up" end)
    if #list == 0 then
        setStatus(tr("st_c_none"))
        return
    end
    local hrp = getHRP()
    if hrp then
        table.sort(list, function(a, b)
            local pa, pb = promptPosition(a), promptPosition(b)
            if not pa then return false end
            if not pb then return true end
            return (pa - hrp.Position).Magnitude < (pb - hrp.Position).Magnitude
        end)
    end
    local p = list[1]
    if p and teleportNear(p, Config.CleanMaxTeleport) then
        setStatus(tr("st_c_do", p.ObjectText))
        task.wait(0.15)
        trigger(p)
        task.wait(0.4)
    end
end

---------------------------- Garbage ----------------------------
local function findBags()
    return findPrompts(function(t) return has(t, "pick up") and has(t, "garbage bag") end)
end

local function findThrow()
    return findWide(function(t) return has(t, "throw") and has(t, "garbage truck") end)[1]
end

-- keep pressing Throw until the prompt is gone
-- looks for the Throw prompt; rescans the map because it can appear a moment after Pick Up
local function findThrowFresh()
    wideScan.t = -1000
    return findThrow()
end

-- returns true when the bag is really thrown (the Throw prompt is gone), false when it could not be done
local function throwUntilGone(waitSeen)
    local truck
    local t0 = os.clock()
    repeat
        truck = findThrow() or findThrowFresh()
        if truck then break end
        task.wait(0.3)
    until os.clock() - t0 >= (waitSeen or 0)
    if not truck then return true end -- nothing to throw

    local gone = 0
    for i = 1, 40 do
        if not State.Garbage then return false end
        truck = findThrow()
        if not truck then
            gone = gone + 1
            if gone >= 3 then return true end
            task.wait(0.3)
            wideScan.t = -1000
        else
            gone = 0
            badPrompt[truck] = nil -- a failed spot earlier must never block the truck while we carry trash
            if teleportNear(truck, Config.TruckMaxTeleport, i > 3 and i % 3 == 0, true) then
                setStatus(tr("st_g_throw"))
                task.wait(0.15)
                trigger(truck)
                task.wait(0.5)
            else
                setStatus(tr("st_g_truck"))
                task.wait(0.8)
            end
        end
    end
    return false
end

-- pick up as soon as the Pick Up prompt appears, throw it into the truck, THEN go back to the restaurant
local garbageFails = 0
local function autoGarbage()
    locked(function()
        rememberHome()
        pcall(function()
            local h = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
            if h then h:UnequipTools() end
        end)
        local start = getHRP() and getHRP().CFrame
        local moved = false
        if GarbageCarry or findThrow() then -- something still in hand from before
            moved = true
            GarbageCarry = true
            if throwUntilGone(0) then
                GarbageCarry = false
                garbageFails = 0
            else
                garbageFails = garbageFails + 1
                if garbageFails >= 3 then
                    garbageFails = 0
                    GarbageCarry = false
                    logLine("GARBAGE: truck unreachable after 3 tries - going home", true)
                    goHome(start)
                end
                return
            end
        end
        local bags = findBags()
        if #bags == 0 then
            setStatus(tr("st_g_none"))
            if moved then goHome(start) end
            return
        end
        for _, b in ipairs(bags) do
            if not State.Garbage then break end
            if b.Parent and b.Enabled and teleportNear(b) then
                moved = true
                setStatus(tr("st_g_pick"))
                task.wait(0.1)
                trigger(b)
                task.wait(0.4)
                GarbageCarry = true
                if throwUntilGone(4) then
                    GarbageCarry = false
                    garbageFails = 0
                else
                    garbageFails = garbageFails + 1
                    if garbageFails >= 3 then
                        -- the truck cannot be reached: stop holding on, go back to the restaurant
                        garbageFails = 0
                        GarbageCarry = false
                        logLine("GARBAGE: truck unreachable after 3 tries - going home", true)
                        notify({ Title = tr("garbage"), Desc = tr("st_g_truck"), ShowTime = 5 })
                        goHome(start)
                    end
                    return -- still carrying: try again on the next tick
                end
            end
        end
        if moved then goHome(start) end
    end)
end

---------------------------- Santa Gift ----------------------------
local function autoGift()
    local p = findPrompts(function(t) return has(t, "open gift") and has(t, "santa gifts") end)[1]
    if not p then
        setStatus(tr("st_gift_none"))
        return
    end
    if teleportNear(p) then
        setStatus(tr("st_gift_do", p.ObjectText))
        task.wait(0.15)
        trigger(p)
        task.wait(0.5)
    end
end

---------------------------- Event ----------------------------
local stopSeen = {}

local function stopLabels(callback)
    local gui = playerGui()
    if not gui then return end
    for _, d in ipairs(gui:GetDescendants()) do
        if d:IsA("TextLabel") and d.Text ~= "" and matchAny(lower(d.Text), Config.EventStop) and reallyVisible(d) then
            callback(d)
        end
    end
end

local function snapshotStopText()
    stopSeen = {}
    stopLabels(function(l) stopSeen[l] = l.Text end)
end

local function stopNoticeShown()
    local hit = false
    stopLabels(function(l) if stopSeen[l] ~= l.Text then hit = true end end)
    return hit
end

local function stopEvent()
    State.Event = false
    Run.Event = Run.Event + 1
    Active.Event = false
    setStatus(tr("st_ev_stop"))
    if Toggles.Event and Toggles.Event.SetValue then pcall(Toggles.Event.SetValue, false) end
    notify({ Title = tr("ev_toggle"), Desc = tr("st_ev_stop"), ShowTime = 5 })
end

local function autoEvent()
    if stopNoticeShown() then stopEvent() return end
    -- only Carolers that belong to the selected player's restaurant (not other people's shops)
    local p = findPrompts(function(t) return has(t, "ang pao") end, true)[1]
    if not p then
        setStatus(tr("st_ev_none"))
        return
    end
    if teleportNear(p, Config.EventMaxTeleport) then
        setStatus(tr("st_ev_do", p.ActionText))
        print("[Levian Hub] event prompt: " .. p:GetFullName())
        task.wait(0.15)
        holdPrompt(p, math.max(p.HoldDuration, 0.5) + 0.2) -- Give Ang Pao has HoldDuration 0.5
        task.wait(0.7)
        if stopNoticeShown() then stopEvent() end
    end
end

---------------------------- Shop ----------------------------
-- Grocery UI: category tabs (Low / Meats / Frozen / Drinks / Others) on the left,
-- item cards with a name, price, "Buy!" and "Max" button.
local ShopSelected = {}
local PlayerDD, ShopDD
local itemTab = {}      -- item name -> category tab it was found in
local UseMax = false
local ShopAmount = 1
local Catalog, CatalogById = {}, {}
local function addCatalog(id, name)
    if CatalogById[id] then return false end
    local e = { id = id, name = name }
    CatalogById[id] = e
    table.insert(Catalog, e)
    return true
end
for _, it in ipairs(Config.ShopItems) do addCatalog(it[1], it[2]) end

local function letters(s) return (lower(s):gsub("[^%a]", "")) end

local function isPriceOrBuy(txt)
    local l = lower(txt)
    if matchAny(l, Config.BuyWords) then return true end
    if string.find(txt, "$", 1, true) or string.find(txt, "₱", 1, true) then return true end
    if not string.find(l, "%a") then return true end -- only digits / symbols (e.g. "57%")
    if letters(l) == "max" then return true end
    return false
end

local function itemNameFor(btn)
    local cur = btn.Parent
    for _ = 1, 4 do
        if not cur then break end
        for _, d in ipairs(cur:GetDescendants()) do
            if d:IsA("TextLabel") and not d:IsDescendantOf(btn) then
                local t = (d.Text or ""):gsub("^%s+", ""):gsub("%s+$", "")
                if #t >= 2 and not isPriceOrBuy(t) and reallyVisible(d) then return t end
            end
        end
        cur = cur.Parent
    end
    return btn.Name
end

-- visible Buy! / Max buttons: { name, btn, kind = "buy" | "max" }
local function shopEntries()
    local out = {}
    local gui = playerGui()
    if not gui then return out end
    for _, b in ipairs(gui:GetDescendants()) do
        if (b:IsA("TextButton") or b:IsA("ImageButton")) and reallyVisible(b) then
            local bt = buttonText(b)
            local kind
            if matchAny(bt, Config.BuyWords) then kind = "buy"
            elseif letters(bt) == "max" then kind = "max" end
            if kind then table.insert(out, { name = itemNameFor(b), btn = b, kind = kind }) end
        end
    end
    return out
end

local function pressTab(tab)
    local gui = playerGui()
    if not gui then return false end
    for _, b in ipairs(gui:GetDescendants()) do
        if (b:IsA("TextButton") or b:IsA("ImageButton")) and reallyVisible(b)
            and letters(buttonText(b)) == tab then
            pressButton(b)
            return true
        end
    end
    return false
end

local function refreshDropdown(dd, list)
    if not dd then return end
    local ok = pcall(function() dd.Refresh(list) end)
    if not ok then pcall(function() dd:Refresh(list) end) end
end

-- ===== Spy: records the buttons the user clicks =====
local Recorded = {}
local SpyOn, SpyConns, SpyAdded, SpyPrompt = false, {}, nil, nil
local lastClick = nil -- { t, name } of the last button clicked while spying

local function chainOf(btn)
    local c, cur, gui = {}, btn, playerGui()
    while cur and cur ~= gui do table.insert(c, 1, cur.Name); cur = cur.Parent end
    return c
end

local function resolveChain(chain)
    local cur = playerGui()
    for _, n in ipairs(chain) do cur = cur and cur:FindFirstChild(n) end
    return cur
end

local function recordedButton(e)
    if e.inst and e.inst.Parent then return e.inst end
    local r = resolveChain(e.chain)
    if r and (r:IsA("TextButton") or r:IsA("ImageButton")) then e.inst = r return r end
    return nil
end

local function allItemNames()
    local names, seen = {}, {}
    for _, e in ipairs(Catalog) do
        if not seen[e.name] then seen[e.name] = true; table.insert(names, e.name) end
    end
    for _, e in ipairs(Recorded) do
        if not e.prompt and not seen[e.name] then seen[e.name] = true; table.insert(names, e.name) end
    end
    return names
end

local function refreshShopItems()
    local names = allItemNames()
    refreshDropdown(ShopDD, names)
    notify({ Title = tr("shop"), Desc = tr("items_found", #names), ShowTime = 3 })
end

local function recordButton(b)
    for _, e in ipairs(Recorded) do
        if e.inst == b then return end
    end
    local name = itemNameFor(b)
    if name == b.Name then
        local txt = b:IsA("TextButton") and b.Text or ""
        name = b.Name .. (txt ~= "" and (" (" .. txt .. ")") or "")
    end
    local base, n = name, 1
    local exists = true
    while exists do
        exists = false
        for _, e in ipairs(Recorded) do
            if e.name == name then exists = true; n = n + 1; name = base .. " #" .. n; break end
        end
    end
    table.insert(Recorded, { name = name, inst = b, chain = chainOf(b) })
    print(string.format("[Levian Hub] SPY recorded: name='%s' class=%s path=%s", name, b.ClassName, b:GetFullName()))
    Library.CreateNoti({ Title = tr("shop"), Desc = tr("spy_rec", name), ShowTime = 2 })
    refreshDropdown(ShopDD, allItemNames())
end

-- ===== Remote spy: copies what the game sends to the server when you buy =====
local function argsToString(args)
    local t = {}
    for i = 1, args.n do
        local v = args[i]
        local tv = typeof(v)
        if tv == "Instance" then t[#t + 1] = v:GetFullName()
        elseif tv == "table" then t[#t + 1] = "{...}"
        else t[#t + 1] = tostring(v) end
    end
    return table.concat(t, ", ")
end

local function recordRemote(remote, method, args, callT)
    task.wait(0.2) -- let the click handler store lastClick first
    if not SpyOn or not lastClick then return end
    local dt = callT - lastClick.t
    if dt < -0.5 or dt > 1.2 then return end
    if string.sub(remote.Name, 1, 3) == "Get" then return end -- state queries, not purchases
    -- the shop's buy remote: learn the item id so it appears in the list
    if remote.Name == Config.BuyRemote[#Config.BuyRemote] and type(args[1]) == "string" then
        local item = lastClick.item or args[1]
        if addCatalog(args[1], item) then
            print(string.format("[Levian Hub] SPY new shop item: id='%s' name='%s'", args[1], item))
            Library.CreateNoti({ Title = tr("shop"), Desc = tr("spy_purchase", item), ShowTime = 3 })
            refreshDropdown(ShopDD, allItemNames())
        end
        return
    end
    local sig = remote:GetFullName() .. method .. argsToString(args)
    for _, e in ipairs(Recorded) do
        if e.sig == sig then return end
    end
    local base = lastClick.name .. " [remote]"
    local name, n = base, 1
    local exists = true
    while exists do
        exists = false
        for _, e in ipairs(Recorded) do
            if e.name == name then exists = true; n = n + 1; name = base .. " #" .. n; break end
        end
    end
    table.insert(Recorded, { name = name, remote = remote, method = method, args = args, sig = sig })
    print(string.format("[Levian Hub] SPY remote: %s:%s(%s)", remote:GetFullName(), method, argsToString(args)))
    Library.CreateNoti({ Title = tr("shop"), Desc = tr("spy_purchase", name), ShowTime = 3 })
    refreshDropdown(ShopDD, allItemNames())
end

local remoteHooked = false
local function installRemoteHook()
    if remoteHooked then return true end
    if not (hookmetamethod and getnamecallmethod) then return false end
    local old
    local fn = function(self, ...)
        local method = getnamecallmethod()
        if SpyOn and (method == "FireServer" or method == "InvokeServer") and typeof(self) == "Instance"
            and not (checkcaller and checkcaller()) then
            local args = table.pack(...)
            task.spawn(recordRemote, self, method, args, os.clock())
        end
        return old(self, ...)
    end
    if newcclosure then fn = newcclosure(fn) end
    old = hookmetamethod(game, "__namecall", fn)
    remoteHooked = true
    return true
end

local function replayRemote(e)
    task.spawn(function()
        pcall(function()
            if not (e.remote and e.remote.Parent) then return end
            if e.method == "InvokeServer" then
                e.remote:InvokeServer(table.unpack(e.args, 1, e.args.n))
            else
                e.remote:FireServer(table.unpack(e.args, 1, e.args.n))
            end
        end)
    end)
end

-- readable Lua text of a value (for copying)
local function ser(v, depth)
    depth = depth or 0
    local tv = typeof(v)
    if tv == "string" then return string.format("%q", v)
    elseif tv == "number" or tv == "boolean" or tv == "nil" then return tostring(v)
    elseif tv == "Instance" then return "game." .. v:GetFullName()
    elseif tv == "Vector3" or tv == "CFrame" or tv == "Color3" or tv == "EnumItem" then return tv .. " " .. tostring(v)
    elseif tv == "table" then
        if depth >= 3 then return "{...}" end
        local parts = {}
        for k, val in pairs(v) do
            parts[#parts + 1] = "[" .. ser(k, depth + 1) .. "] = " .. ser(val, depth + 1)
        end
        return "{ " .. table.concat(parts, ", ") .. " }"
    end
    return tostring(v)
end

local function recordedText()
    local lines = { "-- Levian Hub shop spy" }
    for i, e in ipairs(Recorded) do
        if e.prompt then
            lines[#lines + 1] = string.format("-- [%d] %s (prompt)\n-- %s\n-- %s", i, e.name, e.path, e.info)
        elseif e.remote then
            local a = {}
            for j = 1, e.args.n do a[#a + 1] = ser(e.args[j]) end
            lines[#lines + 1] = string.format("-- [%d] %s\ngame.%s:%s(%s)", i, e.name, e.remote:GetFullName(), e.method, table.concat(a, ", "))
        else
            lines[#lines + 1] = string.format("-- [%d] %s (button)\n-- %s", i, e.name, table.concat(e.chain or {}, " > "))
        end
    end
    return table.concat(lines, "\n")
end

local function guiBlocked(b)
    local cur = b
    while cur and cur ~= game do
        if cur:IsA("ScreenGui") and string.find(lower(cur.Name), "levian", 1, true) then return true end
        cur = cur.Parent
    end
    return false
end

local function hookButton(b)
    if SpyConns[b] or guiBlocked(b) then return end
    SpyConns[b] = b.Activated:Connect(function()
        if not SpyOn then return end
        local txt = b:IsA("TextButton") and b.Text or ""
        local item = itemNameFor(b)
        lastClick = { t = os.clock(), item = item, name = item .. (txt ~= "" and (" - " .. txt) or "") }
        pcall(recordButton, b)
    end)
end

local function startSpy()
    local gui = playerGui()
    if not gui then return end
    SpyOn = true
    if not installRemoteHook() then
        Library.CreateNoti({ Title = tr("shop"), Desc = tr("spy_nohook"), ShowTime = 5 })
    end
    for _, d in ipairs(gui:GetDescendants()) do
        if d:IsA("TextButton") or d:IsA("ImageButton") then hookButton(d) end
    end
    -- prompts (pick up food / serve / take order ...): a prompt trigger counts like a click
    pcall(function()
        SpyPrompt = game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt, plr)
            if not SpyOn or plr ~= LocalPlayer then return end
            local label = (prompt.ActionText .. " " .. prompt.ObjectText):gsub("^%s+", ""):gsub("%s+$", "")
            lastClick = { t = os.clock(), item = label, name = "Prompt: " .. label }
            print("[Levian Hub] SPY prompt: " .. prompt:GetFullName() .. " | " .. label)
            local path = prompt:GetFullName()
            for _, e in ipairs(Recorded) do
                if e.prompt and e.path == path then return end
            end
            table.insert(Recorded, {
                name = "Prompt: " .. label, prompt = true, path = path,
                info = string.format("Action='%s' Object='%s' HoldDuration=%s", prompt.ActionText, prompt.ObjectText, tostring(prompt.HoldDuration)),
            })
        end)
    end)
    SpyAdded = gui.DescendantAdded:Connect(function(d)
        if d:IsA("TextButton") or d:IsA("ImageButton") then hookButton(d) end
    end)
    Library.CreateNoti({ Title = tr("shop"), Desc = tr("spy_on"), ShowTime = 4 })
end

local function stopSpy()
    SpyOn = false
    if SpyAdded then SpyAdded:Disconnect() SpyAdded = nil end
    if SpyPrompt then SpyPrompt:Disconnect() SpyPrompt = nil end
    for b, c in pairs(SpyConns) do pcall(function() c:Disconnect() end); SpyConns[b] = nil end
    Library.CreateNoti({ Title = tr("shop"), Desc = tr("spy_off"), ShowTime = 2 })
end

-- buy the wanted kind of button on the page that is open right now
local function buyOnPage(onlySelected, flag)
    local count = 0
    local want = UseMax and "max" or "buy"
    for _, e in ipairs(shopEntries()) do
        if not State[flag] then return count end
        if e.kind == want and (not onlySelected or ShopSelected[e.name]) then
            count = count + 1
            setStatus(tr("buy_do", e.name))
            pressButton(e.btn)
            task.wait(Config.BuyDelay)
        end
    end
    return count
end

local buyRemote
local function getBuyRemote()
    if buyRemote and buyRemote.Parent then return buyRemote end
    local cur = game:GetService("ReplicatedStorage")
    for _, n in ipairs(Config.BuyRemote) do
        cur = cur and cur:FindFirstChild(n)
    end
    buyRemote = cur
    return buyRemote
end

local function stopBuy(key)
    State[key] = false
    Run[key] = Run[key] + 1
    Active[key] = false
    setStatus(tr("buy_nomoney"))
    if Toggles[key] and Toggles[key].SetValue then pcall(Toggles[key].SetValue, false) end
    notify({ Title = tr("shop"), Desc = tr("buy_nomoney"), ShowTime = 5 })
end

-- sends one purchase straight to the server. returns false when it must stop (no money / no remote)
local function buyItem(e, key)
    local r = getBuyRemote()
    if not r then
        setStatus(tr("buy_noremote"))
        return false
    end
    setStatus(tr("buy_do", e.name))
    local ok, res = pcall(function() return r:InvokeServer(e.id, ShopAmount, "Cash") end)
    print(string.format("[Levian Hub] buy %s x%d -> ok=%s result=%s", e.id, ShopAmount, tostring(ok), tostring(res)))
    task.wait(Config.BuyDelay)
    if stopNoticeShown() then
        stopBuy(key)
        return false
    end
    return true
end

local function autoBuy()
    local picked = 0
    for _, e in ipairs(Catalog) do
        if not State.Buy then return end
        if ShopSelected[e.name] then
            picked = picked + 1
            if not buyItem(e, "Buy") then return end
        end
    end
    -- other purchases copied with the spy (remote calls are replayed, buttons pressed)
    for _, e in ipairs(Recorded) do
        if not State.Buy then return end
        if ShopSelected[e.name] and not e.prompt then
            picked = picked + 1
            setStatus(tr("buy_do", e.name))
            if e.remote then
                replayRemote(e)
            else
                local b = recordedButton(e)
                if b then pressButton(b) end
            end
            task.wait(Config.BuyDelay)
        end
    end
    if picked == 0 then setStatus(tr("buy_sel_none")) end
end

local function autoBuyAll()
    for _, e in ipairs(Catalog) do
        if not State.BuyAll then return end
        if not buyItem(e, "BuyAll") then return end
    end
end

---------------------------- Furniture shop ----------------------------
local FurnList, FurnByLabel = {}, {}
local FurnTag = { Tables = "Table", Chairs = "Chair", Stoves = "Stove", Paints = "Paint", Materials = "Material", Tiles = "Tile" }
for _, it in ipairs(Config.FurnItems) do
    local e = { cat = it[1], sub = it[2], name = it[3], price = it[4] }
    e.label = string.format("%s: %s (%d)", FurnTag[e.sub] or e.sub, e.name, e.price)
    FurnList[#FurnList + 1] = e.label
    FurnByLabel[e.label] = e
end

local FurnSelected, FurnAmount, FurnBusy = {}, 1, false
local furnRemote
local function getFurnRemote()
    if furnRemote and furnRemote.Parent then return furnRemote end
    local cur = game:GetService("ReplicatedStorage")
    for _, n in ipairs(Config.FurnRemote) do cur = cur and cur:FindFirstChild(n) end
    furnRemote = cur
    return furnRemote
end

local function buyFurniture(e)
    local r = getFurnRemote()
    if not r then
        setStatus(tr("buy_noremote"))
        return false
    end
    setStatus(tr("buy_do", e.label))
    local ok, res = pcall(function() return r:InvokeServer(e.cat, e.sub, e.name, e.price) end)
    print(string.format("[Levian Hub] furniture %s/%s/%s -> ok=%s result=%s", e.cat, e.sub, e.name, tostring(ok), tostring(res)))
    task.wait(Config.BuyDelay)
    return not stopNoticeShown() -- stops when a "not enough money" notice appears
end

local function buyFurnList(list)
    if FurnBusy then return end
    if #list == 0 then
        notify({ Title = tr("furn"), Desc = tr("furn_none"), ShowTime = 3 })
        return
    end
    FurnBusy = true
    snapshotStopText()
    task.spawn(function()
        local stopped = false
        for _, e in ipairs(list) do
            for _ = 1, FurnAmount do
                if not buyFurniture(e) then stopped = true break end
            end
            if stopped then break end
        end
        FurnBusy = false
        notify({ Title = tr("furn"), Desc = stopped and tr("buy_nomoney") or tr("furn_done"), ShowTime = 4 })
    end)
end

local function furnBySub(sub)
    local l = {}
    for _, it in ipairs(Config.FurnItems) do
        if it[2] == sub then
            for _, e in pairs(FurnByLabel) do
                if e.sub == sub and e.name == it[3] then l[#l + 1] = e break end
            end
        end
    end
    return l
end

---------------------------- Stop Thief ----------------------------
-- Customers who run off get an angry emoji above their head; the game shows a notice
-- ("Customer stole items and ran off without paying."). We hit them with Pan / Spatula.
local thiefAlert = -1000
local billboardScan = { t = 0, list = {} }
local toolWarned = false

local function thiefNoticeNow()
    local gui = playerGui()
    if not gui then return false end
    local hit = false
    for _, d in ipairs(gui:GetDescendants()) do
        if d:IsA("TextLabel") and d.Text ~= "" and matchAny(lower(d.Text), Config.ThiefWords) and reallyVisible(d) then
            hit = true
            break
        end
    end
    return hit
end

local function scanBillboards()
    if os.clock() - billboardScan.t < 1.2 then return billboardScan.list end
    local list = {}
    for _, v in ipairs(workspace:GetDescendants()) do
        if v:IsA("BillboardGui") then list[#list + 1] = v end
    end
    billboardScan.t, billboardScan.list = os.clock(), list
    return list
end

local function guiPosition(b)
    local a = b.Adornee or b.Parent
    if a and a:IsA("BasePart") then return a.Position end
    if a and a:IsA("Attachment") then return a.WorldPosition end
    local part = a and a:FindFirstAncestorWhichIsA("BasePart")
    return part and part.Position or nil
end

-- fleeing customers are NPC models with the attribute IsRunaway = true (NPCPlotName = their restaurant)
local function isPlayerModel(m)
    return m and Players:GetPlayerFromCharacter(m) ~= nil
end

local function npcRoot(m)
    return m:FindFirstChild("HumanoidRootPart") or m:FindFirstChildWhichIsA("BasePart", true)
end

local function findAngry()
    local out = {}
    local npcs = workspace:FindFirstChild("ClientNPCs")
    for _, m in ipairs(npcs and npcs:GetChildren() or {}) do
        if m:IsA("Model") and m:GetAttribute("IsRunaway") == true and not isPlayerModel(m) then
            table.insert(out, { model = m })
        end
    end
    return out
end

local function stillAngry(a)
    return a.model.Parent ~= nil and a.model:GetAttribute("IsRunaway") == true
end

local function getThiefTool()
    local char = LocalPlayer.Character
    local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
    for _, holder in ipairs({ char, bp }) do
        if holder then
            for _, t in ipairs(holder:GetChildren()) do
                if t:IsA("Tool") then
                    for _, n in ipairs(Config.ThiefTools) do
                        if lower(t.Name) == lower(n) then return t end
                    end
                end
            end
        end
    end
    return nil
end

local function chaseThief(a)
    local tool = getThiefTool()
    if not tool then
        if not toolWarned then
            toolWarned = true
            notify({ Title = tr("thief"), Desc = tr("thief_notool"), ShowTime = 5 })
        end
        setStatus(tr("thief_notool"))
        return
    end
    local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
    if hum and tool.Parent ~= LocalPlayer.Character then pcall(function() hum:EquipTool(tool) end) task.wait(0.15) end
    setStatus(tr("thief_chase"))
    local t0 = os.clock()
    while State.Thief and os.clock() - t0 < Config.ThiefTimeout and stillAngry(a) do
        local hrp, root = getHRP(), npcRoot(a.model)
        if not (hrp and root) then break end
        if (hrp.Position - root.Position).Magnitude > 3.5 then
            -- stand right behind the running customer
            tpCF(CFrame.new(root.Position - root.CFrame.LookVector * 2.5 + Vector3.new(0, 0.5, 0), root.Position), "thief chase " .. a.model.Name)
        end
        pcall(function() tool:Activate() end)
        task.wait(0.12)
    end
    pcall(function() if hum then hum:UnequipTools() end end)
    setStatus(tr("thief_done"))
end

local function autoThief()
    local list = findAngry()
    if #list == 0 then return end
    local hrp = getHRP()
    if not hrp then return end
    local mine = restaurantOf(Target)
    local best, bd
    for _, a in ipairs(list) do
        local root = npcRoot(a.model)
        if root then
            local d = (root.Position - hrp.Position).Magnitude
            local plot = a.model:GetAttribute("NPCPlotName")
            local ok
            if mine and plot then ok = plot == mine.Name else ok = d <= Config.ThiefMax end
            if ok and d <= Config.ThiefMax and (not bd or d < bd) then best, bd = a, d end
        end
    end
    if best then locked(function() chaseThief(best) end) end
end

---------------------------- Server hop ----------------------------
local function fetchServers(order)
    local url = string.format("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=%s&limit=100", game.PlaceId, order)
    local ok, res = pcall(function() return game:HttpGet(url) end)
    if not ok then return nil end
    local ok2, data = pcall(function() return HttpService:JSONDecode(res) end)
    if not ok2 or type(data) ~= "table" then return nil end
    return data.data
end

local function joinServer(id)
    local ok, err = pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, id, LocalPlayer) end)
    if not ok then notify({ Title = tr("server"), Desc = tr("hop_fail", tostring(err)), ShowTime = 4 }) end
end

local function hopServer()
    local pick = {}
    for _, sv in ipairs(fetchServers("Desc") or {}) do
        if sv.id ~= game.JobId and sv.playing and sv.maxPlayers and sv.playing < sv.maxPlayers - 1 then
            table.insert(pick, sv)
        end
    end
    if #pick == 0 then
        notify({ Title = tr("hop"), Desc = tr("hop_none"), ShowTime = 3 })
        return
    end
    local sv = pick[math.random(1, #pick)]
    notify({ Title = tr("hop"), Desc = tr("hop_go", sv.playing, sv.maxPlayers), ShowTime = 3 })
    joinServer(sv.id)
end

local function fewestServer()
    local best
    for _, sv in ipairs(fetchServers("Asc") or {}) do
        if sv.id ~= game.JobId and sv.playing and sv.maxPlayers and sv.playing < sv.maxPlayers then
            if not best or sv.playing < best.playing then best = sv end
        end
    end
    if not best then
        notify({ Title = tr("fewest"), Desc = tr("fewest_none"), ShowTime = 3 })
        return
    end
    notify({ Title = tr("fewest"), Desc = tr("hop_go", best.playing, best.maxPlayers), ShowTime = 3 })
    joinServer(best.id)
end

---------------------------- feature switch ----------------------------
local didReport = { Take = true, Serve = true, Wash = true, CleanUp = true, Garbage = true, Event = true, Gift = true }

local function setFeature(key, bodyFn, on)
    if on and Active[key] then return end
    Active[key] = on
    State[key] = on
    if on then
        if key == "Take" then lastTake = 0 end
        if key == "Event" or key == "Buy" or key == "BuyAll" then snapshotStopText() end
        if didReport[key] then
            local r = restaurantOf(Target)
            if r then
                setStatus(tr("st_rest", r.Name))
            elseif key ~= "CleanUp" and key ~= "Garbage" then
                -- never guess: acting on another player's restaurant makes the character teleport far away
                dumpRestaurants()
                Active[key] = false
                State[key] = false
                setStatus(tr("st_rest_none"))
                notify({ Title = tr("main"), Desc = tr("st_rest_none"), ShowTime = 6 })
                if Toggles[key] and Toggles[key].SetValue then pcall(Toggles[key].SetValue, false) end
                if key == "Farm" then State.Farm = false end
                return
            end
        end
        startLoop(key, bodyFn)
    else
        Run[key] = Run[key] + 1
        if key == "Garbage" then GarbageCarry = false end
    end
end

------------------------------ UI ------------------------------
local Main = Library.CreateMain({ Title = "Levian Hub", Desc = "Restaurant" })

-- ===== About Us =====
local About = Main.CreatePage({ Title = tr("about") })
local AboutSec = About.CreateSection({ Title = "Levian Hub" })
AboutSec.CreateLabel({ Title = "Levian Hub" })
AboutSec.CreateButton({ Title = tr("copy_discord") }, function()
    if setclipboard then
        setclipboard(Config.DiscordLink)
        notify({ Title = tr("discord"), Desc = tr("discord_copied"), ShowTime = 3 })
    else
        notify({ Title = tr("discord"), Desc = Config.DiscordLink, ShowTime = 6 })
    end
end)
AboutSec.CreateButton({ Title = tr("hop") }, function() task.spawn(hopServer) end)
AboutSec.CreateButton({ Title = tr("fewest") }, function() task.spawn(fewestServer) end)

-- ===== Main =====
local MainPage = Main.CreatePage({ Title = tr("main") })
local PlayerSec = MainPage.CreateSection({ Title = tr("player") })

local function playerNames()
    local t = {}
    for _, p in ipairs(Players:GetPlayers()) do table.insert(t, p.Name) end
    return t
end

local function refreshPlayers()
    if not Players:FindFirstChild(Target.Name) then Target = LocalPlayer end
    refreshDropdown(PlayerDD, playerNames())
    if PlayerDD then pcall(function() PlayerDD.SetValue(Target.Name) end) end
end

PlayerDD = PlayerSec.CreateDropdown({
    Title = tr("select_player"),
    List = playerNames(),
    Default = LocalPlayer.Name,
}, function(v)
    if type(v) == "table" then v = v[1] end
    local plr = v and Players:FindFirstChild(tostring(v))
    Target = plr or LocalPlayer
    notify({ Title = tr("player"), Desc = tr("target", Target.Name), ShowTime = 2 })
end)

PlayerSec.CreateButton({ Title = tr("refresh_player") }, function()
    refreshPlayers()
    notify({ Title = tr("player"), Desc = tr("player_list"), ShowTime = 2 })
end)

Players.PlayerAdded:Connect(function() task.wait(0.5) refreshPlayers() end)
Players.PlayerRemoving:Connect(function() task.wait(0.5) refreshPlayers() end)

StatusLabel = PlayerSec.CreateLabel({ Title = tr("status", tr("idle")) })

local Sec = MainPage.CreateSection({ Title = tr("auto") })

local function addToggle(section, key, titleKey, descKey, fn)
    Toggles[key] = section.CreateToggle({ Title = tr(titleKey), Desc = tr(descKey), Default = false }, function(on)
        setFeature(key, fn, on)
    end)
end

Toggles.Farm = Sec.CreateToggle({ Title = tr("farm"), Desc = tr("farm_d"), Default = false }, function(on)
    if State.Farm == on then return end
    State.Farm = on
    for _, name in ipairs({ "Take", "Serve", "Wash" }) do
        local t = Toggles[name]
        if t and t.SetValue then pcall(t.SetValue, on) end
    end
    setFeature("Take", autoTakeOrder, on)
    setFeature("Serve", autoServe, on)
    setFeature("Wash", autoWash, on)
    if on and not (Active.Take or Active.Serve or Active.Wash) then
        State.Farm = false
        if Toggles.Farm and Toggles.Farm.SetValue then pcall(Toggles.Farm.SetValue, false) end
    end
end)

addToggle(Sec, "Take", "take", "take_d", autoTakeOrder)
addToggle(Sec, "Serve", "serve", "serve_d", autoServe)
addToggle(Sec, "Wash", "wash", "wash_d", autoWash)
addToggle(Sec, "CleanUp", "clean", "clean_d", autoCleanUp)
addToggle(Sec, "Garbage", "garbage", "garbage_d", autoGarbage)
addToggle(Sec, "Thief", "thief", "thief_d", autoThief)
Sec.CreateButton({ Title = "Thief Debug (copy)" }, function()
    local L = { "-- Levian Hub thief debug" }
    local function add(x) L[#L + 1] = x end
    for _, holder in ipairs({ LocalPlayer.Character, LocalPlayer:FindFirstChildOfClass("Backpack") }) do
        if holder then
            for _, t in ipairs(holder:GetChildren()) do
                if t:IsA("Tool") then add("-- tool: " .. t.Name .. " in " .. holder.Name) end
            end
        end
    end
    local hrp = getHRP()
    local n = 0
    for _, b in ipairs(workspace:GetDescendants()) do
        if b:IsA("BillboardGui") and b.Enabled and n < 40 then
            for _, d in ipairs(b:GetDescendants()) do
                local txt = (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Text or (d:IsA("ImageLabel") and d.Image) or nil
                if txt and txt ~= "" then
                    local pos = guiPosition(b)
                    n = n + 1
                    add(string.format("-- billboard %s | %s '%s' vis=%s dist=%s", b:GetFullName(), d.ClassName, tostring(txt), tostring(d.Visible),
                        (pos and hrp) and tostring(math.floor((pos - hrp.Position).Magnitude)) or "?"))
                    break
                end
            end
        end
    end
    local gui = playerGui()
    if gui then
        for _, d in ipairs(gui:GetDescendants()) do
            if d:IsA("TextLabel") and d.Text ~= "" and matchAny(lower(d.Text), Config.ThiefWords) then
                add("-- notice: " .. d:GetFullName() .. " | '" .. d.Text .. "' visible=" .. tostring(reallyVisible(d)))
            end
        end
    end
    -- every NPC: attributes, values, state, all labels / images (enabled or not)
    local npcs = workspace:FindFirstChild("ClientNPCs")
    if npcs then
        local c = 0
        for _, m in ipairs(npcs:GetChildren()) do
            c = c + 1
            if c > 25 then break end
            local hum = m:FindFirstChildOfClass("Humanoid")
            local root = m:FindFirstChild("HumanoidRootPart") or m:FindFirstChildWhichIsA("BasePart", true)
            local attrs = {}
            for k, v in pairs(m:GetAttributes()) do attrs[#attrs + 1] = k .. "=" .. tostring(v) end
            add(string.format("-- NPC %s dist=%s walkspeed=%s state=%s attrs=[%s]", m.Name,
                (root and hrp) and tostring(math.floor((root.Position - hrp.Position).Magnitude)) or "?",
                hum and tostring(hum.WalkSpeed) or "?", hum and tostring(hum:GetState()) or "?", table.concat(attrs, ", ")))
            for _, d in ipairs(m:GetDescendants()) do
                if d:IsA("BillboardGui") then
                    add("--     billboard " .. d.Name .. " enabled=" .. tostring(d.Enabled))
                elseif d:IsA("TextLabel") then
                    add("--     text '" .. d.Text .. "' vis=" .. tostring(d.Visible) .. " (" .. d.Name .. ")")
                elseif d:IsA("ImageLabel") then
                    add("--     image " .. d.Image .. " vis=" .. tostring(d.Visible) .. " (" .. d.Name .. ")")
                elseif d:IsA("ValueBase") then
                    add("--     value " .. d.Name .. "=" .. tostring(d.Value))
                end
            end
        end
    end
    -- humanoid models directly in workspace (a fleeing customer may be moved out of ClientNPCs)
    for _, m in ipairs(workspace:GetChildren()) do
        if m:IsA("Model") and m:FindFirstChildOfClass("Humanoid") and not isPlayerModel(m) then
            add("-- workspace humanoid model: " .. m.Name)
        end
    end
    for _, b in ipairs(workspace:GetDescendants()) do
        if b:IsA("BillboardGui") then
            for _, n in ipairs(Config.ThiefBillboards) do
                if lower(b.Name) == lower(n) then
                    local m = b:FindFirstAncestorOfClass("Model")
                    add(string.format("-- runaway marker: %s | enabled=%s model=%s isPlayer=%s isMe=%s", b:GetFullName(), tostring(b.Enabled),
                        m and m:GetFullName() or "nil", tostring(isPlayerModel(m)), tostring(m == LocalPlayer.Character)))
                end
            end
        end
    end
    add("-- notice active: " .. tostring(thiefNoticeNow()) .. " | angry found: " .. #findAngry())
    local text = table.concat(L, "\n")
    print(text)
    if setclipboard then setclipboard(text) end
    notify({ Title = "Thief Debug", Desc = "Copied", ShowTime = 3 })
end)

-- Tools (help adjusting prompt / UI names)
local Tools = MainPage.CreateSection({ Title = tr("tools") })
Tools.CreateButton({ Title = "Movement Log (copy)" }, function()
    flushLog()
    local text = table.concat(MoveLog.lines, "\n")
    if setclipboard then setclipboard(text) end
    notify({ Title = "Movement Log", Desc = writefile and ("File: workspace/" .. Config.MoveLogFile .. " (also copied)") or "writefile not supported (copied)", ShowTime = 6 })
end)
Tools.CreateButton({ Title = tr("scan") }, function()
    local n = 0
    for _, v in ipairs(workspace:GetDescendants()) do
        if v:IsA("ProximityPrompt") and not isOwnPrompt(v) then
            n = n + 1
            print(string.format("[Levian Hub] Action='%s' Object='%s' Enabled=%s Path=%s",
                v.ActionText, v.ObjectText, tostring(v.Enabled), v:GetFullName()))
        end
    end
    notify({ Title = "Scan", Desc = tr("scan_done", n), ShowTime = 4 })
end)
Tools.CreateButton({ Title = tr("scan_shop") }, function()
    local n = 0
    for _, e in ipairs(shopEntries()) do
        n = n + 1
        print(string.format("[Levian Hub] SHOP item='%s' button=%s", e.name, e.btn:GetFullName()))
    end
    notify({ Title = tr("shop"), Desc = tr("items_found", n), ShowTime = 3 })
end)

-- ===== Event =====
local EventPage = Main.CreatePage({ Title = tr("event") })
local EventSec = EventPage.CreateSection({ Title = tr("event") })
addToggle(EventSec, "Event", "ev_toggle", "ev_d", autoEvent)
addToggle(EventSec, "Gift", "gift", "gift_d", autoGift)

-- ===== Shop =====
local ShopPage = Main.CreatePage({ Title = tr("shop") })
local ShopSec = ShopPage.CreateSection({ Title = tr("shop_items") })

ShopDD = ShopSec.CreateDropdown({
    Title = tr("shop_pick"),
    List = allItemNames(),
    Multi = true,
    Search = true,
}, function(v)
    ShopSelected = {}
    if type(v) == "table" then
        for k, val in pairs(v) do
            if type(k) == "string" and val == true then ShopSelected[k] = true
            elseif type(val) == "string" then ShopSelected[val] = true end
        end
    elseif type(v) == "string" then
        ShopSelected[v] = true
    end
end)

ShopSec.CreateButton({ Title = tr("refresh_items") }, function() refreshShopItems() end)

ShopSec.CreateSlider({ Title = tr("amount"), Min = 1, Max = 100, Default = 1 }, function(v)
    ShopAmount = math.max(1, math.floor(tonumber(v) or 1))
end)

addToggle(ShopSec, "Buy", "autobuy", "autobuy_d", autoBuy)
addToggle(ShopSec, "BuyAll", "buyall", "buyall_d", autoBuyAll)

local SpySec = ShopPage.CreateSection({ Title = tr("spy_section") })
SpySec.CreateToggle({ Title = tr("spy"), Desc = tr("spy_d"), Default = false }, function(on)
    if on then startSpy() else stopSpy() end
end)

SpySec.CreateButton({ Title = tr("spy_copy") }, function()
    local text = recordedText()
    print(text)
    if setclipboard then
        setclipboard(text)
        Library.CreateNoti({ Title = tr("shop"), Desc = tr("spy_copied", #Recorded), ShowTime = 3 })
    else
        Library.CreateNoti({ Title = tr("shop"), Desc = tr("spy_copy_fail"), ShowTime = 4 })
    end
end)

SpySec.CreateButton({ Title = tr("spy_clear") }, function()
    Recorded = {}
    ShopSelected = {}
    refreshDropdown(ShopDD, allItemNames())
    Library.CreateNoti({ Title = tr("shop"), Desc = tr("spy_cleared"), ShowTime = 2 })
end)

-- ===== Furniture shop =====
local FurnPage = Main.CreatePage({ Title = tr("furn") })
local FurnSec = FurnPage.CreateSection({ Title = tr("furn") })

FurnSec.CreateDropdown({
    Title = tr("furn_pick"),
    List = FurnList,
    Multi = true,
    Search = true,
}, function(v)
    FurnSelected = {}
    if type(v) == "table" then
        for k, val in pairs(v) do
            if type(k) == "string" and val == true then FurnSelected[k] = true
            elseif type(val) == "string" then FurnSelected[val] = true end
        end
    elseif type(v) == "string" then
        FurnSelected[v] = true
    end
end)

FurnSec.CreateSlider({ Title = tr("furn_amount"), Min = 1, Max = 10, Default = 1 }, function(v)
    FurnAmount = math.max(1, math.floor(tonumber(v) or 1))
end)

FurnSec.CreateButton({ Title = tr("furn_buy") }, function()
    local l = {}
    for _, label in ipairs(FurnList) do
        if FurnSelected[label] then l[#l + 1] = FurnByLabel[label] end
    end
    buyFurnList(l)
end)
FurnSec.CreateButton({ Title = tr("furn_tables") }, function() buyFurnList(furnBySub("Tables")) end)
FurnSec.CreateButton({ Title = tr("furn_chairs") }, function() buyFurnList(furnBySub("Chairs")) end)

notify({ Title = "Levian Hub", Desc = tr("loaded"), ShowTime = 3 })
