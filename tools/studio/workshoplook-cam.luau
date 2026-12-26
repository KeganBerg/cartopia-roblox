-- Views for workshoplook.luau: run in the CLIENT context after it.
--   _G.Look.car(column, row, side)   one car close up: side "front", "side", "rear" or "top"
--   _G.Look.three(column, row)       three cars side by side from that column on, front three-quarter
--   _G.Look.far(row)                 the whole row from far off (does a second color flicker or tear?)
--   _G.Look.builder(step)            the builder open on a step (1-10), with three cars of its own
--   _G.Look.done()                   closes the builder and gives the camera back
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer
local cam = workspace.CurrentCamera
local Client = player:WaitForChild("PlayerScripts"):WaitForChild("Client")
local CustomCars = require(RS.Shared.CustomCars)
local Y = 1500
local Look = {}
local open = nil
local function put(from, at, fov)
	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = fov or 50
	cam.CFrame = CFrame.lookAt(from, at)
	cam.Focus = CFrame.new(at)
end
local SIDES = { front = Vector3.new(11, 6, 15), side = Vector3.new(20, 3, 0), rear = Vector3.new(-11, 7, -15), top = Vector3.new(3, 19, 8) }
function Look.car(i, j, side)
	local at = Vector3.new((i - 1) * 30, Y + 2.6, (j - 1) * -26)
	put(at + SIDES[side or "front"], at)
end
function Look.three(i, j)
	local at = Vector3.new(i * 30, Y + 2, (j - 1) * -26)
	put(at + Vector3.new(18, 16, 44), at, 60)
end
function Look.far(j)
	local at = Vector3.new(150, Y + 2, (j - 1) * -26)
	put(at + Vector3.new(0, 34, 220), at, 60)
end
function Look.builder(step)
	Look.done()
	local Panel = require(Client.Panels.Workshop)
	local cars = {
		{ uid = "a", model = "cw:9911", build = { body = "van", roof = "f", front = "slim", back = "clean", engine = "v8", tyres = "race", panels = "alloy", name = "Bread Van", serial = 9911, color = "#00b8d4", hood = "scoop", tone = "split", color2 = "#fafafa" } },
	}
	for _, c in cars do
		CustomCars.register(c.build)
	end
	Panel._view = { shelf = {}, slots = 2, built = {}, cars = cars, level = 18 }
	Panel._step = step
	local gui = player.PlayerGui:FindFirstChild("Cartopia")
	local root = gui and gui:FindFirstChild("Root")
	if not root then
		-- (No town loaded, so no HUD: a screen of its own.)
		local Ui = require(Client.Ui)
		local size = cam.ViewportSize
		local sc = math.clamp(math.min(size.X / 1280, size.Y / 800), 0.66, 1)
		local screen = Instance.new("ScreenGui")
		screen.Name = "LookScreen"
		screen.IgnoreGuiInset = true
		screen.DisplayOrder = 50
		screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling -- as the HUD's, or buttons cover their own words
		screen.Parent = player.PlayerGui
		root = Ui.new("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromScale(1 / sc, 1 / sc), Parent = screen })
		Ui.new("UIScale", { Scale = sc, Parent = root })
	end
	open = Panel.open({ gui = root, open = function() end, toast = function(t) print("[toast] " .. tostring(t)) end, panel = function() return nil end, close = function() Look.done() end }, { uid = "a" })
end
function Look.done()
	if open then
		open:Destroy()
		open = nil
	end
	cam.CameraType = Enum.CameraType.Custom
end
_G.Look = Look
print("[workshoplook-cam] ready")
