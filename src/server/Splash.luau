--!strict
-- Has the server look up the images inside the loading screen's pictures
-- (ReplicatedFirst.Loading.SplashImages) first, unless the build baked their own ids in, then
-- every texture's (see Shared.Pictures).
--
-- Also names each player's race car and paint (SplashCar, SplashPaint on the player) as soon as
-- their save is open, so their own car parks on the loading screen.

local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Images = require(ReplicatedFirst:WaitForChild("Loading"):WaitForChild("SplashImages")) :: any
local Catalog = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Models"):WaitForChild("Catalog")) :: any
local CallCardLooks = require(ReplicatedStorage.Shared:WaitForChild("CallCardLooks")) :: any
local IconImages = require(ReplicatedStorage.Shared:WaitForChild("IconImages")) :: any
local AuraTextures = require(ReplicatedStorage.Shared:WaitForChild("AuraTextures")) :: any
local CityTextures = require(ReplicatedStorage.Shared:WaitForChild("CityTextures")) :: any
local WallArt = require(ReplicatedStorage.Shared:WaitForChild("WallArt")) :: any
local TrophyArt = require(ReplicatedStorage.Shared:WaitForChild("TrophyArt")) :: any
local AvatarFaces = require(ReplicatedStorage.Shared:WaitForChild("AvatarFaces")) :: any
local KerbCars = require(ReplicatedStorage.Shared:WaitForChild("KerbCars")) :: any
local Pictures = require(script.Parent.Pictures)

local Splash = {}

local function resolve(id: number?)
	Pictures.resolve(id, true)
end

-- The pictures every player sees, looked up once when the server starts, ahead of the 3D shapes:
-- the loading screen's wordmark, glow and event icons, its street's tiles, and the car
-- it shows by default. Only those the build hasn't baked the image's own id in for
-- (SplashImages.raw).
local function splash(id: number?)
	if id and (not Images.raw or Images.raw[id]) then
		resolve(id)
	end
end
function Splash.start()
	splash(Images.wordmark)
	splash(Images.glow)
	splash((Images.events or {}).id)
	for _, t in Images.scene.tiles do
		splash(t.id)
	end
	for _, h in Images.holidays or {} do
		if h.season == Images.SEASON then
			for _, t in h.tiles do
				splash(t.id)
			end
		end
	end
	local hotshot = Images.cars.hotshot
	if hotshot then
		splash(hotshot.sheet)
	end
	-- The HUD's coin, gem and parts icons, on screen as soon as the town is.
	if not (IconImages.baked or {}).sheet then
		resolve(IconImages.sheet)
	end
	-- The level dial's band, drawn whole (client/Hud). (Baked in at build time since 2026-12-26: a
	-- lookup failed on a live server and left a gauge with only its end caps. A baked id is the image
	-- itself and has nothing to look up.)
	if not (IconImages.baked or {}).dial then
		resolve(IconImages.dial)
	end
	-- Then every texture: the ground's first, as each town is drawn on it.
	local textures = Catalog.TEXTURES or {}
	for _, key in { "grass", "meadow" } do
		resolve(textures[key] and textures[key].image)
	end
	for _, t in textures do
		Pictures.resolve(t.image)
	end
	-- The city buildings' window pictures, by day and night.
	for _, t in CityTextures do
		for _, pic in { t.day, t.night } do
			if pic.image ~= 0 then
				Pictures.resolve(pic.image)
			end
		end
	end
	-- The ads and murals on its side walls.
	for _, pic in WallArt do
		if pic.image ~= 0 then
			Pictures.resolve(pic.image)
		end
	end
	-- The auras' particle pictures (leaves, petals, snowflakes...).
	for _, t in AuraTextures do
		Pictures.resolve(t.id)
	end
	-- The blocky townspeople's faces and tee prints (left as decals' ids, every face was blank:
	-- Studio 2026-12-26).
	for _, group in { AvatarFaces.faces, AvatarFaces.tees } do
		for _, id in group do
			Pictures.resolve(id)
		end
	end
	-- The event and chapter trophies' sheets, each once somebody sees it. (Never looked up before
	-- 2026-12-26: as the decal's own id the Events menu's big trophy was a blank box in Studio.)
	for _, id in TrophyArt.ids do
		Pictures.offer(id)
	end
	for _, sheets in TrophyArt.big.ids do
		for _, id in sheets do
			Pictures.offer(id)
		end
	end
	-- Then the Call Cards' sheets.
	for _, id in CallCardLooks.sheets do
		Pictures.resolve(id)
	end
	-- The world map's picture (M, the Warp menu: Shared.WorldMapArt), whole and in tiles. Never
	-- looked up before 2026-12-18, so the map showed a bare green sheet (Kegan: "You broke the map").
	local okMap, art = pcall(function()
		return require(ReplicatedStorage.Shared:WaitForChild("WorldMapArt", 5) :: ModuleScript) :: any
	end)
	if okMap and type(art) == "table" then
		for _, id in (if type(art.tiles) == "table" then art.tiles else {}) :: { any } do
			if type(id) == "number" and id ~= 0 then
				Pictures.resolve(id)
			end
		end
		if type(art.id) == "number" and art.id ~= 0 then
			Pictures.resolve(art.id)
		end
		for _, id in (if type(art.regions) == "table" then art.regions else {}) :: { [string]: any } do
			if type(id) == "number" and id ~= 0 then
				Pictures.resolve(id)
			end
		end
	end
	-- The plot picker's map and town pictures (Shared.PlotMapArt, client/Popups/Claim).
	local okPlots, plots = pcall(function()
		return require(ReplicatedStorage.Shared:WaitForChild("PlotMapArt", 5) :: ModuleScript) :: any
	end)
	if okPlots and type(plots) == "table" then
		for _, id in { plots.id, plots.town } do
			if type(id) == "number" and id ~= 0 then
				Pictures.resolve(id)
			end
		end
	end
end

-- Which of a player's cars stand along the kerb (shared/KerbCars), of those with a picture there.
function Splash.garage(cars: { any }, model: string?, price: (string) -> number): string
	return KerbCars.pick(cars, model or "hotshot", price, function(id)
		return (Images.more or {})[id] ~= nil
	end)
end

-- A player's car (a CARS id) and paint (#rrggbb) for their loading screen, and the cars along the
-- kerb (Splash.garage).
function Splash.forPlayer(player: Player, model: string?, paint: string?, garage: string?)
	local car = (model and Images.cars[model]) or Images.cars.hotshot
	if car then
		splash(car.sheet)
	end
	-- (Their headlights, and the parked cars.)
	splash(((Images.more or {})[model or "hotshot"] or {}).sheet)
	for id in string.gmatch(garage or "", "([%w_]+)=") do
		splash(((Images.more or {})[id] or {}).sheet)
	end
	player:SetAttribute("SplashPaint", paint)
	player:SetAttribute("SplashCar", model or "hotshot")
	player:SetAttribute("SplashGarage", garage)
end

return Splash
