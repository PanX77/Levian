-- Levian Hub | RoChess (RoChess.lua)
-- Auto Play dan Hint untuk RoChess! (PlaceId 130878180532794) memakai LevianUI. discord.gg/Mc2YpMT2cF
-- Cara kerja (berdasarkan hasil ChessScan):
--   * Posisi dibaca dari ReplicatedStorage.ChessClient.App.session (kind "bot"/"online", myColor, ucis = daftar langkah UCI).
--   * Langkah terbaik dihitung engine catur yang ada di dalam file ini (bukan engine game).
--   * Langkah dimainkan lewat papan game sendiri (BoardView:pressSquare). Kalau gagal dicoba App.onBoardMove,
--     App.playMove, lalu remote Action (online). Tiap cara diverifikasi lewat session.ucis sebelum cara lain dicoba.
-- Catatan kerja (tanpa UI): getgenv().LevianRoChess_Debug() mengembalikan { status = ..., log = ... }.

local UI_URL = "https://raw.githubusercontent.com/PanX77/Levian/refs/heads/main/LevianUI.lua"
local SCRIPT_URL = "https://raw.githubusercontent.com/PanX77/Levian/refs/heads/main/RoChess.lua"
local DISCORD = "https://discord.gg/Mc2YpMT2cF"
local VERSION = "1.0.0"

local env = getgenv()

-- menjalankan ulang script = instansi lama dimatikan dulu
if type(env.LevianRoChess_Cleanup) == "function" then
	pcall(env.LevianRoChess_Cleanup)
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
-- Reading the game
----------------------------------------------------------------------
local A = nil
local function loadApp()
	if type(A) == "table" then
		return A
	end
	local ok, res = pcall(function()
		local cc = ReplicatedStorage:FindFirstChild("ChessClient")
		local m = cc and cc:FindFirstChild("App")
		if not m then
			return nil
		end
		return require(m)
	end)
	if ok and type(res) == "table" then
		A = res
		log("Game module loaded: ChessClient.App")
		return A
	end
	if not ok then
		logOnce("req:" .. tostring(res), "Could not require ChessClient.App: " .. tostring(res))
	else
		logOnce("nomodule", "ChessClient.App was not found. Is this RoChess?")
	end
	return nil
end

local function normColor(c)
	if c == 1 or c == "white" or c == "White" or c == "w" then
		return 1
	end
	if c == -1 or c == "black" or c == "Black" or c == "b" then
		return -1
	end
	return nil
end

local STD_VARIANT = { standard = true, std = true, chess = true, classic = true, [""] = true }
local STD_FEN_HEAD = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq"

