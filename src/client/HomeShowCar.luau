--!strict
-- Real cars on the homes' car display stands. shared/HomeFurniture draws the stand's turntable and
-- a hidden "ShowCarSpot" marker on top of it (the model library lives on the clients, so the car
-- itself is put here): one of the dearest cars for sale in a gloss paint, scaled to the stand and
-- centred on it by its real bounds. Used by client/HomeView (homes in the city) and client/HomePics
-- (the shop's picture of the stand).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Models = Shared:WaitForChild("Models")
local Builder = require(Models:WaitForChild("Builder")) :: any
local Paint = require(Models:WaitForChild("Paint")) :: any
local Game = Shared:WaitForChild("Game")

local HomeShowCar = {}

local LONG = 13 -- the car's length on the stand, studs (the turntable is ~11.6 across)
local COLOURS = { "#c62828", "#1565c0", "#fafafa", "#212121", "#ff8f00", "#2e7d32" }

local picks: { any }? = nil
local function dearest(): { any }
	if picks then
		return picks
	end
	local data = require(Game:WaitForChild("data")) :: any
	local list = {}
	for _, c in data.CARS do
		if not c.rescueOnly and not c.season and not c.secret and not c.pack then
			table.insert(list, c)
		end
	end
	table.sort(list, function(a, b)
		return (a.price or 0) > (b.price or 0)
	end)
	local top = {}
	for i = 1, math.min(6, #list) do
		top[i] = list[i]
	end
	picks = top
	return top
end

-- Puts a car on every ShowCarSpot in `root`'s children (the markers stay hidden).
function HomeShowCar.dress(root: Instance)
	for _, spot in root:GetChildren() do
		if spot.Name ~= "ShowCarSpot" or not spot:IsA("BasePart") or spot:GetAttribute("Dressed") then
			continue
		end
		spot:SetAttribute("Dressed", true)
		local list = dearest()
		if #list == 0 then
			return
		end
		local seed = math.abs(math.floor(spot.CFrame.Position.X * 7 + spot.CFrame.Position.Z * 3))
		local c = list[1 + seed % #list]
		local ok, car = pcall(Builder.build, c.id)
		if not ok or not car then
			continue
		end
		local colour = (c.colors and c.colors[1]) or COLOURS[1 + seed % #COLOURS]
		pcall(Paint.apply, car, { color = colour, finish = "gloss" })
		for _, d in car:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanTouch = false
				d.CanQuery = false
				d.CastShadow = false
			end
		end
		-- Scaled to the stand: its longest side LONG studs.
		local at = CFrame.new(spot.CFrame.Position - spot.CFrame.UpVector * (spot.Size.Y / 2)) * spot.CFrame.Rotation
		car:PivotTo(at)
		local _, size = car:GetBoundingBox()
		local long = math.max(size.X, size.Z)
		if long > 0 then
			car:ScaleTo(car:GetScale() * LONG / long)
		end
		-- Centred on the spot by the bounds of the parts you can see, wheels on the turntable.
		car:PivotTo(at)
		local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
		for _, d in car:GetDescendants() do
			if d:IsA("BasePart") and d.Transparency < 1 then
				local h = d.Size / 2
				for _, sx in { -1, 1 } do
					for _, sy in { -1, 1 } do
						for _, sz in { -1, 1 } do
							local p = at:PointToObjectSpace(d.CFrame:PointToWorldSpace(Vector3.new(sx * h.X, sy * h.Y, sz * h.Z)))
							lo, hi = lo:Min(p), hi:Max(p)
						end
					end
				end
			end
		end
		if lo.X <= hi.X then
			local mid = (lo + hi) / 2
			car:PivotTo(at * CFrame.new(-mid.X, -lo.Y, -mid.Z))
		end
		car.Name = "ShowCar"
		car.Parent = root
	end
end

return HomeShowCar
