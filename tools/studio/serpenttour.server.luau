--!nocheck
-- The jungle temple's Studio check, server side (tools/studio/serpentbuild.py puts it in a throwaway
-- build). Set these on the player from the SERVER:
--   StStop  gate | ledge | camp | river | mouth | top | glade : stand there
--   StDone  a number: the first so many rooms are done (8: the drive out too)
if not game:GetService("RunService"):IsStudio() then
	return
end
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Valley = require(Shared:WaitForChild("LostValley"))
local Places = require(Shared:WaitForChild("ValleyPlaces"))
local Serpent = require(Shared:WaitForChild("Serpent"))

local warp = Places.warpSpot()
local STOPS = {
	gate = { Vector3.new(-5640, Valley.GATE_Y, 5640), Vector3.new(-5700, Valley.GATE_Y, 5700) },
	ledge = { Vector3.new(-6152, Valley.LEDGE_Y, 6162), Vector3.new(-6840, Valley.LEDGE_Y, 6790) },
	camp = { Vector3.new(warp.x, warp.y, warp.z), Vector3.new(warp.lx, warp.y, warp.lz) },
	river = { Vector3.new(Places.BEACH_LAND.x, Places.BEACH_LAND.y, Places.BEACH_LAND.z), Vector3.new(-6594, 11, 6901) },
	mouth = { Vector3.new(Places.MOUTH_OUT.x, Places.MOUTH_OUT.y, Places.MOUTH_OUT.z), Vector3.new(-6594, Places.MOUTH_OUT.y, 6901) },
	glade = { Vector3.new(Valley.GLADE.x, Valley.FLOOR_Y, Valley.GLADE.z), Vector3.new(-6840, Valley.FLOOR_Y, 6790) },
}
local function watch(player)
	player:GetAttributeChangedSignal("StStop"):Connect(function()
		local s = STOPS[player:GetAttribute("StStop")]
		local c = player.Character
		if s and c then
			player:RequestStreamAroundAsync(s[1], 8)
			c:PivotTo(CFrame.lookAt(s[1], s[2]) + Vector3.new(0, 4, 0))
			print("STOUR at", player:GetAttribute("StStop"))
		end
	end)
	player:GetAttributeChangedSignal("StDone"):Connect(function()
		local n = player:GetAttribute("StDone") or 0
		local live = _G.StLive
		for k, r in Serpent.ROOMS do
			if k <= n then
				live.opts.sideQuests:mark(player.UserId, Serpent.key(r.id), 1)
			end
		end
		if n > #Serpent.ROOMS then
			live.opts.sideQuests:mark(player.UserId, Serpent.OUT_KEY, 1)
		end
		player:SetAttribute("Serpent", Serpent.encode(live:state(player.UserId)))
		print("STOUR done", player:GetAttribute("Serpent"))
	end)
end
Players.PlayerAdded:Connect(watch)
for _, p in Players:GetPlayers() do
	watch(p)
end
print("STOUR server ready")
