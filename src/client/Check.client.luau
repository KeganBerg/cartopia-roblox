-- Scratch: the step-4 Studio check. In the CLIENT: workspace:SetAttribute("Check", "<step>");
-- each prints CHECK lines and holds a camera shot. "off" gives the camera back.
local RS = game:GetService("ReplicatedStorage")
local Run = game:GetService("RunService")
local me = game:GetService("Players").LocalPlayer
local ops = RS:WaitForChild("CheckOps")
local clock = require(RS.Shared.Game.clock)
local DQ = require(RS.Shared.DesertQuests)
local DN = require(RS.Shared.DesertNuggets)
local shot = nil
Run:BindToRenderStep("CheckCam", 9000, function()
	if shot then
		local cam = workspace.CurrentCamera
		cam.CFrame, cam.Focus, cam.FieldOfView = shot, shot * CFrame.new(0, 0, -20), 55
	end
end)
local function look(x, y, z, dx, dy, dz) shot = CFrame.lookAt(Vector3.new(x + dx, y + dy, z + dz), Vector3.new(x, y + 2.5, z)) end
local function root() local c = me.Character return c and c:FindFirstChild("HumanoidRootPart") end
local function go(x, y, z, wait)
	local r = root()
	r.AssemblyLinearVelocity = Vector3.zero
	me.Character:PivotTo(CFrame.new(x, y + 4, z))
	task.wait(wait or 2)
end
local function say(...) print("CHECK", ...) end
local function state(n) say(n, "quests=", me:GetAttribute("SideQuests"), "leg=", me:GetAttribute("QuestLeg"), "note=", me:GetAttribute("SideQuestNote")) end
local F, W, H = DQ.fossils(), DQ.water(), DQ.hiker()
local steps = {}
function steps.flint() -- Dr. Flint starts the dig
	local g = F.giver
	go(g.x + 5, g.y, g.z, 4)
	look(g.x, g.y, g.z, 14, 6, 10)
	state("flint")
end
function steps.finder() -- near bone 1: the finder card (camera free for the HUD)
	shot = nil
	local b = F.bones[1]
	go(b.x + 45, b.y, b.z, 3)
	local r = me.PlayerGui.Cartopia.Root:FindFirstChild("BoneFinder", true)
	say("finder card", r and r.Visible, r and r.AbsolutePosition, r and r.AbsoluteSize)
end
function steps.dig() -- digs all four by the real prompt under the game's own camera, then home
	shot = nil
	while true do
		local k = tonumber(string.match(me:GetAttribute("SideQuests") or "", "fossils=(%d+)") or "") or 0
		local b = F.bones[k]
		if not b then break end
		if (steps :: any).tries and (steps :: any).tries > 8 then break end
		;(steps :: any).tries = ((steps :: any).tries or 0) + 1
		go(b.x + 4, b.y, b.z, 4)
		local cam = workspace.CurrentCamera
		cam.CFrame = CFrame.lookAt(Vector3.new(b.x + 16, b.y + 10, b.z), Vector3.new(b.x, b.y, b.z))
		task.wait(1)
		local p = workspace:FindFirstChild("LostBone")
		local prompt = p and p:FindFirstChildOfClass("ProximityPrompt")
		local r = root()
		local _, on = cam:WorldToViewportPoint(Vector3.new(b.x, b.y + 2, b.z))
		say("bone", k, "prompt", prompt ~= nil, "at bone", p and (p.Position - Vector3.new(b.x, b.y + 2, b.z)).Magnitude < 1, "me off by", (r.Position - Vector3.new(b.x, b.y, b.z)), "on screen", on)
		if prompt then
			local c = prompt.Triggered:Connect(function() say("triggered", k) end)
			prompt:InputHoldBegin()
			task.wait(1.8)
			prompt:InputHoldEnd()
			c:Disconnect()
		end
		task.wait(2.5)
		state("after " .. k)
	end
	local g = F.giver
	go(g.x + 5, g.y, g.z, 4)
	local x, y, z = DQ.digFrame()
	look(x, y, z, (g.x - x) * 1.6, 15, (g.z - z) * 1.6)
	state("bones home")
end
function steps.countdown() -- after water: the tracker with its clock
	shot = nil
	task.wait(6)
	for _, d in me.PlayerGui.Cartopia:GetDescendants() do
		if d:IsA("TextLabel") and d.Visible and string.find(d.Text, "⏱") then say("clock text", d.Text, d.AbsolutePosition, d.AbsoluteSize) end
	end
