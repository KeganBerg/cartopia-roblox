--!strict
-- Bunker 9 on the server (shared/Bunker; client/Bunker and client/Popups/Bunker draw it and ask).
--
-- The masts: once a player has found the hatch (the quest started), standing by a mast's hut
-- (Bunker.LISTEN) while it's on the air marks that they heard its code.
-- Everything else is something the player does at a spot, each checked here: where they stand
-- (within Bunker.REACH of the thing, in 3D), the quest's step, what's already done:
--
--   Bunker  RemoteEvent  client -> server:
--                          ("hatch", { a, b, c })  the three codes (three-figure numbers)
--                          ("take", k)             fuel can k (1, 2)
--                          ("pour")                both cans into the generator
--                          ("start")               the generator's starter
--                          ("wire", turns)         the wiring board's turns (rows of quarter turns)
--                          ("cmd", { d1..d4 })     the command door's code
--                          ("key", k)              launch key k (1, 2)
--                        server -> client:
--                          (action, ok, extra?)    each one's answer; ("heard", k) a mast's code
--   Player attribute Bunker: the letters of what's done (shared/Bunker.LETTERS), for the client.
--
-- Each mark is in the quest's state (server/SideQuests mark: saved with their quests).

-- (Plain requires outside Roblox, so tests/bunker can run Server.act.)
local env = (getfenv(1) :: any)
local Shared = if env.game then env.game:GetService("ReplicatedStorage"):WaitForChild("Shared") else nil
local Bunker = (if Shared then require(Shared:WaitForChild("Bunker")) else (require :: any)("../shared/Bunker")) :: any
local Quests = (if Shared then require(Shared:WaitForChild("SideQuests")) else (require :: any)("../shared/SideQuests")) :: any

local Server = {}

-- The steps (shared/SideQuests "bunker") by what each needs.
local function stepOf(key: string?): number
	local q = Quests.byId.bunker
	for i, s in q.steps do
		if s.needs == key then
			return i
		end
	end
	return 0
end
Server.HATCH_STEP = stepOf(Bunker.HATCH_KEY)
Server.POWER_STEP = stepOf(Bunker.POWER_KEY)
Server.WIRED_STEP = stepOf(Bunker.WIRED_KEY)
Server.CMD_STEP = stepOf(Bunker.CMD_KEY)
Server.SILO_STEP = stepOf(Bunker.SILO_KEY)

local function near(pos: Vector3, u: number, y: number, v: number, reach: number?): boolean
	local x, z = Bunker.toWorld(u, v)
	local dx, dy, dz = pos.X - x, pos.Y - (y + 2.5), pos.Z - z
	return math.sqrt(dx * dx + dy * dy + dz * dz) <= (reach or Bunker.REACH)
end

local function digits(t: any, n: number): { number }?
	if type(t) ~= "table" or #t ~= n then
		return nil
	end
	local out = {}
	for i = 1, n do
		local d = t[i]
		if type(d) ~= "number" or d ~= d or d < 0 or d > 9 or d % 1 ~= 0 then
			return nil
		end
		out[i] = d
	end
	return out
end

