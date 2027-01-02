--!nocheck
-- Themed Streets (Roblox only; Kegan's "Yes, build it", 2027-01-02): different shops of one theme near
-- each other on one road make it a street of its own, with an arch and flags over the road, and every
-- one of them earns more coins: 3 different shops +10%, 5 or more +20%. The numbers are Kegan's;
-- don't change them without asking.
--
-- Nothing is saved: a street is worked out from where the buildings and roads are (find), so moving
-- or selling a shop undoes it. apply() adds the extra pay to the web's own merge bonus, on the server
-- and the client, so every way of collecting pays it and every place that shows pay counts it.
-- server/TownView writes each town's arches on its folder (publish, attribute "Streets"), which
-- client/StreetArches draws, in the towns you visit too.

local ThemedStreets = {}

ThemedStreets.STEPS = { { kinds = 3, pay = 0.1 }, { kinds = 5, pay = 0.2 } }
ThemedStreets.GAP = 5 -- tiles of other things there may be between two of a street's shops

-- `kind`: what its shops are called in a sentence. Colours are the arch's.
ThemedStreets.THEMES = {
	{
		id = "tasty", name = "TASTY STREET", kind = "food shops",
		board = "#e8432f", post = "#a82a22", trim = "#ffc531", flags = { "#ffc531", "#ffffff", "#e8503f" },
		shops = { "pizza", "donut", "coffee", "burger", "icecream", "tacos", "diner", "market" },
	},
	{
		id = "motor", name = "MOTOR MILE", kind = "car shops",
		board = "#33415e", post = "#4a566e", trim = "#ff8a1f", flags = { "#ffffff", "#14171d" },
		shops = { "tires", "carwash", "muffler", "lube", "parts", "bodyshop", "tuner", "brakes", "junkyard", "academy", "wraps", "dynolab", "parkade", "engines", "racefab" },
	},
	{
		id = "fun", name = "FUN STREET", kind = "fun places",
		board = "#5b2ea6", post = "#3c1c75", trim = "#35d6e6", flags = { "#ff5fa2", "#35d6e6", "#ffd23f" },
		shops = { "arcade", "bowling", "minigolf", "cinema", "club", "pool", "stadium", "funfair", "waterpark", "aquarium", "planetarium", "symphony", "spacecenter" },
	},
	{
		id = "downtown", name = "DOWNTOWN", kind = "city buildings",
		board = "#1565a8", post = "#1f3f63", trim = "#e9eef5", flags = { "#2f8fe0", "#ffffff", "#ffc531" },
		shops = { "laundry", "motel", "vet", "offices", "postoffice", "firehouse", "library", "school", "hospital", "police", "busdepot", "hq", "highschool", "helipad", "cityhall", "glasstower", "university", "grandhotel" },
	},
}

ThemedStreets.BY_ID = {}
local themeOf: { [string]: any } = {}
for _, t in ThemedStreets.THEMES do
	ThemedStreets.BY_ID[t.id] = t
	for _, id in t.shops do
		themeOf[id] = t
	end
end

-- The theme a building counts for, or nil (homes, decor, event buildings).
function ThemedStreets.theme(def: string): any
	return themeOf[def]
end

-- The extra pay for this many different shops.
function ThemedStreets.pay(kinds: number): number
	local pay = 0
	for _, s in ThemedStreets.STEPS do
		if kinds >= s.kinds then
			pay = s.pay
		end
	end
	return pay
end

function ThemedStreets.payText(pay: number): string
	return `+{math.floor(pay * 100 + 0.5)}%`
end

-- How many different shops the next step asks for, or nil at the top.
function ThemedStreets.nextStep(kinds: number): any
	for _, s in ThemedStreets.STEPS do
		if kinds < s.kinds then
			return s
		end
	end
	return nil
end

local mods: any = nil
local function M(): any
	if mods == nil then
		local game_ = (script :: any).Parent:WaitForChild("Game")
		mods = {
			data = require(game_:WaitForChild("data")) :: any,
			merge = require(game_:WaitForChild("merge")) :: any,
			placement = require(game_:WaitForChild("placement")) :: any,
			store = require(game_:WaitForChild("store")) :: any,
			lualib = require(game_:WaitForChild("lualib_bundle")) :: any,
		}
	end
	return mods
end

-- A building's lot and the way it faces: x, z, w, h in tiles; turn 0 south (+z), 1 east, 2 north, 3 west.
type Lot = { uid: string, def: string, x: number, z: number, w: number, h: number, turn: number }

local function lotsOf(buildings: { any }, roadSet: any): { Lot }
	local m = M()
	local merges = m.merge.mergeGroups(buildings)
	local out: { Lot } = {}
	for _, b in buildings do
		local owner = merges.owner:get(b.uid)
		local g = if owner then merges.groups:get(owner) else nil
		if g then
			-- (A merged block is one building along the street, and all its shops earn.)
			table.insert(out, { uid = b.uid, def = b.def, x = g.x, z = g.z, w = g.w, h = g.h, turn = m.merge.groupTurn(g, roadSet) })
		else
			local turn = m.placement.turnOf(b, roadSet)
			local wh = m.store.lotSize(b.def, b.rot)
			table.insert(out, { uid = b.uid, def = b.def, x = b.x, z = b.z, w = wh[1], h = wh[2], turn = turn % 4 })
		end
	end
	return out
end

export type Street = {
	theme: any,
	axis: string, -- the way the road runs: "x" or "z"
	line: number, -- the road's tile across that way (the lower one of an avenue's two)
	lanes: number, -- 1, or 2 for an avenue
	lo: number, -- its shops' first and last tile along the road
	hi: number,
	defs: { string }, -- its different shops
	uids: { string }, -- every building that earns with it
	pay: number, -- 0 until there are three kinds
}

