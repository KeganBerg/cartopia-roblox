--!strict
-- Which baked sky (Shared.Models.SkyImages) to show, and in what order the server looks its
-- pictures up. Kept apart from client/Horizon and server/Sky so it can be tested outside Roblox.
--
-- Each uploaded sky face is a Decal, and a Sky can only show the image inside it: until the server
-- has looked that image up (server/Sky, Workspace attribute Sky<id>), asking the Sky for the
-- decal's own id fails ("Asset type does not match") and Roblox draws that face pitch black. So a
-- step is only shown once all six of its faces have their images, and until any step has them the
-- game keeps Roblox's own sky (blue by day, stars at night) rather than a black one.

local SkyPick = {}

SkyPick.FACES = { "Bk", "Dn", "Ft", "Lf", "Rt", "Up" }

export type Step = { d: number, haze: string, faces: { [string]: number } }
-- The image to ask for, for an uploaded face id: nil while the server hasn't looked it up.
export type Look = (id: number) -> string?

-- Distance of the town clock's phase (0 noon, 0.5 midnight) from midnight, as the steps count it.
function SkyPick.distance(phase: number): number
	return math.abs(phase - 0.5)
end

-- The steps nearest `d` first (the ones the sky needs soonest).
function SkyPick.order(steps: { Step }, d: number): { Step }
	local list = table.clone(steps)
	table.sort(list, function(a, b)
		local ga, gb = math.abs(a.d - d), math.abs(b.d - d)
		if ga ~= gb then
			return ga < gb
		end
		return a.d < b.d
	end)
	return list
end

-- The six images of `step`, or nil if any is not uploaded or not looked up yet.
function SkyPick.images(step: Step, look: Look): { [string]: string }?
	local out = {}
	for _, face in SkyPick.FACES do
		local id = step.faces[face]
		if type(id) ~= "number" or id == 0 then
			return nil
		end
		local image = look(id)
		if type(image) ~= "string" or image == "" then
			return nil
		end
		out[face] = image
	end
	return out
end

-- The step to show at `d`: the nearest one whose six images are all known, or nil (keep Roblox's
-- own sky). Never a step with a face that would draw black.
function SkyPick.pick(steps: { Step }, d: number, look: Look): (Step?, { [string]: string }?)
	-- Every frame: the nearest step is almost always ready, so try it before sorting them all.
	local nearest, gap = nil, math.huge
	for _, step in steps do
		local g = math.abs(step.d - d)
		if g < gap then
			nearest, gap = step, g
		end
	end
	if not nearest then
		return nil, nil
	end
	local first = SkyPick.images(nearest, look)
	if first then
		return nearest, first
	end
	for _, step in SkyPick.order(steps, d) do
		local images = SkyPick.images(step, look)
		if images then
			return step, images
		end
	end
	return nil, nil
end

-- The colour the far land fades into at `d`, between the two steps either side.
function SkyPick.haze(steps: { Step }, d: number): Color3?
	local above, below = nil, nil
	for _, step in steps do
		if step.d >= d and (not above or step.d < above.d) then
			above = step
		end
		if step.d <= d and (not below or step.d > below.d) then
			below = step
		end
	end
	local one = above or below
	if not one then
		return nil
	end
	if above and below and above ~= below then
		local t = (d - below.d) / (above.d - below.d)
		return Color3.fromHex(below.haze):Lerp(Color3.fromHex(above.haze), t)
	end
	return Color3.fromHex(one.haze)
end

-- Seconds before the server asks again for a picture Roblox turned away (`tries` so far): a burst
-- of InsertService loads at server start gets refused, and giving up after a few quick tries left
-- the whole sky black for the server's life.
function SkyPick.retryAfter(tries: number): number
	return math.min(120, 5 * 2 ^ math.max(0, tries - 1))
end

return SkyPick
