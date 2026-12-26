-- Scratch: the nuggets' Studio look. In the CLIENT: workspace:SetAttribute("Check", "<step>")
local RS = game:GetService("ReplicatedStorage")
local Run = game:GetService("RunService")
local me = game:GetService("Players").LocalPlayer
local ops = RS:WaitForChild("CheckOps")
local List = require(RS.Shared.DesertNuggets).LIST
local Builder = require(RS.Shared.Models.Builder)
local shot
-- The new meshes aren't uploaded yet: built here from their numbers instead.
local AS = game:GetService("AssetService")
local made, ready = {}, false
local function nums(t) local o = {} for _, v in string.split(t, ",") do table.insert(o, tonumber(v)) end return o end
local has0, complete0, build0 = Builder.has, Builder.complete, Builder.build
local function mine(k) return string.sub(k, 1, 8) == "nuggets:" end
Builder.has = function(k, ...) return if mine(k) then ready else has0(k, ...) end
Builder.complete = function(k, ...) return if mine(k) then ready else complete0(k, ...) end
Builder.build = function(k, ...) return if mine(k) then made[string.sub(k, 9)]:Clone() else build0(k, ...) end
task.spawn(function()
	local n = 0
	for _, v in RS.Shared.NugMesh:GetChildren() do
		local ok, e = pcall(function()
			local f = string.split(v.Value, "|")
			local pos, nrm, idx = nums(f[2]), nums(f[3]), nums(f[4])
			local lo, hi = Vector3.one * 99, Vector3.one * -99
			for i = 1, #pos, 3 do local p = Vector3.new(pos[i], pos[i + 1], pos[i + 2]) lo, hi = lo:Min(p), hi:Max(p) end
			local mid = (lo + hi) / 2
			local em = AS:CreateEditableMesh()
			local vs, ns = {}, {}
			for i = 1, #pos, 3 do
				table.insert(vs, em:AddVertex(Vector3.new(pos[i], pos[i + 1], pos[i + 2]) - mid))
				table.insert(ns, em:AddNormal(Vector3.new(nrm[i], nrm[i + 1], nrm[i + 2])))
			end
			for i = 1, #idx, 3 do
				local a, b, c = idx[i] + 1, idx[i + 1] + 1, idx[i + 2] + 1
				local t = em:AddTriangle(vs[a], vs[b], vs[c])
				em:SetFaceNormals(t, { ns[a], ns[b], ns[c] })
			end
			local fixed = AS:CreateEditableMeshAsync(Content.fromObject(em), { FixedSize = true })
			em:Destroy()
			local p = AS:CreateMeshPartAsync(Content.fromObject(fixed), { CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Precise })
			p.Color, p.CFrame, p.Anchored = Color3.fromHex(f[1]), CFrame.new(mid), true
			local name = string.split(v.Name, "_")[1]
			made[name] = made[name] or Instance.new("Model")
			p.Parent = made[name]
			n += 1
		end)
		if not ok then print("CHECK mesh failed", v.Name, e) end
	end
	ready = true
	print("CHECK meshes made", n, "of 31")
end)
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
	shot = CFrame.lookAt(c + Vector3.new(0.55, 0.45, 1).Unit * dist, c)
	gui(false)
	say(id, m and #m:GetChildren(), "parts")
	if not m then say(id, "NOT THERE", me:GetAttribute("InDesert")) end
end
local steps = {}
function steps.day() at("pool", 0.05, 7) end
function steps.dayfar() at("pool", 0.05, 32) end
function steps.night() at("pool", 0.5, 7) end
function steps.nightfar() at("pool", 0.5, 32) end
function steps.quartz() at("gasback", 0.05, 7) end
function steps.quartznight() at("gasback", 0.5, 7) end

-- The counter as it is on the screen, then its picture big.
function steps.counter() gui(true) shot = nil end
-- Finishes side by side by the pool: top row gold, bottom row gold in quartz; left to right the
-- one in the game now, Foil, Metal.
local function looks(phase)
	at("pool", phase, 7)
	local old = workspace:FindFirstChild("CheckLooks")
	if old then old:Destroy() end
	local f = Instance.new("Folder") f.Name = "CheckLooks" f.Parent = workspace
	local c = by("pool") + Vector3.new(0, 7, 0)
	for i, k in { "a", "b", "c", "a", "b", "c" } do
		local at0 = CFrame.new(c + Vector3.new(((i - 1) % 3 - 1) * 4, i <= 3 and 2 or -1.8, 0)) * CFrame.Angles(0, i * 1.3, 0)
		for _, q in if i <= 3 then { k } else { k, "quartz" } do
			local b = Builder.build("nuggets:" .. q)
			for _, d in b:GetDescendants() do if d:IsA("BasePart") then
				d.Material = if q == "quartz" then Enum.Material.SmoothPlastic else Enum.Material.Foil
				d.CFrame = at0 * d.CFrame
			end end
			b.Parent = f
		end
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
