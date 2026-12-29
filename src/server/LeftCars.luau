--!strict
-- The cars players have got out of, left standing where they were for everyone else to see (server/GetIn).
--
-- The car a player drives is welded round their avatar (server/Drive). Getting out, it used to be thrown
-- away here: their own screen keeps a copy (client/GetIn), but on a friend's it vanished as they stepped
-- out, and came out of thin air as they got back in. Now the very same car is taken off them and stands in
-- workspace.LeftCars, one a player, till they're in another (or have sold it, or gone). Its owner's screen
-- puts it away at once for its own copy (client/OtherBoarding).

local Players = game:GetService("Players")

local LeftCars = {}

LeftCars.FOLDER = "LeftCars"
-- Got back into, it stands a moment longer, till the new one's drawn on the others' screens.
local STAY = 1.2

local left: { [Player]: Model } = {}

local function folder(): Folder
	local f = workspace:FindFirstChild(LeftCars.FOLDER)
	if not f then
		f = Instance.new("Folder")
		f.Name = LeftCars.FOLDER
		f.Parent = workspace
	end
	return f :: Folder
end

-- One box to walk round, not solid here: the others' screens make it so (its owner has their own).
local function addBox(m: Model)
	local cf, size = m:GetBoundingBox()
	local hit = Instance.new("Part")
	hit.Name = "Hit"
	hit.Anchored = true
	hit.Transparency = 1
	hit.CanCollide, hit.CanQuery, hit.CanTouch = false, false, false
	hit.CastShadow = false
	hit.Size = Vector3.new(size.X * 0.88, math.max(1, size.Y - 0.6), size.Z * 0.96)
	hit.CFrame = cf * CFrame.new(0, 0.3, 0)
	hit.Parent = m
end

-- Where it stands: as its driver's own screen has it (along a hill), if that's the same place.
function LeftCars.lie(at: CFrame, drawn: any): CFrame
	if typeof(drawn) ~= "CFrame" then
		return at
	end
	local cf = (drawn :: CFrame):Orthonormalize()
	local p = cf.Position
	if p ~= p or cf.UpVector ~= cf.UpVector or (p - at.Position).Magnitude > 3 or cf.UpVector.Y < 0.75 or cf.LookVector:Dot(at.LookVector) < 0.75 then
		return at
	end
	return cf
end

-- Takes a player's car off their avatar and leaves it at `at` (nose along +Z). `was`: where it is now, by the
-- avatar it's welded to (its own pivot stays where it was made).
function LeftCars.keep(player: Player, car: Model, was: CFrame, at: CFrame)
	LeftCars.drop(player)
	for _, d in car:GetDescendants() do
		if d:IsA("WeldConstraint") or d:IsA("JointInstance") or d:IsA("Sound") or d:IsA("Light") or d:IsA("LuaSourceContainer")
			or d:IsA("LayerCollector") or d:IsA("Highlight") or d.Name == "Driver" then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.Massless = false
		end
	end
	car.PrimaryPart = nil
	car.WorldPivot = was
	car:PivotTo(at)
	addBox(car)
	car:SetAttribute("Owner", player.UserId)
	-- (Run into, it's shoved like any parked car: client/Crashes.)
	car:SetAttribute("Parked", true)
	car.Name = "LeftCar"
	car.Parent = folder()
	left[player] = car
end

-- It goes: at once, or (`cf`: where they're getting into it) once the one they're driving is drawn there.
function LeftCars.drop(player: Player, cf: CFrame?)
	local car = left[player]
	if not car then
		return
	end
	left[player] = nil
	if cf and (car:GetPivot().Position - cf.Position).Magnitude < 2 then
		task.delay(STAY, function()
			car:Destroy()
		end)
	else
		car:Destroy()
	end
end

Players.PlayerRemoving:Connect(function(player)
	LeftCars.drop(player)
end)

return LeftCars
