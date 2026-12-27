--!strict
-- The Temple of the Stone Serpent on the player's screen (shared/Serpent has the rules, shared/
-- ValleyPlaces and SerpentRooms the places, client/SerpentTraps, SerpentTrials and SerpentDrive what moves in each room, server/Serpent
-- keeps what they've done; client/Farmland draws the valley's still things):
--
--   - Pilar Sorrel at the camp, and their notebook;
--   - the great stair that flattens into a slide, down to the hidden beach;
--   - the vines up the gorge, and the river that washes you back to the beach;
--   - the serpent's mouth, and each room behind it: built as you're about to step in, its light, its way
--     out, and cleared once you've gone.
--
-- Nothing at all while the valley's closed (Valley.OPEN).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Valley = require(Shared:WaitForChild("LostValley")) :: any
local Serpent = require(Shared:WaitForChild("Serpent")) :: any
local Rooms = require(Shared:WaitForChild("SerpentRooms")) :: any
local Places = require(Shared:WaitForChild("ValleyPlaces")) :: any
local Temple = require(Shared:WaitForChild("ValleyTemple")) :: any
local Quests = require(Shared:WaitForChild("SideQuests")) :: any
local DayNight = require(script.Parent.DayNight) :: any
local PlaceSounds = require(script.Parent.PlaceSounds) :: any
local QuestFolk = require(script.Parent.QuestFolk) :: any
local SandKit = require(script.Parent.SandKit) :: any
local Traps = require(script.Parent.SerpentTraps) :: any
for id, t in require(script.Parent.SerpentTrials) :: any do
	Traps[id] = t
end
Traps.coil = require(script.Parent.SerpentDrive) :: any

local ClientSerpent = {}

local player = Players.LocalPlayer
local BUDGET = 150 -- parts built a frame
local CELL = 48 -- studs along a long room to a piece of it
local SEE = 230 -- how far along it is drawn

-- Warm torchlight, the far end of a room lost in dusk.
local function look(ambient: string, exposure: number, fog: string, from: number, to: number): any
	return {
		ambient = Color3.fromHex(ambient),
		brightness = 0,
		exposure = exposure,
		bloom = 0.35,
		threshold = 1.4,
		saturation = 0.1,
		contrast = 0.08,
		fog = Color3.fromHex(fog),
		fogStart = from,
		fogEnd = to,
	}
end
local LIGHT = {
	walls = look("#75684f", -0.1, "#2c2416", 70, 300),
	idol = look("#7a6b50", -0.1, "#2c2416", 90, 340),
	boulder = look("#75684f", -0.05, "#2a2114", 60, 230),
	cisterns = look("#66705c", -0.1, "#1d2a24", 90, 340),
	watchers = look("#6f624c", -0.15, "#2a2114", 80, 320),
	halls = look("#7a6d54", -0.05, "#2c2416", 90, 330),
	heart = look("#66705c", -0.1, "#1d2a24", 90, 340),
	coil = look("#7c745c", -0.05, "#2a2a1c", 130, 420),
} :: { [string]: any }

local function state(): any
	return Serpent.decode(player:GetAttribute("Serpent") :: string?)
end
local function driving(humanoid: Humanoid): boolean
	return player:GetAttribute("Driving") == true or humanoid.SeatPart ~= nil
