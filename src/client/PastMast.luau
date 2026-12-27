--!strict
-- Up Station VLRA's mast in 1955 (shared/PastClues.MAST and Clues.zip, shared/PastCase.wind): the wind
-- that gets up every few seconds, a warning over the screen before it blows, streaks of it going by,
-- and a hand that slips if it's still climbing when it does (down to the deck below, never further).
-- And the quick way down once the aerial's mended: along the cable to the lawn. client/PastCase
-- builds this with the rest of the mystery and steps it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Case = require(Shared:WaitForChild("PastCase")) :: any
local Clues = require(Shared:WaitForChild("PastClues")) :: any
local Past = require(Shared:WaitForChild("Past")) :: any
local Places = require(Shared:WaitForChild("PastPlaces")) :: any
local SandKit = require(script.Parent:WaitForChild("SandKit")) :: any
local Ui = require(script.Parent:WaitForChild("Ui")) :: any
local Zipline = require(script.Parent:WaitForChild("Zipline")) :: any

local Mast = {}

local player = Players.LocalPlayer
local STREAKS = 14
local SLIP = 1.1 -- seconds a hand can't catch hold again for

local streaks: { { part: Part, at: Vector3, speed: number } } = {}
local label: TextLabel? = nil
local shown = "calm"
local grip = 0
local slipping = 0 -- seconds of a slip still to go
local slipDir = Vector3.zero

-- A point of the station's frame in the world.
local function world(p: { number }): Vector3
	local a, b, y = Places.point(Places.RADIO, p)
	local x, z = Past.toWorld(a, b)
	return Vector3.new(x, Past.Y + y, z)
end
local MIDDLE = world({ 0, Clues.MAST.y, Clues.MAST.v })
local ALONG = (world({ 1, 0, 0 }) - world({ 0, 0, 0 })).Unit -- the way the wind blows
local OUT = (world({ 0, 0, 1 }) - world({ 0, 0, 0 })).Unit -- away from the station

function Mast.build(folder: Instance)
	for i = 1, STREAKS do
		local p = Instance.new("Part")
		p.Name = "WindStreak"
		p.Size = Vector3.new(7 + i % 4 * 2, 0.07, 0.07)
		p.Color = Color3.new(1, 1, 1)
		p.Material = Enum.Material.SmoothPlastic
		p.Transparency = 1
		p.Anchored = true
		p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
		p.CastShadow = false
		p.Parent = folder
		streaks[i] = { part = p, at = Vector3.new(math.random() * 60 - 30, math.random() * 26 - 11, math.random() * 26 - 13), speed = 55 + math.random() * 30 }
	end
	local Z = Clues.zip()
	local a, b, land = world(Z.from), world(Z.to), world(Clues.SPOTS.land)
	local top = Clues.MAST.y + Clues.MAST.decks[#Clues.MAST.decks]
	local start = world({ -4, top + 3, Clues.MAST.v - 3 })
	local anchor = SandKit.anchor(folder, "SlideTop", start.X, start.Y, start.Z)
	local dir = Vector3.new(b.X - a.X, 0, b.Z - a.Z).Unit
	SandKit.prompt(anchor, "Slide down", "Cable", 7).Triggered:Connect(function()
		Zipline.ride({ a = { x = a.X, y = a.Y, z = a.Z }, b = { x = b.X, y = b.Y, z = b.Z }, dir = { dir.X, dir.Z }, land = { x = land.X, y = land.Y, z = land.Z }, sag = 0 })
	end)
end

function Mast.clear()
	table.clear(streaks)
	if label then
		label:Destroy()
		label = nil
	end
	shown = "calm"
	grip, slipping = 0, 0
	local _, _, humanoid = SandKit.body()
	if humanoid then
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, true)
	end
end

local function say(what: string)
	if what == shown then
		return
	end
	shown = what
	if label then
		label:Destroy()
		label = nil
	end
	local root = SandKit.hud()
	if what == "calm" or not root then
		return
	end
	label = Ui.text({
		Name = "WindWarning",
		Text = if what == "warn" then "Wind's coming!" else "HOLD STILL!",
		TextSize = if what == "warn" then 34 else 46,
		TextColor3 = Color3.fromHex(if what == "warn" then "#ffe07a" else "#ff7a5a"),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.34),
		Size = UDim2.fromOffset(420, 60),
		Parent = root,
	})
end

-- How high up the mast (x, y, z) is, nil if it's not on it.
function Mast.height(at: Vector3): number?
	local d = at - MIDDLE
	if math.abs(d.X) > 14 or math.abs(d.Z) > 16 or d.Y < 0 or d.Y > Clues.MAST.h + 12 then
		return nil
	end
	return d.Y
end

function Mast.step(dt: number, t: number)
	local _, root, humanoid = SandKit.body()
	local cam = workspace.CurrentCamera
	if not root or not humanoid or not cam then
		return
	end
	if slipping > 0 then
		slipping -= dt
		-- (Out from the ladder and down onto the deck under it, whatever they're pressing.)
		local v = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(slipDir.X * 2.6, math.min(v.Y, -8), slipDir.Z * 2.6)
		if slipping <= 0 or humanoid.FloorMaterial ~= Enum.Material.Air then
			slipping = 0
			humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, true)
		end
	end
	local h = Mast.height(root.Position)
	local up = h ~= nil and h > Case.LEE and not Zipline.riding()
	local wind = if up then Case.wind(t) else "calm"
	local done = Case.decode(player:GetAttribute("PastCase") :: string?).mast
	-- (On a deck there's nothing to hold on for: the words are for the ladder.)
	local climbing = humanoid:GetState() == Enum.HumanoidStateType.Climbing
	say(if climbing and slipping <= 0 then wind else "calm")
	if wind == "gust" and climbing and slipping <= 0 and math.abs(root.AssemblyLinearVelocity.Y) > 1.5 then
		grip += dt
		if grip > Case.GRIP then
			grip = 0
			slipping = SLIP
			local side = (root.Position - MIDDLE):Dot(OUT)
			slipDir = OUT * (if side < 0 then -1 else 1)
			humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
			humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
			SandKit.sfx("error")
			SandKit.toast(if done then "Lost your grip!" else "Lost your grip! Stop climbing when the wind blows")
		end
	elseif wind ~= "gust" then
		grip = 0
	end
	for _, s in streaks do
		local want = if wind == "gust" then 0.45 else 1
		local p = s.part
		p.Transparency += math.clamp(want - p.Transparency, -dt * 3, dt * 2)
		if p.Transparency < 1 then
			local x = s.at.X + s.speed * dt
			s.at = Vector3.new(if x > 32 then x - 64 else x, s.at.Y, s.at.Z)
			p.CFrame = CFrame.fromMatrix(cam.CFrame.Position + ALONG * s.at.X + Vector3.new(0, s.at.Y, 0) + OUT * s.at.Z, ALONG, Vector3.yAxis)
		end
	end
end

return Mast
