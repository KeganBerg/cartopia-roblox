--!nocheck
-- What posing townspeople costs (client/TownLife draw): microseconds a person a frame, near and far,
-- and how many parts each moves. A comparison between two builds, not Roblox's own speed.
--
--   lune run tools/emulate/posecost.luau build/place.rbxl
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Instance, Vector3 = roblox.Instance, roblox.Vector3
local emu = Emu.load(process.args[1])
local TownLife = emu.require(emu.game:GetService("StarterPlayer").StarterPlayerScripts.Client.TownLife)
local folder = Instance.new("Folder")
folder.Parent = emu.game.Workspace
for _, style in { "human", "blocky" } do
	for _, state in { "walk", "linger" } do
		local people = {}
		for i = 1, 20 do
			local p = TownLife._person(`p{i * 7919}`, "1", { 0, 0 })
			p.look.body = style
			p.type, p.state, p.sit = "walker", state, false
			p.fig = TownLife._figure(p, folder)
			p.pos = { i * 0.3, 0 }
			people[i] = p
		end
		for _, far in { 20, 150, 400 } do
			local n, moved, t0 = 0, 0, os.clock()
			for f = 1, 100 do
				local list, cfs = {}, {}
				for _, p in people do
					p.stride += 0.1
					TownLife._draw(Vector3.zero, p, f / 60, Vector3.new(0, 5, far), list, cfs)
					n += 1
				end
				moved += #list
			end
			print(string.format("%s %s at %d studs: %.0f us, %.1f parts", style, state, far, (os.clock() - t0) / n * 1e6, moved / n))
		end
	end
end
