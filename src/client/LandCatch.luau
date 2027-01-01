--!strict
-- Never lets the player drop through the world's ground. Out past the ring road the ground is
-- Terrain (server/Landscape), written a slice at a time after the server starts and streamed to
-- each player as they near it, so a player who gets there first (or drives fast into land that
-- hasn't streamed in yet) could fall through. Inside it, the plots' ground is parts.
--
-- Every frame out in the land: if there's no ground under this player's character where
-- shared/Landscape says the ground is (the land there hasn't been written or streamed in yet), an
-- invisible floor of its own holds it up at the ground's height until the land comes in, so the
-- car never drops in the first place.
--
-- Twice a second: if the character is under the ground shared/Landscape says is there anyway
-- (or, inside the ring road, well under the world's base), it's stood back on top, with a small
-- invisible floor of its own under it for a few seconds while the land comes in. Driving fast out
-- in the countryside, it also asks Roblox to stream in the land ahead.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Land = require(Shared:WaitForChild("Landscape")) :: any
local Metro = require(Shared:WaitForChild("Metro")) :: any
local Sewer = require(Shared:WaitForChild("Sewer")) :: any
local MetroEdge = require(Shared:WaitForChild("MetroEdge")) :: any
local Desert = require(Shared:WaitForChild("Desert")) :: any
local Snowcrest = require(Shared:WaitForChild("Snowcrest")) :: any
local LostValley = require(Shared:WaitForChild("LostValley")) :: any
local Blackgull = require(Shared:WaitForChild("Blackgull")) :: any
local Mine = require(Shared:WaitForChild("Mine")) :: any
local IceCave = require(Shared:WaitForChild("IceCave")) :: any
local Cove = require(Shared:WaitForChild("Cove")) :: any
local Temple = require(Shared:WaitForChild("IslandTemple")) :: any
local Sandglass = require(Shared:WaitForChild("Sandglass")) :: any
local SandglassCity = require(Shared:WaitForChild("SandglassCity")) :: any
local ValeCaves = require(Shared:WaitForChild("ValeCaves")) :: any
local CliffLab = require(Shared:WaitForChild("CliffLab")) :: any
local ForgeRooms = require(Shared:WaitForChild("ForgeRooms")) :: any
local SerpentRooms = require(Shared:WaitForChild("SerpentRooms")) :: any
local Catacombs = require(Shared:WaitForChild("Catacombs")) :: any
local Depths = require(Shared:WaitForChild("Depths")) :: any
local Museum = require(Shared:WaitForChild("Museum")) :: any
local Fathom = require(Shared:WaitForChild("Fathom")) :: any
local Bunker = require(Shared:WaitForChild("Bunker")) :: any
local Island = require(Shared:WaitForChild("Island")) :: any
local IslandTown = require(Shared:WaitForChild("IslandTown")) :: any
local TrackKit = require(Shared:WaitForChild("TrackKit")) :: any

local LandCatch = {}

local FLOOR_LIFE = 6 -- seconds a catching floor stays
local HOLD_SIZE = 80 -- the holding floor's width
local PARKED = CFrame.new(0, -5000, 0)

function LandCatch.start()
	local player = Players.LocalPlayer
	local floors: { { part: BasePart, gone: number } } = {}
	local wait, ahead = 0, 0
	-- The floor that holds the character up over land that isn't in yet (parked far below when
	-- not needed).
	local hold = Instance.new("Part")
	hold.Name = "LandHold"
	hold.Anchored = true
	hold.Transparency = 1
	hold.CanCollide = false
	hold.CanTouch = false
	hold.CanQuery = false
	hold.CastShadow = false
	hold.Size = Vector3.new(HOLD_SIZE, 1, HOLD_SIZE)
	hold.CFrame = PARKED
	hold.Parent = workspace
	local holding = false
	local function park()
		if holding then
			holding = false
			hold.CanCollide = false
			hold.CFrame = PARKED
		end
	end
	local rays = RaycastParams.new()
	rays.FilterType = Enum.RaycastFilterType.Exclude
	rays.IgnoreWater = false
	-- Mango Key's ground at (x, z) (shared/Island; its Terrain is written by server/Island), or
	-- Port Sol's pier's deck on it; nil off the island's box.
	local function islandGround(x: number, z: number): number?
		if not Island.inBox(x, z) then
			return nil
		end
		if IslandTown.onPier(x, z) then
			return IslandTown.FLOOR
		end
		return Island.sample(x, z).h
	end
	-- Holds the character up at (x, ground g, z) if nothing solid is under it down to under g.
	local function holdUp(character: Model, x: number, feet: number, z: number)
		local ig = islandGround(x, z)
		local m = math.max(math.abs(x), math.abs(z))
		-- (Out in Velora's suburbs, past the world's edge, their ground: shared/MetroEdge.)
		local suburbs = m > Land.REACH and MetroEdge.reachable(x, z)
		-- (Or in the Sundown Badlands past the +x/+z corner: shared/Desert.)
		local desert = m > Land.REACH and not suburbs and Desert.reachable(x, z)
		-- (Or in Snowcrest Peaks past the +x/-z corner: shared/Snowcrest.)
		local snow = m > Land.REACH and not suburbs and not desert and Snowcrest.reachable(x, z)
		-- (Nor in the Hollow Peak Tunnel, under the mountain: its floor is under the land's top.)
		-- (Or in the Lost Valley past the -x/+z corner, or its tunnel: shared/LostValley.)
		local lost: number? = nil
		if LostValley.OPEN and not ig and LostValley.near(x, z) then
			local floor, roof = LostValley.bore(x, z)
			if floor and roof and feet < roof then
				lost = floor
			elseif m <= Land.REACH or LostValley.reachable(x, z) then
				lost = LostValley.sample(x, z).h
			end
		end
		-- (Or on Blackgull behind the -z cliffs, or its road or tunnel: shared/Blackgull.)
		if Blackgull.OPEN and not ig and not lost and Blackgull.near(x, z) then
			local floor, roof = Blackgull.bore(x, z)
			if floor and roof and feet < roof then
				lost = floor
			elseif Blackgull.reachable(x, z) then
				lost = Blackgull.sample(x, z).h
			end
		end
		if ig then
			-- (Out at sea there's nothing to hold up: the sea's rescue below has it.)
			if ig < Island.WATER then
				park()
				return
			end
		elseif not lost and not suburbs and not desert and not snow and (m < Land.INNER or m > Land.REACH or Land.underBridge(x, z) or Metro.inside(x, z) or Land.inTunnel(x, feet, z, 2)) then
			park()
			return
		end
		local g = if ig then ig elseif lost then lost elseif suburbs then MetroEdge.sample(x, z).h elseif desert then Desert.sample(x, z).h elseif snow then Snowcrest.sample(x, z).h else Land.sample(x, z).h
		if feet > g + 25 or feet < g - 1.5 then
			-- High in the air (it'll come down onto the floor if it's still needed), or already
			-- under the ground (the catch below stands it back up).
			park()
			return
		end
		rays.FilterDescendantsInstances = { character, hold }
		local from = Vector3.new(x, math.max(feet, g) + 3, z)
		local hit = workspace:Raycast(from, Vector3.new(0, (g - 8) - from.Y, 0), rays)
		-- The land itself (drawn a little off its shape on sharp ridges), or anything else near
		-- the ground's height; not the world's base deep under the land by the ring road.
		if hit and (hit.Instance == workspace.Terrain or hit.Position.Y >= g - 3) then
			park()
			return
		end
		holding = true
		hold.CFrame = CFrame.new(x, g - 0.5, z)
		hold.CanCollide = true
	end
	RunService.Heartbeat:Connect(function(dt)
		wait -= dt
		ahead -= dt
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if character and root and humanoid and not root.Anchored then
			local at = root.Position
			holdUp(character, at.X, at.Y - root.Size.Y / 2 - humanoid.HipHeight, at.Z)
		else
			park()
		end
		if wait > 0 then
			return
		end
		wait = 0.5
		local now = os.clock()
		for i = #floors, 1, -1 do
			if now > floors[i].gone then
				floors[i].part:Destroy()
				table.remove(floors, i)
			end
		end
		if not (character and root and humanoid) or root.Anchored then
			return
		end
		local p = root.Position
		-- (Frostfall Cavern lies inside the mountain, under its ground: not a fall.)
		if IceCave.inside(p.X, p.Y, p.Z) then
			return
		end
		-- (Nor the shipwreck cove's grotto, deep under its ridge: client/Cove catches its falls.)
		if Cove.inGrotto(p.X, p.Y, p.Z) then
			return
		end
		-- (Nor Sandglass City under the Dune Sea and the mine's deep level: client/SandglassCity and
		-- client/Sandglass catch their falls.)
		if SandglassCity.inside(p.X, p.Y, p.Z) or Sandglass.inDeep(p.X, p.Y, p.Z) then
			return
		end
		-- (Nor the Temple of the Sun's cave, shaft and vault, inside Mango Key's hill and Mount Ember:
		-- client/IslandTemple catches the shaft's falls.)
		if Temple.inside(p.X, p.Y, p.Z) then
			return
		end
		-- (Nor the Comet Vault's caves and rooms under Snowcrest Peaks: client/Vale catches their falls.)
		if ValeCaves.inside(p.X, p.Y, p.Z) then
			return
		end
		-- (Nor Halloran's Lab in the south cliffs, client/CliffLab catches its falls; nor the Temple
		-- of the Stone Serpent's rooms under the Lost Valley: client/Serpent; nor the Ember Forge's: client/Forge.)
		if CliffLab.inside(p.X, p.Y, p.Z) or SerpentRooms.where(p.X, p.Y, p.Z) or ForgeRooms.where(p.X, p.Y, p.Z) then
			return
		end
		-- (Nor Canary Deep's rooms under the west cliffs: client/Mine holds you there.)
		if Mine.OPEN and Mine.where(p.X, p.Y, p.Z) then
			return
		end
		-- (Nor the Catacombs, deep under the sewer: shared/Catacombs catches its own falls.)
		if Catacombs.inside(p.X, p.Y, p.Z) then
			return
		end
		-- (Nor the Endless Depths under them: client/Depths catches its own falls.)
		if Depths.inside(p.X, p.Y, p.Z) then
			return
		end
		-- (Nor Fathom, on the sea floor far off from everything: client/Fathom catches its falls.)
		if Fathom.near(p.X, p.Z, 60) then
			return
		end
		-- (Nor Bunker 9, deep under Gull Island.)
		if Bunker.inside(p.X, p.Y, p.Z) then
			return
		end
		-- (Nor the build-your-own track stages far off the map: client/TrackLab catches their falls.)
		if TrackKit.onStages(p.X, p.Z) then
			return
		end
		local feet = p.Y - root.Size.Y / 2 - humanoid.HipHeight
		-- (Nor the Velora Museum's heist wing, whose Spinning Floor drops below the street:
		-- client/Museum catches its falls.)
		if Museum.inWing(p.X, feet, p.Z) then
			return
		end
		-- Down in the sewer under Velora's square (shared/Sewer) is meant to be below the street.
		if Sewer.inside(p.X, feet, p.Z) then
			return
		end
		local down, g = Land.fallen(p.X, feet, p.Z)
		-- Out in Velora City (shared/Metro) or on its highway: back onto the nearest street.
		local cityDown, cy, cx, cz = Metro.fallen(p.X, feet, p.Z)
		if cityDown then
			down, g = true, cy
			p = Vector3.new(cx, p.Y, cz)
		end
		-- In its suburbs: back onto their ground, here.
		local edgeDown, ey = MetroEdge.fallen(p.X, feet, p.Z)
		if edgeDown then
			down, g = true, ey
		end
		-- In the Sundown Badlands: back onto their ground, here.
		local desertDown, dy = Desert.fallen(p.X, feet, p.Z)
		if desertDown then
			down, g = true, dy
		end
		-- In Snowcrest Peaks: back onto their ground, here.
		local snowDown, sy = Snowcrest.fallen(p.X, feet, p.Z)
		if snowDown then
			down, g = true, sy
		end
		-- In the Lost Valley or its tunnel: back onto their ground, here.
		if LostValley.OPEN and LostValley.near(p.X, p.Z) then
			local lostDown, ly = LostValley.fallen(p.X, feet, p.Z)
			down, g = lostDown, ly
		end
		-- On Blackgull, its road or in its tunnel: the same.
		if Blackgull.OPEN and Blackgull.near(p.X, p.Z) then
			local gullDown, by = Blackgull.fallen(p.X, feet, p.Z)
			if gullDown or p.Z < -Land.REACH or Blackgull.bore(p.X, p.Z) then
				down, g = gullDown, by
			end
		end
		-- On Mango Key: under its ground, back on top; sunk in the sea off its shore, back on the
		-- Coast Road at its nearest point, facing along it.
		local ig = islandGround(p.X, p.Z)
		if ig then
			if ig >= Island.WATER and feet < ig - 6 then
				down, g = true, ig
			elseif ig < Island.WATER and feet < Island.WATER - 5 then
				local best, bestD = nil, math.huge
				for _, q in Island.ROAD do
					local d = (q.x - p.X) ^ 2 + (q.z - p.Z) ^ 2
					if d < bestD then
						best, bestD = q, d
					end
				end
				if best then
					local at = Vector3.new(best.x, best.y + humanoid.HipHeight + root.Size.Y / 2 + 1, best.z)
					character:PivotTo(CFrame.lookAt(at, at + Vector3.new(best.tx, 0, best.tz)))
					root.AssemblyLinearVelocity = Vector3.zero
					root.AssemblyAngularVelocity = Vector3.zero
					return
				end
			end
		end
		if down then
			local top = g
			if not top then
				-- Inside the ring road: back onto whatever is under this spot.
				local params = RaycastParams.new()
				params.FilterType = Enum.RaycastFilterType.Exclude
				params.FilterDescendantsInstances = { character }
				local hit = workspace:Raycast(Vector3.new(p.X, 400, p.Z), Vector3.new(0, -420, 0), params)
				top = if hit then hit.Position.Y else 0
			end
			local stand = (top :: number) + 0.5
			-- A floor of its own for a moment, in case the land here hasn't come in yet.
			local floor = Instance.new("Part")
			floor.Name = "LandCatch"
			floor.Anchored = true
			floor.Transparency = 1
			floor.CanTouch = false
			floor.CanQuery = false
			floor.CastShadow = false
			floor.Size = Vector3.new(60, 1, 60)
			floor.CFrame = CFrame.new(p.X, stand - 0.5, p.Z)
			floor.Parent = workspace
			table.insert(floors, { part = floor, gone = now + FLOOR_LIFE })
			character:PivotTo(CFrame.new(p.X, stand + humanoid.HipHeight + root.Size.Y / 2 + 0.2, p.Z) * root.CFrame.Rotation)
			root.AssemblyLinearVelocity = Vector3.zero
			return
		end
		-- Fast out in the countryside: ask for the land ahead to stream in.
		local v = root.AssemblyLinearVelocity
		local flat = Vector3.new(v.X, 0, v.Z)
		if ahead <= 0 and flat.Magnitude > 60 and math.max(math.abs(p.X), math.abs(p.Z)) > Land.INNER - 300 then
			ahead = 1
			local at = p + flat * 2.5
			task.spawn(function()
				pcall(function()
					player:RequestStreamAroundAsync(at, 2)
				end)
			end)
		end
	end)
end

return LandCatch
