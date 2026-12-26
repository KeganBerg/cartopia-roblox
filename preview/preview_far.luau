-- Client-side preview of PR 938's far-copy changes in a LOCAL build (whose committed models are the
-- last publish's): recolours the far copy's parts as the new export will, and presses the far land
-- round the desert as the new export will (approximated per part). Run once Horizon is drawn.
local MAP = {
	["#dfe8ee"] = "#d3dce3",
	["#a09a91"] = "#79746c",
	["#8a9097"] = "#84898f",
	["#d6d2c8"] = "#cbc8be",
	["#a4a6ab"] = "#66676a",
	["#868a90"] = "#535659",
	["#c9b98a"] = "#af9f6f",
	["#6b5038"] = "#533c27",
	["#d9c9a0"] = "#dfcb98",
	["#f4f7fa"] = "#f4f7fa",
	["#b25d3a"] = "#b75127",
	["#d6a874"] = "#d9a367",
	["#efe9dc"] = "#efe9dc",
	["#8fc8e8"] = "#8fc8e8",
	["#c0c1c0"] = "#a6a8a7",
	["#c2c7cd"] = "#9ca2a6",
	["#a2a09e"] = "#6f6d6b",
	["#cccfd3"] = "#adafb2",
	["#eaf0f4"] = "#e4eaee",
	["#cac8c6"] = "#b7b5b3",
	["#dcd9c7"] = "#d9d4bd",
	["#b4c9c4"] = "#b7cac0",
	["#b5bcc3"] = "#abb3b9",
	["#dbdddb"] = "#cfd2d0",
	["#d4d1bc"] = "#c1bea9",
	["#867565"] = "#66584a",
	["#b0a499"] = "#a49991",
	["#b5a98e"] = "#94896d",
	["#c6936d"] = "#cb8e5f",
	["#c48357"] = "#c87a47",
	["#d8b98a"] = "#dcb77f",
	["#ab8273"] = "#8e5c49",
	["#c9a394"] = "#c59785",
	["#b2ad9c"] = "#b1aa93",
}
local function key(c: Color3): string
	return string.format("#%02x%02x%02x", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
end
local SQ = math.sqrt(0.5)
-- shared/Desert BOX in its frame (u = (x - z) / sqrt 2, v = (x + z) / sqrt 2), studs.
local Desert = require(game.ReplicatedStorage.Shared.Desert)
local B = Desert.BOX
local recoloured, pressed = 0, 0
for _, m in workspace:GetChildren() do
	if m:IsA("Model") and (m:FindFirstChild("FarTrees") or m.Name:find("horizon")) then
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") and not p:IsDescendantOf(m:FindFirstChild("FarTrees") or Instance.new("Folder")) then
				local new = MAP[key(p.Color)]
				if new then
					p.Color = Color3.fromHex(new)
					recoloured += 1
				end
				-- Desert press: only big ground pieces of the web far land (not the countryside copy, already level there).
				local pos = p.Position
				local u, v = (pos.X - pos.Z) * SQ, (pos.X + pos.Z) * SQ
				local d = math.sqrt(math.max(B.u0 - u, 0, u - B.u1) ^ 2 + math.max(B.v0 - v, 0, v - B.v1) ^ 2) / 10
				if not new and d < 700 and p.Size.Y > 40 and math.max(math.abs(pos.X), math.abs(pos.Z)) > 6400 then
					local ease = function(t) return t * t * (3 - 2 * t) end
					local k = if d < 80 then 0.08 * ease(d / 80) else 0.08 + 0.92 * ease((d - 80) / 620)
					local to = -30
					local top, bot = pos.Y + p.Size.Y / 2, pos.Y - p.Size.Y / 2
					local nt, nb = to + (top - to) * k, if bot > to then to + (bot - to) * k else bot
					if nt < top - 1 then
						p.Size = Vector3.new(p.Size.X, math.max(nt - nb, 0.2), p.Size.Z)
						p.CFrame = p.CFrame - Vector3.new(0, pos.Y - (nt + nb) / 2, 0)
						pressed += 1
					end
				end
			end
		end
	end
end
print("PREVIEW_FAR recoloured", recoloured, "pressed", pressed)
