--!nocheck
-- Films what's round one spot of a run, for tools/emulate/film.mjs to draw: every part near it, each
-- frame, measured from it (so the camera's numbers are from there: +Z is the spot's own).
--
--   local film = require("./filmer").new(emu.game)
--   film.take(pose, 26, skip)   -- each frame; `skip(part, folder)` true leaves a part out
--   film.save("build/scene.json", 30)

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Filmer = {}
local GONE = "0,-900,0,1,0,0,0,1,0,0,0,1"

function Filmer.new(game)
	local parts, frames, n = {}, {}, 0
	local film = {}
	function film.take(pose, reach, skip)
		local Gui = require("./gui")
		local inv, here = pose:Inverse(), {}
		for _, f in game.Workspace:GetChildren() do
			if f:IsA("Camera") or f:IsA("Terrain") then
				continue
			end
			for _, x in f:GetDescendants() do
				if not x:IsA("BasePart") or x.Transparency >= 1 or (x.CFrame.Position - pose.Position).Magnitude >= reach or (skip and skip(x, f)) then
					continue
				end
				-- (Lune only knows a part's LocalTransparencyModifier once it's been set.)
				local ok, v = pcall(function()
					return x.LocalTransparencyModifier
				end)
				if ok and v > 0.5 then
					continue
				end
				-- (A part is a new table key each time it's fetched here, so it carries its own number.)
				local i = x:GetAttribute("FilmPart")
				if not i or here[i] then
					n += 1
					i = n
					x:SetAttribute("FilmPart", i)
					parts[i] = Gui.partOf(x)
				end
				parts[i].transparency = math.min(parts[i].transparency or 0, x.Transparency)
				here[i] = string.format("%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f", (inv * x.CFrame):GetComponents())
			end
		end
		table.insert(frames, here)
	end
	function film.save(file, fps)
		local rows = {}
		for f, here in frames do
			local row = table.create(n)
			for i = 1, n do
				row[i] = here[i] or GONE
			end
			rows[f] = "[" .. table.concat(row, ",") .. "]"
		end
		fs.writeFile(file, `\{"fps":{fps},"width":60,"parts":{serde.encode("json", parts)},"frames":[{table.concat(rows, ",")}]}`)
		print(`filmed {#rows} frames, {n} parts`)
	end
	return film
end

return Filmer
