--!strict
-- The Ember Forge on the player's screen (shared/Forge has the rules, shared/ForgePlaces and ForgeRooms the
-- places, client/ForgeWorks and ForgeDrive what moves in each room, server/Forge keeps what they've done):
--
--   - the split rock on Mount Ember's road, warm and shut till they've once outrun the lava, then the
--     forge's own door;
--   - each room behind it: built as you're about to step in, its light, its way out, and cleared once
--     you've gone.
--
-- Nothing at all while the forge isn't finished (Forge.OPEN).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Forge = require(Shared:WaitForChild("Forge")) :: any
local Rooms = require(Shared:WaitForChild("ForgeRooms")) :: any
local Places = require(Shared:WaitForChild("ForgePlaces")) :: any
local DayNight = require(script.Parent.DayNight) :: any
local PlaceSounds = require(script.Parent.PlaceSounds) :: any
local SandKit = require(script.Parent.SandKit) :: any
local Works = require(script.Parent.ForgeWorks) :: any
Works.splash = require(script.Parent.ForgeDrive) :: any

local ClientForge = {}

local player = Players.LocalPlayer
local BUDGET = 150 -- parts built a frame
local CELL = 48 -- studs along a long room to a piece of it
local SEE = 230 -- how far along it is drawn
local NEAR = 260 -- how near the door on the mountain it's there

-- Lamplight on iron and brick, the far end lost in smoke.
local function look(ambient: string, exposure: number, fog: string, from: number, to: number): any
	return {
		ambient = Color3.fromHex(ambient),
		brightness = 0,
		exposure = exposure,
		bloom = 0.4,
		threshold = 1.3,
		saturation = 0.1,
		contrast = 0.08,
		fog = Color3.fromHex(fog),
		fogStart = from,
		fogEnd = to,
	}
end
local LIGHT = {
	cooling = look("#85695a", -0.05, "#2e1810", 90, 320),
	furnaces = look("#85695a", 0, "#2e1810", 110, 360),
	pour = look("#85695a", 0, "#2e1810", 110, 360),
	splash = look("#806658", 0, "#38190e", 80, 260),
} :: { [string]: any }

local function state(): any
	return Forge.decode(player:GetAttribute("Forge") :: string?)
end

