-- Levian Hub | Chess Battle (ChessBattle.lua)
-- Auto Play dan Hint untuk Chess Battle (PlaceId 99228700827400) memakai LevianUI. discord.gg/Mc2YpMT2cF
-- Cara kerja (berdasarkan hasil ChessScan v3):
--   * Server mengirim event lewat remote di ReplicatedStorage.Network (semua bernama sama, jadi semuanya didengarkan).
--     Snapshot: { MatchId, StartFen, PlayerColor, Moves, Status, Clock, ... }. Tiap langkah: { MatchId, Ply, Move = { Uci }, Status, Clock }.
--     Posisi dibangun dari StartFen + daftar langkah UCI.
--   * Langkah terbaik dihitung engine catur yang ada di dalam file ini (bukan engine game).
--   * Remote game memakai opcode yang tidak terbaca di scan. Format pengiriman langkah dipelajari dari pemanggilan
--     FireServer milik game sendiri (hook). Sebelum itu, langkah dimainkan lewat fungsi game (LiveGame.OnMove).
--     Kalau dua-duanya gagal, main satu langkah manual: script mempelajari formatnya lalu jalan sendiri.
--   * Kalau script dijalankan di tengah game, posisi diambil dari memori game (getgc) sebagai cadangan.
-- Catatan kerja (tanpa UI): getgenv().LevianChessBattle_Debug() mengembalikan { status = ..., log = ... }.

local UI_URL = "https://raw.githubusercontent.com/PanX77/Levian/refs/heads/main/LevianUI.lua"
local SCRIPT_URL = "https://raw.githubusercontent.com/PanX77/Levian/refs/heads/main/ChessBattle.lua"
local DISCORD = "https://discord.gg/Mc2YpMT2cF"
local VERSION = "1.0.0"

local env = getgenv()

-- menjalankan ulang script = instansi lama dimatikan dulu
if type(env.LevianChessBattle_Cleanup) == "function" then
	pcall(env.LevianChessBattle_Cleanup)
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

local NET_NAME = "Network"
local GUI_NAME = "ChessGame"
local UCI_PAT = "^[a-h][1-8][a-h][1-8][qrbnQRBN]?$"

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

-- only printable ASCII goes into the log (opcodes and names can hold any byte)
local function safe(s, max)
	s = tostring(s)
	s = string.gsub(s, "[^%w_%-%.:/ ,]", "?")
	if #s > (max or 60) then
		s = string.sub(s, 1, max or 60) .. "..."
	end
	return s
end

local function hex(s)
	local out = {}
	for i = 1, #s do
		out[i] = string.format("%02x", string.byte(s, i))
	end
	return table.concat(out)
end

----------------------------------------------------------------------
-- The match: built from the server events
----------------------------------------------------------------------
local FILES = "abcdefgh"
local G = nil -- the match being played: { id, color, startFen, startSide, moves, over, clock, seq, ... }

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

local ACTIVE = { active = true, live = true, playing = true, ongoing = true, inprogress = true }
local function isOver(status)
	return type(status) == "string" and not ACTIVE[string.lower(status)]
end

-- a list of moves (strings, or tables with Uci) -> a clean list of lowercase UCI strings, or nil plus the reason
local function parseMoves(raw)
	if type(raw) ~= "table" then
		return nil, "no move list"
	end
	local out, n, total = {}, #raw, 0
	for _ in pairs(raw) do
		total = total + 1
	end
	if total ~= n then
		return nil, "move list is not an array"
	end
	for i = 1, n do
		local m = raw[i]
		local u = nil
		if type(m) == "string" then
			u = m
		elseif type(m) == "table" then
			u = m.Uci or m.uci
		end
		if type(u) ~= "string" or not string.match(u, UCI_PAT) then
			return nil, "move " .. i .. " is unreadable"
		end
		out[i] = string.lower(u)
	end
	return out
end

-- the side to move after n plies
local function turnAfter(g, n)
	local s = g.startSide
	if n % 2 == 1 then
		s = (s == "w") and "b" or "w"
	end
	return s
end

local function sideOfInfo(info)
	if type(info) ~= "table" or info.Kind ~= "Player" then
		return false
	end
	local name = info.Name
	return type(name) == "string" and (name == LP.Name or name == LP.DisplayName)
end

