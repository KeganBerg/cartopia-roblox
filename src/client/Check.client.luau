-- Scratch: the Sandglass City Studio check. In the CLIENT: workspace:SetAttribute("Check", "<step>")
local RS = game:GetService("ReplicatedStorage")
local Run = game:GetService("RunService")
local me = game:GetService("Players").LocalPlayer
local ops = RS:WaitForChild("CheckOps")
local Sand = require(RS.Shared.Sandglass)
local City = require(RS.Shared.SandglassCity)
local shot, chase = nil, nil
local fails, clock0 = 0, 0
local function root() local c = me.Character return c and c:FindFirstChild("HumanoidRootPart") end
Run:BindToRenderStep("CheckCam", 9000, function()
	local cam = workspace.CurrentCamera
	if chase and root() then
		local p = root().Position
		local cf = CFrame.lookAt(p - chase * 15 + Vector3.new(0, 7, 0), p + chase * 8 + Vector3.new(0, 1, 0))
		cam.CFrame, cam.Focus, cam.FieldOfView = cf, CFrame.new(p), 70
	elseif shot then
		cam.CFrame, cam.Focus, cam.FieldOfView = shot, shot * CFrame.new(0, 0, -20), 60
	end
end)
local function say(...) print("CHECK", ...) end
local function look(p, d) chase = nil shot = CFrame.lookAt(p + d, p) end
local function go(p, wait)
	chase = nil
	root().AssemblyLinearVelocity = Vector3.zero
	me.Character:PivotTo(CFrame.new(p.x or p.X, (p.y or p.Y) + 4, p.z or p.Z))
	task.wait(wait or 3)
end
local function V(p) return Vector3.new(p.x, p.y, p.z) end
local function front(f, d, up) local c = CFrame.new(f.x, f.y, f.z) * CFrame.Angles(0, f.yaw or 0, 0) return (c * CFrame.new(0, up or 2, -(d or 12))).Position end
local function C(u, y, v) return Vector3.new(City.AT.x + u, City.AT.y + y, City.AT.z + v) end
local function L() local p = root().Position return City.toLocal(p.X, p.Y, p.Z) end
local function state(n) local u, y, v = L() say(n, "sand=", me:GetAttribute("Sandglass"), "quests=", me:GetAttribute("SideQuests"), "city", math.floor(u), math.floor(y), math.floor(v)) end
local function press(action, at)
	local best, bd = nil, 1e9
	for _, d in workspace:GetDescendants() do
		if d:IsA("ProximityPrompt") and d.Enabled and string.find(d.ActionText, action, 1, true) then
			local dist = (d.Parent.Position - (at or root().Position)).Magnitude
			if dist < bd then best, bd = d, dist end
		end
	end
	if not best or bd > 30 then say("NO PROMPT", action, bd) return false end
	best:InputHoldBegin() task.wait(0.1) best:InputHoldEnd()
	return true
end
local function count() local n = 0 local m = workspace:FindFirstChild("SandglassCity") if m then for _, d in m:GetDescendants() do if d:IsA("BasePart") then n += 1 end end end return n end
-- Walks (Humanoid:Move) to a point; jump: a jump on the way out. false if it took too long.
local function walk(to, limit, jumpAt)
	local hum = me.Character:FindFirstChildOfClass("Humanoid")
	local t0, jumped = os.clock(), false
	while os.clock() - t0 < (limit or 6) do
		local d = (to - root().Position) * Vector3.new(1, 0, 1)
		if d.Magnitude < 1.6 then return true end
		chase = d.Unit
		hum:Move(d.Unit, false)
		if jumpAt and not jumped and (jumpAt - root().Position * Vector3.new(1, 0, 1)).Magnitude < 2.2 then jumped = true hum.Jump = true end
		Run.RenderStepped:Wait()
	end
	return false