function ClientForge.start()
	if not Forge.OPEN then
		return
	end
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Cartopia")
		local event = remotes:WaitForChild("Forge", 60) :: RemoteEvent?
		local function ask(action: string, arg: string?)
			if event then
				event:FireServer(action, arg or "")
			end
		end
		local banner: any = nil
		pcall(function()
			banner = require(script.Parent:FindFirstChild("PlaceBanner") :: any)
		end)

		-- ---- The rooms -------------------------------------------------------------------------------
		type Cell = { list: { any }, model: Model?, v: number }
		type Room = { id: string, model: Model, frame: CFrame, ready: boolean, cells: { [number]: Cell }?, door: { any }, open: number? }
		local room: Room? = nil
		local leaving = false

		local function cellsAt(r: Room, v: number, all: boolean?)
			local cells = r.cells
			if not cells then
				return
			end
			local best: Cell?, bestD = nil, math.huge
			for _, c in cells do
				local d = math.abs(c.v - v)
				if d < SEE and not c.model then
					if all then
						local m = Instance.new("Model")
						m.Name = "Reach"
						c.model = m
						SandKit.parts(c.list, r.frame, m)
						m.Parent = r.model
					elseif d < bestD then
						best, bestD = c, d
					end
				elseif d > SEE + CELL and c.model then
					c.model:Destroy()
					c.model = nil
				end
			end
			if best then
				local m = Instance.new("Model")
				m.Name = "Reach"
				best.model = m
				SandKit.parts(best.list, r.frame, m)
				m.Parent = r.model
			end
		end
		local function clear()
			local r = room
			if r then
				room = nil
				local t = Works[r.id]
				if t then
					pcall(t.clear)
				end
				r.model:Destroy()
			end
		end
		local go: (string?) -> ()
		local function doorFrame(r: Room, k: number): CFrame
			local o = Rooms.OUT[r.id]
			-- (Down into the floor, a little back in its frame.)
			return r.frame * CFrame.new(o.u, o.y - (Rooms.DOOR_H + 0.8) * k, o.v - o.s * 0.9)
		end
		local function build(id: string)
			clear()
			local q = Rooms.ROOMS[id]
			local m = Instance.new("Model")
			m.Name = `Forge_{id}`
			local r: Room = { id = id, model = m, frame = CFrame.new(q.x, q.y, q.z), ready = false, cells = nil, door = {}, open = nil }
			room = r
			m.Parent = workspace
			local trap = Works[id]
			if trap.long then
				local cells: { [number]: Cell } = {}
				for _, p in Rooms.pieces(id, player.UserId) do
					local n = math.floor(p.v / CELL)
					local c = cells[n]
					if not c then
						c = { list = {}, model = nil, v = (n + 0.5) * CELL }
						cells[n] = c
					end
					table.insert(c.list, p)
				end
				r.cells = cells
				cellsAt(r, Rooms.IN[id].v, true)
			else
				SandKit.parts(Rooms.pieces(id, player.UserId), r.frame, m, BUDGET)
			end
			if room ~= r then
				return
			end
			-- Its way in, shut behind you, and its way on.
			SandKit.parts(Rooms.door(1), r.frame * CFrame.new(0, 0, -0.9), m)
			if Rooms.OUT[id] then
				r.door = SandKit.parts(Rooms.door(Rooms.OUT[id].s), doorFrame(r, 0), m)
			end
			local exit = r.frame * CFrame.new(0, 4, 2)
			local out = SandKit.prompt(SandKit.anchor(m, "WayBack", exit.X, exit.Y, exit.Z), "Leave the forge", "The Way Out", 7)
			out.Triggered:Connect(function()
				go(nil)
			end)
			local ok, err = pcall(trap.dress, {
				model = m,
				frame = r.frame,
				uid = player.UserId,
				ask = ask,
				busy = function(): boolean
					return SandKit.moving or leaving
				end,
				back = function(at: any, words: string)
					local p = r.frame * CFrame.new(at.u, at.y, at.v)
					if SandKit.move({ x = p.X, y = p.Y, z = p.Z, yaw = math.pi }, { colour = "#1a0d08", fade = 0.25, words = words, ensure = function()
						cellsAt(r, at.v, true)
					end }) then
						SandKit.sfx("error")
					end
				end,
				open = function(words: string?)
					if r.open == nil and room == r then
						r.open = 0
						SandKit.sfx("unlock")
						SandKit.toast(words or "The way is open 🌋")
					end
				end,
			})
			if not ok then
				warn(`Forge: {id}: {err}`)
			end
			r.ready = true
		end

		-- Into room `id` (nil: out to the door on the mountain), behind a fade.
		go = function(id: string?)
			if leaving or SandKit.moving or not SandKit.afoot() then
				return
			end
			leaving = true
			local to: any
			if id then
				local I = Rooms.IN[id]
				to = Rooms.at(id, I.u, I.y, I.v)
				to.yaw = math.pi
			else
				to = Places.DOOR_OUT
			end
			local started = SandKit.move(to, {
				colour = "#120806",
				ensure = function()
					if id then
						build(id)
					end
				end,
				after = function()
					leaving = false
					if not id then
						clear()
					else
						local r = if id == Forge.EXIT.id then Forge.EXIT else Forge.ROOMS[Forge.INDEX[id]]
						if banner and type(banner.show) == "function" then
							-- ("SECRET FOUND!" over the first room's name only.)
							pcall(banner.show, r.name, r.sub, "🌋", id == Forge.ROOMS[1].id)
						end
					end
				end,
			})
			if not started then
				leaving = false
			end
		end
		-- The next room that's theirs to do.
		local function ahead(): string?
			local next = Forge.ROOMS[state().done + 1] or Forge.EXIT
			return next.id
		end
		if event then
			event.OnClientEvent:Connect(function(action: string, arg: string, result: string)
				local r = room
				if r and r.ready then
					local ok, err = pcall(Works[r.id].answer, action, arg, result)
					if not ok then
						warn("Forge:", err)
					end
				end
			end)
		end

		-- ---- The door on the mountain --------------------------------------------------------------------
		local outer: Model? = nil
		local wasOpen: boolean? = nil
		local D = Places.DOOR
		local function buildOuter(open: boolean)
			if outer then
				outer:Destroy()
			end
			local m = Instance.new("Model")
			m.Name = "ForgeDoor"
			m.Parent = workspace
			outer, wasOpen = m, open
			local at = CFrame.new(D.x, D.y, D.z) * CFrame.Angles(0, D.face, 0)
			SandKit.parts(if open then Places.door() else Places.sealed(), at, m)
			local w = at * CFrame.new(0, 3.6, 5)
			local p = SandKit.prompt(SandKit.anchor(m, "ForgeSpot", w.X, w.Y, w.Z), if open then "Step inside" else "Look closer", if open then Forge.NAME else "Warm Rock", 11)
			p.Triggered:Connect(function()
				if open then
					go(ahead())
				else
					SandKit.toast("Hot air blows through the cracks. Outrun Mount Ember's lava once and it will split open")
				end
			end)
		end
		player.CharacterAdded:Connect(function()
			leaving = false
			SandKit.moving = false
			clear()
		end)
		RunService.Heartbeat:Connect(function(dt)
			if not room then
				return
			end
			local now = workspace:GetServerTimeNow()
			local _, root = SandKit.body()
			local r = room
			if r and r.ready then
				local p = if root then r.frame:PointToObjectSpace(root.Position) else Vector3.new(0, -1000, 0)
				if r.cells then
					cellsAt(r, p.Z)
				end
				local ok, err = pcall(Works[r.id].step, dt, p.X, p.Y, p.Z, now)
				if not ok then
					warn("Forge:", err)
				end
				local open = r.open
				local o = Rooms.OUT[r.id]
				if not o then
					return -- (the way out: client/ForgeDrive's)
				end
				if open and open < 1 then
					open = math.min(1, open + dt / 1.6)
					r.open = open
					SandKit.shift(r.door, doorFrame(r, open * open * (3 - 2 * open)))
				end
				if root then
					if r.open == 1 and not leaving and math.abs(p.X - o.u) < 6 and math.abs(p.Y - o.y) < 9 and p.Z > o.v - 3.4 then
						local n = Forge.ROOMS[Forge.INDEX[r.id] + 1]
						go((n or Forge.EXIT).id)
					elseif Rooms.where(root.Position.X, root.Position.Y, root.Position.Z) == r.id and p.Y < o.y - 60 and not leaving then
						-- (Under the floor somehow: back to the way in.)
						local I = Rooms.at(r.id, Rooms.IN[r.id].u, Rooms.IN[r.id].y, Rooms.IN[r.id].v)
						I.yaw = math.pi
						SandKit.move(I, { colour = "#120806" })
					end
				end
			end
		end)

		-- ---- Where they are ---------------------------------------------------------------------------------
		pcall(function()
			PlaceSounds.place("emberForge", function(): number
				return if room ~= nil and player:GetAttribute("ExploringForge") == true then 1 else 0
			end)
		end)
		local where: string? = nil
		local wait: number = 0
		RunService.Heartbeat:Connect(function(dt)
			wait -= dt
			if wait > 0 then
				return
			end
			wait = 0.25
			local _, root = SandKit.body()
			if not root then
				return
			end
			local p = root.Position
			local far = (p - Vector3.new(D.x, D.y, D.z)).Magnitude
			if far < NEAR then
				local open = state().door
				if not outer or open ~= wasOpen then
					buildOuter(open)
				end
			elseif outer and far > NEAR + 60 then
				outer:Destroy()
				outer = nil
			end
			local at = Rooms.where(p.X, p.Y, p.Z)
			if at ~= where then
				where = at
				DayNight.setIndoor(if at then LIGHT[at] else nil)
				player:SetAttribute("ExploringForge", if at then true else nil)
			end
			if at == nil and room and not SandKit.moving and not leaving then
				clear()
			elseif at and not room and not SandKit.moving and not leaving then
				-- (Put in a room some other way, such as a rejoin where they stood.)
				go(ahead())
			end
		end)
	end)
end

return ClientForge
