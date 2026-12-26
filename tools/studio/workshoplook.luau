-- Every Sparkplug Customs body up close (Workshop.BODIES), painted as the game paints them, in a
-- line-up on a floor of its own high over the Hub. Run in the SERVER context of a Studio Play Solo
-- on a local build, once the town has loaded; it prints "[workshoplook] ready" with how many pieces
-- are still stand-in boxes (0 when every mesh arrived). Then run workshoplook-cam.luau in the
-- CLIENT context for the views and the builder. Close Studio without saving.
--
-- 11 columns (the bodies), 4 rows: each row another two-tone, hood, front, back, roof and finish.
local RS = game:GetService("ReplicatedStorage")
local Shared = RS:WaitForChild("Shared")
local W = require(Shared.Workshop)
local CustomCars = require(Shared.CustomCars)
local Builder = require(Shared.Models.Builder)
local Paint = require(Shared.Models.Paint)
-- (The server draws no custom cars of its own, so it hasn't been given the drawings: hand them over.)
CustomCars.install(require(Shared.Game.data), require(Shared.Models.Catalog))
local Y = 1500
local old = workspace:FindFirstChild("WorkshopLook")
if old then
	old:Destroy()
end
local root = Instance.new("Model")
root.Name = "WorkshopLook"
root.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
local floor = Instance.new("Part")
floor.Anchored = true
floor.Size = Vector3.new(360, 1, 140)
floor.Position = Vector3.new(150, Y - 0.5, -30)
floor.Color = Color3.fromHex("#8d939c")
floor.Material = Enum.Material.SmoothPlastic
floor.Parent = root
local HOODS = { "engine", "scoop", "vents", "flat" }
local FINISH = { "gloss", "gloss", "chrome", "matte" }
local missing, failed = 0, {}
for i, body in W.BODIES do
	for j = 1, 4 do
		local b = W.starter()
		b.body = body.id
		b.roof = body.roofs[(j - 1) % 3 + 1]
		b.front = body.fronts[(j - 1) % #body.fronts + 1]
		b.back = W.BACKS[(j - 1) % #W.BACKS + 1].id
		b.hood = HOODS[j]
		b.tone = W.TONES[j + 1].id
		b.color = W.COLORS[(i - 1) % #W.COLORS + 1]
		b.color2 = if b.color == "#fafafa" then "#212121" else "#fafafa"
		if j == 2 and b.color ~= "#212121" then
			b.color2 = "#212121"
		end
		local base = W.base(b)
		Builder.loadCar(base, 10)
		Builder.loadFor(base, 20)
		local name = CustomCars.preview(b)
		if name then
			Builder.forget(name)
		end
		local m = name and Builder.build(name)
		if not m then
			table.insert(failed, base)
			continue
		end
		Paint.apply(m, { color = b.color, finish = FINISH[j] }, nil)
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") and d:GetAttribute("Mesh") then
				missing += 1
			end
		end
		m.Name = `{body.id}{j}`
		m:PivotTo(CFrame.new((i - 1) * 30, Y, (j - 1) * -26))
		m.Parent = root
	end
end
root.Parent = workspace
print(`[workshoplook] ready: {#root:GetChildren() - 1} cars, {missing} stand-in boxes, not drawn: {table.concat(failed, " ")}`)
