--!nocheck
-- Canary Deep's Studio check, on the player's screen (see minetour.server.luau). Set on the player:
--   MnBot   true : the cart (or the car) is driven for you: it brakes, hops and throws the switches as
--                  a player would, finds the page and digs every vein; its beams and forks too
--   MnCam   "x,y,z x,y,z" : look from the first to the second; "" gives the camera back
--   MnRush  true : off on a Gem Rush, standing at its board (MnCamp there first)
--   MnGoHome true: up the lift to their home
-- and MNLOG prints every two seconds where they are and how far they've got.
if not game:GetService("RunService"):IsStudio() then
	return
end
local RunService = game:GetService("RunService")
local player = game:GetService("Players").LocalPlayer
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Mine = require(Shared:WaitForChild("Mine"))
local Track = require(Shared:WaitForChild("MineTrack"))
local Client = script.Parent:WaitForChild("Client")
local Cart = require(Client:WaitForChild("MineCart"))
local Room = require(Client:WaitForChild("Mine"))
local Cards = require(Client:WaitForChild("Popups"):WaitForChild("MineCards"))
local cam = nil
player:GetAttributeChangedSignal("MnCam"):Connect(function()
	local t = {}
	for n in string.gmatch(tostring(player:GetAttribute("MnCam") or ""), "-?[%d%.]+") do
		table.insert(t, tonumber(n))
	end
	cam = if #t == 6 then CFrame.lookAt(Vector3.new(t[1], t[2], t[3]), Vector3.new(t[4], t[5], t[6])) else nil
end)
RunService:BindToRenderStep("MnCam", 5000, function()
	if cam then
		workspace.CurrentCamera.CFrame = cam
	end
end)

-- (Kegan may see the window: it says what it is.)
local tag = Instance.new("ScreenGui")
tag.Name, tag.DisplayOrder, tag.IgnoreGuiInset, tag.ResetOnSpawn = "TestBuild", 9999, true, false
local words = Instance.new("TextLabel")
words.Text, words.TextSize, words.Font = "TEST BUILD", 14, Enum.Font.GothamBold
words.TextColor3, words.BackgroundColor3 = Color3.new(1, 1, 1), Color3.fromRGB(200, 30, 40)
words.AnchorPoint, words.Position, words.Size = Vector2.new(0, 0.5), UDim2.new(0, 0, 0.6, 0), UDim2.fromOffset(110, 18)
words.Parent = tag
tag.Parent = player:WaitForChild("PlayerGui")

-- What the server's run-through asks for (MnDo), a step at a time.
local function button(...)
	for _, b in _G.MnButtons or {} do
		for _, name in { ... } do
			if string.lower(b.text) == string.lower(name) then
				_G.MnButtons = nil
				b.go()
				return true
			end
		end
	end
	return false
