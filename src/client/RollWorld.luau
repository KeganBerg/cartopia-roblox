--!strict
-- The places a Lucky Roll's new best takes you through (Kegan, 2026-12-28: "the background needs to
-- be a really cool environment not just static, I want it to be intense and exciting the more rare
-- the item roll is"). The garage door goes (Popups/RollShow) and the game's own camera is off
-- through a real 3D place, faster and faster while the odds climb, and comes out somewhere worth
-- seeing as the prize lands. Each place is a set in client/RollWorlds.
--
-- A set is built a slice a frame high over the map while the door is still being hit, lit by its
-- ambient light and what glows in it (Roblox brings real lamps on up to a second late round a camera
-- that has just got there). Everything is placed from the time alone, so any moment can be drawn
-- (tools/emulate/packopen.luau).

local RunService = game:GetService("RunService")

local Kit = require(script.Parent.RollWorlds.Kit)
local Lead = require(script.Parent.RollWorlds.Lead)
local Away = require(script.Parent.Away)
local DayNight = require(script.Parent.DayNight) :: any
local Detail = require(script.Parent.Detail)
local Motion = require(script.Parent.Motion) :: any
local TownCamera = require(script.Parent.TownCamera) :: any

local RollWorld = {}

-- For the previews: moments are drawn as they are in the game, sharing the small things out between
-- frames, and not each one complete.
RollWorld.sharing = false

local SETS: { [string]: () -> any } = {
	street = function()
		return require(script.Parent.RollWorlds.Street)
	end,
	coast = function()
		return require(script.Parent.RollWorlds.Coast)
	end,
	volcano = function()
		return require(script.Parent.RollWorlds.Volcano)
	end,
	canyon = function()
		return require(script.Parent.RollWorlds.Canyon)
	end,
	blizzard = function()
		return require(script.Parent.RollWorlds.Blizzard)
	end,
	sky = function()
		return require(script.Parent.RollWorlds.Sky)
	end,
	deep = function()
		return require(script.Parent.RollWorlds.Deep)
	end,
	shatter = function()
		return require(script.Parent.RollWorlds.Shatter)
	end,
	heaven = function()
		return require(script.Parent.RollWorlds.Heaven)
	end,
	nave = function()
		return require(script.Parent.RollWorlds.Nave)
	end,
	firebird = function()
		return require(script.Parent.RollWorlds.Firebird)
	end,
	planets = function()
		return require(script.Parent.RollWorlds.Planets)
	end,
	works = function()
		return require(script.Parent.RollWorlds.Works)
	end,
}
-- Which place each level of roll goes to.
local PLACE = { "street", "coast", "blizzard", "canyon", "volcano", "deep", "sky", "shatter" }

local ORIGIN = CFrame.new(0, 4300, 0) -- over the town and the Crate Depot, under the prize films
local BUDGET, BUDGET_LOW = 0.004, 0.003 -- seconds of each frame that go on building

-- The rarest cars have a place each, drawn for them.
local OWN: { [string]: string } = { clockwork = "works", cathedral = "nave", phoenix = "firebird", orrery = "planets", seraph = "heaven" }

function RollWorld.set(level: number, car: Lead.Car?): Kit.Set
	return SETS[car and OWN[car.id] or PLACE[level]]()
end

-- How long the car that was won hangs there, seen whole, before its card lands.
function RollWorld.hero(level: number, car: Lead.Car?): number
	return if car then Lead.HERO[level] else 0
end

export type World = {
	folder: Folder,
	ready: () -> boolean,
	-- t: seconds since the door went; tint: the colour the roll has climbed to.
	pose: (t: number, tint: Color3) -> (),
	close: () -> (),
	-- For the previews: how many parts the last moment moved, the camera as posed, its field of view.
	moved: () -> number,
	view: () -> (CFrame, number),
}

-- How far along the road `t` seconds after the door went, and how fast.
local function ride(set: Kit.Set, t: number): (number, number)
	local v0, v1, T = set.speed[1], set.speed[2], set.time
	local run = T * (v0 + (v1 - v0) / 2.5)
	if t <= 0 then
		return 0, 0
	elseif t < T then
		local u = t / T
		return T * (v0 * u + (v1 - v0) * u ^ 2.5 / 2.5), v0 + (v1 - v0) * u ^ 1.5
	end
	-- Arrived: it glides on, slower and slower, but never quite stands still.
	local a = t - T
	local slow = 0.3
	return run + v1 * slow * (1 - math.exp(-a / slow)) + 40 * (1 - math.exp(-a / 14)), v1 * math.exp(-a / slow) + 3
end

