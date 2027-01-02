--!strict
-- The crew photo over the door of a headquarters (shared/CrewRow.PHOTO; server/CrewRow takes it): the
-- crewmates who stood on the emblem, as their own avatars, each doing what they were doing when the
-- camera went, in front of their show cars. Also the countdown on the screen of everyone in the room.
--
-- A photo, as the server sends it: { at, who = { { id, name, a?, t? } }, cars = { car look } }, a the
-- animation they were playing and t how far into it (none: one of POSES).

local Players = game:GetService("Players")

local Ui = require(script.Parent.Ui) :: any
local Motion = require(script.Parent.Motion) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any

local CrewPhoto = {}

-- Roblox's own R15 emotes, held still: the wave, the cheer, pointing, a dance, laughing.
CrewPhoto.POSES = {
	{ "507770239", 0.6 },
	{ "507770677", 0.5 },
	{ "507770453", 0.55 },
	{ "507771019", 0.9 },
	{ "507770818", 0.4 },
}

-- Someone's avatar (tools put a stand-in here).
CrewPhoto.avatar = function(userId: number): Model?
	-- (Either name: the older one is going.)
	for _, name in { "CreateHumanoidModelFromUserIdAsync", "CreateHumanoidModelFromUserId" } do
		local ok, rig = pcall(function()
			return (Players :: any)[name](Players, math.max(userId, 1))
		end)
		if ok and rig then
			return rig
		end
	end
	return nil
end

-- Where each of n people stands: up to four in front, the rest on a step behind them, in the gaps.
function CrewPhoto.places(n: number): { { x: number, y: number, z: number } }
	local front = if n <= 4 then n else math.ceil(n / 2)
	local out = {}
	for i = 1, n do
		local back = i > front
		local count = if back then n - front else front
		local k = if back then i - front else i
		out[i] = { x = (k - (count + 1) / 2) * 4.4, y = if back then 1.8 else 0, z = if back then 3.4 else 0 }
	end
	return out
end

