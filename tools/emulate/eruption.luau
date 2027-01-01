--!nocheck
-- Mount Ember at any moment (client/EruptionShow, shared/EruptionKit): every part and running emitter
-- written to a scene, for a preview.
--   lune run tools/emulate/eruption.luau build/place.rbxl <out.json> <unix> [eye d]   (LOW=1: as a phone)
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Instance, Vector3 = roblox.Instance, roblox.Vector3

pcall(roblox.implementMethod, "ParticleEmitter", "Emit", function() end)
local emu = Emu.load(process.args[1])
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
player.UserId = 1
game:GetService("Players").LocalPlayer = player
player:SetAttribute("OnIsland", true)
if process.env.LOW then
	player:SetAttribute("Graphics", "saver") -- as a phone draws it
end
Emu.fakeMeshPacks(emu)
local remotes = Instance.new("Folder")
remotes.Name = "Cartopia"
for _, n in { "Act", "Race", "Crate", "Arcade", "Meshes", "Social", "WebLink" } do
	local r = Instance.new("RemoteFunction")
	r.Name = n
	r.Parent = remotes
end
for _, n in { "Town", "Kart", "LevelPicture" } do
	local r = Instance.new("RemoteEvent")
	r.Name = n
	r.Parent = remotes
end
remotes.Parent = RS
local Eruption = emu.require(RS.Shared.Eruption)
local Island = emu.require(RS.Shared.Island)
local Flow = { names = Emu.lavaPictures(emu) }
function Flow.picture(b): string
	return Flow.names[tonumber(string.match(b.Texture, "%d+$"))] or b.Texture
end
local Show = emu.require(Client.EruptionShow)
local V = Island.VOLCANO
local unix = tonumber(process.args[3])
local x, y, z = Eruption.at(tonumber(process.args[4] or "0"))
local folder = Show.build(game.Workspace)
-- (Tavi and her needle.)
local Lava = emu.require(Client.Eruption)
Lava._clock(function()
	return unix
end)
Lava._build()
local lava = game.Workspace:FindFirstChild("LavaRun")
Lava._stepDesk(unix, Vector3.new(x, y, z))
for i = 20, 0, -1 do
	Show.step(unix - i / 30, Vector3.new(x, y, z), true)
end
local out, fx, ribbons, lights = {}, {}, {}, {}
local all = folder:GetDescendants()
for _, p in if lava then lava:GetDescendants() else {} do
	table.insert(all, p)
end
for _, p in all do
	if p:IsA("BasePart") and p.CFrame.Position.Y > -1000 then
		if p.Transparency < 1 then
			local shape = if p:FindFirstChildOfClass("SpecialMesh") then "Egg" else p.Shape.Name
			table.insert(out, { n = p.Name, s = shape, m = p.Material.Name, c = "#" .. p.Color:ToHex(), t = p.Transparency, size = { p.Size.X, p.Size.Y, p.Size.Z }, cf = { p.CFrame:GetComponents() } })
		end
		for _, e in p:GetChildren() do
			if e:IsA("PointLight") and e.Enabled then
				table.insert(lights, { at = { p.CFrame.Position.X - V.x, p.CFrame.Position.Y, p.CFrame.Position.Z - V.z }, c = "#" .. e.Color:ToHex(), b = e.Brightness, r = e.Range })
			elseif e:IsA("Decal") then
				table.insert(ribbons, { pic = "lavalake", size = p.Size.X, clear = e.Transparency, cf = { (p.CFrame - Vector3.new(V.x, 0, V.z)):GetComponents() } })
			elseif e:IsA("Beam") and e.Enabled then
				local a, b = p.CFrame * e.Attachment0.CFrame, p.CFrame * e.Attachment1.CFrame
				local off = Vector3.new(V.x, 0, V.z)
				table.insert(ribbons, { pic = Flow.picture(e), w = e.Width0, n = e.Segments, tiles = e.TextureLength, off = e:GetAttribute("Offset") or 0, c = "#" .. e.Color.Keypoints[1].Value:ToHex(), lit = e.LightInfluence, k = e.CurveSize0, a = { (a - off):GetComponents() }, b = { (b - off):GetComponents() } })
			end
			if e:IsA("ParticleEmitter") and e.Enabled then
				local s, cl = e.Size.Keypoints, e.Color.Keypoints
				table.insert(fx, { n = e.Name, at = { p.CFrame.Position.X - V.x, p.CFrame.Position.Y, p.CFrame.Position.Z - V.z }, area = { p.Size.X, p.Size.Z }, tex = e.Texture, rate = e.Rate, life = { e.Lifetime.Min, e.Lifetime.Max }, speed = { e.Speed.Min, e.Speed.Max }, spread = e.SpreadAngle.X, pull = { e.Acceleration.X, e.Acceleration.Y, e.Acceleration.Z }, drag = e.Drag, size = { s[1].Value, s[#s].Value }, clear = { e.Transparency.Keypoints[2].Value, e.Transparency.Keypoints[3].Value }, c = { "#" .. cl[1].Value:ToHex(), "#" .. cl[#cl].Value:ToHex() }, light = e.LightEmission })
			end
		end
	end
end
for _, p in out do
	p.cf[1] -= V.x
	p.cf[3] -= V.z
end
fs.writeFile(process.args[2], serde.encode("json", { parts = out, fx = fx, ribbons = ribbons, lights = lights }))
local st = Eruption.state(unix)
print(#ribbons, "ribbons", #lights, "lights", #out, "parts", #fx, "emitters", st.phase, st.t, st.wave)