-- which side I play: the event says it; from memory it may be a number, so the player names and bot entries decide first
local function colorOf(p)
	local c = normColor(p.PlayerColor)
	if c then
		return c
	end
	local w, b = sideOfInfo(p.White), sideOfInfo(p.Black)
	if w ~= b then
		return w and "w" or "b"
	end
	local wBot = type(p.White) == "table" and p.White.Kind == "Bot"
	local bBot = type(p.Black) == "table" and p.Black.Kind == "Bot"
	if wBot ~= bBot then
		return wBot and "b" or "w"
	end
	if p.PlayerColor == 0 then
		return "w"
	elseif p.PlayerColor == 1 then
		return "b"
	end
	return nil
end

local function describeOpponent(p, color)
	local other = color == "w" and p.Black or p.White
	if type(other) ~= "table" then
		return "unknown"
	end
	return safe((other.Kind or "?") .. " " .. tostring(other.Name or other.BotId or ""))
end

local bootAt, bootWait = 0, 3
local orphanSeen = {}

local function newMatch(id)
	return {
		id = id,
		seq = 0,
		moves = {},
		startFen = "",
		startSide = "w",
		color = false, -- "w" or "b" once known
		over = false,
		status = false,
		clock = false,
		tc = false,
		bad = false,
		desync = false,
		info = false,
		lastEventAt = 0,
		gameFailed = false,
		gameFailedAt = 0,
	}
end

