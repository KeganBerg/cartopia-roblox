--!strict
-- Police chases on the server (shared/Chase; the chase itself is drawn on each player's own
-- screen by client/Police, so the server can't see the police). It keeps each player's chase as
-- they say it goes, within the rules it can check (shared/Chase: a chase starts in a city, stars
-- can't come faster than MIN_STAR apart, an escape needs LOSE_TIME of chase and paid escapes are
-- ESCAPE_GAP apart), pays the bounty (Kegan's prizes, 2026-12-23), keeps each player's record in
-- the "Chase_v1" DataStore (titles, five-star escapes for the Vandal), shows their title over their
-- head, and keeps this week's MOST WANTED board (longest time survived at five stars) on its sign
-- in front of Velora's police station.
--
-- Remote (ReplicatedStorage.Cartopia.Chase, a RemoteEvent), client -> server:
--   ("start")            wanted (one star)
--   ("star", n)          up to n stars
--   ("escape")           lost them or hid: pays the bounty
--   ("busted")           caught: the bounty's gone
--   ("stop")             the chase ended without either (left the city, chases turned off)
-- After paying it sets the player's "ChasePrize" attribute ("<n>|<json { stars, coins, xp, gems,
-- title?, car? }>") for client/Popups/ChasePrize's card, and "ChaseTitle" (the best title's name).

-- (Plain Luau for the tests: no Roblox there.)
local roblox: any = (getfenv(1) :: any).game
local Shared: any = if roblox then roblox:GetService("ReplicatedStorage"):WaitForChild("Shared") else nil
local Chase = (if Shared then require(Shared:WaitForChild("Chase")) else (require :: any)("../shared/Chase")) :: any
local CityStreets = (if Shared then require(Shared:WaitForChild("CityStreets")) else (require :: any)("../shared/CityStreets")) :: any

local Server = {}

Server.STORE = "Chase_v1"
local TOP = 10
local FRESH = 30

export type Deps = {
	towns: any,
	data: any,
	-- Pays coins, XP and gems (and a car model id, once) into the player's town; true if it went in.
	pay: (userId: number, p: { coins: number, xp: number, gems: number, car: string? }) -> boolean,
	week: () -> string,
	-- DataStores, or nil to keep everything in memory (tests, the emulator).
	plain: ((name: string) -> any)?,
	ordered: ((name: string) -> any)?,
	clock: () -> number,
	-- The best PI among a player's own cars (Roblox only: the duty car's PI).
	bestPI: ((userId: number) -> number)?,
}