end
local function toSlope(p: Vector3): (number, number)
	-- (Into the temple's own frame: shared/LostValley fromTemple the other way.)
	local T = Valley.TEMPLE
	local c, s = math.cos(T.yaw), math.sin(T.yaw)
	local dx, dz = p.X - T.x, p.Z - T.z
	return dx * c - dz * s, dx * s + dz * c
end

function ClientSerpent.start()
	if not Valley.OPEN then
		return
	end
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Cartopia")
		local event = remotes:WaitForChild("Serpent", 60) :: RemoteEvent?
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
				local t = Traps[r.id]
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
			m.Name = `Temple_{id}`
			local r: Room = { id = id, model = m, frame = CFrame.new(q.x, q.y, q.z), ready = false, cells = nil, door = {}, open = nil }
			room = r
			m.Parent = workspace
			local trap = Traps[id]
			if trap.long then
				local cells: { [number]: Cell } = {}
				for _, p in Rooms.pieces(id) do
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
				SandKit.parts(Rooms.pieces(id), r.frame, m, BUDGET)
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
			local out = SandKit.prompt(SandKit.anchor(m, "WayBack", exit.X, exit.Y, exit.Z), "Leave the temple", "The Way Out", 7)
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
					if SandKit.move({ x = p.X, y = p.Y, z = p.Z, yaw = math.pi }, { colour = "#17120a", fade = 0.25, words = words, ensure = function()
						cellsAt(r, at.v, true)
					end }) then
						SandKit.sfx("error")
					end
				end,
				open = function(words: string?)
					if r.open == nil and room == r then
						r.open = 0
						SandKit.sfx("unlock")
						SandKit.toast(words or "The way is open 🐍")
					end
				end,
			})
			if not ok then
				warn(`Temple: {id}: {err}`)
			end
			r.ready = true
		end

		-- Into room `id` (nil: out to the serpent's mouth), behind a fade.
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
				to = Places.MOUTH_OUT
			end
			local started = SandKit.move(to, {
				colour = "#0f0c07",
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
						local r = if id == Serpent.EXIT.id then Serpent.EXIT else Serpent.ROOMS[Serpent.INDEX[id]]
						if banner and type(banner.show) == "function" then
							-- ("SECRET FOUND!" over the first room's name only.)
							pcall(banner.show, r.name, r.sub, "🐍", id == Serpent.ROOMS[1].id)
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
			local next = Serpent.ROOMS[state().done + 1] or Serpent.EXIT
			return next.id
		end
		if event then
			event.OnClientEvent:Connect(function(action: string, arg: string, result: string)
				local r = room
				if r and r.ready then
					local ok, err = pcall(Traps[r.id].answer, action, arg, result)
					if not ok then
						warn("Temple:", err)
					end
				end
			end)
		end

		-- ---- Outside ------------------------------------------------------------------------------------
		local outer: Model? = nil
		local quill: any = nil
		type Vine = { list: { any }, base: CFrame, theta: number, from: number }
		local vines: { Vine } = {}
		local slide: BasePart? = nil
		-- What they're doing out there: "wait" for a vine to come, "ride" it, "fly" off it, "slide".
		type Act = { kind: string, k: number, t: number, from: Vector3?, to: Vector3?, v: number?, speed: number? }
		local act: Act? = nil
		local told = false
		local SWING, BEAT = math.rad(50), 3.6

		local function quit(humanoid: Humanoid?)
			act = nil
			if humanoid then
				humanoid.PlatformStand = false
				humanoid.AutoRotate = true
			end
		end
		local function buildOuter()
			if outer then
				return
			end
			local m = Instance.new("Model")
			m.Name = "TempleOutside"
			m.Parent = workspace
			outer = m
			pcall(function()
				local Q = Places.QUILL
				local f = QuestFolk.build("quill", Quests.LOOKS.quill, CFrame.new(Q.x + 1.6, Q.y + 0.6, Q.z + 5) * CFrame.Angles(0, 0.6, 0), m)
				quill = f
				SandKit.nameTag(m, f.head, "Pilar Sorrel")
				local p = SandKit.prompt(SandKit.anchor(m, "PilarSpot", Q.x + 1.6, Q.y + 3.6, Q.z + 5), "Talk", "Pilar Sorrel", 11)
				p.Triggered:Connect(function()
					local card = script.Parent:FindFirstChild("Popups")
					card = card and card:FindFirstChild("PilarNotebook")
					if card then
						(require(card :: any) :: any).open()
					end
				end)
			end)
			local M = Places.MOUTH_PROMPT
			SandKit.prompt(SandKit.anchor(m, "MouthSpot", M.x, M.y, M.z), "Step inside", "The Serpent's Mouth", 13).Triggered:Connect(function()
				go(ahead())
			end)
			local L = Places.MOUTH_LAND
			SandKit.prompt(SandKit.anchor(m, "BackSpot", L.x + 1, L.y + 3, L.z - 4), "Climb down to the beach", "The River", 8).Triggered:Connect(function()
				if SandKit.afoot() then
					SandKit.move(Places.BEACH_LAND, { colour = "#0d2a28" })
				end
			end)
			table.clear(vines)
			for k, s in Places.SWINGS do
				local base = CFrame.new(s.x, s.y, s.z) * CFrame.Angles(0, s.yaw, 0)
				vines[k] = { list = SandKit.parts(Places.swingVine(), base, m), base = base, theta = 0, from = s.from }
				local a = Places.STONES[s.from]
				local p = SandKit.prompt(SandKit.anchor(m, "VineSpot", a.x, a.y + 3.4, a.z), "Grab the vine", "River Vine", 7)
				p.Triggered:Connect(function()
					if act == nil and SandKit.afoot() and not SandKit.moving then
						act = { kind = "wait", k = k, t = 0 }
					end
				end)
			end
		end
		local function clearOuter()
			local _, _, humanoid = SandKit.body()
			if act then
				quit(humanoid)
			end
			if outer then
				outer:Destroy()
			end
			outer, quill, slide = nil, nil, nil
			table.clear(vines)
		end
		UserInputService.JumpRequest:Connect(function()
			local a = act
			if not a or a.kind ~= "ride" or a.t < 0.35 then
				return
			end
			local _, root, humanoid = SandKit.body()
			local q = vines[a.k]
			if not root or not humanoid or not q then
				return
			end
			if q.theta > math.rad(20) then
				-- Off the front of the swing: over to the next stone.
				local to = Places.SWINGS[a.k].to
				act = { kind = "fly", k = a.k, t = 0, from = root.Position, to = Vector3.new(to.x, to.y + humanoid.HipHeight + root.Size.Y / 2 + 0.1, to.z) } :: Act
				SandKit.play("boost", 1.5, 0.2)
			else
				-- Too soon: down into the river.
				quit(humanoid)
				root.AssemblyLinearVelocity = q.base.LookVector * -14 + Vector3.new(0, 10, 0)
			end
		end)
		player.CharacterAdded:Connect(function()
			act = nil
			leaving = false
			SandKit.moving = false
			clear()
		end)

		-- The great stair: a slope of worn stone over its steps, and down they go.
		local STAIR = Temple.STAIR
		local function slopeAt(v: number): number
			return STAIR.y0 + (STAIR.y1 - STAIR.y0) * (STAIR.v0 - v) / (STAIR.v0 - STAIR.v1)
		end
		local function flatten()
			if slide or not outer then
				return
			end
			local T = Valley.TEMPLE
			local mid = (STAIR.v0 + STAIR.v1) / 2
			local x, z = Valley.fromTemple(0, mid)
			local p = Instance.new("WedgePart")
			p.Name = "StairSlide"
			p.Anchored = true
			p.CanCollide = false
			p.CastShadow = false
			p.Color = Color3.fromHex(Temple.STONE[3])
			p.Material = Enum.Material.Limestone
			p.Size = Vector3.new(Temple.STAIR_W - 0.4, STAIR.y1 - STAIR.y0, STAIR.v0 - STAIR.v1)
			p.CFrame = CFrame.new(x, (STAIR.y0 + STAIR.y1) / 2 + 1.4, z) * CFrame.Angles(0, T.yaw + math.pi, 0)
			p.Parent = outer
			slide = p
			task.delay(5, function()
				if slide == p then
					slide = nil
				end
				p:Destroy()
			end)
		end

		local greeted = false
		local spin = 0
		local wet = 0
		RunService.Heartbeat:Connect(function(dt)
			if not outer and not room then
				return
			end
			spin += dt
			local now = workspace:GetServerTimeNow()
			local _, root, humanoid = SandKit.body()
			local r = room
			if r and r.ready then
				local p = if root then r.frame:PointToObjectSpace(root.Position) else Vector3.new(0, -1000, 0)
				if r.cells then
					cellsAt(r, p.Z)
				end
				local ok, err = pcall(Traps[r.id].step, dt, p.X, p.Y, p.Z, now)
				if not ok then
					warn("Temple:", err)
				end
				local open = r.open
				local o = Rooms.OUT[r.id]
				if not o then
					return -- (the way out: client/SerpentDrive's)
				end
				if open and open < 1 then
					open = math.min(1, open + dt / 1.6)
					r.open = open
					SandKit.shift(r.door, doorFrame(r, open * open * (3 - 2 * open)))
				end
				if root then
					if r.open == 1 and not leaving and math.abs(p.X - o.u) < 6 and math.abs(p.Y - o.y) < 9 and p.Z > o.v - 3.4 then
						local n = Serpent.ROOMS[Serpent.INDEX[r.id] + 1]
						go((n or Serpent.EXIT).id)
					elseif Rooms.where(root.Position.X, root.Position.Y, root.Position.Z) == r.id and p.Y < o.y - 60 and not leaving then
						-- (Under the floor somehow: back to the way in.)
						local I = Rooms.at(r.id, Rooms.IN[r.id].u, Rooms.IN[r.id].y, Rooms.IN[r.id].v)
						I.yaw = math.pi
						SandKit.move(I, { colour = "#0f0c07" })
					end
				end
				return
			end
			if not root or not humanoid then
				return
			end
			local eye = root.Position
			if quill and (Vector3.new(Places.QUILL.x, Places.QUILL.y, Places.QUILL.z) - eye).Magnitude < 130 then
				pcall(QuestFolk.update, quill, spin, workspace.CurrentCamera.CFrame.Position)
			end
			-- The vines, each a little after the last.
			for k, q in vines do
				q.theta = SWING * math.sin((now + k * 0.9) * 2 * math.pi / BEAT)
				if (q.base.Position - eye).Magnitude < 260 then
					SandKit.shift(q.list, q.base * CFrame.Angles(-q.theta, 0, 0))
				end
			end
			local a = act
			if a then
				a.t += dt
				if driving(humanoid) or SandKit.moving then
					quit(humanoid)
				elseif a.kind == "wait" or a.kind == "ride" then
					local q = vines[a.k]
					local s = Places.STONES[q.from]
					local grip = q.base * CFrame.Angles(-q.theta, 0, 0) * CFrame.new(0, -Places.VINE - 2.4, 0.9)
					if a.kind == "wait" then
						if (Vector3.new(s.x, s.y, s.z) - eye).Magnitude > 14 then
							act = nil
						elseif q.theta < -SWING * 0.8 then
							a.kind, a.t, a.from = "ride", 0, eye
							humanoid.PlatformStand = true
							SandKit.play("step", 1.3, 0.4)
							if not told then
								told = true
								SandKit.toast("Jump off when it swings out to the next stone! 🌿")
							end
						end
					else
						local e = math.min(1, a.t / 0.3)
						local at = (a.from :: Vector3):Lerp(grip.Position, e)
						local yaw = Places.SWINGS[a.k].yaw
						root.CFrame = CFrame.new(at) * CFrame.Angles(0, yaw + math.pi, 0) * CFrame.Angles(q.theta * 0.8, 0, 0)
						root.AssemblyLinearVelocity = Vector3.zero
						root.AssemblyAngularVelocity = Vector3.zero
					end
				elseif a.kind == "fly" then
					local t = math.min(1, a.t / 0.7)
					local from, to = a.from :: Vector3, a.to :: Vector3
					local yaw = Places.SWINGS[a.k].yaw
					root.CFrame = CFrame.new(from:Lerp(to, t) + Vector3.new(0, 5 * 4 * t * (1 - t), 0)) * CFrame.Angles(0, yaw + math.pi, 0)
					root.AssemblyLinearVelocity = Vector3.zero
					if t >= 1 then
						quit(humanoid)
						SandKit.sfx("step")
						if a.k == #Places.SWINGS then
							SandKit.toast("The Serpent's Mouth. Step inside, if you dare 🐍")
							SandKit.sfx("sparkle")
						end
					end
				elseif a.kind == "slide" then
					a.speed = math.min(88, (a.speed :: number) + 70 * dt)
					local v = (a.v :: number) + (a.speed :: number) * dt * 0.7
					a.v = v
					local x, z = Valley.fromTemple(a.from and a.from.X or 0, v)
					root.CFrame = CFrame.new(x, slopeAt(math.min(v, STAIR.v0)) + 3.4, z) * CFrame.Angles(0, Valley.TEMPLE.yaw + math.pi, 0) * CFrame.Angles(0.9, 0, 0)
					root.AssemblyLinearVelocity = Vector3.zero
					if v > STAIR.v0 - 6 then
						quit(humanoid)
						SandKit.move(Places.BEACH_LAND, { colour = "#0d2a28", fade = 0.2, words = "That door's a trick! But what's this beach, down in the gorge?" })
					end
				end
				return
			end
			if SandKit.moving or driving(humanoid) or root.Anchored then
				return
			end
			-- Up the front stair: it was never the way in.
			local u, v = toSlope(eye)
			if math.abs(u) < Temple.STAIR_W / 2 and v > STAIR.v1 - 4 and v < STAIR.v0 - (STAIR.v0 - STAIR.v1) * 0.6 and math.abs(eye.Y - slopeAt(v)) < 9 then
				flatten()
				SandKit.sfx("rescue.rumble")
				SandKit.toast("The steps are folding flat!")
				humanoid.PlatformStand = true
				act = { kind = "slide", k = 0, t = 0, from = Vector3.new(u, 0, 0), v = v, speed = 6 } :: Act
				return
			end
			-- In the river: it carries them down to the beach.
			if humanoid:GetState() == Enum.HumanoidStateType.Swimming and Valley.sample(eye.X, eye.Z).river < 34 then
				wet += dt
				if wet > 0.9 then
					wet = 0
					SandKit.move(Places.BEACH_LAND, { colour = "#0d2a28", words = "The river washes you up on the beach 🌊" })
				end
			else
				wet = 0
			end
		end)

		-- ---- Where they are ---------------------------------------------------------------------------------
		pcall(function()
			PlaceSounds.place("serpent", function(): number
				return if room ~= nil and player:GetAttribute("ExploringTemple") == true then 1 else 0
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
			if player:GetAttribute("InLostValley") == true then
				if not outer then
					task.spawn(buildOuter)
				end
			elseif outer and not room then
				clearOuter()
			end
			local _, root = SandKit.body()
			if not root then
				return
			end
			local p = root.Position
			local at = Rooms.where(p.X, p.Y, p.Z)
			if at ~= where then
				where = at
				DayNight.setIndoor(if at then LIGHT[at] else nil)
				player:SetAttribute("ExploringTemple", if at then true else nil)
			end
			if at == nil and room and not SandKit.moving and not leaving then
				clear()
			elseif at and not room and not SandKit.moving and not leaving then
				-- (Put in a room some other way, such as a rejoin where they stood.)
				go(ahead())
			end
			if not greeted and outer and (p - Vector3.new(Places.QUILL.x, Places.QUILL.y, Places.QUILL.z)).Magnitude < 60 then
				greeted = true
				SandKit.toast("Pilar Sorrel: \"Over here! You found it too!\"")
			end
		end)
	end)
end

return ClientSerpent
