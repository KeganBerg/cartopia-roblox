--!nocheck
-- Writes every furnished room as JSON on stdout, with its people's spots, for
-- tools/check/facing.mjs: each shop kind (shared/Interiors) at a narrow, middling, wide and very
-- wide frontage, laid out both ways round (a shop is mirrored across its door by seed), and a
-- spread of tower floors (shared/Floors).
--
--   luau tools/check/roomdump.luau > rooms.json

local Metro = require("../../src/shared/Metro")
local Interiors = require("../../src/shared/Interiors")
local Floors = require("../../src/shared/Floors")

local function enc(v: any): string
	local t = type(v)
	if t == "number" then
		if v ~= v or v == math.huge or v == -math.huge then
			return "0"
		end
		return string.format("%.4f", v)
	elseif t == "string" then
		return '"' .. v:gsub("\\", "\\\\"):gsub('"', '\\"'):gsub("\n", "\\n") .. '"'
	elseif t == "boolean" then
		return tostring(v)
	elseif t == "table" then
		if #v > 0 or next(v) == nil then
			local o = {}
			for i, x in ipairs(v) do
				o[i] = enc(x)
			end
			return "[" .. table.concat(o, ",") .. "]"
		end
		local o = {}
		for k, x in pairs(v) do
			if type(x) ~= "function" then
				table.insert(o, enc(tostring(k)) .. ":" .. enc(x))
			end
		end
		return "{" .. table.concat(o, ",") .. "}"
	end
	return "null"
end

local rooms = {}
-- (Seeds: the first that lays a kind out one way round, and the first the other way.)
-- (Hollowmere Lodge's rooms and the resort's huts are each built once, at one width: that one.)
local BUILT: { [string]: number } = {}
for _, u in require("../../src/shared/SnowPlaces").units() do
	BUILT[u.kind] = u.w
end
for _, u in require("../../src/shared/SnowSlopes").units() do
	BUILT[u.kind] = u.w
end
for _, k in Interiors.ALL do
	local seeds = {}
	local seen = {}
	for seed = 1, 200 do
		local m = Interiors.look(k, seed).mirror
		if seen[m] == nil then
			seen[m] = true
			table.insert(seeds, seed)
		end
	end
	for _, seed in seeds do
		for _, W in if BUILT[k] then { BUILT[k] } else { 22, 34, 48, 60 } do
			local pieces, spots = Interiors.unit(k, W, seed, { name = "SIGN", font = "LuckiestGuy" })
			table.insert(rooms, {
				name = `{k} shop, {W} wide, seed {seed}`,
				pieces = pieces,
				spots = spots,
				-- (Inside its walls, behind the glass, under the ceiling.)
				box = { -W / 2 + 0.35, W / 2 - 0.35, 0.1, Interiors.DEPTH - 0.4, Interiors.HEIGHT - 0.3 },
			})
		end
	end
end
local lobbies = Metro.lobbies()
for i = 1, #lobbies, 4 do
	local plan = Floors.plan(lobbies[i], i)
	for k = 1, #plan, math.max(1, #plan // 6) do
		local f = plan[k]
		local pieces, spots = Floors.room(f)
		table.insert(rooms, {
			name = `{f.kind} floor {k} of lobby tower {i}`,
			pieces = pieces,
			spots = spots,
			box = { -f.W / 2 + 0.4, f.W / 2 - 0.4, -f.D / 2 + 0.4, f.D / 2 - 0.4, Floors.H - 0.3 },
		})
	end
end
print(enc(rooms))