end
local steps = {}
local function phase(p) ops:FireServer("phase", p) task.wait(1.5) end
function steps.mae() phase(0.05) go({ x = Sand.MAE.x + 6, y = Sand.MAE.y, z = Sand.MAE.z }, 6) shot = CFrame.lookAt(front(Sand.MAE, -14, 6), V(Sand.MAE) + Vector3.new(0, 3, 0)) state("mae") end
function steps.map() shot = nil press("Talk", V(Sand.MAE)) end
for k = 1, 3 do steps["clue" .. k] = function() local c = Sand.clueAt(k) go({ x = front(c, 10).X, y = c.y - 4, z = front(c, 10).Z }, 5) shot = CFrame.lookAt(front(c, 16, 2), V(c)) end end
function steps.bank() local b = Sand.BANK go(Sand.SAFE, 5) shot = CFrame.lookAt(front(b, 26, 9), V(b) + Vector3.new(0, 7, 0)) end
function steps.safe() shot = nil go(Sand.SAFE, 3) press("Turn the dials") end
function steps.safeopen() RS.Cartopia.Sandglass:FireServer("safe", "739") task.wait(0.8) look(V(Sand.SAFE) + Vector3.new(0, 4, 0), front(Sand.BANK, 14, 5) - V(Sand.BANK)) state("safe") end
function steps.mine() go(Sand.MINE_IN, 5) shot = nil press("Ride") task.wait(4) say("riding", root().Position) end
function steps.minedeep() go(Sand.CART_STOP, 3) local f = CFrame.new(V(Sand.DEEP)) * CFrame.Angles(0, Sand.DEEP.yaw, 0) shot = CFrame.lookAt((f * CFrame.new(-6, 11, 2)).Position, (f * CFrame.new(2, 2, 45)).Position) state("deep") end
function steps.levers() for _, k in { 1, 2, 1, 1, 2 } do end
	-- from 1 to 7: shortest by search
	local q, seen = { { Sand.WATER_START, {} } }, {}
	while #q > 0 do local n = table.remove(q, 1) if n[1] == Sand.WATER_MARK then
		for _, k in n[2] do go(Sand.LEVER_AT[k], 0.7) press("Pull", V(Sand.LEVER_AT[k]) + Vector3.new(0, 3, 0)) task.wait(1.2) end
		say("pulls", table.concat(n[2], ",")) break end
		for k = 1, 3 do local to, r = Sand.pull(n[1], k) if r ~= "stuck" and not seen[to] then seen[to] = true local l = table.clone(n[2]) table.insert(l, k) table.insert(q, { to, l }) end end end
	task.wait(3) state("water") steps.minedeep() end