-- (heist: forced on by a heist's alarm, server/Heists; its end goes to `heist` below, not the bounty.)
type Live = { started: number, stars: number, starAt: number, five: number?, heist: boolean? }

-- A player cop closing in on a wanted player: who, and how far the BUSTED bar's filled (0..1).
type Bust = { cop: number, fill: number }

export type State = {
	deps: Deps,
	records: { [number]: any },
	live: { [number]: Live },
	lastPaid: { [number]: number },
	notes: number,
	-- This week's board in memory (no DataStores), names, and a cached read.
	mem: { [string]: { [number]: number } },
	names: { [number]: string },
	cache: { at: number, week: string, rows: { { id: number, name: string, secs: number } } }?,
	-- Player cops: who's on duty, the busts closing in, when each cop was last paid (and for whom).
	duty: { [number]: boolean },
	busting: { [number]: Bust },
	copPaid: { [number]: number },
	pairPaid: { [string]: number },
	-- A heist's chase ending (server/Heists): "escape" or "busted".
	heist: ((userId: number, how: string) -> ())?,
	-- (Roblox: sets the player's Wanted attribute from the live chase.)
	flag: ((userId: number) -> ())?,
}

function Server.new(deps: Deps): State
	return { deps = deps, records = {}, live = {}, lastPaid = {}, notes = 0, mem = {}, names = {}, cache = nil, duty = {}, busting = {}, copPaid = {}, pairPaid = {} }
end

local function key(userId: number): string
	return `u_{userId}`
end

-- A player's record (read once, then kept).
function Server.record(self: State, userId: number): any
	local r = self.records[userId]
	if r then
		return r
	end
	local raw = nil
	local plain = self.deps.plain
	if plain then
		pcall(function()
			raw = plain(Server.STORE):GetAsync(key(userId))
		end)
	end
	r = Chase.clean(raw)
	self.records[userId] = r
	return r
end

-- Writes a record (the bigger number of each count wins, so two servers never undo each other).
local function write(self: State, userId: number, r: any)
	self.records[userId] = r
	local plain = self.deps.plain
	if not plain then
		return
	end
	pcall(function()
		plain(Server.STORE):UpdateAsync(key(userId), function(old: any): any
			local o = Chase.clean(old)
			return {
				escapes = math.max(o.escapes, r.escapes),
				fives = math.max(o.fives, r.fives),
				busts = math.max(o.busts, r.busts),
				title = math.max(o.title, r.title),
				best5 = math.max(o.best5, r.best5),
				car = if o.car or r.car then true else nil,
				arrests = math.max(o.arrests, r.arrests),
				topCop = if o.topCop or r.topCop then true else nil,
				cruiser = if o.cruiser or r.cruiser then true else nil,
			}
		end)
	end)
end

---------------------------------------------------------------------------------------------------
-- The chase as the client tells it.

-- Starts a chase (in or by a city). False if it isn't one the server takes.
function Server.start(self: State, userId: number, x: number, z: number): boolean
	local live = self.live[userId]
	if live and live.heist then
		return false
	end
	if not CityStreets.at(x, z, Chase.GIVE_UP) then
		return false
	end
	local now = self.deps.clock()
	self.live[userId] = { started = now, stars = 1, starAt = now, five = nil }
	return true
end

-- More stars: only one at a time, never faster than the rules allow.
function Server.star(self: State, userId: number, n: any): boolean
	local c = self.live[userId]
	if not c or type(n) ~= "number" or n ~= math.floor(n) or n ~= c.stars + 1 or n > Chase.MAX then
		return false
	end
	local now = self.deps.clock()
	if n > Chase.mostStars(now - c.started) then
		return false
	end
	c.stars, c.starAt = n, now
	if n >= Chase.MAX then
		c.five = now
	end
	return true
end

-- A heist's alarm: wanted at its stars at once (the client chases quietly, client/Police).
function Server.force(self: State, userId: number, stars: number)
	local now = self.deps.clock()
	local n = math.clamp(math.floor(stars), 1, Chase.MAX)
	self.live[userId] = { started = now, stars = n, starAt = now, five = if n >= Chase.MAX then now else nil, heist = true }
	local f = self.flag
	if f then
		f(userId)
	end
end

-- The heist's over for this player another way (it timed out, they left the crew): no chase.
function Server.unforce(self: State, userId: number)
	local live = self.live[userId]
	if live and live.heist then
		self.live[userId] = nil
		local f = self.flag
		if f then
			f(userId)
		end
	end
end

export type Paid = { stars: number, coins: number, xp: number, gems: number, title: string?, car: string?, five: number }

-- An escape: the bounty for the stars the chase reached (nil if the server doesn't take it).
function Server.escape(self: State, userId: number, level: number, name: string?): Paid?
	local c = self.live[userId]
	if not c then
		return nil
	end
	local now = self.deps.clock()
	if c.heist then
		-- (A heist's getaway: the heist pays the take, not the bounty.)
		if now - c.started < Chase.LOSE_TIME - 0.5 then
			return nil
		end
		self.live[userId] = nil
		local h = self.heist
		if h then
			h(userId, "escape")
		end
		return nil
	end
	if now - c.started < Chase.LOSE_TIME - 0.5 or now - (self.lastPaid[userId] or -math.huge) < Chase.ESCAPE_GAP then
		return nil
	end
	self.live[userId] = nil
	local stars = c.stars
	local five = if c.five then now - c.five else 0
	local pay = Chase.pay(stars, level)
	local rec, got = Chase.escape(Server.record(self, userId), stars, five)
	-- The Vandal, once its tenth five-star escape is in, if the game has the car.
	local car: string? = nil
	if Chase.carDue(rec) and self.deps.data.carDef(Chase.CAR) then
		car = Chase.CAR
	end
	if not self.deps.pay(userId, { coins = pay.coins, xp = pay.xp, gems = pay.gems, car = car }) then
		-- (Not paid, so not counted: the chase is over all the same.)
		return nil
	end
	if car then
		rec.car = true
	end
	self.lastPaid[userId] = now
	write(self, userId, rec)
	if stars >= Chase.MAX and five > 0 then
		Server.submit(self, userId, name or "Driver", math.floor(five))
	end
	return {
		stars = stars,
		coins = pay.coins,
		xp = self.deps.data.xpGain(level, pay.xp),
		gems = pay.gems,
		title = if got then Chase.TITLES[got] else nil,
		car = car,
		five = five,
	}
end

function Server.busted(self: State, userId: number)
	local c = self.live[userId]
	if not c then
		return
	end
	self.live[userId] = nil
	if c.heist then
		local h = self.heist
		if h then
			h(userId, "busted")
		end
	end
	local rec = table.clone(Server.record(self, userId))
	rec.busts += 1
	write(self, userId, rec)
end

function Server.stop(self: State, userId: number)
	-- (A heist's chase only ends by an escape or a bust, or when the heist lets it go.)
	local c = self.live[userId]
	if c and c.heist then
		return
	end
	self.live[userId] = nil
end

function Server.forget(self: State, userId: number)
	self.live[userId] = nil
	self.records[userId] = nil
	self.lastPaid[userId] = nil
	self.duty[userId] = nil
	self.busting[userId] = nil
	self.copPaid[userId] = nil
end

---------------------------------------------------------------------------------------------------
-- Player cops. The server sees every player's car (they're avatars), so it judges these busts
-- itself: a cop beside a wanted player who's nearly stopped fills the BUSTED bar.

-- Goes on (or off) duty. Never while wanted.
function Server.duty(self: State, userId: number, on: boolean): boolean
	if on and self.live[userId] then
		return false
	end
	self.duty[userId] = if on then true else nil
	if not on then
		for target, b in self.busting do
			if b.cop == userId then
				self.busting[target] = nil
			end
		end
	end
	return true
end

export type Car = { id: number, x: number, z: number, speed: number }

-- One step of the busts: `cops` on duty and in their car, `wanted` players' cars (all with their
-- speed in studs a second). Returns the busts that filled ({ cop, target }); self.busting holds
-- the bars still filling.
function Server.watch(self: State, cops: { Car }, wanted: { Car }, dt: number): { { cop: number, target: number } }
	local done = {}
	local now = self.deps.clock()
	local near2 = Chase.BUST_NEAR * Chase.BUST_NEAR
	for _, w in wanted do
		local c = self.live[w.id]
		local best, bestD = nil, math.huge
		if c and now - c.started >= Chase.ARREST_MIN then
			for _, cop in cops do
				if cop.id ~= w.id and self.duty[cop.id] and not self.live[cop.id] then
					local dx, dz = cop.x - w.x, cop.z - w.z
					local d2 = dx * dx + dz * dz
					if d2 < near2 and d2 < bestD then
						best, bestD = cop.id, d2
					end
				end
			end
		end
		local b = self.busting[w.id]
		if best and w.speed < Chase.BUST_SPEED then
			if not b or b.cop ~= best then
				b = { cop = best, fill = if b then b.fill else 0 }
				self.busting[w.id] = b
			end
			local bb = b :: Bust
			bb.fill = math.min(1, bb.fill + dt / Chase.BUST_TIME)
			if bb.fill >= 1 then
				self.busting[w.id] = nil
				table.insert(done, { cop = bb.cop, target = w.id })
			end
		elseif b then
			b.fill -= dt / Chase.BREAK_TIME
			if b.fill <= 0 or not c then
				self.busting[w.id] = nil
			end
		end
	end
	-- (Bars for players no longer wanted go.)
	for id in self.busting do
		if not self.live[id] then
			self.busting[id] = nil
		end
	end
	return done
end

export type Arrest = { coins: number, xp: number, gems: number, stars: number, name: string, title: string?, car: string?, paid: boolean }

-- A cop's bust of a wanted player: the wanted player's chase ends busted, and the cop is paid half
-- its bounty (at most once per ARREST_GAP, and per PAIR_GAP for the same player). Nil if it isn't
-- a bust the server takes.
function Server.arrest(self: State, copId: number, targetId: number, level: number, name: string): Arrest?
	local c = self.live[targetId]
	if not c or not self.duty[copId] or copId == targetId then
		return nil
	end
	local stars = c.stars
	Server.busted(self, targetId)
	self.busting[targetId] = nil
	local now = self.deps.clock()
	local pair = `{copId}:{targetId}`
	if now - (self.copPaid[copId] or -math.huge) < Chase.ARREST_GAP or now - (self.pairPaid[pair] or -math.huge) < Chase.PAIR_GAP then
		return { coins = 0, xp = 0, gems = 0, stars = stars, name = name, paid = false }
	end
	local pay = Chase.copPay(stars, level)
	local rec, title = Chase.arrest(Server.record(self, copId))
	local car: string? = nil
	if Chase.cruiserDue(rec) and self.deps.data.carDef(Chase.CRUISER) then
		car = Chase.CRUISER
	end
	if not self.deps.pay(copId, { coins = pay.coins, xp = pay.xp, gems = 0, car = car }) then
		return { coins = 0, xp = 0, gems = 0, stars = stars, name = name, paid = false }
	end
	if car then
		rec.cruiser = true
	end
	self.copPaid[copId] = now
	self.pairPaid[pair] = now
	write(self, copId, rec)
	return {
		coins = pay.coins,
		xp = self.deps.data.xpGain(level, pay.xp),
		gems = 0,
		stars = stars,
		name = name,
		title = if title then Chase.COP_TITLE else nil,
		car = car,
		paid = true,
	}
end

---------------------------------------------------------------------------------------------------
-- This week's MOST WANTED board: each player's longest time at five stars this week.

local function boardName(week: string): string
	return `MostWanted_{week}`
end

function Server.submit(self: State, userId: number, name: string, secs: number)
	local week = self.deps.week()
	self.names[userId] = name
	local ordered, plain = self.deps.ordered, self.deps.plain
	if ordered and plain then
		pcall(function()
			ordered(boardName(week)):UpdateAsync(tostring(userId), function(old: any): any
				if type(old) == "number" and old >= secs then
					return nil
				end
				return secs
			end)
		end)
		pcall(function()
			plain("MostWantedNames_v1"):SetAsync(tostring(userId), name)
		end)
	else
		self.mem[week] = self.mem[week] or {}
		local m = self.mem[week]
		m[userId] = math.max(m[userId] or 0, secs)
	end
	self.cache = nil
end

function Server.top(self: State): { { id: number, name: string, secs: number } }
	local week = self.deps.week()
	local c = self.cache
	if c and c.week == week and self.deps.clock() - c.at < FRESH then
		return c.rows
	end
	local list: { { id: number, secs: number } } = {}
	local ordered, plain = self.deps.ordered, self.deps.plain
	if ordered then
		local ok, page = pcall(function()
			return ordered(boardName(week)):GetSortedAsync(false, TOP):GetCurrentPage()
		end)
		if ok and type(page) == "table" then
			for _, e in page do
				local id = tonumber(e.key)
				if id and type(e.value) == "number" then
					table.insert(list, { id = id, secs = e.value })
				end
			end
		end
	else
		for id, secs in self.mem[week] or {} do
			table.insert(list, { id = id, secs = secs })
		end
		table.sort(list, function(a, b)
			if a.secs ~= b.secs then
				return a.secs > b.secs
			end
			return a.id < b.id
		end)
	end
	local rows = {}
	for i, e in list do
		if i > TOP then
			break
		end
		local name = self.names[e.id]
		if not name and plain then
			pcall(function()
				local v = plain("MostWantedNames_v1"):GetAsync(tostring(e.id))
				if type(v) == "string" then
					name = v
					self.names[e.id] = v
				end
			end)
		end
		table.insert(rows, { id = e.id, name = name or "Driver", secs = e.secs })
	end
	self.cache = { at = self.deps.clock(), week = week, rows = rows }
	return rows
end

---------------------------------------------------------------------------------------------------
-- Roblox only: the remote, the titles and the board's sign.

local TITLE_COLORS = { { "#7fd4ff", "#062a4a" }, { "#ff5b6b", "#3a0008" } }
local COP_COLORS = { "#ffffff", "#123a9c" }

-- The chase title over the player's head (shared/HeadTitles "ChaseTitle"): their best getaway
-- title, or TOP COP while they're on duty (or if it's the only one they have).
local function showTitle(player: Player, idx: number, cop: boolean?)
	local name = if cop then Chase.COP_TITLE elseif idx > 0 then Chase.TITLES[idx] else nil
	player:SetAttribute("ChaseTitle", name)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if not head then
		return
	end
	local gui = head:FindFirstChild("ChaseTitle") :: BillboardGui?
	if not name then
		if gui then
			gui:Destroy()
		end
		return
	end
	if not gui then
		local g = Instance.new("BillboardGui")
		g.Name = "ChaseTitle"
		-- Size, height and distance come from HeadTitles.stack below.
		g.LightInfluence = 0
		local label = Instance.new("TextLabel") -- signtext: floats (no board to sit in)
		label.Name = "Text"
		label.Text = ""
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Font = Enum.Font.LuckiestGuy
		label.TextScaled = true
		label.TextStrokeTransparency = 0
		label.Parent = g
		g.Parent = head
		gui = g
	end
	local label = (gui :: any):FindFirstChild("Text") :: TextLabel?
	if label then
		local c = if cop then COP_COLORS else TITLE_COLORS[idx] or TITLE_COLORS[1]
		label.Text = name
		label.TextColor3 = Color3.fromHex(c[1])
		label.TextStrokeColor3 = Color3.fromHex(c[2])
	end
	pcall(function()
		(require(Shared:WaitForChild("HeadTitles")) :: any).stack(head)
	end)
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: string, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CastShadow = true
	p.Size = size
	p.CFrame = cf
	p.Color = Color3.fromHex(color)
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- The MOST WANTED sign in the police station's front yard, beside its door, facing the avenue:
-- two posts on footings, a dark steel frame round the board, a red and blue light bar along its
-- top and a gold star badge over it. Returns the board's face part.
function Server.buildSign(parent: Instance): BasePart?
	local CityServices = require(Shared:WaitForChild("CityServices")) :: any
	local Metro = require(Shared:WaitForChild("Metro")) :: any
	local station = nil
	for _, b in CityServices.buildings() do
		if b.id == "police" then
			station = b
		end
	end
	if not station then
		return nil
	end
	-- In the city's frame: the station faces +u; the yard runs from its front to the sidewalk.
	local frontU = station.u + station.front
	local u = frontU + 6.5
	local v = station.v + station.w / 2 + 9
	local x, z = Metro.toWorld(u, v)
	local y = station.y
	-- Facing the avenue (+u in the city's frame).
	local base = CFrame.new(x, y, z) * CFrame.Angles(0, Metro.YAW - math.pi / 2, 0)
	local m = Instance.new("Model")
	m.Name = "MostWantedSign"
	local W, H, LIFT = 18, 9.5, 3.2
	local STEEL, DARK = "#2b3142", "#141925"
	for _, sx in { -1, 1 } do
		local px = sx * (W / 2 + 0.25)
		part(m, "Footing", Vector3.new(1.6, 0.5, 1.6), base * CFrame.new(px, 0.25, 0), "#9a9890", Enum.Material.Concrete)
		part(m, "Post", Vector3.new(0.7, LIFT + H + 0.6, 0.7), base * CFrame.new(px, (LIFT + H + 0.6) / 2 + 0.5, 0), STEEL, Enum.Material.Metal)
		part(m, "Cap", Vector3.new(0.95, 0.3, 0.95), base * CFrame.new(px, LIFT + H + 1.25, 0), DARK, Enum.Material.Metal)
	end
	local mid = LIFT + 0.5 + H / 2
	part(m, "Back", Vector3.new(W, H, 0.5), base * CFrame.new(0, mid, 0.1), DARK, Enum.Material.Metal)
	-- The frame's four rails.
	part(m, "RailTop", Vector3.new(W + 0.4, 0.5, 0.8), base * CFrame.new(0, mid + H / 2, 0), STEEL, Enum.Material.Metal)
	part(m, "RailFoot", Vector3.new(W + 0.4, 0.5, 0.8), base * CFrame.new(0, mid - H / 2, 0), STEEL, Enum.Material.Metal)
	for _, sx in { -1, 1 } do
		part(m, "RailSide", Vector3.new(0.5, H, 0.8), base * CFrame.new(sx * W / 2, mid, 0), STEEL, Enum.Material.Metal)
	end
	local face = part(m, "Board", Vector3.new(W - 0.6, H - 0.6, 0.2), base * CFrame.new(0, mid, -0.22), "#0e1730")
	face.CastShadow = false
	-- The light bar along the top: red one half, blue the other, glowing softly.
	for _, e in { { -1, "#ff2b3c" }, { 1, "#2f6bff" } } do
		local lens = part(m, "Lens", Vector3.new(W / 2 - 1.2, 0.7, 0.9), base * CFrame.new(e[1] * (W / 4), mid + H / 2 + 0.6, 0), e[2], Enum.Material.Neon)
		lens.CastShadow = false
		lens.Transparency = 0.15
		local glow = Instance.new("PointLight")
		glow.Color = lens.Color
		glow.Range = 14
		glow.Brightness = 0.8
		glow.Parent = lens
	end
	part(m, "BarBase", Vector3.new(W - 1.6, 0.25, 1.1), base * CFrame.new(0, mid + H / 2 + 0.25, 0), DARK, Enum.Material.Metal)
	-- A plaque between the posts under the board: the police are hiring.
	local plaque = part(m, "Plaque", Vector3.new(W - 1.6, LIFT - 0.9, 0.3), base * CFrame.new(0, 0.5 + (LIFT - 0.9) / 2 + 0.35, -0.05), "#123a9c", Enum.Material.SmoothPlastic)
	plaque.CastShadow = false
	do
		local pg = Instance.new("SurfaceGui")
		pg.Name = "Hiring"
		pg.Face = Enum.NormalId.Front
		pg.CanvasSize = Vector2.new(520, 100)
		pg.LightInfluence = 0
		pg.MaxDistance = 300
		pg.Parent = plaque
		local top = Instance.new("TextLabel")
		top.Name = "Head"
		top.BackgroundTransparency = 1
		top.Position = UDim2.fromOffset(0, 6)
		top.Size = UDim2.new(1, 0, 0, 50)
		top.Font = Enum.Font.LuckiestGuy
		top.TextScaled = true
		top.TextColor3 = Color3.new(1, 1, 1)
		top.TextStrokeTransparency = 0.4
		top.Text = "🚓 POLICE WANTED"
		local SignText = require(Shared:WaitForChild("SignText")) :: any
		SignText.mark(top, "LuckiestGuy")
		top.Parent = pg
		local sub = Instance.new("TextLabel")
		sub.Name = "Sub"
		sub.BackgroundTransparency = 1
		sub.Position = UDim2.fromOffset(0, 58)
		sub.Size = UDim2.new(1, 0, 0, 34)
		sub.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
		sub.TextScaled = true
		sub.TextColor3 = Color3.fromHex("#dfe8ff")
		sub.Text = "Go on duty at the door. Bust wanted drivers for 💰"
		sub.Parent = pg
	end
	-- The gold star badge over the middle.
	local badge = part(m, "Badge", Vector3.new(0.4, 3.2, 3.2), base * CFrame.new(0, mid + H / 2 + 2.3, -0.1) * CFrame.Angles(0, math.pi / 2, 0), "#ffc531", Enum.Material.Metal)
	badge.Shape = Enum.PartType.Cylinder
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Star"
	gui.Face = Enum.NormalId.Right
	gui.CanvasSize = Vector2.new(100, 100)
	gui.LightInfluence = 0.4
	gui.Parent = badge
	local star = Instance.new("TextLabel")
	star.BackgroundTransparency = 1
	star.Size = UDim2.fromScale(1, 1)
	star.Text = "★"
	star.TextScaled = true
	star.Font = Enum.Font.GothamBlack
	star.TextColor3 = Color3.fromHex("#8a5a00")
	star.Parent = gui
	m.PrimaryPart = face
	m.Parent = parent
	return face
end

local function drawBoard(board: BasePart, rows: { { id: number, name: string, secs: number } })
	local gui = board:FindFirstChild("Rows") :: SurfaceGui?
	local BOLD = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
	if not gui then
		local g = Instance.new("SurfaceGui")
		g.Name = "Rows"
		g.Face = Enum.NormalId.Front
		g.CanvasSize = Vector2.new(560, 300)
		g.LightInfluence = 0
		g.MaxDistance = 600
		g.Parent = board
		local title = Instance.new("TextLabel")
		title.Name = "Title"
		title.BackgroundTransparency = 1
		title.Position = UDim2.fromOffset(0, 8)
		title.Size = UDim2.new(1, 0, 0, 52)
		title.Font = Enum.Font.LuckiestGuy
		title.TextScaled = true
		title.TextColor3 = Color3.fromHex("#ffc531")
		title.TextStrokeTransparency = 0
		title.TextStrokeColor3 = Color3.fromHex("#2a1600")
		title.Text = "MOST WANTED"
		local SignText = require(Shared:WaitForChild("SignText")) :: any
		SignText.mark(title, "LuckiestGuy")
		title.Parent = g
		local sub = Instance.new("TextLabel")
		sub.Name = "Sub"
		sub.BackgroundTransparency = 1
		sub.Position = UDim2.fromOffset(0, 60)
		sub.Size = UDim2.new(1, 0, 0, 22)
		sub.FontFace = BOLD
		sub.TextScaled = true
		sub.TextColor3 = Color3.fromHex("#dfe8ff")
		sub.Text = "Longest at ★★★★★ this week"
		sub.Parent = g
		for i = 1, TOP do
			local row = Instance.new("TextLabel")
			row.Name = `Row{i}`
			row.BackgroundColor3 = if i % 2 == 0 then Color3.fromHex("#1d2c55") else Color3.fromHex("#243669")
			row.BorderSizePixel = 0
			local col = (i - 1) // 5
			local line = (i - 1) % 5
			row.Position = UDim2.fromOffset(14 + col * 272, 90 + line * 40)
			row.Size = UDim2.fromOffset(260, 36)
			row.FontFace = BOLD
			row.TextScaled = true
			row.TextXAlignment = Enum.TextXAlignment.Left
			row.TextColor3 = Color3.new(1, 1, 1)
			row.Text = ""
			local pad = Instance.new("UIPadding")
			pad.PaddingLeft = UDim.new(0, 8)
			pad.PaddingRight = UDim.new(0, 8)
			pad.PaddingTop = UDim.new(0, 5)
			pad.PaddingBottom = UDim.new(0, 5)
			pad.Parent = row
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0, 8)
			corner.Parent = row
			row.Parent = g
		end
		gui = g
	end
	local medals = { "🥇", "🥈", "🥉" }
	for i = 1, TOP do
		local row = (gui :: SurfaceGui):FindFirstChild(`Row{i}`) :: TextLabel?
		if row then
			local r = rows[i]
			if r then
				local name = if #r.name > 14 then r.name:sub(1, 13) .. "…" else r.name
				row.Text = `{medals[i] or `{i}.`}  {name}   {Chase.clock(r.secs)}`
				row.TextColor3 = if i == 1 then Color3.fromHex("#ffe17a") else Color3.new(1, 1, 1)
			elseif i == 1 then
				row.Text = "Be the first! Hit 5 stars 🚨"
				row.TextColor3 = Color3.fromHex("#ffe17a")
			else
				row.Text = `{i}.  —`
				row.TextColor3 = Color3.fromHex("#8ea2d8")
			end
		end
	end
end

Server.drawBoard = drawBoard

-- The police station's door and the kerb in front of it, in world space: where GO ON DUTY's
-- prompt stands, and where the duty car pulls up (on the avenue, along it).
local function station(): (Vector3?, CFrame?)
	local CityServices = require(Shared:WaitForChild("CityServices")) :: any
	local Metro = require(Shared:WaitForChild("Metro")) :: any
	for _, b in CityServices.buildings() do
		if b.id == "police" then
			local frontU = b.u + b.front
			local dx, dz = Metro.toWorld(frontU + 2.5, b.v)
			-- The avenue's near lane: its middle line 40 past the station's front, the lane 7 in.
			local cx, cz = Metro.toWorld(frontU + 33, b.v)
			local ax, az = Metro.toWorld(frontU + 33, b.v + 1)
			local dir = Vector3.new(ax - cx, 0, az - cz).Unit
			local at = Vector3.new(cx, b.y - 0.4, cz)
			return Vector3.new(dx, b.y + 3.5, dz), CFrame.lookAt(at, at + dir)
		end
	end
	return nil, nil
end

-- The duty car: the city's police car (tools/servicecars "svc:police"), its light bar's two lamps
-- added (client/CopCars flashes them), driving at least as well as the cop's own best car.
local function dutyCar(self: State, player: Player): Model?
	local GetIn = require(script.Parent:WaitForChild("GetIn")) :: any
	local ServiceFleet = require(Shared:WaitForChild("ServiceFleet")) :: any
	local kind = nil
	for _, k in ServiceFleet.KINDS do
		if k.model == "svc:police" then
			kind = k
		end
	end
	if not kind then
		return nil
	end
	local m = GetIn.build({ model = kind.model, color = kind.color or "#1a1a1a" })
	if not m then
		return nil
	end
	local best = 0
	local f = self.deps.bestPI
	if f then
		best = f(player.UserId)
	end
	m:SetAttribute("PI", math.max(Chase.COP_PI, best))
	m:SetAttribute("Police", true)
	-- (Built at the models' own size, model units x 10: Drive scales it to the traffic's.)
	local bar, u = kind.bar, 10
	for _, sd in { -1, 1 } do
		local lamp = Instance.new("Part")
		lamp.Name = "Flash"
		lamp.Material = Enum.Material.Neon
		lamp.Color = Color3.fromHex(if sd < 0 then bar.left else bar.right)
		lamp.Size = Vector3.new((bar.w / 2 - 0.02) * u, 0.05 * u, (bar.d + 0.012) * u)
		lamp.Transparency = 1
		lamp.CastShadow = false
		lamp.CFrame = m:GetPivot() * CFrame.new(sd * bar.w / 4 * u, (bar.y + 0.002) * u, bar.z * u)
		local glow = Instance.new("PointLight")
		glow.Color = lamp.Color
		glow.Range = 16
		glow.Brightness = 2.5
		glow.Enabled = false
		glow.Parent = lamp
		lamp.Parent = m
	end
	return m
end

function Server.attach(self: State, remotes: Instance, world: Instance?)
	local Players = game:GetService("Players")
	local wantedFlag: (Player) -> ()
	local offDuty: (Player) -> ()
	local event = Instance.new("RemoteEvent")
	event.Name = "Chase"
	event.Parent = remotes
	local board: BasePart? = nil
	task.spawn(function()
		local ok, b = pcall(Server.buildSign, world or workspace)
		if ok then
			board = b
		else
			warn(`[Cartopia] chase sign: {b}`)
		end
		while true do
			local bb = board
			if bb then
				local okRows, rows = pcall(Server.top, self)
				if okRows then
					pcall(drawBoard, bb, rows)
				end
			end
			task.wait(FRESH + 1)
		end
	end)
	local last: { [number]: number } = {}
	-- Everyone sees who's wanted (their stars) and who's on duty (client/Police, client/CopHud).
	wantedFlag = function(player: Player)
		local c = self.live[player.UserId]
		local was = player:GetAttribute("Wanted")
		local now = if c then c.stars else nil
		if was ~= now then
			player:SetAttribute("Wanted", now)
		end
	end
	self.flag = function(userId: number)
		local player = Players:GetPlayerByUserId(userId)
		if player then
			wantedFlag(player)
		end
	end
	local function titleNow(player: Player)
		local r = self.records[player.UserId]
		if not r then
			return
		end
		local idx = Chase.titleOf(r)
		showTitle(player, idx, r.topCop == true and (self.duty[player.UserId] == true or idx == 0))
	end
	offDuty = function(player: Player)
		local uid = player.UserId
		if not self.duty[uid] then
			return
		end
		Server.duty(self, uid, false)
		player:SetAttribute("OnDuty", nil)
		player:SetAttribute("Busting", nil)
		local character = player.Character
		local car = character and character:FindFirstChild("Car")
		if car then
			-- (Its lamps stop: client/CopCars only flashes an on-duty driver's.)
			car:SetAttribute("Police", nil)
		end
		titleNow(player)
	end
	local function onDuty(player: Player): (boolean, string?)
		local uid = player.UserId
		local GetIn = require(script.Parent:WaitForChild("GetIn")) :: any
		local Drive = require(script.Parent:WaitForChild("Drive")) :: any
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local door, kerb = station()
		if not (character and humanoid and root and door and kerb) or humanoid.Health <= 0 then
			return false, nil
		end
		if self.live[uid] then
			return false, "wanted"
		end
		if GetIn.racing(player) or Drive.isDriving(player) or (root.Position - door).Magnitude > Chase.DUTY_NEAR + 8 then
			return false, nil
		end
		local m = dutyCar(self, player)
		if not m then
			return false, nil
		end
		Server.duty(self, uid, true)
		-- Sat at the wheel at the kerb, nose along the avenue (Drive turns the car to the avatar).
		local up = humanoid.HipHeight + root.Size.Y / 2
		root.AssemblyLinearVelocity = Vector3.zero
		character:PivotTo(kerb + Vector3.new(0, up + 0.1, 0))
		Drive.set(player, m)
		player:SetAttribute("OnDuty", true)
		titleNow(player)
		return true, nil
	end
	-- GO ON DUTY: a prompt at the station's door (E on a keyboard, a tap on phones, X on a pad).
	task.spawn(function()
		local door = station()
		if not door then
			return
		end
		local spot = Instance.new("Part")
		spot.Name = "PoliceDuty"
		spot.Anchored = true
		spot.CanCollide = false
		spot.CanQuery = false
		spot.CanTouch = false
		spot.Transparency = 1
		spot.Size = Vector3.new(2, 2, 2)
		spot.CFrame = CFrame.new(door)
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "Duty"
		prompt.ActionText = "Go on duty"
		prompt.ObjectText = "Velora PD"
		prompt.HoldDuration = 0.4
		prompt.MaxActivationDistance = Chase.DUTY_NEAR
		prompt.RequiresLineOfSight = false
		prompt.Parent = spot
		spot.Parent = world or workspace
		prompt.Triggered:Connect(function(player: Player)
			local ok, why = onDuty(player)
			if not ok and why == "wanted" then
				event:FireClient(player, "note", "wanted")
			end
		end)
	end)
	-- The busts, five times a second: every on-duty cop at the wheel of their duty car against every
	-- wanted player's car. Off duty when out of the car (or in another) or gone past the city.
	task.spawn(function()
		local level = function(uid: number): number
			local lv = 1
			pcall(function()
				lv = tonumber(self.deps.towns:save(uid).level) or 1
			end)
			return lv
		end
		local seen: { [number]: boolean } = {}
		while true do
			local dt = task.wait(0.2)
			local cops, wanted = {}, {}
			local byId: { [number]: Player } = {}
			for _, player in Players:GetPlayers() do
				local uid = player.UserId
				byId[uid] = player
				local character = player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
				local car = character and character:FindFirstChild("Car")
				if self.duty[uid] then
					local inCity = root and CityStreets.at(root.Position.X, root.Position.Z, Chase.GIVE_UP)
					if not (root and car and car:GetAttribute("Police") == true and inCity) then
						offDuty(player)
						if root and car and not inCity then
							event:FireClient(player, "note", "left")
						end
					else
						local v = root.AssemblyLinearVelocity
						table.insert(cops, { id = uid, x = root.Position.X, z = root.Position.Z, speed = Vector3.new(v.X, 0, v.Z).Magnitude })
					end
				end
				if self.live[uid] and root then
					local v = root.AssemblyLinearVelocity
					table.insert(wanted, { id = uid, x = root.Position.X, z = root.Position.Z, speed = Vector3.new(v.X, 0, v.Z).Magnitude })
				end
				wantedFlag(player)
			end
			if #cops == 0 and next(self.busting) == nil and next(seen) == nil then
				continue
			end
			for _, done in Server.watch(self, cops, wanted, dt) do
				local cop, target = byId[done.cop], byId[done.target]
				if cop and target then
					local got = Server.arrest(self, done.cop, done.target, level(done.cop), target.DisplayName)
					if got then
						event:FireClient(target, "busted", cop.DisplayName)
						self.notes += 1
						cop:SetAttribute("CopPrize", `{self.notes}|{game:GetService("HttpService"):JSONEncode(got)}`)
						if got.title then
							titleNow(cop)
						end
						wantedFlag(target)
					end
				end
			end
			-- The bars as they fill: on the wanted player (their BUSTED meter) and the cop (BUSTING).
			local filling: { [number]: boolean } = {}
			for target, b in self.busting do
				local tp, cp = byId[target], byId[b.cop]
				if tp and cp then
					tp:SetAttribute("BustBy", b.fill)
					cp:SetAttribute("Busting", b.fill)
					cp:SetAttribute("BustingName", tp.DisplayName)
					filling[target] = true
					filling[b.cop] = true
				end
			end
			for uid in seen do
				if not filling[uid] then
					local p = byId[uid]
					if p then
						p:SetAttribute("BustBy", nil)
						p:SetAttribute("Busting", nil)
					end
				end
			end
			seen = filling
		end
	end)
	event.OnServerEvent:Connect(function(player: Player, op: any, n: any)
		local uid = player.UserId
		local now = os.clock()
		-- (A burst of the same message is one.)
		if now - (last[uid] or 0) < 0.2 and op ~= "star" then
			return
		end
		last[uid] = now
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if op == "start" then
			if root then
				Server.start(self, uid, root.Position.X, root.Position.Z)
			end
		elseif op == "star" then
			Server.star(self, uid, n)
		elseif op == "escape" then
			local level = 1
			pcall(function()
				level = tonumber(self.deps.towns:save(uid).level) or 1
			end)
			local got = Server.escape(self, uid, level, player.DisplayName)
			if got then
				self.notes += 1
				player:SetAttribute("ChasePrize", `{self.notes}|{game:GetService("HttpService"):JSONEncode(got)}`)
				if got.title then
					titleNow(player)
				end
				if got.stars >= Chase.MAX then
					self.cache = nil
					local bb = board
					if bb then
						task.spawn(function()
							local okRows, rows = pcall(Server.top, self)
							if okRows then
								pcall(drawBoard, bb, rows)
							end
						end)
					end
				end
			end
		elseif op == "busted" then
			Server.busted(self, uid)
		elseif op == "stop" then
			Server.stop(self, uid)
		elseif op == "offduty" then
			offDuty(player)
		end
		wantedFlag(player)
	end)
	local function join(player: Player)
		player.CharacterAdded:Connect(function()
			task.defer(function()
				local r = self.records[player.UserId]
				if r and player.Parent then
					titleNow(player)
				end
			end)
		end)
		task.spawn(function()
			Server.record(self, player.UserId)
			if player.Parent then
				titleNow(player)
			end
		end)
	end
	Players.PlayerAdded:Connect(join)
	for _, p in Players:GetPlayers() do
		join(p)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		Server.forget(self, player.UserId)
		last[player.UserId] = nil
	end)
	return event
end

-- Roblox: the DataStores, the remote and the sign.
function Server.start_(remotes: Instance, world: Instance?, deps: Deps): State
	local self = Server.new(deps)
	Server.attach(self, remotes, world)
	return self
end

return Server
