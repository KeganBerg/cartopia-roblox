--!nocheck
-- Pictures of Hollow Pines Funland's mirror maze and the Big Wheel's gold car (shared/ThemePark),
-- the pieces as client/ThemePark places them:
--
--   lune run tools/emulate/funland.luau
--   node tools/emulate/render.mjs <web repo> build/funland.json out.png - "$(cat build/funland-<view>-cam.json)"
--
-- SWING=0..1 turns the maze's mirrors from phase 0 to phase 1. THETA=<radians> turns the wheel.
-- DOOR=0..1 rolls the gold car's shutter up. NOCEIL=1 leaves the maze's ceiling and the funhouse's
-- floors/roof out (to look down on the maze). PHONE=1 leaves out the fine detail.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")

local Park = require("../../src/shared/ThemePark")

local SWING = tonumber(process.env.SWING or "0")
local THETA = tonumber(process.env.THETA or "0")
local DOOR = tonumber(process.env.DOOR or "0")
local NOCEIL = process.env.NOCEIL ~= nil
local PHONE = process.env.PHONE ~= nil
local CEIL = { MazeCeiling = true, UpperFloor = true, FunRoof = true, Parapet = true, Hat = true, PomPom = true, Stage = true, FunSign = true, Bulb = true, Curtain = true }

local rotors = {}
for k = 1, #Park.MAZE_ROTORS do
	local x, z, phi = Park.rotorSwing(k)
	rotors[k] = { x = x, z = z, phi = phi }
end
local A = Park.WHEEL_AXLE

local parts = {}
local function hex(c)
	return string.lower(string.gsub(c, "#", ""))
end
-- (r as rows; turn (x, z) by phi about +y the way CFrame.Angles(0, phi, 0) does.)
local function yaw(r, phi)
	local c, s = math.cos(phi), math.sin(phi)
	-- R' = Ry(phi) * R
	return {
		c * r[1] + s * r[7], c * r[2] + s * r[8], c * r[3] + s * r[9],
		r[4], r[5], r[6],
		-s * r[1] + c * r[7], -s * r[2] + c * r[8], -s * r[3] + c * r[9],
	}
end
local function roll(r, th)
	local c, s = math.cos(th), math.sin(th)
	return {
		c * r[1] - s * r[4], c * r[2] - s * r[5], c * r[3] - s * r[6],
		s * r[1] + c * r[4], s * r[2] + c * r[5], s * r[3] + c * r[6],
		r[7], r[8], r[9],
	}
end
local function add(p)
	if (p.t == 1 and not p.text) or (PHONE and p.fine) or (NOCEIL and CEIL[p.n]) or p.tag == "gangFar" or p.tag == "chestOpen" or p.tag == "off" or p.tag == "gate" then
		return
	end
	local r = p.r or { 1, 0, 0, 0, 1, 0, 0, 0, 1 }
	local x, y, z, h = p.x, p.y, p.z, p.h
	local k = tonumber(string.match(p.tag or "", "^rotor:(%d+)$"))
	if k then
		local ro = rotors[k]
		local phi = ro.phi * SWING
		local dx, dz = x - ro.x, z - ro.z
		x, z = ro.x + dx * math.cos(phi) + dz * math.sin(phi), ro.z - dx * math.sin(phi) + dz * math.cos(phi)
		r = yaw(r, phi)
	end
	if p.turn == "wheel" then
		local c, s = math.cos(THETA), math.sin(THETA)
		local dx, dy = x - A.x, y - A.y
		x, y = A.x + c * dx - s * dy, A.y + s * dx + c * dy
		r = roll(r, THETA)
	elseif p.ride ~= nil then
		local sx, sy = Park.gondolaShift(p.ride, THETA)
		x, y = x + sx, y + sy
	end
	if p.tag == "vipDoor" then
		local nh = math.max(0.3, h * (1 - DOOR))
		y += (h - nh) / 2
		h = nh
	end
	if p.tag == "vipPlate" and DOOR > 0.05 then
		return
	end
	local q = {
		shape = if p.s == "Egg" then "Ball" elseif p.s == "Truss" then "Block" else p.s,
		size = { p.w, h, p.d },
		cf = { x, y, z, r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9] },
		color = hex(p.c),
		material = p.m or "SmoothPlastic",
		transparency = p.t or 0,
	}
	if p.text then
		q.text = { text = p.text, face = p.textFace or "Front", fg = hex(p.tc or "#ffffff"), bg = hex(p.c), font = if p.font == "hand" then "PermanentMarker" else "LuckiestGuy", clear = p.t == 1 }
	end
	table.insert(parts, q)
end
for _, p in Park.pieces() do
	add(p)
end
fs.writeFile("build/funland.json", serde.encode("json", { parts = parts }))

local W = Park.W
local M = Park.MAZE
local function MZ(u, y, v)
	local x, wy, z = W(M.u0 + u, y, M.v0 + v)
	return { x, wy, z }
end
local cx, cy, cz = Park.chestAt(THETA)
local K = Park.WHEEL_CLIMB
local gx, gy, gz = W(K.GANG.u, K.CAB_FLOOR, K.GANG.pieces[1][1])
local VIEWS = {
	mazetop = { MZ(18, 70, 18.01), MZ(18, 0, 18), 34 },
	mazein = { MZ(1.8, 4.5, 27), MZ(1.8, 4, 34), 70 },
	lobby = { { W(76, 6, -10) }, { W(89, 7, -10) }, 70 },
	car = { { cx - 3, cy + 4, cz - 14 }, { cx, cy + 3, cz }, 50 },
	gangway = { { gx + 0.5, gy + 4.5, gz - 4 }, { gx + 0.5, gy + 3, gz + 14 }, 70 },
	wheel = { { A.x - 40, A.y - 30, A.z - 120 }, { A.x, A.y + 10, A.z }, 50 },
}
for name, w in VIEWS do
	fs.writeFile(`build/funland-{name}-cam.json`, serde.encode("json", { from = w[1], at = w[2], fov = w[3], far = 3000, near = 0.5 }))
end
print(#parts, "parts")
