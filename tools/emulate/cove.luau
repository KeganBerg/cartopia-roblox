--!nocheck
-- Pictures of Shipwreck Cove's wreck and grotto (shared/CoveWreck, shared/CoveGrotto), the pieces
-- as client/Cove makes them (no terrain: the lake and the beach aren't drawn):
--
--   lune run tools/emulate/cove.luau
--   node tools/emulate/render.mjs <web repo> build/cove.json out.png - "$(cat build/cove-<view>-cam.json)"
--
-- TIDE=0..1 raises the tide (Cove.TIDE) as client/Cove does. SET=<n> shows n doubloons in the
-- vault's door. PHONE=1 leaves out the fine detail.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")

local Cove = require("../../src/shared/Cove")
local Wreck = require("../../src/shared/CoveWreck")
local Grotto = require("../../src/shared/CoveGrotto")

local TIDE = tonumber(process.env.TIDE or "0")
local SET = tonumber(process.env.SET or "0")
local PHONE = process.env.PHONE ~= nil
local RISE = { ["tide:hold"] = Cove.TIDE.hold, ["tide:grotto"] = Cove.TIDE.grotto }
local HIDE = { vaultopen = true, chestopen = true, dooropen = true }

local parts = {}
local function hex(c)
	return string.lower(string.gsub(c, "#", ""))
end
local function add(p)
	if (p.t == 1 and not p.text) or (PHONE and p.fine) or HIDE[p.tag or ""] then
		return
	end
	local slot = string.match(p.tag or "", "^slot:(%d)$")
	if slot and tonumber(slot) > SET then
		return
	end
	local r = p.r or { 1, 0, 0, 0, 1, 0, 0, 0, 1 }
	local y = p.y + (RISE[p.tag or ""] or 0) * TIDE
	local q = {
		shape = if p.s == "Egg" then "Ball" elseif p.s == "Truss" then "Block" else p.s,
		size = { p.w, p.h, p.d },
		cf = { p.x, y, p.z, r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9] },
		color = hex(p.c),
		material = p.m or "SmoothPlastic",
		transparency = p.t or 0,
	}
	if p.text then
		q.text = { text = p.text, face = p.textFace or "Front", fg = hex(p.tc or "#ffffff"), bg = hex(p.c), font = if p.font == "hand" then "PermanentMarker" else "LuckiestGuy", clear = p.t == 1 }
	end
	table.insert(parts, q)
end
for _, list in { Wreck.pieces(), Grotto.pieces() } do
	for _, p in list do
		add(p)
	end
end
fs.writeFile("build/cove.json", serde.encode("json", { parts = parts }))

local G = Cove.GROTTO
local function L(x, y, z)
	return { G.x + x, G.y + y, G.z + z }
end
local h1, h8 = Cove.HOLD[1], Cove.HOLD[9]
local d2 = Cove.SPOTS.d2
local v = Cove.VAULT_DOOR
local VIEWS = {
	grotto = { L(-56, 8, 16), L(-34, -2, 3), 55 },
	hold = { { h1.x, h1.y + 8, h1.z }, { h8.x, h8.y, h8.z }, 55 },
	coin = { { d2.x + 1.6, d2.y + 2.2, d2.z + 1.2 }, { d2.x, d2.y, d2.z }, 40 },
	vault = { { v.x, v.y + 6, v.z + 16 }, { v.x, v.y + 5.6, v.z }, 50 },
}
for name, w in VIEWS do
	fs.writeFile(`build/cove-{name}-cam.json`, serde.encode("json", { from = w[1], at = w[2], fov = w[3], far = 3000, near = 0.5 }))
end
print(#parts, "parts")
