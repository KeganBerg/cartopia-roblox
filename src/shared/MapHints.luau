--!strict
-- What the maps (M, the Warp menu's, Velora's: client/Popups/Warp, CityMap) say about the quests and
-- secrets a player has under way, and the nearest place they can warp to for each.
--
-- Kegan, 2026-12-28: "when they are actively searching for multiple part clues when unlocking secret
-- areas ... make sure there is a hint to the location on the map to get the bone key if they are
-- actively at that step". So, for the step they're on, never one they haven't reached:
--
--   * a Side Quest: its next spot (or its giver, to start it or to finish it);
--   * a secret: a circle round where its next clue is (shared/SideQuests.searchArea), never the
--     exact spot. A step that wants several things found (the temple's masks, Dusty Mae's shards, Mr.
--     Vale's pins) has a circle for each one still missing, not one where they're handed in; one
--     that goes on somewhere underground has it round the way in;
--   * the Citywide Mystery ("Line Zero"), once they've looked at the case board.
--
-- Secrets not started have nothing here. Plain arithmetic (tests/maphints).

local roblox: any = (getfenv(1) :: any).game
local function shared(name: string): any
	if roblox then
		return require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)("./" .. name)
end

local Quests = shared("SideQuests")
local Regions = shared("MapRegions")

local Hints = {}

export type Hint = {
	id: string, -- its own name on the map
	quest: string,
	icon: string,
	name: string, -- the card's title
	text: string, -- and what it says
	x: number,
	z: number,
	at: { x: number, z: number }?, -- where it really is (picks the warp nearby; never drawn)
	r: number?, -- a circle this big to search (secrets), or nil: right there
	region: string, -- which map it's on (shared/MapRegions)
	y: number?, -- how high it is, where that's known (GUIDE ME goes to the way in of one underground)
	timed: boolean?, -- against the clock: no warping there
}
type Get = (name: string) -> any -- the player's attribute of this name

-- ---- Steps that want several things found ----------------------------------------------------------

type Part = { id: string, icon: string, name: string, text: string, x: number, z: number }