end
function steps.banner() -- the place title under the cards
	shot = nil
	;(require(script.Parent.PlaceBanner)).show("Sundown Badlands", "Red rock, dry wind and a long road", "🌵")
	task.wait(1.2)
	local h = me.PlayerGui.PlaceBanner:FindFirstChild("Arrival")
	say("banner", h and h.AbsolutePosition, h and h.AbsoluteSize, "stack", me.PlayerGui.Cartopia.Root:GetAttribute("StackBottom"))
end
function steps.water() -- Bea, the well, back in time
	local g = W.giver
	go(g.x + 3, g.y, g.z + 3, 4)
	state("bea")
	go(W.well.x, W.well.y, W.well.z, 6)
	look(W.well.x, W.well.y, W.well.z, 26, 12, 20)
	state("well (timer should run)")
end
function steps.waterback()
	shot = nil
	go(W.spur.x, W.spur.y, W.spur.z, 6)
	state("spur")
end
function steps.hiker() -- at night: Reyes, the signal from the rim
	ops:FireServer("night", true)
	clock.forceNight(function() return 1 end)
	local g = H.giver
	go(g.x + 3, g.y, g.z + 3, 4)
	state("reyes")
	local h = H.hiker
	go(h.x + 150, 40, h.z, 3)
	shot = CFrame.lookAt(Vector3.new(h.x + 170, 30, h.z + 40), Vector3.new(h.x, 25, h.z))
	root().Anchored = true
	say("signal part", workspace:FindFirstChild("HikerSignal") ~= nil, "night", clock.isNight(DateTime.now().UnixTimestampMillis))
end
function steps.hikerfound()
	root().Anchored = false
	local h = H.hiker
	look(h.x, h.y, h.z, 12, 6, 9)
	go(h.x + 5, h.y, h.z, 5)
	state("hiker found")
end
function steps.hikerhome()
	ops:FireServer("driving", true)
	go(H.motel.x, H.motel.y, H.motel.z, 5)
	state("motel")
	ops:FireServer("driving", nil)
	look(H.home.x, H.home.y, H.home.z, -14, 7, -10)
	ops:FireServer("night", false)
	clock.forceNight(nil)
end
function steps.ladder() -- climbs the windmill by walking into its ladder
	go(W.well.x, W.well.y, W.well.z, 6)
	local truss
	for _, d in workspace:GetDescendants() do
		if d:IsA("TrussPart") and (d.Position - Vector3.new(W.well.x, d.Position.Y, W.well.z)).Magnitude < 80 and d.Size.Y > 20 then truss = d end
	end
	say("truss", truss and truss.Position, truss and truss.Size)
	if not truss then return end
	-- (Its outer side: away from the tower's middle.)
	local n = DN.byId and DN.byId.windmill
	for _, s in DN.LIST do if s.id == "windmill" then n = s end end
	local out = Vector3.new(truss.Position.X - n.x, 0, truss.Position.Z - n.z).Unit
	local at = (truss.CFrame * CFrame.new(0, -truss.Size.Y / 2 + 3, 0)).Position + out * 4
	go(at.X, at.Y - 3, at.Z, 1)
	look(truss.Position.X, 12, truss.Position.Z, out.X * 40, 10, out.Z * 40)
	local hum = me.Character:FindFirstChildOfClass("Humanoid")
	local top, t0 = 0, os.clock()
	Run:BindToRenderStep("CheckWalk", 9001, function() hum:Move(-out, false) end)
	while os.clock() - t0 < 14 do top = math.max(top, root().Position.Y) task.wait(0.1) end
	Run:UnbindFromRenderStep("CheckWalk")
	say("ladder top y", top, "now", root().Position, "state", hum:GetState().Name, "nuggets", me:GetAttribute(DN.ATTR))
end
function steps.nuggets() -- all 25, on foot
	shot = nil
	for _, n in DN.LIST do go(n.x, n.y, n.z, 1.6) end
	task.wait(3)
	local s = me:GetAttribute(DN.ATTR) or ""
	local c = 0
	for _ in string.gmatch(s, "[^,]+") do c += 1 end
	say("nuggets found", c, s)
end
function steps.one() -- one nugget close up, not taken, with the counter showing
	local n = DN.LIST[1]
	go(n.x + 22, n.y, n.z, 4)
	look(n.x, n.y - 2, n.z, 7, 4, 7)
	local r = me.PlayerGui.Cartopia.Root:FindFirstChild("NuggetPill", true)
	say("counter", r and r.Visible, r and r.AbsolutePosition, r and r.AbsoluteSize)
end
function steps.off() shot = nil end
workspace:GetAttributeChangedSignal("Check"):Connect(function()
	local n = workspace:GetAttribute("Check")
	if steps[n] then
		local ok, err = pcall(steps[n])
		say("END", n, ok, err)
	end
end)
say("ready")
