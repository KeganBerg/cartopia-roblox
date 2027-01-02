--!strict
-- Runs squads (server/Squads) and crew showdowns (server/Showdown) on a live server: what players ask
-- for, the showdown's race at the Cartopia Raceway ten times a second, and each player's "Squad" and
-- "Showdown" attributes, which their game draws (client/Squads, client/Showdown).

-- (Also loadable outside Roblox for tests/teamup.luau, which hands start its own players and clock.)
local roblox: any = (getfenv(1) :: any).game
local Shared: any = if roblox then roblox:GetService("ReplicatedStorage"):WaitForChild("Shared") else nil
local Ev = (if Shared then require(Shared:WaitForChild("HubEvents")) else (require :: any)("../shared/HubEvents")) :: any
local Raceway = (if Shared then require(Shared:WaitForChild("Raceway")) else (require :: any)("../shared/Raceway")) :: any
local HubRace = (if roblox then require((script :: any).Parent.HubRace) else (require :: any)("./HubRace")) :: any
local Showdown = (if roblox then require((script :: any).Parent.Showdown) else (require :: any)("./Showdown")) :: any
local Squads = (if roblox then require((script :: any).Parent.Squads) else (require :: any)("./Squads")) :: any

local TeamUp = {}

export type Hooks = {
	pitch: number,
	crewOf: (userId: number) -> any?, -- their crew (Crews.mine's)
	crew: (crewId: string) -> any?,
	name: (userId: number) -> string,
	racing: (player: Player) -> boolean,
	grid: (player: Player) -> boolean, -- onto a free place on the raceway's grid
	found: (player: Player, id: string) -> boolean, -- Prefs.hasFound
	toast: (player: Player, text: string) -> (),
	pay: (userId: number, won: boolean) -> number,
	over: (won: any, lost: any, score: { a: number, b: number }, winners: { number }) -> (),
	finished: (userId: number, won: boolean) -> (), -- a showdown race counts for their crew
}

export type World = {
	players: any, -- Players
	clock: () -> number,
	encode: (view: any) -> any,
	spawn: (run: () -> ()) -> (),
}
local function live(): World
	local http = roblox:GetService("HttpService")
	return {
		players = roblox:GetService("Players"),
		clock = function(): number
			return workspace:GetServerTimeNow()
		end,
		encode = function(view: any): any
			return http:JSONEncode(view)
		end,
		spawn = function(run: () -> ())
			task.spawn(run)
		end,
	}
end

local function look(c: any): any
	return { id = c.id, name = c.name, tag = c.tag, emblem = c.emblem, color = c.color }
end

function TeamUp.start(remotes: any, hooks: Hooks, with: World?): any
	local world = with or live()
	local Players, clock = world.players, world.clock
	local function put(userId: number, key: string, view: any?)
		local player = Players:GetPlayerByUserId(userId)
		if player then
			player:SetAttribute(key, if view then world.encode(view) else nil)
		end
	end
	local route = table.clone(Ev.RACE)
	route.id, route.name = "showdown", "Crew Showdown"
	local race = HubRace.new(route, hooks.pitch, Raceway.onGrid)
	race:setHeights(function(): number
		return Raceway.FLOOR_Y
	end)

	-- In something of their own: a race, a heist, a derby, a run down the Depths.
	local function busy(userId: number): boolean
		local p = Players:GetPlayerByUserId(userId)
		return p == nil or hooks.racing(p) or p:GetAttribute("InDerby") == true or p:GetAttribute("DepthsRun") ~= nil or p:GetAttribute("Heist") ~= nil
	end

	local duel = Showdown.new({
		clock = clock,
		race = race,
		here = function(crewId: string): { number }
			local c = hooks.crew(crewId)
			local out = {}
			for _, p in Players:GetPlayers() do
				if c and c.members[tostring(p.UserId)] then
					table.insert(out, p.UserId)
				end
			end
			return out
		end,
		crewOf = function(userId: number): any?
			local c = hooks.crewOf(userId)
			return if c then look(c) else nil
		end,
		name = hooks.name,
		grid = function(userId: number): (boolean, string?)
			local p = Players:GetPlayerByUserId(userId)
			if not p then
				return false, "try again"
			elseif busy(userId) then
				return false, "squad busy"
			end
			return hooks.grid(p), "try again"
		end,
		-- (The Grand Prix, each hour, has the grid to itself: from a little before it opens, as a
		-- showdown's own grid would still be filling.)
		taken = function(): string?
			local s = Ev.state(clock())
			if s.id == "race" and (s.phase == "live" or s.from - clock() < 75) then
				return "showdown gp"
			end
			return nil
		end,
		show = function(userId: number, view: any?)
			put(userId, "Showdown", view)
		end,
		pay = function(userId: number, won: boolean): number
			hooks.finished(userId, won)
			return hooks.pay(userId, won)
		end,
		over = hooks.over,
	})
	local squads = Squads.new({
		clock = clock,
		name = hooks.name,
		show = function(userId: number, view: any?)
			put(userId, "Squad", view)
		end,
		busy = busy,
	})

	-- ---- The race -------------------------------------------------------------------------------
	local trial: RemoteEvent? = nil
	local function send(out: { [number]: { any } })
		for id, events in out do
			local p = Players:GetPlayerByUserId(id)
			if p and trial then
				for _, e in events do
					trial:FireClient(p, e)
				end
			end
		end
	end
	local function at(userId: number): (number?, number?, number?, boolean?)
		local p = Players:GetPlayerByUserId(userId)
		local character = p and p.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not p or not root then
			return nil
		end
		local v, pos = root.AssemblyLinearVelocity, root.Position
		return pos.X, pos.Z, Vector3.new(v.X, 0, v.Z).Magnitude, p:GetAttribute("Driving") == true
	end
	world.spawn(function()
		trial = remotes:WaitForChild("Trial", 60) :: RemoteEvent?
		if trial then
			trial.OnServerEvent:Connect(function(player: Player, op: any, i: any, when: any)
				if not duel:running(player.UserId) then
					return
				elseif op == "pass" then
					race:pass(player.UserId, i, when, clock())
				elseif op == "quit" then
					send({ [player.UserId] = race:quit(player.UserId) })
				end
			end)
		end
		local last = 0
		while true do
			task.wait(if duel.cur then 0.1 else 0.5)
			local ok, err = pcall(function()
				send(duel:step(at))
				if os.clock() - last >= 1 then
					last = os.clock()
					squads:step()
				end
			end)
			if not ok then
				warn(`[Cartopia] showdown: {err}`)
			end
		end
	end)

	-- ---- What players ask for --------------------------------------------------------------------
	local api: any = { duel = duel, squads = squads }
	function api.running(userId: number): boolean
		return duel:running(userId)
	end
	-- The other crews with drivers here, biggest first.
	function api.rivals(userId: number): { any }
		local mine = hooks.crewOf(userId)
		local by: { [string]: any } = {}
		local out = {}
		for _, p in Players:GetPlayers() do
			local c = hooks.crewOf(p.UserId)
			if c and mine and c.id ~= mine.id then
				if not by[c.id] then
					by[c.id] = look(c)
					by[c.id].n = 0
					table.insert(out, by[c.id])
				end
				by[c.id].n += 1
			end
		end
		table.sort(out, function(a, b)
			return if a.n ~= b.n then a.n > b.n else a.name < b.name
		end)
		return out
	end
	-- Answers true (with what the op returns), or nil and why not; nil and "" for an op that isn't ours.
	function api.ask(player: Player, op: string, arg: any): (any, string?)
		local id = player.UserId
		if op == "showdownAsk" and type(arg) == "string" and #arg <= 64 then
			if busy(id) then
				return nil, "squad busy"
			end
			local c = hooks.crew(arg)
			return duel:ask(id, if c then look(c) else nil)
		elseif op == "showdownAnswer" then
			if arg == true and busy(id) then
				return nil, "squad busy"
			end
			return duel:answer(id, arg == true)
		elseif op == "showdownJoin" then
			return duel:join(id)
		elseif op == "squadInvite" and type(arg) == "number" then
			if not Players:GetPlayerByUserId(arg) then
				return nil, "squad gone"
			end
			return squads:invite(id, arg)
		elseif op == "squadAnswer" and type(arg) == "table" and type(arg.by) == "number" then
			return squads:answer(id, arg.by, arg.yes == true)
		elseif op == "squadLeave" then
			return squads:leave(id), nil
		elseif op == "squadKick" and type(arg) == "number" then
			return squads:kick(id, arg)
		elseif op == "squadCall" and type(arg) == "string" then
			if busy(id) then
				return nil, "squad busy"
			end
			local s = squads.of[id]
			if s and s.list[1] == id and clock() - s.calledAt < Squads.EVERY then
				return nil, "too soon"
			end
			local can: ((number) -> boolean)? = nil
			if arg == "depths" then
				if not hooks.found(player, "depths") then
					return nil, "squad depths"
				end
				can = function(other: number): boolean
					local p = Players:GetPlayerByUserId(other)
					return p ~= nil and hooks.found(p, "depths")
				end
			elseif arg == "race" and s and s.list[1] == id then
				local ok, why = duel:squad(id, s.list)
				if not ok then
					return nil, why
				end
			end
			local called, why = squads:call(id, arg, can)
			if called and can and s then
				for _, other in s.list do
					local p = Players:GetPlayerByUserId(other)
					if p and other ~= id and not can(other) then
						hooks.toast(p, "🔥 Your squad's off to the Endless Depths. Beat the Catacombs to join them!")
					end
				end
			end
			return called, why
		end
		return nil, ""
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		duel:leave(player.UserId)
		squads:forget(player.UserId)
	end)
	return api
end

return TeamUp
