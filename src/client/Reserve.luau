--!strict
-- The Meridian Reserve and The Hideout on this player's screen (shared/Reserve lays them out;
-- server/Heists runs the heists planned at The Hideout's table). Built on this client only, like
-- the Meridian Museum (client/Museum):
--
--   - from across the city: its shape (the podium, the hall, the portico, the roof, the garage);
--   - within a few hundred studs: the whole bank and the garage, a few hundred parts a frame;
--   - the small stuff (pens on the desks, the photos on the cork board, the strings) only close,
--     and not on phones or low graphics.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Re = require(Shared:WaitForChild("Reserve")) :: any
local Farmland = require(script.Parent.Farmland) :: any
local Detail = require(script.Parent.Detail) :: any

local Reserve = {}

local BUDGET = 220 -- parts built a frame
local FAR = 2600 -- its shape within this of the bank's middle

-- A landmark laid out by a shared module like shared/Reserve (toWorld, STREET_Y, YAW, pieces(),
-- NEAR, FINE), built as `name` in the workspace (client/Exchange builds the Diamond Exchange so).
function Reserve.landmark(Re: any, name: string)
	task.spawn(function()
		-- Only in the shared world (server/World sets its Reach).
		local world = workspace:WaitForChild("World", math.huge)
		while type(world:GetAttribute("Reach")) ~= "number" do
			task.wait(1)
		end
		local low = Detail.low()
		-- The block's frame: (a, y, l) in it is a piece's (u, y, v) (shared/Reserve).
		local ox, oz = Re.toWorld(0, 0)
		local frame = CFrame.new(ox, Re.STREET_Y, oz) * CFrame.Angles(0, Re.YAW, 0)
		local mid = frame.Position

		local farList, nearList, fineList = {}, {}, {}
		for _, p in Re.pieces() do
			if p.tier == "far" then
				table.insert(farList, p)
			elseif p.tier == "fine" then
				if not low then
					table.insert(fineList, p)
				end
			else
				table.insert(nearList, p)
			end
		end

		local function make(p: any, into: Instance): BasePart
			local part = Farmland.make(p, frame) :: BasePart
			if p.light and not low then
				local l = Instance.new("PointLight")
				l.Color = Color3.fromHex(p.light.colour)
				l.Range = p.light.range
				l.Brightness = p.light.brightness
				l.Shadows = false
				l.Parent = part
			end
			part.Parent = into
			return part
		end
		local function addAll(list: { any }, into: Instance, still: () -> boolean): boolean
			for i, p in list do
				if not still() then
					return false
				end
				make(p, into)
				if i % BUDGET == 0 then
					task.wait()
				end
			end
			return true
		end

		local root = Instance.new("Model")
		root.Name = name
		root.Parent = workspace
		local models: { [string]: Model? } = {}
		local lists = { far = farList, near = nearList, fine = fineList }
		local function show(tier: string, on: boolean)
			local m = models[tier]
			if on and not m then
				local fresh = Instance.new("Model")
				fresh.Name = tier
				fresh.Parent = root
				models[tier] = fresh
				task.spawn(addAll, lists[tier], fresh, function()
					return models[tier] == fresh
				end)
			elseif not on and m then
				models[tier] = nil
				m:Destroy()
			end
		end

		local wait = 0
		RunService.Heartbeat:Connect(function(dt)
			wait -= dt
			if wait > 0 then
				return
			end
			wait = 0.5
			local cam = workspace.CurrentCamera
			if not cam then
				return
			end
			local d = (cam.CFrame.Position - mid).Magnitude
			-- (The far shape stays up close too: the near pieces build on it, it's the walls.)
			show("far", d < FAR)
			show("near", d < Re.NEAR)
			show("fine", d < Re.FINE and #fineList > 0)
		end)
	end)
end

function Reserve.start()
	Reserve.landmark(Re, "MeridianReserve")
end

return Reserve