-- Every street of the town, the ones still short of three kinds too, and which one each shop is on.
local function work(buildings: { any }, roads: { string }): any
	local has: { [string]: boolean } = {}
	for _, k in roads do
		has[k] = true
	end
	-- (Tile by how far along the road and across it, for a road along either way.)
	local function road(axis: string, along: number, line: number): boolean
		return has[if axis == "x" then `{along},{line}` else `{line},{along}`] == true
	end
	local roadSet = M().lualib.__TS__New(M().lualib.Set, roads)
	local lots = lotsOf(buildings, roadSet)
	local groups: { [string]: { any } } = {}
	local order: { string } = {}
	for _, l in lots do
		local theme = themeOf[l.def]
		if not theme then
			continue
		end
		local axis = if l.turn % 2 == 0 then "x" else "z"
		local a0 = if axis == "x" then l.x else l.z
		local a1 = a0 + (if axis == "x" then l.w else l.h) - 1
		local line = if l.turn == 0 then l.z + l.h elseif l.turn == 2 then l.z - 1 elseif l.turn == 1 then l.x + l.w else l.x - 1
		local out = if l.turn == 0 or l.turn == 1 then 1 else -1
		local on: number? = nil
		for a = a0, a1 do
			-- (Its front on a road that runs past it, not on the end of one.)
			if road(axis, a, line) and (road(axis, a - 1, line) or road(axis, a + 1, line)) then
				on = a
				break
			end
		end
		if not on then
			continue
		end
		-- An avenue's two sides are one road.
		local lanes = 1
		local o = line + out
		if road(axis, on, o) and (road(axis, on - 1, o) or road(axis, on + 1, o)) and not road(axis, on, o + out) then
			lanes = 2
			line = math.min(line, o)
		end
		local key = `{theme.id}|{axis}|{line}|{lanes}`
		if not groups[key] then
			groups[key] = {}
			table.insert(order, key)
		end
		table.insert(groups[key], { uid = l.uid, def = l.def, a0 = a0, a1 = a1, on = on, theme = theme, axis = axis, line = line, lanes = lanes })
	end
	local streets: { Street } = {}
	local of: { [string]: Street } = {}
	for _, key in order do
		local list = groups[key]
		table.sort(list, function(a, b)
			if a.a0 ~= b.a0 then
				return a.a0 < b.a0
			end
			return a.uid < b.uid
		end)
		local now: Street? = nil
		local last = 0
		local seen: { [string]: boolean } = {}
		for _, e in list do
			local joined = now ~= nil and e.a0 - (now :: Street).hi - 1 <= ThemedStreets.GAP
			if joined then
				for a = last, e.on do
					joined = joined and road(e.axis, a, e.line)
				end
			end
			if not joined then
				now = { theme = e.theme, axis = e.axis, line = e.line, lanes = e.lanes, lo = e.a0, hi = e.a1, defs = {}, uids = {}, pay = 0 }
				seen = {}
				table.insert(streets, now :: Street)
			end
			local st = now :: Street
			last = math.max(if joined then last else e.on, e.on)
			st.hi = math.max(st.hi, e.a1)
			table.insert(st.uids, e.uid)
			if not seen[e.def] then
				seen[e.def] = true
				table.insert(st.defs, e.def)
			end
			of[e.uid] = st
		end
	end
	for _, st in streets do
		st.pay = ThemedStreets.pay(#st.defs)
	end
	return { streets = streets, of = of, lots = lots, road = road }
end

-- (The store makes a new list whenever a building or road changes, so the same two lists mean the
-- same streets. Weak: a town that closes takes its own with it.)
local cache: { [any]: any } = setmetatable({}, { __mode = "k" }) :: any
function ThemedStreets.find(buildings: { any }, roads: { string }): any
	local got = cache[buildings]
	if got and got.roads == roads and got.n == #buildings then
		return got.value
	end
	local value = work(buildings, roads)
	cache[buildings] = { roads = roads, n = #buildings, value = value }
	return value
end

-- The street a shop is on, or nil.
function ThemedStreets.streetOf(s: any, uid: string): Street?
	return ThemedStreets.find(s.buildings or {}, s.roads or {}).of[uid]
end

function ThemedStreets.bonus(s: any, uid: string): number
	local st = ThemedStreets.streetOf(s, uid)
	return if st then st.pay else 0
end

-- The street a building would be on if it stood there (`uid`: the one being moved).
function ThemedStreets.preview(s: any, def: string, x: number, z: number, rot: number?, uid: string?): Street?
	if not themeOf[def] then
		return nil
	end
	local list = {}
	for _, b in s.buildings or {} do
		if b.uid ~= uid then
			table.insert(list, b)
		end
	end
	table.insert(list, { uid = "?street", def = def, x = x, z = z, rot = rot, level = 1 })
	return work(list, s.roads or {}).of["?street"]
end

-- The shops one short of making a street of the town's, or its bigger pay: shop id to its theme.
function ThemedStreets.wanted(s: any): { [string]: any }
	local out = {}
	for _, st in ThemedStreets.find(s.buildings or {}, s.roads or {}).streets do
		local step = ThemedStreets.nextStep(#st.defs)
		if step and step.kinds - #st.defs == 1 then
			for _, id in st.theme.shops do
				if not table.find(st.defs, id) then
					out[id] = st.theme
				end
			end
		end
	end
	return out
end

-- ── Where the arches and flags stand ────────────────────────────────────────────────────────

export type Stand = { theme: string, kind: string, axis: string, x: number, z: number, lanes: number, pay: number }

-- Everything that stands over a town's roads: an arch where a street starts and another where a long
-- one ends, strings of flags between. Each stands on the line between two tiles (x and z in tiles,
-- the middle of the road), clear of crossroads and, where it can be, of shop doors.
function ThemedStreets.stands(buildings: { any }, roads: { string }): { Stand }
	local found = ThemedStreets.find(buildings, roads)
	local road = found.road
	local out: { Stand } = {}
	local taken: { [string]: { number } } = {}
	local strings: { () -> () } = {} -- (every arch first: the flags fill in between)
	for _, st in found.streets do
		if st.pay <= 0 then
			continue
		end
		local function straight(a: number): boolean
			for l = st.line, st.line + st.lanes - 1 do
				if not road(st.axis, a, l) then
					return false
				end
			end
			return not road(st.axis, a, st.line - 1) and not road(st.axis, a, st.line + st.lanes)
		end
		-- The middles of the lots on both sides, where their doors are.
		local doors: { [number]: boolean } = {}
		for _, l in found.lots do
			local along, wide = if st.axis == "x" then l.x else l.z, if st.axis == "x" then l.w else l.h
			local near, deep = if st.axis == "x" then l.z else l.x, if st.axis == "x" then l.h else l.w
			if near + deep == st.line or near == st.line + st.lanes then
				doors[along + (wide - 1) / 2] = true
			end
		end
		local key = `{st.axis}{st.line}`
		taken[key] = taken[key] or {}
		local function free(e: number, apart: number): boolean
			for _, t in taken[key] do
				if math.abs(t - e) < apart then
					return false
				end
			end
			return straight(e - 0.5) and straight(e + 0.5)
		end
		local function put(kind: string, e: number)
			table.insert(taken[key], e)
			local across = st.line + (st.lanes - 1) / 2
			table.insert(out, {
				theme = st.theme.id, kind = kind, axis = st.axis, lanes = st.lanes, pay = st.pay,
				x = if st.axis == "x" then e else across, z = if st.axis == "x" then across else e,
			})
		end
		-- The best place for one near `want`.
		local function near(want: number, reach: number, off: number?): number?
			local best, bestCost = nil, math.huge
			for e = math.max(st.lo - 1.5, want - reach), math.min(st.hi + 1.5, want + reach) do
				if free(e, 2) and (off == nil or math.abs(e - off) >= 4) then
					local cost = math.abs(e - want) + (if doors[e] then 1.5 else 0)
					if cost < bestCost then
						best, bestCost = e, cost
					end
				end
			end
			return best
		end
		local first = near(st.lo - 0.5, st.hi - st.lo + 2)
		if first then
			put("arch", first)
		end
		local last = first and near(st.hi + 0.5, 3, first)
		if last then
			put("arch", last)
		end
		table.insert(strings, function()
			local flags = 0
			for e = st.lo + 0.5, st.hi - 0.5 do
				if flags < 5 and not doors[e] and free(e, 1.5) then
					put("flags", e)
					flags += 1
				end
			end
		end)
	end
	for _, hang in strings do
		hang()
	end
	return out
end

-- As one line of text for a town folder's attribute, and back.
function ThemedStreets.publish(buildings: { any }, roads: { string }): string
	local out = {}
	for _, s in ThemedStreets.stands(buildings, roads) do
		table.insert(out, `{s.theme},{s.kind},{s.axis},{s.x},{s.z},{s.lanes}`)
	end
	return table.concat(out, ";")
end

function ThemedStreets.read(text: any): { Stand }
	local out = {}
	if type(text) == "string" then
		for line in string.gmatch(text, "[^;]+") do
			local f = string.split(line, ",")
			local x, z, lanes = tonumber(f[4]), tonumber(f[5]), tonumber(f[6])
			if ThemedStreets.BY_ID[f[1]] and x and z and lanes then
				table.insert(out, { theme = f[1], kind = f[2], axis = f[3], x = x, z = z, lanes = lanes, pay = 0 })
			end
		end
	end
	return out
end

-- ── The pay ─────────────────────────────────────────────────────────────────────────────────

local saved: any = nil
-- The web game's modules (Shared.Game.data, .merge, .placement, .store, .lualib_bundle).
function ThemedStreets.apply(m: any)
	if saved then
		return
	end
	mods = m
	local data, merge, game = m.data, m.merge, m.store.useGame
	saved = { m = m, mergeBoosts = merge.mergeBoosts, driverPayout = data.driverPayout, upgradePartsPayout = data.upgradePartsPayout, tapBuilding = game.getState().tapBuilding }

	-- Collecting a block, collecting them all, auto jobs and the welcome back pay all ask this for
	-- each building's bonus.
	merge.mergeBoosts = function(buildings, merges)
		local out = saved.mergeBoosts(buildings, merges)
		for uid, st in ThemedStreets.find(buildings, game.getState().roads or {}).of do
			if st.pay > 0 then
				out:set(uid, (out:get(uid) or 0) + st.pay)
			end
		end
		return out
	end
	-- Only a tap on one shop asks for none, so while that tap runs (it never waits) its bonus is this.
	local tapped = 0
	data.driverPayout = function(d, level, car, boost)
		return saved.driverPayout(d, level, car, if boost == nil and tapped > 0 then tapped else boost)
	end
	data.upgradePartsPayout = function(d, level)
		local parts = saved.upgradePartsPayout(d, level)
		return if tapped > 0 then math.floor(parts * (1 + tapped) + 0.5) else parts
	end
	game.setState({
		tapBuilding = function(uid)
			local s = game.getState()
			tapped = if merge.groupOf(s.buildings, uid) then 0 else ThemedStreets.bonus(s, uid)
			local ok, out = pcall(saved.tapBuilding, uid)
			tapped = 0
			if not ok then
				error(out, 0)
			end
			return out
		end,
	})
end

-- For tests: takes the web's own functions back.
function ThemedStreets._undo()
	if saved then
		local m = saved.m
		m.merge.mergeBoosts, m.data.driverPayout, m.data.upgradePartsPayout = saved.mergeBoosts, saved.driverPayout, saved.upgradePartsPayout
		m.store.useGame.setState({ tapBuilding = saved.tapBuilding })
		saved = nil
	end
end

return ThemedStreets
