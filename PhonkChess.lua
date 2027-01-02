-- Levian Hub | Phonk Chess (PhonkChess.lua)
-- Auto Play dan Hint untuk Phonk Chess[New Pieces!] (PlaceId 98440368952605) memakai LevianUI. discord.gg/Mc2YpMT2cF
-- Cara kerja (berdasarkan hasil ChessScan v3):
--   * Server mengirim event ReplicatedStorage.ChessBattle "start" (id, color) dan "move" (a, b, id, state).
--     state berisi posisi penuh: pos (kotak -> "wr", "bp", ...), side, rights, ep, half, ply. Posisi dibaca dari sini.
--   * Langkah terbaik dihitung engine catur yang ada di dalam file ini (bukan engine game).
--   * Langkah dikirim seperti langkah manual: ChessBattle:FireServer("move", id, ply, dari, ke, promosi).
--     ply = jumlah langkah yang sudah dimainkan. Tiap cara diverifikasi lewat event "move" berikutnya.
--   * Kalau script dijalankan di tengah game, posisi dan id diambil dari memori game (getgc) sebagai cadangan.
-- Catatan kerja (tanpa UI): getgenv().LevianPhonkChess_Debug() mengembalikan { status = ..., log = ... }.

local UI_URL = "https://raw.githubusercontent.com/PanX77/Levian/refs/heads/main/LevianUI.lua"
local SCRIPT_URL = "https://raw.githubusercontent.com/PanX77/Levian/refs/heads/main/PhonkChess.lua"
local DISCORD = "https://discord.gg/Mc2YpMT2cF"
local VERSION = "1.0.1"

local env = getgenv()

-- menjalankan ulang script = instansi lama dimatikan dulu
if type(env.LevianPhonkChess_Cleanup) == "function" then
	pcall(env.LevianPhonkChess_Cleanup)
end

repeat
	task.wait()
until game:IsLoaded()

local Library = loadstring(game:HttpGet(UI_URL))()

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local LP = Players.LocalPlayer

