--!strict
-- Detail for the small props that used to be one plain box (tools/check/assetdetail.mjs finds
-- them): a wooden crate's corner posts and cross braces, the way the Catacombs' crates are built.
--
-- PropDetail.crate(w, h, d) gives the trims round a crate w x h x d whose middle is (0, 0, 0), in
-- its own frame: { n, x, y, z, w, h, d, rz } (rz: a turn about the crate's own z, for the braces).
-- PropDetail.crateTrims(p) puts them round a crate piece in shared/FarmProps' shape
-- ({ u, y, v, w, h, d, ry }, y its middle), as more pieces of that shape, in the crate's own lod.

local PropDetail = {}

export type Trim = { n: string, x: number, y: number, z: number, w: number, h: number, d: number, rz: number }

PropDetail.POST = "#5a3f24" -- the posts' and braces' darker wood

function PropDetail.crate(w: number, h: number, d: number): { Trim }
	local out: { Trim } = {}
	local t = math.clamp(math.min(w, d) * 0.12, 0.16, 0.3) -- a post's side
	for _, c in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
		table.insert(out, { n = "CratePost", x = c[1] * (w / 2 - t / 2 + 0.05), y = 0, z = c[2] * (d / 2 - t / 2 + 0.05), w = t, h = h + 0.02, d = t, rz = 0 })
	end
	-- A brace corner to corner across the front and the back, as long as fits between the posts
	-- and inside the crate's top and bottom.
	local a = math.atan2(h, w)
	local bt = t * 0.95
	local bd = math.clamp(t * 0.5, 0.1, 0.15) -- how far it stands proud of the planks
	local ca, sa = math.cos(a), math.sin(a)
	local len = math.min((h - 0.04 - bt * ca) / sa, (w - 2 * t - bt * sa) / ca)
	if len > 0.4 then
		for _, e in { -1, 1 } do
			table.insert(out, { n = "CrateBrace", x = 0, y = 0, z = e * (d / 2 + bd / 2), w = len, h = bt, d = bd, rz = a * e })
		end
	end
	return out
end

function PropDetail.crateTrims(p: { [string]: any }): { { [string]: any } }
	local out = {}
	local ry = p.ry or 0
	local c, s = math.cos(ry), math.sin(ry)
	for _, q in PropDetail.crate(p.w, p.h, p.d) do
		table.insert(out, {
			n = q.n,
			s = "Block",
			u = p.u + q.x * c + q.z * s,
			y = p.y + q.y,
			v = p.v - q.x * s + q.z * c,
			w = q.w,
			h = q.h,
			d = q.d,
			ry = ry,
			rz = if q.rz ~= 0 then q.rz else nil,
			c = PropDetail.POST,
			m = "Wood",
			lod = p.lod,
			tier = p.tier,
		})
	end
	return out
end

return PropDetail
