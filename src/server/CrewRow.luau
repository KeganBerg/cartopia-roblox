--!strict
-- Crew Row's six warehouses (shared/CrewRow): which crew has which on this server, and what each
-- shows (client/CrewRow draws it). A crew with a headquarters gets a warehouse while any of its
-- drivers is here; with more than six such crews, a crew that's asked for (GO IN) takes over one
-- with nobody in it. The headquarters itself is always the crew's own, whichever door it has.
--
-- ReplicatedStorage.CrewRow holds "1" to "6", each a StringValue: the crew's look as JSON, or "". Its
-- furniture is beside it, in a StringValue of its own inside that one, "Decor" (shared/CrewDecor), and
-- its crew photo in "Photo" (attribute Snap on the first: the server time one is being taken).
-- Also here: who's hanging out with their crewmates (shared/CrewHQ.HANG).

local roblox: any = (getfenv(1) :: any).game
local Shared: any = if roblox then roblox:GetService("ReplicatedStorage"):WaitForChild("Shared") else nil
local function shared(name: string): any
	return if Shared then require(Shared:WaitForChild(name)) :: any else (require :: any)(`../shared/{name}`)
end
local Rules = shared("CrewHQ")
local Row = shared("CrewRow")

local CrewRow = {}
CrewRow.__index = CrewRow

-- A crew someone has just asked for keeps its warehouse this long while they're on their way.
CrewRow.HOLD = 45
-- A crew's wars and trophies are read again after this many seconds.
CrewRow.FRESH = 60

export type Deps = {
	hq: any, -- server/CrewHQ
	clock: () -> number,
	-- { war = { us, them, emblem, color }?, trophies = { wins, league }, lift = user id? }
	facts: (crew: any) -> any,
}

type Slot = { crew: any, hold: number, facts: any?, factsAt: number }

function CrewRow.new(deps: Deps): any
	return setmetatable({
		deps = deps,
		slots = {} :: { [number]: Slot },
		-- Which crew each player here is in (nil: none), as last seen.
		crewOf = {} :: { [number]: any },
		hang = {} :: { [number]: number },
		-- When each crew last took a photo.
		snaps = {} :: { [string]: number },
	}, CrewRow)
end

-- A player's crew as it is now (nil: they're in none, or they've left the server).
function CrewRow.seen(self: any, userId: number, crew: any?)
	self.crewOf[userId] = crew
	if not crew then
		self.hang[userId] = nil
		return
	end
	for _, s in self.slots do
		if s.crew.id == crew.id then
			s.crew = crew
		end
	end
end

-- The warehouse a crew has now.
function CrewRow.slotOf(self: any, crewId: string): number?
	for n, s in self.slots do
		if s.crew.id == crewId then
			return n
		end
	end
	return nil
end

-- Gives a crew a warehouse: its own, a free one, or (asked for) one whose crew has nobody in it.
-- busy: { [n] = true } warehouses with someone inside. Returns its number, or nil when all six are busy.
function CrewRow.give(self: any, crew: any, busy: { [number]: boolean }, asked: boolean?): number?
	local now = self.deps.clock()
	local n = self:slotOf(crew.id)
	if not n then
		for i = 1, #Row.UNITS do
			if not self.slots[i] then
				n = i
				break
			end
		end
	end
	if not n and asked then
		for i = 1, #Row.UNITS do
			if not busy[i] and self.slots[i].hold <= now then
				n = i
				break
			end
		end
	end
	if not n then
		return nil
	end
	local s = self.slots[n]
	if not s or s.crew.id ~= crew.id then
		s = { crew = crew, hold = 0, factsAt = -math.huge }
		self.slots[n] = s
	end
	if asked then
		s.hold = now + CrewRow.HOLD
	end
	return n
end