function steps.minetake() go(Sand.MINE_SHARD, 2) press("Take the shard") task.wait(2) state("mine") shot = nil go(Sand.CART_BACK, 1) press("Ride back") task.wait(3) state("up") end
function steps.mesafoot() phase(0.05) go(Sand.MESA_FOOT, 6) local a = V(Sand.CLIMB[1]) local o = (a - V(Sand.CLIMB[#Sand.CLIMB])) * Vector3.new(1, 0, 1) look(a + Vector3.new(0, 20, 0), o.Unit * 90 + Vector3.new(0, 25, 0)) end
for q = 1, 3 do steps["mesa" .. q] = function() local i = math.floor(#Sand.CLIMB * (q * 2 - 1) / 6) + 1 local a = Sand.CLIMB[i] go(a, 4) local c = CFrame.new(a.x, a.y, a.z) * CFrame.Angles(0, a.yaw, 0) shot = CFrame.lookAt((c * CFrame.new(18, 14, -38)).Position, V(a)) if (shot.Position - V(a)).Magnitude < 1 then shot = nil end say("ledge", i, a.kind, a.yaw) end end
function steps.mesaclimb() -- walks and jumps every ledge
	go(Sand.CLIMB[1], 3)
	for i = 2, #Sand.CLIMB do
		local a, b = Sand.CLIMB[i - 1], Sand.CLIMB[i]
		local hum = me.Character:FindFirstChildOfClass("Humanoid")
		local ok = false
		for try = 1, 4 do
			local t0 = os.clock()
			hum.Jump = true
			while os.clock() - t0 < 2 do local d = (V(b) - root().Position) * Vector3.new(1, 0, 1) if d.Magnitude < 1.2 then break end chase = d.Unit hum:Move(d.Unit, false) Run.RenderStepped:Wait() end
			hum:Move(Vector3.zero, false)
			task.wait(0.25)
			local up = root().Position.Y - b.y
			if up > 0 and up < 6 and ((V(b) - root().Position) * Vector3.new(1, 0, 1)).Magnitude < 5 then ok = true break end
			go(a, 0.4)
		end
		if not ok then say("CLIMB STUCK", i, b.kind, "at", root().Position, "want", V(b)) go(b, 0.5) end
	end
	chase = nil shot = nil
	go(Sand.MESA_SHARD, 2) press("Take the shard") task.wait(2) state("mesa")
end
function steps.mesatop() go(Sand.MESA_SHARD, 3) look(V(Sand.MESA_SHARD), Vector3.new(16, 9, 16)) end
function steps.mirage() phase(0) local m = Sand.MIRAGES[1] local far = Sand.MIRAGES[2] go({ x = far.x, y = far.y, z = far.z }, 5) for _, d in workspace:GetChildren() do if d.Name == "Sandglass_mirage" then local p = d:FindFirstChildWhichIsA("BasePart").Position local v = (root().Position - p) * Vector3.new(1, 0, 1) shot = CFrame.lookAt(p + v.Unit * 150 + Vector3.new(0, 14, 0), p + Vector3.new(0, 7, 0)) say("mirage at", p) end end state("mirage") end
function steps.slot() phase(0.5) local g = Sand.GLYPHS[3] go({ x = front(g, 6).X, y = g.y - 5, z = front(g, 6).Z }, 6) shot = CFrame.lookAt(front(g, 15, 1), V(g)) end
function steps.song() for k, g in Sand.GLYPHS do local f = front(g, 5) go({ x = f.X, y = g.y - 6, z = f.Z }, 1.5) press("Touch", V(g)) task.wait(0.8) say("glyph", k, me:GetAttribute("Sandglass")) end local g = Sand.GLYPHS[#Sand.GLYPHS] shot = CFrame.lookAt(front(g, 15, 1), V(g)) end
function steps.dial() ops:FireServer("flag", "salt") ops:FireServer("flag", "shards") phase(0.27) go(Sand.DIAL, 5) state("dial") look(V(Sand.DIAL) + Vector3.new(0, 8, 0), Vector3.new(40, 16, 34)) end
function steps.dialset() press("Set") task.wait(3) state("dialset") end
function steps.gate() phase(0.05) ops:FireServer("storm", 1) go({ x = front(Sand.GATE, -20).X, y = Sand.GATE.y, z = front(Sand.GATE, -20).Z }, 13) shot = CFrame.lookAt(front(Sand.GATE, -46, 14), V(Sand.GATE) + Vector3.new(0, 9, 0)) say("storm fps", math.floor(1 / Run.RenderStepped:Wait())) end
function steps.gatehud() shot = nil end
function steps.enter() go({ x = front(Sand.GATE, -5).X, y = Sand.GATE.y, z = front(Sand.GATE, -5).Z }, 1) press("Enter") task.wait(5) state("in") say("parts", count()) chase = Vector3.new(0, 0, 1) end
function steps.street2() local c = City.CARVINGS[1] go(C(c.u * 0.6, 0, c.v), 3) shot = CFrame.lookAt(C(c.u * 0.4, 7, c.v - 6), C(c.u, c.y, c.v)) end
function steps.hall() go(City.START.hall, 6) chase = Vector3.new(0, 0, 1) say("parts", count()) end
function steps.hallrun() -- across the sinking stones for real
	local rows = {}
	for _, t in City.TILES do rows[t.row] = rows[t.row] or {} table.insert(rows[t.row], t) end
	local path = nil
	local function find(r, u, list) if r > #rows then path = list return true end table.sort(rows[r], function(a, b) return math.abs(a.u - u) < math.abs(b.u - u) end)
		for _, t in rows[r] do if math.abs(t.u - u) < 10 or list.free then local l = table.clone(list) table.insert(l, t) l.free = (r == 5 or r == 9) if find(r + 1, t.u, l) then return true end end end return false end
	find(1, 0, { free = true })
	if not path then say("NO WAY ACROSS") return end
	go(City.START.hall, 2)
	path.free = nil for _, t in ipairs(path) do local from = root().Position * Vector3.new(1, 0, 1) local to = C(t.u, 0, t.v) * Vector3.new(1, 0, 1) local dir = (to - from).Unit local ok = walk(C(t.u, 0, t.v), 3, from + dir * ((if (to - from).Magnitude > 11 then 2.4 else 1.8))) local _, y = L() if not ok or y < -1 then say("fell or late at row", t.row, y) end end
	walk(V(City.HALL_END), 4) task.wait(1.5) state("hall")
end
function steps.court() go(C(0, 0, 301), 5) say("parts", count()) shot = CFrame.lookAt(C(3, 8, 299), C(-4, 12, 345)) end
function steps.courtsolve()
	local CityC = require(script.Parent.SandglassCity)
	local ask0 = 0
	-- From the top floor down, so the beam is followed as a player would.
	local order = {} for k in City.MIRRORS do table.insert(order, k) end table.sort(order, function(a, b) return City.MIRRORS[a].floor > City.MIRRORS[b].floor end)
	for _, k in order do
		local m = City.MIRRORS[k]
		local want = tonumber(string.sub(City.SOLVED, k, k))
		local u, y, v = City.node(m.floor, m.col, m.row)
		if CityC._states()[k] ~= want then
			go(C(u, y - 4.2, v - 4), 0.6)
			for _ = 1, 8 do if CityC._states()[k] == want then break end press("Turn", C(u, y - 1, v)) task.wait(0.3) end
			if CityC._states()[k] ~= want then say("mirror stuck", k, CityC._states()[k], want) end
		end
	end
	task.wait(3) state("court") go(C(-30, 15, 312), 1) shot = CFrame.lookAt(C(-30, 22, 312), C(12, 20, 350))
end
function steps.innergate() go(C(0, 0, 366), 5) shot = CFrame.lookAt(C(0, 8, 352), C(0, 8, 384)) end
function steps.rings() go(City.START.rings, 5) say("parts", count()) shot = CFrame.lookAt(C(0, 9, 398), C(0, 17, 453)) end
function steps.ringsolve() local want = City.answer(me.UserId) for k = 1, 3 do local q = City.RING_PEDESTAL[k] go(C(q[1], 0, q[2] - 3), 0.6) for _ = 1, (want[k] - 1) % 8 do press("Turn", C(q[1], 4, q[2])) task.wait(0.25) end end task.wait(5) go(City.START.rings, 1) state("rings") shot = CFrame.lookAt(C(0, 9, 398), C(0, 17, 453)) end
function steps.ringstair() go(C(0, 0, 432), 1) say("up the stair", walk(C(0, 0, 450), 5)) state("stair") press("Step through") task.wait(5) state("vault") chase = Vector3.new(0, 0, 1) say("parts", count()) end
function steps.vault() go(City.START.vault, 3) shot = CFrame.lookAt(C(-20, 11, 468), C(4, 12, 520)) end
function steps.run() for try = 1, 3 do say("try", try) if steps.runonce() then return end end end
function steps.runonce()
	local st: any = steps st.last = 0
	shot = nil go(City.PRIZE, 1) go(C(0, 0, 481), 1) press("Take it") task.wait(2.5)
	local hum = me.Character:FindFirstChildOfClass("Humanoid")
	local t0 = os.clock()
	say("walk speed", hum.WalkSpeed, "way", City.PATH_LEN)
	walk(C(14, 0, 512), 4) walk(C(39, 0, 522), 4)
	local s, jumps = 0, {}
	while os.clock() - t0 < 95 and City.PATH_LEN - s > 4 do
		local u, y, v = L()
		if u < 38 and os.clock() - t0 > 8 then say("caught at", math.floor(s), "t", math.floor(os.clock() - t0)) break end
		s = City.along(u, y - 3, v)
		local a, b, c = City.pointAt(math.min(City.PATH_LEN, s + 6))
		local d = (C(a, b, c) - root().Position) * Vector3.new(1, 0, 1)
		chase = if d.Magnitude > 0.1 then d.Unit else chase
		hum:Move(chase, false)
		for i, g in City.GAPS do local lead = g.s - s if lead < 1.6 and lead > -1 then hum.Jump = true jumps[i] = true end end
		if math.floor(s / 100) ~= math.floor(((steps :: any).last or 0) / 100) then say("run", math.floor(s), "t", math.floor(os.clock() - t0), "y", math.floor(y)) end
		;(steps :: any).last = s
		Run.RenderStepped:Wait()
	end
	say("top at", os.clock() - t0, "s", s) if City.PATH_LEN - s <= 4 then for _ = 1, 20 do hum:Move(chase, false) task.wait(0.05) end task.wait(1) state("out") return true end
	task.wait(4) return false
end
function steps.after() chase = nil shot = nil task.wait(1) state("after") say("city left", workspace:FindFirstChild("SandglassCity") == nil, "title", me:GetAttribute("Title")) end
function steps.caught() -- the sand chase from behind: takes the prize, stands in the way out
	shot = nil go(C(0, 0, 481), 1) press("Take it") task.wait(3) go(C(56, 0, 470), 12) local s = City.along(56, 0, 470) shot = CFrame.lookAt(C(56, 9, 462), C(56, 4, 500)) end
function steps.high() require(script.Parent.Detail).low = function() return false end say("high detail") end
function steps.off() shot, chase = nil, nil ops:FireServer("storm", nil) ops:FireServer("phase", nil) end
workspace:GetAttributeChangedSignal("Check"):Connect(function()
	local n = workspace:GetAttribute("Check")
	local f = steps[n]
	if not f then return end
	say("begin", n)
	local ok, err = pcall(f)
	say(if ok then "done" else "ERROR", n, err)
end)
task.spawn(function() while true do task.wait(0.5) local r = me.PlayerGui:FindFirstChild("Cartopia") r = r and r:FindFirstChild("Root") local p = r and r:FindFirstChild("Panel") if p then p:Destroy() end end end)
say("ready")
