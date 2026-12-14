--!strict
-- Roblox only: the Daily Spin's Part and Paint slices show the EXACT part and paint you'd win
-- (Kegan, 2026-12-14: "If the user is going to receive an item we need to have the EXACT item
-- displayed"). The web game rolls the slice and then picks a random part or paint; here that pick
-- is made ahead of time, the same for the whole day, from a seed of the player and the day, so the
-- wheel can draw it before the spin and the server gives that very item if it lands there.
--
-- The odds are the web's own: the slice is still rolled by wheel.rollWheel, and the day's part and
-- paint are drawn with the same choices and weights it uses (modChoices, crateSkins and
-- SKIN_WEIGHT of the Garage Crate). Only which random number draws them changes.
--
-- apply(need) (from shared/Generous.apply, on the server and the client) wraps wheel.rollWheel.
-- The server sets WheelPicks.user to the spinner's user id around the spin (server/Crates).

local WheelPicks = {}

-- The user whose spin is being rolled (server/Crates sets it); nil leaves the web's pick.
WheelPicks.user = nil :: number?

local wheelMod: any = nil
local cratesMod: any = nil
local storeMod: any = nil

-- 32-bit multiply that stays exact in doubles (JS Math.imul, unsigned).
local function imul(a: number, b: number): number
	local al, ah = a % 65536, math.floor(a / 65536) % 65536
	local bl, bh = b % 65536, math.floor(b / 65536) % 65536
	return ((ah * bl + al * bh) % 65536 * 65536 + al * bl) % 4294967296
end

-- A small seeded generator (mulberry32), so the server and every client draw the same numbers
-- (plain Luau has no Random, and the tests run there).
local function seeded(seed: number): () -> number
	local a = seed % 4294967296
	return function(): number
		a = (a + 0x6D2B79F5) % 4294967296
		local t = a
		t = bit32.bxor(t, bit32.rshift(t, 15))
		t = imul(t, bit32.bor(t, 1))
		local u = bit32.bxor(t, bit32.rshift(t, 7))
		t = bit32.bxor(t, (t + imul(u, bit32.bor(t, 61))) % 4294967296)
		t = bit32.bxor(t, bit32.rshift(t, 14))
		return t / 4294967296
	end
end

-- FNV-1a over the text, as the seed.
local function hash(text: string): number
	local h = 2166136261
	for i = 1, #text do
		h = bit32.bxor(h, string.byte(text, i))
		h = imul(h, 16777619)
	end
	return h
end

-- The day's part and paint for this user: { part = drop?, skin = drop? }, each the drop the web's
-- rollWheel would give (kind "mod" with car and mod; kind "skin" or "skindupe" with skin, part and
-- coins). Nil where the web would fall back to coins (no part left to fit, no paint in the pool).
function WheelPicks.picks(userId: number, day: string, level: number, cars: { any }, owned: { skins: { string }, modSkins: { string } }): { part: any?, skin: any? }
	if not cratesMod then
		-- Not applied yet (a preview without the start-up scripts): use the Game modules as they are.
		local Game = (script :: any).Parent:WaitForChild("Game")
		wheelMod = require(Game:WaitForChild("wheel")) :: any
		cratesMod = require(Game:WaitForChild("crates")) :: any
	end
	local wheel, crates = wheelMod, cratesMod
	local garage = crates.crateDef("garage")
	local out: { part: any?, skin: any? } = {}
	-- Separate draws for the part and the paint, so a new car (more parts to pick) doesn't change
	-- the day's paint.
	local rp = seeded(hash(`{userId}:{day}:part`))
	local choices = crates.modChoices(garage, level, cars)
	if #choices > 0 then
		local pick = choices[math.floor(rp() * #choices) + 1]
		out.part = { kind = "mod", car = pick.car, mod = pick.mods[math.floor(rp() * #pick.mods) + 1] }
	end
	local rs = seeded(hash(`{userId}:{day}:paint`))
	local pool = crates.crateSkins(garage)
	if #pool > 0 then
		local sum = 0
		for _, x in pool do
			sum += crates.SKIN_WEIGHT[x.def.tier]
		end
		local q = rs() * sum
		local x = pool[#pool]
		for _, y in pool do
			q -= crates.SKIN_WEIGHT[y.def.tier]
			if q <= 0 then
				x = y
				break
			end
		end
		local have = table.find(if x.part then owned.modSkins else owned.skins, x.id) ~= nil
		if have then
			out.skin = { kind = "skindupe", skin = x.id, part = x.part, coins = wheel.wheelCoins(wheel.wheelSlice(wheel.WHEEL_DUPE).mult, level) }
		else
			out.skin = { kind = "skin", skin = x.id, part = x.part }
		end
	end
	return out
end

-- Puts the day's pick in place of the web's random one when the slice is Part or Paint.
function WheelPicks.apply(need: (string) -> any)
	wheelMod = need("wheel")
	cratesMod = need("crates")
	storeMod = need("store")
	local webRoll = wheelMod.rollWheel
	wheelMod.rollWheel = function(level: number, cars: { any }, owned: any, rand: any)
		local spin = webRoll(level, cars, owned, rand)
		local user = WheelPicks.user
		if user == nil or spin == nil or (spin.slice ~= "part" and spin.slice ~= "skin") then
			return spin
		end
		local p = WheelPicks.picks(user, storeMod.today(), level, cars, owned)
		local drop = if spin.slice == "part" then p.part else p.skin
		if drop then
			spin.open.drop = drop
		end
		return spin
	end
end

return WheelPicks
