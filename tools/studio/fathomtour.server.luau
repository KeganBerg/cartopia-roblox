--!nocheck
-- Fathom's Studio check, server side (tools/studio/fathombuild.py puts it in a throwaway build).
-- Set on the player from the SERVER:
--   FtGate  "token" : stood at the toll machine, the token in their pocket
--           "car"   : toll paid, in a car in the yard, its nose to the tunnel (then hold W)
--   FtCar   true    : in a car where they stand
--   FtMark  "gears" : all four gears found; "gate" : and the Sea Gate's switch thrown
if not game:GetService("RunService"):IsStudio() then
	return
end
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Server = game:GetService("ServerScriptService"):WaitForChild("Server")
local Fathom = require(Shared:WaitForChild("Fathom"))
local Gate = require(Shared:WaitForChild("FathomGate"))

local function mark(player, key)
	print("FT mark", key, _G.FtServer.opts.sideQuests:mark(player.UserId, key, 1))
end
local function stand(player, u, v, back)
	local x, z = Gate.toWorld(u, v)
	local at = Vector3.new(x, Gate.Y + 3.4, z)
	player:RequestStreamAroundAsync(at, 6)
	pcall(require(Server.Landscape).prepare, at)
	-- (The gate's frame: +v into the tunnel; an avatar looks to -z.)
	player.Character:PivotTo(CFrame.new(at) * CFrame.Angles(0, Gate.YAW + (if back then 0 else math.pi), 0))
end
local function car(player)
	local GetIn = require(Server.GetIn)
	local p = player.Character:GetPivot()
	local _, yaw = p:ToEulerAnglesYXZ()
	for _, model in { "stallion", "miata", "baron" } do
		local ok, why = GetIn.enter(player, nil, { model = model, color = "#e5654b", cf = CFrame.new(p.Position - Vector3.new(0, 3, 0)) * CFrame.Angles(0, yaw + math.pi, 0) })
		print("FT car", model, ok, why or "")
		if ok then
			return
		end
	end
end
local function watch(player)
	local function on(name, f)
		player:GetAttributeChangedSignal(name):Connect(function()
			local v = player:GetAttribute(name)
			if v ~= nil then
				player:SetAttribute(name, nil)
				print("FT", name, v, pcall(f, v))
			end
		end)
	end
	on("FtGate", function(what)
		mark(player, Fathom.SEEN)
		mark(player, Fathom.TOKEN)
		if what == "car" then
			mark(player, Fathom.PAID)
			stand(player, 0, -22)
			task.wait(4) -- (the shutter)
			car(player)
		else
			stand(player, Gate.MACHINE.u, Gate.MACHINE.v - 6)
		end
	end)
	on("FtMark", function(what)
		for _, id in Fathom.GEARS do
			mark(player, Fathom.gearKey(id))
		end
		for k = 1, 3 do
			mark(player, Fathom.LAMP .. k)
		end
		if what == "gate" then
			mark(player, Fathom.SWITCH)
		end
	end)
	on("FtCar", function()
		car(player)
	end)
end
Players.PlayerAdded:Connect(watch)
for _, p in Players:GetPlayers() do
	watch(p)
end
print("FT server ready")
