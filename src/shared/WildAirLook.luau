--!strict
-- What drifts through the air out in the open country, for client/WildAir: a few glints of blown
-- snow in winter, blossom petals in spring, pollen by day and fireflies by night in summer, leaves
-- in the fall. Kept to a handful in view at once. Plain arithmetic, so the tests can use it.

local WildAirLook = {}

export type Kind = {
	picture: string, -- one of Models/SkyImages.fliers
	colours: { string },
	rate: number, -- particles a second, all its colours together
	low: number, -- the same on phones and low graphics settings (client/Detail)
	size: number, -- studs across
	life: number, -- seconds
	fall: number, -- studs a second down (negative: rising)
	sway: number, -- how far the breeze carries it, studs a second
	top: number, -- it starts up to this high over the ground
	glow: number, -- 0 lit by the sky, 1 by itself
	blink: boolean?,
	tumble: number?, -- degrees a second it turns over
}

WildAirLook.KINDS = {
	snow = { picture = "flake", colours = { "#ffffff", "#eaf3ff" }, rate = 16, low = 6, size = 0.16, life = 6, fall = 2.2, sway = 7, top = 16, glow = 0.15 },
	petal = { picture = "petal", colours = { "#f8bbd0", "#fff4f8" }, rate = 5, low = 2, size = 0.42, life = 8, fall = 1.8, sway = 4, top = 18, glow = 0, tumble = 110 },
	pollen = { picture = "flake", colours = { "#fff2b8", "#fffbe6" }, rate = 8, low = 3, size = 0.12, life = 8, fall = -0.3, sway = 1.4, top = 9, glow = 0.25 },
	firefly = { picture = "flake", colours = { "#d8ff6a", "#ffe98a" }, rate = 5, low = 2, size = 0.24, life = 5, fall = -0.4, sway = 0.8, top = 7, glow = 1, blink = true },
	leaf = { picture = "leaf", colours = { "#e07a2a", "#d9a441", "#b5532c" }, rate = 5, low = 2, size = 0.6, life = 8, fall = 2.4, sway = 5, top = 20, glow = 0, tumble = 130 },
} :: { [string]: Kind }

-- What's in the air in this season (night: 0 day to 1 night), or nil for nothing.
function WildAirLook.kind(season: string, night: number): string?
	if season == "winter" then
		return "snow"
	elseif season == "summer" then
		return if night > 0.6 then "firefly" elseif night < 0.3 then "pollen" else nil
	elseif night > 0.5 then
		return nil
	end
	return if season == "spring" then "petal" elseif season == "fall" then "leaf" else nil
end

-- How much of it, 0 to 1: none in rain or falling snow (client/TownWeather draws those) or fog.
function WildAirLook.amount(rain: number, snow: number, haze: number): number
	return 1 - math.clamp(math.max(rain, snow, haze * 0.8) * 4, 0, 1)
end

-- The breeze `t` seconds in, 0.3 to 2 of a kind's sway, in slow gusts; stronger in a wind (0 to 1).
function WildAirLook.gust(t: number, wind: number): number
	return (0.65 + 0.35 * math.sin(t * 0.23) + 0.5 * math.max(0, math.sin(t * 0.61))) * (1 + math.clamp(wind, 0, 1) * 0.6)
end

return WildAirLook