local function block(into: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Parent = into
	return p
end

-- Draws a photo so it fills `parent`. car(look) makes one show car (client/CrewRow.model). Yields while the avatars
-- come; still() says whether it's still wanted.
function CrewPhoto.draw(parent: Instance, photo: any, look: any, car: (any, () -> boolean) -> Model?, still: () -> boolean)
	local color = Color3.fromHex(look.color)
	local view = Instance.new("ViewportFrame")
	view.Name = "Photo"
	view.Size = UDim2.fromScale(1, 1)
	view.BackgroundColor3 = Color3.fromHex("#2b1f22")
	view.BorderSizePixel = 0
	view.Ambient = Color3.fromRGB(165, 160, 168)
	view.LightColor = Color3.fromRGB(255, 240, 222)
	view.LightDirection = Vector3.new(0.5, -1, 0.9)
	local world = Instance.new("WorldModel")
	world.Parent = view
	-- The garage behind them: brick, the dark band and the crew's two lights, as its walls have.
	block(world, "Floor", Vector3.new(90, 0.4, 60), CFrame.new(0, -0.2, 10), Color3.fromHex("#8e8a88"))
	block(world, "Wall", Vector3.new(90, 40, 0.5), CFrame.new(0, 20, 22), Color3.fromHex("#6f3a2c"))
	for i = 0, 11 do
		block(world, "Course", Vector3.new(90, 0.12, 0.1), CFrame.new(0, 4.6 + i * 1.3, 21.7), Color3.fromHex("#5b2e23"))
	end
	block(world, "Band", Vector3.new(90, 4, 0.3), CFrame.new(0, 2, 21.6), Color3.fromHex("#1c1e25"))
	block(world, "Light", Vector3.new(90, 0.4, 0.3), CFrame.new(0, 4.2, 21.5), color, Enum.Material.Neon)
	block(world, "Light", Vector3.new(90, 0.4, 0.3), CFrame.new(0, 15.6, 21.5), color:Lerp(Color3.new(1, 1, 1), 0.35), Enum.Material.Neon)
	local who = photo.who or {}
	local places = CrewPhoto.places(#who)
	local front = if #who <= 4 then #who else math.ceil(#who / 2)
	if #who > front then
		block(world, "Step", Vector3.new((#who - front) * 4.4 + 2, 1.8, 3.2), CFrame.new(0, 0.9, 3.5), Color3.fromHex("#1c1e25"))
		block(world, "StepEdge", Vector3.new((#who - front) * 4.4 + 2, 0.25, 0.1), CFrame.new(0, 1.6, 1.85), color, Enum.Material.Neon)
	end
	-- Closer for two than for eight.
	local wide = math.max(math.max(front, #who - front) * 4.4 + 3, 15)
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	local mid = Vector3.new(0, if #who > front then 4.6 else 3.9, 0)
	local away = wide / 2 / math.tan(math.rad(15)) / (if wide > 17 then 1.75 else 1.5)
	cam.CFrame = CFrame.lookAt(mid + Vector3.new(0, 1.4, -away), mid + Vector3.new(0, 0.2, 0))
	cam.Parent = view
	view.CurrentCamera = cam
	view.Parent = parent
	local name = Ui.text({ Name = "Crew", Text = string.upper(look.name or ""), TextSize = 46, Stroke = 4, Position = UDim2.fromScale(0, 0.03), Size = UDim2.new(1, 0, 0, 62), ZIndex = 3, Parent = parent })
	name.TextColor3 = Color3.new(1, 1, 1)
	-- The cars, one each side, noses turned in.
	for i, c in photo.cars or {} do
		if i > 2 then
			break
		end
		task.spawn(function()
			local ok, model = pcall(car, c, still)
			if not ok or not model then
				return
			end
			if not still() or not view.Parent then
				model:Destroy()
				return
			end
			local side = if #photo.cars == 1 then 0 elseif i == 1 then 1 else -1
			local _, size = model:GetBoundingBox()
			model:PivotTo(CFrame.new(side * (wide * 0.3 + 5), 0, 13) * CFrame.Angles(0, math.pi + side * 0.75 + (if side == 0 then 0.9 else 0), 0) * CFrame.new(0, size.Y / 2, 0) * CFrame.new(model:GetBoundingBox().Position):Inverse())
			model.Parent = world
		end)
	end
	for i, p in who do
		task.spawn(function()
			local rig = CrewPhoto.avatar(p.id)
			if not rig then
				return
			end
			if not still() or not view.Parent then
				rig:Destroy()
				return
			end
			local hum = rig:FindFirstChildOfClass("Humanoid")
			local root = rig:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hum then
				hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
				hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
			end
			local at = places[i]
			local lift = if hum and root then hum.HipHeight + root.Size.Y / 2 else 3
			if root then
				root.Anchored = true
			end
			-- (Turned a little to the middle, as people stand for a picture.)
			rig:PivotTo(CFrame.new(at.x, at.y + lift, at.z) * CFrame.Angles(0, at.x * 0.03, 0))
			rig.Parent = world
			if not hum then
				return
			end
			local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator")
			animator.Parent = hum
			local spare = CrewPhoto.POSES[1 + (i + math.floor(photo.at or 0)) % #CrewPhoto.POSES]
			local function pose(id: string, t: number): boolean
				local a = Instance.new("Animation")
				a.AnimationId = `rbxassetid://{id}`
				local ok, track = pcall(function()
					return (animator :: Animator):LoadAnimation(a)
				end)
				if not ok or not track then
					return false
				end
				local waited = 0
				while track.Length == 0 and waited < 6 do
					waited += task.wait(0.1)
				end
				if track.Length == 0 or not still() then
					return false
				end
				track.Looped = true
				track:Play(0)
				track:AdjustSpeed(0)
				track.TimePosition = math.min(t, track.Length * 0.95)
				return true
			end
			if not (type(p.a) == "string" and pose(p.a, tonumber(p.t) or 0)) then
				pose(spare[1], spare[2])
			end
		end)
	end
end

-- A photo on the glass of its frame. (Kept in PlayerGui and shown on the part, as client/SignPhoto's:
-- a ViewportFrame draws nothing on a SurfaceGui that's in the world itself.) Returns what takes it down.
function CrewPhoto.hang(part: BasePart, photo: any, look: any, car: (any, () -> boolean) -> Model?): () -> ()
	local gui = Instance.new("SurfaceGui")
	gui.Name = "CrewPhoto"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 32
	gui.MaxDistance = 170
	gui.ZOffset = 1
	gui.LightInfluence = 0.2
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ResetOnSpawn = false
	gui.Active = false
	gui.Adornee = part
	local on = true
	task.spawn(function()
		gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
		local ok, err = pcall(CrewPhoto.draw, gui, photo, look, car, function()
			return on
		end)
		if not ok then
			warn(`[Cartopia] crew photo: {err}`)
		end
	end)
	return function()
		on = false
		gui:Destroy()
	end
end

-- ---- The countdown ------------------------------------------------------------------------------

-- 5, 4, 3, 2, 1 over the middle of the screen, what to do under it, then the camera's flash. at: the
-- server's time it goes; placed() says whether this player is standing in the picture (nil: they're not
-- in the room).
local counting = 0
function CrewPhoto.count(at: number, placed: () -> boolean?)
	counting += 1
	local mine = counting
	local hud = Players.LocalPlayer:WaitForChild("PlayerGui"):FindFirstChild("Cartopia")
	local root = hud and hud:FindFirstChild("Root")
	if not root then
		return
	end
	local holder = Ui.new("Frame", { Name = "CrewPhotoCount", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(620, 190), ZIndex = 60, Parent = root })
	local number = Ui.text({ Name = "Number", Text = "", TextSize = 120, Stroke = 6, Position = UDim2.fromOffset(0, 0), Size = UDim2.new(1, 0, 0, 130), ZIndex = 60, Parent = holder })
	local line = Ui.text({ Name = "Line", Text = "", TextSize = 32, Stroke = 4, Position = UDim2.fromOffset(0, 136), Size = UDim2.new(1, 0, 0, 44), ZIndex = 60, Parent = holder })
	local last = nil
	while mine == counting and holder.Parent do
		local left = at - workspace:GetServerTimeNow()
		if left <= 0 then
			break
		end
		local here = placed()
		holder.Visible = here ~= nil
		local n = math.ceil(left)
		if n ~= last then
			last = n
			Ui.setText(number, tostring(math.min(n, 5)))
			if here ~= nil then
				pcall(Motion.pop, number)
				Sfx.play("click", { volume = 0.5 })
			end
		end
		Ui.setText(line, if here then "STRIKE A POSE!" else "STAND ON THE EMBLEM!")
		task.wait(0.1)
	end
	local seen = holder.Visible and mine == counting
	holder:Destroy()
	if not seen then
		return
	end
	-- (The shutter: open, and shut.)
	Sfx.play("wheel-tick", { volume = 0.55 })
	task.delay(0.09, Sfx.play, "click", { volume = 0.45, speed = 0.8 })
	-- (A soft one; none with Reduce flashing.)
	if not Motion.calmFlash() and not Motion.reduced() then
		local flash = Ui.new("Frame", { Name = "CrewPhotoFlash", BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.35, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ZIndex = 59, Parent = root })
		local t = Motion.tween(flash, 0.7, { BackgroundTransparency = 1 })
		t.Completed:Once(function()
			flash:Destroy()
		end)
		task.delay(1.5, function()
			flash:Destroy()
		end)
	end
end

return CrewPhoto
