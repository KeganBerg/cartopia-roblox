-- Scratch: the nuggets' Studio look. In the CLIENT: workspace:SetAttribute("Check", "<step>")
local RS = game:GetService("ReplicatedStorage")
local Run = game:GetService("RunService")
local me = game:GetService("Players").LocalPlayer
local ops = RS:WaitForChild("CheckOps")
local List = require(RS.Shared.DesertNuggets).LIST
local Builder = require(RS.Shared.Models.Builder)
local shot
Run:BindToRenderStep("CheckCam", 9000, function()
	if shot then
		local cam = workspace.CurrentCamera
		cam.CFrame, cam.Focus, cam.FieldOfView = shot, shot * CFrame.new(0, 0, -8), 50
	end
end)
local function say(...) print("CHECK", ...) end
local function gui(on) for _, g in me.PlayerGui:GetChildren() do if g:IsA("ScreenGui") then g.Enabled = on end end end
local function by(id) for _, s in List do if s.id == id then return Vector3.new(s.x, s.y, s.z) end end end
-- Stands well clear so it isn't picked up; the camera goes in close.
local function at(id, phase, dist, stand)
	ops:FireServer("phase", phase)
	local p = by(id)
	me.Character:PivotTo(CFrame.new(p + (stand or Vector3.new(0, 4, 26))))
	task.wait(6)
	local m = workspace:FindFirstChild("DesertNuggets") and workspace.DesertNuggets:FindFirstChild("DesertNuggets_" .. id)
	local c = m and m.PrimaryPart and m.PrimaryPart.Position or p
	shot = CFrame.lookAt(c + Vector3.new(0.55, 0.3, 1).Unit * dist, c)
	gui(false)
	for _, d in if m then m:GetChildren() else {} do say(id, d.Name, d.ClassName, d.Size, d.Material.Name, "reflect", d.Reflectance) end
	if not m then say(id, "NOT THERE", me:GetAttribute("InDesert")) end
end
local steps = {}
function steps.day() at("pool", 0.05, 7) end
function steps.dayfar() at("pool", 0.05, 32) end
function steps.night() at("pool", 0.5, 7) end
function steps.nightfar() at("pool", 0.5, 32) end
function steps.quartz() at("gasback", 0.05, 7) end
function steps.quartznight() at("gasback", 0.5, 7) end
function steps.mine() at("tunnel", 0.05, 8, Vector3.new(14, 3, 0)) end
-- The counter as it is on the screen, then its picture big.
function steps.counter() gui(true) shot = nil end
-- Other finishes side by side by the pool, left to right 1 to 6; the first is the live one.
local LOOKS = {
	{ "#ffa90a", "SmoothPlastic", 0.2 }, { "#ffa90a", "SmoothPlastic", 0.08 }, { "#ffb81c", "Metal", 0.25 },
	{ "#f29a00", "SmoothPlastic", 0.35 }, { "#ffc53a", "Foil", 0.1 }, { "#e08a00", "Metal", 0.4 },
}
local function looks(phase)
	at("pool", phase, 7)
	local old = workspace:FindFirstChild("CheckLooks")
	if old then old:Destroy() end
	local f = Instance.new("Folder") f.Name = "CheckLooks" f.Parent = workspace
	local c = by("pool") + Vector3.new(0, 7, 0)
	for i, l in LOOKS do
		local b = Builder.build("nuggets:a")
		for _, d in b:GetDescendants() do if d:IsA("BasePart") then
			d.Anchored, d.Color, d.Material, d.Reflectance = true, Color3.fromHex(l[1]), Enum.Material[l[2]], l[3]
			d.CFrame = CFrame.new(c + Vector3.new(((i - 1) % 3 - 1) * 3.6, i <= 3 and 1.5 or -1.5, 0)) * d.CFrame.Rotation
		end end
		b.Parent = f
	end
	shot = CFrame.lookAt(c + Vector3.new(0, 0.5, 13), c)
end
function steps.looks() looks(0.05) end
function steps.looksnight() looks(0.5) end
workspace:GetAttributeChangedSignal("Check"):Connect(function()
	local n = workspace:GetAttribute("Check")
	if steps[n] then local ok, e = pcall(steps[n]) say("done", n, ok, e) end
end)
say("ready")