-- By the flag their step needs: what's still missing, from what the player's screen knows.
local PARTS: { [string]: (get: Get) -> { Part } } = {
	-- The Temple of the Sun's four masks.
	["temple.masks"] = function(get)
		local T = shared("IslandTemple")
		local s = T.decode(get("Temple"))
		local out: { Part } = {}
		for _, id in T.IDS do
			if not s.have[id] then
				local m, at = T.MASKS[id], T.SPOTS[id]
				table.insert(out, { id = id, icon = m.icon, name = m.name, text = `Look round {m.where}.`, x = at.x, z = at.z })
			end
		end
		return out
	end,
	-- Sandglass City's five shards.
	["sand.shards"] = function(get)
		local S = shared("Sandglass")
		local s = S.decode(get("Sandglass"))
		local at = { safe = S.SAFE, mine = S.MINE_OUT, mesa = S.MESA_FOOT, salt = S.MIRAGES[1], slot = S.GLYPHS[1] }
		local out: { Part } = {}
		for _, id in S.SHARDS do
			if not s.have[id] then
				local m, p = S.SHARD[id], (at :: any)[id]
				table.insert(out, { id = id, icon = m.icon, name = m.name, text = m.clue, x = p.x, z = p.z })
			end
		end
		return out
	end,
	-- Mr. Vale's five pins.
	["vale.pins"] = function(get)
		local V, P = shared("Vale"), shared("ValePlaces")
		local s = V.decode(get("Vale"))
		-- (Devil's Drop: the top of its run, where the first flag is.)
		local at = { lake = P.LAKE_MARK, steam = P.CAVE_DOOR, line = P.LINE_PIN, drop = P.FLAGS[1], ridge = P.RIDGE_PIN }
		local out: { Part } = {}
		for _, id in V.ORDER do
			if not s.have[id] then
				local m, p = V.PINS[id], (at :: any)[id]
				table.insert(out, { id = id, icon = m.icon, name = m.name, text = `{m.clue}.`, x = p.x, z = p.z })
			end
		end
		return out
	end,
}

-- What's found so far, for a step whose parts are all in one place (one circle holds them): said
-- after the clue, or (LINES) instead of it, where a story has its own next line.
local COUNTS: { [string]: (get: Get) -> string? } = {
	["sewer.logs"] = function(get)
		local bits = tostring(get("SewerLogs") or "")
		local _, n = string.gsub(bits, "1", "")
		return `{n} of {#shared("Sewer").logPages()} pages found.`
	end,
	["ice.keeps"] = function(get)
		local C = shared("IceCave")
		local bits = tostring(get("IceKeeps") or "")
		local n, near = 0, nil :: string?
		for i, k in C.KEEPS do
			if string.sub(bits, i, i) == "1" then
				n += 1
			elseif not near then
				near = k.hint
			end
		end
		return `{n} of {#C.KEEPS} keepsakes found.{if near then ` One is {string.lower(string.sub(near, 1, 1))}{string.sub(near, 2)}.` else ""}`
	end,
}
local LINES: { [string]: (get: Get) -> string? } = {
	["past55.home"] = function(get)
		local Case = shared("PastCase")
		local line = Case.nextLine(Case.decode(get("PastCase")))
		return if line then `{line}.` else nil
	end,
	["fathom.gate"] = function(get)
		local F = shared("Fathom")
		local line = F.nextLine(F.decode(get("FathomState")))
		return if line then `{line}.` else nil
	end,
}
LINES["fathom.won"] = LINES["fathom.gate"]

-- ---- Steps underground, well away from their way in -------------------------------------------------

-- By quest: the way in for a step, or nil where the step's own spot will do.
local WAY_IN: { [string]: (step: number) -> { x: number, z: number }? } = {
	-- (The temple's rooms are deep under the hill: in by the serpent's mouth, down in the gorge.)
	stoneserpent = function(step)
		local q = Quests.byId.stoneserpent
		return if step >= 2 and step < #q.steps then q.steps[1] else nil
	end,
	-- (The forge's rooms are deep in the mountain, and its drive ends in the sea: in by its door.)
	emberforge = function(step)
		return if step >= 2 then Quests.byId.emberforge.steps[1] else nil
	end,
	-- (The glacier's crevasses: down by the lodge's cellar.)
	cometvault = function(step)
		return if step == 5 or step == 6 then Quests.byId.cometvault.steps[4] else nil
	end,
	-- (The city under the sand: in by its gate.)
	sandglass = function(step)
		return if step >= 4 and step <= 8 then shared("Sandglass").GATE else nil
	end,
	-- (No road or stair leads down to Ashgate: the subway in Velora Square does.)
	station13 = function(_step)
		return shared("LineZero").places().board
	end,
}

-- ---- What to show ------------------------------------------------------------------------------------

-- Everyday Side Quests with something for this player to do.
function Hints.quests(progress: { [string]: number }): { Hint }
	local out: { Hint } = {}
	for _, q in Quests.LIST do
		if q.secret or not q.giver then
			continue
		end
		local step = progress[q.id] or 0
		if step >= Quests.DONE or (step == 0 and not Quests.offered(q, progress)) then
			continue
		end
		-- (The story's missions, shared/Story: a gold star.)
		local story = q.story ~= nil
		local s: any = q.steps[step]
		local at = if s then s else q.giver
		local text = if s then s.text elseif step == 0 then `Talk to {q.giver.name} to start it.` else `Head back to {q.giver.name}.`
		table.insert(out, {
			id = q.id,
			quest = q.id,
			icon = if story then "⭐" elseif step == 0 then "❗" else "📜",
			name = q.name,
			text = text,
			x = at.x,
			z = at.z,
			y = at.y,
			region = Regions.at(at.x, at.z).id,
			timed = s ~= nil and s.timed ~= nil,
		})
	end
	return out
end

-- The secrets under way: a circle to search for each clue they're after.
Hints.PART_R = 180 -- a part's circle (one that isn't the quest's own spot)
function Hints.clues(progress: { [string]: number }, get: Get): { Hint }
	local out: { Hint } = {}
	for _, q in Quests.LIST do
		local step = progress[q.id] or 0
		local cx, cz, r = Quests.searchArea(q, step, progress)
		if not cx then
			continue
		end
		local n = math.max(1, step)
		local st = q.steps[n]
		local needs = st and st.needs
		-- (Something odd in what's found never costs them the circle.)
		local okParts, parts = pcall(function(): { Part }
			local find = needs and PARTS[needs]
			return if find then find(get) else {}
		end)
		if okParts and #parts > 0 then
			for k, p in parts do
				local px, pz = Quests.around(q.id .. p.id, k, p.x, p.z, Hints.PART_R)
				table.insert(out, { id = `{q.id}_{p.id}`, quest = q.id, icon = "🔍", name = `{p.icon} {p.name}`, text = p.text, x = px, z = pz, at = { x = p.x, z = p.z }, r = Hints.PART_R, region = Regions.at(p.x, p.z).id })
			end
			continue
		end
		local x, y, z = Quests.target(q, n)
		local okWay, way = pcall(function()
			local find = WAY_IN[q.id]
			return if find then find(n) else nil
		end)
		if okWay and way then
			x, y, z = way.x, nil, way.z
			cx, cz = Quests.around(q.id, n, x, z, r)
		end
		local text = if step <= 0 then "The way on is somewhere in this circle." else Quests.hint(q, n) or "Look round here."
		pcall(function()
			local count, line = needs and COUNTS[needs], needs and LINES[needs]
			if count then
				text ..= ` {count(get)}`
			elseif line then
				text = line(get) or text
			end
		end)
		table.insert(out, { id = q.id, quest = q.id, icon = "🔍", name = q.name, text = text, x = cx, z = cz, at = { x = x, z = z }, r = r, y = y, region = Regions.at(x, z).id, timed = needs ~= nil and string.sub(needs, 1, 4) == "Leg:" })
	end
	-- The map in the toolbox on Mango Key (shared/PrisonClue): round the old tunnel, until its gate's open.
	pcall(function()
		local Prison = shared("Prison")
		local s = Prison.decode(get("Blackgull"))
		if s.tip and not s.gate and Quests.byId[Prison.QUEST] then
			local Gull = shared("Blackgull")
			local x, z = Gull.at(Gull.TUNNEL, Gull.TUNNEL_IN)
			local G = { x = x, z = z }
			local gx, gz = Quests.around(Prison.QUEST, 0, G.x, G.z, Hints.PART_R)
			table.insert(out, { id = Prison.QUEST, quest = Prison.QUEST, icon = "🔍", name = "The Toolbox Map", text = "An old tunnel through these cliffs leads out to the prison.", x = gx, z = gz, at = { x = G.x, z = G.z }, r = Hints.PART_R, region = Regions.at(G.x, G.z).id })
		end
	end)
	return out
end

-- The Citywide Mystery's clue to solve now, once they've seen the case board: at the board, or
-- where Nora's own hint has already sent them. view: shared/LineZero.view, as their screen has it.
function Hints.mystery(view: any, now: number): Hint?
	local Zero = shared("LineZero")
	if type(view) ~= "table" or type(view.solved) ~= "table" or (view.seen or 0) < 1 then
		return nil
	end
	local k = Zero.current(view)
	if not k then
		return nil
	end
	local P = Zero.places()
	local level = Zero.hintLevel(k, now)
	local at = if k == 2 and level >= 2 then P.carriage elseif k == 4 then P.signal else P.board
	local r = 200
	local x, z = Quests.around("linezero", k, at.x, at.z, r)
	return { id = "linezero", quest = "linezero", icon = "🔍", name = Zero.CLUES[k].name, text = Zero.hint(k, now), x = x, z = z, at = { x = at.x, z = at.z }, r = r, region = Regions.at(at.x, at.z).id }
end

-- The Breakaway (shared/Breakaway), for everyone: a circle where it was last seen, and where it's off to
-- next. info reads the server's folder of attributes (server/Breakaway), get the player's own; now: the
-- server's clock.
Hints.SEEN_R = { main = 850, desert = 420, snow = 420 }
local SEEN_STEP = 1500 -- studs of its way between one sighting and the next
function Hints.wild(info: Get, get: Get, now: number, day: number): Hint?
	local B = shared("Breakaway")
	local k, s, mode = info("Place"), info("S"), info("Mode")
	if type(k) ~= "number" or not B.PLACES[k] or type(s) ~= "number" then
		return nil
	end
	local on = k % #B.PLACES + 1
	local text
	if mode == "travel" then
		-- (On its way over: the hunt's where it's going.)
		k, s = on, 0
		on = k % #B.PLACES + 1
		text = `Racing {(string.gsub(B.PLACES[k].at, "^%a+", "to"))} right now!`
	elseif mode == "gone" or mode == "held" then
		text = `Someone caught it {B.PLACES[k].at}! It'll break loose again in a minute.`
	else
		text = `Last seen {B.PLACES[k].at}. Follow its two black tyre marks and its sparks!`
	end
	local why = select(2, B.chaseFor(B.decode(get("Breakaway")), k, day))
	if why == "today" then
		text ..= " You've won today's link, so chase it again tomorrow."
	elseif why == "again" then
		text ..= " You've caught it today, so chase it again tomorrow."
	else
		if why == "have" then
			text ..= " You have this link already."
		end
		local _, ends = B.due(now)
		local left = math.max(1, math.ceil((ends - now) / 60))
		if mode ~= "travel" then
			text ..= ` Next stop: {(string.gsub(B.PLACES[on].at, "^%a+ ", ""))}, in {left} min.`
		end
	end
	local step = math.floor(s / SEEN_STEP)
	local x, _, z = B.at(B.way(k), step * SEEN_STEP)
	local region = Regions.at(x, z).id
	local r = Hints.SEEN_R[region] or Hints.SEEN_R.main
	local cx, cz = Quests.around("breakaway", step % 1000, x, z, r)
	return { id = "breakaway", quest = "breakaway", icon = "🔗", name = B.NAME, text = text, x = cx, z = cz, at = { x = x, z = z }, r = r, region = region }
end

-- ---- Where to warp to for one ------------------------------------------------------------------------

export type Stop = { to: string, name: string, x: number, z: number }

-- Everywhere this player can warp to now (client/Popups/Warp travel's ids). found: whether they've
-- found a place or a secret.
function Hints.stops(P: any, found: (id: string) -> boolean): { Stop }
	local out: { Stop } = { { to = "hub", name = "the Hub", x = 0, z = 0 } }
	for _, p in P.LIST do
		if p.id == "raceway" then
			table.insert(out, { to = "raceway", name = p.name, x = p.x, z = p.z })
		elseif found(p.id) then
			local s = P.spot(p.id)
			if s then
				table.insert(out, { to = `place:{p.id}`, name = p.name, x = s.x, z = s.z })
			end
		end
	end
	for _, sec in P.SECRETS do
		if found(sec.id) then
			local s = P.secretSpot(sec.id)
			-- (Not one down inside another secret: the Depths' seal.)
			if s and not s.deep then
				table.insert(out, { to = `secret:{sec.id}`, name = sec.name, x = s.x, z = s.z })
			end
		end
	end
	return out
end

-- The stop nearest (x, z), or nil when they're about as near already. (mx, mz: where they are.)
Hints.WORTH = 250 -- studs a warp must save
function Hints.nearest(stops: { Stop }, x: number, z: number, mx: number?, mz: number?): Stop?
	local best: Stop?, bestD = nil, math.huge
	for _, s in stops do
		local d = math.sqrt((s.x - x) ^ 2 + (s.z - z) ^ 2)
		if d < bestD then
			best, bestD = s, d
		end
	end
	if mx and mz and math.sqrt((mx - x) ^ 2 + (mz - z) ^ 2) < bestD + Hints.WORTH then
		return nil
	end
	return best
end

return Hints