-- ===== ENGINE BEGIN =====
local Engine = (function()
	local band, bxor, rshift, lshift = bit32.band, bit32.bxor, bit32.rshift, bit32.lshift
	local abs = math.abs

	local OFF = 7
	local PAWN, KNIGHT, BISHOP, ROOK, QUEEN, KING = 1, 2, 3, 4, 5, 6
	local MATE, INF = 30000, 32000
	local MAXPLY = 96

	local E = {}
	E.clock = os.clock
	E.yield = nil -- function called now and then during a long search

	-- valid squares: a1 = 22 ... h8 = 99 (10 wide mailbox, 120 cells)
	local SQS = {}
	for r = 0, 7 do
		for f = 0, 7 do
			SQS[#SQS + 1] = 22 + r * 10 + f
		end
	end

	local board = table.create(120, OFF)
	for i = 1, 64 do
		board[SQS[i]] = 0
	end
	local side = 1 -- 1 white, -1 black
	local castle, ep, half = 15, 0, 0
	local kingAt = { 26, 96 } -- [1] white king, [2] black king
	local sp = 0
	local uMove, uCap, uCastle, uEp, uHalf, uH1, uH2 = {}, {}, {}, {}, {}, {}, {}
	local h1, h2 = 0, 0

	local CASTLE_MASK = table.create(120, 15)
	CASTLE_MASK[26], CASTLE_MASK[22], CASTLE_MASK[29] = 12, 13, 14
	CASTLE_MASK[96], CASTLE_MASK[92], CASTLE_MASK[99] = 3, 7, 11

	-- zobrist keys (fixed seed so everything is repeatable)
	local seed = 2463534242
	local function rnd()
		seed = bxor(seed, lshift(seed, 13))
		seed = bxor(seed, rshift(seed, 17))
		seed = bxor(seed, lshift(seed, 5))
		return seed
	end
	local ROW = table.create(120, 0)
	local Z1, Z2 = table.create(13, ROW), table.create(13, ROW)
	for p = -6, 6 do
		if p ~= 0 then
			local a, b = table.create(120, 0), table.create(120, 0)
			for i = 1, 64 do
				a[SQS[i]], b[SQS[i]] = rnd(), rnd()
			end
			Z1[p], Z2[p] = a, b
		end
	end
	local ZS1, ZS2 = rnd(), rnd()
	local ZC1, ZC2, ZE1, ZE2 = table.create(16, 0), table.create(16, 0), table.create(120, 0), table.create(120, 0)
	for i = 0, 15 do
		ZC1[i], ZC2[i] = rnd(), rnd()
	end
	for i = 1, 64 do
		ZE1[SQS[i]], ZE2[SQS[i]] = rnd(), rnd()
	end

	local function computeHash()
		local a, b = 0, 0
		for i = 1, 64 do
			local sq = SQS[i]
			local p = board[sq]
			if p ~= 0 then
				a = bxor(a, Z1[p][sq])
				b = bxor(b, Z2[p][sq])
			end
		end
		if side == -1 then
			a = bxor(a, ZS1)
			b = bxor(b, ZS2)
		end
		a = bxor(a, ZC1[castle])
		b = bxor(b, ZC2[castle])
		if ep ~= 0 then
			a = bxor(a, ZE1[ep])
			b = bxor(b, ZE2[ep])
		end
		return a, b
	end

	local KNIGHT_OFF = { 21, 19, 12, 8, -8, -12, -19, -21 }
	local KING_OFF = { 1, -1, 10, -10, 9, 11, -9, -11 }
	local BISHOP_DIR = { 9, 11, -9, -11 }
	local ROOK_DIR = { 1, -1, 10, -10 }

	local function isAttacked(sq, by)
		-- pawns
		if by == 1 then
			if board[sq - 9] == 1 or board[sq - 11] == 1 then
				return true
			end
		else
			if board[sq + 9] == -1 or board[sq + 11] == -1 then
				return true
			end
		end
		local n, k = KNIGHT * by, KING * by
		for i = 1, 8 do
			if board[sq + KNIGHT_OFF[i]] == n then
				return true
			end
			if board[sq + KING_OFF[i]] == k then
				return true
			end
		end
		local b, r, q = BISHOP * by, ROOK * by, QUEEN * by
		for i = 1, 4 do
			local d = BISHOP_DIR[i]
			local t = sq + d
			local p = board[t]
			while p == 0 do
				t = t + d
				p = board[t]
			end
			if p == b or p == q then
				return true
			end
			d = ROOK_DIR[i]
			t = sq + d
			p = board[t]
			while p == 0 do
				t = t + d
				p = board[t]
			end
			if p == r or p == q then
				return true
			end
		end
		return false
	end

	-- move = from + to * 128 + promo * 16384 + flag * 131072
	-- flag: 1 double push, 2 en passant, 3 castle king side, 4 castle queen side
	local function gen(list, capsOnly)
		local n = 0
		local s = side
		for i = 1, 64 do
			local from = SQS[i]
			local p = board[from]
			if p * s > 0 then
				local t = p * s
				if t == PAWN then
					local fwd = 10 * s
					local promoting = (s == 1 and from >= 82) or (s == -1 and from <= 39)
					local start = (s == 1 and from <= 39) or (s == -1 and from >= 82)
					local to = from + fwd
					if board[to] == 0 then
						if promoting then
							for pr = QUEEN, KNIGHT, -1 do
								n = n + 1
								list[n] = from + to * 128 + pr * 16384
							end
						elseif not capsOnly then
							n = n + 1
							list[n] = from + to * 128
							if start and board[to + fwd] == 0 then
								n = n + 1
								list[n] = from + (to + fwd) * 128 + 131072
							end
						end
					end
					for j = -1, 1, 2 do
						local c = to + j
						local tc = board[c]
						if tc ~= OFF and tc * s < 0 then
							if promoting then
								for pr = QUEEN, KNIGHT, -1 do
									n = n + 1
									list[n] = from + c * 128 + pr * 16384
								end
							else
								n = n + 1
								list[n] = from + c * 128
							end
						elseif c == ep and tc == 0 then
							n = n + 1
							list[n] = from + c * 128 + 2 * 131072
						end
					end
				elseif t == KNIGHT or t == KING then
					local offs = t == KNIGHT and KNIGHT_OFF or KING_OFF
					for j = 1, 8 do
						local to = from + offs[j]
						local tc = board[to]
						if tc == 0 then
							if not capsOnly then
								n = n + 1
								list[n] = from + to * 128
							end
						elseif tc ~= OFF and tc * s < 0 then
							n = n + 1
							list[n] = from + to * 128
						end
					end
					if t == KING and not capsOnly then
						if s == 1 and from == 26 then
							if band(castle, 1) ~= 0 and board[27] == 0 and board[28] == 0 and board[29] == ROOK
								and not isAttacked(26, -1) and not isAttacked(27, -1) and not isAttacked(28, -1) then
								n = n + 1
								list[n] = 26 + 28 * 128 + 3 * 131072
							end
							if band(castle, 2) ~= 0 and board[25] == 0 and board[24] == 0 and board[23] == 0 and board[22] == ROOK
								and not isAttacked(26, -1) and not isAttacked(25, -1) and not isAttacked(24, -1) then
								n = n + 1
								list[n] = 26 + 24 * 128 + 4 * 131072
							end
						elseif s == -1 and from == 96 then
							if band(castle, 4) ~= 0 and board[97] == 0 and board[98] == 0 and board[99] == -ROOK
								and not isAttacked(96, 1) and not isAttacked(97, 1) and not isAttacked(98, 1) then
								n = n + 1
								list[n] = 96 + 98 * 128 + 3 * 131072
							end
							if band(castle, 8) ~= 0 and board[95] == 0 and board[94] == 0 and board[93] == 0 and board[92] == -ROOK
								and not isAttacked(96, 1) and not isAttacked(95, 1) and not isAttacked(94, 1) then
								n = n + 1
								list[n] = 96 + 94 * 128 + 4 * 131072
							end
						end
					end
				else
					local dirs = t == BISHOP and BISHOP_DIR or ROOK_DIR
					local nd = 4
					for j = 1, (t == QUEEN) and 8 or nd do
						local d
						if t == QUEEN then
							d = j <= 4 and BISHOP_DIR[j] or ROOK_DIR[j - 4]
						else
							d = dirs[j]
						end
						local to = from + d
						local tc = board[to]
						while tc == 0 do
							if not capsOnly then
								n = n + 1
								list[n] = from + to * 128
							end
							to = to + d
							tc = board[to]
						end
						if tc ~= OFF and tc * s < 0 then
							n = n + 1
							list[n] = from + to * 128
						end
					end
				end
			end
		end
		return n
	end

	local function make(m)
		local from = band(m, 127)
		local to = band(rshift(m, 7), 127)
		local promo = band(rshift(m, 14), 7)
		local flag = rshift(m, 17)
		local p = board[from]
		local cap = board[to]
		sp = sp + 1
		uMove[sp], uCap[sp], uCastle[sp], uEp[sp], uHalf[sp], uH1[sp], uH2[sp] = m, cap, castle, ep, half, h1, h2
		local a, b = h1, h2
		if ep ~= 0 then
			a = bxor(a, ZE1[ep])
			b = bxor(b, ZE2[ep])
		end
		a = bxor(a, ZC1[castle])
		b = bxor(b, ZC2[castle])
		board[from] = 0
		a = bxor(a, Z1[p][from])
		b = bxor(b, Z2[p][from])
		if cap ~= 0 then
			a = bxor(a, Z1[cap][to])
			b = bxor(b, Z2[cap][to])
		end
		local placed = p
		if promo ~= 0 then
			placed = promo * side
		end
		board[to] = placed
		a = bxor(a, Z1[placed][to])
		b = bxor(b, Z2[placed][to])
		local ci = side == 1 and 1 or 2
		if p == KING * side then
			kingAt[ci] = to
		end
		if flag == 2 then
			local csq = to - 10 * side
			local cp = board[csq]
			uCap[sp] = cp
			board[csq] = 0
			a = bxor(a, Z1[cp][csq])
			b = bxor(b, Z2[cp][csq])
		elseif flag == 3 then
			local rf, rt = to + 1, to - 1
			local rp = board[rf]
			board[rf], board[rt] = 0, rp
			a = bxor(a, Z1[rp][rf], Z1[rp][rt])
			b = bxor(b, Z2[rp][rf], Z2[rp][rt])
		elseif flag == 4 then
			local rf, rt = to - 2, to + 1
			local rp = board[rf]
			board[rf], board[rt] = 0, rp
			a = bxor(a, Z1[rp][rf], Z1[rp][rt])
			b = bxor(b, Z2[rp][rf], Z2[rp][rt])
		end
		if flag == 1 then
			ep = from + 10 * side
		else
			ep = 0
		end
		if p == PAWN * side or cap ~= 0 or flag == 2 then
			half = 0
		else
			half = half + 1
		end
		castle = band(castle, CASTLE_MASK[from], CASTLE_MASK[to])
		a = bxor(a, ZC1[castle])
		b = bxor(b, ZC2[castle])
		if ep ~= 0 then
			a = bxor(a, ZE1[ep])
			b = bxor(b, ZE2[ep])
		end
		a = bxor(a, ZS1)
		b = bxor(b, ZS2)
		h1, h2 = a, b
		side = -side
		-- the side that just moved must not be in check
		if isAttacked(kingAt[ci], side) then
			-- take the move back
			side = -side
			board[from] = p
			board[to] = cap
			if flag == 2 then
				board[to] = 0
				board[to - 10 * side] = uCap[sp]
			elseif flag == 3 then
				board[to + 1] = board[to - 1]
				board[to - 1] = 0
			elseif flag == 4 then
				board[to - 2] = board[to + 1]
				board[to + 1] = 0
			end
			if p == KING * side then
				kingAt[ci] = from
			end
			castle, ep, half, h1, h2 = uCastle[sp], uEp[sp], uHalf[sp], uH1[sp], uH2[sp]
			sp = sp - 1
			return false
		end
		return true
	end

	local function unmake()
		local m = uMove[sp]
		side = -side
		local from = band(m, 127)
		local to = band(rshift(m, 7), 127)
		local promo = band(rshift(m, 14), 7)
		local flag = rshift(m, 17)
		local p = board[to]
		if promo ~= 0 then
			p = PAWN * side
		end
		board[from] = p
		if flag == 2 then
			board[to] = 0
			board[to - 10 * side] = uCap[sp]
		else
			board[to] = uCap[sp]
			if flag == 3 then
				board[to + 1] = board[to - 1]
				board[to - 1] = 0
			elseif flag == 4 then
				board[to - 2] = board[to + 1]
				board[to + 1] = 0
			end
		end
		if p == KING * side then
			kingAt[side == 1 and 1 or 2] = from
		end
		castle, ep, half, h1, h2 = uCastle[sp], uEp[sp], uHalf[sp], uH1[sp], uH2[sp]
		sp = sp - 1
	end

	local function makeNull()
		sp = sp + 1
		uMove[sp], uCap[sp], uCastle[sp], uEp[sp], uHalf[sp], uH1[sp], uH2[sp] = 0, 0, castle, ep, half, h1, h2
		if ep ~= 0 then
			h1, h2 = bxor(h1, ZE1[ep]), bxor(h2, ZE2[ep])
		end
		ep = 0
		h1, h2 = bxor(h1, ZS1), bxor(h2, ZS2)
		half = half + 1
		side = -side
	end

	local function unmakeNull()
		side = -side
		castle, ep, half, h1, h2 = uCastle[sp], uEp[sp], uHalf[sp], uH1[sp], uH2[sp]
		sp = sp - 1
	end

	----------------------------------------------------------------
	-- evaluation (simplified evaluation function, tapered king)
	----------------------------------------------------------------
	local PST = {
		[1] = {
			0, 0, 0, 0, 0, 0, 0, 0,
			50, 50, 50, 50, 50, 50, 50, 50,
			10, 10, 20, 30, 30, 20, 10, 10,
			5, 5, 10, 25, 25, 10, 5, 5,
			0, 0, 0, 20, 20, 0, 0, 0,
			5, -5, -10, 0, 0, -10, -5, 5,
			5, 10, 10, -20, -20, 10, 10, 5,
			0, 0, 0, 0, 0, 0, 0, 0,
		},
		[2] = {
			-50, -40, -30, -30, -30, -30, -40, -50,
			-40, -20, 0, 0, 0, 0, -20, -40,
			-30, 0, 10, 15, 15, 10, 0, -30,
			-30, 5, 15, 20, 20, 15, 5, -30,
			-30, 0, 15, 20, 20, 15, 0, -30,
			-30, 5, 10, 15, 15, 10, 5, -30,
			-40, -20, 0, 5, 5, 0, -20, -40,
			-50, -40, -30, -30, -30, -30, -40, -50,
		},
		[3] = {
			-20, -10, -10, -10, -10, -10, -10, -20,
			-10, 0, 0, 0, 0, 0, 0, -10,
			-10, 0, 5, 10, 10, 5, 0, -10,
			-10, 5, 5, 10, 10, 5, 5, -10,
			-10, 0, 10, 10, 10, 10, 0, -10,
			-10, 10, 10, 10, 10, 10, 10, -10,
			-10, 5, 0, 0, 0, 0, 5, -10,
			-20, -10, -10, -10, -10, -10, -10, -20,
		},
		[4] = {
			0, 0, 0, 0, 0, 0, 0, 0,
			5, 10, 10, 10, 10, 10, 10, 5,
			-5, 0, 0, 0, 0, 0, 0, -5,
			-5, 0, 0, 0, 0, 0, 0, -5,
			-5, 0, 0, 0, 0, 0, 0, -5,
			-5, 0, 0, 0, 0, 0, 0, -5,
			-5, 0, 0, 0, 0, 0, 0, -5,
			0, 0, 0, 5, 5, 0, 0, 0,
		},
		[5] = {
			-20, -10, -10, -5, -5, -10, -10, -20,
			-10, 0, 0, 0, 0, 0, 0, -10,
			-10, 0, 5, 5, 5, 5, 0, -10,
			-5, 0, 5, 5, 5, 5, 0, -5,
			0, 0, 5, 5, 5, 5, 0, -5,
			-10, 5, 5, 5, 5, 5, 0, -10,
			-10, 0, 5, 0, 0, 0, 0, -10,
			-20, -10, -10, -5, -5, -10, -10, -20,
		},
		[6] = {
			-30, -40, -40, -50, -50, -40, -40, -30,
			-30, -40, -40, -50, -50, -40, -40, -30,
			-30, -40, -40, -50, -50, -40, -40, -30,
			-30, -40, -40, -50, -50, -40, -40, -30,
			-20, -30, -30, -40, -40, -30, -30, -20,
			-10, -20, -20, -20, -20, -20, -20, -10,
			20, 20, 0, 0, 0, 0, 20, 20,
			20, 30, 10, 0, 0, 10, 30, 20,
		},
	}
	local KING_EG = {
		-50, -40, -30, -20, -20, -30, -40, -50,
		-30, -20, -10, 0, 0, -10, -20, -30,
		-30, -10, 20, 30, 30, 20, -10, -30,
		-30, -10, 30, 40, 40, 30, -10, -30,
		-30, -10, 30, 40, 40, 30, -10, -30,
		-30, -10, 20, 30, 30, 20, -10, -30,
		-30, -30, 0, 0, 0, 0, -30, -30,
		-50, -30, -30, -30, -30, -30, -30, -50,
	}
	local VALUE = { 100, 320, 330, 500, 900, 0 }
	local PHASE_W = { 0, 1, 1, 2, 4, 0 }
	-- TMG[p + 7][sq] / TEG[p + 7][sq]: value of piece p (signed) on sq, white point of view
	local TMG, TEG, PH = {}, {}, {}
	for p = -6, 6 do
		if p ~= 0 then
			local t = abs(p)
			local mg, eg = table.create(120, 0), table.create(120, 0)
			for i = 1, 64 do
				local sq = SQS[i]
				local f = (sq - 22) % 10
				local r = (sq - 22) // 10
				local idx = p > 0 and ((7 - r) * 8 + f + 1) or (r * 8 + f + 1)
				local a = VALUE[t] + PST[t][idx]
				local b = VALUE[t] + (t == KING and KING_EG[idx] or PST[t][idx])
				if p < 0 then
					a, b = -a, -b
				end
				mg[sq], eg[sq] = a, b
			end
			TMG[p + 7], TEG[p + 7] = mg, eg
			PH[p + 7] = PHASE_W[t]
		end
	end

	local function evaluate()
		local mg, eg, phase = 0, 0, 0
		local wb, bb, minors, heavy = 0, 0, 0, false
		for i = 1, 64 do
			local sq = SQS[i]
			local p = board[sq]
			if p ~= 0 then
				local k = p + 7
				mg = mg + TMG[k][sq]
				eg = eg + TEG[k][sq]
				phase = phase + PH[k]
				local t = p > 0 and p or -p
				if t == 3 then
					if p > 0 then
						wb = wb + 1
					else
						bb = bb + 1
					end
					minors = minors + 1
				elseif t == 2 then
					minors = minors + 1
				elseif t ~= 6 then
					heavy = true
				end
			end
		end
		if not heavy and minors <= 1 then
			return 0
		end
		if phase > 24 then
			phase = 24
		end
		local score = (mg * phase + eg * (24 - phase)) // 24
		if wb >= 2 then
			score = score + 30
		end
		if bb >= 2 then
			score = score - 30
		end
		if side == 1 then
			return score + 8
		end
		return -score + 8
	end

	----------------------------------------------------------------
	-- search
	----------------------------------------------------------------
	local TT_MASK = 65535
	local ttKey, ttMove, ttScore, ttMeta
	local function ttClear()
		local n = TT_MASK + 1
		ttKey, ttMove, ttScore, ttMeta = table.create(n, -1), table.create(n, 0), table.create(n, 0), table.create(n, 0)
	end

	local LISTS, SCORES = {}, {}
	local KILL1, KILL2 = table.create(MAXPLY + 2, 0), table.create(MAXPLY + 2, 0)
	local HIST = table.create(32768, 0)
	local nodes, deadline, stopped, abortFn, lastYield = 0, 0, false, nil, 0
	local clockFn = os.clock

	local function checkTime()
		local now = clockFn()
		if now >= deadline then
			stopped = true
			return
		end
		if abortFn and abortFn() then
			stopped = true
			return
		end
		if E.yield and now - lastYield > 0.035 then
			E.yield()
			lastYield = clockFn()
			if abortFn and abortFn() then
				stopped = true
			end
		end
	end

	local function orderScore(m, ttm, ply)
		if m == ttm then
			return 1000000
		end
		local to = band(rshift(m, 7), 127)
		local from = band(m, 127)
		local promo = band(rshift(m, 14), 7)
		local cap = board[to]
		local flag = rshift(m, 17)
		if cap ~= 0 or flag == 2 then
			local v = flag == 2 and 1 or abs(cap)
			return 100000 + v * 16 - abs(board[from])
		end
		if promo ~= 0 then
			return 90000 + promo
		end
		if m == KILL1[ply] then
			return 80000
		elseif m == KILL2[ply] then
			return 79999
		end
		return HIST[(side == 1 and 0 or 16384) + from * 128 + to] or 0
	end

	local function quiesce(alpha, beta, ply)
		nodes = nodes + 1
		if band(nodes, 2047) == 0 then
			checkTime()
		end
		if stopped then
			return 0
		end
		local stand = evaluate()
		if ply >= MAXPLY then
			return stand
		end
		if stand >= beta then
			return stand
		end
		if stand > alpha then
			alpha = stand
		end
		local list = LISTS[ply]
		if not list then
			list = {}
			LISTS[ply] = list
			SCORES[ply] = {}
		end
		local sc = SCORES[ply]
		local n = gen(list, true)
		for i = 1, n do
			sc[i] = orderScore(list[i], 0, ply)
		end
		for i = 1, n do
			local bi = i
			for j = i + 1, n do
				if sc[j] > sc[bi] then
					bi = j
				end
			end
			if bi ~= i then
				list[i], list[bi] = list[bi], list[i]
				sc[i], sc[bi] = sc[bi], sc[i]
			end
			local m = list[i]
			local promo = band(rshift(m, 14), 7)
			if promo == 0 or promo == QUEEN then
				if make(m) then
					local score = -quiesce(-beta, -alpha, ply + 1)
					unmake()
					if stopped then
						return 0
					end
					if score > stand then
						stand = score
						if score > alpha then
							alpha = score
							if alpha >= beta then
								return score
							end
						end
					end
				end
			end
		end
		return stand
	end

	local function hasPieces()
		local s = side
		for i = 1, 64 do
			local p = board[SQS[i]] * s
			if p >= 2 and p <= 5 then
				return true
			end
		end
		return false
	end

	local function negamax(depth, alpha, beta, ply, canNull)
		nodes = nodes + 1
		if band(nodes, 2047) == 0 then
			checkTime()
		end
		if stopped then
			return 0
		end
		if half >= 100 then
			return 0
		end
		do -- repetition: same position with the same side to move
			local back = 2
			while back <= half do
				local idx = sp + 1 - back
				if idx < 1 then
					break
				end
				if uH1[idx] == h1 and uH2[idx] == h2 then
					return 0
				end
				back = back + 2
			end
		end
		local ci = side == 1 and 1 or 2
		local inCheck = isAttacked(kingAt[ci], -side)
		if inCheck then
			depth = depth + 1
		end
		if depth <= 0 then
			return quiesce(alpha, beta, ply)
		end
		if ply >= MAXPLY - 1 then
			return evaluate()
		end
		local alpha0 = alpha
		local idx = band(h1, TT_MASK) + 1
		local ttm = 0
		if ttKey[idx] == h2 then
			local meta = ttMeta[idx]
			ttm = ttMove[idx]
			if rshift(meta, 2) >= depth then
				local sc = ttScore[idx]
				if sc > MATE - 200 then
					sc = sc - ply
				elseif sc < -MATE + 200 then
					sc = sc + ply
				end
				local flag = band(meta, 3)
				if flag == 0 then
					return sc
				elseif flag == 1 then
					if sc >= beta then
						return sc
					end
				else
					if sc <= alpha then
						return sc
					end
				end
			end
		end
		-- null move pruning
		if canNull and not inCheck and depth >= 3 and beta < MATE - 200 and hasPieces() then
			if evaluate() >= beta then
				makeNull()
				local r = depth >= 6 and 3 or 2
				local score = -negamax(depth - 1 - r, -beta, -beta + 1, ply + 1, false)
				unmakeNull()
				if stopped then
					return 0
				end
				if score >= beta then
					return beta
				end
			end
		end
		local list = LISTS[ply]
		if not list then
			list = {}
			LISTS[ply] = list
			SCORES[ply] = {}
		end
		local sc = SCORES[ply]
		local n = gen(list, false)
		for i = 1, n do
			sc[i] = orderScore(list[i], ttm, ply)
		end
		local best, bestMove, legal = -INF, 0, 0
		for i = 1, n do
			local bi = i
			for j = i + 1, n do
				if sc[j] > sc[bi] then
					bi = j
				end
			end
			if bi ~= i then
				list[i], list[bi] = list[bi], list[i]
				sc[i], sc[bi] = sc[bi], sc[i]
			end
			local m = list[i]
			local promo = band(rshift(m, 14), 7)
			if promo == 0 or promo == QUEEN then
				local to = band(rshift(m, 7), 127)
				local isCap = board[to] ~= 0 or rshift(m, 17) == 2
				if make(m) then
					legal = legal + 1
					local score
					if legal == 1 then
						score = -negamax(depth - 1, -beta, -alpha, ply + 1, true)
					else
						local red = 0
						if depth >= 3 and legal > 4 and not isCap and promo == 0 and not inCheck then
							red = legal > 10 and 2 or 1
						end
						score = -negamax(depth - 1 - red, -alpha - 1, -alpha, ply + 1, true)
						if score > alpha and red > 0 then
							score = -negamax(depth - 1, -alpha - 1, -alpha, ply + 1, true)
						end
						if score > alpha and score < beta then
							score = -negamax(depth - 1, -beta, -alpha, ply + 1, true)
						end
					end
					unmake()
					if stopped then
						return 0
					end
					if score > best then
						best, bestMove = score, m
						if score > alpha then
							alpha = score
							if alpha >= beta then
								if not isCap and promo == 0 then
									if KILL1[ply] ~= m then
										KILL2[ply] = KILL1[ply]
										KILL1[ply] = m
									end
									local hk = (side == 1 and 0 or 16384) + band(m, 127) * 128 + to
									HIST[hk] = (HIST[hk] or 0) + depth * depth
									if HIST[hk] > 70000 then
										HIST[hk] = 70000
									end
								end
								break
							end
						end
					end
				end
			end
		end
		if legal == 0 then
			-- no legal move at all (the skipped under-promotions never matter here)
			if inCheck then
				return -MATE + ply
			end
			return 0
		end
		local flag = 0
		if best <= alpha0 then
			flag = 2
		elseif best >= beta then
			flag = 1
		end
		local st = best
		if st > MATE - 200 then
			st = st + ply
		elseif st < -MATE + 200 then
			st = st - ply
		end
		ttKey[idx], ttMove[idx], ttScore[idx], ttMeta[idx] = h2, bestMove, st, depth * 4 + flag
		return best
	end

	----------------------------------------------------------------
	-- public api
	----------------------------------------------------------------
	local FILES = "abcdefgh"
	local function sqName(sq)
		local f = (sq - 22) % 10
		local r = (sq - 22) // 10
		return string.sub(FILES, f + 1, f + 1) .. tostring(r + 1)
	end
	local function sqFromName(s)
		local f = string.find(FILES, string.sub(s, 1, 1), 1, true)
		local r = tonumber(string.sub(s, 2, 2))
		if not f or not r or r < 1 or r > 8 then
			return nil
		end
		return 22 + (r - 1) * 10 + (f - 1)
	end
	local PROMO_CH = { [2] = "n", [3] = "b", [4] = "r", [5] = "q" }
	local function moveName(m)
		local promo = band(rshift(m, 14), 7)
		return sqName(band(m, 127)) .. sqName(band(rshift(m, 7), 127)) .. (PROMO_CH[promo] or "")
	end

	local PIECE_FROM_CH = { p = 1, n = 2, b = 3, r = 4, q = 5, k = 6 }
	local CH_FROM_PIECE = { "p", "n", "b", "r", "q", "k" }

	function E.newGame()
		ttClear()
		for i = 1, 32768 do
			HIST[i] = 0
		end
		for i = 1, MAXPLY + 2 do
			KILL1[i], KILL2[i] = 0, 0
		end
	end

	function E.setFen(fen)
		if type(fen) ~= "string" then
			return false
		end
		local parts = {}
		for w in string.gmatch(fen, "%S+") do
			parts[#parts + 1] = w
		end
		if #parts < 2 then
			return false
		end
		local nb = table.create(120, OFF)
		for i = 1, 64 do
			nb[SQS[i]] = 0
		end
		local r, f = 7, 0
		local kings = { 0, 0 }
		for ch in string.gmatch(parts[1], ".") do
			if ch == "/" then
				if f ~= 8 then
					return false
				end
				r, f = r - 1, 0
				if r < 0 then
					return false
				end
			elseif string.match(ch, "%d") then
				f = f + tonumber(ch)
				if f > 8 then
					return false
				end
			else
				local t = PIECE_FROM_CH[string.lower(ch)]
				if not t or f > 7 then
					return false
				end
				local sq = 22 + r * 10 + f
				local sgn = (ch == string.upper(ch)) and 1 or -1
				nb[sq] = t * sgn
				if t == KING then
					local ci = sgn == 1 and 1 or 2
					if kings[ci] ~= 0 then
						return false
					end
					kings[ci] = sq
				end
				f = f + 1
			end
		end
		if r ~= 0 or f ~= 8 or kings[1] == 0 or kings[2] == 0 then
			return false
		end
		local stm = parts[2] == "b" and -1 or 1
		if parts[2] ~= "w" and parts[2] ~= "b" then
			return false
		end
		local cs = 0
		local cstr = parts[3] or "-"
		if string.find(cstr, "K", 1, true) and nb[26] == KING and nb[29] == ROOK then
			cs = cs + 1
		end
		if string.find(cstr, "Q", 1, true) and nb[26] == KING and nb[22] == ROOK then
			cs = cs + 2
		end
		if string.find(cstr, "k", 1, true) and nb[96] == -KING and nb[99] == -ROOK then
			cs = cs + 4
		end
		if string.find(cstr, "q", 1, true) and nb[96] == -KING and nb[92] == -ROOK then
			cs = cs + 8
		end
		local eps = 0
		if parts[4] and parts[4] ~= "-" then
			eps = sqFromName(parts[4]) or 0
		end
		for i = 1, 120 do
			board[i] = nb[i]
		end
		side, castle, ep = stm, cs, eps
		half = tonumber(parts[5]) or 0
		kingAt[1], kingAt[2] = kings[1], kings[2]
		sp = 0
		h1, h2 = computeHash()
		-- the opponent must not be in check (illegal position)
		if isAttacked(kingAt[stm == 1 and 2 or 1], stm) then
			return false
		end
		return true
	end

	E.START_FEN = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"

	function E.fen()
		local rows = {}
		for r = 7, 0, -1 do
			local row, empty = {}, 0
			for f = 0, 7 do
				local p = board[22 + r * 10 + f]
				if p == 0 then
					empty = empty + 1
				else
					if empty > 0 then
						row[#row + 1] = tostring(empty)
						empty = 0
					end
					local ch = CH_FROM_PIECE[abs(p)]
					row[#row + 1] = p > 0 and string.upper(ch) or ch
				end
			end
			if empty > 0 then
				row[#row + 1] = tostring(empty)
			end
			rows[#rows + 1] = table.concat(row)
		end
		local c = ""
		if band(castle, 1) ~= 0 then c = c .. "K" end
		if band(castle, 2) ~= 0 then c = c .. "Q" end
		if band(castle, 4) ~= 0 then c = c .. "k" end
		if band(castle, 8) ~= 0 then c = c .. "q" end
		if c == "" then
			c = "-"
		end
		return table.concat(rows, "/") .. " " .. (side == 1 and "w" or "b") .. " " .. c .. " " .. (ep ~= 0 and sqName(ep) or "-") .. " " .. half .. " " .. (1 + sp // 2)
	end

	function E.sideToMove()
		return side
	end

	function E.plies()
		return sp
	end

	local function legalList()
		local list = {}
		local n = gen(list, false)
		local out = {}
		for i = 1, n do
			local m = list[i]
			if make(m) then
				unmake()
				out[#out + 1] = m
			end
		end
		return out
	end

	function E.legalMoves()
		local out = {}
		for _, m in ipairs(legalList()) do
			out[#out + 1] = moveName(m)
		end
		return out
	end

	function E.inCheck()
		return isAttacked(kingAt[side == 1 and 1 or 2], -side)
	end

	function E.status()
		local moves = legalList()
		if #moves == 0 then
			return E.inCheck() and "checkmate" or "stalemate"
		end
		if half >= 100 then
			return "draw"
		end
		return "ongoing"
	end

	-- plays a move given as uci text; returns false when it is not legal here
	function E.play(uci)
		if type(uci) ~= "string" or #uci < 4 then
			return false
		end
		uci = string.lower(uci)
		local from, to = sqFromName(string.sub(uci, 1, 2)), sqFromName(string.sub(uci, 3, 4))
		if not from or not to then
			return false
		end
		local pc = string.sub(uci, 5, 5)
		local promo = 0
		if pc ~= "" then
			promo = PIECE_FROM_CH[pc] or -1
			if promo < 2 or promo > 5 then
				return false
			end
		end
		-- king takes own rook means castling
		if board[from] == KING * side and board[to] == ROOK * side then
			to = to > from and from + 2 or from - 2
		end
		for _, m in ipairs(legalList()) do
			if band(m, 127) == from and band(rshift(m, 7), 127) == to then
				local mp = band(rshift(m, 14), 7)
				if mp == promo or (mp == QUEEN and promo == 0) then
					return make(m)
				end
			end
		end
		return false
	end

	function E.undo()
		if sp > 0 then
			if uMove[sp] == 0 then
				unmakeNull()
			else
				unmake()
			end
			return true
		end
		return false
	end

	function E.perft(depth)
		if depth == 0 then
			return 1
		end
		local list = {}
		local n = gen(list, false)
		local total = 0
		for i = 1, n do
			if make(list[i]) then
				if depth == 1 then
					total = total + 1
				else
					total = total + E.perft(depth - 1)
				end
				unmake()
			end
		end
		return total
	end

	function E.hash()
		return h1, h2
	end

	-- names of all squares that hold a piece, e.g. { "a1", "e1", ... }
	function E.occupied()
		local out = {}
		for i = 1, 64 do
			if board[SQS[i]] ~= 0 then
				out[#out + 1] = sqName(SQS[i])
			end
		end
		return out
	end

	function E.hashOk()
		local a, b = computeHash()
		return a == h1 and b == h2
	end

	function E.pieceAt(name)
		local sq = sqFromName(name)
		if not sq then
			return nil
		end
		return board[sq]
	end

	-- search: opts.time (seconds), opts.depth (max), opts.abort (function returning true to stop)
	-- returns { uci, score, depth, nodes, time } or nil when there is no legal move
	function E.search(opts)
		opts = opts or {}
		if not ttKey then
			ttClear()
		end
		clockFn = E.clock
		local startT = clockFn()
		local limit = opts.time or 1
		deadline = startT + limit
		abortFn = opts.abort
		stopped = false
		nodes = 0
		lastYield = startT
		local maxDepth = opts.depth or 64
		for i = 1, MAXPLY + 2 do
			KILL1[i], KILL2[i] = 0, 0
		end
		for i = 1, 32768 do
			HIST[i] = HIST[i] // 2
		end
		local roots = {}
		for _, m in ipairs(legalList()) do
			local promo = band(rshift(m, 14), 7)
			if promo == 0 or promo == QUEEN then
				roots[#roots + 1] = m
			end
		end
		if #roots == 0 then
			return nil
		end
		local res = { uci = moveName(roots[1]), score = 0, depth = 0, nodes = 0, time = 0 }
		if #roots == 1 then
			res.time = clockFn() - startT
			return res
		end
		local rootScores = {}
		local ci = side == 1 and 1 or 2
		local inCheck = isAttacked(kingAt[ci], -side)
		for depth = 1, maxDepth do
			-- order: previous best first, then by previous scores
			table.sort(roots, function(a, b)
				local sa, sb = rootScores[a] or -INF, rootScores[b] or -INF
				if sa ~= sb then
					return sa > sb
				end
				return a < b
			end)
			local alpha, beta = -INF, INF
			local iterBest, iterScore = 0, -INF
			local done = true
			for i = 1, #roots do
				local m = roots[i]
				local to = band(rshift(m, 7), 127)
				local isCap = board[to] ~= 0 or rshift(m, 17) == 2
				local promo = band(rshift(m, 14), 7)
				if make(m) then
					local score
					if i == 1 then
						score = -negamax(depth - 1, -beta, -alpha, 1, true)
					else
						local red = 0
						if depth >= 3 and i > 6 and not isCap and promo == 0 and not inCheck then
							red = 1
						end
						score = -negamax(depth - 1 - red, -alpha - 1, -alpha, 1, true)
						if score > alpha and red > 0 then
							score = -negamax(depth - 1, -alpha - 1, -alpha, 1, true)
						end
						if score > alpha and score < beta then
							score = -negamax(depth - 1, -beta, -alpha, 1, true)
						end
					end
					unmake()
					if stopped then
						done = false
						break
					end
					rootScores[m] = score
					if score > iterScore then
						iterScore, iterBest = score, m
						if score > alpha then
							alpha = score
						end
					end
				end
			end
			if not done then
				-- an unfinished iteration still counts when it already found a move better than the old best
				break
			end
			res.uci, res.score, res.depth = moveName(iterBest), iterScore, depth
			-- keep the best move first next time
			rootScores[iterBest] = INF
			if iterScore > MATE - 100 or iterScore < -MATE + 100 then
				break
			end
			local used = clockFn() - startT
			if used > limit * 0.45 then
				break
			end
		end
		res.nodes = nodes
		res.time = clockFn() - startT
		stopped = false
		return res
	end

	E.newGame()
	E.setFen(E.START_FEN)
	return E
end)()
-- ===== ENGINE END =====

----------------------------------------------------------------------
-- State and settings
----------------------------------------------------------------------
local alive = true
local conns = {}
local Main = nil
local autoToggle = nil

local S = { autoPlay = false, hint = false, thinkTime = 1.5, strength = "Maximum", delay = "Off" }
local STRENGTH_LIST = { "Maximum", "Strong", "Medium", "Casual" }
local STRENGTH_DEPTH = { Maximum = 64, Strong = 6, Medium = 4, Casual = 2 }
local DELAY_LIST = { "Off", "Short", "Medium", "Long" }
local DELAY_RANGE = { Off = { 0, 0 }, Short = { 0.4, 1.2 }, Medium = { 1, 2.6 }, Long = { 2, 5 } }
local MAX_FAILS = 3

local REMOTE_NAME = "ChessBattle"
local GUI_NAME = "ForkStudy"

local LOG, LOG_MAX = {}, 200
local startClock = os.clock()
local function log(msg)
	LOG[#LOG + 1] = string.format("[%6.1f] %s", os.clock() - startClock, tostring(msg))
	if #LOG > LOG_MAX then
		table.remove(LOG, 1)
	end
end
local loggedOnce = {}
local function logOnce(key, msg)
	if not loggedOnce[key] then
		loggedOnce[key] = true
		log(msg or key)
	end
end

local function notify(title, desc, t)
	pcall(function()
		Library.CreateNoti({ Title = title, Desc = desc, ShowTime = t or 4 })
	end)
end

local function track(c)
	conns[#conns + 1] = c
	return c
end

local statusText = ""
local function setStatus(t)
	statusText = t
end

----------------------------------------------------------------------
-- Reading the game: positions come from the server events
----------------------------------------------------------------------
local FILES = "abcdefgh"

local function normColor(c)
	if type(c) ~= "string" then
		return nil
	end
	local x = string.sub(string.lower(c), 1, 1)
	if x == "w" or x == "b" then
		return x
	end
	return nil
end

-- the state table the server sends with every move -> a clean copy, or nil plus the reason
local function parseState(raw)
	if type(raw) ~= "table" or type(raw.pos) ~= "table" then
		return nil, "no position"
	end
	local pos, wk, bk = {}, 0, 0
	for sq, code in pairs(raw.pos) do
		if type(sq) ~= "string" or type(code) ~= "string" or not string.match(sq, "^[a-h][1-8]$") or not string.match(code, "^[wb][pnbrqk]$") then
			return nil, "bad piece entry"
		end
		pos[sq] = code
		if code == "wk" then
			wk = wk + 1
		elseif code == "bk" then
			bk = bk + 1
		end
	end
	if wk ~= 1 or bk ~= 1 then
		return nil, "a side has no single king"
	end
	local side = normColor(raw.side)
	if not side then
		return nil, "no side to move"
	end
	local rights = type(raw.rights) == "string" and string.gsub(raw.rights, "[^KQkq]", "") or ""
	local ep = type(raw.ep) == "string" and string.match(raw.ep, "^[a-h][36]$") or nil
	return {
		pos = pos,
		side = side,
		rights = rights,
		ep = ep,
		half = type(raw.half) == "number" and raw.half or 0,
		ply = type(raw.ply) == "number" and raw.ply or 0,
	}
end

local function startState()
	local pos = {}
	local back = { "r", "n", "b", "q", "k", "b", "n", "r" }
	for f = 1, 8 do
		local file = string.sub(FILES, f, f)
		pos[file .. "1"] = "w" .. back[f]
		pos[file .. "2"] = "wp"
		pos[file .. "7"] = "bp"
		pos[file .. "8"] = "b" .. back[f]
	end
	return { pos = pos, side = "w", rights = "KQkq", ep = nil, half = 0, ply = 0 }
end

local function stateToFen(st)
	local rows = {}
	for r = 8, 1, -1 do
		local row, empty = {}, 0
		for f = 1, 8 do
			local code = st.pos[string.sub(FILES, f, f) .. r]
			if code then
				if empty > 0 then
					row[#row + 1] = tostring(empty)
					empty = 0
				end
				local kind = string.sub(code, 2, 2)
				row[#row + 1] = string.sub(code, 1, 1) == "w" and string.upper(kind) or kind
			else
				empty = empty + 1
			end
		end
		if empty > 0 then
			row[#row + 1] = tostring(empty)
		end
		rows[#rows + 1] = table.concat(row)
	end
	return string.format("%s %s %s %s %d %d", table.concat(rows, "/"), st.side, st.rights == "" and "-" or st.rights, st.ep or "-", st.half, st.ply // 2 + 1)
end

-- position, side and castling rights only (the game sets an en passant square after every double step, the engine does not)
local function fenKey(fen)
	return string.match(fen, "^(%S+ %S+ %S+)")
end

local function newGame(id, color, state, introUntil, info)
	return {
		id = id,
		color = color,
		state = state,
		seq = 1,
		hist = {},
		baseKey = fenKey(stateToFen(state)),
		introUntil = introUntil,
		info = info,
	}
end

local G = nil -- the match being played

local function studyGui()
	local pg = LP:FindFirstChild("PlayerGui")
	return pg and pg:FindFirstChild(GUI_NAME)
end

local function guiAttr(name)
	local gui = studyGui()
	if not gui then
		return nil
	end
	local ok, v = pcall(gui.GetAttribute, gui, name)
	if ok then
		return v
	end
	return nil
end

local function myColor(g)
	if not g.color then
		g.color = normColor(guiAttr("PlayerSide"))
	end
	return g.color
end

local function matchOver()
	return guiAttr("MatchOver") == true
end

local function serverNow()
	local ok, t = pcall(function()
		return workspace:GetServerTimeNow()
	end)
	if ok and type(t) == "number" then
		return t
	end
	return os.time()
end

local function onEvent(name, payload)
	if name == "start" and type(payload) == "table" then
		local st = startState()
		if type(payload.state) == "table" then
			st = parseState(payload.state) or st
		end
		local info = payload.bot and (tostring(payload.tier or "") .. " bot") or tostring(payload.name or "player")
		G = newGame(payload.id, normColor(payload.color) or normColor(guiAttr("PlayerSide")), st, tonumber(payload.introUntil), info)
		log(string.format("Match started: id=%s, color=%s, opponent=%s", tostring(G.id), tostring(G.color), info))
	elseif name == "move" and type(payload) == "table" then
		local st, why = parseState(payload.state)
		if not st then
			logOnce("badstate:" .. tostring(why), "Move event with an unreadable state: " .. tostring(why))
			return
		end
		local a = type(payload.a) == "string" and string.match(payload.a, "^[a-h][1-8]$") or nil
		local b = type(payload.b) == "string" and string.match(payload.b, "^[a-h][1-8]$") or nil
		local g = G
		if not g or (payload.id ~= nil and g.id ~= nil and payload.id ~= g.id) then
			g = newGame(payload.id, normColor(guiAttr("PlayerSide")), st, nil, "unknown")
			G = g
			log(string.format("Joined a match in progress: id=%s, ply=%d", tostring(g.id), st.ply))
			return
		end
		if g.id == nil then
			g.id = payload.id
		end
		local key = fenKey(stateToFen(st))
		if st.ply == g.state.ply + 1 and a and b then
			-- a pawn that reached the last rank turned into the piece that now stands there
			local promo = nil
			local before = g.state.pos[a]
			if before and string.sub(before, 2, 2) == "p" and (string.sub(b, 2, 2) == "8" or string.sub(b, 2, 2) == "1") and st.pos[b] then
				promo = string.sub(st.pos[b], 2, 2)
			end
			g.hist[#g.hist + 1] = { a = a, b = b, key = key, ply = st.ply, promo = promo }
			if #g.hist > 700 then
				table.remove(g.hist, 1)
			end
		else
			g.hist = {}
			g.baseKey = key
		end
		g.state = st
		g.seq = g.seq + 1
	else
		logOnce("event:" .. tostring(name), "Event " .. tostring(name) .. " (ignored)")
	end
end

local remote = nil
local function connectRemote()
	if remote then
		return
	end
	local r = ReplicatedStorage:FindFirstChild(REMOTE_NAME)
	if not r then
		logOnce("noremote", "ReplicatedStorage." .. REMOTE_NAME .. " was not found. Is this Phonk Chess?")
		return
	end
	local ok, err = pcall(function()
		track(r.OnClientEvent:Connect(function(name, payload)
			local ok2, err2 = pcall(onEvent, name, payload)
			if not ok2 then
				logOnce("evt:" .. tostring(err2), "Event error: " .. tostring(err2))
			end
		end))
	end)
	if ok then
		remote = r
		log("Listening to " .. REMOTE_NAME)
	else
		logOnce("conn:" .. tostring(err), "Could not listen to " .. REMOTE_NAME .. ": " .. tostring(err))
	end
end

-- when the script starts in the middle of a match: find the game's own state and match table in memory
local function bootstrap()
	if type(getgc) ~= "function" then
		return nil
	end
	local color = normColor(guiAttr("PlayerSide"))
	if not color then
		return nil
	end
	local turn = guiAttr("Turn")
	local turnSide = (turn == "White" and "w") or (turn == "Black" and "b") or nil
	local ok, list = pcall(getgc, true)
	if not ok or type(list) ~= "table" then
		return nil
	end
	local best, bestKey, ambiguous, match = nil, nil, false, nil
	for i = 1, #list do
		local t = list[i]
		if type(t) == "table" then
			if type(rawget(t, "pos")) == "table" and type(rawget(t, "side")) == "string" and type(rawget(t, "rights")) == "string" and type(rawget(t, "ply")) == "number" then
				local okP, st = pcall(parseState, t)
				if okP and st and (turnSide == nil or st.side == turnSide) then
					local key = fenKey(stateToFen(st))
					if not best or st.ply > best.ply then
						best, bestKey, ambiguous = st, key, false
					elseif st.ply == best.ply and key ~= bestKey then
						ambiguous = true
					end
				end
			end
			local id = rawget(t, "id")
			if type(id) == "number" and normColor(rawget(t, "color")) == color and (rawget(t, "introUntil") ~= nil or rawget(t, "tier") ~= nil) then
				if not match or (tonumber(rawget(t, "introUntil")) or 0) > (tonumber(rawget(match, "introUntil")) or 0) then
					match = t
				end
			end
		end
	end
	if not best or not match then
		return nil
	end
	if ambiguous then
		logOnce("ambig", "Several positions in memory look alike; waiting for the next move instead")
		return nil
	end
	return best, match
end

----------------------------------------------------------------------
-- The built in engine follows the game's position
----------------------------------------------------------------------
local eng = { g = nil, key = nil }

local function syncEngine(g)
	local st = g.state
	local fen = stateToFen(st)
	local want = fenKey(fen)
	if eng.g == g and eng.key == want then
		return true
	end
	-- the same match: play the moves since the last position, so the engine keeps its repetition history
	if eng.g == g then
		local idx = nil
		if eng.key == g.baseKey then
			idx = 0
		else
			for i = #g.hist, 1, -1 do
				if g.hist[i].key == eng.key then
					idx = i
					break
				end
			end
		end
		if idx then
			local played, okAll = 0, true
			for i = idx + 1, #g.hist do
				local h = g.hist[i]
				if Engine.play(h.a .. h.b .. (h.promo or "")) then
					played = played + 1
					if fenKey(Engine.fen()) ~= h.key then
						okAll = false
						break
					end
				else
					okAll = false
					break
				end
			end
			if okAll and fenKey(Engine.fen()) == want then
				eng.key = want
				return true
			end
			for _ = 1, played do
				Engine.undo()
			end
		end
	end
	if not Engine.setFen(fen) then
		return false
	end
	if eng.g ~= g then
		Engine.newGame()
	end
	eng.g, eng.key = g, want
	return true
end

local function parseClock(text)
	if type(text) ~= "string" then
		return nil
	end
	local m, sec = string.match(text, "^%s*(%d+):(%d+)%.?%d*%s*$")
	if m then
		return tonumber(m) * 60 + tonumber(sec)
	end
	local x = string.match(text, "^%s*(%d+%.?%d*)%s*$")
	if x then
		return tonumber(x)
	end
	return nil
end

-- seconds left on my clock, read from the clock label in the UI (nil when unknown)
local function myClockSeconds(g)
	local ok, res = pcall(function()
		local node = studyGui()
		for _, n in ipairs({ "Backdrop", "Stage", "Match", myColor(g), "Clock" }) do
			node = node and node:FindFirstChild(n)
		end
		if node == nil then
			return nil
		end
		return parseClock(node.Text)
	end)
	if ok then
		return res
	end
	return nil
end

local function timeBudget(g)
	local t = S.thinkTime
	local clk = myClockSeconds(g)
	if clk then
		t = math.min(t, math.max(0.15, clk / 40))
	end
	return t
end

local function fmtScore(sc)
	if sc > 29000 then
		return "#" .. ((30000 - sc + 1) // 2)
	elseif sc < -29000 then
		return "#-" .. ((30000 + sc + 1) // 2)
	end
	return string.format("%+.2f", sc / 100)
end

----------------------------------------------------------------------
-- Hint on the board
----------------------------------------------------------------------
-- how the hint looks: a strong fill (the board effects dim it), an outline, and a z-index well above the square
local HINT_FILL, HINT_LINE, HINT_LIFT = 0.12, 3, 20
local hintFrames = {}
local hintUci = nil -- the move the drawn hint is for
local function clearHint()
	for _, f in ipairs(hintFrames) do
		pcall(function()
			f:Destroy()
		end)
	end
	hintFrames = {}
	hintUci = nil
end

-- the board of the match: Backdrop.Stage.Board has a frame for every square (the lobby has its own copy of the board)
local boardCache = nil
local function findBoard()
	if boardCache and boardCache.Parent then
		return boardCache
	end
	boardCache = nil
	local node = studyGui()
	for _, n in ipairs({ "Backdrop", "Stage", "Board" }) do
		node = node and node:FindFirstChild(n)
	end
	if node then
		boardCache = node
	end
	return boardCache
end

local function showHint(uci)
	if hintUci == uci and hintFrames[1] and hintFrames[1].Parent then
		return
	end
	clearHint()
	hintUci = uci
	local board = findBoard()
	if not board then
		logOnce("noboard", "Could not find the board to draw the hint on")
		return
	end
	local function mark(sq, color, outline)
		local ok, fr = pcall(function()
			local host = board:FindFirstChild(sq)
			local x = Instance.new("Frame")
			x.Name = "LevianHint"
			x.BackgroundColor3 = color
			x.BackgroundTransparency = HINT_FILL
			x.BorderSizePixel = 0
			x.Active = false
			pcall(function()
				x.Interactable = false
			end)
			-- a solid outline stays readable where the board effects dim the fill
			pcall(function()
				local line = Instance.new("UIStroke")
				line.Color = outline
				line.Thickness = HINT_LINE
				line.Transparency = 0
				line.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
				line.Parent = x
			end)
			if host then
				-- the square's own frame follows the board when it is turned around
				x.Size = UDim2.fromScale(1, 1)
				x.Position = UDim2.fromScale(0, 0)
				x.ZIndex = (tonumber(host.ZIndex) or 1) + HINT_LIFT
				x.Parent = host
			else
				-- no frame for this square: place it by hand, white at the bottom unless I play black
				local f = string.find(FILES, string.sub(sq, 1, 1), 1, true) - 1
				local r = tonumber(string.sub(sq, 2, 2)) - 1
				local col, row = f, 7 - r
				if G and G.color == "b" then
					col, row = 7 - f, r
				end
				x.Size = UDim2.fromScale(1 / 8, 1 / 8)
				x.Position = UDim2.fromScale(col / 8, row / 8)
				x.ZIndex = (tonumber(board.ZIndex) or 1) + HINT_LIFT
				x.Parent = board
			end
			return x
		end)
		if ok and fr then
			hintFrames[#hintFrames + 1] = fr
		end
	end
	mark(string.sub(uci, 1, 2), Color3.fromRGB(255, 190, 0), Color3.fromRGB(255, 245, 160))
	mark(string.sub(uci, 3, 4), Color3.fromRGB(0, 255, 120), Color3.fromRGB(190, 255, 220))
end

----------------------------------------------------------------------
-- Playing a move
----------------------------------------------------------------------
-- the server wants the promotion piece in a format the scan did not show, so the likely ones are tried in turn
local PROMO_FORMATS = {
	function(letter)
		return letter
	end,
	function(letter)
		return string.upper(letter)
	end,
	function(letter, color)
		return color .. letter
	end,
	function(letter)
		return ({ q = "queen", r = "rook", b = "bishop", n = "knight" })[letter]
	end,
}
local preferredPromo = nil

local function fileNo(sq)
	return string.find(FILES, string.sub(sq, 1, 1), 1, true) or 0
end

-- the argument lists to try for a move, most likely first
local function moveVariants(g, uci)
	local from, to = string.sub(uci, 1, 2), string.sub(uci, 3, 4)
	local out = {}
	if #uci >= 5 then
		local letter = string.sub(uci, 5, 5)
		local order = {}
		if preferredPromo then
			order[1] = preferredPromo
		end
		for i = 1, #PROMO_FORMATS do
			if i ~= preferredPromo then
				order[#order + 1] = i
			end
		end
		for _, i in ipairs(order) do
			out[#out + 1] = { from = from, to = to, promo = PROMO_FORMATS[i](letter, myColor(g)), format = i }
		end
	else
		out[1] = { from = from, to = to }
		-- castling is sent as the king's two step move; if the server does not take it, try king takes rook
		local p = Engine.pieceAt(from) or 0
		if math.abs(p) == 6 and math.abs(fileNo(to) - fileNo(from)) == 2 then
			local rook = (fileNo(to) > fileNo(from) and "h" or "a") .. string.sub(from, 2, 2)
			out[2] = { from = from, to = rook }
		end
	end
	return out
end

local function stillMyTurn(g, ply)
	return alive and G == g and not matchOver() and g.state.ply == ply and g.state.side == myColor(g)
end

-- true when the server took a move (the ply count went up)
local function waitAdvance(g, ply, timeout)
	local t = os.clock()
	while true do
		if not alive or G ~= g then
			return false
		end
		if g.state.ply > ply then
			return true
		end
		if matchOver() or os.clock() - t >= timeout then
			return false
		end
		task.wait(0.05)
	end
end

-- returns true when the server took the move, or nil plus "unexpected" when another move got played
local function playMove(g, uci)
	local ply = g.state.ply
	local from = string.sub(uci, 1, 2)
	local done = false
	for i, v in ipairs(moveVariants(g, uci)) do
		if not alive or G ~= g then
			break
		end
		if g.state.ply > ply then
			-- a slow answer to an earlier try arrived after all
			done = true
			break
		end
		local ok, err = pcall(function()
			remote:FireServer("move", g.id, ply, v.from, v.to, v.promo)
		end)
		if not ok then
			log("Could not send the move: " .. tostring(err))
		elseif waitAdvance(g, ply, i == 1 and 1.8 or 1.3) then
			if v.format then
				preferredPromo = v.format
			end
			log(string.format("Played %s as %s-%s%s (try %d)", uci, v.from, v.to, v.promo and (" promo=" .. tostring(v.promo)) or "", i))
			done = true
			break
		else
			log(string.format("The server did not take %s-%s%s", v.from, v.to, v.promo and (" promo=" .. tostring(v.promo)) or ""))
		end
	end
	if not done then
		return false
	end
	for _, h in ipairs(g.hist) do
		if h.ply == ply + 1 then
			if h.a ~= from then
				log("Unexpected move played: " .. h.a .. h.b .. " instead of " .. uci)
				return nil, "unexpected"
			end
			break
		end
	end
	return true
end

----------------------------------------------------------------------
-- The turn loop
----------------------------------------------------------------------
local cache = nil -- the best move already found, keyed by the position (its hash)
local failCount, failUntil = 0, 0
-- looking through the game's memory is slow, so the wait between two looks grows while nothing is found
local bootAt, bootWait = 0, 3

local function humanDelay(g, ply)
	local r = DELAY_RANGE[S.delay]
	if not r or r[2] <= 0 then
		return true
	end
	local extra = r[1] + math.random() * (r[2] - r[1])
	local clk = myClockSeconds(g)
	if clk then
		extra = math.min(extra, math.max(0, clk / 30))
	end
	local t = os.clock()
	while os.clock() - t < extra do
		if not stillMyTurn(g, ply) or not S.autoPlay then
			return false
		end
		task.wait(0.1)
	end
	return true
end

-- the game shows whose turn it is when it has finished drawing the last move
local function waitBoardReady(g, ply)
	local want = myColor(g) == "w" and "White" or "Black"
	local t = os.clock()
	while os.clock() - t < 1.5 do
		local v = guiAttr("Turn")
		if v == nil or v == want or not stillMyTurn(g, ply) then
			return
		end
		task.wait(0.05)
	end
end

local function giveUp(text)
	S.autoPlay = false
	setStatus(text)
	notify("Phonk Chess", text .. " Auto Play is off.", 6)
	if autoToggle then
		pcall(autoToggle.SetValue, false)
	end
end

local function handleTurn(g)
	local ply = g.state.ply
	if not syncEngine(g) then
		log("Cannot load the position into the engine: " .. stateToFen(g.state))
		setStatus("Position not readable")
		return
	end
	local st = Engine.status()
	if st == "checkmate" or st == "stalemate" then
		setStatus("Game over")
		return
	end
	local h1, h2 = Engine.hash()
	local res = nil
	if cache and cache.h1 == h1 and cache.h2 == h2 then
		res = cache.res
	end
	if not res then
		setStatus("Thinking...")
		local startSeq = g.seq
		local function abort()
			return not alive or (not S.autoPlay and not S.hint) or G ~= g or g.seq ~= startSeq or matchOver()
		end
		res = Engine.search({ time = timeBudget(g), depth = STRENGTH_DEPTH[S.strength], abort = abort })
		if abort() then
			return
		end
		if not res then
			setStatus("No legal moves")
			return
		end
		cache = { h1 = h1, h2 = h2, res = res }
		log(string.format("Best move %s (%s, depth %d, %d nodes, %.2fs)", res.uci, fmtScore(res.score), res.depth, res.nodes, res.time))
	end
	local label = string.format("Best: %s (%s)", res.uci, fmtScore(res.score))
	if S.hint then
		showHint(res.uci)
		setStatus(label)
	end
	if not S.autoPlay then
		return
	end
	setStatus(S.hint and label or "Playing " .. res.uci)
	if not humanDelay(g, ply) or not stillMyTurn(g, ply) then
		return
	end
	waitBoardReady(g, ply)
	if not stillMyTurn(g, ply) then
		return
	end
	if g.id == nil then
		log("The match id is unknown, cannot send a move")
		setStatus("Match id unknown")
		failUntil = os.clock() + 2
		return
	end
	local done, why = playMove(g, res.uci)
	if done then
		failCount = 0
		clearHint()
	elseif why == "unexpected" then
		giveUp("Another move was played than planned.")
	elseif stillMyTurn(g, ply) then
		failCount = failCount + 1
		failUntil = os.clock() + 2
		log("The server took none of the tries for " .. res.uci .. " (" .. failCount .. "/" .. MAX_FAILS .. ")")
		if failCount >= MAX_FAILS then
			failCount = 0
			giveUp("Could not play the move.")
		else
			setStatus("Move failed, retrying...")
		end
	end
end

local function tick()
	connectRemote()
	if not remote then
		setStatus("Phonk Chess not found")
		return
	end
	if not G then
		clearHint()
		if (S.autoPlay or S.hint) and os.clock() >= bootAt then
			bootAt = os.clock() + bootWait
			bootWait = math.min(bootWait * 2, 30)
			local st, match = bootstrap()
			if st and not G then
				G = newGame(match.id, normColor(match.color), st, nil, "unknown")
				log(string.format("Picked up a match in progress from memory: id=%s, ply=%d", tostring(G.id), st.ply))
			end
		end
		if not G then
			setStatus("Waiting for a game")
			return
		end
	end
	local g = G
	if not myColor(g) then
		logOnce("nocolor:" .. tostring(g), "Could not tell which side you play")
		setStatus("Side unknown")
		return
	end
	if matchOver() then
		clearHint()
		setStatus("Game over")
		return
	end
	if g.state.side ~= g.color then
		clearHint()
		setStatus("Opponent's turn")
		return
	end
	if not (S.autoPlay or S.hint) then
		setStatus("Your turn (Auto Play is off)")
		return
	end
	if os.clock() < failUntil then
		return
	end
	if g.introUntil then
		local wait = g.introUntil - serverNow()
		if wait > 0 and wait < 30 then
			setStatus("Match intro...")
			return
		end
	end
	handleTurn(g)
end

Engine.clock = os.clock
Engine.yield = function()
	task.wait()
end

task.spawn(function()
	while alive do
		local ok, err = pcall(tick)
		if not ok then
			logOnce("tick:" .. tostring(err), "Error: " .. tostring(err))
		end
		task.wait(0.2)
	end
end)

----------------------------------------------------------------------
-- UI
----------------------------------------------------------------------
Main = Library.CreateMain({ Title = "LevianHub", Desc = " | Phonk Chess" })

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

local Bot = Main.CreatePage({ Title = "Chess Bot" })
local sPlay = Bot.CreateSection("Auto Play")
autoToggle = sPlay.CreateToggle({ Title = "Auto Play", Desc = "Plays your moves with the built-in engine" }, function(v)
	S.autoPlay = v
	failCount, failUntil = 0, 0
	if v then
		bootAt, bootWait = 0, 3
		notify("Auto Play ON", "Playing your moves automatically", 3)
	else
		notify("Auto Play OFF", "Stopped playing for you", 2)
	end
	log("Auto Play " .. (v and "ON" or "OFF"))
end)
sPlay.CreateToggle({ Title = "Show Hint", Desc = "Marks the best move on the board" }, function(v)
	S.hint = v
	if v then
		bootAt, bootWait = 0, 3
	else
		clearHint()
	end
end)

local sEngine = Bot.CreateSection("Engine")
sEngine.CreateSlider({ Title = "Think Time (seconds)", Min = 0.2, Max = 8, Default = S.thinkTime, Precise = true }, function(v)
	S.thinkTime = v
end)
sEngine.CreateDropdown({ Title = "Strength", List = STRENGTH_LIST, Default = S.strength }, function(v)
	if STRENGTH_DEPTH[v] then
		S.strength = v
		cache = nil
	end
end)
sEngine.CreateDropdown({ Title = "Human Delay", List = DELAY_LIST, Default = S.delay }, function(v)
	if DELAY_RANGE[v] then
		S.delay = v
	end
end)

local Settings = Main.CreatePage({ Title = "Settings" })
local sSession = Settings.CreateSection("Script Session")

local SESSION_DIR, SESSION_FILE = "Levian Hub", "Levian Hub/phonkchess_session.json"
local canFS = type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function"
local queueTeleport = queue_on_teleport or (syn and syn.queue_on_teleport) or (fluxus and fluxus.queue_on_teleport)
local session = { AutoExecute = false, AutoMinimize = false }
local autoExecQueued = false
local AUTOEXEC_SOURCE = 'local ok, src = pcall(game.HttpGet, game, "'
	.. SCRIPT_URL
	.. '") local fn = ok and type(src) == "string" and loadstring(src) if fn then fn() else warn("[LevianHub] Auto Execute: failed to load PhonkChess.lua") end'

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
	Engine.yield = nil
	clearHint()
	for _, c in ipairs(conns) do
		pcall(function()
			c:Disconnect()
		end)
	end
	if Main then
		pcall(function()
			Main.Destroy()
		end)
		Main = nil
	end
end
env.LevianPhonkChess_Cleanup = cleanup
-- for checking what the script is doing: status text and the last log lines
env.LevianPhonkChess_Debug = function()
	return { status = statusText, log = "Phonk Chess v" .. VERSION .. " | PlaceId=" .. tostring(game.PlaceId) .. "\n" .. table.concat(LOG, "\n") }
end

sSession.CreateButton({ Title = "Unload Script" }, function()
	cleanup()
	env.LevianPhonkChess_Cleanup = nil
	env.LevianPhonkChess_Debug = nil
end)

print("[Levian Hub] Phonk Chess v" .. VERSION .. " | PlaceId=" .. tostring(game.PlaceId))
notify("Levian Hub", "Phonk Chess v" .. VERSION .. " loaded", 5)

if session.AutoMinimize then
	task.delay(1, function()
		pcall(function()
			if Main then
				Main.SetVisible(false)
			end
		end)
	end)
end
