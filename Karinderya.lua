--// Levian Hub - Karinderya
--// UI: LevianUI.lua

local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/PanX77/Levian/refs/heads/main/LevianUI.lua"))()

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local LocalPlayer = Players.LocalPlayer

--==================== CONFIG ====================
local Config = {
    DiscordLink = "https://discord.gg/Mc2YpMT2cF",
    Language = "en", -- "en" (default) or "id"

    -- prompt text (ActionText / ObjectText), case-insensitive
    TakeOrder = { "take order" },
    Assign    = { "assign" },
    Serve     = { "serve" },
    Wash      = { "wash" }, -- only prompts whose action is exactly "Wash"

    -- ONLY these foods are picked up (ActionText must CONTAIN one of these words).
    -- "Silog" matches HungSilog / HotSilog / BangSilog, "Tocilog" is spelled differently (no "silog" inside), "Lugaw" matches LugawPlain / LugawGoto, ...
    -- Food slot Serve.<n> belongs to Table<n>. Tables 13-23 stand inside the extensions (seen in the logs). While that
    -- extension is still LOCKED, the food shown at its slot is bait: pressing it gets you kicked for "unusual movement".
    -- Once the extension is open the slot is real food. The script checks this live (Sched.trapSlots).
    SlotExtension = { ["13"] = 2, ["14"] = 2, ["15"] = 2, ["16"] = 1, ["17"] = 1, ["18"] = 4, ["19"] = 4,
        ["20"] = 5, ["21"] = 5, ["22"] = 5, ["23"] = 5 },
    TrapSlots = {},        -- extra food slots that are ALWAYS treated as bait, e.g. { ["13"] = true }
    AntiAFK = true,        -- stops the idle kick (20 min)
    AnyCooked = true,      -- true = every prompt under Serve.<n>.Cooked_* counts as food (names no longer matter)
    Food = { "Lugaw", "Silog", "Tocilog", "Lutong", "Pasta", "Prito", "Gulay", "Seafood" },

    -- Prompts containing these words are always ignored (buy prompts). CrispyPata is a real food: it is no longer listed.
    Exclude = { "buy", "purchase" },

    -- "Teleport" (instant) or "Walk"
    MoveMode = "Teleport",
    MaxTeleport = 120,       -- farther prompts are skipped (anti "unusual movement")
    MaxWalk = 80,
    WalkTimeout = 6,
    Radius = 80,
    RestaurantName = "",     -- optional manual override, e.g. "Karenderya" (leave empty = auto detect)             -- prompts outside the restaurant model must be this close to it

    TakeRetry = 4,           -- re-open Take Order if no Assign button is visible (seconds)

    WashHold = 3,            -- Auto Wash: hold seconds, then release and repeat
    AimCamera = true,        -- turn the camera toward a prompt while it is pressed (a prompt that is not in view is often ignored)
    AimWait = 0.15,          -- seconds to let the game notice the new camera direction before pressing
    AimCos = 0.985,          -- already looking at the prompt within ~10 degrees: no camera move, no wait

    -- Work order when the restaurant is busy (lower number goes first). Drink and Wash step aside while a
    -- customer order or food is waiting, but never longer than Starve seconds (then they take one turn anyway).
    Priority = { Thief = 0, Take = 1, Cook = 1.5, Serve = 2, Garbage = 2.5, Wash = 3, Drink = 4 },
    Starve = { Drink = 15, Wash = 6 },
    WashBurst = 9,           -- when Wash gets its turn it keeps washing for up to this many seconds (while dishes remain)
    DrinkInterval = 8,       -- minimum seconds between two chiller visits (requests pile up, one visit gives them all)
    DrinkNoStockWait = 45,   -- the drink that was asked for is out of stock: do not reopen the chiller for this long
    CookExtension = 3,       -- Auto Cook BBQ works only when this extension is open (the Grill is inside Extension3)
    CookMaxPress = 4,        -- presses per visit (the grill has 4 slots)
    CookPressWait = 1.5,     -- seconds to wait for a new CookingSlot after a press before counting it as failed
    CookRetry = 4,           -- seconds before the grill is tried again after a failed press
    ServeStack = 3,          -- foods picked up before delivering (set to how many your character can carry)
    HeldTimeout = 25,        -- food in hand that nobody takes for this many seconds counts as "nobody wants it"
    DropFood = true,         -- nobody wants the food in hand (customer left): reset the character to get rid of it, otherwise Wash stays blocked

    TruckMaxTeleport = 250,
    CleanMaxTeleport = 250,
    CleanBatch = 6,          -- trash items cleaned in ONE visit; the trip back to the restaurant happens once, after the last one
    CleanBatchTime = 15,     -- ...or after this many seconds, so Take / Serve get their turn
    CleanReturn = true,      -- false = stay where the last trash was (no teleport back at all)
    EventMaxTeleport = 250,
    -- Reach Whole Map (Settings): Clean Up / Garbage truck / Event / Gift no longer skip spots that are "too far".
    -- They scan the map when switched on (Area.scan) and go to every spot up to ReachCap studs away. Trips longer
    -- than FarHopFrom are split into hops of FarHop studs (flying height, FarHopWait seconds apart) instead of one huge jump.
    ReachAll = true,
    ReachCap = 3000,
    FarHopFrom = 260,
    FarHop = 180,
    FarHopWait = 0.3,
    -- Auto Collect Ang Pao: pickups lying around the whole map (prompt / click / touch)
    AngpaoWords = { "angpao", "ang pao", "ang_pao", "angpow", "ampao", "red envelope", "redenvelope", "envelope" },
    AngpaoMaxTeleport = 2000,
    -- Auto Hop on Staff: hops to another server when a member of the group with one of these roles is in the server
    StaffGroup = 985559810,                              -- SILOG (roblox.com/share/g/985559810)
    StaffRoles = { "mod", "dev", "streamer", "admin" },  -- part of the role name, any case ("mod" matches "mods"). Group roles: Streamer 67, mods 70, Dev 99, Admin 254
    StaffUsers = {},                                     -- extra usernames, example: { "SomeName", "Other" }
    StaffMinRank = nil,                                  -- optional: also hop for any member whose rank number is >= this
    -- Settings page: Auto Execute queues this loader for the next teleport / server hop
    AutoExecLoader = "https://raw.githubusercontent.com/PanX77/Levian/refs/heads/main/loader.lua",
    -- saved settings: <executor workspace>/Levian Hub/Karinderya.json
    SaveFolder = "Levian Hub",
    SaveFile = "Karinderya.json",
    RestoreWait = 45,                                    -- seconds to wait for your restaurant before saved toggles are switched back on
    AngpaoFolder = "AngpaoLocal", -- Workspace.AngpaoLocal.Angpao<N> (client side pickups with a BillboardGui, spread over the map)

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

    -- Furniture shop = GUI.Frames.Stock. Items have limited STOCK (restock about every 2 minutes), so the script
    -- presses the game's own Cash button of every item that still has stock.
    -- { tab frame (SideButtons.Furnitures.Scrolling.<tab>), item frame name (Stock.Scrolling.<name>), price }
    FurnBuyAllTiles = false,  -- Buy All skips the 500000 tiles unless this is true (Tile0 = "Remove" is never bought)
    FurnItems = {
        { "Tables", "WoodPlank", 124 },
        { "Tables", "Wooden", 362 },
        { "Tables", "RedWoodTable", 418 },
        { "Tables", "MonoblockTable", 731 },
        { "Tables", "ElegantWoodTable", 2859 },
        { "Tables", "ParsonsTable", 4983 },
        { "Tables", "SlatBackTable", 6797 },
        { "Tables", "ButterflyTablePink", 416541 },
        { "Chairs", "WoodPlank", 130 },
        { "Chairs", "Wooden", 365 },
        { "Chairs", "RedWoodChair", 415 },
        { "Chairs", "MonoblockChair", 735 },
        { "Chairs", "ElegantWoodChair", 2855 },
        { "Chairs", "ParsonsChair", 4985 },
        { "Stove", "BasicStove", 326 },
        { "Stove", "StandardStove", 2198 },
        { "Stove", "DeluxeStove", 5526 },
        { "Stove", "CoilStove", 15636 },
        { "Stove", "GasRange", 138456 },
        { "Paint", "Maroon", 250 },
        { "Paint", "LimeGreen", 250 },
        { "Paint", "DeepOrange", 250 },
        { "Paint", "CarnationPink", 250 },
        { "Paint", "Gray", 250 },
        { "Paint", "PastelViolet", 250 },
        { "Paint", "PastelLightBlue", 250 },
        { "Paint", "PastelBlueGreen", 250 },
        { "Paint", "PastelOrange", 250 },
        { "Paint", "Black", 250 },
        { "Paint", "Green", 250 },
        { "Paint", "Purple", 250 },
        { "Paint", "Pink", 250 },
        { "Paint", "Yellow", 250 },
        { "Paint", "Blue", 250 },
        { "Paint", "Red", 250 },
        { "Paint", "Brown", 250 },
        { "Paint", "PastelBrown", 250 },
        { "Paint", "NeonOrange", 250 },
        { "Materials", "Concrete", 1000 },
        { "Materials", "Cement", 1000 },
        { "Materials", "Wood", 1500 },
        { "Materials", "Brick", 3000 },
        { "Materials", "Ceramic", 5000 },
        { "Materials", "Pebble", 5000 },
        { "Materials", "Cobblestone", 5000 },
        { "Materials", "Grass", 5000 },
        { "Tiles", "Tile1", 500000 },
        { "Tiles", "Tile2", 500000 },
        { "Tiles", "Tile5", 500000 },
        { "Tiles", "Tile6", 500000 },
        { "Tiles", "Tile7", 500000 },
        { "Tiles", "Tile8", 500000 },
        { "Tiles", "Tile11", 500000 },
        { "Tiles", "Tile12", 500000 },
        { "Tiles", "Tile14", 500000 },
        { "Tiles", "Tile16", 500000 },
        { "Tiles", "Tile17", 500000 },
        { "Tiles", "Tile18", 500000 },
        { "Tiles", "Tile19", 500000 },
        { "Tiles", "Tile20", 500000 },
        { "Tiles", "Tile23", 500000 },
        { "Tiles", "Tile25", 500000 },
        { "Tiles", "Tile26", 500000 },
        { "Tiles", "Tile27", 500000 },
        { "Tiles", "Tile28", 500000 },
        { "Tiles", "Tile31", 500000 },
        { "Tiles", "Tile32", 500000 },
        { "Tiles", "Tile33", 500000 },
        { "Tiles", "Tile34", 500000 },
        { "Tiles", "Tile35", 500000 },
        { "Tiles", "Tile36", 500000 },
        { "Tiles", "Tile38", 500000 },
        { "Tiles", "Tile40", 500000 },
        { "Tiles", "Tile42", 500000 },
    },

    -- Auto Stop Thief: hit customers who run off without paying
    ThiefTools = { "Pan" },       -- tool names in your inventory
    ThiefWords = { "stole", "ran off", "without paying" }, -- on-screen notice
    ThiefBillboards = { "runaway" },         -- BillboardGui name above a fleeing customer (seen with the debug button)
    ThiefMax = 250,                          -- max distance (studs) to the angry customer
    ThiefTimeout = 15,                       -- seconds to chase one customer

    -- return to the restaurant after leaving it (Garbage, Clean Up, Carolers, Gift, Thief) and before Take/Serve/Wash
    ReturnHop = 0,        -- 0 = one teleport; e.g. 60 = go back in hops of 60 studs
    ReturnHopWait = 0.35, -- seconds between hops
    -- movement log (saved in the executor's workspace folder) to find what triggers "unusual movement"
    MoveLog = false,       -- true = write LevianHub_MovementLog.txt (debug only)
    MoveLogFile = "LevianHub_MovementLog.txt",
    MoveWarnDist = 100,   -- mark a single move above this many studs as [FAR]
    MoveWarnSpeed = 150,  -- mark moves faster than this (studs/second) as [FAST]

    Console = false,       -- true = print status / warnings to the F9 console
    Notifications = false, -- true = show popups again (Shop Spy popups are always shown)

    Delay = 0.8,             -- pause between loop iterations (seconds)
}
--================================================

--------------------------- language ---------------------------
local Strings = {
    en = {
        about = "About Us", main = "Main", event = "Event", event_group = "Christmas Event", shop = "Shop",
        copy_discord = "Copy Discord", discord = "Discord", discord_copied = "Discord link copied",
        hop = "Hop Server", fewest = "Fewest Server", server = "Server",
        hop_none = "No other server found", fewest_none = "No quiet server found",
        hop_go = "Joining (%d/%d)", hop_fail = "Teleport failed: %s",
        player = "Player", select_player = "Select Player", refresh_player = "Refresh Player",
        target = "Target: %s", player_list = "Player list updated", status = "Status: %s", idle = "idle",
        auto = "Auto",
        farm = "Auto Farm", farm_d = "Runs Take Order + Serve + Wash",
        take = "Auto Take Order", take_d = "Opens Take Order and presses the top Assign",
        serve = "Auto Serve", serve_d = "Picks up food, goes to the customer, presses Serve",
        wash = "Auto Wash", wash_d = "Only Wash prompts (hold 3s, release, repeat)",
        clean = "Auto Clean Up", clean_d = "Only Clean Up prompts (any trash)",
        garbage = "Auto Garbage", garbage_d = "Picks up trash instantly, presses Throw until it disappears",
        ev_toggle = "Auto Carolers", ev_d = "Give 100 Ang Pao",
        gift = "Auto Open Santa Gift", gift_d = "Only Open Gift (Santa Gifts) prompts",
        st_serve_carry = "Carrying %d foods, delivering", st_wash_held = "Still carrying %d food(s): serving before washing", st_food_drop = "Nobody wants %s (%s): resetting the character", settings = "Settings", autoexec = "Auto Execute", autoexec_d = "Runs Levian Hub again after a server hop / teleport", autoexec_on = "Auto Execute is on", autoexec_no = "This executor has no queue_on_teleport", aimcam = "Aim Camera", aimcam_d = "Turns the camera toward the prompt before pressing it (a prompt outside the view is often ignored)", automin = "Auto Minimize", automin_d = "Hides the window when the script starts (open it with the floating button)", save_info = "Settings are saved in: %s", save_none = "This executor cannot write files, settings will not be saved", restored = "Restored %d saved toggles", cook = "Auto Cook BBQ", cook_d = "Cooks at the Grill (Extension 3) whenever an Ihaw customer is waiting. Does nothing while Extension 3 is not open", st_cook_locked = "Cook BBQ: Extension %d is not open yet (%s)", st_cook_wait = "Cook BBQ: waiting for the grill (%s)", st_cook = "Cook: %s", st_cook_none = "Cook: nobody is waiting at the grill", st_cook_full = "Cook: all grill slots are busy", st_cook_fail = "Cook: the grill did not react, trying again later", reach = "Reach whole map", reach_d = "Clean Up, Garbage truck, Event and Gift also go to spots far away (scanned when you switch them on). Long trips are split into hops. Off = the old distance limits", st_area = "Area scan (%s): %d spot(s), nearest %d, farthest %d studs", st_area_none = "Area scan (%s): nothing found", st_area_cap = "%d spot(s) are farther than %d studs and stay out of reach", st_area_stream = "Streaming is ON: spots far from you are not loaded until you get close",
        staff = "Auto Hop on Staff", staff_d = "Hops to another server when a Mod / Dev / Streamer of the group joins", staff_roles = "Copy Group Roles", st_staff_hop = "Staff %s (%s) is here: hopping", st_staff_roles = "Group roles copied (%d)", st_staff_fail = "Could not read the group roles",
        drink = "Auto Drink", drink_d = "Gets Softdrink and gives the drinks the customers asked for", st_drink_none = "Drink: nobody wants a drink", st_drink_get = "Drink: getting Softdrink", st_drink_give = "Drink: give %s",
        angpao = "Auto Collect Ang Pao", angpao_d = "Teleports to the Ang Pao lying around the map and collects it", st_ang_none = "Ang Pao: nothing to collect", st_ang_do = "Ang Pao: %s",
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
        thief = "Auto Stop Thief", thief_d = "Hits customers who run off without paying (Pan)",
        thief_notool = "No Pan in your inventory", thief_chase = "Thief: hitting the customer", thief_done = "Thief: done",
        furn = "Furniture", furn_pick = "Furniture to buy", furn_amount = "Amount per item", furn_buy = "Buy Selected", furn_tables = "Buy All Tables", furn_chairs = "Buy All Chairs",
        furn_done = "Furniture purchase finished", furn_none = "Furniture: select items first", furn_sec = "Shop Furniture", furn_ab = "Auto Buy", furn_ab_d = "Buys only the selected furniture", furn_all = "Buy All", furn_all_d = "Buys every furniture item that has stock (tiles skipped)", st_g_back = "Returning to the restaurant",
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
        about = "Tentang Kami", main = "Utama", event = "Event", event_group = "Christmas Event", shop = "Toko",
        copy_discord = "Salin Discord", discord = "Discord", discord_copied = "Link Discord disalin",
        hop = "Pindah Server", fewest = "Server Tersepi", server = "Server",
        hop_none = "Server lain tidak ditemukan", fewest_none = "Server sepi tidak ditemukan",
        hop_go = "Pindah (%d/%d)", hop_fail = "Gagal pindah: %s",
        player = "Pemain", select_player = "Pilih Pemain", refresh_player = "Refresh Pemain",
        target = "Target: %s", player_list = "Daftar pemain diperbarui", status = "Status: %s", idle = "diam",
        auto = "Otomatis",
        farm = "Auto Farm", farm_d = "Menjalankan Take Order + Serve + Wash",
        take = "Auto Take Order", take_d = "Membuka Take Order dan menekan Assign paling atas",
        serve = "Auto Serve", serve_d = "Ambil makanan, ke pelanggan, tekan Serve",
        wash = "Auto Wash", wash_d = "Hanya prompt Wash (tahan 3 dtk, lepas, ulangi)",
        clean = "Auto Clean Up", clean_d = "Hanya prompt Clean Up (sampah apa pun)",
        garbage = "Auto Garbage", garbage_d = "Ambil sampah langsung, tekan Throw sampai hilang",
        ev_toggle = "Auto Carolers", ev_d = "Give 100 Ang Pao",
        gift = "Auto Buka Santa Gift", gift_d = "Hanya prompt Open Gift (Santa Gifts)",
        st_serve_carry = "Membawa %d makanan, mengantar", st_wash_held = "Masih membawa %d makanan: antar dulu sebelum mencuci", st_food_drop = "Tidak ada yang mau %s (%s): karakter di-reset", settings = "Pengaturan", autoexec = "Auto Execute", autoexec_d = "Jalankan Levian Hub lagi setelah pindah server / teleport", autoexec_on = "Auto Execute aktif", autoexec_no = "Executor ini tidak punya queue_on_teleport", aimcam = "Arahkan Kamera", aimcam_d = "Putar kamera ke prompt sebelum menekan (prompt di luar pandangan sering diabaikan)", automin = "Auto Minimize", automin_d = "Sembunyikan jendela saat script mulai (buka lewat tombol melayang)", save_info = "Pengaturan disimpan di: %s", save_none = "Executor ini tidak bisa menulis file, pengaturan tidak tersimpan", restored = "%d toggle tersimpan dipulihkan", cook = "Auto Cook BBQ", cook_d = "Masak di Grill (Extension 3) saat ada pelanggan Ihaw yang menunggu. Tidak melakukan apa pun selama Extension 3 belum terbuka", st_cook_locked = "Cook BBQ: Extension %d belum terbuka (%s)", st_cook_wait = "Cook BBQ: menunggu grill (%s)", st_cook = "Masak: %s", st_cook_none = "Masak: tidak ada yang menunggu di grill", st_cook_full = "Masak: semua slot grill sedang dipakai", st_cook_fail = "Masak: grill tidak bereaksi, dicoba lagi nanti", reach = "Jangkau seluruh peta", reach_d = "Clean Up, truk sampah, Event, dan Gift juga mendatangi spot yang jauh (dipindai saat dinyalakan). Perjalanan jauh dipecah jadi beberapa lompatan. Mati = batas jarak lama", st_area = "Scan area (%s): %d spot, terdekat %d, terjauh %d stud", st_area_none = "Scan area (%s): tidak ada yang ditemukan", st_area_cap = "%d spot lebih jauh dari %d stud dan tidak dijangkau", st_area_stream = "Streaming AKTIF: spot yang jauh baru termuat setelah kamu mendekat",
        staff = "Auto Hop Staff", staff_d = "Pindah server jika Mod / Dev / Streamer grup masuk server", staff_roles = "Salin Role Grup", st_staff_hop = "Staff %s (%s) ada di server: pindah", st_staff_roles = "Role grup disalin (%d)", st_staff_fail = "Gagal membaca role grup",
        drink = "Auto Drink", drink_d = "Ambil Softdrink dan beri minuman yang diminta pelanggan", st_drink_none = "Drink: tidak ada yang minta minuman", st_drink_get = "Drink: mengambil Softdrink", st_drink_give = "Drink: beri %s",
        angpao = "Auto Collect Ang Pao", angpao_d = "Teleport ke Ang Pao di seluruh map lalu mengambilnya", st_ang_none = "Ang Pao: tidak ada yang bisa diambil", st_ang_do = "Ang Pao: %s",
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
        thief = "Auto Stop Thief", thief_d = "Memukul pelanggan yang kabur tanpa bayar (Pan)",
        thief_notool = "Pan tidak ada di inventory", thief_chase = "Thief: memukul pelanggan", thief_done = "Thief: selesai",
        furn = "Furnitur", furn_pick = "Furnitur yang dibeli", furn_amount = "Jumlah per item", furn_buy = "Beli yang Dipilih", furn_tables = "Beli Semua Meja", furn_chairs = "Beli Semua Kursi",
        furn_done = "Pembelian furnitur selesai", furn_none = "Furnitur: pilih item dulu", furn_sec = "Shop Furniture", furn_ab = "Auto Buy", furn_ab_d = "Hanya membeli furnitur yang dipilih", furn_all = "Buy All", furn_all_d = "Membeli semua furnitur yang ada stoknya (tile dilewati)", st_g_back = "Kembali ke toko",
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
local Keys = { "Farm", "Take", "Serve", "Wash", "CleanUp", "Garbage", "Event", "Gift", "Angpao", "Drink", "Cook", "Staff", "Buy", "BuyAll", "FurnBuy", "FurnBuyAll", "Thief" }
local State, Run, Active = {}, {}, {}
for _, k in ipairs(Keys) do State[k] = false; Run[k] = 0; Active[k] = false end
local Toggles = {}

-- local copies, so other scripts in the executor keep their own print / warn
local rawPrint = print
local print, warn = print, warn
if not Config.Console then
    print = function() end
    warn = function() end
end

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

-- Area: far trips + the map scan (Area.scan is defined further down, once the prompt helpers exist)
local Area = { stats = {}, cats = {}, keyCat = { CleanUp = "clean", Garbage = "truck", Event = "event", Gift = "gift" } }

-- the intermediate hops of a long trip: at flying height, so a hop never lands inside a wall or the ground
function Area.hop(from, to, label)
    local total = (to - from).Magnitude
    local size = Config.FarHop or 0
    if size <= 0 or total <= (Config.FarHopFrom or 260) then return end
    local steps = math.ceil(total / size)
    local y = math.max(from.Y, to.Y) + 40
    for i = 1, steps - 1 do
        local pt = from:Lerp(to, i / steps)
        tpCF(CFrame.new(pt.X, y, pt.Z), string.format("%s hop %d/%d", label, i, steps))
        task.wait(Config.FarHopWait or 0.3)
    end
end

-- the farthest a feature may travel for one spot (cat = Area.cats key)
function Area.reach(cat)
    local c = Area.cats[cat]
    local old = c and Config[c.old] or Config.MaxTeleport
    if Config.ReachAll then return math.max(old, Config.ReachCap) end
    return old
end

if Config.MoveLog and writefile then
    pcall(writefile, Config.MoveLogFile, "")
elseif delfile and isfile then
    -- logging is off: remove the old log file left from earlier runs
    pcall(function() if isfile(Config.MoveLogFile) then delfile(Config.MoveLogFile) end end)
end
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
local Waiting, waitSeq = {}, 0
local function locked(fn, key)
    -- when several features wait for their turn, the one with the lowest Config.Priority number goes first
    local pr = (key and Config.Priority[key]) or 5
    waitSeq = waitSeq + 1
    local me = waitSeq
    Waiting[me] = pr
    local t0 = os.clock()
    while os.clock() - t0 < 30 do
        if not Busy then
            local first = true
            for id, p in pairs(Waiting) do
                if id ~= me and (p < pr or (p == pr and id < me)) then first = false break end
            end
            if first then break end
        end
        task.wait(0.05)
    end
    Waiting[me] = nil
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
        Area.hop(hrp.Position, near, "far") -- long trips: hops first, the last jump below lands on the ground spot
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

-- Camera aim. The game only offers / accepts the prompt that is in front of the camera, so a prompt next to the
-- avatar but outside the view fails. While a prompt is pressed the camera is kept pointing at it (bound after the
-- default camera script every frame, removed again afterwards, so the normal camera takes over by itself).
local Aim = { depth = 0, name = "LevianAim" }
function Aim.look(cam, pos)
    local from = cam.CFrame.Position
    if (pos - from).Magnitude > 0.5 then cam.CFrame = CFrame.lookAt(from, pos) end
end
function Aim.run(p, fn)
    local cam = workspace.CurrentCamera
    local pos = Config.AimCamera and cam and promptPosition(p)
    if not pos then return fn() end
    local prev, RS = Aim.pos, game:GetService("RunService")
    local facing = false
    do
        local d = pos - cam.CFrame.Position
        facing = d.Magnitude < 0.5 or cam.CFrame.LookVector:Dot(d.Unit) > Config.AimCos
    end
    Aim.pos = pos
    if Aim.depth == 0 then
        pcall(function()
            RS:BindToRenderStep(Aim.name, Enum.RenderPriority.Camera.Value + 1, function()
                local c, v = workspace.CurrentCamera, Aim.pos
                if c and v then Aim.look(c, v) end
            end)
        end)
    end
    Aim.depth = Aim.depth + 1
    pcall(Aim.look, cam, pos) -- right away too: the render step does not run while the window is minimised
    if not facing then task.wait(Config.AimWait) end
    local res = table.pack(pcall(fn))
    Aim.depth = Aim.depth - 1
    Aim.pos = prev
    if Aim.depth <= 0 then
        Aim.depth = 0
        pcall(function() RS:UnbindFromRenderStep(Aim.name) end)
    end
    if not res[1] then error(res[2], 0) end
    return table.unpack(res, 2, res.n)
end

local function holdPrompt(p, secs)
    Aim.run(p, function()
        local ok = pcall(function() p:InputHoldBegin() end)
        if not ok and fireproximityprompt then
            pcall(fireproximityprompt, p, secs)
            task.wait(0.2)
            return
        end
        task.wait(secs)
        pcall(function() p:InputHoldEnd() end)
    end)
end

-- Click prompts (HoldDuration 0) are fired instantly; prompts that need a hold are held for their real duration.
local function trigger(p)
    pcall(function() p.RequiresLineOfSight = false end)
    Aim.run(p, function()
        local hd = p.HoldDuration
        if hd > 0.05 then
            holdPrompt(p, hd + 0.15)
        elseif fireproximityprompt then
            pcall(fireproximityprompt, p)
        else
            pcall(function() p:InputHoldBegin(); task.wait(0.05); p:InputHoldEnd() end)
        end
    end)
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
        if not (hop > 0 and total > hop) then Area.hop(hrp.Position, home.Position, "return") end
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

-- ===== Area scan =====
-- What each feature looks for. old = the Config distance limit it had before Reach Whole Map; own = only prompts of the
-- selected restaurant count (the same filter the feature itself uses).
Area.cats.clean = { label = "Clean Up", old = "CleanMaxTeleport", match = function(t) return string.sub(t, 1, 8) == "clean up" end }
Area.cats.truck = { label = "Garbage truck", old = "TruckMaxTeleport", match = function(t) return has(t, "throw") and has(t, "garbage truck") end }
Area.cats.event = { label = "Ang Pao event", old = "EventMaxTeleport", own = true, match = function(t) return has(t, "ang pao") end }
Area.cats.gift = { label = "Santa gift", old = "MaxTeleport", own = true, match = function(t) return has(t, "open gift") and has(t, "santa gifts") end }

-- Counts every spot of one kind on the whole map and measures its distance (studs) from where you stand. Logged to the
-- movement log and shown in the status line. The features themselves look the spots up again on every pass, so the
-- scan never decides what is reachable: it only tells you how far things really are.
function Area.scan(cat)
    local c = Area.cats[cat]
    local hrp = getHRP()
    if not (c and hrp) then return end
    wideScan.t = -1000 -- a fresh look at the whole map
    local spots = {}
    for _, v in ipairs(scanWide()) do
        if v.Parent and v.Enabled and not isOwnPrompt(v) then
            local t = promptText(v)
            if not matchAny(t, Config.Exclude) and c.match(t) and (not c.own or belongsToTarget(v)) then
                local pos = promptPosition(v)
                if pos then spots[#spots + 1] = { d = (pos - hrp.Position).Magnitude, p = v } end
            end
        end
    end
    table.sort(spots, function(a, b) return a.d < b.d end)
    local n = #spots
    local old, cap = Config[c.old] or Config.MaxTeleport, Config.ReachCap
    local st = { n = n, t = os.clock(), nearest = n > 0 and spots[1].d or 0, farthest = n > 0 and spots[n].d or 0, beyondOld = 0, beyondCap = 0 }
    for _, s in ipairs(spots) do
        if s.d > old then st.beyondOld = st.beyondOld + 1 end
        if s.d > cap then st.beyondCap = st.beyondCap + 1 end
    end
    Area.stats[cat] = st
    if n == 0 then
        setStatus(tr("st_area_none", c.label))
        logLine(string.format("AREA SCAN %s: nothing found", c.label), true)
    else
        setStatus(tr("st_area", c.label, st.nearest, st.farthest))
        logLine(string.format("AREA SCAN %s: %d spot(s) | nearest %.0f | farthest %.0f studs | %d beyond the old limit (%d) | %d beyond the cap (%d) | reach whole map: %s",
            c.label, n, st.nearest, st.farthest, st.beyondOld, old, st.beyondCap, cap, tostring(Config.ReachAll)), true)
        for i = math.max(1, n - 2), n do
            logLine(string.format("   far spot %.0f studs: %s", spots[i].d, spots[i].p:GetFullName()))
        end
        if st.beyondCap > 0 then setStatus(tr("st_area_cap", st.beyondCap, cap)) end
    end
    -- with streaming the client only has what is near it: far spots cannot be counted until you get there
    local okS, streaming = pcall(function() return workspace.StreamingEnabled end)
    if okS and streaming then
        logLine("AREA SCAN: workspace.StreamingEnabled = true, far spots are not loaded on this client", true)
        notify({ Title = tr("main"), Desc = tr("st_area_stream"), ShowTime = 6 })
    end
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
local NoLock = { Garbage = true, Buy = true, BuyAll = true, FurnBuy = true, FurnBuyAll = true, Staff = true, Thief = true } -- these manage their own locking / do not move

-- while a garbage bag is in hand, only Garbage (and non-moving Buy) may run
local function carryBlocks(key)
    return GarbageCarry and key ~= "Garbage" and key ~= "Buy" and key ~= "BuyAll" and key ~= "FurnBuy" and key ~= "FurnBuyAll" and key ~= "Staff"
end

local LeaveKeys = { CleanUp = (Config.CleanReturn ~= false) or nil, Garbage = true, Event = true, Gift = true, Thief = true }
local HomeKeys = { Take = true, Serve = true, Wash = true, Drink = true, Cook = true }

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
                if LeaveKeys[key] and MoveLog.count ~= before and farFromHome() then locked(goHome, key) end
            else
                locked(function()
                    if HomeKeys[key] and farFromHome() then goHome() end -- too far from the restaurant: go back first
                    rememberHome()
                    local before = MoveLog.count
                    body()
                    if LeaveKeys[key] and MoveLog.count ~= before and farFromHome() then goHome() end
                end, key)
            end
            task.wait(Config.Delay)
        end
    end)
end

---------------------------- Scheduler ----------------------------
-- Drink and Wash ask Sched.yield(key) before they move: it is true while a more important feature that is switched
-- on has work waiting (Sched.pending), until Config.Starve runs out. One table = one local slot.
local Sched = { pending = {}, since = {}, assignT = -10, assignV = false, pressure = 0, tried = {}, since = {}, seenAt = setmetatable({}, { __mode = "k" }) }

function Sched.yield(key)
    local pr = Config.Priority[key]
    local busy = false
    if pr then
        for k, fn in pairs(Sched.pending) do
            local pk = Config.Priority[k]
            if k ~= key and State[k] and pk and pk < pr then
                local ok, r = pcall(fn)
                if ok and r then busy = true break end
            end
        end
    end
    if not busy then
        Sched.since[key] = nil
        return false
    end
    local now = os.clock()
    Sched.since[key] = Sched.since[key] or now
    local limit = Config.Starve[key]
    -- dishes piling up (Wash found more dirty plates after its last turn): Wash waits less and less
    if limit and key == "Wash" then limit = limit / (1 + Sched.pressure) end
    if limit and now - Sched.since[key] > limit then return false end
    return true
end

function Sched.done(key) Sched.since[key] = nil end

-- a thief is running away: long jobs (the Wash burst) stop at the next safe moment so the thief goes first
function Sched.urgent()
    local fn = Sched.pending.Thief
    if not (State.Thief and fn) then return false end
    local ok, r = pcall(fn)
    return ok and r == true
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

-- cheap "is a customer waiting to order?" for the scheduler (cached, never presses anything)
Sched.pending.Take = function()
    if os.clock() - Sched.assignT < 0.5 then return Sched.assignV end
    local v = false
    local gui = playerGui()
    if gui then
        for _, b in ipairs(gui:GetDescendants()) do
            if (b:IsA("TextButton") or b:IsA("ImageButton")) and reallyVisible(b) and matchAny(buttonText(b), Config.Assign) then
                v = true
                break
            end
        end
    end
    if not v and os.clock() - lastTake >= Config.TakeRetry then
        v = #findPrompts(function(t) return matchAny(t, Config.TakeOrder) end) > 0
    end
    Sched.assignT, Sched.assignV = os.clock(), v
    return v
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

-- Food slots (as strings, "13") whose table sits in an extension that is not open yet = bait. Looked up at most every 2 s.
-- Open = the ExtensionN model exists and ToRemoveN has no enabled Repair prompt (the same layout the Cook BBQ safeguard uses).
function Sched.trapSlots()
    local c = Sched.trapCache
    if c and os.clock() - c.t < 2 then return c.set end
    local set, why = {}, {}
    local rest = restaurantOf(Target)
    if rest then
        local have, broken = {}, {}
        for _, ch in ipairs(rest:GetChildren()) do
            local ln = lower(ch.Name)
            local n = tonumber(ln:match("^extension(%d+)$"))
            if n then have[n] = true end
            local r = tonumber(ln:match("^toremove(%d+)$"))
            if r then
                for _, d in ipairs(ch:GetDescendants()) do
                    if d:IsA("ProximityPrompt") and lower(d.ActionText) == "repair" and d.Enabled then broken[r] = true break end
                end
            end
        end
        for slot, k in pairs(Config.SlotExtension) do
            if broken[k] or not have[k] then set[slot] = true why[#why + 1] = slot end
        end
    else
        for slot in pairs(Config.SlotExtension) do set[slot] = true end -- restaurant unknown: stay safe
    end
    for slot, v in pairs(Config.TrapSlots) do if v then set[slot] = true end end
    table.sort(why, function(a, b) return tonumber(a) < tonumber(b) end)
    local key = table.concat(why, ",")
    if Sched.trapKey ~= key then
        Sched.trapKey = key
        logLine("SERVE bait slots (extension still locked): " .. (key ~= "" and key or "none"))
    end
    Sched.trapCache = { t = os.clock(), set = set }
    return set
end

-- real food prompts live in  <Restaurant>.Serve.<n>.Cooked_<Food>.<part>  (anti trap prompts)
local function isRealFood(p)
    local inServe, inCooked = false, false
    local cur = p.Parent
    while cur and cur ~= workspace do
        if cur.Name == "Serve" then inServe = true end
        if cur.Parent and cur.Parent.Name == "Serve" and Sched.trapSlots()[cur.Name] then return false end
        if string.find(lower(cur.Name), "^cooked_") then inCooked = true end
        cur = cur.Parent
    end
    return inServe and inCooked
end

-- real Serve prompts live on the dining tables:  DiningPlot*.Table<N>....Serve<seat>
local function isRealServe(p)
    local tbl = tableOf(p)
    if tbl and Sched.trapSlots()[tbl] then return false end -- a table of a locked extension has no customers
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

-- food that is ready on the counter slots
function Sched.foods()
    local foods = {}
    for _, p in ipairs(allPrompts()) do
        if tableOf(p) and not isServePrompt(p) and (Config.AnyCooked or isFoodName(p.ActionText)) and isRealFood(p) then
            table.insert(foods, p)
        end
    end
    return foods
end
Sched.pending.Serve = function() return #Sched.carried() > 0 or #Sched.foods() > 0 end

-- Food in hand = an Accessory on the character with a TargetNPCId inside (the customer it was cooked for).
-- Seen in the HoldSpy log. While one is in hand the Wash prompt is disabled, and only the Serve prompt of that
-- customer's seat is enabled.
function Sched.carried()
    local out = {}
    local char = LocalPlayer.Character
    if char then
        for _, a in ipairs(char:GetChildren()) do
            if a:IsA("Accessory") then
                local t = a:FindFirstChild("TargetNPCId")
                if t then out[#out + 1] = { acc = a, name = a.Name, npc = tostring(t.Value) } end
            end
        end
    end
    return out
end

-- does the customer this food was cooked for still exist?
function Sched.npcAlive(id)
    if id == "" then return true end
    local folder = workspace:FindFirstChild("ClientNPCs")
    if not folder then return true end -- cannot tell
    for _, n in ipairs(folder:GetChildren()) do
        if n.Name == id or n.Name == "NPC_" .. id or string.find(n.Name, id, 1, true) then return true end
    end
    return false
end

-- presses a food prompt and waits until the food really shows up on the character (hands full = it does not)
function Sched.pick(p, tries)
    local before = #Sched.carried()
    for i = 1, tries do
        if not (p.Parent and p.Enabled) then break end
        if not teleportNear(p, nil, i > 1) then return false end
        task.wait(0.2)
        trigger(p)
        local t0 = os.clock()
        while os.clock() - t0 < 1.2 do
            task.wait(0.1)
            if #Sched.carried() > before then return true end
        end
    end
    return #Sched.carried() > before
end

-- one press on a Serve prompt; true when the food left the character. No long ban when it fails.
function Sched.press(p)
    if not (p.Parent and p.Enabled) then return false end
    local before = #Sched.carried()
    if not teleportNear(p) then return false end
    task.wait(0.2)
    trigger(p)
    local t0 = os.clock()
    while os.clock() - t0 < 1.5 do
        task.wait(0.1)
        if #Sched.carried() < before then return true end
    end
    return false
end

-- enabled Serve prompts on the dining tables, freshly scanned (they switch on / off with the food in hand)
function Sched.servePrompts()
    scan.t = -100
    local out = {}
    for _, s in ipairs(allPrompts()) do
        if isServePrompt(s) and isRealServe(s) then out[#out + 1] = s end
    end
    return out
end

-- gets rid of food nobody wants: the character is reset (the accessory goes with it) and we wait for the respawn
function Sched.drop(c, why)
    setStatus(tr("st_food_drop", c.name, why))
    logLine("FOOD DROPPED by reset: " .. c.name .. " (" .. why .. ")", true)
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum then hum.Health = 0 elseif char then pcall(function() char:BreakJoints() end) end
    local t0 = os.clock()
    repeat task.wait(0.3) until (LocalPlayer.Character and LocalPlayer.Character ~= char and getHRP()) or os.clock() - t0 > 15
    task.wait(1)
end

-- Hands over everything we carry. The game only switches on the Serve prompt of a seat that wants one of our
-- dishes, so: press every enabled Serve prompt until the hands are empty. Food whose customer is gone (or that
-- nobody takes for Config.HeldTimeout) is dropped, because it keeps the Wash prompt disabled.
function Sched.serveHeld()
    local misses = 0
    while State.Serve do
        local held = Sched.carried()
        if #held == 0 then return end
        local now = os.clock()
        for _, c in ipairs(held) do Sched.seenAt[c.acc] = Sched.seenAt[c.acc] or now end

        local target
        for _, sp in ipairs(Sched.servePrompts()) do
            if not (Sched.tried[sp] and Sched.tried[sp] > os.clock()) then target = sp break end
        end

        if target and misses < 2 then
            setStatus(tr("st_serve_go", tostring((tableOf(target)))))
            if Sched.press(target) then
                misses = 0
            else
                Sched.tried[target] = os.clock() + 6
                misses = misses + 1
            end
            task.wait(0.3)
        else
            -- nobody asks for what we carry right now
            if Config.DropFood then
                for _, c in ipairs(held) do
                    if not Sched.npcAlive(c.npc) then
                        Sched.drop(c, "customer gone")
                        return
                    elseif os.clock() - Sched.seenAt[c.acc] > Config.HeldTimeout then
                        Sched.drop(c, "waited " .. Config.HeldTimeout .. "s")
                        return
                    end
                end
            end
            return
        end
    end
end

-- one round: hand over what we carry, pick up to Config.ServeStack foods, hand them over.
-- (one round per call, so Take Order can slip in between rounds)
local function autoServe()
    local stack = math.max(1, math.floor(tonumber(Config.ServeStack) or 1))
    if #Sched.carried() > 0 then
        Sched.serveHeld()
        if #Sched.carried() >= stack then return end -- hands full: nothing more to pick up yet
    end

    local foods = Sched.foods()
    if #foods == 0 then
        if #Sched.carried() == 0 then setStatus(tr("st_serve_none")) end
        return
    end
    table.sort(foods, function(a, b)
        local ta, sa = tableOf(a)
        local tb, sb = tableOf(b)
        ta, tb = tonumber(ta) or 999, tonumber(tb) or 999
        if ta ~= tb then return ta < tb end
        return (tonumber(sa) or 0) < (tonumber(sb) or 0)
    end)

    local picked = 0
    for _, f in ipairs(foods) do
        if #Sched.carried() >= stack or not State.Serve then break end
        if f.Parent and f.Enabled then
            local tbl = tableOf(f)
            setStatus(tr("st_serve_pick", f.ActionText, tostring(tbl)))
            local first = #Sched.carried() == 0
            if Sched.pick(f, first and 2 or 1) then
                picked = picked + 1
            elseif first then
                badPrompt[f] = os.clock() + 30 -- could not pick it up with empty hands: leave it alone for a while
                setStatus(tr("st_serve_far", f.ActionText))
            else
                break -- hands full: hand over what we already carry
            end
        end
    end
    if picked == 0 then return end

    task.wait(0.3)
    local n = #Sched.carried()
    if n > 1 then setStatus(tr("st_serve_carry", n)) end
    Sched.serveHeld()
end

---------------------------- Wash ----------------------------
-- one hold cycle per iteration (hold, release); next iteration repeats while the prompt is still there
local function autoWash()
    local function washPrompt()
        return findPrompts(function(t) return (t:gsub("%s+", "")) == "wash" end)[1]
    end
    if State.Serve and #Sched.carried() > 0 then
        -- food in hand: the game switches the Wash prompt off until it is served (or dropped)
        setStatus(tr("st_wash_held", #Sched.carried()))
        Sched.serveHeld()
        if #Sched.carried() > 0 then return end
    end
    local p = washPrompt()
    if not p then
        Sched.pressure = 0
        return
    end
    if Sched.yield("Wash") then return end -- orders / food first, but Wash always gets its share (Config.Starve.Wash)

    -- Wash got its turn: keep washing while dishes remain, for at most Config.WashBurst seconds
    local t0, did = os.clock(), false
    repeat
        if not teleportNear(p) then break end
        task.wait(0.15)
        setStatus(tr("st_wash", Config.WashHold))
        holdPrompt(p, Config.WashHold)
        did = true
        task.wait(0.3)
        if not (p.Parent and p.Enabled) then p = washPrompt() end -- the next pile may be a different prompt
    until not p or not State.Wash or os.clock() - t0 >= Config.WashBurst or Sched.urgent()
    Sched.done("Wash")
    -- still dirty dishes after the burst: the pile is growing, so Wash comes back sooner next time
    if did then Sched.pressure = p and math.min(3, Sched.pressure + 1) or 0 end
end

---------------------------- Clean Up ----------------------------
-- The trash lives in Workspace.GlobalTrashSpawner, all over the map (far outside the restaurant). The old version cleaned ONE
-- item per visit and then went back to the restaurant, so every item cost two teleports. Now one visit cleans several items
-- (always the nearest one from where we stand) and the way back is taken once, by the loop, when the visit is over.
local function autoCleanUp()
    local t0, done, tried = os.clock(), 0, {}
    local limit = math.max(Config.CleanBatch or 1, 1)
    local reach = Area.reach("clean")
    while State.CleanUp and done < limit and (done == 0 or os.clock() - t0 < Config.CleanBatchTime) do
        local hrp = getHRP()
        if not hrp then break end
        local cand = {}
        for _, p in ipairs(findWide(function(t) return string.sub(t, 1, 8) == "clean up" end)) do
            local pos = promptPosition(p)
            local d = pos and (pos - hrp.Position).Magnitude
            if d and d <= reach and not tried[p] and not (badPrompt[p] and badPrompt[p] > os.clock()) then
                cand[#cand + 1] = { p = p, d = d }
            end
        end
        table.sort(cand, function(a, b) return a.d < b.d end)
        local cleaned = false
        for i = 1, math.min(#cand, 3) do
            local p = cand[i].p
            tried[p] = true
            if teleportNear(p, reach) then
                setStatus(tr("st_c_do", p.ObjectText))
                task.wait(0.15)
                trigger(p)
                task.wait(0.4)
                cleaned = true
                break
            end
        end
        if not cleaned then
            if done == 0 then setStatus(tr("st_c_none")) end
            break
        end
        done = done + 1
        if Sched.urgent() then break end -- a thief is running away: stop here, the loop takes us home
    end
    if done > 0 then logLine(string.format("CLEANUP visit: %d item(s) in %.1fs", done, os.clock() - t0)) end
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
    local t0, lastFresh = os.clock(), -10
    repeat
        truck = findThrow()
        if not truck and os.clock() - lastFresh > 0.4 then -- a full map rescan is slow: at most every 0.4 s
            lastFresh = os.clock()
            truck = findThrowFresh()
        end
        if truck then break end
        task.wait(0.15)
    until os.clock() - t0 >= (waitSeen or 0)
    if not truck then return true end -- nothing to throw

    local gone = 0
    for i = 1, 40 do
        if not State.Garbage then return false end
        truck = findThrow()
        if not truck then
            gone = gone + 1
            if gone >= 2 then return true end
            task.wait(0.2)
            wideScan.t = -1000
        else
            gone = 0
            badPrompt[truck] = nil -- a failed spot earlier must never block the truck while we carry trash
            if teleportNear(truck, Area.reach("truck"), i > 3 and i % 3 == 0, true) then
                setStatus(tr("st_g_throw"))
                task.wait(0.1)
                trigger(truck)
                task.wait(0.4)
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
    -- nothing to do: do not take the lock at all (it used to be taken every loop, even with no trash)
    if not GarbageCarry and #findBags() == 0 and not findThrow() then
        setStatus(tr("st_g_none"))
        return
    end
    local asked = os.clock()
    locked(function()
        local waited = os.clock() - asked
        if waited > 1.5 then logLine(string.format("GARBAGE waited %.1fs for its turn", waited)) end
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
                local tb = os.clock()
                setStatus(tr("st_g_pick"))
                task.wait(0.1)
                trigger(b)
                task.wait(0.25)
                GarbageCarry = true
                if throwUntilGone(4) then
                    GarbageCarry = false
                    garbageFails = 0
                    logLine(string.format("GARBAGE bag pick+throw took %.1fs", os.clock() - tb))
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
    end, "Garbage") -- Config.Priority.Garbage: no longer last in line behind Serve / Wash / Drink
end

-- for the scheduler: trash is waiting (a bag that could not be reached does not count)
Sched.pending.Garbage = function()
    for _, b in ipairs(findBags()) do
        if not (badPrompt[b] and badPrompt[b] > os.clock()) then return true end
    end
    return false
end

---------------------------- Santa Gift ----------------------------
-- Ang Pao pickups lying around the map: prompt (preferred) or ClickDetector / touch part. Teleports to the nearest one.
local angTaken = {}                        -- instance -> os.clock() until it is ignored
local angParts = { t = -1000, list = {} }  -- ClickDetector / touch parts (rescanned every 3 s)

local function angText(o)
    local t = lower(o:GetFullName())
    if o:IsA("ProximityPrompt") then t = t .. " " .. promptText(o) end
    return t
end

local function angMatches(o)
    local t = angText(o)
    if has(t, "carolers") or has(t, "give") or has(t, "buy") then return false end -- the Carolers "Give 100 Ang Pao" is Auto Carolers
    for _, w in ipairs(Config.AngpaoWords) do
        if has(t, w) then return true end
    end
    return false
end

local function angCandidates()
    local out = {}
    local hrp = getHRP()
    -- the real Ang Pao pickups: parts inside Workspace.AngpaoLocal
    local folder = workspace:FindFirstChild(Config.AngpaoFolder)
    if folder then
        for _, c in ipairs(folder:GetChildren()) do
            local part = c:IsA("BasePart") and c
                or (c:IsA("Model") and (c.PrimaryPart or c:FindFirstChildWhichIsA("BasePart", true)))
            if part and (angTaken[c] or 0) < os.clock() then
                out[#out + 1] = { inst = c, pos = part.Position, kind = "local" }
            end
        end
        if #out > 0 then
            if hrp then
                table.sort(out, function(a, b) return (a.pos - hrp.Position).Magnitude < (b.pos - hrp.Position).Magnitude end)
            end
            return out
        end
    end
    for _, v in ipairs(scanWide()) do
        if v.Parent and v.Enabled and not isOwnPrompt(v) and (angTaken[v] or 0) < os.clock()
            and not (badPrompt[v] and badPrompt[v] > os.clock()) and angMatches(v) then
            local pos = promptPosition(v)
            if pos then out[#out + 1] = { inst = v, pos = pos, kind = "prompt" } end
        end
    end
    if #out == 0 then
        if os.clock() - angParts.t > 3 then
            local l = {}
            for _, d in ipairs(workspace:GetDescendants()) do
                if d:IsA("ClickDetector") or d:IsA("TouchTransmitter") then
                    local part = d.Parent
                    if part and part:IsA("BasePart") and angMatches(part) then l[#l + 1] = { inst = part, det = d } end
                end
            end
            angParts.t, angParts.list = os.clock(), l
        end
        for _, e in ipairs(angParts.list) do
            local part = e.inst
            if part.Parent and (angTaken[part] or 0) < os.clock() then
                out[#out + 1] = { inst = part, pos = part.Position, kind = e.det:IsA("ClickDetector") and "click" or "touch", det = e.det }
            end
        end
    end
    if hrp then
        table.sort(out, function(a, b) return (a.pos - hrp.Position).Magnitude < (b.pos - hrp.Position).Magnitude end)
    end
    return out
end

local function autoAngpao()
    local c = angCandidates()[1]
    if not c then
        setStatus(tr("st_ang_none"))
        if farFromHome() then goHome() end -- nothing left: go back to the restaurant
        return
    end
    local inst = c.inst
    setStatus(tr("st_ang_do", inst.Name))
    if c.kind == "local" then
        if not getHRP() then return end
        tpCF(CFrame.new(c.pos + Vector3.new(0, 1.5, 0)), "angpao " .. inst.Name)
        -- the pickup is handled by the game: standing on it should make it disappear
        local t0 = os.clock()
        while inst.Parent and os.clock() - t0 < 1.0 do task.wait(0.1) end
        if inst.Parent then
            -- still there: try its own controls (button in the BillboardGui / click / prompt)
            for _, d in ipairs(inst:GetDescendants()) do
                if d:IsA("GuiButton") then pressButton(d)
                elseif d:IsA("ClickDetector") and fireclickdetector then pcall(fireclickdetector, d)
                elseif d:IsA("ProximityPrompt") then trigger(d) end
            end
            task.wait(0.4)
        end
        angTaken[inst] = os.clock() + (inst.Parent and 15 or 2)
        return
    end
    if c.kind == "prompt" then
        if teleportNear(inst, Config.AngpaoMaxTeleport) then
            task.wait(0.15)
            trigger(inst)
            task.wait(0.4)
        end
        angTaken[inst] = os.clock() + (inst.Parent and inst.Enabled and 30 or 5)
    else
        local hrp = getHRP()
        if not hrp then return end
        tpCF(CFrame.new(c.pos + Vector3.new(0, 3, 0)), "angpao " .. inst:GetFullName())
        task.wait(0.3)
        hrp = getHRP()
        if hrp then
            if c.kind == "click" and fireclickdetector then
                pcall(fireclickdetector, c.det)
            elseif c.kind == "touch" and firetouchinterest then
                pcall(function() firetouchinterest(hrp, inst, 0); task.wait(0.1); firetouchinterest(hrp, inst, 1) end)
            end
        end
        task.wait(0.4)
        angTaken[inst] = os.clock() + 20
    end
end

local function autoGift()
    local p = findPrompts(function(t) return has(t, "open gift") and has(t, "santa gifts") end)[1]
    if not p then
        setStatus(tr("st_gift_none"))
        return
    end
    if teleportNear(p, Area.reach("gift")) then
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
    if teleportNear(p, Area.reach("event")) then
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

local function allItemNames()
    local names, seen = {}, {}
    for _, e in ipairs(Catalog) do
        if not seen[e.name] then seen[e.name] = true; table.insert(names, e.name) end
    end
    return names
end

local function refreshShopItems()
    local names = allItemNames()
    refreshDropdown(ShopDD, names)
    notify({ Title = tr("shop"), Desc = tr("items_found", #names), ShowTime = 3 })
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
    if picked == 0 then setStatus(tr("buy_sel_none")) end
end

local function autoBuyAll()
    for _, e in ipairs(Catalog) do
        if not State.BuyAll then return end
        if not buyItem(e, "BuyAll") then return end
    end
end

---------------------------- Furniture shop ----------------------------
-- GUI driven: open the tab, find the item frame, read "Stock: N", press the game's own Cash button.
local FurnList, FurnByLabel, FurnEntries = {}, {}, {}
local FurnTag = { Tables = "Table", Chairs = "Chair", Stove = "Stove", Paint = "Paint", Materials = "Material", Tiles = "Tile" }
local FurnTabOrder = { "Tables", "Chairs", "Stove", "Paint", "Materials", "Tiles" }
for _, it in ipairs(Config.FurnItems) do
    local e = { tab = it[1], name = it[2], price = it[3] }
    e.label = string.format("%s: %s (%d)", FurnTag[e.tab] or e.tab, e.name, e.price)
    FurnList[#FurnList + 1] = e.label
    FurnByLabel[e.label] = e
    FurnEntries[#FurnEntries + 1] = e
end

local FurnSelected, FurnAmount = {}, 1
local furnSkip = {} -- label -> os.clock() until which the item is skipped (empty / not found / no money)

local function guiPath(root, ...)
    local cur = root
    for _, n in ipairs({ ... }) do cur = cur and cur:FindFirstChild(n) end
    return cur
end

local function furnStockFrame()
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    return guiPath(pg, "GUI", "Frames", "Stock")
end

local function furnOpenTab(tab)
    local b = guiPath(furnStockFrame(), "SideButtons", "Furnitures", "Scrolling", tab, "Buttons", "Button")
    if not b then return false end
    pressButton(b)
    task.wait(0.45)
    return true
end

local function furnFindItem(name)
    local sc = guiPath(furnStockFrame(), "Scrolling")
    if not sc then return nil end
    for _, c in ipairs(sc:GetChildren()) do
        if c.Name == name and (not c:IsA("GuiObject") or c.Visible) then return c end
    end
    return nil
end

local function furnStock(item)
    for _, d in ipairs(item:GetDescendants()) do
        if d:IsA("TextLabel") or d:IsA("TextButton") then
            local n = string.match(d.Text or "", "[Ss]tock%s*:%s*(%d+)")
            if n then return tonumber(n) end
        end
    end
    return nil
end

-- returns "ok" | "empty" | "missing" | "money" | "stop"
local function furnBuyEntry(e, key)
    local item = furnFindItem(e.name)
    local btn = item and guiPath(item, "Buttons", "Cash")
    if not btn then return "missing" end
    local stock = furnStock(item)
    if stock and stock <= 0 then return "empty" end
    local times = FurnAmount
    if stock then times = math.min(times, stock) end
    for _ = 1, times do
        if not State[key] then return "stop" end
        setStatus(tr("buy_do", e.label))
        snapshotStopText()
        pressButton(btn)
        task.wait(Config.BuyDelay)
        if stopNoticeShown() then return "money" end
    end
    return "ok"
end

local function furnRun(list, key)
    local byTab = {}
    for _, e in ipairs(list) do
        if (furnSkip[e.label] or 0) < os.clock() then
            byTab[e.tab] = byTab[e.tab] or {}
            table.insert(byTab[e.tab], e)
        end
    end
    for _, tab in ipairs(FurnTabOrder) do
        local group = byTab[tab]
        if group then
            if not State[key] then return end
            if not furnOpenTab(tab) then
                setStatus(tr("buy_noremote"))
                for _, e in ipairs(group) do furnSkip[e.label] = os.clock() + 15 end
            else
                for _, e in ipairs(group) do
                    if not State[key] then return end
                    local r = furnBuyEntry(e, key)
                    if r == "empty" or r == "missing" then furnSkip[e.label] = os.clock() + 20
                    elseif r == "money" then furnSkip[e.label] = os.clock() + 10
                    elseif r == "stop" then return end
                end
            end
        end
    end
end

local function autoFurnBuy()
    local l = {}
    for _, e in ipairs(FurnEntries) do
        if FurnSelected[e.label] then l[#l + 1] = e end
    end
    if #l == 0 then setStatus(tr("furn_none")) return end
    furnRun(l, "FurnBuy")
end

local function autoFurnBuyAll()
    local l = {}
    for _, e in ipairs(FurnEntries) do
        if e.name ~= "Tile0" and (e.tab ~= "Tiles" or Config.FurnBuyAllTiles) then l[#l + 1] = e end
    end
    furnRun(l, "FurnBuyAll")
end

---------------------------- Auto Drink ----------------------------
-- Customers sometimes ask for a drink after they are served. The restaurant's  Softdrinks.Chiller.PromptPart.Get
-- prompt is enabled only while someone wants a drink. Pressing it opens  GUI.Frames.SoftDrinks  where the
-- Give button (Scrolling.<Drink>.Buttons.Give) is Visible ONLY for the drinks that were asked for.
local drinkSkipUntil = 0

local function autoDrink()
    if os.clock() < drinkSkipUntil then return end
    local p = findPrompts(function(t) return has(t, "get") and has(t, "softdrink") end)[1]
    if not p then
        setStatus(tr("st_drink_none"))
        return
    end
    if Sched.yield("Drink") then return end -- orders and food first
    if not teleportNear(p) then return end
    setStatus(tr("st_drink_get"))
    task.wait(0.15)
    trigger(p)

    local function frame()
        return guiPath(LocalPlayer:FindFirstChild("PlayerGui"), "GUI", "Frames", "SoftDrinks")
    end
    local fr
    local t0 = os.clock()
    repeat
        task.wait(0.15)
        fr = frame()
    until (fr and fr.Visible) or os.clock() - t0 > 2.5
    if not (fr and fr.Visible) then
        drinkSkipUntil = os.clock() + 3
        return
    end
    task.wait(0.25)

    local given, noStock = 0, false
    for _ = 1, 4 do
        if not State.Drink then break end
        local any = false
        local sc = guiPath(fr, "Scrolling")
        if sc then
            for _, row in ipairs(sc:GetChildren()) do
                local give = guiPath(row, "Buttons", "Give")
                if give and give.Visible then
                    local q = guiPath(row, "Quantity")
                    local n = q and tonumber(string.match(q.Text or "", "(%d+)"))
                    if n and n <= 0 then noStock = true end
                    if not n or n > 0 then
                        setStatus(tr("st_drink_give", row.Name))
                        pressButton(give)
                        given = given + 1
                        any = true
                        task.wait(0.4)
                    end
                end
            end
        end
        if not any then break end
        task.wait(0.3)
    end

    local close = guiPath(fr, "Close")
    if close and fr.Visible then pressButton(close) end
    task.wait(0.3)
    Sched.done("Drink")
    if given > 0 then
        drinkSkipUntil = os.clock() + Config.DrinkInterval -- let the next requests pile up: one visit gives them all
    else
        -- nothing could be given: out of stock waits long, anything else a short while (never spam the prompt)
        drinkSkipUntil = os.clock() + (noStock and Config.DrinkNoStockWait or 5)
    end
end

Sched.pending.Drink = function()
    return os.clock() >= drinkSkipUntil and #findPrompts(function(t) return has(t, "get") and has(t, "softdrink") end) > 0
end

---------------------------- Cook BBQ ----------------------------
-- Grill of Extension 3 (customers who want "Ihaw"). What the CookSpy log showed:
--   prompt   : <Restaurant>.Extension3.Grill.PromptPart.Get   Object "Ihaw", Action "Cook <item>", Hold 0.5, ~8 studs
--   enabled  : while an Ihaw customer is waiting; the Action text is the item that customer wants, and the prompt
--              switches itself off again when nobody is waiting
--   a press  : adds Grill.Grill.CookingSlotN (4 slots). Isaw is ready after ~8 s, BBQ after ~18 s, and the customer
--              takes the food and pays by itself, so there is nothing to serve.
-- Safeguard: nothing is pressed unless Extension 3 is really open. A locked extension has no Extension3 model and
-- a ToRemove3 with an enabled Repair prompt.  (One table = one local slot: the main chunk is near the 200 limit.)
local CookMod = { nextTry = 0, fails = 0, lastNote = nil }

-- "open" | "locked" | "unknown", reason, grill model, Get prompt
function CookMod.status()
    local rest = restaurantOf(Target)
    local n = Config.CookExtension
    if not rest then return "unknown", "restaurant not found" end
    local ext, ruin
    for _, c in ipairs(rest:GetChildren()) do
        local ln = lower(c.Name)
        if ln == "extension" .. n then ext = c elseif ln == "toremove" .. n then ruin = c end
    end
    local broken = false
    if ruin then
        for _, d in ipairs(ruin:GetDescendants()) do
            if d:IsA("ProximityPrompt") and lower(d.ActionText) == "repair" and d.Enabled then broken = true break end
        end
    end
    if broken then return "locked", ruin.Name .. " still has an enabled Repair prompt" end
    if not ext then return "unknown", "no Extension" .. n .. " model (yet)" end
    local grill
    for _, d in ipairs(ext:GetDescendants()) do
        if lower(d.Name) == "grill" and d:IsA("Model") and d:FindFirstChildWhichIsA("ProximityPrompt", true) then grill = d break end
    end
    if not grill then return "unknown", ext.Name .. " has no Grill with a prompt" end
    local p, any
    for _, d in ipairs(grill:GetDescendants()) do
        if d:IsA("ProximityPrompt") then
            if lower(d.Name) == "get" then p = d break end
            any = any or d
        end
    end
    p = p or any
    if not p then return "unknown", grill:GetFullName() .. " has no prompt" end
    return "open", ext.Name .. " is open", grill, p
end

-- the model that holds Slot1..4 and the CookingSlotN models (Grill.Grill)
-- same as status() but looked up at most once a second (the scheduler asks often, the extension has many parts)
function CookMod.get()
    local c = CookMod.cache
    if c and os.clock() - c.t < 1 and (c.st ~= "open" or (c.p and c.p.Parent)) then return c.st, c.why, c.grill, c.p end
    local st, why, grill, p = CookMod.status()
    CookMod.cache = { t = os.clock(), st = st, why = why, grill = grill, p = p }
    return st, why, grill, p
end

function CookMod.slotsModel(grill)
    local inner = grill:FindFirstChild("Grill")
    return (inner and inner:IsA("Model")) and inner or grill
end

-- busy slots, total slots
function CookMod.slots(grill)
    local m, busy, total = CookMod.slotsModel(grill), 0, 0
    for _, c in ipairs(m:GetChildren()) do
        if string.find(c.Name, "^CookingSlot%d") then busy = busy + 1
        elseif string.find(c.Name, "^Slot%d+$") then total = total + 1 end
    end
    return busy, (total > 0 and total or Config.CookMaxPress)
end

function CookMod.note(key, text, status)
    if CookMod.lastNote == key then return end
    CookMod.lastNote = key
    logLine("COOK " .. text, true)
    if status then setStatus(status) end
end

-- cheap "is a customer waiting at the grill?" for the scheduler: never moves, never presses anything
Sched.pending.Cook = function()
    if os.clock() < CookMod.nextTry then return false end
    local ok, st, _, grill, p = pcall(CookMod.get)
    if not (ok and st == "open" and p and p.Enabled) then return false end
    local busy, total = CookMod.slots(grill)
    return busy < total
end

function CookMod.run()
    local st, why, grill, p = CookMod.get()
    if st ~= "open" then
        CookMod.note(st .. why, "SKIPPED (" .. st .. "): " .. why,
            st == "locked" and tr("st_cook_locked", Config.CookExtension, why) or tr("st_cook_wait", why))
        return
    end
    CookMod.note("open", "grill ready: " .. p:GetFullName())
    if os.clock() < CookMod.nextTry then return end
    if not p.Enabled then return end -- nobody is waiting at the grill
    local busy, total = CookMod.slots(grill)
    if busy >= total then
        setStatus(tr("st_cook_full"))
        return
    end
    if not teleportNear(p) then
        CookMod.nextTry = os.clock() + Config.CookRetry
        return
    end
    task.wait(0.1)
    local pressed = 0
    while State.Cook and pressed < Config.CookMaxPress do
        if not (p.Parent and p.Enabled) then break end
        local before = CookMod.slots(grill)
        if before >= total then break end
        local action = p.ActionText
        setStatus(tr("st_cook", action))
        trigger(p)
        local t0, ok = os.clock(), false
        repeat
            task.wait(0.1)
            if CookMod.slots(grill) > before or not p.Enabled or p.ActionText ~= action then ok = true end
        until ok or os.clock() - t0 > Config.CookPressWait
        if not ok then
            -- no new slot: the grill did not take it (out of stock, customer left, out of reach). Do not spam it
            CookMod.fails = CookMod.fails + 1
            CookMod.nextTry = os.clock() + Config.CookRetry * math.min(CookMod.fails, 4)
            logLine(string.format("COOK press %q: no new slot (fail %d), waiting %ds", action, CookMod.fails,
                Config.CookRetry * math.min(CookMod.fails, 4)))
            setStatus(tr("st_cook_fail"))
            break
        end
        CookMod.fails = 0
        pressed = pressed + 1
        logLine(string.format("COOK pressed %q (slots %d/%d)", action, CookMod.slots(grill), total))
        task.wait(0.15)
    end
end

---------------------------- Stop Thief ----------------------------
-- Customers who run off get an angry emoji above their head; the game shows a notice
-- ("Customer stole items and ran off without paying."). We hit them with the Pan (Config.ThiefTools).
local thiefAlert = -1000
local toolWarned = false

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

-- the runaway customer to chase right now (nil = none, or too far / from another restaurant)
local function pickThief()
    local list = findAngry()
    if #list == 0 then return nil end
    local hrp = getHRP()
    if not hrp then return nil end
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
    return best
end

-- for the scheduler (cheap, cached 0.3 s): only counts when there is a Pan to hit with
local thiefPend = { t = -10, v = false }
Sched.pending.Thief = function()
    if os.clock() - thiefPend.t < 0.3 then return thiefPend.v end
    thiefPend.t = os.clock()
    thiefPend.v = getThiefTool() ~= nil and pickThief() ~= nil
    return thiefPend.v
end

local function autoThief()
    local best = pickThief()
    if best then locked(function() chaseThief(best) end, "Thief") end -- Config.Priority.Thief = 0: first in line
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

---------------------------- Saved settings ----------------------------
-- <workspace>/Levian Hub/Karinderya.json: toggles, shop selections, amounts and the Settings page.
-- One table = one local slot (the main chunk is near the 200 local limit).
local Persist = { loading = true, restoring = false, pending = false, queued = false, last = nil, canSave = writefile ~= nil }

function Persist.path() return Config.SaveFolder .. "/" .. Config.SaveFile end

function Persist.read()
    local d = { toggles = {}, shop = {}, furn = {} }
    if isfile and readfile then
        local ok, raw = pcall(function()
            if isfile(Persist.path()) then return readfile(Persist.path()) end
        end)
        if ok and type(raw) == "string" and raw ~= "" then
            local ok2, t = pcall(function() return HttpService:JSONDecode(raw) end)
            if ok2 and type(t) == "table" then
                for k, v in pairs(t) do d[k] = v end
                Persist.last = raw
            end
        end
    end
    for _, k in ipairs({ "toggles", "shop", "furn" }) do
        if type(d[k]) ~= "table" then d[k] = {} end
    end
    return d
end
Persist.data = Persist.read()

function Persist.write()
    if not writefile then return end
    local ok, json = pcall(function() return HttpService:JSONEncode(Persist.data) end)
    if not ok or json == Persist.last then return end
    local ok2 = pcall(function()
        if makefolder and isfolder and not isfolder(Config.SaveFolder) then makefolder(Config.SaveFolder) end
        writefile(Persist.path(), json)
    end)
    if ok2 then Persist.last = json end
end

function Persist.touch() -- debounced: many changes in a row = one write
    if Persist.pending then return end
    Persist.pending = true
    task.delay(0.5, function()
        Persist.pending = false
        Persist.write()
    end)
end

function Persist.rec(key, on) -- a feature toggle was switched by the player
    if Persist.loading or Persist.restoring then return end
    Persist.data.toggles[key] = on and true or nil
    Persist.touch()
end

function Persist.rec2(field, value) -- any single value
    if Persist.loading or Persist.restoring then return end
    Persist.data[field] = value
    Persist.touch()
end

function Persist.recList(field, set) -- multi dropdown selection (name = true) saved as a sorted list
    if Persist.loading or Persist.restoring then return end
    local l = {}
    for name, v in pairs(set) do
        if v then l[#l + 1] = tostring(name) end
    end
    table.sort(l)
    Persist.data[field] = l
    Persist.touch()
end

function Persist.queueAuto(announce)
    if Persist.queued then return end
    local q = queue_on_teleport or (syn and syn.queue_on_teleport) or (fluxus and fluxus.queue_on_teleport)
    if not q then
        if announce then notify({ Title = tr("autoexec"), Desc = tr("autoexec_no"), ShowTime = 4 }) end
        return
    end
    local line = string.format('loadstring(game:HttpGet("%s"))()', Config.AutoExecLoader)
    if pcall(q, line) then
        Persist.queued = true
        if announce then notify({ Title = tr("autoexec"), Desc = tr("autoexec_on"), ShowTime = 3 }) end
    end
end

function Persist.clearAuto()
    if clear_teleport_queue then pcall(clear_teleport_queue) end
    Persist.queued = false
end

---------------------------- Auto Hop on Staff ----------------------------
-- wrapped in a function so it uses only one local slot (the main chunk is near the 200 local limit)
local StaffMod = (function()
-- Player:GetRoleInGroup works on the client for every player in the server, so no usernames are needed.
local staffChecked, staffQueue, staffWorker, staffHopping = {}, {}, false, false

local function staffRoleMatch(role)
    local r = string.lower(role or "")
    for _, w in ipairs(Config.StaffRoles) do
        if string.find(r, string.lower(w), 1, true) then return true end
    end
    return false
end

local function staffCheck(plr)
    for _, n in ipairs(Config.StaffUsers) do
        if string.lower(n) == string.lower(plr.Name) then return true, "username" end
    end
    local ok, role = pcall(function() return plr:GetRoleInGroup(Config.StaffGroup) end)
    if ok and role and role ~= "Guest" then
        if staffRoleMatch(role) then return true, role end
        if Config.StaffMinRank then
            local ok2, rank = pcall(function() return plr:GetRankInGroup(Config.StaffGroup) end)
            if ok2 and rank and rank >= Config.StaffMinRank then return true, role .. " #" .. tostring(rank) end
        end
    end
    return false
end

local function staffHop(name, role)
    if staffHopping then return end
    staffHopping = true
    setStatus(tr("st_staff_hop", name, role))
    if Persist.data.autoExec then Persist.queueAuto() end -- Settings > Auto Execute: the script restarts after the hop
    pcall(hopServer)
    task.delay(15, function() staffHopping = false end) -- still here after 15 s: allow another try
end

local function autoStaffHop()
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer and not staffChecked[plr] then
            staffChecked[plr] = true
            staffQueue[#staffQueue + 1] = plr
        end
    end
    if staffWorker or #staffQueue == 0 then return end
    staffWorker = true
    task.spawn(function()
        while #staffQueue > 0 and State.Staff do
            local plr = table.remove(staffQueue, 1)
            if plr.Parent then
                local hit, why = staffCheck(plr)
                if hit then staffHop(plr.Name, why) break end
            end
            task.wait(0.15) -- do not flood the group web calls
        end
        staffWorker = false
    end)
end

local function copyGroupRoles()
    local ok, res = pcall(function()
        return game:HttpGet("https://groups.roblox.com/v1/groups/" .. tostring(Config.StaffGroup) .. "/roles")
    end)
    local ok2, data = false, nil
    if ok then ok2, data = pcall(function() return HttpService:JSONDecode(res) end) end
    if not (ok2 and type(data) == "table" and type(data.roles) == "table") then
        setStatus(tr("st_staff_fail"))
        return
    end
    local lines = {}
    for _, r in ipairs(data.roles) do
        lines[#lines + 1] = string.format("%s (rank %s)", tostring(r.name), tostring(r.rank))
    end
    local text = table.concat(lines, "\n")
    if setclipboard then pcall(setclipboard, text) end
    setStatus(tr("st_staff_roles", #lines))
    rawPrint("[Levian Hub] group roles:\n" .. text)
end
    return { auto = autoStaffHop, roles = copyGroupRoles }
end)()

---------------------------- feature switch ----------------------------
local didReport = { Take = true, Serve = true, Wash = true, Drink = true, Cook = true, CleanUp = true, Garbage = true, Event = true, Gift = true }

local function setFeature(key, bodyFn, on)
    if on and Active[key] then return end
    Active[key] = on
    State[key] = on
    if on then
        if key == "Take" then lastTake = 0 end
        if key == "Event" or key == "Buy" or key == "BuyAll" or key == "FurnBuy" or key == "FurnBuyAll" then snapshotStopText() end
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
        if key == "Cook" then
            -- safeguard: Extension 3 must be open. A locked one switches the toggle back off (the saved setting stays)
            CookMod.cache = nil
            local st, why = CookMod.get()
            if st == "locked" then
                Active[key] = false
                State[key] = false
                logLine("COOK refused: " .. why, true)
                setStatus(tr("st_cook_locked", Config.CookExtension, why))
                notify({ Title = tr("cook"), Desc = tr("st_cook_locked", Config.CookExtension, why), ShowTime = 6 })
                if Toggles[key] and Toggles[key].SetValue then
                    local was = Persist.restoring
                    Persist.restoring = true
                    pcall(Toggles[key].SetValue, false)
                    Persist.restoring = was
                end
                return
            end
            CookMod.lastNote, CookMod.fails, CookMod.nextTry = nil, 0, 0
        end
        if Area.keyCat[key] then task.spawn(function() pcall(Area.scan, Area.keyCat[key]) end) end -- count every spot first
        startLoop(key, bodyFn)
    else
        Run[key] = Run[key] + 1
        if key == "Garbage" then GarbageCarry = false end
    end
end

------------------------------ UI ------------------------------
local Main = Library.CreateMain({ Title = "Levian Hub | Karinderya" })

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
Toggles["Staff"] = AboutSec.CreateToggle({ Title = tr("staff"), Desc = tr("staff_d"), Default = false }, function(on)
    Persist.rec("Staff", on)
    setFeature("Staff", StaffMod.auto, on)
end)
AboutSec.CreateButton({ Title = tr("staff_roles") }, function() task.spawn(StaffMod.roles) end)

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
        Persist.rec(key, on)
        setFeature(key, fn, on)
    end)
end

Toggles.Farm = Sec.CreateToggle({ Title = tr("farm"), Desc = tr("farm_d"), Default = false }, function(on)
    Persist.rec("Farm", on)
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
addToggle(Sec, "Drink", "drink", "drink_d", autoDrink)
addToggle(Sec, "Cook", "cook", "cook_d", CookMod.run)
addToggle(Sec, "Wash", "wash", "wash_d", autoWash)
addToggle(Sec, "CleanUp", "clean", "clean_d", autoCleanUp)
addToggle(Sec, "Garbage", "garbage", "garbage_d", autoGarbage)
addToggle(Sec, "Thief", "thief", "thief_d", autoThief)

-- ===== Event =====
local EventPage = Main.CreatePage({ Title = tr("event") })
local EventSec = EventPage.CreateSection({ Title = tr("event_group") })
addToggle(EventSec, "Event", "ev_toggle", "ev_d", autoEvent)
addToggle(EventSec, "Gift", "gift", "gift_d", autoGift)
addToggle(EventSec, "Angpao", "angpao", "angpao_d", autoAngpao)

-- ===== Shop =====
local ShopPage = Main.CreatePage({ Title = tr("shop") })
local ShopSec = ShopPage.CreateSection({ Title = tr("shop_items") })

ShopDD = ShopSec.CreateDropdown({
    Title = tr("shop_pick"),
    List = allItemNames(),
    Multi = true,
    Search = true,
    Default = (#Persist.data.shop > 0) and Persist.data.shop or nil,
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
    Persist.recList("shop", ShopSelected)
end)

ShopSec.CreateButton({ Title = tr("refresh_items") }, function() refreshShopItems() end)

ShopSec.CreateSlider({ Title = tr("amount"), Min = 1, Max = 100, Default = tonumber(Persist.data.shopAmount) or 1 }, function(v)
    ShopAmount = math.max(1, math.floor(tonumber(v) or 1))
    Persist.rec2("shopAmount", ShopAmount)
end)

addToggle(ShopSec, "Buy", "autobuy", "autobuy_d", autoBuy)
addToggle(ShopSec, "BuyAll", "buyall", "buyall_d", autoBuyAll)

-- ===== Shop Furniture (own group on the Shop page, under Shop Items) =====
local FurnSec = ShopPage.CreateSection({ Title = tr("furn_sec") })

FurnSec.CreateDropdown({
    Title = tr("furn_pick"),
    List = FurnList,
    Multi = true,
    Search = true,
    Default = (#Persist.data.furn > 0) and Persist.data.furn or nil,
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
    Persist.recList("furn", FurnSelected)
end)

FurnSec.CreateSlider({ Title = tr("furn_amount"), Min = 1, Max = 10, Default = tonumber(Persist.data.furnAmount) or 1 }, function(v)
    FurnAmount = math.max(1, math.floor(tonumber(v) or 1))
    Persist.rec2("furnAmount", FurnAmount)
end)

addToggle(FurnSec, "FurnBuy", "furn_ab", "furn_ab_d", autoFurnBuy)
addToggle(FurnSec, "FurnBuyAll", "furn_all", "furn_all_d", autoFurnBuyAll)

-- ===== Settings =====
do
    local SetSec = Main.CreatePage({ Title = tr("settings") }).CreateSection({ Title = tr("settings") })
    SetSec.CreateToggle({ Title = tr("autoexec"), Desc = tr("autoexec_d"), Default = Persist.data.autoExec == true }, function(on)
        Persist.rec2("autoExec", on)
        if on then Persist.queueAuto(not Persist.loading) else Persist.clearAuto() end
    end)
    Config.AimCamera = Persist.data.aimCam ~= false
    SetSec.CreateToggle({ Title = tr("aimcam"), Desc = tr("aimcam_d"), Default = Config.AimCamera }, function(on)
        Config.AimCamera = on and true or false
        Persist.rec2("aimCam", Config.AimCamera)
    end)
    Config.ReachAll = Persist.data.reachAll ~= false
    SetSec.CreateToggle({ Title = tr("reach"), Desc = tr("reach_d"), Default = Config.ReachAll }, function(on)
        Config.ReachAll = on and true or false
        Persist.rec2("reachAll", Config.ReachAll)
    end)
    SetSec.CreateToggle({ Title = tr("automin"), Desc = tr("automin_d"), Default = Persist.data.autoMin == true }, function(on)
        Persist.rec2("autoMin", on)
    end)
    SetSec.CreateLabel({ Title = Persist.canSave and tr("save_info", Persist.path()) or tr("save_none") })
end

-- switches the saved toggles back on (Staff right away, the rest once your restaurant is found)
function Persist.restore()
    local n = 0
    local function setOn(key)
        if Persist.data.toggles[key] and Toggles[key] and Toggles[key].SetValue and not State[key] then
            Persist.restoring = true
            pcall(Toggles[key].SetValue, true)
            Persist.restoring = false
            n = n + 1
            task.wait(0.3)
        end
    end
    task.spawn(function()
        if not game:IsLoaded() then game.Loaded:Wait() end
        task.wait(1)
        setOn("Staff")
        local t0 = os.clock()
        while os.clock() - t0 < Config.RestoreWait do
            local ok, r = pcall(restaurantOf, Target)
            if ok and r and getHRP() then break end
            task.wait(1)
        end
        local d = Persist.data.toggles
        if d.Farm and d.Take and d.Serve and d.Wash then setOn("Farm") end
        for _, key in ipairs(Keys) do
            if key ~= "Farm" and key ~= "Staff" then setOn(key) end
        end
        if n > 0 then notify({ Title = "Levian Hub", Desc = tr("restored", n), ShowTime = 3 }) end
    end)
end

-- ===== Anti AFK =====
if Config.AntiAFK then
    pcall(function()
        local VU = game:GetService("VirtualUser")
        LocalPlayer.Idled:Connect(function()
            pcall(function()
                VU:CaptureController()
                VU:ClickButton2(Vector2.new(0, 0))
            end)
        end)
    end)
end

Persist.loading = false
Persist.restore()
if Persist.data.autoMin == true then
    task.delay(0.6, function() pcall(Main.SetVisible, false) end)
end

notify({ Title = "Levian Hub", Desc = tr("loaded"), ShowTime = 3 })