-- Brings the row up to date: warehouses whose crew has gone are freed, crews here without one get
-- one. busy as above. May read the store (yields).
function CrewRow.refresh(self: any, busy: { [number]: boolean })
	local here: { [string]: any } = {}
	local order = {}
	for _, crew in self.crewOf do
		if not here[crew.id] then
			here[crew.id] = crew
			table.insert(order, crew.id)
		end
	end
	table.sort(order)
	local now = self.deps.clock()
	for n, s in table.clone(self.slots) :: { [number]: Slot } do
		if not here[s.crew.id] and not busy[n] and s.hold <= now then
			self.slots[n] = nil
		end
	end
	for _, id in order do
		if not self:slotOf(id) then
			local hq = self.deps.hq:get(id)
			if hq and hq.level >= 1 then
				self:give(here[id], busy)
			end
		end
	end
end

-- What warehouse n shows: a table for the clients, or nil for an empty one. May read the store.
function CrewRow.look(self: any, n: number): any?
	local s: Slot? = self.slots[n]
	if not s then
		return nil
	end
	local crew = s.crew
	local hq = self.deps.hq:get(crew.id)
	if not hq or hq.level < 1 then
		return nil
	end
	local now = self.deps.clock()
	if now - s.factsAt >= CrewRow.FRESH then
		s.factsAt = now
		local ok, facts = pcall(self.deps.facts, crew)
		if ok then
			s.facts = facts
		end
	end
	local facts = s.facts or {}
	local RANK: { [string]: number } = { leader = 1, co_leader = 2, elder = 3 }
	local drivers: { any } = {}
	for key, m in crew.members do
		table.insert(drivers, { id = tonumber(key), name = m.name, role = m.role, r = RANK[m.role] or 9, at = m.at or 0 })
	end
	table.sort(drivers, function(a, b)
		if a.r ~= b.r then
			return a.r < b.r
		elseif a.at ~= b.at then
			return a.at < b.at
		end
		return a.id < b.id
	end)
	for i, d in drivers do
		drivers[i] = { id = d.id, name = d.name, role = d.role }
	end
	local cars = {}
	for i, c in Rules.parked(hq, crew.members) do
		cars[i] = { id = c.id, name = c.name, car = c.car }
	end
	-- (This week's top war racer's car is up on the lift, when they have one parked.)
	local lift = nil
	for _, c in cars do
		if c.id == facts.lift then
			lift = c.car
		end
	end
	local done = hq.done
	return {
		crew = crew.id,
		name = crew.name,
		tag = crew.tag,
		emblem = crew.emblem,
		color = crew.color,
		level = hq.level,
		door = hq.door,
		sign = hq.sign,
		drivers = drivers,
		cars = cars,
		lift = lift,
		war = facts.war,
		trophies = { wins = facts.trophies and facts.trophies.wins or 0, league = facts.trophies and facts.trophies.league, goals = done.goal, heists = done.heist },
	}
end

-- The furniture in warehouse n, short: { { id, floor, x, z, r, c } }.
function CrewRow.decor(self: any, n: number): { any }
	local s: Slot? = self.slots[n]
	local hq = s and self.deps.hq:get(s.crew.id)
	local out = {}
	for i, p in if hq and hq.level >= 1 then hq.decor else {} do
		out[i] = { p.i, p.f, p.x, p.z, p.r, p.c }
	end
	return out
end

-- Whether this player may press the camera in warehouse n now: nil, or why not.
function CrewRow.canSnap(self: any, userId: number, n: number): string?
	local s: Slot?, mine = self.slots[n], self.crewOf[userId]
	if not s or not mine or mine.id ~= s.crew.id then
		return "hq not yours"
	end
	local last = self.snaps[s.crew.id]
	if last and self.deps.clock() - last < Rules.PHOTO.again then
		return "hq camera"
	end
	return nil
end

-- Takes warehouse n's photo of the crewmates in `there` ({ { id, name, x, a?, t? } }) and hangs it up.
-- Returns it, or nil and why not. Yields.
function CrewRow.snap(self: any, n: number, there: { any }): (any?, string?)
	local s: Slot? = self.slots[n]
	local hq = s and self.deps.hq:get(s.crew.id)
	if not s or not hq or hq.level < 1 then
		return nil, "try again"
	end
	local crew = s.crew
	local mine = {}
	for _, w in there do
		local m = crew.members[tostring(w.id)]
		if m then
			table.insert(mine, { id = w.id, name = m.name, x = w.x, a = w.a, t = w.t })
		end
	end
	local photo = Rules.photo(mine, Rules.parked(hq, crew.members), self.deps.clock())
	if not photo then
		return nil, "hq nobody"
	end
	if not self.deps.hq:hang(crew.id, photo) then
		return nil, "try again"
	end
	return photo, nil