-- returns a table with the game, or nil plus the status text to show
local function readGame()
	local app = loadApp()
	if not app then
		return nil, "RoChess modules not found"
	end
	local s = app.session
	if type(s) ~= "table" then
		return nil, "Waiting for a game"
	end
	local kind = s.kind
	if kind ~= "bot" and kind ~= "online" then
		return nil, "Waiting for a game"
	end
	local v = s.variant
	if v ~= nil and v ~= false and not STD_VARIANT[tostring(v)] then
		logOnce("variant:" .. tostring(v), "Variant game: " .. tostring(v) .. " (not supported)")
		return nil, "Variants are not supported"
	end
	local sf = s.startFen
	if sf ~= nil and sf ~= false and not (type(sf) == "string" and string.sub(sf, 1, #STD_FEN_HEAD) == STD_FEN_HEAD) then
		logOnce("startfen", "Custom start position (not supported)")
		return nil, "Custom start positions are not supported"
	end
	local ucis = s.ucis
	local me = normColor(s.myColor)
	if type(ucis) ~= "table" or not me then
		return nil, "Waiting for a game"
	end
	local n = #ucis
	logOnce("game:" .. tostring(s), string.format("Game: kind=%s, color=%s, moves so far=%d", tostring(kind), me == 1 and "white" or "black", n))
	local toMove = (n % 2 == 0) and 1 or -1
	local eng = s.engine
	if type(eng) == "table" and (eng.side == 1 or eng.side == -1) and eng.side ~= toMove then
		logOnce("side:" .. tostring(s), "Side to move differs: game says " .. tostring(eng.side) .. ", move list says " .. tostring(toMove))
		return nil, "Position mismatch"
	end
	return { app = app, s = s, ucis = ucis, n = n, me = me, toMove = toMove, over = s.over == true, kind = kind }
end

-- the built in engine follows the game's move list
local sync = { s = nil, n = 0, last = nil, ok = false }
local function syncEngine(g)
	if sync.s == g.s and sync.ok and (sync.n == 0 or g.ucis[sync.n] == sync.last) then
		for i = sync.n + 1, g.n do
			local u = g.ucis[i]
			if type(u) ~= "string" or not Engine.play(u) then
				sync.ok = false
				return false, i, u
			end
			sync.n, sync.last = i, u
		end
		return true
	end
	Engine.setFen(Engine.START_FEN)
	if sync.s ~= g.s then
		Engine.newGame()
	end
	sync.s, sync.n, sync.last, sync.ok = g.s, 0, nil, true
	for i = 1, g.n do
		local u = g.ucis[i]
		if type(u) ~= "string" or not Engine.play(u) then
			sync.ok = false
			return false, i, u
		end
		sync.n, sync.last = i, u
	end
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
		local app = g.app
		local bottom = app.bottomBar
		local top = app.topBar
		local bc = nil
		if type(app.bottomColor) == "function" then
			bc = normColor(app.bottomColor())
		end
		local bar = bottom
		if bc ~= nil and bc ~= g.me then
			bar = top
		end
		local label = type(bar) == "table" and bar.clockText
		if label == nil then
			return nil
		end
		return parseClock(label.Text)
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
local hintFrames = {}
local function clearHint()
	for _, f in ipairs(hintFrames) do
		pcall(function()
			f:Destroy()
		end)
	end
	hintFrames = {}
end

local function showHint(app, uci)
	clearHint()
	local board = app.board
	local frame = type(board) == "table" and board.frame or nil
	if typeof(frame) ~= "Instance" then
		return
	end
	local flipped = board.flipped == true
	local function mark(sq, color)
		local f = string.find("abcdefgh", string.sub(sq, 1, 1), 1, true)
		local r = tonumber(string.sub(sq, 2, 2))
		if not f or not r then
			return
		end
		f, r = f - 1, r - 1
		local col, row = f, 7 - r
		if flipped then
			col, row = 7 - f, r
		end
		local ok, fr = pcall(function()
			local x = Instance.new("Frame")
			x.Name = "LevianHint"
			x.BackgroundColor3 = color
			x.BackgroundTransparency = 0.45
			x.BorderSizePixel = 0
			x.Size = UDim2.fromScale(1 / 8, 1 / 8)
			x.Position = UDim2.fromScale(col / 8, row / 8)
			x.ZIndex = 60
			x.Active = false
			pcall(function()
				x.Interactable = false
			end)
			x.Parent = frame
			return x
		end)
		if ok then
			hintFrames[#hintFrames + 1] = fr
		end
	end
	mark(string.sub(uci, 1, 2), Color3.fromRGB(255, 200, 0))
	mark(string.sub(uci, 3, 4), Color3.fromRGB(60, 220, 120))
end

----------------------------------------------------------------------
-- Playing a move
----------------------------------------------------------------------
-- how the board names its squares: a function alg -> key, found by comparing with my own position
-- (nil when several namings fit equally well, which happens in a position that is the same upside down)
local PIECE_LETTER = { "P", "N", "B", "R", "Q", "K" }
local function squareKeys(app)
	local board = app.board
	if type(board) ~= "table" then
		return nil
	end
	local mine = Engine.occupied()
	local function fileOf(a)
		return string.find("abcdefgh", string.sub(a, 1, 1), 1, true) - 1
	end
	local function rankOf(a)
		return tonumber(string.sub(a, 2, 2))
	end
	local function codeOf(a)
		local p = Engine.pieceAt(a)
		return (p > 0 and "w" or "b") .. PIECE_LETTER[p > 0 and p or -p]
	end
	local cands = {
		{ "name", function(a) return a end },
		{ "0-based from a1", function(a) return (rankOf(a) - 1) * 8 + fileOf(a) end },
		{ "1-based from a1", function(a) return (rankOf(a) - 1) * 8 + fileOf(a) + 1 end },
		{ "0-based from a8", function(a) return (8 - rankOf(a)) * 8 + fileOf(a) end },
		{ "1-based from a8", function(a) return (8 - rankOf(a)) * 8 + fileOf(a) + 1 end },
	}
	for _, field in ipairs({ "position", "pieces" }) do
		local pos = board[field]
		if type(pos) == "table" then
			local occ, cnt = {}, 0
			for k, v in pairs(pos) do
				if v ~= nil and v ~= false and v ~= "" and v ~= 0 then
					occ[k] = true
					cnt = cnt + 1
				end
			end
			if cnt >= #mine and cnt <= #mine + 2 then
				local fitting = {}
				for _, c in ipairs(cands) do
					local fits, score = true, 0
					for _, a in ipairs(mine) do
						local k = c[2](a)
						if not occ[k] then
							fits = false
							break
						end
						if pos[k] == codeOf(a) then
							score = score + 1
						end
					end
					if fits then
						fitting[#fitting + 1] = { c = c, score = score }
					end
				end
				table.sort(fitting, function(x, y) return x.score > y.score end)
				if #fitting >= 1 and (#fitting == 1 or fitting[1].score > fitting[2].score) then
					logOnce("keys:" .. field .. fitting[1].c[1], "Board squares are keyed by: " .. fitting[1].c[1] .. " (" .. field .. ")")
					return fitting[1].c[2]
				elseif #fitting > 1 then
					logOnce("keys:ambiguous", "Square keys are ambiguous for now (" .. fitting[1].c[1] .. " or " .. fitting[2].c[1] .. "), board methods wait for a lopsided position")
					return nil
				end
			end
		end
	end
	logOnce("keys:none", "Could not work out how the board names squares; using names like e2")
	return cands[1][2]
end

local function isPromotion(uci)
	local p = Engine.pieceAt(string.sub(uci, 1, 2))
	local rank = string.sub(uci, 4, 4)
	return (p == 1 and rank == "8") or (p == -1 and rank == "1")
end

-- true when the move list grew (the game accepted a move)
local function waitMove(g, timeout)
	local t = os.clock()
	while true do
		if not alive or g.app.session ~= g.s then
			return false
		end
		if #g.s.ucis > g.n then
			return true
		end
		if g.s.over == true or os.clock() - t >= timeout then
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

local METHODS = {
	{
		name = "board click",
		wait = 0.8,
		run = function(g, uci, keys)
			local board = g.app.board
			if type(board) ~= "table" or type(board.pressSquare) ~= "function" then
				error("no pressSquare")
			end
			if not keys then
				error("unknown square keys")
			end
			if type(board.deselect) == "function" then
				pcall(board.deselect, board)
			end
			board:pressSquare(keys(string.sub(uci, 1, 2)))
			task.wait(0.1)
			board:pressSquare(keys(string.sub(uci, 3, 4)))
		end,
	},
	{
		name = "onBoardMove",
		wait = 0.8,
		run = function(g, uci, keys)
			local f = g.app.onBoardMove
			if type(f) ~= "function" then
				error("no onBoardMove")
			end
			if not keys then
				error("unknown square keys")
			end
			local promo = #uci >= 5 and string.sub(uci, 5, 5) or nil
			f(keys(string.sub(uci, 1, 2)), keys(string.sub(uci, 3, 4)), promo, false)
		end,
	},
	{
		name = "playMove",
		wait = 0.8,
		run = function(g, uci)
			local f = g.app.playMove
			if type(f) ~= "function" then
				error("no playMove")
			end
			f(uci)
		end,
	},
	{
		name = "remote",
		wait = 1.6,
		run = function(g, uci)
			if g.kind ~= "online" then
				error("not an online game")
			end
			local rem = ReplicatedStorage.Chess.Remotes.Action
			rem:FireServer({ type = "move", id = g.s.id, uci = uci, ply = #g.s.ucis })
		end,
	},
}
local preferred = nil

-- returns true when the game accepted the move, or nil plus "unexpected" when another move got played
local function playMove(g, uci)
	local keys = squareKeys(g.app)
	local promo = isPromotion(uci)
	local st = type(g.app.settings) == "table" and g.app.settings or nil
	local bs = type(g.app.board) == "table" and type(g.app.board.settings) == "table" and g.app.board.settings or nil
	local prevA, prevB
	if promo then
		if st then
			prevA = st.autoQueen
			st.autoQueen = true
		end
		if bs and bs ~= st then
			prevB = bs.autoQueen
			bs.autoQueen = true
		end
	end
	local order = {}
	for _, m in ipairs(METHODS) do
		if m.name == preferred then
			table.insert(order, 1, m)
		else
			order[#order + 1] = m
		end
	end
	local result = false
	for _, m in ipairs(order) do
		if not alive or g.app.session ~= g.s then
			break
		end
		if #g.s.ucis > g.n then
			-- a slow method from before did work after all
			result = true
			break
		end
		local ok, err = pcall(m.run, g, uci, keys)
		if not ok then
			log("Move method " .. m.name .. " failed: " .. tostring(err))
		elseif waitMove(g, m.wait) then
			preferred = m.name
			log("Played " .. uci .. " with " .. m.name)
			result = true
			break
		else
			log("Move method " .. m.name .. " did nothing")
			if type(g.app.board) == "table" and type(g.app.board.deselect) == "function" then
				pcall(g.app.board.deselect, g.app.board)
			end
		end
	end
	if promo then
		if st then
			st.autoQueen = prevA
		end
		if bs and bs ~= st then
			bs.autoQueen = prevB
		end
	end
	if result and #g.s.ucis == g.n + 1 and not sameMove(uci, g.s.ucis[g.n + 1]) then
		log("Unexpected move played: " .. tostring(g.s.ucis[g.n + 1]) .. " instead of " .. uci)
		return nil, "unexpected"
	end
	return result
end

----------------------------------------------------------------------
-- The turn loop
----------------------------------------------------------------------
local cache = nil -- the best move already found, keyed by the position (its hash)
local failCount, failUntil = 0, 0

local function stillMyTurn(g)
	return alive and g.app.session == g.s and g.s.over ~= true and #g.s.ucis == g.n
end

local function humanDelay(g)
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
		if not stillMyTurn(g) or not S.autoPlay then
			return false
		end
		task.wait(0.1)
	end
	return true
end

local function giveUp(text)
	S.autoPlay = false
	setStatus(text)
	notify("RoChess", text .. " Auto Play is off.", 6)
	if autoToggle then
		pcall(autoToggle.SetValue, false)
	end
end

local function handleTurn(g)
	local ok, badAt, badMove = syncEngine(g)
	if not ok then
		log("Cannot replay move " .. tostring(badAt) .. ": " .. tostring(badMove))
		setStatus("Move list out of sync")
		return
	end
	local h1, h2 = Engine.hash()
	local res = nil
	if cache and cache.h1 == h1 and cache.h2 == h2 then
		res = cache.res
	end
	if not res then
		setStatus("Thinking...")
		local s, startN = g.s, g.n
		local function abort()
			return not alive or (not S.autoPlay and not S.hint) or g.app.session ~= s or #s.ucis ~= startN or s.over == true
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
		showHint(g.app, res.uci)
		setStatus(label)
	end
	if not S.autoPlay then
		return
	end
	setStatus(S.hint and label or "Playing " .. res.uci)
	if not humanDelay(g) or not stillMyTurn(g) then
		return
	end
	local done, why = playMove(g, res.uci)
	if done then
		failCount = 0
		clearHint()
	elseif why == "unexpected" then
		giveUp("Another move was played than planned.")
	elseif stillMyTurn(g) then
		failCount = failCount + 1
		failUntil = os.clock() + 2
		log("No move method worked for " .. res.uci .. " (" .. failCount .. "/" .. MAX_FAILS .. ")")
		if failCount >= MAX_FAILS then
			failCount = 0
			giveUp("Could not play the move.")
		else
			setStatus("Move failed, retrying...")
		end
	end
end

local function tick()
	local g, why = readGame()
	if not g then
		clearHint()
		setStatus(why)
		return
	end
	if g.over then
		clearHint()
		setStatus("Game over")
		return
	end
	if g.toMove ~= g.me then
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
Main = Library.CreateMain({ Title = "LevianHub", Desc = " | RoChess" })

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
		notify("Auto Play ON", "Playing your moves automatically", 3)
	else
		notify("Auto Play OFF", "Stopped playing for you", 2)
	end
	log("Auto Play " .. (v and "ON" or "OFF"))
end)
sPlay.CreateToggle({ Title = "Show Hint", Desc = "Marks the best move on the board" }, function(v)
	S.hint = v
	if not v then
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

local SESSION_DIR, SESSION_FILE = "Levian Hub", "Levian Hub/rochess_session.json"
local canFS = type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function"
local queueTeleport = queue_on_teleport or (syn and syn.queue_on_teleport) or (fluxus and fluxus.queue_on_teleport)
local session = { AutoExecute = false, AutoMinimize = false }
local autoExecQueued = false
local AUTOEXEC_SOURCE = 'local ok, src = pcall(game.HttpGet, game, "'
	.. SCRIPT_URL
	.. '") local fn = ok and type(src) == "string" and loadstring(src) if fn then fn() else warn("[LevianHub] Auto Execute: failed to load RoChess.lua") end'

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
env.LevianRoChess_Cleanup = cleanup
-- for checking what the script is doing: status text and the last log lines
env.LevianRoChess_Debug = function()
	return { status = statusText, log = "RoChess v" .. VERSION .. " | PlaceId=" .. tostring(game.PlaceId) .. "\n" .. table.concat(LOG, "\n") }
end

sSession.CreateButton({ Title = "Unload Script" }, function()
	cleanup()
	env.LevianRoChess_Cleanup = nil
	env.LevianRoChess_Debug = nil
end)

print("[Levian Hub] RoChess v" .. VERSION .. " | PlaceId=" .. tostring(game.PlaceId))
notify("Levian Hub", "RoChess v" .. VERSION .. " loaded", 5)

if session.AutoMinimize then
	task.delay(1, function()
		pcall(function()
			if Main then
				Main.SetVisible(false)
			end
		end)
	end)
end
