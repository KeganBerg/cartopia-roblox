--!strict
-- The picture of a prize part, the exact thing the player gets (Kegan's rule, 2026-12-14: show
-- the item, not a generic symbol): the game's own baked coin/gem/parts/fuel art (Icons.picture),
-- the Crate Depot's crate, a glowing potion, or the emoji. (Roblox has no 🪙.)
-- Used by Daily Rewards (Panels/Login) and the Advent Calendar's gift card (Panels/Advent).
-- kind: "coin", "bigcoin", "bucks", "parts", "fuel", "crate:<id>", "potion:<id>", "aura:<id>"
-- (the aura's own turning orb), "title" (a purple title badge round the emoji), or anything else
-- for the plain emoji `icon`.

local Ui = require(script.Parent.Ui)
local Icons = require(script.Parent.Icons) :: any
local Crates = require(script.Parent.Crates) :: any
local Motion = require(script.Parent.Motion)
local CrateScene = require(script.Parent.CrateScene) :: any
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local crates = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game"):WaitForChild("crates")) :: any
local Pictures = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Pictures")) :: any

local RewardPic = {}

local INK = Color3.fromHex("#14213d")

-- Potion glows (shared/RollOdds potion ids).
local POTION_GLOW = { lucky = "#3ddc84", super = "#b06bff", mega = "#ff4fa3", miracle = "#ffd23f" }

-- The Crate Depot's own 3D crate (CrateScene.showpiece, the same model as the depot and the town
-- squares' carousel) in a ViewportFrame filling `holder`, turning slowly (Kegan, 2026-12-14: "the
-- actual model of the crate spinning", not a flat picture). Nil if that crate isn't known.
function RewardPic.crate3d(holder: GuiObject, id: string, z: number): ViewportFrame?
	local def = crates.crateDef(id)
	if not def then
		return nil
	end
	local ok, vf = pcall(function()
		local view = Ui.new("ViewportFrame", {
			Name = "Crate3D",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			ZIndex = z,
			Ambient = Color3.fromRGB(150, 150, 165),
			LightColor = Color3.fromRGB(255, 250, 240),
			LightDirection = Vector3.new(-0.6, -1, -0.8),
			Parent = holder,
		}) :: ViewportFrame
		local world = Instance.new("WorldModel")
		world.Parent = view
		local show = CrateScene.showpiece(world, def)
		show.pose(CFrame.new(), 1, 0)
		-- Frame it by its own size: the crate's middle, seen from a little above, filling the picture.
		local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
		for _, d in world:GetDescendants() do
			if d:IsA("BasePart") and d.Transparency < 1 then
				local half = d.Size / 2
				for _, sx in { -1, 1 } do
					for _, sy in { -1, 1 } do
						for _, sz in { -1, 1 } do
							local c = d.CFrame * Vector3.new(half.X * sx, half.Y * sy, half.Z * sz)
							lo = lo:Min(c)
							hi = hi:Max(c)
						end
					end
				end
			end
		end
		if lo.X > hi.X then
			lo, hi = Vector3.new(-3, 0, -3), Vector3.new(3, 6, 3)
		end
		local mid = (lo + hi) / 2
		-- Its widest turn: the box's diagonal across, so no corner leaves the picture as it spins.
		local reach = (hi - lo).Magnitude / 2
		local cam = Instance.new("Camera")
		cam.FieldOfView = 30
		cam.Parent = view
		view.CurrentCamera = cam
		local dist = reach / math.tan(math.rad(15)) * 0.86
		local function place(a: number)
			local eye = mid + Vector3.new(math.sin(a), 0.42, math.cos(a)).Unit * dist
			cam.CFrame = CFrame.lookAt(eye, mid)
		end
		place(0.6)
		Motion.loop(view, function(t: number)
			place(0.6 + t * 0.9)
		end)
		return view
	end)
	if not ok then
		warn(vf)
		for _, c in holder:GetChildren() do
			if c.Name == "Crate3D" then
				c:Destroy()
			end
		end
		return nil
	end
	return vf
end

-- A part's picture, size px square, centred on `at`: the game's own baked coin/gem/parts/fuel art
-- (Icons.picture), the Crate Depot's crate, a glowing potion, or the emoji. (Roblox has no 🪙.)
function RewardPic.draw(kind: string, icon: string, parent: Instance, size: number, at: UDim2, z: number): GuiObject
	local holder = Ui.new("Frame", { Name = "Pic", AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, ZIndex = z, Parent = parent })
	local base = string.match(kind, "^(%a+)")
	local id = string.match(kind, ":(%a+)$")
	if kind == "coin" or kind == "bucks" or kind == "parts" or kind == "fuel" then
		local img = Icons.picture(kind, holder, size)
		img.Position = UDim2.fromScale(0, 0)
		for _, d in (img :: Instance):GetDescendants() do
			if d:IsA("GuiObject") then
				d.ZIndex = z
			end
		end
		img.ZIndex = z
	elseif kind == "bigcoin" then
		-- A stack: three baked coins, fanned.
		for i, off in { { -0.22, 0.12 }, { 0.22, 0.12 }, { 0, -0.1 } } do
			local c = Icons.picture("coin", holder, math.floor(size * 0.72))
			c.AnchorPoint = Vector2.new(0.5, 0.5)
			c.Position = UDim2.fromScale(0.5 + off[1], 0.5 + off[2])
			c.ZIndex = z + i
		end
	elseif base == "crate" and id and RewardPic.crate3d(holder, id, z) then
		-- (The real crate, turning: RewardPic.crate3d.)
	elseif base == "crate" and id then
		local w = math.floor(size * 0.86)
		local crate = Crates.crateIcon(holder, id, w, math.floor(w * 0.8), { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.55) })
		if crate then
			for _, d in crate:GetDescendants() do
				if d:IsA("GuiObject") then
					d.ZIndex = z + 1
				end
			end
			crate.ZIndex = z
		else
			Ui.text({ Text = icon, TextSize = size * 0.9, Size = UDim2.fromScale(1, 1), ZIndex = z, Parent = holder })
		end
	elseif base == "aura" and id then
		-- The aura's orb: a disc in its own colours whose light turns, its picture in the middle.
		local Auras = require(script.Parent.Auras) :: any
		local look = Auras.LOOKS[id]
		local colors = if look then look.colors else { "#ffffff" }
		Ui.new("Frame", { Name = "Halo", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1.12, 1.12), BackgroundColor3 = Color3.fromHex(colors[#colors]), BackgroundTransparency = 0.7, ZIndex = z, Parent = holder }, { Ui.round() })
		local core = Ui.new("Frame", { Name = "Core", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.92, 0.92), BackgroundColor3 = Ui.WHITE, ZIndex = z + 1, Parent = holder }, {
			Ui.round(),
			Ui.stroke(3, INK),
		})
		local grad = Ui.new("UIGradient", { Color = Auras.seq(colors), Rotation = 45, Parent = core })
		local pic = look and look.icon and Auras.TEXTURES[look.icon]
		if pic and pic.id ~= 0 then
			local img = Ui.new("ImageLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.7, 0.7), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = z + 2, Parent = core }) :: ImageLabel
			if pic.grid then
				img.ImageRectSize = Vector2.new(1024 / pic.grid, 1024 / pic.grid)
			end
			Pictures.set(img, "Image", pic.id)
		else
			Ui.text({ Text = icon, TextSize = math.floor(size * 0.5), Size = UDim2.fromScale(1, 1), ZIndex = z + 2, Parent = core })
		end
		Motion.loop(core, function(t: number)
			grad.Rotation = (45 + t * 90) % 360
		end)
	elseif base == "skin" and id then
		-- A paint: its own swatch in a round (SkinShop.swatch), with the shine across it.
		local core = Ui.new("Frame", { Name = "Swatch", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.92, 0.92), BackgroundColor3 = Ui.WHITE, ZIndex = z, Parent = holder }, {
			Ui.round(),
			Ui.stroke(3, INK),
		})
		local ok = pcall(function()
			local data = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Game"):WaitForChild("data")) :: any
			local def = data.skinDef(id) or data.modSkinDef(id)
			local SkinShop = require(script.Parent.SkinShop) :: any
			SkinShop.swatch(core, id, def and def.swatch)
		end)
		if not ok then
			Ui.text({ Text = icon, TextSize = math.floor(size * 0.56), Size = UDim2.fromScale(1, 1), ZIndex = z + 1, Parent = core })
		end
	elseif kind == "title" then
		-- A title badge: a purple round with the title's emoji.
		Ui.new("Frame", { Name = "Badge", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.92, 0.92), BackgroundColor3 = Ui.WHITE, ZIndex = z, Parent = holder }, {
			Ui.round(),
			Ui.stroke(3, INK),
			Ui.gradient("#c79bff", "#6b3fd6"),
		})
		Ui.text({ Text = icon, TextSize = math.floor(size * 0.56), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), ZIndex = z + 1, Parent = holder })
	elseif base == "potion" then
		local glow = Color3.fromHex(POTION_GLOW[id or ""] or "#3ddc84")
		Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.92, 0.92), BackgroundColor3 = glow, BackgroundTransparency = 0.35, ZIndex = z, Parent = holder }, {
			Ui.round(),
			Ui.stroke(3, INK),
		})
		Ui.text({ Text = icon, TextSize = size * 0.66, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), Rotation = -12, ZIndex = z + 1, Parent = holder })
	else
		Ui.text({ Text = icon, TextSize = size * 0.9, Size = UDim2.fromScale(1, 1), ZIndex = z, Parent = holder })
	end
	return holder
end

return RewardPic