-- Builds the place for `level`. `hud` is the HUD's root, put away while the camera is gone (`keep`
-- stays: the card's own screen). preview: build it all now and leave the game's camera alone.
-- car: what was won, which leads the way (RollWorlds/Lead).
function RollWorld.open(level: number, hud: Instance?, keep: Instance?, preview: boolean?, car: Lead.Car?): World
	local set = RollWorld.set(level, car)
	local hero = RollWorld.hero(level, car)
	local low = Detail.low()
	local calm = Motion.calmFlash()
	local folder = Instance.new("Folder")
	folder.Name = "RollWorld"
	local open, built = true, false
	local from = os.clock()
	local budget = if low then BUDGET_LOW else BUDGET
	local function rest()
		if not preview and os.clock() - from > budget then
			task.wait()
			from = os.clock()
			if not open then
				error("closed", 0)
			end
		end
	end
	local v0, v1 = set.speed[1], set.speed[2]
	local run = set.time * (v0 + (v1 - v0) / 2.5)

	local path: Kit.Path, poseSet: (Kit.Moment) -> (), sway: ((number) -> number)?
	local leading: ((m: Kit.Moment, lens: number) -> ())? = nil
	local glowing: { BasePart } = {}
	local shell: { BasePart } = {}
	-- (Past where the air has faded out altogether, so no edge of it ever shows.)
	local far = set.look.fogEnd + 30
	local SHELL: { CFrame } = {}
	for x = -1, 1 do
		for y = -1, 1 do
			for z = -1, 1 do
				if x ~= 0 or y ~= 0 or z ~= 0 then
					local way = Vector3.new(x, y, z).Unit
					table.insert(SHELL, CFrame.lookAt(way * far, Vector3.zero, if x == 0 and z == 0 then Vector3.xAxis else Vector3.yAxis))
				end
			end
		end
	end
	local function build()
		local b, list = Kit.builder(folder, ORIGIN, low, rest)
		glowing = list
		-- All round, moving with the camera: the colour the air fades to, so there's no sky to see.
		for i, n in SHELL do
			local across = math.min(2040, far * 1.2)
			shell[i] = b.part("Block", Vector3.new(across, across, 4), n, "#" .. set.look.fog:ToHex(), "neon")
		end
		path, poseSet, sway = set.new(b, run)
		if car then
			leading = Lead.new(b, folder, ORIGIN, car, level, {
				path = path,
				ride = function(t: number)
					return ride(set, t)
				end,
				sway = sway,
				time = set.time,
				hero = hero,
				height = set.height,
			})
		end
	end
	if preview then
		build()
		built = true
		folder.Parent = workspace
	else
		folder.Parent = workspace
		task.spawn(function()
			local ok, err = pcall(build)
			if not open then
				folder:Destroy()
			elseif ok then
				built = true
			else
				warn("RollWorld: " .. tostring(err))
			end
		end)
	end

	-- ---- The camera ----
	local step = "RollWorld"
	local hidden: { [GuiObject]: boolean } = {}
	local kept: { fov: number, kind: Enum.CameraType, indoor: any, paused: boolean }? = nil
	local function take()
		if kept or preview then
			return
		end
		local cam = workspace.CurrentCamera
		kept = { fov = cam.FieldOfView, kind = cam.CameraType, indoor = DayNight.indoor, paused = TownCamera.isPaused() }
		Away.on = true
		TownCamera.setPaused(true, true)
		cam.CameraType = Enum.CameraType.Scriptable
		DayNight.setIndoor(set.look)
		RunService:BindToRenderStep(step, Enum.RenderPriority.Camera.Value + 2, function()
			-- (The HUD shows its own again as it updates, so it's put away every frame.)
			if hud then
				for _, c in hud:GetChildren() do
					if c:IsA("GuiObject") and c ~= keep and c.Name ~= "Toasts" and c.Visible then
						c.Visible = false
						hidden[c] = true
					end
				end
			end
		end)
	end

	local parts, cfs = table.create(400), table.create(400)
	-- (What's already where it should be is left alone: most of a place is, most of the time.)
	local put: { [any]: CFrame } = {}
	local function move(p: BasePart, cf: CFrame)
		if put[p] == cf then
			return
		end
		put[p] = cf
		table.insert(parts, p)
		table.insert(cfs, ORIGIN * cf)
	end
	local function carry(g: Kit.Group, cf: CFrame)
		if put[g] == cf then
			return
		end
		put[g] = cf
		local at = ORIGIN * cf
		for i, p in g.parts do
			table.insert(parts, p)
			table.insert(cfs, at * g.rel[i])
		end
	end
	local eye, lens = CFrame.identity, 70
	local frame = 0
	local function due(i: number): boolean
		return (i + frame) % 2 == 0 or (preview == true and not RollWorld.sharing)
	end
	local shown: Color3? = nil
	local posed = false

	local function pose(t: number, tint: Color3)
		if not open then
			return
		end
		take()
		if not built then
			-- (Behind the door, still being built: it looks up and away, so nothing's drawn twice.)
			if not preview then
				workspace.CurrentCamera.CFrame = ORIGIN * CFrame.Angles(math.rad(80), 0, 0)
			end
			return
		end
		-- (Built and waiting behind the door: once in place it holds still until just before that goes.)
		if t < -0.2 and posed and not preview then
			return
		end
		posed = true
		local T = set.time
		local d, speed = ride(set, t)
		local u = math.clamp(t / T, 0, 1)
		local since = t - T
		local after = 1 - math.exp(-math.max(0, since) / 0.35)
		-- Down the road, looking on ahead into the bend, dodging what's in the way.
		local side = if sway then sway(d) else 0
		local here = path.at(d) * CFrame.new(side, set.height, 0)
		local ahead = path.at(d + 26 + speed * 0.12) * CFrame.new((if sway then sway(d + 30) else 0) * 0.7, set.height * 0.8, 0)
		local at = CFrame.lookAt(here.Position, ahead.Position, here.UpVector)
		-- The road shakes it harder the faster it goes; it floats once it's there.
		local rough = set.shake * (0.15 + 0.85 * u ^ 1.6) * (1 - after) * math.clamp(t * 4, 0, 1) + set.shake * 2.2 * math.exp(-math.max(0, since) * 4.5) * after
		local n1 = math.sin(t * 41) * 0.6 + math.sin(t * 67 + 1.3) * 0.4
		local n2 = math.sin(t * 53 + 0.7) * 0.6 + math.sin(t * 31 + 2.1) * 0.4
		local float = after * math.min(1, since / 2)
		at *= CFrame.new(n1 * rough * 0.35 + math.sin(t * 0.5) * 2.4 * float, n2 * rough * 0.3 + math.sin(t * 0.37 + 1) * 1.6 * float, 0)
		at *= CFrame.Angles(n2 * rough * 0.012, n1 * rough * 0.01 + math.sin(t * 0.31) * 0.035 * float, n1 * rough * 0.012 + math.sin(t * 0.23) * 0.02 * float)
		eye = at
		-- (Wider as it speeds up, and snapped back as it arrives. A tall phone sees more up and down.)
		local cam = workspace.CurrentCamera
		local view = if cam then cam.ViewportSize else Vector2.new(1280, 720)
		local tall = math.clamp(view.Y / math.max(1, view.X) - 0.6, 0, 1) * 14
		local push = u ^ 1.5 + 0.12 * math.exp(-math.max(0, t) * 5) * math.clamp(t * 20, 0, 1)
		lens = Kit.lerp(set.fov[1], set.fov[2], push) * (1 - after) + set.fov[1] * after + tall
		if leading and since > 0 then
			-- (Leaning in on the car as it hangs there.)
			lens -= 9 * math.sin(math.clamp(since / (hero + 0.3), 0, 1) * math.pi)
		end

		frame += 1
		table.clear(parts)
		table.clear(cfs)
		-- (In steps, so it isn't on the move every frame; it's built further out than a step takes it.)
		local mid = Vector3.new(math.round(at.X / 24), math.round(at.Y / 24), math.round(at.Z / 24)) * 24
		for i, p in shell do
			move(p, SHELL[i] + mid)
		end
		if shown ~= tint then
			shown = tint
			for _, p in glowing do
				p.Color = tint
			end
		end
		local moment: Kit.Moment = { t = t, d = d, speed = speed, u = u, since = since, cam = at, tint = tint, calm = calm, low = low, due = due, move = move, carry = carry }
		poseSet(moment)
		if leading then
			leading(moment, lens)
		end
		if preview then
			for i, p in parts do
				p.CFrame = cfs[i]
			end
			return
		end
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		cam.CFrame = ORIGIN * at
		cam.Focus = ORIGIN * at * CFrame.new(0, 0, -40)
		cam.FieldOfView = lens
	end

	return {
		folder = folder,
		ready = function()
			return built
		end,
		pose = pose,
		moved = function()
			return #parts
		end,
		view = function()
			return ORIGIN * eye, lens
		end,
		close = function()
			if not open then
				return
			end
			open = false
			local k = kept
			if k then
				Away.on = false
				RunService:UnbindFromRenderStep(step)
				for g in hidden do
					g.Visible = true
				end
				local cam = workspace.CurrentCamera
				cam.FieldOfView = k.fov
				cam.CameraType = k.kind
				DayNight.setIndoor(k.indoor)
				if not k.paused then
					TownCamera.setPaused(false)
				end
			end
			if built or preview then
				folder:Destroy()
			end
		end,
	}
end

return RollWorld
