--!strict
-- What Blackgull's inmates hid (shared/PrisonStashes; client/Finds draws and counts them): only there,
-- and only counted, while you're out at the prison. Tapping the counter opens the tracker
-- (client/Panels/Stashes).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Gull = require(Shared:WaitForChild("Blackgull")) :: any
local Finds = require(script.Parent.Finds) :: any
local Ui = require(script.Parent.Ui)

local Client: any = {}

-- A stash's picture: the thing itself in a little window.
function Client.picture(parent: Instance, kind: string, size: number, at: UDim2, z: number): GuiObject
	local Set = require(Shared:WaitForChild("PrisonStashes")) :: any
	local Farmland = require(script.Parent.Farmland) :: any
	local view = Ui.new("ViewportFrame", { Name = "Stash", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = UDim2.fromOffset(size, size), ZIndex = z, Ambient = Color3.fromHex("#b9b9c4"), LightColor = Color3.fromHex("#fff4e0"), LightDirection = Vector3.new(0.5, -0.8, 0.9), Parent = parent }) :: ViewportFrame
	local m = Instance.new("Model")
	for _, p in Set.pieces(kind) do
		(Farmland.make(p, CFrame.identity) :: BasePart).Parent = m
	end
	m.Parent = view
	local cam = Instance.new("Camera")
	cam.FieldOfView = 24
	cam.CFrame = CFrame.lookAt(Vector3.new(3.4, 4.4, -9.6), Vector3.new(0, 0.1, 0))
	cam.Parent = view
	view.CurrentCamera = cam
	return view
end

function Client.start()
	if not Gull.OPEN then
		return
	end
	local player = Players.LocalPlayer
	local made = false
	local acc = 1
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.5 then
			return
		end
		acc = 0
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return
		end
		local p = root.Position
		-- (Out past the landing, on the road and the island, and down in its rooms.)
		local there = p.Z < Gull.LANDING.z + 30 and Gull.near(p.X, p.Z)
		if there and not made then
			-- (Only made once they're first out there: nothing of it's kept in memory before.)
			made = true
			local Set = require(Shared:WaitForChild("PrisonStashes")) :: any
			local Farmland = require(script.Parent.Farmland) :: any
			player:SetAttribute("AtBlackgull", true)
			Finds.new({
				set = Set,
				name = "PrisonStashes",
				on = "AtBlackgull",
				icon = "🎒",
				picture = function(parent: Instance, size: number, at: UDim2, z: number): GuiObject
					return Client.picture(parent, "tin", size, at, z)
				end,
				pill = "StashPill",
				panel = "stashes",
				light = Color3.fromHex("#ffe2a8"),
				sparkle = ColorSequence.new(Color3.fromHex("#fff6da"), Color3.fromHex("#ffc46b")),
				model = function(m: Model, s: any): Part
					local first: BasePart? = nil
					for _, q in Set.pieces(s.kind) do
						local part = Farmland.make(q, CFrame.identity) :: BasePart
						part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
						part.Parent = m
						first = first or part
					end
					return first :: any
				end,
			}).start()
		elseif made and player:GetAttribute("AtBlackgull") ~= there then
			player:SetAttribute("AtBlackgull", there)
		end
	end)
end

return Client