end
local DO = {
	-- (On foot, not over the town: the mine's drawn almost black from up there.)
	walk = function()
		require(Client:WaitForChild("TownCamera")).setWalking(true, true)
	end,
	home = function()
		Room.home()
	end,
	go = function(id)
		Room.go(id)
	end,
	climb = function()
		Room.ask("climb")
	end,
	rushcard = function()
		require(Client:WaitForChild("GemRush")).open()
	end,
	ride = function()
		return button("Ride")
	end,
	-- (Whatever card is up: its CLAIM, AWESOME, NICE or OK.)
	shut = function()
		local f = _G.MnShut
		_G.MnShut = nil
		if f then
			f()
			return "prize"
		end
		return button("OK", "Nice!", "Close", "Continue")
	end,
	-- In front of a piece hung on the wall at home.
	wall = function(name)
		local here = player.Character:GetPivot().Position
		local best, far = nil, 200
		for _, p in workspace:GetDescendants() do
			if p.Name == name and p:IsA("BasePart") and (p.Position - here).Magnitude < far then
				best, far = p, (p.Position - here).Magnitude
			end
		end
		if best then
			-- (Rods lie turned a quarter: the thin way through it is the way it faces.)
			local s, cf = best.Size, best.CFrame
			local out = if s.X < s.Z and s.X < s.Y then cf.RightVector else cf.LookVector
			if out:Dot(here - best.Position) < 0 then
				out = -out
			end
			cam = CFrame.lookAt(best.Position + out * 9 + Vector3.new(1.5, 0.6, 1.5), best.Position)
		end
		return best and tostring(best.Position)
	end,
}
player:GetAttributeChangedSignal("MnDo"):Connect(function()
	local what, arg = string.match(tostring(player:GetAttribute("MnDo") or ""), "^(%w+) ?(%w*)#%d+$")
	if what then
		print("MN DO", what, arg, pcall(DO[what], arg))
	end
end)
player:GetAttributeChangedSignal("MnRush"):Connect(function()
	if player:GetAttribute("MnRush") then
		Room.ask("rush")
	end
end)
player:GetAttributeChangedSignal("MnGoHome"):Connect(function()
	if player:GetAttribute("MnGoHome") then
		print("MN home", require(Client:WaitForChild("HomeFurnish")).goHome())
	end
end)

local braking = false
local cardAt = nil
local function brake(on)
	if braking ~= on then
		braking = on
		Cart.press("brake", on)
	end
end
RunService.Heartbeat:Connect(function()
	local r = Room.ride()
	local id = Room.room()
	if not player:GetAttribute("MnBot") or not r or not Cart.active() or r.mode ~= "ride" or not r.g.edges[r.edge] then
		return
	elseif Cards.showing() then
		brake(false)
		-- (A page found: read for a moment, then put away.)
		cardAt = cardAt or os.clock()
		if os.clock() - cardAt > 3 then
			cardAt = nil
			button("Keep it")
		end
		return
	end
	local e = r.g.edges[r.edge]
	local slow = false
	if e.L then
		local want = "L"
		local s = Room.state()
		for w, name in { L = e.L, R = e.R } do
			local to = r.g.edges[name]
			if to.stop == "dead" then
				want = if s.pages[id] then (if w == "L" then "R" else "L") else w
			elseif to.stop == "fall" then
				want = if w == "L" then "R" else "L"
			end
		end
		if r.pick ~= want then
			local side = if want == "L" then "left" else "right"
			Cart.press(side, true)
			Cart.press(side, false)
		end
	end
	for _, s in (r.glints and r.glints[r.edge]) or {} do
		if s - r.s > -1 and s - r.s < r.v * 0.12 and r.h <= 0 then
			Cart.press("hop", true)
		end
	end
	for _, q in e.things do
		local d = q.s - r.s
		if q.k == "gap" and d > -1 and d < r.v * 0.12 and r.h <= 0 then
			Cart.press("hop", true)
		elseif q.k == "hammer" or q.k == "wheel" then
			local f = d - 4.5
			if f > -1 and f < r.v * r.v / 100 + r.v * 0.15 + 4 then
				local _, safe = Track.stamp(q, r.t)
				slow = slow or (not safe and not (f < 3 and r.v > 8))
			end
		elseif q.k == "bend" then
			slow = slow or (d < 26 and r.s < q.e and r.v > q.max - 3)
		elseif q.k == "vein" and not r.got[q.id] then
			slow = slow or (d < 12 and r.s < q.e and r.v > 4)
		elseif q.k == "split" and d > 0 and d < 100 and r.pick ~= r.split[q.id] then
			Cart.press(if r.split[q.id] == "L" then "left" else "right", true)
		end
	end
	brake(slow)
end)

local frames, worst, since = 0, 0, os.clock()
RunService.RenderStepped:Connect(function(dt)
	frames += 1
	worst = math.max(worst, dt)
	local gone = os.clock() - since
	local c = player.Character
	if gone < 2 or not c then
		return
	end
	local p = c:GetPivot().Position
	local r = Room.ride()
	print(string.format("MNLOG at %.0f,%.0f,%.0f room=%s line=%s quest=%s fps=%.0f worst=%.0fms", p.X, p.Y, p.Z, tostring(Room.room()), if r then string.format("%s@%.0f %s", r.edge, r.s, r.mode) else "-", tostring(player:GetAttribute("CanaryDeep")), frames / gone, worst * 1000))
	frames, worst, since = 0, 0, os.clock()
end)
-- (Ready once the loading screen has lifted.)
task.spawn(function()
	while player:GetAttribute("CoverLifted") ~= true and time() < 90 do
		task.wait(0.5)
	end
	print("MN client ready")
	game:GetService("ReplicatedStorage"):WaitForChild("MnTell"):FireServer()
end)
