--!strict
-- Island Rentals on the client (shared/IslandRentals; server/IslandRentals builds the rides): the
-- prompts at the rental stand on Port Sol's sidewalk (F from a car pulled up beside it, E on foot)
-- and at the rental desk inside the shop (E), which open the picture menu (Panels/Rentals). Also
-- puts the tuk-tuk's wheels into the car tables here, so client/CarDrive turns them.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rentals = require(Shared:WaitForChild("IslandRentals")) :: any
local Past = require(Shared:WaitForChild("Past")) :: any
local Catalog = require(Shared:WaitForChild("Models"):WaitForChild("Catalog")) :: any
local Ui = require(script.Parent.Ui)
local Motion = require(script.Parent.Motion) :: any

local Client = {}

local player = Players.LocalPlayer

local function toast(text: string)
	local pg = player:FindFirstChild("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	local root = hud and hud:FindFirstChild("Root")
	local list = root and root:FindFirstChild("Toasts")
	if not list then
		return
	end
	local t = Ui.toast(list, text, math.floor(os.clock() * 10) % 100000)
	task.delay(4, function()
		Motion.out(t)
	end)
end

local WHY = {
	race = "🏁 Finish your race first",
	far = "🛻 Come back to Island Rentals",
	soon = "🛻 One moment...",
	car = "🛻 Can't get you a ride here",
}

local busy = false
local function rent(id: string)
	if busy then
		return
	end
	busy = true
	local remotes = ReplicatedStorage:FindFirstChild("Cartopia")
	local fn = remotes and remotes:FindFirstChild("Rent") :: RemoteFunction?
	local ok, good, why = false, nil, nil
	if fn then
		ok, good, why = pcall(function()
			return fn:InvokeServer(id)
		end)
	end
	busy = false
	if ok and good == true then
		pcall(function()
			local Sfx = require(script.Parent:WaitForChild("Sounds"):WaitForChild("Sfx")) :: any
			Sfx.shop.bell()
		end)
		return
	end
	toast(WHY[why] or WHY.car)
end

local function openMenu()
	local ok, err = pcall(function()
		local Hud = require(script.Parent:WaitForChild("Hud")) :: any
		local riding = player:GetAttribute("Rental")
		Hud.open("rentals", { riding = riding, rent = rent })
	end)
	if not ok then
		warn("IslandRentals:", err)
	end
end

local function promptAt(folder: Instance, at: Vector3, key: Enum.KeyCode, reach: number, car: boolean): ProximityPrompt
	local p = Instance.new("Part")
	p.Name = "RentalPrompt"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(1, 1, 1)
	p.CFrame = CFrame.new(at)
	p.Parent = folder
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Rent a ride"
	prompt.ObjectText = "Island Rentals, free"
	prompt.KeyboardKeyCode = key
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = reach
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("InCar", car)
	prompt.Triggered:Connect(openMenu)
	prompt.Parent = p
	return prompt
end

function Client.start()
	Rentals.register(Catalog)
	task.spawn(function()
		-- Only in the shared world (server/World sets its Reach).
		local world = workspace:WaitForChild("World", math.huge)
		while type(world:GetAttribute("Reach")) ~= "number" do
			task.wait(1)
		end
		local folder = Instance.new("Folder")
		folder.Name = "IslandRentals"
		folder.Parent = workspace
		local sx, sy, sz, yaw = Rentals.stand()
		local fx, fz = math.sin(yaw), math.cos(yaw)
		local dx, dy, dz = Rentals.desk()
		local prompts = {
			-- (From a car: over the near lane beside the stand.)
			promptAt(folder, Vector3.new(sx + fx * 10, sy + 4, sz + fz * 10), Enum.KeyCode.F, Rentals.REACH, true),
			promptAt(folder, Vector3.new(sx + fx * 2, sy + 4, sz + fz * 2), Enum.KeyCode.E, 10, false),
			promptAt(folder, Vector3.new(dx, dy + 4, dz), Enum.KeyCode.E, 10, false),
		}
		local function fit()
			local driving = player:GetAttribute("Driving") == true
			for _, p in prompts do
				p.Enabled = p:GetAttribute("InCar") == driving
			end
		end
		player:GetAttributeChangedSignal("Driving"):Connect(fit)
		fit()
		-- A word the first time a rental is handed back for their own car.
		local had = false
		player:GetAttributeChangedSignal("Rental"):Connect(function()
			local now = player:GetAttribute("Rental") ~= nil
			if had and not now and player:GetAttribute("Driving") == true then
				local character = player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
				-- (Nor down in the serpent temple, its Basilisk back on the lift: client/SerpentDrive says. Nor in 1955, where
				-- every car's borrowed: shared/Past.)
				if root and root.Position.Y > -60 and not Rentals.onIsland(root.Position.X, root.Position.Z) and not Past.near(root.Position.X, root.Position.Z) then
					toast("🛻 Rental handed back. Here's your own car")
				end
			end
			had = now
		end)
	end)
end

return Client