-- What an action does (pure, for the tests): given the quest's step, the state, where the player
-- stands, the action and its argument, and the server's clock; keyAt is this player's launch keys'
-- last turns (changed in place). Returns the keys to mark, and the answer (ok, extra).
function Server.act(step: number, state: { [string]: number }, pos: Vector3, action: string, arg: any, now: number, keyAt: { [number]: number }): ({ string }, boolean, any)
	local has = function(key: string): boolean
		return (state[key] or 0) > 0
	end
	if action == "hatch" then
		if step ~= Server.HATCH_STEP or has(Bunker.HATCH_KEY) or not near(pos, Bunker.HATCH.u, Bunker.BOAT.y, Bunker.HATCH.v, 12) then
			return {}, false, nil
		end
		-- (Three codes, each three figures: dials { 4, 7, 2 }, 472 or "472".)
		if type(arg) ~= "table" or #arg ~= 3 then
			return {}, false, nil
		end
		for k = 1, 3 do
			local code = arg[k]
			local want = Bunker.codeText(k)
			local dials = if type(code) == "table" then digits(code, 3) else nil
			local got = if dials then `{dials[1]}{dials[2]}{dials[3]}` elseif type(code) == "number" and code == code then string.format("%03d", math.floor(code)) elseif type(code) == "string" then code else ""
			if got ~= want then
				return {}, false, "wrong"
			end
		end
		return { Bunker.HATCH_KEY }, true, nil
	elseif action == "take" then
		local k = if type(arg) == "number" then math.floor(arg) else 0
		local c = Bunker.CANS[k]
		if not c or step ~= Server.POWER_STEP or has(Bunker.CAN_KEYS[k]) or not near(pos, c.u, c.y, c.v) then
			return {}, false, nil
		end
		return { Bunker.CAN_KEYS[k] }, true, k
	elseif action == "pour" then
		local g = Bunker.GEN
		if step ~= Server.POWER_STEP or has(Bunker.FUEL_KEY) or not near(pos, g.u, g.y, g.v - 2, 9) then
			return {}, false, nil
		end
		if not (has(Bunker.CAN_KEYS[1]) and has(Bunker.CAN_KEYS[2])) then
			return {}, false, "cans"
		end
		return { Bunker.FUEL_KEY }, true, nil
	elseif action == "start" then
		local g = Bunker.GEN
		if step ~= Server.POWER_STEP or has(Bunker.POWER_KEY) or not near(pos, g.u, g.y, g.v - 2, 9) then
			return {}, false, nil
		end
		if not has(Bunker.FUEL_KEY) then
			return {}, false, "fuel"
		end
		return { Bunker.POWER_KEY }, true, nil
	elseif action == "wire" then
		local w = Bunker.WIRE_AT
		if step ~= Server.WIRED_STEP or has(Bunker.WIRED_KEY) or not near(pos, w.u + 2, w.y, w.v, 10) then
			return {}, false, nil
		end
		if type(arg) ~= "table" then
			return {}, false, nil
		end
		local turns = {}
		for r = 1, Bunker.WIRE.rows do
			local row = arg[r]
			if type(row) ~= "table" then
				return {}, false, nil
			end
			turns[r] = {}
			for c = 1, Bunker.WIRE.cols do
				local t = row[c]
				turns[r][c] = if type(t) == "number" and t == t then math.floor(t) % 4 else 0
			end
		end
		local _, out = Bunker.powered(turns)
		if not out then
			return {}, false, "wrong"
		end
		return { Bunker.WIRED_KEY }, true, nil
	elseif action == "cmd" then
		local kp = Bunker.KEYPAD
		if step ~= Server.CMD_STEP or has(Bunker.CMD_KEY) or not near(pos, kp.u, kp.y, kp.v, 9) then
			return {}, false, nil
		end
		local d = digits(arg, 4)
		if not d then
			return {}, false, nil
		end
		for i = 1, 4 do
			if d[i] ~= Bunker.CMD_CODE[i] then
				return {}, false, "wrong"
			end
		end
		return { Bunker.CMD_KEY }, true, nil
	elseif action == "key" then
		local k = if type(arg) == "number" then math.floor(arg) else 0
		local kk = Bunker.KEYS[k]
		if not kk or step ~= Server.SILO_STEP or has(Bunker.SILO_KEY) or not near(pos, kk.u, kk.y, kk.v - 0.4, 7) then
			return {}, false, nil
		end
		keyAt[k] = now
		local other = keyAt[3 - k]
		if other and now - other <= Bunker.KEY_WINDOW then
			return { Bunker.SILO_KEY }, true, "both"
		end
		return {}, true, "one"
	end
	return {}, false, nil
end

function Server.start(remotes: Instance, sideQuests: any)
	local Players = game:GetService("Players")
	local clock = require((Shared :: Instance):WaitForChild("Game"):WaitForChild("clock")) :: any
	local event = Instance.new("RemoteEvent")
	event.Name = "Bunker"
	event.Parent = remotes
	local last: { [number]: number } = {}
	local keyAt: { [number]: { [number]: number } } = {}

	local function show(player: Player)
		local st = sideQuests.state[player.UserId]
		local text = Bunker.encode(st)
		if player:GetAttribute("Bunker") ~= text then
			player:SetAttribute("Bunker", if text == "" then nil else text)
		end
	end

	event.OnServerEvent:Connect(function(player: Player, action: any, arg: any)
		if type(action) ~= "string" then
			return
		end
		local uid = player.UserId
		local t = os.clock()
		if t - (last[uid] or 0) < 0.3 then
			return
		end
		last[uid] = t
		local p = sideQuests.progress[uid]
		local st = sideQuests.state[uid]
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not p or not st or not root then
			return
		end
		keyAt[uid] = keyAt[uid] or {}
		local marks, ok, extra = Server.act(p.bunker or 0, st, root.Position, action, arg, workspace:GetServerTimeNow(), keyAt[uid])
		for _, key in marks do
			sideQuests:mark(uid, key, 1)
		end
		if #marks > 0 then
			show(player)
		end
		event:FireClient(player, action, ok, extra)
	end)

	-- The masts: a second at a time, who's by one while it's on the air.
	task.spawn(function()
		while true do
			task.wait(1)
			local phase = clock.dayPhase(DateTime.now().UnixTimestampMillis)
			local spots = Bunker.mastSpots()
			for _, player in Players:GetPlayers() do
				local uid = player.UserId
				local p = sideQuests.progress[uid]
				local st = sideQuests.state[uid]
				local character = player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
				-- (Once they've found the hatch, and till they've finished.)
				if p and st and root and (p.bunker or 0) >= 2 and (p.bunker or 0) < Quests.DONE then
					local pos = root.Position
					for k, s in spots do
						if (st[Bunker.HEARD[k]] or 0) == 0 and Bunker.onAir(k, phase) then
							local flat = Vector2.new(pos.X - s.x, pos.Z - s.z).Magnitude
							if flat <= Bunker.LISTEN and math.abs(pos.Y - s.y) < 30 then
								sideQuests:mark(uid, Bunker.HEARD[k], 1)
								show(player)
								event:FireClient(player, "heard", true, k)
							end
						end
					end
				end
				show(player)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		last[player.UserId] = nil
		keyAt[player.UserId] = nil
	end)
end

return Server