end

-- Whether a player may go in a crew's headquarters.
function CrewRow.welcome(self: any, userId: number, look: any): boolean
	local mine = self.crewOf[userId]
	return look.door ~= "crew" or (mine ~= nil and mine.id == look.crew)
end

-- The crew a player is a guest of in warehouse n: nil in an empty one or their own crew's.
function CrewRow.hostOf(self: any, userId: number, n: number?): any?
	local s: Slot? = if n then self.slots[n] else nil
	local mine = self.crewOf[userId]
	return if s and not (mine and mine.id == s.crew.id) then s.crew else nil
end

-- Counts time spent hanging out: inside: { [user id] = the warehouse they're in }, dt seconds since
-- the last count. Returns who has just done their minutes, and everyone's seconds and company
-- ({ [user id] = { secs, mates } }).
function CrewRow.hangStep(self: any, inside: { [number]: number }, dt: number): ({ number }, { [number]: { secs: number, mates: number } })
	local mates: { [number]: { number } } = {}
	for uid, n in inside do
		local s, mine = self.slots[n], self.crewOf[uid]
		if s and mine and mine.id == s.crew.id then
			mates[n] = mates[n] or {}
			table.insert(mates[n], uid)
		end
	end
	local done, shown = {}, {}
	for _, list in mates do
		for _, uid in list do
			local t = self.hang[uid] or 0
			if #list >= Rules.HANG.mates and t < Rules.HANG.secs then
				t += dt
				self.hang[uid] = t
				if t >= Rules.HANG.secs then
					table.insert(done, uid)
				end
			end
			shown[uid] = { secs = math.min(t, Rules.HANG.secs), mates = #list }
		end
	end
	return done, shown
end

-- ---- On the server ------------------------------------------------------------------------------

export type Hooks = {
	-- Out of their car and standing at a world spot (shared/CrewRow.spot). False: they couldn't be moved.
	stand: (player: Player, spot: any) -> (boolean, string?),
	-- A player has hung out long enough: pays them, once a day.
	hung: (userId: number) -> (),
	-- Whether today's hang-out prize is still to be had.
	canHang: (userId: number) -> boolean,
	plan: (player: Player) -> (),
	-- Tells a player why not (a word client/Remote knows).
	no: (player: Player, why: string) -> (),
	-- A new crew photo is up: by is who pressed the camera.
	snapped: (by: number, crew: any, photo: any) -> (),
	-- What the card on a guest's screen needs (server/TopHQs.guest), for the crew whose headquarters
	-- they're in (nil: none, or their own). Never waits.
	guest: (userId: number, crew: any?) -> string?,
}

-- What someone is doing, for the photo: the animation they're playing (not standing or walking about)
-- and how far into it.
local function doing(character: Model): (string?, number?)
	local hum = character:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if not animator then
		return nil, nil
	end
	local plain: { [string]: boolean } = {}
	local animate = character:FindFirstChild("Animate")
	for _, kind in { "idle", "walk", "run", "jump", "fall", "climb", "sit", "swim", "swimidle", "toolnone", "pose" } do
		local folder = animate and animate:FindFirstChild(kind)
		for _, a in if folder then folder:GetChildren() else {} do
			if a:IsA("Animation") then
				plain[string.match(a.AnimationId, "%d+") or ""] = true
			end
		end
	end
	local best, id, at = 0.3, nil :: string?, nil :: number?
	for _, track in animator:GetPlayingAnimationTracks() do
		local a = track.Animation
		local this = a and string.match(a.AnimationId, "%d+")
		if this and not plain[this] and track.WeightCurrent > best then
			best, id, at = track.WeightCurrent, this, math.floor(track.TimePosition * 100) / 100
		end
	end
	return id, at
end

function CrewRow.start(self: any, hooks: Hooks)
	local Players = game:GetService("Players")
	local Http = game:GetService("HttpService")
	local folder = Instance.new("Folder")
	folder.Name = "CrewRow"
	local values: { StringValue } = {}
	for n = 1, #Row.UNITS do
		local v = Instance.new("StringValue")
		v.Name = tostring(n)
		local d = Instance.new("StringValue")
		d.Name = "Decor"
		d.Parent = v
		local photo = Instance.new("StringValue")
		photo.Name = "Photo"
		photo.Parent = v
		v.Parent = folder
		values[n] = v
	end
	folder.Parent = game:GetService("ReplicatedStorage")
	self.hooks = hooks

	-- Each planning table (level 2 on): E opens the same card as the Hideout's (server/Heists).
	local tables: { ProximityPrompt } = {}
	for n, u in Row.UNITS do
		local at = Row.spot(u, Row.TABLE.x, Row.TABLE.z, Row.G + 4.4)
		local p = Instance.new("Part")
		p.Name = `CrewTable{n}`
		p.Size = Vector3.new(2, 1, 2)
		p.Transparency = 1
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		p.CFrame = CFrame.new(at.x, at.y, at.z)
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "Plan"
		prompt.ActionText = "Plan a heist"
		prompt.ObjectText = "Planning table"
		prompt.MaxActivationDistance = 12
		prompt.RequiresLineOfSight = false
		prompt.Enabled = false
		prompt.Parent = p
		p.Parent = workspace
		prompt.Triggered:Connect(function(player: Player)
			hooks.plan(player)
		end)
		tables[n] = prompt
	end

	-- Each camera (shared/CrewRow.PHOTO): E starts the count, then whoever of the crew is on the emblem
	-- is in the picture.
	local cameras: { ProximityPrompt } = {}
	local P = Row.PHOTO
	for n, u in Row.UNITS do
		local at = Row.spot(u, P.cam.x, P.cam.z, Row.G + 5.6)
		local p = Instance.new("Part")
		p.Name = `CrewCamera{n}`
		p.Size = Vector3.new(2, 2, 2)
		p.Transparency = 1
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		p.CFrame = CFrame.new(at.x, at.y, at.z)
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "Snap"
		prompt.ActionText = "Take a crew photo"
		prompt.ObjectText = "Camera"
		prompt.MaxActivationDistance = 9
		prompt.RequiresLineOfSight = false
		prompt.Enabled = false
		prompt.Parent = p
		p.Parent = workspace
		prompt.Triggered:Connect(function(player: Player)
			local no = self:canSnap(player.UserId, n)
			if no then
				hooks.no(player, no)
				return
			end
			local crew = self.slots[n].crew
			self.snaps[crew.id] = self.deps.clock()
			values[n]:SetAttribute("Snap", workspace:GetServerTimeNow() + Rules.PHOTO.count)
			task.wait(Rules.PHOTO.count)
			local there = {}
			for _, other in Players:GetPlayers() do
				local root = other.Character and other.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root and math.abs(root.Position.Y - Row.STREET_Y - Row.G - 4) < 7 then
					local unit, x, z = Row.at(root.Position.X, root.Position.Z)
					if unit and unit.n == n and (x - P.x) ^ 2 + (z - P.z) ^ 2 <= (P.r + 1) ^ 2 then
						local a, t = doing(other.Character :: Model)
						table.insert(there, { id = other.UserId, name = other.Name, x = x, a = a, t = t })
					end
				end
			end
			local photo, why = nil, "try again" :: string?
			if self.slots[n] and self.slots[n].crew.id == crew.id then
				photo, why = self:snap(n, there)
			end
			values[n]:SetAttribute("Snap", nil)
			if photo then
				self.update()
				hooks.snapped(player.UserId, crew, photo)
			else
				self.snaps[crew.id] = nil
				hooks.no(player, why or "try again")
			end
		end)
		cameras[n] = prompt
	end

	local function insideNow(): { [number]: number }
		local out = {}
		for _, player in Players:GetPlayers() do
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				local y = root.Position.Y - Row.STREET_Y
				if y > -4 and y < Row.EAVE + 30 then
					local u = Row.at(root.Position.X, root.Position.Z, 2)
					if u then
						out[player.UserId] = u.n
					end
				end
			end
		end
		return out
	end
	local function busyNow(): { [number]: boolean }
		local out = {}
		for _, n in insideNow() do
			out[n] = true
		end
		return out
	end
	self.busyNow, self.insideNow = busyNow, insideNow

	-- Puts warehouse n's look where every client sees it.
	function self.publish(n: number)
		local look = self:look(n)
		local text = if look then Http:JSONEncode(look) else ""
		local decor = self:decor(n)
		local furniture = if look and #decor > 0 then Http:JSONEncode(decor) else ""
		local d = values[n]:FindFirstChild("Decor") :: StringValue
		if d.Value ~= furniture then
			d.Value = furniture
		end
		if values[n].Value ~= text then
			values[n].Value = text
		end
		local s: Slot? = self.slots[n]
		local hq = look and s and self.deps.hq:get(s.crew.id)
		local photo = if hq and hq.photo then Http:JSONEncode(hq.photo) else ""
		local pv = values[n]:FindFirstChild("Photo") :: StringValue
		if pv.Value ~= photo then
			pv.Value = photo
		end
		cameras[n].Enabled = look ~= nil
		tables[n].Enabled = look ~= nil and look.level >= 2
	end
	local updating, again = false, false
	function self.update()
		if updating then
			again = true -- (something changed while it was looking: once more after)
			return
		end
		updating, again = true, false
		local ok, err = pcall(function()
			self:refresh(busyNow())
			for n = 1, #Row.UNITS do
				self.publish(n)
			end
		end)
		updating = false
		if not ok then
			warn(`[Cartopia] crew row: {err}`)
		end
		if again then
			task.defer(self.update)
		end
	end

	Players.PlayerRemoving:Connect(function(player)
		self:seen(player.UserId, nil)
	end)
	task.spawn(function()
		while true do
			task.wait(15)
			self.update()
		end
	end)
	-- Hanging out: counted every second, told to each player as HQHang ("<seconds>|<crewmates in>").
	task.spawn(function()
		while true do
			local dt = task.wait(1)
			local inside = insideNow()
			local done, shown = self:hangStep(inside, dt)
			for _, uid in done do
				self.hang[uid] = nil -- (tomorrow starts from nothing)
				task.spawn(hooks.hung, uid)
			end
			for _, player in Players:GetPlayers() do
				local h = shown[player.UserId]
				local text = if h and hooks.canHang(player.UserId) then `{math.floor(h.secs)}|{h.mates}` else nil
				if player:GetAttribute("HQHang") ~= text then
					player:SetAttribute("HQHang", text)
				end
				local theirs = self:hostOf(player.UserId, inside[player.UserId])
				local card = hooks.guest(player.UserId, theirs)
				if player:GetAttribute("HQGuest") ~= card then
					player:SetAttribute("HQGuest", card)
				end
			end
		end
	end)
end

-- GO IN: takes a player to a crew's headquarters, just inside its door. Yields.
function CrewRow.go(self: any, player: Player, crew: any): (any?, string?)
	local hq, answered = self.deps.hq:get(crew.id)
	if not hq then
		return nil, if answered then "hq closed" else "try again"
	elseif hq.level < 1 then
		return nil, "hq closed"
	end
	local mine = self.crewOf[player.UserId]
	if hq.door == "crew" and not (mine and mine.id == crew.id) then
		return nil, "hq shut"
	end
	local n = self:give(crew, self.busyNow(), true)
	if not n then
		return nil, "hq full"
	end
	self.publish(n)
	local ok, why = self.hooks.stand(player, Row.spot(Row.UNITS[n], 0, 8, Row.G, 0, 1))
	if not ok then
		return nil, why or "try again"
	end
	return n, nil
end

return CrewRow