-- a snapshot (from the server, or the game's own match table in memory) starts or refreshes the match
local function applySnapshot(p, source)
	local fen = p.StartFen
	local startSide = type(fen) == "string" and string.match(fen, "^%S+ ([wb])") or nil
	if not startSide then
		logOnce("badfen", "Snapshot with an unreadable start position")
		return false
	end
	local moves, why = parseMoves(p.Moves)
	local g = G
	if not g or g.id ~= p.MatchId then
		g = newMatch(p.MatchId)
		G = g
	end
	g.startFen, g.startSide = fen, startSide
	if moves then
		g.moves = moves
		g.bad = false
	else
		g.bad = why
		logOnce("badmoves:" .. tostring(why), "Snapshot move list not usable: " .. tostring(why))
	end
	g.color = colorOf(p) or g.color
	g.over = isOver(p.Status)
	g.status = p.Status
	g.clock = type(p.Clock) == "table" and p.Clock or g.clock
	g.tc = p.TimeControlId
	g.desync = false
	g.seq = g.seq + 1
	g.lastEventAt = os.clock()
	g.info = g.info or (g.color and describeOpponent(p, g.color)) or "unknown"
	logOnce("snap:" .. tostring(g.id) .. ":" .. source, string.format("Match %s (%s): color=%s, opponent=%s, moves so far=%d, clock=%s", safe(g.id), source, tostring(g.color), g.info, #g.moves, safe(g.tc)))
	return true
end

local function applyMoveEvent(p)
	local g = G
	if not g or g.id ~= p.MatchId then
		if not orphanSeen[p.MatchId] then
			orphanSeen[p.MatchId] = true
			bootAt, bootWait = 0, 3
			log("Move event for a match that this script did not see start: " .. safe(p.MatchId))
		end
		return
	end
	local ply = p.Ply
	local uci = type(p.Move) == "table" and p.Move.Uci or nil
	if type(ply) ~= "number" or ply < 1 or ply % 1 ~= 0 or type(uci) ~= "string" or not string.match(uci, UCI_PAT) then
		logOnce("badmove", "Move event with unreadable Ply or Uci")
		return
	end
	uci = string.lower(uci)
	if not g.bad then
		local n = #g.moves
		if ply == n + 1 then
			g.moves[ply] = uci
		elseif ply <= n then
			if g.moves[ply] ~= uci then
				g.desync = true
				log(string.format("Move %d differs from what this script has (%s vs %s)", ply, uci, g.moves[ply]))
			end
		else
			if not g.desync then
				bootAt, bootWait = 0, 3
			end
			g.desync = true
			log(string.format("Missed moves: the event is for ply %d but %d are known", ply, n))
		end
	end
	if p.Status ~= nil then
		g.over = isOver(p.Status)
		g.status = p.Status
	end
	if type(p.Clock) == "table" then
		g.clock = p.Clock
	end
	g.seq = g.seq + 1
	g.lastEventAt = os.clock()
end

local function applyStatusEvent(p)
	local g = G
	if g and g.id == p.MatchId and p.Status ~= nil then
		g.over = isOver(p.Status)
		g.status = p.Status
		g.seq = g.seq + 1
		log("Match status: " .. safe(p.Status))
	end
end

local function keysOf(t)
	local k = {}
	for key in pairs(t) do
		k[#k + 1] = tostring(key)
	end
	table.sort(k)
	return table.concat(k, ",")
end

-- every OnClientEvent of the game's remotes ends up here; the opcode bytes are unreadable, so the payload decides
local function onEvent(...)
	local n = select("#", ...)
	local p = nil
	for i = 1, math.min(n, 3) do
		local a = select(i, ...)
		if type(a) == "table" then
			p = a
			break
		end
	end
	if not p or type(p.MatchId) ~= "string" then
		return
	end
	if type(p.StartFen) == "string" then
		applySnapshot(p, "server")
	elseif type(p.Move) == "table" and p.Ply ~= nil then
		applyMoveEvent(p)
	elseif p.Status ~= nil then
		applyStatusEvent(p)
	else
		logOnce("evt:" .. keysOf(p), "Event ignored, keys: " .. safe(keysOf(p), 100))
	end
end

----------------------------------------------------------------------
-- Listening to the game's remotes
----------------------------------------------------------------------
local connected = {}
local netFolder, netWatched, nextScan = nil, false, 0
local remoteCount = 0

local function listen(r)
	if connected[r] then
		return
	end
	local okC, cls = pcall(function()
		return r.ClassName
	end)
	if not okC or (cls ~= "RemoteEvent" and cls ~= "UnreliableRemoteEvent") then
		return
	end
	connected[r] = true
	local ok, err = pcall(function()
		track(r.OnClientEvent:Connect(function(...)
			local ok2, err2 = pcall(onEvent, ...)
			if not ok2 then
				logOnce("evt:" .. tostring(err2), "Event error: " .. safe(err2, 120))
			end
		end))
	end)
	if ok then
		remoteCount = remoteCount + 1
	else
		logOnce("conn:" .. tostring(err), "Could not listen to a remote: " .. safe(err, 120))
	end
end

local function connectRemotes()
	if os.clock() < nextScan and netFolder then
		return true
	end
	nextScan = os.clock() + 2
	local folder = ReplicatedStorage:FindFirstChild(NET_NAME)
	if not folder then
		logOnce("nonet", "ReplicatedStorage." .. NET_NAME .. " was not found. Is this Chess Battle?")
		return false
	end
	if folder ~= netFolder then
		netFolder, netWatched = folder, false
	end
	if not netWatched then
		netWatched = true
		pcall(function()
			track(folder.ChildAdded:Connect(listen))
		end)
	end
	local ok, kids = pcall(function()
		return folder:GetChildren()
	end)
	if ok and type(kids) == "table" then
		for _, r in ipairs(kids) do
			listen(r)
		end
	end
	if remoteCount > 0 then
		logOnce("listen", "Listening to " .. remoteCount .. " remotes in " .. NET_NAME)
	end
	return true
end

----------------------------------------------------------------------
-- Learning how the game sends a move
----------------------------------------------------------------------
-- cal: the game's own move call, copied: { remote, args (a template), n, fails }
local cal = nil
local sendMode = nil -- "raw" or "game" while this script makes the call itself
local hookQueue = {}
local hookState = "off" -- off | hooked | missing

-- runs inside the game's FireServer call: only plain table work here, no method calls (they would disturb the hooked call)
local function sink(inst, n, ...)
	if not alive then
		return
	end
	if sendMode == "raw" then
		return
	end
	-- the game's own function called from this script runs in the script's thread, so checkcaller may say "mine"
	if sendMode ~= "game" and type(checkcaller) == "function" and checkcaller() then
		return
	end
	local q = hookQueue
	if #q >= 40 then
		return
	end
	local g = G
	q[#q + 1] = { inst = inst, n = n, a = { ... }, gid = g and g.id, gn = g and #g.moves }
end

local function installHook()
	if type(hookmetamethod) == "function" and type(getnamecallmethod) == "function" then
		if env.LevianChessBattle_HookInstalled then
			env.LevianChessBattle_HookSink = sink
			return true
		end
		local old
		local hook = function(self, ...)
			if getnamecallmethod() == "FireServer" then
				local f = env.LevianChessBattle_HookSink
				if f then
					pcall(f, self, select("#", ...), ...)
				end
			end
			return old(self, ...)
		end
		if type(newcclosure) == "function" then
			hook = newcclosure(hook)
		end
		local ok, res = pcall(hookmetamethod, game, "__namecall", hook)
		if ok and res then
			old = res
			env.LevianChessBattle_HookInstalled = true
			env.LevianChessBattle_HookSink = sink
			return true
		end
		logOnce("hookfail", "hookmetamethod failed: " .. safe(res, 100))
	end
	return false
end

local function learn(rec)
	local a = rec.a
	if type(a[1]) ~= "string" or type(a[2]) ~= "string" or type(a[3]) ~= "number" or type(a[4]) ~= "string" then
		return
	end
	if not string.match(a[4], UCI_PAT) then
		return
	end
	local g = G
	if not g or rec.gid ~= g.id or a[2] ~= g.id or a[3] ~= rec.gn or not g.color then
		return
	end
	if turnAfter(g, rec.gn) ~= g.color then
		return -- a premove, not a move
	end
	local okC, cls = pcall(function()
		return rec.inst.ClassName
	end)
	if not okC or (cls ~= "RemoteEvent" and cls ~= "UnreliableRemoteEvent") then
		return
	end
	local isNew = cal == nil or cal.remote ~= rec.inst or cal.args[1] ~= a[1]
	cal = { remote = rec.inst, args = a, n = rec.n, fails = 0 }
	if isNew then
		local okN, full = pcall(function()
			return rec.inst:GetFullName()
		end)
		log(string.format("Learned the move call: remote=%s, opcode=0x%s, %d args (extra: %s)", okN and safe(full, 80) or "?", hex(a[1]), rec.n, safe(tostring(a[5]) .. "/" .. type(a[5]))))
		notify("Chess Battle", "Move format learned. Auto Play can send moves now.", 4)
	end
end

local function processHooks()
	local q = hookQueue
	if #q == 0 then
		return
	end
	hookQueue = {}
	for _, rec in ipairs(q) do
		local ok, err = pcall(learn, rec)
		if not ok then
			logOnce("learn:" .. tostring(err), "Learning error: " .. safe(err, 100))
		end
	end
end

----------------------------------------------------------------------
-- The game's own code (used to play the first move before the format is known)
----------------------------------------------------------------------
local mods = {}

local function fnNotes(name, f)
	if type(f) ~= "function" then
		return name .. "=" .. type(f)
	end
	local parts = { name }
	local okI, np = pcall(function()
		return (debug.info(f, "a"))
	end)
	if okI and np then
		parts[#parts + 1] = "params=" .. tostring(np)
	end
	if debug and type(debug.getconstants) == "function" then
		local okK, ks = pcall(debug.getconstants, f)
		if okK and type(ks) == "table" then
			local list = {}
			for _, k in ipairs(ks) do
				if type(k) == "string" and #list < 30 then
					list[#list + 1] = safe(k, 24)
				end
			end
			parts[#parts + 1] = "consts=" .. table.concat(list, ",")
		end
	end
	return table.concat(parts, " ")
end

local function loadMods()
	if type(mods.lg) == "table" then
		return true
	end
	if os.clock() < (mods.nextTry or 0) then
		return false
	end
	mods.nextTry = os.clock() + 10
	local function node(root, ...)
		for _, n in ipairs({ ... }) do
			root = root and root:FindFirstChild(n)
		end
		return root
	end
	local ok, err = pcall(function()
		local lg = node(ReplicatedStorage, "ClientHandlers", "ChessHandler", "LiveGame")
		if lg then
			mods.lg = require(lg)
		end
		local cm = node(ReplicatedStorage, "Shared", "Modules", "Chess", "ChessMove")
		if cm then
			mods.cm = require(cm)
		end
	end)
	if not ok then
		logOnce("mods:" .. tostring(err), "Could not load the game's modules: " .. safe(err, 120))
	end
	if type(mods.lg) == "table" then
		log("Game module LiveGame found: " .. fnNotes("OnMove", mods.lg.OnMove))
		if type(mods.lg._playMove) == "function" then
			log("Game function " .. fnNotes("_playMove", mods.lg._playMove))
		end
		return true
	end
	logOnce("nolg", "Game module LiveGame not found")
	return false
end

local function moveObject(uci)
	local cm = mods.cm
	if type(cm) ~= "table" or type(cm.ParseUci) ~= "function" then
		return nil
	end
	local ok, mv = pcall(cm.ParseUci, uci)
	if ok and type(mv) == "table" and mv.From ~= nil and mv.To ~= nil then
		return mv
	end
	return nil
end

-- ways to make the game send a move itself, most likely first
local GAME_METHODS = {
	{
		name = "OnMove(squares)",
		run = function(uci)
			local mv = moveObject(uci)
			if not mv then
				error("no ParseUci")
			end
			mods.lg.OnMove(mv.From, mv.To, mv.Promotion)
		end,
	},
	{
		name = "OnMove(text)",
		run = function(uci)
			mods.lg.OnMove(string.sub(uci, 1, 2), string.sub(uci, 3, 4), #uci >= 5 and string.sub(uci, 5, 5) or nil)
		end,
	},
	{
		name = "OnMove:(squares)",
		run = function(uci)
			local mv = moveObject(uci)
			if not mv then
				error("no ParseUci")
			end
			mods.lg:OnMove(mv.From, mv.To, mv.Promotion)
		end,
	},
	{
		name = "OnMove:(text)",
		run = function(uci)
			mods.lg:OnMove(string.sub(uci, 1, 2), string.sub(uci, 3, 4), #uci >= 5 and string.sub(uci, 5, 5) or nil)
		end,
	},
}
local preferredGame = nil

----------------------------------------------------------------------
-- The built in engine follows the game's move list
----------------------------------------------------------------------
local sync = { g = nil, fen = nil, moves = {}, n = 0, ok = false }

local function syncEngine(g)
	if sync.g == g and sync.ok and sync.fen == g.startFen and sync.n <= #g.moves then
		local same = true
		for i = 1, sync.n do
			if sync.moves[i] ~= g.moves[i] then
				same = false
				break
			end
		end
		if same then
			for i = sync.n + 1, #g.moves do
				local u = g.moves[i]
				if not Engine.play(u) then
					sync.ok = false
					return false, i, u
				end
				sync.n, sync.moves[i] = i, u
			end
			return true
		end
	end
	if not Engine.setFen(g.startFen) then
		sync.g, sync.ok = nil, false
		return false, 0, g.startFen
	end
	if sync.g ~= g then
		Engine.newGame()
	end
	sync.g, sync.fen, sync.moves, sync.n, sync.ok = g, g.startFen, {}, 0, true
	for i = 1, #g.moves do
		local u = g.moves[i]
		if not Engine.play(u) then
			sync.ok = false
			return false, i, u
		end
		sync.n, sync.moves[i] = i, u
	end
	return true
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

-- seconds left on my clock (nil when the game is untimed or the clock is unknown)
local function myClockSeconds(g)
	local c = g.clock
	if type(c) ~= "table" or not g.color then
		return nil
	end
	local rem = g.color == "w" and c.WhiteRemaining or c.BlackRemaining
	if type(rem) ~= "number" or rem > 1e6 or g.tc == "Untimed" then
		return nil
	end
	if normColor(c.RunningColor) == g.color and type(c.TurnStartedAt) == "number" then
		rem = rem - math.max(0, serverNow() - c.TurnStartedAt)
	end
	return math.max(0, rem)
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

-- PlayerGui.ChessGame.BoardArea.Board.View.Squares: Square1 is the top left, numbered along the rows
local squaresCache = nil
local function findSquares()
	if squaresCache and squaresCache.Parent then
		return squaresCache
	end
	squaresCache = nil
	local node = LP:FindFirstChild("PlayerGui")
	node = node and node:FindFirstChild(GUI_NAME)
	for _, n in ipairs({ "BoardArea", "Board", "View", "Squares" }) do
		node = node and node:FindFirstChild(n)
	end
	if node then
		squaresCache = node
	end
	return squaresCache
end

-- the square on screen for a board square: white plays from the bottom, black from the top
local function squareIndex(sq, color)
	local f = string.find(FILES, string.sub(sq, 1, 1), 1, true) - 1
	local r = tonumber(string.sub(sq, 2, 2)) - 1
	local col, row = f, 7 - r
	if color == "b" then
		col, row = 7 - f, r
	end
	return row * 8 + col + 1, col, row
end

local function showHint(uci)
	if hintUci == uci and hintFrames[1] and hintFrames[1].Parent then
		return
	end
	clearHint()
	hintUci = uci
	local board = findSquares()
	if not board then
		logOnce("noboard", "Could not find the board to draw the hint on")
		return
	end
	local color = G and G.color or "w"
	local function mark(sq, c)
		local ok, fr = pcall(function()
			local idx, col, row = squareIndex(sq, color)
			local host = board:FindFirstChild("Square" .. idx)
			local x = Instance.new("Frame")
			x.Name = "LevianHint"
			x.BackgroundColor3 = c
			x.BackgroundTransparency = 0.45
			x.BorderSizePixel = 0
			x.Active = false
			pcall(function()
				x.Interactable = false
			end)
			if host then
				x.Size = UDim2.fromScale(1, 1)
				x.Position = UDim2.fromScale(0, 0)
				x.ZIndex = (tonumber(host.ZIndex) or 1) + 1
				x.Parent = host
			else
				x.Size = UDim2.fromScale(1 / 8, 1 / 8)
				x.Position = UDim2.fromScale(col / 8, row / 8)
				x.ZIndex = (tonumber(board.ZIndex) or 1) + 5
				x.Parent = board
			end
			return x
		end)
		if ok and fr then
			hintFrames[#hintFrames + 1] = fr
		end
	end
	mark(string.sub(uci, 1, 2), Color3.fromRGB(255, 200, 0))
	mark(string.sub(uci, 3, 4), Color3.fromRGB(60, 220, 120))
end

----------------------------------------------------------------------
-- Playing a move
----------------------------------------------------------------------
local function fileNo(sq)
	return string.find(FILES, string.sub(sq, 1, 1), 1, true) or 0
end

-- the same move written another way, for a server that wants it differently
local function altForms(uci)
	local out = { uci }
	if #uci >= 5 then
		out[2] = string.sub(uci, 1, 4) .. string.upper(string.sub(uci, 5, 5))
	else
		local from, to = string.sub(uci, 1, 2), string.sub(uci, 3, 4)
		local p = Engine.pieceAt(from) or 0
		if math.abs(p) == 6 and math.abs(fileNo(to) - fileNo(from)) == 2 then
			out[2] = from .. (fileNo(to) > fileNo(from) and "h" or "a") .. string.sub(from, 2, 2)
		end
	end
	return out
end

local function stillMyTurn(g, ply)
	return alive and G == g and not g.over and #g.moves == ply and turnAfter(g, ply) == g.color
end

-- true when the server took a move (the move list grew)
local function waitAdvance(g, ply, timeout)
	local t = os.clock()
	while true do
		if not alive or G ~= g then
			return false
		end
		if #g.moves > ply then
			return true
		end
		if g.over or os.clock() - t >= timeout then
			return false
		end
		task.wait(0.05)
	end
end

local function sameMove(uci, actual)
	if uci == actual then
		return true
	end
	if type(actual) ~= "string" or not Engine.play(uci) then
		return false
	end
	local a1, a2 = Engine.hash()
	Engine.undo()
	if not Engine.play(actual) then
		return false
	end
	local b1, b2 = Engine.hash()
	Engine.undo()
	return a1 == b1 and a2 == b2
end

local function sendRaw(g, uci, ply)
	local c = cal
	if not c or not c.remote or not c.remote.Parent then
		error("no learned move call")
	end
	local t = {}
	for i = 1, c.n do
		t[i] = c.args[i]
	end
	t[2], t[3], t[4] = g.id, ply, uci
	c.remote:FireServer(table.unpack(t, 1, c.n))
end

-- the game's own functions failed for this match: leave them alone for a while
local GAME_RETRY = 20
local function gameBlocked(g)
	if g.gameFailed and os.clock() - (g.gameFailedAt or 0) >= GAME_RETRY then
		g.gameFailed = false
	end
	return g.gameFailed
end

-- returns true when the server took the move, false when nothing worked, or nil plus "unexpected"
local function playMove(g, uci)
	local ply = #g.moves
	local attempts = {}
	local rawOk = cal ~= nil
	if rawOk then
		for i, form in ipairs(altForms(uci)) do
			attempts[#attempts + 1] = {
				name = i == 1 and "learned call" or ("learned call, form " .. form),
				wait = i == 1 and 1.8 or 1.3,
				run = function()
					sendRaw(g, form, ply)
				end,
				raw = true,
			}
		end
	end
	if loadMods() then
		local order = {}
		for _, m in ipairs(GAME_METHODS) do
			if m.name == preferredGame then
				table.insert(order, 1, m)
			elseif not gameBlocked(g) then
				order[#order + 1] = m
			end
		end
		for _, m in ipairs(order) do
			attempts[#attempts + 1] = {
				name = "game " .. m.name,
				wait = 1.3,
				run = function()
					m.run(uci)
				end,
				game = m.name,
			}
		end
	end
	local done, triedGame, triedRaw = false, false, false
	for _, a in ipairs(attempts) do
		if not alive or G ~= g then
			break
		end
		if #g.moves > ply then
			done = true -- a slow answer to an earlier try arrived after all
			break
		end
		if a.game then
			triedGame = true
		else
			triedRaw = true
		end
		sendMode = a.game and "game" or "raw"
		local ok, err = pcall(a.run)
		sendMode = nil
		if not ok then
			log("Move method '" .. a.name .. "' failed: " .. safe(err, 120))
		elseif waitAdvance(g, ply, a.wait) then
			if a.game then
				preferredGame = a.game
			end
			log(string.format("Played %s with %s", uci, a.name))
			done = true
			break
		else
			log("Move method '" .. a.name .. "' did nothing")
		end
	end
	if triedGame and not done then
		g.gameFailed, g.gameFailedAt = true, os.clock()
	end
	if triedRaw and not done and cal then
		cal.fails = cal.fails + 1
		if cal.fails >= 2 then
			log("The learned move call keeps failing; forgetting it")
			cal = nil
		end
	end
	if not done then
		return false
	end
	if cal then
		cal.fails = 0
	end
	local actual = g.moves[ply + 1]
	if actual and not sameMove(uci, actual) then
		log("Unexpected move played: " .. tostring(actual) .. " instead of " .. uci)
		return nil, "unexpected"
	end
	return true
end

----------------------------------------------------------------------
-- The turn loop
----------------------------------------------------------------------
local cache = nil -- the best move already found, keyed by the position (its hash)
local failCount, failUntil = 0, 0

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

-- the game draws the opponent's move first; the first send waits a moment after the last event
local function settle(g, ply)
	while alive and stillMyTurn(g, ply) and g.lastEventAt and os.clock() - g.lastEventAt < 0.3 do
		task.wait(0.05)
	end
end

local function giveUp(text)
	S.autoPlay = false
	setStatus(text)
	notify("Chess Battle", text .. " Auto Play is off.", 6)
	if autoToggle then
		pcall(autoToggle.SetValue, false)
	end
end

-- no way to send a move is known: no learned call, no working game function
local function needFormat(g)
	return cal == nil and preferredGame == nil and (not loadMods() or gameBlocked(g))
end

local function handleTurn(g)
	local ply = #g.moves
	local okS, badI, badU = syncEngine(g)
	if not okS then
		logOnce("sync:" .. tostring(badI) .. tostring(badU), string.format("Cannot load the position into the engine (move %s: %s)", tostring(badI), safe(badU, 80)))
		setStatus("Position not readable")
		return
	end
	local want = g.color == "w" and 1 or -1
	if Engine.sideToMove() ~= want then
		logOnce("side:" .. tostring(g.id) .. ply, "The engine and the game disagree about whose turn it is")
		setStatus("Position mismatch")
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
			return not alive or (not S.autoPlay and not S.hint) or G ~= g or g.seq ~= startSeq or g.over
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
	if needFormat(g) then
		setStatus(hookState == "hooked" and "Play one move by hand so the move format can be learned" or "Move format unknown and remotes cannot be hooked here")
		return
	end
	setStatus(S.hint and label or "Playing " .. res.uci)
	if not humanDelay(g, ply) or not stillMyTurn(g, ply) then
		return
	end
	settle(g, ply)
	if not stillMyTurn(g, ply) then
		return
	end
	local done, why = playMove(g, res.uci)
	if done then
		failCount = 0
		clearHint()
	elseif why == "unexpected" then
		giveUp("Another move was played than planned.")
	elseif stillMyTurn(g, ply) then
		if needFormat(g) then
			log("No way to send a move is known yet; waiting for a move by hand")
			setStatus(hookState == "hooked" and "Play one move by hand so the move format can be learned" or "Move format unknown and remotes cannot be hooked here")
			return
		end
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

-- when the script starts in the middle of a match: find the game's own match table in memory
local function bootstrap()
	if type(getgc) ~= "function" then
		return nil
	end
	local ok, list = pcall(getgc, true)
	if not ok or type(list) ~= "table" then
		return nil
	end
	local best, bestNum, bestOver = nil, -1, true
	for i = 1, #list do
		local t = list[i]
		if type(t) == "table" then
			local id = rawget(t, "MatchId")
			if type(id) == "string" and type(rawget(t, "StartFen")) == "string" and type(rawget(t, "Moves")) == "table" and rawget(t, "Status") ~= nil then
				local over = isOver(rawget(t, "Status"))
				local num = tonumber(string.match(id, "(%d+)$")) or 0
				if G and G.id and id ~= G.id then
					-- a resync only looks at the match being played
				elseif (bestOver and not over) or (over == bestOver and num > bestNum) then
					best, bestNum, bestOver = t, num, over
				end
			end
		end
	end
	return best
end

local function tryBootstrap()
	bootAt = os.clock() + bootWait
	bootWait = math.min(bootWait * 2, 30)
	local t = bootstrap()
	if not t then
		return false
	end
	local moves = parseMoves(rawget(t, "Moves"))
	if not moves then
		local first = rawget(t, "Moves")[1]
		logOnce("bootmoves", "Found the match in memory but its moves are unreadable (first entry: " .. type(first) .. " " .. (type(first) == "table" and safe(keysOf(first), 80) or "") .. ")")
		return false
	end
	local snap = {}
	for _, k in ipairs({ "MatchId", "StartFen", "Moves", "Status", "Clock", "TimeControlId", "PlayerColor", "White", "Black" }) do
		snap[k] = rawget(t, k)
	end
	if not colorOf(snap) then
		logOnce("bootcolor", "Found the match in memory but could not tell which side you play")
		return false
	end
	local wasG = G
	if applySnapshot(snap, "memory") then
		if wasG == G and not G.desync then
			log("Resynced from the game's memory")
		end
		return true
	end
	return false
end

local function tick()
	local net = connectRemotes()
	processHooks()
	if not net then
		setStatus("Chess Battle not found")
		return
	end
	if not G then
		clearHint()
		if (S.autoPlay or S.hint) and os.clock() >= bootAt then
			tryBootstrap()
		end
		if not G then
			setStatus("Waiting for a game")
			return
		end
		log("Picked up a match in progress from memory")
	end
	local g = G
	if g.bad or g.desync then
		if os.clock() >= bootAt then
			tryBootstrap()
		end
		if g.bad or g.desync then
			clearHint()
			setStatus("Out of sync, waiting")
			return
		end
	end
	if not g.color then
		logOnce("nocolor:" .. tostring(g.id), "Could not tell which side you play")
		setStatus("Side unknown")
		return
	end
	if g.over then
		clearHint()
		setStatus("Game over")
		return
	end
	if turnAfter(g, #g.moves) ~= g.color then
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
	handleTurn(g)
end

Engine.clock = os.clock
Engine.yield = function()
	task.wait()
end

if installHook() then
	hookState = "hooked"
else
	hookState = "missing"
	log("This executor cannot hook remotes; moves will only go through the game's own functions")
end

task.spawn(function()
	while alive do
		local ok, err = pcall(tick)
		if not ok then
			logOnce("tick:" .. tostring(err), "Error: " .. safe(err, 160))
		end
		task.wait(0.2)
	end
end)

----------------------------------------------------------------------
-- UI
----------------------------------------------------------------------
Main = Library.CreateMain({ Title = "LevianHub", Desc = " | Chess Battle" })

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
		if G then
			G.gameFailed = false
		end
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

local SESSION_DIR, SESSION_FILE = "Levian Hub", "Levian Hub/chessbattle_session.json"
local canFS = type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function"
local queueTeleport = queue_on_teleport or (syn and syn.queue_on_teleport) or (fluxus and fluxus.queue_on_teleport)
local session = { AutoExecute = false, AutoMinimize = false }
local autoExecQueued = false
local AUTOEXEC_SOURCE = 'local ok, src = pcall(game.HttpGet, game, "'
	.. SCRIPT_URL
	.. '") local fn = ok and type(src) == "string" and loadstring(src) if fn then fn() else warn("[LevianHub] Auto Execute: failed to load ChessBattle.lua") end'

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
	if env.LevianChessBattle_HookSink == sink then
		env.LevianChessBattle_HookSink = nil
	end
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
env.LevianChessBattle_Cleanup = cleanup
-- for checking what the script is doing: status text and the last log lines
env.LevianChessBattle_Debug = function()
	local calText = cal and string.format("learned (opcode 0x%s, %d args)", hex(cal.args[1]), cal.n) or "not learned"
	return {
		status = statusText,
		log = "Chess Battle v" .. VERSION .. " | PlaceId=" .. tostring(game.PlaceId) .. " | remotes=" .. remoteCount .. " | hook=" .. hookState .. " | move call " .. calText .. "\n" .. table.concat(LOG, "\n"),
	}
end

sSession.CreateButton({ Title = "Unload Script" }, function()
	cleanup()
	env.LevianChessBattle_Cleanup = nil
	env.LevianChessBattle_Debug = nil
end)

print("[Levian Hub] Chess Battle v" .. VERSION .. " | PlaceId=" .. tostring(game.PlaceId))
notify("Levian Hub", "Chess Battle v" .. VERSION .. " loaded", 5)

if session.AutoMinimize then
	task.delay(1, function()
		pcall(function()
			if Main then
				Main.SetVisible(false)
			end
		end)
	end)
end
