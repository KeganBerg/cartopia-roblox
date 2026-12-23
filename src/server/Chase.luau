--!strict
-- Police chases on the server (shared/Chase; the chase itself is drawn on each player's own
-- screen by client/Police, so the server can't see the police). It keeps each player's chase as
-- they say it goes, within the rules it can check (shared/Chase: a chase starts in a city, stars
-- can't come faster than MIN_STAR apart, an escape needs LOSE_TIME of chase and paid escapes are
-- ESCAPE_GAP apart), pays the bounty (Kegan's prizes, 2026-12-23), keeps each player's record in
-- the "Chase_v1" DataStore (titles, five-star escapes for the Vandal), shows their title over their
-- head, and keeps this week's MOST WANTED board (longest time survived at five stars) on its sign
-- in front of Meridian's police station.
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
}

type Live = { started: number, stars: number, starAt: number, five: number? }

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
}

function Server.new(deps: Deps): State
	return { deps = deps, records = {}, live = {}, lastPaid = {}, notes = 0, mem = {}, names = {}, cache = nil }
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
			}
		end)
	end)
end

---------------------------------------------------------------------------------------------------
-- The chase as the client tells it.

-- Starts a chase (in or by a city). False if it isn't one the server takes.
function Server.start(self: State, userId: number, x: number, z: number): boolean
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

export type Paid = { stars: number, coins: number, xp: number, gems: number, title: string?, car: string?, five: number }

-- An escape: the bounty for the stars the chase reached (nil if the server doesn't take it).
function Server.escape(self: State, userId: number, level: number, name: string?): Paid?
	local c = self.live[userId]
	if not c then
		return nil
	end
	local now = self.deps.clock()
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
	if not self.live[userId] then
		return
	end
	self.live[userId] = nil
	local rec = table.clone(Server.record(self, userId))
	rec.busts += 1
	write(self, userId, rec)
end

function Server.stop(self: State, userId: number)
	self.live[userId] = nil
end

function Server.forget(self: State, userId: number)
	self.live[userId] = nil
	self.records[userId] = nil
	self.lastPaid[userId] = nil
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

-- The chase title over the player's head (shared/HeadTitles "ChaseTitle"): their best one.
local function showTitle(player: Player, idx: number)
	local name = if idx > 0 then Chase.TITLES[idx] else nil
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
		local label = Instance.new("TextLabel")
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
		local c = TITLE_COLORS[idx] or TITLE_COLORS[1]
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

function Server.attach(self: State, remotes: Instance, world: Instance?)
	local Players = game:GetService("Players")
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
					showTitle(player, Chase.titleOf(Server.record(self, uid)))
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
		end
	end)
	local function join(player: Player)
		player.CharacterAdded:Connect(function()
			task.defer(function()
				local r = self.records[player.UserId]
				if r and player.Parent then
					showTitle(player, Chase.titleOf(r))
				end
			end)
		end)
		task.spawn(function()
			local r = Server.record(self, player.UserId)
			if player.Parent then
				showTitle(player, Chase.titleOf(r))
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
