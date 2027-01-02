--!nocheck
-- Films players waving, cheering and sitting down (shared/AvatarEmote), for film.mjs to draw, and checks it on
-- small, normal and tall bodies: feet stay on the floor as they sit, hands on their knees, nothing jumps, and it
-- all comes back.
--
--   lune run tools/emulate/emote.luau build/place.rbxl [build/emote.json]

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame
local Emu = require("./roblox")
local Gui = require("./gui")
local Body = require("./r15run")

local place, out = process.args[1], process.args[2]
local emu = Emu.load(place)
local game = emu.game
local Emote = emu.require(game:GetService("ReplicatedStorage").Shared.AvatarEmote)
local Motion = emu.require(game:GetService("StarterPlayer").StarterPlayerScripts.Client.AvatarMotion)
local DT = 1 / 60
local A = CFrame.Angles
local folder = Instance.new("Folder")
folder.Parent = game.Workspace

local function make(s, slim)
	local p = Body.new(s, folder, slim)
	p.emote = Emote.new()
	p.legs = Motion._legs(p.m, p.body.thigh, p.body.shin)
	return p
end
local function step(p, root, speed)
	Emote.step(p.emote, DT)
	Body.step(p, root, speed or 0, false, DT, function(pose)
		if p.emote.what then
			local to, share = Emote.pose(p.emote, p.legs)
			for n, c in to do
				pose[n] = (pose[n] or CFrame.new()):Lerp(c, share)
			end
			if p.emote.what == "sit" then
				for n, c in Motion.rest(p.m) do
					pose[n] = (pose[n] or CFrame.new()):Lerp(c, Emote.on(p.emote))
				end
			end
		end
	end)
end

for _, size in { 0.7, 1, 1.35, -1 } do -- (-1: a slim body)
	local s = math.abs(size)
	for _, what in Emote.LIST do
		local p = make(s, size < 0)
		local root = CFrame.new(0, p.stand, 0)
		step(p, root)
		local foot, head = p.m.LeftFoot.CFrame.Position.Y, p.m.Head.CFrame.Position
		local home = head
		local low, high, fast, lowest = 0, 0, 0, math.huge
		Emote.begin(p.emote, what)
		for f = 1, 60 * 6 do
			if f == 60 * 5 then
				Emote.stop(p.emote)
			end
			step(p, root)
			for _, n in { "LeftFoot", "RightFoot" } do
				local y = p.m[n].CFrame.Position.Y - foot
				low, high = math.min(low, y), math.max(high, y)
			end
			for _, n in { "LowerTorso" } do
				lowest = math.min(lowest, p.m[n].CFrame.Position.Y - p.m[n].Size.Y / 2)
			end
			local h = p.m.Head.CFrame.Position
			fast = math.max(fast, (h - head).Magnitude / DT)
			head = h
			if what == "sit" and f == 200 then
				for _, e in { "Left", "Right" } do
					local knee = (p.m[e .. "LowerLeg"].CFrame * CFrame.new(p.m[e .. "LowerLeg"][e .. "KneeRigAttachment"].Position)).Position
					local d = (p.m[e .. "Hand"].CFrame.Position - knee).Magnitude
					local hand, low = p.m[e .. "Hand"], p.m[e .. "LowerLeg"]
					-- (On the front of the leg, at the knee or a little down it; and well below the chin.)
					local on = low.CFrame:PointToObjectSpace(hand.CFrame.Position)
					local off = math.abs(-on.Z - low.Size.Z / 2)
					local chin = p.m.Head.CFrame.Position.Y - p.m.Head.Size.Y / 2
					print(string.format("  %s hand %.2f from the knee, %.2f off the leg, %.2f under the chin", e, d, off, chin - hand.CFrame.Position.Y))
					assert(off < 0.4 * s and math.abs(on.X) < low.Size.X / 2 and math.abs(on.Y) < low.Size.Y / 2 + 0.1, `size {size}: a hand isn't on its leg ({on})`)
					assert(chin - hand.CFrame.Position.Y > 0.6 * s, `size {size}: hands up under the chin`)
				end
			end
		end
		print(string.format("size %.2f %s: feet %.2f to %.2f, hips down to %.2f, head at most %.1f studs a second", s, what, low, high, lowest, fast))
		assert(low > -0.04 * (p.body.thigh + p.body.shin), "a foot went through the floor")
		assert(what == "cheer" or high < 0.08 * s, "a foot came off the floor")
		assert(lowest > -0.06 * s, "sat through the floor")
		assert(fast < 7 * (p.body.thigh + p.body.shin), "the head jumps")
		assert(p.emote.what == nil and (head - home).Magnitude < 0.02 * s, "doesn't come back")
		p.m:Destroy()
	end
end
print("checks ok")
if not out then
	return
end
local floor = Instance.new("Part")
floor.Size, floor.CFrame, floor.Color = Vector3.new(20, 0.1, 9), CFrame.new(0, -0.05, 0), roblox.Color3.fromHex("#9a958c")
floor.Parent = folder
local people = {}
for i, what in Emote.LIST do
	people[i] = { p = make(1, process.env.SLIM ~= nil), x = (2 - i) * 5.5, what = what }
end
local order, parts, frames = {}, {}, {}
for _, d in folder:GetDescendants() do
	if d:IsA("BasePart") then
		table.insert(order, d)
		table.insert(parts, Gui.partOf(d))
	end
end
for f = 1, 6 * 60 do
	for i, q in people do
		if f == 24 then
			Emote.begin(q.p.emote, q.what)
		elseif (f == 200 and q.what ~= "sit") then
			Emote.begin(q.p.emote, q.what)
		elseif f == 290 and q.what == "sit" then
			Emote.stop(q.p.emote)
		end
		step(q.p, CFrame.new(q.x, q.p.stand, 0) * A(0, math.pi, 0))
	end
	local row = {}
	for i, d in order do
		local c = { d.CFrame:GetComponents() }
		for j = 1, 12 do
			row[(i - 1) * 12 + j] = math.round(c[j] * 10000) / 10000
		end
	end
	frames[f] = row
end
fs.writeFile(out, serde.encode("json", { fps = 60, parts = parts, frames = frames, width = 24 }))
print(`filmed {#frames} frames`)
